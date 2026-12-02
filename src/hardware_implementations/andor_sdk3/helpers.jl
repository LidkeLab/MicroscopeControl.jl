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
# under `REGISTRY_LOCK` and with Ctrl-C deferred (`deferred`, below), so no other task or thread sees one without the
# other and an interrupt is delivered after both, and the holder's own flag (`library_held`, `camera.handle`) is set in
# the same step. A call that fails changes no record. The functions that change a record (`forget_handle!`,
# `open_probe!`, `close_probes!`, `close_held!`, `acquire_library!`, `release_library!`, `settle_library!`) take the
# lock themselves, so a caller cannot forget it; the lock is reentrant, so a caller that holds it pays nothing, and the
# lock is always taken before the deferral begins: a deferral never waits for a lock that another task can hold (the
# one exception is `LEAK_LOCK`, below, a spin lock that waits for one `append!`). The order is always the camera's
# lock, then this one, and nothing holding this one takes a camera's lock.
#
# Four rules hold for every function here and in `interface_methods.jl`, and are kept as rules and not site by site:
# 1. The driver writes no log message, so no logger can wait, be interrupted or ask for a lock. A failure that comes with
#    a thrown error travels inside it (`throw_over`: Julia's exception stack carries both, and `current_exceptions()`
#    lists them); a failure that does not make the operation throw is recorded where the caller can read it (a probe that
#    could not be closed is in the registry's record, in `list_cameras`' rows and in `export_state`; a failed stop is in
#    `last_error`).
# 2. Every deferral is `deferred!` (or `deferred`, `locked_deferred!`, which call it): it keeps the body's own error and
#    an interrupt delivered when the deferral ends, and reports both. `Base.disable_sigint` appears there and nowhere
#    else, because a bare one whose body throws with a signal pending skips the enclosing `finally`: a `@lock` around it
#    stays held.
# 3. The stop runs under the camera's lock alone, never under the registry. The registry lock covers a close, its
#    record and the release of the library, and is taken before the deferral; `list_cameras` and `find_camera!` also
#    hold it across the probing, by design.
# 4. After an interrupt is recorded, an operation waits for no lock except the one it needs to finish what it owns (the
#    close and the release of the library in `shutdown` and in the undoing of a failed `initialize`, the camera's
#    lock for the stop of a capture's own acquisition).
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
    errors::Vector{String}      # each distinct error a failed close of this handle gave, as `showerror` prints it
end
HeldHandle(index, handle, serial, model, owner) = HeldHandle(index, handle, serial, model, owner, String[])
const HELD = IdDict{Any,Vector{HeldHandle}}()

# Stand-in for a camera as a holder of the library: `list_cameras` has no camera.
mutable struct LibraryUse
    library_held::Bool
end

# Buffers the library may still hold a pointer into, because a flush or a close failed: kept for the life of the
# process, a leak by design in place of a pointer to freed memory (M3 p.31). Its own lock, a spin lock held for one
# `append!` by a task that waits for nothing: the stop never waits on `list_cameras`' long hold of `REGISTRY_LOCK`, and
# its wait is a spin at a safepoint with no yield, so no task interrupt can land in it and it cannot be part of a cycle.
const LEAK_LOCK = Threads.SpinLock()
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

# True for the error of looking at something that is not there.
is_missing(e) = e isa Base.IOError && e.code == Base.UV_ENOENT

# What the check asks of the file system, so a test can make one of them fail.
const SCRATCH_FS = (readdir = readdir, lstat = lstat, stat = stat, readlink = readlink)

# `f(path)`, `nothing` when the entry is gone by now, and an error naming `what` and the folder that must be fixed when
# it cannot be looked at.
function look_at(f, path::AbstractString, what::AbstractString, fix::AbstractString)
    try
        return f(path)
    catch e
        e isa Base.IOError || rethrow()
        is_missing(e) && return nothing
        error("Andor SDK3: $what cannot be inspected ($(sprint(showerror, e))), so whether it belongs to another " *
              "account cannot be checked. $fix")
    end
