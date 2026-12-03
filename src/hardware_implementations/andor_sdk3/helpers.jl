# What the driver's methods share: the process's record of the library and of the cameras open in it, the checks made
# before the library is used, the feature helpers, the frame layout and its decoding, and the stop.
#
# The driver checks every library return code and throws an error that names the call. It does not guard against an
# interrupt or decide what is safe for the system around it: a Ctrl-C may leave a camera in any state, and stopping it is
# the caller's business (a GUI's abort). Cleanup after a failure is an ordinary `try`/`finally`, and a failure in the
# cleanup does not replace the error that is being handled.

# --- The library and the handles this process holds --------------------------------------------------------------
# One record per binding (`AtCore()` is a singleton; a test passes its own), all under `REGISTRY_LOCK`. `LibraryState`
# says whether `AT_InitialiseLibrary` has been called: once per process, at the first use, and never finalized while
# the process runs (the manual initializes and finalizes once per application, M3 p.14, p.27; a second initialization
# in one process waits forever inside the USB transport, found with a USB 3 Zyla on Linux, SDK3 3.15.30175). The real
# library is finalized once by an `atexit` hook (`finalise_at_exit`). `HELD` lists the cameras open in the library, so an index
# is never opened twice and a listing reports an open camera from its record. The lock order is the camera's lock, then
# this one, and nothing holding this one takes a camera's lock. `list_cameras` and `find_camera!` hold it while they
# open indexes to look at them, so no other opener can take an index meanwhile.
const REGISTRY_LOCK = ReentrantLock()

mutable struct LibraryState
    up::Bool                    # AT_InitialiseLibrary succeeded and the exit hook has not finalized the library
end
const LIBRARY = IdDict{Any,LibraryState}()

struct HeldHandle
    index::Int
    handle::Cint
    serial::String
    model::String
end
const HELD = IdDict{Any,Vector{HeldHandle}}()

library_state(sdk::SDK3Binding) = get!(() -> LibraryState(false), LIBRARY, sdk)
open_handles(sdk::SDK3Binding) = get!(() -> HeldHandle[], HELD, sdk)
held_at(sdk::SDK3Binding, index::Integer) = findfirst(h -> h.index == index, open_handles(sdk))
function forget_handle!(sdk::SDK3Binding, handle::Integer)
    @lock REGISTRY_LOCK begin
        list = open_handles(sdk)
        filter!(h -> h.handle != handle, list)
        isempty(list) && delete!(HELD, sdk)
    end
    return nothing
end

# --- Checks before the library is used -------------------------------------------------------------------------
# The binding supplies what the checks look at, so a test can point them elsewhere: a recorder is not a library, so
# it has no word size to refuse and no scratch folder, unless the test gives it one.
word_size(::SDK3Binding) = 64
word_size(::AtCore) = Sys.WORD_SIZE
scratch_dir(::SDK3Binding) = nothing
scratch_dir(::AtCore) = Sys.islinux() ? "/tmp" : nothing
current_uid(::SDK3Binding) = Sys.isunix() ? Int(ccall(:getuid, Cuint, ())) : -1
# The clock a wait reads, in nanoseconds: monotonic, so a change of the wall clock cannot end or extend a wait. A
# `UInt64` that wraps: elapsed time is the difference of two readings taken as unsigned numbers (`elapsed_s`).
clock_ns(::SDK3Binding) = time_ns()
elapsed_s(now::Unsigned, since::Unsigned) = Float64(UInt64(now) - UInt64(since)) * 1e-9

# `AT_EXP_CONV` is `WINAPI` (H3, atcore.h:18), which is stdcall on 32-bit Windows, and `@ccall` is cdecl there: every call
# would leave the stack unbalanced.
function require_64bit(bits::Integer)
    bits == 64 || error("Andor SDK3 binding: this Julia is $bits-bit; the driver supports 64-bit Julia only (the " *
                        "32-bit Windows library is stdcall and this binding calls it as cdecl)")
    return nothing
end

# Refuse before the library is loaded, with a message about the installation instead of a raw dlopen error.
require_library(::SDK3Binding) = nothing
function require_library(::AtCore)
    Libraries.isavailable(libatcore) ||
        error("Andor SDK3 library not found" * (isempty(libatcore) ? ": there is none for this operating system" :
              " (looked for \"$(libatcore)\")") * ". Install Andor's SDK3 or set MICROSCOPECONTROL_LIBATCORE to the " *
              "path of the core library (libatcore.so on Linux, atcore.dll on Windows).")
    return nothing
