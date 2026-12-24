# Check a Thorlabs TLD001 laser controller (TCubeLaser) driven through its rear MOD IN input by an NI analog output
# (NIDAQModulator), on the computer the controller is attached to. Read src/hardware_implementations/tcube_laser/
# CALIBRATION.md first, section "MOD IN scale". One line per step: its result, or FAILED and what was expected and
# seen, or NOT RUN and why. The script exits with status 1 if a step failed or the arguments were wrong, 0 otherwise.
# The last block is written for pasting into the instrument archive's BINDING.md for the TLD001
# (test/hardware/README.md). Ctrl-C ends the running step, writes 0 V, turns the laser off, closes the controller and
# exits with status 1. Tested on Linux only, not on Windows.
#
#   julia --project=<a MicroscopeControl checkout> test/hardware/tcube_modin.jl serial=<the controller's serial> \
#       channel=Dev1/ao0 vmax=<volts> open_max_current=<the diode's ceiling in mA> \
#       [wa=<W/A> tia=<A> closed_max_current=<mA> max_power=<mW>] [vrange=0,5]
#
# THIS SCRIPT TURNS THE LASER ON. For each loop the arguments name (open loop with `open_max_current=`, closed loop
# with the four of `wa=`, `tia=`, `closed_max_current=` and `max_power=`) the script initializes the controller, which
# sets the control source to software plus external, enables the output with the setpoint at zero and the MOD IN
# voltage at 0 V, then raises the NI output on `channel` from 0 V to `vmax` volts in `points` steps, holding 0 V and
# each voltage for `dwell` seconds (default 1) before it reads; the output goes to `step` (default half of `vmax`, at
# most `vmax`) volts twice, once for 1.5 s (P8) and once in the trace that P5 and P9 share, which holds it for
# `settle_limit` + 2 s (2.5 s by default); it ends with 0 V, output off and the controller closed. The NI output writes
# volts straight to the modulator (a level of 1 is 1 V): the laser's own ceilings (`max_power`, `max_current` through
# `setcurrent!`) are NOT applied to these writes. Choose `vmax` as CALIBRATION.md says, so the largest voltage predicts
# no more than the power or current you can accept; the programmed current clamp is the only hardware backstop. A jump
# of the setpoint from 0 in closed loop can hold the loop above what `vmax` predicts, bounded by the clamp:
# CALIBRATION.md records this for a setpoint written over USB and has no measurement of it for a step on MOD IN.
#
# What `initialize` programs on the controller, and the script does not restore: in open loop it lowers the current-limit
# potentiometer to the diode's ceiling (`open_max_current`) when the controller's limit is above it, and sets open
# loop; in closed loop it programs the potentiometer to the highest position whose limit is at or below
# `closed_max_current`, sets closed loop and writes the W/A factor `wa` to the controller's display. The control
# source is put back at `shutdown`. `light_on` (CALIBRATION.md, "MOD IN scale") writes 0 V, enables the output, and then
# sends the USB setpoint 0, so for one USB round trip the controller runs on the setpoint it had stored, bounded by the
# clamp, before it waits 1.3 s and puts the level on MOD IN. What must be in place: the NI analog output on `channel` wired to the controller's MOD IN, the
# beam where light may go (blocked or on a power meter), the controller's key and interlock set, and nothing else
# (Kinesis, another Julia) holding the controller. The controller must be power-cycled after Kinesis used it.
#
# Per loop, in this order (each line carries the loop's name):
#   initialize       the controller is opened and put in the loop's mode, with the output off. The control source the
#                    controller reads back is printed (a source of 2 or 3 reads back as 1; CALIBRATION.md).
#   light_on         `light_on` returns with no level requested: the output is on, MOD IN at 0 V, setpoint 0. It
#                    waits 1.3 s by design and confirms the setpoint register itself.
#   P8 armed         with the output on, the output steps to `step` volts: the setpoint register must rise by more than
#                    3 x `tol_words` words within 1.5 s. A control source set while the output was off would not arm
#                    MOD IN if it did not.
#   P7 dark at 0 V   at 0 V the reading (the photodiode current in closed loop, the diode current in open loop) is
#                    within `tol_words` words (default 30, the intercept CALIBRATION.md allows) of zero.
#   P7 straight line the readings of the sweep, each after `dwell` seconds (default 1; CALIBRATION.md says the
#                    readings lag the light by a few hundred ms), fall on a straight line: a least-squares line
#                    through the points has an intercept within `tol_words` words of zero, rises by more than 3 x
#                    `tol_words` words over the sweep, and no point lies farther from it than the larger of
#                    `tol_words` words and `tol_fraction` (default 0.03, the driver's own confirm width) of the line's
#                    value there. The table, the fitted slope, the intercept and the largest deviation print under
#                    the line, in words and in mW (closed loop) or mA (open loop).
#   P5 readings settle after a step from 0 V to `step` volts, the reading rises by more than 3 x `tol_words` words and
#                    stays within the larger of `tol_words` words and `tol_fraction` of its final value from
#                    `settle_limit` seconds (default 0.5, the owed number) after the step on. Each sample is stamped
#                    after its reads; when no sample lies outside the band, the time is the first sample's, and when
#                    that came later than the limit the step is NOT RUN. The time is printed.
#   P9 setpoint      the same step: the setpoint register read back stays within the same band of its final value from
#                    `register_limit` seconds (default 1) after the step on, and it moved by more than 3 x `tol_words`.
#   light_off and shutdown   the output goes to 0 V and off and the controller is closed. Whatever happens, the 0 V
#                    write, `light_off` and `shutdown` each run in their own try (`light_off` even when the 0 V write
#                    failed, `shutdown` even when the object says it is not connected, because the driver's `shutdown`
#                    then retries what is pending); one that fails is a failed step, and the second loop does not
#                    start after a first loop whose cleanup failed. Every reading is checked against the photodiode's
#                    over-range word (-32768) wherever it is used.
# The readings are the controller's own, a few hundred ms behind the light; no detector is read. A power meter before
# the fiber can be read by hand at the sweep points if the time between them is long enough (raise `dwell`).
#
# Reads no data files and writes none.

