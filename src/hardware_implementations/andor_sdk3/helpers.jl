# What the driver's methods share: the process-level records of the library and of the handles open in it, the checks
# made before the library is used, the cleanup helper, the feature helpers, the frame layout and its decoding, and the
# one stop.

# --- The library and the handles this process holds --------------------------------------------------------------
# One record per binding (`AtCore()` is a singleton; a test passes its own), all under `REGISTRY_LOCK`. `LibraryState`
# says whether `AT_InitialiseLibrary` has been called and how many holders (cameras, `list_cameras` calls) use it; the
# last holder finalizes it (M3 p.14, p.27), and only when no handle is open. `HELD` lists every handle open in the
# library, a camera's or a probe's, so the library is never finalized with a handle open and an index is never opened
# twice.
#
# Ownership never runs ahead of or behind the library: each transfer (the library call and the record of it) runs
# under `REGISTRY_LOCK` and with Ctrl-C deferred (`Base.disable_sigint`), so no other task or thread sees one without the
# other and an interrupt is delivered after both, and the holder's own flag (`library_held`, `camera.handle`) is set in
# the same step. A call that fails changes no record. The functions that change a record (`forget_handle!`,
# `open_probe!`, `close_probes!`, `close_held!`, `acquire_library!`, `release_library!`, `settle_library!`) take the
# lock themselves, so a caller cannot forget it; the lock is reentrant, so a caller that holds it pays nothing. The order
# is always the camera's lock, then this one, and nothing holding this one takes a camera's lock.
const REGISTRY_LOCK = ReentrantLock()

mutable struct LibraryState
    count::Int                  # holders that have not released
    up::Bool                    # AT_InitialiseLibrary was called and AT_FinaliseLibrary has not succeeded since
end
const LIBRARY = IdDict{Any,LibraryState}()

mutable struct HeldHandle
    index::Int
    handle::Cint
    serial::String
    model::String
    owner::Symbol               # :camera, or :probe for a handle opened to read a model and serial
end
const HELD = IdDict{Any,Vector{HeldHandle}}()

# Stand-in for a camera as a holder of the library: `list_cameras` has no camera.
mutable struct LibraryUse
    library_held::Bool
end

# Buffers the library may still hold a pointer into, because a flush or a close failed: kept for the life of the
# process, a leak by design in place of a pointer to freed memory (M3 p.31). Its own lock, held for one statement, so
# the stop never waits on `list_cameras`' long hold of `REGISTRY_LOCK`.
const LEAK_LOCK = ReentrantLock()
const LEAKED_BUFFERS = Vector{Vector{UInt8}}()

library_state(sdk::SDK3Binding) = get!(() -> LibraryState(0, false), LIBRARY, sdk)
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
# The clock a wait reads, in nanoseconds: monotonic, so a change of the wall clock cannot end or extend a wait.
clock_ns(::SDK3Binding) = time_ns()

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

# True for the error of looking at something that is not there.
is_missing(e) = (e isa Base.IOError && e.code == Base.UV_ENOENT) || (e isa SystemError && e.errnum == Libc.ENOENT)

# The entries of `dir` whose name starts with one of `prefixes` and that an account other than `uid` owns, as
# `path => owner uid`; a link counts when its own owner or its target's owner is another account (its key then ends
# `-> target`). Only a missing folder, an entry that is gone by the time it is looked at and a link to nothing mean "no
# file": a folder that cannot be listed or an entry that cannot be inspected throws, because the library would then be
# run without knowing whether it will crash. Pure but for `readdir`, `lstat` and `stat`.
function foreign_scratch_files(dir::AbstractString, uid::Integer, prefixes = ANDOR_SCRATCH_PREFIXES)
    found = Pair{String,Int}[]
    names = try
        readdir(dir)
    catch e
        e isa SystemError || e isa Base.IOError || rethrow()
        is_missing(e) && return found
        error("Andor SDK3: the scratch folder $dir cannot be listed ($(sprint(showerror, e))), so whether another " *
              "account's files in it would crash the library cannot be checked. Make the folder readable.")
    end
    for name in names
        any(p -> startswith(name, p), prefixes) || continue
        path = joinpath(dir, name)
        inspect(f) = try
            f(path)
        catch e
            e isa SystemError || e isa Base.IOError || rethrow()
            is_missing(e) ? nothing :
                error("Andor SDK3: the scratch file $path cannot be inspected ($(sprint(showerror, e))), so whether it " *
                      "belongs to another account cannot be checked. Make the folder searchable.")
        end
        own = inspect(lstat)
        (own === nothing || !ispath(own)) && continue               # it went away between the listing and now
        Int(own.uid) == uid || (push!(found, path => Int(own.uid)); continue)
        if islink(own)                                              # the library follows it: its target's owner counts
            target = inspect(stat)
            (target === nothing || !ispath(target)) && continue     # a link to nothing
            Int(target.uid) == uid || push!(found, "$path -> $(readlink(path))" => Int(target.uid))
        end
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
        occursin(" -> ", path) ? "$path, whose target is owned by $name" : "$path, owned by $name"
    end
    error("Andor SDK3 would crash this process (SIGSEGV in AT_Open): its scratch files in $dir belong to another " *
          "account and Linux (fs.protected_regular=2) will not let it reopen them: " *
          join(describe.(found), "; ") * ". Remove them, or run the cameras from the account that owns them.")
