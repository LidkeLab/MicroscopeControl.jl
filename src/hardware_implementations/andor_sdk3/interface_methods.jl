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
describe_failure(e::AndorSDK3Error) = "$(e.name) ($(e.code))"

# Andor's simulated cameras name themselves "SIMCAM ..."; they open without the USB setup a real camera needs, so a
# listing of nothing else says nothing about that setup.
is_simulated(model::AbstractString) = startswith(uppercase(model), "SIM")

"""
    AndorSDK3.list_cameras(sdk = AndorSDK3.AtCore()) -> Vector{NamedTuple}

The cameras the library lists, as `(index, model, serial)`: each is opened to read them and closed again. A camera
that another object in this process holds is listed from that object's record without being opened, and an index that
will not open (another program holds it, `AT_ERR_DEVICEINUSE`) is listed with the code in place of its model. It takes a
count of the library, so it never finalizes the library under an open camera, and it holds the process's record of
open handles for its whole run, so no other `initialize` or `list_cameras` opens an index meanwhile. A camera that was
opened only to look at it and could not be closed again is still open in this process: its `model` says so, and a warning
names it, once for each index, when the call has released its locks. Not exported.
"""
function list_cameras(sdk::SDK3Binding = AtCore())
    use = LibraryUse(false)
    found = NamedTuple{(:index, :model, :serial),Tuple{Int,String,String}}[]
    with_diagnostics() do
        @lock REGISTRY_LOCK begin
            stranded = track_stranded(sdk)
            cause = nothing
            try
                acquire_library!(sdk, use, stranded)
                count = get_int(sdk, AT_HANDLE_SYSTEM, "DeviceCount")
                for index in 0:count-1
                    at = held_at(sdk, index)
                    if at !== nothing
                        held = open_handles(sdk)[at]
                        push!(found, (index = index, model = listed_model(held, held.model), serial = held.serial))
                        continue
                    end
                    look = probe_index!(sdk, index, entry -> false, stranded)
                    if look.failure !== nothing
                        push!(found, (index = index, model = "<could not open: $(describe_failure(look.failure))>", serial = ""))
                    else
                        stuck = held_at(sdk, index)                 # looked at, and its close failed
                        model = stuck === nothing ? look.model : listed_model(open_handles(sdk)[stuck], look.model)
                        push!(found, (index = index, model = model, serial = look.serial))
                    end
                end
            catch e
                cause = e
            end
            a = Attempts()
            attempt!(() -> release_library!(sdk, use), a, "release the library")
            failures = conclude!(a, "list_cameras", cause)
            if cause !== nothing
                isempty(failures) || diagnose(() -> @error "AndorSDK3.list_cameras: giving back the library failed too" failures)
                throw(cause)
            end
            isempty(failures) || throw(last(first(failures)))
        end
    end
    return found
end

# What a listing shows as a camera's model: a probe handle that could not be closed is marked, because the camera is
# then open in this process although nothing but this call looked at it.
function listed_model(entry::HeldHandle, model::AbstractString)
    shown = isempty(model) ? "<open in this process>" : String(model)
    return entry.owner === :probe ? shown * " [still open: closing it after a look failed]" : shown
end

