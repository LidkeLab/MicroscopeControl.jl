# The camera interface for `IDSPeakCamera`: lifecycle, the three setters, `capture`, `sequence`, `getdata`, `live`,
# `getlastframe`, `abort` and `export_state`, plus the module's own functions `list_cameras`, `temperature`,
# `getfeature` and `setfeature!`.

# --- Finding a camera ----------------------------------------------------------------------------------------------
"""
    IDSPeak.list_cameras(sdk = IDSPeak.PeakComfort()) -> Vector{NamedTuple}

The cameras the library finds, as `(model, serial, available)`; `available` is false for a camera that another
program, or an `IDSPeakCamera` of this process, has open. Nothing is opened. It initializes the library if this process
has not. Not exported.
"""
function list_cameras(sdk::PeakBinding = PeakComfort())
    @lock REGISTRY_LOCK begin
        use_library!(sdk)
        return [(model = d.model, serial = d.serial, available = camera_available(sdk, d.id))
                for d in camera_descriptors(sdk)]
    end
end

# Initialize the library if this process has not, find the camera whose serial is `camera.serial` in the library's
# list, open it and take its handle (`camera.handle`). Throws, listing what was found. Holds the process's record of
# open cameras throughout, so no other `initialize` opens the same camera between the look and the open, and the exit
# hook cannot exit the library between its initialization and the open.
function open_by_serial!(camera::IDSPeakCamera)
    sdk = camera.sdk
    @lock REGISTRY_LOCK begin
        use_library!(sdk)
        camera.info["sdk_version"] = library_version(sdk)
        camera.serial in open_serials(sdk) &&
            error("IDSPeakCamera $(camera.unique_id): the camera with serial $(camera.serial) is already open in this process")
        found = camera_descriptors(sdk)
        at = findfirst(d -> d.serial == camera.serial, found)
        at === nothing &&
            error("IDSPeakCamera $(camera.unique_id): no camera with serial $(camera.serial); the library lists " *
                  "$(length(found)) camera(s)" *
                  (isempty(found) ? "." : ":\n  " * join(("$(d.model), serial $(d.serial)" for d in found), "\n  ")))
        handle = try
            open_camera(sdk, found[at].id)
        catch e
            (e isa IDSPeakError && e.code == PEAK_STATUS_CAMERA_NOT_AVAILABLE) || rethrow()
            error("IDSPeakCamera $(camera.unique_id): the camera with serial $(camera.serial) is not available: " *
                  "another program has it open (IDS peak Cockpit, another Julia session) ($(sprint(showerror, e)))")
        end
        push!(open_serials(sdk), camera.serial)
        camera.handle = handle
        return found[at]
    end
end

# --- Lifecycle -----------------------------------------------------------------------------------------------------
"""
    initialize(camera::IDSPeakCamera)

Initialize the library if this process has not, open the camera whose serial is `camera.serial`, reset it to its
default settings (so nothing another program left in it carries over), read what it reports (model, firmware, sensor
size and pixel size into `info` and `camera_format`), send each of `features` in order with a read-back, then the
driver's own settings: the pixel format, the gains, the trigger, the region of interest, the exposure and, with the
internal trigger, the frame rate. Throws when no camera has that serial, listing the cameras found; when another
program has the camera open; and when the camera is already initialized. A `roi` that is not the default zero-size one
is sent as given and refused as `setroi!` refuses it. A failure at any step closes what was opened before it is
rethrown, so `initialize` can be called again; a failure of that cleanup does not replace the error thrown. If the
close failed, the camera stays open (`:idle`, holding its handle) and `shutdown` retries it.
"""
function initialize(camera::IDSPeakCamera)
    @lock camera.lock begin
        camera.phase === :closed ||
            error("IDSPeakCamera $(camera.unique_id): initialize refused: the camera is already open; call " *
                  "`shutdown` first")
        try
            found = open_by_serial!(camera)
            open_camera_state!(camera, found)
            set_phase!(camera, :idle)
        catch
            after_failure(() -> close_held!(camera))
            # the close failed: the camera is still open, and `shutdown` retries it
            camera.handle == C_NULL || set_phase!(camera, :idle)
            rethrow()
        end
    end
    return nothing
end

# What `initialize` does once the camera is open: reset it, read it, send the caller's features and the settings.
function open_camera_state!(camera::IDSPeakCamera, found::CameraDescriptor)
    sdk, handle = camera.sdk, camera.handle
    reset_camera(sdk, handle)
    camera.info["model"] = found.model
    camera.info["serial"] = camera.serial
    camera.info["product"] = info_string(sdk, handle, "DeviceManufacturerInfo")
    camera.info["firmware_version"] = info_string(sdk, handle, "DeviceFirmwareVersion")
    # After the reset the camera bins and decimates nothing, so the largest region is the sensor: `WidthMax` and
    # `HeightMax`. (The library's own size range is no use for this: its largest size is what fits from the offset
    # the region has now, and the default region of a U3-3040CP starts at 8, 4.)
    offsets = roi_offset_range(sdk, handle)
    (offsets.low.x == 0 && offsets.low.y == 0) ||
        error("IDSPeakCamera $(camera.unique_id): the camera's region offsets start at $(Int(offsets.low.x)), " *
              "$(Int(offsets.low.y)), not 0, 0")
    width, height = get_feature_int(sdk, handle, "WidthMax"), get_feature_int(sdk, handle, "HeightMax")
    pixelsize = access_readable(feature_access(sdk, handle, "SensorPixelWidth")) ?
                get_feature_float(sdk, handle, "SensorPixelWidth") : NaN
    camera.camera_format = CameraFormat(width, height, pixelsize, NaN, "CMOS")
    empty!(camera.feature_values)
    if !isempty(camera.features)
        with_feature_writes(sdk, handle) do
            for (name, value) in camera.features
                # `features` is a mutable vector: a name pushed after construction is checked here
                require_settable_feature(name)
                require_feature_value(name, value)
                camera.feature_values[String(name)] = write_feature!(camera, name, value)
            end
        end
    end
    # only the documented unset region (zero width and height, the default) means the full sensor
    if camera.roi.width == 0 && camera.roi.height == 0
        camera.roi = CameraROI(1, 1, width, height)
    end
    mode = camera.trigger_mode
    send_pixel_format!(camera)
    send_gains!(camera)
    send_trigger!(camera, mode)
    send_roi!(camera)
    send_exposure!(camera, camera.exposure_time, mode)
    mode === INTERNAL && send_frame_rate!(camera, camera.frame_rate)
    refresh_actuals!(camera)
    return nothing
end

"""
    shutdown(camera::IDSPeakCamera)

Stop any acquisition and close the camera; the frames of a finished sequence not yet delivered are dropped. The
library stays initialized: the exit hook exits it, if no camera is open then. The close is attempted even when the
stop failed; the first failure is thrown at the end. When the close succeeded the camera is `:closed`, its handle
cleared, and `initialize` may be called again. When the close failed the camera keeps its handle and stays open
(`:idle`): calling `shutdown` again retries the close. `shutdown` replaces the acquisition a `capture` in another task
is waiting for, so that task throws and does not touch the closed camera. On a camera that is not initialized it does
nothing.
"""
function shutdown(camera::IDSPeakCamera)
    @lock camera.lock begin
        camera.acquisition_id += 1
        failure = nothing
        for step in Function[() -> camera.phase === :acquiring ? stop!(camera) : drop_frames!(camera),
                             () -> close_held!(camera)]
            try
                step()
            catch e
                failure === nothing && (failure = e)
            end
        end
        camera.handle == C_NULL && set_phase!(camera, :closed)
        failure === nothing || throw(failure)
    end
    return nothing
