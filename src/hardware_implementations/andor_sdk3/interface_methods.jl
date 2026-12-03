# The camera interface for `AndorSDK3Camera`: lifecycle, the three setters, `capture`, `sequence`, `getdata`, `live`,
# `getlastframe`, `abort` and `export_state`, plus the module's own functions `list_cameras`, `sensor_temperature`,
# `getfeature` and `setfeature!`.

const LINUX_NO_CAMERA_HINT =
    "On Linux a camera that does not open is usually the missing libusb-1.0-0-dev package (the SDK opens the " *
    "unversioned libusb-1.0.so, which Ubuntu installs only with that package) or a low USB memory limit: " *
    "/sys/module/usbcore/parameters/usbfs_memory_mb should be 1000 (Andor's USB configuration notes)."

# --- Finding a camera ------------------------------------------------------------------------------------------
# The call that failed, as the library answered it: an index that opened but would not say its serial is not "could not open".
describe_failure(e::AndorSDK3Error) =
    "$(e.call)$(isempty(e.feature) ? "" : "(\"$(e.feature)\")") failed: $(e.name) ($(e.code))"

# Andor's simulated cameras name themselves "SIMCAM ..."; they open without the USB setup a real camera needs, so a
# listing of nothing else says nothing about that setup.
is_simulated(model::AbstractString) = startswith(uppercase(model), "SIM")

"""
    AndorSDK3.list_cameras(sdk = AndorSDK3.AtCore()) -> Vector{NamedTuple}

The cameras the library lists, as `(index, model, serial)`: each is opened to read them and closed again. A camera
that another object in this process holds is listed from that object's record without being opened, and an index that
will not open or read (another program holds it, `AT_ERR_DEVICEINUSE`) is listed with the call that failed and its code in
place of its model; if a later step fails too, the first failure is thrown. It initializes the library if this process has not
and never finalizes it, and it holds the process's record of open handles for its whole run, so no other `initialize`
or `list_cameras` opens an index meanwhile. Not exported.
"""
function list_cameras(sdk::SDK3Binding = AtCore())
    @lock REGISTRY_LOCK begin
        use_library!(sdk)
        rows = NamedTuple{(:index, :model, :serial),Tuple{Int,String,String}}[]
        first_failure = nothing
        try
            count = get_int(sdk, AT_HANDLE_SYSTEM, "DeviceCount")
            for index in 0:count-1
                at = held_at(sdk, index)
                if at !== nothing
                    held = open_handles(sdk)[at]
                    push!(rows, (index = index, model = held.model, serial = held.serial))
                    continue
                end
                look = probe_index!(sdk, index)
                look.failure === nothing || first_failure !== nothing || (first_failure = look.failure)
                push!(rows, look.failure === nothing ? (index = index, model = look.model, serial = look.serial) :
                            (index = index, model = "<$(describe_failure(look.failure))>", serial = ""))
            end
        catch e
            # the rows cannot be returned: an index's failure, which came first, is the one thrown
            (e isa AndorSDK3Error && first_failure !== nothing) || rethrow()
            throw(first_failure)
        end
        return rows
    end
end

# Find the camera whose serial is `camera.serial`, take its handle over (`camera.handle`) and return its model. Cameras
# this process already holds are never opened again; the ones opened to look are closed. Throws, listing what was
# found, with one line for each index. Holds the record of open handles throughout, so no other opener can take an
# index between the look and the take-over.
function find_camera!(camera::AndorSDK3Camera)
    sdk = camera.sdk
    @lock REGISTRY_LOCK begin
        count = get_int(sdk, AT_HANDLE_SYSTEM, "DeviceCount")
        is_implemented(sdk, AT_HANDLE_SYSTEM, "SoftwareVersion") &&
            (camera.info["sdk_version"] = get_string(sdk, AT_HANDLE_SYSTEM, "SoftwareVersion"))
        any(h -> h.serial == camera.serial, open_handles(sdk)) &&
            error("AndorSDK3Camera $(camera.unique_id): the camera with serial $(camera.serial) is already open in this process")
        found = String[]
        real_seen = 0
        in_use = false
        for index in 0:count-1
            at = held_at(sdk, index)
            if at !== nothing
                other = open_handles(sdk)[at]
                is_simulated(other.model) || (real_seen += 1)
                push!(found, "index $index: $(other.model), serial $(other.serial) (open in this process)")
                continue
            end
            look = probe_index!(sdk, index, camera.serial)
            if look.failure !== nothing
                in_use |= look.failure.code == AT_ERR_DEVICEINUSE
                push!(found, "index $index: $(describe_failure(look.failure))")
                continue
            end
            is_simulated(look.model) || (real_seen += 1)
            if look.handle != AT_HANDLE_UNINITIALISED
                push!(open_handles(sdk), HeldHandle(index, look.handle, look.serial, look.model))
                camera.handle = look.handle
                return look.model
            end
            push!(found, "index $index: $(look.model), serial $(look.serial)")
        end
        message = "AndorSDK3Camera $(camera.unique_id): no camera with serial $(camera.serial); the library lists " *
                  "$count camera(s)" * (isempty(found) ? "." : ":\n  " * join(found, "\n  "))
        Sys.islinux() && !in_use && real_seen == 0 && (message *= "\n" * LINUX_NO_CAMERA_HINT)
        error(message)
    end
end

