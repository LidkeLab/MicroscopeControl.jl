# The camera interface for `AndorSDK3Camera`: lifecycle, the three setters, `capture`, `abort` and `export_state`,
# plus the module's own functions `list_cameras`, `sensor_temperature`, `getfeature` and `setfeature!`.

"""
    AndorSDK3.AndorSDK3ShutdownError(unique_id, failures)

`shutdown` attempted every step (the stop, the close, giving back the library) and at least one failed. `failures` is
a vector of `step => exception`, in the order attempted.
"""
struct AndorSDK3ShutdownError <: Exception
    unique_id::String
    failures::Vector{Pair{String,Any}}
end

function Base.showerror(io::IO, e::AndorSDK3ShutdownError)
    print(io, "AndorSDK3ShutdownError: AndorSDK3Camera ", e.unique_id, " shutdown: ")
    for (i, (step, failure)) in enumerate(e.failures)
        i > 1 && print(io, "; ")
        print(io, step, " failed: ")
        showerror(io, failure)
    end
end

const LINUX_NO_CAMERA_HINT =
    "On Linux a camera that does not open is usually the missing libusb-1.0-0-dev package (the SDK opens the " *
    "unversioned libusb-1.0.so, which Ubuntu installs only with that package) or a low USB memory limit: " *
    "/sys/module/usbcore/parameters/usbfs_memory_mb should be 1000 (Andor's USB configuration notes)."

# --- Finding a camera ------------------------------------------------------------------------------------------
# Open index `index` and read its model and serial. The camera is left open: the caller closes it. A failure after
# the open closes it before it propagates.
function probe(sdk::SDK3Binding, index::Integer)
    handle = open_camera(sdk, index)
    try
        return (; handle, model = get_string(sdk, handle, "CameraModel"), serial = get_string(sdk, handle, "SerialNumber"))
    catch
        try
            close_camera(sdk, handle)
        catch
        end
        rethrow()
    end
end

describe_failure(e::AndorSDK3Error) = "$(e.name) ($(e.code))"

"""
    AndorSDK3.list_cameras(sdk = AndorSDK3.AtCore()) -> Vector{NamedTuple}

The cameras the library lists, as `(index, model, serial)`: each is opened to read them and closed again. A camera
that another object in this process holds is listed from that object's record without being opened, and an index that
will not open (another program holds it, `AT_ERR_DEVICEINUSE`) is listed with the code in place of its model. It takes a
count of the library, so it never finalizes the library under an open camera. Not exported.
"""
function list_cameras(sdk::SDK3Binding = AtCore())
    acquire_library!(sdk)
    try
        count = get_int(sdk, AT_HANDLE_SYSTEM, "DeviceCount")
        held = held_cameras(sdk)
        found = NamedTuple{(:index, :model, :serial),Tuple{Int,String,String}}[]
        for index in 0:count-1
            mine = findfirst(c -> c.index == index, held)
            if mine !== nothing
                push!(found, (index = index, model = held[mine].model, serial = held[mine].serial))
                continue
            end
            try
                camera = probe(sdk, index)
                try
                    push!(found, (index = index, model = camera.model, serial = camera.serial))
                finally
                    close_camera(sdk, camera.handle)
                end
            catch e
                e isa AndorSDK3Error || rethrow()
                push!(found, (index = index, model = "<could not open: $(describe_failure(e))>", serial = ""))
            end
        end
        return found
    finally
        release_library!(sdk)
    end
end

