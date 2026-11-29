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
(no device I/O) that says what it would move and whether light leaves the instrument; a confirm-class command runs
only with a [`Confirmation`](@ref) of the plan a person was shown, and that confirmation is refused once the plan has
changed:

```julia
using MicroscopeControl
using MicroscopeControl.Agent
const MC = MicroscopeControl

const COMMANDS = CommandTable()
register_command!(COMMANDS, :snap, CommandArg[], "One camera frame.", false,
    (sys, a) -> CommandPlan(; command=:snap, args=a, moves=["camera: one frame"]),
    (sys, a) -> (MC.capture(sys.cam); MC.getdata(sys.cam)))
register_command!(COMMANDS, :light_on, CommandArg[], "Light on.", true,
    (sys, a) -> CommandPlan(; command=:light_on, args=a, moves=["light on"], emits=true),
    (sys, a) -> MC.light_on(sys.light))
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

A system takes part in one of two ways. It holds a [`CommandCore`](@ref) and implements [`command_core`](@ref), as
above, and the layer's [`run_command`](@ref) serves it; or it has its own `run_command` method and implements
[`abort_flags`](@ref), [`command_table`](@ref), [`event_log`](@ref) and [`running_command`](@ref), and that method
calls [`check_stopped`](@ref) before every command it runs. Either way it implements [`make_safe!`](@ref). Extend
these functions by qualified definitions (`MicroscopeControl.Agent.make_safe!(s::Scope) = ...`): an unqualified one
defines a new function that the layer never calls.

STOP latches: while [`AbortFlags`](@ref)' `stopped` is set, [`check_abort`](@ref) throws at every checkpoint, no
serialized command starts, and of the unserialized commands only `:abort`, the grant turning off and reads (plans
with no moves) run. An unserialized command whose plan emits is always refused, since it would run beside another
command. A command calls `check_abort(sys)` at its checkpoints and before every step that turns light on.

The body thread is thread 1 in a sticky task: the main task, an `@async` task or a `Timer` callback. A non-dry
`run_command`, [`log_event!`](@ref) and [`start_job!`](@ref) run only there and throw [`OffThread`](@ref) anywhere
else, including in a `Threads.@spawn` task that happens to run on thread 1. [`request_abort!`](@ref) and
`check_abort` work from any thread.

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
check_stopped
```

## Abort and STOP

```@docs
AbortFlags
request_abort!
check_abort
```

## The system contract

```@docs
CommandCore
command_core
abort_flags
command_table
event_log
running_command
make_safe!
system_status
heartbeat_fields
heartbeat_tick!
is_aborted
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
