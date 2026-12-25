# DANGER: EVERY DAC output of the board may move during a run, and may stay at its lowest voltage after it: -10 V on a
# range of -10 to 10 V. Nothing that a voltage could harm may be connected to any of them, and every laser must be off: an
# attenuator on the board may open, and a mirror may swing to its end. The script sends range commands, and by the source
# of one version of the board's firmware a range command sets the other outputs to their lowest voltage; whether this
# board does it is one of the questions (`watch=`). On the chosen output `dac` nothing at all may be connected: the script
# sends it commands the board should refuse, and a board that obeys them can set it to any voltage. With `arm=yes`, unplug
# the trigger input TRIG 1 as well: a trigger then could change every output.
#
# Check what a Triggerscope 4 answers, and that the driver reads it right, on the computer the board is attached to. One
# line per step: its result, or FAILED and what was expected and seen, or NOT RUN and why. The script exits with status 1
# if a step failed or the arguments were wrong, 0 otherwise. The last block is written for pasting into the instrument
# archive's BINDING.md for the board (test/hardware/README.md). Ctrl-C ends the running step, sends the named output the
# 0-5 V range and 0 V, closes the port and exits with status 1 (tested on a stand-in only, not on a board or on Windows).
#
#   julia --project=<a MicroscopeControl checkout> test/hardware/triggerscope.jl port=COM3 dac=<free output> \
#       [watch=<output with a voltmeter>] [ttl=<free output>] [program=yes] [arm=yes]
#
# Why: the driver throws when the board does not echo a command with a leading "!" (`Triggerscope.command!`). That rule
# is from the vendor's specification, which does not say what the board answers to a command it refuses, and no board had
# been asked when it was written. A firmware that answers otherwise, or later than `replytimeout`, would make every
# command throw, so this script runs before an instrument takes the driver. The run that settles it has `watch=`, `ttl=`,
# `program=yes` and `arm=yes`: the specification prints two forms of the answer to one program command, and does not say
# how the board treats a command while it is armed.
#
# What it commands:
#   - It opens the port. The specification says that the board then applies the ranges saved on its card to its outputs,
#     as it does for any program that opens the port.
#   - DAC output `dac`: the 0-5 V range, voltages from 0 to 1 V, and two commands the board should refuse, a code above
#     65535 and a range code 9. TTL output `ttl`, if given: low. One word that is no command.
#   - DAC output `watch`, if given: the 0-5 V range, 2.5 V while the person reads the voltmeter twice, and 0 V.
#   - With `program=yes` it CLEARS THE PROGRAM on the board, writes and clears one line of a new one, and sets the number
#     of loops to 1 and the trigger mode to rising. Those two stay: set them again if your program needs others.
#   - With `arm=yes`, which needs `program=yes`, it arms a program of one line (output `dac` at 0 V) until the board gives
#     up waiting for a trigger, typically 1 s. A trigger in that time runs the line, and the specification says that
#     outputs with no value in a program are off: every DAC output could go to code 0, which is -10 V on a range of
#     -10 to 10 V.
# At the end outputs `dac` and `watch` are at 0 V on the 0-5 V range: the board cannot be asked which range they had.
# Nothing is saved to the board's card. What must be in place: NOTHING IS CONNECTED to output `dac`, nor to `ttl`; only a
# voltmeter to `watch`; nothing that a voltage could harm on any other output; every laser off; no other program holds the
# port. Afterward, initialize every device on the board again before it is used.
#
# Steps:
#   firmware                   the board answers `*` within `wait` s of the port's opening; prints the line and the time,
#                              which is how long the board needs after its port is opened.
#   accepted commands          each command with valid values is echoed as `Triggerscope.is_echo` reads it, within the
#                              driver's `replytimeout`. Under the line: every command with every line that came until its
#                              echo, each with its time after the command, and the commands that were not asked.
#   reply time                 `repeats` (default 20) voltage commands; passes when each is echoed within half the
#                              driver's `replytimeout` (half: chosen here, as room for a busy computer). Prints the
#                              median and the longest.
#   refused commands           the three commands above, with every line that came in `wait` s. It fails only when the
#                              word that is no command is echoed like an accepted one: the driver never sends the others.
#   range and other outputs    with `watch=`: output `watch` is set to 2.5 V and read; output `dac` gets its range again;
#                              `watch` is read again. Passes when both readings are within `tol_v` (0.1 V, chosen here:
#                              far below the 2.5 V that a drop to the lowest voltage is). A drop shorter than the
#                              voltmeter shows is not excluded; an oscilloscope on `watch` would show it.
#   no stray lines             the board sends nothing for `limit` seconds when nothing is asked.
#   armed board                with `arm=yes`: a voltage sent right after ARM is echoed within `replytimeout`; prints every
#                              line until `!SAFE`, which the board sends when it stops waiting.
#   driver takes and refuses   `setrange` and `setdac` return; an unknown command sent through the driver throws; the
#                              command after it is taken again.
#   attenuator on the output   an `LCC1620` on output `dac`: `initialize`, 1 V, `shutdown` to 0 V, each recorded; with the
#                              port closed a voltage throws, and the record stays.
#
# A command that should be echoed is waited for up to `wait` s (default 10), so a late echo is printed as late and is not
# taken for the answer to the next command. The three refused commands take that long each, so a run takes about a minute;
# a board that echoes nothing takes a few.
#
# Reads no data files and writes none.

