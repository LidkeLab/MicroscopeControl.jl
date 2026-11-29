# Two systems for the instrument-agent layer's tests (MicroscopeControl.Agent), one per mode of its system contract,
# both on simulated devices:
#   SimScope  holds a CommandCore, so the layer's own run_command serves it. A SimCamera, a SimStage2d and a SimLight.
#   OwnScope  has its own run_command and no CommandCore: it holds AbortFlags, implements abort_flags, and calls
#             check_stopped before every non-dry command. A SimLight.
# Each extends the contract by qualified definitions, as an instrument package must.
#
# Light leaves either instrument only while its SimLight is on AND its shutter is open (`emitting`). The shutter is an
# atomic, the independent channel `make_safe!` closes from any thread; the commands alone switch the light. Every
# command calls `check_abort` immediately before it turns light on.
#
# A test can hold a running command at a known point: `g = hold!(sys)`, and the command's first step notifies
# `g.reached` and waits for `g.go`, so nothing here depends on a sleep.

module AgentFixture

using MicroscopeControl
using MicroscopeControl.Agent
const MC = MicroscopeControl
const Agent = MicroscopeControl.Agent

"A pause a test sets in a command: it notifies `reached`, then waits for `go`."
struct Gate
    reached::Base.Event
    go::Base.Event
end
Gate() = Gate(Base.Event(), Base.Event())

"Hold the next command of `s` at its first step; wait on `reached`, then notify `go`."
hold!(s) = (g = Gate(); s.gate = g; g)
function _pass_gate!(s)
    g = s.gate
    g === nothing && return nothing
    s.gate = nothing
    notify(g.reached)
    wait(g.go)
    return nothing
end

"Whether light leaves the instrument: the light on and the shutter open."
emitting(s) = s.shutter[] && s.light.properties.is_on
light_on!(s) = (s.shutter[] = true; MC.light_on(s.light); nothing)
light_off!(s) = (MC.light_off(s.light); s.shutter[] = false; nothing)
on_body_thread() = Threads.threadid() == 1 && current_task().sticky

# make_safe! for both: close the shutter (an atomic: safe from any thread, beside a command that switches the light),
# count the call, and, on the body thread, note how many events had been logged when it ran.
function _make_safe!(s)
    s.shutter[] = false
    Threads.atomic_add!(s.safe_calls, 1)
    on_body_thread() && (s.safe_at = length(Agent.event_log(s).events))
    s.safe_throws[] && error("simulated make_safe! failure")
    return nothing
end

# ---------------------------------------------------------------- SimScope: a CommandCore system

mutable struct SimScope <: MC.AbstractSystem
    core::CommandCore
    cam::SimCamera
    stage::SimStage2d
    light::SimLight
    shutter::Threads.Atomic{Bool}            # open: light from the SimLight leaves the instrument
    frames::Int                              # frames the commands took
    last_tag::Any                            # what :tag's execute received
    gate::Union{Nothing,Gate}
    safe_calls::Threads.Atomic{Int}          # make_safe! calls, from any thread
    safe_at::Int                             # events logged when make_safe! last ran on the body thread
    safe_throws::Threads.Atomic{Bool}
    lit_while_stopped::Threads.Atomic{Int}   # light-on steps begun while STOP was latched
end

Agent.command_core(s::SimScope) = s.core
Agent.make_safe!(s::SimScope) = _make_safe!(s)
# A command may report its abort by its result; :lit_partial returns :aborted.
Agent.is_aborted(::SimScope, x) = x isa Aborted || x === :aborted
Agent.system_status(s::SimScope) =
    Dict{String,Any}("x" => s.stage.real_x, "y" => s.stage.real_y, "emitting" => emitting(s))
function MC.initialize(s::SimScope)
    MC.initialize(s.cam)
    MC.initialize(s.stage)
    MC.initialize(s.light)
    light_off!(s)                            # a SimLight is on after initialize; the scope starts dark
    return nothing
