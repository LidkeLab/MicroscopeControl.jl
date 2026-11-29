# Commands: plans, confirmations, the table, the exceptions, the abort flags and STOP latch, the system contract and
# its hooks, the closed set of argument types, and run_command, the one path every command runs through.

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
    CommandPlan(; command, args=Dict{Symbol,Any}(), moves=String[], emits=false, needs_confirmation=false)

What a command would do, made by its `plan` function without touching hardware. `moves` are human-readable lines of
what changes; `emits` says whether light leaves the instrument, in the instrument's own judgment (the layer reads
light only from this flag and infers nothing from device types, powers or names).

A plan function returns `CommandPlan(; command=<its own name>, moves, emits)`. [`run_command`](@ref) then makes the
plan it shows and binds from that: `command` and `args` from the request, each argument in its canonical immutable
form (a scalar, a tuple for a `Tuple` or `Vector`, or `nothing`), `needs_confirmation` from the command's confirm
rule. A plan function that names another command is refused.

A [`Confirmation`](@ref) binds the plan it was given, so `moves` may quote the state a command starts from (a stage
position), which makes a confirmation stale once that state changes, but never a measured or time-varying value:
no confirmation of such a plan could ever match.
"""
struct CommandPlan
    command::Symbol
    args::Dict{Symbol,Any}
    moves::Vector{String}
    emits::Bool
    needs_confirmation::Bool
end
CommandPlan(; command::Symbol, args::AbstractDict=Dict{Symbol,Any}(), moves::AbstractVector=String[],
        emits::Bool=false, needs_confirmation::Bool=false) =
    CommandPlan(command, Dict{Symbol,Any}(args), String[string(m) for m in moves], emits, needs_confirmation)

# The immutable form a confirmation binds: the command, its arguments (sorted by name, each frozen into tuples) as
# (name, value) tuples, its moves and its emits flag. Two of them are the same binding exactly when they are `===`: the same types
# and values at every level, so `true` is not `1`, nor `1` `1.0`, nor `0.0` `-0.0`.
struct _Bound
    command::Symbol
    args::Tuple
    moves::Tuple
    emits::Bool
end
_freeze(v::Union{Tuple,AbstractVector}) = Tuple(_freeze(x) for x in v)
_freeze(v) = v
_frozen_args(args::AbstractDict)::Tuple = Tuple((k, _freeze(args[k])) for k in sort!(collect(keys(args))))
_bound(p::CommandPlan) = _Bound(p.command, _frozen_args(p.args), Tuple(p.moves), p.emits)
"A copy of `p` for display: its own dictionary and moves, the argument values frozen."
_snapshot(p::CommandPlan) = CommandPlan(p.command, Dict{Symbol,Any}(k => _freeze(v) for (k, v) in p.args),
    copy(p.moves), p.emits, p.needs_confirmation)

"""
    Confirmation(by, plan)
    Confirmation(by, at, plan)
    Confirmation(; by, plan)

A person's confirmation of one plan: who (`by`), when (`at`, now unless given) and a copy of the
[`CommandPlan`](@ref) they were shown, from a dry run. Every constructor copies: the confirmation binds an immutable
form of the plan taken when it was made, independent of the plan passed in and of `c.plan` (a copy for display), so
changing either changes nothing. Pass it as `run_command(sys, name; confirmed=c, args...)`: the command runs only if
the plan made now names the same command, with the same arguments (the same types and values, at every level),
moves and emits flag ([`ConfirmationMismatch`](@ref) otherwise), for confirm-class and free commands alike.

A confirmation can be passed again while the plan stays the same, and `at` is a record, never checked: a caller that
must confirm once per run builds one per run.
"""
struct Confirmation
    by::String
    at::DateTime
    plan::CommandPlan
    bound::_Bound
    Confirmation(by::AbstractString, at::DateTime, plan::CommandPlan) = new(String(by), at, _snapshot(plan), _bound(plan))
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

"""
    Command(; name, args=CommandArg[], doc, confirm, confirm_rule=nothing, plan, execute, serialized=true)

One command of an instrument.

