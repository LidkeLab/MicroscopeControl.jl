# What the driver's methods share: the process's record of the library and of the cameras open in it, the checks made
# before the library is used, the feature helpers, the frame layout and its decoding, and the stop.
#
# The driver checks every library return code and throws an error that names the call. It does not guard against an
# interrupt or decide what is safe for the system around it: a Ctrl-C may leave a camera in any state, and stopping it is
# the caller's business (a GUI's abort). Cleanup after a failure is an ordinary `try`/`finally`, and a failure in the
# cleanup does not replace the error that is being handled.

# --- The library and the handles this process holds --------------------------------------------------------------
# One record per binding (`AtCore()` is a singleton; a test passes its own), all under `REGISTRY_LOCK`. `LIBRARY` holds
# where each binding's library is: absent (`:down`) until `AT_InitialiseLibrary` succeeds, so a first initialization
# that failed is tried again at the next use; `:up` from then on, for the rest of the process; `:finalized` once the
# exit hook has called `AT_FinaliseLibrary`, after which every use throws without a library call. The manual allows a
# second initialization ("AT_InitialiseLibrary may be called again later by the same process if camera control is
# again required", M3 p.27), but with a USB 3 Zyla on Linux, SDK3 3.15.30175, an `AT_InitialiseLibrary` after an
# `AT_FinaliseLibrary` in one process never returned: it waited inside the USB transport. Whether a second one with no
# finalize between also hangs was not tried; the driver makes one only to retry a first one that failed. `HELD` lists
# the cameras open in the library, so an index is never opened twice, a listing reports an open camera from its
# record, and the exit hook knows whether a camera is still open. The lock order is the camera's lock, then this one,
# and nothing holding this one takes a camera's lock. `list_cameras` and `find_camera!` hold it from the library's
# initialization through the opens of the indexes they look at, so neither another opener nor the exit hook can come
# between.
const REGISTRY_LOCK = ReentrantLock()

const LIBRARY = IdDict{Any,Symbol}()

struct HeldHandle
    index::Int
    handle::Cint
    serial::String
    model::String
end
const HELD = IdDict{Any,Vector{HeldHandle}}()

library_state(sdk::SDK3Binding) = get(LIBRARY, sdk, :down)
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
# `UInt64` that wraps: elapsed time is the difference of two readings taken as unsigned numbers (`elapsed_ns`), and a
# deadline is compared with it in whole nanoseconds.
clock_ns(::SDK3Binding) = time_ns()
elapsed_ns(now::Unsigned, since::Unsigned) = UInt64(now) - UInt64(since)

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
# Initialize the library if this process has not, after the checks that come before it is loaded, and at that first
# success register the exit hook. Called at every use that may open an index (`list_cameras`, and `initialize` through
# `find_camera!`). After the exit hook's finalize it throws, with no library call.
function use_library!(sdk::SDK3Binding)
    @lock REGISTRY_LOCK begin
        state = library_state(sdk)
        state === :finalized &&
            error("Andor SDK3: the library was finalized at exit and cannot be initialized again in this process (an " *
                  "AT_InitialiseLibrary after AT_FinaliseLibrary never returned on the real library)")
        preflight(sdk)
        if state === :down
            require_library(sdk)
            initialise_library(sdk)
            LIBRARY[sdk] = :up
            registers_exit_hook(sdk) && atexit(() -> finalise_at_exit(sdk))
        end
    end
    return nothing
end

# The exit hook: finalize the library if this process initialized it and holds no camera in it. The library is marked
# finalized before the call, so `AT_FinaliseLibrary` is its last call, made or refused, and is never retried. With a
# camera still open the library is left up, as a killed process leaves it: the caller never shut the camera down, or
# will in an exit hook of its own, which Julia runs after this one if it was registered before the library's first use,
# and that `shutdown` must find the library up.
function finalise_at_exit(sdk::SDK3Binding)
    @lock REGISTRY_LOCK begin
        library_state(sdk) === :up || return nothing
        isempty(get(HELD, sdk, ())) || return nothing
        LIBRARY[sdk] = :finalized
        finalise_library(sdk)
    end
    return nothing
end

# Whether the binding's library is finalized by an exit hook, registered at its first successful initialization. The
# real library is; a test's recorder is not, unless it stands for the real library to show the hook registered and run.
registers_exit_hook(::SDK3Binding) = false
registers_exit_hook(::AtCore) = true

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