using MicroscopeControl
Base.include(@__MODULE__, joinpath(@__DIR__, "helpers", "report.jl"))
using .HardwareReport

const TC = MicroscopeControl.HardwareImplementations.TCubeLaserControl
const LSI = MicroscopeControl.HardwareInterfaces.LightSourceInterface

const SPEC = [
    Arg("serial", nothing, "the controller's serial number"; required = true),
    Arg("channel", nothing, "NI analog output channel wired to MOD IN, e.g. Dev1/ao0"; required = true),
    Arg("vmax", nothing, "upper voltage of the sweep, volts"; required = true),
    Arg("vrange", "0,5", "the output's voltage range, volts: low,high"),
    Arg("open_max_current", nothing, "mA, the diode's ceiling: runs the open-loop checks"),
    Arg("wa", nothing, "W/A calibration for the closed-loop checks (CALIBRATION.md)"),
    Arg("tia", nothing, "photodiode range in A set on the controller: 10e-6, 100e-6, 1e-3 or 10e-3"),
    Arg("closed_max_current", nothing, "mA, the clamp programmed for the closed loop"),
    Arg("max_power", nothing, "mW, the closed-loop laser's declared maximum power"),
    Arg("points", "7", "number of sweep voltages from 0 to vmax, at least 5"),
    Arg("dwell", "1.0", "seconds to wait at each sweep voltage before reading"),
    Arg("step", nothing, "voltage of the step in P8, P5 and P9, above 0 and at most vmax (default vmax / 2)"),
    Arg("tol_words", "30", "tolerance in controller words (32767 is full scale)"),
    Arg("tol_fraction", "0.03", "tolerance as a fraction of a reading"),
    Arg("settle_limit", "0.5", "P5: seconds for the readings to settle after a step"),
    Arg("register_limit", "1.0", "P9: seconds for the setpoint register to show a step"),
]

words(x) = string(round(Int, x))
volts(v) = string(round_sig(v, 4), " V")

mode_name(::TC.TCubeLaser{LSI.ConstantCurrent}) = "open loop"
mode_name(::TC.TCubeLaser{LSI.ConstantPhotocurrent}) = "closed loop"

