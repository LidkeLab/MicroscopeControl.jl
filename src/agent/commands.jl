# Commands: plans, confirmations, the table, the exceptions, the abort flags and STOP latch, the system contract,
# and the layer's run_command for systems that hold a CommandCore.

# ---------------------------------------------------------------- plans, confirmations, commands

"""
    CommandPlan(; command, args=Dict{Symbol,Any}(), moves=String[], emits=false, needs_confirmation=false)

What a command would do, made by its `plan` function without touching hardware. `moves` are human-readable lines of
what changes; `emits` says whether light leaves the instrument, in the instrument's own judgment (the layer reads
light only from this flag and infers nothing from device types, powers or names). `needs_confirmation` is set by
[`run_command`](@ref) from the command's confirm rule; a plan function leaves it `false`.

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

"""
    Confirmation(by, plan)
    Confirmation(; by, plan)

A person's confirmation of one plan: who (`by`), when (`at`, set at construction) and the [`CommandPlan`](@ref)
they were shown, from a dry run. Pass it as `run_command(sys, name; confirmed=c, args...)`: the command runs only
if the plan made now names the same command, with the same arguments, moves and emits flag
([`ConfirmationMismatch`](@ref) otherwise), for confirm-class and free commands alike.
"""
struct Confirmation
    by::String
    at::DateTime
    plan::CommandPlan
end
Confirmation(by::AbstractString, plan::CommandPlan) = Confirmation(String(by), Dates.now(), plan)
Confirmation(; by::AbstractString, plan::CommandPlan) = Confirmation(by, plan)

"""
    CommandArg(name, type, doc)
    CommandArg(; name, type, doc="")

One declared keyword argument of a command: its `name`, the `type` a given value must convert to by
[`convert_arg`](@ref), and a line of `doc` for [`describe_commands`](@ref).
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
- `plan(sys, args)` returns the [`CommandPlan`](@ref). It is pure: no device I/O, and it never yields.
- `execute(sys, args)` does the work and returns its result. A long command calls [`check_abort`](@ref) at its
  checkpoints, and before every step that turns light on.
- `serialized=false` only for what must run while another command runs (an abort, the grant, a read). It runs past
  the one-command rule, so its plan may never emit ([`check_stopped`](@ref)).

Usually made by [`register_command!`](@ref).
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
at load time by [`register_command!`](@ref)) and its system holds.
"""
const CommandTable = Dict{Symbol,Command}

"""
    register_command!(table, name, args, doc, confirm, plan, execute; confirm_rule=nothing, serialized=true) -> Command

Add command `name` to `table`, replacing one of the same name. The arguments are those of [`Command`](@ref)'s
keyword constructor.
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
    if c.command !== e.command || c.args != e.planned.args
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
report an abort otherwise adds a method.
"""
is_aborted(sys::AbstractSystem, x)::Bool = x isa Aborted

"""
    make_safe!(sys)

Make sure no light leaves the instrument. Required: the fallback throws. The layer's [`run_command`](@ref) calls it
on the body thread after an aborted command; the instrument's body also calls it at every close and failed boot,
and from any thread at STOP. It must work in any state (before `initialize`, after `shutdown`, during a command).
Called off the body thread, it acts through a channel no command holds across a yield or a blocking call (a
shutter line of its own, a separate device handle), logs nothing, is idempotent and safe to run beside itself, and
returns promptly.
"""
make_safe!(sys::AbstractSystem) = error("make_safe! not implemented for $(typeof(sys))")

# ---------------------------------------------------------------- arguments

"""
    convert_arg(::Type{T}, v) -> T

Convert a given argument value `v` to a command argument's declared type `T`, by a closed rule: a value that is
already a `T` stays; a tuple or vector converts element by element to a `Tuple` or `AbstractVector` type; an `Int`
or `Float64` converts to an `AbstractFloat` type. A `Bool` converts only to `Bool` and `Any`, never to a number.
Anything else throws `ArgumentError`.