# Close the camera's own handle and forget it. Found with a USB 3 Zyla, SDK3 3.15.30175: a second `AT_Close` of a
# closed handle answers 12 (AT_ERR_INVALIDHANDLE) and does not crash, and a second `AT_Open` of an index the process
# holds succeeds and returns a new handle, so nothing stops it but the record kept here (`HELD`). A close that fails
# leaves the handle and the process's record of the open index as they were, so a second `shutdown` retries the close
# and no listing opens that index meanwhile. A close that succeeded lets no buffer go: a buffer still rooted when its
# handle is closed (no flush has succeeded since it was queued) is kept for the life of the process.
function close_held!(camera::AndorSDK3Camera)
    camera.handle == AT_HANDLE_UNINITIALISED && return nothing
    # the library may hand the number of a handle it has just closed to the next open, so no other task may open
    # between the close and the record of it
    @lock REGISTRY_LOCK begin
        handle = camera.handle
        close_camera(camera.sdk, handle)
        keep_for_process!(camera, handle)
        forget_handle!(camera.sdk, handle)
        camera.handle = AT_HANDLE_UNINITIALISED
    end
    return nothing
end

# --- The buffers the library may write into ----------------------------------------------------------------------
# The library keeps the address of every buffer queued to it and writes frames there until the buffer comes back from
# `AT_WaitBuffer` or an `AT_Flush` of that handle succeeds (M3 p.31, which says nothing of `AT_Close`). So a buffer is
# rooted here, for the process, from the moment it is queued until a flush succeeds, whatever happens to the camera that
# made it: a caller may drop the camera while a sequence runs, and the library must never write into memory the garbage
# collector freed. A failed flush followed by one that succeeds lets the buffers go; a buffer still rooted when its
# handle is closed is kept for the life of the process, even after a close that succeeded. One root per binding and
# handle, under its own lock (taken last: nothing holding it takes another).
const LIBRARY_BUFFERS = Dict{Tuple{SDK3Binding,Cint},Base.IdSet{Vector{UInt8}}}()
# The buffers of a handle closed while they were still rooted, per binding, kept for the life of the process: the
# handle's number may be given to the next open, whose own flush must not let them go.
const KEPT_FOR_PROCESS = IdDict{Any,Base.IdSet{Vector{UInt8}}}()
const BUFFER_LOCK = ReentrantLock()

function root_buffer!(sdk::SDK3Binding, handle::Integer, buffer::Vector{UInt8})
    @lock BUFFER_LOCK push!(get!(Base.IdSet{Vector{UInt8}}, LIBRARY_BUFFERS, (sdk, Cint(handle))), buffer)
    return nothing
end

# After an `AT_Flush` of `handle` succeeded: the library holds none of the camera's buffers any more.
function let_go_buffers!(camera::AndorSDK3Camera, handle::Integer)
    @lock BUFFER_LOCK delete!(LIBRARY_BUFFERS, (camera.sdk, Cint(handle)))
    empty!(camera.buffers)
    empty!(camera.queued)
    return nothing
end

# After an `AT_Close` of `handle` succeeded: what is still rooted for it moves to the set kept for the process.
function keep_for_process!(camera::AndorSDK3Camera, handle::Integer)
    @lock BUFFER_LOCK begin
        held = pop!(LIBRARY_BUFFERS, (camera.sdk, Cint(handle)), nothing)
        held === nothing || union!(get!(Base.IdSet{Vector{UInt8}}, KEPT_FOR_PROCESS, camera.sdk), held)
    end
    empty!(camera.buffers)
    empty!(camera.queued)
    return nothing
end
rooted_buffers(sdk::SDK3Binding, handle::Integer) =
    @lock BUFFER_LOCK collect(get(LIBRARY_BUFFERS, (sdk, Cint(handle)), Base.IdSet{Vector{UInt8}}()))
