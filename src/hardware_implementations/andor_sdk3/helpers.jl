# What the driver's methods share: the process-level records of the library and of the cameras held, the feature
# helpers, the frame layout and its decoding, and the one stop.

# --- The library and the cameras this process holds ------------------------------------------------------------
# `AT_InitialiseLibrary` and `AT_FinaliseLibrary` are counted per binding under one lock, so `list_cameras` or a
# second camera cannot finalize the library under an open one, and the last holder finalizes it (M3 p.14, p.27).
# A binding is a value (`AtCore()` is a singleton; a test passes its own), so the records are keyed by identity.
const REGISTRY_LOCK = ReentrantLock()
const LIBRARY_COUNT = IdDict{Any,Int}()

struct HeldCamera
    index::Int
    serial::String
    model::String
end
const HELD = IdDict{Any,Vector{HeldCamera}}()

# Buffers the library may still hold a pointer into, because a flush or a close failed: kept for the life of the
# process, a leak by design in place of a pointer to freed memory (M3 p.31).
const LEAKED_BUFFERS = Vector{Vector{UInt8}}()

# Refuse before the first call with a message about the installation, not a raw dlopen error. A test binding is
# always available.
require_library(::SDK3Binding) = nothing
function require_library(::AtCore)
    Libraries.isavailable(libatcore) ||
        error("Andor SDK3 library not found (looked for \"$(libatcore)\"). Install Andor's SDK3 or set " *
              "MICROSCOPECONTROL_LIBATCORE to the path of the core library (libatcore.so on Linux, atcore.dll on Windows).")
    Sys.islinux() && require_own_scratch_files()
    return nothing
end

# On Linux, SDK3 3.15.30175 keeps scratch files under fixed names in /tmp. When one exists but belongs to another
# account, Ubuntu's `fs.protected_regular=2` stops the library reopening it, the library does not check, and the
# process dies with SIGSEGV inside `AT_Open` (in libatdevregcam.so). Checked on the HSM computer: exit 139 with another
# account's files present, and a normal open and frame once they were removed.
const ANDOR_SCRATCH_FILES = ["/tmp/atdebug.log", "/tmp/atdevregcam.log", "/tmp/atdevcore.log", "/tmp/atdevsimcam.log",
                             "/tmp/patternout.txt", "/tmp/patternout_text.txt",
                             "/tmp/andor_pat_temp_CIS2051RO_AF.xml"]

current_uid() = Int(ccall(:getuid, Cuint, ()))

# The files among `paths` that exist and are owned by an account other than `uid`, as `path => owner uid`. A missing
# file and one that `uid` owns are fine. Pure but for `stat`.
function foreign_scratch_files(paths, uid::Integer)
    found = Pair{String,Int}[]
    for path in paths
        ispath(path) || continue
        owner = Int(stat(path).uid)
        owner == uid || push!(found, String(path) => owner)
    end
    return found
end

# Throw, naming each file and its owner, instead of letting the library crash the process. Called before the first
# library call.
function require_own_scratch_files(paths = ANDOR_SCRATCH_FILES, uid::Integer = current_uid())
    found = foreign_scratch_files(paths, uid)
    isempty(found) && return nothing
    describe((path, owner)) = begin
        passwd = Libc.getpwuid(UInt(owner), false)
        name = passwd === nothing ? "uid $owner" : "$(passwd.username) (uid $owner)"
        "$path, owned by $name"
    end
    error("Andor SDK3 would crash this process (SIGSEGV in AT_Open): its scratch files in /tmp belong to another " *
          "account and Linux (fs.protected_regular=2) will not let it reopen them: " *
          join(describe.(found), "; ") * ". Remove them, or run the cameras from the account that owns them.")
end

function acquire_library!(sdk::SDK3Binding)
    @lock REGISTRY_LOCK begin
        n = get(LIBRARY_COUNT, sdk, 0)
        if n == 0
            require_library(sdk)
            initialise_library(sdk)
        end
        LIBRARY_COUNT[sdk] = n + 1
    end
    return nothing
end

function release_library!(sdk::SDK3Binding)
    @lock REGISTRY_LOCK begin
        n = get(LIBRARY_COUNT, sdk, 0)
        n <= 0 && return nothing
        if n == 1
            # A finalize that fails (or is interrupted) leaves the count at 1: the library stays initialized for
            # the life of the process, and the next holder takes a count without initializing it again.
            finalise_library(sdk)
            delete!(LIBRARY_COUNT, sdk)
        else
            LIBRARY_COUNT[sdk] = n - 1
        end
    end
    return nothing
end

