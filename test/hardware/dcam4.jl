# Check a Hamamatsu camera (DCAM4Camera) on the computer it is attached to. One line per step: its result, or FAILED
# and what was expected and seen, or NOT RUN and why. The script exits with status 1 if a step failed or the arguments
# were wrong, 0 otherwise. The last block is written for pasting into the instrument archive's BINDING.md for the
# camera's model (test/hardware/README.md). Ctrl-C ends the running step, shuts the camera down and exits with status 1
# (tested on Linux only, not on Windows).
#
#   julia --project=<a MicroscopeControl checkout> [-t 2] test/hardware/dcam4.jl [camera=0] [second=1] \
#       [roi=x,y,w,h] [readout=<seconds>] [long_exposure=6]
#
# What it commands: it opens camera `camera` (the 0-based DCAM device index) and takes frames at the full sensor (the
# image size the camera reported when it was opened), at one rectangular region of interest, and at a few narrow
# regions. It sets the exposure to 12.5, 100 and 250 ms, and for the forced-timeout step it switches the camera's
# trigger source to external and back to internal. It moves no stage and turns on no light. The camera is left at the
# last region and exposure a step set, and shut down. What must be in place: no other program holds the camera or the
# DCAM library; the camera views a static scene with some texture (the padded-row step compares frames of that scene,
# and reports NOT RUN when the scene has too little structure); the external trigger input carries no signal. Memory:
# the 100-frame sequence at the full sensor needs about 1 GB for the camera's buffer and about 1 GB for the array it
# returns at 2304 x 2304 pixels. Every argument is read before a camera is opened.
#
# After each acquisition made at a requested exposure the script compares the exposure the camera accepted (the driver
# stores it in `camera.exposure_time`) with the request, and fails with both numbers when they differ by more than
# `exposure_tol` (default 0.05, a fraction, chosen here).
#
# Steps (the first four are first, because the owed check is about the first captures of a session):
#   capture, 100 ms and 12.5 ms   `captures` (default 20, at least 1) calls of `capture` at each exposure; every call
#                                 returns a frame of the region's size.
#   forced timeout                the device handle is saved, the trigger source is set external and `capture` is
#                                 called with no trigger. It must throw the timeout error within the driver's own
#                                 limit, 2 x (exposure + readout) + 1 s, plus `timeout_slack` seconds (default 1; the
#                                 limit is "about").
#   readout in the error          with `readout=<seconds>` (from the camera's manual or the owed list for that camera),
#                                 the readout time the error names is within `readout_tol` (default 0.1, a fraction,
#                                 chosen here: the owed check says only "close to") of that number. Without it the
#                                 step is NOT RUN and its reason carries the readout the error named.
#   capture after the timeout     with the trigger source back at internal, the next `capture` returns a frame on the
#                                 device handle saved before the timeout, with no reconnect.
#   during live                   `capture` throws "Stop the live view or sequence first"; `getdata` returns a frame;
#                                 one more `getlastframe` still returns a frame, so the live view is running.
#   sequence of 100 frames        `sequence` of 100 frames at 12.5 ms, then `getdata` returns a stack of the region's
#                                 height and width and 100 frames.
#   reader thread across switches needs two threads (`julia -t 2`); another thread loops `getlastframe` while this one
#                                 calls `abort`, `live`, `sequence` and `capture` in turn, each made while the reader
#                                 is inside a frame wait. Passes when no call throws, the reader thread ends, each
#                                 switch ended the wait it met (the `getlastframe` under way when the switch began
#                                 returned `nothing` within 0.5 s; its own timeout is over 1 s), and a `getlastframe`
#                                 begun after `live`, and after `sequence`, returned a frame within 2 s. The reader can
#                                 be between two waits, or miss the frames of a short sequence, so each switch is made
#                                 up to three times; the attempts and the time to the first frame print under the line.
#   frame time, <region>, <exposure>   for the full sensor and the region, at each of `exposures`: a 20-frame
#                                 `sequence`, timed until it ends, from before the call, so the start-up of the
#                                 sequence is in the time. Passes when all 20 frames come back at the region's height
#                                 and width and the time per frame is not below the exposure. The numbers print beside
#                                 exposure plus readout, to be compared by hand with an earlier release.
#   padded rows                   the first of `padwidths` for which the camera reports more row bytes than its pixels
#                                 need (bytes per pixel from the pixel type it reports) is captured as a 64-row
#                                 region, and the same region is cut from a full frame. The region frame must have the
#                                 region's size, and its mean absolute difference from the full-frame region must be
#                                 at most twice the mean absolute difference between two full frames (the scene's
#                                 noise). NOT RUN when no width pads the rows, or when the scene's structure (the mean
#                                 absolute difference between neighboring pixels) is not more than four times that
#                                 noise, since a sheared frame could not be told from a good one.
#   long exposure, no stall       with `long_exposure=<seconds>` (5 to 7) and `-t 2` on Julia 1.12 or later: the
#                                 camera runs live at that exposure while this thread waits for frames and two
#                                 other threads, which wait the way the driver's trace heartbeat does (a GC-safe
#                                 sleep, because Julia's `sleep` is silent while thread 1 sits in a DCAM wait), tick
#                                 every 100 ms and allocate and collect garbage. No gap between ticks may exceed
#                                 `stall_limit` (default 1 s: the owed check is about stalls of several seconds) over
#                                 `stall_seconds` (default the larger of 10 s and three exposures), and at least one
#                                 frame must have come in that time.
#   two cameras                   with `second=<index>`: both cameras are open in this process; the second runs live,
#                                 the first is shut down, and the second must keep delivering frames; then the
#                                 second is shut down. It runs after every other step that uses the first camera,
#                                 which it shuts down; only the log step follows.
#   no readout warning            the driver logged no "did not report its readout time" warning during the run.
#
# Reads no data files and writes none.

