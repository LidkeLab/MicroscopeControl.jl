# What the driver's methods share: the process's record of the library and of the cameras open in it, the buffers the
# library may write into, the feature helpers, the frame layout and its decoding, and the stop.
#
# The driver checks every library status and throws an error that names the call. It does not guard against an
# interrupt or decide what is safe for the system around it: a Ctrl-C may leave a camera in any state, and stopping it
# is the caller's business (a GUI's abort). Cleanup after a failure is an ordinary `try`/`finally`, and a failure in
# the cleanup does not replace the error that is being handled.

# --- The library and the cameras this process holds ----------------------------------------------------------------
# One record per binding (`PeakComfort()` is a singleton; a test passes its own), all under `REGISTRY_LOCK`.
# `LIBRARY_UP` holds the bindings whose library this process initialized (`peak_Library_Init` succeeded) and has not
# exited; `OPEN_SERIALS` the serial numbers of the cameras open in each, so a camera is never opened twice and the exit
# hook knows whether one is still open. The lock order is the camera's lock, then this one, and nothing holding this
# one takes a camera's lock. On the real library (IDS peak comfortC 1.16) an init after an exit works, and the two
# count: a second init wants a second exit. The driver makes one of each.
const REGISTRY_LOCK = ReentrantLock()
const LIBRARY_UP = Base.IdSet{Any}()
const OPEN_SERIALS = IdDict{Any,Set{String}}()

library_up(sdk::PeakBinding) = sdk in LIBRARY_UP
open_serials(sdk::PeakBinding) = get!(() -> Set{String}(), OPEN_SERIALS, sdk)

# The clock a wait reads, in nanoseconds: monotonic, so a change of the wall clock cannot end or extend a wait. A
# `UInt64` that wraps: elapsed time is the difference of two readings taken as unsigned numbers.
clock_ns(::PeakBinding) = time_ns()
elapsed_ns(now::Unsigned, since::Unsigned) = UInt64(now) - UInt64(since)

# Refuse before the library is loaded, with a message about the installation instead of a raw dlopen error.
require_library(::PeakBinding) = nothing
function require_library(::PeakComfort)
    Libraries.isavailable(libidspeak) ||
        error("IDS peak comfortC library not found" *
              (isempty(libidspeak) ? ": there is none for this operating system" : " (looked for \"$(libidspeak)\")") *
              ". Install IDS peak (with the comfortSDK) or set MICROSCOPECONTROL_LIBIDSPEAK to the path of " *
              "ids_peak_comfort_c.dll (libids_peak_comfort_c.so on Linux).")
    return nothing
end

# Whether the binding's library is exited by an exit hook, registered at its first successful initialization. The real
# library is; a test's recorder is not, unless it stands for the real library to show the hook registered and run.
registers_exit_hook(::PeakBinding) = false
registers_exit_hook(::PeakComfort) = true

# Initialize the library if this process has not, and at that first success register the exit hook. Called at every
# use that needs the library (`list_cameras`, `initialize`).
function use_library!(sdk::PeakBinding)
    @lock REGISTRY_LOCK begin
        library_up(sdk) && return nothing
        require_library(sdk)
        init_library(sdk)
        push!(LIBRARY_UP, sdk)
        registers_exit_hook(sdk) && atexit(() -> exit_at_exit(sdk))
    end
    return nothing
end

# The exit hook: exit the library if this process initialized it and holds no camera in it. With a camera still open
# the library is left up, as a killed process leaves it: the caller never shut the camera down, or will in an exit
# hook of its own, which Julia runs after this one if it was registered before the library's first use.
function exit_at_exit(sdk::PeakBinding)
    @lock REGISTRY_LOCK begin
        library_up(sdk) || return nothing
        isempty(get(OPEN_SERIALS, sdk, ())) || return nothing
        delete!(LIBRARY_UP, sdk)
        exit_library(sdk)
    end
    return nothing
end

