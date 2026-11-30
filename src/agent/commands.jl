# Commands: plans, confirmations, the table, the exceptions, the STOP latch and the slot, the system contract and
# its hooks, the closed set of argument types, and run_command, the one path every command runs through.
#
# The trust boundary: what arrives from a mind (a Claude session) is untrusted, and the layer defends against anything
# it can send. The instrument's own code (its plans, execute, hooks, command_core) is trusted but may fail: the layer
# survives its throws and interrupts, and documents what it must do.

# ---------------------------------------------------------------- argument types: a closed set

const _SCALAR_TYPES = (Bool, Int, Float64, String, Symbol)
_scalar_type(T) = any(S -> T === S, _SCALAR_TYPES)

"Whether `T` may be a declared argument type: a scalar, a concrete `Tuple` or `Vector` of scalars, or `Union{Nothing,T}`."
function _arg_type_ok(T)::Bool
    T isa Union && return _optional_type_ok(T)
    _scalar_type(T) && return true
    T isa DataType || return false
    T <: Tuple && return isconcretetype(T) && all(_scalar_type, fieldtypes(T))
    return T <: Vector && isconcretetype(T) && _scalar_type(eltype(T))
end
function _optional_type_ok(T::Union)::Bool
    ts = Base.uniontypes(T)
    (length(ts) == 2 && any(t -> t === Nothing, ts)) || return false
    S = _non_nothing(T)
    return !(S isa Union) && _arg_type_ok(S)
end
_non_nothing(T::Union) = (ts = Base.uniontypes(T); ts[1] === Nothing ? ts[2] : ts[1])

const _ARG_TYPES_TEXT = "Bool, Int, Float64, String, Symbol, a concrete Tuple or Vector of these, or Union{Nothing,T} " *
    "of one of them; take a richer value (a file, a preset) as one of these and convert it inside execute"

# ---------------------------------------------------------------- plans, confirmations, commands

"""
    CommandPlan(; command, args=Dict{Symbol,Any}(), moves=String[], emits=false, needs_confirmation=false, arg_types=())

What a command would do, made by its `plan` function without touching hardware. `moves` are human-readable lines of
what changes; `emits` says whether light leaves the instrument, in the instrument's own judgment (the layer reads
light only from this flag and infers nothing from device types, powers or names).

A plan function returns `CommandPlan(; command=<its own name>, moves, emits)`. [`run_command`](@ref) then makes the
plan it shows and binds from that: `command` and `args` from the request, each argument in its canonical immutable
form (a scalar, a tuple for a `Tuple` or `Vector`, or `nothing`); `arg_types`, the command's declared arguments as
`(name, type)` pairs sorted by name, so a confirmation binds the command's schema too; and `needs_confirmation` from
the command's confirm rule. A plan function that names another command is refused.

A [`Confirmation`](@ref) binds the plan it was given, so `moves` may quote the state a command starts from (a stage
position), which makes a confirmation stale once that state changes, but never a measured or time-varying value:
no confirmation of such a plan could ever match. A plan that depends on state (a relative move) binds what the person
saw only if its command acts on an absolute target, or re-checks that state at the hardware action: the state can
change between the confirmation and the move.
"""
struct CommandPlan
    command::Symbol
    args::Dict{Symbol,Any}
    moves::Vector{String}
    emits::Bool
    needs_confirmation::Bool
    arg_types::Tuple
end
CommandPlan(; command::Symbol, args::AbstractDict=Dict{Symbol,Any}(), moves::AbstractVector=String[],
        emits::Bool=false, needs_confirmation::Bool=false, arg_types::Tuple=()) =
    CommandPlan(command, Dict{Symbol,Any}(args), String[string(m) for m in moves], emits, needs_confirmation, arg_types)

# The immutable form a confirmation binds: the command, its arguments (sorted by name, each frozen into tuples) as
# (name, value) tuples, its moves, its emits flag and its arguments' declared types. Two of them are the same binding
# exactly when they are `===`: the same types and values at every level, so `true` is not `1`, nor `1` `1.0`, nor
# `0.0` `-0.0`, and a `Vector{Int}` argument is not a `Tuple{Int,Int}` one.
struct _Bound
    command::Symbol
    args::Tuple
    moves::Tuple
    emits::Bool
    arg_types::Tuple
end
# A vector is read once, by iteration, so an array with other indices binds as its values.
_freeze(v::Union{Tuple,AbstractVector}) = Tuple(_freeze(x) for x in _dense(v))
_freeze(v) = v
"The elements of `v`, read once by iteration, in dense one-based storage."
function _dense(v)::Vector{Any}
    xs = Any[]
    for x in v
        push!(xs, x)
    end
    return xs
end
_frozen_args(args::AbstractDict)::Tuple = Tuple((k, _freeze(args[k])) for k in sort!(collect(keys(args))))
_bound(p::CommandPlan) = _Bound(p.command, _frozen_args(p.args), Tuple(String(m) for m in p.moves), p.emits, p.arg_types)

"""
    Confirmation(by, plan)
    Confirmation(by, at, plan)
    Confirmation(; by, plan)

A person's confirmation of one plan: who (`by`), when (`at`, now unless given) and a copy of the
[`CommandPlan`](@ref) they were shown, from a dry run. Every constructor reads the plan once, into an immutable form
it binds, and builds its display copy `c.plan` from that same form: what it shows is what it binds, and changing the
plan passed in, or `c.plan`, changes nothing. Pass it as `run_command(sys, name; confirmed=c, args...)`: the command
runs only if the plan made now names the same command, with the same arguments (the same types and values, at every
level, under the same declared types), moves and emits flag ([`ConfirmationMismatch`](@ref) otherwise), for
confirm-class and free commands alike.

A confirmation can be passed again while the plan stays the same, and `at` is a record, never checked: a caller that
must confirm once per run builds one per run.
"""
struct Confirmation
    by::String
    at::DateTime
    plan::CommandPlan
    bound::_Bound
    function Confirmation(by::AbstractString, at::DateTime, plan::CommandPlan)
        b = _bound(plan)                          # the one read of the plan
        display = CommandPlan(b.command, Dict{Symbol,Any}(k => v for (k, v) in b.args), collect(String, b.moves),
            b.emits, plan.needs_confirmation, b.arg_types)
        return new(String(by), at, display, b)
    end
end
Confirmation(by::AbstractString, plan::CommandPlan) = Confirmation(by, Dates.now(), plan)
Confirmation(; by::AbstractString, plan::CommandPlan) = Confirmation(by, plan)

"""
    CommandArg(name, type, doc)
    CommandArg(; name, type, doc="")

One declared keyword argument of a command: its `name`, the `type` a given value must convert to by
[`convert_arg`](@ref), and a line of `doc` for [`describe_commands`](@ref).

Arguments are values. `type` is one of a closed set: `Bool`, `Int`, `Float64`, `String`, `Symbol`; a concrete
`Tuple` or `Vector` of these (`Tuple{Float64,Float64}`, `Vector{Int}`); or `Union{Nothing,T}` of one of them.
Registration refuses any other type. An instrument that needs a richer value (a file it loads, a preset) takes one
of these, a name or an index, and converts it inside its `execute`. `dry_run` and `confirmed` are
[`run_command`](@ref)'s own keywords, so no command may declare them.
"""
struct CommandArg
    name::Symbol
    type::Type
    doc::String
end
CommandArg(; name::Symbol, type::Type, doc::AbstractString="") = CommandArg(name, type, String(doc))

const _LAYER_COMMANDS = (:abort, :agent_may_act)

