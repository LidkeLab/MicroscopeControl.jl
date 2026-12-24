# Check a light driven from an NI analog output and, for some lights, a digital enable line: CrystaLaser,
# VortranLaser or DaqTrLight, on the computer the NI device is attached to. One line per step: its result, or FAILED
# and what was expected and seen, or NOT RUN and why. The script exits with status 1 if a step failed or the arguments
# were wrong, 0 otherwise. The last block is written for pasting into the instrument archive's BINDING.md for the
# light (test/hardware/README.md). One run checks one light; give a second light to check `lights_off` as well.
# Ctrl-C ends the running step, shuts every light down (asking first to plug a cable back in if one is out) and exits
# with status 1; a second Ctrl-C at that question goes on to the shutdown, and one during
# the shutdown runs it again. Tested on Linux only, not on Windows.
#
#   julia --project=<a MicroscopeControl checkout> test/hardware/daq_lights.jl light=crysta channel=Dev1/ao0 \
#       level=2.0 [ai=Dev1/ai0] [di=Dev1/port0/line3] \
#       [light2=vortran channel2=Dev2/ao0 do2=Dev2/port0/line1 level2=2.0 [ai2=Dev2/ai0] [di2=Dev2/port0/line2]]
#
# THIS SCRIPT TURNS THE LIGHT ON, and it stays on through every question the script asks the person, with no time limit,
# and while the second Julia process of the restart step starts (up to `child_timeout` seconds). What it commands, on
# the lines it is given and on no others, by light type:
#   - CrystaLaser, and DaqTrLight without `do=` (one analog line carries level and emission): `initialize` and
#     `light_off` write 0 V to the analog line; `setpower` with the light off writes nothing (the level is staged);
#     `light_on` writes the staged level (`level`); `shutdown` writes 0 V.
#   - VortranLaser, and DaqTrLight with `do=` (an analog level and a separate enable line): `initialize` and `light_off`
#     write only the enable line low and leave the analog line where it was; `setpower` writes the level to the analog
#     line at once, with the light off; `light_on` drives the enable line high; `shutdown` writes the enable line low
#     and 0 V to the analog line.
# The run ends with `shutdown` of each light, each in its own try, so no analog line is left raised. With `light2=` it
# also turns the second light on at `level2` and off. It asks the person twice to unplug a NI device's USB cable and
# to plug it back in. What must be in place:
#   - the light's beam where light may go (blocked, or on a power meter or a camera) and the laser's own interlocks;
#   - `level` (and `level2`) above `tol_v`, and inside the light's voltage range (CrystaLaser 0.7 to 2.7785 V,
#     VortranLaser and DaqTrLight 0 to 5 V);
#   - for `light=vortran` a `do=` digital line (exactly one line, Dev1/port0/line1); for `light=daqtr` a `do=` only if
#     the lamp has a separate enable line; `crysta` has none (one analog line carries level and emission);
#   - for the second light, its lines on a DIFFERENT NI device from the first light's, so that unplugging one device
#     leaves the other working;
#   - with `ai=` the analog input `ai` wired to the analog output `channel`, and with `di=` a digital input, separate
#     from every enable line, wired to the enable line `do` (NI-DAQmx makes a line it reads an input, so reading the
#     enable line itself would stop it driving); without a wire the script asks the person to read a voltmeter or to
#     look at the light. A wired input answers instead of the person. A yes or no question that is answered with
#     anything else (a bare Enter) is asked again, up to three times.
#
# Steps (the tolerance on a wired reading is `tol_v`, default 0.05 V, chosen here: well above the noise of a wired
# reading and well below the 0.7 V at which the lowest-powered light of these three starts to emit):
#   setpower while off     after `initialize` and `setpower(level)` with the light off there is no light: the wire
#                          reads the analog line at 0 V (a one-line light) or the enable line low (a light with an
#                          enable line), or the person answers that the light is dark. The record says off.
#   setpower then light_on after `setpower(level)` and `light_on` the light's record says on and the line carries
#                          `level`: the wire reads it within `tol_v`, or the person reads it off a voltmeter. A light
#                          with an enable line also shows its enable line high (wire) or lit (person).
#   light_off, DAQ unplugged  the person unplugs the NI device's cable; `light_off` must throw, and the light's record
#                          must still say on (it cannot claim off). The person plugs the cable back in. For a
#                          device that cannot be unplugged (a card inside the computer) the person types skip:
#                          this step reports NOT RUN, and the next checks `light_off` with the device plugged in.
#   light_off after replug `light_off` works (again, after the replug): the record says off and the light is dark.
#   restart goes dark      the light is turned on again and checked lit (wire, or one question); this script starts
#                          a second Julia process (the same script, with `phase=restart`, stopped and failed after
#                          `child_timeout` seconds, default 300, long enough for a first package load), which builds
#                          the light again and calls `initialize`; afterwards the light must be dark (wire or
#                          person). Then this process `initialize`s its own light object again, because its record
#                          still said on.
#   lights_off, one unplugged  with `light2=`: the second light is `initialize`d, both lights are turned on and
#                          checked lit; the person unplugs the first light's NI device; `lights_off` must throw one
#                          `LightsOffError` naming only the first light, and the second light must be dark (its
#                          record off and the wire or the person agreeing). The person plugs the cable back in; a run
#                          that ends with a cable still out asks for it in the closing actions, before the shutdowns.
# The closing block names the NI-DAQmx version and the product type of each NI device used.
#
# Reads no data files and writes none.