end

# How often an entry that changes under the check is looked at again before the check gives up.
const SCRATCH_LOOKS = 4

# One entry of the scratch folder: `path => owner uid` (or `"path -> target" => uid` for a link whose target belongs to
# another account) when the library would be run on a file of another account, `nothing` when it would not. An entry is
# judged as what it is when it is looked at: one that has stopped being a link between the listing and `readlink` (the
# call answers EINVAL) is looked at again, as the file or folder it now is; only an entry that is gone counts as no file,
# and one that keeps changing is refused.
function foreign_entry(dir::AbstractString, name::AbstractString, uid::Integer, fs)
    path = joinpath(dir, name)
    fix = "Make the folder $dir searchable."
    for _ in 1:SCRATCH_LOOKS
        own = look_at(fs.lstat, path, "the scratch file $path", fix)
        (own === nothing || !ispath(own)) && return nothing            # it went away between the listing and now
        Int(own.uid) == uid || return path => Int(own.uid)
        islink(own) || return nothing
        # the library follows a link: its target's owner counts
        target = try
            fs.readlink(path)
        catch e
            e isa Base.IOError || rethrow()
            e.code == Base.UV_EINVAL && continue                       # no longer a link: judge what it is now
            is_missing(e) && return nothing
            error("Andor SDK3: the scratch link $path cannot be inspected ($(sprint(showerror, e))), so whether it " *
                  "belongs to another account cannot be checked. $fix")
        end
        reached = look_at(fs.stat, path, "the target of the scratch link $path ($target)",
                          "Make the folder $(dirname(joinpath(dir, target))) searchable.")
        (reached === nothing || !ispath(reached)) && return nothing    # a link to nothing
        return Int(reached.uid) == uid ? nothing : ("$path -> $target" => Int(reached.uid))
    end
    error("Andor SDK3: the scratch entry $path kept changing while it was inspected, so whether it belongs to another " *
          "account cannot be checked. $fix")
end

# The entries of `dir` whose name starts with one of `prefixes` and that an account other than `uid` owns, as
# `path => owner uid`; a link counts when its own owner or its target's owner is another account (its key then ends
# `-> target`). Only a missing folder, an entry that is gone by the time it is looked at and a link to nothing mean "no
# file": a folder that cannot be listed or an entry, a link or a link's target that cannot be inspected throws, naming
# what and the folder to fix, because the library would then be run without knowing whether it will crash. Pure but for
# `fs` (`readdir`, `lstat`, `readlink` and `stat`).
function foreign_scratch_files(dir::AbstractString, uid::Integer, prefixes = ANDOR_SCRATCH_PREFIXES; fs = SCRATCH_FS)
    found = Pair{String,Int}[]
    names = try
        fs.readdir(dir)
    catch e
        e isa Base.IOError || rethrow()
        is_missing(e) && return found
        error("Andor SDK3: the scratch folder $dir cannot be listed ($(sprint(showerror, e))), so whether another " *
              "account's files in it would crash the library cannot be checked. Make the folder readable.")
    end
    for name in names
        any(p -> startswith(name, p), prefixes) || continue
        entry = foreign_entry(dir, name, uid, fs)
        entry === nothing || push!(found, entry)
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

# --- Failures that travel with an error, and cleanup that keeps interrupts --------------------------------------
# The driver writes no log message. When an operation throws and something else failed with it, the others are carried by
# the exception: Julia keeps the exceptions thrown while another is being handled as one stack, which the REPL prints
# as "caused by" and `current_exceptions()` lists, oldest first, the thrown one last.

# Throw `final` while the errors in `during` are being handled, one inside the other.
function throw_over(final, during)
    isempty(during) && throw(final)
    try
        throw(first(during))
    catch
        throw_over(final, @view during[2:end])
    end
end