# --- Lifecycle -------------------------------------------------------------------------------------------------
"""
    initialize(camera::AndorSDK3Camera)

Initialize the library if this process has not, open the camera whose serial is `camera.serial`, read what it reports
(model, firmware, interface, sensor size and pixel size into `info` and `camera_format`, and whether it has a
`SoftwareTrigger` command, which `live` needs), send the driver's defaults (binning 1 x 1,
one accumulation, metadata off, the AOI not vertically centred, `SensorCooling` as `cooling`; each skipped when the
camera does not implement it), then each of `features` in order with a read-back, then the trigger mode, the exposure
(none in `EXTERNAL_EXPOSURE`, where the pulse sets it) and the region of interest. Throws when no camera has that serial, listing the cameras found (and, on Linux, when
nothing real opened, naming the two usual causes), and when the camera is already initialized. A `roi` that is not the
default zero-size one is sent as given and refused as `setroi!` refuses it. On Linux, with the real library, every
operation that may open an index first refuses (throws, rather than letting the library crash the process) when
Andor's scratch files in `/tmp` exist and belong to another account; the message names each file and its owner, and the
same operation refuses a 32-bit Julia before the library is loaded. A failure at any step closes what was opened
before it is rethrown, so `initialize` can be called again; a failure of that cleanup does not replace the error
thrown. If the close failed, the camera stays open (`:idle`, holding its handle) and `shutdown` retries it. The library
is initialized once per process and finalized at exit, never by `shutdown`.
"""
function initialize(camera::AndorSDK3Camera)
    @lock camera.lock begin
        camera.phase === :closed ||
            error("AndorSDK3Camera $(camera.unique_id): initialize refused: the camera is already open; call " *
                  "`shutdown` first")
        try
            use_library!(camera.sdk)
            model = find_camera!(camera)
            open_camera_state!(camera, model)
            set_phase!(camera, :idle)
        catch
            after_failure(() -> close_held!(camera))
            # the close failed: the camera is still open, and `shutdown` retries it
            camera.handle == AT_HANDLE_UNINITIALISED || set_phase!(camera, :idle)
            rethrow()
        end
    end
    return nothing
end

# What `initialize` does once the camera is open: read it, apply the driver's defaults and the caller's features, and
# send the three settings.
function open_camera_state!(camera::AndorSDK3Camera, model::AbstractString)
    sdk, handle = camera.sdk, camera.handle
    camera.info["model"] = model
    camera.info["serial"] = camera.serial
    for (key, feature) in (("firmware_version", "FirmwareVersion"), ("interface_type", "InterfaceType"))
        camera.info[key] = is_implemented(sdk, handle, feature) ? get_string(sdk, handle, feature) : ""
    end
    # whether `live` can run is a fact about the camera, read once so that `live` can refuse before any library call
    camera.software_trigger = is_implemented(sdk, handle, "SoftwareTrigger")
    width = get_int(sdk, handle, "SensorWidth")
    height = get_int(sdk, handle, "SensorHeight")
    pixelsize = get_float(sdk, handle, "PixelWidth")
    for feature in ("AOILeft", "AOITop")
        get_int_min(sdk, handle, feature) == 1 ||
            error("AndorSDK3Camera $(camera.unique_id): $feature starts at $(get_int_min(sdk, handle, feature)), " *
                  "not 1; this driver's ROI origin is 1")
    end
    camera.camera_format = CameraFormat(width, height, pixelsize, NaN, "SCMOS")
    set_default!(sdk, handle, "AOIHBin", 1)
    set_default!(sdk, handle, "AOIVBin", 1)
    # a model with one binning feature and not the pair (Neo): the option string, which setfeature! refuses as ours
    is_implemented(sdk, handle, "AOIHBin") && is_implemented(sdk, handle, "AOIVBin") ||
        set_default!(sdk, handle, "AOIBinning", "1x1")
    set_default!(sdk, handle, "AccumulateCount", 1)
    set_default!(sdk, handle, "MetadataEnable", false)
    set_default!(sdk, handle, "VerticallyCentreAOI", false)
    set_default!(sdk, handle, "SensorCooling", camera.cooling)
    empty!(camera.feature_values)
    for (name, value) in camera.features
        # `features` is a mutable vector: a name pushed after construction is checked here
        require_settable_feature(name)
        require_feature_value(name, value)
        is_implemented(sdk, handle, name) ||
            error("AndorSDK3Camera $(camera.unique_id): feature $name is not implemented by this camera")
        camera.feature_values[normalize_feature_name(name)] = String(name) => set_feature!(sdk, handle, name, value)
    end
    # only the documented unset region (zero width and height, the default) means the full sensor
    if camera.roi.width == 0 && camera.roi.height == 0
        camera.roi = CameraROI(1, 1, width, height)
    end
    send_trigger_mode!(camera)
    send_exposure!(camera)
    send_roi!(camera)
    refresh_actuals!(camera)
    return nothing
end

"""
    shutdown(camera::AndorSDK3Camera)

Stop any acquisition and close the camera. The library stays initialized: it is finalized once, at exit. The close is
attempted even when the stop failed; the first failure is thrown at the end. When the close
succeeded the camera is `:closed`, its handle cleared, and `initialize` may be called again. When the close failed the
camera keeps its handle and its record of the open index, and stays open (`:idle`): calling
`shutdown` again retries the close, and no listing opens that index meanwhile. `shutdown` replaces the
acquisition a `capture` in another task is waiting for, so that task throws and does not touch the closed camera.
"""
function shutdown(camera::AndorSDK3Camera)
    @lock camera.lock begin
        camera.acquisition_id += 1
        failure = nothing
        for step in Function[() -> camera.phase === :acquiring && stop!(camera), () -> close_held!(camera)]
            try
                step()
            catch e
                failure === nothing && (failure = e)
            end
        end
        camera.handle == AT_HANDLE_UNINITIALISED && set_phase!(camera, :closed)
        failure === nothing || throw(failure)
    end
    return nothing
end

# --- The three setters -----------------------------------------------------------------------------------------
# Each sender takes the value to send: a setter passes the camera's field, `capture` the one it read at its start.
# The trigger mode goes first: with `External Exposure` the pulse sets the exposure and the camera does not write
# `ExposureTime` (AT_SetFloat answers AT_ERR_NOTWRITABLE; found with a USB 3 Zyla, SDK3 3.15.30175), so that mode sends
# none. Going first also takes a camera that is already in that mode out of it before an exposure is sent.
function send_exposure!(camera::AndorSDK3Camera, exposure::Float64 = camera.exposure_time,
                        mode::TriggerMode = camera.trigger_mode)
    mode === EXTERNAL_EXPOSURE && return nothing
    sdk, handle = camera.sdk, camera.handle
    low = get_float_min(sdk, handle, "ExposureTime")
    high = get_float_max(sdk, handle, "ExposureTime")
    low <= exposure <= high ||
        throw(ArgumentError("AndorSDK3Camera $(camera.unique_id): exposure_time $exposure s is outside " *
                            "the camera's range $low to $high s"))
    set_float(sdk, handle, "ExposureTime", exposure)
    return nothing
end

