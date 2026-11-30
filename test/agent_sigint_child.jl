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

"Run `f()` with `sys`'s event log teed to a fresh file; return what `f` returned and the kinds the file received."
function with_tee(f, sys)
    log, path = AG.event_log(sys), tempname()
    io = open(path, "w")
    log.tee[] = io
    out = try
        f()
    finally
        log.tee[] = nothing
        close(io)
    end
    kinds = [Symbol(split(l, '\t')[3]) for l in eachline(path)]
    rm(path)
    return out, kinds
end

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

    # The layer's :abort, with a command held, and a real SIGINT that correct code keeps deferred, observed after the
    # abort's terminal report through a writable tee. Three cases:
    # - immediately before the abort's final STOP read, with the default on_abort: nothing reopens interrupts in the
    #   abort's region, so the interrupt arrives as the region ends, after the arrival and success records;
    # - the same read, with an on_abort of the instrument's: the interrupt arrives as interrupts reopen for on_abort,
    #   before it is entered, so on_abort does not run and the abort records its failure;
    # - after the instrument's on_abort returned, before the layer reads that: the interrupt arrives as the region
    #   ends, after the success record.
    # The final STOP read is chosen by its role, the first inside the layer's steps (the check before any
    # confirmation runs outside them). These checks run the three cases above, the default on_abort and an
    # instrument's that returns nothing, each through the terminal record reaching the tee; the failure branch of an
    # instrument's on_abort (one that returns a value) is not run with a pending signal. One limit: code moved ahead
    # of its test point (the latch read cached in a local before `:stop_read`) is outside what any one test point can
    # see.
    function abort_with_sigint(point; on_abort=nothing)
        on_abort === nothing ? AG.register_abort_command!(t) : AG.register_abort_command!(t; on_abort)
        g = AF.hold!(sys)
        job = AG.start_job!(r, :scan, () -> caught(() -> Base.invokelatest(AG.run_command, sys, :scan; n=1000)))
        wait(g.reached)
        fired = Ref(false)
        MOVED_HOOK[] = () -> !fired[] && (point !== :stop_read || AG._in_layer_step()) &&
                             (fired[] = true; sigint(); spin(0.3))
        @eval AG _test_point(s::Symbol) = (s === $(QuoteNode(point)) && Main.MOVED_HOOK[](); nothing)
        n = nevents(sys)
        e, teed = with_tee(sys) do
            caught(() -> Base.invokelatest(AG.run_command, sys, :abort))
        end
        @eval AG _test_point(::Symbol) = nothing
        held, kinds = AG.running_command(sys), kinds_after(sys, n)
        notify(g.go)
        ended = fetch(job)
        out = (; fired=fired[], e, held, kinds, teed, ended, freed=free(sys), clear=!AF.stopped(sys))
        AF.release!(sys)
        return out
    end
    cooldown()
    a = abort_with_sigint(:stop_read)
    check("a SIGINT at the abort's final STOP read: InterruptException after its records, which the tee received",
        a.fired && a.e isa InterruptException && a.held === :scan &&
        a.kinds == a.teed == [:abort_requested, :command_done])
    check("a SIGINT at the abort's final STOP read: the command stops, its slot is freed, STOP clear",
        a.ended isa AG.Aborted && a.freed && a.clear)
    cooldown()
    calls = Ref(0)
    a = abort_with_sigint(:stop_read; on_abort=s -> (calls[] += 1; nothing))
    check("... with an on_abort of the instrument's: it does not run, and the abort's failure is recorded and teed",
        a.fired && calls[] == 0 && a.e isa InterruptException && a.held === :scan &&
        a.kinds == a.teed == [:abort_requested, :command_failed])
    check("... with an on_abort of the instrument's: the command stops, its slot is freed, STOP clear",
        a.ended isa AG.Aborted && a.freed && a.clear)
    cooldown()
    calls[] = 0
    a = abort_with_sigint(:returned; on_abort=s -> (calls[] += 1; nothing))
    check("a SIGINT after the instrument's on_abort returned: InterruptException after its records, teed",
        a.fired && calls[] == 1 && a.e isa InterruptException && a.held === :scan &&
        a.kinds == a.teed == [:abort_requested, :command_done])
    check("a SIGINT after the instrument's on_abort returned: the command stops, its slot is freed, STOP clear",
        a.ended isa AG.Aborted && a.freed && a.clear)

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
