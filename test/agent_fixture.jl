# Two systems for the instrument-agent layer's tests (MicroscopeControl.Agent), both on simulated devices, both holding
# a CommandCore (the one path), extending the contract by qualified definitions as an instrument package must:
#   SimScope    a SimCamera, a SimStage2d and a SimLight; only the required contract.
#   FocusScope  a laser and a lamp (SimLights) with a focusing phase; it exercises the hooks: `after_execute` (an abort
#               that arrived while focusing stops focusing and is reported), `make_safe!` (beam safe, lamp off, phase
#               reset, failures thrown together) and `is_aborted` (an abort reported by the result).
#
# Light leaves either instrument only while its light source is on AND its inhibit is clear (`emitting`). The inhibit
# is an atomic line that `make_safe!` sets, from any thread; no command clears it, so a light-on step cannot reopen
# it; only a person's reset, `release!`, does, and it turns the source off first. The inhibit covers the excitation
# light only: FocusScope's lamp is transmitted light, which its make_safe! turns off on the body thread. Every command
# calls `check_abort` immediately before it turns light on.
#
# A test can hold a running command at a known point: `g = hold!(sys)`, and the command's next gate notifies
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

"Hold the next command of `s` at its gate; wait on `reached`, then notify `go`."
hold!(s) = (g = Gate(); s.gate = g; g)
function _pass_gate!(s)
    g = s.gate
    g === nothing && return nothing
    s.gate = nothing
    notify(g.reached)
    wait(g.go)
    return nothing
end

"Whether light leaves the instrument: its source on and its inhibit clear."
emitting(s) = s.light.properties.is_on && !s.inhibit[]
light_on!(s) = (MC.light_on(s.light); nothing)
light_off!(s) = (MC.light_off(s.light); nothing)
"A person's reset of the inhibit `make_safe!` set: the source off first, so clearing the inhibit lets no light out."
release!(s) = (light_off!(s); s.inhibit[] = false; nothing)
on_body_thread() = Threads.threadid() == 1 && current_task().sticky
stopped(s) = Agent.command_core(s).flags.stopped[]
# Count a make_safe! call and, on the body thread, note how many events had been logged when it ran.
function _note_safe!(s)
    Threads.atomic_add!(s.safe_calls, 1)
    on_body_thread() && (s.safe_at = length(Agent.event_log(s).events))
    return nothing
end

# ---------------------------------------------------------------- SimScope: the required contract only

mutable struct SimScope <: MC.AbstractSystem
    core::CommandCore
    cam::SimCamera
    stage::SimStage2d
    light::SimLight
    inhibit::Threads.Atomic{Bool}            # set: no light leaves, whatever the source does
    frames::Int                              # frames the commands took
    last_tag::Any                            # what :tag's execute received
    gate::Union{Nothing,Gate}
    safe_calls::Threads.Atomic{Int}          # make_safe! calls, from any thread
    safe_at::Int                             # events logged when make_safe! last ran on the body thread
    lit_while_stopped::Threads.Atomic{Int}   # light-on steps begun while STOP was latched
    core_calls::Threads.Atomic{Int}          # command_core calls, from any thread
    safe_hook::Union{Nothing,Function}       # a test's action at the start of make_safe! (body thread only)
    safe_return::Any                         # what make_safe! returns: `nothing`, as the contract asks, unless a test sets it
end

Agent.command_core(s::SimScope) = (Threads.atomic_add!(s.core_calls, 1); s.core)
# make_safe!: the inhibit, an atomic, so it is safe from any thread, beside a command that switches the source.
function Agent.make_safe!(s::SimScope)
    h = s.safe_hook
    h === nothing || h(s)
    s.inhibit[] = true
    _note_safe!(s)
    return s.safe_return