# What the camera reports about the exposure it will use and the pixels it will send, read after every setting that can
# change it (the setters, `setfeature!`, and `capture` after its last write): the limits and values of the timing
# features depend on the others (M3 p.16). `ReadoutTime` is absent on Andor's simulated camera.
function refresh_actuals!(camera::AndorSDK3Camera)
    sdk, handle = camera.sdk, camera.handle
    camera.exposure_time_actual = get_float(sdk, handle, "ExposureTime")
    camera.readout_time_s = is_implemented(sdk, handle, "ReadoutTime") ? get_float(sdk, handle, "ReadoutTime") : NaN
    camera.pixel_encoding = get_enum_string(sdk, handle, "PixelEncoding")
    return nothing
end

"""
    setexposuretime!(camera::AndorSDK3Camera)

Send `camera.exposure_time` (seconds) and read back what the camera set into `exposure_time_actual`; the request is
never overwritten. An exposure outside the camera's range throws `ArgumentError` naming the range, with no set.
With `trigger_mode` `EXTERNAL_EXPOSURE` it throws, with no library call: the exposure comes from the trigger pulse.
Only while the camera is idle.
"""
function CameraInterface.setexposuretime!(camera::AndorSDK3Camera)
    @lock camera.lock begin
        require_phase(camera, "setexposuretime!")
        camera.trigger_mode === EXTERNAL_EXPOSURE &&
            error("AndorSDK3Camera $(camera.unique_id): setexposuretime! refused: with trigger mode EXTERNAL_EXPOSURE " *
                  "the exposure comes from the trigger pulse, and the camera does not write ExposureTime")
        send_exposure!(camera)
        refresh_actuals!(camera)
    end
    return nothing
end

# The AOI is sent in Andor's order, width, left, height, top (M3 p.39), each within the range the camera reports,
# then read back. A difference throws and leaves `roi` as the caller wrote it.
function send_roi!(camera::AndorSDK3Camera, roi::CameraROI = camera.roi)
    sdk, handle = camera.sdk, camera.handle
    format = camera.camera_format
    (roi.width >= 1 && roi.height >= 1 && roi.x_start >= 1 && roi.y_start >= 1 &&
     roi.x_start + roi.width - 1 <= format.x_pixels && roi.y_start + roi.height - 1 <= format.y_pixels) ||
        throw(ArgumentError("AndorSDK3Camera $(camera.unique_id): roi (x_start $(roi.x_start), y_start $(roi.y_start), " *
                            "width $(roi.width), height $(roi.height)) is not inside the $(format.x_pixels) x " *
                            "$(format.y_pixels) sensor (origin 1)"))
    request = ("AOIWidth" => roi.width, "AOILeft" => roi.x_start, "AOIHeight" => roi.height, "AOITop" => roi.y_start)
    for (feature, value) in request
        low = get_int_min(sdk, handle, feature)
        high = get_int_max(sdk, handle, feature)
        low <= value <= high ||
            throw(ArgumentError("AndorSDK3Camera $(camera.unique_id): $feature $value is outside the camera's " *
                                "range $low to $high"))
        set_int(sdk, handle, feature, value)
    end
    for (feature, value) in request
        got = get_int(sdk, handle, feature)
        got == value || error("AndorSDK3Camera $(camera.unique_id): $feature set to $value but the camera reports $got")
    end
    return nothing
end

"""
    setroi!(camera::AndorSDK3Camera)

Send `camera.roi` (sensor pixels, origin 1) as `AOIWidth`, `AOILeft`, `AOIHeight`, `AOITop`, in Andor's order, and read
each back. A region outside the sensor or a feature's range throws `ArgumentError`; a read-back that differs throws.
`roi` is unchanged either way. Only while the camera is idle.
"""
function CameraInterface.setroi!(camera::AndorSDK3Camera)
    @lock camera.lock begin
        require_phase(camera, "setroi!")
        send_roi!(camera)
        refresh_actuals!(camera)
    end
    return nothing
end

send_trigger_mode!(camera::AndorSDK3Camera, mode::TriggerMode = camera.trigger_mode) =
    send_trigger_option!(camera, TRIGGER_MODE_STRINGS[mode])

# Send one of the camera's `TriggerMode` option strings and read it back. `live` sends one that is not a `TriggerMode`.
function send_trigger_option!(camera::AndorSDK3Camera, option::String)
    sdk, handle = camera.sdk, camera.handle
    try
        set_enum_string(sdk, handle, "TriggerMode", option)
    catch e
        e isa AndorSDK3Error || rethrow()
        # the options are a courtesy: if they cannot be read the refusal still says so
        options = try
            join(enum_options(sdk, handle, "TriggerMode"), ", ")
        catch e2
            e2 isa AndorSDK3Error || rethrow()
            "(could not be read)"
        end
        error("AndorSDK3Camera $(camera.unique_id): the camera refused trigger mode \"$option\": " *
              "$(sprint(showerror, e)); its options are: $options")
    end
    got = get_enum_string(sdk, handle, "TriggerMode")
    got == option ||
        error("AndorSDK3Camera $(camera.unique_id): TriggerMode set to \"$option\" but the camera reports \"$got\"")
    return nothing
end

"""
    settriggermode!(camera::AndorSDK3Camera)

Send `camera.trigger_mode` as the camera's `TriggerMode` string (`"Internal"`, `"External"`, `"External Start"` or
`"External Exposure"`) and read it back. A refusal throws, listing the camera's options. Only while the camera is idle.
"""
function CameraInterface.settriggermode!(camera::AndorSDK3Camera)
    @lock camera.lock begin
        require_phase(camera, "settriggermode!")
        send_trigger_mode!(camera)
        refresh_actuals!(camera)
    end
    return nothing
end

# --- Starting an acquisition -----------------------------------------------------------------------------------
# Seconds a frame is given, read once before the start. With `explicit` (the `frame_timeout_s` the caller set, read at
# the start) set, that. Otherwise `2 * period + 1`,
# where the period is the longer of the camera's cycle time (the reciprocal of `FrameRate`) and its exposure plus
# readout, as the camera reported them (plan 3.1, rule 6). With an external trigger the driver cannot know the period,
# so a start requires `frame_timeout_s`. The caller holds the lock.
function frame_deadline_s(camera::AndorSDK3Camera, explicit::Union{Nothing,Float64})
    if explicit !== nothing
        (isfinite(explicit) && explicit > 0) ||
            throw(ArgumentError("AndorSDK3Camera $(camera.unique_id): frame_timeout_s must be a positive number of " *
                                "seconds, got $explicit"))
        return explicit
    end
    sdk, handle = camera.sdk, camera.handle
    period = camera.exposure_time_actual + (isnan(camera.readout_time_s) ? 0.0 : camera.readout_time_s)
    if is_implemented(sdk, handle, "FrameRate")
        rate = get_float(sdk, handle, "FrameRate")
        isfinite(rate) && rate > 0 && (period = max(period, 1 / rate))
    end
    timeout = 2 * period + 1                    # a reported rate of 1e-308 makes the period large and this infinite
    (isfinite(period) && period >= 0 && isfinite(timeout)) ||
        error("AndorSDK3Camera $(camera.unique_id): the camera reports a period of $period s, which gives no usable " *
              "deadline; set frame_timeout_s")
    return timeout