"""
    Command(; name, args=(), doc, confirm, confirm_rule=nothing, plan, execute, serialized=true)

One command of an instrument, immutable once made: its arguments are a `Tuple` of [`CommandArg`](@ref).

- `confirm`: `true` (confirm-class: it runs only with a person's [`Confirmation`](@ref)), `false` (free), or a
  function `(sys, args) -> Bool`, which then needs `confirm_rule`, the condition in words.
- `plan(sys, args)` returns the [`CommandPlan`](@ref), naming this command. It is pure: no device I/O, and it never
  yields.
- `confirm` and `plan` run at every call, dry runs included, on the body thread: they must have no side effects.
- `execute(sys, args)` does the work and returns its result. A long command calls [`check_abort`](@ref) at its
  checkpoints, and immediately before every step that turns light on. What it returns passes through
  [`after_execute`](@ref).
- `serialized=false` only for what must run while another command runs (a read, say). It runs past the one-command
  rule, so its plan may never emit. One whose plan moves returns from `execute` only when its motion has ended (or
  has been stopped), and checks the driver's status, throwing when completion is unknown (this package's N-472 `move`
  waits until every axis is on target, but returns `FALSE` when its on-target query fails while the motion may
  continue): the layer's rule for an abort's `on_abort` that overlaps it ends where `execute` returns (see
  [`register_abort_command!`](@ref)).

Each argument's type must be one of the closed set [`CommandArg`](@ref) lists, no two arguments may share a name, and
none may be named `dry_run` or `confirmed`: every constructor refuses otherwise (`ArgumentError`). Usually made by
[`register_command!`](@ref).
"""
struct Command
    name::Symbol
    args::Tuple{Vararg{CommandArg}}
    doc::String
    confirm::Function
    confirm_rule::String
    plan::Function
    execute::Function
    serialized::Bool
    function Command(name::Symbol, args::Union{Tuple{Vararg{CommandArg}},AbstractVector{CommandArg}}, doc::String,
            confirm::Function, confirm_rule::String, plan::Function, execute::Function, serialized::Bool)
        args = Tuple(args)
        allunique(a.name for a in args) ||
            throw(ArgumentError("command :$name: two arguments share a name"))
        for a in args
            a.name in (:dry_run, :confirmed) &&
                throw(ArgumentError("command :$name: an argument may not be named :$(a.name), a keyword of run_command"))
            _arg_type_ok(a.type) ||
                throw(ArgumentError("command :$name, argument :$(a.name): $(a.type) is not an argument type; use " *
                                    _ARG_TYPES_TEXT))
        end
        return new(name, args, doc, confirm, confirm_rule, plan, execute, serialized)
    end
end
function Command(; name::Symbol, args::Union{Tuple{Vararg{CommandArg}},AbstractVector{CommandArg}}=(),
        doc::AbstractString, confirm::Union{Bool,Function}, confirm_rule::Union{Nothing,AbstractString}=nothing,
        plan::Function, execute::Function, serialized::Bool=true)
    if confirm isa Bool
        c = confirm
        rule, f = (c ? "always" : "never"), ((sys, a) -> c)
    else
        confirm_rule === nothing && throw(ArgumentError("command :$name: a conditional confirm needs confirm_rule text"))
        rule, f = String(confirm_rule), confirm
    end
    return Command(name, args, String(doc), f, rule, plan, execute, serialized)
end

"""
    CommandTable()

One instrument's commands by name: a `Dict{Symbol,Command}` the instrument's package owns (one `const` table, filled
at load time by [`register_command!`](@ref)) and its [`CommandCore`](@ref) holds. Each command is held under its
own name; [`run_command`](@ref) refuses one held under another.
"""
const CommandTable = Dict{Symbol,Command}

"""
    register_command!(table, name, args, doc, confirm, plan, execute; confirm_rule=nothing, serialized=true) -> Command

Add command `name` to `table`, under its own name, replacing one of the same name. The arguments are those of
[`Command`](@ref)'s keyword constructor, which refuses an argument type outside the closed set. `:abort` and
`:agent_may_act` are the layer's own: register them with [`register_abort_command!`](@ref) and
[`register_grant_command!`](@ref) (`ArgumentError` here).
"""
function register_command!(table::CommandTable, name::Symbol, args::Union{Tuple{Vararg{CommandArg}},AbstractVector{CommandArg}},
        doc::AbstractString, confirm::Union{Bool,Function}, plan::Function, execute::Function;
        confirm_rule::Union{Nothing,AbstractString}=nothing, serialized::Bool=true)::Command
    name in _LAYER_COMMANDS && throw(ArgumentError(":$name is the layer's own command; register it with " *
        (name === :abort ? "register_abort_command!" : "register_grant_command!")))
    return table[name] = Command(; name, args, doc, confirm, confirm_rule, plan, execute, serialized)
end

"""
    describe_commands(table) -> Vector{Dict{String,Any}}

The table as plain data, sorted by name: each command's `"name"`, `"doc"`, `"confirm"` (its rule: `"always"`,
`"never"`, or the condition in words) and `"args"` (each with `"name"`, `"type"` and `"doc"`).
"""
describe_commands(table::CommandTable)::Vector{Dict{String,Any}} =
    [Dict{String,Any}("name" => string(c.name), "doc" => c.doc, "confirm" => c.confirm_rule,
        "args" => [Dict{String,Any}("name" => string(a.name), "type" => string(a.type), "doc" => a.doc) for a in c.args])
     for c in sort!(collect(values(table)); by=c -> c.name)]

# ---------------------------------------------------------------- exceptions

"""
    ConfirmationRequired(command, plan)

[`run_command`](@ref) refused a confirm-class command run without a confirmation. Show `plan` to a person, and run
it again with `confirmed=Confirmation(by, plan)`.
"""
struct ConfirmationRequired <: Exception
    command::Symbol
    plan::CommandPlan
end

"""
    ConfirmationMismatch(command, confirmed, planned)

[`run_command`](@ref) refused a confirmation that does not bind the plan made now (`planned`): `confirmed` (the
confirmation's copy of what was shown) is for another command or other arguments, or its moves, its emits flag or
its arguments' declared types changed since it was confirmed.
"""
struct ConfirmationMismatch <: Exception
    command::Symbol
    confirmed::CommandPlan
    planned::CommandPlan
end

"""
    CommandBusy(command, running)

A serialized `command` refused because the serialized command `running` runs: one runs at a time.
"""
struct CommandBusy <: Exception
    command::Symbol
    running::Symbol
end

"""
    ReentryRefused(command)

`run_command(sys, command)` refused because it was called from inside the layer's own steps, where the layer defers
interrupts: from `make_safe!`, or from a report of the event log made there (its tee, or the logger an `@error`
reaches). A command started there would run with that deferral still in force, so one Ctrl-C would not stop it.
`make_safe!` and `on_abort` call the instrument's drivers directly, and a reporter never runs a command, wherever it
reports (this refusal checks only the deferred steps); an `execute` may run another command.
"""
struct ReentryRefused <: Exception
    command::Symbol
end

"""
    AbortInFlight(command, aborting)

An unserialized `command` whose plan moves, refused while the layer's `:abort` for the serialized command `aborting`
is counted ([STOP, abort and the body thread](@ref) gives the span): that action (stopping an actuator, say) could
stop it. Reads, the layer's `:abort` and the grant turning off are not refused. A movement already running when an
`on_abort` begins is not refused; it is treated as reached by it (see [`register_abort_command!`](@ref)).
"""
struct AbortInFlight <: Exception
    command::Symbol
    aborting::Symbol
end

"""
    Aborted()

Thrown by [`check_abort`](@ref) at a command's checkpoint when an abort was requested or STOP is latched, and by an
[`after_execute`](@ref) method for an abort that arrived after the last checkpoint. On a serialized command the layer
counts it as an abort, thrown or returned, whatever [`is_aborted`](@ref) says, and runs [`make_safe!`](@ref). An
unserialized command's result is not classified: an `Aborted` its `execute` throws is recorded `:command_failed` and
reaches the caller, one it returns is recorded `:command_done` and returned, unless a counted `on_abort` overlapped
the movement, when it is recorded `:command_aborted` and `run_command` throws `Aborted`; no `make_safe!` runs.
"""
struct Aborted <: Exception end

"""
    Stopped(command)

`command` refused because STOP is latched; a person clears the latch. While it holds, no serialized command starts,
and of the unserialized ones only the layer's `:abort`, its grant turning off, and reads (plans with no moves) run.
"""
struct Stopped <: Exception
    command::Symbol
end

"""
    OffThread(what)

`what`, a body-thread function, was called elsewhere. The body thread is thread 1 in a sticky task (the main task,
an `@async` task, a `Timer` callback); a `Threads.@spawn` task never counts, even on thread 1, since it can move to
another thread at its next yield.
"""
struct OffThread <: Exception
    what::String
end

"""
    ConfirmRefused(id, why)

The operator's confirm or cancel of proposal `id` refused, for the reason `why`: `id` is not the pending proposal,
it arrived too recently to have been read, or its plan changed since it was shown.
"""
struct ConfirmRefused <: Exception
    id::Int
    why::String
end

"""
    ChatRefused(reason, detail)

A person's chat line refused: `reason` is `:no_system`, `:bad_speaker`, `:own_handle`, `:bad_text` or
`:rate_limited`.
"""
struct ChatRefused <: Exception
    reason::Symbol
    detail::String
end

"""
    ArgError(kind, detail)

A command's arguments do not fit its declaration: `kind` is `:unknown_command`, `:undeclared_keyword`,
`:missing_keyword` or `:bad_args`, and `detail` names the command, the keywords, or the value that did not convert.
"""
struct ArgError <: Exception
    kind::Symbol
    detail::String
end

Base.showerror(io::IO, e::ConfirmationRequired) =
    print(io, "command :$(e.command) needs the operator's confirmation (dry-run, then confirmed=Confirmation(by, plan)); plan: ",
        join(e.plan.moves, "; "))