# The controller's own caches, as raw words.
register_words(laser) = Int(TC.LD_GetLaserSetPoint(laser.serialNo))
reading_words(laser::TC.TCubeLaser{LSI.ConstantCurrent}) = Int(TC.LD_GetLaserDiodeCurrentReading(laser.serialNo))
reading_words(laser::TC.TCubeLaser{LSI.ConstantPhotocurrent}) = Int(TC.LD_GetPhotoCurrentReading(laser.serialNo))

# One word in the unit a person knows: mW of indicated output power (closed loop), mA of drive current (open loop).
unit_per_word(laser::TC.TCubeLaser{LSI.ConstantCurrent}) = laser.max_setcurrent / laser.max_setpoint
unit_per_word(laser::TC.TCubeLaser{LSI.ConstantPhotocurrent}) = laser.pd.tia_range * laser.pd.wa_calibration * 1000 / 32767
unit_name(::TC.TCubeLaser{LSI.ConstantCurrent}) = "mA"
unit_name(::TC.TCubeLaser{LSI.ConstantPhotocurrent}) = "mW"

function level!(laser, v)
    MicroscopeControl.setpower(laser.modulator, Float64(v))
    return nothing
end

# The reading and the register just before `level!(laser, v)`, then samples of (seconds since the write, reading,
# register) every 10 ms for `seconds`.
function trace(laser, v, seconds)
    samples = Tuple{Float64,Int,Int}[]
    base = (reading_words(laser), register_words(laser))
    t0 = time()
    level!(laser, v)
    while time() - t0 < seconds
        reading = reading_words(laser)
        register = register_words(laser)
        push!(samples, (time() - t0, reading, register))   # stamped after its reads
        sleep(0.01)
    end
    return base, samples
end

# The seconds after the step of the first sample from which every sample of column `col` stays within `band` words of
# the final value (the mean of the last fifth of the samples); the first sample's time when none lies outside the band;
# and whether any lay outside it. Returns (t, final, band, any_outside).
function settling(samples, col, tol_words, tol_fraction)
    vals = [Float64(s[col]) for s in samples]
    tail = vals[max(1, end - length(vals) ÷ 5):end]
    final = sum(tail) / length(tail)
    band = max(tol_words, tol_fraction * abs(final))
    outside = findlast(v -> abs(v - final) > band, vals)
    t = outside === nothing ? samples[1][1] : samples[min(outside + 1, length(samples))][1]
    return t, final, band, outside !== nothing
end

const OVER_RANGE_WORD = -32768   # the photodiode channel's over-range word, read signed

# A reading that is the over-range word is not a number: fail, naming where it was read.
function reject_over_range(values, where)
    any(<=(OVER_RANGE_WORD), values) &&
        fail("a reading $where is $OVER_RANGE_WORD, the photodiode's over-range word; lower vmax or choose a less sensitive range")
    return nothing
end

# Least-squares line y = a + b x; returns (a, b, largest |residual|, the residuals).
function fit_line(x, y)
    n = length(x)
    mx, my = sum(x) / n, sum(y) / n
    b = sum((x .- mx) .* (y .- my)) / sum((x .- mx) .^ 2)
    a = my - b * mx
    res = y .- (a .+ b .* x)
    return a, b, maximum(abs, res), res
end

"""The `step` an argument may be: above 0 and at most `vmax`, so the step is never past the sweep's own top voltage."""
function check_step(step, vmax)
    step === nothing || (isfinite(step) && 0 < step <= vmax) ||
        throw(ArgumentError("step= must be above 0 and at most vmax= ($vmax V), got $step"))
    return nothing
end

# The driver sets `is_on` to false only when a disable succeeded, and `disable_pending` while one is owed.
still_on(laser) = laser.properties.is_on || laser.disable_pending ?
    "THE LASER MAY STILL BE ON: check it, and switch it off at the controller if it is" : nothing