- `confirm`: `true` (confirm-class: it runs only with a person's [`Confirmation`](@ref)), `false` (free), or a
  function `(sys, args) -> Bool`, which then needs `confirm_rule`, the condition in words.
- `plan(sys, args)` returns the [`CommandPlan`](@ref), naming this command. It is pure: no device I/O, and it never
  yields.
- `confirm` and `plan` run at every call, dry runs included, on the body thread: they must have no side effects.
- `execute(sys, args)` does the work and returns its result. A long command calls [`check_abort`](@ref) at its
  checkpoints, and immediately before every step that turns light on. What it returns passes through
  [`after_execute`](@ref).
- `serialized=false` only for what must run while another command runs (an abort, the grant, a read). It runs past
  the one-command rule, so its plan may never emit.

Each `args` entry's type must be one of the closed set [`CommandArg`](@ref) lists, and no argument may be named
`dry_run` or `confirmed`: every constructor refuses otherwise (`ArgumentError`). Usually made by
[`register_command!`](@ref).
"""
struct Command
    name::Symbol
    args::Vector{CommandArg}
    doc::String
    confirm::Function
    confirm_rule::String
    plan::Function
    execute::Function
    serialized::Bool
    function Command(name::Symbol, args::Vector{CommandArg}, doc::String, confirm::Function, confirm_rule::String,
            plan::Function, execute::Function, serialized::Bool)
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
function Command(; name::Symbol, args::AbstractVector{CommandArg}=CommandArg[], doc::AbstractString,
        confirm::Union{Bool,Function}, confirm_rule::Union{Nothing,AbstractString}=nothing,
        plan::Function, execute::Function, serialized::Bool=true)
    if confirm isa Bool
        c = confirm
        rule, f = (c ? "always" : "never"), ((sys, a) -> c)
    else
        confirm_rule === nothing && throw(ArgumentError("command :$name: a conditional confirm needs confirm_rule text"))
        rule, f = String(confirm_rule), confirm
    end
    return Command(name, collect(CommandArg, args), String(doc), f, rule, plan, execute, serialized)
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
[`Command`](@ref)'s keyword constructor, which refuses an argument type outside the closed set.
"""
function register_command!(table::CommandTable, name::Symbol, args::Vector{CommandArg}, doc::AbstractString,
        confirm::Union{Bool,Function}, plan::Function, execute::Function;
        confirm_rule::Union{Nothing,AbstractString}=nothing, serialized::Bool=true)::Command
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
confirmation's copy of what was shown) is for another command or other arguments, or its moves or emits flag
changed since it was confirmed.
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
    Aborted()

Thrown by [`check_abort`](@ref) at a command's checkpoint when an abort was requested or STOP is latched, and by an
[`after_execute`](@ref) method for an abort that arrived after the last checkpoint. The layer's
[`run_command`](@ref) then runs [`make_safe!`](@ref) and logs `:command_aborted`.
"""
struct Aborted <: Exception end

"""
    Stopped(command)

`command` refused because STOP is latched; a person clears the latch. While it holds, no serialized command starts,
and of the unserialized ones only `:abort`, the grant turning off and reads (plans with no moves) run.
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
    else
        print(io, "the plan of :$(e.command) changed since it was confirmed; now: ", join(e.planned.moves, "; "),
            e.planned.emits ? " [emits]" : "")
    end
end
Base.showerror(io::IO, e::CommandBusy) = print(io, "command :$(e.command) refused: busy running :$(e.running)")
Base.showerror(io::IO, ::Aborted) = print(io, "aborted")
Base.showerror(io::IO, e::Stopped) = print(io, "command :$(e.command) refused: STOP is latched; a person clears it with clear_stop!")
Base.showerror(io::IO, e::OffThread) = print(io, e.what, " runs only on thread 1, the body's thread; use on_body_thread")
Base.showerror(io::IO, e::ArgError) = print(io, e.kind, ": ", e.detail)
Base.showerror(io::IO, e::ConfirmRefused) = print(io, "proposal #$(e.id) not confirmed: ", e.why)
Base.showerror(io::IO, e::ChatRefused) = print(io, "chat refused (", e.reason, "): ", e.detail)

_first_line(e) = first(split(sprint(showerror, e), '\n'))

# ---------------------------------------------------------------- the thread rule

"True in a task that is on thread 1 and cannot leave it: the main task, an `@async` task, a `Timer`'s callback."
_on_body_thread()::Bool = Threads.threadid() == 1 && current_task().sticky
_on_thread1(what::String) = (_on_body_thread() || throw(OffThread(what)); nothing)

# ---------------------------------------------------------------- abort flags, the command core

"""
    AbortFlags()

The two flags an abort and STOP act through, each an atomic, safe from any thread, held by every
[`CommandCore`](@ref). `abort`: the running command stops at its next [`check_abort`](@ref) ([`request_abort!`](@ref)
sets it; the command's end clears it). `stopped`: STOP is latched; no serialized command starts and `check_abort`
throws until a person clears it.
"""
struct AbortFlags
    abort::Threads.Atomic{Bool}
    stopped::Threads.Atomic{Bool}
end
AbortFlags() = AbortFlags(Threads.Atomic{Bool}(false), Threads.Atomic{Bool}(false))

"""
    CommandCore(; table, events=EventLog())

What every system holds, for [`run_command`](@ref): its [`CommandTable`](@ref), its [`EventLog`](@ref), the abort
and STOP flags, and the name of the serialized command running (`running`, or `nothing`). The system implements
[`command_core`](@ref) to return it.
"""
mutable struct CommandCore
    const table::CommandTable
    const events::EventLog
    const flags::AbortFlags
    running::Union{Nothing,Symbol}
end
CommandCore(; table::CommandTable, events::EventLog=EventLog()) = CommandCore(table, events, AbortFlags(), nothing)

# ---------------------------------------------------------------- the system contract

"""
    command_core(sys) -> CommandCore

The [`CommandCore`](@ref) a system holds. Required: every system implements it,
`MicroscopeControl.Agent.command_core(s::MySystem) = s.core`. The fallback throws.
"""
command_core(sys::AbstractSystem) =
    error("command_core not implemented for $(typeof(sys)): a system holds a CommandCore and implements " *
          "MicroscopeControl.Agent.command_core(s::$(nameof(typeof(sys)))) = <its CommandCore>")

_abort_flags(sys::AbstractSystem)::AbortFlags = command_core(sys).flags

"""
    command_table(sys) -> CommandTable

The system's commands: its [`CommandCore`](@ref)'s table.
"""
command_table(sys::AbstractSystem)::CommandTable = command_core(sys).table

"""
    event_log(sys) -> EventLog

The system's event log: its [`CommandCore`](@ref)'s.
"""
event_log(sys::AbstractSystem)::EventLog = command_core(sys).events

"""
    running_command(sys) -> Union{Nothing,Symbol}

The serialized command running, or `nothing`: its [`CommandCore`](@ref)'s.
"""
running_command(sys::AbstractSystem)::Union{Nothing,Symbol} = command_core(sys).running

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
command still holds the slot. It returns the result (the default does nothing else), or throws: throwing
[`Aborted`](@ref) reports an abort that arrived after the command's last checkpoint (stop what the command left
running first, such as a focusing phase), and any throw ends the command abnormally, so [`make_safe!`](@ref) runs.
"""
after_execute(sys::AbstractSystem, c, args, result) = result     # untyped but for sys: no method of yours is ambiguous

"""
    is_aborted(sys, x) -> Bool

