# Check a PI C-867 stage controller through PIStage on the computer it is attached to. One line per step: its result,
# or FAILED and what was expected and seen, or NOT RUN and why. The script exits with status 1 if a step failed or the
# arguments were wrong, 0 otherwise. The last block is written for pasting into the instrument archive's BINDING.md
# for the stage (test/hardware/README.md). Ctrl-C ends the running step, shuts the stage down and exits with status 1.
# While the script waits for one of its own moves, Ctrl-C also sends the stage one stop; during the reference move of
# `initialize` it sends none, and that move finishes. Tested on Linux only, not on Windows.
#
#   julia --project=<a MicroscopeControl checkout> test/hardware/pi_stage.jl reference=yes [move=0.2] [tol=0.01]
#
# THIS SCRIPT MOVES THE STAGE IN EVERY RUN, so it runs only with `reference=yes`, which says the travel is clear.
# What it commands: `initialize` connects to the PI C-867 controller the PI GCS2 library finds (with more than one
# attached it names them and connects to none), switches both axes' servos on and runs the reference move of both axes
# (the stage drives to its reference position, which can be most of its travel), waits for the controller and for both
# axes, reads the travel range, the velocity and the position. `initialize` also sets the velocity of both axes to the object's default, `PIStage.velocity` = 1.0 on each
# axis (the controller's length unit per second), and the script does not restore the controller's earlier velocity.
# That happens in every run. With `move=<amount in mm>` (above twice `tol`) it also moves the X axis by that amount
# and back (+X if the amount fits below the X maximum, else -X), starts the same move again, stops it on its way and moves
# back, and sends one target beyond the end of the X travel that the controller must refuse. Nothing else moves: Y stays where the reference move left it. What must be in place:
# the stage's travel is clear, nothing else (PIMikroMove, another Julia) holds the controller, and `move` fits in the
# room left in X on one side. When a wait for the stage to report stopped fails, the script sends one stop
# (`stopmotion`), waits up to 2 s for the stage to report stopped, and commands no further move: the steps that would
# move the stage, the second `initialize` included, report NOT RUN. A stage that still does not report stopped is sent
# one more stop at the end, if it is still connected. When the script ends with a move that the stage never reported
# finished, or when `initialize` failed or was interrupted (it sends no stop), a last line says that the stage may still be moving.
#
# Steps:
#   initialize                  `initialize` returns with the stage connected; the time it took is printed. It covers
#                               the connect, the servo, the reference move, the wait for the controller to report
#                               ready, the wait for both axes to report referenced and the first position read.
#   position after initialize   `getposition` right after equals the position `initialize` read, within `tol`
#                               (default 0.01 mm, chosen here, not from the owed list: well above the encoder noise a
#                               servoed stage shows, far below any move), and the targets (`targ_x`, `targ_y`) equal
#                               that position, so the panel's first step moves only the axis it steps.
#   travel range                the range of each axis is read with the driver call whose status is checked (the
#                               ranges are cleared first, so values `initialize` cached cannot pass) and each minimum
#                               is below its maximum. The two move steps are NOT RUN when it was not read.
#   move X by <amount> and back with `move=`: each reading, once the stage reports it has stopped, is within `tol` of
#                               its target (X) and of the unchanged Y.
#   stop on the way             with `move=`: the same move is commanded and `stopmotion` called at once. The stage then stands
#                               short of the target by more than `tol`, and an arrow of the panel would step from there
#                               (nothing is pressed: the script asks the panel's own function).
#   target beyond travel refused with `move=`: `move` to a target `amount` past the X maximum throws the driver's
#                               "PI_MOV refused" error, both recorded targets are unchanged, and the position read
#                               after is where it was within `tol`.
#   shutdown                    leaves the object disconnected with no device id (-1).
#   second initialize           `initialize` on the same object connects again and reads a position (it runs the
#                               reference move again).
#
# Reads no data files and writes none.

using MicroscopeControl
Base.include(@__MODULE__, joinpath(@__DIR__, "helpers", "report.jl"))
using .HardwareReport

const PI = MicroscopeControl.HardwareImplementations.PI
const StageInterface = MicroscopeControl.HardwareInterfaces.StageInterface