function Base.showerror(io::IO, e::ConfirmationMismatch)
    c = e.confirmed
    if c.command !== e.command || _frozen_args(c.args) !== _frozen_args(e.planned.args)
        print(io, "the confirmation is for :$(c.command) with $(c.args), not this call to :$(e.command)")
    elseif c.arg_types !== e.planned.arg_types
        print(io, "the arguments of :$(e.command) are declared differently from when it was confirmed; now: ",
            join(("$n::$T" for (n, T) in e.planned.arg_types), ", "))
    else
        print(io, "the plan of :$(e.command) changed since it was confirmed; now: ", join(e.planned.moves, "; "),
            e.planned.emits ? " [emits]" : "")
    end
end
Base.showerror(io::IO, e::CommandBusy) = print(io, "command :$(e.command) refused: busy running :$(e.running)")
Base.showerror(io::IO, e::ReentryRefused) = print(io, "run_command(:$(e.command)) refused: called from inside ",
    "the layer's own steps (make_safe!, or a report of the event log); call the instrument's drivers directly")
Base.showerror(io::IO, e::AbortInFlight) =
    print(io, "command :$(e.command) refused: an abort of :$(e.aborting) has not finished ",
        "(its on_abort or its reports)")
Base.showerror(io::IO, ::Aborted) = print(io, "aborted")
Base.showerror(io::IO, e::Stopped) = print(io, "command :$(e.command) refused: STOP is latched; a person clears it with clear_stop!")
Base.showerror(io::IO, e::OffThread) = print(io, e.what, " runs only on thread 1, the body's thread; use on_body_thread")
Base.showerror(io::IO, e::ArgError) = print(io, e.kind, ": ", e.detail)
Base.showerror(io::IO, e::ConfirmRefused) = print(io, "proposal #$(e.id) not confirmed: ", e.why)
Base.showerror(io::IO, e::ChatRefused) = print(io, "chat refused (", e.reason, "): ", e.detail)

"""
`showerror`'s text for `e`, or its type's name when an instrument's `showerror` throws or is interrupted, so the
failure is still recorded. An interrupt there is held in `st` (an [`_End`](@ref)) and rethrown when its end is done;
with no `st` it is rethrown at once.
"""
function _describe(e, st=nothing)::String
    try
        return sprint(showerror, e)
    catch e2
        e2 isa InterruptException && (st === nothing ? rethrow() : _hold!(st, e2))
        return string("a ", typeof(e), e2 isa InterruptException ? " (its showerror was interrupted)" :
            " (its showerror failed)")
    end
end
_first_line(e, st=nothing) = first(split(_describe(e, st), '\n'))

# ---------------------------------------------------------------- the thread rule

"True in a task that is on thread 1 and cannot leave it: the main task, an `@async` task, a `Timer`'s callback."
_on_body_thread()::Bool = Threads.threadid() == 1 && current_task().sticky
_on_thread1(what::String) = (_on_body_thread() || throw(OffThread(what)); nothing)

# ---------------------------------------------------------------- the STOP latch, the slot, the command core

"""
    _Flag(v)

A `Bool` safe from any thread, read `f[]` and written `f[] = v`, whose every load and store is sequentially
consistent. A `Threads.Atomic`'s are only acquire and release, which lets a store and a later load on one thread pass
each other: two threads that each store one location and then load the other could both miss the other's store.
Admission and STOP are exactly that pair.
"""
mutable struct _Flag
    @atomic value::Bool
end
Base.getindex(f::_Flag) = @atomic f.value
Base.setindex!(f::_Flag, v::Bool) = (@atomic f.value = v; f)

"""
    StopLatch()

The STOP latch every [`CommandCore`](@ref) holds: `stopped`, a sequentially consistent atomic safe from any thread.
While it is set, no serialized command starts and [`check_abort`](@ref) throws, until a person clears it. Only the
layer (which also latches it when [`make_safe!`](@ref) fails) and a person's clear of STOP write it; no instrument
code does. An abort is not a flag of its own: it is part of the slot ([`_Run`](@ref)).
"""
struct StopLatch
    stopped::_Flag
end
StopLatch() = StopLatch(_Flag(false))

"""
    _Run(name, abort, ending, aborting, done)

The serialized command in a core's slot: its `name`; `abort`, set by an abort that reached it; `ending`, set at its
end's ordering point, after which no abort reaches it; `aborting`, the number of the layer's `:abort` calls that
reached it and are still counted (the API page's "STOP, abort and the body thread" gives the span); and `done`, set
when its end has finished while such a call is counted. The slot is `nothing` when no serialized command runs and no
counted `:abort` for one that has ended is outstanding (the API page defines the count), and every change to it is one
sequentially consistent atomic step, so an abort and the command's end are ordered: the abort reaches the command
before its end (which then makes the instrument safe, or latches STOP when `make_safe!` fails) or finds it ended, and
an abort sent while nothing runs reaches nothing. No abort is ever left over for a later command, and the slot is
freed only once both have finished, the command's end and every counted `:abort` for it, by whichever finishes last:
an `:abort`'s count undone while the command still runs leaves the slot held, so an abort's own action never reaches a
later command.
"""
struct _Run
    name::Symbol
    abort::Bool
    ending::Bool
    aborting::Int
    done::Bool
end
_Run(name::Symbol) = _Run(name, false, false, 0, false)
# The slot's atomic steps, each applied by `modifyfield!`: an abort's mark (with the count of its `on_abort`, for the
# layer's `:abort`), the end's ordering point, the release, and the end of an `on_abort`.
_running(r) = r isa _Run && !r.ending
_armed(r, _) = _running(r) ? _Run(r.name, true, false, r.aborting, false) : r
_armed_counted(r, _) = _running(r) ? _Run(r.name, true, false, r.aborting + 1, false) : r
_ending(r, _) = r isa _Run ? _Run(r.name, false, true, r.aborting, false) : r
_freed(r, _) = r isa _Run && r.aborting > 0 ? _Run(r.name, false, true, r.aborting, true) : nothing
_uncounted(r, _) = r isa _Run ? (r.done && r.aborting == 1 ? nothing : _Run(r.name, r.abort, r.ending, r.aborting - 1, r.done)) : r

"""
    CommandCore(; table, events=EventLog())

What every system holds, for [`run_command`](@ref): its [`CommandTable`](@ref), its [`EventLog`](@ref), the STOP
latch, the slot (`run`: the serialized command running and whether an abort reached it, a sequentially consistent
atomic; read it with [`running_command`](@ref)), and a change counter of the `on_abort` calls of the layer's `:abort`
(`on_aborts`, also a sequentially consistent atomic: it changes before each counted `on_abort` is uncounted). The
system implements [`command_core`](@ref) to return it; a mutable system holds it in a `const` field. Only the layer
writes the latch, the slot and the counter.
"""
mutable struct CommandCore
    const table::CommandTable
    const events::EventLog
    const flags::StopLatch
    @atomic run::Union{Nothing,_Run}
    @atomic on_aborts::Int
end
CommandCore(; table::CommandTable, events::EventLog=EventLog()) = CommandCore(table, events, StopLatch(), nothing, 0)

# ---------------------------------------------------------------- the system contract

"""
    command_core(sys) -> CommandCore

The [`CommandCore`](@ref) a system holds. Required: every system implements it,
`MicroscopeControl.Agent.command_core(s::MySystem) = s.core`, returning the same core at every call (the instrument's
body, a later part of this layer, refuses a system whose core changes between calls); in a mutable system, make
that field `const`. It is a read that never blocks and is safe from any thread: [`request_abort!`](@ref) and
[`check_abort`](@ref) call it from any thread, and an abort reaches its command only after it returns.
[`run_command`](@ref) calls it once per call. The fallback throws.
"""
command_core(sys::AbstractSystem) =
    error("command_core not implemented for $(typeof(sys)): a system holds a CommandCore and implements " *
          "MicroscopeControl.Agent.command_core(s::$(nameof(typeof(sys)))) = <its CommandCore>")


"""
    command_table(sys) -> CommandTable

The system's commands: its [`CommandCore`](@ref)'s table. Derived from [`command_core`](@ref): an instrument
defines no method of it, nor of [`event_log`](@ref) or [`running_command`](@ref).
"""
command_table(sys::AbstractSystem)::CommandTable = command_core(sys).table

"""
    event_log(sys) -> EventLog

The system's event log: its [`CommandCore`](@ref)'s.
"""
event_log(sys::AbstractSystem)::EventLog = command_core(sys).events

"""
    running_command(sys) -> Union{Nothing,Symbol}

The serialized command in the slot, or `nothing`: its [`CommandCore`](@ref)'s. From any thread.
"""
running_command(sys::AbstractSystem)::Union{Nothing,Symbol} = (core = command_core(sys); r = @atomic core.run;
    r === nothing ? nothing : r.name)