# Close the camera's handle and forget it. A close that fails leaves the handle and the process's record as they
# were, so a second `shutdown` retries the close.
function close_held!(camera::IDSPeakCamera)
    camera.handle == C_NULL && return nothing
    @lock REGISTRY_LOCK begin
        handle = camera.handle
        close_camera(camera.sdk, handle)
        keep_for_process!(camera, handle)
        delete!(open_serials(camera.sdk), camera.serial)
        camera.handle = C_NULL
    end
    return nothing
end

# --- The buffers the library may write into ------------------------------------------------------------------------
# The library keeps the address of every buffer announced to it and writes frames there until the buffers are revoked
# (H: `peak_Acquisition_Buffer_Announce`: "the buffer memory must be valid for the time the acquisition runs"). So a
# buffer is rooted here, for the process, from the moment it is announced until a revoke succeeds, whatever happens to
# the camera object that made it: a caller may drop the camera while a sequence runs, and the library must never write
# into memory the garbage collector freed. The header does not say that closing a camera gives its buffers back, so a
# buffer still rooted when its handle is closed is kept for the life of the process. One root per binding and handle,
# under its own lock (taken last: nothing holding it takes another).
const LIBRARY_BUFFERS = Dict{Tuple{PeakBinding,PeakHandle},Vector{Vector{UInt8}}}()
const KEPT_FOR_PROCESS = IdDict{Any,Vector{Vector{UInt8}}}()
const BUFFER_LOCK = ReentrantLock()

# Make one buffer of `bytes`, root it, keep it, and announce it.
function announce_new_buffer!(camera::IDSPeakCamera, bytes::Int)
    buffer = Vector{UInt8}(undef, bytes)
    @lock BUFFER_LOCK push!(get!(() -> Vector{UInt8}[], LIBRARY_BUFFERS, (camera.sdk, camera.handle)), buffer)
    push!(camera.buffers, buffer)
    announce_buffer(camera.sdk, camera.handle, pointer(buffer), bytes)
    return buffer
end

# After a revoke of `handle`'s buffers succeeded: the library holds none of the camera's buffers any more.
function let_go_buffers!(camera::IDSPeakCamera, handle::PeakHandle)
    @lock BUFFER_LOCK delete!(LIBRARY_BUFFERS, (camera.sdk, handle))
    empty!(camera.buffers)
    return nothing
end

# After a close of `handle` succeeded: what is still rooted for it moves to the set kept for the process.
function keep_for_process!(camera::IDSPeakCamera, handle::PeakHandle)
    @lock BUFFER_LOCK begin
        held = pop!(LIBRARY_BUFFERS, (camera.sdk, handle), nothing)
        held === nothing || append!(get!(() -> Vector{UInt8}[], KEPT_FOR_PROCESS, camera.sdk), held)
    end
    empty!(camera.buffers)
    return nothing
end
rooted_buffers(sdk::PeakBinding, handle::PeakHandle) =
    @lock BUFFER_LOCK copy(get(LIBRARY_BUFFERS, (sdk, handle), Vector{UInt8}[]))
kept_for_process(sdk::PeakBinding) = @lock BUFFER_LOCK copy(get(KEPT_FOR_PROCESS, sdk, Vector{UInt8}[]))

# How many buffers a start announces. With `wanted` (the caller's `buffer_count`), that many. Otherwise as many as the
# acquisition has frames, up to `DEFAULT_RING_BYTES` of them and never fewer than 8, so a sequence that fits is never
# lost however late it is read. Never fewer than the library requires to start (`required`; 3 on a U3-3040CP).
const DEFAULT_RING_BYTES = 512 * 1024^2
function ring_size(frames::Integer, bytes::Integer, wanted::Union{Nothing,Integer}, required::Integer)
    wanted === nothing || return max(Int(wanted), Int(required))
    return max(Int(required), min(Int(frames), max(8, DEFAULT_RING_BYTES ÷ max(Int(bytes), 1))))
end

# Run a cleanup step after a failure: its own failure does not replace the error being handled.
function after_failure(f)
    try
        f()
    catch
    end
    return nothing