# Find the camera whose serial is `camera.serial`, take its handle over (`camera.handle`) and return its model. Cameras
# this process already holds are never opened again; the ones opened to look are closed. Throws, listing what was
# found. Holds the record of open handles throughout, so no other opener can take an index between the look and the
# take-over. A probe that could not be closed is added to `stranded`, which the operation reports, and is listed in the
# error when the search fails, read off the record as it stands then.
function find_camera!(camera::AndorSDK3Camera, stranded::Stranded = Stranded())
    sdk = camera.sdk
    @lock REGISTRY_LOCK begin
        count = get_int(sdk, AT_HANDLE_SYSTEM, "DeviceCount")
        is_implemented(sdk, AT_HANDLE_SYSTEM, "SoftwareVersion") &&
            (camera.info["sdk_version"] = get_string(sdk, AT_HANDLE_SYSTEM, "SoftwareVersion"))
        held = findfirst(h -> h.serial == camera.serial, open_handles(sdk))
        if held !== nothing
            entry = open_handles(sdk)[held]
            entry.owner === :probe &&
                error("AndorSDK3Camera $(camera.unique_id): the camera with serial $(camera.serial) was opened at index " *
                      "$(entry.index) only to read its serial, and closing it again failed; it stays open in this " *
                      "process, and `initialize` can take it once a close succeeds")
            error("AndorSDK3Camera $(camera.unique_id): the camera with serial $(camera.serial) is already open in this process")
        end
        found = String[]
        real_seen = 0
        in_use = false
        take = entry -> begin
            entry.serial == camera.serial || return false
            deferred("take over the camera at index $(entry.index)") do
                entry.owner = :camera
                camera.handle = entry.handle
            end
            return true
        end
        for index in 0:count-1
            at = held_at(sdk, index)
            if at !== nothing
                other = open_handles(sdk)[at]
                # a probe handle that could not be closed is listed below, from the record as it stands at the end
                other.owner === :probe ||
                    push!(found, "index $index: $(other.model), serial $(other.serial) (open in this process)")
                is_simulated(other.model) || (real_seen += 1)
                continue
            end
            look = probe_index!(sdk, index, take, stranded)
            if look.failure !== nothing
                in_use |= look.failure.code == AT_ERR_DEVICEINUSE
                push!(found, "index $index: could not be opened: $(describe_failure(look.failure))")
                continue
            end
            is_simulated(look.model) || (real_seen += 1)
            look.kept && return look.model
            push!(found, "index $index: $(look.model), serial $(look.serial)")
        end
        for entry in open_handles(sdk)
            entry.owner === :probe || continue
            e = stranded_error(stranded, entry.index)
            push!(found, "index $(entry.index): could not be closed again, still open in this process" *
                         (isempty(entry.model) ? "" : " ($(entry.model), serial $(entry.serial))") *
                         (e === nothing ? "" : ": $(sprint(showerror, e))"))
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