# Find the camera whose serial is `camera.serial` and return its open handle, index and model. Cameras this process
# already holds are never opened again; the ones opened to look are closed. Throws, listing what was found.
function find_camera!(camera::AndorSDK3Camera)
    sdk = camera.sdk
    count = get_int(sdk, AT_HANDLE_SYSTEM, "DeviceCount")
    is_implemented(sdk, AT_HANDLE_SYSTEM, "SoftwareVersion") &&
        (camera.info["sdk_version"] = get_string(sdk, AT_HANDLE_SYSTEM, "SoftwareVersion"))
    held = held_cameras(sdk)
    any(c -> c.serial == camera.serial, held) &&
        error("AndorSDK3Camera $(camera.unique_id): the camera with serial $(camera.serial) is already open in this process")
    found = String[]
    opened = 0
    for index in 0:count-1
        mine = findfirst(c -> c.index == index, held)
        if mine !== nothing
            push!(found, "index $index: $(held[mine].model), serial $(held[mine].serial) (open in this process)")
            continue
        end
        local candidate
        try
            candidate = probe(sdk, index)
        catch e
            e isa AndorSDK3Error || rethrow()
            push!(found, "index $index: could not be opened: $(describe_failure(e))")
            continue
        end
        opened += 1
        push!(found, "index $index: $(candidate.model), serial $(candidate.serial)")
        if candidate.serial == camera.serial
            return candidate.handle, index, candidate.model
        end
        close_camera(sdk, candidate.handle)
    end
    message = "AndorSDK3Camera $(camera.unique_id): no camera with serial $(camera.serial); the library lists " *
              "$count camera(s)" * (isempty(found) ? "." : ":\n  " * join(found, "\n  "))
    opened == 0 && (message *= "\n" * LINUX_NO_CAMERA_HINT)
    error(message)
end

# --- Lifecycle -------------------------------------------------------------------------------------------------
"""
    initialize(camera::AndorSDK3Camera)

Take a count of the library, open the camera whose serial is `camera.serial`, read what it reports (model, firmware,
interface, sensor size and pixel size into `info` and `camera_format`), send the driver's defaults (binning 1 x 1,
one accumulation, metadata off, the AOI not vertically centred, `SensorCooling` as `cooling`; each skipped when the
camera does not implement it), then each of `features` in order with a read-back, then the exposure, the region of
interest and the trigger mode. Throws when no camera has that serial, listing the cameras found, and when the camera
is already initialized. On Linux, with the real library, it first refuses (throws, rather than letting the
library crash the process) when Andor's fixed-name scratch files in `/tmp` exist and belong to another account; the
message names each file and its owner. A failure at any step closes what was opened and gives back the library count before it is
rethrown, so `initialize` can be called again.
"""
function initialize(camera::AndorSDK3Camera)
    @lock camera.lock begin
        camera.phase === :closed ||
            error("AndorSDK3Camera $(camera.unique_id): initialize refused: the camera is already open (phase " *
                  "$(camera.phase)); call `shutdown` first")
        sdk = camera.sdk
        acquire_library!(sdk)
        camera.library_held = true
        try
            handle, index, model = find_camera!(camera)
            camera.handle = handle
            hold_camera!(sdk, HeldCamera(index, camera.serial, model))
            open_camera_state!(camera, model)
            set_phase!(camera, :idle)
        catch
            roll_back_initialize!(camera)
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
    set_default!(sdk, handle, "AccumulateCount", 1)
    set_default!(sdk, handle, "MetadataEnable", false)
    set_default!(sdk, handle, "VerticallyCentreAOI", false)
    set_default!(sdk, handle, "SensorCooling", camera.cooling)
    empty!(camera.feature_values)
    for (name, value) in camera.features
        is_implemented(sdk, handle, name) ||
            error("AndorSDK3Camera $(camera.unique_id): feature $name is not implemented by this camera")
        camera.feature_values[name] = set_feature!(sdk, handle, name, value)
    end
    if camera.roi.width <= 0 || camera.roi.height <= 0
        camera.roi = CameraROI(1, 1, width, height)
    end
    send_exposure!(camera)
    send_roi!(camera)
    send_trigger_mode!(camera)
    return nothing
end