using MicroscopeControl
Base.include(@__MODULE__, joinpath(@__DIR__, "helpers", "report.jl"))
using .HardwareReport

const SPEC = [
    Arg("light", nothing, "crysta, vortran or daqtr"; required = true),
    Arg("channel", nothing, "NI analog output channel, e.g. Dev1/ao0"; required = true),
    Arg("do", nothing, "NI digital enable line (exactly one line), e.g. Dev1/port0/line1; required for vortran"),
    Arg("level", nothing, "volts to write to the analog output, above tol_v"; required = true),
    Arg("ai", nothing, "NI analog input wired to the analog output (answers instead of the person)"),
    Arg("di", nothing, "NI digital input, other than any enable line, wired to the enable line (answers instead of the person)"),
    Arg("tol_v", "0.05", "volts allowed between a wired reading and what was written"),
    Arg("child_timeout", "300", "seconds the second Julia process of the restart step may take before it is stopped"),
    Arg("light2", nothing, "second light's type, for the lights_off step"),
    Arg("channel2", nothing, "second light's analog output channel"),
    Arg("do2", nothing, "second light's enable line"),
    Arg("level2", nothing, "second light's level, volts, above tol_v"),
    Arg("ai2", nothing, "analog input wired to the second light's analog output"),
    Arg("di2", nothing, "digital input, other than any enable line, wired to the second light's enable line"),
    Arg("phase", nothing, "used by this script to start itself again (restart); do not give it"),
]

# What reads a light's lines back: the wired inputs, or nothing (the person answers).
struct Wires
    ai::Union{Nothing,String}
    di::Union{Nothing,String}
end

function build_light(kind::AbstractString, channel::AbstractString, doline; unique_id::AbstractString, daq = MicroscopeControl.NIdaq())
    if kind == "crysta"
        doline === nothing || throw(ArgumentError("a crysta light has no enable line: leave do= out"))
        return MicroscopeControl.CrystaLaser(; unique_id, daq, channel)
    elseif kind == "vortran"
        doline === nothing && throw(ArgumentError("a vortran light needs do=<its enable line>"))
        return MicroscopeControl.VortranLaser(; unique_id, daq, ao_channel = channel, do_channel = doline)
    elseif kind == "daqtr"
        return MicroscopeControl.DaqTrLight(; unique_id, daq, channel, do_channel = doline)
    end
    throw(ArgumentError("light= must be crysta, vortran or daqtr, not $kind"))
end

