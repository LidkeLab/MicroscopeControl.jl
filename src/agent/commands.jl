# Commands: plans, confirmations, the table, the exceptions, the abort flags and STOP latch, the system contract,
# and the layer's run_command for systems that hold a CommandCore.

# ---------------------------------------------------------------- plans, confirmations, commands

"""
    CommandPlan(; command, args=Dict{Symbol,Any}(), moves=String[], emits=false, needs_confirmation=false)

What a command would do, made by its `plan` function without touching hardware. `moves` are human-readable lines of
what changes; `emits` says whether light leaves the instrument, in the instrument's own judgment (the layer reads
light only from this flag and infers nothing from device types, powers or names).

A plan function returns `CommandPlan(; command=<its own name>, moves, emits)`. [`run_command`](@ref) then makes the
plan it shows and binds from that: `command` and `args` from the request (the converted arguments `execute`
receives), `needs_confirmation` from the command's confirm rule, and the arguments and moves copied, so nothing a
caller holds can change a plan afterwards. A plan function that names another command is refused.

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
    CommandPlan(command, Dict{Symbol,Any}(deepcopy(args)), String[string(m) for m in moves], emits, needs_confirmation)

"A copy of `p` that shares no mutable part with it."
_snapshot(p::CommandPlan) = CommandPlan(p.command, deepcopy(p.args), copy(p.moves), p.emits, p.needs_confirmation)

"""
    Confirmation(by, plan)
    Confirmation(; by, plan)

A person's confirmation of one plan: who (`by`), when (`at`, set at construction) and a copy of the
[`CommandPlan`](@ref) they were shown, from a dry run; changing that plan object afterwards changes nothing here.
Pass it as `run_command(sys, name; confirmed=c, args...)`: the command runs only if the plan made now names the same
command, with the same arguments (the same types and values, at every level), moves and emits flag
([`ConfirmationMismatch`](@ref) otherwise), for confirm-class and free commands alike.

A confirmation can be passed again while the plan stays the same, and `at` is a record, never checked: a caller that
must confirm once per run builds one per run.
"""
struct Confirmation
    by::String
    at::DateTime
    plan::CommandPlan
end
Confirmation(by::AbstractString, plan::CommandPlan) = Confirmation(String(by), Dates.now(), _snapshot(plan))
Confirmation(; by::AbstractString, plan::CommandPlan) = Confirmation(by, plan)

"""
    CommandArg(name, type, doc)
    CommandArg(; name, type, doc="")

One declared keyword argument of a command: its `name`, the `type` a given value must convert to by
[`convert_arg`](@ref), and a line of `doc` for [`describe_commands`](@ref). `dry_run` and `confirmed` are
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
  checkpoints, and immediately before every step that turns light on.
- `serialized=false` only for what must run while another command runs (an abort, the grant, a read). It runs past
  the one-command rule, so its plan may never emit ([`check_stopped`](@ref)).

An argument may not be named `dry_run` or `confirmed` (`ArgumentError`). Usually made by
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
end
function Command(; name::Symbol, args::AbstractVector{CommandArg}=CommandArg[], doc::AbstractString,
        confirm::Union{Bool,Function}, confirm_rule::Union{Nothing,AbstractString}=nothing,
        plan::Function, execute::Function, serialized::Bool=true)
    for a in args
        a.name in (:dry_run, :confirmed) &&
            throw(ArgumentError("command :$name: an argument may not be named :$(a.name), a keyword of run_command"))
    end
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
at load time by [`register_command!`](@ref)) and its system holds. Each command is held under its own name;
[`run_command`](@ref) refuses one held under another.
"""
const CommandTable = Dict{Symbol,Command}

"""
    register_command!(table, name, args, doc, confirm, plan, execute; confirm_rule=nothing, serialized=true) -> Command

Add command `name` to `table`, under its own name, replacing one of the same name. The arguments are those of
[`Command`](@ref)'s keyword constructor.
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

[`run_command`](@ref) refused a confirmation that does not bind the plan made now (`planned`): `confirmed` is for
another command or other arguments, or its moves or emits flag changed since it was confirmed.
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

Thrown by [`check_abort`](@ref) at a command's checkpoint when an abort was requested or STOP is latched. The
layer's [`run_command`](@ref) then runs [`make_safe!`](@ref) and logs `:command_aborted`.
"""
struct Aborted <: Exception end

"""
    Stopped(command)