Take a count of the library, open the camera whose serial is `camera.serial`, read what it reports (model, firmware,
interface, sensor size and pixel size into `info` and `camera_format`), send the driver's defaults (binning 1 x 1,
one accumulation, metadata off, the AOI not vertically centred, `SensorCooling` as `cooling`; each skipped when the
camera does not implement it), then each of `features` in order with a read-back, then the exposure, the region of
interest and the trigger mode. Throws when no camera has that serial, listing the cameras found (and, on Linux, when
nothing real opened, naming the two usual causes), and when the camera is already initialized. A `roi` that is not the
default zero-size one is sent as given and refused as `setroi!` refuses it. On Linux, with the real library, every
operation that may open an index first refuses (throws, rather than letting the library crash the process) when
Andor's scratch files in `/tmp` exist and belong to another account; the message names each file and its owner, and the
same operation refuses a 32-bit Julia before the library is loaded. A failure at any step closes what was opened and
gives back the library count before it is rethrown, so `initialize` can be called again. The camera is `:half_open`
from the first step until `initialize` completes: if the close itself fails, or an interrupt arrives while the undoing
waits for the process's record of handles, it stays so with its handle and its count of the library; it was never set
up, so every operation but `shutdown` refuses it, and `shutdown` closes what it holds.
"""
function initialize(camera::AndorSDK3Camera)
    with_diagnostics() do
        @lock camera.lock begin
            camera.phase === :closed ||
                error("AndorSDK3Camera $(camera.unique_id): initialize refused: the camera is already open (phase " *
                      "$(camera.phase)); call `shutdown` first")
            camera.last_error = nothing
            # From here until it completes, the camera is one that only `shutdown` can finish: an interrupt at any
            # point, the undoing's wait for the registry included, leaves it so, with whatever it took.
            set_phase!(camera, :half_open)
            stranded = track_stranded(camera.sdk)
            try
                acquire_library!(camera.sdk, camera, stranded)
                model = find_camera!(camera, stranded)
                open_camera_state!(camera, model)
                set_phase!(camera, :idle)
            catch err
                roll_back_initialize!(camera, err)
                rethrow()
            end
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
    send_exposure!(camera)
    send_roi!(camera)
    send_trigger_mode!(camera)
    refresh_actuals!(camera)
    return nothing
end

# Undo a failed `initialize` (which failed with `cause`): close the camera if it was opened, forget it, and give back
# the library count. Every step is attempted, under the registry lock (taken before the deferral) and with Ctrl-C
# deferred. A step that fails is reported, because `cause` is what is rethrown; an interrupt, in a step or waiting for
# the lock or at the end of the deferral, wins, with `cause` and the failures reported. The camera has been `:half_open`
# since `initialize` began, so an interrupt that skips all of this leaves it where `shutdown` finishes it; it is
# `:closed` only when it holds nothing.
function roll_back_initialize!(camera::AndorSDK3Camera, cause)
    sdk = camera.sdk
    a = Attempts()
    locked_deferred!(REGISTRY_LOCK, a, "undo initialize") do
        closed = camera.handle == AT_HANDLE_UNINITIALISED ||
                 attempt!(() -> close_held!(camera), a, "close the camera")
        closed && camera.library_held && attempt!(() -> release_library!(sdk, camera), a, "release the library")
        set_phase!(camera, camera.handle == AT_HANDLE_UNINITIALISED && !camera.library_held ? :closed : :half_open)
    end
    failures = conclude!(a, "AndorSDK3Camera $(camera.unique_id): initialize", cause)
    isempty(failures) ||
        diagnose(() -> @error "AndorSDK3Camera $(camera.unique_id): undoing a failed initialize failed too" failures cause)
    return nothing
end

"""
    shutdown(camera::AndorSDK3Camera)