Whether a command's result or exception `x` means it was aborted. Default: `x isa Aborted`; a system whose commands
report an abort by a result value adds a method. The layer calls it once per end, inside a guard: one that throws, or
returns something other than a `Bool`, makes the end abnormal (on a result) or a failure (on an exception).
"""
is_aborted(sys::AbstractSystem, x)::Bool = x isa Aborted

"""
    make_safe!(sys)

Make sure no light leaves the instrument. Required: the fallback throws. [`run_command`](@ref) calls it on the body
thread first, before anything is classified or logged, whenever a serialized command ends abnormally: any exception
from `execute` or [`after_execute`](@ref) (an abort, or a failure such as a camera timeout after a light came on), a
result [`is_aborted`](@ref) reports, or an `is_aborted` that throws. A throw from it is logged
`:make_safe_failed`, so a method that makes several devices safe tries every one and then throws one error naming the
failures. The instrument's body also calls it at every close and failed boot, and from any thread at STOP. It must
work in any state (before `initialize`, after `shutdown`, during a command). Called off the body thread, it acts
through a channel no command holds across a yield or a blocking call (a shutter line of its own, a separate device
handle), logs nothing, is idempotent and safe to run beside itself, and returns promptly.
"""
make_safe!(sys::AbstractSystem) = error("make_safe! not implemented for $(typeof(sys))")

# ---------------------------------------------------------------- arguments

"""
    convert_arg(::Type{T}, v) -> T