# Undo a failed `initialize`: close the camera if it was opened, forget it, and give back the library count. Each
# step is attempted; a step that fails is logged, because the error being rethrown is the cause.
function roll_back_initialize!(camera::AndorSDK3Camera)
    sdk = camera.sdk
    if camera.handle != AT_HANDLE_UNINITIALISED
        try
            close_camera(sdk, camera.handle)
        catch e
            @error "AndorSDK3Camera $(camera.unique_id): closing the camera after a failed initialize failed" exception = e
        end
        release_held!(sdk, camera.serial)
        camera.handle = AT_HANDLE_UNINITIALISED
    end
    if camera.library_held
        camera.library_held = false
        try
            release_library!(sdk)
        catch e
            @error "AndorSDK3Camera $(camera.unique_id): releasing the library after a failed initialize failed" exception = e
        end
    end
    empty!(camera.buffers)
    empty!(camera.queued)
    set_phase!(camera, :closed)
    return nothing
end

"""
    shutdown(camera::AndorSDK3Camera)

Stop any acquisition (confirmed), close the camera, and give back the camera's count of the library; the last holder
finalizes it. Every step runs even if an earlier one failed, with Ctrl-C deferred, and the failures are thrown at the
end as one `AndorSDK3ShutdownError` (an interrupt that arrived is rethrown as the interrupt). After a successful close
the phase is `:closed` and `initialize` may be called again. On a closed camera it returns at once. A close that
failed leaves the camera `:unknown` with its handle, so a second `shutdown` retries.
"""
function shutdown(camera::AndorSDK3Camera)
    failures = Pair{String,Any}[]
    interrupt = nothing
    @lock camera.lock begin
        camera.phase === :closed && return nothing
        Base.disable_sigint() do
            sdk = camera.sdk
            attempt(f, step) = try
                f()
                true
            catch e
                e isa InterruptException ? (interrupt = e) : push!(failures, step => e)
                false
            end
            camera.phase === :idle || attempt(() -> stop!(camera), "stop")
            closed = attempt(() -> close_camera(sdk, camera.handle), "close")
            if closed
                release_held!(sdk, camera.serial)
                camera.handle = AT_HANDLE_UNINITIALISED
                isempty(camera.buffers) || leak_buffers!(camera)
                set_phase!(camera, :closed)
                if camera.library_held
                    camera.library_held = false
                    attempt(() -> release_library!(sdk), "release the library")
                end
            else
                set_phase!(camera, :unknown)
            end
        end
    end
    isempty(failures) || @error "AndorSDK3Camera $(camera.unique_id): shutdown did not complete cleanly" failures
    interrupt === nothing || throw(interrupt)
    isempty(failures) || throw(AndorSDK3ShutdownError(camera.unique_id, failures))
    return nothing
end

# --- The three setters -----------------------------------------------------------------------------------------
send_exposure!(camera::AndorSDK3Camera) = begin
    sdk, handle = camera.sdk, camera.handle
    low = get_float_min(sdk, handle, "ExposureTime")
    high = get_float_max(sdk, handle, "ExposureTime")
    low <= camera.exposure_time <= high ||
        throw(ArgumentError("AndorSDK3Camera $(camera.unique_id): exposure_time $(camera.exposure_time) s is outside " *
                            "the camera's range $low to $high s"))
    set_float(sdk, handle, "ExposureTime", camera.exposure_time)
    camera.exposure_time_actual = get_float(sdk, handle, "ExposureTime")
    return nothing
end

"""
    setexposuretime!(camera::AndorSDK3Camera)

Send `camera.exposure_time` (seconds) and read back what the camera set into `exposure_time_actual`; the request is
never overwritten. An exposure outside the camera's range throws `ArgumentError` naming the range, with no set.
Only while the camera is idle.
"""
function CameraInterface.setexposuretime!(camera::AndorSDK3Camera)
    @lock camera.lock begin
        require_phase(camera, "setexposuretime!")
        send_exposure!(camera)
    end
    return nothing
end

# The AOI is sent in Andor's order, width, left, height, top (M3 p.39), each within the range the camera reports,
# then read back. A difference throws and leaves `roi` as the caller wrote it.
function send_roi!(camera::AndorSDK3Camera)
    sdk, handle = camera.sdk, camera.handle
    roi = camera.roi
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
    end
    return nothing
end