held_cameras(sdk::SDK3Binding) = @lock REGISTRY_LOCK copy(get(HELD, sdk, HeldCamera[]))
hold_camera!(sdk::SDK3Binding, held::HeldCamera) = @lock REGISTRY_LOCK push!(get!(HELD, sdk, HeldCamera[]), held)
function release_held!(sdk::SDK3Binding, serial::AbstractString)
    @lock REGISTRY_LOCK begin
        list = get(HELD, sdk, nothing)
        list === nothing && return nothing
        filter!(c -> c.serial != serial, list)
        isempty(list) && delete!(HELD, sdk)
    end
    return nothing
end

function leak_buffers!(camera)
    @lock REGISTRY_LOCK append!(LEAKED_BUFFERS, camera.buffers)
    empty!(camera.buffers)
    empty!(camera.queued)
    return nothing
end

# --- Phases ----------------------------------------------------------------------------------------------------
# One function sets the phase and `is_running` together: the shared panel reads `is_running`, and it is true exactly
# while an acquisition may be running or a stop is unconfirmed.
function set_phase!(camera::AndorSDK3Camera, phase::Symbol)
    camera.phase = phase
    camera.is_running = phase === :acquiring || phase === :unknown
    return nothing
end

# Refuse an operation the camera's phase does not allow, before any library call.
function require_phase(camera::AndorSDK3Camera, what::AbstractString; allowed::Tuple = (:idle,))
    camera.phase in allowed && return nothing
    if camera.phase === :closed
        error("AndorSDK3Camera $(camera.unique_id): $what refused: the camera is not initialized")
    elseif camera.phase === :idle
        error("AndorSDK3Camera $(camera.unique_id): $what refused: the camera is idle")
    else
        error("AndorSDK3Camera $(camera.unique_id): $what refused: the camera is $(camera.phase); call `abort` first")
    end
end

# --- Features --------------------------------------------------------------------------------------------------
# Set `name` by the Julia type of `value` and read it back (M3 p.44). Booleans, integers and option strings must
# match; a float is returned as the camera reports it. Returns the value read back.
function set_feature!(sdk::SDK3Binding, handle::Integer, name::AbstractString, value)
    if value isa Bool
        set_bool(sdk, handle, name, value)
        got = get_bool(sdk, handle, name)
    elseif value isa Integer
        set_int(sdk, handle, name, value)
        got = get_int(sdk, handle, name)
    elseif value isa AbstractFloat
        set_float(sdk, handle, name, value)
        return get_float(sdk, handle, name)
    else
        set_enum_string(sdk, handle, name, value)
        got = get_enum_string(sdk, handle, name)
    end
    got == value || error("feature $name: set to $(repr(value)) but the camera reports $(repr(got))")
    return got
end

# A driver default: skipped when the camera does not implement the feature (Andor's simulated camera lacks several
# that a Zyla has), never by the camera's name.
function set_default!(sdk::SDK3Binding, handle::Integer, name::AbstractString, value)
    is_implemented(sdk, handle, name) || return nothing
    set_feature!(sdk, handle, name, value)
    return nothing
end

# --- The frame -------------------------------------------------------------------------------------------------
# Read the geometry of the frame the camera will deliver (M3 p.33-34, p.37): stride times height must equal the
# image size. A camera without `AOIStride` (Andor's simulated camera) has none: the stride is the size over the height.
function read_layout(sdk::SDK3Binding, handle::Integer, unique_id::AbstractString)
    size = get_int(sdk, handle, "ImageSizeBytes")
    width = get_int(sdk, handle, "AOIWidth")
    height = get_int(sdk, handle, "AOIHeight")
    encoding = get_enum_string(sdk, handle, "PixelEncoding")
    height > 0 || error("AndorSDK3Camera $unique_id: the camera reports an AOI height of $height")
    if is_implemented(sdk, handle, "AOIStride")
        stride = get_int(sdk, handle, "AOIStride")
    else
        size % height == 0 ||
            error("AndorSDK3Camera $unique_id: ImageSizeBytes $size is not a whole number of rows of $height")
        stride = size ÷ height
    end
    stride * height == size ||
        error("AndorSDK3Camera $unique_id: AOIStride $stride times height $height is not ImageSizeBytes $size " *
              "(is metadata on?)")
    return FrameLayout(width, height, stride, size, encoding)
end

const DECODED_ENCODINGS = ("Mono16", "Mono12")

