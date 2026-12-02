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
    core::CommandCore                     # immutable struct: the same core at every call (in a mutable one, `const`)
    cam::SimCamera
    light::SimLight
    inhibit::Threads.Atomic{Bool}         # the beam-safe line: light leaves only while it is clear; no command clears it
end
MicroscopeControl.Agent.command_core(s::Scope) = s.core
# Set the inhibit: one atomic store, safe from any thread and beside a command that is switching the source, so a
# light-on step that runs after it lets no light out. On hardware it drives a shutter or interlock line of its own.
MicroscopeControl.Agent.make_safe!(s::Scope) = (s.inhibit[] = true; nothing)
# A person's reset, never a command: the source off first, so clearing the inhibit lets no light out.
reset_inhibit!(s::Scope) = (MC.light_off(s.light); s.inhibit[] = false; nothing)

sys = Scope(CommandCore(; table=COMMANDS), SimCamera(; exposure_time=0.0), SimLight(), Threads.Atomic{Bool}(false))
frame = run_command(sys, :snap)                      # free: it runs
plan = run_command(sys, :light_on; dry_run=true)     # confirm-class: show this plan to a person
run_command(sys, :light_on; confirmed=Confirmation("operator", plan))
```

## The trust boundary

What arrives from a mind (a Claude session, through the call surface a later part of this layer adds) is untrusted,
and the layer defends against anything it can send: an unknown command or keyword, a value of the wrong type (a `Bool`
is never a number), a confirmation of another plan, a command that STOP forbids. The instrument's own code (its plans,
`execute`s, hooks and [`command_core`](@ref)) is trusted, but it may fail: the layer survives its throws and
interrupts, and when a serialized command ends abnormally it makes the instrument safe, or latches STOP when
`make_safe!` fails (an unserialized command has no cleanup). What the layer cannot check, the instrument promises, and
the hooks below say what each promise is.

## One path, and hooks

Every system holds a [`CommandCore`](@ref) and implements [`command_core`](@ref), returning that same core at every
call (a mutable system holds it in a `const` field), and [`make_safe!`](@ref). `command_core` is a read that never
blocks and is safe from any thread: an abort sent from another thread reaches its command only after it returns.
Every command runs through the layer's [`run_command`](@ref), which asks for the core once per call. An instrument
defines no method of `run_command`, and nothing of its own writes the core's STOP latch or its slot: only the layer,
and a person who clears STOP, do. Julia cannot seal a function, so these
two rules are the instrument's to keep; the instrument's body, a later part of this layer, refuses a system with a
method of `run_command` of its own or a core that changes between calls.

An instrument changes what happens around its commands through hooks with defaults, dispatched on its system type:

- [`after_execute`](@ref), on the end of each serialized command: it may stop what the command left running and
  report an abort that arrived after the last checkpoint by throwing [`Aborted`](@ref). It runs after the layer has
  classified what `execute` returned, so it cannot turn an aborted result into a normal one, and it must not change
  how that result classifies (it never mutates the fields `is_aborted` reads), since a caller may classify it again.
- [`is_aborted`](@ref), for an abort a command reports by its result. A classifier has no side effects: it reads the
  value it is given and nothing else. The layer counts its own `Aborted` whatever the classifier says.
- [`make_safe!`](@ref) itself, which must work in any state, leaves the latch and the slot alone, returns `nothing`
  once the instrument is safe, and runs with interrupts deferred, so it must return promptly.

`make_safe!` and the `:abort`'s `on_abort` call the instrument's drivers directly, never `run_command`, and neither a
reporter (the event log's tee, or a logger an `@error` reaches) nor an exception's `showerror` runs a command.
`make_safe!`, and a report of what the layer records in its own deferred steps, run inside those steps, where
`run_command` refuses, before it does anything else, with [`ReentryRefused`](@ref): a command started there would run
with the layer's deferral still in force, so one Ctrl-C would not stop it. The refusal is enforced only inside those
steps: the report of a refusal made before them (STOP before any confirmation, an unserialized command whose plan
emits, a confirmation required or not matching) is not checked by it, and the rule holds there all the same. An
`execute` may run another command, and so may a task spawned from inside those steps, which inherits neither the
deferral nor the refusal. No hook runs a serialized command (it would be refused [`CommandBusy`](@ref)). A plan that
depends on the instrument's state, such as a relative move, binds what the person saw only if the command then acts on
the absolute target its plan quoted, or checks that state again at the hardware action: an unserialized command can
change it between the confirmation and the move. Extend the hooks by qualified definitions
(`MicroscopeControl.Agent.make_safe!(s::Scope) = ...`): an unqualified one defines a new function that the layer never
calls.

Take an instrument with a focusing phase: its focus command turns a transmitted-light lamp on, runs a focus routine
that cannot stop part way (no checkpoints), and leaves a focus lock running. An abort that arrives during the
routine comes after the command's last checkpoint; its cleanup turns several devices safe; and its acquisition
reports an abort by its result. Each is one hook:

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

# The cleanup: beam safe first (an atomic line, safe from any thread, that stops the excitation laser whatever its
# source does), then, on the body thread, the lamp off and the phase reset. Every step is tried; the failures are
# thrown together, and the layer logs them as :make_safe_failed and latches STOP. It runs with interrupts deferred, so
# each device call in it (the lamp's, here) needs a timeout of its own: a Ctrl-C cannot stop a call that hangs.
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

# An acquisition that catches its abort and returns what it has, marked. No side effects.
MicroscopeControl.Agent.is_aborted(s::FocusScope, x) = x isa NamedTuple && get(x, :status, nothing) === :aborted
```