end

# The frame rate of a sequence, sent after the exposure and the region, which the maximum depends on. With the internal
# trigger and a camera that says `FrameRate` is writable (an external trigger takes the rate away, M3 p.20-21), the
# request, or the maximum when there is none, is sent; then the rate the camera reports is read back. `NaN` when the
# camera has no `FrameRate`. A request outside the camera's range throws `ArgumentError`, with no set. The caller holds
# the lock.
function send_frame_rate!(camera::AndorSDK3Camera, request::Union{Nothing,Float64}, mode::TriggerMode)
    sdk, handle = camera.sdk, camera.handle
    is_implemented(sdk, handle, "FrameRate") || return NaN
    if mode === INTERNAL && is_writable(sdk, handle, "FrameRate")
        low = get_float_min(sdk, handle, "FrameRate")
        high = get_float_max(sdk, handle, "FrameRate")
        rate = request === nothing ? high : request
        (isfinite(rate) && low <= rate <= high) ||
            throw(ArgumentError("AndorSDK3Camera $(camera.unique_id): frame_rate $rate Hz is outside the camera's " *
                                "range $low to $high Hz"))
        set_float(sdk, handle, "FrameRate", rate)
    end
    return get_float(sdk, handle, "FrameRate")
end

# The buffers of a ring: half a second of frames, at least 8, and never more than the sequence has (plan 4.1). A
# rate the camera did not report (`NaN`) leaves the 8.
ring_size(frames::Integer, rate::Real) = min(frames, max(8, isfinite(rate) ? ceil(Int, rate / 2) : 0))

# Queue `buffer`, which the camera already holds, again.
function queue_existing!(camera::AndorSDK3Camera, buffer::Vector{UInt8})
    queue_buffer(camera.sdk, camera.handle, pointer(buffer), camera.layout.image_size_bytes)
    push!(camera.queued, pointer(buffer))
    camera.frames_queued += 1
    return nothing
end

# Make one more buffer, keep it, and queue it.
function queue_new_buffer!(camera::AndorSDK3Camera)
    buffer = Vector{UInt8}(undef, camera.layout.image_size_bytes)
    # The library refuses an address that is not on an 8-byte boundary (M3 p.19, p.45); do not rely on
    # how Julia aligns arrays.
    UInt(pointer(buffer)) % 8 == 0 ||
        error("AndorSDK3Camera $(camera.unique_id): a $(camera.layout.image_size_bytes)-byte buffer is not 8-byte aligned")
    push!(camera.buffers, buffer)
    queue_existing!(camera, buffer)
    return buffer
end

# What `capture`, `sequence` and `live` share, under the lock: read the request once, check it, send every setting
# (the trigger mode, the exposure, the region, the cycle, and for a sequence the frame rate), read back what the camera
# reports and the layout of the frame, fix the deadline, then flush, queue the buffers and start. Returns the new
# acquisition's id and the seconds each frame is given. A failure after the camera began (the phase is `:acquiring`)
# runs the stop and then throws the first error. `frames` is the sequence's length, from `sequence_length` when it is
# `nothing`; a capture is one frame and a live view none (it queues its buffer in `getlastframe`).
function start_acquisition!(camera::AndorSDK3Camera, mode::CaptureMode, what::AbstractString,
                            frames::Union{Nothing,Int} = nothing)
    sdk = camera.sdk
    @lock camera.lock begin
        require_phase(camera, what)
        live = mode === LIVE
        live && !camera.software_trigger &&
            error("AndorSDK3Camera $(camera.unique_id): live refused: this camera has no SoftwareTrigger command, " *
                  "which live view uses to take one frame at a time (Andor's simulated camera has none)")
        # what the caller asked for, read once: the fields may be edited meanwhile (the panel's menu does), and
        # what is checked is what is sent
        exposure, trigger_mode, explicit = camera.exposure_time, camera.trigger_mode, camera.frame_timeout_s
        request, count = camera.frame_rate, frames === nothing ? camera.sequence_length : frames
        roi = CameraROI(camera.roi.x_start, camera.roi.y_start, camera.roi.width, camera.roi.height)
        count >= 1 || throw(ArgumentError("AndorSDK3Camera $(camera.unique_id): sequence_length must be at least 1, " *
                                          "got $count"))
        live || trigger_mode === INTERNAL || explicit !== nothing ||
            throw(ArgumentError("AndorSDK3Camera $(camera.unique_id): trigger mode $trigger_mode needs " *
                                "frame_timeout_s: the driver cannot know the period of an external trigger"))
        explicit === nothing || frame_deadline_s(camera, explicit)           # refuse a bad timeout before any call
        # the trigger mode first, then the exposure (none in External Exposure, where the pulse sets it; a software
        # trigger exposes for ExposureTime), then the region
        live ? send_trigger_option!(camera, SOFTWARE_TRIGGER_OPTION) : send_trigger_mode!(camera, trigger_mode)
        send_exposure!(camera, exposure, live ? INTERNAL : trigger_mode)
        send_roi!(camera, roi)
        camera.capture_mode = mode
        set_feature!(sdk, camera.handle, "CycleMode", live ? "Continuous" : "Fixed")
        live || set_feature!(sdk, camera.handle, "FrameCount", count)
        rate = NaN
        if mode === SEQUENCE
            rate = send_frame_rate!(camera, request, trigger_mode)
            camera.frame_rate_actual = rate
        end
        refresh_actuals!(camera)                                             # after the last write
        layout = read_layout(sdk, camera.handle, camera.unique_id)
        require_decodable(layout, camera.unique_id)
        camera.layout = layout
        timeout_s = frame_deadline_s(camera, explicit)
        camera.acquisition_id += 1
        id = camera.acquisition_id
        camera.acquiring_mode = mode
        camera.sequence_frames = live ? 0 : count
        camera.frames_queued = camera.frames_read = camera.frames_delivered = 0
        empty!(camera.pending)
        camera.frame_deadline_s = timeout_s
        set_phase!(camera, :acquiring)
        try
            flush_buffers(sdk, camera.handle)
            drop_buffers!(camera)
            live || for _ in 1:ring_size(count, rate)
                queue_new_buffer!(camera)
            end
            command(sdk, camera.handle, "AcquisitionStart")
        catch
            after_failure(() -> stop_if_current!(camera, id))
            rethrow()
        end
        return (id, timeout_s)
    end