end

preflight(sdk::SDK3Binding) = (require_64bit(word_size(sdk)); require_own_scratch_files(sdk); nothing)

# --- Cleanup that keeps interrupts ------------------------------------------------------------------------------
# A cleanup runs every step it has, whatever an earlier one did. A step that fails is recorded; an interrupt is
# remembered and thrown once the steps are done, ahead of every other failure, which is logged with it.
mutable struct Attempts
    failures::Vector{Pair{String,Any}}
    interrupt::Union{Nothing,InterruptException}
end
Attempts() = Attempts(Pair{String,Any}[], nothing)

function attempt!(f, a::Attempts, step::AbstractString)
    try
        f()
        return true
    catch e
        e isa InterruptException ? (a.interrupt = e) : push!(a.failures, String(step) => e)
        return false
    end
end

# Run `f` with Ctrl-C deferred, as the steps of a cleanup that must not be split. An interrupt that was waiting is
# delivered when the deferral ends, after every step: it is recorded in `a`, where `conclude!` throws it after the
# failures that came with it are logged, and not thrown from here past the code that reports them.
function deferred!(f, a::Attempts)
    try
        Base.disable_sigint(f)
    catch e
        e isa InterruptException || rethrow()
        a.interrupt = e
    end
    return nothing
end

# The steps are over. An interrupt wins and is thrown, with the other failures and the operation's own error `cause`
# logged first so they are not lost; otherwise the failures are returned.
function conclude!(a::Attempts, what::AbstractString, cause = nothing)
    if a.interrupt !== nothing
        (isempty(a.failures) && cause === nothing) ||
            @error "$what: interrupted; the failures that went with it" failures = a.failures cause
        throw(a.interrupt)
    end
    return a.failures
end

# --- The library count -----------------------------------------------------------------------------------------
# Take a count of the library for `holder` (a camera, or a `LibraryUse`), initializing it for the first holder.
function acquire_library!(sdk::SDK3Binding, holder)
    @lock REGISTRY_LOCK begin
        preflight(sdk)
        state = library_state(sdk)
        state.up || require_library(sdk)
        Base.disable_sigint() do
            state.up || (initialise_library(sdk); state.up = true)
            state.count += 1
            holder.library_held = true
        end
        reap_probes!(sdk)
    end
    return nothing
end

# Give back `holder`'s count, then finalize if that was the last and no handle is open. The two steps are separate:
# an interrupt or a failed finalize leaves a count of zero with the library up, which `settle_library!` finishes.
function release_library!(sdk::SDK3Binding, holder)
    @lock REGISTRY_LOCK begin
        holder.library_held || return nothing
        state = library_state(sdk)
        state.count > 0 ||
            error("Andor SDK3 driver: a holder gives back the library, whose count of holders is $(state.count); " *
                  "the records are inconsistent")
        Base.disable_sigint() do
            holder.library_held = false
            state.count -= 1
        end
        settle_library!(sdk)
    end
    return nothing
end

# Finalize the library when it is up, nobody holds it and no handle is open. A failed finalize leaves it up with a
# count of zero, so the next release, the next `shutdown` (even of a closed camera) or the next holder retries or
# takes it over.
function settle_library!(sdk::SDK3Binding)
    @lock REGISTRY_LOCK begin
        state = get(LIBRARY, sdk, nothing)
        state === nothing && return nothing
        (state.up && state.count == 0 && isempty(open_handles(sdk))) || return nothing
        Base.disable_sigint() do
            try
                finalise_library(sdk)
            catch e
                # a finalize that did happen but reported an error leaves a library that answers every call, and
                # every retry, with "not initialised": that is down
                e isa AndorSDK3Error && e.code == AT_ERR_NOTINITIALISED || rethrow()
            end
            state.up = false
        end
    end
    return nothing
end

# --- Handles ---------------------------------------------------------------------------------------------------
# Open `index` and record the handle as a probe's in one deferred step. The caller finds it again by index: an
# interrupt delivered when the step ends leaves a recorded handle that `close_probes!` closes.
function open_probe!(sdk::SDK3Binding, index::Integer)
    @lock REGISTRY_LOCK begin
        Base.disable_sigint() do
            handle = open_camera(sdk, index)
            push!(open_handles(sdk), HeldHandle(index, handle, "", "", :probe))
        end
        return open_handles(sdk)[held_at(sdk, index)]
    end
