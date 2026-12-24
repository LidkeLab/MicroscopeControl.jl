# DANGER: nothing that a voltage could harm may be connected to the chosen DAC output `dac`, to output 1 or to output 7.
# The script sends commands the board should refuse; a board that obeys them can set those outputs to any voltage.
#
# Check what a Triggerscope 4 answers, and that the driver reads it right, on the computer the board is attached to. One
# line per step: its result, or FAILED and what was expected and seen, or NOT RUN and why. The script exits with status 1
# if a step failed or the arguments were wrong, 0 otherwise. The last block is written for pasting into the instrument
# archive's BINDING.md for the board (test/hardware/README.md). Ctrl-C ends the running step, sets the named output to
# 0 V, closes the port and exits with status 1 (tested on Linux only, not on Windows).
#
#   julia --project=<a MicroscopeControl checkout> test/hardware/triggerscope.jl port=COM3 dac=<free output> \
#       [ttl=<free output>] [program=yes]
#
# Why: the driver throws when the board does not echo a command with a leading "!" (`Triggerscope.command!`). That rule
# is from the vendor's specification, which does not say what the board answers to a command it refuses, and no board had
# been asked when it was written. A firmware that answers otherwise, or later than `replytimeout`, would make every
# command throw, so this script runs before an instrument takes the driver.
#
# What it commands: it opens the port (the specification says the board reloads its saved ranges then). It sets DAC
# output `dac` to the 0-5 V range and to voltages from 0 to 1 V, and TTL output `ttl`, if given, low. It sends four commands the board
# should refuse: a code above 65535 and a range code 9 on output `dac`, DAC output 17, and a word that is no command. What
# the board makes of them is what the step asks: output `dac` can go to any voltage, and output 1 or 7 could change. With
# `program=yes` it also CLEARS THE PROGRAM on the board and writes and clears one line of a new one; it never arms it.
# At the end output `dac` is at 0 V on the 0-5 V range: the board cannot be asked which range it had. Nothing is saved to
# the board's card. What must be in place: NOTHING IS CONNECTED to output `dac`, nor to `ttl`; no other program holds the
# port; no laser that the board's other outputs control is on.
#
# Steps:
#   firmware                   the board answers `*` within 10 s of the port's opening; prints the line and the time, which
#                              is how long the board needs after its port is opened.
#   accepted commands          each command with valid values is echoed as `Triggerscope.check_reply` reads it. Every
#                              command, its reply word for word and its time print under the line, and the commands that
#                              were not asked.
#   reply time                 `repeats` (default 20) voltage commands; passes when each is answered within half the
#                              driver's `replytimeout` (half: chosen here, as room for a busy computer). Prints the
#                              median and the longest.
#   refused commands           the four commands above; passes when none is echoed like an accepted one. The replies
#                              print word for word, or that none came within `limit` (default 1 s).
#   no stray lines             the board sends nothing for `limit` seconds when nothing is asked; a line that came
#                              between a command and its reply would be read as the reply.
#   driver takes and refuses   `setrange` and `setdac` return; an unknown command sent through the driver throws; the
#                              command after it is taken again.
#   attenuator on the output   an `LCC1620` on output `dac`: `initialize`, 1 V, `shutdown` to 0 V, each recorded; with the
#                              port closed a voltage throws, and the record stays.
#
# Reads no data files and writes none.

using MicroscopeControl
Base.include(@__MODULE__, joinpath(@__DIR__, "helpers", "report.jl"))
using .HardwareReport

const TS = MicroscopeControl.HardwareImplementations.Triggerscope

const SPEC = [
    Arg("port", nothing, "the board's serial port, such as COM3"; required = true),
    Arg("dac", nothing, "a DAC output, 1 to 16, with nothing connected"; required = true),
    Arg("ttl", nothing, "a TTL output, 1 to 16, with nothing connected; enables the TTL commands"),
    Arg("program", nothing, "yes: also check the program commands, which CLEARS the program on the board"),
    Arg("repeats", "20", "voltage commands timed in the reply-time step"),
    Arg("limit", "1.0", "seconds to wait for a line the board may not send"),
]

