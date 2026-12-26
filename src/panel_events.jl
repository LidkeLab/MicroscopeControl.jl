# What a click starts, in the panels of `gui`.
#
# Makie runs a listener inside its handling of the mouse event. While a listener waits (a stop that waits for the camera,
# a reply on a serial line, a line printed to the terminal), the window of another panel goes on reading the mouse, and a
# movement then finds the button still pressed. For a button or a switch it becomes a drag, which ends the next click
# without a click; a slider stays held and follows the mouse, with a command for each step. And a panel that is the only
# window open does nothing at all until the listener returns, so its Stop cannot be pressed during a move. A listener that
# hands its work to a task returns at once, and none of this happens.
#
# A drag also comes of a hand that moves by 2 pixels or more while it holds the mouse button down, and Makie's button or toggle
# then counts no click. And the first click that comes from another window does nothing, because Makie has not read the mouse
# meanwhile. So a control that stops something acts at the press and from anywhere. For the others a click by a moving hand is
# counted here, and the first click from another window only brings the panel to the front, as it was.
using GLMakie: GLMakie, Button, Consume, Toggle, events, on
using GLMakie.Makie: Mouse, addmouseevents!, getscreen, onmouseleftdragstop

"""
    gui_action(f, what::AbstractString) -> Task

Run `f()` in a task of its own, on the thread of the caller, from where a listener of a panel hands over the work of a click:
`f` starts when the window has handled the event. An error in `f` is logged as an error of `what`. Actions that wait can
overlap, as they do for a "Stop" that is pressed during a move. Public, not exported.
"""
function gui_action(f, what::AbstractString)
    Threads.atomic_add!(_UNDER_WAY, 1)
    return @async try
        _logged(f, what)
    finally
        Threads.atomic_sub!(_UNDER_WAY, 1)
    end
end

const _UNDER_WAY = Threads.Atomic{Int}(0)     # actions that have not ended: a test that clicks waits for it to fall back

_logged(f, what) = try
    f()
catch e
    @error "$what failed" exception = (e, catch_backtrace())
end

"""
    gui_count_moved_clicks(control::Union{Button,Toggle})

Let a click on `control` count also when the hand moves while it holds the mouse button down, if it lets go on `control`.
Makie takes a movement of 2 pixels for a drag and counts no click. `gui_on` does it for a button; a panel calls it for a
toggle. A second call for the same control does nothing. Public, not exported.
"""
gui_count_moved_clicks(button::Button) = _count_moved_clicks(() -> button.clicks[] += 1, button)
gui_count_moved_clicks(toggle::Toggle) = _count_moved_clicks(() -> toggle.active[] = !toggle.active[], toggle)

const _MOVED_CLICKS_COUNT = WeakKeyDict{Any,Nothing}()

function _count_moved_clicks(click, control)
    haskey(_MOVED_CLICKS_COUNT, control) && return nothing
    _MOVED_CLICKS_COUNT[control] = nothing
    area = control.layoutobservables.computedbbox
    _mouse(control.blockscene)
    mouse = addmouseevents!(control.blockscene, area; priority = 2)     # before the control's own, which ends the event
    onmouseleftdragstop(mouse) do event
        event.px in area[] && click()
        return Consume(false)
    end
    return nothing
end

# The mouse of a panel's window. Makie reads its place once a frame, and not at all while another window has the keyboard, so
# a press can be taken for one at the place where the mouse was before: a click beside "Abort" for one on it. GLFW tells each
# movement, in the order of the presses, so before a press or a release Makie is given the place of that very one.
mutable struct _WindowMouse
    place::Any             # `nothing` until the window is open
    in_front::Bool         # the window has the keyboard, and Makie has read the mouse since it got it
    raising::Bool          # the mouse button is down in a click that came from another window
end
const _MOUSE = WeakKeyDict{Any,_WindowMouse}()

_mouse(scene) = get!(_MOUSE, GLMakie.Makie.root(scene)) do
    window, mouse, watched = events(scene), _WindowMouse(nothing, false, false), Ref{Any}(nothing)
    on(window.tick) do _      # the window opens after the panel is built
        mouse.in_front = window.hasfocus[]
        screen = getscreen(scene, GLMakie)
        screen isa GLMakie.Screen && screen !== watched[] || return
        watched[] = screen
        note(x, y) = (mouse.place = GLMakie.correct_mouse(screen, x, y); nothing)
        note(GLMakie.GLFW.GetCursorPos(GLMakie.to_native(screen))...)
        GLMakie.GLFW.SetCursorPosCallback(GLMakie.to_native(screen), (_, x, y) -> note(x, y))
    end
    on(_ -> (mouse.in_front = false; nothing), window.hasfocus)
    on(window.mousebutton; priority = typemax(Int)) do _
        mouse.in_front && mouse.place !== nothing && mouse.place != window.mouseposition[] && (window.mouseposition[] = mouse.place)
        return Consume(false)
    end
    # The click that brings the window to the front does nothing else, as it was. Only what acts at the press comes before this.
    on(window.mousebutton; priority = 3) do event
        event.button == Mouse.left || return Consume(false)
        if event.action == Mouse.press
            mouse.raising = !mouse.in_front
            return Consume(mouse.raising)
        end
        raising, mouse.raising = mouse.raising, false
        return Consume(raising)
    end
    mouse