using MicroscopeControl
Base.include(@__MODULE__, joinpath(@__DIR__, "helpers", "report.jl"))
using .HardwareReport

const TS = MicroscopeControl.HardwareImplementations.Triggerscope

const SPEC = [
    Arg("port", nothing, "the board's serial port, such as COM3"; required = true),
    Arg("dac", nothing, "a DAC output, 1 to 16, with nothing connected"; required = true),
    Arg("watch", nothing, "a second DAC output, 1 to 16, with only a voltmeter on it; enables the step on range commands"),
    Arg("ttl", nothing, "a TTL output, 1 to 16, with nothing connected; enables the TTL commands"),
    Arg("program", nothing, "yes: also check the program commands, which CLEARS the program on the board"),
    Arg("arm", nothing, "yes: also arm the board for about 1 s, with TRIG 1 unplugged; needs program=yes"),
    Arg("repeats", "20", "voltage commands timed in the reply-time step"),
    Arg("wait", "10.0", "seconds to wait for an answer"),
    Arg("limit", "1.0", "seconds to wait for a line the board should not send"),
]

"Every option of `check` from the parsed arguments; an `ArgumentError` for one that cannot be used. Nothing is opened."
function parse_options(opts)
    output(key) = (v = number(opts, key); isinteger(v) && 1 <= v <= 16 ? Int(v) :
        throw(ArgumentError("$key= must be an output from 1 to 16, got $(opts[key])")))
    yes(key) = get(opts, key, "yes") == "yes" ? haskey(opts, key) : throw(ArgumentError("$key= must be yes, or left out"))
    above0(key) = (v = number(opts, key); v > 0 ? v : throw(ArgumentError("$key= must be above 0")))
    repeats = number(opts, "repeats")
    isinteger(repeats) && repeats >= 1 || throw(ArgumentError("repeats= must be a whole number, at least 1"))
    program, arm = yes("program"), yes("arm")
    arm && !program && throw(ArgumentError("arm=yes needs program=yes: it clears the program on the board and arms one line"))
    watch = haskey(opts, "watch") ? output("watch") : nothing
    watch == output("dac") && throw(ArgumentError("watch= must be another output than dac="))
    return (; dac = output("dac"), watch, ttl = haskey(opts, "ttl") ? output("ttl") : nothing, program, arm, repeats = Int(repeats),
        wait = above0("wait"), limit = above0("limit"))
end

ms(x) = string(round_sig(1000 * x, 3), " ms")

"The next line from the board, as it came, or `nothing` when none came within `limit` seconds."
function listen(scope, limit)
    TS._arm_timeouts!(scope.sp, limit)
    try
        return String(TS._receive!(scope.sp))
    catch e
        e isa TS.LibSerialPort.Timeout || rethrow()
        return nothing
    end
end

"""
Read lines until one passes `last`, or until `wait` seconds after `t0`: every line with its time after `t0`, whether the
last one passed, and the time taken.
"""
function listen_until(last, scope, wait, t0 = time())
    lines = Pair{String,Float64}[]
    while (left = wait - (time() - t0)) > 0
        line = listen(scope, left)
        line === nothing && break
        push!(lines, line => time() - t0)
        last(line) && return (; lines, found = true, seconds = lines[end].second)
    end
    return (; lines, found = false, seconds = time() - t0)
end

