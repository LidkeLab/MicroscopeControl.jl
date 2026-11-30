# Run by agent_commands.jl in a child Julia process, so that this process's signal setting and any late signal stay
# here: real SIGINTs sent to this process at each point of a serialized command's end, on simulated devices. It prints
# one line per check, `CHECK<TAB><label><TAB>true|false`, and `DONE` once every check has run. Unix only (`kill`).
# Nothing in a check yields unless the check says so, so a deferred interrupt is delivered in the caller's task; the
# general rule is the API page's "Where an interrupt lands".

using MicroscopeControl

Base.exit_on_sigint(false)                       # a script exits at SIGINT unless told otherwise

include(joinpath(@__DIR__, "agent_fixture.jl"))
const AG = MicroscopeControl.Agent
const AF = AgentFixture
const CL = Base.CoreLogging

check(label, ok) = (println("CHECK\t", label, "\t", ok === true); flush(stdout); nothing)
caught(f) = try
    f()
    nothing
catch e
    e
end
nevents(sys) = length(AG.event_log(sys).events)
kinds_after(sys, n) = [e.kind for e in AG.event_log(sys).events[n+1:end]]
confirmed(sys, name; kw...) = AG.Confirmation("operator", AG.run_command(sys, name; dry_run=true, kw...))
unlatch!(sys) = (AG.command_core(sys).flags.stopped[] = false; AF.release!(sys); nothing)
free(s) = AG.running_command(s) === nothing

# The signal Ctrl-C sends, to this process: Julia's signal thread takes it and has it thrown on thread 1 at a
# safepoint where interrupts are not deferred.
sigint() = ccall(:kill, Cint, (Cint, Cint), getpid(), 2)
"Wait `seconds` at safepoints, in Julia code: where interrupts are enabled, an interrupt ends the wait early."
function spin(seconds)
    t0 = time()
    while time() - t0 < seconds
        GC.safepoint()
    end
end
# Julia forces an interrupt through the deferral when SIGINTs come quickly (each adds weight that decays over about a
# second), so the checks wait between them. A forced interrupt is not sent here: Julia throws it from its signal
# handler at whatever instruction is running, which can leave the process deadlocked, so no check of it can be
# deterministic. The layer's handling of one at each of its own steps is tested in agent_commands.jl, by a stand-in.
cooldown() = sleep(2.0)

# What the layer's `:moved` test point does in this process (see the movement check below).
const MOVED_HOOK = Ref{Function}(() -> nothing)

# A logger that runs `act()` at the event log's report of a failed write of an event of kind `kind`.
struct AtKindLogger <: CL.AbstractLogger
    kind::Symbol
    act::Function
end
CL.min_enabled_level(::AtKindLogger) = CL.Debug
CL.shouldlog(::AtKindLogger, args...) = true
CL.catch_exceptions(::AtKindLogger) = false
CL.handle_message(l::AtKindLogger, args...; kwargs...) = (get(kwargs, :kind, nothing) === l.kind && l.act(); nothing)