end

# --- Reading frames --------------------------------------------------------------------------------------------
# What the library answers when the reader fell behind: the camera's own memory is full and, on a Zyla, its acquisition
# has ended (H3:`AT_ERR_HARDWARE_OVERFLOW`; ZF p.1). The caller holds the lock.
function poll_or_overflow(camera::AndorSDK3Camera)
    try
        return poll_buffer(camera.sdk, camera.handle)
    catch e
        (e isa AndorSDK3Error && e.code == AT_ERR_HARDWARE_OVERFLOW) || rethrow()
        error("AndorSDK3Camera $(camera.unique_id): the camera overflowed its own memory after $(camera.frames_read) " *
              "frames read: the reader was too slow ($(sprint(showerror, e)))")
    end
end

# The next finished frame, decoded, or `nothing` when none is ready. The caller holds the lock and has checked that
# its acquisition is current. The buffer is queued again while frames remain to come, after the frame is decoded. A
# sequence whose frames have all been read asks the library nothing.
@noinline function take_frame!(camera::AndorSDK3Camera)
    camera.acquiring_mode === SEQUENCE && camera.frames_read >= camera.sequence_frames && return nothing
    arrived = poll_or_overflow(camera)
    arrived === nothing && return nothing
    address, size = arrived
    index = address in camera.queued ? findfirst(b -> pointer(b) == address, camera.buffers) : nothing
    index === nothing &&
        error("AndorSDK3Camera $(camera.unique_id): the library returned a buffer at $address that this " *
              "driver never queued")
    size == camera.layout.image_size_bytes ||
        error("AndorSDK3Camera $(camera.unique_id): the library returned $size bytes for a frame of " *
              "$(camera.layout.image_size_bytes)")
    buffer = camera.buffers[index]
    frame = decode_frame(camera.layout, buffer, camera.unique_id)
    delete!(camera.queued, address)
    camera.frames_read += 1
    camera.frames_queued < camera.sequence_frames && queue_existing!(camera, buffer)
    return frame
end

# One look for the next frame, under the lock: the checks, then the frame `getlastframe` read earlier and `getdata` has
# not delivered, else a poll. Returns `nothing` when no frame is ready. With `delivering` the frame is counted as
# delivered in the same hold of the lock, so a reader that was replaced never counts a frame of the new acquisition.
# (Kept out of `wait_for_frame!`'s loop, and not inlined: Julia 1.11.9 compiled the same code inline into
# `Unreachable reached` when the poll threw.)
@noinline function poll_once(camera::AndorSDK3Camera, id::Integer, what::AbstractString, delivering::Bool)
    @lock camera.lock begin
        camera.acquisition_id == id ||
            error("AndorSDK3Camera $(camera.unique_id): $what stopped by abort or shutdown")
        frame = isempty(camera.pending) ? take_frame!(camera) : popfirst!(camera.pending)
        frame !== nothing && delivering && (camera.frames_delivered += 1)
        return frame
    end
end

# Poll for the next frame: ask the library a question that returns at once, release the lock, `sleep`, ask again, until
# the deadline on the binding's monotonic clock. The lock is free between polls, so `abort` from another task runs there.
function wait_for_frame!(camera::AndorSDK3Camera, id::Integer, timeout_s::Real, what::AbstractString;
                         delivering::Bool = false)
    started = clock_ns(camera.sdk)
    while true
        frame = poll_once(camera, id, what, delivering)
        frame === nothing || return frame
        elapsed_s(clock_ns(camera.sdk), started) > timeout_s &&
            error("AndorSDK3Camera $(camera.unique_id): no frame within $timeout_s s")
        sleep(0.001)
    end
end

# --- capture ---------------------------------------------------------------------------------------------------
"""
    capture(camera::AndorSDK3Camera) -> Matrix{UInt16}

Acquire one frame and return it as `(height, width)`, indexed `[y, x]`, `[1, 1]` at the top left, with the camera's row
padding dropped. Every start sends every setting (trigger mode, exposure, region of interest; no exposure in `EXTERNAL_EXPOSURE`,
where the pulse sets it), sets a fixed cycle of one frame, then reads back what the camera reports (`exposure_time_actual`, `readout_time_s`, `pixel_encoding`) and
the frame layout (`layout`), flushes the library's queues, queues one buffer and starts. The frame
is awaited by polling, with a deadline fixed before the start (`frame_timeout_s`, which must be a positive number
when set, else `2 * period + 1` seconds, the period being the longer of the cycle time and exposure plus readout);
with an external trigger `frame_timeout_s` is required and `capture` throws without a library call if it is not set.

After the frame is read the acquisition is stopped (`AcquisitionStop`, `AT_Flush`, as Andor's single-frame example
does), and a stop that fails throws. Any
other failure, the deadline included, stops the acquisition too and then throws the error: a stop that fails as well
does not replace it. The exposure, region, trigger mode and timeout are read once at the start and that one set is
checked and sent. A `shutdown` or `abort` from another task while `capture` waits makes `capture`
throw without touching the camera. Never returns `nothing`. Throws unless the camera is idle.
"""
function CameraInterface.capture(camera::AndorSDK3Camera)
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