end

# --- The settings --------------------------------------------------------------------------------------------------
# Each sender takes the value to send: a setter passes the camera's field, a start the one it read at its beginning.
# Each checks the value against what the camera reports first, so a bad value throws `ArgumentError` naming the limit
# and nothing is sent; then sends it and, where the camera must take it exactly, reads it back.

function send_pixel_format!(camera::IDSPeakCamera, name::AbstractString = camera.pixel_format)
    sdk, handle = camera.sdk, camera.handle
    require_pixel_format(name)
    format = pixel_format_named(name)
    codes = pixel_format_codes(sdk, handle)
    format.code in codes ||
        throw(ArgumentError("IDSPeakCamera $(camera.unique_id): the camera has no pixel format $name; it has " *
                            join(pixel_format_name.(codes), ", ")))
    set_pixel_format_code(sdk, handle, format.code)
    got = get_pixel_format_code(sdk, handle)
    got == format.code ||
        error("IDSPeakCamera $(camera.unique_id): pixel format set to $name but the camera reports $(pixel_format_name(got))")
    return nothing
end

function send_gains!(camera::IDSPeakCamera, analog::Float64 = camera.analog_gain, digital::Float64 = camera.digital_gain)
    sdk, handle = camera.sdk, camera.handle
    for (what, type, gain) in (("analog_gain", GAIN_ANALOG, analog), ("digital_gain", GAIN_DIGITAL, digital))
        range = gain_range(sdk, handle, type)
        (isfinite(gain) && range.low <= gain <= range.high) ||
            throw(ArgumentError("IDSPeakCamera $(camera.unique_id): $what $gain is outside the camera's range " *
                                "$(range.low) to $(range.high)"))
        set_gain(sdk, handle, type, gain)
    end
    return nothing
end

# The exposure, in seconds here and microseconds in the library. The camera moves it to its own grid (steps of about
# 3.4 us on a U3-3040CP); what it set is read into `exposure_time_actual`. The trigger goes first: with
# `EXTERNAL_EXPOSURE` the line's level sets the exposure and the camera neither writes nor reads its exposure time, so
# that mode sends none. Going first also takes a camera that is in that mode out of it before an exposure is sent.
function send_exposure!(camera::IDSPeakCamera, exposure::Float64 = camera.exposure_time,
                        mode::TriggerMode = camera.trigger_mode)
    mode === EXTERNAL_EXPOSURE && return nothing
    sdk, handle = camera.sdk, camera.handle
    range = exposure_range_us(sdk, handle)
    (isfinite(exposure) && range.low <= exposure * 1e6 <= range.high) ||
        throw(ArgumentError("IDSPeakCamera $(camera.unique_id): exposure_time $exposure s is outside the camera's " *
                            "range $(range.low * 1e-6) to $(range.high * 1e-6) s"))
    set_exposure_us(sdk, handle, exposure * 1e6)
    return nothing
end

# The frame rate with the internal trigger, sent after the exposure and the region, which its maximum depends on: the
# request, or the maximum when there is none. With a trigger enabled the camera's frame rate is read-only and none is
# sent. A request outside the camera's range throws `ArgumentError` before the rate is sent.
function send_frame_rate!(camera::IDSPeakCamera, request::Union{Nothing,Float64})
    sdk, handle = camera.sdk, camera.handle
    frame_rate_writable(sdk, handle) || return nothing
    range = frame_rate_range(sdk, handle)
    rate = request === nothing ? range.high : request
    (isfinite(rate) && range.low <= rate <= range.high) ||
        throw(ArgumentError("IDSPeakCamera $(camera.unique_id): frame_rate $rate Hz is outside the camera's range " *
                            "$(range.low) to $(range.high) Hz for this exposure and region"))
    set_frame_rate(sdk, handle, rate)
    return nothing
end

# The region: `roi` counts sensor pixels from 1, the camera from 0. Checked against the sensor and against the grid the
# camera reports (smallest size and step of the size, step of the offset), sent in one call and read back. A
# difference throws and leaves `roi` as the caller wrote it.
function send_roi!(camera::IDSPeakCamera, roi::CameraROI = camera.roi)
    sdk, handle = camera.sdk, camera.handle
    format = camera.camera_format
    (roi.width >= 1 && roi.height >= 1 && roi.x_start >= 1 && roi.y_start >= 1 &&
     roi.x_start + roi.width - 1 <= format.x_pixels && roi.y_start + roi.height - 1 <= format.y_pixels) ||
        throw(ArgumentError("IDSPeakCamera $(camera.unique_id): roi (x_start $(roi.x_start), y_start $(roi.y_start), " *
                            "width $(roi.width), height $(roi.height)) is not inside the $(format.x_pixels) x " *
                            "$(format.y_pixels) sensor (origin 1)"))
    sizes = roi_size_range(sdk, handle)
    offsets = roi_offset_range(sdk, handle)
    on_grid(value, low, step) = value >= low && (step <= 1 || (value - low) % step == 0)
    (on_grid(roi.width, Int(sizes.low.width), Int(sizes.step.width)) &&
     on_grid(roi.height, Int(sizes.low.height), Int(sizes.step.height)) &&
     on_grid(roi.x_start - 1, 0, Int(offsets.step.x)) && on_grid(roi.y_start - 1, 0, Int(offsets.step.y))) ||
        throw(ArgumentError("IDSPeakCamera $(camera.unique_id): roi (x_start $(roi.x_start), y_start $(roi.y_start), " *
                            "width $(roi.width), height $(roi.height)) is not on the camera's grid: the width is " *
                            "$(Int(sizes.low.width)) plus a multiple of $(Int(sizes.step.width)), the height " *
                            "$(Int(sizes.low.height)) plus a multiple of $(Int(sizes.step.height)), x_start 1 plus a " *
                            "multiple of $(Int(offsets.step.x)) and y_start 1 plus a multiple of $(Int(offsets.step.y))"))
    request = PeakROI(PeakPosition(roi.x_start - 1, roi.y_start - 1), PeakSize(roi.width, roi.height))
    set_roi(sdk, handle, request)
    got = get_roi(sdk, handle)
    got == request ||
        error("IDSPeakCamera $(camera.unique_id): roi set to offset $(Int(request.offset.x)), $(Int(request.offset.y)), " *
              "size $(Int(request.size.width)) x $(Int(request.size.height)) but the camera reports offset " *
              "$(Int(got.offset.x)), $(Int(got.offset.y)), size $(Int(got.size.width)) x $(Int(got.size.height))")
    return nothing
end

# Send one of the library's trigger configurations (what a trigger starts, and where it comes from), enable the
# trigger and read both back. A configuration the camera does not offer throws `ArgumentError` before anything is
# sent: an output-only line, or a line the camera does not have. The trigger is disabled first: a U3-3040CP whose
# trigger is enabled for a level-controlled exposure keeps that exposure mode (its exposure time not readable) when
# only the configuration is changed under it.
function send_trigger_config!(camera::IDSPeakCamera, config::PeakTriggerMode, what::AbstractString)
    sdk, handle = camera.sdk, camera.handle
    trigger_mode_settable(sdk, handle, config) ||
        throw(ArgumentError("IDSPeakCamera $(camera.unique_id): the camera does not offer $what"))
    enable_trigger(sdk, handle, false)
    set_trigger_mode(sdk, handle, config)
    enable_trigger(sdk, handle, true)
    got = get_trigger_mode(sdk, handle)
    (got == config && trigger_enabled(sdk, handle)) ||
        error("IDSPeakCamera $(camera.unique_id): $what was sent but the camera reports target " *
              "0x$(string(got.target, base = 16)), channel 0x$(string(got.channel, base = 16)), trigger " *
              (trigger_enabled(sdk, handle) ? "enabled" : "disabled"))
    return nothing