"""
    system_status(sys) -> Dict{String,Any}

The instrument's own status fields, for status replies. No device I/O: it runs while commands run, so it reads
cached fields. Default: none.
"""
system_status(sys::AbstractSystem)::Dict{String,Any} = Dict{String,Any}()

"""
    heartbeat_fields(x) -> Vector{Pair{String,Any}}

Extra `key => value` fields for the heartbeat, of a system or of an operator's surface. No device I/O. Default: none.
"""
heartbeat_fields(x) = Pair{String,Any}[]

"""
    heartbeat_tick!(sys) -> nothing

Called on the body thread first in every heartbeat tick, from when the instrument is ready until it begins to close:
the one hook allowed quick device I/O, such as a hardware watchdog reset. It must not block or yield for long, and
must touch only a device or channel no command talks to across a yield. Default: nothing.
"""
heartbeat_tick!(sys::AbstractSystem)::Nothing = nothing

"""
    after_execute(sys, c::Command, args, result) -> result

A hook on the end of every serialized command: called with what `execute` returned, on the body thread, while the
command still holds the slot, after the layer has classified that result. It returns the result (the default does
nothing else), or throws: throwing [`Aborted`](@ref) reports an abort that arrived after the command's last
checkpoint (stop what the command left running first, such as a focusing phase), and any throw ends the command
abnormally, so [`make_safe!`](@ref) runs. It cannot turn an aborted result into a normal one: an abort `execute`
reported stands, and that result is what `run_command` returns, whatever this returns. It must not change how that
result classifies: it never mutates the fields [`is_aborted`](@ref) reads (a status in a mutable result, say), since
the caller may classify the result again. Like every hook it leaves the core's latch and slot alone, and it never
runs a serialized command.
"""
after_execute(sys::AbstractSystem, c, args, result) = result     # untyped but for sys: no method of yours is ambiguous

"""
    is_aborted(sys, x) -> Bool

Whether a command's result or exception `x` means it was aborted, for an instrument whose commands report an abort by
a result value. The layer counts an [`Aborted`](@ref) as an abort whatever this says; the default adds nothing. It is
called inside a guard: one that throws, or returns something other than a `Bool`, makes the end abnormal. A
classifier has no side effects: it reads `x`, nothing else.
"""
is_aborted(sys::AbstractSystem, x)::Bool = x isa Aborted

"""
    make_safe!(sys)

Make sure no light leaves the instrument. Required: the fallback throws. [`run_command`](@ref) calls it on the body
thread, first, whenever a serialized command ends abnormally: any exception from `execute` or
[`after_execute`](@ref) (an abort, a failure such as a camera timeout after a light came on, an interrupt), an
aborted result, a classifier that throws, or an abort or STOP that reached the command before its end. So if
`run_command` throws after `execute` began and before its end settled its cleanup, `make_safe!` has run, or STOP is
latched. It returns `nothing`, and only once the instrument is safe: a method that starts its cleanup and returns the
task doing it has not made the instrument safe. It runs with interrupts deferred, so a Ctrl-C cannot cut it short:
it must return promptly and never block indefinitely, and each device call in it needs a timeout of its own (see
[Forced interrupts](@ref) for a Ctrl-C pressed repeatedly). If it throws, does not return, or returns anything but
`nothing`, the layer latches STOP and logs `:make_safe_failed`, so nothing but the layer's `:abort`, its grant
turning off and reads runs until a person clears it; it does not call it again. A method that makes several devices
safe tries every one and then throws one error naming the failures. It calls the instrument's drivers directly, never
[`run_command`](@ref), which refuses inside the layer's own steps ([`ReentryRefused`](@ref)). The instrument's body
also calls it at every close and failed boot, and from any thread at STOP. It must work in any state (before `initialize`, after
`shutdown`, during a command), and it leaves the core's latch and slot alone.
Called off the body thread, it acts through a channel no command holds across a yield or a blocking call (a shutter
line of its own, a separate device handle), logs nothing, is idempotent and safe to run beside itself, and returns
promptly.
"""
make_safe!(sys::AbstractSystem) = error("make_safe! not implemented for $(typeof(sys))")

# ---------------------------------------------------------------- arguments

"""
    convert_arg(::Type{T}, v) -> T

Convert a given argument value `v` to a declared argument type `T`, one of the closed set [`CommandArg`](@ref)
lists, by a closed rule: a `Bool` from a `Bool` only; an `Int` from an integer that is not a `Bool`; a finite
`Float64` from a `Float64`, or from an `Int` it holds exactly; a `String` from any string; a `Symbol` from a
`Symbol`; a `Tuple` or a new `Vector` from a tuple or vector, read by iteration (so any indices become one-based),
element by element by the same rules; `nothing` for `Union{Nothing,T}`. So a `Bool` is never a number, at any level.
Anything else, and any other `T`, throws `ArgumentError`. Not extensible: an instrument converts a richer value
inside its `execute`.
"""
function convert_arg(::Type{T}, v) where {T}
    _arg_type_ok(T) || throw(ArgumentError("$T is not an argument type; use " * _ARG_TYPES_TEXT))
    return _convert(T, v)
end
function _convert(T::Type, v)
    if T isa Union
        v === nothing && return nothing
        return _convert(_non_nothing(T), v)
    elseif T === Bool
        v isa Bool && return v
    elseif T === Int
        v isa Integer && !(v isa Bool) && typemin(Int) <= v <= typemax(Int) && return Int(v)
    elseif T === Float64
        x = v isa Float64 ? v : v isa Int && Float64(v) == v ? Float64(v) : nothing
        if x !== nothing
            isfinite(x) || throw(ArgumentError("a non-finite Float64 ($x) is not an argument"))
            return x
        end
    elseif T === String
        v isa AbstractString && return String(v)
    elseif T === Symbol
        v isa Symbol && return v
    elseif T <: Tuple
        if v isa Union{Tuple,AbstractVector}
            xs = _dense(v)
            n = fieldcount(T)
            length(xs) == n || throw(ArgumentError("expected $n values, got $(length(xs))"))
            return ntuple(k -> _convert(fieldtype(T, k), xs[k]), n)
        end
    elseif T <: Vector
        if v isa Union{Tuple,AbstractVector}
            E = eltype(T)
            return E[_convert(E, x) for x in _dense(v)]
        end
    end
    throw(ArgumentError("a $(typeof(v)) is not a $T"))
end
# The canonical immutable form of a converted value, the form plans hold and confirmations bind: a vector becomes a
# tuple. `_materialize` gives a callback its own value of the declared type again.
_canonical(v::Vector) = Tuple(v)
_canonical(v) = v
_materialize(T::Type, x) =
    T isa Union ? (x === nothing ? nothing : _materialize(_non_nothing(T), x)) : T <: Vector ? T(collect(x)) : x
_values(c::Command, canon::AbstractDict)::Dict{Symbol,Any} =
    Dict{Symbol,Any}(a.name => _materialize(a.type, canon[a.name]) for a in c.args)
_arg_types(c::Command)::Tuple = Tuple((a.name, a.type) for a in sort!(collect(c.args); by=a -> a.name))

function _check_args(c::Command, kwargs)::Dict{Symbol,Any}
    given = Dict{Symbol,Any}(kwargs)
    extra = setdiff(keys(given), (a.name for a in c.args))
    isempty(extra) || throw(ArgError(:undeclared_keyword, join(sort!(string.(collect(extra))), ",")))
    missing_ = [a.name for a in c.args if !haskey(given, a.name)]
    isempty(missing_) || throw(ArgError(:missing_keyword, join(sort!(string.(missing_)), ",")))
    canon = Dict{Symbol,Any}()
    for a in c.args
        canon[a.name] = try
            _canonical(_convert(a.type, given[a.name]))
        catch e
            e isa InterruptException && rethrow()
            throw(ArgError(:bad_args, "$(a.name) must be $(a.type): $(_first_line(e))"))
        end
    end
    return canon
end

function _lookup(table::CommandTable, name::Symbol)::Command
    c = get(table, name, nothing)
    c === nothing && throw(ArgError(:unknown_command, string(name)))
    c.name === name || throw(ArgumentError("the table holds command :$(c.name) under the name :$name"))
    return c
end

function _plan_of(c::Command, sys, name::Symbol, canon::Dict{Symbol,Any})
    p = c.plan(sys, _values(c, canon))::CommandPlan
    p.command === name || throw(ArgumentError("the plan function of :$name returned a plan for :$(p.command)"))
    return p
end

"A confirmation binds the requested command, its arguments, its moves and its emits flag as they are now."
_same_plan(name::Symbol, c::Confirmation, plan::CommandPlan)::Bool = c.bound.command === name && c.bound === _bound(plan)