end

# On Linux, SDK3 3.15.30175 keeps scratch files in /tmp under names it builds from these prefixes (read off the
# strings of `libatblkbx` (`atdebug`, `-1.log`), `libatdevregcam` (`andor_pat_temp_<sensor>.xml`, `patternout.txt`,
# `patternout_text.txt`), `libatdevchamcam` (`atdevchameleon_GenICam.xml`) and the device layers' `atdev<name>` logs).
# When one exists but belongs to another account, Ubuntu's `fs.protected_regular=2` stops the library reopening it, the
# library does not check, and the process dies with SIGSEGV inside `AT_Open` (in libatdevregcam.so).
const ANDOR_SCRATCH_PREFIXES = ("atdebug", "atdev", "patternout", "andor_pat_temp_")

# The entries of `dir` whose name starts with one of `prefixes` and that an account other than `uid` owns, as
# `path => owner uid`. `stat` follows a link, as the library does, so a link counts by its target's owner; an entry that
# is gone by the time it is looked at, or a link to nothing, is skipped. A folder that is not there holds none.
function foreign_scratch_files(dir::AbstractString, uid::Integer, prefixes = ANDOR_SCRATCH_PREFIXES)
    found = Pair{String,Int}[]
    isdir(dir) || return found
    for name in readdir(dir)
        any(p -> startswith(name, p), prefixes) || continue
        path = joinpath(dir, name)
        info = stat(path)
        ispath(info) || continue
        Int(info.uid) == uid || push!(found, path => Int(info.uid))
    end
    return found
end

# Throw, naming each file and its owner, instead of letting the library crash the process. Runs before every
# operation that may open an index, and before the library is loaded.
function require_own_scratch_files(sdk::SDK3Binding)
    dir = scratch_dir(sdk)
    dir === nothing && return nothing
    found = foreign_scratch_files(dir, current_uid(sdk))
    isempty(found) && return nothing
    describe((path, owner)) = begin
        passwd = Libc.getpwuid(UInt(owner), false)
        name = passwd === nothing ? "uid $owner" : "$(passwd.username) (uid $owner)"
        "$path, owned by $name"
    end
    error("Andor SDK3 would crash this process (SIGSEGV in AT_Open): its scratch files in $dir belong to another " *
          "account and Linux (fs.protected_regular=2) will not let it reopen them: " *
          join(describe.(found), "; ") * ". Remove them, or run the cameras from the account that owns them.")
end

preflight(sdk::SDK3Binding) = (require_64bit(word_size(sdk)); require_own_scratch_files(sdk); nothing)

# --- The library -----------------------------------------------------------------------------------------------
# Initialize the library if this process has not, after the checks that come before it is loaded. Called at the first
# use: `initialize` and `list_cameras`.
function use_library!(sdk::SDK3Binding)
    @lock REGISTRY_LOCK begin
        preflight(sdk)
        state = library_state(sdk)
        if !state.up
            require_library(sdk)
            initialise_library(sdk)
            state.up = true
            register_exit_hook(sdk)
        end
    end
    return nothing
end

# Finalize the library once, if this process initialized it; the exit hook of the real library.
function finalise_at_exit(sdk::SDK3Binding)
    @lock REGISTRY_LOCK begin
        state = library_state(sdk)
        state.up || return nothing
        state.up = false
        finalise_library(sdk)
    end
    return nothing
end

# Only the real library is finalized at exit; a test calls `finalise_at_exit` on its fake.
register_exit_hook(::SDK3Binding) = nothing
register_exit_hook(sdk::AtCore) = atexit(() -> finalise_at_exit(sdk))

