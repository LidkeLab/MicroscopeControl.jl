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

The cameras the library lists, as `(index, model, serial)`: each is opened to read them and closed again. A camera that
another object in this process holds is listed from that object's record without being opened, and an index that will
not open or read (another program holds it, `AT_ERR_DEVICEINUSE`) is listed with the call that failed and its code in
place of its model; if a later step fails too, the first failure is thrown. It initializes the library if this process
has not and never finalizes it; once the exit hook has finalized it, it throws with no library call. It holds the
process's record of open handles for its whole run, so no other `initialize` or `list_cameras` opens an index meanwhile.
Not exported.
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

# Initialize the library if this process has not, find the camera whose serial is `camera.serial`, take its handle over
# (`camera.handle`) and return its model. Cameras this process already holds are never opened again; the ones opened to
# look are closed. Throws, listing what was found, with one line for each index. Holds the record of open handles
# throughout, so no other opener can take an index between the look and the take-over, and the exit hook cannot
# finalize the library between its initialization and the open.
function find_camera!(camera::AndorSDK3Camera)
    sdk = camera.sdk
    @lock REGISTRY_LOCK begin
        use_library!(sdk)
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

Initialize the library if this process has not, open the camera whose serial is `camera.serial`, read what it
reports (model, firmware, interface, sensor size and pixel size into `info` and `camera_format`, and whether it has a
`SoftwareTrigger` command, which `live` needs), send the driver's defaults (binning 1 x 1, one accumulation, metadata
off, the AOI not vertically centered, `SensorCooling` as `cooling`; each skipped when the camera does not implement
it), then each of `features` in order with a read-back, then the trigger mode, the exposure (none in
`EXTERNAL_EXPOSURE`, where the pulse sets it) and the region of interest. Throws when no camera has that serial,
listing the cameras found (and, on Linux, when nothing real opened, naming the two usual causes), and when the camera
is already initialized. A `roi` that is not the default zero-size one is sent as given and refused as `setroi!`
refuses it. On Linux, with the real library, every
operation that may open an index first refuses (throws, rather than letting the library crash the process) when
Andor's scratch files in `/tmp` exist and belong to another account; the message names each file and its owner, and the
same operation refuses a 32-bit Julia before the library is loaded. A failure at any step closes what was opened
before it is rethrown, so `initialize` can be called again; a failure of that cleanup does not replace the error
thrown. If the close failed, the camera stays open (`:idle`, holding its handle) and `shutdown` retries it. The library
is initialized once per process and never finalized by `shutdown`; once the exit hook has finalized it, `initialize`
throws with no library call.
"""
function initialize(camera::AndorSDK3Camera)
    @lock camera.lock begin
        camera.phase === :closed ||
            error("AndorSDK3Camera $(camera.unique_id): initialize refused: the camera is already open; call " *
                  "`shutdown` first")
        try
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
    # the mode is read once: the exposure is sent, or not, by the mode that was sent (the panel may edit the field)
    mode = camera.trigger_mode
    send_trigger_mode!(camera, mode)
    send_exposure!(camera, camera.exposure_time, mode)
    send_roi!(camera)
    refresh_actuals!(camera)
    return nothing
end

"""
    shutdown(camera::AndorSDK3Camera)

Stop any acquisition and close the camera; the frames of a finished sequence not yet delivered are dropped. The
library stays initialized: the exit hook finalizes it, if no camera is open then. The stop follows `abort`'s rule.
The close is attempted even when the stop failed; the first failure is thrown at the end. When the close
succeeded the camera is `:closed`, its handle cleared, and `initialize` may be called again. When the close failed the
camera keeps its handle and its record of the open index, and stays open (`:idle`): calling `shutdown` again retries
the close, and no listing opens that index meanwhile. `shutdown` replaces the acquisition a `capture` in another task
is waiting for, so that task throws and does not touch the closed camera.
"""
function shutdown(camera::AndorSDK3Camera)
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

# What the camera reports about the exposure it will use, its rate and the pixels it will send, read after every setting
# that can change it (`initialize`, the setters, `setfeature!`, and every start after its last write): the limits and
# values of the timing features depend on the others (M3 p.16). `ReadoutTime` is absent on Andor's simulated camera;
# `FrameRate` is read where it is implemented and readable, and is `NaN` elsewhere.
function refresh_actuals!(camera::AndorSDK3Camera)
    sdk, handle = camera.sdk, camera.handle
    camera.exposure_time_actual = get_float(sdk, handle, "ExposureTime")
    camera.readout_time_s = is_implemented(sdk, handle, "ReadoutTime") ? get_float(sdk, handle, "ReadoutTime") : NaN
    camera.frame_rate_actual = is_implemented(sdk, handle, "FrameRate") && is_readable(sdk, handle, "FrameRate") ?
                               get_float(sdk, handle, "FrameRate") : NaN
    camera.pixel_encoding = get_enum_string(sdk, handle, "PixelEncoding")
    return nothing
end

"""
    setexposuretime!(camera::AndorSDK3Camera)