# The layer's own two commands, known by identity, not by name.
_is_layer_abort(c::Command) = c.execute isa _AbortExecute && !c.serialized
_is_layer_grant(c::Command) = c.execute === _grant_execute && !c.serialized

# What may run, checked before a confirmation is asked for (so nothing invites a confirmation of a command that cannot
# run) and again, for an unserialized command, immediately before it runs. A serialized command reads the latch once
# more after it has claimed the slot.
function _check_stopped(flags::StopLatch, c::Command, args::AbstractDict, plan::CommandPlan)::Nothing
    !c.serialized && plan.emits &&
        throw(ArgumentError(":$(c.name) is unserialized but its plan emits; register it serialized"))
    _test_point(:stop_read)                       # immediately before the latch is read
    flags.stopped[] || return nothing
    c.serialized && throw(Stopped(c.name))
    _is_layer_abort(c) && return nothing
    _is_layer_grant(c) && return (get(args, :on, nothing) === false ? nothing : throw(Stopped(c.name)))
    isempty(plan.moves) || throw(Stopped(c.name))
    return nothing
end
# An unserialized command whose plan moves is refused while the slot shows an `on_abort` outstanding: the abort's
# instrument action (stopping an actuator, say) could stop it, so it would stop a later movement. The layer's
# `:abort`, the grant turning off and reads are not affected.
function _check_on_abort(core::CommandCore, c::Command, args::AbstractDict, plan::CommandPlan)::Nothing
    isempty(plan.moves) && return nothing
    _is_layer_abort(c) && return nothing
    _is_layer_grant(c) && get(args, :on, nothing) === false && return nothing
    r = @atomic core.run
    r isa _Run && r.aborting > 0 && throw(AbortInFlight(c.name, r.name))
    return nothing
end

# An unserialized movement (its plan moves; not the layer's `:abort` or grant) whose run overlaps an `on_abort` of the
# instrument's, which may act on a whole actuator, is treated as reached by it. The movement reads the change counter
# `on_aborts` at admission, then checks the slot (`_check_on_abort`), with no yield between; at its end it reads the
# slot, then the counter. The `:abort` counts its `on_abort` in the slot and, in its `finally`, changes the counter,
# then uncounts. Which step covers which window: an `on_abort` counted before the movement's admission read is refused
# at the slot check; one still counted at the movement's end, while it runs or after a forced interrupt between the
# slot count and `counted =`, or in the `:abort`'s `finally` before the counter's change, left the slot counted for
# good, is seen by the slot read; and one uncounted before the movement's end changed the counter before its uncount,
# which preceded the end's slot read, so the counter read that follows sees it. A forced interrupt between the
# counter's change and the uncount leaves the slot counted, which fails closed. All of these are sequentially
# consistent atomics, so the argument holds on any thread; `run_command` also runs only on the body thread, in a task
# that does not move.
_watches_on_abort(c::Command, plan::CommandPlan) = !isempty(plan.moves) && !_is_layer_abort(c) && !_is_layer_grant(c)
_overlapped(core::CommandCore, begun::Int)::Bool =
    (r = @atomic core.run; r isa _Run && r.aborting > 0) || (@atomic core.on_aborts) != begun
function _refusing(f, core::CommandCore, name::Symbol)
    try
        f()
    catch e
        e isa InterruptException || _log!(core.events, :command_refused, "$name: $(_first_line(e))")
        rethrow()
    end
end

# ---------------------------------------------------------------- run_command

"""
    run_command(sys, name::Symbol; dry_run=false, confirmed=nothing, args...)

Run command `name` of the system's table: the one path every command of every instrument runs through. An
instrument adds its own behavior through hooks dispatched on its system type, [`after_execute`](@ref),
[`is_aborted`](@ref) and [`make_safe!`](@ref), and defines no method of `run_command` (the instrument's body, a later
part of this layer, refuses a system that does).

Before anything else, it refuses a call from inside the layer's own deferred steps (`make_safe!`, or a report of the
event log made in them) ([`ReentryRefused`](@ref), not logged).

`args` are exactly the command's declared arguments, each converted by [`convert_arg`](@ref) ([`ArgError`](@ref)
otherwise). Body thread only, dry runs included, checked next ([`OffThread`](@ref)): plan and confirm functions read
the instrument's state, so they never run beside a command on another thread. A handler on another thread hops to
the body thread first. [`command_core`](@ref) is called once, and that core is used throughout.

- `dry_run=true` returns the [`CommandPlan`](@ref), with `needs_confirmation` set, and does nothing else.
- Otherwise it refuses, logging `:command_refused`, in this order: an unserialized command whose plan emits
  (`ArgumentError`); while STOP is latched, everything but the layer's `:abort`, its grant turning off and reads
  ([`Stopped`](@ref)), so nothing asks for a confirmation of a command that cannot run; a confirm-class plan without
  `confirmed` ([`ConfirmationRequired`](@ref)); any `confirmed` that does not bind the plan as it is now
  ([`ConfirmationMismatch`](@ref)); a serialized command while another runs ([`CommandBusy`](@ref)); an unserialized
  command whose plan moves while the layer's `:abort` for the running command is counted ([`AbortInFlight`](@ref);
  [STOP, abort and the body thread](@ref) gives the span). An unserialized movement whose run overlaps an `on_abort`
  is treated as reached by it (see [`register_abort_command!`](@ref)).
- An unserialized command runs at once, beside any other, after the STOP rules and the `on_abort` check are made again
  inside its deferred region (one admitted just before STOP latched still runs, as a serialized one runs to its next
  checkpoint): its `execute` before anything is logged on its path (the layer's `:abort` arms its abort before even
  that), then one event, `:command_done`, `:command_aborted` (a movement an `on_abort` overlapped) or
  `:command_failed`. It never calls `make_safe!`: it cannot emit, and the command beside it may be lighting the
  sample.
- A serialized command claims the slot, in one atomic step that is also the busy check, and only then reads the STOP
  latch: set, it releases the slot and is refused `Stopped`; a STOP latched after that read finds it in the slot, and
  its next checkpoint stops it (a command admitted before STOP latched runs to that checkpoint). It logs
  `:command_start`, runs `execute`, classifies the result (an [`Aborted`](@ref) always counts, else
  [`is_aborted`](@ref)), then runs [`after_execute`](@ref), which cannot undo that classification: an aborted result
  is what `run_command` returns. Its end's ordering point, one atomic step, takes any abort that reached it and closes
  it to later ones. It runs [`make_safe!`](@ref) on any exception from these, interrupts included (first, before
  anything is classified or logged), on an aborted result, on a classifier that throws, and on an abort that reached
  it or a STOP latched before that point; a failure there is logged `:make_safe_failed` and latches STOP. That settles
  the end's cleanup: nothing after it (a report that fails, an interrupt delivered late) makes a new one. Then it logs
  one terminal event, `:command_aborted`, `:command_failed` or `:command_done` (after `:abort_ignored` when an abort
  it did not report reached it, saying whether the instrument was made safe), and releases the slot: it is free then,
  unless the layer's `:abort` for the command is still counted (see [STOP, abort and the body thread](@ref)), and the
  last of those frees it. So if a serialized command throws after its `execute` began and before its end settled its
  cleanup, `make_safe!` has run, or STOP is latched, and a terminal event is recorded where it can be.
- Interrupts are deferred from the claim to the release step, except inside `execute` and the hooks that classify or
  follow it. Where a deferred interrupt is delivered is stated once, in [Where an interrupt lands](@ref). One still
  pending as interrupts reopen for `execute` takes effect there, and `execute` never runs: the command fails, with its
  cleanup. Once the end has decided its cleanup, no new cleanup is made; the terminal event's kind still comes from
  classification (the layer classifies its own `Aborted`, and the instrument's `is_aborted` classifies anything else);
  an interrupt that escapes the classification of an exception records the command as failed. `make_safe!` runs with
  interrupts deferred. The host process must make Ctrl-C catchable (`Base.exit_on_sigint(false)`): a script that is
  not interactive exits on it by default, with no cleanup.
- The release step runs in a `finally` once the end has settled its cleanup, whatever the event log's reporting does.
  An interrupt that escapes into the layer (from `execute`, a hook, `make_safe!` or a report) is caught, saved and
  thrown to the caller after it; it is the only interrupt the layer is sure to give the caller. A forced interrupt (a
  Ctrl-C pressed repeatedly) fails closed, as [Forced interrupts](@ref) states.
- The event log is a record, not an interlock: a failure to write it is reported with `@error` and never stops a
  command, its abort or its `make_safe!`; the event stays in memory. The instrument's body, a later part of this
  layer, counts these failures in its heartbeat.
"""
function run_command(sys::AbstractSystem, name::Symbol; dry_run::Bool=false,
        confirmed::Union{Nothing,Confirmation}=nothing, kwargs...)
    _in_layer_step() && throw(ReentryRefused(name))   # before anything else: not from the layer's own steps
    _on_thread1("run_command")                    # dry runs too: nothing of the instrument's runs elsewhere
    core = command_core(sys)                      # once: this core is used throughout
    flags = core.flags
    c = _lookup(core.table, name)
    canon = _check_args(c, kwargs)
    p = _plan_of(c, sys, name, canon)
    types = _arg_types(c)
    if dry_run
        return CommandPlan(name, copy(canon), copy(p.moves), p.emits, c.confirm(sys, _values(c, canon))::Bool, types)
    end
    unconfirmed = CommandPlan(name, copy(canon), copy(p.moves), p.emits, false, types)
    _refusing(() -> _check_stopped(flags, c, canon, unconfirmed), core, name)    # before any confirmation
    plan = CommandPlan(name, copy(canon), copy(p.moves), p.emits, c.confirm(sys, _values(c, canon))::Bool, types)
    if confirmed !== nothing                      # every confirmed plan is bound, free ones too
        if !_same_plan(name, confirmed, plan)
            _log!(core.events, :command_refused, "$name: the confirmation does not match the plan now")
            throw(ConfirmationMismatch(name, confirmed.plan, plan))
        end
    elseif plan.needs_confirmation
        _log!(core.events, :command_refused, "$name: confirmation required")
        throw(ConfirmationRequired(name, plan))
    end
    who = confirmed === nothing ? "" : " confirmed by $(confirmed.by) at $(confirmed.at)"
    if !c.serialized
        _is_layer_abort(c) && return _run_layer_abort(sys, core, c, canon, who, plan)   # admission inside its region
        return _run_unserialized(sys, core, c, canon, who, plan)                         # admission inside its region
    end
    return _run_serialized(sys, core, c, canon, who)