end

# --- Phases --------------------------------------------------------------------------------------------------------
# One function sets the phase and `is_running` together: the shared panel reads `is_running`.
function set_phase!(camera::IDSPeakCamera, phase::Symbol)
    camera.phase = phase
    camera.is_running = phase === :acquiring
    return nothing
end

# Refuse an operation the camera's phase does not allow, before any library call.
function require_phase(camera::IDSPeakCamera, what::AbstractString; allowed::Tuple = (:idle,))
    camera.phase in allowed && return nothing
    camera.phase === :closed &&
        error("IDSPeakCamera $(camera.unique_id): $what refused: the camera is not initialized")
    camera.phase === :idle &&
        error("IDSPeakCamera $(camera.unique_id): $what refused: the camera is idle")
    error("IDSPeakCamera $(camera.unique_id): $what refused: the camera is $(camera.phase); call `abort` first")
end

# --- Features ------------------------------------------------------------------------------------------------------
# The library has two ways to the camera's settings and lets one write at a time: while generic write access is
# enabled, every ordinary setter AND getter (`peak_ExposureTime_Get` too) answers `PEAK_STATUS_ACCESS_DENIED` ("getting
# the lock for convenience access failed"; found on a U3-3040CP, comfortC 1.16), and without it a generic write is
# refused. So generic writes run inside this bracket and nothing else does. If `f` failed and the disable fails too,
# `f`'s error is the one thrown.
function with_feature_writes(f, sdk::PeakBinding, handle::PeakHandle)
    enable_feature_writes(sdk, handle, true)
    local result
    try
        result = f()
    catch
        after_failure(() -> enable_feature_writes(sdk, handle, false))
        rethrow()
    end
    enable_feature_writes(sdk, handle, false)
    return result
end

function check_readback(name, value, got)
    got == value || error("feature $name: set to $(repr(value)) but the camera reports $(repr(got))")
    return got
end

# Set `name` by the Julia type of `value` and read it back. Booleans, integers and enumeration entries must match; a
# float is returned as the camera reports it. Returns the value read back. Runs inside `with_feature_writes`.
set_feature!(sdk::PeakBinding, handle::PeakHandle, name::AbstractString, value::Bool) =
    check_readback(name, value, (set_feature_bool(sdk, handle, name, value); get_feature_bool(sdk, handle, name)))
set_feature!(sdk::PeakBinding, handle::PeakHandle, name::AbstractString, value::Integer) =
    check_readback(name, value, (set_feature_int(sdk, handle, name, value); get_feature_int(sdk, handle, name)))
function set_feature!(sdk::PeakBinding, handle::PeakHandle, name::AbstractString, value::AbstractFloat)
    set_feature_float(sdk, handle, name, value)
    return get_feature_float(sdk, handle, name)
end
set_feature!(sdk::PeakBinding, handle::PeakHandle, name::AbstractString, value::AbstractString) =
    check_readback(name, value, (set_feature_enum(sdk, handle, name, value); get_feature_enum(sdk, handle, name)))

# Set one of a caller's features: refuse a name the camera does not have or will not write now, then set and read
# back. Runs inside `with_feature_writes`, where the access status says whether the write is possible.
function write_feature!(camera::IDSPeakCamera, name::AbstractString, value)
    sdk, handle = camera.sdk, camera.handle
    access = feature_access(sdk, handle, name)
    access_supported(access) ||
        error("IDSPeakCamera $(camera.unique_id): feature $name is not implemented by this camera")
    access_writable(access) ||
        error("IDSPeakCamera $(camera.unique_id): feature $name is not writable now")
    return set_feature!(sdk, handle, name, value)
end

# A string the camera reports about itself, or `""` where it has no such feature.
info_string(sdk::PeakBinding, handle::PeakHandle, name::AbstractString) =
    access_readable(feature_access(sdk, handle, name)) ? get_feature_string(sdk, handle, name) : ""

