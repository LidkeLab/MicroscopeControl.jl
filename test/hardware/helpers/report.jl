# What the scripts in test/hardware/ share: argument parsing, the step printer, the question to the person, the log
# tap, and the closing block that is pasted into the instrument archive. A script includes this file once, at its top.
# It runs nothing and touches no device.

module HardwareReport

using Dates

# The logging interface from Base: the Logging standard library is not in this package's environment.
const CL = Base.CoreLogging

export Arg, parse_args, usage_text, number, numbers, Step, Report, NotRun, StepFailure, fail, step!, passed,
    fact!, prompt, ask_yes, ask_number, LogTap, with_log_tap, closing_block, say, round_sig, oneline

"""
    Arg(key, default, help; required = false)

One `key=value` argument of a script. A `default` of `nothing` means the argument has none: it is absent from the
parsed options unless it is given (and an error if `required`).
"""
struct Arg
    key::String
    default::Union{Nothing,String}
    help::String
    required::Bool
end
Arg(key, default, help; required::Bool = false) =
    Arg(String(key), default === nothing ? nothing : String(default), String(help), required)

"""
    parse_args(args, spec) -> Dict{String,String}

The `key=value` arguments `args` against the `spec` (a vector of [`Arg`](@ref)): defaults filled in, an unknown key,
an argument that is not `key=value` and a missing required argument are an `ArgumentError`.
"""
function parse_args(args, spec::Vector{Arg})
    known = Dict(a.key => a for a in spec)
    opts = Dict{String,String}()
    for a in args
        occursin('=', a) || throw(ArgumentError("\"$a\" is not key=value"))
        k, v = split(a, '='; limit = 2)
        haskey(known, k) || throw(ArgumentError("unknown argument $k; known: $(join((x.key for x in spec), ", "))"))
        isempty(v) && throw(ArgumentError("argument $k= has no value"))
        opts[String(k)] = String(v)
    end
    for a in spec
        haskey(opts, a.key) && continue
        a.required && throw(ArgumentError("missing required argument $(a.key)= ($(a.help))"))
        a.default === nothing || (opts[a.key] = a.default)
    end
    return opts
end

"""
    usage_text(script, spec; summary = "") -> String

What a script prints when its arguments are wrong: the command line, then every argument with its default.
"""
function usage_text(script::AbstractString, spec::Vector{Arg}; summary::AbstractString = "")
    io = IOBuffer()
    println(io, "usage: julia --project=<a MicroscopeControl checkout> test/hardware/", script, ".jl key=value ...")
    isempty(summary) || println(io, summary)
    for a in spec
        how = a.required ? "required" : a.default === nothing ? "optional" : "default $(a.default)"
        println(io, "  ", rpad(a.key * "=", 22), a.help, " (", how, ")")
    end
    return String(take!(io))
end

"The number in argument `key`, or an `ArgumentError` that names the argument."
function number(opts, key::AbstractString)
    v = tryparse(Float64, opts[key])
    (v !== nothing && isfinite(v)) || throw(ArgumentError("argument $key=$(opts[key]) is not a number"))
    return v
end

"The comma-separated numbers in argument `key`."
function numbers(opts, key::AbstractString)
    vs = [tryparse(Float64, strip(s)) for s in split(opts[key], ',')]
    all(v -> v !== nothing && isfinite(v), vs) || throw(ArgumentError("argument $key=$(opts[key]) is not a comma-separated list of numbers"))
    return Float64.(vs)
end

"`x` rounded to `sig` significant digits, as text without a trailing `.0` (10, not 10.0)."
function round_sig(x::Real, sig::Int = 4)
    r = isfinite(x) && x != 0 ? round(x; sigdigits = sig) : x
    return r isa AbstractFloat && isfinite(r) && isinteger(r) && abs(r) < 1e15 ? string(Int(r)) : string(r)
end

"`s` on one line: line breaks become ` | `."
oneline(s::AbstractString) = replace(strip(s), r"\s*\n\s*" => " | ")

# ---- steps ---------------------------------------------------------------------------------------------------

"One step of a check: its label, how it ended (`:passed`, `:failed` or `:notrun`), its line of text, and detail lines."
mutable struct Step
    label::String
    status::Symbol
    text::String
    details::Vector{String}
end

"What a step body returns when it did not run: the reason. It does not fail the script."
struct NotRun
    reason::String
end

"Thrown by a step body that ran and found the device or the driver wrong; the message says what was expected and seen."
struct StepFailure <: Exception
    msg::String
end

"`fail(msg)`: end the running step as `FAILED` with `msg`."
fail(msg::AbstractString) = throw(StepFailure(String(msg)))

"Every step of a run, the facts the driver reported about the device, and where the lines go."
struct Report
    io::IO
    steps::Vector{Step}
    facts::Vector{Pair{String,String}}
end
Report(io::IO = stdout) = Report(io, Step[], Pair{String,String}[])

"Whether no step of `report` failed (a step that did not run is not a failure)."
passed(report::Report) = all(s -> s.status !== :failed, report.steps)

"Record a fact the driver reported about the device (model, serial, library version) for the closing block."
fact!(report::Report, name::AbstractString, value) = (push!(report.facts, String(name) => string(value)); nothing)

const STATUS_WORD = Dict(:passed => "PASSED", :failed => "FAILED", :notrun => "NOT RUN")
step_line(s::Step) = string(rpad(s.label, 38), " ", rpad(STATUS_WORD[s.status], 8), " ", s.text)

function print_step(io::IO, s::Step)
    println(io, step_line(s))
    foreach(d -> println(io, "    ", d), s.details)
    flush(io)