The inhibit covers the excitation laser only. The lamp, which this instrument does not count as light leaving it, is
turned off by `make_safe!` on the body thread: at the end of a command, and when the body closes. A STOP from another
thread while no command runs sets the inhibit and leaves the lamp on and the phase `:focusing` until a person clears
STOP and ends the phase, since STOP refuses the serialized command that would.

When a serialized command ends, the layer runs `make_safe!` on any exception from `execute` or `after_execute`
(interrupts included), on an aborted result, on a classifier that throws, and on an abort that reached the command or
a STOP latched before its end, since it cannot tell whether the command honored them. On an exception it runs first,
before anything is classified or logged. A returned result is classified first, since that is how the layer knows the
end is abnormal, and `make_safe!` then runs after `after_execute`, the last of the instrument's code to touch the
hardware; an aborted result is what `run_command` returns, whatever `after_execute` returns. The layer recognizes its
own `Aborted` itself, with interrupts still deferred, and asks the instrument's `is_aborted` only about anything else,
so a Ctrl-C cannot turn a known abort into a failure. That settles the end's cleanup: nothing after it, a report that
fails or an interrupt delivered late, makes a new one. `make_safe!` settles it only by returning `nothing`: one that
throws, or returns anything else (a pending `Task`, say), latches STOP, is not called again, and the log says so: no
record claims the instrument was made safe when it was not. Each admitted execution records one terminal event,
`:command_done`, `:command_aborted` or `:command_failed`, where the log can be written (a refusal by an admission
rule, STOP and the emit rule, confirmation, busy or `AbortInFlight`, records `:command_refused`; a dry run records
nothing, and so does a call that fails before those rules decide, for its reentry, thread, name or arguments, say, or
for a plan or confirm function that fails); an exception whose `showerror` fails is recorded by its type's name. An
unserialized command never calls `make_safe!`: it cannot emit, and the command beside it may be lighting the sample.

Interrupts (Ctrl-C) are deferred from the moment a serialized command claims the slot until its release step, except
inside its `execute` and the hooks that classify or follow it. An interrupt that escapes from there ends the command
abnormally, as any exception does. One that arrives during the layer's own steps is deferred, and [Where an interrupt
lands](@ref) says where it is delivered. One still pending as interrupts reopen for `execute` takes effect there, and
`execute` never runs: the command fails, with its cleanup; one delivered earlier, at a yield in a report, may reach
another task, and the command then runs on. Once the end has decided its cleanup, no new cleanup is made, as for an
abort that arrives after the end (a `laser_on` that ended normally leaves the light on, as it was asked to; STOP is
the way to make the instrument dark at any time); the terminal event's kind still comes from classification (the layer
classifies its own `Aborted`, and the instrument's `is_aborted` classifies anything else); an interrupt that escapes
the classification of an exception records the command as failed. An interrupt that escapes into the layer (from
`execute`, a hook, `make_safe!` or a report of the event log) is caught, saved and thrown to the caller after the
release step; instrument code that catches its own interrupt decides what follows. The host process must make Ctrl-C
catchable, with `Base.exit_on_sigint(false)`: a Julia script that is not interactive exits on Ctrl-C by default, with
no cleanup at all (the instrument's body, a later part of this layer, does this at its startup). `make_safe!` itself
runs with interrupts deferred: it must return promptly and never block indefinitely, since only a repeated Ctrl-C,
which Julia forces through, can cut it short.

The release step runs in a `finally` once the end has settled its cleanup (no cleanup was needed, `make_safe!`
returned, or it did not and STOP is latched), whatever the event log's reporting does: a tee or a logger that fails
cannot strand the slot. The slot is free then, unless the layer's `:abort` for the command is still counted ([STOP,
abort and the body thread](@ref) gives the span); the last of those frees the slot as its count is undone.