Extensible, for an instrument's own argument types: add a method for the type and the value type it takes, such as
`MicroscopeControl.Agent.convert_arg(::Type{Channel}, v::Symbol)` (a method on an untyped `v` is ambiguous with the
`Bool` rule). A method does no I/O: resolve a reference to a file or a device inside the command's `execute`.
"""
convert_arg(::Type{T}, v::Bool) where {T} = (T === Bool || T === Any) ? v : throw(ArgumentError("a Bool is not a $T"))
convert_arg(::Type{T}, v) where {T} = v isa T ? v : _convert_arg(T, v)
function _convert_arg(::Type{T}, v::Union{Tuple,AbstractVector}) where {T<:Tuple}
    n = fieldcount(T)
    length(v) == n || throw(ArgumentError("expected $n values, got $(length(v))"))
    return ntuple(k -> convert_arg(fieldtype(T, k), v[k]), n)::T
end
_convert_arg(::Type{T}, v::Union{Tuple,AbstractVector}) where {T<:AbstractVector} = T([convert_arg(eltype(T), x) for x in v])
_convert_arg(::Type{T}, v::Union{Int,Float64}) where {T<:AbstractFloat} = T(v)
_convert_arg(::Type{T}, v) where {T} = throw(ArgumentError("a $(typeof(v)) is not a $T"))

function _check_args(c::Command, kwargs)::Dict{Symbol,Any}
    given = Dict{Symbol,Any}(kwargs)
    extra = setdiff(keys(given), (a.name for a in c.args))
    isempty(extra) || throw(ArgError(:undeclared_keyword, join(sort!(string.(collect(extra))), ",")))
    missing_ = [a.name for a in c.args if !haskey(given, a.name)]
    isempty(missing_) || throw(ArgError(:missing_keyword, join(sort!(string.(missing_)), ",")))
    args = Dict{Symbol,Any}()
    for a in c.args
        args[a.name] = try
            convert_arg(a.type, given[a.name])
        catch e
            throw(ArgError(:bad_args, "$(a.name) must be $(a.type): $(_first_line(e))"))
        end
    end
    return args
end

function _planned(table::CommandTable, sys, name::Symbol, kwargs)
    c = get(table, name, nothing)
    c === nothing && throw(ArgError(:unknown_command, string(name)))
    args = _check_args(c, kwargs)
    needs = c.confirm(sys, args)::Bool
    p = c.plan(sys, args)::CommandPlan
    return c, args, CommandPlan(p.command, p.args, p.moves, p.emits, needs)
end

"A confirmation binds the requested command, its arguments, its moves and its emits flag as they are now."
_same_plan(name::Symbol, a::CommandPlan, b::CommandPlan)::Bool =
    a.command === name && b.command === name && a.args == b.args && a.moves == b.moves && a.emits == b.emits

# ---------------------------------------------------------------- run_command

"""
    run_command(sys, name::Symbol; dry_run=false, confirmed=nothing, args...)

Run command `name` of the system's table with keyword arguments `args`: exactly the command's declared arguments,
each converted by [`convert_arg`](@ref) ([`ArgError`](@ref) otherwise).

- `dry_run=true` returns the [`CommandPlan`](@ref), with `needs_confirmation` set, and does nothing else. It runs on
  any thread.
- Otherwise it runs on the body thread only ([`OffThread`](@ref)), and refuses, logging `:command_refused`: a
  confirm-class plan without `confirmed` ([`ConfirmationRequired`](@ref)); any `confirmed` that does not bind the
  plan as it is now ([`ConfirmationMismatch`](@ref)); what [`check_stopped`](@ref) forbids (an unserialized command
  that emits, and while STOP is latched everything but `:abort`, the grant turning off and reads: [`Stopped`](@ref));
  a serialized command while another runs ([`CommandBusy`](@ref)).
- A serialized command clears a stale abort request as it starts (logged `:abort_ignored`), runs, and logs
  `:command_start`, then `:command_done`, `:command_aborted` (after [`make_safe!`](@ref)) or `:command_failed`, and
  returns `execute`'s result or rethrows its error. An abort that arrives after its last checkpoint is logged
  `:abort_ignored` and cleared. An unserialized command runs at once, beside any other.

