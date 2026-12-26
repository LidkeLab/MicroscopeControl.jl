# What a click starts, in the panels of `gui`.
#
# Makie runs a listener inside its handling of the mouse event. While a listener waits (a stop that waits for the camera,
# a reply on a serial line, a line printed to the terminal), the window of another panel goes on reading the mouse, and a
# movement then finds the button still pressed. For a button or a switch it becomes a drag, which ends the next click
# without a click; a slider stays held and follows the mouse, with a command for each step. And a panel that is the only
# window open does nothing at all until the listener returns, so its Stop cannot be pressed during a move. A listener that
# hands its work to a task returns at once, and none of this happens.
using GLMakie: Button, on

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
    gui_on(f, observable, what::AbstractString)
    gui_on(f, button::Button)
    gui_on(f, button::Button, queue::GuiQueue)

`on(f, observable)` for a command of a panel: when `observable` changes, `f(value)` runs as a [`gui_action`](@ref) and not
inside the handling of the mouse or the key. The second form is for the clicks of a button, named by its label; the third
runs them in a [`GuiQueue`](@ref). Public, not exported.
"""
gui_on(f, observable, what::AbstractString) = on(value -> (gui_action(() -> f(value), what); nothing), observable)
gui_on(f, button::Button) = gui_on(f, button.clicks, "Panel: " * string(button.label[]))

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
gui_on(f, button::Button, queue::GuiQueue) = on(value -> queue(() -> f(value)), button.clicks)