using MicroscopeControl
Base.include(@__MODULE__, joinpath(@__DIR__, "helpers", "report.jl"))
using .HardwareReport

const DC = MicroscopeControl.HardwareImplementations.DCAM4
const CameraROI = MicroscopeControl.HardwareInterfaces.CameraInterface.CameraROI

const SPEC = [
    Arg("camera", "0", "0-based DCAM index of the camera to check"),
    Arg("second", nothing, "0-based DCAM index of a second camera, for the two-camera step"),
    Arg("roi", nothing, "region x,y,w,h in sensor pixels, multiples of 4, 0-based (default: a centered band)"),
    Arg("readout", nothing, "the camera's readout time in seconds, from its manual, for the readout-in-the-error step"),
    Arg("exposures", "0.0125,0.1,0.25", "exposures in seconds for the frame-time step"),
    Arg("captures", "20", "calls of capture per exposure in the first step, at least 1"),
    Arg("padwidths", "36,68,100,132,196,260,516,1028", "region widths to try for the padded-row step, pixels"),
    Arg("long_exposure", nothing, "seconds (5 to 7), for the no-stall step"),
    Arg("stall_limit", "1.0", "longest allowed gap between ticks in the no-stall step, seconds"),
    Arg("stall_seconds", nothing, "how long the no-stall step runs, seconds (default max(10, 3 x long_exposure))"),
    Arg("timeout_slack", "1.0", "seconds allowed over the driver's own timeout in the forced-timeout step"),
    Arg("readout_tol", "0.1", "allowed relative difference between the readout in the error and `readout`"),
    Arg("exposure_tol", "0.05", "allowed relative difference between a requested exposure and the one the camera accepted"),
]

# 4*fld(x, 4): the nearest multiple of 4 at or below x (the ORCA takes region positions and sizes in multiples of 4).
down4(x) = 4 * fld(Int(floor(x)), 4)
fresh_roi(x, y, w, h) = CameraROI(x, y, w, h)   # never share a ROI with the camera: `setroi!` writes into `camera.roi`

function default_band(sw, sh)
    w = max(4, down4(sw / 2))
    h = max(4, down4(sh / 8))
    return (down4((sw - w) / 2), down4((sh - h) / 2), w, h)
end

ms(x) = string(round_sig(1000 * x, 4), " ms")

"Every option of `check` from the parsed arguments; an `ArgumentError` for one that cannot be used. Nothing is opened."
function parse_options(opts)
    captures = Int(number(opts, "captures"))
    captures >= 1 || throw(ArgumentError("captures= must be at least 1"))
    return (
        roi = haskey(opts, "roi") ? numbers(opts, "roi") : nothing,
        readout = haskey(opts, "readout") ? number(opts, "readout") : nothing,
        exposures = numbers(opts, "exposures"), captures,
        padwidths = Int.(numbers(opts, "padwidths")),
        long_exposure = haskey(opts, "long_exposure") ? number(opts, "long_exposure") : nothing,
        stall_limit = number(opts, "stall_limit"),
        stall_seconds = haskey(opts, "stall_seconds") ? number(opts, "stall_seconds") : nothing,
        timeout_slack = number(opts, "timeout_slack"), readout_tol = number(opts, "readout_tol"),
        exposure_tol = number(opts, "exposure_tol"),
    )