This method serves a system that holds a [`CommandCore`](@ref). A system with its own `run_command` adds a method
for its type; that method calls `check_stopped(sys, c, args, plan)` before every non-dry command, never clears the
STOP latch, clears `abort` when it claims a serialized command and when that command ends, and its commands call
[`check_abort`](@ref) at their checkpoints.
"""
function run_command(sys::AbstractSystem, name::Symbol; dry_run::Bool=false,
        confirmed::Union{Nothing,Confirmation}=nothing, kwargs...)
    core = command_core(sys)
    c, args, plan = _planned(core.table, sys, name, kwargs)
    dry_run && return plan
    _on_thread1("run_command")
    if confirmed !== nothing                      # every confirmed plan is bound, free ones too
        if !_same_plan(name, confirmed.plan, plan)
            log_event!(core.events, :command_refused, "$name: the confirmation does not match the plan now")
            throw(ConfirmationMismatch(name, confirmed.plan, plan))
        end
    elseif plan.needs_confirmation
        log_event!(core.events, :command_refused, "$name: confirmation required")
        throw(ConfirmationRequired(name, plan))
    end
    who = confirmed === nothing ? "" : " confirmed by $(confirmed.by) at $(confirmed.at)"
    # Nothing from entry to `core.running = name` may yield: plan and confirm functions do no I/O.
    try
        check_stopped(sys, c, args, plan)         # the STOP latch and the unserialized rule
    catch e
        log_event!(core.events, :command_refused, "$name: $(_first_line(e))")
        rethrow()
    end
    c.serialized || return _execute(sys, core, c, args, who)
    if core.running !== nothing
        log_event!(core.events, :command_refused, "$name: busy running :$(core.running)")
        throw(CommandBusy(name, core.running))
    end
    core.running = name
    aborted = false
    try
        Threads.atomic_xchg!(core.flags.abort, false) && log_event!(core.events, :abort_ignored, "stale, nothing was running")
        result = _execute(sys, core, c, args, who)
        aborted = is_aborted(sys, result)
        return result
    catch e
        aborted = is_aborted(sys, e)
        rethrow()
    finally
        try
            Threads.atomic_xchg!(core.flags.abort, false) && !aborted &&
                log_event!(core.events, :abort_ignored, "arrived after :$name's last checkpoint")
        finally
            core.flags.abort[] = false
            core.running = nothing
        end
    end
end

function _execute(sys, core::CommandCore, c::Command, args::Dict{Symbol,Any}, who::String)
    log_event!(core.events, :command_start, string(c.name, " ", args, who))
    try
        result = c.execute(sys, args)
        log_event!(core.events, is_aborted(sys, result) ? :command_aborted : :command_done, string(c.name))
        return result
    catch e
        if is_aborted(sys, e)
            try
                make_safe!(sys)
            catch e2
                log_event!(core.events, :make_safe_failed, string(c.name, ": ", _first_line(e2)))
            end
            log_event!(core.events, :command_aborted, string(c.name))
        else
            log_event!(core.events, :command_failed, string(c.name, ": ", sprint(showerror, e)))
        end
        rethrow()
    end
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

What may run, checked before any non-dry command: the layer's [`run_command`](@ref) calls it, and a system with its
own `run_command` calls it the same way. An unserialized command runs beside another and past the one-command rule,
so its plan may never emit (`ArgumentError`, always). While STOP is latched ([`Stopped`](@ref)): no serialized
command, and no unserialized one but `:abort`, the grant turning off (`:agent_may_act` with `on=false`), and a read
(a plan with no moves).
"""
function check_stopped(sys::AbstractSystem, c::Command, args::AbstractDict, plan::CommandPlan)::Nothing
    !c.serialized && plan.emits &&
        throw(ArgumentError(":$(c.name) is unserialized but its plan emits; register it serialized"))
    abort_flags(sys).stopped[] || return nothing
    c.serialized && throw(Stopped(c.name))
    (c.name === :abort || (c.name === :agent_may_act && get(args, :on, true) === false) || isempty(plan.moves)) ||
        throw(Stopped(c.name))
    return nothing
end

# ---------------------------------------------------------------- the layer's own commands

"The execute of the layer's `:abort`: `on_abort(sys)`, then nothing (so a body can tell it is the layer's)."
struct _AbortExecute <: Function
    on_abort::Function
end
function (x::_AbortExecute)(sys, a)
    x.on_abort(sys)
    log_event!(event_log(sys), :abort_requested, string(something(running_command(sys), :none)))
    return nothing
end

"""
    register_abort_command!(table; on_abort=request_abort!, doc=...) -> Command

Register the layer's `:abort`: no arguments, free and unserialized, so it runs beside the command it aborts and
while STOP is latched. It calls `on_abort(sys)` and logs `:abort_requested`, naming the running command.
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