# The exceptions that went with the one a `catch` is handling: what it was thrown over (`throw_over`), oldest first,
# leaving out the `outer` exceptions that an enclosing handler was handling before the `try` began.
function accompanying(outer::Integer)
    stack = current_exceptions()
    return Any[x.exception for x in view(stack, outer+1:length(stack)-1)]
end

# A cleanup runs every step it has, whatever an earlier one did. A step that fails is recorded; an interrupt is
# remembered and thrown once the steps are done, ahead of every other failure, which it carries.
mutable struct Attempts
    failures::Vector{Pair{String,Any}}
    interrupt::Union{Nothing,InterruptException}
end
Attempts() = Attempts(Pair{String,Any}[], nothing)

function attempt!(f, a::Attempts, step::AbstractString)
    outer = length(current_exceptions())             # what a caller further out is handling is not this step's
    try
        f()
        return true
    catch e
        e isa InterruptException ? (a.interrupt = e) : push!(a.failures, String(step) => e)
        for x in accompanying(outer)                    # what `f` threw `e` over went with it: a failure of this step too
            push!(a.failures, String(step) => x)
        end
        return false
    end
end

# The one deferral, and the only place `Base.disable_sigint` is called. Run `f` with Ctrl-C deferred, as a step that must
# not be split. What `f` throws is recorded in `a` under `step`, and an interrupt that was waiting is delivered when the
# deferral ends, after the step, and recorded in `a` too. The catch sits inside the region: a bare `disable_sigint` whose
# body throws with a signal pending delivers the interrupt in place of the error, and from the entry of the enclosing
# handler, so a `finally` around it never runs and a `@lock` stays held. Nothing is thrown from here: `conclude!` (or
# `deferred`) throws what `a` holds once every step has run and the failures can travel with the interrupt.
function deferred!(f, a::Attempts, step::AbstractString)
    try
        Base.disable_sigint(() -> attempt!(f, a, step))
    catch e
        e isa InterruptException || rethrow()
        a.interrupt = e
    end
    return nothing
end

# `deferred!` for a function that returns a value and throws its failure: the interrupt (the failure, if one went with it,
# travels with it), else the failure `f` threw.
function deferred(f, step::AbstractString)
    a = Attempts()
    result = Ref{Any}(nothing)
    deferred!(() -> (result[] = f()), a, step)
    throw_failures!(a)
    return result[]
end

# `f` with `l` held, taken before the deferral begins, as one `deferred!` step. Waiting for the lock is not deferred:
# an interrupt there is recorded in `a` and `f` does not run, so every caller must leave its objects in a state its
# own retry (`shutdown`) can finish before it calls this.
function locked_deferred!(f, l::Base.AbstractLock, a::Attempts, step::AbstractString)
    try
        @lock l deferred!(f, a, step)
    catch e
        e isa InterruptException || rethrow()
        a.interrupt = e
    end
    return nothing
end

# The steps are over. An interrupt wins and is thrown over the errors that go with it: `before`, the operation's own
# errors when the caller is not handling them at the time (a caller inside its `catch` leaves them out, because the
# stack has them already), and every failure recorded in `a`. Otherwise the failures are returned.
function conclude!(a::Attempts, before = ())
    a.interrupt === nothing || throw_over(a.interrupt, Any[before...; last.(a.failures)])
    return a.failures
end

# The steps are over and the operation is to throw what went wrong in them: an interrupt over every failure, else the
# first failure over the others.
function throw_failures!(a::Attempts)
    conclude!(a)
    isempty(a.failures) || throw_over(last(first(a.failures)), last.(@view a.failures[2:end]))
    return nothing
end

