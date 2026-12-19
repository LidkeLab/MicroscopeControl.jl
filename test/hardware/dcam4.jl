# Check a Hamamatsu camera (DCAM4Camera) on the computer it is attached to. One line per step: its result, or FAILED
# and what was expected and seen, or NOT RUN and why. The script exits with status 1 if a step failed or the arguments
# were wrong, 0 otherwise. The last block is written for pasting into the instrument archive's BINDING.md for the
# camera's model (test/hardware/README.md).
#
#   julia --project=<a MicroscopeControl checkout> [-t 2] test/hardware/dcam4.jl [camera=0] [second=1] \
#       [roi=x,y,w,h] [long_exposure=6]
#
# What it commands: it opens camera `camera` (the 0-based DCAM device index) and takes frames at the full sensor, at
# one rectangular region of interest, and at a few narrow regions. It sets the exposure to 12.5, 100 and 250 ms, and
# for the forced-timeout step it switches the camera's trigger source to external and back to internal. It moves no
# stage and turns on no light. What must be in place: no other program holds the camera or the DCAM library; the
# camera views a static scene with some texture (the padded-row step compares frames of that scene, and reports NOT
# RUN when the scene has too little structure); the external trigger input carries no signal. Memory: the 100-frame
# sequence at the full sensor needs about 1 GB for the camera's buffer and about 1 GB for the array it returns at
# 2304 x 2304 pixels.
#
# Steps (the first four are first, because the owed check is about the first captures of a session):
#   capture, 100 ms and 12.5 ms   `captures` (default 20) calls of `capture` at each exposure; every call returns a
#                                 frame of the region's size.
#   forced timeout                the trigger source is set external and `capture` is called with no trigger. It must
#                                 throw the timeout error within the driver's own limit, 2 x (exposure + readout) + 1 s,
#                                 plus `timeout_slack` seconds (default 1; the limit is "about").
#   readout in the error          the readout time the error names is within `readout_tol` (default 0.1, a fraction,
#                                 chosen here: the owed check says only "close to") of the readout time the camera
#                                 reports.
#   capture after the timeout     with the trigger source back at internal, the next `capture` returns a frame on the
#                                 same device handle, with no reconnect.
#   during live                   `capture` throws "Stop the live view or sequence first"; `getdata` returns a frame;
#                                 `is_running` is still true afterwards.
#   sequence of 100 frames        `sequence` of 100 frames at 12.5 ms, then `getdata` returns a stack of 100 frames.
#   reader thread across switches needs two threads (`julia -t 2`); another thread loops `getlastframe` while this one
#                                 calls `abort`, `live`, `sequence` and `capture` in turn, each made while the reader
#                                 is inside a frame wait. Passes when no call throws, the reader thread ends, and the
#                                 reader returned `nothing` at least once from the start of each switch to 0.2 s after
#                                 it. A switch that finds the reader between two waits wakes nobody, so each switch is
#                                 made again, up to three times, until it does; the counts and attempts print under
#                                 the line.
#   frame time, <region>, <exposure>   for the full sensor and the region, at each of `exposures`: a 20-frame
#                                 `sequence`, timed until it ends. Passes when all 20 frames come back and the time
#                                 per frame lies between the exposure and `frame_factor` (default 2, the factor in the
#                                 driver's own timeout) times exposure plus readout. The numbers are printed so they
#                                 can be compared by hand with an earlier release.
#   padded rows                   the first of `padwidths` for which the camera reports more row bytes than 2 x width
#                                 is captured as a 64-row region, and the same region is cut from a full frame. The
#                                 region frame must have the region's size, and its mean absolute difference from the
#                                 full-frame region must be at most twice the mean absolute difference between two
#                                 full frames (the scene's noise). NOT RUN when no width pads the rows, or when the
#                                 scene's structure (the mean absolute difference between neighboring pixels) is not
#                                 more than four times that noise, since a sheared frame could not be told from a good
#                                 one.
#   two cameras                   with `second=<index>`: both cameras are open in this process; the second runs live,
#                                 the first is shut down, and the second must keep delivering frames; then the
#                                 second is shut down. Run last.
#   long exposure, no stall       with `long_exposure=<seconds>` (5 to 7) and `-t 2` on Julia 1.12 or later: the
#                                 camera runs live at that exposure while this thread waits for frames and another
#                                 thread allocates and collects garbage; a third thread ticks every 5 ms. No gap
#                                 between ticks may exceed `stall_limit` (default 1 s: the owed check is about stalls
#                                 of several seconds) over `stall_seconds` (default the larger of 10 s and three
#                                 exposures).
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
    Arg("exposures", "0.0125,0.1,0.25", "exposures in seconds for the frame-time step"),
    Arg("captures", "20", "calls of capture per exposure in the first step"),
    Arg("padwidths", "36,68,100,132,196,260,516,1028", "region widths to try for the padded-row step, pixels"),
    Arg("long_exposure", nothing, "seconds (5 to 7), for the no-stall step"),
    Arg("stall_limit", "1.0", "longest allowed gap between ticks in the no-stall step, seconds"),
    Arg("stall_seconds", nothing, "how long the no-stall step runs, seconds (default max(10, 3 x long_exposure))"),
    Arg("timeout_slack", "1.0", "seconds allowed over the driver's own timeout in the forced-timeout step"),
    Arg("readout_tol", "0.1", "allowed relative difference between the readout in the error and the camera's"),
    Arg("frame_factor", "2.0", "frame-time step: largest allowed ratio of time per frame to exposure + readout"),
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

