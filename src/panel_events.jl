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
# then counts no click. So a button that stops something acts at the press, and for the others such a click is counted here.
using GLMakie: Button, Consume, Toggle, events, on
using GLMakie.Makie: Mouse, addmouseevents!, mouseposition_px, onmouseleftdragstop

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
    mouse = addmouseevents!(control.blockscene, area; priority = 2)     # before the control's own, which ends the event
    onmouseleftdragstop(mouse) do event
        event.px in area[] && click()
        return Consume(false)
    end
    return nothing
end

const _ACT_AT_PRESS = WeakKeyDict{Any,Nothing}()

# The click is counted at the press, and the button does not see that press: it would count another at the release. While the
# mouse button is held the button has the color of a pressed one.
function _act_at_press(button)
    haskey(_ACT_AT_PRESS, button) && return nothing
    _ACT_AT_PRESS[button] = nothing
    scene, hover, held = button.blockscene, button.buttoncolor_hover[], Ref(false)
    on(scene, events(scene).mousebutton; priority = 3) do event
        event.button == Mouse.left || return Consume(false)
        if event.action == Mouse.press && mouseposition_px(scene) in button.layoutobservables.computedbbox[]
            held[], hover = true, button.buttoncolor_hover[]
            button.buttoncolor_hover[] = button.buttoncolor_active[]
            button.clicks[] += 1
            return Consume(true)
        elseif event.action == Mouse.release && held[]
            held[] = false
            button.buttoncolor_hover[] = hover
        end
        return Consume(false)
    end
    return nothing
end

"""
    gui_on(f, observable, what::AbstractString)
    gui_on(f, button::Button, [queue::GuiQueue]; at_press = false, what = "Panel: <the button's label>")

`on(f, observable)` for a command of a panel: when `observable` changes, `f(value)` runs as a [`gui_action`](@ref) and not
inside the handling of the mouse or the key. The second form is for the clicks of a button, in a [`GuiQueue`](@ref) if one is
given. A click counts also when the hand moves meanwhile ([`gui_count_moved_clicks`](@ref)). With `at_press = true`, for a
button that stops something, it counts when the mouse button goes down, and not when it is let go. Public, not exported.
"""
gui_on(f, observable, what::AbstractString) = on(value -> (gui_action(() -> f(value), what); nothing), observable)

function gui_on(f, button::Button, queue = nothing; at_press::Bool = false, what::AbstractString = "Panel: " * string(button.label[]))
    at_press ? _act_at_press(button) : gui_count_moved_clicks(button)
    queue === nothing && return gui_on(f, button.clicks, what)
    return on(value -> queue(() -> f(value)), button.clicks)
end

"""
    GuiQueue(what::AbstractString)
    (queue::GuiQueue)(f, key = nothing)

For the commands of a panel that must keep their order: `queue() do ... end` runs each as a [`gui_action`](@ref), one after
the other. With a `key`, one that still waits when the next with the same key comes is left out. A slider needs that: its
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
    key === nothing || filter!(w -> first(w) != key, queue.waiting)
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