end

# The camera's text for what it is, as the driver reads it, for the closing block.
function device_facts!(report, camera)
    for (name, id) in (("camera model", DC.DCAM_IDSTR_MODEL), ("camera id (serial)", DC.DCAM_IDSTR_CAMERAID),
            ("camera firmware", DC.DCAM_IDSTR_CAMERAVERSION), ("DCAM driver", DC.DCAM_IDSTR_DRIVERVERSION),
            ("DCAM API", DC.DCAM_IDSTR_DCAMAPIVERSION))
        value = try
            err, text = DC.dcamdev_getstring(camera.camera_handle, id)
            DC.is_failed(err) ? "not reported ($err)" : text
        catch e
            e isa InterruptException && rethrow()
            "not reported (" * oneline(sprint(showerror, e)) * ")"
        end
        fact!(report, name, value)
    end
end

# `capture` once; the frame, or a failure that says what came back instead.
function one_frame(camera, what)
    f = MicroscopeControl.capture(camera)
    f === nothing && fail("$what returned no frame (last_error $(camera.last_error))")
    return f
end

# After an acquisition made at `requested` seconds: the camera must have kept that exposure, within `tol`.
function check_exposure(camera, requested, tol)
    got = camera.exposure_time
    isfinite(got) && abs(got - requested) <= tol * requested ||
        fail("the camera accepted an exposure of $(ms(got)) for the requested $(ms(requested)); allowed difference $(round_sig(100 * tol)) %")
    return nothing
end

function check(camera, io::IO, ask; report::Report = Report(io), second = nothing, roi = nothing, readout = nothing,
        exposures = (0.0125, 0.1, 0.25), captures::Integer = 20,
        padwidths = (36, 68, 100, 132, 196, 260, 516, 1028), long_exposure = nothing, stall_limit::Real = 1.0,
        stall_seconds = nothing, timeout_slack::Real = 1.0, readout_tol::Real = 0.1, exposure_tol::Real = 0.05,
        nthreads::Integer = Threads.nthreads(), julia_version::VersionNumber = VERSION)
    captures >= 1 || throw(ArgumentError("captures must be at least 1"))
    tap = LogTap()
    with_log_tap(tap) do
        try
            run_steps(camera, report, tap; second, roi, readout, exposures, captures, padwidths, long_exposure,
                stall_limit, stall_seconds, timeout_slack, readout_tol, exposure_tol, nthreads, julia_version)
        finally
            # Each camera is shut down in its own try, and a failure is a failed step.
            closing!(report) do
                cleanup!(() -> MicroscopeControl.shutdown(camera), report, "shutdown of the camera")
                second === nothing || cleanup!(() -> MicroscopeControl.shutdown(second), report, "shutdown of the second camera")
            end
        end
    end
    return passed(report)
end