Stop any acquisition (confirmed), close the camera, and give back the camera's count of the library; the last holder
finalizes it. Every step runs even if an earlier one failed, with Ctrl-C deferred, and the failures are thrown at the
end as one `AndorSDK3ShutdownError` (an interrupt that arrived is rethrown as the interrupt, after the failures are
logged). The stop runs under the camera's lock alone; the close and the release of the library run under the process's
record of handles, which is waited for after the stop: an interrupt that arrives during that wait ends `shutdown` with
the camera stopped and still open, and a second `shutdown` finishes it. `shutdown` replaces the acquisition a `capture`
in another task is waiting for, so that task throws and does not touch the closed camera. It closes the handle and gives
back the count the camera holds, whatever its phase says. After a successful close the phase is `:closed` and
`initialize` may be called again. A close that failed leaves the camera as it was (`:unknown`, or `:half_open` when
`initialize` had not completed) with its handle and its count of the library, so a second `shutdown` retries. On a closed
camera it makes no call on the camera, but it retries a finalize of the library that an earlier release could not
complete. A `shutdown` that completes every step, with no failure and no interrupt, clears `last_error`, on a closed
camera too.
"""
function shutdown(camera::AndorSDK3Camera)
    a = Attempts()
    with_diagnostics() do
        try
            @lock camera.lock begin
                camera.phase === :closed || (camera.acquisition_id += 1)
                camera.phase in (:closed, :idle, :half_open) || deferred!(() -> stop!(camera), a, "stop")
                sdk = camera.sdk
                locked_deferred!(REGISTRY_LOCK, a, "shutdown") do
                    closed = camera.handle == AT_HANDLE_UNINITIALISED || attempt!(() -> close_held!(camera), a, "close")
                    if closed
                        attempt!(a, "release the library") do
                            camera.library_held ? release_library!(sdk, camera) : settle_library!(sdk)
                        end
                        set_phase!(camera, camera.library_held ? :half_open : :closed)
                    else
                        camera.phase === :half_open || set_phase!(camera, :unknown)
                    end
                end
                camera.phase === :closed && isempty(a.failures) && a.interrupt === nothing &&
                    (camera.last_error = nothing)
            end
        catch e
            e isa InterruptException || rethrow()
            a.interrupt = e                     # between the steps, or waiting for the lock: the steps so far are kept
        end
        failures = a.failures
        isempty(failures) ||
            diagnose(() -> @error "AndorSDK3Camera $(camera.unique_id): shutdown did not complete cleanly" failures)
    end
    a.interrupt === nothing || throw(a.interrupt)
    isempty(a.failures) || throw(AndorSDK3ShutdownError(camera.unique_id, a.failures))
    return nothing
end

# --- The three setters -----------------------------------------------------------------------------------------
function send_exposure!(camera::AndorSDK3Camera)
    sdk, handle = camera.sdk, camera.handle
    low = get_float_min(sdk, handle, "ExposureTime")
    high = get_float_max(sdk, handle, "ExposureTime")
    low <= camera.exposure_time <= high ||
        throw(ArgumentError("AndorSDK3Camera $(camera.unique_id): exposure_time $(camera.exposure_time) s is outside " *
                            "the camera's range $low to $high s"))
    set_float(sdk, handle, "ExposureTime", camera.exposure_time)
    return nothing
end

# What the camera reports about the exposure it will use, read once, after every setting that can change it: the
# limits and values of the timing features depend on the others (M3 p.16). `ReadoutTime` is absent on Andor's simulated
# camera.
function refresh_actuals!(camera::AndorSDK3Camera)
    sdk, handle = camera.sdk, camera.handle
    camera.exposure_time_actual = get_float(sdk, handle, "ExposureTime")
    camera.readout_time_s = is_implemented(sdk, handle, "ReadoutTime") ? get_float(sdk, handle, "ReadoutTime") : NaN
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
        refresh_actuals!(camera)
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
        refresh_actuals!(camera)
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
        # the options are a diagnostic: an interrupt while reading them wins, with the refusal reported
        options = try
            join(enum_options(sdk, handle, "TriggerMode"), ", ")
        catch e2
            if e2 isa InterruptException
                diagnose() do
                    @error "AndorSDK3Camera $(camera.unique_id): interrupted while listing the trigger options after a refusal" refusal = e
                end
                rethrow()
            end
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
    with_diagnostics() do
        @lock camera.lock begin
            require_phase(camera, "settriggermode!")
            send_trigger_mode!(camera)
            refresh_actuals!(camera)
        end
    end
    return nothing
end

# --- capture ---------------------------------------------------------------------------------------------------
# Seconds a frame is given, read once before the start. With `frame_timeout_s` set, that. Otherwise `2 * period + 1`,
# where the period is the longer of the camera's cycle time (the reciprocal of `FrameRate`) and its exposure plus
# readout, as the camera reported them (plan 3.1, rule 6). With an external trigger the driver cannot know the period,
# so `capture` requires `frame_timeout_s`. The caller holds the lock.
function frame_deadline_s(camera::AndorSDK3Camera)
    explicit = camera.frame_timeout_s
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

# What one look found: the frame, decoded, and what became of its stop (`nothing`, or the error the stop ended with; an
# interrupt in the stop is returned, not thrown, and `capture` throws it once it has left the lock).
struct Arrival
    frame::Matrix{UInt16}
    stop_error::Union{Nothing,Exception}
end

# One look for the frame, under the lock, in a function of its own: the lock, the two checks, the poll and, when a
# frame is there, its checks, its decoding and its stop, all in the hold that proved the acquisition is still the
# camera's, so `abort` or `shutdown` cannot replace it between the proof and the stop. (Kept out of `wait_for_frame!`'s
# loop, and not inlined: Julia 1.11.9 compiled the same code inline into `Unreachable reached` when the poll threw.)
# Returns `nothing` when no frame is ready. The stop of a frame that was read is not a failure of the capture: a stop
# that fails leaves the camera `:unknown` with the failure in `last_error`, and the frame is returned with it.
@noinline function poll_once(camera::AndorSDK3Camera, id::Integer, buffer::Vector{UInt8})
    @lock camera.lock begin
        camera.acquisition_id == id ||
            error("AndorSDK3Camera $(camera.unique_id): capture stopped by abort or shutdown")
        camera.phase === :acquiring ||
            error("AndorSDK3Camera $(camera.unique_id): capture interrupted: the camera is $(camera.phase)")
        arrived = poll_buffer(camera.sdk, camera.handle)
        arrived === nothing && return nothing
        address, size = arrived
        (address in camera.queued && address == pointer(buffer)) ||
            error("AndorSDK3Camera $(camera.unique_id): the library returned a buffer at $address that this " *
                  "driver never queued")
        size == camera.layout.image_size_bytes ||
            error("AndorSDK3Camera $(camera.unique_id): the library returned $size bytes for a frame of " *
                  "$(camera.layout.image_size_bytes)")
        frame = decode_frame(camera.layout, buffer, camera.unique_id)
        # the stop is made in this hold, by `stop_deferred!`, whose own take of the lock is a reentrant one
        stop_error = try
            stop_deferred!(camera)
            nothing
        catch e
            e
        end
        return Arrival(frame, stop_error)
    end
end

# Poll for the frame: ask the library a question that returns at once, release the lock, `sleep`, ask again, until the
# deadline on the binding's monotonic clock. A Ctrl-C lands here, in the caller's own task.
function wait_for_frame!(camera::AndorSDK3Camera, id::Integer, buffer::Vector{UInt8}, timeout_s::Real)
    started = clock_ns(camera.sdk)
    while true
        arrived = poll_once(camera, id, buffer)
        arrived === nothing || return arrived
        elapsed_s(clock_ns(camera.sdk), started) > timeout_s &&
            error("AndorSDK3Camera $(camera.unique_id): no frame within $timeout_s s")
        sleep(0.001)
    end
end

"""
    capture(camera::AndorSDK3Camera) -> Matrix{UInt16}