const SPEC = [
    Arg("reference", nothing, "yes: initialize runs the reference move of both axes, and the travel is clear"; required = true),
    Arg("move", nothing, "X move in mm, above twice tol: +X if it fits, else -X; enables the three move steps"),
    Arg("tol", "0.01", "tolerance for positions, mm"),
    Arg("stop_timeout", "30", "seconds to wait for the stage to report it has stopped after a move"),
]

mm(x) = string(round_sig(x, 5), " mm")

# Stop the stage; `moving` is cleared once it reports stopped.
function halt!(stage, moving)
    PI.stopmotion(stage)   # logs a refused stop and returns, so only the stage's own report counts
    PI._waitforstop(stage; timeout = 2.0)
    moving[] = false
end

# Wait for both axes to report stopped (a query only), then read the position into `real_x`, `real_y`.
# When the wait fails, the stage is stopped once and `halted` says why, so nothing moves it again. A Ctrl-C leaves
# `moving` set, and the closing actions send the stop.
function settle_checked!(stage, stop_timeout, halted, moving)
    try
        PI._waitforstop(stage; timeout = stop_timeout)
        moving[] = false
    catch e
        e isa InterruptException && rethrow()
        halted[] = oneline(sprint(showerror, e))
        try
            halt!(stage, moving)
        catch stop_error
            stop_error isa InterruptException && rethrow()
            halted[] *= "; the stop failed too: " * oneline(sprint(showerror, stop_error))
        end
        rethrow()
    end
    MicroscopeControl.getposition(stage)
    return (stage.real_x, stage.real_y)
end

"The `move` an argument may be: above twice `tol`, so a move no larger than the tolerance cannot pass with nothing moved."
function check_move(move, tol)
    move === nothing || (isfinite(move) && move > 2 * tol) ||
        throw(ArgumentError("move= must be above twice tol= ($(2 * tol) mm), got $move"))
    return nothing
end

function check(stage, io::IO, ask; report::Report = Report(io), move = nothing, tol::Real = 0.01, stop_timeout::Real = 30.0)
    check_move(move, tol)
    moving = Ref(false)   # a move was commanded and the stage has not yet reported stopped
    unfinished() = moving[] ? "THE STAGE MAY STILL BE MOVING: look at it before anyone reaches in" : nothing
    tap = LogTap()
    with_log_tap(tap) do
        try
            run_steps(stage, report; move, tol, stop_timeout, moving)
        finally
            closing!(report; unfinished) do
                moving[] && stage.connectionstatus && cleanup!(() -> halt!(stage, moving), report, "stop at the end")
                cleanup!(report, "shutdown at the end") do
                    stage.connectionstatus && MicroscopeControl.shutdown(stage)
                    stage.connectionstatus && error("the stage still reads connected (the driver logged the reason)")
                end
            end
        end
    end
    return passed(report)
end