# Refuse a frame the driver does not decode, before anything is queued: the start throws, naming the encoding.
function require_decodable(layout::FrameLayout, unique_id::AbstractString)
    layout.encoding in DECODED_ENCODINGS ||
        error("AndorSDK3Camera $unique_id: pixel encoding \"$(layout.encoding)\" is not decoded by this driver " *
              "(it decodes $(join(DECODED_ENCODINGS, ", ")))")
    iseven(layout.stride_bytes) ||
        error("AndorSDK3Camera $unique_id: an odd row length of $(layout.stride_bytes) bytes for 16-bit pixels")
    layout.stride_bytes >= 2 * layout.width ||
        error("AndorSDK3Camera $unique_id: a row of $(layout.stride_bytes) bytes is too short for $(layout.width) " *
              "16-bit pixels")
    return nothing
end

# One conversion, here: the library's row-major buffer, rows from the top and leftmost pixel first, with its padding,
# to `(height, width)` indexed `[y, x]` (M3 p.33-34, p.36). Nothing else permutes or flips it.
function decode_frame(layout::FrameLayout, buffer::Vector{UInt8}, unique_id::AbstractString)
    require_decodable(layout, unique_id)
    words = reinterpret(UInt16, view(buffer, 1:layout.image_size_bytes))
    return CameraInterface.rowmajor_to_yx(words, layout.width, layout.height; stride = layout.stride_bytes ÷ 2)
end

# --- The stop --------------------------------------------------------------------------------------------------
# The one function that stops an acquisition and confirms it; `abort`, every cleanup and `shutdown` use it. The
# caller holds `camera.lock`. It reads `CameraAcquiring` first and sends `AcquisitionStop` only when the camera
# does not report false (so a fixed-length acquisition that ended by itself is never sent a stop), flushes
# whatever that returned, and requires `CameraAcquiring` to read false. If all of it succeeds the phase is `:idle`;
# if any part fails it is `:unknown`, the failure is in `last_error`, and the function throws. Buffers are dropped
# only after a flush that succeeded. It contains no point at which a task can switch: no `sleep`, no logging, no I/O.
# A non-library exception (an interrupt) leaves `:unknown` and is rethrown.
function stop!(camera::AndorSDK3Camera)
    sdk, handle = camera.sdk, camera.handle
    failure = nothing
    flushed = false
    try
        acquiring = nothing
        try
            acquiring = get_bool(sdk, handle, "CameraAcquiring")
        catch e
            e isa AndorSDK3Error || rethrow()
        end
        if acquiring !== false
            try
                command(sdk, handle, "AcquisitionStop")
            catch e
                e isa AndorSDK3Error || rethrow()
                failure = e
            end
        end
        try
            flush_buffers(sdk, handle)
            flushed = true
        catch e
            e isa AndorSDK3Error || rethrow()
            failure === nothing && (failure = e)
        end
        try
            if get_bool(sdk, handle, "CameraAcquiring")
                failure === nothing && (failure = ErrorException(
                    "AndorSDK3Camera $(camera.unique_id): the camera still reports CameraAcquiring after the stop"))
            end
        catch e
            e isa AndorSDK3Error || rethrow()
            failure === nothing && (failure = e)
        end
    catch e
        camera.last_error = e
        set_phase!(camera, :unknown)
        flushed ? (empty!(camera.buffers); empty!(camera.queued)) : leak_buffers!(camera)
        rethrow()
    end
    if flushed
        empty!(camera.buffers)
        empty!(camera.queued)
    else
        leak_buffers!(camera)
    end
    if failure === nothing
        set_phase!(camera, :idle)
        return nothing
    end
    camera.last_error = failure
    set_phase!(camera, :unknown)
    throw(failure)
end

# `stop!` with Ctrl-C deferred, so a second interrupt cannot split the stop from its confirmation; it is delivered
# when the stop has finished. The lock is taken first: taking it can wait, and a deferred interrupt must not wait.
function stop_deferred!(camera::AndorSDK3Camera)
    @lock camera.lock begin
        Base.disable_sigint() do
            stop!(camera)
        end
    end
    return nothing
end

# An operation that began acquisition (acquisition `id`) failed with `err`: stop, so the camera ends `:idle`, or
# `:unknown` with the reason recorded; never acquiring and startable. `err` stays the error the caller sees, because
# it is the cause and, if it is an interrupt, must stay one. A stop that fails too is logged here, outside the
# stop, and is in `last_error`; the caller who catches `err` still cannot start the camera. A stop that is itself
# interrupted propagates that interrupt. Nothing is stopped if another task's `abort` already replaced the acquisition.
function cleanup_after_failure!(camera::AndorSDK3Camera, id::Integer, err)
    id == 0 && return nothing
    try
        @lock camera.lock camera.acquisition_id == id && stop_deferred!(camera)
    catch stop_error
        stop_error isa InterruptException && rethrow()
        @error "AndorSDK3Camera $(camera.unique_id): the stop after a failed operation failed too; " *
               "the camera is unconfirmed until abort succeeds" operation_error = err stop_error = stop_error
    end
    return nothing
end