end

const _ACT_AT_PRESS = WeakKeyDict{Any,Nothing}()

"""
    gui_act_at_press(control::Union{Button,Toggle})

Let a control that stops something act when the mouse button goes down on it, also when that click comes from another window
and brings this one to the front. For a button this is each click (`gui_on(f, button; at_press = true)` does it). For a
toggle it is the click that switches it off; one that switches it on counts when it is let go, in a window that is in front.
A double click on a toggle counts once. A second call for the same control does nothing. Public, not exported.
"""
function gui_act_at_press(button::Button)
    hover = button.buttoncolor_hover[]
    pressed() = (hover = button.buttoncolor_hover[]; button.buttoncolor_hover[] = button.buttoncolor_active[]; button.clicks[] += 1)
    _act_at_press(pressed, button, () -> true, () -> button.buttoncolor_hover[] = hover)     # shows its color while it is held
end
function gui_act_at_press(toggle::Toggle)
    changed, switched_off = Ref(-Inf), Ref(-Inf)
    on(_ -> (changed[] = time(); nothing), toggle.active)
    # The second press of a double click must not undo the first. After one that switched on, Makie gets it, which counts two
    # clicks within 0.2 s once. After one that switched off, which Makie has not seen, it does nothing.
    when() = toggle.active[] ? time() - changed[] > 0.2 : time() - switched_off[] < 0.5
    press() = toggle.active[] && (switched_off[] = time(); toggle.active[] = false)
    return _act_at_press(press, toggle, when, () -> nothing)
end

# `act()` at a press on `control` while `when()`, and `let_go()` at the release. The control itself sees neither of the two: it
# would act again at the release.
function _act_at_press(act, control, when, let_go)
    haskey(_ACT_AT_PRESS, control) && return nothing
    _ACT_AT_PRESS[control] = nothing
    scene, held = control.blockscene, Ref(false)
    mouse, noted = _mouse(scene), events(scene).mouseposition
    on(events(scene).mousebutton; priority = 4) do event
        event.button == Mouse.left || return Consume(false)
        if event.action == Mouse.release
            held[] || return Consume(false)
            held[] = false
            let_go()
            return Consume(true)
        end
        when() && GLMakie.Point2f(something(mouse.place, noted[])) in control.layoutobservables.computedbbox[] || return Consume(false)
        held[] = true
        act()
        return Consume(true)
    end
    return nothing
end

"""
    gui_on(f, observable, what::AbstractString)
    gui_on(f, button::Button, [queue::GuiQueue]; at_press = false, what = "Panel: <the button's label>")

`on(f, observable)` for a command of a panel: when `observable` changes, `f(value)` runs as a [`gui_action`](@ref) and not
inside the handling of the mouse or the key. The second form is for the clicks of a button, in a [`GuiQueue`](@ref) if one is
given. A click counts also when the hand moves meanwhile ([`gui_count_moved_clicks`](@ref)). With `at_press = true`, for a
button that stops something, it counts when the mouse button goes down ([`gui_act_at_press`](@ref)). Public, not exported.
"""
gui_on(f, observable, what::AbstractString) = on(value -> (gui_action(() -> f(value), what); nothing), observable)

function gui_on(f, button::Button, queue = nothing; at_press::Bool = false, what::AbstractString = "Panel: " * string(button.label[]))
    at_press ? gui_act_at_press(button) : gui_count_moved_clicks(button)
    queue === nothing && return gui_on(f, button.clicks, what)
    return on(value -> queue(() -> f(value)), button.clicks)
end

"""
    GuiQueue(what::AbstractString)
    (queue::GuiQueue)(f, key = nothing)

For the commands of a panel that must keep their order: `queue() do ... end` runs each as a [`gui_action`](@ref), one after
the other. With a `key`, one that still waits when the next with the same key comes is left out, unless a command without a
key waits behind it: a light is switched on at the level that was asked for before the switch-on. A slider needs that: its
values come faster than a device takes them, and the device is to get the value the slider has now and not each one it
passed. Public, not exported.
"""
struct GuiQueue
    what::String
    waiting::Vector{Pair{Any,Any}}
    busy::Base.RefValue{Bool}
end
GuiQueue(what::AbstractString) = GuiQueue(what, Pair{Any,Any}[], Ref(false))

function (queue::GuiQueue)(f, key = nothing)
    if key !== nothing
        after = something(findlast(w -> first(w) === nothing, queue.waiting), 0)
        deleteat!(queue.waiting, [i for i in after+1:length(queue.waiting) if first(queue.waiting[i]) == key])
    end
    push!(queue.waiting, key => f)
    queue.busy[] && return nothing
    queue.busy[] = true
    gui_action(queue.what) do
        while !isempty(queue.waiting)
            _logged(last(popfirst!(queue.waiting)), queue.what)
        end
        queue.busy[] = false
    end
    return nothing
end