end
function MC.shutdown(s::SimScope)
    light_off!(s)
    MC.shutdown(s.light)
    MC.shutdown(s.stage)
    MC.shutdown(s.cam)
    return nothing
end

"Move the stage, then read it back (a simulated stage arrives at once), so `real_x` and `real_y` are where it is."
function _move!(s::SimScope, x::Real, y::Real)
    MC.move(s.stage, Float64(x), Float64(y))
    MC.getposition(s.stage)
    return (s.stage.real_x, s.stage.real_y)
end
_frame!(s) = (MC.capture(s.cam); f = MC.getdata(s.cam); s.frames += 1; f)

const SIM_COMMANDS = CommandTable()
register_command!(SIM_COMMANDS, :snap, CommandArg[], "One camera frame.", false,
    (s, a) -> CommandPlan(; command=:snap, moves=["camera: one frame"]),
    (s, a) -> _frame!(s))
register_command!(SIM_COMMANDS, :move, [CommandArg(:xy, NTuple{2,Float64}, "stage target (x, y)")], "Move the stage.",
    false, (s, a) -> CommandPlan(; command=:move, moves=["stage to $(a[:xy])"]),
    (s, a) -> _move!(s, a[:xy]...))
# A free command that is not an act, whose plan quotes the stage position it starts from.
register_command!(SIM_COMMANDS, :rjog, [CommandArg(:dx, Float64, "relative x")], "Jog x from where the stage is.",
    false, (s, a) -> CommandPlan(; command=:rjog, moves=["stage x $(s.stage.real_x) -> $(s.stage.real_x + a[:dx])"]),
    (s, a) -> _move!(s, s.stage.real_x + a[:dx], s.stage.real_y))
register_command!(SIM_COMMANDS, :scan, [CommandArg(:n, Int, "frames")], "n frames, a checkpoint before each.", false,
    (s, a) -> CommandPlan(; command=:scan, moves=["camera: $(a[:n]) frames"]),
    (s, a) -> for k in 1:a[:n]
        check_abort(s)
        _frame!(s)
        k == 1 && _pass_gate!(s)
    end)
# Serialized, with no moves: STOP must refuse it although it looks like a read.
register_command!(SIM_COMMANDS, :count, [CommandArg(:k, Integer, "any integer")], "Return k.", false,
    (s, a) -> CommandPlan(; command=:count), (s, a) -> a[:k])
register_command!(SIM_COMMANDS, :laser_on, CommandArg[], "Light on.", true,
    (s, a) -> CommandPlan(; command=:laser_on, moves=["light on"], emits=true),
    (s, a) -> (check_abort(s); light_on!(s)))
register_command!(SIM_COMMANDS, :laser_off, CommandArg[], "Light off.", false,
    (s, a) -> CommandPlan(; command=:laser_off, moves=["light off"]),
    (s, a) -> light_off!(s))
# Confirm-class. Its plan quotes the power it starts from, and emits while light leaves, so a confirmation goes stale
# when either changes.
register_command!(SIM_COMMANDS, :laser_power, [CommandArg(:mw, Float64, "mW")], "Set the light's power.", true,
    (s, a) -> CommandPlan(; command=:laser_power, moves=["light power $(s.light.properties.power) -> $(a[:mw]) mW"],
        emits=emitting(s)),
    (s, a) -> MC.setpower(s.light, a[:mw]))
# Confirm-class; its plan names no argument and quotes none: only the layer's binding of the arguments holds it.
register_command!(SIM_COMMANDS, :power_noargs, [CommandArg(:mw, Float64, "mW")], "Set the power; a terse plan.", true,
    (s, a) -> CommandPlan(; command=:power_noargs, moves=["set the light power"], emits=true),
    (s, a) -> MC.setpower(s.light, a[:mw]))