`command` refused because STOP is latched (see [`check_stopped`](@ref)); a person clears the latch.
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
    if c.command !== e.command || !_same_value(c.args, e.planned.args)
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

The two flags an abort and STOP act through, each an atomic, safe from any thread. `abort`: the running command
stops at its next [`check_abort`](@ref) ([`request_abort!`](@ref) sets it; the command's end clears it).
`stopped`: STOP is latched; no serialized command starts and `check_abort` throws until a person clears it. Every
system holds one: a [`CommandCore`](@ref) holds it for you; a system with its own `run_command` holds one and
implements [`abort_flags`](@ref).
"""
struct AbortFlags
    abort::Threads.Atomic{Bool}
    stopped::Threads.Atomic{Bool}
end
AbortFlags() = AbortFlags(Threads.Atomic{Bool}(false), Threads.Atomic{Bool}(false))

"""
    CommandCore(; table, events=EventLog())

What a system holds to be served by the layer's [`run_command`](@ref): its [`CommandTable`](@ref), its
[`EventLog`](@ref), its [`AbortFlags`](@ref) and the name of the serialized command running (`running`, or
`nothing`). The system implements [`command_core`](@ref) to return it, and the rest of the contract follows.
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

The [`CommandCore`](@ref) a system holds, for the layer's [`run_command`](@ref):
`MicroscopeControl.Agent.command_core(s::MySystem) = s.core`. A system with its own `run_command` does not implement
it. The fallback throws.
"""
command_core(sys::AbstractSystem) =
    error("command_core not implemented for $(typeof(sys)): hold a CommandCore, or implement run_command, " *
          "abort_flags, command_table, event_log and running_command")

"""
    abort_flags(sys) -> AbortFlags

The [`AbortFlags`](@ref) an abort and STOP act through. Default: those of the system's [`CommandCore`](@ref). A
system with its own `run_command` holds an `AbortFlags()` and must implement this.
"""
abort_flags(sys::AbstractSystem)::AbortFlags = command_core(sys).flags

"""
    command_table(sys) -> CommandTable

The system's commands. Default: its [`CommandCore`](@ref)'s table; a system with its own `run_command` implements it.
"""
command_table(sys::AbstractSystem)::CommandTable = command_core(sys).table

"""
    event_log(sys) -> EventLog

The system's event log. Default: its [`CommandCore`](@ref)'s; a system with its own `run_command` implements it.
"""
event_log(sys::AbstractSystem)::EventLog = command_core(sys).events

"""
    running_command(sys) -> Union{Nothing,Symbol}

The serialized command running, or `nothing`. Default: its [`CommandCore`](@ref)'s; a system with its own
`run_command` implements it.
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
    is_aborted(sys, x) -> Bool

Whether a command's result or exception `x` means it was aborted. Default: `x isa Aborted`; a system whose commands
report an abort otherwise (a result value) adds a method. Either way an aborted command is made safe.
"""
is_aborted(sys::AbstractSystem, x)::Bool = x isa Aborted

"""
    make_safe!(sys)

Make sure no light leaves the instrument. Required: the fallback throws. The layer's [`run_command`](@ref) calls it
on the body thread whenever a serialized command ends abnormally: by any exception (an abort, or a failure such as a
camera timeout after a light came on) or by a result [`is_aborted`](@ref) reports, before that end is logged. The
instrument's body also calls it at every close and failed boot, and from any thread at STOP. It must work in any
state (before `initialize`, after `shutdown`, during a command). Called off the body thread, it acts through a
channel no command holds across a yield or a blocking call (a shutter line of its own, a separate device handle),
logs nothing, is idempotent and safe to run beside itself, and returns promptly.
"""
make_safe!(sys::AbstractSystem) = error("make_safe! not implemented for $(typeof(sys))")

# ---------------------------------------------------------------- arguments

"""
    convert_arg(::Type{T}, v) -> T

Convert a given argument value `v` to a command argument's declared type `T`, by a closed rule: a value that is
already a `T` stays; a tuple or vector converts element by element to a `Tuple` or `AbstractVector` type; an `Int`
or `Float64` converts to an `AbstractFloat` type. A `Bool` converts only to `Bool` and `Any`, never to a number, and
the same holds for every element of a tuple or array at every level, whether it converts or is already a `T`.
Anything else throws `ArgumentError`.

Extensible, for an instrument's own argument types: add a method for the type and the value type it takes, such as
`MicroscopeControl.Agent.convert_arg(::Type{Channel}, v::Symbol)` (a method on an untyped `v` is ambiguous with the
`Bool` rule). A method does no I/O: resolve a reference to a file or a device inside the command's `execute`.
"""
convert_arg(::Type{T}, v::Bool) where {T} = (T === Bool || T === Any) ? v : throw(ArgumentError("a Bool is not a $T"))
convert_arg(::Type{T}, v) where {T} = v isa T ? _bools_fit(T, v) : _convert_arg(T, v)
function _convert_arg(::Type{T}, v::Union{Tuple,AbstractVector}) where {T<:Tuple}
    n = fieldcount(T)
    length(v) == n || throw(ArgumentError("expected $n values, got $(length(v))"))
    return ntuple(k -> convert_arg(fieldtype(T, k), v[k]), n)::T
end
_convert_arg(::Type{T}, v::Union{Tuple,AbstractVector}) where {T<:AbstractVector} = T([convert_arg(eltype(T), x) for x in v])
_convert_arg(::Type{T}, v::Union{Int,Float64}) where {T<:AbstractFloat} = T(v)
_convert_arg(::Type{T}, v) where {T} = throw(ArgumentError("a $(typeof(v)) is not a $T"))

# The Bool rule for a value that is already a `T`: every Bool element, at every level, must sit where `T` declares
# `Bool` or `Any`.
_bools_fit(::Type{T}, v) where {T} = v
function _bools_fit(::Type{T}, v::Union{Tuple,AbstractArray}) where {T}
    for (k, x) in enumerate(v)
        E = _element_type(T, k)
        if x isa Bool
            (E === Bool || E === Any) || throw(ArgumentError("a Bool is not a $E"))
        else
            _bools_fit(E, x)
        end
    end
    return v
end
_element_type(::Type{T}, k::Int) where {T<:Tuple} = T isa DataType ? fieldtype(T, k) : Any
_element_type(::Type{T}, k::Int) where {T<:AbstractArray} = eltype(T)
_element_type(::Type, k::Int) = Any

function _check_args(c::Command, kwargs)::Dict{Symbol,Any}
    given = Dict{Symbol,Any}(kwargs)
    extra = setdiff(keys(given), (a.name for a in c.args))
    isempty(extra) || throw(ArgError(:undeclared_keyword, join(sort!(string.(collect(extra))), ",")))
    missing_ = [a.name for a in c.args if !haskey(given, a.name)]
    isempty(missing_) || throw(ArgError(:missing_keyword, join(sort!(string.(missing_)), ",")))
    args = Dict{Symbol,Any}()
    for a in c.args
        args[a.name] = try
            deepcopy(convert_arg(a.type, given[a.name]))   # a copy: nothing the caller holds reaches execute
        catch e
            throw(ArgError(:bad_args, "$(a.name) must be $(a.type): $(_first_line(e))"))
        end
    end
    return args
end

# The plan the layer shows and binds: the command and the converted arguments from the request, the moves and emits
# flag from the plan function, all copied.
function _planned(table::CommandTable, sys, name::Symbol, kwargs)
    c = get(table, name, nothing)
    c === nothing && throw(ArgError(:unknown_command, string(name)))
    c.name === name || throw(ArgumentError("the table holds command :$(c.name) under the name :$name"))
    args = _check_args(c, kwargs)
    needs = c.confirm(sys, args)::Bool
    p = c.plan(sys, args)::CommandPlan
    p.command === name || throw(ArgumentError("the plan function of :$name returned a plan for :$(p.command)"))
    return c, args, CommandPlan(name, deepcopy(args), copy(p.moves), p.emits, needs)
end

"Whether `a` and `b` are the same value of the same type at every level: `true` is not `1`, nor `0.0` `-0.0`."
_same_value(a, b) = typeof(a) === typeof(b) && _same_typed(a, b)
_same_typed(a, b) = isequal(a, b)
_same_typed(a::Tuple, b) = all(_same_value(x, y) for (x, y) in zip(a, b))
_same_typed(a::NamedTuple, b) = all(_same_value(x, y) for (x, y) in zip(values(a), values(b)))
_same_typed(a::AbstractArray, b) = size(a) == size(b) && all(_same_value(x, y) for (x, y) in zip(a, b))
function _same_typed(a::AbstractDict, b)
    length(a) == length(b) || return false
    for (k, v) in a
        k2 = getkey(b, k, _NO_KEY)
        (k2 !== _NO_KEY && _same_value(k, k2) && _same_value(v, b[k2])) || return false
    end
    return true
end
const _NO_KEY = gensym("no key")

"A confirmation binds the requested command, its arguments, its moves and its emits flag as they are now."
_same_plan(name::Symbol, a::CommandPlan, b::CommandPlan)::Bool =
    a.command === name && b.command === name && _same_value(a.args, b.args) && a.moves == b.moves && a.emits === b.emits

# ---------------------------------------------------------------- run_command

"""
    run_command(sys, name::Symbol; dry_run=false, confirmed=nothing, args...)

Run command `name` of the system's table with keyword arguments `args`: exactly the command's declared arguments,
each converted by [`convert_arg`](@ref) ([`ArgError`](@ref) otherwise) and copied. Body thread only, dry runs
included, checked first ([`OffThread`](@ref)): plan and confirm functions read the instrument's state, so they never
run beside a command on another thread. A handler on another thread hops to the body thread first.

- `dry_run=true` returns the [`CommandPlan`](@ref), with `needs_confirmation` set, and does nothing else.
- Otherwise it refuses, logging `:command_refused`, in this order: what [`check_stopped`](@ref) forbids (an
  unserialized command that emits, and while STOP is latched everything but `:abort`, the grant turning off and
  reads: [`Stopped`](@ref)), so nothing asks for a confirmation of a command that cannot run; a confirm-class plan
  without `confirmed` ([`ConfirmationRequired`](@ref)); any `confirmed` that does not bind the plan as it is now
  ([`ConfirmationMismatch`](@ref)); a serialized command while another runs ([`CommandBusy`](@ref)).
- A serialized command clears an abort requested before it was claimed (stale; logged `:abort_ignored`), then
  publishes itself as running, so an abort aimed at it is never cleared. It logs `:command_start`, runs, and ends
  `:command_done`; or, ending by any exception or by an aborted result ([`is_aborted`](@ref)), runs
  [`make_safe!`](@ref) (a failure there is logged `:make_safe_failed`) and then logs `:command_aborted` or
  `:command_failed`. It returns `execute`'s result or rethrows its error. An abort that arrives after its last
  checkpoint is logged `:abort_ignored` and cleared.
- An unserialized command runs at once, beside any other, and never calls `make_safe!` (it cannot emit, and the
  command beside it may be lighting the sample).
- A failure to write the event log is reported with `@error` and never stops the command, its abort or its
  `make_safe!`.

This method serves a system that holds a [`CommandCore`](@ref). A system with its own `run_command` adds a method
for its type; that method calls `check_stopped(sys, c, args, plan)` before every non-dry command (which also
enforces the thread rule) and before asking for a confirmation, binds confirmations as above, never clears the STOP
latch, clears `abort` before it publishes a serialized command and when that command ends, runs `make_safe!` on
every abnormal end, and its commands call [`check_abort`](@ref) at their checkpoints.
"""
function run_command(sys::AbstractSystem, name::Symbol; dry_run::Bool=false,
        confirmed::Union{Nothing,Confirmation}=nothing, kwargs...)
    _on_thread1("run_command")                    # first, dry runs too: nothing of the instrument's runs elsewhere
    core = command_core(sys)
    c, args, plan = _planned(core.table, sys, name, kwargs)
    dry_run && return plan
    try
        check_stopped(sys, c, args, plan)         # before any confirmation is asked for
    catch e
        _log!(core.events, :command_refused, "$name: $(_first_line(e))")
        rethrow()
    end
    if confirmed !== nothing                      # every confirmed plan is bound, free ones too
        if !_same_plan(name, confirmed.plan, plan)
            _log!(core.events, :command_refused, "$name: the confirmation does not match the plan now")
            throw(ConfirmationMismatch(name, confirmed.plan, plan))
        end
    elseif plan.needs_confirmation
        _log!(core.events, :command_refused, "$name: confirmation required")
        throw(ConfirmationRequired(name, plan))
    end
    who = confirmed === nothing ? "" : " confirmed by $(confirmed.by) at $(confirmed.at)"
    c.serialized || return _execute(sys, core, c, args, who)
    if core.running !== nothing
        _log!(core.events, :command_refused, "$name: busy running :$(core.running)")
        throw(CommandBusy(name, core.running))
    end
    # Nothing from entry to here yields: plan and confirm functions do no I/O. Clear a stale abort BEFORE publishing
    # the command, so an abort that arrives once it is published is kept for its first checkpoint.
    stale = Threads.atomic_xchg!(core.flags.abort, false)
    core.running = name
    aborted = false
    try
        stale && _log!(core.events, :abort_ignored, "stale, nothing was running")
        result = _execute(sys, core, c, args, who)
        aborted = is_aborted(sys, result)
        return result
    catch e
        aborted = is_aborted(sys, e)
        rethrow()
    finally
        late = Threads.atomic_xchg!(core.flags.abort, false)
        core.running = nothing
        late && !aborted && _log!(core.events, :abort_ignored, "arrived after :$name's last checkpoint")
    end
end

function _execute(sys, core::CommandCore, c::Command, args::Dict{Symbol,Any}, who::String)
    _log!(core.events, :command_start, string(c.name, " ", args, who))
    result = try
        c.execute(sys, args)
    catch e
        aborted = is_aborted(sys, e)
        c.serialized && _make_safe!(sys, core, c)    # every abnormal end: a failure after a light came on too
        _log!(core.events, aborted ? :command_aborted : :command_failed,
            aborted ? string(c.name) : string(c.name, ": ", sprint(showerror, e)))
        rethrow()
    end
    if is_aborted(sys, result)
        c.serialized && _make_safe!(sys, core, c)
        _log!(core.events, :command_aborted, string(c.name))
    else
        _log!(core.events, :command_done, string(c.name))
    end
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

# ---------------------------------------------------------------- abort, STOP

"""
    request_abort!(sys) -> nothing

Ask the running command to stop at its next [`check_abort`](@ref). From any thread: one atomic store, no log, no
lock.
"""
request_abort!(sys::AbstractSystem)::Nothing = (abort_flags(sys).abort[] = true; nothing)

"""
    check_abort(sys) -> nothing

A command's checkpoint: throws [`Aborted`](@ref) when an abort is requested or STOP is latched. From any thread (two
atomic reads).
"""
check_abort(sys::AbstractSystem)::Nothing = (f = abort_flags(sys); (f.abort[] || f.stopped[]) && throw(Aborted()); nothing)

"""
    check_stopped(sys, c::Command, args, plan) -> nothing