kept_for_process(sdk::SDK3Binding) =
    @lock BUFFER_LOCK collect(get(KEPT_FOR_PROCESS, sdk, Base.IdSet{Vector{UInt8}}()))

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
# `AOIStride` (Andor's simulated camera) is taken to pad no row in the 16-bit encodings: its rows are two bytes a
# pixel (any encoding not decoded is refused before a start). `Mono12Packed` without `AOIStride` is refused: a padded
# packed row and an image padded at its end give the same image size, so the rows cannot be found from it. On a USB 3
# Zyla (SDK3 3.15.30175) `ImageSizeBytes` equals `AOIStride` times `AOIHeight` at full frame, 64 x 64 and 100 x 50.
function read_layout(sdk::SDK3Binding, handle::Integer, unique_id::AbstractString)
    size = get_int(sdk, handle, "ImageSizeBytes")
    width = get_int(sdk, handle, "AOIWidth")
    height = get_int(sdk, handle, "AOIHeight")
    encoding = get_enum_string(sdk, handle, "PixelEncoding")
    height > 0 || error("AndorSDK3Camera $unique_id: the camera reports an AOI height of $height")
    if is_implemented(sdk, handle, "AOIStride")
        stride = get_int(sdk, handle, "AOIStride")
    else
        encoding == "Mono12Packed" &&
            error("AndorSDK3Camera $unique_id: pixel encoding Mono12Packed needs the camera's AOIStride to find its " *
                  "rows, and this camera has none; choose Mono12 or Mono16")
        stride = encoding in DECODED_ENCODINGS ? row_bytes(encoding, width) : size ÷ height
    end
    rows_span(stride, height) <= size ||
        error("AndorSDK3Camera $unique_id: a row of $stride bytes times height $height is more than ImageSizeBytes $size")
    return FrameLayout(width, height, stride, size, encoding)
end

const DECODED_ENCODINGS = ("Mono16", "Mono12", "Mono12Packed")

# The bytes `height` rows of `stride` bytes span, and the bytes a row of `width` pixels needs before any padding (two
# for a 16-bit word; for `Mono12Packed` three for each two pixels, two for a last pixel alone, M3 p.35). Both in checked
# arithmetic: a geometry whose span an `Int` cannot hold throws `OverflowError`, where a product that wrapped around to
# a small number would pass a bounds check.
rows_span(stride::Integer, height::Integer) = Base.checked_mul(Int(stride), Int(height))
row_bytes(encoding::AbstractString, width::Integer) =
    encoding == "Mono12Packed" ? Base.checked_add(Base.checked_mul(3, Int(width)), 1) ÷ 2 :
                                 Base.checked_mul(2, Int(width))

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

# `Mono12Packed`, row r of the buffer into row r + 1 of `dest` (M3 p.35): bytes b0 b1 b2 hold pixel A =
# b0 << 4 + (b1 & 0xF) and pixel B = b2 << 4 + (b1 >> 4). A row of an odd width ends with a pixel A alone, in two bytes.
# The packed decode is its own conversion to `[y, x]`, so it writes the destination directly, with no row-major copy.
# It runs over blocks of rows, a column of each block at a time, so the writes into the column-major `dest` are
# contiguous (a 2048 x 2048 frame decodes about eight times faster than row by row). The sizes are checked first, the
# spans in checked arithmetic, so every index is in bounds.
const PACKED_BLOCK_ROWS = 64
function unpack_packed!(dest::AbstractMatrix{UInt16}, layout::FrameLayout, buffer::AbstractVector{UInt8})
    width, height, stride = layout.width, layout.height, layout.stride_bytes
    size(dest) == (height, width) ||
        throw(DimensionMismatch("the destination is $(size(dest)); the frame is ($height, $width)"))
    (row_bytes("Mono12Packed", width) <= stride && length(buffer) >= rows_span(stride, height)) ||
        throw(ArgumentError("a buffer of $(length(buffer)) bytes with rows of $stride bytes cannot hold $height " *
                            "packed rows of $width pixels"))
    @inbounds for top in 0:PACKED_BLOCK_ROWS:height-1
        rows = top:min(top + PACKED_BLOCK_ROWS, height)-1
        for x in 0:2:width-1
            column = 3 * (x ÷ 2)
            pair = x + 1 < width
            for r in rows
                p = r * stride + column
                b0, b1 = UInt16(buffer[p+1]), UInt16(buffer[p+2])
                dest[r+1, x+1] = (b0 << 4) | (b1 & 0x000f)
                pair && (dest[r+1, x+2] = (UInt16(buffer[p+3]) << 4) | (b1 >> 4))
            end
        end
    end
    return dest
end

# One conversion, here, straight into `dest` (a new matrix, or a frame of a stack), so a frame is copied once: the
# library's row-major buffer, rows from the top and leftmost pixel first, with its padding, to `(height, width)` indexed
# `[y, x]` (M3 p.33-34, p.36). Nothing else permutes or flips it.
function decode_frame!(dest::AbstractMatrix{UInt16}, layout::FrameLayout, buffer::Vector{UInt8},
                       unique_id::AbstractString)
    require_decodable(layout, unique_id)
    layout.encoding == "Mono12Packed" && return unpack_packed!(dest, layout, buffer)
    words = reinterpret(UInt16, view(buffer, 1:rows_span(layout.stride_bytes, layout.height)))
    return CameraInterface.rowmajor_to_yx!(dest, words, layout.width, layout.height; stride = layout.stride_bytes ÷ 2)