# --- Handles ---------------------------------------------------------------------------------------------------
# Open `index`, read its model and serial, and close it again, unless its serial is `keep` (a `String`): that handle is
# left open. Returns `(model, serial, handle, failure)`; `handle` is `AT_HANDLE_UNINITIALISED` unless it was kept, and
# `failure` is the library's answer when the index would not open or read. The caller holds `REGISTRY_LOCK`.
function probe_index!(sdk::SDK3Binding, index::Integer, keep = nothing)
    local handle
    try
        handle = open_camera(sdk, index)
    catch e
        e isa AndorSDK3Error || rethrow()
        return (; model = "", serial = "", handle = AT_HANDLE_UNINITIALISED, failure = e)
    end
    model = serial = ""
    failure = nothing
    kept = false
    try
        model = get_string(sdk, handle, "CameraModel")
        serial = get_string(sdk, handle, "SerialNumber")
        kept = serial == keep
    catch e
        e isa AndorSDK3Error || rethrow()
        failure = e
    finally
        kept || close_probe(sdk, handle, failure)
    end
    return (; model, serial, handle = kept ? handle : AT_HANDLE_UNINITIALISED, failure)
end

# Close a handle opened only to look at it. If the look failed and the close fails too, the look's failure is thrown:
# it came first.
function close_probe(sdk::SDK3Binding, handle::Integer, failure)
    failure === nothing && return close_camera(sdk, handle)
    try
        close_camera(sdk, handle)
    catch e
        e isa AndorSDK3Error || rethrow()
        throw(failure)
    end
    return nothing
end

# Close the camera's own handle and forget it. Found with a USB 3 Zyla, SDK3 3.15.30175: a second `AT_Close` of a closed
# handle answers 12 (AT_ERR_INVALIDHANDLE) and does not crash, and a second `AT_Open` of an index the process holds
# succeeds and returns a new handle, so nothing stops it but the record kept here (`HELD`). A close that fails leaves the handle and the process's record of the open
# index as they were, so a second `shutdown` retries the close and no listing opens that index meanwhile. The library is
# told of the close before the buffers it may have held are let go; if the close fails they are kept for good.
function close_held!(camera::AndorSDK3Camera)
    camera.handle == AT_HANDLE_UNINITIALISED && return nothing
    # the library may hand the number of a handle it has just closed to the next open, so no other task may open
    # between the close and the record of it
    @lock REGISTRY_LOCK begin
        handle = camera.handle
        try
            close_camera(camera.sdk, handle)
        catch
            leak_buffers!(camera)
            rethrow()
        end
        drop_buffers!(camera)
        forget_handle!(camera.sdk, handle)
        camera.handle = AT_HANDLE_UNINITIALISED
    end
    return nothing
end

# The buffers queued to the library stay referenced from the camera until a flush or a close succeeds, so the library
# never writes into freed memory (M3 p.31).
function drop_buffers!(camera)
    empty!(camera.buffers)
    empty!(camera.queued)
    return nothing
end

# A buffer whose flush or close failed may still be written into by the library, and the camera may be dropped: this
# process-wide set keeps it referenced for the life of the process.
const LEAKED_BUFFERS = Base.IdSet{Vector{UInt8}}()
const LEAK_LOCK = ReentrantLock()
function leak_buffers!(camera)
    @lock LEAK_LOCK union!(LEAKED_BUFFERS, camera.buffers)
    return nothing
end

# Run a cleanup step after a failure: its own failure does not replace the error being handled.
function after_failure(f)
    try
        f()
    catch
    end
    return nothing
end

# --- Phases ----------------------------------------------------------------------------------------------------
# One function sets the phase and `is_running` together: the shared panel reads `is_running`.
function set_phase!(camera::AndorSDK3Camera, phase::Symbol)
    camera.phase = phase
    camera.is_running = phase === :acquiring
    return nothing
end

# Refuse an operation the camera's phase does not allow, before any library call.
function require_phase(camera::AndorSDK3Camera, what::AbstractString; allowed::Tuple = (:idle,))
    camera.phase in allowed && return nothing
    camera.phase === :closed &&
        error("AndorSDK3Camera $(camera.unique_id): $what refused: the camera is not initialized")
    camera.phase === :idle &&
        error("AndorSDK3Camera $(camera.unique_id): $what refused: the camera is idle")
    error("AndorSDK3Camera $(camera.unique_id): $what refused: the camera is $(camera.phase); call `abort` first")
end

