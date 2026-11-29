# The instrument-agent layer's command machinery (MicroscopeControl.Agent) on simulated devices, in both modes of the
# system contract: AgentFixture.SimScope holds a CommandCore, AgentFixture.OwnScope has its own run_command.
#
# STOP itself (the body's `stop!`) is not part of this layer yet; these tests latch it as `stop!` does, through the
# system's AbortFlags (`stopped` and `abort` set, then `make_safe!`), from this thread or another.

include("agent_fixture.jl")

const AG = MicroscopeControl.Agent
const AF = AgentFixture

"The exception `f()` throws, or `nothing` when it returns."
caught(f) = try
    f()
    nothing
catch e
    e
end
"The kinds of the events `sys` logged after its first `n`."
kinds_after(sys, n::Int) = [e.kind for e in AG.event_log(sys).events[n+1:end]]
nevents(sys) = length(AG.event_log(sys).events)
"Latch STOP as the body's `stop!` does: both flags, then `make_safe!`."
latch!(sys) = (f = AG.abort_flags(sys); f.stopped[] = true; f.abort[] = true; AG.make_safe!(sys); nothing)
unlatch!(sys) = (f = AG.abort_flags(sys); f.stopped[] = false; f.abort[] = false; nothing)
"Confirm the plan `name` has now, as an operator would after its dry run."
confirmed(sys, name; kw...) = AG.Confirmation("operator", AG.run_command(sys, name; dry_run=true, kw...))

"""
Call `f()` from this task with its sticky flag cleared: a task on thread 1 that could move to another thread at its
next yield, which the layer must not trust. `f` must not yield.
"""
function unsticky(f)
    t = current_task()
    old = t.sticky
    t.sticky = false
    try
        return f()
    finally
        t.sticky = old
    end
end

"""
Run `f()` in a task off thread 1 and return `(threadid, value)`, or `nothing` when this process has no thread but 1
(Julia 1.11 with one thread; 1.12 and later start an interactive thread 1 and a default thread 2).
"""
function off_thread1(f)
    Threads.maxthreadid() > 1 || return nothing
    for _ in 1:500
        r = fetch(Threads.@spawn :default (Threads.threadid() == 1 ? nothing : (Threads.threadid(), f())))
        r === nothing || return r
    end
    error("no task landed off thread 1")
end

"Start `name` as a job on `r` and return its task; the task's value is the command's result or its exception."
function job!(r, sys, name; confirmed=nothing, kw...)
    t = AG.start_job!(r, name, () -> try
        AG.run_command(sys, name; confirmed, kw...)
    catch e
        e
    end)
    @test t isa Task
    return t
end