"Every option of `check` from the parsed arguments; an `ArgumentError` for one that cannot be used. Nothing is opened."
function parse_options(opts)
    output(key) = (v = number(opts, key); isinteger(v) && 1 <= v <= 16 ? Int(v) :
        throw(ArgumentError("$key= must be an output from 1 to 16, got $(opts[key])")))
    get(opts, "program", "yes") == "yes" || throw(ArgumentError("program= must be yes, or left out"))
    repeats, limit = number(opts, "repeats"), number(opts, "limit")
    isinteger(repeats) && repeats >= 1 || throw(ArgumentError("repeats= must be a whole number, at least 1"))
    limit > 0 || throw(ArgumentError("limit= must be above 0"))
    return (dac = output("dac"), ttl = haskey(opts, "ttl") ? output("ttl") : nothing, program = haskey(opts, "program"),
        repeats = Int(repeats), limit)
end

ms(x) = string(round_sig(1000 * x, 3), " ms")

# The next line from the board, as it came, or `nothing` when none came within `limit` seconds; and the seconds it took.
function listen(scope, limit)
    t0 = time()
    TS._arm_timeouts!(scope.sp, limit)
    line = try
        String(TS._receive!(scope.sp))
    catch e
        e isa InterruptException && rethrow()
        nothing
    end
    return line, time() - t0
end

# One command on the wire, not through the driver's own commands, so that a line they would refuse can be printed.
function ask(scope, command, limit)
    return lock(scope.lock) do
        TS._arm_timeouts!(scope.sp, limit)
        TS._flush_port!(scope.sp)
        TS._send!(scope.sp, command * "\n")
        listen(scope, limit)
    end
end

said(command, reply, seconds) = "$command -> " * (reply === nothing ? "no reply in $(ms(seconds))" : "$(repr(reply)) in $(ms(seconds))")
echoed(command, reply) = reply !== nothing && try
    TS.check_reply(reply, command)
    true
catch e
    e isa ErrorException || rethrow()
    false
end

function check(scope, io::IO, ask_person; report::Report = Report(io), dac::Integer, ttl = nothing, program::Bool = false,
        repeats::Integer = 20, limit::Real = 1.0, boot::Real = 10.0)
    try
        run_steps(scope, report; dac, ttl, program, repeats, limit, boot)
    finally
        closing!(report) do
            cleanup!(report, "output $dac to 0 V") do
                isopen(scope.sp) && TS.setdac(scope, Int(dac), 0.0)
            end
            cleanup!(() -> isopen(scope.sp) && MicroscopeControl.shutdown(scope), report, "closing the port")
        end
    end
    return passed(report)
end

