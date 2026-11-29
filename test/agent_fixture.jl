# Two systems for the instrument-agent layer's tests (MicroscopeControl.Agent), one per mode of its system contract,
# both on simulated devices:
#   SimScope  holds a CommandCore, so the layer's own run_command serves it. A SimCamera, a SimStage2d and a SimLight.
#   OwnScope  has its own run_command and no CommandCore: it holds AbortFlags, implements abort_flags, and calls
#             check_stopped before every non-dry command. A SimLight.
# Each extends the contract by qualified definitions, as an instrument package must. Top level: modules and structs
# cannot be declared inside a testset.

module AgentFixture

using MicroscopeControl
using MicroscopeControl.Agent
const MC = MicroscopeControl
const Agent = MicroscopeControl.Agent

# ---------------------------------------------------------------- SimScope: a CommandCore system

mutable struct SimScope <: MC.AbstractSystem
    core::CommandCore
    cam::SimCamera
    stage::SimStage2d
    light::SimLight
    frames::Int                              # frames the commands took
    safe_calls::Threads.Atomic{Int}          # make_safe! calls, from any thread
    lit_while_stopped::Threads.Atomic{Int}   # light-on steps begun while STOP was latched
end

Agent.command_core(s::SimScope) = s.core
# No light: a field store on the simulated light and a counter, so it is safe from any thread.
function Agent.make_safe!(s::SimScope)
    MC.light_off(s.light)
    Threads.atomic_add!(s.safe_calls, 1)
    return nothing
end
Agent.system_status(s::SimScope) =
    Dict{String,Any}("x" => s.stage.real_x, "y" => s.stage.real_y, "light_on" => s.light.properties.is_on)
function MC.initialize(s::SimScope)
    MC.initialize(s.cam)
    MC.initialize(s.stage)
    MC.initialize(s.light)
    MC.light_off(s.light)                    # a SimLight is on after initialize; the scope starts dark
    return nothing
end
function MC.shutdown(s::SimScope)
    MC.light_off(s.light)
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
    (s, a) -> CommandPlan(; command=:snap, args=a, moves=["camera: one frame"]),
    (s, a) -> _frame!(s))
register_command!(SIM_COMMANDS, :move, [CommandArg(:xy, NTuple{2,Float64}, "stage target (x, y)")], "Move the stage.",
    false, (s, a) -> CommandPlan(; command=:move, args=a, moves=["stage to $(a[:xy])"]),
    (s, a) -> _move!(s, a[:xy]...))
# A free command that is not an act, whose plan quotes the stage position it starts from.
register_command!(SIM_COMMANDS, :rjog, [CommandArg(:dx, Float64, "relative x")], "Jog x from where the stage is.",
    false, (s, a) -> CommandPlan(; command=:rjog, args=a, moves=["stage x $(s.stage.real_x) -> $(s.stage.real_x + a[:dx])"]),
    (s, a) -> _move!(s, s.stage.real_x + a[:dx], s.stage.real_y))
register_command!(SIM_COMMANDS, :scan, [CommandArg(:n, Int, "frames")], "n frames, a checkpoint before each.", false,
    (s, a) -> CommandPlan(; command=:scan, args=a, moves=["camera: $(a[:n]) frames"]),
    (s, a) -> for _ in 1:a[:n]
        check_abort(s)
        _frame!(s)
        sleep(0.01)
    end)
register_command!(SIM_COMMANDS, :count, [CommandArg(:k, Integer, "any integer")], "Return k.", false,
    (s, a) -> CommandPlan(; command=:count, args=a), (s, a) -> a[:k])
register_command!(SIM_COMMANDS, :laser_on, CommandArg[], "Light on.", true,
    (s, a) -> CommandPlan(; command=:laser_on, args=a, moves=["light on"], emits=true),
    (s, a) -> MC.light_on(s.light))
register_command!(SIM_COMMANDS, :laser_off, CommandArg[], "Light off.", false,
    (s, a) -> CommandPlan(; command=:laser_off, args=a, moves=["light off"]),
    (s, a) -> MC.light_off(s.light))