function run_steps(camera, report, tap; second, roi, readout, exposures, captures, padwidths, long_exposure, stall_limit,
        stall_seconds, timeout_slack, readout_tol, exposure_tol, nthreads, julia_version)
    sw, sh = camera.camera_format.x_pixels, camera.camera_format.y_pixels
    band = roi === nothing ? default_band(sw, sh) : Tuple(Int.(roi))
    full!() = (camera.roi = fresh_roi(0, 0, sw, sh); camera.roi)
    device_facts!(report, camera)

    # ---- the first captures of the session
    full!()
    for (exposure, label) in ((0.1, "capture, 100 ms"), (0.0125, "capture, 12.5 ms"))
        step!(report, label) do st
            camera.exposure_time = exposure
            t0 = time()
            for i in 1:captures
                f = one_frame(camera, "capture call $i of $captures")
                size(f) == (sh, sw) || fail("capture call $i returned a frame of $(size(f)) pixels; expected ($sh, $sw)")
                check_exposure(camera, exposure, exposure_tol)
            end
            "$captures of $captures calls returned a $(sh) x $(sw) frame; $(ms((time() - t0) / captures)) per call"
        end
    end

    # ---- a forced timeout, and the camera afterwards
    timeout_msg = Ref{Any}(nothing)
    handle_before = Ref{Any}(nothing)
    step!(report, "forced timeout (external trigger)") do st
        camera.exposure_time = 0.1
        full!()
        handle_before[] = camera.camera_handle
        try
            res = DC.setvalue(camera, DC.DCAM_IDPROP_TRIGGERSOURCE, 2.0)
            res === nothing && fail("the camera did not accept a change of its trigger source (the property is not writable)")
            DC.is_failed(res[1]) && fail("setting the trigger source to external failed with $(res[1])")
            err, src = DC.dcamprop_getvalue(camera.camera_handle, Int32(DC.DCAM_IDPROP_TRIGGERSOURCE))
            src == 2 || fail("the trigger source reads $src after it was set to external (2)")
            t0 = time()
            msg = try
                MicroscopeControl.capture(camera)
                nothing
            catch e
                e isa InterruptException && rethrow()
                sprint(showerror, e)
            end
            dt = time() - t0
            msg === nothing && fail("capture returned although no trigger was sent; it should throw the timeout error")
            occursin("timed out", msg) || fail("capture threw something other than the timeout error: " * oneline(msg))
            check_exposure(camera, 0.1, exposure_tol)
            limit = 2 * (camera.exposure_time + camera.readout_s) + 1
            dt <= limit + timeout_slack || fail("the timeout error came after $(round_sig(dt)) s; expected within " *
                "$(round_sig(limit)) s (2 x (exposure + readout) + 1) plus $(timeout_slack) s")
            timeout_msg[] = msg
            "capture threw the timeout error after $(round_sig(dt)) s; the limit is $(round_sig(limit)) s, plus $(timeout_slack) s allowed"
        finally
            try
                DC.setvalue(camera, DC.DCAM_IDPROP_TRIGGERSOURCE, 1.0)   # internal, whatever happened
            catch e
                e isa InterruptException && rethrow()
            end
        end
    end
    step!(report, "trigger source back to internal") do st
        err, src = DC.dcamprop_getvalue(camera.camera_handle, Int32(DC.DCAM_IDPROP_TRIGGERSOURCE))
        src == 1 || fail("the trigger source reads $src; expected internal (1)")
        "reads internal (1)"
    end
    step!(report, "readout named in the error") do st
        msg = timeout_msg[]
        msg === nothing && return NotRun("the forced timeout did not produce an error to read")
        m = match(r"readout ([0-9.eE+-]+) s", msg)
        m === nothing && fail("the timeout error does not name a readout time: " * oneline(msg))
        named = parse(Float64, m.captures[1])
        readout === nothing &&
            return NotRun("no readout given (readout=<seconds>, from the camera's manual); the error named $(ms(named))")
        abs(named - readout) <= readout_tol * readout ||
            fail("the error names a readout of $(ms(named)); the number given is $(ms(readout)); allowed difference $(round_sig(100 * readout_tol)) %")
        "the error names $(ms(named)); the number given is $(ms(readout))"
    end
    step!(report, "capture after the timeout") do st
        handle_before[] === nothing && return NotRun("the forced timeout step did not start")
        f = one_frame(camera, "capture after the timeout")
        camera.camera_handle == handle_before[] || fail("the camera's device handle changed during the timeout and the capture after it")
        size(f) == (sh, sw) || fail("the frame has $(size(f)) pixels; expected ($sh, $sw)")
        "returned a $(sh) x $(sw) frame on the device handle saved before the timeout"
    end

    # ---- during live
    step!(report, "during live: capture, getdata, still running") do st
        camera.exposure_time = 0.0125
        full!()
        MicroscopeControl.live(camera)
        try
            frame0 = MicroscopeControl.getlastframe(camera)
            frame0 === nothing && fail("getlastframe returned no frame after live was started")
            check_exposure(camera, 0.0125, exposure_tol)
            msg = try
                MicroscopeControl.capture(camera)
                nothing
            catch e
                e isa InterruptException && rethrow()
                sprint(showerror, e)
            end
            msg === nothing && fail("capture returned during a live view; it should throw")
            occursin("Stop the live view or sequence first", msg) ||
                fail("capture threw something other than the refusal: " * oneline(msg))
            data = MicroscopeControl.getdata(camera)
            data === nothing && fail("getdata returned no frame during the live view (last_error $(camera.last_error))")
            again = MicroscopeControl.getlastframe(camera)
            again === nothing && fail("getlastframe returned no frame after the refused capture and getdata; the live view is not running")
            "capture refused, getdata returned a $(join(size(data), " x ")) frame, and getlastframe still returns frames"
        finally
            MicroscopeControl.abort(camera)
        end
    end

    # ---- a sequence
    step!(report, "sequence of 100 frames at 12.5 ms") do st
        camera.exposure_time = 0.0125
        full!()
        t0 = time()
        MicroscopeControl.sequence(camera, 100)
        data = MicroscopeControl.getdata(camera)
        dt = time() - t0
        data === nothing && fail("getdata returned nothing (last_error $(camera.last_error))")
        size(data) == (sh, sw, 100) || fail("getdata returned an array of size $(size(data)); expected ($sh, $sw, 100)")
        check_exposure(camera, 0.0125, exposure_tol)
        "getdata returned all 100 frames of $(size(data, 1)) x $(size(data, 2)) pixels in $(round_sig(dt)) s"
    end

    # ---- a reader thread across switches
    step!(report, "reader thread across switches") do st
        nthreads >= 2 || return NotRun("needs two threads; run with julia -t 2 (this process has $nthreads)")
        reader_switches(camera, st; sw, sh, exposure_tol)
    end

    # ---- frame time
    for (label, region) in (("full sensor", (0, 0, sw, sh)), ("region $(band[3]) x $(band[4])", band))
        for exposure in exposures
            step!(report, "frame time, $label, $(ms(exposure))") do st
                camera.roi = fresh_roi(region...)
                camera.exposure_time = exposure
                n = 20
                t0 = time()
                MicroscopeControl.sequence(camera, n)
                limit = n * 2 * (exposure + 1.0) + 5
                while camera.is_running && time() - t0 < limit
                    sleep(0.002)
                end
                dt = time() - t0
                data = MicroscopeControl.getdata(camera)
                data === nothing && fail("getdata returned nothing (last_error $(camera.last_error))")
                size(data) == (region[4], region[3], n) ||
                    fail("getdata returned an array of size $(size(data)); expected ($(region[4]), $(region[3]), $n)")
                check_exposure(camera, exposure, exposure_tol)
                readout_s = camera.readout_s
                per = dt / n
                st.details = ["exposure $(ms(camera.exposure_time)) + readout $(ms(readout_s)) = $(ms(camera.exposure_time + readout_s)); " *
                              "measured $(ms(per)) per frame over $n frames, the start-up of the sequence included"]
                per >= camera.exposure_time ||
                    fail("measured $(ms(per)) per frame; a frame cannot take less than its exposure, $(ms(camera.exposure_time))")
                "$(ms(per)) per frame; exposure + readout $(ms(camera.exposure_time + readout_s)); not below the exposure"
            end
        end
    end

    # ---- padded rows
    step!(report, "padded rows: size and content") do st
        camera.exposure_time = 0.0125
        h = 64
        found = nothing
        refused = String[]
        for w in padwidths
            w = Int(w)
            x0, y0 = down4((sw - w) / 2), down4((sh - h) / 2)
            try
                camera.roi = fresh_roi(x0, y0, w, h)
                DC.setroi!(camera)
            catch e
                e isa InterruptException && rethrow()
                push!(refused, "$w refused")
                continue
            end
            err, rowbytes = DC.dcamprop_getvalue(camera.camera_handle, Int32(DC.DCAM_IDPROP_IMAGE_ROWBYTES))
            DC.is_failed(err) && fail("the row bytes of the $w x $h region could not be read ($err)")
            err, ptype = DC.dcamprop_getvalue(camera.camera_handle, Int32(DC.DCAM_IDPROP_IMAGE_PIXELTYPE))
            DC.is_failed(err) && fail("the pixel type of the $w x $h region could not be read ($err)")
            bpp = Int(ptype) == Int(Int32(DC.DCAM_PIXELTYPE_MONO16)) ? 2 :
                  Int(ptype) == Int(Int32(DC.DCAM_PIXELTYPE_MONO8)) ? 1 :
                  fail("the camera reports pixel type $(Int(ptype)), which the driver does not read (MONO8 or MONO16 only)")
            if rowbytes > bpp * w
                found = (x0, y0, w, rowbytes, bpp)
                break
            end
        end
        found === nothing && return NotRun("no width tried makes the camera pad its rows (row bytes = pixel bytes" *
            (isempty(refused) ? "" : "; " * join(refused, ", ")) * ")")
        x0, y0, w, rowbytes, bpp = found
        camera.roi = fresh_roi(x0, y0, w, h)
        f = one_frame(camera, "capture of the padded region")
        check_exposure(camera, 0.0125, exposure_tol)
        size(f) == (h, w) || fail("the frame of the region $w x $h (row bytes $(Int(rowbytes)), unpadded $(bpp * w)) has $(size(f)) pixels; expected ($h, $w)")
        full!()
        a = one_frame(camera, "first full frame")
        b = one_frame(camera, "second full frame")
        ra = Float64.(a[y0+1:y0+h, x0+1:x0+w])
        rb = Float64.(b[y0+1:y0+h, x0+1:x0+w])
        d_noise = sum(abs, ra .- rb) / length(ra)
        d_roi = sum(abs, Float64.(f) .- ra) / length(ra)
        structure = sum(abs, ra[:, 2:end] .- ra[:, 1:end-1]) / (h * (w - 1))
        st.details = ["region $w x $h at ($x0, $y0), row bytes $(Int(rowbytes)) for $(bpp * w) bytes of pixels; mean absolute difference: " *
                      "region from full frame $(round_sig(d_roi)) counts, two full frames $(round_sig(d_noise)) counts, neighboring pixels $(round_sig(structure)) counts"]
        structure > 4 * d_noise ||
            return NotRun("the scene has too little structure: neighboring pixels differ by $(round_sig(structure)) counts, " *
                          "the noise is $(round_sig(d_noise)) counts, so a sheared frame could not be told from a good one")
        d_roi <= 2 * d_noise || fail("the region frame differs from the same region of a full frame by $(round_sig(d_roi)) counts; " *
            "two full frames differ by $(round_sig(d_noise)); expected at most twice that")
        "region $w x $h (row bytes $(Int(rowbytes))): the frame has the region's size and differs from the full-frame region by " *
        "$(round_sig(d_roi)) counts (two full frames differ by $(round_sig(d_noise)))"
    end

    # ---- a long exposure under garbage-collection load
    step!(report, "long exposure, no stall") do st
        long_exposure === nothing && return NotRun("no long exposure given: long_exposure=<seconds>")
        nthreads >= 2 || return NotRun("needs two threads; run with julia -t 2 (this process has $nthreads)")
        julia_version >= v"1.12" || return NotRun("the frame wait is gc_safe on Julia 1.12 and later; this is Julia $julia_version")
        seconds = stall_seconds === nothing ? max(10.0, 3 * long_exposure) : Float64(stall_seconds)
        gap, frames = long_exposure_gap(camera, long_exposure, seconds, sw, sh)
        check_exposure(camera, Float64(long_exposure), exposure_tol)
        frames > 0 || fail("no frame came in $(round_sig(seconds)) s of live view at an exposure of $(long_exposure) s; the longest gap between ticks was $(round_sig(gap)) s")
        gap <= stall_limit || fail("a reader thread stalled for $(round_sig(gap)) s during a $(long_exposure) s exposure; the limit is $(stall_limit) s")
        "the longest gap between ticks was $(round_sig(gap)) s in $(round_sig(seconds)) s with a $(long_exposure) s exposure ($frames frames came in); limit $(stall_limit) s"
    end

    # ---- two cameras: after every other step that uses the first camera, which it shuts down
    step!(report, "two cameras in one process") do st
        second === nothing && return NotRun("no second camera given: second=<index>")
        second.exposure_time = 0.0125
        second.roi = fresh_roi(0, 0, second.camera_format.x_pixels, second.camera_format.y_pixels)
        MicroscopeControl.live(second)
        before = 0
        for _ in 1:5
            MicroscopeControl.getlastframe(second) === nothing || (before += 1)
        end
        check_exposure(second, 0.0125, exposure_tol)
        before == 5 || fail("the second camera delivered $before of 5 frames before the first was shut down")
        MicroscopeControl.shutdown(camera)
        after = 0
        for _ in 1:5
            MicroscopeControl.getlastframe(second) === nothing || (after += 1)
        end
        after == 5 || fail("the second camera delivered $after of 5 frames after the first was shut down")
        running = second.is_running
        MicroscopeControl.shutdown(second)
        running || fail("the second camera's live view stopped when the first was shut down")
        "the second camera delivered 5 of 5 frames before and 5 of 5 after the first shutdown, then shut down"
    end

    # ---- the log
    step!(report, "no readout warning") do st
        hits = [m for (lvl, m) in tap.records if occursin("did not report its readout time", m)]
        isempty(hits) || fail("the driver warned $(length(hits)) times that the camera did not report its readout time: " * first(hits))
        "the driver logged no readout-time warning in this run"
    end
    return nothing