# --- Features --------------------------------------------------------------------------------------------------
# One rule for the names the driver sets itself, used by the constructor, `initialize` and `setfeature!`. The library
# looks a name up with its ASCII spaces removed and its case ignored (3.15.30175; Andor's own example writes
# "AOI Width"), so every spelling of an owned name is refused, not only the header's.
function require_settable_feature(name)
    name isa AbstractString || throw(ArgumentError("a feature name must be a string, got $(repr(name))"))
    isempty(name) && throw(ArgumentError("a feature name is empty"))
    normalize_feature_name(name) in OWNED_NORMALIZED &&
        throw(ArgumentError("feature $name is set by the driver itself and cannot be set by a caller"))
    return nothing
end

function require_feature_value(name, value)
    (value isa Bool || value isa Integer || value isa AbstractFloat || value isa AbstractString) ||
        throw(ArgumentError("feature $name: a value must be a Bool, Integer, AbstractFloat or String, got $(typeof(value))"))
    return nothing
end

function check_readback(name, value, got)
    got == value || error("feature $name: set to $(repr(value)) but the camera reports $(repr(got))")
    return got
end

# Set `name` by the Julia type of `value` and read it back (M3 p.44). Booleans, integers and option strings must
# match; a float is returned as the camera reports it. Returns the value read back.
set_feature!(sdk::SDK3Binding, handle::Integer, name::AbstractString, value::Bool) =
    check_readback(name, value, (set_bool(sdk, handle, name, value); get_bool(sdk, handle, name)))
set_feature!(sdk::SDK3Binding, handle::Integer, name::AbstractString, value::Integer) =
    check_readback(name, value, (set_int(sdk, handle, name, value); get_int(sdk, handle, name)))
function set_feature!(sdk::SDK3Binding, handle::Integer, name::AbstractString, value::AbstractFloat)
    set_float(sdk, handle, name, value)
    return get_float(sdk, handle, name)
end
set_feature!(sdk::SDK3Binding, handle::Integer, name::AbstractString, value::AbstractString) =
    check_readback(name, value, (set_enum_string(sdk, handle, name, value); get_enum_string(sdk, handle, name)))

# A driver default: skipped when the camera does not implement the feature (Andor's simulated camera lacks several
# that a Zyla has), never by the camera's name.
function set_default!(sdk::SDK3Binding, handle::Integer, name::AbstractString, value)
    is_implemented(sdk, handle, name) || return nothing
    set_feature!(sdk, handle, name, value)
    return nothing
end

# --- The frame -------------------------------------------------------------------------------------------------
# Read the geometry of the frame the camera will deliver (M3 p.33-34, p.37-38): the rows, stride times height, come first
# and fit in the image size, which may be larger (padding at the end of the image, metadata). A camera without
# `AOIStride` (Andor's simulated camera) pads no row: its rows are packed, the bytes the encoding needs for the
# width (any other encoding is refused before a start). On a USB 3 Zyla (SDK3 3.15.30175) `ImageSizeBytes` equals
# `AOIStride` times `AOIHeight` at full frame, 64 x 64 and 100 x 50.
function read_layout(sdk::SDK3Binding, handle::Integer, unique_id::AbstractString)
    size = get_int(sdk, handle, "ImageSizeBytes")
    width = get_int(sdk, handle, "AOIWidth")
    height = get_int(sdk, handle, "AOIHeight")
    encoding = get_enum_string(sdk, handle, "PixelEncoding")
    height > 0 || error("AndorSDK3Camera $unique_id: the camera reports an AOI height of $height")
    if is_implemented(sdk, handle, "AOIStride")
        stride = get_int(sdk, handle, "AOIStride")
    else
        stride = encoding in DECODED_ENCODINGS ? row_bytes(encoding, width) : size ÷ height
    end
    stride * height <= size ||
        error("AndorSDK3Camera $unique_id: a row of $stride bytes times height $height is more than ImageSizeBytes $size")
    return FrameLayout(width, height, stride, size, encoding)
end

const DECODED_ENCODINGS = ("Mono16", "Mono12", "Mono12Packed")

# The bytes a row of `width` pixels needs, before any padding: two for a 16-bit word, and for `Mono12Packed` three for
# each two pixels, two for a last pixel alone (M3 p.35).
row_bytes(encoding::AbstractString, width::Integer) = encoding == "Mono12Packed" ? (3 * width + 1) ÷ 2 : 2 * width