end

# The trigger mode: `INTERNAL` disables the trigger; `EXTERNAL` starts a frame at an edge on an input line;
# `EXTERNAL_EXPOSURE` exposes while the line is high (the library's level-controlled exposure, which has no edge to
# choose).
function send_trigger!(camera::IDSPeakCamera, mode::TriggerMode = camera.trigger_mode,
                       line::Int = camera.trigger_line, edge::Symbol = camera.trigger_edge)
    sdk, handle = camera.sdk, camera.handle
    require_trigger_input(line, edge)
    if mode === INTERNAL
        enable_trigger(sdk, handle, false)
        trigger_enabled(sdk, handle) &&
            error("IDSPeakCamera $(camera.unique_id): the trigger was disabled but the camera reports it enabled")
    elseif mode === EXTERNAL
        send_trigger_config!(camera, PeakTriggerMode(TRIGGER_TARGET_FRAME_START, IO_CHANNEL_LINE_0 + Cint(line)),
                             "a frame trigger on input Line$line")
        set_trigger_edge(sdk, handle, TRIGGER_EDGES[edge])
        got = get_trigger_edge(sdk, handle)
        got == TRIGGER_EDGES[edge] ||
            error("IDSPeakCamera $(camera.unique_id): trigger edge set to $edge but the camera reports $got")
    else
        send_trigger_config!(camera,
                             PeakTriggerMode(TRIGGER_TARGET_LEVEL_CONTROLLED_EXPOSURE, IO_CHANNEL_LINE_0 + Cint(line)),
                             "an exposure controlled by the level of input Line$line")
    end
    return nothing
end

# A live view's trigger: one frame per `peak_Trigger_Execute`.
send_software_trigger!(camera::IDSPeakCamera) =
    send_trigger_config!(camera, PeakTriggerMode(TRIGGER_TARGET_FRAME_START, IO_CHANNEL_SOFTWARE), "a software trigger")

# What the camera reports about the exposure, rate and gains it will use, read after every setting that can change
# them (`initialize`, the setters, `setfeature!`, and every start after its last write). The exposure is `NaN` where
# the camera does not let it be read: with the trigger line's level setting it (`EXTERNAL_EXPOSURE`).
function refresh_actuals!(camera::IDSPeakCamera)
    sdk, handle = camera.sdk, camera.handle
    camera.exposure_time_actual = exposure_readable(sdk, handle) ? get_exposure_us(sdk, handle) * 1e-6 : NaN
    camera.frame_rate_actual = frame_rate_readable(sdk, handle) ? get_frame_rate(sdk, handle) : NaN
    camera.analog_gain_actual = get_gain(sdk, handle, GAIN_ANALOG)
    camera.digital_gain_actual = get_gain(sdk, handle, GAIN_DIGITAL)
    return nothing
end

"""
    setexposuretime!(camera::IDSPeakCamera)

Send `camera.exposure_time` (seconds) and read back what the camera set into `exposure_time_actual` (the camera moves
it to its own grid); the request is never overwritten. An exposure outside the camera's range throws `ArgumentError`
naming the range, with no set. A longer exposure lowers the fastest frame rate, and the camera lowers its frame rate
with it; `frame_rate_actual` is read again. With `EXTERNAL_EXPOSURE` the trigger line's level sets the exposure and
the camera does not write its exposure time, so it throws instead of sending one: with no library call when
`trigger_mode` is `EXTERNAL_EXPOSURE`, and otherwise when the camera, asked first, says its exposure is not writable
(`trigger_mode` was changed and not yet sent; `settriggermode!` or the next start sends it). Only while the camera is
idle.
"""
function CameraInterface.setexposuretime!(camera::IDSPeakCamera)
    @lock camera.lock begin
        require_phase(camera, "setexposuretime!")
        mode = camera.trigger_mode
        mode === EXTERNAL_EXPOSURE &&
            error("IDSPeakCamera $(camera.unique_id): setexposuretime! refused: with trigger mode " *
                  "EXTERNAL_EXPOSURE the exposure comes from the trigger line's level, and the camera does not " *
                  "write its exposure time")
        exposure_writable(camera.sdk, camera.handle) ||
            error("IDSPeakCamera $(camera.unique_id): setexposuretime! refused: the camera says its exposure time " *
                  "is not writable now (it is still set up for an exposure controlled by the trigger line); " *
                  "`settriggermode!` or the next start sends trigger_mode $mode and changes it")
        send_exposure!(camera, camera.exposure_time, mode)
        refresh_actuals!(camera)
    end
    return nothing
end

"""
    setroi!(camera::IDSPeakCamera)

Send `camera.roi` (sensor pixels, origin 1) and read it back. A region outside the sensor, or off the grid the camera
reports for sizes and offsets, throws `ArgumentError` naming the grid; a read-back that differs throws. `roi` is
unchanged either way. Only while the camera is idle.
"""
function CameraInterface.setroi!(camera::IDSPeakCamera)
    @lock camera.lock begin
        require_phase(camera, "setroi!")
        send_roi!(camera)
        refresh_actuals!(camera)
    end
    return nothing
end

"""
    settriggermode!(camera::IDSPeakCamera)

Send `camera.trigger_mode` with `trigger_line` and `trigger_edge`, and read it back: `INTERNAL` disables the trigger;
`EXTERNAL` starts one frame at each `trigger_edge` on input line `trigger_line`; `EXTERNAL_EXPOSURE` exposes while that
line is high. A line the camera does not take a trigger on (an output, or one it does not have) throws `ArgumentError`
with nothing sent. Only while the camera is idle.
"""
function CameraInterface.settriggermode!(camera::IDSPeakCamera)
    @lock camera.lock begin
        require_phase(camera, "settriggermode!")
        send_trigger!(camera)
        refresh_actuals!(camera)
    end
    return nothing
end

# --- Starting an acquisition ---------------------------------------------------------------------------------------
# Seconds a frame is given, fixed before the start. With `explicit` (the `frame_timeout_s` the caller set, read at the
# start), that. Otherwise `2 * period + 1`, where the period is the exposure the camera reported and, with the
# internal trigger (`timed`), the longer of that and its cycle time. With an external trigger the driver cannot know
# the period, so a start requires `frame_timeout_s`. The caller holds the lock.
function frame_deadline_s(camera::IDSPeakCamera, explicit::Union{Nothing,Float64}, timed::Bool)
    if explicit !== nothing
        (isfinite(explicit) && explicit > 0) ||
            throw(ArgumentError("IDSPeakCamera $(camera.unique_id): frame_timeout_s must be a positive number of " *
                                "seconds, got $explicit"))
        return explicit
    end
    period = camera.exposure_time_actual                 # NaN where the camera does not report one
    rate = camera.frame_rate_actual
    timed && isfinite(rate) && rate > 0 && (period = max(period, 1 / rate))
    timeout = 2 * period + 1
    (isfinite(period) && period >= 0 && isfinite(timeout)) ||
        error("IDSPeakCamera $(camera.unique_id): the camera reports a period of $period s, which gives no usable " *
              "deadline; set frame_timeout_s")
    return timeout