# Free; an argument of any type, which its plan does not quote. Its execute keeps what it received.
register_command!(SIM_COMMANDS, :tag, [CommandArg(:v, Any, "any value")], "Keep a value.", false,
    (s, a) -> CommandPlan(; command=:tag, moves=["keep a value"]),
    (s, a) -> (s.last_tag = a[:v]; nothing))
# Two free commands whose plans are the same but for the command's name.
register_command!(SIM_COMMANDS, :twin_a, CommandArg[], "One of two.", false,
    (s, a) -> CommandPlan(; command=:twin_a, moves=["the same move"]), (s, a) -> :a)
register_command!(SIM_COMMANDS, :twin_b, CommandArg[], "The other.", false,
    (s, a) -> CommandPlan(; command=:twin_b, moves=["the same move"]), (s, a) -> :b)
# Confirm-class, emits: turns the light on at every step, each immediately after check_abort.
register_command!(SIM_COMMANDS, :lit_scan, [CommandArg(:n, Int, "frames")], "n frames with the light on.", true,
    (s, a) -> CommandPlan(; command=:lit_scan, moves=["light on, camera: $(a[:n]) frames"], emits=true),
    function (s, a)
        for k in 1:a[:n]
            check_abort(s)
            light_on!(s)
            Agent.abort_flags(s).stopped[] && Threads.atomic_add!(s.lit_while_stopped, 1)
            _frame!(s)
            k == 1 && _pass_gate!(s)
        end
        light_off!(s)
        return s.frames
    end)
# Confirm-class, emits: the light comes on, then the camera fails.
register_command!(SIM_COMMANDS, :lit_fail, CommandArg[], "Light on, then a camera timeout.", true,
    (s, a) -> CommandPlan(; command=:lit_fail, moves=["light on, camera: one frame"], emits=true),
    function (s, a)
        check_abort(s)
        light_on!(s)
        error("simulated camera timeout")
    end)
# Confirm-class, emits: catches its abort and reports it by its result, :aborted.
register_command!(SIM_COMMANDS, :lit_partial, [CommandArg(:n, Int, "frames")], "Frames until aborted.", true,
    (s, a) -> CommandPlan(; command=:lit_partial, moves=["light on, camera: up to $(a[:n]) frames"], emits=true),
    function (s, a)
        try
            for k in 1:a[:n]
                check_abort(s)
                light_on!(s)
                _frame!(s)
                k == 1 && _pass_gate!(s)
            end
        catch e
            e isa Aborted || rethrow()
            return :aborted
        end
        light_off!(s)
        return s.frames
    end)
# Unserialized: a confirm-class one that emits (always refused, before any confirmation is asked for), a read (no
# moves: runs while STOP is latched), one that moves.
register_command!(SIM_COMMANDS, :flash, CommandArg[], "Light on beside another command: never allowed.", true,
    (s, a) -> CommandPlan(; command=:flash, moves=["light on"], emits=true),
    (s, a) -> (check_abort(s); light_on!(s)); serialized=false)
register_command!(SIM_COMMANDS, :peek, CommandArg[], "Where the stage is.", false,
    (s, a) -> CommandPlan(; command=:peek),
    (s, a) -> (s.stage.real_x, s.stage.real_y); serialized=false)
register_command!(SIM_COMMANDS, :nudge, CommandArg[], "Stage x + 0.1, beside another command.", false,
    (s, a) -> CommandPlan(; command=:nudge, moves=["stage x + 0.1"]),
    (s, a) -> _move!(s, s.stage.real_x + 0.1, s.stage.real_y); serialized=false)
# The layer's :abort, registered by hand as an instrument may (OwnScope uses register_abort_command!).
register_command!(SIM_COMMANDS, :abort, CommandArg[], "Abort the running command.", false,
    (sys, a) -> CommandPlan(; command=:abort, moves=["abort at the next checkpoint"]),
    (sys, a) -> request_abort!(sys); serialized=false)