function check(lasers, io::IO, ask; report::Report = Report(io), vmax::Real, points::Integer = 7, dwell::Real = 1.0,
        vstep = nothing, tol_words::Real = 30, tol_fraction::Real = 0.03, settle_limit::Real = 0.5,
        register_limit::Real = 1.0)
    check_step(vstep, vmax)
    tap = LogTap()
    with_log_tap(tap) do
        clean = true
        for laser in lasers
            if !clean
                step!(report, "loop not started: " * mode_name(laser)) do st
                    NotRun("the cleanup of the loop before it failed, so the controller and the output are not touched again")
                end
                continue
            end
            try
                run_laser(laser, report; vmax, points, dwell, vstep = vstep === nothing ? vmax / 2 : vstep,
                    tol_words, tol_fraction, settle_limit, register_limit)
            finally
                # Whatever happened, the output is off and the controller closed. Each action has its own try; the
                # driver's `shutdown` retries what is pending (a disable, the control source, the modulator's claim)
                # even when the Kinesis handle is already closed, so it is called whether or not `connected`.
                tag = " [" * mode_name(laser) * "]"
                closing!(report; unfinished = () -> still_on(laser)) do
                    clean = true
                    if laser.connected
                        clean &= cleanup!(() -> level!(laser, 0.0), report, "0 V at the end" * tag)
                        clean &= cleanup!(() -> MicroscopeControl.light_off(laser), report, "light_off at the end" * tag)
                    end
                    clean &= cleanup!(() -> MicroscopeControl.shutdown(laser), report, "shutdown at the end" * tag)
                end
            end
        end
    end
    return passed(report)
end