end

"""
    _End()

What a serialized command's end has done, for the layer's own bookkeeping: `claimed` (it holds the slot),
`admitted` (it passed the STOP read, so its `execute` may have begun), `attempted` (`make_safe!` has been called),
`cleaned` (and it returned), `decided` (the end has settled its cleanup: none was needed, `make_safe!` returned, or
it did not and STOP is latched), `aborted` (the layer has classified what `execute` returned as aborted, which a later
abnormal end keeps) and `held`, an interrupt thrown synchronously by code the end called, rethrown once the end is
done.
"""
mutable struct _End
    claimed::Bool
    admitted::Bool
    attempted::Bool
    cleaned::Bool
    decided::Bool
    aborted::Bool
    held::Union{Nothing,InterruptException}
end
_End() = _End(false, false, false, false, false, false, nothing)
_hold!(st::_End, e::InterruptException) = (st.held === nothing && (st.held = e); nothing)
_cleanup_text(st::_End) = st.cleaned ? "made safe" : "make_safe! failed; STOP latched"

# Instrument code a serialized command calls (execute, after_execute, is_aborted) runs with interrupts enabled; the
# layer's own steps around it, make_safe! included, run with them deferred.
_interruptible(f) = _layer_step(() -> Base.reenable_sigint(f), false)

# Whether the calling task is inside the layer's own deferred steps and outside an interruptible region in them (an
# `execute`, the hooks that classify or follow it, `on_abort`): a per-task flag in task-local storage that `_deferred`
# sets and `_interruptible` clears for its body. `run_command` refuses there, so no command runs with the layer's
# deferral still in force (a reporter's or `make_safe!`'s call, say). Julia keeps the interrupt deferral per task, and a
# task spawned from inside those steps inherits neither the deferral nor this flag: a command it runs is an ordinary one.
const _LAYER_STEP = :MicroscopeControl_Agent_layer_step
_in_layer_step()::Bool = get(task_local_storage(), _LAYER_STEP, false)::Bool
function _layer_step(f, inside::Bool)
    tls = task_local_storage()
    was = get(tls, _LAYER_STEP, false)
    try
        _mark_layer_step!(tls, inside)            # inside the try whose finally restores it
        return f()
    finally
        tls[_LAYER_STEP] = was
    end
end
# The flag's write, with the test point after it: every entry write of the flag goes through here (the `finally`
# restores it directly), inside the `try` whose `finally` restores it, and the tests' forced interrupt at the point
# finds the write made.
_mark_layer_step!(tls, inside::Bool) = (tls[_LAYER_STEP] = inside; _test_point(:flag_set); nothing)

# `f` with interrupts deferred. One that arrives meanwhile stays pending until a reopening inside `f`
# (`_interruptible`), where `f` may catch it, or until `f` exits, a throw included, where the caller's `catch` sees
# it; at a yield inside `f`, another task may receive it first. `Base.disable_sigint` leaves an exceptional exit to
# the handler that catches it, which delivers a pending interrupt as it is entered, past that handler. It relies on
# two Base internals, `Base.sigatomic_begin` and `Base.sigatomic_end` (unchanged from Julia 1.11 to 1.13); the child
# process's check of an `Aborted` interrupted in `make_safe!` (test/agent_sigint_child.jl) fails if their behavior
# changes at a Julia upgrade.
function _deferred(f)
    Base.sigatomic_begin()
    try
        return _layer_step(f, true)
    finally
        Base.sigatomic_end()
    end
end

"""
    _test_point(step::Symbol)

A point in the layer's own steps where another thread could act, or where a forced interrupt (Julia's repeated Ctrl-C,
which passes the deferral) could land: `:claimed` (after admission's claim, before its STOP read), `:cleanup` (before
an end calls `make_safe!`), `:latch` (after a `make_safe!` threw, before STOP is latched), `:decided` (after a normal
end decided its cleanup, before its terminal event), `:release` (before the release step), `:counted` (after the
layer's `:abort` counted its `on_abort` in the slot), `:returned` (after `on_abort` returned, before the layer reads
what it returned), `:abort_caught` (as the `:abort`'s `catch` is entered), `:abort_admitted` (inside the function that
makes the `:abort`'s final admission check, after the check), `:stop_read` (in `_check_stopped`, immediately before it
reads the STOP latch), `:admitted` (after an unserialized command's final admission checks), `:arguments` (before its
arguments are prepared), `:moved` (after its `execute` ended, before its overlap decision and terminal record) and
`:flag_set` (inside the function that writes the per-task flag [`ReentryRefused`](@ref) reads, after the write). A
no-op, inlined away; the tests redefine it to act there.
"""
@inline _test_point(::Symbol) = nothing

# The release, in the `finally` of the region that holds the claim; the slot is held until its last step. A command
# whose `execute` may have begun and whose end did not settle its cleanup (a forced interrupt cut it short) latches
# STOP first, so the layer refuses every serialized command until a person clears it, and the record says whether
# make_safe! was left unreturned. A claim never admitted is first closed to further aborts, and its mark read: an abort that reached it was
# acknowledged (`request_abort!` returned its name), so the layer owes it. If STOP refused the claim, that is recorded;
# if not (a forced interrupt cut admission short), STOP is latched and recorded. Then the slot is freed, or left to the
# last `on_abort` still running for this command.
function _release!(core::CommandCore, st::_End, name::Symbol)::Nothing
    _test_point(:release)
    if st.admitted
        if !st.decided
            core.flags.stopped[] = true
            st.attempted && !st.cleaned ?
                _note!(core, st, :make_safe_failed, "$name: make_safe! did not return; STOP latched") :
                _note!(core, st, :stop_latched, "$name: its end was cut short before it settled its cleanup; STOP latched")
        end
    else
        seen, _ = @atomic core.run _ending nothing
        if seen isa _Run && seen.abort
            if core.flags.stopped[]
                _note!(core, st, :abort_ignored, "an abort reached :$name, which STOP refused before it ran")
            else
                core.flags.stopped[] = true
                _note!(core, st, :stop_latched, "an abort reached :$name, whose admission was cut short; STOP latched")
            end
        end
    end
    @atomic core.run _freed nothing
    return nothing
end

# Interrupts are deferred from the claim to the release step, except inside the instrument's execute and hooks. Where
# a deferred one is delivered: the API page's "Where an interrupt lands". One still pending as interrupts reopen for
# `execute` takes effect there, so `execute` never runs and the command fails, with its cleanup. Once the end has
# decided its cleanup, no new cleanup is made.
_run_serialized(sys, core::CommandCore, c::Command, canon::Dict{Symbol,Any}, who::String) =
    _deferred(() -> _serialized!(sys, core, c, canon, who, _End()))