register_grant_command!(SIM_COMMANDS)

"A SimScope on fresh simulated devices: a 40 x 30 camera (frames are 30 x 40, `[y, x]`), a 2D stage at the origin."
simscope(; table::CommandTable=SIM_COMMANDS) =
    SimScope(CommandCore(; table), SimCamera(; exposure_time=0.0, roi=CameraROI(1, 1, 40, 30)), SimStage2d(), SimLight(),
        Threads.Atomic{Bool}(false), 0, nothing, nothing, Threads.Atomic{Int}(0), 0, Threads.Atomic{Bool}(false),
        Threads.Atomic{Int}(0))

# ---------------------------------------------------------------- OwnScope: its own run_command

mutable struct OwnScope <: MC.AbstractSystem
    table::CommandTable
    events::EventLog
    flags::AbortFlags
    running::Union{Nothing,Symbol}
    light::SimLight
    shutter::Threads.Atomic{Bool}
    steps::Int
    gate::Union{Nothing,Gate}
    safe_calls::Threads.Atomic{Int}
    safe_at::Int
    safe_throws::Threads.Atomic{Bool}
    lit_while_stopped::Threads.Atomic{Int}
end

Agent.command_table(s::OwnScope) = s.table
Agent.event_log(s::OwnScope) = s.events
Agent.running_command(s::OwnScope) = s.running
Agent.abort_flags(s::OwnScope) = s.flags
Agent.make_safe!(s::OwnScope) = _make_safe!(s)
MC.initialize(s::OwnScope) = (MC.initialize(s.light); light_off!(s); nothing)
MC.shutdown(s::OwnScope) = (light_off!(s); MC.shutdown(s.light); nothing)

# OwnScope's own `run_command`, kept to what the contract asks of one: its arguments converted by convert_arg; the
# plan's command and arguments set from the request and copied; `check_stopped` (the thread rule, the unserialized
# rule, STOP) before every non-dry command and before any confirmation is asked for; every confirmation bound to the
# command, the arguments by type and value, the moves and the emits flag; a stale abort cleared before the command is
# published; make_safe! on every abnormal end; the STOP latch never cleared.
function _own_args(c::Command, kwargs)
    given = Dict{Symbol,Any}(kwargs)
    for k in keys(given)
        any(a -> a.name === k, c.args) || throw(Agent.ArgError(:undeclared_keyword, string(k)))
    end
    args = Dict{Symbol,Any}()
    for a in c.args
        haskey(given, a.name) || throw(Agent.ArgError(:missing_keyword, string(a.name)))
        args[a.name] = try
            deepcopy(Agent.convert_arg(a.type, given[a.name]))
        catch e
            throw(Agent.ArgError(:bad_args, "$(a.name) must be $(a.type)"))
        end
    end
    return args
end
_own_bound(name, q, p) = q.command === name && p.command === name && q.moves == p.moves && q.emits === p.emits &&
    keys(q.args) == keys(p.args) &&
    all(k -> typeof(q.args[k]) === typeof(p.args[k]) && isequal(q.args[k], p.args[k]), keys(q.args))
_own_safe!(s) = try
    Agent.make_safe!(s)
catch
    log_event!(s.events, :make_safe_failed, "")
end

