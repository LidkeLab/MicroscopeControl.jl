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
"Whether an abort has reached the serialized command in `sys`'s slot."
armed(sys) = (core = AG.command_core(sys); r = @atomic core.run; r !== nothing && r.abort)
"Latch STOP as the body's `stop!` does: the latch, an abort of what runs, then `make_safe!`."
latch!(sys) = (flags(sys).stopped[] = true; AG.request_abort!(sys); AG.make_safe!(sys); nothing)
"A person clears STOP and resets the inhibit."
unlatch!(sys) = (flags(sys).stopped[] = false; AF.release!(sys); nothing)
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

# A logger that records, at each message, whether the abort it watches had already been armed.
struct FlagLogger <: CL.AbstractLogger
    probe::Function
    seen::Vector{Bool}
end
CL.min_enabled_level(::FlagLogger) = CL.Debug
CL.shouldlog(::FlagLogger, args...) = true
CL.catch_exceptions(::FlagLogger) = false
CL.handle_message(l::FlagLogger, args...; kwargs...) = (push!(l.seen, l.probe()); nothing)

# A logger that runs `act()` at the event log's report of a failed write of an event of kind `kind`: with a failing tee,
# a point inside the layer's own logging, where another thread's abort or an interrupt could arrive.
struct AtKindLogger <: CL.AbstractLogger
    kind::Symbol
    act::Function
end
CL.min_enabled_level(::AtKindLogger) = CL.Debug
CL.shouldlog(::AtKindLogger, args...) = true
CL.catch_exceptions(::AtKindLogger) = false
CL.handle_message(l::AtKindLogger, args...; kwargs...) = (get(kwargs, :kind, nothing) === l.kind && l.act(); nothing)

# A logger whose every report throws an ordinary error.
struct ThrowingLogger <: CL.AbstractLogger end
CL.min_enabled_level(::ThrowingLogger) = CL.Debug
CL.shouldlog(::ThrowingLogger, args...) = true
CL.catch_exceptions(::ThrowingLogger) = false
CL.handle_message(::ThrowingLogger, args...; kwargs...) = error("simulated logger failure")

"""
Run `f()` with the layer's internal test point `step` running `act()` (a stand-in for another thread acting there, or
for a forced interrupt landing there), then make the point a no-op again.
"""
function at_point(f, step::Symbol, act)
    @eval AG _test_point(s::Symbol) = (s === $(QuoteNode(step)) && $act(); nothing)
    try
        return Base.invokelatest(f)
    finally
        @eval AG @inline _test_point(::Symbol) = nothing
    end
end

# Structural checks of the layer's source: what a step sits inside, read from the parsed code rather than its text, so
# they match on function names and the flag's key only, never on local names, comments or layout.
"The parsed definition of the layer's function `name` in src/agent/commands.jl."
function layer_definition(name::Symbol)
    src = read(joinpath(pkgdir(MicroscopeControl), "src", "agent", "commands.jl"), String)
    defname(x) = x isa Expr && x.head in (:where, :(::)) ? defname(x.args[1]) :
                 x isa Expr && x.head === :call ? x.args[1] : nothing
    found = Expr[]
    walk(x) = x isa Expr &&
        (x.head === :function && defname(x.args[1]) === name ? push!(found, x) : foreach(walk, x.args))
    walk(Meta.parseall(src))
    length(found) == 1 || error("expected one definition of $name, found $(length(found))")
    return found[1]
end
"Each subexpression of `ex` for which `pred` holds, with the expressions that enclose it, outermost first."
function enclosed(pred, ex, chain=Expr[], out=Tuple{Expr,Vector{Expr}}[])
    ex isa Expr || return out
    pred(ex) && push!(out, (ex, copy(chain)))
    push!(chain, ex)
    foreach(a -> enclosed(pred, a, chain, out), ex.args)
    pop!(chain)
    return out
end
"Whether `ex` calls a function named `names` (qualified or not), directly or with a `do` block."
function calls_named(ex, names...)
    ex isa Expr || return false
    ex.head === :do && return calls_named(ex.args[1], names...)
    ex.head === :call || return false
    f = ex.args[1]
    f isa Expr && f.head === :. && (f = f.args[end]; f isa QuoteNode && (f = f.value))
    return f in names
end
"Whether `node` (enclosed by `chain`) lies in the body of the function passed to `_deferred`, and inside no call that
reopens interrupts."
function in_deferred_region(node, chain)
    i = findfirst(a -> calls_named(a, :_deferred), chain)
    (i === nothing || i == length(chain)) && return false
    body = chain[i+1]
    return body === chain[i].args[2] && body.head in (:->, :function) &&
           !any(a -> calls_named(a, :_interruptible, :reenable_sigint), chain)
end
"The innermost `try` enclosing `node`, and the part it is in: `:try` (the protected block), `:finally` or `:other`."
function innermost_try(node, chain)
    for i in length(chain):-1:1
        t = chain[i]
        t.head === :try || continue
        child = i == length(chain) ? node : chain[i+1]
        return (t, child === t.args[1] ? :try : length(t.args) >= 4 && child === t.args[4] ? :finally : :other)
    end
    return (nothing, :none)
end

"Run `f()` with `sys`'s event log teed to a stream every write to fails, and `logger` as the logger."
function with_failing_tee(f, sys, logger)
    log = AG.event_log(sys)
    io, path = failing_tee()
    log.tee[] = io
    try
        return CL.with_logger(f, logger)
    finally
        log.tee[] = nothing
        close(io)
        rm(path)
    end
end

# An exception whose showerror throws, or is interrupted.
struct BadShow <: Exception
    how::Symbol
end
Base.showerror(io::IO, e::BadShow) = e.how === :interrupt ? throw(InterruptException()) : error("showerror failed")
# An exception whose message says whether STOP is latched at the moment it is shown.
struct ShowsStop <: Exception
    sys::Any
end
Base.showerror(io::IO, e::ShowsStop) = print(io, "STOP latched when shown: ", AF.stopped(e.sys))

# A vector indexed from `first`, as an offset array is: read by indices 1:n it gives other values, or none.
struct Shifted <: AbstractVector{Int}
    v::Vector{Int}
    first::Int
end
Base.size(s::Shifted) = size(s.v)
Base.axes(s::Shifted) = (Base.IdentityUnitRange(s.first:s.first+length(s.v)-1),)
Base.IndexStyle(::Type{Shifted}) = IndexLinear()
Base.getindex(s::Shifted, i::Int) = s.v[i-s.first+1]

# A vector whose every read gives a new value: one read of a plan must serve both what is shown and what is bound.
mutable struct Live <: AbstractVector{Int}
    n::Int