Convert a given argument value `v` to a declared argument type `T`, one of the closed set [`CommandArg`](@ref)
lists, by a closed rule: a `Bool` from a `Bool` only; an `Int` from an integer that is not a `Bool`; a `Float64`
from a `Float64`, or from an `Int` it holds exactly; a `String` from any string; a `Symbol` from a `Symbol`; a
`Tuple` or a new `Vector` from a tuple or vector, element by element by the same rules; `nothing` for
`Union{Nothing,T}`. So a `Bool` is never a number, at any level. Anything else, and any other `T`, throws
`ArgumentError`. Not extensible: an instrument converts a richer value inside its `execute`.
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
        v isa Float64 && return v
        v isa Int && Float64(v) == v && return Float64(v)
    elseif T === String
        v isa AbstractString && return String(v)
    elseif T === Symbol
        v isa Symbol && return v
    elseif T <: Tuple
        if v isa Union{Tuple,AbstractVector}
            xs = [x for x in v]
            n = fieldcount(T)
            length(xs) == n || throw(ArgumentError("expected $n values, got $(length(xs))"))
            return ntuple(k -> _convert(fieldtype(T, k), xs[k]), n)
        end
    elseif T <: Vector
        v isa Union{Tuple,AbstractVector} && return eltype(T)[_convert(eltype(T), x) for x in v]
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

# What may run, checked twice before any non-dry command: before a confirmation is asked for (so nothing invites a
# confirmation of a command that cannot run) and again at admission, immediately before the command claims its slot.
function _check_stopped(sys::AbstractSystem, c::Command, args::AbstractDict, plan::CommandPlan)::Nothing
    !c.serialized && plan.emits &&
        throw(ArgumentError(":$(c.name) is unserialized but its plan emits; register it serialized"))
    _abort_flags(sys).stopped[] || return nothing
    c.serialized && throw(Stopped(c.name))
    c.name === :abort && return nothing
    c.name === :agent_may_act && return (get(args, :on, nothing) === false ? nothing : throw(Stopped(c.name)))
    isempty(plan.moves) || throw(Stopped(c.name))
    return nothing
end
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
[`is_aborted`](@ref) and [`make_safe!`](@ref), never by a method of `run_command`.

`args` are exactly the command's declared arguments, each converted by [`convert_arg`](@ref) ([`ArgError`](@ref)
otherwise). Body thread only, dry runs included, checked first ([`OffThread`](@ref)): plan and confirm functions read
the instrument's state, so they never run beside a command on another thread. A handler on another thread hops to
the body thread first.

- `dry_run=true` returns the [`CommandPlan`](@ref), with `needs_confirmation` set, and does nothing else.
- Otherwise it refuses, logging `:command_refused`, in this order: an unserialized command whose plan emits
  (`ArgumentError`); while STOP is latched, everything but `:abort`, the grant turning off and reads
  ([`Stopped`](@ref)), so nothing asks for a confirmation of a command that cannot run; a confirm-class plan without
  `confirmed` ([`ConfirmationRequired`](@ref)); any `confirmed` that does not bind the plan as it is now
  ([`ConfirmationMismatch`](@ref)); a serialized command while another runs ([`CommandBusy`](@ref)); and STOP once
  more, at admission, with nothing that can yield between that check and the command's start.