"""
Send one command and read lines until its echo, as `listen_until` does. Not through the driver's own commands, so that a
line they would not take can be printed.
"""
function ask(scope, command, wait)
    TS._arm_timeouts!(scope.sp, wait)
    TS._flush_port!(scope.sp)
    t0 = time()
    TS._send!(scope.sp, command * "\n")
    return listen_until(line -> TS.is_echo(line, command), scope, wait, t0)
end

said(lines) = join(("$(repr(line)) after $(ms(t))" for (line, t) in lines), ", ")
said(command, r) = "$command -> " * (isempty(r.lines) ? "no line in $(ms(r.seconds))" : said(r.lines))

function check(scope, io::IO, ask_person; report::Report = Report(io), dac::Integer, watch = nothing, ttl = nothing,
        program::Bool = false, arm::Bool = false, repeats::Integer = 20, wait::Real = 10.0, limit::Real = 1.0)
    try
        run_steps(scope, report, ask_person; dac, watch, ttl, program, arm, repeats, wait, limit)
    finally
        closing!(report) do
            # by the script's own commands: the driver's would stop at the first one that the board does not echo
            for output in filter(!isnothing, (dac, watch))
                cleanup!(report, "output $output to 0 V") do
                    isopen(scope.sp) || return nothing
                    replies = [command => ask(scope, command, limit) for command in ("RANGE$output,1", "DAC$output,0")]
                    all(r.found for (_, r) in replies) || error("sent, but not echoed (" *
                        join((said(command, r) for (command, r) in replies), "; ") * "): measure the output before you connect anything")
                end
            end
            cleanup!(() -> isopen(scope.sp) && MicroscopeControl.shutdown(scope), report, "closing the port")
        end
    end
    return passed(report)
end