has_enable_line(light) = hasproperty(light, :do_channel) && !isempty(light.do_channel)
light_ao(light) = hasproperty(light, :ao_channel) ? light.ao_channel : light.channel
volts(v) = string(round_sig(v, 4), " V")

# One read of a wired input through the light's own DAQ.
function read_wire(light, kind, channel)
    daq = light.daq
    task = MicroscopeControl.createtask(daq, kind, channel)
    try
        return Float64(MicroscopeControl.readvoltage(daq, task))
    finally
        MicroscopeControl.deletetask(daq, task)
    end
end

"Whether the light is dark: the wire if there is one for the line that decides, else the person (`NoAnswer` if none answers)."
function is_dark(light, wires::Wires, ask, tol_v)
    if has_enable_line(light) && wires.di !== nothing
        return read_wire(light, "DI", wires.di) == 0
    elseif !has_enable_line(light) && wires.ai !== nothing
        return abs(read_wire(light, "AI", wires.ai)) <= tol_v
    end
    return ask_yes(ask, "Is the light on $(light.unique_id) dark (no light at the sample or the power meter)?")
end

"Whether the light is lit: the wire if there is one for the line that decides, else one question to the person."
function is_lit(light, wires::Wires, ask, tol_v)
    if has_enable_line(light) && wires.di !== nothing
        return read_wire(light, "DI", wires.di) != 0
    elseif !has_enable_line(light) && wires.ai !== nothing
        return read_wire(light, "AI", wires.ai) > tol_v
    end
    return ask_yes(ask, "Is the light on $(light.unique_id) lit?")
end

"Fail unless the light is lit: a transition from lit that starts from a light that is not lit would prove nothing."
function require_lit(light, wires::Wires, ask, tol_v, before)
    is_lit(light, wires, ask, tol_v) ||
        fail("the light $(light.unique_id) is not lit before $before, so the step would certify a transition that never happened")
    return nothing
end

"The analog line's level in volts: the wire, or the number the person reads off a voltmeter on the line."
function line_level(light, wires::Wires, ask)
    wires.ai !== nothing && return read_wire(light, "AI", wires.ai)
    return ask_number(ask, "Read the voltage on the analog output line of $(light.unique_id) with a voltmeter and type it in volts.")
end

"The NI device of a channel name (`Dev1/port0/line3` is `Dev1`)."
ni_device(channel) = String(first(split(channel, '/')))

"Every enable line, wired input and level the arguments must keep apart or above `tol_v`; an `ArgumentError` otherwise."
function check_lines(lights, wires, levels, tol_v)
    enable = [lowercase(l.do_channel) for l in lights if has_enable_line(l)]
    for w in wires
        w.di === nothing || lowercase(w.di) in enable && throw(ArgumentError(
            "di= $(w.di) is an enable line; it must be a separate digital input wired to the enable line, because NI-DAQmx makes a line it reads an input and the enable line would stop driving"))
    end
    for (i, lv) in enumerate(levels)
        isfinite(lv) && lv > tol_v || throw(ArgumentError("level$(i == 1 ? "" : i)= must be above tol_v= ($tol_v V), got $lv"))
    end
    return nothing
end

# The driver sets `is_on` to false only when the write that darkens the light succeeded.
function still_on(lights)
    on = [l.unique_id for l in lights if l.properties.is_on]
    isempty(on) && return nothing
    return "A LIGHT MAY STILL BE ON ($(join(on, ", "))): look at it, and switch it off at its own supply if it is"
end