Send `camera.exposure_time` (seconds) and read back what the camera set into `exposure_time_actual`; the request is
never overwritten. An exposure outside the camera's range throws `ArgumentError` naming the range, with no set.
In External Exposure the trigger pulse sets the exposure and the camera does not write `ExposureTime`, so it throws
instead of sending one: with no library call when `trigger_mode` is `EXTERNAL_EXPOSURE`, and otherwise when the
camera's `TriggerMode`, read first, is still External Exposure (`trigger_mode` was changed and not yet sent, or the
camera refused it); `settriggermode!` or the next start sends `trigger_mode` and changes it. Only while the camera
is idle.
"""
function CameraInterface.setexposuretime!(camera::AndorSDK3Camera)
    @lock camera.lock begin
        require_phase(camera, "setexposuretime!")
        mode = camera.trigger_mode
        mode === EXTERNAL_EXPOSURE &&
            error("AndorSDK3Camera $(camera.unique_id): setexposuretime! refused: with trigger mode " *
                  "EXTERNAL_EXPOSURE the exposure comes from the trigger pulse, and the camera does not write " *
                  "ExposureTime")
        # the field is a request; the camera is in the mode last sent, which may still be External Exposure
        get_enum_string(camera.sdk, camera.handle, "TriggerMode") == TRIGGER_MODE_STRINGS[EXTERNAL_EXPOSURE] &&
            error("AndorSDK3Camera $(camera.unique_id): setexposuretime! refused: the camera is in trigger mode " *
                  "\"External Exposure\", where the trigger pulse sets the exposure and the camera does not write " *
                  "ExposureTime; `settriggermode!` or the next start sends trigger_mode $mode and changes it")
        send_exposure!(camera, camera.exposure_time, mode)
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
# Seconds a frame is given, fixed before the start. With `explicit` (the `frame_timeout_s` the caller set, read at
# the start) set, that. Otherwise `2 * period + 1`,
# where the period is the longer of the camera's cycle time (the reciprocal of the `FrameRate` that `refresh_actuals!`
# read into `frame_rate_actual`) and its exposure plus readout, as the camera reported them (plan 3.1, rule 6). Where
# the rate is `NaN` (not implemented or not readable) the period is exposure plus readout; nothing is read from the
# library here. With an external trigger the driver cannot know the period, so a start requires `frame_timeout_s`.
# The caller holds the lock.
function frame_deadline_s(camera::AndorSDK3Camera, explicit::Union{Nothing,Float64})
    if explicit !== nothing
        (isfinite(explicit) && explicit > 0) ||
            throw(ArgumentError("AndorSDK3Camera $(camera.unique_id): frame_timeout_s must be a positive number of " *
                                "seconds, got $explicit"))
        return explicit
    end
    period = camera.exposure_time_actual + (isnan(camera.readout_time_s) ? 0.0 : camera.readout_time_s)
    rate = camera.frame_rate_actual
    isfinite(rate) && rate > 0 && (period = max(period, 1 / rate))
    timeout = 2 * period + 1                    # a reported rate of 1e-308 makes the period large and this infinite
    (isfinite(period) && period >= 0 && isfinite(timeout)) ||
        error("AndorSDK3Camera $(camera.unique_id): the camera reports a period of $period s, which gives no usable " *
              "deadline; set frame_timeout_s")
    return timeout
end

# The frame rate of a sequence, sent after the exposure and the region, which the maximum depends on. With the internal
# trigger and a camera that says `FrameRate` is writable (an external trigger takes the rate away, M3 p.20-21), the
# request, or the maximum when there is none, is sent; `refresh_actuals!` then reads what the camera settled on. A
# request outside the camera's range throws `ArgumentError` before the rate is sent (the settings before it have been
# sent by then). The caller holds the lock.
function send_frame_rate!(camera::AndorSDK3Camera, request::Union{Nothing,Float64}, mode::TriggerMode)
    sdk, handle = camera.sdk, camera.handle
    is_implemented(sdk, handle, "FrameRate") || return nothing
    if mode === INTERNAL && is_writable(sdk, handle, "FrameRate")
        low = get_float_min(sdk, handle, "FrameRate")
        high = get_float_max(sdk, handle, "FrameRate")
        rate = request === nothing ? high : request
        (isfinite(rate) && low <= rate <= high) ||
            throw(ArgumentError("AndorSDK3Camera $(camera.unique_id): frame_rate $rate Hz is outside the camera's " *
                                "range $low to $high Hz"))
        set_float(sdk, handle, "FrameRate", rate)
    end
    return nothing
end

# The buffers of a ring: half a second of frames, at least 8, and never more than the sequence has (plan 4.1). A
# rate the camera did not report (`NaN`) leaves the 8.
ring_size(frames::Integer, rate::Real) = min(frames, max(8, isfinite(rate) ? ceil(Int, rate / 2) : 0))

# Queue `buffer`, which the camera already holds, again (`bytes` long: the image size of the layout it is queued for).
# It is rooted first: from the queuing on, the library may write into it whatever happens to the camera. The caller
# counts the queuing (`frames_queued`) where it counts.
function queue_existing!(camera::AndorSDK3Camera, buffer::Vector{UInt8}, bytes::Int = camera.layout.image_size_bytes)
    root_buffer!(camera.sdk, camera.handle, buffer)
    queue_buffer(camera.sdk, camera.handle, pointer(buffer), bytes)
    push!(camera.queued, pointer(buffer))
    return nothing
end

# Make one more buffer of `bytes`, keep it, and queue it.
function queue_new_buffer!(camera::AndorSDK3Camera, bytes::Int = camera.layout.image_size_bytes)
    buffer = Vector{UInt8}(undef, bytes)
    # The library refuses an address that is not on an 8-byte boundary (M3 p.19, p.45); do not rely on
    # how Julia aligns arrays.
    UInt(pointer(buffer)) % 8 == 0 ||
        error("AndorSDK3Camera $(camera.unique_id): a $bytes-byte buffer is not 8-byte aligned")
    push!(camera.buffers, buffer)
    queue_existing!(camera, buffer, bytes)
    return buffer
end

# What `capture`, `sequence` and `live` share, under the lock: read the request once and check it, drop the last
# sequence's undelivered frames, send every setting (the trigger mode, the exposure, the region, the cycle, and for a
# sequence the frame rate), read back what the camera reports and the layout of the frame, fix the deadline, flush the
# library's queues and queue the ring for the new layout, then commit the new layout and acquisition state together
# and start. A start whose arguments are refused throws before the drop, with no library call, and keeps a finished
# sequence's frames. Any other failure before the commit leaves the driver's layout and acquisition state as they were
# after the drop; what was queued by then is given back by `stop_and_flush!`. Returns the new acquisition's id and the
# seconds each frame is given. A failure of the start command itself (the phase is `:acquiring`) runs the stop and then
# throws the first error. `frames` is the sequence's length, from `sequence_length` when it is `nothing`; a capture is
# one frame and a live view none (it queues its buffer in `getlastframe`).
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
        live || count >= 1 ||                                                # a live view takes no frame count
            throw(ArgumentError("AndorSDK3Camera $(camera.unique_id): sequence_length must be at least 1, got $count"))
        live || trigger_mode === INTERNAL || explicit !== nothing ||
            throw(ArgumentError("AndorSDK3Camera $(camera.unique_id): trigger mode $trigger_mode needs " *
                                "frame_timeout_s: the driver cannot know the period of an external trigger"))
        explicit === nothing || frame_deadline_s(camera, explicit)           # refuse a bad timeout before any call
        # the arguments are good; before any library call: a start that fails from here on leaves none of the last
        # sequence's frames readable
        drop_frames!(camera)
        # the trigger mode first, then the exposure (none in External Exposure, where the pulse sets it; a software
        # trigger exposes for ExposureTime), then the region
        live ? send_trigger_option!(camera, SOFTWARE_TRIGGER_OPTION) : send_trigger_mode!(camera, trigger_mode)
        send_exposure!(camera, exposure, live ? INTERNAL : trigger_mode)
        send_roi!(camera, roi)
        set_feature!(sdk, camera.handle, "CycleMode", live ? "Continuous" : "Fixed")
        live || set_feature!(sdk, camera.handle, "FrameCount", count)
        mode === SEQUENCE && send_frame_rate!(camera, request, trigger_mode)
        refresh_actuals!(camera)                                             # after the last write, the rate included
        layout = read_layout(sdk, camera.handle, camera.unique_id)
        require_decodable(layout, camera.unique_id)
        timeout_s = frame_deadline_s(camera, explicit)
        ring = live ? 0 : ring_size(count, camera.frame_rate_actual)
        try
            flush_buffers(sdk, camera.handle)
            let_go_buffers!(camera, camera.handle)
            for _ in 1:ring
                queue_new_buffer!(camera, layout.image_size_bytes)
            end
        catch
            after_failure(() -> stop_and_flush!(camera))
            rethrow()
        end
        # the commit, the last step before the camera is told to start
        camera.capture_mode = mode
        camera.layout = layout
        camera.acquisition_id += 1
        id = camera.acquisition_id
        camera.acquiring_mode = mode
        camera.sequence_frames = live ? 0 : count
        camera.frames_queued = ring
        camera.frames_read = camera.frames_delivered = camera.triggers_sent = 0
        camera.frame_deadline_s = timeout_s
        set_phase!(camera, :acquiring)
        try
            command(sdk, camera.handle, "AcquisitionStart")
        catch
            after_failure(() -> stop_if_current!(camera, id))
            rethrow()
        end
        return (id, timeout_s)
    end
end

# --- Reading frames --------------------------------------------------------------------------------------------
# What the library answers, by the manual and the header, when frames were not read or not transferred fast enough
# and the camera's own memory is full (H3:`AT_ERR_HARDWARE_OVERFLOW`; ZF p.1). A USB 3 Zyla (SDK3 3.15.30175) was seen
# never to answer it: it keeps exposing and sends no more frames. A wait for a frame then meets its deadline (`missed`)
# or, once the camera has ended its fixed cycle, `AT_ERR_NODATA` with frames of the sequence still to come (what that
# camera answers then is not measured; the test stand-in answers `AT_ERR_NODATA`). All three errors say how many frames
# had come. The caller holds the lock.
function poll_or_overflow(camera::AndorSDK3Camera)
    try
        return poll_buffer(camera.sdk, camera.handle)
    catch e
        e isa AndorSDK3Error || rethrow()
        e.code == AT_ERR_HARDWARE_OVERFLOW &&
            error("AndorSDK3Camera $(camera.unique_id): the camera overflowed its own memory after " *
                  "$(camera.frames_read) frames read: frames were not read or not transferred fast enough " *
                  "($(sprint(showerror, e)))")
        e.code == AT_ERR_NODATA && camera.acquiring_mode === SEQUENCE &&
            camera.frames_read < camera.sequence_frames &&
            error("AndorSDK3Camera $(camera.unique_id): the camera ended its cycle after $(camera.frames_read) of the " *
                  "sequence's $(camera.sequence_frames) frames had come; the others were lost in the camera, most " *
                  "likely because its own memory filled when frames were not read or not transferred fast enough " *
                  "($(sprint(showerror, e)))")
        rethrow()
    end
end

# How often a wait asks the library again, at most.
const POLL_INTERVAL_S = 0.001

# The deadline of one frame, in whole nanoseconds of the binding's clock: the reading its wait began at, and the
# nanoseconds it is given, converted once (rounded up; `typemax(UInt64)`, never reached, for an infinite timeout or one
# longer than the clock can count). A frame seen at exactly the deadline is in time.
struct FrameDeadline
    started::UInt64
    timeout_ns::UInt64
    timeout_s::Float64                     # as the caller gave it, for the error
end
timeout_ns(seconds::Float64) = (ns = seconds * 1e9; ns >= 18446744073709551615.0 ? typemax(UInt64) : ceil(UInt64, ns))
FrameDeadline(camera::AndorSDK3Camera, timeout_s::Real) =
    FrameDeadline(clock_ns(camera.sdk), timeout_ns(Float64(timeout_s)), Float64(timeout_s))
waited_ns(camera::AndorSDK3Camera, d::FrameDeadline) = elapsed_ns(clock_ns(camera.sdk), d.started)
# A frame `getlastframe` read at clock reading `at` is in time for a wait: it was read before the wait began (the
# difference, taken as signed, is not positive), or by the wait's deadline.
in_time(d::FrameDeadline, at::UInt64) =
    (after_start = reinterpret(Int64, at - d.started); after_start <= 0 || UInt64(after_start) <= d.timeout_ns)
# How long a wait sleeps before it asks again: `POLL_INTERVAL_S`, clipped to the time left (none once it is up).
nap_s(camera::AndorSDK3Camera, d::FrameDeadline) =
    (waited = waited_ns(camera, d); waited >= d.timeout_ns ? 0.0 : min(POLL_INTERVAL_S, (d.timeout_ns - waited) * 1e-9))
# A frame that did not come by its deadline: none came, or one came after it (`late`: from the library, or held by
# `getlastframe`), which says so. When none came in a sequence the error also says how many of its frames had come
# from the camera, the count an overflow error gives: a camera whose own memory has filled may report nothing and only
# stop sending frames (a USB 3 Zyla, SDK3 3.15.30175, does). The caller holds the lock.
function missed(camera::AndorSDK3Camera, d::FrameDeadline; late::Bool)
    late && error("AndorSDK3Camera $(camera.unique_id): no frame within $(d.timeout_s) s: the frame came after its " *
                  "deadline")
    camera.acquiring_mode === SEQUENCE &&
        error("AndorSDK3Camera $(camera.unique_id): no frame within $(d.timeout_s) s, after $(camera.frames_read) of " *
              "the sequence's $(camera.sequence_frames) frames had come from the camera. A camera whose own memory has " *
              "filled may report nothing and only stop sending frames (a USB 3 Zyla does): if frames were not read or " *
              "not transferred fast enough, the frames after these were most likely lost there")
    error("AndorSDK3Camera $(camera.unique_id): no frame within $(d.timeout_s) s")
end

# The next finished frame, decoded into `dest` (a new matrix when it is `nothing`), or `nothing` when none is ready and
# the deadline has not been reached. The caller holds the lock and has checked that its acquisition is current. The
# deadline is decided here, on one clock reading taken right after the poll: a frame that came after it, or no frame
# once it is reached, throws, so no frame that arrives after its deadline is accepted. With `hold` (`getlastframe`
# reading a sequence) the frame is set aside in `pending` for `getdata`, carrying that same reading, so the decode,
# the requeue and the stop below do not count against it. The buffer is queued again, after the frame is decoded,
# while frames remain to come. When this is the last frame of a sequence, the acquisition is stopped here (`stop!`,
# keeping the frames not yet delivered); a stop that fails throws, and this frame is not returned.
@noinline function take_frame!(camera::AndorSDK3Camera, dest::Union{Nothing,AbstractMatrix{UInt16}},
                               deadline::FrameDeadline; hold::Bool = false)
    arrived = poll_or_overflow(camera)
    read_at = clock_ns(camera.sdk)
    waited = elapsed_ns(read_at, deadline.started)
    (waited > deadline.timeout_ns || (arrived === nothing && waited == deadline.timeout_ns)) &&
        missed(camera, deadline; late = arrived !== nothing)
    arrived === nothing && return nothing
    address, size = arrived
    address in camera.queued ||
        error("AndorSDK3Camera $(camera.unique_id): the library returned a buffer at $address that this driver has " *
              "not queued")
    size == camera.layout.image_size_bytes ||
        error("AndorSDK3Camera $(camera.unique_id): the library returned $size bytes for a frame of " *
              "$(camera.layout.image_size_bytes)")
    buffer = camera.buffers[findfirst(b -> pointer(b) == address, camera.buffers)]
    layout = camera.layout
    frame = decode_frame!(dest === nothing ? Matrix{UInt16}(undef, layout.height, layout.width) : dest, layout, buffer,
                          camera.unique_id)
    delete!(camera.queued, address)
    camera.frames_read += 1
    hold && push!(camera.pending, HeldFrame(frame, read_at))
    if camera.frames_queued < camera.sequence_frames
        queue_existing!(camera, buffer)
        camera.frames_queued += 1
    end
    if camera.acquiring_mode === SEQUENCE && camera.frames_read == camera.sequence_frames
        camera.completed_id = camera.acquisition_id
        stop!(camera; keep = true)
    end
    return frame
end

# Whether a frame of acquisition `id` that was read earlier and not delivered can be delivered now: the acquisition is
# running, or it is the sequence that ended at its last frame.
deliverable(camera::AndorSDK3Camera, id::Integer) =
    !isempty(camera.pending) && (camera.acquisition_id == id || camera.completed_id == id)

stopped(camera::AndorSDK3Camera, what::AbstractString) =
    error("AndorSDK3Camera $(camera.unique_id): $what stopped by abort or shutdown, or by another read's failure")

# A held frame is delivered only in the shape the read expects (`shape`, the layout of the stack or of the matrix
# returned): never copied into a stack, or returned, in another layout.
function require_shape(camera::AndorSDK3Camera, held::Matrix{UInt16}, shape::Tuple{Int,Int})
    size(held) == shape ||
        throw(DimensionMismatch("AndorSDK3Camera $(camera.unique_id): a frame read earlier is $(size(held)); this " *
                                "read's frames are $shape"))
    return held
end

# One look for the next frame, under the lock: the checks, then the frame `getlastframe` read earlier and `getdata` has
# not delivered, else a poll. A held frame is taken only if `getlastframe` read it by this frame's deadline (or before
# the wait began); one read later throws, as a late frame from the library does. Writes the frame into `dest` (or
# returns a new matrix when it is `nothing`); returns `nothing` when no frame is ready. With `delivering` the frame is
# counted as delivered in the same hold of the lock, so a reader whose acquisition ended never counts a frame of
# another. (Kept out of `wait_for_frame!`'s loop, and not inlined: Julia 1.11.9 compiled the same code inline into
# `Unreachable reached` when the poll threw.)
@noinline function poll_once(camera::AndorSDK3Camera, id::Integer, what::AbstractString, delivering::Bool,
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
            frame = take_frame!(camera, dest, deadline)
        end
        frame !== nothing && delivering && (camera.frames_delivered += 1)
        return frame
    end
end

# Poll for the next frame: ask the library a question that returns at once, release the lock, `sleep`, ask again. Each
# poll decides the deadline on the binding's monotonic clock (`take_frame!`), and each sleep is clipped to the time
# left. The lock is free between polls, so `abort` from another task runs there.
function wait_for_frame!(camera::AndorSDK3Camera, id::Integer, timeout_s::Real, what::AbstractString;
                         delivering::Bool = false, dest::Union{Nothing,AbstractMatrix{UInt16}} = nothing)
    deadline = FrameDeadline(camera, timeout_s)
    while true
        frame = poll_once(camera, id, what, delivering, dest, deadline)
        frame === nothing || return frame
        sleep(nap_s(camera, deadline))
    end
end

# --- capture ---------------------------------------------------------------------------------------------------
"""
    capture(camera::AndorSDK3Camera) -> Matrix{UInt16}