function send_trigger_mode!(camera::AndorSDK3Camera)
    sdk, handle = camera.sdk, camera.handle
    option = TRIGGER_MODE_STRINGS[camera.trigger_mode]
    try
        set_enum_string(sdk, handle, "TriggerMode", option)
    catch e
        e isa AndorSDK3Error || rethrow()
        options = try
            join(enum_options(sdk, handle, "TriggerMode"), ", ")
        catch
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
    end
    return nothing
end

# --- capture ---------------------------------------------------------------------------------------------------
# Seconds a frame is given. With the internal trigger, `2 * period + 1`, where the period is the exposure the camera
# reported plus its readout time; with an external trigger the driver cannot know the period, so the caller's
# `frame_timeout_s` is it. A given `frame_timeout_s` is used for the internal trigger too.
function frame_deadline_s(camera::AndorSDK3Camera)
    camera.frame_timeout_s === nothing || return camera.frame_timeout_s
    period = camera.exposure_time_actual + (isnan(camera.readout_time_s) ? 0.0 : camera.readout_time_s)
    return 2 * period + 1
end

# Poll for the frame: ask the library a question that returns at once, release the lock, `sleep`, ask again. No
# library call blocks, so a Ctrl-C lands here, in the caller's own task. Notices that `abort` replaced this acquisition.
function wait_for_frame!(camera::AndorSDK3Camera, id::Integer, timeout_s::Real)
    deadline = time() + timeout_s
    while true
        ready = @lock camera.lock begin
            camera.acquisition_id == id ||
                error("AndorSDK3Camera $(camera.unique_id): capture stopped by abort")
            camera.phase === :acquiring ||
                error("AndorSDK3Camera $(camera.unique_id): capture interrupted: the camera is $(camera.phase)")
            poll_buffer(camera.sdk, camera.handle)
        end
        ready === nothing || return ready
        time() > deadline &&
            error("AndorSDK3Camera $(camera.unique_id): no frame within $timeout_s s")
        sleep(0.001)
    end
end