function run_steps(stage, report; move, tol, stop_timeout, moving)
    halted = Ref{Union{Nothing,String}}(nothing)
    settle!(stage, stop_timeout) = settle_checked!(stage, stop_timeout, halted, moving)
    move!(x, y) = (moving[] = true; MicroscopeControl.move(stage, x, y))
    # `initialize` waits for its reference move. When it throws, a Ctrl-C included, it has closed the connection and sent
    # no stop, and does not say whether the move had begun: `moving` stays set.
    initialize!() = (moving[] = true; MicroscopeControl.initialize(stage); moving[] = false)
    stopped() = halted[] === nothing ? nothing :
        NotRun("the stage did not report stopped earlier ($(halted[])) and was sent a stop; no further move is commanded")
    fact!(report, "controller", "PI C-867, the one the GCS2 library enumerates (the driver reads no model or serial)")
    fact!(report, "GCS2 library", PI.gcs2path * " (the driver reads no version)")
    start = Ref((NaN, NaN))
    connected() = stage.connectionstatus ? nothing : NotRun("the stage is not connected")

    step!(report, "initialize") do st
        t0 = time()
        initialize!()
        dt = time() - t0
        stage.connectionstatus || fail("initialize returned with the stage not connected (the driver logged the reason)")
        start[] = (stage.real_x, stage.real_y)
        fact!(report, "device id", stage.id)
        "connected as device $(stage.id) after $(round_sig(dt)) s (connect, servo, reference move, ready wait, position read); " *
        "position ($(mm(stage.real_x)), $(mm(stage.real_y)))"
    end

    step!(report, "position after initialize") do st
        connected() === nothing || return connected()
        x0, y0 = start[]
        targets = (stage.targ_x, stage.targ_y)
        MicroscopeControl.getposition(stage)
        x1, y1 = stage.real_x, stage.real_y
        max(abs(x1 - x0), abs(y1 - y0)) <= tol ||
            fail("getposition read ($(mm(x1)), $(mm(y1))) right after initialize read ($(mm(x0)), $(mm(y0))); allowed difference $(mm(tol))")
        targets == (x0, y0) || fail("the targets are ($(mm(targets[1])), $(mm(targets[2]))); expected the position initialize read ($(mm(x0)), $(mm(y0)))")
        "getposition ($(mm(x1)), $(mm(y1))) equals the position initialize read within $(mm(tol)); the targets equal it"
    end

    ranged = Ref(false)   # the move steps take their targets from the travel range
    # The X target `move` away from `x0`, on the side where it fits.
    function aim(x0)
        lo, hi = stage.range_x
        x0 + move <= hi && return x0 + move
        x0 - move >= lo && return x0 - move
        fail("a move of $(mm(move)) from $(mm(x0)) does not fit in the X travel $(mm(lo)) to $(mm(hi))")
    end
    step!(report, "travel range") do st
        connected() === nothing || return connected()
        stage.range_x = (NaN, NaN)
        stage.range_y = (NaN, NaN)
        PI.getrange(stage) == 1 || fail("the travel range read failed (GCS error $(PI.PI_GetError(stage.id)))")
        rx, ry = stage.range_x, stage.range_y
        all(isfinite, (rx..., ry...)) && rx[1] < rx[2] && ry[1] < ry[2] ||
            fail("the travel range read X $(rx), Y $(ry); expected finite limits with the minimum below the maximum")
        ranged[] = true
        "X $(mm(rx[1])) to $(mm(rx[2])), Y $(mm(ry[1])) to $(mm(ry[2]))"
    end

    step!(report, "move X and back") do st
        move === nothing && return NotRun("no move given: move=<mm>")
        connected() === nothing || return connected()
        stopped() === nothing || return stopped()
        ranged[] || return NotRun("the travel range was not read")
        x0, y0 = settle!(stage, stop_timeout)
        target = aim(x0)
        move!(target, y0)
        x1, y1 = settle!(stage, stop_timeout)
        move!(x0, y0)
        x2, y2 = settle!(stage, stop_timeout)
        st.details = ["start ($(mm(x0)), $(mm(y0))); at the target ($(mm(x1)), $(mm(y1))) for ($(mm(target)), $(mm(y0))); back ($(mm(x2)), $(mm(y2)))"]
        max(abs(x1 - target), abs(y1 - y0)) <= tol ||
            fail("after the move the stage read ($(mm(x1)), $(mm(y1))); expected ($(mm(target)), $(mm(y0))) within $(mm(tol))")
        max(abs(x2 - x0), abs(y2 - y0)) <= tol ||
            fail("after the move back the stage read ($(mm(x2)), $(mm(y2))); expected ($(mm(x0)), $(mm(y0))) within $(mm(tol))")
        "X moved $(mm(target - x0)) and back; both readings within $(mm(tol)) of their targets"
    end

    step!(report, "stop on the way") do st
        move === nothing && return NotRun("no move given: move=<mm>")
        connected() === nothing || return connected()
        stopped() === nothing || return stopped()
        ranged[] || return NotRun("the travel range was not read")
        x0, y0 = settle!(stage, stop_timeout)
        target = aim(x0)
        move!(target, y0)
        MicroscopeControl.stopmotion(stage)
        x1, y1 = settle!(stage, stop_timeout)
        from = StageInterface._step_from(stage, 2)
        move!(x0, y0)
        settle!(stage, stop_timeout)
        abs(x1 - target) > tol || fail("the stage read X $(mm(x1)), its target, although it was stopped right after the command")
        max(abs(from[1] - x1), abs(from[2] - y1)) <= tol ||
            fail("a panel arrow would step from $(mm.(from)); expected ($(mm(x1)), $(mm(y1))), where the stage stands, within $(mm(tol))")
        "stopped at X $(mm(x1)) on the way to $(mm(target)); a panel arrow would step from there"
    end

    step!(report, "target beyond travel refused") do st
        move === nothing && return NotRun("no move given: move=<mm>")
        connected() === nothing || return connected()
        stopped() === nothing || return stopped()
        ranged[] || return NotRun("the travel range was not read")
        x0, y0 = settle!(stage, stop_timeout)
        beyond = stage.range_x[2] + move
        recorded = (stage.targ_x, stage.targ_y)
        msg = try
            move!(beyond, y0)
            nothing
        catch e
            e isa InterruptException && rethrow()
            sprint(showerror, e)
        end
        code = try
            PI.PI_GetError(stage.id)
        catch e
            e isa InterruptException && rethrow()
            "unknown"
        end
        if msg === nothing
            # The controller took it: bring the stage back before reporting.
            try
                settle!(stage, stop_timeout)
                move!(x0, y0)
                settle!(stage, stop_timeout)
            catch e
                e isa InterruptException && rethrow()
            end
            fail("move to $(mm(beyond)), past the X maximum $(mm(stage.range_x[2])), did not throw; the controller accepted it")
        end
        occursin("PI_MOV refused", msg) || fail("move threw something other than the refusal: " * oneline(msg))
        (stage.targ_x, stage.targ_y) == recorded ||
            fail("the refused move changed the recorded targets to ($(mm(stage.targ_x)), $(mm(stage.targ_y))) from ($(mm(recorded[1])), $(mm(recorded[2])))")
        x1, y1 = settle!(stage, stop_timeout)
        max(abs(x1 - x0), abs(y1 - y0)) <= tol ||
            fail("the stage moved: it read ($(mm(x0)), $(mm(y0))) before and ($(mm(x1)), $(mm(y1))) after the refused move")
        "move to $(mm(beyond)) was refused (GCS error code $code); the target is unchanged and the stage stayed at ($(mm(x1)), $(mm(y1)))"
    end

    step!(report, "shutdown") do st
        connected() === nothing || return connected()
        MicroscopeControl.shutdown(stage)
        (!stage.connectionstatus && stage.id == -1) ||
            fail("after shutdown the stage reads connectionstatus $(stage.connectionstatus), id $(stage.id); expected false and -1")
        "disconnected, device id -1"
    end

    step!(report, "second initialize") do st
        stage.connectionstatus && return NotRun("the stage is still connected")
        isnan(start[][1]) && return NotRun("the first initialize did not connect")
        stopped() === nothing || return stopped()
        t0 = time()
        initialize!()
        dt = time() - t0
        stage.connectionstatus || fail("the second initialize returned with the stage not connected (the driver logged the reason)")
        isfinite(stage.real_x) && isfinite(stage.real_y) || fail("the second initialize left the position at ($(stage.real_x), $(stage.real_y))")
        "connected as device $(stage.id) after $(round_sig(dt)) s; position ($(mm(stage.real_x)), $(mm(stage.real_y)))"
    end
    return nothing