- An unserialized command runs at once, beside any other: its `execute` before anything is logged on its path (so
  `:abort` reaches its flag before anything that can yield), then one event, `:command_done` or `:command_failed`. It
  never calls `make_safe!`: it cannot emit, and the command beside it may be lighting the sample.
- A serialized command clears an abort requested before it was admitted (stale; logged `:abort_ignored`), then
  publishes itself as running, so an abort aimed at it is never cleared. It logs `:command_start`, runs `execute` and
  then [`after_execute`](@ref), and classifies the result once with [`is_aborted`](@ref). On any exception from
  either, an aborted result, or a classifier that throws, it runs [`make_safe!`](@ref) first (a failure there is
  logged `:make_safe_failed`), then logs `:command_aborted` or `:command_failed`; otherwise `:command_done`. It
  returns the result or rethrows. An abort that arrives after the command's end is logged `:abort_ignored` and
  cleared.
- The event log is a record, not an interlock: a failure to write it is reported with `@error` and never stops a
  command, its abort or its `make_safe!`; the event stays in memory. The instrument's body, a later part of this
  layer, counts these failures in its heartbeat.
"""
function run_command(sys::AbstractSystem, name::Symbol; dry_run::Bool=false,
        confirmed::Union{Nothing,Confirmation}=nothing, kwargs...)
    _on_thread1("run_command")                    # first, dry runs too: nothing of the instrument's runs elsewhere
    core = command_core(sys)
    c = _lookup(core.table, name)
    canon = _check_args(c, kwargs)
    p = _plan_of(c, sys, name, canon)
    if dry_run
        return CommandPlan(name, copy(canon), copy(p.moves), p.emits, c.confirm(sys, _values(c, canon))::Bool)
    end
    unconfirmed = CommandPlan(name, copy(canon), copy(p.moves), p.emits, false)
    _refusing(() -> _check_stopped(sys, c, canon, unconfirmed), core, name)      # before any confirmation
    plan = CommandPlan(name, copy(canon), copy(p.moves), p.emits, c.confirm(sys, _values(c, canon))::Bool)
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
        _refusing(() -> _check_stopped(sys, c, canon, plan), core, name)        # admission
        return _run_unserialized(sys, core, c, canon, who)
    end
    if core.running !== nothing
        _log!(core.events, :command_refused, "$name: busy running :$(core.running)")
        throw(CommandBusy(name, core.running))
    end
    # Admission. From this check to the claim nothing yields: STOP latched at any point before it refuses the
    # command. Clear a stale abort BEFORE publishing the command, so an abort that arrives once it is published is
    # kept for its first checkpoint.
    _refusing(() -> _check_stopped(sys, c, canon, plan), core, name)
    stale = Threads.atomic_xchg!(core.flags.abort, false)
    core.running = name
    done = false                                  # ended normally: returned a result that is not an abort
    try
        stale && _log!(core.events, :abort_ignored, "stale, nothing was running")
        args = _values(c, canon)
        _log!(core.events, :command_start, string(name, " ", canon, who))
        result = try
            after_execute(sys, c, args, c.execute(sys, args))
        catch e
            _make_safe!(sys, core, c)             # first: before anything is classified or logged
            aborted = _classify(sys, e)
            _log!(core.events, aborted ? :command_aborted : :command_failed,
                aborted ? string(name) : string(name, ": ", sprint(showerror, e)))
            rethrow()
        end
        aborted = try
            is_aborted(sys, result)::Bool
        catch e
            _make_safe!(sys, core, c)             # a classifier that throws: an abnormal end
            _log!(core.events, :command_failed, string(name, ": is_aborted failed on the result: ", _first_line(e)))
            rethrow()
        end
        aborted && _make_safe!(sys, core, c)
        _log!(core.events, aborted ? :command_aborted : :command_done, string(name))
        done = !aborted
        return result
    finally
        late = Threads.atomic_xchg!(core.flags.abort, false)
        core.running = nothing
        late && done && _log!(core.events, :abort_ignored, "arrived after :$name's last checkpoint")
    end
end

# An exception's classification, guarded: a classifier that throws, or returns no Bool, counts it a failure.
function _classify(sys, e)::Bool
    try
        return is_aborted(sys, e)::Bool
    catch e2
        e2 isa InterruptException && rethrow()
        return false
    end
end

function _run_unserialized(sys, core::CommandCore, c::Command, canon::Dict{Symbol,Any}, who::String)
    result = try
        c.execute(sys, _values(c, canon))         # first: nothing on this path logs before it
    catch e
        _log!(core.events, :command_failed, string(c.name, " ", canon, who, ": ", sprint(showerror, e)))
        rethrow()
    end
    _log!(core.events, :command_done, string(c.name, " ", canon, who))
    return result
end

"`make_safe!(sys)`, guarded: a throw is logged `:make_safe_failed` and never replaces the command's own end."
function _make_safe!(sys, core::CommandCore, c::Command)::Nothing
    try
        make_safe!(sys)
    catch e
        _log!(core.events, :make_safe_failed, string(c.name, ": ", _first_line(e)))
    end
    return nothing
end

# ---------------------------------------------------------------- abort

"""
    request_abort!(sys) -> nothing