## Where an interrupt lands

An interrupt (Ctrl-C) that arrives while the layer's own steps run is deferred. It stays pending until one of these:

- the layer reopens interrupts for the instrument's code (`execute`, a hook, `on_abort`): it is delivered there, and
  the layer takes it as that step's failure;
- the layer's steps end: it is delivered there, as an ordinary throw.

A yield in those steps is a point where another task may receive it first: Julia defers interrupts per task, so
wherever the steps call code that may yield (the event log's tee, a logger, an exception's `showerror`, any report),
another task can run, with no deferral, and receive it, before the record that step writes exists, while the command
runs on. If no task does, it stays pending.

An interrupt that escapes into the layer (from `execute`, a hook, `make_safe!` or a report) is thrown to the caller:
on a serialized command it is caught, saved and thrown after the release step, and on an unserialized one it is
rethrown as it is. Instrument code that catches its own interrupt decides what follows. So what the layer guarantees
is the cleanup and the record (each record written where the log can be written), not which task receives a Ctrl-C,
nor when it arrives relative to a record. The passages on this page that name such a step give examples, not a
complete list.

## Forced interrupts

A forced interrupt is Julia's repeated Ctrl-C, which passes the deferral. It can land at any instruction, so no code
survives it in general, and the layer's promise for it is to fail closed: at every instruction boundary of the
layer's own code, either the slot is held, or STOP is latched, or the cleanup the command needed has returned.

- A command's claim and the `:abort`'s count of its `on_abort` are each taken inside the region whose `finally`
  undoes them; only the one instruction between the atomic step and the record of it is left, and an interrupt there
  leaves the slot held.
- An end it cuts short before its cleanup settled latches STOP in its release step, and that is recorded
  (`:stop_latched`, or `:make_safe_failed` when `make_safe!` was called and did not return).