# --- The frame -----------------------------------------------------------------------------------------------------
# The bytes the pixels of a `width` x `height` frame take in `format`: one or two bytes a pixel unpacked, and for a
# packed format the pixels' bits end to end, rounded up to a byte. In checked arithmetic: a geometry whose span an
# `Int` cannot hold throws `OverflowError`, where a product that wrapped around to a small number would pass a bounds
# check.
function pixel_bytes(format::PixelFormat, width::Integer, height::Integer)
    pixels = Base.checked_mul(Int(width), Int(height))
    format.packed && return cld(Base.checked_mul(pixels, format.bits), 8)
    return format.bits == 8 ? pixels : Base.checked_mul(2, pixels)
end

# Read the geometry of the frame the camera will deliver: its region and pixel format as the camera reports them
# after the last setting, and the size of the buffer the library wants for it (the pixels' bytes rounded up to a
# multiple of 8 on a U3-3040CP). A format the driver does not decode is refused here, before anything is announced.
function read_layout(sdk::PeakBinding, handle::PeakHandle, unique_id::AbstractString)
    roi = get_roi(sdk, handle)
    name = pixel_format_name(get_pixel_format_code(sdk, handle))
    name in PIXEL_FORMAT_NAMES ||
        error("IDSPeakCamera $unique_id: pixel format $name is not decoded by this driver (it decodes " *
              "$(join(PIXEL_FORMAT_NAMES, ", ")))")
    width, height = Int(roi.size.width), Int(roi.size.height)
    (width > 0 && height > 0) || error("IDSPeakCamera $unique_id: the camera reports a region of $width x $height")
    bytes = required_buffer_size(sdk, handle)
    bytes >= pixel_bytes(pixel_format_named(name), width, height) ||
        error("IDSPeakCamera $unique_id: the library asks for buffers of $bytes bytes, too few for $width x $height " *
              "$name pixels")
    return FrameLayout(width, height, Int(roi.offset.x), Int(roi.offset.y), name, bytes)
end

# A packed format, into `dest`: pixel k (rows from the top, leftmost first) is the `bits` bits that start at bit
# `k * bits` of the buffer, lowest bit first, with nothing between rows (so a row of an odd number of 10-bit pixels
# ends inside a byte). `bits` is 10 or 12: a pixel then lies in two bytes, whatever bit it starts at. It runs over
# blocks of rows, a column of each block at a time, so the writes into the column-major `dest` are contiguous. The
# sizes are checked first, in checked arithmetic, so every index is in bounds.
const PACKED_BLOCK_ROWS = 64
function unpack_bits!(dest::AbstractMatrix{UInt16}, buffer::AbstractVector{UInt8}, width::Integer, height::Integer,
                      bits::Integer)
    bits in (10, 12) || throw(ArgumentError("a packed pixel of $bits bits is not decoded (10 or 12 are)"))
    size(dest) == (height, width) ||
        throw(DimensionMismatch("the destination is $(size(dest)); the frame is ($height, $width)"))
    needed = cld(Base.checked_mul(Base.checked_mul(Int(width), Int(height)), Int(bits)), 8)
    length(buffer) >= needed ||
        throw(ArgumentError("a buffer of $(length(buffer)) bytes cannot hold $height rows of $width packed " *
                            "$bits-bit pixels ($needed bytes)"))
    mask = UInt32(1) << bits - UInt32(1)
    @inbounds for top in 0:PACKED_BLOCK_ROWS:height-1
        rows = top:min(top + PACKED_BLOCK_ROWS, height)-1
        for x in 0:width-1, r in rows
            bit = (r * width + x) * bits
            at = bit >> 3
            word = UInt32(buffer[at+1]) | UInt32(buffer[at+2]) << 8
            dest[r+1, x+1] = ((word >> (bit & 7)) & mask) % UInt16
        end
    end
    return dest
end