function Agent.run_command(s::OwnScope, name::Symbol; dry_run::Bool=false,
        confirmed::Union{Nothing,Confirmation}=nothing, kwargs...)
    c = get(s.table, name, nothing)
    c === nothing && throw(Agent.ArgError(:unknown_command, string(name)))
    args = _own_args(c, kwargs)
    p = c.plan(s, args)
    p.command === name || throw(ArgumentError("the plan function of :$name returned a plan for :$(p.command)"))
    plan = CommandPlan(name, deepcopy(args), copy(p.moves), p.emits, c.confirm(s, args))
    dry_run && return plan
    check_stopped(s, c, args, plan)
    if confirmed !== nothing
        _own_bound(name, confirmed.plan, plan) || throw(ConfirmationMismatch(name, confirmed.plan, plan))
    elseif plan.needs_confirmation
        throw(ConfirmationRequired(name, plan))
    end
    c.serialized || return c.execute(s, args)
    s.running === nothing || throw(CommandBusy(name, s.running))
    s.flags.abort[] = false                  # a stale request, cleared before the command is published
    s.running = name
    try
        log_event!(s.events, :command_start, string(name))
        r = c.execute(s, args)
        if Agent.is_aborted(s, r)
            _own_safe!(s)
            log_event!(s.events, :command_aborted, string(name))
        else
            log_event!(s.events, :command_done, string(name))
        end
        return r
    catch e
        _own_safe!(s)                        # every abnormal end
        log_event!(s.events, Agent.is_aborted(s, e) ? :command_aborted : :command_failed, string(name))
        rethrow()
    finally
        s.flags.abort[] = false
        s.running = nothing
    end
end

const OWN_COMMANDS = CommandTable()
register_command!(OWN_COMMANDS, :steps, [CommandArg(:n, Int, "steps")], "n steps, a checkpoint before each.", false,
    (s, a) -> CommandPlan(; command=:steps, moves=["$(a[:n]) steps"]),
    (s, a) -> for k in 1:a[:n]
        check_abort(s)
        s.steps += 1
        k == 1 && _pass_gate!(s)
    end)
# Serialized, with no moves: STOP must refuse it although it looks like a read.
register_command!(OWN_COMMANDS, :tally, CommandArg[], "The step count, as a serialized command.", false,
    (s, a) -> CommandPlan(; command=:tally), (s, a) -> s.steps)
register_command!(OWN_COMMANDS, :lit_steps, [CommandArg(:n, Int, "steps")], "n steps with the light on.", true,
    (s, a) -> CommandPlan(; command=:lit_steps, moves=["light on, $(a[:n]) steps"], emits=true),
    function (s, a)
        for k in 1:a[:n]
            check_abort(s)
            light_on!(s)
            s.flags.stopped[] && Threads.atomic_add!(s.lit_while_stopped, 1)
            s.steps += 1
            k == 1 && _pass_gate!(s)
        end
        light_off!(s)
        return s.steps
    end)
register_command!(OWN_COMMANDS, :flash, CommandArg[], "Light on beside another command: never allowed.", true,
    (s, a) -> CommandPlan(; command=:flash, moves=["light on"], emits=true),
    (s, a) -> (check_abort(s); light_on!(s)); serialized=false)
register_command!(OWN_COMMANDS, :peek, CommandArg[], "The step count.", false,
    (s, a) -> CommandPlan(; command=:peek), (s, a) -> s.steps; serialized=false)
register_command!(OWN_COMMANDS, :nudge, CommandArg[], "One step, beside another command.", false,
    (s, a) -> CommandPlan(; command=:nudge, moves=["steps + 1"]), (s, a) -> (s.steps += 1); serialized=false)
register_abort_command!(OWN_COMMANDS)
register_grant_command!(OWN_COMMANDS)

"An OwnScope on a fresh simulated light."
ownscope() = OwnScope(OWN_COMMANDS, EventLog(), AbortFlags(), nothing, SimLight(), Threads.Atomic{Bool}(false), 0,
    nothing, Threads.Atomic{Int}(0), 0, Threads.Atomic{Bool}(false), Threads.Atomic{Int}(0))

# The commands that play the same part in each fixture, for the tests that run in both modes.
roles(::SimScope) = (serialized=:scan, quiet=:count, quiet_args=(k=1,), lit=:lit_scan, read=:peek, moving=:nudge)
roles(::OwnScope) = (serialized=:steps, quiet=:tally, quiet_args=NamedTuple(), lit=:lit_steps, read=:peek, moving=:nudge)

end # module AgentFixture