end

# Close every probe's handle. A failed close keeps the handle recorded (it is still open in the library) and is
# recorded in `a`, and in `stranded` as `index => error` when the caller wants to report it; `reap_probes!` and the next
# `close_probes!` retry it.
function close_probes!(sdk::SDK3Binding, a::Attempts, stranded = nothing)
    @lock REGISTRY_LOCK for entry in filter(h -> h.owner === :probe, copy(open_handles(sdk)))
        failed = length(a.failures)
        attempt!(a, "close the probe at index $(entry.index)") do
            Base.disable_sigint() do
                close_camera(sdk, entry.handle)
                forget_handle!(sdk, entry.handle)
            end
        end
        length(a.failures) > failed && stranded !== nothing && push!(stranded, entry.index => last(last(a.failures)))
    end
    return nothing
end

# Retry the close of probe handles an earlier operation could not close. Quiet: they were reported where they failed.
function reap_probes!(sdk::SDK3Binding)
    a = Attempts()
    close_probes!(sdk, a)
    a.interrupt === nothing || throw(a.interrupt)
    return nothing
end

# Look at `index`: open it, read its model and serial, call `keep(entry)` (true when the caller took the handle over),
# and close it unless it was kept. Returns `(model, serial, kept, failure, stranded)`. `failure` is the library's answer
# when the index would not open or read; `stranded` lists `index => error` for every probe handle, this one or an
# earlier one, that could not be closed and stays open in the library: the caller reports them. Any other exception, an
# interrupt included, is rethrown after the close is attempted, with the failures that went with it logged. The caller
# holds `REGISTRY_LOCK`.
function probe_index!(sdk::SDK3Binding, index::Integer, keep = entry -> false)
    model, serial, kept, failure = "", "", false, nothing
    cause = nothing
    try
        entry = open_probe!(sdk, index)
        entry.model = get_string(sdk, entry.handle, "CameraModel")
        entry.serial = get_string(sdk, entry.handle, "SerialNumber")
        model, serial = entry.model, entry.serial
        kept = keep(entry)
    catch e
        e isa AndorSDK3Error ? (failure = e) : (cause = e)
    end
    a = Attempts()
    stranded = Pair{Int,Any}[]
    close_probes!(sdk, a, stranded)
    failures = conclude!(a, "probing index $index", cause === nothing ? failure : cause)
    if cause !== nothing
        isempty(failures) || @error "closing the probe at index $index failed too" failures
        throw(cause)
    end
    return (; model, serial, kept, failure, stranded)
end

# Say that probe handles could not be closed: each stays open in this process until a later call closes it.
function report_stranded(stranded)
    for (index, e) in stranded
        @warn "AndorSDK3: the camera at index $index was opened to look at it and could not be closed again; it stays " *
              "open in this process and the next call that can retries the close" exception = e
    end
    return nothing
end

# Close the camera's own handle, forget it, and mark the camera closed, in one locked and deferred step. A failed close
# changes nothing.
function close_held!(camera::AndorSDK3Camera)
    # the library may hand the number of a handle it has just closed to the next open, so no other task may open
    # between the close and the record of it
    @lock REGISTRY_LOCK begin
        Base.disable_sigint() do
            close_camera(camera.sdk, camera.handle)
            forget_handle!(camera.sdk, camera.handle)
            camera.handle = AT_HANDLE_UNINITIALISED
            set_phase!(camera, :closed)
        end
    end
    return nothing
end

function leak_buffers!(camera)
    @lock LEAK_LOCK append!(LEAKED_BUFFERS, camera.buffers)
    drop_buffers!(camera)
    return nothing
end
function drop_buffers!(camera)
    empty!(camera.buffers)
    empty!(camera.queued)
    return nothing
end