# --- The library count -----------------------------------------------------------------------------------------
# Take a count of the library for `holder` (a camera, or a `LibraryUse`), initializing it for the first holder, and close
# the probe handles an earlier operation left open (one that cannot be closed stays in the record, with its error).
function acquire_library!(sdk::SDK3Binding, holder)
    @lock REGISTRY_LOCK begin
        preflight(sdk)
        state = library_state(sdk)
        state.up || require_library(sdk)
        deferred("take a count of the library") do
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
        deferred("give back the library") do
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
        deferred("finalize the library") do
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
        deferred("open the camera at index $index") do
            handle = open_camera(sdk, index)
            push!(open_handles(sdk), HeldHandle(index, handle, "", "", :probe))
        end
        return open_handles(sdk)[held_at(sdk, index)]
    end
end

# A probe handle that could not be closed stays recorded (it is open in the library) with each distinct error its close
# gave; `reap_probes!` and the next `close_probes!` retry it. Nothing is logged: the record is what the caller reads
# (`list_cameras`' rows, the search's message, `export_state`).
function note_close_failure!(entry::HeldHandle, e)
    message = sprint(showerror, e)
    message in entry.errors || push!(entry.errors, message)
    return nothing
end

# The probe handles that are open now, `HeldHandle`s, in the order they were opened.
function stranded_probes(sdk::SDK3Binding)
    @lock REGISTRY_LOCK return HeldHandle[h for h in get(HELD, sdk, HeldHandle[]) if h.owner === :probe]
end

# Every distinct error the closes of a stranded probe gave, as one phrase.
describe_errors(entry::HeldHandle) = isempty(entry.errors) ? "no error was reported" : join(entry.errors, " | ")

# Close every probe's handle. A failed close keeps the handle recorded (it is still open in the library) with its error,
# and is recorded in `a`, an interrupt that arrives with it included; `reap_probes!` and the next `close_probes!` retry it.
function close_probes!(sdk::SDK3Binding, a::Attempts)
    @lock REGISTRY_LOCK for entry in filter(h -> h.owner === :probe, copy(open_handles(sdk)))
        failed = length(a.failures)
        deferred!(a, "close the probe at index $(entry.index)") do
            close_camera(sdk, entry.handle)
            forget_handle!(sdk, entry.handle)
        end
        length(a.failures) > failed && note_close_failure!(entry, last(a.failures[failed+1]))
    end
    return nothing
end

# Retry the close of probe handles an earlier operation could not close. A failure stays in the record; an interrupt is
# thrown, over the failures that came with it.
function reap_probes!(sdk::SDK3Binding)
    a = Attempts()
    close_probes!(sdk, a)
    conclude!(a)
    return nothing
end

# Look at `index`: open it, read its model and serial, call `keep(entry)` (true when the caller took the handle over),
# and close it unless it was kept. Returns `(model, serial, kept, failure)`. `failure` is the library's answer when the
# index would not open or read. A probe handle, this one or an earlier one, that could not be closed stays in the
# record. Any other exception, an interrupt included, is rethrown after the close is attempted, over the failures that
# went with it. The caller holds `REGISTRY_LOCK`.
function probe_index!(sdk::SDK3Binding, index::Integer, keep = entry -> false)
    model, serial, kept, failure = "", "", false, nothing
    cause = nothing
    outer = length(current_exceptions())
    with = Any[]                                    # what the look threw its error over
    try
        entry = open_probe!(sdk, index)
        entry.model = get_string(sdk, entry.handle, "CameraModel")
        entry.serial = get_string(sdk, entry.handle, "SerialNumber")
        model, serial = entry.model, entry.serial
        kept = keep(entry)
    catch e
        e isa AndorSDK3Error ? (failure = e) : (cause = e)
        with = accompanying(outer)
    end
    a = Attempts()
    close_probes!(sdk, a)
    before = Any[with...]                           # what an interrupt carries: the library's answer, or the cause
    cause !== nothing ? push!(before, cause) : failure === nothing || push!(before, failure)
    failures = conclude!(a, before)
    cause === nothing || throw_over(cause, Any[with...; last.(failures)])
    return (; model, serial, kept, failure)
end