function run_laser(laser, report; vmax, points, dwell, vstep, tol_words, tol_fraction, settle_limit, register_limit)
    tag = " [" * mode_name(laser) * "]"
    fact!(report, "controller" * tag, "Thorlabs TLD001, serial $(laser.serialNo) (the driver reads no model)")
    fact!(report, "Kinesis library", TC.Thorlabs_Tcube_laser * " (the driver reads no version)")
    on = Ref(false)
    notready() = on[] ? nothing : NotRun("the output is not on")
    zero_reading = Ref(NaN)

    step!(report, "initialize" * tag) do st
        MicroscopeControl.initialize(laser)
        source = TC.control_source(laser)
        fact!(report, "control source after initialize" * tag, "reads back $source (a set source of 2 or 3 reads back as 1)")
        "controller opened in $(mode_name(laser)) with the output off; the control source reads back $source"
    end
    laser.connected || return nothing

    step!(report, "light_on at 0 V" * tag) do st
        t0 = time()
        MicroscopeControl.light_on(laser)
        on[] = true
        "light_on returned after $(round_sig(time() - t0)) s with no level requested; the output is on at 0 V, the setpoint register reads $(register_words(laser)) words"
    end

    step!(report, "P8 MOD IN armed" * tag) do st
        notready() === nothing || return notready()
        r0 = register_words(laser)
        level!(laser, vstep)
        sleep(1.5)
        r1 = register_words(laser)
        level!(laser, 0.0)
        r1 - r0 > 3 * tol_words || fail("the setpoint register read $r0 words at 0 V and $r1 words 1.5 s after the output went to $(volts(vstep)); " *
            "it should have risen by more than $(words(3 * tol_words)) words, so MOD IN is not armed")
        "the register rose from $r0 to $r1 words (+$(r1 - r0)) when the output went to $(volts(vstep)), so MOD IN was armed by the source set while the output was off"
    end

    # ---- the sweep
    vs = collect(range(0.0, Float64(vmax); length = points))
    rows = NamedTuple{(:v, :reading, :register),Tuple{Float64,Int,Int}}[]
    sweep_ok = step!(report, "P7 sweep" * tag) do st
        notready() === nothing || return notready()
        level!(laser, 0.0)
        sleep(dwell)
        for v in vs
            level!(laser, v)
            sleep(dwell)
            push!(rows, (v = v, reading = reading_words(laser), register = register_words(laser)))
        end
        level!(laser, 0.0)
        u, name = unit_per_word(laser), unit_name(laser)
        st.details = ["$(rpad(volts(r.v), 9)) register $(lpad(r.register, 6)) words   reading $(lpad(r.reading, 6)) words = $(round_sig(r.reading * u, 4)) $name" for r in rows]
        "$(length(rows)) voltages from $(volts(0)) to $(volts(vmax)), $(dwell) s each (the table is under this line)"
    end
    step!(report, "P7 dark at 0 V" * tag) do st
        sweep_ok && !isempty(rows) || return NotRun("the sweep did not run")
        r0 = rows[1].reading
        reject_over_range([r0], "at 0 V")
        zero_reading[] = r0
        abs(r0) <= tol_words || fail("at 0 V the reading is $r0 words ($(round_sig(r0 * unit_per_word(laser), 3)) $(unit_name(laser))); " *
            "expected within $(words(tol_words)) words of zero")
        "at 0 V the reading is $r0 words ($(round_sig(r0 * unit_per_word(laser), 3)) $(unit_name(laser))), within $(words(tol_words)) words of zero"
    end
    step!(report, "P7 straight line from zero" * tag) do st
        sweep_ok && !isempty(rows) || return NotRun("the sweep did not run")
        x = [r.v for r in rows]
        y = Float64[r.reading for r in rows]
        reject_over_range(y, "in the sweep")
        a, b, worst, res = fit_line(x, y)
        u, name = unit_per_word(laser), unit_name(laser)
        fitted = a .+ b .* x
        allowed = [max(tol_words, tol_fraction * abs(f)) for f in fitted]
        summary = "slope $(round_sig(b * u)) $name/V ($(round_sig(b)) words/V), intercept $(round_sig(a * u)) $name ($(round_sig(a)) words), " *
                  "largest deviation $(round_sig(worst * u)) $name ($(round_sig(worst)) words)"
        st.details = [summary]
        b * (x[end] - x[1]) > 3 * tol_words || fail("the readings do not rise: $summary; over the sweep the line rises by " *
            "$(round_sig(b * (x[end] - x[1]))) words, and more than $(words(3 * tol_words)) was expected")
        abs(a) <= tol_words || fail("the line does not start at zero: $summary; allowed intercept $(words(tol_words)) words")
        bad = findfirst(i -> abs(res[i]) > allowed[i], eachindex(res))
        bad === nothing || fail("the point at $(volts(x[bad])) lies $(round_sig(res[bad])) words from the line; allowed $(round_sig(allowed[bad])) words. $summary")
        "straight line from zero: $summary; limits: intercept $(words(tol_words)) words, deviation the larger of $(words(tol_words)) words and $(round_sig(100 * tol_fraction)) % of the value"
    end

    # ---- a step: P5 and P9 read the same trace
    samples = Ref{Any}(nothing)
    step!(report, "P5 readings settle" * tag) do st
        notready() === nothing || return notready()
        level!(laser, 0.0)
        sleep(dwell)
        samples[] = trace(laser, vstep, settle_limit + 2.0)
        base, taken = samples[]
        reject_over_range([base[1]; [s[2] for s in taken]], "in the step trace")
        t, final, band, outside = settling(taken, 2, tol_words, tol_fraction)
        start = Float64(base[1])
        final - start > 3 * tol_words || fail("the reading did not rise after a step to $(volts(vstep)): it read $(round(Int, start)) words before and $(round(Int, final)) words at the end")
        !outside && t > settle_limit && return NotRun("no sample lay outside the band, and the first sample came $(round_sig(t)) s after the step, later than the limit $(settle_limit) s: whether the reading settled within it cannot be told")
        t <= settle_limit || fail("the reading settled $(round_sig(t)) s after the step to $(volts(vstep)); expected within $(settle_limit) s " *
            "(it went from $(round(Int, start)) to $(round(Int, final)) words, band +-$(round_sig(band)) words)")
        "the reading settled within +-$(round_sig(band)) words of $(round(Int, final)) words $(round_sig(t)) s after the step to $(volts(vstep)); limit $(settle_limit) s"
    end
    step!(report, "P9 setpoint shows the step" * tag) do st
        samples[] === nothing && return NotRun("the P5 trace was not taken")
        base, taken = samples[]
        t, final, band, outside = settling(taken, 3, tol_words, tol_fraction)
        start = Float64(base[2])
        final - start > 3 * tol_words || fail("the setpoint register read $(round(Int, start)) words before the step to $(volts(vstep)) and $(round(Int, final)) words at the end; " *
            "it should have risen by more than $(words(3 * tol_words)) words")
        !outside && t > register_limit && return NotRun("no sample lay outside the band, and the first sample came $(round_sig(t)) s after the step, later than the limit $(register_limit) s: whether the register showed the step within it cannot be told")
        t <= register_limit || fail("the setpoint register showed the step $(round_sig(t)) s after it was made; expected within $(register_limit) s " *
            "(it went from $(round(Int, start)) to $(round(Int, final)) words)")
        "the setpoint register read $(round(Int, final)) words ($(round(Int, final - start)) above its value before the step) within +-$(round_sig(band)) words from $(round_sig(t)) s after the step to $(volts(vstep)); limit $(register_limit) s"
    end

    step!(report, "light_off and shutdown" * tag) do st
        level!(laser, 0.0)
        MicroscopeControl.light_off(laser)
        on[] = false
        MicroscopeControl.shutdown(laser)
        laser.properties.is_on && fail("after light_off and shutdown the laser still records the output as on")
        "MOD IN at 0 V, the output off, the controller closed"
    end
    return nothing