# --- Phases ----------------------------------------------------------------------------------------------------
# One function sets the phase and `is_running` together: the shared panel reads `is_running`, and it is true exactly
# while an acquisition may be running or a stop is unconfirmed. `:half_open` is a camera whose `initialize` failed and
# whose close failed too: it is open in the library, was never set up and never started, and accepts only `shutdown`.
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
    elseif camera.phase === :half_open
        error("AndorSDK3Camera $(camera.unique_id): $what refused: initialize failed and the camera could not be " *
              "closed again; call `shutdown`")
    else
        error("AndorSDK3Camera $(camera.unique_id): $what refused: the camera is $(camera.phase); call `abort` first")
    end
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
# caller holds `camera.lock`. It follows Andor's own sequence (M3 p.32, p.46-47): `AcquisitionStop`, then `AT_Flush`
# whatever the stop answered, then `CameraAcquiring`. The stop is confirmed when the flush succeeded and
# `CameraAcquiring` reads false; the stop command's own answer is not the criterion, because a camera that was not
# acquiring may answer it with an error (unconfirmed fact 5), and its answer is kept only when the camera is then
# found still acquiring. If confirmed the phase is `:idle`; otherwise `:unknown`, the failure is in `last_error`, and
# the function throws. The queued buffers are dropped only after a flush that succeeded, and kept otherwise. It
# contains no point at which a task can switch but one lock held for a single statement (`leak_buffers!`): no `sleep`,
# no I/O, and no logger. A non-library exception (an interrupt) leaves `:unknown` and is rethrown. A closed camera is
# not touched. Returns the stop command's error when it was absorbed (the camera was found stopped anyway), else
# `nothing`; the caller may say so (`note_absorbed_stop`), once the state is recorded and outside the deferral.
function stop!(camera::AndorSDK3Camera)
    (camera.phase === :closed || camera.handle == AT_HANDLE_UNINITIALISED) && return nothing
    sdk, handle = camera.sdk, camera.handle
    stop_error = flush_error = read_error = nothing
    flushed = false
    acquiring = true
    try
        try
            command(sdk, handle, "AcquisitionStop")
        catch e
            e isa AndorSDK3Error || rethrow()
            stop_error = e
        end
        try
            flush_buffers(sdk, handle)
            flushed = true
        catch e
            e isa AndorSDK3Error || rethrow()
            flush_error = e
        end
        try
            acquiring = get_bool(sdk, handle, "CameraAcquiring")
        catch e
            e isa AndorSDK3Error || rethrow()
            read_error = e
        end
    catch e
        camera.last_error = e
        set_phase!(camera, :unknown)
        rethrow()
    finally
        flushed ? drop_buffers!(camera) : leak_buffers!(camera)
    end
    failure = flush_error !== nothing ? flush_error :
              read_error !== nothing ? read_error :
              !acquiring ? nothing :
              stop_error !== nothing ? stop_error :
              ErrorException("AndorSDK3Camera $(camera.unique_id): the camera still reports CameraAcquiring after the stop")
    if failure === nothing
        camera.last_error = nothing
        set_phase!(camera, :idle)
        return stop_error
    end
    camera.last_error = failure
    set_phase!(camera, :unknown)
    throw(failure)
end

# What the stop did not report: `AcquisitionStop` answered an error and the camera was found stopped anyway. A diagnostic,
# so it runs after the state is recorded and outside the deferral, where a logger may yield or be interrupted.
function note_absorbed_stop(camera::AndorSDK3Camera, stop_error)
    stop_error === nothing ||
        @debug "AndorSDK3Camera $(camera.unique_id): AcquisitionStop answered an error, but the camera was found stopped" stop_error
    return nothing
end

# `stop!` with Ctrl-C deferred, so a second interrupt cannot split the stop from its confirmation; it is delivered when
# the stop has finished. The lock is taken first: taking it can wait, and a deferred interrupt must not wait.
function stop_deferred!(camera::AndorSDK3Camera)
    absorbed = @lock camera.lock begin
        Base.disable_sigint() do
            stop!(camera)
        end
    end
    note_absorbed_stop(camera, absorbed)
    return nothing
end

# Stop only if acquisition `id` is still the camera's: `abort` or `shutdown` may have replaced it, and a replacement is
# not the caller's to stop. The identity is read under the lock, in the same hold as the stop.
function stop_if_current!(camera::AndorSDK3Camera, id::Integer)
    @lock camera.lock camera.acquisition_id == id && stop_deferred!(camera)
    return nothing
end

# An operation that began acquisition (acquisition `id`) failed with `err`: stop, so the camera ends `:idle`, or
# `:unknown` with the reason recorded; never acquiring and startable. `err` stays the error the caller sees, because
# it is the cause and, if it is an interrupt, must stay one. A stop that fails too is logged here, outside the
# stop, and is in `last_error`; the caller who catches `err` still cannot start the camera. A stop that is itself
# interrupted propagates that interrupt, with `err` logged. Nothing is stopped if `abort` or `shutdown` already
# replaced the acquisition: the identity is checked under the lock.
function cleanup_after_failure!(camera::AndorSDK3Camera, id::Integer, err)
    id == 0 && return nothing
    a = Attempts()
    attempt!(() -> stop_if_current!(camera, id), a, "stop")
    failures = conclude!(a, "the stop after a failed operation", err)
    isempty(failures) ||
        @error "AndorSDK3Camera $(camera.unique_id): the stop after a failed operation failed too; " *
               "the camera is unconfirmed until abort succeeds" operation_error = err stop_error = last(first(failures))
    return nothing
end