# Close the camera's own handle, forget it, and mark the camera closed, in one locked and deferred step. A failed close
# changes nothing.
function close_held!(camera::AndorSDK3Camera)
    # the library may hand the number of a handle it has just closed to the next open, so no other task may open
    # between the close and the record of it
    @lock REGISTRY_LOCK begin
        deferred("close the camera") do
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
# while an acquisition may be running or a stop is unconfirmed. `:half_open` is a camera whose `initialize` has not
# completed: from its first step until it ends, and after it when it failed and undoing it failed too. It may hold a
# library handle and a count of the library, was never set up and never started, and accepts only `shutdown`, which
# closes what it holds, whatever the phase says.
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
        error("AndorSDK3Camera $(camera.unique_id): $what refused: the camera is half open: initialize did not " *
              "complete (it failed and the camera could not be closed again, or it was interrupted), or shutdown closed " *
              "the camera but could not give back its count of the library; call `shutdown`")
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
# found still acquiring (an answer the confirmed stop absorbed needs no record). If confirmed the phase is `:idle`;
# otherwise `:unknown`, the failure is in `last_error`, and the function throws. The state is published before the
# buffers are dealt with, and the queued buffers are dropped only after a flush that succeeded and kept otherwise. It
# contains no point at which a task can switch: no `sleep`, no I/O, no logger, and the one lock (`leak_buffers!`) is a
# spin lock. A non-library exception (an interrupt) leaves `:unknown` and is rethrown. A closed camera is not touched.
function stop!(camera::AndorSDK3Camera)
    (camera.phase === :closed || camera.handle == AT_HANDLE_UNINITIALISED) && return nothing
    sdk, handle = camera.sdk, camera.handle
    stop_error = flush_error = read_error = failure = nothing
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
        failure = flush_error !== nothing ? flush_error :
                  read_error !== nothing ? read_error :
                  !acquiring ? nothing :
                  stop_error !== nothing ? stop_error :
                  ErrorException("AndorSDK3Camera $(camera.unique_id): the camera still reports CameraAcquiring after the stop")
        camera.last_error = failure
        set_phase!(camera, failure === nothing ? :idle : :unknown)
    catch e
        camera.last_error = e
        set_phase!(camera, :unknown)
        rethrow()
    finally
        flushed ? drop_buffers!(camera) : leak_buffers!(camera)
    end
    failure === nothing || throw(failure)
    return nothing
end

# `stop!` with Ctrl-C deferred, so a second interrupt cannot split the stop from its confirmation; it is delivered when
# the stop has finished, and the stop's failure that went with it travels with it (`deferred`). The lock is taken first:
# taking it can wait, and a deferral must not wait.
function stop_deferred!(camera::AndorSDK3Camera)
    @lock camera.lock deferred(() -> stop!(camera), "stop")
    return nothing
end

# Stop only if acquisition `id` is still the camera's: `abort` or `shutdown` may have replaced it, and a replacement is
# not the caller's to stop. The identity is read under the lock, in the same hold as the stop.
function stop_if_current!(camera::AndorSDK3Camera, id::Integer)
    @lock camera.lock camera.acquisition_id == id && stop_deferred!(camera)
    return nothing
end

# An operation that began acquisition (acquisition `id`) failed with `err`, which the caller is handling: stop, so the
# camera ends `:idle`, or `:unknown` with the reason in `last_error`; never acquiring and startable. A stop that fails
# too is thrown after `err`, over it (the caller's `err` is the exception the caller gets, with the stop's failure
# in the stack beneath it), and is in `last_error`; the caller who catches `err` still cannot start the camera. A stop
# that is itself interrupted throws that interrupt, over the failures and `err`. Nothing is stopped if `abort` or
# `shutdown` already replaced the acquisition: the identity is checked under the lock.
function cleanup_after_failure!(camera::AndorSDK3Camera, id::Integer, err)
    id == 0 && return nothing
    a = Attempts()
    attempt!(() -> stop_if_current!(camera, id), a, "stop")
    failures = conclude!(a)
    isempty(failures) || throw_over(err, last.(failures))
    return nothing
end