function _serialized!(sys, core::CommandCore, c::Command, canon::Dict{Symbol,Any}, who::String, st::_End)
    name, flags = c.name, core.flags
    thrown = nothing
    out = try
        # Admission: claim, then check. Claim the slot (one atomic step that is also the busy check), then read the
        # STOP latch. A STOP latched before that read refuses the command; one latched after it finds the command in
        # the slot, and its checkpoints see the latch. No instrument code runs from the busy check to here. The claim is
        # taken inside the region whose `finally` releases it.
        seen, claimed = @atomicreplace core.run nothing => _Run(name)
        st.claimed = claimed
        if !claimed
            _log!(core.events, :command_refused, "$name: busy running :$(seen.name)")
            throw(CommandBusy(name, seen.name))
        end
        _test_point(:claimed)
        if flags.stopped[]
            _log!(core.events, :command_refused, "$name: $(_first_line(Stopped(name)))")
            throw(Stopped(name))
        end
        st.admitted = true
        args = _values(c, canon)
        _log!(core.events, :command_start, string(name, " ", canon, who))
        result = _interruptible(() -> c.execute(sys, args))
        returned_abort = _is_abort(sys, result)   # before after_execute, which cannot undo it
        st.aborted = returned_abort
        shown = _interruptible(() -> after_execute(sys, c, args, result))
        aborted = returned_abort || _is_abort(sys, shown)
        # The end's ordering point: one atomic step takes any abort that reached the command and closes the slot to
        # further aborts. An abort before it is honored here; one after it finds the command ended.
        fin, _ = @atomic core.run _ending nothing
        pending = fin.abort || flags.stopped[]
        if aborted || pending
            _test_point(:cleanup)
            _make_safe!(sys, core, c, st)
        end
        st.decided = true                         # the end's decision: nothing after it makes a new cleanup
        _test_point(:decided)
        pending && !aborted &&
            _note!(core, st, :abort_ignored, "pending at the end of :$name; $(_cleanup_text(st))")
        _note!(core, st, aborted ? :command_aborted : :command_done, string(name))
        returned_abort ? result : shown           # an aborted result is returned, whatever after_execute returns
    catch e
        thrown = e
        st.admitted && _abnormal_end!(sys, core, c, e, st)
        rethrow()
    finally
        st.claimed && _release!(core, st, name)  # after the cleanup step, whatever the reporting did
        st.held === nothing || st.held === thrown || throw(st.held)  # an interrupt held while reporting, release too
    end
    return out
end

# A result's or an exception's classification. An `Aborted` always counts, whatever the instrument's `is_aborted`
# says, and the layer recognizes it itself, with interrupts deferred; only anything else goes to the instrument's
# `is_aborted`, with interrupts enabled. Call it only inside a deferral (`_deferred`): outside one, `reenable_sigint`
# throws "sigatomic_end called in non-sigatomic region".
_is_abort(sys, x)::Bool = x isa Aborted || _interruptible(() -> is_aborted(sys, x)::Bool)

# Log an event the layer adds at a command's end. It never throws: an interrupt thrown there (by a logger) is held.
function _note!(core::CommandCore, st::_End, kind::Symbol, message::AbstractString)::Nothing
    try
        _log!(core.events, kind, message)
    catch e
        e isa InterruptException && _hold!(st, e)
    end
    return nothing
end

# The abnormal end of a serialized command that threw `e` before its end settled its cleanup, with interrupts
# deferred. A `make_safe!` that was called and did not return (it threw, or an interrupt cut it or its failure handling
# short) latches STOP before anything else, and that is recorded; it is not called again. Then the ordering point, and
# a `make_safe!` not yet called is called. Then the terminal event. Every step is tried; an interrupt one throws is
# held.
function _abnormal_end!(sys, core::CommandCore, c::Command, e, st::_End)::Nothing
    e isa InterruptException && _hold!(st, e)
    st.decided && return nothing                  # settled before the throw: nothing after the decision cleans again
    if st.attempted && !st.cleaned                # a make_safe! that did not return: STOP first, recorded, no retry
        core.flags.stopped[] = true
        _note!(core, st, :make_safe_failed, "$(c.name): make_safe! did not return; STOP latched")
    end
    @atomic core.run _ending nothing              # whatever reached it, the end makes it safe
    if !st.attempted
        _test_point(:cleanup)
        _make_safe!(sys, core, c, st)
    end
    st.decided = true
    aborted, note = st.aborted, ""                # a result already classified aborted stays aborted
    if !aborted
        try
            aborted = _is_abort(sys, e)
        catch e2
            if e2 isa InterruptException
                _hold!(st, e2)
                note = " (interrupted while classifying)"
            else
                note = " (is_aborted threw: $(_first_line(e2, st)))"
            end
        end
    end
    message = !aborted ? string(c.name, ": ", _describe(e, st), note) :
              st.aborted ? string(c.name, ": its result was aborted; then ", _describe(e, st)) : string(c.name)
    _note!(core, st, aborted ? :command_aborted : :command_failed, message)
    return nothing
end

# An unserialized command (not the layer's `:abort`), with interrupts deferred but in its `execute`, from its final
# admission checks to its one terminal record: an admitted command always leaves its record. An interrupt that arrives
# meanwhile is deferred; the API page's "Where an interrupt lands" says where it is delivered. A movement whose run
# overlapped an `on_abort` (see `_watches_on_abort`) is treated as reached by it: whatever its `execute` returned, it
# ends `Aborted`, recorded `:command_aborted`; one whose `execute` threw keeps its failure record, with the overlap
# noted.
function _run_unserialized(sys, core::CommandCore, c::Command, canon::Dict{Symbol,Any}, who::String, plan::CommandPlan)
    st = _End()
    return _deferred() do
        # admission: STOP, then the read of the on_abort change counter and the slot check, with no yield between
        _refusing(() -> _check_stopped(core.flags, c, canon, plan), core, c.name)
        watch = _watches_on_abort(c, plan)
        begun = @atomic core.on_aborts
        _refusing(() -> _check_on_abort(core, c, canon, plan), core, c.name)
        _test_point(:admitted)
        result = try
            _test_point(:arguments)
            args = _values(c, canon)                 # inside the try: a failure here is recorded
            _interruptible(() -> c.execute(sys, args))   # first: nothing on this path logs before it
        catch e
            _test_point(:moved)
            note = watch && _overlapped(core, begun) ? " (an abort's on_abort was counted while it moved)" : ""
            _note!(core, st, :command_failed, string(c.name, " ", canon, who, ": ", _describe(e, st), note))
            st.held === nothing || throw(st.held)
            rethrow()
        end
        _test_point(:moved)
        if watch && _overlapped(core, begun)
            _note!(core, st, :command_aborted, string(c.name, " ", canon, who,
                ": an abort's on_abort was counted (begun, or about to begin) while it moved, so it may have been stopped"))
            st.held === nothing || throw(st.held)
            throw(Aborted())
        end
        _note!(core, st, :command_done, string(c.name, " ", canon, who))
        st.held === nothing || throw(st.held)
        result
    end
end
_reached_text(r) = r === nothing ? "none" : r.ending ? "arrived after :$(r.name) ended" : string(r.name)

# The `:abort`'s final admission check (it passes STOP). The tests guard it at the STOP read itself (the `:stop_read`
# point in `_check_stopped`, where the child process sends a real SIGINT on this call); `:abort_admitted` serves the
# parent test that stands in for that where the child process cannot run.
function _admit_abort(core::CommandCore, c::Command, canon::Dict{Symbol,Any}, plan::CommandPlan)::Nothing
    _refusing(() -> _check_stopped(core.flags, c, canon, plan), core, c.name)
    _test_point(:abort_admitted)
    return nothing
end