function check(lights, io::IO, ask; report::Report = Report(io), wires = (Wires(nothing, nothing), Wires(nothing, nothing)),
        levels, tol_v::Real = 0.05, restart = () -> error("no restart given"), library = nothing, product = nothing)
    check_lines(lights, wires, levels, tol_v)
    tap = LogTap()
    unplugged = Ref(false)   # a cable the person was asked to pull and has not yet plugged back in
    with_log_tap(tap) do
        try
            run_steps(lights, report, ask; wires, levels, tol_v, restart, library, product, unplugged)
        finally
            # Whatever happened: ask for a cable that is still out, then shut each light down in its own try
            # (a shutdown writes 0 V to the analog line, which `light_off` of a light with an enable line does not).
            closing!(report; unfinished = () -> still_on(lights)) do
                if unplugged[]
                    unplugged[] = false   # asked once: after a Ctrl-C at the question the lights are shut down
                    cleanup!(report, "plug the cable back in") do
                        ask("A USB cable is still unplugged. Plug it back in, wait until the NI device is recognized, then press Enter.") === nothing &&
                            error("no answer: standard input is closed; each shutdown is tried all the same")
                    end
                end
                for l in lights
                    cleanup!(() -> MicroscopeControl.shutdown(l), report, "shutdown of $(l.unique_id)")
                end
            end
        end
    end
    return passed(report)
end