end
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
register_command!(SIM_COMMANDS, :move, [CommandArg(:xy, Tuple{Float64,Float64}, "stage target (x, y)")],
    "Move the stage.", false, (s, a) -> CommandPlan(; command=:move, moves=["stage to $(a[:xy])"]),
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
register_command!(SIM_COMMANDS, :count, [CommandArg(:k, Int, "any integer")], "Return k.", false,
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
# Free; a vector argument its plan does not quote. Its execute keeps what it received.
register_command!(SIM_COMMANDS, :tag, [CommandArg(:v, Vector{Int}, "values")], "Keep a vector.", false,
    (s, a) -> CommandPlan(; command=:tag, moves=["keep a value"]),
    (s, a) -> (s.last_tag = a[:v]; nothing))
# Free; an optional argument.
register_command!(SIM_COMMANDS, :pick, [CommandArg(:n, Union{Nothing,Int}, "a frame, or nothing")], "Pick a frame.",
    false, (s, a) -> CommandPlan(; command=:pick, moves=["pick a frame"]), (s, a) -> (s.last_tag = a[:n]; nothing))
# Two free commands whose plans are the same but for the command's name.
register_command!(SIM_COMMANDS, :twin_a, CommandArg[], "One of two.", false,
    (s, a) -> CommandPlan(; command=:twin_a, moves=["the same move"]), (s, a) -> :a)
register_command!(SIM_COMMANDS, :twin_b, CommandArg[], "The other.", false,
    (s, a) -> CommandPlan(; command=:twin_b, moves=["the same move"]), (s, a) -> :b)
# Confirm-class, emits: turns the light on at every step, each immediately after check_abort. Held after its first
# light-on step, before its next checkpoint.
register_command!(SIM_COMMANDS, :lit_scan, [CommandArg(:n, Int, "frames")], "n frames with the light on.", true,
    (s, a) -> CommandPlan(; command=:lit_scan, moves=["light on, camera: $(a[:n]) frames"], emits=true),
    function (s, a)
        for k in 1:a[:n]
            check_abort(s)
            light_on!(s)
            stopped(s) && Threads.atomic_add!(s.lit_while_stopped, 1)
            _frame!(s)
            k == 1 && _pass_gate!(s)
        end
        light_off!(s)
        return s.frames
    end)
# Confirm-class, emits: one light step, held AFTER its checkpoint and before it turns the light on.
register_command!(SIM_COMMANDS, :lit_step, CommandArg[], "One frame with the light on.", true,
    (s, a) -> CommandPlan(; command=:lit_step, moves=["light on, camera: one frame"], emits=true),
    function (s, a)
        check_abort(s)
        _pass_gate!(s)
        light_on!(s)
        _frame!(s)
        check_abort(s)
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
# Confirm-class, emits: lit frames; on an abort it returns what it took, a result SimScope's is_aborted (the default)
# does not count as an abort.
register_command!(SIM_COMMANDS, :partial, [CommandArg(:n, Int, "frames")], "Lit frames; returns what it took.", true,
    (s, a) -> CommandPlan(; command=:partial, moves=["light on, camera: up to $(a[:n]) frames"], emits=true),
    function (s, a)
        k = 0
        try
            for _ in 1:a[:n]
                check_abort(s)
                light_on!(s)
                _frame!(s)
                k += 1
                k == 1 && _pass_gate!(s)
            end
        catch e
            e isa Aborted || rethrow()
            return (partial=k,)
        end
        light_off!(s)
        return (partial=k,)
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
register_abort_command!(SIM_COMMANDS)
register_grant_command!(SIM_COMMANDS)

"A SimScope on fresh simulated devices: a 40 x 30 camera (frames are 30 x 40, `[y, x]`), a 2D stage at the origin."
simscope(; table::CommandTable=SIM_COMMANDS) =
    SimScope(CommandCore(; table), SimCamera(; exposure_time=0.0, roi=CameraROI(1, 1, 40, 30)), SimStage2d(), SimLight(),
        Threads.Atomic{Bool}(false), 0, nothing, nothing, Threads.Atomic{Int}(0), 0, Threads.Atomic{Int}(0),
        Threads.Atomic{Int}(0), nothing, nothing)

# ---------------------------------------------------------------- FocusScope: an instrument with a focusing phase

mutable struct FocusScope <: MC.AbstractSystem
    core::CommandCore
    light::SimLight                          # the excitation laser
    lamp::SimLight                           # the transmitted-light lamp the focusing phase uses
    inhibit::Threads.Atomic{Bool}            # the beam-safe line
    phase::Symbol                            # :idle or :focusing (the focus lock runs on after :focus returns)
    steps::Int
    gate::Union{Nothing,Gate}
    safe_calls::Threads.Atomic{Int}
    safe_at::Int
    lamp_fails::Threads.Atomic{Bool}         # the lamp does not answer: make_safe! reports it
    safe_interrupted::Threads.Atomic{Bool}   # make_safe! is interrupted before it acts
    classifier::Symbol                       # is_aborted: :full, :narrow (its own records only), :throws, :interrupts
    after::Symbol                            # after_execute: :full, :drops (returns nothing in place of the result), or
                                             # :interrupts (throws an InterruptException)
    classified_after_safe::Vector{Int}       # safe_calls at each is_aborted call
    lit_while_stopped::Threads.Atomic{Int}
end

Agent.command_core(s::FocusScope) = s.core
_stop_focusing!(s::FocusScope) = (MC.light_off(s.lamp); s.phase = :idle; nothing)

# make_safe!: beam safe first (the inhibit: an atomic, safe from any thread). On the body thread also the lamp off
# and the phase reset; every step is tried, and the failures are thrown together.
function Agent.make_safe!(s::FocusScope)
    s.safe_interrupted[] && throw(InterruptException())
    s.inhibit[] = true
    _note_safe!(s)
    on_body_thread() || return nothing
    failures = String[]
    try
        s.lamp_fails[] && error("the lamp does not answer")
        MC.light_off(s.lamp)
    catch e
        push!(failures, "lamp off: " * sprint(showerror, e))
    end
    s.phase = :idle
    isempty(failures) || error("make_safe! incomplete: " * join(failures, "; "))
    return nothing
end

# after_execute: an abort that arrived while the focusing phase runs, after the command's last checkpoint, stops
# focusing and is then reported.
function Agent.after_execute(s::FocusScope, c::Command, args, result)   # as the docs page writes it
    s.after === :drops && return nothing
    s.after === :interrupts && throw(InterruptException())
    s.phase === :focusing || return result
    try
        check_abort(s)
    catch
        _stop_focusing!(s)
        rethrow()
    end
    return result
end

# is_aborted: a command may report its abort by its result, a NamedTuple with `status = :aborted`. `:narrow` knows
# only those records, not the layer's Aborted.
function Agent.is_aborted(s::FocusScope, x)
    push!(s.classified_after_safe, s.safe_calls[])
    s.classifier === :throws && error("simulated classifier failure")
    s.classifier === :interrupts && throw(InterruptException())
    record = x isa NamedTuple && get(x, :status, nothing) === :aborted
    return s.classifier === :narrow ? record : (x isa Aborted || record)
end

MC.initialize(s::FocusScope) = (MC.initialize(s.light); MC.initialize(s.lamp); light_off!(s); MC.light_off(s.lamp); nothing)
MC.shutdown(s::FocusScope) = (light_off!(s); _stop_focusing!(s); MC.shutdown(s.light); MC.shutdown(s.lamp); nothing)

const FOCUS_COMMANDS = CommandTable()
# The focusing phase: the lamp on, n focus steps with no checkpoint (the routine cannot stop part way), and the focus
# lock left running. Not emitting, in this instrument's judgment: the lamp is transmitted light.
register_command!(FOCUS_COMMANDS, :focus, [CommandArg(:n, Int, "focus steps")], "Focus with the lamp.", false,
    (s, a) -> CommandPlan(; command=:focus, moves=["lamp on, $(a[:n]) focus steps"]),
    function (s, a)
        s.phase = :focusing
        MC.light_on(s.lamp)
        for k in 1:a[:n]
            s.steps += 1
            k == 1 && _pass_gate!(s)
        end
        return :focusing
    end)
register_command!(FOCUS_COMMANDS, :unfocus, CommandArg[], "End the focusing phase.", false,
    (s, a) -> CommandPlan(; command=:unfocus, moves=["lamp off"]), (s, a) -> _stop_focusing!(s))
register_command!(FOCUS_COMMANDS, :steps, [CommandArg(:n, Int, "steps")], "n steps, a checkpoint before each.", false,
    (s, a) -> CommandPlan(; command=:steps, moves=["$(a[:n]) steps"]),
    (s, a) -> for k in 1:a[:n]
        check_abort(s)
        s.steps += 1
        k == 1 && _pass_gate!(s)
    end)
# Serialized, with no moves: STOP must refuse it although it looks like a read.
register_command!(FOCUS_COMMANDS, :tally, CommandArg[], "The step count, as a serialized command.", false,
    (s, a) -> CommandPlan(; command=:tally), (s, a) -> s.steps)
register_command!(FOCUS_COMMANDS, :lit_steps, [CommandArg(:n, Int, "steps")], "n steps with the laser on.", true,
    (s, a) -> CommandPlan(; command=:lit_steps, moves=["laser on, $(a[:n]) steps"], emits=true),
    function (s, a)
        for k in 1:a[:n]
            check_abort(s)
            light_on!(s)
            stopped(s) && Threads.atomic_add!(s.lit_while_stopped, 1)
            s.steps += 1
            k == 1 && _pass_gate!(s)
        end
        light_off!(s)
        return s.steps
    end)
# Confirm-class, emits: catches its abort and reports it by its result.
register_command!(FOCUS_COMMANDS, :acquire, [CommandArg(:n, Int, "steps")], "Steps with the laser on until aborted.",
    true, (s, a) -> CommandPlan(; command=:acquire, moves=["laser on, up to $(a[:n]) steps"], emits=true),
    function (s, a)
        try
            for k in 1:a[:n]
                check_abort(s)
                light_on!(s)
                s.steps += 1
                k == 1 && _pass_gate!(s)
            end
        catch e
            e isa Aborted || rethrow()
            return (status=:aborted, steps=s.steps)
        end
        light_off!(s)
        return (status=:done, steps=s.steps)
    end)
# Confirm-class, emits: the laser comes on, then the camera fails.
register_command!(FOCUS_COMMANDS, :lit_fail, CommandArg[], "Laser on, then a camera timeout.", true,
    (s, a) -> CommandPlan(; command=:lit_fail, moves=["laser on, one step"], emits=true),
    (s, a) -> (check_abort(s); light_on!(s); error("simulated camera timeout")))
# Confirm-class, emits: the laser comes on, then the instrument's own interlock trips; it reports the abort by its
# result, with no abort requested.
register_command!(FOCUS_COMMANDS, :lit_trip, CommandArg[], "Laser on, then an interlock trip.", true,
    (s, a) -> CommandPlan(; command=:lit_trip, moves=["laser on, one step"], emits=true),
    (s, a) -> (check_abort(s); light_on!(s); (status=:aborted, steps=s.steps)))
# Confirm-class, emits: returns the Aborted its checkpoint threw, rather than throwing it.
register_command!(FOCUS_COMMANDS, :lit_return, [CommandArg(:n, Int, "steps")], "Steps with the laser on.", true,
    (s, a) -> CommandPlan(; command=:lit_return, moves=["laser on, up to $(a[:n]) steps"], emits=true),
    function (s, a)
        for k in 1:a[:n]
            try
                check_abort(s)
            catch e
                e isa Aborted && return e
                rethrow()
            end
            light_on!(s)
            s.steps += 1
            k == 1 && _pass_gate!(s)
        end
        light_off!(s)
        return s.steps
    end)
register_command!(FOCUS_COMMANDS, :flash, CommandArg[], "Laser on beside another command: never allowed.", true,
    (s, a) -> CommandPlan(; command=:flash, moves=["laser on"], emits=true),
    (s, a) -> (check_abort(s); light_on!(s)); serialized=false)
register_command!(FOCUS_COMMANDS, :peek, CommandArg[], "The step count.", false,
    (s, a) -> CommandPlan(; command=:peek), (s, a) -> s.steps; serialized=false)
register_command!(FOCUS_COMMANDS, :nudge, CommandArg[], "One step, beside another command.", false,
    (s, a) -> CommandPlan(; command=:nudge, moves=["steps + 1"]), (s, a) -> (s.steps += 1); serialized=false)
register_abort_command!(FOCUS_COMMANDS)
register_grant_command!(FOCUS_COMMANDS)

"A FocusScope on a fresh simulated laser and lamp."
focusscope(; table::CommandTable=FOCUS_COMMANDS) = FocusScope(CommandCore(; table), SimLight(), SimLight(; unique_id="Lamp"),
    Threads.Atomic{Bool}(false), :idle, 0, nothing, Threads.Atomic{Int}(0), 0, Threads.Atomic{Bool}(false),
    Threads.Atomic{Bool}(false), :full, :full, Int[], Threads.Atomic{Int}(0))

# The commands that play the same part in each fixture, for the tests that run on both.
roles(::SimScope) = (serialized=:scan, quiet=:count, quiet_args=(k=1,), lit=:lit_scan, read=:peek, moving=:nudge)
roles(::FocusScope) = (serialized=:steps, quiet=:tally, quiet_args=NamedTuple(), lit=:lit_steps, read=:peek, moving=:nudge)

end # module AgentFixture