@testset "Instrument agent: commands" begin

    @testset "Plans, confirmations, commands and the table" begin
        p = AG.CommandPlan(; command=:x, moves=[:a, "b"])
        @test p.args == Dict{Symbol,Any}() && p.moves == ["a", "b"] && !p.emits && !p.needs_confirmation
        @test AG.CommandPlan(; command=:x, args=Dict(:n => 1)).args isa Dict{Symbol,Any}
        c = AG.Confirmation(SubString("operator", 1), p)
        @test c.by == "operator" && c.by isa String && c.plan === p && c.at isa AG.DateTime
        @test AG.Confirmation(; by="op", plan=p).by == "op"
        @test AG.CommandArg(; name=:n, type=Int).doc == ""

        t = AG.CommandTable()
        noop = (s, a) -> AG.CommandPlan(; command=:c, args=a)
        @test_throws ArgumentError AG.Command(; name=:c, doc="", confirm=(s, a) -> true, plan=noop, execute=noop)
        cmd = AG.register_command!(t, :c, [AG.CommandArg(:n, Int, "count")], "Conditional.", (s, a) -> a[:n] > 2, noop, noop;
            confirm_rule="n > 2")
        @test cmd isa AG.Command && t[:c] === cmd && cmd.serialized && cmd.confirm(nothing, Dict(:n => 3))
        AG.register_command!(t, :b, AG.CommandArg[], "Always.", true, noop, noop; serialized=false)
        AG.register_command!(t, :a, AG.CommandArg[], "Never.", false, noop, noop)
        d = AG.describe_commands(t)
        @test [x["name"] for x in d] == ["a", "b", "c"]
        @test [x["confirm"] for x in d] == ["never", "always", "n > 2"]
        @test d[3]["args"] == [Dict{String,Any}("name" => "n", "type" => "Int64", "doc" => "count")]
        replaced = AG.register_command!(t, :a, AG.CommandArg[], "Replaced.", false, noop, noop)
        @test t[:a] === replaced && length(t) == 3

        core = AG.CommandCore(; table=t)
        @test core.running === nothing && !core.flags.abort[] && !core.flags.stopped[] && isempty(core.events.events)
        @test AG.CommandCore(; table=t).flags !== core.flags       # every core its own flags
    end

    @testset "Arguments: ArgError kinds and convert_arg's closed rule" begin
        sys = AF.simscope()
        n = nevents(sys)
        e = caught(() -> AG.run_command(sys, :nope))
        @test e isa AG.ArgError && e.kind === :unknown_command && e.detail == "nope"
        e = caught(() -> AG.run_command(sys, :move; xy=(1.0, 2.0), z=1, w=2))
        @test e isa AG.ArgError && e.kind === :undeclared_keyword && e.detail == "w,z"
        e = caught(() -> AG.run_command(sys, :move))
        @test e isa AG.ArgError && e.kind === :missing_keyword && e.detail == "xy"
        e = caught(() -> AG.run_command(sys, :move; dry_run=true, xy=(1, true)))
        @test e isa AG.ArgError && e.kind === :bad_args && occursin("a Bool is not a Float64", e.detail)
        e = caught(() -> AG.run_command(sys, :count; k=true))       # a Bool is not a number
        @test e isa AG.ArgError && e.kind === :bad_args && occursin("k must be Integer", e.detail)
        @test nevents(sys) == n                                    # an argument refusal logs nothing
        @test AG.run_command(sys, :count; k=3) == 3
        @test AG.run_command(sys, :move; dry_run=true, xy=(1, 2.5)).args[:xy] === (1.0, 2.5)

        @test AG.convert_arg(Bool, true) === true
        @test AG.convert_arg(Any, false) === false
        for T in (Integer, Int, Real, Float64, Number)
            @test_throws ArgumentError AG.convert_arg(T, true)
        end
        @test AG.convert_arg(Float64, 1) === 1.0
        @test AG.convert_arg(Float32, 0.5) === 0.5f0
        @test AG.convert_arg(Real, 2) === 2
        @test_throws ArgumentError AG.convert_arg(Int, 1.5)
        @test_throws "a Symbol is not a String" AG.convert_arg(String, :x)
        @test AG.convert_arg(NTuple{2,Float64}, (1, 2.5)) === (1.0, 2.5)
        @test AG.convert_arg(NTuple{2,Float64}, [1, 2]) === (1.0, 2.0)
        @test_throws "expected 2 values, got 3" AG.convert_arg(NTuple{2,Float64}, (1, 2, 3))
        @test_throws ArgumentError AG.convert_arg(NTuple{2,Float64}, (1, false))
        @test AG.convert_arg(Vector{Float64}, (1, 2.0)) == [1.0, 2.0]
        @test AG.convert_arg(Vector{Float64}, (1, 2.0)) isa Vector{Float64}
    end

    @testset "Confirmations: required, and bound to the plan as it is now" begin
        sys = AF.simscope()
        MicroscopeControl.initialize(sys)
        n = nevents(sys)
        # confirm-class without a confirmation: refused and logged, nothing done
        e = caught(() -> AG.run_command(sys, :laser_power; mw=5.0))
        @test e isa AG.ConfirmationRequired && e.plan.needs_confirmation && sys.light.properties.power == 0.0
        @test kinds_after(sys, n) == [:command_refused]
        @test AG.run_command(sys, :laser_power; dry_run=true, mw=5.0).needs_confirmation
        @test !AG.run_command(sys, :rjog; dry_run=true, dx=1.0).needs_confirmation
        AG.run_command(sys, :laser_power; mw=5.0, confirmed=confirmed(sys, :laser_power; mw=5.0))
        @test sys.light.properties.power == 5.0
        @test occursin("confirmed by operator", AG.event_log(sys).events[end-1].message)

        # confirm-class: the state the plan quotes changed since it was confirmed
        c = confirmed(sys, :laser_power; mw=7.0)
        MicroscopeControl.setpower(sys.light, 6.0)
        e = caught(() -> AG.run_command(sys, :laser_power; mw=7.0, confirmed=c))
        @test e isa AG.ConfirmationMismatch && e.confirmed === c.plan && e.planned.moves == ["light power 6.0 -> 7.0 mW"]
        @test occursin("the plan of :laser_power changed since it was confirmed", sprint(showerror, e))
        @test sys.light.properties.power == 6.0
        # the same moves, but the plan now emits: the emits flag is bound too
        c = confirmed(sys, :laser_power; mw=7.0)
        MicroscopeControl.light_on(sys.light)
        e = caught(() -> AG.run_command(sys, :laser_power; mw=7.0, confirmed=c))
        @test e isa AG.ConfirmationMismatch && e.planned.moves == c.plan.moves && endswith(sprint(showerror, e), "[emits]")
        @test sys.light.properties.power == 6.0
        MicroscopeControl.light_off(sys.light)

        # a free command's confirmed plan is bound as well
        c = confirmed(sys, :rjog; dx=1.0)
        @test c.plan.moves == ["stage x 0.0 -> 1.0"]
        AG.run_command(sys, :move; xy=(5.0, 0.0))
        e = caught(() -> AG.run_command(sys, :rjog; dx=1.0, confirmed=c))
        @test e isa AG.ConfirmationMismatch && occursin("the plan of :rjog changed", sprint(showerror, e))
        @test sys.stage.real_x == 5.0
        @test AG.run_command(sys, :rjog; dx=1.0, confirmed=confirmed(sys, :rjog; dx=1.0)) == (6.0, 0.0)

        # the confirmation names the requested command, with its arguments
        e = caught(() -> AG.run_command(sys, :laser_power; mw=7.0, confirmed=confirmed(sys, :laser_on)))
        @test e isa AG.ConfirmationMismatch && occursin("the confirmation is for :laser_on", sprint(showerror, e))
        e = caught(() -> AG.run_command(sys, :laser_power; mw=8.0, confirmed=confirmed(sys, :laser_power; mw=7.0)))
        @test e isa AG.ConfirmationMismatch && occursin("not this call to :laser_power", sprint(showerror, e))
        @test sys.light.properties.power == 6.0 && !sys.light.properties.is_on
        @test count(==(:command_refused), kinds_after(sys, n)) == 6
        MicroscopeControl.shutdown(sys)

        # the same binding in a system with its own run_command
        own = AF.ownscope()
        c = confirmed(own, :lit_steps; n=1)
        @test_throws AG.ConfirmationMismatch AG.run_command(own, :lit_steps; n=2, confirmed=c)
        @test_throws AG.ConfirmationRequired AG.run_command(own, :lit_steps; n=1)
        @test own.steps == 0
    end

    @testset "One serialized command at a time; abort; the stale-abort clear" begin
        sys = AF.simscope()
        MicroscopeControl.initialize(sys)
        r = AG.CommandRunner()
        n = nevents(sys)
        t = job!(r, sys, :scan; n=1000)
        sleep(0.1)
        @test AG.running_command(sys) === :scan && r.busy[]
        e = caught(() -> AG.run_command(sys, :move; xy=(1.0, 1.0)))
        @test e isa AG.CommandBusy && e.command === :move && e.running === :scan
        @test AG.run_command(sys, :peek) == (0.0, 0.0)              # unserialized: runs beside it
        safe0 = sys.safe_calls[]
        @test AG.run_command(sys, :abort) === nothing
        @test fetch(t) isa AG.Aborted
        @test sys.safe_calls[] - safe0 == 1 && !sys.light.properties.is_on
        @test 0 < sys.frames < 1000
        @test AG.running_command(sys) === nothing && !AG.abort_flags(sys).abort[] && !r.busy[]
        k = kinds_after(sys, n)
        @test k[1] === :command_start && :command_refused in k && :command_aborted in k

        # an abort requested while nothing runs is stale: the next serialized command clears it and runs
        AG.request_abort!(sys)
        n = nevents(sys)
        @test AG.run_command(sys, :count; k=4) == 4
        @test kinds_after(sys, n) == [:abort_ignored, :command_start, :command_done]
        @test AG.event_log(sys).events[n+1].message == "stale, nothing was running"
        @test !AG.abort_flags(sys).abort[]

        # an abort that arrives after the last checkpoint is logged and cleared, not carried to the next command
        late = copy(AF.SIM_COMMANDS)
        AG.register_command!(late, :late, AG.CommandArg[], "Its abort arrives after its last checkpoint.", false,
            (s, a) -> AG.CommandPlan(; command=:late, args=a), (s, a) -> (AG.request_abort!(s); :finished))
        s2 = AF.simscope(; table=late)
        @test AG.run_command(s2, :late) === :finished
        @test kinds_after(s2, 0) == [:command_start, :command_done, :abort_ignored]
        @test AG.event_log(s2).events[end].message == "arrived after :late's last checkpoint"
        @test !AG.abort_flags(s2).abort[] && AG.running_command(s2) === nothing

        # a command that throws: logged with its error, rethrown, the slot freed
        AG.register_command!(late, :boom, AG.CommandArg[], "Throws.", false,
            (s, a) -> AG.CommandPlan(; command=:boom, args=a), (s, a) -> error("simulated failure"))
        e = caught(() -> AG.run_command(s2, :boom))
        @test e isa ErrorException && AG.event_log(s2).events[end].kind === :command_failed
        @test occursin("simulated failure", AG.event_log(s2).events[end].message) && AG.running_command(s2) === nothing
        MicroscopeControl.shutdown(sys)
    end

    for build in (AF.simscope, AF.ownscope)
        sys = build()
        mode = sys isa AF.SimScope ? "CommandCore" : "own run_command"
        role = AF.roles(sys)
        @testset "STOP latched and the unserialized rule ($mode)" begin
            MicroscopeControl.initialize(sys)
            table = AG.command_table(sys)
            check(name; kw...) = caught(() -> AG.check_stopped(sys, table[name], Dict{Symbol,Any}(kw),
                AG.run_command(sys, name; dry_run=true, kw...)))

            # an unserialized command whose plan emits is refused, latched or not
            e = caught(() -> AG.run_command(sys, :flash))
            @test e isa ArgumentError && occursin(":flash is unserialized but its plan emits", sprint(showerror, e))
            @test !sys.light.properties.is_on
            @test check(:flash) isa ArgumentError
            @test check(role.serialized; n=1) === nothing && check(role.moving) === nothing

            latch!(sys)
            @test AG.abort_flags(sys).stopped[] && !sys.light.properties.is_on
            @test_throws AG.Aborted AG.check_abort(sys)
            # every serialized command is refused, and the stale-abort clear is never reached: the abort stays set
            n = nevents(sys)
            e = caught(() -> AG.run_command(sys, role.serialized; n=1))
            @test e isa AG.Stopped && e.command === role.serialized
            @test AG.abort_flags(sys).abort[] && :abort_ignored ∉ kinds_after(sys, n) && :command_start ∉ kinds_after(sys, n)
            plan = AG.run_command(sys, role.lit; dry_run=true, n=1)
            @test caught(() -> AG.run_command(sys, role.lit; n=1, confirmed=AG.Confirmation("operator", plan))) isa AG.Stopped
            @test !sys.light.properties.is_on
            # unserialized: a read, :abort and the grant turning off run; one that moves, and the grant on, do not
            @test AG.run_command(sys, role.read) !== nothing
            @test caught(() -> AG.run_command(sys, role.moving)) isa AG.Stopped
            @test AG.run_command(sys, :abort) === nothing
            e = caught(() -> AG.run_command(sys, :agent_may_act; on=false))
            @test e isa ErrorException && occursin("no body holds this system", sprint(showerror, e))   # past the latch
            gp = AG.run_command(sys, :agent_may_act; dry_run=true, on=true)
            @test gp.needs_confirmation
            @test caught(() -> AG.run_command(sys, :agent_may_act; on=true, confirmed=AG.Confirmation("operator", gp))) isa AG.Stopped
            @test check(role.read) === nothing && check(:abort) === nothing && check(:agent_may_act; on=false) === nothing
            @test check(role.moving) isa AG.Stopped && check(:agent_may_act; on=true) isa AG.Stopped
            @test check(role.serialized; n=1) isa AG.Stopped && check(:flash) isa ArgumentError
            @test AG.abort_flags(sys).stopped[]                     # nothing above cleared the latch

            unlatch!(sys)
            @test AG.check_abort(sys) === nothing
            @test caught(() -> AG.run_command(sys, role.serialized; n=2)) === nothing
            MicroscopeControl.shutdown(sys)
        end

        @testset "A command stops at its next checkpoint once STOP latches from another thread ($mode)" begin
            sys = build()
            MicroscopeControl.initialize(sys)
            r = AG.CommandRunner()
            plan = AG.run_command(sys, role.lit; dry_run=true, n=1000)
            t = job!(r, sys, role.lit; n=1000, confirmed=AG.Confirmation("operator", plan))
            sleep(0.1)
            @test sys.light.properties.is_on
            safe0 = sys.safe_calls[]
            wait(Threads.@spawn latch!(sys))                        # off the body thread where there is one
            @test fetch(t) isa AG.Aborted
            @test sys.lit_while_stopped[] <= 1                      # at most a step already past its check_abort
            @test !sys.light.properties.is_on && sys.safe_calls[] - safe0 == 2   # the latch's, and the abort's
            @test AG.abort_flags(sys).stopped[] && !AG.abort_flags(sys).abort[]  # the command's end cleared only abort
            @test :command_aborted in kinds_after(sys, 0)
            @test caught(() -> AG.run_command(sys, role.serialized; n=1)) isa AG.Stopped
            unlatch!(sys)
            MicroscopeControl.shutdown(sys)
        end

        @testset "The grant toggle runs while a job runs, the path a revoke takes ($mode)" begin
            sys = build()
            MicroscopeControl.initialize(sys)
            r = AG.CommandRunner()
            t = job!(r, sys, role.serialized; n=1000)
            sleep(0.1)
            # unserialized, so never refused CommandBusy behind the job: it reaches the grant, which only a body holds
            e = caught(() -> AG.run_command(sys, :agent_may_act; on=false))
            @test e isa ErrorException && occursin("no body holds this system", sprint(showerror, e))
            @test AG.running_command(sys) === role.serialized && r.busy[] && !istaskdone(t)
            @test !AG.run_command(sys, :agent_may_act; dry_run=true, on=false).needs_confirmation
            AG.run_command(sys, :abort)
            @test fetch(t) isa AG.Aborted
            @test AG.running_command(sys) === nothing && !r.busy[]
            if sys isa AF.OwnScope        # register_abort_command!'s :abort logs what it aborted
                @test any(e -> e.kind === :abort_requested && e.message == "steps", AG.event_log(sys).events)
            end
            MicroscopeControl.shutdown(sys)
        end
    end

    @testset "The body thread: OffThread off thread 1 and in a non-sticky task" begin
        sys = AF.simscope()
        log = AG.event_log(sys)
        r = AG.CommandRunner()
        calls = (log_event! = () -> AG.log_event!(log, :x, "y"),
                 run_command = () -> AG.run_command(sys, :count; k=1),
                 start_job! = () -> AG.start_job!(r, :count, () -> nothing))
        @test AG._on_body_thread() && fetch(@async AG._on_body_thread())
        for (what, f) in pairs(calls)
            # a spawned task is never sticky: whether it runs on another thread or on thread 1, it is refused
            e = fetch(Threads.@spawn caught(f))
            @test e isa AG.OffThread && e.what == string(what)
            # a task on thread 1 that could move at its next yield
            e = unsticky(() -> caught(f))
            @test e isa AG.OffThread && e.what == string(what)
            # a task that is on another thread, where the process has one
            off = off_thread1(() -> caught(f))
            off === nothing || @test off[1] != 1 && off[2] isa AG.OffThread
        end
        @test isempty(log.events) && r.gen == 0 && !r.busy[]       # nothing logged, no job started
        # a dry run is a pure plan: allowed anywhere
        @test fetch(Threads.@spawn AG.run_command(sys, :count; dry_run=true, k=1)) isa AG.CommandPlan
        @test AG.run_command(sys, :count; k=1) == 1                 # and on the body thread, the real one runs
    end

    @testset "request_abort! from another thread beside logging on thread 1" begin
        sys = AF.simscope()
        log = AG.event_log(sys)
        tk = Threads.@spawn for _ in 1:20000
            AG.request_abort!(sys)
        end
        for _ in 1:20000
            AG.log_event!(log, :body_side, "y")
        end
        wait(tk)
        @test length(log.events) == 20000 && all(e -> e.kind === :body_side, log.events)
        @test AG.abort_flags(sys).abort[]
        AG.abort_flags(sys).abort[] = false
    end

    @testset "showerror of every exception" begin
        p = AG.CommandPlan(; command=:laser_on, moves=["light on", "camera: one frame"], emits=true)
        q = AG.CommandPlan(; command=:laser_on, moves=["light on at 5 mW"], emits=true)
        r = AG.CommandPlan(; command=:move, args=Dict(:xy => (1.0, 2.0)))
        msg(e) = sprint(showerror, e)
        @test msg(AG.ConfirmationRequired(:laser_on, p)) ==
              "command :laser_on needs the operator's confirmation (dry-run, then confirmed=Confirmation(by, plan)); plan: light on; camera: one frame"
        @test msg(AG.ConfirmationMismatch(:laser_on, p, q)) ==
              "the plan of :laser_on changed since it was confirmed; now: light on at 5 mW [emits]"
        @test msg(AG.ConfirmationMismatch(:laser_on, r, q)) == "the confirmation is for :move with $(r.args), not this call to :laser_on"
        @test msg(AG.CommandBusy(:move, :scan)) == "command :move refused: busy running :scan"
        @test msg(AG.Aborted()) == "aborted"
        @test msg(AG.Stopped(:scan)) == "command :scan refused: STOP is latched; a person clears it with clear_stop!"
        @test msg(AG.OffThread("log_event!")) == "log_event! runs only on thread 1, the body's thread; use on_body_thread"
        @test msg(AG.ArgError(:bad_args, "n must be Int")) == "bad_args: n must be Int"
        @test msg(AG.ConfirmRefused(3, "it is gone; #2 is pending")) == "proposal #3 not confirmed: it is gone; #2 is pending"
        @test msg(AG.ChatRefused(:rate_limited, "6 lines a minute")) == "chat refused (rate_limited): 6 lines a minute"
        for e in (AG.ConfirmationRequired(:a, p), AG.ConfirmationMismatch(:a, p, q), AG.CommandBusy(:a, :b), AG.Aborted(),
                  AG.Stopped(:a), AG.OffThread("f"), AG.ArgError(:k, "d"), AG.ConfirmRefused(1, "w"), AG.ChatRefused(:r, "d"))
            @test e isa Exception && !occursin('\n', msg(e))
        end
    end

    @testset "Event log: escaping, and the tee's lines" begin
        for s in ("plain", "tab\there", "two\nlines", "cr\r", "back\\slash", "literal \\n stays", "\\\t\n\r")
            @test AG.unescape_event(AG.escape_event(s)) == s
            @test !any(in(('\t', '\n', '\r')), AG.escape_event(s))
        end
        log = AG.EventLog()
        path = tempname()
        open(path, "w") do io
            log.tee[] = io
            AG.log_event!(log, :command_start, "scan Dict(:n => 2)")
            AG.log_event!(log, :note, "a\tb\nc\\d")
            log.tee[] = nothing
            AG.log_event!(log, :untee, "not written")
        end
        lines = readlines(path)
        @test length(lines) == 2 && length(log.events) == 3
        fields = split.(lines, '\t')
        @test all(f -> length(f) == 4, fields)
        @test [f[1] for f in fields] == ["1", "2"] && [f[3] for f in fields] == ["command_start", "note"]
        @test all(f -> occursin(r"^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}$", f[2]), fields)
        @test AG.unescape_event(fields[2][4]) == "a\tb\nc\\d"
        @test log.events[2] isa NamedTuple{(:timestamp, :kind, :message)} && log.events[2].message == "a\tb\nc\\d"
        rm(path)
    end

    @testset "CommandRunner and start_job!: one job at a time" begin
        r = AG.CommandRunner()
        @test !r.busy[] && r.gen == 0 && r.name === :none && r.task === nothing && !r.closed
        seen = Bool[]
        parentmodule(AG.Observable).on(b -> push!(seen, b), r.busy)   # Observables.on
        go = Base.Event()
        t = AG.start_job!(r, :first, () -> (wait(go); :one))
        @test t isa Task && r.busy[] && r.name === :first && r.gen == 1 && r.task === t
        @test AG.start_job!(r, :second, () -> :two) === :busy && r.gen == 1
        notify(go)
        @test fetch(t) === :one && !r.busy[] && seen == [true, false]
        # a job that throws is logged, never rethrown, and frees the slot
        @test_logs (:error, "job failed") begin
            t = AG.start_job!(r, :boom, () -> error("simulated failure"))
            wait(t)
        end
        @test !r.busy[] && r.gen == 2 && !istaskfailed(t)
        r.closed = true
        @test AG.start_job!(r, :late, () -> :x) === :closed && r.gen == 2

        j = AG.JobRecord(; id=1, name=:scan, args=Dict(:n => 3))
        @test j.state === :running && isnan(j.t1) && j.message == "" && j.args isa Dict{Symbol,Any} && j.t0 <= time()
        @test AG.JobRecord(1, :scan, Dict{Symbol,Any}(), 0.0, 1.0, :done, "").state === :done
    end
end
