"""
    MicroscopeControl.Agent

The instrument-agent layer's command machinery: how an instrument declares its commands, and how they are planned,
confirmed and run, one serialized command at a time, with an abort and a STOP latch that act from any thread.

- An instrument declares its commands once, in a [`CommandTable`](@ref) it owns, with [`register_command!`](@ref):
  each has a pure `plan` (a [`CommandPlan`](@ref): what it would move, and whether light leaves the instrument) and
  an `execute`. [`register_abort_command!`](@ref) and [`register_grant_command!`](@ref) add the layer's own `:abort`
  and `:agent_may_act`.
- [`run_command`](@ref) dry-runs a command to its plan, requires a person's [`Confirmation`](@ref) of a
  confirm-class plan and binds every confirmation to the plan as it is now, refuses what [`check_stopped`](@ref)
  forbids, and runs one serialized command at a time.
- [`AbortFlags`](@ref) holds the two atomics an abort and STOP act through: [`request_abort!`](@ref) and
  [`check_abort`](@ref) work from any thread, with no lock.
- [`EventLog`](@ref) records what the commands did, on the body thread only; [`CommandRunner`](@ref) and
  [`start_job!`](@ref) give the one job slot.

A system takes part in one of two ways (the system contract): it holds a [`CommandCore`](@ref) and implements
[`command_core`](@ref), and this layer's `run_command` serves it; or it has its own `run_command` method and
implements [`abort_flags`](@ref), [`command_table`](@ref), [`event_log`](@ref) and [`running_command`](@ref), and
calls [`check_stopped`](@ref) before every command it runs. Either way it implements [`make_safe!`](@ref), which runs
after every abnormal end of a serialized command. Extend the contract by qualified definitions
(`MicroscopeControl.Agent.make_safe!(s::MySystem) = ...`): an unqualified one defines a new local function that the
layer never calls.

The body thread is thread 1 in a sticky task (the main task, an `@async` task, a `Timer` callback). `run_command`
(dry runs too), `check_stopped`, `start_job!` and `log_event!` run only there and throw [`OffThread`](@ref) anywhere
else, including in a `Threads.@spawn` task that happens to run on thread 1, since it can move at its next yield.

The module is public and not exported: `using MicroscopeControl` gains no name from it, and
`using MicroscopeControl.Agent` brings in its exports.
"""
module Agent

using ..MicroscopeControl: AbstractSystem
using Dates: Dates, DateTime, @dateformat_str
using Observables: Observable

export CommandArg, CommandPlan, Confirmation, Command, CommandTable, CommandCore, EventLog,
    ConfirmationRequired, ConfirmationMismatch, CommandBusy, Aborted, Stopped, OffThread, ConfirmRefused, ChatRefused,
    register_command!, register_abort_command!, register_grant_command!, describe_commands, run_command,
    AbortFlags, request_abort!, check_abort, check_stopped, log_event!, CommandRunner, start_job!
public command_core, abort_flags, command_table, event_log, running_command, system_status, heartbeat_fields,
    heartbeat_tick!, is_aborted, make_safe!, convert_arg, escape_event, unescape_event, write_event_line, JobRecord,
    ArgError

include("events.jl")
include("commands.jl")
include("runner.jl")

end # module Agent