function run_steps(scope, report, ask_person; dac, watch, ttl, program, arm, repeats, wait, limit)
    fact!(report, "board", "Triggerscope 4 on $(scope.portname)")

    answers = step!(report, "firmware") do st
        t0 = time()
        TS.openport(scope)
        r = nothing
        while time() - t0 < wait   # asked again each second: a board that is still starting may lose what it is sent
            TS._send!(scope.sp, "*\n")
            r = listen_until(!isempty, scope, min(1.0, wait))
            r.found && break
        end
        r !== nothing && r.found || fail("the board did not answer * within $(round_sig(wait)) s of its port's opening")
        line, seconds = r.lines[end].first, time() - t0
        listen_until(_ -> false, scope, limit)   # its answers to the other *
        fact!(report, "firmware", repr(line))
        "$(repr(line)), $(round_sig(seconds, 3)) s after the port was opened"
    end
    answers || return nothing   # every other step would fail for the same reason

    step!(report, "accepted commands") do st
        commands = ["RANGE$dac,1", "DAC$dac,0", "DAC$dac,13107"]
        ttl === nothing || push!(commands, "TTL$ttl,0")
        program && append!(commands, ["CLEAR_ALL", "PROG_DAC,1,$dac,0", "PROG_DEL,1,1", "TIMECYCLES,1", "TRIGMODE,2"])
        program && ttl !== nothing && push!(commands, "PROG_TTL,1,$ttl,0")
        program && append!(commands, ["CLEARTABLE", "CLEAR_ALL"])
        push!(commands, "DAC$dac,0")
        missed, late = String[], String[]
        for command in commands
            r = ask(scope, command, wait)
            push!(st.details, said(command, r))
            r.found || push!(missed, command)
            r.found && r.seconds > scope.replytimeout && push!(late, command)
        end
        push!(st.details, "not asked: " * (ttl === nothing ? "TTL (ttl= was not given), " : "") *
            (program ? "" : "the program commands (program=yes was not given), ") *
            "FOCUS (it sets output 16), PROG_FOCUS and PROG_WAVE (they prepare a run on an output)")
        problems = String[]
        isempty(missed) || push!(problems, "not echoed in $(round_sig(wait)) s: " * join(unique(missed), ", "))
        isempty(late) || push!(problems, "echoed later than the $(scope.replytimeout) s that the driver waits: " * join(unique(late), ", "))
        isempty(problems) || fail("the driver would throw. " * join(problems, "; "))
        "all $(length(commands)) commands echoed"
    end

    step!(report, "reply time") do st
        times = map(1:repeats) do i
            command = "DAC$dac,$(100 * (i % 2))"
            r = ask(scope, command, wait)
            r.found || fail("command $i of $repeats was not echoed: $(said(command, r))")
            r.seconds
        end
        sort!(times)
        text = "median $(ms(times[cld(end, 2)])), longest $(ms(times[end])) over $repeats commands"
        times[end] <= scope.replytimeout / 2 ||
            fail("$text; expected at most half the driver's limit of $(scope.replytimeout) s: give the scope a longer replytimeout")
        "$text; the driver waits up to $(scope.replytimeout) s"
    end

    step!(report, "refused commands") do st
        unknown = "NOSUCHCOMMAND"
        taken = String[]
        for command in ("DAC$dac,65536", "RANGE$dac,9", unknown)
            r = ask(scope, command, wait)
            push!(st.details, said(command, r))
            r.found && push!(taken, command)
        end
        ask(scope, "RANGE$dac,1", wait)   # whatever the bad range code did
        ask(scope, "DAC$dac,0", wait)
        unknown in taken && fail("$unknown was echoed like an accepted command, so the driver cannot tell that the board does not know it")
        "$unknown was not echoed; " * (isempty(taken) ? "nor were the values out of range" :
            "$(join(taken, " and ")) echoed, though out of range (the driver never sends that)")
    end

    step!(report, "range and other outputs") do st
        watch === nothing && return NotRun("watch= was not given")
        tol_v = 0.1
        for command in ("RANGE$watch,1", "DAC$watch,32768")
            ask(scope, command, wait).found || fail("$command was not echoed")
        end
        before, after = try
            before = ask_number(ask_person, "Output $watch is set to 2.5 V. Read the voltmeter on it and type the volts.")
            abs(before - 2.5) <= tol_v || fail("output $watch reads $before V, not 2.5 V: is the voltmeter on it?")
            r = ask(scope, "RANGE$dac,1", wait)
            r.found || fail("RANGE$dac,1 was not echoed")
            before, ask_number(ask_person, "Output $dac was given its range again. Read the voltmeter on output $watch once more and type the volts.")
        finally
            ask(scope, "DAC$watch,0", wait)   # also when nobody answers: the last step closes the port before the closing actions
        end
        push!(st.details, "output $watch: $before V before RANGE$dac,1 and $after V after it")
        abs(after - before) <= tol_v || fail("a range command to output $dac moved output $watch from $before V to $after V: " *
            "it does the same to every device on the board, and opens an attenuator there")
        "a range command to output $dac left output $watch at $after V; a drop too short for the voltmeter is not excluded"
    end

    step!(report, "no stray lines") do st
        lines = listen_until(_ -> false, scope, limit).lines
        isempty(lines) || fail("the board sent $(length(lines)) lines that nothing asked for: " * said(lines))
        "nothing in $(ms(limit))"
    end

    step!(report, "armed board") do st
        arm || return NotRun("arm=yes was not given")
        for command in ("CLEAR_ALL", "PROG_DAC,1,$dac,0")
            ask(scope, command, wait).found || fail("$command was not echoed")
        end
        safe(line) = strip(line) == "!SAFE"
        voltage = "DAC$dac,6554"   # 0.5 V
        armed = ask(scope, "ARM", wait)
        r = ask(scope, voltage, wait)
        append!(st.details, [said("ARM", armed), said(voltage, r)])
        ended = any(l -> safe(l.first), r.lines)
        if !ended
            after = listen_until(safe, scope, wait)
            push!(st.details, "after that -> " * (isempty(after.lines) ? "no line in $(ms(after.seconds))" : said(after.lines)))
            ended = after.found
        end
        ask(scope, "DAC$dac,0", wait)
        ask(scope, "CLEAR_ALL", wait)
        problems = String[]
        armed.found || push!(problems, "ARM was not echoed")
        r.found && r.seconds <= scope.replytimeout || push!(problems, "a voltage sent to the armed board was " *
            (r.found ? "echoed after $(ms(r.seconds))" : "not echoed") * ", so the driver would throw after $(scope.replytimeout) s")
        ended || push!(problems, "no !SAFE came, so the board may still be armed: unplug its power before you use it")
        isempty(problems) || fail(join(problems, "; "))
        "a voltage sent to the armed board was echoed after $(ms(r.seconds)), and !SAFE came"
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
        print(usage_text("triggerscope", SPEC; summary = "DANGER: every DAC output of the board may move, to its lowest voltage: nothing that a voltage could harm\n" *
            "may be connected to any of them, nothing at all to the chosen one, and every laser must be off.\n" *
            "Checks a Triggerscope 4 through Triggerscope4 and LCC1620. Read the top of the file before a run."))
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
