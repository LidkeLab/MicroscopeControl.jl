# Check a Mad City Labs Nano-Drive stage (MCLStage) on the computer it is attached to. One line per step: its result,
# or FAILED and what was expected and seen, or NOT RUN and why. The script exits with status 1 if a step failed or the
# arguments were wrong, 0 otherwise. The last block is written for pasting into the instrument archive's BINDING.md
# for the stage (test/hardware/README.md). Ctrl-C ends the running step, shuts the stage down and exits with status 1
# (tested on Linux only, not on Windows).
#
#   julia --project=<a MicroscopeControl checkout> test/hardware/mcl_stage.jl [step=1.0] [tol=0.2]
#
# What it commands: `initialize` takes the first Nano-Drive handle the Madlib library offers and reads the range and
# the position of the three axes; nothing moves. With `step=<micrometers>` (above twice `tol`) it opens the three-axis
# control panel (a window; it needs a display) and asks the person to type that step in the X step box and press the
# X ">" button once. The panel's own code makes the move: it adds `step` to the recorded X target and then writes X,
# then Y, then Z, each axis to its recorded target (`initialize` set the three targets to the position it read, which
# is what the owed check is about: a Y or Z target left at zero would drive that axis to zero). So all three axes are
# commanded, Y and Z to where they already are. The script prints the three targets before the press, and says when
# any is below zero (the panel then writes that small negative to the axis). What must be in place: no other program
# holds the Nano-Drive, and X has `step` micrometers of room above its position.
#
# Steps:
#   initialize                 `initialize` returns a handle above zero and the stage reads connected.
#   position as read           the position of each axis, printed as the stage reported it (a reading slightly below
#                              zero is a position, printed as it is). Passes when each reading is finite and within
#                              `edge` (default 1 micrometer, chosen here) of the axis's range.
#   range                      the calibrated range of each axis is read; each maximum is above zero.
#   X step from the panel      with `step=`: the person presses the panel's X step once. The positions are read before
#                              the press and `settle` seconds after the person's Enter (default 0.5, chosen here as
#                              time for a piezo stage to come to rest after a step); X must have moved by `step` and
#                              Y and Z must be unchanged, each within `tol` (default 0.2 micrometer, chosen here: a Y
#                              or Z driven to a stale target moves by tens of micrometers). The step also fails when
#                              the panel's button raised an error or logged one: a refused write surfaces under
#                              GLMakie as an exception out of the window's event handling, which GLMakie logs as
#                              "error in renderloop", and the panel logs its own refusals as errors. That path is
#                              read from GLMakie's code and has not been seen in a window.
#   shutdown                   afterwards the stage reads disconnected and its handle is 0.
#   second initialize          `initialize` on the same object takes a handle again and reads a position.
#
# Reads no data files and writes none.

using MicroscopeControl
Base.include(@__MODULE__, joinpath(@__DIR__, "helpers", "report.jl"))
using .HardwareReport

const MCL = MicroscopeControl.HardwareImplementations.MadCityLabs

const SPEC = [
    Arg("step", nothing, "X step in micrometers, above twice tol, to make through the control panel; enables that step"),
    Arg("tol", "0.2", "tolerance on the panel step, micrometers"),
    Arg("edge", "1.0", "how far a reading may lie outside its axis's range, micrometers"),
    Arg("settle", "0.5", "seconds to wait after the person's press before reading"),
]

um(x) = string(round_sig(x, 6), " um")
xyz(p) = "(" * join((string(round_sig(v, 6)) for v in p), ", ") * ")"

"""The `step` an argument may be: above twice `tol`, so a step no larger than the tolerance cannot pass with nothing moved."""
function check_step(step, tol)
    step === nothing || (isfinite(step) && step > 2 * tol) ||
        throw(ArgumentError("step= must be above twice tol= ($(2 * tol) um), got $step"))
    return nothing
end

function check(stage, io::IO, ask; report::Report = Report(io), step = nothing, tol::Real = 0.2, edge::Real = 1.0,
        settle::Real = 0.5, panel = MicroscopeControl.gui)
    check_step(step, tol)
    tap = LogTap()
    with_log_tap(tap) do
        try
            run_steps(stage, report, ask, tap; step, tol, edge, settle, panel)
        finally
            closing!(report; left = "the stage may still be open in this process") do
                cleanup!(report, "shutdown at the end") do
                    stage.connectionstatus && MicroscopeControl.shutdown(stage)
                end
            end
        end
    end
    return passed(report)
end