# One conversion, here, straight into `dest` (a new matrix, or a frame of a stack), so a frame is copied once: the
# library's row-major buffer, rows from the top and leftmost pixel first, with no padding in a row, to
# `(height, width)` indexed `[y, x]`. Nothing else permutes or flips it. An 8-bit pixel is widened; a 10- or 12-bit
# pixel unpacked is a little-endian 16-bit word with the value in its low bits.
function decode_frame!(dest::AbstractMatrix{UInt16}, layout::FrameLayout, buffer::AbstractVector{UInt8})
    format = pixel_format_named(layout.format)
    width, height = layout.width, layout.height
    format.packed && return unpack_bits!(dest, buffer, width, height, format.bits)
    bytes = pixel_bytes(format, width, height)
    length(buffer) >= bytes ||
        throw(ArgumentError("a buffer of $(length(buffer)) bytes cannot hold $height rows of $width $(format.name) pixels"))
    pixels = format.bits == 8 ? view(buffer, 1:bytes) : reinterpret(UInt16, view(buffer, 1:bytes))
    return CameraInterface.rowmajor_to_yx!(dest, pixels, width, height)
end

# --- The stop ------------------------------------------------------------------------------------------------------
# The library's part of a stop: `peak_Acquisition_Stop`, which blocks until the acquisition has stopped and succeeds
# when none is running, then the revoke of the buffers whatever the stop answered; the buffers leave the root once the
# revoke succeeded, and if it failed they stay. A call that failed is thrown, the first one if both did. Changes
# nothing else. The caller holds `camera.lock`.
function stop_and_revoke!(camera::IDSPeakCamera)
    sdk, handle = camera.sdk, camera.handle
    failure = nothing
    try
        stop_frames(sdk, handle)
    catch e
        e isa IDSPeakError || rethrow()
        failure = e
    end
    try
        revoke_buffers(sdk, handle)
        let_go_buffers!(camera, handle)
    catch e
        e isa IDSPeakError || rethrow()
        failure === nothing && (failure = e)
    end
    failure === nothing || throw(failure)
    return nothing
end

# Stop an acquisition (`stop_and_revoke!`). Every stop ends the acquisition for every read of it: `acquisition_id`
# changes, so a reader waiting between asks makes no further library call. The camera is `:idle` afterward. With
# `keep` (the stop at a sequence's last frame) the frames read and not yet delivered stay deliverable, unless the stop
# failed; otherwise they are dropped. The caller holds `camera.lock`. A closed camera is not touched.
function stop!(camera::IDSPeakCamera; keep::Bool = false)
    camera.handle == C_NULL && return nothing
    camera.acquisition_id += 1
    failure = nothing
    try
        stop_and_revoke!(camera)
    catch e
        e isa IDSPeakError || rethrow()
        failure = e
    end
    set_phase!(camera, :idle)
    (keep && failure === nothing) || drop_frames!(camera)
    failure === nothing || throw(failure)
    return nothing
end

# The frames of the last sequence that were read and not delivered are dropped: by a start, `abort`, `shutdown`, any
# stop but the one at a sequence's last frame, and a failed `getdata` of a sequence that had already ended.
function drop_frames!(camera::IDSPeakCamera)
    empty!(camera.pending)
    camera.completed_id = 0
    return nothing
end

# Stop only if acquisition `id` is still the camera's: `abort`, `shutdown`, another reader's failure or the sequence's
# own end may have stopped it, and a new acquisition may have replaced it; neither is the caller's to stop.
function stop_if_current!(camera::IDSPeakCamera, id::Integer)
    @lock camera.lock camera.acquisition_id == id && stop!(camera)
    return nothing
end

# After a `getdata` of acquisition `id` failed: nothing of it stays readable. If it is still running it is stopped,
# which drops its frames; if it is the sequence that ended at its last frame, its frames not yet delivered are
# dropped, so a retry cannot return a stack that starts after a frame the failed call took and never returned.
function end_failed_read!(camera::IDSPeakCamera, id::Integer)
    @lock camera.lock begin
        if camera.acquisition_id == id
            stop!(camera)
        elseif camera.completed_id == id
            drop_frames!(camera)
        end
    end
    return nothing
end