function run_steps(lights, report, ask; wires, levels, tol_v, restart, library, product, unplugged)
    light, w, level = lights[1], wires[1], levels[1]
    fact!(report, "light", "$(nameof(typeof(light))) \"$(light.unique_id)\" on $(light isa MicroscopeControl.VortranLaser ? light.ao_channel : light.channel)" *
        (has_enable_line(light) ? ", enable line $(light.do_channel)" : ", one analog line"))
    if library !== nothing
        fact!(report, "NI-DAQmx", try
            library()
        catch e
            "not reported (" * oneline(sprint(showerror, e)) * ")"
        end)
    end
    fact!(report, "wires", "analog input $(w.ai === nothing ? "none (the person reads a voltmeter)" : w.ai), " *
        "digital input $(w.di === nothing ? "none (the person looks at the light)" : w.di)")
    if product !== nothing
        devices = unique(ni_device(c) for l in lights for c in (light_ao(l), has_enable_line(l) ? l.do_channel : nothing) if c !== nothing)
        for d in devices
            fact!(report, "NI device $d", try
                product(d)
            catch e
                e isa InterruptException && rethrow()
                "product type not reported (" * oneline(sprint(showerror, e)) * ")"
            end)
        end
    end

    step!(report, "initialize, then setpower while off") do st
        MicroscopeControl.initialize(light)
        light.properties.is_on && fail("after initialize the light's record says on")
        MicroscopeControl.setpower(light, level)
        light.properties.is_on && fail("setpower while off changed the record to on")
        dark = is_dark(light, w, ask, tol_v)
        dark || fail("setpower($(volts(level))) with the light off left it lit; there should be no light")
        "after initialize and setpower($(volts(level))) with the light off there is no light, and the record says off"
    end

    lit = Ref(false)
    step!(report, "setpower then light_on") do st
        MicroscopeControl.setpower(light, level)
        MicroscopeControl.light_on(light)
        lit[] = true
        light.properties.is_on || fail("after light_on the record says off")
        v = line_level(light, w, ask)
        abs(v - level) <= tol_v || fail("the analog line reads $(volts(v)); expected $(volts(level)) within $(volts(tol_v))")
        if has_enable_line(light)
            on = is_lit(light, w, ask, tol_v)
            on || fail("the enable line reads low (or the light is dark) after light_on")
        end
        "the record says on and the analog line carries $(volts(v)) for a level of $(volts(level))" *
        (has_enable_line(light) ? "; the enable line is high" : "")
    end

    step!(report, "light_off with the DAQ unplugged") do st
        lit[] || return NotRun("the light was not turned on")
        go = ask("Unplug the USB cable of the NI device that carries $(has_enable_line(light) ? light.do_channel : light.channel) (the light stays on), then press Enter. " *
                 "If the device cannot be unplugged (a card inside the computer), type skip.")
        go === nothing && return NotRun("no answer: standard input is closed")
        lowercase(go) == "skip" && return NotRun("skipped by the person: the NI device cannot be unplugged")
        unplugged[] = true
        msg = try
            MicroscopeControl.light_off(light)
            nothing
        catch e
            e isa InterruptException && rethrow()
            sprint(showerror, e)
        end
        msg === nothing && fail("light_off returned although the DAQ is unplugged; it should throw")
        light.properties.is_on || fail("light_off threw ($(first(oneline(msg), 80))) but the record now says off; with the DAQ unplugged it cannot claim off")
        "light_off threw ($(first(oneline(msg), 100))) and the record still says on"
    end
    step!(report, "light_off after replug") do st
        lit[] || return NotRun("the light was not turned on")
        replugged = unplugged[]
        if replugged
            go = ask("Plug the USB cable back in, wait until the NI device is recognized, then press Enter.")
            go === nothing && return NotRun("no answer: standard input is closed")
            unplugged[] = false
        end
        MicroscopeControl.light_off(light)
        light.properties.is_on && fail("light_off returned but the record says on")
        dark = is_dark(light, w, ask, tol_v)
        dark || fail("light_off returned and the record says off, but the light is not dark")
        (replugged ? "after the replug light_off works again" : "with the device plugged in (the unplug was skipped) light_off works") *
        ": the record says off and the light is dark"
    end

    step!(report, "restart goes dark at initialize") do st
        MicroscopeControl.setpower(light, level)
        MicroscopeControl.light_on(light)
        light.properties.is_on || fail("light_on left the record off before the restart")
        require_lit(light, w, ask, tol_v, "the restart")
        outcome = try
            restart()
            is_dark(light, w, ask, tol_v)
        catch e
            e isa InterruptException && rethrow()
            e
        end
        # The second process darkened the line; this process's object still records the light as on, so its next
        # `setpower` would write at once and its next `light_on` fall back to the driver's default level. It starts
        # again from `initialize` before anything else touches it.
        init_error = try
            MicroscopeControl.initialize(light)
            nothing
        catch e
            e isa InterruptException && rethrow()
            e
        end
        outcome isa Exception && throw(outcome)
        init_error === nothing || fail("initialize of the first light after the restart failed: " * oneline(sprint(showerror, init_error)))
        outcome || fail("the light was left lit, a new process built it and called initialize, and it is still lit")
        "the light was left lit; a new process built it and called initialize; it is dark; this process's light was initialized again"
    end

    step!(report, "lights_off with one device unplugged") do st
        length(lights) >= 2 || return NotRun("no second light given: light2=")
        l2, w2, level2 = lights[2], wires[2], levels[2]
        MicroscopeControl.initialize(l2)   # the second light has not been touched yet; a failure ends the step before any write
        for (l, lv) in ((light, level), (l2, level2))
            MicroscopeControl.setpower(l, lv)
            MicroscopeControl.light_on(l)
        end
        require_lit(light, w, ask, tol_v, "the unplug")
        require_lit(l2, w2, ask, tol_v, "the unplug")
        go = ask("Unplug the USB cable of the NI device that carries the FIRST light ($(has_enable_line(light) ? light.do_channel : light.channel)); " *
                 "the second light's device stays plugged in. Press Enter, or type skip if it cannot be unplugged.")
        go === nothing && return NotRun("no answer: standard input is closed")
        if lowercase(go) == "skip"
            MicroscopeControl.lights_off(lights)
            return NotRun("skipped by the person: the NI device cannot be unplugged")
        end
        unplugged[] = true
        err = try
            MicroscopeControl.lights_off(lights)
            nothing
        catch e
            e isa InterruptException && rethrow()
            e
        end
        err === nothing && fail("lights_off returned although the first light's DAQ is unplugged; it should throw")
        err isa MicroscopeControl.LightsOffError || fail("lights_off threw $(typeof(err)) instead of a LightsOffError: " * oneline(sprint(showerror, err)))
        names = first.(err.failures)
        names == [light.unique_id] || fail("lights_off reported failures for $(names); expected only the first light, \"$(light.unique_id)\"")
        l2.properties.is_on && fail("the second light's record still says on after lights_off")
        dark = is_dark(l2, w2, ask, tol_v)
        dark || fail("the second light is still lit after lights_off")
        "lights_off threw one LightsOffError naming only \"$(light.unique_id)\"; the second light's record says off and it is dark"
    end
    return nothing