# Confirm-class. Its plan quotes the power it starts from, and emits while the light is on, so a confirmation goes
# stale when either changes.
register_command!(SIM_COMMANDS, :laser_power, [CommandArg(:mw, Float64, "mW")], "Set the light's power.", true,
    (s, a) -> CommandPlan(; command=:laser_power, args=a, moves=["light power $(s.light.properties.power) -> $(a[:mw]) mW"],
        emits=s.light.properties.is_on),
    (s, a) -> MC.setpower(s.light, a[:mw]))
# Confirm-class, emits: turns the light on at every step, each after check_abort.
register_command!(SIM_COMMANDS, :lit_scan, [CommandArg(:n, Int, "frames")], "n frames with the light on.", true,
    (s, a) -> CommandPlan(; command=:lit_scan, args=a, moves=["light on, camera: $(a[:n]) frames"], emits=true),
    function (s, a)
        for _ in 1:a[:n]
            check_abort(s)
            Agent.abort_flags(s).stopped[] && Threads.atomic_add!(s.lit_while_stopped, 1)
            MC.light_on(s.light)
            _frame!(s)
            sleep(0.01)
        end
        MC.light_off(s.light)
        return s.frames
    end)
# Unserialized: one that emits (always refused), a read (no moves: runs while STOP is latched), one that moves.
register_command!(SIM_COMMANDS, :flash, CommandArg[], "Light on beside another command: never allowed.", false,
    (s, a) -> CommandPlan(; command=:flash, args=a, moves=["light on"], emits=true),
    (s, a) -> MC.light_on(s.light); serialized=false)
register_command!(SIM_COMMANDS, :peek, CommandArg[], "Where the stage is.", false,
    (s, a) -> CommandPlan(; command=:peek, args=a),
    (s, a) -> (s.stage.real_x, s.stage.real_y); serialized=false)
register_command!(SIM_COMMANDS, :nudge, CommandArg[], "Stage x + 0.1, beside another command.", false,
    (s, a) -> CommandPlan(; command=:nudge, args=a, moves=["stage x + 0.1"]),
    (s, a) -> _move!(s, s.stage.real_x + 0.1, s.stage.real_y); serialized=false)
# The layer's :abort, registered by hand as an instrument may (OwnScope uses register_abort_command!).
register_command!(SIM_COMMANDS, :abort, CommandArg[], "Abort the running command.", false,
    (sys, a) -> CommandPlan(; command=:abort, args=a, moves=["abort at the next checkpoint"]),
    (sys, a) -> request_abort!(sys); serialized=false)
register_grant_command!(SIM_COMMANDS)

"A SimScope on fresh simulated devices: a 40 x 30 camera (frames are 30 x 40, `[y, x]`), a 2D stage at the origin."
simscope(; table::CommandTable=SIM_COMMANDS) =
    SimScope(CommandCore(; table), SimCamera(; exposure_time=0.0, roi=CameraROI(1, 1, 40, 30)), SimStage2d(), SimLight(),
        0, Threads.Atomic{Int}(0), Threads.Atomic{Int}(0))

# ---------------------------------------------------------------- OwnScope: its own run_command

mutable struct OwnScope <: MC.AbstractSystem
    table::CommandTable
    events::EventLog
    flags::AbortFlags
    running::Union{Nothing,Symbol}
    light::SimLight
    steps::Int
    safe_calls::Threads.Atomic{Int}
    lit_while_stopped::Threads.Atomic{Int}
end

Agent.command_table(s::OwnScope) = s.table
Agent.event_log(s::OwnScope) = s.events
Agent.running_command(s::OwnScope) = s.running
Agent.abort_flags(s::OwnScope) = s.flags
function Agent.make_safe!(s::OwnScope)
    MC.light_off(s.light)
    Threads.atomic_add!(s.safe_calls, 1)
    return nothing
end
MC.initialize(s::OwnScope) = (MC.initialize(s.light); MC.light_off(s.light); nothing)
MC.shutdown(s::OwnScope) = (MC.light_off(s.light); MC.shutdown(s.light); nothing)