end

"""
    step!(f, report, label) -> Bool

Run `f(step)` and print one line: its result text when it returns a string, `NOT RUN` and the reason when it returns
a [`NotRun`](@ref), `FAILED` and the message when it throws [`StepFailure`](@ref), or `FAILED ERROR` and the error on
one line, never a stack trace, when it throws anything else. `step.details` lines are printed under the line. Returns
whether the step did not fail. An interrupt is recorded and rethrown.
"""
function step!(f, report::Report, label::AbstractString)
    st = Step(String(label), :passed, "", String[])
    interrupted = nothing
    try
        r = f(st)
        if r isa NotRun
            st.status, st.text = :notrun, r.reason
        else
            st.text = string(r)
        end
    catch e
        st.status = :failed
        st.text = e isa StepFailure ? e.msg : "ERROR " * oneline(sprint(showerror, e))
        e isa InterruptException && (interrupted = e)
    end
    push!(report.steps, st)
    print_step(report.io, st)
    interrupted === nothing || throw(interrupted)
    return st.status !== :failed
end

"Print one line outside any step."
say(report::Report, text::AbstractString) = (println(report.io, text); flush(report.io); nothing)

# ---- the person ----------------------------------------------------------------------------------------------

"""
    prompt(question; io = stdout, input = stdin) -> Union{String,Nothing}

Ask the person at the instrument one question and read one line. `nothing` when standard input is closed, so a step
that needs the answer reports `NOT RUN`.
"""
function prompt(question::AbstractString; io::IO = stdout, input::IO = stdin)
    println(io)
    println(io, "  QUESTION  ", question)
    print(io, "  > ")
    flush(io)
    eof(input) && return nothing
    return String(strip(readline(input)))
end

"`true` for an answer that starts with y, `false` for n, `nothing` for no answer or anything else."
function ask_yes(ask, question::AbstractString)
    a = ask(string(question, " [y/n]"))
    a === nothing && return nothing
    c = lowercase(first(a, 1))
    return c == "y" ? true : c == "n" ? false : nothing
end

"The number the person types, or `nothing`."
function ask_number(ask, question::AbstractString)
    a = ask(question)
    a === nothing && return nothing
    v = tryparse(Float64, a)
    return v !== nothing && isfinite(v) ? v : nothing
end

# ---- the log -------------------------------------------------------------------------------------------------

"""
    LogTap()

A logger that records every message the driver logs, whatever its level, and shows warnings and errors on standard
error. A check runs under it (`with_log_tap`) so a step can ask whether the driver logged something; the driver's
information lines are recorded and not shown, so the output holds the step lines.
"""
struct LogTap <: CL.AbstractLogger
    inner::CL.AbstractLogger
    records::Vector{Tuple{CL.LogLevel,String}}
    lock::ReentrantLock
end
LogTap() = LogTap(CL.SimpleLogger(stderr, CL.Warn), Tuple{CL.LogLevel,String}[], ReentrantLock())
CL.min_enabled_level(::LogTap) = CL.BelowMinLevel
CL.shouldlog(::LogTap, args...) = true
CL.catch_exceptions(::LogTap) = true
function CL.handle_message(t::LogTap, level, message, _module, group, id, file, line; kwargs...)
    lock(t.lock) do
        push!(t.records, (level, string(message)))
    end
    level >= CL.Warn && CL.handle_message(t.inner, level, message, _module, group, id, file, line; kwargs...)
    return nothing
end

"Run `f()` with `tap` as the logger of this task and the tasks it starts."
with_log_tap(f, tap::LogTap) = CL.with_logger(f, tap)

# ---- the closing block ---------------------------------------------------------------------------------------

function commit_of(dir::AbstractString)
    (isdir(joinpath(dir, ".git")) || isfile(joinpath(dir, ".git"))) || return ""
    try
        sha = readchomp(Cmd(`git rev-parse HEAD`; dir = dir))
        dirty = !isempty(readchomp(Cmd(`git status --porcelain`; dir = dir)))
        return ", commit " * sha * (dirty ? " (the checkout has uncommitted changes)" : "")
    catch
        return ""
    end
end

function os_text()
    s = string(Sys.KERNEL, " ", Sys.MACHINE)
    if Sys.iswindows()
        try
            s *= " " * string(Sys.windows_version())
        catch
        end
    end
    return s
end

"""
    closing_block(report; script, package)

Print what is pasted into the instrument archive's `BINDING.md` for this model: the UTC date and time, the Julia
version and operating system, the version (and, from a git checkout, the commit) of `package`, the facts the driver
reported about the device, and every step's line again with its detail lines.
"""
function closing_block(report::Report; script::AbstractString, package::Module)
    io = report.io
    println(io)
    println(io, "----- record: paste into the BINDING.md of this model -----")
    println(io, "script:            test/hardware/", script, ".jl")
    println(io, "date (UTC):        ", Dates.format(Dates.now(Dates.UTC), "yyyy-mm-dd HH:MM:SS"))
    println(io, "Julia:             ", VERSION, ", ", os_text())
    dir = pkgdir(package)
    println(io, "MicroscopeControl: ", pkgversion(package), dir === nothing ? "" : commit_of(dir))
    for (name, value) in report.facts
        println(io, rpad(name * ":", 19), value)
    end
    println(io, "steps:")
    for s in report.steps
        println(io, "  ", step_line(s))
        foreach(d -> println(io, "      ", d), s.details)
    end
    println(io, "-----")
    flush(io)
    return nothing
end

end # module HardwareReport