end

# A reader thread loops `getlastframe` while this thread switches the camera through abort, live, sequence and capture.
function reader_switches(camera, st; sw, sh, exposure_tol)
    camera.exposure_time = 0.0125
    camera.roi = fresh_roi(0, 0, sw, sh)
    calls = NamedTuple{(:began, :ended, :frame),Tuple{Float64,Float64,Bool}}[]   # the reader's, `frame`: it returned one
    calls_lock = ReentrantLock()
    which(f) = lock(() -> filter(f, calls), calls_lock)
    reader_error = Ref{Any}(nothing)
    stop = Threads.Atomic{Bool}(false)
    reader = nothing
    errors = String[]
    switches = NamedTuple{(:name, :woke, :attempts, :first_frame),Tuple{String,Bool,Int,Float64}}[]
    # Make a switch while the reader is inside a frame wait, and see from the reader's own calls what it did: it ended the
    # wait it met when the call under way as it began returned `nothing` within 0.5 s. (The driver repeats its abort every
    # 50 ms, and a wait times out by itself only after more than 1 s. Calls begun during the switch return `nothing` at
    # once and say nothing about the wait.) A frame is the new capture's when its call began after the switch returned.
    # The reader may be between two waits, or be held up for as long as a short sequence lasts, so a switch that did not
    # show what is asked of it is made again, up to three times.
    function switch!(name, f; gives_frames = false)
        woke, first_frame, attempts = false, Inf, 0
        while attempts < 3 && !(woke && (!gives_frames || isfinite(first_frame)))
            attempts += 1
            inside = timedwait(() -> !isempty(camera.waits), 2.0; pollint = 0.001) === :ok
            t0 = time()
            try
                f()
            catch e
                e isa InterruptException && rethrow()
                push!(errors, "$name: " * oneline(sprint(showerror, e)))
                break
            end
            t_made = time()
            sleep(0.2)
            woke |= inside && !isempty(which(c -> c.began < t0 < c.ended < t0 + 0.5 && !c.frame))
            new_frames() = which(c -> c.began > t_made && c.frame)
            gives_frames && timedwait(() -> !isempty(new_frames()), 1.8; pollint = 0.01) === :ok &&
                (first_frame = first(new_frames()).ended - t_made)
        end
        push!(switches, (; name, woke, attempts, first_frame))
    end
    try
        MicroscopeControl.live(camera)
        reader = Threads.@spawn begin
            try
                while !stop[]
                    began = time()
                    f = MicroscopeControl.getlastframe(camera)
                    call = (; began, ended = time(), frame = f !== nothing)
                    lock(() -> push!(calls, call), calls_lock)
                    yield()
                end
            catch e
                reader_error[] = e
            end
        end
        sleep(0.3)
        switch!("abort", () -> MicroscopeControl.abort(camera))
        switch!("live", () -> MicroscopeControl.live(camera); gives_frames = true)
        switch!("sequence", () -> MicroscopeControl.sequence(camera, 10); gives_frames = true)
        timedwait(() -> !camera.is_running, 30.0; pollint = 0.01)   # `capture` refuses while the sequence runs
        switch!("capture", () -> MicroscopeControl.capture(camera))
    finally
        stop[] = true
        try
            MicroscopeControl.abort(camera)
        catch e
            e isa InterruptException && rethrow()
        end
        reader === nothing || timedwait(() -> istaskdone(reader), 30.0) === :ok ||
            push!(errors, "the reader thread did not end within 30 s of the last abort")
    end
    reader_error[] === nothing || push!(errors, "the reader threw: " * oneline(sprint(showerror, reader_error[])))
    isempty(errors) || fail(join(errors, "; "))
    check_exposure(camera, 0.0125, exposure_tol)
    frames = length(which(c -> c.frame))
    st.details = ["switches that ended the reader's wait: " *
                  join(("$(s.name) $(s.woke ? "yes" : "no") ($(s.attempts) attempt$(s.attempts == 1 ? "" : "s"))" for s in switches), ", ") *
                  "; first frame: " * join(("$(isfinite(s.first_frame) ? ms(s.first_frame) : "none") after $(s.name)" for s in switches if s.name in ("live", "sequence")), ", ") *
                  "; $frames frames in all"]
    silent = [s.name for s in switches if !s.woke]
    mute = [s.name for s in switches if s.name in ("live", "sequence") && !isfinite(s.first_frame)]
    problems = String[]
    isempty(silent) || push!(problems, "no try ended the reader's frame wait: " * join(silent, ", "))
    isempty(mute) || push!(problems, "the reader returned no frame within 2 s after: " * join(mute, ", "))
    isempty(problems) || fail(join(problems, "; "))
    "no call threw; abort, live, sequence and capture each ended the reader's frame wait; frames came after live and sequence ($frames frames in all)"