# Refuse a frame the driver does not decode, before anything is queued: the start throws, naming the encoding.
function require_decodable(layout::FrameLayout, unique_id::AbstractString)
    layout.encoding in DECODED_ENCODINGS ||
        error("AndorSDK3Camera $unique_id: pixel encoding \"$(layout.encoding)\" is not decoded by this driver " *
              "(it decodes $(join(DECODED_ENCODINGS, ", ")))")
    layout.encoding == "Mono12Packed" || iseven(layout.stride_bytes) ||
        error("AndorSDK3Camera $unique_id: an odd row length of $(layout.stride_bytes) bytes for 16-bit pixels")
    layout.stride_bytes >= row_bytes(layout.encoding, layout.width) ||
        error("AndorSDK3Camera $unique_id: a row of $(layout.stride_bytes) bytes is too short for $(layout.width) " *
              "$(layout.encoding) pixels")
    return nothing
end

# `Mono12Packed`, one row at a time into row-major order (M3 p.35): bytes b0 b1 b2 hold pixel A = b0 << 4 + (b1 & 0xF)
# and pixel B = b2 << 4 + (b1 >> 4). A row of an odd width ends with a pixel A alone, in two bytes.
function unpack_packed(layout::FrameLayout, buffer::AbstractVector{UInt8})
    width, height, stride = layout.width, layout.height, layout.stride_bytes
    values = Vector{UInt16}(undef, width * height)
    for r in 0:height-1
        row = r * stride
        out = r * width
        for x in 0:2:width-1
            p = row + 3 * (x ÷ 2)
            b0, b1 = UInt16(buffer[p+1]), UInt16(buffer[p+2])
            values[out+x+1] = (b0 << 4) | (b1 & 0x000f)
            x + 1 < width && (values[out+x+2] = (UInt16(buffer[p+3]) << 4) | (b1 >> 4))
        end
    end
    return values
end

# One conversion, here: the library's row-major buffer, rows from the top and leftmost pixel first, with its padding,
# to `(height, width)` indexed `[y, x]` (M3 p.33-34, p.36). Nothing else permutes or flips it.
function decode_frame(layout::FrameLayout, buffer::Vector{UInt8}, unique_id::AbstractString)
    require_decodable(layout, unique_id)
    if layout.encoding == "Mono12Packed"
        return CameraInterface.rowmajor_to_yx(unpack_packed(layout, buffer), layout.width, layout.height)
    end
    words = reinterpret(UInt16, view(buffer, 1:layout.stride_bytes*layout.height))
    return CameraInterface.rowmajor_to_yx(words, layout.width, layout.height; stride = layout.stride_bytes ÷ 2)
end

# --- The stop --------------------------------------------------------------------------------------------------
# Stop an acquisition the way Andor's own sequence does (M3 p.32, p.46-47): `AcquisitionStop`, then `AT_Flush` whatever
# the stop answered. With `only_if_acquiring` the stop is sent only when `CameraAcquiring` reads true (`abort`, which may
# find the camera idle). The camera is `:idle` afterward and the buffers are let go once the flush succeeded; if the
# flush failed they are kept for good. A call that failed is thrown, the first one if both did. The caller holds
# `camera.lock`. A closed camera is not touched.
function stop!(camera::AndorSDK3Camera; only_if_acquiring::Bool = false)
    camera.handle == AT_HANDLE_UNINITIALISED && return nothing
    sdk, handle = camera.sdk, camera.handle
    failure = nothing
    try
        if !only_if_acquiring || get_bool(sdk, handle, "CameraAcquiring")
            command(sdk, handle, "AcquisitionStop")
        end
    catch e
        e isa AndorSDK3Error || rethrow()
        failure = e
    end
    try
        flush_buffers(sdk, handle)
        drop_buffers!(camera)
    catch e
        e isa AndorSDK3Error || rethrow()
        leak_buffers!(camera)
        failure === nothing && (failure = e)
    end
    set_phase!(camera, :idle)
    empty!(camera.pending)                      # frames read and not delivered cannot be delivered after a stop
    failure === nothing || throw(failure)
    return nothing
end

# Stop only if acquisition `id` is still the camera's: `abort` or `shutdown` may have replaced it, and a replacement is
# not the caller's to stop.
function stop_if_current!(camera::AndorSDK3Camera, id::Integer)
    @lock camera.lock camera.acquisition_id == id && stop!(camera)
    return nothing
end