end

function main(args)
    opts = try
        o = parse_args(args, SPEC)
        o["reference"] == "yes" || throw(ArgumentError("reference= must be yes: every run drives both axes to their reference position"))
        check_move(haskey(o, "move") ? number(o, "move") : nothing, number(o, "tol"))
        number(o, "stop_timeout")
        o
    catch e
        e isa InterruptException && rethrow()
        println("arguments: ERROR ", oneline(sprint(showerror, e)))
        print(usage_text("pi_stage", SPEC; summary = "Checks a PI C-867 stage through PIStage and MOVES THE STAGE; see the top of the file for every step."))
        return false
    end
    report = Report(stdout)
    try
        check(PI.PIStage(), stdout, prompt; report, move = haskey(opts, "move") ? number(opts, "move") : nothing,
            tol = number(opts, "tol"), stop_timeout = number(opts, "stop_timeout"))
    catch e
        push!(report.steps, Step("script", :failed, e isa InterruptException ? "interrupted" : "ERROR " * oneline(sprint(showerror, e)), String[]))
        say(report, "script  FAILED  " * report.steps[end].text)
    end
    closing_block(report; script = "pi_stage", package = MicroscopeControl)
    return passed(report)
end

abspath(PROGRAM_FILE) == @__FILE__() && run_program(main, ARGS)
