# Instrument agent: commands

```@meta
CurrentModule = MicroscopeControl.Agent
```

`MicroscopeControl.Agent` is the command machinery of the instrument-agent layer: how an instrument declares its
commands, and how each is planned, confirmed by a person where it must be, and run, one serialized command at a time,
with an abort and a STOP latch that act from any thread. The module is public and not exported, so
`using MicroscopeControl` gains no name from it; load it with `using MicroscopeControl.Agent`. The body that boots
an instrument and holds the operator's grant and STOP, and the call surface an agent uses, are not part of it yet:
until then the grant command, `:agent_may_act`, throws.

An instrument package declares its commands once, at load time, in a table it owns. Every command has a pure plan
(no device I/O, no side effects) that says what it would move and whether light leaves the instrument; the layer
adds the command's name and its arguments to that plan. Arguments are values of a closed set of types (`Bool`,
`Int`, `Float64`, `String`, `Symbol`, a `Tuple` or `Vector` of these, or `Union{Nothing,T}` of one; see
[`CommandArg`](@ref)), so a plan holds them in an immutable form. A confirm-class command runs only with a
[`Confirmation`](@ref) of the plan a person was shown, and that confirmation is refused once the plan, its arguments
included, has changed:

```julia
using MicroscopeControl
using MicroscopeControl.Agent
const MC = MicroscopeControl

const COMMANDS = CommandTable()
register_command!(COMMANDS, :snap, CommandArg[], "One camera frame.", false,
    (sys, a) -> CommandPlan(; command=:snap, moves=["camera: one frame"]),
    (sys, a) -> (MC.capture(sys.cam); MC.getdata(sys.cam)))
register_command!(COMMANDS, :light_on, CommandArg[], "Light on.", true,
    (sys, a) -> CommandPlan(; command=:light_on, moves=["light on"], emits=true),
    (sys, a) -> (check_abort(sys); MC.light_on(sys.light)))       # a checkpoint before every light-on step
register_abort_command!(COMMANDS)

struct Scope <: MC.AbstractSystem
    core::CommandCore
    cam::SimCamera
    light::SimLight
end
MicroscopeControl.Agent.command_core(s::Scope) = s.core
MicroscopeControl.Agent.make_safe!(s::Scope) = (MC.light_off(s.light); nothing)

sys = Scope(CommandCore(; table=COMMANDS), SimCamera(; exposure_time=0.0), SimLight())
frame = run_command(sys, :snap)                      # free: it runs
plan = run_command(sys, :light_on; dry_run=true)     # confirm-class: show this plan to a person
run_command(sys, :light_on; confirmed=Confirmation("operator", plan))
```

## One path, and hooks

Every system holds a [`CommandCore`](@ref) and implements [`command_core`](@ref) and [`make_safe!`](@ref), and every
command runs through the layer's [`run_command`](@ref); no instrument writes its own. An instrument changes what
happens around its commands through hooks with defaults, dispatched on its system type: [`after_execute`](@ref) on
the end of each serialized command, [`is_aborted`](@ref) for an abort a command reports by its result, and
[`make_safe!`](@ref) itself. Extend them by qualified definitions (`MicroscopeControl.Agent.make_safe!(s::Scope) =
...`): an unqualified one defines a new function that the layer never calls.

Take an instrument with a focusing phase: its focus command turns a lamp on, runs a focus routine that cannot stop
part way (no checkpoints), and leaves a focus lock running. An abort that arrives during the routine comes after the
command's last checkpoint; its cleanup turns several devices safe; and its acquisition reports an abort by its
result. Each is one hook:

```julia
# An abort that arrived while focusing: stop focusing, then report the abort. Any throw here ends the command
# abnormally, so make_safe! runs next.
function MicroscopeControl.Agent.after_execute(s::FocusScope, c::Command, args, result)
    s.phase === :focusing || return result
    try
        check_abort(s)
    catch
        stop_focusing!(s)
        rethrow()
    end
    return result
end

# The cleanup: beam safe first (an atomic line, safe from any thread), then, on the body thread, the lamp off and the
# phase reset. Every step is tried; the failures are thrown together, and the layer logs them as :make_safe_failed.
function MicroscopeControl.Agent.make_safe!(s::FocusScope)
    s.beam_inhibit[] = true
    Threads.threadid() == 1 && current_task().sticky || return nothing
    failures = String[]
    try
        MC.light_off(s.lamp)
    catch e
        push!(failures, "lamp off: " * sprint(showerror, e))
    end
    s.phase = :idle
    isempty(failures) || error("make_safe! incomplete: " * join(failures, "; "))
    return nothing
end

# An acquisition that catches its abort and returns what it has, marked.
MicroscopeControl.Agent.is_aborted(s::FocusScope, x) =
    x isa Aborted || (x isa NamedTuple && get(x, :status, nothing) === :aborted)
```

A serialized command that ends abnormally (any exception from `execute` or `after_execute`, an aborted result, or an
`is_aborted` that throws) runs `make_safe!` before anything is classified or logged. An unserialized command never
does: it cannot emit, and the command beside it may be lighting the sample.

## STOP, abort and the body thread

STOP latches: while it holds, [`check_abort`](@ref) throws at every checkpoint, no serialized command starts, and of
the unserialized commands only `:abort`, the grant turning off and reads (plans with no moves) run; turning the
grant on is refused. An unserialized command whose plan emits is always refused, since it would run beside another
command. `run_command` checks STOP before any confirmation is asked for, and again at admission, with nothing that
can yield between that check and the command's start. A command calls `check_abort(sys)` at its checkpoints and
immediately before every step that turns light on. An abort is never lost: an unserialized command, `:abort`
included, runs before anything is logged on its path, and a failure to write the event log is reported with
`@error` without stopping a command, its abort or its `make_safe!`.

The body thread is thread 1 in a sticky task: the main task, an `@async` task or a `Timer` callback.
`run_command`, dry runs included (plan and confirm functions read the instrument's state, so they never run beside a
command on another thread), [`log_event!`](@ref) and [`start_job!`](@ref) run only there and throw
[`OffThread`](@ref) anywhere else, including in a `Threads.@spawn` task that happens to run on thread 1. A handler
on another thread hops to the body thread first. [`request_abort!`](@ref) and `check_abort` work from any thread.

## The module

```@docs
Agent
```

## Declaring commands

```@docs
CommandTable
CommandArg
CommandPlan
Command
register_command!
register_abort_command!
register_grant_command!
describe_commands
```

## Running commands

```@docs
run_command
Confirmation
convert_arg
request_abort!
check_abort
```

## The system contract and its hooks

```@docs
CommandCore
command_core
make_safe!
after_execute
is_aborted
command_table
event_log
running_command
system_status
heartbeat_fields
heartbeat_tick!
```

## Exceptions

```@docs
ConfirmationRequired
ConfirmationMismatch
CommandBusy
Aborted
Stopped
OffThread
ArgError
ConfirmRefused
ChatRefused
```

## The event log

```@docs
EventLog
log_event!
escape_event
unescape_event
write_event_line
```

## Jobs

```@docs
CommandRunner
start_job!
JobRecord
```

## Internals

```@autodocs
Modules = [Agent]
Filter = t -> Main.agent_internal(t)
```