end

# Wait for the second Julia process of the restart step: at most `limit` seconds, then stop it (a polite kill, then a
# hard one) and fail; a process that ends with a failure status fails the step too.
function wait_for_child(proc, limit)
    if timedwait(() -> !process_running(proc), limit; pollint = 0.2) !== :ok
        kill(proc)
        timedwait(() -> !process_running(proc), 10.0) === :ok || kill(proc, Base.SIGKILL)
        error("the second Julia process did not finish within $limit s (child_timeout=) and was stopped")
    end
    success(proc) || error("the second Julia process failed or left the light's record on")
    return nothing
end

# The lights, their wires and their levels from the parsed arguments. Builds objects; writes nothing.
function build_all(opts)
    lights = Any[build_light(opts["light"], opts["channel"], get(opts, "do", nothing); unique_id = "first light")]
    wires = (Wires(get(opts, "ai", nothing), get(opts, "di", nothing)),)
    levels = Float64[number(opts, "level")]
    if haskey(opts, "light2")
        push!(lights, build_light(opts["light2"], opts["channel2"], get(opts, "do2", nothing); unique_id = "second light"))
        wires = (wires..., Wires(get(opts, "ai2", nothing), get(opts, "di2", nothing)))
        push!(levels, number(opts, "level2"))
    end
    return lights, wires, levels
end

function main(args)
    opts = try
        o = parse_args(args, SPEC)
        number(o, "level"); number(o, "tol_v"); number(o, "child_timeout")
        haskey(o, "light2") && (haskey(o, "channel2") && haskey(o, "level2") || throw(ArgumentError("light2= needs channel2= and level2=")))
        haskey(o, "level2") && number(o, "level2")
        # Every argument is checked, and every light built, before anything is written: a bad one stops here.
        lights, wires, levels = build_all(o)
        check_lines(lights, wires, levels, number(o, "tol_v"))
        o
    catch e
        e isa InterruptException && rethrow()
        println("arguments: ERROR ", oneline(sprint(showerror, e)))
        print(usage_text("daq_lights", SPEC; summary = "Checks one DAQ light and TURNS IT ON; see the top of the file for every step."))
        return false
    end
    if get(opts, "phase", "") == "restart"
        # The second process of the restart step: build the light again and initialize it, nothing else.
        try
            light = build_all(opts)[1][1]
            MicroscopeControl.initialize(light)
            println("restart process: initialize returned; the light's record says ", light.properties.is_on ? "on" : "off")
            return !light.properties.is_on
        catch e
            e isa InterruptException && rethrow()
            println("restart process: ERROR ", oneline(sprint(showerror, e)))
            return false
        end
    end
    report = Report(stdout)
    try
        lights, wires, levels = build_all(opts)
        again = filter(a -> !startswith(a, "phase="), args)
        limit = number(opts, "child_timeout")
        restart = function ()
            cmd = `$(Base.julia_cmd()) --project=$(Base.active_project()) $(@__FILE__) $again phase=restart`
            wait_for_child(run(pipeline(cmd; stdout = stdout, stderr = stderr); wait = false), limit)
        end
        check(lights, stdout, prompt; report, wires, levels, tol_v = number(opts, "tol_v"), restart,
            library = () -> "$(MicroscopeControl.NIDAQmx.libnidaq), $(MicroscopeControl.NIDAQmx.library_version())",
            product = d -> MicroscopeControl.NIDAQmx.product_type(d))
    catch e
        push!(report.steps, Step("script", :failed, e isa InterruptException ? "interrupted" : "ERROR " * oneline(sprint(showerror, e)), String[]))
        say(report, "script  FAILED  " * report.steps[end].text)
    end
    closing_block(report; script = "daq_lights", package = MicroscopeControl)
    return passed(report)
end

abspath(PROGRAM_FILE) == @__FILE__() && run_program(main, ARGS)