# --- sequence and getdata --------------------------------------------------------------------------------------
"""
    sequence(camera::AndorSDK3Camera)

Start `camera.sequence_length` frames on a fixed cycle and return; read them with `getdata`. Every start sends every
setting, as `capture` does, then sets `FrameCount` and, with the internal trigger and a camera that says `FrameRate` is
writable, the frame rate: `frame_rate`, or the fastest the camera reports when it is `nothing`, a request outside the
camera's range throwing `ArgumentError` with no set. The rate the camera reports is read back into `frame_rate_actual`.
The driver queues a ring of `min(N, max(8, ceil(frame_rate_actual / 2)))` buffers, about half a second of frames, and
queues each buffer again as it is read while frames remain to come, so a sequence of any length uses the ring's memory
and arrives in order. A sequence that does not fit the ring needs a reader: if `getdata` or `getlastframe` falls behind,
the camera overflows its own memory and the next read stops the acquisition and throws, saying how many frames it had.
With an external trigger `frame_timeout_s` is required, as for `capture`. Each frame is given its deadline from the
last one, not from the start. The sequence runs, and `is_running` stays true, until `getdata(camera)` or `abort`
stops it, even after the camera has delivered its last frame. Throws unless the camera is idle; a failure after the start
began stops the acquisition and throws the first error.
"""
CameraInterface.sequence(camera::AndorSDK3Camera) = (start_acquisition!(camera, SEQUENCE, "sequence"); nothing)

# Refuse a read when the camera is not acquiring, before any library call; returns what is running.
function require_acquiring(camera::AndorSDK3Camera, what::AbstractString)
    require_phase(camera, what; allowed = (:acquiring,))
    camera.acquiring_mode === SINGLE_FRAME &&
        error("AndorSDK3Camera $(camera.unique_id): $what refused: a capture is in progress")
    return camera.acquiring_mode
end

# Read `n` frames into a stack, each given `timeout_s`, counting them as delivered. A failure, an `abort` from
# another task included, stops the acquisition if it is still this one's, then throws.
function read_frames!(camera::AndorSDK3Camera, id::Integer, n::Integer, timeout_s::Real, layout::FrameLayout,
                      what::AbstractString)
    stack = Array{UInt16}(undef, layout.height, layout.width, n)
    try
        for i in 1:n
            stack[:, :, i] = wait_for_frame!(camera, id, timeout_s, what; delivering = true)
        end
    catch
        after_failure(() -> stop_if_current!(camera, id))
        rethrow()
    end
    return stack
end

"""
    getdata(camera::AndorSDK3Camera, n::Integer) -> Array{UInt16,3}

The next `n` frames of the running sequence, `(height, width, n)` indexed `[y, x, frame]`, in the order the camera
took them, every frame delivered once across calls, `getlastframe` included (a frame it read is delivered here first).
The sequence keeps running: this is how a scan reads a long sequence in bundles while it runs. Waits for each frame
by polling with the deadline fixed at the start, from the last frame. Throws, with no library call and the sequence
left running, when no sequence is running or fewer than `n` frames of it remain. A deadline, an overflow of the camera's
memory, another library error or an `abort` from another task stops the acquisition if it is still this one's, then
throws. Read by one task at a time: two readers split the frames between them.
"""
function CameraInterface.getdata(camera::AndorSDK3Camera, n::Integer)
    n >= 1 || throw(ArgumentError("AndorSDK3Camera $(camera.unique_id): getdata needs at least one frame, got $n"))
    id, timeout_s, layout = @lock camera.lock begin
        require_acquiring(camera, "getdata") === SEQUENCE ||
            error("AndorSDK3Camera $(camera.unique_id): getdata(camera, n) refused: no sequence is running (this is " *
                  "a live view; read it with getlastframe)")
        remaining = camera.sequence_frames - camera.frames_delivered
        n <= remaining ||
            error("AndorSDK3Camera $(camera.unique_id): getdata asked for $n frames and $remaining of the " *
                  "sequence's $(camera.sequence_frames) remain")
        (camera.acquisition_id, camera.frame_deadline_s, camera.layout)
    end
    return read_frames!(camera, id, n, timeout_s, layout, "getdata")
end

"""
    getdata(camera::AndorSDK3Camera) -> Array{UInt16,3} or Matrix{UInt16}

After a `sequence`: every frame of it not yet delivered, `(height, width, frames)` indexed `[y, x, frame]`, then the
stop (`AcquisitionStop`, `AT_Flush`), which leaves the camera idle. A stack of zero frames when `getdata(camera, n)` has
delivered them all. Reads as `getdata(camera, n)` does. A stop that fails after the frames were read throws, and the
frames are not returned. During a `live` view it returns the next frame as `getlastframe` does, `(height, width)`,
and leaves the live view running. Throws, with no library call, when the camera is not acquiring.
"""
function CameraInterface.getdata(camera::AndorSDK3Camera)
    mode, id, timeout_s, layout, remaining = @lock camera.lock begin
        mode = require_acquiring(camera, "getdata")
        (mode, camera.acquisition_id, camera.frame_deadline_s, camera.layout,
         camera.sequence_frames - camera.frames_delivered)
    end
    if mode === LIVE
        frame = CameraInterface.getlastframe(camera)
        frame === nothing &&
            error("AndorSDK3Camera $(camera.unique_id): getdata found the live view stopped by abort or shutdown")
        return frame
    end
    stack = read_frames!(camera, id, remaining, timeout_s, layout, "getdata")
    stop_if_current!(camera, id)
    return stack
end

# --- live and getlastframe -------------------------------------------------------------------------------------
"""
    live(camera::AndorSDK3Camera)

Start a live view and return; read it with `getlastframe` (or `getdata(camera)`). The camera is set to
`TriggerMode` `"Software"` (sent first, then the exposure and the region of interest) and `CycleMode` `"Continuous"`,
and started
with no buffer queued: each `getlastframe` queues one buffer, sends `SoftwareTrigger` and waits for that frame, so a
reader that stalls cannot make the camera overflow and every frame is new. The `trigger_mode` field is not used and
not changed. Throws, before any library call, on a camera that has no `SoftwareTrigger` command (Andor's simulated
camera); `AndorSDK3.getfeature` cannot make one. Throws unless the camera is idle. `abort` ends the live view.
"""
CameraInterface.live(camera::AndorSDK3Camera) = (start_acquisition!(camera, LIVE, "live"); nothing)