# The camera's text for what it is, as the driver reads it, for the closing block.
function device_facts!(report, camera)
    for (name, id) in (("camera model", DC.DCAM_IDSTR_MODEL), ("camera id (serial)", DC.DCAM_IDSTR_CAMERAID),
            ("camera firmware", DC.DCAM_IDSTR_CAMERAVERSION), ("DCAM driver", DC.DCAM_IDSTR_DRIVERVERSION),
            ("DCAM API", DC.DCAM_IDSTR_DCAMAPIVERSION))
        value = try
            err, text = DC.dcamdev_getstring(camera.camera_handle, id)
            DC.is_failed(err) ? "not reported ($err)" : text
        catch e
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

function check(camera, io::IO, ask; report::Report = Report(io), second = nothing, roi = nothing,
        exposures = (0.0125, 0.1, 0.25), captures::Integer = 20,
        padwidths = (36, 68, 100, 132, 196, 260, 516, 1028), long_exposure = nothing, stall_limit::Real = 1.0,
        stall_seconds = nothing, timeout_slack::Real = 1.0, readout_tol::Real = 0.1, frame_factor::Real = 2.0,
        nthreads::Integer = Threads.nthreads(), julia_version::VersionNumber = VERSION)
    tap = LogTap()
    with_log_tap(tap) do
        try
            run_steps(camera, report, tap; second, roi, exposures, captures, padwidths, long_exposure, stall_limit,
                stall_seconds, timeout_slack, readout_tol, frame_factor, nthreads, julia_version)
        finally
            try
                MicroscopeControl.shutdown(camera)
                second === nothing || MicroscopeControl.shutdown(second)
            catch e
                say(report, "shutdown: ERROR " * oneline(sprint(showerror, e)))
            end
        end
    end
    return passed(report)
end