What may run, checked before any non-dry command and before a confirmation is asked for: the layer's
[`run_command`](@ref) calls it, and a system with its own `run_command` calls it the same way, so both get the same
rules.

- The body thread only ([`OffThread`](@ref)).
- An unserialized command runs beside another and past the one-command rule, so its plan may never emit
  (`ArgumentError`, always).
- While STOP is latched ([`Stopped`](@ref)): no serialized command; and of the unserialized ones only `:abort`, the
  grant turning off (`:agent_may_act` with `on=false`; with `on=true` it is refused whatever its plan), and a read (a
  plan with no moves).
"""
function check_stopped(sys::AbstractSystem, c::Command, args::AbstractDict, plan::CommandPlan)::Nothing
    _on_thread1("run_command")
    !c.serialized && plan.emits &&
        throw(ArgumentError(":$(c.name) is unserialized but its plan emits; register it serialized"))
    abort_flags(sys).stopped[] || return nothing
    c.serialized && throw(Stopped(c.name))
    c.name === :abort && return nothing
    c.name === :agent_may_act && return (get(args, :on, nothing) === false ? nothing : throw(Stopped(c.name)))
    isempty(plan.moves) || throw(Stopped(c.name))
    return nothing
end

# ---------------------------------------------------------------- the layer's own commands

"The execute of the layer's `:abort`: `on_abort(sys)` first, then the log (so a body can tell it is the layer's)."
struct _AbortExecute <: Function
    on_abort::Function
end
function (x::_AbortExecute)(sys, a)
    x.on_abort(sys)                               # first: no failure to log can keep the abort from the command
    _log!(event_log(sys), :abort_requested, string(something(running_command(sys), :none)))
    return nothing
end

"""
    register_abort_command!(table; on_abort=request_abort!, doc=...) -> Command

Register the layer's `:abort`: no arguments, free and unserialized, so it runs beside the command it aborts and
while STOP is latched. It calls `on_abort(sys)` first, then logs `:abort_requested`, naming the running command; a
failure to log is reported with `@error` and never keeps the abort from the command.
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