function run_steps(stage, report, ask, tap; step, tol, edge, settle, panel)
    connected() = stage.connectionstatus ? nothing : NotRun("the stage is not connected")
    fact!(report, "stage", "Mad City Labs Nano-Drive, the first handle the Madlib library offers")
    fact!(report, "Madlib library", "the driver reads no version")
    first_handle = Ref(0)

    step!(report, "initialize") do st
        handle = MicroscopeControl.initialize(stage)
        handle > 0 || fail("initialize returned $handle; expected a handle above zero (the driver logged the reason)")
        stage.connectionstatus || fail("initialize returned handle $handle but the stage reads disconnected")
        first_handle[] = handle
        serial = try
            MCL.getserialnumber(stage)
        catch e
            e isa InterruptException && rethrow()
            nothing
        end
        # A negative return is a Madlib error code, not a serial number.
        fact!(report, "serial number", serial === nothing ? "not reported (the call threw)" :
            serial > 0 ? serial : "not reported (Madlib returned $serial)")
        "handle $handle"
    end

    step!(report, "position as read") do st
        connected() === nothing || return connected()
        p = (stage.real_x, stage.real_y, stage.real_z)
        r = (stage.range_x, stage.range_y, stage.range_z)
        all(isfinite, p) || fail("a position reads $(xyz(p)); expected finite numbers")
        for (axis, v, (lo, hi)) in zip("XYZ", p, r)
            lo - edge <= v <= hi + edge || fail("axis $axis reads $(um(v)), outside its range $(um(lo)) to $(um(hi)) by more than $(um(edge))")
        end
        "X $(um(p[1])), Y $(um(p[2])), Z $(um(p[3]))"
    end

    step!(report, "range") do st
        connected() === nothing || return connected()
        r = (stage.range_x, stage.range_y, stage.range_z)
        all(((lo, hi),) -> isfinite(lo) && isfinite(hi) && hi > 0, r) || fail("the range reads $(r); expected a finite maximum above zero on each axis")
        "X 0 to $(um(r[1][2])), Y 0 to $(um(r[2][2])), Z 0 to $(um(r[3][2]))"
    end

    step!(report, "X step from the panel") do st
        step === nothing && return NotRun("no step given: step=<micrometers>")
        connected() === nothing || return connected()
        before = MicroscopeControl.getposition(stage)
        targets = (stage.targ_x, stage.targ_y, stage.targ_z)
        panel(stage)
        logged = length(tap.records)
        answer = ask("In the stage panel that just opened, type $(step) in the X step box (under \"X Axis Control\") and press Enter, " *
                     "then press the X \">\" button once. Press Enter here when the stage has stopped.")
        answer === nothing && return NotRun("no answer: standard input is closed")
        sleep(settle)
        after = MicroscopeControl.getposition(stage)
        dx, dy, dz = after .- before
        st.details = ["targets before the press $(xyz(targets))" * (any(<(0), targets) ? ", one of them below zero" : "") *
                      "; positions before $(xyz(before)), after $(xyz(after))"]
        raised = [m for (lvl, m) in tap.records[logged+1:end] if lvl >= Base.CoreLogging.Error || occursin("error in renderloop", m)]
        isempty(raised) || fail("the panel's step raised or logged an error: " * join(unique(raised), "; ") *
                                " (X moved $(um(dx)), Y $(um(dy)), Z $(um(dz)))")
        abs(dx - step) <= tol || fail("X moved $(um(dx)); expected $(um(step)) within $(um(tol))")
        max(abs(dy), abs(dz)) <= tol || fail("X moved $(um(dx)) as expected, but Y moved $(um(dy)) and Z moved $(um(dz)); each should stay within $(um(tol))")
        "X moved $(um(dx)) for a step of $(um(step)); Y moved $(um(dy)), Z moved $(um(dz)), each within $(um(tol))"
    end

    step!(report, "shutdown") do st
        connected() === nothing || return connected()
        MicroscopeControl.shutdown(stage)
        (!stage.connectionstatus && stage.id == 0) ||
            fail("after shutdown the stage reads connectionstatus $(stage.connectionstatus), id $(stage.id); expected false and 0")
        "disconnected, handle 0"
    end

    step!(report, "second initialize") do st
        stage.connectionstatus && return NotRun("the stage is still connected")
        first_handle[] > 0 || return NotRun("the first initialize did not take a handle")
        handle = MicroscopeControl.initialize(stage)
        handle > 0 || fail("the second initialize returned $handle; expected a new handle above zero")
        p = (stage.real_x, stage.real_y, stage.real_z)
        all(isfinite, p) || fail("the second initialize left the position at $(xyz(p))")
        "took handle $handle (the first run held $(first_handle[])); position $(xyz(p))"
    end
    return nothing
end

function main(args)
    opts = try
        o = parse_args(args, SPEC)
        check_step(haskey(o, "step") ? number(o, "step") : nothing, number(o, "tol"))
        number(o, "edge"); number(o, "settle")
        o
    catch e
        e isa InterruptException && rethrow()
        println("arguments: ERROR ", oneline(sprint(showerror, e)))
        print(usage_text("mcl_stage", SPEC; summary = "Checks a Mad City Labs Nano-Drive through MCLStage; see the top of the file for every step."))
        return false
    end
    report = Report(stdout)
    try
        check(MCL.MCLStage(), stdout, prompt; report, step = haskey(opts, "step") ? number(opts, "step") : nothing,
            tol = number(opts, "tol"), edge = number(opts, "edge"), settle = number(opts, "settle"))
    catch e
        push!(report.steps, Step("script", :failed, e isa InterruptException ? "interrupted" : "ERROR " * oneline(sprint(showerror, e)), String[]))
        say(report, "script  FAILED  " * report.steps[end].text)
    end
    closing_block(report; script = "mcl_stage", package = MicroscopeControl)
    return passed(report)
end

abspath(PROGRAM_FILE) == @__FILE__() && run_program(main, ARGS)