end
Base.size(::Live) = (1,)
Base.IndexStyle(::Type{Live}) = IndexLinear()
Base.getindex(l::Live, i::Int) = (l.n += 1; l.n)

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
        # a declaration is frozen once made: the command and its arguments are immutable
        @test cmd.args isa Tuple{Vararg{AG.CommandArg}} && !ismutable(cmd) && !ismutable(cmd.args[1])
        @test AG.Command(; name=:c, doc="", confirm=false, plan=noop, execute=noop).args === ()
        # two arguments of one name are refused, whatever their types
        @test_throws "two arguments share a name" AG.Command(; name=:c, doc="", confirm=false, plan=noop, execute=noop,
            args=[AG.CommandArg(:n, Int, ""), AG.CommandArg(:n, Float64, "")])
        @test_throws "two arguments share a name" AG.register_command!(t, :d,
            (AG.CommandArg(:n, Int, ""), AG.CommandArg(:n, Int, "")), "", false, noop, noop)
        # the layer's own two commands are registered only by the layer's functions
        @test_throws "register_abort_command!" AG.register_command!(t, :abort, AG.CommandArg[], "", false, noop, noop;
            serialized=false)
        @test_throws "register_grant_command!" AG.register_command!(t, :agent_may_act,
            [AG.CommandArg(:on, Bool, "")], "", false, noop, noop; serialized=false)
        @test length(t) == 3
        ab = AG.register_abort_command!(t)
        @test t[:abort] === ab && !ab.serialized && isempty(ab.args) && ab.execute isa AG._AbortExecute
        gr = AG.register_grant_command!(t)
        @test t[:agent_may_act] === gr && !gr.serialized && gr.execute === AG._grant_execute

        core = AG.CommandCore(; table=t)
        @test (@atomic core.run) === nothing && !core.flags.stopped[] && isempty(core.events.events)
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
        # non-finite numbers are refused, at any level
        for (T, v) in ((Float64, NaN), (Float64, Inf), (Float64, -Inf), (Vector{Float64}, [1.0, NaN]),
                       (Tuple{Float64,Float64}, (Inf, 1.0)), (Union{Nothing,Float64}, -Inf))
            @test_throws "non-finite" AG.convert_arg(T, v)
        end
        e = caught(() -> AG.run_command(sys, :power_noargs; dry_run=true, mw=NaN))
        @test e isa AG.ArgError && e.kind === :bad_args && occursin("non-finite", e.detail)
        # a vector with other indices is read by iteration: its values, in a dense one-based vector or a tuple
        @test AG.convert_arg(Tuple{Int,Int}, Shifted([5, 6], 0)) === (5, 6)
        r = AG.convert_arg(Vector{Int}, Shifted([5, 6], 8))
        @test r == [5, 6] && r isa Vector{Int} && axes(r) == (Base.OneTo(2),)
        @test AG.convert_arg(Union{Nothing,Vector{Float64}}, Shifted([5, 6], -3)) == [5.0, 6.0]
        @test AG.run_command(sys, :tag; dry_run=true, v=Shifted([5, 6], 8)).args[:v] === (5, 6)
        @test AG._freeze(Shifted([5, 6], 0)) === (5, 6)
        AG.run_command(sys, :tag; v=Shifted([5, 6], 8))
        @test sys.last_tag == [5, 6] && sys.last_tag isa Vector{Int}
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
        hand(args; arg_types=((:mw, Float64),)) = AG.Confirmation("operator", AG.CommandPlan(; command=:power_noargs, args,
            moves=["set the light power"], emits=true, arg_types))
        @test caught(() -> AG.run_command(sys, :power_noargs; mw=1.0, confirmed=hand(Dict(:mw => 1)))) isa AG.ConfirmationMismatch
        @test caught(() -> AG.run_command(sys, :power_noargs; mw=1.0, confirmed=hand(Dict(:mw => 1.0)))) === nothing
        # ... and the declared types: one that names none, or others, binds nothing
        e = caught(() -> AG.run_command(sys, :power_noargs; mw=1.0, confirmed=hand(Dict(:mw => 1.0); arg_types=())))
        @test e isa AG.ConfirmationMismatch && occursin("declared differently", msg(e)) && occursin("mw::Float64", msg(e))
        @test caught(() -> AG.run_command(sys, :power_noargs; mw=1.0,
            confirmed=hand(Dict(:mw => 1.0); arg_types=((:mw, Int),)))) isa AG.ConfirmationMismatch
        handcount(k) = AG.Confirmation("operator", AG.CommandPlan(; command=:count, args=Dict(:k => k), arg_types=((:k, Int),)))
        @test caught(() -> AG.run_command(sys, :count; k=1, confirmed=handcount(true))) isa AG.ConfirmationMismatch
        @test caught(() -> AG.run_command(sys, :count; k=1, confirmed=handcount(1))) === nothing

        # a command re-declared with other argument types: its old confirmations bind nothing, though the values bind
        # alike, since execute may now take another method
        st = copy(AF.SIM_COMMANDS)
        decl(T) = AG.register_command!(st, :pair, [AG.CommandArg(:v, T, "two values")], "Keep two values.", false,
            (s, a) -> AG.CommandPlan(; command=:pair, moves=["keep two values"]), (s, a) -> (s.last_tag = a[:v]; nothing))
        decl(Vector{Int})
        s3 = AF.simscope(; table=st)
        cv = confirmed(s3, :pair; v=[1, 2])
        decl(Tuple{Int,Int})
        @test AG.run_command(s3, :pair; dry_run=true, v=[1, 2]).args == cv.plan.args      # the same values ...
        e = caught(() -> AG.run_command(s3, :pair; v=[1, 2], confirmed=cv))               # ... another schema
        @test e isa AG.ConfirmationMismatch && occursin("declared differently", msg(e)) && s3.last_tag === nothing
        @test caught(() -> AG.run_command(s3, :pair; v=[1, 2], confirmed=confirmed(s3, :pair; v=[1, 2]))) === nothing
        @test s3.last_tag === (1, 2)

        # the plan is read once: what a confirmation shows is what it binds, though each read of a value differs
        live = AG.CommandPlan(; command=:tag, args=Dict(:v => Live(0)), moves=["keep a value"], arg_types=((:v, Vector{Int}),))
        cl = AG.Confirmation("operator", live)
        @test cl.plan.args[:v] === (1,) && cl.bound.args === ((:v, (1,)),)
        @test caught(() -> AG.run_command(sys, :tag; v=[2], confirmed=cl)) isa AG.ConfirmationMismatch
        @test caught(() -> AG.run_command(sys, :tag; v=[1], confirmed=cl)) === nothing && sys.last_tag == [1]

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
        @test count(==(:command_refused), kinds_after(sys, n)) == 16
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
        @test AG.run_command(sys, :abort) === :scan                # what the abort reached
        notify(g.go)
        @test fetch(t) isa AG.Aborted
        @test sys.frames == 1                                       # stopped at its next checkpoint
        @test sys.safe_calls[] - safe0 == 1
        @test AG.running_command(sys) === nothing && !armed(sys) && !r.busy[]
        k = kinds_after(sys, n)
        @test k[1] === :command_start && :command_refused in k && k[end] === :command_aborted
        AF.release!(sys)

        # before the claim: an abort requested while nothing runs reaches nothing, and nothing is left for the next
        # command, which runs
        @test AG.request_abort!(sys) === nothing && (@atomic AG.command_core(sys).run) === nothing
        n = nevents(sys)
        @test AG.run_command(sys, :count; k=4) == 4
        @test kinds_after(sys, n) == [:command_start, :command_done]
        # after the claim: an abort from another task (another thread where there is one), once the command is in the
        # slot and before its next checkpoint, reaches it and stops it there
        frames = sys.frames
        t, g = held_job!(r, sys, :scan; n=1000)
        @test AG.running_command(sys) === :scan
        @test fetch(Threads.@spawn AG.request_abort!(sys)) === :scan && armed(sys)
        notify(g.go)
        @test fetch(t) isa AG.Aborted && sys.frames == frames + 1
        # an abort requested while the command logs its start, after the slot is claimed: kept, so its first
        # checkpoint stops it
        frames = sys.frames
        e = with_failing_tee(sys, AtKindLogger(:command_start, () -> AG.request_abort!(sys))) do
            caught(() -> AG.run_command(sys, :scan; n=3))
        end
        @test e isa AG.Aborted && sys.frames == frames
        AF.release!(sys)
        # the boundaries themselves: steps that never yield, so no task on this thread can run between them, and
        # another thread's view of their order cannot be staged; the order is held here, in the source. Admission:
        # claim the slot, and only then read the STOP latch. The end: the ordering point that takes the abort, then
        # the cleanup, its settling and the terminal event, and the release in a `finally`, whatever came before it.
        src = read(joinpath(pkgdir(MicroscopeControl), "src", "agent", "commands.jl"), String)
        body = src[findfirst("function _serialized!(", src).start:findfirst("_is_abort(sys, x)::Bool =", src).start]
        claim = findfirst("@atomicreplace core.run nothing => _Run(name)", body)
        stopread = findfirst("if flags.stopped[]", body)
        point = findfirst("fin, _ = @atomic core.run _ending nothing", body)
        cleanup = findfirst("            _make_safe!(sys, core, c, st)", body)
        settled = findfirst("st.decided = true", body)
        terminal = findfirst("_note!(core, st, aborted ? :command_aborted : :command_done", body)
        abnormal = findfirst("_abnormal_end!(sys, core, c, e, st)", body)
        release = findfirst("    finally\n        st.claimed && _release!(core, st, name)", body)
        @test all(!isnothing, (claim, stopread, point, cleanup, settled, terminal, abnormal, release))
        @test claim.stop < stopread.start && point.stop < cleanup.start && cleanup.stop < settled.start
        @test settled.stop < terminal.start && terminal.stop < release.start && abnormal.stop < release.start
        ae = src[findfirst("function _abnormal_end!(", src).start:end]
        @test findfirst("@atomic core.run _ending nothing", ae).stop < findfirst("_make_safe!(", ae).start
        # an end that finds a make_safe! that did not return latches STOP before anything else it does
        @test findfirst("core.flags.stopped[] = true", ae).stop < findfirst("@atomic core.run _ending nothing", ae).start
        rl = src[findfirst("function _release!(", src).start:end]
        @test findfirst("core.flags.stopped[] = true", rl).stop < findfirst("@atomic core.run _freed nothing", rl).start
        # a claim never admitted is closed to aborts, and its mark read, while the slot is still held
        @test findfirst("seen, _ = @atomic core.run _ending nothing", rl).stop < findfirst("@atomic core.run _freed nothing", rl).start
        # the claim is taken inside the region whose finally releases it
        @test findfirst("out = try", body).stop < claim.start

        # an abort that reached a command which then ended normally, unreported: the layer makes the instrument safe at
        # its end (it cannot tell whether the command honored it), and nothing is left for the next command
        late = copy(AF.SIM_COMMANDS)
        AG.register_command!(late, :late, AG.CommandArg[], "Its abort arrives after its last checkpoint.", false,
            (s, a) -> AG.CommandPlan(; command=:late), (s, a) -> (AG.request_abort!(s); :finished))
        s2 = AF.simscope(; table=late)
        @test AG.run_command(s2, :late) === :finished
        @test kinds_after(s2, 0) == [:command_start, :abort_ignored, :command_done] && s2.safe_calls[] == 1
        @test AG.event_log(s2).events[end-1].message == "pending at the end of :late; made safe"
        @test !armed(s2) && AG.running_command(s2) === nothing
        # a STOP latched with no abort (as a failed cleanup elsewhere latches it) before a command's end: made safe there
        AG.register_command!(late, :stop_late, AG.CommandArg[], "STOP latches during it, with no abort.", false,
            (s, a) -> AG.CommandPlan(; command=:stop_late), (s, a) -> (flags(s).stopped[] = true; :finished))
        s3 = AF.simscope(; table=late)
        @test AG.run_command(s3, :stop_late) === :finished && s3.safe_calls[] == 1 && !armed(s3)
        @test kinds_after(s3, 0) == [:command_start, :abort_ignored, :command_done]
        unlatch!(s3)
        # the slot is freed only after the end's cleanup: during make_safe! the slot still holds the command, at a
        # normal end and at an abnormal one
        inner = Any[]
        s2.safe_hook = s -> push!(inner, AG.running_command(s))
        @test AG.run_command(s2, :late) === :finished
        @test caught(() -> AG.run_command(s2, :lit_fail; confirmed=confirmed(s2, :lit_fail))) isa ErrorException
        @test inner == [:late, :lit_fail]
        AF.release!(s2)
        # a make_safe! that calls run_command is refused (it runs inside the layer's own steps): it fails, so STOP
        # latches, and the record says why; no command started from it
        s2.safe_hook = s -> AG.run_command(s, :count; k=1)
        n = nevents(s2)
        @test caught(() -> AG.run_command(s2, :lit_fail; confirmed=confirmed(s2, :lit_fail))) isa ErrorException
        @test AF.stopped(s2) && AG.running_command(s2) === nothing && !any(ev -> startswith(ev.message, "count"),
            AG.event_log(s2).events[n+1:end])
        @test any(ev -> ev.kind === :make_safe_failed && occursin("run_command(:count) refused: called from inside", ev.message),
            AG.event_log(s2).events[n+1:end])
        s2.safe_hook = nothing
        unlatch!(s2)

        # one core per call: run_command asks the system for its core once, and uses that core throughout
        s4 = AF.simscope()
        for call in (() -> AG.run_command(s4, :count; k=1), () -> AG.run_command(s4, :count; dry_run=true, k=1),
                     () -> AG.run_command(s4, :peek), () -> caught(() -> AG.run_command(s4, :laser_on)))
            c0 = s4.core_calls[]
            call()
            @test s4.core_calls[] - c0 == 1
        end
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
            @test AG.running_command(s) === nothing && kinds_after(s, n)[end] === :command_refused   # the slot free
            @test occursin("STOP is latched", AG.event_log(s).events[end].message)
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
        # an abort the instrument reports by its result with none requested (an interlock trip): made safe
        safe0, n = fs.safe_calls[], nevents(fs)
        @test AG.run_command(fs, :lit_trip; confirmed=lit(fs, :lit_trip)).status === :aborted
        @test !AF.emitting(fs) && fs.safe_calls[] - safe0 == 1 && kinds_after(fs, n) == [:command_start, :command_aborted]
        AF.release!(fs)
        # an abort that arrived while focusing, after the last checkpoint: after_execute stops focusing and reports it
        t, g = held_job!(r, fs, :focus; n=5)
        @test fs.phase === :focusing && fs.lamp.properties.is_on
        safe0, n = fs.safe_calls[], nevents(fs)
        AG.request_abort!(fs)
        notify(g.go)
        @test fetch(t) isa AG.Aborted
        @test fs.phase === :idle && !fs.lamp.properties.is_on && fs.safe_calls[] - safe0 == 1
        @test kinds_after(fs, n) == [:command_aborted] && !armed(fs)
        AF.release!(fs)
        @test AG.run_command(fs, :focus; n=2) === :focusing         # no abort: the focus lock runs on
        @test AG.run_command(fs, :unfocus) === nothing && fs.phase === :idle
        # an is_aborted that throws, on an exception: make_safe! has already run, and the end is a failure
        fs.classifier = :throws
        safe0, n = fs.safe_calls[], nevents(fs)
        empty!(fs.classified_after_safe)
        e = caught(() -> AG.run_command(fs, :lit_fail; confirmed=lit(fs, :lit_fail)))
        @test e isa ErrorException && occursin("simulated camera timeout", msg(e))
        @test !AF.emitting(fs) && fs.safe_calls[] - safe0 == 1 && fs.classified_after_safe == [safe0 + 1]
        @test kinds_after(fs, n) == [:command_start, :command_failed] && fs.safe_at == nevents(fs) - 1
        @test occursin("is_aborted threw: simulated classifier failure", AG.event_log(fs).events[end].message)
        AF.release!(fs)
        # an is_aborted that throws, on a result: an abnormal end, made safe, and the classifier's error rethrown
        safe0, n = fs.safe_calls[], nevents(fs)
        e = caught(() -> AG.run_command(fs, :acquire; n=1, confirmed=lit(fs, :acquire; n=1)))
        @test e isa ErrorException && occursin("simulated classifier failure", msg(e))
        @test fs.safe_calls[] - safe0 == 1 && kinds_after(fs, n) == [:command_start, :command_failed]
        @test occursin("acquire: simulated classifier failure", AG.event_log(fs).events[end].message)
        AF.release!(fs)
        # an is_aborted interrupted on an exception: made safe once, the failure recorded, and the interrupt rethrown
        fs.classifier = :interrupts
        safe0, n = fs.safe_calls[], nevents(fs)
        e = caught(() -> AG.run_command(fs, :lit_fail; confirmed=lit(fs, :lit_fail)))
        @test e isa InterruptException && !AF.emitting(fs) && fs.safe_calls[] - safe0 == 1
        @test kinds_after(fs, n) == [:command_start, :command_failed] && AG.running_command(fs) === nothing
        @test occursin("simulated camera timeout (interrupted while classifying)", AG.event_log(fs).events[end].message)
        fs.classifier = :full
        AF.release!(fs)

        # the layer's Aborted counts whatever is_aborted says: returned or thrown, with a classifier that knows only
        # the instrument's own records
        fs.classifier = :narrow
        for name in (:lit_return, :lit_steps)
            t, g = held_job!(r, fs, name; n=1000, confirmed=lit(fs, name; n=1000))
            @test AF.emitting(fs)
            safe0, n = fs.safe_calls[], nevents(fs)
            AG.request_abort!(fs)
            notify(g.go)
            @test fetch(t) isa AG.Aborted
            @test !AF.emitting(fs) && fs.safe_calls[] - safe0 == 1 && kinds_after(fs, n) == [:command_aborted]
            AF.release!(fs)
        end
        fs.classifier = :full
        # after_execute cannot undo it: the result is classified before the hook, which here returns nothing, and the
        # aborted result is what the caller gets, the layer's Aborted or the instrument's own record
        fs.after = :drops
        for (name, want) in ((:lit_return, r -> r isa AG.Aborted), (:acquire, r -> r == (status=:aborted, steps=fs.steps)))
            t, g = held_job!(r, fs, name; n=1000, confirmed=lit(fs, name; n=1000))
            safe0, n = fs.safe_calls[], nevents(fs)
            AG.request_abort!(fs)
            notify(g.go)
            @test want(fetch(t))
            @test !AF.emitting(fs) && fs.safe_calls[] - safe0 == 1 && kinds_after(fs, n) == [:command_aborted]
            AF.release!(fs)
        end
        fs.after = :full

        # a make_safe! that fails part way: every step tried, one error, logged; the command's own end still is; and
        # STOP latches, so nothing but the layer's :abort, the grant turning off and reads runs until a person clears it
        fs.lamp_fails[] = true
        t, g = held_job!(r, fs, :lit_steps; n=1000, confirmed=lit(fs, :lit_steps; n=1000))
        n = nevents(fs)
        AG.request_abort!(fs)
        notify(g.go)
        @test fetch(t) isa AG.Aborted
        @test kinds_after(fs, n) == [:make_safe_failed, :command_aborted]
        @test occursin("lamp off: the lamp does not answer", AG.event_log(fs).events[end-1].message)
        @test endswith(AG.event_log(fs).events[end-1].message, "; STOP latched")
        @test fs.inhibit[] && fs.phase === :idle && !AF.emitting(fs)  # beam safe and the phase reset despite the lamp
        fs.lamp_fails[] = false
        @test AF.stopped(fs)
        steps = fs.steps
        @test caught(() -> AG.run_command(fs, :tally)) isa AG.Stopped
        @test caught(() -> AG.run_command(fs, :nudge)) isa AG.Stopped && fs.steps == steps
        @test AG.run_command(fs, :peek) == steps && AG.run_command(fs, :abort) === nothing
        unlatch!(fs)
        @test AG.run_command(fs, :tally) == steps
        # a make_safe! that is interrupted: STOP latched, the end recorded, and the interrupt rethrown
        fs.safe_interrupted[] = true
        n = nevents(fs)
        e = caught(() -> AG.run_command(fs, :lit_fail; confirmed=lit(fs, :lit_fail)))
        @test e isa InterruptException && AF.stopped(fs) && AG.running_command(fs) === nothing
        @test kinds_after(fs, n) == [:command_start, :make_safe_failed, :command_failed]
        @test occursin("simulated camera timeout", AG.event_log(fs).events[end].message)
        fs.safe_interrupted[] = false
        @test caught(() -> AG.run_command(fs, :lit_steps; n=1, confirmed=lit(fs, :lit_steps; n=1))) isa AG.Stopped
        unlatch!(fs)
        @test !AF.emitting(fs)
        MicroscopeControl.shutdown(fs)

        # an abort the command honors itself, returning partial work that the default is_aborted does not count: the
        # abort was still pending at its end, so the layer made the instrument safe
        sys = AF.simscope()
        MicroscopeControl.initialize(sys)
        r = AG.CommandRunner()
        t, g = held_job!(r, sys, :partial; n=1000, confirmed=lit(sys, :partial; n=1000))
        @test AF.emitting(sys)
        safe0, n = sys.safe_calls[], nevents(sys)
        AG.request_abort!(sys)
        notify(g.go)
        @test fetch(t) == (partial=1,)
        @test !AF.emitting(sys) && sys.safe_calls[] - safe0 == 1 && sys.safe_at == n    # made safe, then the end logged
        @test kinds_after(sys, n) == [:abort_ignored, :command_done]
        @test AG.event_log(sys).events[end-1].message == "pending at the end of :partial; made safe"
        @test !armed(sys)
        AF.release!(sys)
        @test !AF.emitting(sys)
        # an abort that arrives after the end's ordering point (here, as its end is logged) finds the command ended:
        # request_abort! says it reached nothing, the layer's :abort logs that it arrived after the end, and nothing is
        # left for the next command. The light the command turned on is its result
        got, at_end, go_on2 = Any[], Base.Event(), Base.Event()
        safe0, n = sys.safe_calls[], nevents(sys)
        conf = lit(sys, :laser_on)
        at_point(:decided, () -> (push!(got, AG.request_abort!(sys)); notify(at_end); wait(go_on2))) do
            ct = @async AG.run_command(sys, :laser_on; confirmed=conf)
            waitfor(at_end)                       # the command's end is in its last steps, held there
            push!(got, AG.run_command(sys, :abort))   # from another task
            notify(go_on2)
            fetch(ct)
        end
        @test got == [nothing, nothing] && AF.emitting(sys) && sys.safe_calls[] == safe0
        @test kinds_after(sys, n) == [:command_start, :abort_requested, :command_done, :command_done]
        @test AG.event_log(sys).events[n+2].message == "arrived after :laser_on ended"
        @test AG.running_command(sys) === nothing && (@atomic AG.command_core(sys).run) === nothing
        frames, n = sys.frames, nevents(sys)
        @test AG.run_command(sys, :scan; n=2) === nothing && sys.frames == frames + 2   # the next command is not aborted
        @test kinds_after(sys, n) == [:command_start, :command_done]
        AF.light_off!(sys)
        MicroscopeControl.shutdown(sys)

        # an abort that reached a command which ended normally, with a make_safe! that fails: the record says so
        tl = copy(AF.FOCUS_COMMANDS)
        AG.register_command!(tl, :late, AG.CommandArg[], "Its abort arrives after its last checkpoint.", false,
            (s, a) -> AG.CommandPlan(; command=:late), (s, a) -> (AG.request_abort!(s); :finished))
        fl = AF.focusscope(; table=tl)
        MicroscopeControl.initialize(fl)
        fl.lamp_fails[] = true
        @test AG.run_command(fl, :late) === :finished
        @test kinds_after(fl, 0) == [:command_start, :make_safe_failed, :abort_ignored, :command_done]
        @test AG.event_log(fl).events[end-1].message == "pending at the end of :late; make_safe! failed; STOP latched"
        @test AF.stopped(fl)
        fl.lamp_fails[] = false
        unlatch!(fl)
        MicroscopeControl.shutdown(fl)
    end

    @testset "Terminal records: one per call, and an exception that cannot be shown" begin
        t = copy(AF.SIM_COMMANDS)
        for (name, how) in ((:bad_show, :error), (:bad_interrupt, :interrupt))
            AG.register_command!(t, name, AG.CommandArg[], "Light on, then a failure whose showerror fails.", true,
                (s, a) -> AG.CommandPlan(; command=name, moves=["light on"], emits=true),
                (s, a) -> (AF.light_on!(s); throw(BadShow(how))))
        end
        sys = AF.simscope(; table=t)
        MicroscopeControl.initialize(sys)
        for (name, want, text) in ((:bad_show, BadShow, "BadShow (its showerror failed)"),
                                   (:bad_interrupt, InterruptException, "BadShow (its showerror was interrupted)"))
            safe0, n = sys.safe_calls[], nevents(sys)
            e = caught(() -> AG.run_command(sys, name; confirmed=confirmed(sys, name)))
            @test e isa want && !AF.emitting(sys) && sys.safe_calls[] - safe0 == 1
            @test kinds_after(sys, n) == [:command_start, :command_failed] && occursin(text, AG.event_log(sys).events[end].message)
            @test AG.running_command(sys) === nothing
            AF.release!(sys)
        end
        MicroscopeControl.shutdown(sys)
    end

    @testset "A real interrupt (SIGINT) at each point of a serialized command's end, in a child process" begin
        if !Sys.isunix()
            @info "The real-SIGINT checks run only on Unix: Windows has no kill, and delivers Ctrl-C through its console."
            @test_skip false
        else
            # a child with this process's flags (coverage and bounds checks included), project and threads, so its
            # signal setting and any late signal stay there; it is killed, and the checks fail, if it runs too long
            script = joinpath(@__DIR__, "agent_sigint_child.jl")
            nt = "--threads=$(Threads.nthreads(:default)),$(Threads.nthreads(:interactive))"
            cmd = `$(Base.julia_cmd()) --project=$(Base.active_project()) $nt $script`
            out, err = tempname(), tempname()
            p = run(pipeline(ignorestatus(cmd); stdout=out, stderr=err); wait=false)
            timedout = timedwait(() -> !process_running(p), 900.0; pollint=0.5) === :timed_out
            if timedout                           # SIGTERM, a bounded grace, then SIGKILL: the suite never hangs here
                kill(p)
                timedwait(() -> !process_running(p), 10.0; pollint=0.5) === :timed_out && kill(p, Base.SIGKILL)
            end
            wait(p)
            lines = readlines(out)
            checks = [split(l, '\t') for l in lines if startswith(l, "CHECK\t")]
            @test !timedout && success(p) && "DONE" in lines && length(checks) == 24
            for c in checks
                @testset "$(c[2])" begin
                    @test c[3] == "true"
                end
            end
            if timedout || !success(p) || !("DONE" in lines) || any(c -> c[3] != "true", checks)
                println(join(lines, "\n"), "\n", read(err, String))   # the child's own account, for the failure
            end
            rm(out)
            rm(err)
        end
    end

    @testset "The slot after a reporting failure, and after a forced interrupt" begin
        # a logger that throws at every report, and Julia's SimpleLogger on a stream it cannot write: every event's
        # tee write fails, every report of it fails too, and still every command frees its slot and the next one runs
        late = copy(AF.SIM_COMMANDS)
        AG.register_command!(late, :late, AG.CommandArg[], "Its abort arrives after its last checkpoint.", false,
            (s, a) -> AG.CommandPlan(; command=:late), (s, a) -> (AG.request_abort!(s); :finished))
        sys = AF.simscope(; table=late)
        MicroscopeControl.initialize(sys)
        ropath = tempname()
        touch(ropath)
        ro = open(ropath, "r")                    # SimpleLogger's stream: every write to it fails
        for logger in (ThrowingLogger(), CL.SimpleLogger(ro))
            k = 0
            for (name, kw, want) in ((:laser_on, (), :command_done), (:lit_fail, (), :command_failed),
                                     (:late, (), :command_done), (:count, (k=1,), :command_done))
                n = nevents(sys)
                conf = name in (:laser_on, :lit_fail) ? confirmed(sys, name) : nothing
                e = with_failing_tee(sys, logger) do
                    caught(() -> AG.run_command(sys, name; confirmed=conf, kw...))
                end
                @test AG.running_command(sys) === nothing && kinds_after(sys, n)[end] === want
                @test AG.run_command(sys, :count; k=(k += 1)) == k        # the next command is admitted
                AF.release!(sys)
            end
            # a make_safe! that fails, with every report failing: STOP latched and the slot free
            sys.safe_hook = s -> error("simulated shutter stuck")
            n = nevents(sys)
            with_failing_tee(sys, logger) do
                caught(() -> AG.run_command(sys, :lit_fail; confirmed=confirmed(sys, :lit_fail)))
            end
            @test AG.running_command(sys) === nothing && AF.stopped(sys) && :make_safe_failed in kinds_after(sys, n)
            sys.safe_hook = nothing
            unlatch!(sys)
        end
        close(ro)
        rm(ropath)

        # a forced interrupt (Julia's repeated Ctrl-C, which passes the deferral), stood in for by an InterruptException
        # thrown at one of the layer's own steps: the layer never accepts the next command with the cleanup unsettled
        fs = AF.focusscope()
        MicroscopeControl.initialize(fs)
        once = Ref(true)
        # before the cleanup of an aborted result, once: the abnormal end makes the instrument safe all the same
        e = at_point(:cleanup, () -> once[] && (once[] = false; throw(InterruptException()))) do
            caught(() -> AG.run_command(fs, :lit_trip; confirmed=confirmed(fs, :lit_trip)))
        end
        @test e isa InterruptException && !AF.emitting(fs) && AG.running_command(fs) === nothing && !AF.stopped(fs)
        AF.release!(fs)
        # before every cleanup: make_safe! never runs, so the release latches STOP and records why, and the next
        # serialized command is refused
        n = nevents(fs)
        e = at_point(:cleanup, () -> throw(InterruptException())) do
            caught(() -> AG.run_command(fs, :lit_fail; confirmed=confirmed(fs, :lit_fail)))
        end
        @test e isa InterruptException && AF.stopped(fs) && AG.running_command(fs) === nothing
        @test AF.emitting(fs)                     # the limit: the instrument can be left unsafe, STOP latched
        @test kinds_after(fs, n)[end] === :stop_latched &&
              AG.event_log(fs).events[end].message == "lit_fail: its end was cut short before it settled its cleanup; STOP latched"
        @test caught(() -> AG.run_command(fs, :tally)) isa AG.Stopped
        unlatch!(fs)
        # after a make_safe! that threw, before STOP is latched, in an abnormal end: the release latches STOP all the
        # same, and records that make_safe! did not return
        fs.lamp_fails[] = true
        n = nevents(fs)
        e = at_point(:latch, () -> throw(InterruptException())) do
            caught(() -> AG.run_command(fs, :lit_fail; confirmed=confirmed(fs, :lit_fail)))
        end
        @test e isa InterruptException && AF.stopped(fs) && AG.running_command(fs) === nothing
        @test kinds_after(fs, n)[end] === :make_safe_failed &&
              AG.event_log(fs).events[end].message == "lit_fail: make_safe! did not return; STOP latched"
        @test caught(() -> AG.run_command(fs, :tally)) isa AG.Stopped
        unlatch!(fs)
        # ... and at a normal end: the end finds a make_safe! that did not return, latches STOP first, records it, and
        # does not call it again
        safe0, n = fs.safe_calls[], nevents(fs)
        e = at_point(:latch, () -> throw(InterruptException())) do
            caught(() -> AG.run_command(fs, :lit_trip; confirmed=confirmed(fs, :lit_trip)))
        end
        @test e isa InterruptException && AF.stopped(fs) && AG.running_command(fs) === nothing && fs.safe_calls[] - safe0 == 1
        @test any(ev -> ev.kind === :make_safe_failed && ev.message == "lit_trip: make_safe! did not return; STOP latched",
                  AG.event_log(fs).events[n+1:end])
        fs.lamp_fails[] = false
        unlatch!(fs)
        # after the claim, before the STOP read: nothing ran, so the claim is freed and no cleanup is owed
        e = at_point(:claimed, () -> throw(InterruptException())) do
            caught(() -> AG.run_command(fs, :tally))
        end
        @test e isa InterruptException && AG.running_command(fs) === nothing && !AF.stopped(fs)
        @test AG.run_command(fs, :tally) == fs.steps
        # after the end's decision, before its terminal event: nothing makes a new cleanup. A command that needed none
        # keeps its result (the light on, as asked), one that was made safe is not made safe again, nothing records a
        # failure, the slot is free and STOP clear
        safe0 = sys.safe_calls[]
        e = at_point(:decided, () -> throw(InterruptException())) do
            caught(() -> AG.run_command(sys, :laser_on; confirmed=confirmed(sys, :laser_on)))
        end
        @test e isa InterruptException && AF.emitting(sys) && sys.safe_calls[] == safe0
        @test AG.running_command(sys) === nothing && !AF.stopped(sys)
        AF.release!(sys)
        safe0, n = fs.safe_calls[], nevents(fs)
        e = at_point(:decided, () -> throw(InterruptException())) do
            caught(() -> AG.run_command(fs, :lit_trip; confirmed=confirmed(fs, :lit_trip)))
        end
        @test e isa InterruptException && !AF.emitting(fs) && fs.safe_calls[] - safe0 == 1
        @test AG.running_command(fs) === nothing && !AF.stopped(fs)
        @test !any(ev -> ev.kind in (:command_failed, :command_aborted, :make_safe_failed), AG.event_log(fs).events[n+1:end])
        AF.release!(fs)
        # before the release: the slot stays held, and the next serialized command is refused busy
        e = at_point(:release, () -> throw(InterruptException())) do
            caught(() -> AG.run_command(fs, :tally))
        end
        @test e isa InterruptException && AG.running_command(fs) === :tally
        @test caught(() -> AG.run_command(fs, :tally)) isa AG.CommandBusy
        @atomic AG.command_core(fs).run = nothing  # a person's restart of the layer, in this test
        AF.release!(fs)
        @test AG.run_command(fs, :tally) == fs.steps
        MicroscopeControl.shutdown(fs)

        # an abort that marks a claim STOP then refuses at admission (another thread, between the claim and the STOP
        # read): recorded, and nothing of it is left
        got = Any[]
        n = nevents(sys)
        e = at_point(:claimed, () -> (push!(got, AG.request_abort!(sys)); flags(sys).stopped[] = true)) do
            caught(() -> AG.run_command(sys, :count; k=1))
        end
        @test e isa AG.Stopped && got == [:count] && AG.running_command(sys) === nothing
        @test kinds_after(sys, n) == [:command_refused, :abort_ignored]
        @test AG.event_log(sys).events[end].message == "an abort reached :count, which STOP refused before it ran"
        unlatch!(sys)
        # ... and the same, with the report of that abort interrupted: the caller gets the interrupt, not the refusal
        e = with_failing_tee(sys, AtKindLogger(:abort_ignored, () -> throw(InterruptException()))) do
            at_point(:claimed, () -> (AG.request_abort!(sys); flags(sys).stopped[] = true)) do
                caught(() -> AG.run_command(sys, :count; k=1))
            end
        end
        @test e isa InterruptException && AG.running_command(sys) === nothing && AF.stopped(sys)
        unlatch!(sys)
        # an abort that marks a claim whose admission a forced interrupt then cuts short: the abort was acknowledged,
        # so the layer owes it; STOP was not latched, so the release latches it and says why, and the next serialized
        # command is refused
        got = Any[]
        n = nevents(sys)
        e = at_point(:claimed, () -> (push!(got, AG.request_abort!(sys)); throw(InterruptException()))) do
            caught(() -> AG.run_command(sys, :count; k=1))
        end
        @test e isa InterruptException && got == [:count] && AG.running_command(sys) === nothing && AF.stopped(sys)
        @test kinds_after(sys, n) == [:stop_latched] &&
              AG.event_log(sys).events[end].message == "an abort reached :count, whose admission was cut short; STOP latched"
        @test caught(() -> AG.run_command(sys, :count; k=2)) isa AG.Stopped
        unlatch!(sys)
        # a make_safe! that returns anything but nothing (a pending task, say) has not settled the cleanup: STOP
        # latched and recorded, and nothing records the instrument as made safe
        sys.safe_return = @async nothing
        n = nevents(sys)
        e = caught(() -> AG.run_command(sys, :lit_fail; confirmed=confirmed(sys, :lit_fail)))
        @test e isa ErrorException && AF.stopped(sys) && AG.running_command(sys) === nothing
        @test kinds_after(sys, n) == [:command_start, :make_safe_failed, :command_failed]
        @test AG.event_log(sys).events[n+2].message == "lit_fail: make_safe! returned a Task, not nothing; STOP latched"
        @test caught(() -> AG.run_command(sys, :count; k=3)) isa AG.Stopped
        unlatch!(sys)
        # ... and at a normal end that needed it: the record of the pending abort says so
        sys.safe_return = 1
        n = nevents(sys)
        e = caught(() -> AG.run_command(sys, :late))  # its abort arrives after its last checkpoint
        @test e === nothing && AF.stopped(sys)
        @test any(ev -> ev.kind === :abort_ignored && endswith(ev.message, "make_safe! failed; STOP latched"),
                  AG.event_log(sys).events[n+1:end])
        sys.safe_return = nothing
        unlatch!(sys)
        MicroscopeControl.shutdown(sys)
    end

    @testset "The layer's :abort: its on_abort only for a command it reached, and the slot held while it runs" begin
        t = copy(AF.SIM_COMMANDS)
        entered, go_on, calls, block = Base.Event(), Base.Event(), Ref(0), Ref(false)
        AG.register_abort_command!(t; on_abort=s -> (calls[] += 1; notify(entered); block[] && wait(go_on); nothing))
        sys = AF.simscope(; table=t)
        MicroscopeControl.initialize(sys)
        r = AG.CommandRunner()
        # nothing running: no on_abort, and nothing returned
        n = nevents(sys)
        @test AG.run_command(sys, :abort) === nothing && calls[] == 0
        @test kinds_after(sys, n) == [:abort_requested, :command_done] && AG.event_log(sys).events[n+1].message == "none"
        # a running command: on_abort runs (held at a wait); the command ends, but its slot is not freed to another
        # command until on_abort returns
        block[] = true
        jt, g = held_job!(r, sys, :scan; n=1000)
        at = @async AG.run_command(sys, :abort)
        waitfor(entered)
        @test armed(sys) && calls[] == 1
        notify(g.go)
        @test fetch(jt) isa AG.Aborted && AG.running_command(sys) === :scan
        @test caught(() -> AG.run_command(sys, :count; k=1)) isa AG.CommandBusy
        # ... nor does an unserialized movement start, which the abort's action could stop: refused, typed and logged.
        # A read, the layer's :abort and the grant turning off are not refused
        n = nevents(sys)
        e = caught(() -> AG.run_command(sys, :nudge))
        @test e isa AG.AbortInFlight && e.command === :nudge && e.aborting === :scan && sys.stage.real_x == 0.0
        @test kinds_after(sys, n) == [:command_refused]
        @test AG.run_command(sys, :peek) == (0.0, 0.0)
        block[] = false                           # the held on_abort still waits; a later one would not
        @test AG.run_command(sys, :abort) === nothing && calls[] == 1   # it finds the command ended: no on_abort
        e = caught(() -> AG.run_command(sys, :agent_may_act; on=false))   # past admission: PR 1 has no body for it
        @test e isa ErrorException && e.msg == "no body holds this system"
        @test caught(() -> AG.run_command(sys, :agent_may_act; on=true,
            confirmed=confirmed(sys, :agent_may_act; on=true))) isa AG.AbortInFlight          # turning it on is
        notify(go_on)
        @test fetch(at) === :scan                 # what the abort reached, as request_abort! returns
        @test AG.running_command(sys) === nothing && AG.run_command(sys, :count; k=2) == 2 && !AF.stopped(sys)
        @test AG.run_command(sys, :nudge) == (0.1, 0.0)        # once on_abort has returned, it runs
        AF.release!(sys)

        # two :abort calls whose on_aborts are held, released in either order: the slot is freed only after both and
        # the command's end
        for order in ((1, 2), (2, 1))
            gates = [Base.Event(), Base.Event()]
            ins = [Base.Event(), Base.Event()]
            k = Ref(0)
            t2 = copy(AF.SIM_COMMANDS)
            AG.register_abort_command!(t2; on_abort=s -> (i = (k[] += 1); notify(ins[i]); wait(gates[i]); nothing))
            s2 = AF.simscope(; table=t2)
            MicroscopeControl.initialize(s2)
            r2 = AG.CommandRunner()
            jt, g = held_job!(r2, s2, :scan; n=1000)
            a1 = @async AG.run_command(s2, :abort)
            waitfor(ins[1])
            a2 = @async AG.run_command(s2, :abort)
            waitfor(ins[2])
            notify(g.go)
            @test fetch(jt) isa AG.Aborted && AG.running_command(s2) === :scan
            notify(gates[order[1]])
            @test fetch(order[1] == 1 ? a1 : a2) === :scan
            @test AG.running_command(s2) === :scan && caught(() -> AG.run_command(s2, :count; k=1)) isa AG.CommandBusy
            notify(gates[order[2]])
            @test fetch(order[2] == 1 ? a1 : a2) === :scan
            @test AG.running_command(s2) === nothing && AG.run_command(s2, :count; k=3) == 3 && !AF.stopped(s2)
            MicroscopeControl.shutdown(s2)
        end

        # an on_abort whose action may outlive it: one that returns a task still running, and one that throws (its
        # acknowledgement timed out). The layer cannot know the action is done, so STOP latches, and it is logged
        for (label, act, want) in (("returns a task", s -> (@async sleep(0.05)), nothing),
                                   ("throws", s -> error("simulated acknowledgement timeout"), ErrorException))
            t3 = copy(AF.SIM_COMMANDS)
            AG.register_abort_command!(t3; on_abort=act)
            s3 = AF.simscope(; table=t3)
            MicroscopeControl.initialize(s3)
            r3 = AG.CommandRunner()
            jt, g = held_job!(r3, s3, :scan; n=1000)
            n = nevents(s3)
            e = caught(() -> AG.run_command(s3, :abort))
            @test want === nothing ? e === nothing : e isa want
            @test AF.stopped(s3) && kinds_after(s3, n) == [:abort_requested, :command_failed]
            @test endswith(AG.event_log(s3).events[end].message, "so its action may not be done; STOP latched")
            notify(g.go)
            @test fetch(jt) isa AG.Aborted && AG.running_command(s3) === nothing
            unlatch!(s3)
            MicroscopeControl.shutdown(s3)
        end
        # an on_abort that throws: STOP is latched before its failure is formatted (a showerror that reads it)
        tp = copy(AF.SIM_COMMANDS)
        AG.register_abort_command!(tp; on_abort=s -> throw(ShowsStop(s)))
        sp = AF.simscope(; table=tp)
        MicroscopeControl.initialize(sp)
        rp = AG.CommandRunner()
        jt, g = held_job!(rp, sp, :scan; n=1000)
        @test caught(() -> AG.run_command(sp, :abort)) isa ShowsStop && AF.stopped(sp)
        @test occursin("STOP latched when shown: true", AG.event_log(sp).events[end].message)
        notify(g.go)
        @test fetch(jt) isa AG.Aborted && AG.running_command(sp) === nothing
        unlatch!(sp)
        MicroscopeControl.shutdown(sp)
        # an on_abort that throws, whose failure report is interrupted: the caller gets the interrupt
        t4 = copy(AF.SIM_COMMANDS)
        AG.register_abort_command!(t4; on_abort=s -> error("simulated actuator timeout"))
        s4 = AF.simscope(; table=t4)
        MicroscopeControl.initialize(s4)
        r4 = AG.CommandRunner()
        jt, g = held_job!(r4, s4, :scan; n=1000)
        e = with_failing_tee(s4, AtKindLogger(:command_failed, () -> throw(InterruptException()))) do
            caught(() -> AG.run_command(s4, :abort))
        end
        @test e isa InterruptException && AF.stopped(s4)
        notify(g.go)
        @test fetch(jt) isa AG.Aborted && AG.running_command(s4) === nothing
        unlatch!(s4)
        # after the count, before on_abort runs: nothing of it ran, so no STOP; the count is undone, and the command's
        # end frees the slot
        jt, g = held_job!(r4, s4, :scan; n=1000)
        e = at_point(:counted, () -> throw(InterruptException())) do
            caught(() -> AG.run_command(s4, :abort))
        end
        @test e isa InterruptException && !AF.stopped(s4) && armed(s4)
        notify(g.go)
        @test fetch(jt) isa AG.Aborted && AG.running_command(s4) === nothing
        MicroscopeControl.shutdown(s4)
        # after an on_abort returned nothing, before the layer read what it returned (a forced interrupt): the layer
        # cannot know its action is done, so STOP latches before the count is undone, and it is recorded
        t5 = copy(AF.SIM_COMMANDS)
        AG.register_abort_command!(t5; on_abort=s -> nothing)
        s5 = AF.simscope(; table=t5)
        MicroscopeControl.initialize(s5)
        r5 = AG.CommandRunner()
        jt, g = held_job!(r5, s5, :scan; n=1000)
        n = nevents(s5)
        e = at_point(:returned, () -> throw(InterruptException())) do
            caught(() -> AG.run_command(s5, :abort))
        end
        @test e isa InterruptException && AF.stopped(s5) && kinds_after(s5, n) == [:abort_requested, :command_failed]
        @test AG.event_log(s5).events[end].message ==
              "abort: on_abort was interrupted before the layer saw it return `nothing`, so its action may not be done; STOP latched"
        notify(g.go)
        @test fetch(jt) isa AG.Aborted && AG.running_command(s5) === nothing
        unlatch!(s5)
        # ... and a second forced interrupt as the catch is entered, before it records the throw: the record still says
        # only what the layer saw, never that on_abort returned something
        jt, g = held_job!(r5, s5, :scan; n=1000)
        n = nevents(s5)
        e = at_point(:returned, () -> throw(InterruptException())) do
            # both points throw: the stand-in for two forced interrupts in a row
            @eval AG _test_point(s::Symbol) = (s in (:returned, :abort_caught) && throw(InterruptException()); nothing)
            Base.invokelatest(caught, () -> AG.run_command(s5, :abort))
        end
        @test e isa InterruptException && AF.stopped(s5) && kinds_after(s5, n) == [:abort_requested, :command_failed]
        @test AG.event_log(s5).events[end].message ==
              "abort: on_abort was interrupted before the layer saw it return `nothing`, so its action may not be done; STOP latched"
        notify(g.go)
        @test fetch(jt) isa AG.Aborted && AG.running_command(s5) === nothing
        unlatch!(s5)
        # its final admission check is made inside its deferred region (inside the layer's steps), so an interrupt that
        # arrives after the check is held until the abort has taken its step and recorded it (a real SIGINT there is
        # checked in the child process)
        jt, g = held_job!(r5, s5, :scan; n=1000)
        n = nevents(s5)
        inside = Bool[]
        got = at_point(:abort_admitted, () -> push!(inside, AG._in_layer_step())) do
            AG.run_command(s5, :abort)
        end
        @test got === :scan && inside == [true] && kinds_after(s5, n) == [:abort_requested, :command_done]
        notify(g.go)
        @test fetch(jt) isa AG.Aborted && AG.running_command(s5) === nothing && !AF.stopped(s5)
        # ... and that check itself, not only the test point beside it, lies in the region: in the parsed code, every
        # STOP check of the :abort sits in the body of the function passed to _deferred, inside no call that reopens
        # interrupts
        checks = enclosed(e -> calls_named(e, :_check_stopped), layer_definition(:_run_layer_abort))
        @test !isempty(checks) && all(nc -> in_deferred_region(nc...), checks)
        MicroscopeControl.shutdown(s5)
        MicroscopeControl.shutdown(sys)
    end

    @testset "A returned Aborted keeps its classification; on_abort's records say what is known" begin
        # execute returned the layer's Aborted, and an interrupt then ends the command in after_execute: made safe once,
        # and recorded as the abort it is, with what ended it
        t = copy(AF.FOCUS_COMMANDS)
        AG.register_command!(t, :lit_aborted, AG.CommandArg[], "Laser on, then returns an Aborted.", true,
            (s, a) -> AG.CommandPlan(; command=:lit_aborted, moves=["laser on"], emits=true),
            (s, a) -> (AF.light_on!(s); AG.Aborted()))
        fs = AF.focusscope(; table=t)
        MicroscopeControl.initialize(fs)
        fs.after = :interrupts
        safe0, n = fs.safe_calls[], nevents(fs)
        e = caught(() -> AG.run_command(fs, :lit_aborted; confirmed=confirmed(fs, :lit_aborted)))
        @test e isa InterruptException && !AF.emitting(fs) && fs.safe_calls[] - safe0 == 1 && !AF.stopped(fs)
        @test kinds_after(fs, n) == [:command_start, :command_aborted]
        @test startswith(AG.event_log(fs).events[end].message, "lit_aborted: its result was aborted; then InterruptException")
        fs.after = :full
        AF.release!(fs)
        MicroscopeControl.shutdown(fs)

        # on_abort interrupted (as it was called or while it ran): the layer cannot tell whether it was entered, so
        # STOP latches and the record says so, never that it threw
        for (label, act, want) in (("interrupted", s -> throw(InterruptException()), InterruptException),
                                   ("throw(nothing)", s -> throw(nothing), Nothing))
            t2 = copy(AF.SIM_COMMANDS)
            AG.register_abort_command!(t2; on_abort=act)
            s2 = AF.simscope(; table=t2)
            MicroscopeControl.initialize(s2)
            r2 = AG.CommandRunner()
            jt, g = held_job!(r2, s2, :scan; n=1000)
            n = nevents(s2)
            e = try
                AG.run_command(s2, :abort)
                :returned
            catch err
                err
            end
            @test (want === Nothing ? e === nothing : e isa want) && AF.stopped(s2)
            msg = AG.event_log(s2).events[end].message
            @test kinds_after(s2, n) == [:abort_requested, :command_failed]
            @test label == "interrupted" ? occursin("on_abort was interrupted before the layer saw it return `nothing`", msg) :
                  occursin("on_abort threw: nothing", msg)
            notify(g.go)
            @test fetch(jt) isa AG.Aborted && AG.running_command(s2) === nothing
            unlatch!(s2)
            # a thrown nothing whose failure report is interrupted: the caller gets the interrupt
            if label == "throw(nothing)"
                jt, g = held_job!(r2, s2, :scan; n=1000)
                e = with_failing_tee(s2, AtKindLogger(:command_failed, () -> throw(InterruptException()))) do
                    caught(() -> AG.run_command(s2, :abort))
                end
                @test e isa InterruptException && AF.stopped(s2)
                notify(g.go)
                @test fetch(jt) isa AG.Aborted
                unlatch!(s2)
            end
            MicroscopeControl.shutdown(s2)
        end
    end

    @testset "No command runs from inside the layer's own steps" begin
        # a reporter (the logger an event's failed tee write reaches) that calls run_command, on each path: refused at
        # once, typed, and nothing of the command starts; the command being reported ends as it would
        t = copy(AF.SIM_COMMANDS)
        AG.register_abort_command!(t; on_abort=s -> nothing)
        AG.register_command!(t, :peek_twice, AG.CommandArg[], "Where the stage is, read through another command.", false,
            (s, a) -> AG.CommandPlan(; command=:peek_twice), (s, a) -> AG.run_command(s, :peek); serialized=false)
        sys = AF.simscope(; table=t)
        MicroscopeControl.initialize(sys)
        conf = confirmed(sys, :laser_on)
        for (label, kind, call) in (("unserialized", :command_done, () -> AG.run_command(sys, :peek)),
                                    ("serialized", :command_done, () -> AG.run_command(sys, :count; k=1)),
                                    (":abort", :abort_requested, () -> AG.run_command(sys, :abort)))
            got, once = Any[], Ref(true)
            n = nevents(sys)
            out = with_failing_tee(sys, AtKindLogger(kind, () -> once[] &&
                    (once[] = false; push!(got, caught(() -> AG.run_command(sys, :laser_on; confirmed=conf)))))) do
                caught(call)
            end
            @test length(got) == 1 && got[1] isa AG.ReentryRefused && got[1].command === :laser_on
            @test !AF.emitting(sys) && !any(ev -> startswith(ev.message, "laser_on"), AG.event_log(sys).events[n+1:end])
            @test out === nothing && AG.running_command(sys) === nothing && !AF.stopped(sys)
        end
        # an error while an unserialized command's arguments are prepared (stood in for at its seam) is recorded
        n = nevents(sys)
        e = at_point(:arguments, () -> error("simulated argument fault")) do
            caught(() -> AG.run_command(sys, :nudge))
        end
        @test e isa ErrorException && kinds_after(sys, n) == [:command_failed] &&
              occursin("simulated argument fault", AG.event_log(sys).events[end].message)
        # an execute that runs another command is not inside the layer's steps: it is unaffected
        @test AG.run_command(sys, :peek_twice) == (0.0, 0.0)
        # a task spawned from inside those steps is not inside them either: its command runs
        spawned, once = Ref{Any}(nothing), Ref(true)
        with_failing_tee(sys, AtKindLogger(:command_done, () -> once[] &&
                (once[] = false; spawned[] = @async AG.run_command(sys, :peek)))) do
            AG.run_command(sys, :count; k=2)
        end
        @test fetch(spawned[]) == (0.0, 0.0)
        # the per-task flag is set inside the try whose finally restores it: a forced interrupt just after it is set
        # (stood in for at its seam, in a task of its own) leaves the task unmarked, at the set that opens the layer's
        # steps, and at the one that opens the execute, where the steps around it still see the flag as they unwind
        e, inside = at_point(:flag_set, () -> throw(InterruptException())) do
            fetch(@async (caught(() -> Base.invokelatest(AG.run_command, sys, :peek)), AG._in_layer_step()))
        end
        @test e isa InterruptException && !inside
        hits, seen = Ref(0), Bool[]
        @eval AG _test_point(s::Symbol) = (s === :flag_set && ($hits[] += 1) == 2 && throw(InterruptException());
                                           s === :moved && push!($seen, _in_layer_step()); nothing)
        n = nevents(sys)
        e, inside = try
            fetch(@async (caught(() -> Base.invokelatest(AG.run_command, sys, :peek)), AG._in_layer_step()))
        finally
            @eval AG @inline _test_point(::Symbol) = nothing
        end
        @test e isa InterruptException && seen == [true] && !inside && kinds_after(sys, n) == [:command_failed]
        @test AG.run_command(sys, :peek) == (0.0, 0.0)
        # ... and the set itself, not only the test point beside it, lies inside that try: in the parsed code, the one
        # assignment to the flag's key in a finally is the restore, and every other assignment to it sits in the
        # protected block of that same try, in no other try
        isflag(e) = e.head === :(=) && e.args[1] isa Expr && e.args[1].head === :ref &&
                    e.args[1].args[end] === :_LAYER_STEP
        places = [innermost_try(node, chain) for (node, chain) in enclosed(isflag, layer_definition(:_layer_step))]
        restores = filter(p -> p[2] === :finally, places)
        sets = filter(p -> p[2] !== :finally, places)
        @test length(restores) == 1 && !isempty(sets) && all(p -> p[1] === restores[1][1] && p[2] === :try, sets)
        MicroscopeControl.shutdown(sys)
    end

    @testset "A movement whose run overlaps an on_abort is treated as reached by it" begin
        # an on_abort may act on a whole actuator (a stage stop stops every motion of that stage), so an unserialized
        # movement whose run overlaps one, in either order, never ends with a success record
        t = copy(AF.SIM_COMMANDS)
        ab_in, ab_go = Ref(Base.Event()), Ref(Base.Event())
        AG.register_abort_command!(t; on_abort=s -> (notify(ab_in[]); wait(ab_go[]); nothing))
        mv_in, mv_go, fail = Ref(Base.Event()), Ref(Base.Event()), Ref(false)
        AG.register_command!(t, :nudge_wait, AG.CommandArg[], "Stage x + 0.1, after a pause.", false,
            (s, a) -> AG.CommandPlan(; command=:nudge_wait, moves=["stage x + 0.1"]),
            function (s, a)
                notify(mv_in[])
                wait(mv_go[])
                fail[] && error("simulated stage fault")
                return AF._move!(s, s.stage.real_x + 0.1, s.stage.real_y)
            end; serialized=false)
        AG.register_command!(t, :peek_wait, AG.CommandArg[], "Where the stage is, after a pause.", false,
            (s, a) -> AG.CommandPlan(; command=:peek_wait),
            (s, a) -> (notify(mv_in[]); wait(mv_go[]); (s.stage.real_x, s.stage.real_y)); serialized=false)
        fresh!() = (ab_in[] = Base.Event(); ab_go[] = Base.Event(); mv_in[] = Base.Event(); mv_go[] = Base.Event())
        sys = AF.simscope(; table=t)
        MicroscopeControl.initialize(sys)
        r = AG.CommandRunner()
        start_abort() = (at = @async AG.run_command(sys, :abort); waitfor(ab_in[]); at)

        # the movement first: admitted and paused before its stage call, then an abort's on_abort begins; the movement
        # ends while it is outstanding: Aborted, recorded as such, whatever execute returned
        fresh!()
        jt, g = held_job!(r, sys, :scan; n=1000)
        mt = @async caught(() -> AG.run_command(sys, :nudge_wait))
        waitfor(mv_in[])
        at = start_abort()
        notify(g.go)
        @test fetch(jt) isa AG.Aborted
        n = nevents(sys)
        notify(mv_go[])
        @test fetch(mt) isa AG.Aborted
        @test kinds_after(sys, n) == [:command_aborted] &&
              endswith(AG.event_log(sys).events[end].message, "an abort's on_abort was counted (begun, or about to begin) while it moved, so it may have been stopped")
        notify(ab_go[])
        @test fetch(at) === :scan && AG.running_command(sys) === nothing && !AF.stopped(sys)
        # ... and the on_abort begins and returns while the movement is paused: its run still overlapped one
        fresh!()
        jt, g = held_job!(r, sys, :scan; n=1000)
        mt = @async caught(() -> AG.run_command(sys, :nudge_wait))
        waitfor(mv_in[])
        notify(ab_go[])                           # the on_abort returns at once
        @test AG.run_command(sys, :abort) === :scan
        notify(g.go)
        @test fetch(jt) isa AG.Aborted && AG.running_command(sys) === nothing
        notify(mv_go[])
        @test fetch(mt) isa AG.Aborted && AG.event_log(sys).events[end].kind === :command_aborted
        # ... and one whose execute throws during the overlap keeps its failure record, with the overlap noted
        fresh!()
        fail[] = true
        jt, g = held_job!(r, sys, :scan; n=1000)
        mt = @async caught(() -> AG.run_command(sys, :nudge_wait))
        waitfor(mv_in[])
        at = start_abort()
        notify(g.go)
        fetch(jt)
        notify(mv_go[])
        @test fetch(mt) isa ErrorException
        @test AG.event_log(sys).events[end].kind === :command_failed &&
              endswith(AG.event_log(sys).events[end].message, "(an abort's on_abort was counted while it moved)")
        notify(ab_go[])
        fetch(at)
        fail[] = false
        # ... while a read paused across an on_abort ends as it did
        fresh!()
        jt, g = held_job!(r, sys, :scan; n=1000)
        pt = @async caught(() -> AG.run_command(sys, :peek_wait))
        waitfor(mv_in[])
        at = start_abort()
        notify(g.go)
        fetch(jt)
        notify(mv_go[])
        @test fetch(pt) === nothing && AG.event_log(sys).events[end].kind === :command_done
        notify(ab_go[])
        fetch(at)

        # the abort first: a movement is refused while the on_abort is outstanding, and one admitted after it returned
        # runs and is done
        fresh!()
        jt, g = held_job!(r, sys, :scan; n=1000)
        at = start_abort()
        notify(g.go)
        fetch(jt)
        @test caught(() -> AG.run_command(sys, :nudge)) isa AG.AbortInFlight
        notify(ab_go[])
        fetch(at)
        x0 = sys.stage.real_x
        @test AG.run_command(sys, :nudge) == (x0 + 0.1, 0.0) && AG.event_log(sys).events[end].kind === :command_done

        # a forced interrupt between the :abort's count in the slot and its raise of the count of calls begun: the
        # finally raises it before the uncount, so the movement whose run overlapped the slot count still ends Aborted
        fresh!()
        jt, g = held_job!(r, sys, :scan; n=1000)
        mt = @async caught(() -> Base.invokelatest(AG.run_command, sys, :nudge_wait))
        waitfor(mv_in[])
        e = at_point(:counted, () -> throw(InterruptException())) do
            caught(() -> AG.run_command(sys, :abort))
        end
        @test e isa InterruptException && armed(sys)
        notify(g.go)
        fetch(jt)
        notify(mv_go[])
        @test fetch(mt) isa AG.Aborted && AG.event_log(sys).events[end].kind === :command_aborted

        # an interrupt that the record of each of a movement's ends meets: the record is kept, and the interrupt
        # reaches the caller after it (done, failed, and aborted by an overlap)
        for (kind, setup) in ((:command_done, () -> nothing), (:command_failed, () -> (fail[] = true)), (:command_aborted, nothing))
            fresh!()
            n = nevents(sys)
            if setup === nothing                  # an overlap: the movement admitted and paused, then an on_abort
                jt, g = held_job!(r, sys, :scan; n=1000)
                mt = @async with_failing_tee(sys, AtKindLogger(kind, () -> throw(InterruptException()))) do
                    caught(() -> AG.run_command(sys, :nudge_wait))
                end
                waitfor(mv_in[])
                at = start_abort()
                notify(g.go)
                fetch(jt)
                n = nevents(sys)
                notify(mv_go[])
                e = fetch(mt)
                notify(ab_go[])
                fetch(at)
            else
                setup()
                notify(mv_go[])
                e = with_failing_tee(sys, AtKindLogger(kind, () -> throw(InterruptException()))) do
                    caught(() -> AG.run_command(sys, :nudge_wait))
                end
            end
            @test e isa InterruptException
            @test any(ev -> ev.kind === kind && startswith(ev.message, "nudge_wait"), AG.event_log(sys).events[n+1:end])
            fail[] = false
        end

        # a slow success report of the :abort does not hold the slot: it comes after the uncount
        fresh!()
        jt, g = held_job!(r, sys, :scan; n=1000)
        rep_in, rep_go, once = Base.Event(), Base.Event(), Ref(true)
        with_failing_tee(sys, AtKindLogger(:command_done, () -> once[] && (once[] = false; notify(rep_in); wait(rep_go)))) do
            at = @async AG.run_command(sys, :abort)
            waitfor(ab_in[])
            notify(g.go)
            fetch(jt)
            notify(ab_go[])
            waitfor(rep_in)                       # the :abort is reporting its success, held there
            @test AG.running_command(sys) === nothing                     # the slot is free
            @test AG.run_command(sys, :nudge) isa Tuple                   # and a movement is admitted, from this task
            notify(rep_go)
            @test fetch(at) === :scan
        end
        MicroscopeControl.shutdown(sys)

        # with no on_abort of the instrument's (the default), :abort counts nothing: a movement beside it is done
        t0 = copy(AF.SIM_COMMANDS)                # SIM_COMMANDS registers the default :abort
        AG.register_command!(t0, :nudge_wait, AG.CommandArg[], "Stage x + 0.1, after a pause.", false,
            (s, a) -> AG.CommandPlan(; command=:nudge_wait, moves=["stage x + 0.1"]),
            (s, a) -> (notify(mv_in[]); wait(mv_go[]); AF._move!(s, s.stage.real_x + 0.1, s.stage.real_y)); serialized=false)
        s0 = AF.simscope(; table=t0)
        MicroscopeControl.initialize(s0)
        fresh!()
        jt, g = held_job!(r, s0, :scan; n=1000)
        mt = @async caught(() -> AG.run_command(s0, :nudge_wait))
        waitfor(mv_in[])
        @test AG.run_command(s0, :abort) === :scan && (@atomic AG.command_core(s0).on_aborts) == 0
        notify(g.go)
        @test fetch(jt) isa AG.Aborted && AG.running_command(s0) === nothing
        notify(mv_go[])
        @test fetch(mt) === nothing && AG.event_log(s0).events[end].kind === :command_done
        MicroscopeControl.shutdown(s0)
    end

    @testset "The flags and the slot are sequentially consistent atomics" begin
        # a store and a later load of another location may pass each other under acquire and release (a
        # Threads.Atomic's orders): admission and STOP each store one and load the other, so both need seq_cst
        ORD = (:sequentially_consistent, :acquire, :release, :acquire_release, :monotonic, :unordered, :not_atomic)
        function orders(f, T)                     # the memory orders named anywhere in f's lowered code
            found = Symbol[]
            walk(x) = x isa QuoteNode ? (x.value in ORD && push!(found, x.value); nothing) :
                      x isa Expr ? foreach(walk, x.args) : nothing
            foreach(walk, Base.code_lowered(f, T)[1].code)
            return found
        end
        @test fieldtype(AG.StopLatch, :stopped) === AG._Flag && !hasfield(AG.StopLatch, :abort)
        @test Base.isfieldatomic(AG._Flag, :value) && Base.isfieldatomic(AG.CommandCore, :run)
        for (f, T) in ((getindex, (AG._Flag,)), (setindex!, (AG._Flag, Bool)), (AG._arm_abort!, (AG.CommandCore,)),
                       (AG.running_command, (MicroscopeControl.AbstractSystem,)),
                       (AG.check_abort, (MicroscopeControl.AbstractSystem,)))
            @test orders(f, T) == [:sequentially_consistent]
        end
        # every access of the slot in the layer's source is atomic, in the default (sequentially consistent) order
        src = read(joinpath(pkgdir(MicroscopeControl), "src", "agent", "commands.jl"), String)
        uses = collect(eachmatch(r"(@atomic(?:swap|replace)? )?core\.run\b", src))
        @test length(uses) >= 9 && all(m -> m.captures[1] !== nothing, uses)
    end

    for build in (AF.simscope, AF.focusscope)
        label = build === AF.simscope ? "SimScope" : "FocusScope"

        @testset "STOP latched and the unserialized rule ($label)" begin
            sys = build()
            role = AF.roles(sys)
            MicroscopeControl.initialize(sys)
            table = AG.command_table(sys)
            check(name; kw...) = caught(() -> AG._check_stopped(flags(sys), table[name], AG._check_args(table[name], kw),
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
            @test !armed(sys) && (@atomic AG.command_core(sys).run) === nothing   # nothing ran for its abort to reach
            @test_throws AG.Aborted AG.check_abort(sys)             # the latch alone stops a checkpoint
            # every serialized command is refused, one with no moves too, before it claims the slot
            n = nevents(sys)
            e = caught(() -> AG.run_command(sys, role.serialized; n=1))
            @test e isa AG.Stopped && e.command === role.serialized
            @test caught(() -> AG.run_command(sys, role.quiet; role.quiet_args...)) isa AG.Stopped
            @test :command_start ∉ kinds_after(sys, n) && AG.running_command(sys) === nothing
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
            # the exemptions are the layer's own commands, known by identity, not by name: the grant turning on is
            # refused whatever its plan's moves, and a command an instrument names :abort or :agent_may_act is only
            # what its plan says it is
            noplan = AG.CommandPlan(; command=:agent_may_act)
            moving = AG.CommandPlan(; command=:abort, moves=["stage x + 1"])
            grant = AG.Command(; name=:agent_may_act, args=[AG.CommandArg(:on, Bool, "")], doc="", confirm=true,
                plan=(s, a) -> noplan, execute=AG._grant_execute, serialized=false)
            @test caught(() -> AG._check_stopped(flags(sys), grant, Dict{Symbol,Any}(:on => true), noplan)) isa AG.Stopped
            @test AG._check_stopped(flags(sys), grant, Dict{Symbol,Any}(:on => false), noplan) === nothing
            fake_grant = AG.Command(; name=:agent_may_act, args=[AG.CommandArg(:on, Bool, "")], doc="", confirm=false,
                plan=(s, a) -> moving, execute=(s, a) -> nothing, serialized=false)
            @test caught(() -> AG._check_stopped(flags(sys), fake_grant, Dict{Symbol,Any}(:on => false), moving)) isa AG.Stopped
            fake_abort = AG.Command(; name=:abort, doc="An instrument's own :abort that moves.", confirm=false,
                plan=(s, a) -> AG.CommandPlan(; command=:abort, moves=["stage x + 1"]),
                execute=(s, a) -> (s isa AF.SimScope ? AF._move!(s, 9.0, 9.0) : (s.steps += 1)), serialized=false)
            @test caught(() -> AG._check_stopped(flags(sys), fake_abort, Dict{Symbol,Any}(), moving)) isa AG.Stopped
            @test AG._check_stopped(flags(sys), table[:abort], Dict{Symbol,Any}(), moving) === nothing
            ft = copy(table)
            ft[:abort] = fake_abort                                 # placed in the table by hand, past register_command!
            sf = build(; table=ft)
            MicroscopeControl.initialize(sf)
            latch!(sf)
            before = AG.run_command(sf, role.read)
            @test caught(() -> AG.run_command(sf, :abort)) isa AG.Stopped && AG.run_command(sf, role.read) == before
            unlatch!(sf)
            MicroscopeControl.shutdown(sf)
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
            @test AF.stopped(sys) && AG.running_command(sys) === nothing && !armed(sys)   # the latch stays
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
            # the layer's :abort logs what it aborted
            @test any(e -> e.kind === :abort_requested && e.message == string(role.serialized), AG.event_log(sys).events)
            MicroscopeControl.shutdown(sys)
        end

        @testset "An abort reaches its flag before anything on its path can yield ($label)" begin
            # besides the layer's :abort, an instrument's own unserialized command that aborts the running one, as the
            # grant's revoke will
            t = copy(AG.command_table(build()))
            AG.register_command!(t, :revoke, AG.CommandArg[], "Abort the running command, as a revoke does.", false,
                (s, a) -> AG.CommandPlan(; command=:revoke), (s, a) -> AG.request_abort!(s); serialized=false)
            sys = build(; table=t)
            role = AF.roles(sys)
            MicroscopeControl.initialize(sys)
            r = AG.CommandRunner()
            log = AG.event_log(sys)
            io, path = failing_tee()
            for name in (:abort, :revoke)
                t, g = held_job!(r, sys, role.serialized; n=1000)
                log.tee[] = io                                      # every write now fails and reports an @error
                seen = FlagLogger(() -> armed(sys), Bool[])
                CL.with_logger(() -> AG.run_command(sys, name), seen)
                @test !isempty(seen.seen) && all(seen.seen)         # armed before the first message
                log.tee[] = nothing
                notify(g.go)
                @test fetch(t) isa AG.Aborted
            end
            close(io)
            rm(path)
            MicroscopeControl.shutdown(sys)
        end

        @testset "The layer's :abort sets the flag itself, before its instrument's on_abort ($label)" begin
            seen = Bool[]
            t = copy(AG.command_table(build()))
            AG.register_abort_command!(t; on_abort=s -> (push!(seen, armed(s)); nothing))
            sys = build(; table=t)
            MicroscopeControl.initialize(sys)
            r = AG.CommandRunner()
            role = AF.roles(sys)
            jt, g = held_job!(r, sys, role.serialized; n=1000)
            @test AG.run_command(sys, :abort) === role.serialized && seen == [true]
            notify(g.go)
            @test fetch(jt) isa AG.Aborted
            # an on_abort that throws: the abort is already armed, the failure is logged, and STOP latches
            AG.register_abort_command!(t; on_abort=s -> error("simulated on_abort failure"))
            jt, g = held_job!(r, sys, role.serialized; n=1000)
            n = nevents(sys)
            @test caught(() -> AG.run_command(sys, :abort)) isa ErrorException && armed(sys) && AF.stopped(sys)
            @test kinds_after(sys, n) == [:abort_requested, :command_failed]    # the arrival recorded first
            notify(g.go)
            @test fetch(jt) isa AG.Aborted
            unlatch!(sys)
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
        @test !AF.emitting(sys) && !sys.light.properties.is_on      # the reset turned the source off first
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
        # an interrupt thrown while the layer logs a command's end, after the end decided its cleanup: no new cleanup,
        # the command's result and its terminal event stand, the slot is free, and the interrupt reaches the caller
        safe0, n = sys.safe_calls[], nevents(sys)
        e = with_failing_tee(sys, AtKindLogger(:command_done, () -> throw(InterruptException()))) do
            caught(() -> AG.run_command(sys, :laser_on; confirmed=confirmed(sys, :laser_on)))
        end
        @test e isa InterruptException && AF.emitting(sys) && sys.safe_calls[] == safe0
        @test kinds_after(sys, n) == [:command_start, :command_done] && AG.running_command(sys) === nothing
        AF.release!(sys)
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
        @test (@atomic AG.command_core(sys).run) === nothing         # no refused call claimed the slot
        @test AG.run_command(sys, :probe) === :probed && all(==(1), ran)   # on the body thread, it runs
    end

    @testset "request_abort! from another thread beside logging on thread 1" begin
        sys = AF.simscope()
        MicroscopeControl.initialize(sys)
        log = AG.event_log(sys)
        r = AG.CommandRunner()
        t, g = held_job!(r, sys, :scan; n=1000)
        n = nevents(sys)
        tk = Threads.@spawn [AG.request_abort!(sys) for _ in 1:20000]
        for _ in 1:20000
            AG.log_event!(log, :body_side, "y")
        end
        @test all(==(:scan), fetch(tk))                             # every one reached the command in the slot
        @test length(log.events) == n + 20000 && all(e -> e.kind === :body_side, log.events[n+1:end]) && armed(sys)
        notify(g.go)
        @test fetch(t) isa AG.Aborted && !armed(sys)
        MicroscopeControl.shutdown(sys)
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
        @test msg(AG.AbortInFlight(:nudge, :scan)) == "command :nudge refused: the on_abort of an abort of :scan has not returned"
        @test msg(AG.ReentryRefused(:laser_on)) == "run_command(:laser_on) refused: called from inside the layer's own steps (make_safe!, or a report of the event log); call the instrument's drivers directly"
        @test msg(AG.Aborted()) == "aborted"
        @test msg(AG.Stopped(:scan)) == "command :scan refused: STOP is latched; a person clears it with clear_stop!"
        @test msg(AG.OffThread("log_event!")) == "log_event! runs only on thread 1, the body's thread; use on_body_thread"
        @test msg(AG.ArgError(:bad_args, "n must be Int")) == "bad_args: n must be Int"
        @test msg(AG.ConfirmRefused(3, "it is gone; #2 is pending")) == "proposal #3 not confirmed: it is gone; #2 is pending"
        @test msg(AG.ChatRefused(:rate_limited, "6 lines a minute")) == "chat refused (rate_limited): 6 lines a minute"
        for e in (AG.ConfirmationRequired(:a, p), AG.ConfirmationMismatch(:a, p, q), AG.CommandBusy(:a, :b), AG.AbortInFlight(:a, :b),
                  AG.ReentryRefused(:a), AG.Aborted(), AG.Stopped(:a), AG.OffThread("f"), AG.ArgError(:k, "d"), AG.ConfirmRefused(1, "w"), AG.ChatRefused(:r, "d"))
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