"""
    capture(camera::AndorSDK3Camera) -> Matrix{UInt16}

Acquire one frame and return it as `(height, width)`, indexed `[y, x]`, `[1, 1]` at the top left, with the camera's row
padding dropped. Every start sends every setting (exposure, region of interest, trigger mode), sets a fixed cycle of
one frame, reads the frame layout the camera reports (`layout`), flushes the library's queues, queues one buffer and
starts. The frame is awaited by polling, with a deadline (`frame_timeout_s`, else `2 * (exposure + readout) + 1`
seconds); with an external trigger `frame_timeout_s` is required and `capture` throws without a library call if it is
not set.

Any failure, the deadline and an interrupt run the stop, which is confirmed, and then the error is thrown; the camera
ends `:idle`, or `:unknown` if the stop could not be confirmed (it then refuses to start again until `abort` succeeds).
A frame that arrived but whose stop then failed is returned, with the camera `:unknown` and the failure in
`last_error` and logged. Never returns `nothing`. Throws unless the camera is idle.
"""
function CameraInterface.capture(camera::AndorSDK3Camera)
    require_phase(camera, "capture")
    camera.trigger_mode === INTERNAL || camera.frame_timeout_s !== nothing ||
        throw(ArgumentError("AndorSDK3Camera $(camera.unique_id): trigger mode $(camera.trigger_mode) needs " *
                            "frame_timeout_s: the driver cannot know the period of an external trigger"))
    sdk = camera.sdk
    id = 0                      # nonzero once the camera may be acquiring: from then on a failure runs the stop
    buffer = UInt8[]
    frame = nothing
    try
        @lock camera.lock begin
            require_phase(camera, "capture")
            send_exposure!(camera)
            send_roi!(camera)
            send_trigger_mode!(camera)
            camera.capture_mode = SINGLE_FRAME
            set_enum_string(sdk, camera.handle, "CycleMode", "Fixed")
            set_int(sdk, camera.handle, "FrameCount", 1)
            layout = read_layout(sdk, camera.handle, camera.unique_id)
            require_decodable(layout, camera.unique_id)
            camera.layout = layout
            camera.readout_time_s = is_implemented(sdk, camera.handle, "ReadoutTime") ?
                get_float(sdk, camera.handle, "ReadoutTime") : NaN
            camera.acquisition_id += 1
            id = camera.acquisition_id
            set_phase!(camera, :acquiring)
            flush_buffers(sdk, camera.handle)
            buffer = Vector{UInt8}(undef, layout.image_size_bytes)
            # The library refuses an address that is not on an 8-byte boundary (M3 p.19, p.45); do not rely on
            # how Julia aligns arrays.
            UInt(pointer(buffer)) % 8 == 0 ||
                error("AndorSDK3Camera $(camera.unique_id): a $(layout.image_size_bytes)-byte buffer is not 8-byte aligned")
            push!(camera.buffers, buffer)
            queue_buffer(sdk, camera.handle, pointer(buffer), layout.image_size_bytes)
            push!(camera.queued, pointer(buffer))
            command(sdk, camera.handle, "AcquisitionStart")
        end
        address, size = wait_for_frame!(camera, id, frame_deadline_s(camera))
        @lock camera.lock begin
            camera.acquisition_id == id || error("AndorSDK3Camera $(camera.unique_id): capture stopped by abort")
            (address in camera.queued && address == pointer(buffer)) ||
                error("AndorSDK3Camera $(camera.unique_id): the library returned a buffer at $address that this " *
                      "driver never queued")
            size == camera.layout.image_size_bytes ||
                error("AndorSDK3Camera $(camera.unique_id): the library returned $size bytes for a frame of " *
                      "$(camera.layout.image_size_bytes)")
            frame = decode_frame(camera.layout, buffer, camera.unique_id)
        end
    catch err
        cleanup_after_failure!(camera, id, err)
        rethrow()
    end
    # The frame is whole and valid. A stop that fails now is recorded, logged and makes the next start throw; it does
    # not take the frame away. An interrupt is not caught.
    try
        stop_deferred!(camera)
    catch stop_error
        stop_error isa InterruptException && rethrow()
        @error "AndorSDK3Camera $(camera.unique_id): the frame was read but the stop failed; the camera is " *
               "unconfirmed until abort succeeds" exception = stop_error
    end
    return frame
end

"""
    abort(camera::AndorSDK3Camera)

Stop any acquisition and confirm it (`AcquisitionStop`, `AT_Flush`, then `CameraAcquiring` must read false), leaving the
camera open and `:idle`. On an idle camera it only reads `CameraAcquiring`, and runs the full stop if that reads true.
A task waiting in `capture` sees the acquisition replaced and throws. If the stop cannot be confirmed the camera is
`:unknown`, `abort` throws, and `abort` may be called again. Throws if the camera is not initialized.
"""
function CameraInterface.abort(camera::AndorSDK3Camera)
    @lock camera.lock begin
        require_phase(camera, "abort"; allowed = (:idle, :acquiring, :unknown))
        camera.acquisition_id += 1
        if camera.phase === :idle
            get_bool(camera.sdk, camera.handle, "CameraAcquiring") || return nothing
        end
        Base.disable_sigint() do
            stop!(camera)
        end
    end
    return nothing
end

# The rest of the interface is a later pull request. Each refuses with no library call.
unsupported(camera::AndorSDK3Camera, what::AbstractString) =
    error("AndorSDK3Camera $(camera.unique_id): $what is not available in this version of the driver, which has capture")
CameraInterface.live(camera::AndorSDK3Camera) = unsupported(camera, "live")
CameraInterface.sequence(camera::AndorSDK3Camera) = unsupported(camera, "sequence")
CameraInterface.getdata(camera::AndorSDK3Camera) = unsupported(camera, "getdata")
CameraInterface.getlastframe(camera::AndorSDK3Camera) = unsupported(camera, "getlastframe")