Ask the running command to stop at its next [`check_abort`](@ref). From any thread: one atomic store, no log, no
lock.
"""
request_abort!(sys::AbstractSystem)::Nothing = (_abort_flags(sys).abort[] = true; nothing)

"""
    check_abort(sys) -> nothing

A command's checkpoint: throws [`Aborted`](@ref) when an abort is requested or STOP is latched. From any thread (two
atomic reads).
"""
check_abort(sys::AbstractSystem)::Nothing = (f = _abort_flags(sys); (f.abort[] || f.stopped[]) && throw(Aborted()); nothing)

# ---------------------------------------------------------------- the layer's own commands

"The execute of the layer's `:abort`: `on_abort(sys)` first, then the log (so a body can tell it is the layer's)."
struct _AbortExecute <: Function
    on_abort::Function
end
function (x::_AbortExecute)(sys, a)
    x.on_abort(sys)                               # first: nothing that can yield comes before it
    _log!(event_log(sys), :abort_requested, string(something(running_command(sys), :none)))
    return nothing
end

"""
    register_abort_command!(table; on_abort=request_abort!, doc=...) -> Command

Register the layer's `:abort`: no arguments, free and unserialized, so it runs beside the command it aborts and
while STOP is latched. It calls `on_abort(sys)` before anything is logged, then logs `:abort_requested`, naming the
running command.
"""
function register_abort_command!(table::CommandTable; on_abort::Function=request_abort!,
        doc::AbstractString="Abort the running command at its next checkpoint. Always free, never refused.")::Command
    register_command!(table, :abort, CommandArg[], doc, false,
        (sys, a) -> CommandPlan(:abort, a, ["abort the running command at its next checkpoint"], false, false),
        _AbortExecute(on_abort); serialized=false)
end

_grant_plan(sys, a) = CommandPlan(:agent_may_act, a,
    [a[:on] ? "the agent may submit its act list" : "agent submits refused; a running agent job is aborted"], false, false)
_grant_execute(sys, a) = _set_may_act!(sys, a[:on]::Bool)
# The grant is held by the instrument's body, which this part of the layer does not define yet: no body holds any
# system, so the grant command refuses in both directions.
_set_may_act!(sys, on::Bool) = error("no body holds this system")

"""
    register_grant_command!(table) -> Command

Register `:agent_may_act(on::Bool)`, the operator's grant of the agent's act list: confirm-class to turn it on, free
to turn it off, and unserialized, so a revoke never waits behind a running command and runs while STOP is latched
(turning it on is refused then). The grant itself is held by the instrument's body; for a system no body holds, the
command throws.
"""
function register_grant_command!(table::CommandTable)::Command
    register_command!(table, :agent_may_act, [CommandArg(:on, Bool, "true grants, false revokes")],
        "Grant (confirm-class) or revoke (free) the agent's submits of its act list. Off at every boot, never persisted.",
        (sys, a) -> a[:on] === true, _grant_plan, _grant_execute; confirm_rule="on=true", serialized=false)
end