function run_steps(camera, report, tap; second, roi, exposures, captures, padwidths, long_exposure, stall_limit,
        stall_seconds, timeout_slack, readout_tol, frame_factor, nthreads, julia_version)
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
            end
            "$captures of $captures calls returned a $(sh) x $(sw) frame; $(ms((time() - t0) / captures)) per call"
        end
    end

    # ---- a forced timeout, and the camera afterwards
    timeout_info = Ref{Any}(nothing)
    step!(report, "forced timeout (external trigger)") do st
        camera.exposure_time = 0.1
        full!()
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
                sprint(showerror, e)
            end
            dt = time() - t0
            msg === nothing && fail("capture returned although no trigger was sent; it should throw the timeout error")
            occursin("timed out", msg) || fail("capture threw something other than the timeout error: " * oneline(msg))
            limit = 2 * (camera.exposure_time + camera.readout_s) + 1
            dt <= limit + timeout_slack || fail("the timeout error came after $(round_sig(dt)) s; expected within " *
                "$(round_sig(limit)) s (2 x (exposure + readout) + 1) plus $(timeout_slack) s")
            timeout_info[] = msg
            "capture threw the timeout error after $(round_sig(dt)) s; the limit is $(round_sig(limit)) s, plus $(timeout_slack) s allowed"
        finally
            try
                DC.setvalue(camera, DC.DCAM_IDPROP_TRIGGERSOURCE, 1.0)   # internal, whatever happened
            catch
            end
        end
    end
    step!(report, "trigger source back to internal") do st
        err, src = DC.dcamprop_getvalue(camera.camera_handle, Int32(DC.DCAM_IDPROP_TRIGGERSOURCE))
        src == 1 || fail("the trigger source reads $src; expected internal (1)")
        "reads internal (1)"
    end
    step!(report, "readout named in the error") do st
        msg = timeout_info[]
        msg === nothing && return NotRun("the forced timeout did not produce an error to read")
        m = match(r"readout ([0-9.eE+-]+) s", msg)
        m === nothing && fail("the timeout error does not name a readout time: " * oneline(msg))
        named = parse(Float64, m.captures[1])
        reported = DC.readout_time(camera)
        abs(named - reported) <= readout_tol * reported ||
            fail("the error names a readout of $(ms(named)); the camera reports $(ms(reported)); allowed difference $(round_sig(100 * readout_tol)) %")
        "the error names $(ms(named)); the camera reports $(ms(reported))"
    end
    step!(report, "capture after the timeout") do st
        handle = camera.camera_handle
        f = one_frame(camera, "capture after the timeout")
        camera.camera_handle == handle || fail("the camera's device handle changed")
        size(f) == (sh, sw) || fail("the frame has $(size(f)) pixels; expected ($sh, $sw)")
        "returned a $(sh) x $(sw) frame on the same device handle"
    end

    # ---- during live
    step!(report, "during live: capture, getdata, still running") do st
        camera.exposure_time = 0.0125
        full!()
        MicroscopeControl.live(camera)
        try
            frame0 = MicroscopeControl.getlastframe(camera)
            frame0 === nothing && fail("getlastframe returned no frame after live was started")
            msg = try
                MicroscopeControl.capture(camera)
                nothing
            catch e
                sprint(showerror, e)
            end
            msg === nothing && fail("capture returned during a live view; it should throw")
            occursin("Stop the live view or sequence first", msg) ||
                fail("capture threw something other than the refusal: " * oneline(msg))
            data = MicroscopeControl.getdata(camera)
            data === nothing && fail("getdata returned no frame during the live view (last_error $(camera.last_error))")
            camera.is_running || fail("the live view is no longer running after capture and getdata")
            "capture refused, getdata returned a $(join(size(data), " x ")) frame, the live view is still running"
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
        ndims(data) == 3 && size(data, 3) == 100 || fail("getdata returned an array of size $(size(data)); expected 100 frames")
        "getdata returned all 100 frames of $(size(data, 1)) x $(size(data, 2)) pixels in $(round_sig(dt)) s"
    end

    # ---- a reader thread across switches
    step!(report, "reader thread across switches") do st
        nthreads >= 2 || return NotRun("needs two threads; run with julia -t 2 (this process has $nthreads)")
        reader_switches(camera, st; sw, sh)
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
                size(data, 3) == n || fail("getdata returned $(size(data, 3)) of $n frames")
                readout = camera.readout_s
                per = dt / n
                upper = frame_factor * (camera.exposure_time + readout)
                st.details = ["exposure $(ms(camera.exposure_time)) + readout $(ms(readout)) = $(ms(camera.exposure_time + readout)); " *
                              "measured $(ms(per)) per frame over $n frames"]
                per >= camera.exposure_time && per <= upper ||
                    fail("measured $(ms(per)) per frame; expected between the exposure $(ms(camera.exposure_time)) and " *
                         "$(frame_factor) x (exposure + readout) = $(ms(upper))")
                "$(ms(per)) per frame; exposure + readout $(ms(camera.exposure_time + readout)); limits $(ms(camera.exposure_time)) to $(ms(upper))"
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
                push!(refused, "$w refused")
                continue
            end
            err, rowbytes = DC.dcamprop_getvalue(camera.camera_handle, Int32(DC.DCAM_IDPROP_IMAGE_ROWBYTES))
            if rowbytes > 2 * w
                found = (x0, y0, w, rowbytes)
                break
            end
        end
        found === nothing && return NotRun("no width tried makes the camera pad its rows (row bytes = 2 x width" *
            (isempty(refused) ? "" : "; " * join(refused, ", ")) * ")")
        x0, y0, w, rowbytes = found
        camera.roi = fresh_roi(x0, y0, w, h)
        f = one_frame(camera, "capture of the padded region")
        size(f) == (h, w) || fail("the frame of the region $w x $h (row bytes $(Int(rowbytes)), unpadded $(2w)) has $(size(f)) pixels; expected ($h, $w)")
        full!()
        a = one_frame(camera, "first full frame")
        b = one_frame(camera, "second full frame")
        ra = Float64.(a[y0+1:y0+h, x0+1:x0+w])
        rb = Float64.(b[y0+1:y0+h, x0+1:x0+w])
        d_noise = sum(abs, ra .- rb) / length(ra)
        d_roi = sum(abs, Float64.(f) .- ra) / length(ra)
        structure = sum(abs, ra[:, 2:end] .- ra[:, 1:end-1]) / (h * (w - 1))
        st.details = ["region $w x $h at ($x0, $y0), row bytes $(Int(rowbytes)) for $(2w) bytes of pixels; mean absolute difference: " *
                      "region from full frame $(round_sig(d_roi)) counts, two full frames $(round_sig(d_noise)) counts, neighboring pixels $(round_sig(structure)) counts"]
        structure > 4 * d_noise ||
            return NotRun("the scene has too little structure: neighboring pixels differ by $(round_sig(structure)) counts, " *
                          "the noise is $(round_sig(d_noise)) counts, so a sheared frame could not be told from a good one")
        d_roi <= 2 * d_noise || fail("the region frame differs from the same region of a full frame by $(round_sig(d_roi)) counts; " *
            "two full frames differ by $(round_sig(d_noise)); expected at most twice that")
        "region $w x $h (row bytes $(Int(rowbytes))): the frame has the region's size and differs from the full-frame region by " *
        "$(round_sig(d_roi)) counts (two full frames differ by $(round_sig(d_noise)))"
    end

    # ---- two cameras
    step!(report, "two cameras in one process") do st
        second === nothing && return NotRun("no second camera given: second=<index>")
        second.exposure_time = 0.0125
        second.roi = fresh_roi(0, 0, second.camera_format.x_pixels, second.camera_format.y_pixels)
        MicroscopeControl.live(second)
        before = 0
        for _ in 1:5
            MicroscopeControl.getlastframe(second) === nothing || (before += 1)
        end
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

    # ---- a long exposure under garbage-collection load
    step!(report, "long exposure, no stall") do st
        long_exposure === nothing && return NotRun("no long exposure given: long_exposure=<seconds>")
        nthreads >= 2 || return NotRun("needs two threads; run with julia -t 2 (this process has $nthreads)")
        julia_version >= v"1.12" || return NotRun("the frame wait is gc_safe on Julia 1.12 and later; this is Julia $julia_version")
        seconds = stall_seconds === nothing ? max(10.0, 3 * long_exposure) : Float64(stall_seconds)
        gap = long_exposure_gap(camera, long_exposure, seconds, sw, sh)
        gap <= stall_limit || fail("a reader thread stalled for $(round_sig(gap)) s during a $(long_exposure) s exposure; the limit is $(stall_limit) s")
        "the longest gap between 5 ms ticks was $(round_sig(gap)) s in $(round_sig(seconds)) s with a $(long_exposure) s exposure; limit $(stall_limit) s"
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
function reader_switches(camera, st; sw, sh)
    camera.exposure_time = 0.0125
    camera.roi = fresh_roi(0, 0, sw, sh)
    seen = Tuple{Float64,Bool}[]   # (time, whether the call returned nothing)
    seen_lock = ReentrantLock()
    reader_error = Ref{Any}(nothing)
    stop = Threads.Atomic{Bool}(false)
    MicroscopeControl.live(camera)
    reader = Threads.@spawn begin
        try
            while !stop[]
                f = MicroscopeControl.getlastframe(camera)
                lock(seen_lock) do
                    push!(seen, (time(), f === nothing))
                end
                yield()
            end
        catch e
            reader_error[] = e
        end
    end
    # Each switch is made while the reader is inside a frame wait, and counts the `nothing`s the reader returns from the
    # start of the call to 0.2 s after it. A switch that happens to find the reader between two waits wakes nobody, so
    # it is made again, up to three times; what counts is that some attempt of each switch woke the reader.
    counts = Tuple{String,Int,Int}[]   # (switch, nothings in the last attempt's window, attempts)
    errors = String[]
    nothings_between(t0, t1) = lock(seen_lock) do
        count(e -> t0 <= e[1] <= t1 && e[2], seen)
    end
    function switch!(name, f)
        woke, attempts = 0, 0
        for attempt in 1:3
            attempts = attempt
            timedwait(() -> !isempty(camera.waits), 2.0; pollint = 0.001)
            t0 = time()
            try
                f()
            catch e
                push!(errors, "$name: " * oneline(sprint(showerror, e)))
                break
            end
            sleep(0.2)
            woke = nothings_between(t0, time())
            woke > 0 && break
        end
        push!(counts, (name, woke, attempts))
    end
    try
        sleep(0.3)
        switch!("abort", () -> MicroscopeControl.abort(camera))
        switch!("live", () -> MicroscopeControl.live(camera))
        sleep(0.3)
        switch!("sequence", () -> MicroscopeControl.sequence(camera, 10))
        switch!("capture", function ()
            t0 = time()
            while camera.is_running && time() - t0 < 30
                sleep(0.01)
            end
            MicroscopeControl.capture(camera)
        end)
    finally
        stop[] = true
        try
            MicroscopeControl.abort(camera)
        catch
        end
        timedwait(() -> istaskdone(reader), 30.0) === :ok || push!(errors, "the reader thread did not end within 30 s of the last abort")
    end
    reader_error[] === nothing || push!(errors, "the reader threw: " * oneline(sprint(showerror, reader_error[])))
    isempty(errors) || fail(join(errors, "; "))
    frames = lock(seen_lock) do
        count(e -> !e[2], seen)
    end
    st.details = ["reader returned nothing during: " * join(("$(c[1]) $(c[2]) times in $(c[3]) attempt$(c[3] == 1 ? "" : "s")" for c in counts), ", ") *
                  "; $frames frames in all"]
    silent = [c[1] for c in counts if c[2] == 0]
    isempty(silent) || fail("the reader returned `nothing` during none of: " * join(silent, ", ") * " (expected at least once in each)")
    "no call threw, and the reader returned nothing across each of abort, live, sequence and capture ($frames frames in all)"