end
decode_frame(layout::FrameLayout, buffer::Vector{UInt8}, unique_id::AbstractString) =
    decode_frame!(Matrix{UInt16}(undef, layout.height, layout.width), layout, buffer, unique_id)

# --- The stop --------------------------------------------------------------------------------------------------
# `AcquisitionStop`, with one rule for a camera that has already stopped: an answer of AT_ERR_NOTWRITABLE (5) followed
# by `CameraAcquiring` reading false counts as stopped. The Zyla answers 5 to a stop when it is idle (USB 3 Zyla, SDK3
# 3.15.30175), and it answered 5, then read false, to the stop of a sequence whose frames had stopped coming after its
# own memory filled. Any other failure, a `CameraAcquiring` that reads true or cannot be read included, throws the
# stop's own error.
function send_stop(camera::AndorSDK3Camera)
    sdk, handle = camera.sdk, camera.handle
    refused = try
        command(sdk, handle, "AcquisitionStop")
        nothing
    catch e
        (e isa AndorSDK3Error && e.code == AT_ERR_NOTWRITABLE) || rethrow()
        e
    end
    refused === nothing && return nothing
    stopped = try
        !get_bool(sdk, handle, "CameraAcquiring")
    catch e
        e isa AndorSDK3Error || rethrow()
        false
    end
    stopped || throw(refused)
    return nothing
end

# The library's part of a stop, the way Andor's own sequence does it (M3 p.32, p.46-47): `AcquisitionStop`
# (`send_stop`), then `AT_Flush` whatever the stop answered; the buffers leave the root once the flush succeeded, and
# if it failed they stay. A call that failed is thrown, the first one if both did. Changes nothing else: a start that
# fails before it tells the camera to start gives back what it queued with this alone. The caller holds `camera.lock`.
function stop_and_flush!(camera::AndorSDK3Camera)
    sdk, handle = camera.sdk, camera.handle
    failure = nothing
    try
        send_stop(camera)
    catch e
        e isa AndorSDK3Error || rethrow()
        failure = e
    end
    try
        flush_buffers(sdk, handle)
        let_go_buffers!(camera, handle)
    catch e
        e isa AndorSDK3Error || rethrow()
        failure === nothing && (failure = e)
    end
    failure === nothing || throw(failure)
    return nothing
end

# Stop an acquisition (`stop_and_flush!`). Every stop ends the acquisition for every read of it: `acquisition_id`
# changes, so a reader waiting between polls makes no further library call. The camera is `:idle` afterward. With
# `keep` (the stop at a sequence's last frame) the frames read and not yet delivered stay deliverable, unless the stop
# failed; otherwise they are dropped. A call that failed is thrown, the first one if both did. The caller holds
# `camera.lock`. A closed camera is not touched.
function stop!(camera::AndorSDK3Camera; keep::Bool = false)
    camera.handle == AT_HANDLE_UNINITIALISED && return nothing
    camera.acquisition_id += 1
    failure = nothing
    try
        stop_and_flush!(camera)
    catch e
        e isa AndorSDK3Error || rethrow()
        failure = e
    end
    set_phase!(camera, :idle)
    (keep && failure === nothing) || drop_frames!(camera)
    failure === nothing || throw(failure)
    return nothing
end

# The frames of the last sequence that were read and not delivered are dropped: by a start, `abort`, `shutdown`, any
# stop but the one at a sequence's last frame, and a failed `getdata` of a sequence that had already ended.
function drop_frames!(camera::AndorSDK3Camera)
    empty!(camera.pending)
    camera.completed_id = 0
    return nothing
end

# Stop only if acquisition `id` is still the camera's: `abort`, `shutdown`, another reader's failure or the sequence's
# own end may have stopped it, and a new acquisition may have replaced it; neither is the caller's to stop.
function stop_if_current!(camera::AndorSDK3Camera, id::Integer)
    @lock camera.lock camera.acquisition_id == id && stop!(camera)
    return nothing
end

# After a `getdata` of acquisition `id` failed: nothing of it stays readable. If it is still running it is stopped,
# which drops its frames; if it is the sequence that ended at its last frame, its frames not yet delivered are dropped,
# so a retry cannot return a stack that starts after a frame the failed call took and never returned. Another
# acquisition is left alone.
function end_failed_read!(camera::AndorSDK3Camera, id::Integer)
    @lock camera.lock begin
        if camera.acquisition_id == id
            stop!(camera)
        elseif camera.completed_id == id
            drop_frames!(camera)
        end
    end
    return nothing
end