end

# What `capture`, `sequence` and `live` share, under the lock: read the request once and check it, drop the last
# sequence's undelivered frames, send every setting (the pixel format, the gains, the trigger, the region, the
# exposure and, with the internal trigger, the frame rate), read back what the camera reports and the layout of the
# frame, fix the deadline, take back the buffers of the last acquisition and announce the new ones, then commit the
# new layout and acquisition state together and start. A start whose arguments are refused throws before the drop,
# with no library call, and keeps a finished sequence's frames. Any other failure before the commit leaves the driver's
# layout and acquisition state as they were after the drop; what was announced by then is taken back. Returns the new
# acquisition's id and the seconds each frame is given. A failure of the start itself (the phase is `:acquiring`) runs
# the stop and then throws the first error. `frames` is the sequence's length, from `sequence_length` when it is
# `nothing`; a capture is one frame and a live view runs until it is stopped.
function start_acquisition!(camera::IDSPeakCamera, mode::CaptureMode, what::AbstractString,
                            frames::Union{Nothing,Int} = nothing)
    sdk = camera.sdk
    @lock camera.lock begin
        require_phase(camera, what)
        live = mode === LIVE
        # what the caller asked for, read once: the fields may be edited meanwhile (the panel's menu does), and what
        # is checked is what is sent
        exposure, trigger_mode, explicit = camera.exposure_time, camera.trigger_mode, camera.frame_timeout_s
        line, edge, format = camera.trigger_line, camera.trigger_edge, camera.pixel_format
        analog, digital, wanted = camera.analog_gain, camera.digital_gain, camera.buffer_count
        request, count = camera.frame_rate, frames === nothing ? camera.sequence_length : frames
        roi = CameraROI(camera.roi.x_start, camera.roi.y_start, camera.roi.width, camera.roi.height)
        live || 1 <= count < PEAK_INFINITE ||
            throw(ArgumentError("IDSPeakCamera $(camera.unique_id): sequence_length must be at least 1 and below " *
                                "$(Int(PEAK_INFINITE)), got $count"))
        live || trigger_mode === INTERNAL || explicit !== nothing ||
            throw(ArgumentError("IDSPeakCamera $(camera.unique_id): trigger mode $trigger_mode needs " *
                                "frame_timeout_s: the driver cannot know the period of an external trigger"))
        explicit === nothing || frame_deadline_s(camera, explicit, false)    # refuse a bad timeout before any call
        require_trigger_input(line, edge)
        require_pixel_format(format)
        wanted === nothing || wanted >= 1 ||
            throw(ArgumentError("IDSPeakCamera $(camera.unique_id): buffer_count must be at least 1 or nothing, got $wanted"))
        # the arguments are good; before any library call: a start that fails from here on leaves none of the last
        # sequence's frames readable
        drop_frames!(camera)
        handle = camera.handle
        timed = !live && trigger_mode === INTERNAL
        send_pixel_format!(camera, format)
        send_gains!(camera, analog, digital)
        live ? send_software_trigger!(camera) : send_trigger!(camera, trigger_mode, line, edge)
        send_roi!(camera, roi)
        send_exposure!(camera, exposure, live ? INTERNAL : trigger_mode)
        timed && send_frame_rate!(camera, request)
        refresh_actuals!(camera)                                             # after the last write, the rate included
        layout = read_layout(sdk, handle, camera.unique_id)
        timeout_s = frame_deadline_s(camera, explicit, timed)
        try
            revoke_buffers(sdk, handle)
            let_go_buffers!(camera, handle)
            ring = ring_size(live ? 1 : count, layout.buffer_bytes, wanted, required_buffer_count(sdk, handle))
            for _ in 1:ring
                announce_new_buffer!(camera, layout.buffer_bytes)
            end
        catch
            after_failure(() -> stop_and_revoke!(camera))
            rethrow()
        end
        # the commit, the last step before the camera is told to start
        camera.capture_mode = mode
        camera.layout = layout
        camera.acquisition_id += 1
        id = camera.acquisition_id
        camera.acquiring_mode = mode
        camera.sequence_frames = live ? 0 : count
        camera.frames_read = camera.frames_delivered = camera.triggers_sent = 0
        camera.frame_deadline_s = timeout_s
        set_phase!(camera, :acquiring)
        try
            start_frames(sdk, handle, live ? PEAK_INFINITE : count)
        catch
            after_failure(() -> stop_if_current!(camera, id))
            rethrow()
        end
        return (id, timeout_s)
    end
end

# --- Reading frames ------------------------------------------------------------------------------------------------
# The longest one ask of the library waits, in milliseconds. The camera's lock is held for an ask, so this is also the
# longest an `abort` from another task waits for it. (A shorter wait returns no sooner: see `peak.jl`.)
const WAIT_SLICE_MS = 10

# The deadline of one frame, in whole nanoseconds of the binding's clock: the reading its wait began at, and the
# nanoseconds it is given, converted once (rounded up; `typemax(UInt64)`, never reached, for an infinite timeout or one
# longer than the clock can count). A frame seen at exactly the deadline is in time.
struct FrameDeadline
    started::UInt64
    timeout_ns::UInt64
    timeout_s::Float64                     # as the caller gave it, for the error
end
timeout_ns(seconds::Float64) = (ns = seconds * 1e9; ns >= 18446744073709551615.0 ? typemax(UInt64) : ceil(UInt64, ns))
FrameDeadline(camera::IDSPeakCamera, timeout_s::Real) =
    FrameDeadline(clock_ns(camera.sdk), timeout_ns(Float64(timeout_s)), Float64(timeout_s))
# A frame `getlastframe` read at clock reading `at` is in time for a wait: it was read before the wait began (the
# difference, taken as signed, is not positive), or by the wait's deadline.
in_time(d::FrameDeadline, at::UInt64) =
    (after_start = reinterpret(Int64, at - d.started); after_start <= 0 || UInt64(after_start) <= d.timeout_ns)
# How long the next ask waits: the time left of the deadline, at least a millisecond and at most `WAIT_SLICE_MS`.
function slice_ms(camera::IDSPeakCamera, d::FrameDeadline)
    waited = elapsed_ns(clock_ns(camera.sdk), d.started)
    waited >= d.timeout_ns && return 1
    return clamp(cld(d.timeout_ns - waited, UInt64(1_000_000)), 1, WAIT_SLICE_MS) % Int
end

# What the library counts as lost in the running acquisition, for an error's text, with what to do about the kind of
# loss it counts; empty when the counts cannot be read. A frame that found no free buffer was not read fast enough. A
# frame dropped or incomplete in transfer never reached the computer: the link does not carry the rate (a U3-3040CP
# reports a fastest rate for unpacked 12-bit full frames that USB 3 lost frames at).
function losses_text(camera::IDSPeakCamera)
    try
        lost = acquisition_losses(camera.sdk, camera.handle)
        advice = lost.underrun > 0 ?
                 " Frames were not read fast enough for the $(length(camera.buffers)) buffers: read sooner, or raise " *
                 "buffer_count." :
                 lost.dropped + lost.incomplete > 0 ?
                 " The link did not carry the frames at this rate: lower frame_rate, use a packed pixel_format " *
                 "(Mono10p, Mono12p) or a smaller roi." : ""
        return " The library counts $(lost.underrun) frame(s) that found no free buffer, $(lost.dropped) dropped in " *
               "transfer and $(lost.incomplete) incomplete." * advice
    catch
        return ""
    end