Acquire one frame and return it as `(height, width)`, indexed `[y, x]`, `[1, 1]` at the top left, with the camera's row
padding dropped. Every start sends every setting (exposure, region of interest, trigger mode), reads back what the
camera reports (`exposure_time_actual`, `readout_time_s`), sets a fixed cycle of one frame and reads both back, reads
the frame layout the camera reports (`layout`), flushes the library's queues, queues one buffer and starts. The frame
is awaited by polling, with a deadline fixed before the start (`frame_timeout_s`, which must be a positive number
when set, else `2 * period + 1` seconds, the period being the longer of the cycle time and exposure plus readout);
with an external trigger `frame_timeout_s` is required and `capture` throws without a library call if it is not set.

Any failure, the deadline and an interrupt run the stop, which is confirmed, and then the error is thrown; the camera
ends `:idle`, or `:unknown` if the stop could not be confirmed (it then refuses to start again until `abort` succeeds).
A `shutdown` or `abort` from another task while `capture` waits makes `capture` throw without touching the camera.
A frame that arrived but whose stop then failed is returned, with the camera `:unknown` and the failure in
`last_error` and logged. Never returns `nothing`. Throws unless the camera is idle.
"""
function CameraInterface.capture(camera::AndorSDK3Camera)
    return with_diagnostics() do
        capture_frame(camera)
    end
end

# `capture` under `with_diagnostics`: what it has to say is said when it holds no lock.
function capture_frame(camera::AndorSDK3Camera)
    sdk = camera.sdk
    id = 0                      # nonzero once the camera may be acquiring: from then on a failure runs the stop
    buffer = UInt8[]
    frame = nothing
    stop_error = nothing
    timeout_s = 0.0
    try
        @lock camera.lock begin
            require_phase(camera, "capture")
            camera.trigger_mode === INTERNAL || camera.frame_timeout_s !== nothing ||
                throw(ArgumentError("AndorSDK3Camera $(camera.unique_id): trigger mode $(camera.trigger_mode) needs " *
                                    "frame_timeout_s: the driver cannot know the period of an external trigger"))
            camera.frame_timeout_s === nothing || frame_deadline_s(camera)       # refuse a bad timeout before any call
            send_exposure!(camera)
            send_roi!(camera)
            send_trigger_mode!(camera)
            refresh_actuals!(camera)
            camera.capture_mode = SINGLE_FRAME
            set_feature!(sdk, camera.handle, "CycleMode", "Fixed")
            set_feature!(sdk, camera.handle, "FrameCount", 1)
            layout = read_layout(sdk, camera.handle, camera.unique_id)
            require_decodable(layout, camera.unique_id)
            camera.layout = layout
            timeout_s = frame_deadline_s(camera)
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
        arrival = wait_for_frame!(camera, id, buffer, timeout_s)
        frame = arrival.frame
        stop_error = arrival.stop_error
    catch err
        cleanup_after_failure!(camera, id, err)
        rethrow()
    end
    # The frame is whole and valid and its stop has been made (`poll_once`). A stop that failed is recorded, logged and
    # makes the next start throw; it does not take the frame away. An interrupt is thrown, as it would have been where
    # it arrived.
    if stop_error !== nothing
        stop_error isa InterruptException && throw(stop_error)
        @error "AndorSDK3Camera $(camera.unique_id): the frame was read but the stop failed; the camera is " *
               "unconfirmed until abort succeeds" exception = stop_error
    end
    return frame
end

"""
    abort(camera::AndorSDK3Camera)