end

# The longest gap between ticks of a 5 ms ticker on another thread, while this thread waits for frames of a long
# exposure and a third allocates and collects garbage.
function long_exposure_gap(camera, long_exposure, seconds, sw, sh)
    camera.roi = fresh_roi(0, 0, sw, sh)
    camera.exposure_time = Float64(long_exposure)
    stop = Threads.Atomic{Bool}(false)
    gaps = Float64[]
    ticker = Threads.@spawn begin
        last = time()
        while !stop[]
            sleep(0.005)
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
            sleep(0.02)
        end
    end
    MicroscopeControl.live(camera)
    try
        t0 = time()
        while time() - t0 < seconds
            MicroscopeControl.getlastframe(camera)
            yield()
        end
    finally
        stop[] = true
        wait(ticker)
        wait(loader)
        MicroscopeControl.abort(camera)
    end
    return isempty(gaps) ? Inf : maximum(gaps)
end

function main(args)
    spec = SPEC
    opts = try
        parse_args(args, spec)
    catch e
        println("arguments: ERROR ", oneline(sprint(showerror, e)))
        print(usage_text("dcam4", spec; summary = "Checks a Hamamatsu camera through DCAM4Camera; see the top of the file for every step."))
        return false
    end
    report = Report(stdout)
    cams = Any[nothing, nothing]
    opened = step!(report, "open the camera") do st
        index = Int(number(opts, "camera"))
        cams[1] = DC.DCAM4Camera(index)
        "opened camera $index"
    end
    if opened && haskey(opts, "second")
        opened = step!(report, "open the second camera") do st
            index = Int(number(opts, "second"))
            cams[2] = DC.DCAM4Camera(index)
            "opened camera $index"
        end
    end
    if !opened
        for c in cams
            c === nothing || (try; MicroscopeControl.shutdown(c); catch; end)
        end
    else
        try
            roi = haskey(opts, "roi") ? numbers(opts, "roi") : nothing
            check(cams[1], stdout, prompt; report, second = cams[2], roi,
                exposures = numbers(opts, "exposures"), captures = Int(number(opts, "captures")),
                padwidths = Int.(numbers(opts, "padwidths")),
                long_exposure = haskey(opts, "long_exposure") ? number(opts, "long_exposure") : nothing,
                stall_limit = number(opts, "stall_limit"),
                stall_seconds = haskey(opts, "stall_seconds") ? number(opts, "stall_seconds") : nothing,
                timeout_slack = number(opts, "timeout_slack"), readout_tol = number(opts, "readout_tol"),
                frame_factor = number(opts, "frame_factor"))
        catch e
            say(report, "ERROR " * oneline(sprint(showerror, e)))
            push!(report.steps, Step("script", :failed, "ERROR " * oneline(sprint(showerror, e)), String[]))
        end
    end
    closing_block(report; script = "dcam4", package = MicroscopeControl)
    return passed(report)
end

abspath(PROGRAM_FILE) == @__FILE__() && exit(main(ARGS) ? 0 : 1)