end

function build_lasers(opts)
    vlo, vhi = numbers(opts, "vrange")
    modulator() = MicroscopeControl.NIDAQModulator(; channel = opts["channel"], v_range = (vlo, vhi), per_volt = 1.0)
    lasers = Any[]
    if haskey(opts, "open_max_current")
        push!(lasers, MicroscopeControl.TCubeLaser(opts["serial"]; mode = MicroscopeControl.ConstantCurrent(),
            max_current = number(opts, "open_max_current"), modulator = modulator()))
    end
    closed = ("wa", "tia", "closed_max_current", "max_power")
    given = count(k -> haskey(opts, k), closed)
    0 < given < length(closed) && throw(ArgumentError("the closed-loop checks need all of wa=, tia=, closed_max_current= and max_power="))
    if given == length(closed)
        props = MicroscopeControl.LightSourceProperties("mW", 0.0, false, 0.0, number(opts, "max_power"))
        push!(lasers, MicroscopeControl.TCubeLaser(opts["serial"]; mode = MicroscopeControl.ConstantPhotocurrent(),
            wa_calibration = number(opts, "wa"), tia_range = number(opts, "tia"), tec_stabilised = missing,
            max_current = number(opts, "closed_max_current"), properties = props, modulator = modulator()))
    end
    isempty(lasers) && throw(ArgumentError("give open_max_current= for the open loop, the four closed-loop arguments for the closed loop, or both"))
    return lasers
end

function main(args)
    opts = try
        o = parse_args(args, SPEC)
        number(o, "vmax") > 0 || throw(ArgumentError("vmax= must be above zero"))
        Int(number(o, "points")) >= 5 || throw(ArgumentError("points= must be at least 5"))
        check_step(haskey(o, "step") ? number(o, "step") : nothing, number(o, "vmax"))
        for k in ("dwell", "tol_words", "tol_fraction", "settle_limit", "register_limit")
            number(o, k)
        end
        o
    catch e
        e isa InterruptException && rethrow()
        println("arguments: ERROR ", oneline(sprint(showerror, e)))
        print(usage_text("tcube_modin", SPEC; summary = "Checks a TLD001 on its MOD IN input and TURNS THE LASER ON; see the top of the file."))
        return false
    end
    report = Report(stdout)
    try
        lasers = build_lasers(opts)
        check(lasers, stdout, prompt; report, vmax = number(opts, "vmax"), points = Int(number(opts, "points")),
            dwell = number(opts, "dwell"), vstep = haskey(opts, "step") ? number(opts, "step") : nothing,
            tol_words = number(opts, "tol_words"), tol_fraction = number(opts, "tol_fraction"),
            settle_limit = number(opts, "settle_limit"), register_limit = number(opts, "register_limit"))
    catch e
        push!(report.steps, Step("script", :failed, e isa InterruptException ? "interrupted" : "ERROR " * oneline(sprint(showerror, e)), String[]))
        say(report, "script  FAILED  " * report.steps[end].text)
    end
    closing_block(report; script = "tcube_modin", package = MicroscopeControl)
    return passed(report)
end

abspath(PROGRAM_FILE) == @__FILE__() && run_program(main, ARGS)