- An abort that reached a claim whose admission it cut short was acknowledged ([`request_abort!`](@ref) returned
  the command's name), so the release latches STOP and records it.
- An `on_abort` counts as outstanding from inside its call until the layer has read that it returned `nothing`; one
  cut short in between latches STOP before its count is undone.

It can leave the instrument unsafe, or a slot held after its call has unwound (the instrument's body, a later part of
this layer, gives a person a way to clear one), but never the layer accepting commands with a needed cleanup missing.
Inside the instrument's own code (`execute`, the hooks, `make_safe!`, `on_abort`) it is the instrument's. The per-task
flag behind [`ReentryRefused`](@ref) is set inside the `try` whose `finally` restores it; a forced interrupt inside
that `finally` can leave it set, so that task refuses every later command until the restart below, or, in the restore
that ends an `execute` or another interruptible step, leave it clear while the layer's steps around it unwind, which
matters only to code that also breaks its own rule above and runs a command there (for example a reporter, a
`make_safe!` the unwinding reaches, or an exception's `showerror`).

After a forced interrupt, restart the Julia process before the instrument is used again: in Julia 1.13 a later
Ctrl-C can end the process with a segmentation fault, in plain Julia with no package loaded, when the forced
interrupt landed in running Julia code (one that lands in a blocking C call has not done so). No Julia issue reports
this case; the general problem of asynchronous exceptions is
[JuliaLang/julia#52291](https://github.com/JuliaLang/julia/issues/52291).

## STOP, abort and the body thread

STOP latches: while it holds, [`check_abort`](@ref) throws at every checkpoint, no serialized command starts, and of
the unserialized commands only the layer's `:abort`, its grant turning off and reads (plans with no moves) run;
turning the grant on is refused. The two exemptions are the commands [`register_abort_command!`](@ref) and
[`register_grant_command!`](@ref) make, known by what they are, not by their names; [`register_command!`](@ref)
refuses both names. An unserialized command whose plan emits is always refused, since it would run beside another
command. A command calls `check_abort(sys)` at its checkpoints and immediately before every step that turns light on.

`run_command` checks STOP before any confirmation is asked for. A serialized command is then admitted by claim, then
check: it claims the slot, in one atomic step that is also the busy check, and only then reads the STOP latch, with
sequentially consistent atomics, so a STOP on another thread either refuses it or finds it in the slot and stops it at
its next checkpoint. A command admitted before STOP latched runs to that checkpoint; so does an unserialized one,
which runs to its end. An abort is part of the slot: [`request_abort!`](@ref) and the layer's `:abort` mark the
command in the slot in one atomic step, and the command's end takes that mark in another, its ordering point, after
which no abort reaches it. So an abort either reaches the command before its end, which then makes the instrument safe
(or latches STOP when `make_safe!` fails), or finds it ended (`request_abort!` returns `nothing`, and `:abort` logs
that it arrived after the end, and the command's result stands); an interrupt delivered after the end's decision is
the same: the layer makes no new cleanup for it ([Where an interrupt lands](@ref)). An abort sent while nothing runs
reaches nothing, and no abort is ever left for a later command; one that marks a command STOP then refuses at
admission is recorded. The slot is freed only after the end's cleanup, so no other serialized command starts in
between.

The layer's `:abort` arms the abort before its `on_abort` runs and before anything is logged, records its arrival
before `on_abort` runs, and returns the name of the command it reached, or `nothing`. Its final admission check is
made inside its deferred region, so an admitted `:abort` always arms the abort of the command it reaches, if any, and
records its arrival before a Ctrl-C that arrives meanwhile can be delivered ([Where an interrupt lands](@ref)); if
that interrupt reaches another task, the `:abort` runs on, `on_abort` included. Its `on_abort` (an instrument's own
action, stopping an actuator, say) runs only for a command the abort reached. The `:abort`'s count is defined here:
when the instrument supplied an `on_abort` (any, even one that does nothing), the `:abort` is counted against the
command's slot from before its arrival report until its `on_abort` has returned and any failure of the `:abort` is
recorded, and the count is undone before its success report. While it is counted, that command's slot is not freed to
another command, nor does an unserialized command whose plan moves start: it is refused [`AbortInFlight`](@ref), since
the abort's action could stop it (reads, the `:abort` and the grant turning off still run). STOP is checked first:
while it is latched a movement is refused [`Stopped`](@ref), whatever the count, and reads still pass. An `on_abort`
may act on a whole actuator (a stage stop stops every motion of that stage), and the layer cannot know which, so an
unserialized movement whose run overlaps an `on_abort` in the other order, admitted before it was counted, is treated
as reached by it: whatever its `execute` returns, it is recorded `:command_aborted`, saying an abort's `on_abort` was
counted while it moved and it may have been stopped, and `run_command` throws `Aborted` for it, or a Ctrl-C that
arrived while its end ran ([Where an interrupt lands](@ref)); one whose `execute` throws keeps its failure record,
with the overlap noted. The run ends where `execute` returns, so a movement returns from `execute` only when its
motion has ended (or has been stopped), and checks the driver's status, throwing when completion is unknown: this
package's N-472 `move` waits until every axis is on target, but returns `FALSE` when its on-target query fails while
the motion may continue, so a movement that calls it checks that status. One that returned while its stage still moved
could be stopped short and recorded done. Without an `on_abort` (the keyword left out), the `:abort` counts nothing,
refuses no movement and treats none as reached; supplying one, even one that does nothing, selects the counted path,
so a movement it overlaps is treated as reached by it. A movement's own steps after its `execute` (the overlap
decision and its terminal record), and its final admission checks before them, run with interrupts deferred, as a
serialized command's end does: an admitted movement always leaves its record, wherever a Ctrl-C that arrives meanwhile
is delivered ([Where an interrupt lands](@ref)). So `on_abort` returns only when its action has completed or can no
longer affect a later command, returns `nothing`, and returns promptly. One that throws (an acknowledgement that timed
out) or returns anything else (a `Task` still running) latches STOP before its failure is formatted, and is logged,
since the layer cannot know its action is done. End it with `nothing` even when the driver call returns a value:

```julia
register_abort_command!(COMMANDS; on_abort = sys -> (MC.stopmotion(sys.stage); nothing))
```

A failure to write the event log is reported with `@error` without stopping a command, its abort or its
`make_safe!`.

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
AbortInFlight
ReentryRefused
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