end

# A frame that did not come by its deadline: none came, or one came after it (`late`). When none came in a sequence
# the error also says how many of its frames had come. The caller holds the lock.
function missed(camera::IDSPeakCamera, d::FrameDeadline; late::Bool)
    late && error("IDSPeakCamera $(camera.unique_id): no frame within $(d.timeout_s) s: the frame came after its " *
                  "deadline")
    camera.acquiring_mode === SEQUENCE &&
        error("IDSPeakCamera $(camera.unique_id): no frame within $(d.timeout_s) s, after $(camera.frames_read) of " *
              "the sequence's $(camera.sequence_frames) frames had come." * losses_text(camera))
    error("IDSPeakCamera $(camera.unique_id): no frame within $(d.timeout_s) s")
end

# Check a frame the library returned and decode it into `dest` (a new matrix when it is `nothing`): it must be
# complete, the next frame by the camera's own count (the count starts at 0 with each acquisition, so a gap is frames
# lost), in one of the buffers this driver announced, and of the region and pixel format the start read. The caller
# holds the lock and releases the frame.
function decode_arrived!(camera::IDSPeakCamera, frame::PeakHandle, dest::Union{Nothing,AbstractMatrix{UInt16}})
    sdk, layout, id = camera.sdk, camera.layout, camera.unique_id
    number = frame_id(sdk, frame)
    number == camera.frames_read ||
        error("IDSPeakCamera $id: the camera's frame $number came where frame $(camera.frames_read) was due" *
              (number > camera.frames_read ? ": $(Int(number) - camera.frames_read) frame(s) were lost." : ".") *
              losses_text(camera))
    frame_complete(sdk, frame) || error("IDSPeakCamera $id: frame $number is incomplete." * losses_text(camera))
    address, size = frame_buffer(sdk, frame)
    at = findfirst(b -> pointer(b) == address, camera.buffers)
    at === nothing &&
        error("IDSPeakCamera $id: the library returned a frame in a buffer at $address that this driver has not announced")
    buffer = camera.buffers[at]
    size <= length(buffer) ||
        error("IDSPeakCamera $id: the library reports $size bytes for a buffer of $(length(buffer))")
    roi = frame_roi(sdk, frame)
    got = (Int(roi.offset.x), Int(roi.offset.y), Int(roi.size.width), Int(roi.size.height))
    got == (layout.x_offset, layout.y_offset, layout.width, layout.height) ||
        error("IDSPeakCamera $id: the frame's region is offset $(got[1]), $(got[2]), size $(got[3]) x $(got[4]); " *
              "the start read offset $(layout.x_offset), $(layout.y_offset), size $(layout.width) x $(layout.height)")
    format = pixel_format_name(frame_pixel_format(sdk, frame))
    format == layout.format ||
        error("IDSPeakCamera $id: the frame's pixel format is $format; the start read $(layout.format)")
    return decode_frame!(dest === nothing ? Matrix{UInt16}(undef, layout.height, layout.width) : dest, layout,
                         view(buffer, 1:size))
end

# The next finished frame, decoded into `dest` (a new matrix when it is `nothing`), or `nothing` when none came within
# `wait_ms` and the deadline has not been reached. The caller holds the lock and has checked that its acquisition is
# current. The deadline is decided here, on one clock reading taken right after the wait: a frame that came after it,
# or no frame once it is reached, throws, so no frame that arrives after its deadline is accepted. With `hold`
# (`getlastframe` reading a sequence) the frame is set aside in `pending` for `getdata`, carrying that same reading.
# The frame is released back to the library after it is decoded, whether or not the decode succeeded. When this is the
# last frame of a sequence, the acquisition is stopped here (`stop!`, keeping the frames not yet delivered); a stop
# that fails throws, and this frame is not returned.
@noinline function take_frame!(camera::IDSPeakCamera, dest::Union{Nothing,AbstractMatrix{UInt16}},
                               deadline::FrameDeadline, wait_ms::Integer; hold::Bool = false)
    sdk, handle = camera.sdk, camera.handle
    arrived = wait_frame(sdk, handle, wait_ms)
    read_at = clock_ns(sdk)
    waited = elapsed_ns(read_at, deadline.started)
    if arrived === nothing
        waited >= deadline.timeout_ns && missed(camera, deadline; late = false)
        return nothing
    end
    local image
    try
        waited > deadline.timeout_ns && missed(camera, deadline; late = true)
        image = decode_arrived!(camera, arrived, dest)
    catch
        after_failure(() -> release_frame(sdk, handle, arrived))
        rethrow()
    end
    release_frame(sdk, handle, arrived)
    camera.frames_read += 1
    hold && push!(camera.pending, HeldFrame(image, read_at))
    if camera.acquiring_mode === SEQUENCE && camera.frames_read == camera.sequence_frames
        camera.completed_id = camera.acquisition_id
        stop!(camera; keep = true)
    end
    return image
end

# Whether a frame of acquisition `id` that was read earlier and not delivered can be delivered now: the acquisition is
# running, or it is the sequence that ended at its last frame.
deliverable(camera::IDSPeakCamera, id::Integer) =
    !isempty(camera.pending) && (camera.acquisition_id == id || camera.completed_id == id)

stopped(camera::IDSPeakCamera, what::AbstractString) =
    error("IDSPeakCamera $(camera.unique_id): $what stopped by abort or shutdown, or by another read's failure")

# A held frame is delivered only in the shape the read expects: never copied into a stack, or returned, in another
# layout.
function require_shape(camera::IDSPeakCamera, held::Matrix{UInt16}, shape::Tuple{Int,Int})
    size(held) == shape ||
        throw(DimensionMismatch("IDSPeakCamera $(camera.unique_id): a frame read earlier is $(size(held)); this " *
                                "read's frames are $shape"))
    return held
end

# One look for the next frame, under the lock: the checks, then the frame `getlastframe` read earlier and `getdata` has
# not delivered, else an ask of the library. A held frame is taken only if `getlastframe` read it by this frame's
# deadline (or before the wait began); one read later throws, as a late frame from the library does. Writes the frame
# into `dest` (or returns a new matrix when it is `nothing`); returns `nothing` when no frame is ready. With
# `delivering` the frame is counted as delivered in the same hold of the lock.
@noinline function poll_once(camera::IDSPeakCamera, id::Integer, what::AbstractString, delivering::Bool,
                             dest::Union{Nothing,AbstractMatrix{UInt16}}, deadline::FrameDeadline)
    @lock camera.lock begin
        if deliverable(camera, id)
            held = first(camera.pending)
            in_time(deadline, held.read_at) || missed(camera, deadline; late = true)
            shape = dest === nothing ? (camera.layout.height, camera.layout.width) : size(dest)
            require_shape(camera, held.frame, shape)
            popfirst!(camera.pending)
            frame = dest === nothing ? held.frame : copyto!(dest, held.frame)
        else
            camera.acquisition_id == id || stopped(camera, what)
            frame = take_frame!(camera, dest, deadline, slice_ms(camera, deadline))
        end
        frame !== nothing && delivering && (camera.frames_delivered += 1)
        return frame
    end
end