function run_steps(scope, report; dac, ttl, program, repeats, limit, boot)
    fact!(report, "board", "Triggerscope 4 on $(scope.portname)")

    answers = step!(report, "firmware") do st
        t0 = time()
        TS.openport(scope)
        line = nothing
        while line === nothing && time() - t0 < boot
            line, _ = ask(scope, "*", limit)
        end
        line === nothing && fail("the board did not answer * within $(round_sig(boot)) s of its port's opening")
        fact!(report, "firmware", repr(line))
        "$(repr(line)), $(round_sig(time() - t0, 3)) s after the port was opened"
    end
    answers || return nothing   # every other step would fail for the same reason

    step!(report, "accepted commands") do st
        commands = ["RANGE$dac,1", "DAC$dac,0", "DAC$dac,13107"]
        ttl === nothing || push!(commands, "TTL$ttl,0")
        program && append!(commands, ["CLEAR_ALL", "PROG_DAC,1,$dac,0", "PROG_DEL,1,1", "TIMECYCLES,1", "TRIGMODE,2", "CLEARTABLE", "CLEAR_ALL"])
        program && ttl !== nothing && insert!(commands, 6, "PROG_TTL,1,$ttl,0")
        push!(commands, "DAC$dac,0")
        wrong = String[]
        for command in commands
            reply, seconds = ask(scope, command, limit)
            push!(st.details, said(command, reply, seconds))
            echoed(command, reply) || push!(wrong, command)
        end
        push!(st.details, "not asked: " * (ttl === nothing ? "TTL (ttl= was not given), " : "") *
            (program ? "" : "the program commands (program=yes was not given), ") *
            "FOCUS (it sets output 16), PROG_FOCUS and ARM (they start or prepare a program run)")
        isempty(wrong) || fail("not echoed as accepted, so the driver would throw: " * join(unique(wrong), ", "))
        "all $(length(commands)) commands echoed"
    end

    step!(report, "reply time") do st
        times = Float64[]
        for i in 1:repeats
            reply, seconds = ask(scope, "DAC$dac,$(100 * (i % 2))", limit)
            reply === nothing && fail("command $i of $repeats got no reply within $(ms(limit))")
            push!(times, seconds)
        end
        sort!(times)
        text = "median $(ms(times[cld(end, 2)])), longest $(ms(times[end])) over $repeats commands"
        times[end] <= scope.replytimeout / 2 ||
            fail("$text; expected at most half the driver's limit of $(scope.replytimeout) s: give the scope a longer replytimeout")
        "$text; the driver waits up to $(scope.replytimeout) s"
    end

    step!(report, "refused commands") do st
        taken = String[]
        for command in ("DAC$dac,65536", "RANGE$dac,9", "DAC17,0", "NOSUCHCOMMAND")
            reply, seconds = ask(scope, command, limit)
            push!(st.details, said(command, reply, seconds))
            echoed(command, reply) && push!(taken, command)
        end
        ask(scope, "RANGE$dac,1", limit)   # whatever the bad range code did
        ask(scope, "DAC$dac,0", limit)
        isempty(taken) || fail("echoed like an accepted command, so the driver cannot tell that it is wrong: " * join(taken, ", "))
        "none of the 4 was echoed like an accepted command"
    end

    step!(report, "no stray lines") do st
        lines = String[]
        while length(lines) < 20
            line, _ = listen(scope, limit)
            line === nothing && break
            push!(lines, line)
        end
        isempty(lines) || fail("the board sent $(length(lines)) lines that nothing asked for: " * join(repr.(lines), ", "))
        "nothing in $(ms(limit))"
    end

    step!(report, "driver takes and refuses") do st
        TS.setrange(scope, Int(dac), TS.ZEROTOFIVE)
        TS.setdac(scope, Int(dac), 0.0)
        t0 = time()
        message = try
            TS.command!(scope, "NOSUCHCOMMAND\n")
            nothing
        catch e
            e isa InterruptException && rethrow()
            oneline(sprint(showerror, e))
        end
        seconds = time() - t0
        message === nothing && fail("the driver returned from a command the board does not know")
        TS.setdac(scope, Int(dac), 0.0)
        push!(st.details, "the driver's error, after $(round_sig(seconds, 3)) s: $message")
        "setrange and setdac returned, an unknown command threw, and the next setdac returned"
    end

    step!(report, "attenuator on the output") do st
        att = LCC1620(; unique_id = "check", scope, dac_channel = Int(dac))
        recorded(volts, after) = getdrivevoltage(att) == volts || fail("after $after the attenuator records $(getdrivevoltage(att)) V; expected $volts V")
        MicroscopeControl.initialize(att)
        recorded(0.0, "initialize")
        setdrivevoltage(att, 1.0)
        recorded(1.0, "a voltage of 1 V")
        MicroscopeControl.shutdown(att)
        recorded(0.0, "shutdown")
        MicroscopeControl.shutdown(scope)
        threw = try
            setdrivevoltage(att, 1.0)
            false
        catch e
            e isa InterruptException && rethrow()
            true
        end
        threw || fail("with the port closed a voltage returned as if it had been sent")
        recorded(0.0, "a voltage that was not sent")
        "0, 1 and 0 V sent and recorded; with the port closed a voltage threw"
    end
    return nothing
end

function main(args)
    opts, options = try
        o = parse_args(args, SPEC)
        o, parse_options(o)
    catch e
        e isa InterruptException && rethrow()
        println("arguments: ERROR ", oneline(sprint(showerror, e)))
        print(usage_text("triggerscope", SPEC; summary = "DANGER: nothing that a voltage could harm may be connected to the chosen DAC output, to output 1 or to output 7. Checks a Triggerscope 4 through Triggerscope4 and LCC1620; see the top of the file for every step."))
        return false
    end
    report = Report(stdout)
    try
        check(Triggerscope4(; portname = opts["port"]), stdout, prompt; report, options...)
    catch e
        push!(report.steps, Step("script", :failed, e isa InterruptException ? "interrupted" : "ERROR " * oneline(sprint(showerror, e)), String[]))
        say(report, "script  FAILED  " * report.steps[end].text)
    end
    closing_block(report; script = "triggerscope", package = MicroscopeControl)
    return passed(report)
end

abspath(PROGRAM_FILE) == @__FILE__() && run_program(main, ARGS)