# A sequence's `getlastframe`: read what the camera has finished into `pending` (at most one ring's worth, so the
# lock is never held for long), and return a copy of the newest frame not yet delivered, or `nothing`.
function newest_in_sequence(camera::AndorSDK3Camera, id::Integer)
    try
        for _ in 1:@lock(camera.lock, length(camera.buffers))
            read = @lock camera.lock begin
                camera.acquisition_id == id || return nothing
                frame = take_frame!(camera)
                frame === nothing ? false : (push!(camera.pending, frame); true)
            end
            read || break
        end
        return @lock camera.lock begin
            camera.acquisition_id == id && !isempty(camera.pending) ? copy(camera.pending[end]) : nothing
        end
    catch
        after_failure(() -> stop_if_current!(camera, id))
        rethrow()
    end
end

# A live view's look at its frame: `nothing` when it is not ready yet, `false` when this acquisition was replaced or
# another reader took the frame this one was waiting for, else the frame.
@noinline function poll_live(camera::AndorSDK3Camera, id::Integer, buffer::Vector{UInt8})
    @lock camera.lock begin
        camera.acquisition_id == id || return false
        frame = take_frame!(camera)
        frame === nothing || return frame
        return pointer(buffer) in camera.queued ? nothing : false
    end
end

# A live view's `getlastframe`: queue the buffer unless it is still queued (a trigger already sent is waited for, never
# sent twice), send the software trigger, and poll for the frame within the deadline fixed at the start.
function newest_in_live(camera::AndorSDK3Camera, id::Integer, timeout_s::Float64)
    try
        buffer = @lock camera.lock begin
            camera.acquisition_id == id || return nothing
            fresh = isempty(camera.buffers) || !(pointer(camera.buffers[1]) in camera.queued)
            buffer = isempty(camera.buffers) ? queue_new_buffer!(camera) :
                     (fresh ? (queue_existing!(camera, camera.buffers[1]); camera.buffers[1]) : camera.buffers[1])
            fresh && command(camera.sdk, camera.handle, "SoftwareTrigger")
            buffer
        end
        started = clock_ns(camera.sdk)
        while true
            frame = poll_live(camera, id, buffer)
            frame === false && return nothing
            frame === nothing || return frame
            elapsed_s(clock_ns(camera.sdk), started) > timeout_s &&
                error("AndorSDK3Camera $(camera.unique_id): no frame within $timeout_s s")
            sleep(0.001)
        end
    catch
        after_failure(() -> stop_if_current!(camera, id))
        rethrow()
    end
end

"""
    getlastframe(camera::AndorSDK3Camera) -> Matrix{UInt16} or nothing

The newest frame, `(height, width)` indexed `[y, x]`, `[1, 1]` at the top left, as a copy. In a `live` view it takes
one new frame by software trigger (see `live`), waiting up to the deadline fixed at the start; a deadline, a library
error or an unknown buffer stops the acquisition and throws. During a `sequence` it waits for nothing: it reads what the
camera has finished and returns the newest frame `getdata` has not yet delivered, or `nothing` when there is none; it
takes nothing from `getdata`, which delivers a frame read here first. Frames read here and not yet delivered are held in
memory until `getdata` or `abort`. Returns `nothing`, with no library call, when the camera is not acquiring a live view
or a sequence, and when `abort` or `shutdown` from another task replaces the acquisition while it waits: the shared panel
reads frames in a loop that a closing window stops with `abort`.
"""
function CameraInterface.getlastframe(camera::AndorSDK3Camera)
    state = @lock camera.lock begin
        camera.phase === :acquiring && camera.acquiring_mode in (LIVE, SEQUENCE) ?
            (camera.acquisition_id, camera.acquiring_mode, camera.frame_deadline_s) : nothing
    end
    state === nothing && return nothing
    id, mode, timeout_s = state
    return mode === SEQUENCE ? newest_in_sequence(camera, id) : newest_in_live(camera, id, timeout_s)
end

"""
    abort(camera::AndorSDK3Camera)

Stop any acquisition: `AcquisitionStop`, then `AT_Flush` whatever the stop answered. During an acquisition the stop is
always sent, even if a fixed cycle has already ended; on an idle camera it is sent only when
`CameraAcquiring` reads true, so `abort` on an idle camera sends no stop. The camera is left open and `:idle`, and the
frames of a sequence that were read and not delivered are dropped. A call that fails is thrown, the first one if both did.
A task waiting in `capture` or `getdata` sees the acquisition replaced and throws; a `getlastframe` waiting in a live view
returns `nothing`. Throws if the camera is not initialized.
"""
function CameraInterface.abort(camera::AndorSDK3Camera)
    @lock camera.lock begin
        require_phase(camera, "abort"; allowed = (:idle, :acquiring))
        camera.acquisition_id += 1
        # an acquisition the driver started is always stopped, as Andor's examples do, even when its fixed cycle has
        # ended by itself; only an idle camera asks the library first
        stop!(camera; only_if_acquiring = camera.phase === :idle)
    end
    return nothing
end

# --- Features and temperature ----------------------------------------------------------------------------------
# The camera has no call that says a feature's type, so the caller's `T` picks the read.
const FEATURE_TYPES = (Bool, Int, Float64, String)
read_feature(sdk::SDK3Binding, handle::Integer, name::AbstractString, ::Type{Bool}) = get_bool(sdk, handle, name)
read_feature(sdk::SDK3Binding, handle::Integer, name::AbstractString, ::Type{Int}) = get_int(sdk, handle, name)
read_feature(sdk::SDK3Binding, handle::Integer, name::AbstractString, ::Type{Float64}) = get_float(sdk, handle, name)
read_feature(sdk::SDK3Binding, handle::Integer, name::AbstractString, ::Type{String}) = get_enum_string(sdk, handle, name)

"""
    AndorSDK3.getfeature(camera::AndorSDK3Camera, name, T)

Read the feature `name` as `T`, one of `Bool`, `Int`, `Float64` or `String`. `String` reads an enumerated feature's
current option as its string; the camera has no call that says a feature's type, so the caller's `T` does. Throws if the
feature is not implemented or not readable. Not exported.
"""
function getfeature(camera::AndorSDK3Camera, name::AbstractString, ::Type{T}) where {T}
    T in FEATURE_TYPES ||
        throw(ArgumentError("getfeature: T must be Bool, Int, Float64 or String, got $T"))
    @lock camera.lock begin
        require_phase(camera, "getfeature"; allowed = (:idle, :acquiring))
        sdk, handle = camera.sdk, camera.handle
        is_implemented(sdk, handle, name) ||
            error("AndorSDK3Camera $(camera.unique_id): feature $name is not implemented by this camera")
        is_readable(sdk, handle, name) ||
            error("AndorSDK3Camera $(camera.unique_id): feature $name is not readable now")
        return read_feature(sdk, handle, name, T)
    end