end

# The longest gap between ticks of a ticker on another thread, and the frames that came in, while this thread waits for
# frames of a long exposure and a third thread allocates and collects garbage. Both workers wait the way the driver's
# trace heartbeat does: Julia's `sleep` runs from the event loop of thread 1, which is silent while thread 1 sits
# inside a DCAM wait, so a ticker built on `sleep` would show a stall on a healthy camera.
function long_exposure_gap(camera, long_exposure, seconds, sw, sh)
    stop = Threads.Atomic{Bool}(false)
    gaps = Float64[]
    frames = 0
    ticker = loader = nothing
    try
        camera.roi = fresh_roi(0, 0, sw, sh)
        camera.exposure_time = Float64(long_exposure)
        MicroscopeControl.live(camera)
        ticker = Threads.@spawn begin
            last = time()
            while !stop[]
                DC.heartbeat_wait()
                now = time()
                push!(gaps, now - last)
                last = now
            end
        end
        loader = Threads.@spawn begin
            keep = Any[]
            while !stop[]
                push!(keep, rand(UInt8, 1_000_000))
                length(keep) > 20 && empty!(keep)
                GC.gc(false)
                DC.heartbeat_wait()
            end
        end
        t0 = time()
        while time() - t0 < seconds
            MicroscopeControl.getlastframe(camera) === nothing || (frames += 1)
            yield()
        end
    finally
        stop[] = true
        problems = String[]
        for (name, task) in (("ticker", ticker), ("loader", loader))
            task === nothing && continue
            timedwait(() -> istaskdone(task), 30.0) === :ok || (push!(problems, "the $name thread did not end within 30 s"); continue)
            istaskfailed(task) && push!(problems, "the $name thread failed: " * oneline(sprint(showerror, task.result)))
        end
        try
            MicroscopeControl.abort(camera)
        catch e
            e isa InterruptException && rethrow()
        end
        isempty(problems) || fail(join(problems, "; "))
    end
    return (isempty(gaps) ? Inf : maximum(gaps)), frames