# The layer's `:abort`, with interrupts deferred, from its final admission check on, but in `on_abort`, so an admitted
# `:abort` always records its arrival. An interrupt that arrives meanwhile is deferred; the API page's "Where an
# interrupt lands" says where it is delivered. One atomic step marks the command running and, when the instrument
# supplied an `on_abort` (any, even one that does nothing), counts this call's against its slot, inside the region
# whose `finally` changes the counter `on_aborts` and then uncounts it (see `_watches_on_abort`). With the keyword
# left out (`_no_abort_action`) nothing is counted. The arrival is recorded; `on_abort` runs only for a command the
# step reached. From its call until the layer has read that it returned `nothing`, its action is outstanding: the
# layer cannot know that an `on_abort` that throws, returns anything else (a task, say), or whose return an interrupt
# kept the layer from reading, has finished its action, so the `finally` latches STOP before anything formats the
# failure, then records why, before the uncount. A failure is recorded before the uncount, so the slot stays held
# while it is reported; a success is recorded after it, so a slow success report cannot hold the slot. An interrupt a
# report throws is caught, saved and thrown to the caller. What the step reached is what it returns, as
# `request_abort!` does.
function _run_layer_abort(sys, core::CommandCore, c::Command, canon::Dict{Symbol,Any}, who::String, plan::CommandPlan)
    st = _End()
    on_abort = (c.execute::_AbortExecute).on_abort
    step = on_abort === _no_abort_action ? _armed : _armed_counted
    return _deferred() do
        _admit_abort(core, c, canon, plan)
        found, counted, outstanding, back, threw, thrown = nothing, false, false, nothing, false, nothing
        try
            found, _ = @atomic core.run step nothing
            counted = step === _armed_counted && _running(found)
            _test_point(:counted)
            _note!(core, st, :abort_requested, _reached_text(found))
            if counted
                # outstanding from inside the call, as its last step before on_abort: an interrupt delivered as
                # interrupts reopen leaves it unmarked
                back = _interruptible(() -> (outstanding = true; on_abort(sys)))
                _test_point(:returned)
                back === nothing && (outstanding = false)
            end
        catch e
            _test_point(:abort_caught)
            threw, thrown = true, e
            outstanding || _note!(core, st, :command_failed, string(c.name, ": ", _describe(e, st)))
            rethrow()
        finally
            if outstanding                        # its action may outlive it: STOP first, then the record of why
                core.flags.stopped[] = true
                why = threw && !(thrown isa InterruptException) ? "threw: $(_first_line(thrown, st))" :
                      !threw && back !== nothing ? "returned a $(typeof(back)), not nothing (end on_abort with `nothing`)" :
                      "was interrupted before the layer saw it return `nothing`"
                _note!(core, st, :command_failed, "$(c.name): on_abort $why, so its action may not be done; STOP latched")
            end
            if counted
                @atomic core.on_aborts += 1       # before the uncount: see _watches_on_abort
                @atomic core.run _uncounted nothing
            end
            threw && st.held !== nothing && throw(st.held)   # an interrupt held while reporting the failure
        end
        outstanding || _note!(core, st, :command_done, string(c.name, " ", canon, who))   # after the uncount
        st.held === nothing || throw(st.held)
        _running(found) ? found.name : nothing
    end
end

# `make_safe!(sys)`, guarded, called with interrupts deferred. The attempt is marked first, so an end that finds it
# did not return knows. It settles the cleanup only by returning `nothing`. A throw, an interrupt included, or any
# other return (a pending task, say) latches STOP first, so nothing that moves or emits starts until a person clears
# it, and is logged `:make_safe_failed`; an interrupt is held for the end to rethrow, and no error replaces the
# command's own end.
function _make_safe!(sys, core::CommandCore, c::Command, st::_End)::Nothing
    st.attempted = true
    back = try
        make_safe!(sys)
    catch e
        _test_point(:latch)
        core.flags.stopped[] = true
        e isa InterruptException && _hold!(st, e)
        _note!(core, st, :make_safe_failed, string(c.name, ": ", _first_line(e, st), "; STOP latched"))
        return nothing
    end
    if back === nothing
        st.cleaned = true
    else
        core.flags.stopped[] = true               # before the return is formatted
        _note!(core, st, :make_safe_failed, "$(c.name): make_safe! returned a $(typeof(back)), not nothing; STOP latched")
    end
    return nothing
end

# ---------------------------------------------------------------- abort

"Arm the abort of the serialized command in the slot, in one atomic step: what the slot held."
function _arm_abort!(core::CommandCore)::Union{Nothing,_Run}
    found, _ = @atomic core.run _armed nothing
    return found
end

"""
    request_abort!(sys) -> Union{Nothing,Symbol}

Ask the serialized command running to stop at its next [`check_abort`](@ref), in one atomic step on the slot: the
name of the command the abort reached, or `nothing` when none was running or the one running had already reached
its end (its end has decided whether to make the instrument safe). An abort sent while nothing runs reaches nothing,
and is never left for a later command. From any thread: no log, no lock.
"""
request_abort!(sys::AbstractSystem)::Union{Nothing,Symbol} =
    (r = _arm_abort!(command_core(sys)); _running(r) ? r.name : nothing)

"""
    check_abort(sys) -> nothing

A command's checkpoint: throws [`Aborted`](@ref) when an abort reached the command running or STOP is latched. From
any thread (two atomic reads).
"""
function check_abort(sys::AbstractSystem)::Nothing
    core = command_core(sys)
    r = @atomic core.run
    (core.flags.stopped[] || (r !== nothing && r.abort)) && throw(Aborted())
    return nothing
end

# ---------------------------------------------------------------- the layer's own commands

"The execute of the layer's `:abort`, which `run_command` knows by this type: the abort is already armed and counted; `on_abort(sys)`."
struct _AbortExecute <: Function
    on_abort::Function
end
_no_abort_action(sys) = nothing

"""
    register_abort_command!(table; [on_abort], doc=...) -> Command

Register the layer's `:abort`: no arguments, free and unserialized, so it runs beside the command it aborts and
while STOP is latched. [`run_command`](@ref) arms the abort itself, as [`request_abort!`](@ref) does, in one atomic
step before `on_abort(sys)` runs and before anything is logged; it then logs `:abort_requested`, naming the command
the abort reached (`none` when nothing ran, or that it arrived after the command running had ended), and returns
that name, or `nothing`, as `request_abort!` does.

`on_abort(sys)`, an instrument's optional extra action (stopping an actuator, say), runs only for a command the abort
reached, never for an empty slot or a command that has reached its end. While the `:abort` is counted ([STOP, abort
and the body thread](@ref) gives the span), that command's slot is not freed to another command, and an unserialized
command whose plan moves is refused [`AbortInFlight`](@ref) (or [`Stopped`](@ref), checked first, while STOP is
latched). It may act on a whole actuator (a stage stop stops every motion of that stage), and the layer cannot know
which, so an unserialized movement already running when an `on_abort` is counted is treated as reached by it: whatever
its `execute` returns, it is recorded `:command_aborted`, saying an abort's `on_abort` was counted while it moved, and
[`run_command`](@ref) throws [`Aborted`](@ref) for it, or a Ctrl-C that arrived while its end ran ([Where an interrupt
lands](@ref)); one whose `execute` throws keeps its failure record, with that noted. Such a movement's `execute`
returns only when its motion has ended (see [`Command`](@ref)). Leave the keyword out for no extra action: then the
`:abort` counts nothing, refuses nothing and overlaps nothing. Supplying any `on_abort`, even one that does nothing,
selects the counted path, so a movement it overlaps is treated as reached by it. So `on_abort` returns only when its
action has completed, or can no longer affect a later command, and returns `nothing`; it must return promptly, since a
blocking one keeps every serialized command refused. The layer cannot know that an `on_abort` that throws (an
acknowledgement that timed out, say), or returns anything else (a `Task` still running), has finished its action:
either latches STOP, and is logged. End it with `nothing` even when the driver call returns a value (a stage's
`stopmotion` may return its status), or every abort latches STOP:

    register_abort_command!(table; on_abort = sys -> (stopmotion(sys.stage); nothing))

`on_abort` calls the instrument's drivers directly, never [`run_command`](@ref).

Under STOP only this command, the grant turning off and unserialized reads run (every serialized command is refused
[`Stopped`](@ref)), and only this registration makes this command: [`register_command!`](@ref) refuses the name.
"""
function register_abort_command!(table::CommandTable; on_abort::Function=_no_abort_action,
        doc::AbstractString="Abort the running command at its next checkpoint. Always free, never refused.")::Command
    return table[:abort] = Command(; name=:abort, doc, confirm=false,
        plan=(sys, a) -> CommandPlan(; command=:abort, moves=["abort the running command at its next checkpoint"]),
        execute=_AbortExecute(on_abort), serialized=false)
end

_grant_plan(sys, a) = CommandPlan(; command=:agent_may_act,
    moves=[a[:on] ? "the agent may submit its act list" : "agent submits refused; a running agent job is aborted"])
_grant_execute(sys, a) = _set_may_act!(sys, a[:on]::Bool)
# The grant is held by the instrument's body, which this part of the layer does not define yet: no body holds any
# system, so the grant command refuses in both directions.
_set_may_act!(sys, on::Bool) = error("no body holds this system")

"""
    register_grant_command!(table) -> Command

Register `:agent_may_act(on::Bool)`, the operator's grant of the agent's act list: confirm-class to turn it on, free
to turn it off, and unserialized, so a revoke never waits behind a running command and runs while STOP is latched
(turning it on is refused then). Only this registration makes it: [`register_command!`](@ref) refuses the name. The
grant itself is held by the instrument's body; for a system no body holds, the command throws.
"""
function register_grant_command!(table::CommandTable)::Command
    return table[:agent_may_act] = Command(; name=:agent_may_act, args=(CommandArg(:on, Bool, "true grants, false revokes"),),
        doc="Grant (confirm-class) or revoke (free) the agent's submits of its act list. Off at every boot, never persisted.",
        confirm=(sys, a) -> a[:on] === true, confirm_rule="on=true", plan=_grant_plan, execute=_grant_execute,
        serialized=false)
end