# Wait for the next frame: ask the library, which waits a short while itself (`WAIT_SLICE_MS`), release the lock, let
# other tasks run, ask again. Each ask decides the deadline on the binding's monotonic clock (`take_frame!`). The lock
# is free between asks, so `abort` from another task runs there.
function wait_for_frame!(camera::IDSPeakCamera, id::Integer, timeout_s::Real, what::AbstractString;
                         delivering::Bool = false, dest::Union{Nothing,AbstractMatrix{UInt16}} = nothing)
    deadline = FrameDeadline(camera, timeout_s)
    while true
        frame = poll_once(camera, id, what, delivering, dest, deadline)
        frame === nothing || return frame
        yield()
    end
end

# --- capture -------------------------------------------------------------------------------------------------------
"""
    capture(camera::IDSPeakCamera) -> Matrix{UInt16}

Acquire one frame and return it as `(height, width)`, indexed `[y, x]`, `[1, 1]` at the top left. Every start sends
again the pixel format, the gains, the trigger, the region of interest, the exposure and, with the internal trigger,
the frame rate (`features` are sent only at `initialize`), reads back what the camera reports (`exposure_time_actual`,
`frame_rate_actual`, the gains) and the frame layout (`layout`), announces its buffers and starts an acquisition of
one frame. The frame is awaited with a deadline fixed before the start: `frame_timeout_s` when set, else
`2 * period + 1` seconds, the period being the longer of the exposure and the cycle time the camera reports. With an
external trigger `frame_timeout_s` is required and `capture` throws without a library call if it is not set.

After the frame is read the acquisition is stopped and the buffers taken back; a stop that fails throws. Any other
failure, the deadline included, stops the acquisition too and then throws the error: a stop that fails as well does
not replace it. A `shutdown` or `abort` from another task while `capture` waits makes `capture` throw without touching
the camera. Never returns `nothing`. Throws unless the camera is idle.
"""
function CameraInterface.capture(camera::IDSPeakCamera)
    id = 0                      # nonzero once the camera may be acquiring: from then on a failure runs the stop
    frame = nothing
    try
        id, timeout_s = start_acquisition!(camera, SINGLE_FRAME, "capture", 1)
        frame = wait_for_frame!(camera, id, timeout_s, "capture")
    catch
        id == 0 || after_failure(() -> stop_if_current!(camera, id))
        rethrow()
    end
    stop_if_current!(camera, id)
    return frame
end

# --- sequence and getdata ------------------------------------------------------------------------------------------
"""
    sequence(camera::IDSPeakCamera)

Start `camera.sequence_length` frames and return; read them with `getdata`. Every start sends every setting, as
`capture` does. With the internal trigger the camera times the frames at `frame_rate`, or at the fastest rate it
reports for the exposure and region when that is `nothing`; a request outside the camera's range throws
`ArgumentError` before the rate is sent. With `EXTERNAL` or `EXTERNAL_EXPOSURE` each frame waits for the trigger line,
and `frame_timeout_s` is required. Each frame is given its deadline from the last one, not from the start.

The driver gives the library `buffer_count` buffers (by default as many as the sequence has frames, up to 512 MiB of
them and never fewer than 8) and the library gives each buffer back for the next frame as the driver reads it. A frame
that finds no free buffer is lost: the driver notices at the next frame it reads, whose number in the camera's own
count is not the one due, stops the acquisition and throws, saying how many were lost. So a sequence that fits in the
buffers can be read as late as you like, and a longer one must be read while it runs.

When the driver takes the last frame from the library, by `getdata` or `getlastframe`, it stops the acquisition and
`is_running` becomes false; the frames not yet delivered stay, and `getdata` returns them until all are delivered. The
next start drops them before its first library call, and so do `abort`, `shutdown` and a `getdata` that fails; a start
refused for its arguments (`sequence_length` below 1, an external trigger without `frame_timeout_s`, a bad
`frame_timeout_s`, `trigger_line`, `trigger_edge`, `pixel_format` or `buffer_count`) throws before the drop and keeps
them. Throws unless the camera is idle.
"""
CameraInterface.sequence(camera::IDSPeakCamera) = (start_acquisition!(camera, SEQUENCE, "sequence"); nothing)

# What a `getdata` call reads, fixed under the lock at its start: what is running, which acquisition, the deadline of
# each frame, the layout, and for a sequence how many frames.
struct ReadPlan
    mode::CaptureMode
    id::Int
    timeout_s::Float64
    layout::FrameLayout
    frames::Int
end

# Plan a `getdata`: `n` frames of a sequence, or every frame not yet delivered when `n` is `nothing` (in a live view,
# the next frame). A sequence that ended at its last frame is still read while it has frames to deliver. Refuses,
# before any library call, when nothing can be read.
function plan_read(camera::IDSPeakCamera, n::Union{Nothing,Integer})
    @lock camera.lock begin
        finished = camera.phase === :idle && camera.completed_id != 0
        finished || require_phase(camera, "getdata"; allowed = (:acquiring,))
        mode = camera.acquiring_mode
        mode === SINGLE_FRAME &&
            error("IDSPeakCamera $(camera.unique_id): getdata refused: a capture is in progress")
        id = finished ? camera.completed_id : camera.acquisition_id
        remaining = camera.sequence_frames - camera.frames_delivered
        if n !== nothing
            mode === SEQUENCE ||
                error("IDSPeakCamera $(camera.unique_id): getdata(camera, n) refused: no sequence is running (this " *
                      "is a live view; read it with getlastframe)")
            n <= remaining ||
                error("IDSPeakCamera $(camera.unique_id): getdata asked for $n frames and $remaining of the " *
                      "sequence's $(camera.sequence_frames) remain")
        end
        return ReadPlan(mode, id, camera.frame_deadline_s, camera.layout, n === nothing ? remaining : n)
    end
end

# Read what `plan` says. A sequence's frames go into a stack allocated here, inside the scope whose failure leaves
# nothing of the sequence readable (`end_failed_read!`) and then throws. Each frame is decoded straight into its place
# in the stack.
function run_read(camera::IDSPeakCamera, plan::ReadPlan, what::AbstractString)
    if plan.mode === LIVE
        frame = read_live(camera, plan.id, plan.timeout_s)
        frame === nothing &&
            error("IDSPeakCamera $(camera.unique_id): $what found the live view stopped, or another reader took " *
                  "the frame it waited for")
        return frame
    end
    try
        layout = plan.layout
        stack = Array{UInt16}(undef, layout.height, layout.width, plan.frames)
        for i in 1:plan.frames
            wait_for_frame!(camera, plan.id, plan.timeout_s, what; delivering = true, dest = view(stack, :, :, i))
        end
        return stack
    catch
        after_failure(() -> end_failed_read!(camera, plan.id))
        rethrow()
    end
end

"""
    getdata(camera::IDSPeakCamera, n::Integer) -> Array{UInt16,3}

The next `n` frames of the sequence, `(height, width, n)` indexed `[y, x, frame]`, in the order the camera took them,
every frame delivered once across calls, `getlastframe` included (a frame it read is delivered here first). The
sequence keeps running: this is how a scan reads a long sequence in bundles while it runs. Waits for each frame with
the deadline fixed at the start, counted from the last frame. When it reads the sequence's last frame the acquisition
stops (see `sequence`), and the frames not yet delivered stay readable here and with `getdata(camera)`. Throws, with no
library call and the sequence left as it was, when there is no sequence to read or fewer than `n` of its frames
remain. A deadline, lost frames, another library error, a stack too large to allocate or an `abort` from another task
stops the acquisition if it is still running, then throws; if the sequence had already ended, the failure drops its
frames not yet delivered instead. Read by one task at a time: two readers split the frames between them.
"""
function CameraInterface.getdata(camera::IDSPeakCamera, n::Integer)
    n >= 1 || throw(ArgumentError("IDSPeakCamera $(camera.unique_id): getdata needs at least one frame, got $n"))
    return run_read(camera, plan_read(camera, n), "getdata")