end

function main(args)
    opts, options = try
        o = parse_args(args, SPEC)
        o, parse_options(o)
    catch e
        e isa InterruptException && rethrow()
        println("arguments: ERROR ", oneline(sprint(showerror, e)))
        print(usage_text("dcam4", SPEC; summary = "Checks a Hamamatsu camera through DCAM4Camera; see the top of the file for every step."))
        return false
    end
    report = Report(stdout)
    cams = Any[nothing, nothing]
    try
        opened = false
        try
            opened = step!(report, "open the camera") do st
                index = Int(number(opts, "camera"))
                cams[1] = DC.DCAM4Camera(index)
                "opened camera $index"
            end
            if opened && haskey(opts, "second")
                opened = false   # a Ctrl-C while the second camera opens closes the first one too
                opened = step!(report, "open the second camera") do st
                    index = Int(number(opts, "second"))
                    cams[2] = DC.DCAM4Camera(index)
                    "opened camera $index"
                end
            end
        finally
            opened || closing!(report) do
                for (c, label) in zip(cams, ("shutdown of the camera", "shutdown of the second camera"))
                    c === nothing || cleanup!(() -> MicroscopeControl.shutdown(c), report, label)
                end
            end
        end
        if opened
            check(cams[1], stdout, prompt; report, second = cams[2],
                options.roi, options.readout, options.exposures, options.captures, options.padwidths,
                options.long_exposure, options.stall_limit, options.stall_seconds, options.timeout_slack,
                options.readout_tol, options.exposure_tol)
        end
    catch e
        push!(report.steps, Step("script", :failed, e isa InterruptException ? "interrupted" : "ERROR " * oneline(sprint(showerror, e)), String[]))
        say(report, "script  FAILED  " * report.steps[end].text)
    end
    closing_block(report; script = "dcam4", package = MicroscopeControl)
    return passed(report)
end

abspath(PROGRAM_FILE) == @__FILE__() && run_program(main, ARGS)