Stop any acquisition and confirm it, whatever the camera's phase: `AcquisitionStop`, `AT_Flush`, then `CameraAcquiring`
must read false (an error from `AcquisitionStop` on a camera that was not acquiring is not a failure if the camera is
then found stopped). The camera is left open and `:idle`. If the stop cannot be confirmed, or a read fails, the camera is
`:unknown`, `abort` throws, and `abort` may be called again. A task waiting in `capture` sees the acquisition replaced
and throws. Throws if the camera is not initialized, and if it is `:half_open` (`initialize` did not complete: only
`shutdown` is accepted).
"""
function CameraInterface.abort(camera::AndorSDK3Camera)
    with_diagnostics() do
        absorbed = @lock camera.lock begin
            require_phase(camera, "abort"; allowed = (:idle, :acquiring, :unknown))
            camera.acquisition_id += 1
            deferred(() -> stop!(camera), "stop")
        end
        note_absorbed_stop(camera, absorbed)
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
        require_phase(camera, "getfeature"; allowed = (:idle, :acquiring, :unknown))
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
option) and return the value read back; `export_state` then reports that value. Only while the camera is idle; throws if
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
feature given in `features` or set with `AndorSDK3.setfeature!`, as last read back, under the spelling it was last set with) and what the camera reported
(`exposure_time_actual`, `readout_time_s`, `pixel_encoding`, `sensor_temperature_c`, `temperature_status`,
`temperature_fresh`), and the driver's state (`phase`, `is_running`, `last_error`, which is empty once a later stop,
`initialize` or `shutdown` succeeds). A temperature that could not be read is `NaN` with `temperature_fresh = false`; it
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
        for (name, value) in values(camera.feature_values)
            attributes["feature.$name"] = value
        end
        return (attributes, nothing, Dict{String,Any}())
    end
end