end

"""
    getdata(camera::IDSPeakCamera) -> Array{UInt16,3} or Matrix{UInt16}

After a `sequence`: every frame of it not yet delivered, `(height, width, frames)` indexed `[y, x, frame]`, read as
`getdata(camera, n)` reads; reading the last frame stops the acquisition (see `sequence`). A stack of zero frames when
all have been delivered, until the next start or `abort`. During a `live` view it returns the next frame,
`(height, width)`, as `getlastframe` does, and leaves the live view running; it throws if that live view is stopped,
or if another reader takes the frame it waited for. Throws, with no library call, when there is nothing to read.
"""
CameraInterface.getdata(camera::IDSPeakCamera) = run_read(camera, plan_read(camera, nothing), "getdata")

# --- live and getlastframe -----------------------------------------------------------------------------------------
"""
    live(camera::IDSPeakCamera)

Start a live view and return; read it with `getlastframe` (or `getdata(camera)`). The camera is set to a software
trigger and started with no end. The software triggers are numbered, and the frame of trigger `k` is the `k`-th the
camera returns: a `getlastframe` that finds no trigger outstanding sends the next one; one that finds another reader's
trigger outstanding sends none and waits for that frame. A reader that stalls loses nothing, every frame is new, and
no trigger is sent twice. The `trigger_mode` field and `sequence_length` are not used and not changed. Throws unless
the camera is idle. `abort` ends the live view.
"""
CameraInterface.live(camera::IDSPeakCamera) = (start_acquisition!(camera, LIVE, "live"); nothing)

# A sequence's `getlastframe`: read what the camera has finished into `pending`, at most one buffer ring's worth per
# call so the lock is never held for long, and return a copy of the newest frame not yet delivered, or `nothing`.
# Between frames the lock is released and other tasks run (`yield`): an `abort` there ends the reading, and a new
# acquisition started there is not read.
function newest_in_sequence(camera::IDSPeakCamera, id::Integer)
    try
        for _ in 1:@lock(camera.lock, max(length(camera.buffers), 1))
            read = @lock camera.lock begin
                camera.acquisition_id == id || break
                take_frame!(camera, nothing, FrameDeadline(camera, Inf), 1; hold = true) !== nothing
            end
            read || break
            yield()
        end
        return @lock camera.lock begin
            deliverable(camera, id) ?
                copy(require_shape(camera, camera.pending[end].frame, (camera.layout.height, camera.layout.width))) :
                nothing
        end
    catch
        after_failure(() -> stop_if_current!(camera, id))
        rethrow()
    end
end

# What `poll_live` returns when there is nothing to wait for. A type of its own, not `false`, so a caller's `isa` test
# removes it from the inferred type of what a live read returns.
struct FrameGone end

# A live view's look at the frame of trigger `k`, in one hold of the lock: `FrameGone()` when this acquisition ended
# or another reader took that frame, `nothing` when the frame is not ready yet and the deadline has not been reached,
# else the frame. A deadline or a failed read stops the acquisition in the same hold, then throws.
@noinline function poll_live(camera::IDSPeakCamera, id::Integer, k::Integer, deadline::FrameDeadline)
    @lock camera.lock begin
        (camera.acquisition_id == id && camera.frames_read < k) || return FrameGone()
        try
            return take_frame!(camera, nothing, deadline, slice_ms(camera, deadline))
        catch
            after_failure(() -> stop!(camera))
            rethrow()
        end
    end
end

# A live view's read: send the next software trigger if none is outstanding, else wait for the outstanding one, which
# another reader sent; then wait for the frame of that trigger within the deadline fixed at the start. Returns the
# frame, or `nothing` when the acquisition ended or another reader took the frame. A failure stops the acquisition if
# it is still this one's, then throws.
function read_live(camera::IDSPeakCamera, id::Integer, timeout_s::Float64)
    try
        k = @lock camera.lock begin
            camera.acquisition_id == id || return nothing
            if camera.frames_read == camera.triggers_sent           # no trigger outstanding: send the next one
                execute_trigger(camera.sdk, camera.handle)
                camera.triggers_sent += 1
            end
            camera.triggers_sent
        end
        deadline = FrameDeadline(camera, timeout_s)
        while true
            frame = poll_live(camera, id, k, deadline)
            frame isa FrameGone && return nothing
            frame === nothing || return frame
            yield()
        end
    catch
        after_failure(() -> stop_if_current!(camera, id))
        rethrow()
    end
end

"""
    getlastframe(camera::IDSPeakCamera) -> Matrix{UInt16} or nothing

The newest frame, `(height, width)` indexed `[y, x]`, `[1, 1]` at the top left, as a copy. In a `live` view it sends
one software trigger and waits for its frame (see `live`), up to the deadline fixed at the start, and returns it, or
`nothing` if another reader took that frame; a deadline or a library error stops the acquisition and throws. During a
`sequence` it does not wait for a frame: it reads what the camera has finished (one ask of the library that finds
nothing takes about 10 ms) and returns the newest frame `getdata` has not yet delivered, or `nothing` when there is
none; it takes nothing from `getdata`, which delivers a frame read here first. Frames read here and not yet delivered
are held in memory until `getdata` delivers them, or the next start or `abort` drops them. A read that takes the
sequence's last frame stops the acquisition (see `sequence`). Returns `nothing`, with no library call, when the camera
is not acquiring a live view or a sequence, and when `abort` or `shutdown` from another task ends the acquisition while
it reads.
"""
function CameraInterface.getlastframe(camera::IDSPeakCamera)
    state = @lock camera.lock begin
        camera.phase === :acquiring && camera.acquiring_mode in (LIVE, SEQUENCE) ?
            (camera.acquisition_id, camera.acquiring_mode, camera.frame_deadline_s) : nothing
    end
    state === nothing && return nothing
    id, mode, timeout_s = state
    return mode === SEQUENCE ? newest_in_sequence(camera, id) : read_live(camera, id, timeout_s)
end

"""
    abort(camera::IDSPeakCamera)

Stop any acquisition and take the buffers back from the library, on an idle camera too (the library's stop succeeds
when nothing is running). A failure of the stop, or of taking the buffers back, throws, the first one if both failed.
The camera is left open and `:idle`, and the frames of a sequence that were read and not delivered are dropped. A task
waiting in `capture` or `getdata` sees its acquisition ended and throws; a `getlastframe` waiting in a live view
returns `nothing`. Throws if the camera is not initialized.
"""
function CameraInterface.abort(camera::IDSPeakCamera)
    @lock camera.lock begin
        require_phase(camera, "abort"; allowed = (:idle, :acquiring))
        stop!(camera)
    end
    return nothing
end

