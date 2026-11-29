# The instrument-agent layer's command machinery (MicroscopeControl.Agent) on simulated devices: AgentFixture.SimScope
# (the required contract) and AgentFixture.FocusScope (the hooks), both on the one path, run_command.
#
# STOP itself (the body's `stop!`) is not part of this layer yet; these tests latch it as `stop!` does, through the
# system's CommandCore flags (`stopped` and `abort` set, then `make_safe!`), from this thread or another. A running
# command is held at a known point by the fixture's gate, never by a sleep. Each safety check has a test that fails
# when that check alone is removed. Everything here lives in this module, so nothing leaks into Main.

module AgentCommandsTests

using MicroscopeControl, Test

include("agent_fixture.jl")

const AG = MicroscopeControl.Agent
const AF = AgentFixture
const Obs = parentmodule(AG.Observable)           # Observables, for runner.busy's listeners
const CL = Base.CoreLogging
const now = AG.Dates.now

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
flags(sys) = AG.command_core(sys).flags
"Latch STOP as the body's `stop!` does: both flags, then `make_safe!`."
latch!(sys) = (f = flags(sys); f.stopped[] = true; f.abort[] = true; AG.make_safe!(sys); nothing)
"A person clears STOP and resets the inhibit."
unlatch!(sys) = (f = flags(sys); f.stopped[] = false; f.abort[] = false; AF.release!(sys); nothing)
"Confirm the plan `name` has now, as an operator would after its dry run."
confirmed(sys, name; kw...) = AG.Confirmation("operator", AG.run_command(sys, name; dry_run=true, kw...))
msg(e) = sprint(showerror, e)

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
(Julia 1.11 with one thread, or `--threads=1,0`; 1.12 and later otherwise start an interactive thread 1).
"""
function off_thread1(f)
    Threads.maxthreadid() > 1 || return nothing
    for _ in 1:500
        r = fetch(Threads.@spawn :default (Threads.threadid() == 1 ? nothing : (Threads.threadid(), f())))
        r === nothing || return r
    end
    error("no task landed off thread 1")
end

"Run `f()` in a sticky task on a thread other than 1 (an `@async` inside a spawned task): `(threadid, sticky, value)`."
function sticky_off_thread1(f)
    r = off_thread1(() -> fetch(@async (Threads.threadid(), current_task().sticky, f())))
    return r === nothing ? nothing : r[2]
end

"Latch STOP from another thread where there is one (else from a spawned task on thread 1); the thread it ran on."
function latch_elsewhere!(sys)
    off = off_thread1(() -> latch!(sys))
    off === nothing || return off[1]
    return fetch(Threads.@spawn (latch!(sys); Threads.threadid()))
end

"Start `name` as a job on `r` and return its task; the task's value is the command's result or its exception."
function job!(r, sys, name; confirmed=nothing, kw...)
    t = AG.start_job!(r, name, () -> try
        AG.run_command(sys, name; confirmed, kw...)
    catch e
        e
    end)
    t isa Task || error("the job did not start: $t")
    return t
end

"Wait for `ev`, failing after `limit` seconds instead of hanging."
function waitfor(ev::Base.Event; limit=30.0)
    w = @async wait(ev)
    timedwait(() -> istaskdone(w), limit; pollint=0.002) === :ok || error("timed out waiting for the command's gate")
    return nothing
end

"Start `name` as a job held at its gate; returns the job's task and the gate (notify `gate.go` to go on)."
function held_job!(r, sys, name; kw...)
    g = AF.hold!(sys)
    t = job!(r, sys, name; kw...)
    waitfor(g.reached)
    return t, g
end

"A read-only stream for an event log's tee: every write to the log then fails. Returns `(io, path)`."
function failing_tee()
    path = tempname()
    touch(path)
    return open(path, "r"), path
end

# A logger that records, at each message, whether the abort flag it watches was already set.
struct FlagLogger <: CL.AbstractLogger
    flag::Threads.Atomic{Bool}
    seen::Vector{Bool}
end
CL.min_enabled_level(::FlagLogger) = CL.Debug
CL.shouldlog(::FlagLogger, args...) = true
CL.catch_exceptions(::FlagLogger) = false
CL.handle_message(l::FlagLogger, args...; kwargs...) = (push!(l.seen, l.flag[]); nothing)

# A message whose conversion to a String throws what it holds: drives `_log!`'s failure path directly.
struct Thrower <: AbstractString
    e::Exception
end
Base.String(t::Thrower) = throw(t.e)

const BAD_ARG_TYPES = Any[Any, Integer, Real, Float32, Int32, Char, AbstractString, AbstractVector{Float64},
    Vector{<:Real}, Vector{Integer}, Vector{Any}, Tuple{Integer}, Tuple{Vararg{Int}}, Tuple, NTuple{2,Any},
    Union{Int,Float64}, Union{Nothing,Integer}, Union{Nothing,Int,Float64}, Union{Nothing,Vector{<:Real}},
    Union{Tuple{Integer},Tuple{String}}, Tuple{T,T} where {T<:Integer}, Dict{Symbol,Int}, Set{Int},
    Base.RefValue{Int}, Pair{Symbol,Int}, Vector{Vector{Int}}, Tuple{Tuple{Int,Int}}, Matrix{Float64}, SimLight]
const GOOD_ARG_TYPES = Any[Bool, Int, Float64, String, Symbol, Tuple{Float64,Float64}, Tuple{Symbol,Int}, Tuple{},
    Vector{Bool}, Vector{String}, Vector{Symbol}, Union{Nothing,Int}, Union{Nothing,Vector{Float64}},
    Union{Nothing,Tuple{Int,Int}}, Union{Nothing,Symbol}]

@testset "Instrument agent: commands" begin

    @testset "Plans, confirmations, commands and the table" begin
        p = AG.CommandPlan(; command=:x, args=Dict(:v => (1, 2)), moves=[:a, "b"])
        @test p.args == Dict{Symbol,Any}(:v => (1, 2)) && p.moves == ["a", "b"] && !p.emits && !p.needs_confirmation
        # every constructor copies what it was shown
        at = now()
        for c in (AG.Confirmation(SubString("operator", 1), p), AG.Confirmation("operator", at, p),
                  AG.Confirmation(; by="operator", plan=p))
            @test c.by == "operator" && c.by isa String && c.plan !== p && c.plan.args !== p.args
            @test c.plan.command === :x && c.plan.args == p.args && c.plan.moves == p.moves && c.plan.moves !== p.moves
        end
        @test AG.Confirmation("operator", at, p).at === at
        @test !hasmethod(AG.Confirmation, Tuple{String,typeof(at),AG.CommandPlan,Any})   # no unchecked constructor
        @test AG.CommandArg(; name=:n, type=Int).doc == ""

        t = AG.CommandTable()
        noop = (s, a) -> AG.CommandPlan(; command=:c)
        @test_throws ArgumentError AG.Command(; name=:c, doc="", confirm=(s, a) -> true, plan=noop, execute=noop)
        for bad in (:dry_run, :confirmed)                           # run_command's own keywords
            @test_throws "may not be named :$bad" AG.Command(; name=:c, args=[AG.CommandArg(bad, Bool, "")], doc="",
                confirm=false, plan=noop, execute=noop)
        end
        # the closed set of argument types: every constructor refuses anything else, and says what to use
        for T in BAD_ARG_TYPES
            @test_throws "is not an argument type" AG.Command(; name=:c, args=[AG.CommandArg(:v, T, "")], doc="",
                confirm=false, plan=noop, execute=noop)
            @test_throws "is not an argument type" AG.Command(:c, [AG.CommandArg(:v, T, "")], "", (s, a) -> false,
                "never", noop, noop, true)
            @test_throws "is not an argument type" AG.register_command!(t, :c, [AG.CommandArg(:v, T, "")], "", false,
                noop, noop)
        end
        @test isempty(t)
        for T in GOOD_ARG_TYPES
            @test AG.Command(; name=:c, args=[AG.CommandArg(:v, T, "")], doc="", confirm=false, plan=noop,
                execute=noop) isa AG.Command
        end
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
        @test AG.CommandCore(; table=t).flags !== core.flags        # every core its own flags
    end

    @testset "Arguments: the closed rule and the canonical form" begin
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
        @test e isa AG.ArgError && e.kind === :bad_args && occursin("a Bool is not a Int", e.detail)
        @test nevents(sys) == n                                    # an argument refusal logs nothing
        @test AG.run_command(sys, :count; k=3) == 3
        @test AG.run_command(sys, :move; dry_run=true, xy=(1, 2.5)).args[:xy] === (1.0, 2.5)

        # the plan holds the request in its canonical immutable form, whatever the plan function put in
        p = AG.run_command(sys, :tag; dry_run=true, v=[1, 2])
        @test p.command === :tag && p.args[:v] === (1, 2)
        @test AG.run_command(sys, :power_noargs; dry_run=true, mw=2).args == Dict{Symbol,Any}(:mw => 2.0)
        # execute receives its own value of the declared type
        w = [1, 2]
        AG.run_command(sys, :tag; v=w)
        @test sys.last_tag == [1, 2] && sys.last_tag isa Vector{Int} && sys.last_tag !== w
        w[1] = 9
        @test sys.last_tag == [1, 2]

        for (T, v, want) in ((Bool, true, true), (Int, 3, 3), (Int, Int32(3), 3), (Float64, 1, 1.0), (Float64, 0.5, 0.5),
                             (String, SubString("abc", 2), "bc"), (Symbol, :x, :x), (Tuple{Float64,Float64}, (1, 2.5), (1.0, 2.5)),
                             (Tuple{Float64,Float64}, [1, 2], (1.0, 2.0)), (Tuple{Symbol,Int}, (:a, 1), (:a, 1)),
                             (Union{Nothing,Int}, nothing, nothing), (Union{Nothing,Int}, 2, 2), (Union{Nothing,Symbol}, :s, :s))
            r = AG.convert_arg(T, v)
            @test r === want
        end
        r = AG.convert_arg(Vector{Int}, (1, 2))
        @test r == [1, 2] && r isa Vector{Int}
        src = [1, 2]
        @test AG.convert_arg(Vector{Int}, src) == src && AG.convert_arg(Vector{Int}, src) !== src    # a new vector
        @test AG.convert_arg(Vector{Bool}, (true, false)) == [true, false]
        @test AG.convert_arg(Union{Nothing,Vector{Float64}}, [1, 2]) == [1.0, 2.0]
        # refused: a Bool as a number at any level, an inexact or foreign value
        for (T, v) in ((Int, true), (Float64, true), (Int, 1.5), (Int, 1.0), (Float64, 2^53 + 1), (Float64, Float32(1)),
                       (Symbol, "x"), (String, :x), (Bool, 1), (Tuple{Int,Bool}, (true, true)), (Vector{Int}, Any[1, true]),
                       (Vector{Int}, Integer[true]), (Union{Nothing,Int}, true), (Union{Nothing,Tuple{Int,Int}}, (true, 1)),
                       (Vector{Float64}, Any[1.0, true]))
            @test_throws ArgumentError AG.convert_arg(T, v)
        end
        @test_throws "a Bool is not a Int" AG.convert_arg(Tuple{Int,Bool}, (true, true))
        @test_throws "expected 2 values, got 3" AG.convert_arg(Tuple{Int,Int}, (1, 2, 3))
        for T in BAD_ARG_TYPES
            @test_throws "is not an argument type" AG.convert_arg(T, true)
        end

        # a command held under another name, and a plan function that names another command, are refused
        t = copy(AF.SIM_COMMANDS)
        t[:alias] = t[:nudge]
        AG.register_command!(t, :misnamed, AG.CommandArg[], "Its plan names another command.", false,
            (s, a) -> AG.CommandPlan(; command=:nudge, moves=["stage x + 0.1"]), (s, a) -> AF._move!(s, 9.0, 9.0))
        s2 = AF.simscope(; table=t)
        @test_throws "holds command :nudge under the name :alias" AG.run_command(s2, :alias; dry_run=true)
        @test_throws "holds command :nudge under the name :alias" AG.run_command(s2, :alias)
        @test_throws "the plan function of :misnamed returned a plan for :nudge" AG.run_command(s2, :misnamed; dry_run=true)
        @test_throws "the plan function of :misnamed returned a plan for :nudge" AG.run_command(s2, :misnamed)
        @test s2.stage.real_x == 0.0 && nevents(s2) == 0
    end

    @testset "Confirmations: required, bound to the plan as it is now, and a snapshot" begin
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
        @test occursin("the plan of :laser_power changed since it was confirmed", msg(e))
        @test sys.light.properties.power == 6.0
        # the same moves, but light now leaves: the emits flag is bound too
        c = confirmed(sys, :laser_power; mw=7.0)
        AF.light_on!(sys)
        e = caught(() -> AG.run_command(sys, :laser_power; mw=7.0, confirmed=c))
        @test e isa AG.ConfirmationMismatch && e.planned.moves == c.plan.moves && endswith(msg(e), "[emits]")
        @test sys.light.properties.power == 6.0
        AF.light_off!(sys)

        # a free command's confirmed plan is bound as well
        c = confirmed(sys, :rjog; dx=1.0)
        @test c.plan.moves == ["stage x 0.0 -> 1.0"]
        AG.run_command(sys, :move; xy=(5.0, 0.0))
        e = caught(() -> AG.run_command(sys, :rjog; dx=1.0, confirmed=c))
        @test e isa AG.ConfirmationMismatch && occursin("the plan of :rjog changed", msg(e))
        @test sys.stage.real_x == 5.0
        @test AG.run_command(sys, :rjog; dx=1.0, confirmed=confirmed(sys, :rjog; dx=1.0)) == (6.0, 0.0)

        # the name: two commands whose plans are the same but for it
        c = confirmed(sys, :twin_a)
        e = caught(() -> AG.run_command(sys, :twin_b; confirmed=c))
        @test e isa AG.ConfirmationMismatch && occursin("the confirmation is for :twin_a", msg(e))
        @test AG.run_command(sys, :twin_a; confirmed=c) === :a
        e = caught(() -> AG.run_command(sys, :laser_power; mw=7.0, confirmed=confirmed(sys, :laser_on)))
        @test e isa AG.ConfirmationMismatch && occursin("the confirmation is for :laser_on", msg(e))

        # the arguments, though the plan function neither names nor quotes them
        c = confirmed(sys, :power_noargs; mw=1.0)
        @test c.plan.args == Dict{Symbol,Any}(:mw => 1.0)
        e = caught(() -> AG.run_command(sys, :power_noargs; mw=100.0, confirmed=c))
        @test e isa AG.ConfirmationMismatch && occursin("not this call to :power_noargs", msg(e))
        @test sys.light.properties.power == 6.0
        AG.run_command(sys, :power_noargs; mw=1.0, confirmed=c)
        @test sys.light.properties.power == 1.0
        # by type and value at every level: 0.0 is not -0.0, nothing is not 0
        @test caught(() -> AG.run_command(sys, :power_noargs; mw=-0.0, confirmed=confirmed(sys, :power_noargs; mw=0.0))) isa AG.ConfirmationMismatch
        @test caught(() -> AG.run_command(sys, :pick; n=0, confirmed=confirmed(sys, :pick; n=nothing))) isa AG.ConfirmationMismatch
        @test caught(() -> AG.run_command(sys, :pick; n=nothing, confirmed=confirmed(sys, :pick; n=nothing))) === nothing
        # a confirmation built by hand binds only what it holds: 1 is not 1.0, and true is not 1
        hand(args) = AG.Confirmation("operator", AG.CommandPlan(; command=:power_noargs, args, moves=["set the light power"], emits=true))
        @test caught(() -> AG.run_command(sys, :power_noargs; mw=1.0, confirmed=hand(Dict(:mw => 1)))) isa AG.ConfirmationMismatch
        @test caught(() -> AG.run_command(sys, :power_noargs; mw=1.0, confirmed=hand(Dict(:mw => 1.0)))) === nothing
        handcount(k) = AG.Confirmation("operator", AG.CommandPlan(; command=:count, args=Dict(:k => k)))
        @test caught(() -> AG.run_command(sys, :count; k=1, confirmed=handcount(true))) isa AG.ConfirmationMismatch
        @test caught(() -> AG.run_command(sys, :count; k=1, confirmed=handcount(1))) === nothing

        # a snapshot: neither the plan passed in nor the confirmation's own copy can change what it binds
        p = AG.run_command(sys, :tag; dry_run=true, v=[1, 2])
        for c in (AG.Confirmation("operator", p), AG.Confirmation("operator", now(), p))
            p.args[:v] = (1, 9)
            c.plan.args[:v] = (1, 9)
            push!(c.plan.moves, "an edited move")
            @test caught(() -> AG.run_command(sys, :tag; v=[1, 9], confirmed=c)) isa AG.ConfirmationMismatch
            @test caught(() -> AG.run_command(sys, :tag; v=[1, 2], confirmed=c)) === nothing && sys.last_tag == [1, 2]
            p.args[:v] = (1, 2)
        end
        @test count(==(:command_refused), kinds_after(sys, n)) == 13
        MicroscopeControl.shutdown(sys)
    end

    @testset "One serialized command at a time; an abort on each side of a command's claim" begin
        sys = AF.simscope()
        MicroscopeControl.initialize(sys)
        r = AG.CommandRunner()
        n = nevents(sys)
        t, g = held_job!(r, sys, :scan; n=1000)
        @test AG.running_command(sys) === :scan && r.busy[]
        e = caught(() -> AG.run_command(sys, :move; xy=(1.0, 1.0)))
        @test e isa AG.CommandBusy && e.command === :move && e.running === :scan
        @test AG.run_command(sys, :peek) == (0.0, 0.0)              # unserialized: runs beside it
        safe0 = sys.safe_calls[]
        @test AG.run_command(sys, :abort) === nothing
        notify(g.go)
        @test fetch(t) isa AG.Aborted
        @test sys.frames == 1                                       # stopped at its next checkpoint
        @test sys.safe_calls[] - safe0 == 1
        @test AG.running_command(sys) === nothing && !flags(sys).abort[] && !r.busy[]
        k = kinds_after(sys, n)
        @test k[1] === :command_start && :command_refused in k && k[end] === :command_aborted
        AF.release!(sys)

        # before the claim: an abort requested while nothing runs is stale; the next command clears it and runs
        AG.request_abort!(sys)
        n = nevents(sys)
        @test AG.run_command(sys, :count; k=4) == 4
        @test kinds_after(sys, n) == [:abort_ignored, :command_start, :command_done]
        @test AG.event_log(sys).events[n+1].message == "stale, nothing was running"
        @test !flags(sys).abort[]
        # after the claim: an abort from another task (another thread where there is one), once the command shows as
        # running and before its next checkpoint, is kept and stops it there
        frames = sys.frames
        t, g = held_job!(r, sys, :scan; n=1000)
        @test AG.running_command(sys) === :scan
        wait(Threads.@spawn AG.request_abort!(sys))
        notify(g.go)
        @test fetch(t) isa AG.Aborted && sys.frames == frames + 1
        # the boundary itself: two statements that never yield, so no task can run between them and no behavioral test
        # can tell their order; the order is held here, in the source: the stale clear before the publication
        src = read(joinpath(pkgdir(MicroscopeControl), "src", "agent", "commands.jl"), String)
        body = src[findfirst("function run_command(", src).start:end]
        clear = findfirst("stale = Threads.atomic_xchg!(core.flags.abort, false)", body)
        publish = findfirst("core.running = name", body)
        @test clear !== nothing && publish !== nothing && clear.stop < publish.start

        # an abort that arrives after the last checkpoint is logged and cleared, not carried to the next command
        late = copy(AF.SIM_COMMANDS)
        AG.register_command!(late, :late, AG.CommandArg[], "Its abort arrives after its last checkpoint.", false,
            (s, a) -> AG.CommandPlan(; command=:late), (s, a) -> (AG.request_abort!(s); :finished))
        s2 = AF.simscope(; table=late)
        @test AG.run_command(s2, :late) === :finished
        @test kinds_after(s2, 0) == [:command_start, :command_done, :abort_ignored]
        @test AG.event_log(s2).events[end].message == "arrived after :late's last checkpoint"
        @test !flags(s2).abort[] && AG.running_command(s2) === nothing
        MicroscopeControl.shutdown(sys)
    end

    @testset "STOP holds at admission: latched after the first check, before the claim" begin
        sys = AF.simscope()
        MicroscopeControl.initialize(sys)
        armed = Ref(false)
        t = copy(AF.SIM_COMMANDS)
        # each one's confirm rule runs after the first STOP check and before the confirmation is compared: when armed it
        # latches STOP there, as another thread could at that moment
        latching(name, serialized, confirm) = AG.register_command!(t, name, AG.CommandArg[], "Moves the stage.",
            (s, a) -> (armed[] && latch!(s); confirm), (s, a) -> AG.CommandPlan(; command=name, moves=["stage x + 1"]),
            (s, a) -> AF._move!(s, s.stage.real_x + 1, s.stage.real_y); confirm_rule="while armed, latches STOP",
            serialized)
        latching(:free_move, true, false)
        latching(:confirmed_move, true, true)
        latching(:quick_move, false, false)
        s = AF.simscope(; table=t)
        c = confirmed(s, :confirmed_move)
        for (name, conf) in ((:free_move, nothing), (:confirmed_move, c), (:quick_move, nothing))
            armed[] = true
            n = nevents(s)
            e = caught(() -> AG.run_command(s, name; confirmed=conf))
            armed[] = false
            @test e isa AG.Stopped && e.command === name
            @test s.stage.real_x == 0.0 && :command_start ∉ kinds_after(s, n) && :command_done ∉ kinds_after(s, n)
            @test flags(s).abort[]                                  # STOP's abort kept: the stale clear never reached
            unlatch!(s)
        end
        @test AG.run_command(s, :free_move) == (1.0, 0.0)           # unarmed, it runs
        MicroscopeControl.shutdown(sys)
    end

    @testset "make_safe! on every abnormal end of a serialized command, before anything is classified or logged" begin
        sys = AF.simscope()
        MicroscopeControl.initialize(sys)
        r = AG.CommandRunner()
        lit(s, name; kw...) = AG.Confirmation("operator", AG.run_command(s, name; dry_run=true, kw...))

        # an abort, thrown at a checkpoint
        t, g = held_job!(r, sys, :lit_scan; n=1000, confirmed=lit(sys, :lit_scan; n=1000))
        @test AF.emitting(sys)
        safe0, n = sys.safe_calls[], nevents(sys)
        AG.request_abort!(sys)
        notify(g.go)
        @test fetch(t) isa AG.Aborted
        @test !AF.emitting(sys) && sys.safe_calls[] - safe0 == 1
        @test kinds_after(sys, n) == [:command_aborted] && sys.safe_at == nevents(sys) - 1
        AF.release!(sys)
        # a failure after the light came on (a camera timeout)
        safe0, n = sys.safe_calls[], nevents(sys)
        e = caught(() -> AG.run_command(sys, :lit_fail; confirmed=lit(sys, :lit_fail)))
        @test e isa ErrorException && occursin("simulated camera timeout", msg(e))
        @test !AF.emitting(sys) && sys.safe_calls[] - safe0 == 1
        @test kinds_after(sys, n) == [:command_start, :command_failed] && sys.safe_at == nevents(sys) - 1
        AF.release!(sys)
        # an unserialized command that fails never calls make_safe!: the command beside it may be lighting the sample
        t2 = copy(AF.SIM_COMMANDS)
        AG.register_command!(t2, :bad_read, AG.CommandArg[], "A read that fails.", false,
            (s, a) -> AG.CommandPlan(; command=:bad_read), (s, a) -> error("simulated read failure"); serialized=false)
        s2 = AF.simscope(; table=t2)
        @test caught(() -> AG.run_command(s2, :bad_read)) isa ErrorException && s2.safe_calls[] == 0
        MicroscopeControl.shutdown(sys)

        fs = AF.focusscope()
        MicroscopeControl.initialize(fs)
        r = AG.CommandRunner()
        # an abort the command reports by its result (FocusScope's is_aborted)
        t, g = held_job!(r, fs, :acquire; n=1000, confirmed=lit(fs, :acquire; n=1000))
        @test AF.emitting(fs)
        safe0, n = fs.safe_calls[], nevents(fs)
        empty!(fs.classified_after_safe)
        AG.request_abort!(fs)
        notify(g.go)
        @test fetch(t) == (status=:aborted, steps=1)
        @test !AF.emitting(fs) && fs.safe_calls[] - safe0 == 1
        @test kinds_after(fs, n) == [:command_aborted] && fs.safe_at == nevents(fs) - 1
        AF.release!(fs)
        # an abort that arrived while focusing, after the last checkpoint: after_execute stops focusing and reports it
        t, g = held_job!(r, fs, :focus; n=5)
        @test fs.phase === :focusing && fs.lamp.properties.is_on
        safe0, n = fs.safe_calls[], nevents(fs)
        AG.request_abort!(fs)
        notify(g.go)
        @test fetch(t) isa AG.Aborted
        @test fs.phase === :idle && !fs.lamp.properties.is_on && fs.safe_calls[] - safe0 == 1
        @test kinds_after(fs, n) == [:command_aborted] && !flags(fs).abort[]
        AF.release!(fs)
        @test AG.run_command(fs, :focus; n=2) === :focusing         # no abort: the focus lock runs on
        @test AG.run_command(fs, :unfocus) === nothing && fs.phase === :idle
        # an is_aborted that throws, on an exception: make_safe! has already run, and the end is a failure
        fs.classifier_throws[] = true
        t, g = held_job!(r, fs, :lit_steps; n=1000, confirmed=lit(fs, :lit_steps; n=1000))
        safe0, n = fs.safe_calls[], nevents(fs)
        empty!(fs.classified_after_safe)
        AG.request_abort!(fs)
        notify(g.go)
        @test fetch(t) isa AG.Aborted
        @test !AF.emitting(fs) && fs.safe_calls[] - safe0 == 1 && fs.classified_after_safe == [safe0 + 1]
        @test kinds_after(fs, n) == [:command_failed] && fs.safe_at == nevents(fs) - 1
        AF.release!(fs)
        # an is_aborted that throws, on a result: an abnormal end, made safe, and the classifier's error rethrown
        safe0, n = fs.safe_calls[], nevents(fs)
        e = caught(() -> AG.run_command(fs, :acquire; n=1, confirmed=lit(fs, :acquire; n=1)))
        @test e isa ErrorException && occursin("simulated classifier failure", msg(e))
        @test fs.safe_calls[] - safe0 == 1 && kinds_after(fs, n) == [:command_start, :command_failed]
        @test occursin("is_aborted failed on the result", AG.event_log(fs).events[end].message)
        fs.classifier_throws[] = false
        AF.release!(fs)
        # a make_safe! that fails part way: every step tried, one error, logged; the command's own end still is
        fs.lamp_fails[] = true
        t, g = held_job!(r, fs, :focus; n=5)
        n = nevents(fs)
        AG.request_abort!(fs)
        notify(g.go)
        @test fetch(t) isa AG.Aborted
        AG.run_command(fs, :focus; n=1)                             # refocus, so make_safe! has a lamp to fail on
        t, g = held_job!(r, fs, :lit_steps; n=1000, confirmed=lit(fs, :lit_steps; n=1000))
        n = nevents(fs)
        AG.request_abort!(fs)
        notify(g.go)
        @test fetch(t) isa AG.Aborted
        @test kinds_after(fs, n) == [:make_safe_failed, :command_aborted]
        @test occursin("lamp off: the lamp does not answer", AG.event_log(fs).events[end-1].message)
        @test fs.inhibit[] && fs.phase === :idle && !AF.emitting(fs)  # beam safe and the phase reset despite the lamp
        fs.lamp_fails[] = false
        MicroscopeControl.shutdown(fs)
    end

    for build in (AF.simscope, AF.focusscope)
        label = build === AF.simscope ? "SimScope" : "FocusScope"

        @testset "STOP latched and the unserialized rule ($label)" begin
            sys = build()
            role = AF.roles(sys)
            MicroscopeControl.initialize(sys)
            table = AG.command_table(sys)
            check(name; kw...) = caught(() -> AG._check_stopped(sys, table[name], AG._check_args(table[name], kw),
                AG.run_command(sys, name; dry_run=true, kw...)))

            # an unserialized command whose plan emits is refused, latched or not, before a confirmation is asked for
            e = caught(() -> AG.run_command(sys, :flash))
            @test e isa ArgumentError && occursin(":flash is unserialized but its plan emits", msg(e))
            @test caught(() -> AG.run_command(sys, :flash; confirmed=confirmed(sys, :flash))) isa ArgumentError
            @test !AF.emitting(sys)
            @test check(:flash) isa ArgumentError
            @test check(role.serialized; n=1) === nothing && check(role.moving) === nothing

            latch!(sys)
            @test AF.stopped(sys) && !AF.emitting(sys)
            @test_throws AG.Aborted AG.check_abort(sys)
            flags(sys).abort[] = false                              # the latch alone stops a checkpoint
            @test_throws AG.Aborted AG.check_abort(sys)
            flags(sys).abort[] = true
            # every serialized command is refused, one with no moves too, and the stale-abort clear is never reached
            n = nevents(sys)
            e = caught(() -> AG.run_command(sys, role.serialized; n=1))
            @test e isa AG.Stopped && e.command === role.serialized
            @test caught(() -> AG.run_command(sys, role.quiet; role.quiet_args...)) isa AG.Stopped
            @test flags(sys).abort[] && :abort_ignored ∉ kinds_after(sys, n) && :command_start ∉ kinds_after(sys, n)
            # a confirm-class command: Stopped, with or without a confirmation; none is asked for
            @test caught(() -> AG.run_command(sys, role.lit; n=1)) isa AG.Stopped
            @test caught(() -> AG.run_command(sys, role.lit; n=1, confirmed=confirmed(sys, role.lit; n=1))) isa AG.Stopped
            @test !AF.emitting(sys)
            # unserialized: a read, :abort and the grant turning off run; one that moves, and the grant on, do not
            @test AG.run_command(sys, role.read) !== nothing
            @test caught(() -> AG.run_command(sys, role.moving)) isa AG.Stopped
            @test AG.run_command(sys, :abort) === nothing
            e = caught(() -> AG.run_command(sys, :agent_may_act; on=false))
            @test e isa ErrorException && occursin("no body holds this system", msg(e))   # past the latch
            @test AG.run_command(sys, :agent_may_act; dry_run=true, on=true).needs_confirmation
            @test caught(() -> AG.run_command(sys, :agent_may_act; on=true)) isa AG.Stopped
            @test caught(() -> AG.run_command(sys, :agent_may_act; on=true, confirmed=confirmed(sys, :agent_may_act; on=true))) isa AG.Stopped
            @test check(role.read) === nothing && check(:abort) === nothing && check(:agent_may_act; on=false) === nothing
            @test check(role.moving) isa AG.Stopped && check(:agent_may_act; on=true) isa AG.Stopped
            @test check(role.serialized; n=1) isa AG.Stopped && check(role.quiet; role.quiet_args...) isa AG.Stopped
            @test check(:flash) isa ArgumentError
            # the grant turning on is refused whatever its plan's moves
            bare = AG.Command(; name=:agent_may_act, args=[AG.CommandArg(:on, Bool, "")], doc="", confirm=true,
                plan=(s, a) -> AG.CommandPlan(; command=:agent_may_act), execute=(s, a) -> nothing, serialized=false)
            noplan = AG.CommandPlan(; command=:agent_may_act)
            @test caught(() -> AG._check_stopped(sys, bare, Dict{Symbol,Any}(:on => true), noplan)) isa AG.Stopped
            @test AG._check_stopped(sys, bare, Dict{Symbol,Any}(:on => false), noplan) === nothing
            @test AF.stopped(sys)                                   # nothing above cleared the latch

            unlatch!(sys)
            @test AG.check_abort(sys) === nothing
            @test caught(() -> AG.run_command(sys, role.serialized; n=2)) === nothing
            MicroscopeControl.shutdown(sys)
        end

        @testset "STOP from another thread, before a checkpoint ($label)" begin
            sys = build()
            role = AF.roles(sys)
            MicroscopeControl.initialize(sys)
            r = AG.CommandRunner()
            plan = AG.run_command(sys, role.lit; dry_run=true, n=1000)
            t, g = held_job!(r, sys, role.lit; n=1000, confirmed=AG.Confirmation("operator", plan))
            @test AF.emitting(sys)                                  # held just past a light-on step
            safe0 = sys.safe_calls[]
            tid = latch_elsewhere!(sys)
            Threads.maxthreadid() > 1 && @test tid != 1
            @test !AF.emitting(sys)                                 # the inhibit set while the command was held
            notify(g.go)
            @test fetch(t) isa AG.Aborted
            @test sys.lit_while_stopped[] == 0                      # its next checkpoint stopped it: no light after
            @test !AF.emitting(sys) && sys.safe_calls[] - safe0 == 2   # the latch's make_safe!, and the abort's
            @test AF.stopped(sys) && !flags(sys).abort[]            # its end cleared only the abort
            @test :command_aborted in kinds_after(sys, 0)
            @test caught(() -> AG.run_command(sys, role.serialized; n=1)) isa AG.Stopped
            unlatch!(sys)
            MicroscopeControl.shutdown(sys)
        end

        @testset "The grant toggle runs while a job runs, the path a revoke takes ($label)" begin
            sys = build()
            role = AF.roles(sys)
            MicroscopeControl.initialize(sys)
            r = AG.CommandRunner()
            t, g = held_job!(r, sys, role.serialized; n=1000)
            # unserialized, so never refused CommandBusy behind the job: it reaches the grant, which only a body holds
            e = caught(() -> AG.run_command(sys, :agent_may_act; on=false))
            @test e isa ErrorException && occursin("no body holds this system", msg(e))
            @test AG.running_command(sys) === role.serialized && r.busy[] && !istaskdone(t)
            @test !AG.run_command(sys, :agent_may_act; dry_run=true, on=false).needs_confirmation
            AG.run_command(sys, :abort)
            notify(g.go)
            @test fetch(t) isa AG.Aborted
            @test AG.running_command(sys) === nothing && !r.busy[]
            if sys isa AF.FocusScope      # register_abort_command!'s :abort logs what it aborted
                @test any(e -> e.kind === :abort_requested && e.message == "steps", AG.event_log(sys).events)
            end
            MicroscopeControl.shutdown(sys)
        end

        @testset "An abort reaches its flag before anything on its path can yield ($label)" begin
            sys = build()
            role = AF.roles(sys)
            MicroscopeControl.initialize(sys)
            r = AG.CommandRunner()
            t, g = held_job!(r, sys, role.serialized; n=1000)
            log = AG.event_log(sys)
            io, path = failing_tee()
            log.tee[] = io                                          # every write now fails and reports an @error
            seen = FlagLogger(flags(sys).abort, Bool[])
            CL.with_logger(() -> AG.run_command(sys, :abort), seen)
            @test !isempty(seen.seen) && all(seen.seen)             # the flag was set before the first message
            log.tee[] = nothing
            close(io)
            rm(path)
            notify(g.go)
            @test fetch(t) isa AG.Aborted
            MicroscopeControl.shutdown(sys)
        end
    end

    @testset "STOP from another thread, after a checkpoint and before the light-on step" begin
        sys = AF.simscope()
        MicroscopeControl.initialize(sys)
        r = AG.CommandRunner()
        t, g = held_job!(r, sys, :lit_step; confirmed=confirmed(sys, :lit_step))
        @test !sys.light.properties.is_on                           # held past its checkpoint, the source still off
        tid = latch_elsewhere!(sys)
        Threads.maxthreadid() > 1 && @test tid != 1
        notify(g.go)
        @test fetch(t) isa AG.Aborted                               # its next checkpoint stopped it
        @test sys.frames == 1                                       # the late step ran: the source came on ...
        @test !AF.emitting(sys)                                     # ... and no light left: the inhibit held
        unlatch!(sys)
        MicroscopeControl.shutdown(sys)
    end

    @testset "The event log is a record, not an interlock" begin
        sys = AF.simscope()
        MicroscopeControl.initialize(sys)
        log = AG.event_log(sys)
        io, path = failing_tee()
        log.tee[] = io
        n = nevents(sys)
        # a command whose records cannot be written still runs, emitting or not: fail open, with an @error
        @test_logs (:error, "event log write failed") match_mode=:any AG.run_command(sys, :laser_on;
            confirmed=confirmed(sys, :laser_on))
        @test AF.emitting(sys) && kinds_after(sys, n) == [:command_start, :command_done]   # the events kept in memory
        log.tee[] = nothing
        close(io)
        rm(path)
        AF.light_off!(sys)
        # a failure to write is reported; an interrupt is never swallowed
        @test_logs (:error, "event log write failed") AG._log!(log, :x, Thrower(ErrorException("disk full")))
        @test_throws InterruptException AG._log!(log, :x, Thrower(InterruptException()))
        MicroscopeControl.shutdown(sys)
    end

    @testset "The body thread: OffThread off thread 1 and in a non-sticky task" begin
        ran = Int[]                                                  # threads a callback of :probe ran on
        t = copy(AF.SIM_COMMANDS)
        AG.register_command!(t, :probe, AG.CommandArg[], "Records where its callbacks run.",
            (s, a) -> (push!(ran, Threads.threadid()); false),
            (s, a) -> (push!(ran, Threads.threadid()); AG.CommandPlan(; command=:probe)), (s, a) -> :probed;
            confirm_rule="never; records its thread")
        sys = AF.simscope(; table=t)
        log = AG.event_log(sys)
        r = AG.CommandRunner()
        calls = ("log_event!" => () -> AG.log_event!(log, :x, "y"),
                 "run_command" => () -> AG.run_command(sys, :count; k=1),
                 "run_command" => () -> AG.run_command(sys, :probe; dry_run=true),   # dry runs too
                 "run_command" => () -> AG.run_command(sys, :probe),
                 "run_command" => () -> AG.run_command(sys, :abort),
                 "run_command" => () -> AG.run_command(sys, :nope),      # refused before the arguments are looked at
                 "start_job!" => () -> AG.start_job!(r, :count, () -> nothing))
        @test AG._on_body_thread() && fetch(@async AG._on_body_thread())
        AG.request_abort!(sys)                                      # a pending abort, which a refusal must keep
        for (what, f) in calls
            # a spawned task is never sticky: whether it runs on another thread or on thread 1, it is refused
            e = fetch(Threads.@spawn caught(f))
            @test e isa AG.OffThread && e.what == what
            # a task on thread 1 that could move at its next yield
            e = unsticky(() -> caught(f))
            @test e isa AG.OffThread && e.what == what
            # a task on another thread, non-sticky and sticky, where the process has one
            off = off_thread1(() -> caught(f))
            off === nothing || @test off[1] != 1 && off[2] isa AG.OffThread
            st = sticky_off_thread1(() -> caught(f))
            st === nothing || @test st[1] != 1 && st[2] && st[3] isa AG.OffThread
        end
        @test isempty(ran)                                          # no callback of the instrument ran elsewhere
        @test isempty(log.events) && r.gen == 0 && !r.busy[] && AG.running_command(sys) === nothing
        @test flags(sys).abort[]                                    # kept: no refused call claimed the slot
        flags(sys).abort[] = false
        @test AG.run_command(sys, :probe) === :probed && all(==(1), ran)   # on the body thread, it runs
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
        @test flags(sys).abort[]
        flags(sys).abort[] = false
    end

    @testset "showerror of every exception" begin
        p = AG.CommandPlan(; command=:laser_on, moves=["light on", "camera: one frame"], emits=true)
        q = AG.CommandPlan(; command=:laser_on, moves=["light on at 5 mW"], emits=true)
        r = AG.CommandPlan(; command=:move, args=Dict(:xy => (1.0, 2.0)))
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
        f = Obs.on(b -> push!(seen, b), r.busy)
        go = Base.Event()
        t = AG.start_job!(r, :first, () -> (wait(go); :one))
        @test t isa Task && r.busy[] && r.name === :first && r.gen == 1 && r.task === t
        @test AG.start_job!(r, :second, () -> :two) === :busy && r.gen == 1
        notify(go)
        @test fetch(t) === :one && !r.busy[] && seen == [true, false]
        Obs.off(f)
        # a job that throws is logged, never rethrown, and frees the slot
        @test_logs (:error, "job failed") begin
            t = AG.start_job!(r, :boom, () -> error("simulated failure"))
            wait(t)
        end
        @test !r.busy[] && r.gen == 2 && !istaskfailed(t)

        # a listener that throws as a job starts rolls the start back
        f = Obs.on(b -> b && error("surface closed"), r.busy)
        before = (r.gen, r.name, r.task)
        e = caught(() -> AG.start_job!(r, :refused, () -> :x))
        @test e isa ErrorException && msg(e) == "surface closed"
        @test !r.busy[] && (r.gen, r.name, r.task) == before
        Obs.off(f)
        t = AG.start_job!(r, :after, () -> :after)
        @test t isa Task && fetch(t) === :after && r.gen == 3
        # a listener that throws as a job ends is logged, and cannot keep the slot busy
        f = Obs.on(b -> b || error("surface closed"), r.busy)
        @test_logs (:error, "a busy listener failed") begin
            t = AG.start_job!(r, :ends, () -> :ends)
            wait(t)
        end
        @test fetch(t) === :ends && !r.busy[] && !istaskfailed(t)
        Obs.off(f)
        # start_job! returns its own job's task, whatever a listener starts meanwhile
        started, second = Ref(false), Ref{Any}(nothing)
        f = Obs.on(r.busy) do b
            if !b && !started[]
                started[] = true
                second[] = AG.start_job!(r, :second, () -> :two)
            end
        end
        t = AG.start_job!(r, :first, () -> :one)
        @test fetch(t) === :one
        @test second[] isa Task && second[] !== t && fetch(second[]) === :two
        Obs.off(f)

        r.closed = true
        @test AG.start_job!(r, :late, () -> :x) === :closed

        j = AG.JobRecord(; id=1, name=:scan, args=Dict(:n => 3))
        @test j.state === :running && isnan(j.t1) && j.message == "" && j.args isa Dict{Symbol,Any} && j.t0 <= time()
        @test AG.JobRecord(1, :scan, Dict{Symbol,Any}(), 0.0, 1.0, :done, "").state === :done
    end
end

end # module AgentCommandsTests