end

"""
    AndorSDK3.setfeature!(camera::AndorSDK3Camera, name, value)

Set the feature `name` by the Julia type of `value` (`Bool`, `Integer`, `AbstractFloat`, or `String` for an enumerated
option) and return the value read back; `export_state` then reports that value, with the exposure, readout time and
pixel encoding the camera reports after the write. Only while the camera is idle; throws if
the feature is not implemented or not writable, or if the read-back differs. Throws `ArgumentError`, with no library
call, for a feature the driver sets itself (the area of interest and binning, `ExposureTime`, `FrameRate`,
`FrameCount`, `CycleMode`, `TriggerMode`, `AccumulateCount`, `MetadataEnable`, `VerticallyCentreAOI`): use the camera's
fields and setters for those. Not exported.
"""
function setfeature!(camera::AndorSDK3Camera, name::AbstractString, value)
    require_settable_feature(name)
    require_feature_value(name, value)
    @lock camera.lock begin
        require_phase(camera, "setfeature!")
        sdk, handle = camera.sdk, camera.handle
        is_implemented(sdk, handle, name) ||
            error("AndorSDK3Camera $(camera.unique_id): feature $name is not implemented by this camera")
        is_writable(sdk, handle, name) ||
            error("AndorSDK3Camera $(camera.unique_id): feature $name is not writable now")
        got = set_feature!(sdk, handle, name, value isa AbstractString ? String(value) : value)
        camera.feature_values[normalize_feature_name(name)] = String(name) => got
        refresh_actuals!(camera)                 # the write may have changed the timing or the pixel encoding
        return got
    end
end

"""
    AndorSDK3.sensor_temperature(camera::AndorSDK3Camera) -> (celsius::Float64, status::String)

The sensor temperature and the cooler's status string (`"Cooler Off"`, `"Stabilised"`, `"Cooling"`, `"Drift"`,
`"Not Stabilised"`, `"Fault"`; `""` when the camera has no `TemperatureStatus`). The driver never waits for the
temperature: how long to wait is the instrument's decision. Throws if the camera is not initialized or has no
`SensorTemperature`. Not exported.
"""
function sensor_temperature(camera::AndorSDK3Camera)
    @lock camera.lock begin
        require_phase(camera, "sensor_temperature"; allowed = (:idle, :acquiring))
        sdk, handle = camera.sdk, camera.handle
        is_implemented(sdk, handle, "SensorTemperature") ||
            error("AndorSDK3Camera $(camera.unique_id): this camera has no SensorTemperature")
        celsius = get_float(sdk, handle, "SensorTemperature")
        status = is_implemented(sdk, handle, "TemperatureStatus") ? get_enum_string(sdk, handle, "TemperatureStatus") : ""
        return (celsius, status)
    end
end

# --- export_state ----------------------------------------------------------------------------------------------
"""
    export_state(camera::AndorSDK3Camera) -> (attributes, nothing, children)

The camera's state for `save_h5`, all attributes HDF5-safe: the identity (`unique_id`, `serial`, `model`,
`firmware_version`, `interface_type`, `sdk_version`), the sensor (`camera_format_x_pixels`, `camera_format_y_pixels`,
`camera_format_pixelsize`), what was requested (`exposure_time`, `frame_rate_requested` (`NaN` when not set), `roi_x`, `roi_y`, `roi_width`, `roi_height`, `roi_origin`
(1), `capture_mode`, `trigger_mode`, `sequence_length`, `frame_timeout_s`, `cooling_requested`, one `feature.<Name>` per
feature given in `features` or set with `AndorSDK3.setfeature!`, as last read back, under the spelling it was last set with) and what the camera reported
(`exposure_time_actual`, `frame_rate_actual` (`NaN` before the first `sequence`), `readout_time_s`, `pixel_encoding`, `sensor_temperature_c`, `temperature_status`,
`temperature_fresh`), and the driver's state (`phase`, `is_running`). A temperature that could not be read is `NaN` with `temperature_fresh = false`; it
never makes the export throw. `data` is `nothing`; `children` is empty.
"""
function export_state(camera::AndorSDK3Camera)
    celsius, status, fresh = NaN, "", false
    @lock camera.lock begin
        if camera.phase !== :closed
            try
                celsius, status = sensor_temperature(camera)
                fresh = true
            catch
                celsius, status = NaN, ""
            end
        end
        attributes = Dict{String,Any}(
            "unique_id" => camera.unique_id,
            "serial" => camera.serial,
            "model" => get(camera.info, "model", ""),
            "firmware_version" => get(camera.info, "firmware_version", ""),
            "interface_type" => get(camera.info, "interface_type", ""),
            "sdk_version" => get(camera.info, "sdk_version", ""),
            "camera_format_x_pixels" => camera.camera_format.x_pixels,
            "camera_format_y_pixels" => camera.camera_format.y_pixels,
            "camera_format_pixelsize" => camera.camera_format.pixelsize,
            "exposure_time" => camera.exposure_time,
            "exposure_time_actual" => camera.exposure_time_actual,
            "frame_rate_requested" => camera.frame_rate === nothing ? NaN : camera.frame_rate,
            "frame_rate_actual" => camera.frame_rate_actual,
            "readout_time_s" => camera.readout_time_s,
            "roi_x" => camera.roi.x_start,
            "roi_y" => camera.roi.y_start,
            "roi_width" => camera.roi.width,
            "roi_height" => camera.roi.height,
            "roi_origin" => 1,
            "capture_mode" => string(camera.capture_mode),
            "trigger_mode" => string(camera.trigger_mode),
            "sequence_length" => camera.sequence_length,
            "frame_timeout_s" => camera.frame_timeout_s === nothing ? NaN : camera.frame_timeout_s,
            "pixel_encoding" => camera.pixel_encoding,
            "cooling_requested" => camera.cooling,
            "sensor_temperature_c" => celsius,
            "temperature_status" => status,
            "temperature_fresh" => fresh,
            "phase" => string(camera.phase),
            "is_running" => camera.is_running,
        )
        for (name, value) in values(camera.feature_values)
            attributes["feature.$name"] = value
        end
        return (attributes, nothing, Dict{String,Any}())
    end
end