# --- Features and temperature --------------------------------------------------------------------------------------
# The caller's `T` picks the read. A `String` is an enumeration's current entry or, for a feature that is not an
# enumeration, a string feature's text.
const FEATURE_TYPES = (Bool, Int, Float64, String)
read_feature(sdk::PeakBinding, handle::PeakHandle, name::AbstractString, ::Type{Bool}) = get_feature_bool(sdk, handle, name)
read_feature(sdk::PeakBinding, handle::PeakHandle, name::AbstractString, ::Type{Int}) = get_feature_int(sdk, handle, name)
read_feature(sdk::PeakBinding, handle::PeakHandle, name::AbstractString, ::Type{Float64}) = get_feature_float(sdk, handle, name)
function read_feature(sdk::PeakBinding, handle::PeakHandle, name::AbstractString, ::Type{String})
    try
        return get_feature_enum(sdk, handle, name)
    catch e
        e isa IDSPeakError || rethrow()
        return get_feature_string(sdk, handle, name)
    end
end

"""
    IDSPeak.getfeature(camera::IDSPeakCamera, name, T)

Read the camera's GenICam feature `name` as `T`, one of `Bool`, `Int`, `Float64` or `String`. `String` reads an
enumeration's current entry by its name (`"LineSource"` gives `"ExposureActive"`) or a string feature's text
(`"DeviceModelName"`). Throws if the camera has no such feature, it is not readable now, or it is not a `T`. Not
exported.
"""
function getfeature(camera::IDSPeakCamera, name::AbstractString, ::Type{T}) where {T}
    T in FEATURE_TYPES ||
        throw(ArgumentError("getfeature: T must be Bool, Int, Float64 or String, got $T"))
    @lock camera.lock begin
        require_phase(camera, "getfeature"; allowed = (:idle, :acquiring))
        sdk, handle = camera.sdk, camera.handle
        access = feature_access(sdk, handle, name)
        access_supported(access) ||
            error("IDSPeakCamera $(camera.unique_id): feature $name is not implemented by this camera")
        access_readable(access) ||
            error("IDSPeakCamera $(camera.unique_id): feature $name is not readable now")
        return read_feature(sdk, handle, name, T)
    end
end

"""
    IDSPeak.setfeature!(camera::IDSPeakCamera, name, value)

Set the camera's GenICam feature `name` by the Julia type of `value` (`Bool`, `Integer`, `AbstractFloat`, or `String`
for an enumeration's entry) and return the value read back; `export_state` then reports that value. A feature picked
by a selector is set after its selector: `setfeature!(camera, "LineSelector", "Line1")`, then
`setfeature!(camera, "LineSource", "ExposureActive")`. Only while the camera is idle; throws if the camera has no such
feature or will not write it now, or if the read-back differs. Throws `ArgumentError`, with no library call, for a
feature the driver sets itself (the region, the pixel format, the exposure, the frame rate, the gain, the trigger,
binning, decimation, mirroring): use the camera's fields and setters for those. Not exported.
"""
function setfeature!(camera::IDSPeakCamera, name::AbstractString, value)
    require_settable_feature(name)
    require_feature_value(name, value)
    @lock camera.lock begin
        require_phase(camera, "setfeature!")
        sdk, handle = camera.sdk, camera.handle
        got = with_feature_writes(sdk, handle) do
            write_feature!(camera, name, value isa AbstractString ? String(value) : value)
        end
        camera.feature_values[String(name)] = got
        refresh_actuals!(camera)                 # the write may have changed the timing
        return got
    end
end

"""
    IDSPeak.temperature(camera::IDSPeakCamera) -> Float64

The camera's temperature in degrees Celsius (its `DeviceTemperature` feature; the mainboard's on a U3-3040CP, which
has no sensor cooling). Throws if the camera is not initialized or has no such feature. Not exported.
"""
function temperature(camera::IDSPeakCamera)
    @lock camera.lock begin
        require_phase(camera, "temperature"; allowed = (:idle, :acquiring))
        sdk, handle = camera.sdk, camera.handle
        access_readable(feature_access(sdk, handle, "DeviceTemperature")) ||
            error("IDSPeakCamera $(camera.unique_id): this camera has no readable DeviceTemperature")
        return get_feature_float(sdk, handle, "DeviceTemperature")
    end
end

# --- export_state --------------------------------------------------------------------------------------------------
"""
    export_state(camera::IDSPeakCamera) -> (attributes, nothing, children)

The camera's state for `save_h5`, all attributes HDF5-safe: the identity (`unique_id`, `serial`, `model`, `product`,
`firmware_version`, `sdk_version`), the sensor (`camera_format_x_pixels`, `camera_format_y_pixels`,
`camera_format_pixelsize`), what was requested (`exposure_time`, `frame_rate_requested` (`NaN` when not set), `roi_x`,
`roi_y`, `roi_width`, `roi_height`, `roi_origin` (1), `capture_mode`, `trigger_mode`, `trigger_line`, `trigger_edge`,
`pixel_format`, `analog_gain`, `digital_gain`, `sequence_length`, `frame_timeout_s` and `buffer_count` (`NaN` and 0
when not set), one `feature.<Name>` per feature given in `features` or set with `IDSPeak.setfeature!`, as last read
back), what the camera reported (`exposure_time_actual`, `frame_rate_actual`, `analog_gain_actual`,
`digital_gain_actual`, `temperature_c`, `temperature_fresh`) and the driver's state (`phase`, `is_running`). A
temperature that could not be read is `NaN` with `temperature_fresh = false`; it never makes the export throw. `data`
is `nothing`; `children` is empty.
"""
function export_state(camera::IDSPeakCamera)
    celsius, fresh = NaN, false
    @lock camera.lock begin
        if camera.phase !== :closed
            try
                celsius = temperature(camera)
                fresh = true
            catch
                celsius = NaN
            end
        end
        attributes = Dict{String,Any}(
            "unique_id" => camera.unique_id,
            "serial" => camera.serial,
            "model" => get(camera.info, "model", ""),
            "product" => get(camera.info, "product", ""),
            "firmware_version" => get(camera.info, "firmware_version", ""),
            "sdk_version" => get(camera.info, "sdk_version", ""),
            "camera_format_x_pixels" => camera.camera_format.x_pixels,
            "camera_format_y_pixels" => camera.camera_format.y_pixels,
            "camera_format_pixelsize" => camera.camera_format.pixelsize,
            "exposure_time" => camera.exposure_time,
            "exposure_time_actual" => camera.exposure_time_actual,
            "frame_rate_requested" => camera.frame_rate === nothing ? NaN : camera.frame_rate,
            "frame_rate_actual" => camera.frame_rate_actual,
            "roi_x" => camera.roi.x_start,
            "roi_y" => camera.roi.y_start,
            "roi_width" => camera.roi.width,
            "roi_height" => camera.roi.height,
            "roi_origin" => 1,
            "capture_mode" => string(camera.capture_mode),
            "trigger_mode" => string(camera.trigger_mode),
            "trigger_line" => camera.trigger_line,
            "trigger_edge" => string(camera.trigger_edge),
            "pixel_format" => camera.pixel_format,
            "analog_gain" => camera.analog_gain,
            "analog_gain_actual" => camera.analog_gain_actual,
            "digital_gain" => camera.digital_gain,
            "digital_gain_actual" => camera.digital_gain_actual,
            "sequence_length" => camera.sequence_length,
            "frame_timeout_s" => camera.frame_timeout_s === nothing ? NaN : camera.frame_timeout_s,
            "buffer_count" => camera.buffer_count === nothing ? 0 : camera.buffer_count,
            "temperature_c" => celsius,
            "temperature_fresh" => fresh,
            "phase" => string(camera.phase),
            "is_running" => camera.is_running,
        )
        for (name, value) in camera.feature_values
            attributes["feature.$name"] = value
        end
        return (attributes, nothing, Dict{String,Any}())
    end
end