function main()
    t = copy(AF.SIM_COMMANDS)
    AG.register_command!(t, :lit_sigint, AG.CommandArg[], "Light on, then a SIGINT.", true,
        (s, a) -> AG.CommandPlan(; command=:lit_sigint, moves=["light on"], emits=true),
        (s, a) -> (AF.light_on!(s); sigint(); spin(10.0); :not_reached))
    AG.register_command!(t, :lit_sigint_fail, AG.CommandArg[], "Light on, a SIGINT, then a camera timeout.", true,
        (s, a) -> AG.CommandPlan(; command=:lit_sigint_fail, moves=["light on"], emits=true),
        (s, a) -> (AF.light_on!(s); sigint(); error("simulated camera timeout")))
    AG.register_command!(t, :lit_abort, AG.CommandArg[], "Light on, then the layer's own abort is thrown.", true,
        (s, a) -> AG.CommandPlan(; command=:lit_abort, moves=["light on"], emits=true),
        (s, a) -> (AF.light_on!(s); throw(AG.Aborted())))
    sys = AF.simscope(; table=t)
    MicroscopeControl.initialize(sys)

    cooldown()
    # in execute, where interrupts are enabled: thrown there, and the end makes the instrument safe
    safe0, n = sys.safe_calls[], nevents(sys)
    e = caught(() -> AG.run_command(sys, :lit_sigint; confirmed=confirmed(sys, :lit_sigint)))
    check("in execute: InterruptException, dark, made safe once", e isa InterruptException && !AF.emitting(sys) &&
        sys.safe_calls[] - safe0 == 1)
    check("in execute: one terminal event, slot free, STOP clear",
        kinds_after(sys, n) == [:command_start, :command_failed] && free(sys) && !AF.stopped(sys))
    AF.release!(sys)

    cooldown()
    # as execute fails, before the cleanup: the cleanup runs with interrupts deferred (its wait lets the signal be
    # taken there), and the interrupt is delivered after it
    sys.safe_hook = s -> spin(0.3)
    safe0, n = sys.safe_calls[], nevents(sys)
    e = caught(() -> AG.run_command(sys, :lit_sigint_fail; confirmed=confirmed(sys, :lit_sigint_fail)))
    check("as execute fails: InterruptException, dark, made safe once", e isa InterruptException && !AF.emitting(sys) &&
        sys.safe_calls[] - safe0 == 1)
    check("as execute fails: one terminal event, slot free, STOP clear",
        kinds_after(sys, n) == [:command_start, :command_failed] && free(sys) && !AF.stopped(sys))
    AF.release!(sys)

    cooldown()
    # inside make_safe!: deferred, so make_safe! is not cut short (the inhibit it sets after its wait is set), and the
    # interrupt is delivered after it
    sys.safe_hook = s -> (sigint(); spin(0.3))
    safe0, n = sys.safe_calls[], nevents(sys)
    e = caught(() -> AG.run_command(sys, :lit_fail; confirmed=confirmed(sys, :lit_fail)))
    check("inside make_safe!: InterruptException, make_safe! not cut short", e isa InterruptException &&
        !AF.emitting(sys) && sys.safe_calls[] - safe0 == 1)
    check("inside make_safe!: one terminal event, slot free, STOP clear",
        kinds_after(sys, n) == [:command_start, :command_failed] && free(sys) && !AF.stopped(sys))
    AF.release!(sys)

    cooldown()
    # inside make_safe!, which then fails (a stuck shutter): STOP latched all the same, and the next move refused
    sys.safe_hook = s -> (sigint(); spin(0.3); error("simulated shutter stuck"))
    n = nevents(sys)
    e = caught(() -> AG.run_command(sys, :lit_fail; confirmed=confirmed(sys, :lit_fail)))
    check("inside a failing make_safe!: InterruptException, STOP latched, slot free",
        e isa InterruptException && AF.stopped(sys) && free(sys))
    check("inside a failing make_safe!: the failure and the end recorded",
        kinds_after(sys, n) == [:command_start, :make_safe_failed, :command_failed])
    check("inside a failing make_safe!: the next move refused",
        caught(() -> AG.run_command(sys, :move; xy=(1.0, 1.0))) isa AG.Stopped && sys.stage.real_x == 0.0)
    sys.safe_hook = nothing
    unlatch!(sys)

    cooldown()
    # inside make_safe! after execute threw the layer's own Aborted: the layer recognizes it with interrupts still
    # deferred, so the end is recorded as the abort it is, and the interrupt is delivered after it
    sys.safe_hook = s -> (sigint(); spin(0.3))
    safe0, n = sys.safe_calls[], nevents(sys)
    e = caught(() -> AG.run_command(sys, :lit_abort; confirmed=confirmed(sys, :lit_abort)))
    check("an Aborted, interrupted in make_safe!: InterruptException, dark, made safe once",
        e isa InterruptException && !AF.emitting(sys) && sys.safe_calls[] - safe0 == 1)
    check("an Aborted, interrupted in make_safe!: recorded as aborted, slot free, STOP clear",
        kinds_after(sys, n) == [:command_start, :command_aborted] && free(sys) && !AF.stopped(sys))
    sys.safe_hook = nothing
    AF.release!(sys)

    cooldown()
    # in the last steps of a command that needed no cleanup (as its end is logged): delivered once the slot is free,
    # after the end decided its cleanup, so it reaches the caller and the command's result and terminal event stand
    once = Ref(true)
    log = AG.event_log(sys)
    path = tempname()
    touch(path)
    io = open(path, "r")                          # every write to the tee fails, so each event reports an @error
    log.tee[] = io
    safe0, n = sys.safe_calls[], nevents(sys)
    e = CL.with_logger(AtKindLogger(:command_done, () -> once[] && (once[] = false; sigint(); spin(0.3)))) do
        caught(() -> AG.run_command(sys, :laser_on; confirmed=confirmed(sys, :laser_on)))
    end
    log.tee[] = nothing
    close(io)
    rm(path)
    check("after the end: InterruptException, the command's result stands, no new cleanup",
        e isa InterruptException && AF.emitting(sys) && sys.safe_calls[] == safe0)
    check("after the end: one terminal event, slot free", kinds_after(sys, n) == [:command_start, :command_done] &&
        free(sys) && !AF.stopped(sys))
    AF.release!(sys)

    # as the layer's :abort records its arrival (deferred), with an on_abort of the instrument's: the abort is armed; the
    # interrupt is delivered as interrupts reopen for on_abort, before it is entered, so it is not marked outstanding
    # and STOP stays clear; the call is recorded as failed by the interrupt, and its count is undone, so the command's
    # end frees the slot
    cooldown()
    AG.register_abort_command!(t; on_abort=s -> nothing)
    r = AG.CommandRunner()
    g = AF.hold!(sys)
    job = AG.start_job!(r, :scan, () -> caught(() -> AG.run_command(sys, :scan; n=1000)))
    wait(g.reached)
    once = Ref(true)
    path = tempname()
    touch(path)
    io = open(path, "r")
    log.tee[] = io
    n = nevents(sys)
    e = CL.with_logger(AtKindLogger(:abort_requested, () -> once[] && (once[] = false; sigint(); spin(0.3)))) do
        caught(() -> AG.run_command(sys, :abort))
    end
    log.tee[] = nothing
    close(io)
    rm(path)
    check("abort, interrupted at its arrival: InterruptException, the abort armed",
        e isa InterruptException && AG.running_command(sys) === :scan)
    check("abort, interrupted at its arrival: recorded as failed by the interrupt, not by on_abort",
        kinds_after(sys, n) == [:abort_requested, :command_failed] &&
        !occursin("on_abort", AG.event_log(sys).events[end].message))
    notify(g.go)
    check("abort, interrupted at its arrival: the command stops, its slot is freed, STOP clear",
        fetch(job) isa AG.Aborted && free(sys) && !AF.stopped(sys))
    AF.release!(sys)

    cooldown()
    # an unserialized movement whose run overlapped an on_abort, with a SIGINT as its end decides the overlap: the end
    # is deferred, so its terminal record is kept, as the abort it is, and the interrupt reaches the caller after it
    ab_in, ab_go, mv_in, mv_go = Base.Event(), Base.Event(), Base.Event(), Base.Event()
    AG.register_abort_command!(t; on_abort=s -> (notify(ab_in); wait(ab_go); nothing))
    AG.register_command!(t, :nudge_wait, AG.CommandArg[], "Stage x + 0.1, after a pause.", false,
        (s, a) -> AG.CommandPlan(; command=:nudge_wait, moves=["stage x + 0.1"]),
        (s, a) -> (notify(mv_in); wait(mv_go); AF._move!(s, s.stage.real_x + 0.1, s.stage.real_y)); serialized=false)
    once = Ref(true)
    MOVED_HOOK[] = () -> once[] && (once[] = false; sigint(); spin(0.3))
    @eval AG _test_point(s::Symbol) = (s === :moved && Main.MOVED_HOOK[](); nothing)
    g = AF.hold!(sys)
    job = AG.start_job!(r, :scan, () -> caught(() -> Base.invokelatest(AG.run_command, sys, :scan; n=1000)))
    wait(g.reached)
    mt = @async caught(() -> Base.invokelatest(AG.run_command, sys, :nudge_wait))
    wait(mv_in)
    at = @async caught(() -> Base.invokelatest(AG.run_command, sys, :abort))
    wait(ab_in)
    notify(g.go)
    fetch(job)
    n = nevents(sys)
    notify(mv_go)
    e = fetch(mt)
    check("a movement's end, interrupted: InterruptException, after its record", e isa InterruptException)
    check("a movement's end, interrupted: its terminal record kept, as an abort",
        kinds_after(sys, n) == [:command_aborted])
    notify(ab_go)
    fetch(at)
    @eval AG _test_point(::Symbol) = nothing
    AF.release!(sys)

    cooldown()
    # a reporter that calls run_command from inside an unserialized command's end: refused, so the confirmed light-on
    # never starts and the light never comes on; a SIGINT sent meanwhile reaches the caller after the record
    once = Ref(true)
    got = Any[]
    conf = confirmed(sys, :laser_on)
    path = tempname()
    touch(path)
    io = open(path, "r")
    log.tee[] = io
    n = nevents(sys)
    e = CL.with_logger(AtKindLogger(:command_done, () -> once[] && (once[] = false;
            push!(got, caught(() -> AG.run_command(sys, :laser_on; confirmed=conf))); sigint(); spin(0.3)))) do
        caught(() -> AG.run_command(sys, :peek))
    end
    log.tee[] = nothing
    close(io)
    rm(path)
    check("a reporter's run_command: refused, and the light never came on",
        length(got) == 1 && got[1] isa AG.ReentryRefused && !AF.emitting(sys))
    check("a reporter's run_command: the reported command's record kept, the interrupt after it",
        e isa InterruptException && kinds_after(sys, n) == [:command_done] && !AF.stopped(sys) && free(sys))

    cooldown()
    # a SIGINT as an unserialized command passes its final admission checks: they run inside its deferred region, so
    # it is delivered as its execute is entered, and the command leaves its record before the interrupt reaches the
    # caller
    once = Ref(true)
    MOVED_HOOK[] = () -> once[] && (once[] = false; sigint(); spin(0.3))
    @eval AG _test_point(s::Symbol) = (s === :admitted && Main.MOVED_HOOK[](); nothing)
    n = nevents(sys)
    x0 = sys.stage.real_x
    e = caught(() -> Base.invokelatest(AG.run_command, sys, :nudge))
    @eval AG _test_point(::Symbol) = nothing
    check("a SIGINT at admission: InterruptException, and the admitted command's record kept",
        e isa InterruptException && kinds_after(sys, n) == [:command_failed] && sys.stage.real_x == x0)

    cooldown()
    # a SIGINT sent immediately before the layer's :abort reads the STOP latch in its final admission check (its second
    # STOP check: the first comes before any confirmation), with a command held. With the default on_abort nothing
    # reopens interrupts in the abort's deferred region, so the signal stays pending until the region ends: the abort
    # arms the command's abort and records its arrival and its end before the interrupt arrives. Interrupts reopened
    # anywhere from the read to the region's end deliver it early, with no record, and fail these checks
    AG.register_abort_command!(t)
    g = AF.hold!(sys)
    job = AG.start_job!(r, :scan, () -> caught(() -> Base.invokelatest(AG.run_command, sys, :scan; n=1000)))
    wait(g.reached)
    reads = Ref(0)
    MOVED_HOOK[] = () -> (reads[] += 1) == 2 && (sigint(); spin(0.3))
    @eval AG _test_point(s::Symbol) = (s === :stop_read && Main.MOVED_HOOK[](); nothing)
    n = nevents(sys)
    e = caught(() -> Base.invokelatest(AG.run_command, sys, :abort))
    @eval AG _test_point(::Symbol) = nothing
    check("a SIGINT at the abort's final STOP read: InterruptException, after the abort armed and recorded",
        reads[] == 2 && e isa InterruptException && AG.running_command(sys) === :scan &&
        kinds_after(sys, n) == [:abort_requested, :command_done] && AG.event_log(sys).events[n+1].message == "scan")
    notify(g.go)
    check("a SIGINT at the abort's final STOP read: the command stops, its slot is freed, STOP clear",
        fetch(job) isa AG.Aborted && free(sys) && !AF.stopped(sys))
    AF.release!(sys)

    check("no interrupt left over", caught(() -> spin(0.3)) === nothing)
    println("DONE")
    flush(stdout)
end

try
    main()
catch e
    println("CHECK\tthe child ran to its end\tfalse")
    showerror(stdout, e, catch_backtrace())
    println()
end