# --- Features and temperature ----------------------------------------------------------------------------------
"""
    AndorSDK3.getfeature(camera::AndorSDK3Camera, name, T)

Read the feature `name` as `T`, one of `Bool`, `Int`, `Float64` or `String`. `String` reads an enumerated feature's
current option as its string; the camera has no call that says a feature's type, so the caller's `T` does. Throws if the
feature is not implemented or not readable. Not exported.
"""
function getfeature(camera::AndorSDK3Camera, name::AbstractString, ::Type{T}) where {T}
    T in (Bool, Int, Float64, String) ||
        throw(ArgumentError("getfeature: T must be Bool, Int, Float64 or String, got $T"))
    @lock camera.lock begin
        require_phase(camera, "getfeature"; allowed = (:idle, :acquiring, :unknown))
        sdk, handle = camera.sdk, camera.handle
        is_implemented(sdk, handle, name) ||
            error("AndorSDK3Camera $(camera.unique_id): feature $name is not implemented by this camera")
        is_readable(sdk, handle, name) ||
            error("AndorSDK3Camera $(camera.unique_id): feature $name is not readable now")
        return T === Bool ? get_bool(sdk, handle, name) :
               T === Int ? get_int(sdk, handle, name) :
               T === Float64 ? get_float(sdk, handle, name) :
               get_enum_string(sdk, handle, name)
    end
end

"""
    AndorSDK3.setfeature!(camera::AndorSDK3Camera, name, value)

Set the feature `name` by the Julia type of `value` (`Bool`, `Integer`, `AbstractFloat`, or `String` for an enumerated
option) and return the value read back. Only while the camera is idle; throws if the feature is not implemented or not
writable, or if the read-back differs. Not exported.
"""
function setfeature!(camera::AndorSDK3Camera, name::AbstractString, value)
    (value isa Bool || value isa Integer || value isa AbstractFloat || value isa AbstractString) ||
        throw(ArgumentError("setfeature!: a value must be a Bool, Integer, AbstractFloat or String, got $(typeof(value))"))
    @lock camera.lock begin
        require_phase(camera, "setfeature!")
        sdk, handle = camera.sdk, camera.handle
        is_implemented(sdk, handle, name) ||
            error("AndorSDK3Camera $(camera.unique_id): feature $name is not implemented by this camera")
        is_writable(sdk, handle, name) ||
            error("AndorSDK3Camera $(camera.unique_id): feature $name is not writable now")
        return set_feature!(sdk, handle, name, value isa AbstractString ? String(value) : value)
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
        require_phase(camera, "sensor_temperature"; allowed = (:idle, :acquiring, :unknown))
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
`camera_format_pixelsize`), what was requested (`exposure_time`, `roi_x`, `roi_y`, `roi_width`, `roi_height`, `roi_origin`
(1), `capture_mode`, `trigger_mode`, `sequence_length`, `frame_timeout_s`, `cooling_requested`, one `feature.<Name>` per
entry of `features` as read back) and what the camera reported (`exposure_time_actual`, `readout_time_s`,
`pixel_encoding`, `sensor_temperature_c`, `temperature_status`, `temperature_fresh`), and the driver's state (`phase`,
`is_running`, `last_error`). A temperature that could not be read is `NaN` with `temperature_fresh = false`; it
never makes the export throw. `data` is `nothing`; `children` is empty.
"""
function export_state(camera::AndorSDK3Camera)
    celsius, status, fresh = NaN, "", false
    @lock camera.lock begin
        if camera.phase !== :closed
            try
                celsius, status = sensor_temperature(camera)
                fresh = true
            catch e
                e isa InterruptException && rethrow()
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
            "pixel_encoding" => camera.layout.encoding,
            "cooling_requested" => camera.cooling,
            "sensor_temperature_c" => celsius,
            "temperature_status" => status,
            "temperature_fresh" => fresh,
            "phase" => string(camera.phase),
            "is_running" => camera.is_running,
            "last_error" => camera.last_error === nothing ? "" : sprint(showerror, camera.last_error),
        )
        for (name, value) in camera.feature_values
            attributes["feature.$name"] = value
        end
        return (attributes, nothing, Dict{String,Any}())
    end
end