Acquire one frame and return it as `(height, width)`, indexed `[y, x]`, `[1, 1]` at the top left, with the camera's row
padding dropped. Every start sends again the trigger mode, the exposure (none in `EXTERNAL_EXPOSURE`, where the pulse
sets it) and the region of interest, and sets a fixed cycle of one frame (`features` are sent only at `initialize`).
It then reads back what the camera reports (`exposure_time_actual`, `readout_time_s`, `frame_rate_actual`,
`pixel_encoding`) and the frame layout (`layout`), flushes the library's queues, queues one buffer and starts. The
frame is awaited by polling, with a deadline fixed before the start (`frame_timeout_s`, which must be a positive
number when set, else `2 * period + 1` seconds, the period being the longer of the cycle time, from the `FrameRate`
the start read into `frame_rate_actual`, and exposure plus readout, which alone set it where `FrameRate` is not
readable), converted once to whole nanoseconds, a fraction of a nanosecond rounding up; a frame seen at the deadline
itself is in time, one that arrives after it is not accepted, and each sleep between polls is clipped to the time
left. With an external trigger `frame_timeout_s` is required and `capture` throws without a library call if it is
not set.

After the frame is read the acquisition is stopped (`AcquisitionStop`, `AT_Flush`, as Andor's single-frame example
does), and a stop that fails throws. Any other failure, the deadline included, stops the acquisition too and then throws
the error: a stop that fails as well does not replace it. The exposure, region, trigger mode and frame timeout are read
once at the start and checked; the first three are sent, and the timeout only bounds the driver's own polling (it is not
sent to the camera, which is polled with a timeout of zero). A `shutdown` or `abort` from another task while `capture`
waits makes `capture` throw without touching the camera. Never returns `nothing`. Throws unless the camera is idle.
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
writable, the frame rate: `frame_rate`, or the fastest the camera reports when it is `nothing`; a request outside the
camera's range throws `ArgumentError` before the rate is sent (the settings before it have been sent). The rate the
camera reports is read into `frame_rate_actual`. The driver queues a ring of
`min(N, max(8, ceil(frame_rate_actual / 2)))` buffers, about half a second of frames, and queues each buffer again as
it is read while frames remain to come, so a sequence of any length uses the ring's memory and arrives in order. Frames
the camera finishes while no buffer is queued wait in the camera's own memory; if frames are not read or not
transferred fast enough, that memory fills. A camera that reports it (`AT_ERR_HARDWARE_OVERFLOW`) makes the next poll
of the library stop the acquisition and throw, saying how many frames had been read. A USB 3 Zyla reports nothing: it
keeps exposing (its FIRE output keeps pulsing), delivers the frames its memory holds, and then sends no more. While
the camera's cycle runs, only a `getdata` that waits for a frame notices: it misses that frame's deadline, stops the
acquisition and throws, saying how many of the sequence's frames had come from the camera; `getlastframe` keeps
returning the newest frame it has. Once the cycle has ended, the next read of either kind finds the library has no
more data and throws the same way. So read from the start of the sequence, and keep the rate within what the link
carries: the default, the fastest rate the camera reports, can exceed it (the camera's `MaxInterfaceTransferRate`).
With an external trigger `frame_timeout_s` is required, as for `capture`. Each frame is given its deadline from the
last one, not from the start.

When the driver takes the last frame from the library, by `getdata` or `getlastframe`, it stops the acquisition
(`AcquisitionStop`, `AT_Flush`) and `is_running` becomes false; the frames not yet delivered stay, and `getdata`
returns them until all `N` are delivered. The next start drops them before its first library call, even a start that
then fails, and so do `abort`, `shutdown` and a `getdata` that fails (see `getdata(camera, n)`); a start refused for
its arguments (`sequence_length` below 1, an external trigger without `frame_timeout_s`, a `frame_timeout_s` that is not
a positive number, `live` on a camera without `SoftwareTrigger`) throws before the drop and keeps them. A stop there
that fails throws from the call that read the last frame, and that call's frames are not returned. Throws unless the
camera is idle. A start sets the driver's layout and acquisition state (`layout`, `capture_mode`, the frame counts)
only once nothing remains to fail before the camera is told to start (`AcquisitionStart`): a failure before that,
at the flush or the queuing of the ring included, leaves them as they were, and what was queued is given back
(`AcquisitionStop`, `AT_Flush`). A failure of `AcquisitionStart` itself stops the acquisition and throws the first
error.
"""
CameraInterface.sequence(camera::AndorSDK3Camera) = (start_acquisition!(camera, SEQUENCE, "sequence"); nothing)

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
# the next frame). A sequence that ended at its last frame is still read while it has frames to deliver. Refuses, before
# any library call, when nothing can be read.
function plan_read(camera::AndorSDK3Camera, n::Union{Nothing,Integer})
    @lock camera.lock begin
        finished = camera.phase === :idle && camera.completed_id != 0
        finished || require_phase(camera, "getdata"; allowed = (:acquiring,))
        mode = camera.acquiring_mode
        mode === SINGLE_FRAME &&
            error("AndorSDK3Camera $(camera.unique_id): getdata refused: a capture is in progress")
        id = finished ? camera.completed_id : camera.acquisition_id
        remaining = camera.sequence_frames - camera.frames_delivered
        if n !== nothing
            mode === SEQUENCE ||
                error("AndorSDK3Camera $(camera.unique_id): getdata(camera, n) refused: no sequence is running (this " *
                      "is a live view; read it with getlastframe)")
            n <= remaining ||
                error("AndorSDK3Camera $(camera.unique_id): getdata asked for $n frames and $remaining of the " *
                      "sequence's $(camera.sequence_frames) remain")
        end
        return ReadPlan(mode, id, camera.frame_deadline_s, camera.layout, n === nothing ? remaining : n)
    end
end

# Read what `plan` says. A sequence's frames go into a stack allocated here, inside the scope whose failure leaves
# nothing of the sequence readable (`end_failed_read!`: it is stopped if it is still running, and its frames are
# dropped if it had already ended) and then throws: a deadline, an overflow, a library error, an `abort` from another
# task, and a stack too large to allocate alike. Each frame is decoded straight into its place in the stack.
function run_read(camera::AndorSDK3Camera, plan::ReadPlan, what::AbstractString)
    if plan.mode === LIVE
        frame = read_live(camera, plan.id, plan.timeout_s)
        frame === nothing &&
            error("AndorSDK3Camera $(camera.unique_id): $what found the live view stopped, or another reader took " *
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
    getdata(camera::AndorSDK3Camera, n::Integer) -> Array{UInt16,3}

The next `n` frames of the sequence, `(height, width, n)` indexed `[y, x, frame]`, in the order the camera took them,
every frame delivered once across calls, `getlastframe` included (a frame it read is delivered here first). The sequence
keeps running: this is how a scan reads a long sequence in bundles while it runs. Waits for each frame by polling with
the deadline fixed at the start, from the last frame. A frame `getlastframe` read before this wait for it began is
delivered at once; one it read during the wait counts only if it read it by the deadline, and otherwise the wait
throws as for a late frame. When it reads the sequence's last frame the acquisition stops
(see `sequence`), and the frames not yet delivered stay readable here and with `getdata(camera)`. Throws, with no
library call and the sequence left as it was, when there is no sequence to read or fewer than `n` of its frames remain.
A deadline, an overflow of the camera's memory, another library error, a stack too large to allocate or an `abort` from
another task stops the acquisition if it is still running, then throws; if the sequence had already ended at its last
frame (another call read it), the failure drops its frames not yet delivered instead, so a retry throws that there is
nothing to read rather than return a stack that starts after a frame the failed call took. Read by one task at a time:
two readers split the frames between them.
"""
function CameraInterface.getdata(camera::AndorSDK3Camera, n::Integer)
    n >= 1 || throw(ArgumentError("AndorSDK3Camera $(camera.unique_id): getdata needs at least one frame, got $n"))
    return run_read(camera, plan_read(camera, n), "getdata")
end

"""
    getdata(camera::AndorSDK3Camera) -> Array{UInt16,3} or Matrix{UInt16}

After a `sequence`: every frame of it not yet delivered, `(height, width, frames)` indexed `[y, x, frame]`, read as
`getdata(camera, n)` reads; reading the last frame stops the acquisition (see `sequence`), and a stop that fails there
throws and the frames are not returned. A stack of zero frames when all `N` have been delivered, until the next start or
`abort`. During a `live` view it returns the next frame, `(height, width)`, as `getlastframe` does, from the live view
that was running when it was called, and leaves the live view running; it throws if that live view is stopped, or if
another reader takes the frame it waited for. Throws, with no library call, when there is nothing to read.
"""
CameraInterface.getdata(camera::AndorSDK3Camera) = run_read(camera, plan_read(camera, nothing), "getdata")

# --- live and getlastframe -------------------------------------------------------------------------------------
"""
    live(camera::AndorSDK3Camera)

Start a live view and return; read it with `getlastframe` (or `getdata(camera)`). The camera is set to
`TriggerMode` `"Software"` (sent first, then the exposure and the region of interest) and `CycleMode` `"Continuous"`,
and started with no buffer queued. The software triggers are numbered, and the frame of trigger `k` is the `k`-th the
camera returns: a `getlastframe` that finds no trigger outstanding queues the buffer and sends the next trigger; one
that finds another reader's trigger outstanding sends none and waits for that frame. A reader that stalls cannot make
the camera overflow, every frame is new, and no trigger is sent twice. The `trigger_mode` field and `sequence_length`
are not used and not changed. Throws, before any library call, on a camera that has no `SoftwareTrigger` command
(Andor's simulated camera); `AndorSDK3.getfeature` cannot make one. Throws unless the camera is idle. `abort` ends the
live view.
"""
CameraInterface.live(camera::AndorSDK3Camera) = (start_acquisition!(camera, LIVE, "live"); nothing)

# A sequence's `getlastframe`: read what the camera has finished into `pending`, at most one ring's worth per call so
# the lock is never held for long (a later call reads on toward the newest), and return a copy of the newest frame not
# yet delivered, or `nothing`. Between frames the lock is released and other tasks run (`yield`): an `abort` there
# ends the reading, and a new acquisition started there is not read.
function newest_in_sequence(camera::AndorSDK3Camera, id::Integer)
    try
        for _ in 1:@lock(camera.lock, length(camera.buffers))
            read = @lock camera.lock begin
                camera.acquisition_id == id || break
                # held with the clock reading taken right after its poll, which a waiting `getdata` compares with its
                # deadline
                take_frame!(camera, nothing, FrameDeadline(camera, Inf); hold = true) !== nothing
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
# or another reader took that frame (there is nothing to wait for and nothing to stop), `nothing` when the frame is not
# ready yet and the deadline has not been reached, else the frame. A frame of a later trigger is never taken here. The
# deadline is decided in this hold, after the check that trigger `k` is still this reader's, and a deadline or a failed
# poll stops the acquisition in the same hold, then throws; so a reader whose frame another reader took never stops the
# next reader's trigger.
@noinline function poll_live(camera::AndorSDK3Camera, id::Integer, k::Integer, deadline::FrameDeadline)
    @lock camera.lock begin
        (camera.acquisition_id == id && camera.frames_read < k) || return FrameGone()
        try
            return take_frame!(camera, nothing, deadline)
        catch
            after_failure(() -> stop!(camera))
            rethrow()
        end
    end
end

# A live view's read: send the next software trigger if none is outstanding (queueing the buffer first), else wait for
# the outstanding one, which another reader sent; then poll for the frame of that trigger within the deadline fixed at
# the start, each sleep clipped to the time left. Returns the frame, or `nothing` when the acquisition ended or another
# reader took the frame, whether or not the deadline has passed. A failure stops the acquisition if it is still this
# one's, then throws.
function read_live(camera::AndorSDK3Camera, id::Integer, timeout_s::Float64)
    try
        k = @lock camera.lock begin
            camera.acquisition_id == id || return nothing
            if camera.frames_read == camera.triggers_sent           # no trigger outstanding: send the next one
                isempty(camera.buffers) ? queue_new_buffer!(camera) : queue_existing!(camera, camera.buffers[1])
                command(camera.sdk, camera.handle, "SoftwareTrigger")
                camera.triggers_sent += 1
            end
            camera.triggers_sent
        end
        deadline = FrameDeadline(camera, timeout_s)
        while true
            frame = poll_live(camera, id, k, deadline)
            frame isa FrameGone && return nothing
            frame === nothing || return frame
            sleep(nap_s(camera, deadline))
        end
    catch
        after_failure(() -> stop_if_current!(camera, id))
        rethrow()
    end
end

"""
    getlastframe(camera::AndorSDK3Camera) -> Matrix{UInt16} or nothing

The newest frame, `(height, width)` indexed `[y, x]`, `[1, 1]` at the top left, as a copy. In a `live` view it waits
for the frame of one software trigger (see `live`), up to the deadline fixed at the start, and returns it, or `nothing`
if another reader took that frame, even after its own deadline (it then stops nothing); a deadline, a library error or
an unknown buffer stops the acquisition and throws. The deadline is decided, and the stop made, in one hold of the
camera's lock, after the check that the frame is still this reader's.
During a `sequence` it waits for nothing: it reads what the camera has finished, at most one ring's worth of frames
per call (a later call reads on toward the newest), and returns the newest frame `getdata` has not yet delivered, or
`nothing` when there is none; it takes nothing from `getdata`, which delivers a frame read here first, unless it was
read after the deadline of the frame a `getdata` was waiting for (see `getdata(camera, n)`). Frames read here
and not yet delivered are held in memory until `getdata` delivers them, or the next start or `abort` drops them. A
read that takes the sequence's last frame stops the acquisition (see `sequence`). Returns `nothing`, with no library
call, when the camera is not acquiring a live view or a sequence, and when `abort` or `shutdown` from another task ends
the acquisition while it reads: the shared panel reads frames in a loop that a closing window stops with `abort`.
"""
function CameraInterface.getlastframe(camera::AndorSDK3Camera)
    state = @lock camera.lock begin
        camera.phase === :acquiring && camera.acquiring_mode in (LIVE, SEQUENCE) ?
            (camera.acquisition_id, camera.acquiring_mode, camera.frame_deadline_s) : nothing
    end
    state === nothing && return nothing
    id, mode, timeout_s = state
    return mode === SEQUENCE ? newest_in_sequence(camera, id) : read_live(camera, id, timeout_s)
end

"""
    abort(camera::AndorSDK3Camera)

Stop any acquisition: `AcquisitionStop`, then `AT_Flush` whatever the stop answered, on an idle camera too. A stop the
camera answers with `AT_ERR_NOTWRITABLE` (5), after which `CameraAcquiring` reads false, counts as stopped: an idle
Zyla answers so. Any other failure of the stop, or of the flush, throws, the first one if both failed. The camera is
left open and `:idle`, and the frames of a sequence that were read and not delivered are dropped. A task waiting in
`capture` or `getdata` sees its acquisition ended and throws; a `getlastframe` waiting in a live view returns
`nothing`. Throws if the camera is not initialized.
"""
function CameraInterface.abort(camera::AndorSDK3Camera)
    @lock camera.lock begin
        require_phase(camera, "abort"; allowed = (:idle, :acquiring))
        stop!(camera)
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
`camera_format_pixelsize`), what was requested (`exposure_time`, `frame_rate_requested` (`NaN` when not set), `roi_x`,
`roi_y`, `roi_width`, `roi_height`, `roi_origin` (1), `capture_mode`, `trigger_mode`, `sequence_length`,
`frame_timeout_s`, `cooling_requested`, one `feature.<Name>` per feature given in `features` or set with
`AndorSDK3.setfeature!`, as last read back, under the spelling it was last set with) and what the camera reported
(`exposure_time_actual`, `frame_rate_actual` (`NaN` where the camera has no readable `FrameRate`), `readout_time_s`,
`pixel_encoding`, `sensor_temperature_c`, `temperature_status`, `temperature_fresh`), and the driver's state (`phase`,
`is_running`). A temperature that could not be read is `NaN` with `temperature_fresh = false`; it never makes the export
throw. In External Exposure the trigger pulse sets the exposure: `exposure_time` was not sent, and
`exposure_time_actual` is the value the camera reports for `ExposureTime`, not the pulse width. `data` is `nothing`;
`children` is empty.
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