# OwnScope's own `run_command`, kept to what the contract asks of one: `check_stopped` before every non-dry command;
# the STOP latch never cleared; `abort` cleared when a serialized command is claimed and when it ends; commands call
# `check_abort`. It binds every confirmation, as the layer's does. It does not validate arguments (its commands take
# an `Int` or nothing).
function Agent.run_command(s::OwnScope, name::Symbol; dry_run::Bool=false,
        confirmed::Union{Nothing,Confirmation}=nothing, kwargs...)
    c = s.table[name]
    args = Dict{Symbol,Any}(kwargs)
    p = c.plan(s, args)
    plan = CommandPlan(p.command, p.args, p.moves, p.emits, c.confirm(s, args))
    dry_run && return plan
    if confirmed !== nothing
        q = confirmed.plan
        (q.command === name && q.args == plan.args && q.moves == plan.moves && q.emits == plan.emits) ||
            throw(ConfirmationMismatch(name, q, plan))
    elseif plan.needs_confirmation
        throw(ConfirmationRequired(name, plan))
    end
    check_stopped(s, c, args, plan)
    c.serialized || return c.execute(s, args)
    s.running === nothing || throw(CommandBusy(name, s.running))
    s.running = name
    s.flags.abort[] = false                  # a stale request; the latch, checked first, keeps STOP's
    log_event!(s.events, :command_start, string(name))
    try
        r = c.execute(s, args)
        log_event!(s.events, :command_done, string(name))
        return r
    catch e
        if e isa Aborted
            Agent.make_safe!(s)
            log_event!(s.events, :command_aborted, string(name))
        end
        rethrow()
    finally
        s.running = nothing
        s.flags.abort[] = false
    end
end

const OWN_COMMANDS = CommandTable()
register_command!(OWN_COMMANDS, :steps, [CommandArg(:n, Int, "steps")], "n steps, a checkpoint before each.", false,
    (s, a) -> CommandPlan(; command=:steps, args=a, moves=["$(a[:n]) steps"]),
    (s, a) -> for _ in 1:a[:n]
        check_abort(s)
        s.steps += 1
        sleep(0.01)
    end)
register_command!(OWN_COMMANDS, :lit_steps, [CommandArg(:n, Int, "steps")], "n steps with the light on.", true,
    (s, a) -> CommandPlan(; command=:lit_steps, args=a, moves=["light on, $(a[:n]) steps"], emits=true),
    function (s, a)
        for _ in 1:a[:n]
            check_abort(s)
            s.flags.stopped[] && Threads.atomic_add!(s.lit_while_stopped, 1)
            MC.light_on(s.light)
            s.steps += 1
            sleep(0.01)
        end
        MC.light_off(s.light)
        return s.steps
    end)
register_command!(OWN_COMMANDS, :flash, CommandArg[], "Light on beside another command: never allowed.", false,
    (s, a) -> CommandPlan(; command=:flash, args=a, moves=["light on"], emits=true),
    (s, a) -> MC.light_on(s.light); serialized=false)
register_command!(OWN_COMMANDS, :peek, CommandArg[], "The step count.", false,
    (s, a) -> CommandPlan(; command=:peek, args=a), (s, a) -> s.steps; serialized=false)
register_command!(OWN_COMMANDS, :nudge, CommandArg[], "One step, beside another command.", false,
    (s, a) -> CommandPlan(; command=:nudge, args=a, moves=["steps + 1"]), (s, a) -> (s.steps += 1); serialized=false)
register_abort_command!(OWN_COMMANDS)
register_grant_command!(OWN_COMMANDS)

"An OwnScope on a fresh simulated light."
ownscope() = OwnScope(OWN_COMMANDS, EventLog(), AbortFlags(), nothing, SimLight(), 0, Threads.Atomic{Int}(0),
    Threads.Atomic{Int}(0))

# The commands that play the same part in each fixture, for the tests that run in both modes.
const ROLES = (
    SimScope => (serialized=:scan, lit=:lit_scan, read=:peek, moving=:nudge),
    OwnScope => (serialized=:steps, lit=:lit_steps, read=:peek, moving=:nudge),
)
roles(s) = Dict(ROLES)[typeof(s)]

end # module AgentFixture
