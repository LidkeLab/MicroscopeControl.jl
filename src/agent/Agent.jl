"""
    MicroscopeControl.Agent

The instrument-agent layer's command machinery: how an instrument declares its commands, and how they are planned,
confirmed and run, one serialized command at a time, with an abort and a STOP latch that act from any thread.

- An instrument declares its commands once, in a [`CommandTable`](@ref) it owns, with [`register_command!`](@ref):
  each has a pure `plan` (a [`CommandPlan`](@ref): what it would move, and whether light leaves the instrument) and
  an `execute`, and its arguments are values of a closed set of types ([`CommandArg`](@ref)).
  [`register_abort_command!`](@ref) and [`register_grant_command!`](@ref) add the layer's own `:abort` and
  `:agent_may_act`.
- [`run_command`](@ref) is the one path every command runs through. It dry-runs a command to its plan, requires a
  person's [`Confirmation`](@ref) of a confirm-class plan and binds every confirmation to the plan as it is now,
  refuses what STOP forbids, runs one serialized command at a time, and on every abnormal end of a serialized command
  makes the instrument safe, or latches STOP when `make_safe!` fails (an unserialized command has no cleanup).
- [`request_abort!`](@ref) and [`check_abort`](@ref) work from any thread, with no lock.
- [`EventLog`](@ref) records what the commands did, on the body thread only; [`CommandRunner`](@ref) and
  [`start_job!`](@ref) give the one job slot.

The trust boundary: what arrives from a mind (a Claude session) is untrusted, and the layer defends against anything
it can send, from an unknown name or a `Bool` given as a number to a command that STOP forbids. The instrument's own
code (its plans, `execute`s, hooks and [`command_core`](@ref)) is trusted but may fail: the layer survives its
throws and interrupts, and the instrument keeps the obligations each hook's docstring states.

The system contract: a system holds a [`CommandCore`](@ref) and implements [`command_core`](@ref), returning that
same core at every call, and [`make_safe!`](@ref). It changes what happens around its commands through hooks with
defaults, dispatched on its type: [`after_execute`](@ref) and [`is_aborted`](@ref), besides
[`system_status`](@ref), [`heartbeat_fields`](@ref) and [`heartbeat_tick!`](@ref). It defines no method of
`run_command`, and no hook writes the core's STOP latch or its slot: only the layer, and a person who clears STOP, do.
The instrument's body, a later part of this layer, refuses a system with a method of `run_command` of its own or a
core that changes between calls. Extend the contract by qualified definitions
(`MicroscopeControl.Agent.make_safe!(s::MySystem) = ...`): an unqualified one defines a new local function that the
layer never calls.

The body thread is thread 1 in a sticky task (the main task, an `@async` task, a `Timer` callback). `run_command`
(dry runs too), `start_job!` and `log_event!` run only there and throw [`OffThread`](@ref) anywhere else, including
in a `Threads.@spawn` task that happens to run on thread 1, since it can move at its next yield.

The module is public and not exported: `using MicroscopeControl` gains no name from it, and
`using MicroscopeControl.Agent` brings in its exports.
"""
module Agent

using ..MicroscopeControl: AbstractSystem
using Dates: Dates, DateTime, @dateformat_str
using Observables: Observable

export CommandArg, CommandPlan, Confirmation, Command, CommandTable, CommandCore, EventLog,
    ConfirmationRequired, ConfirmationMismatch, CommandBusy, AbortInFlight, ReentryRefused, Aborted, Stopped, OffThread,
    ConfirmRefused, ChatRefused,
    register_command!, register_abort_command!, register_grant_command!, describe_commands, run_command,
    request_abort!, check_abort, log_event!, CommandRunner, start_job!
public command_core, command_table, event_log, running_command, system_status, heartbeat_fields, heartbeat_tick!,
    after_execute, is_aborted, make_safe!, convert_arg, escape_event, unescape_event, write_event_line, JobRecord,
    ArgError

include("events.jl")
include("commands.jl")
include("runner.jl")

end # module Agent
