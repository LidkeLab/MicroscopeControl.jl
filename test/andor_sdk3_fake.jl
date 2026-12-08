# A recording stand-in for Andor's `atcore` library, for `AndorSDK3Camera` (`test/andor_sdk3.jl`).
#
# The seam is a value, not method replacement: `AndorSDK3Camera(sdk = fake)` holds a `FakeAtCore`, a subtype of
# `AndorSDK3.SDK3Binding` that implements the same raw functions as `AndorSDK3.AtCore` (`atcore.jl`) on its own type.
# Nothing is replaced globally, so this file can be included anywhere, and any number of fakes can exist at once.
# No test loads an Andor library.
#
# It models: a library that is initialised or not; a list of cameras, each with a serial, a model and a table of
# features (type, value, range or options, read-only, writable while acquiring); an input queue and an output queue of
# buffer addresses per camera; the camera's own memory; and a frame source that writes the bytes a camera would write,
# row padding included. A frame is exposed when the test says (`deliver!`) or, with `polls_before_frame` polls of
# `AT_WaitBuffer` since the start, by the poll itself: never on a clock, so no test depends on timing. An exposed frame
# is written into the oldest queued buffer; when none is queued it waits in the camera's memory, a first-in, first-out
# store of `memory_frames` frames, and is written into a buffer the moment `AT_QueueBuffer` hands one over. An exposure
# that finds no buffer queued and the memory full is one of two things (`overflow_silent`). Silent, as a USB 3 Zyla was
# seen to do (SDK3 3.15.30175), the Zyla profile's default: the frame is lost and counted (`dropped`), and so is every
# frame after it, even with buffers queued again; the camera exposes on and `CameraAcquiring` reads true, the frames in
# its memory are still delivered, nothing reports the loss (`AT_WaitBuffer` answers 13 when it has nothing while the
# cycle runs, and 11 once a fixed cycle has ended: what the real camera answers then is not measured), and the stop
# then answers 5 and stops the camera. Reported, as the
# manual and the header describe, the Simcam profile's default: the camera overflows, the acquisition ends, the frames
# in its memory are lost, frames already written into buffers are still returned, and then `AT_WaitBuffer` answers 100
# (`AT_ERR_HARDWARE_OVERFLOW`). What a reported overflow leaves behind is a knob (`overflow_leaves_armed`):
# `CameraAcquiring` still true and `AcquisitionStop` accepted (the default), or `CameraAcquiring` false and the stop
# answered as on an idle camera. In the `"Software"` trigger mode an exposure needs
# one `SoftwareTrigger` command. A frame's pixels are the sensor's (`pixel_value`) plus the frame's index since the
# start, so the order of frames shows. Two profiles: `zyla_camera`, with the features of Andor's Zyla Feature Reference,
# origin 1 and a stride larger than the row; and `simcam_camera`, with only the features of the Simcam Feature
# Reference, which lacks `AOIStride`, `ReadoutTime`, `TemperatureStatus`, `SimplePreAmpGainControl`, `FirmwareVersion`,
# `InterfaceType`, `AccumulateCount`, `MetadataEnable`, `VerticallyCentreAOI` and the `SoftwareTrigger` command. The
# Zyla profile answers as a real one did (USB 3 Zyla, SDK3 3.15.30175): `ExposureTime` is not writable while
# `TriggerMode` is "External Exposure"; `AcquisitionStop` on an idle camera answers 5 (`idle_stop_code = 5`); and after
# a fixed cycle ends by itself `CameraAcquiring` stays true and `AcquisitionStart` answers 5 until `AcquisitionStop`
# (`needs_stop = true`). The Simcam profile keeps the old answers: the stop on an idle camera succeeds,
# `CameraAcquiring` reads false after the cycle, and a second start succeeds. Both are knobs a test can set.
#
# It records every call in order (`calls`), and reports as `violations` the things a correct driver never does: a
# call before the library is initialised or after it is finalised, an `AT_InitialiseLibrary` after an
# `AT_FinaliseLibrary` (on the real library the second initialisation in one process never returns, found with a USB 3
# Zyla on Linux, SDK3 3.15.30175; a test cannot hang, so the fake records it as a fault), a call on a handle that is
# not open, a buffer queued twice without coming back, a close with buffers still queued, a finalise with a handle
# open, a set while acquiring of a feature that is not writable then, a blocking wait, a camera opened twice, and a
# buffer the library refuses (misaligned, code 16; wrong size, code 15). Every test asserts `violations(fake)` is what
# it expects.
#
# It can inject any return code for any call (optionally only for one feature or one call number, once or
# always), an exception from inside any call, a hook run before
# each call and one run after the effect of AT_InitialiseLibrary, AT_FinaliseLibrary, AT_Open and AT_Close (where a test runs
# another task between a call's effect and its return), a camera that never delivers, an address that was never
# queued, a known address returned a second time after it came back (`duplicate_after`), a buffer returned shorter
# than it was queued, a row length that does not fit the width, a feature that is implemented and not readable
# (`unreadable`: `AT_IsReadable` answers false and a read of its value answers 4, `AT_ERR_NOTREADABLE`), a
# camera that answers `AcquisitionStop` with an error when it is not acquiring (`idle_stop_code`), a camera that
# refuses `AcquisitionStart` until the finished acquisition was stopped (`needs_stop`), a camera memory of any size
# (`memory_frames`) and what an overflow of it leaves behind (`overflow_leaves_armed`), and another program holding a
# camera. As a binding it also answers what the driver checks before it uses a library: its word size, its scratch
# folder and the uid that owns the process (`bits`, `scratch`, `uid`), the event of the library being loaded (`events`,
# whose order against the checks the tests assert), the monotonic clock its waits read (`clock`, a stand-in: see
# `stepping_clock` and `still_clock`), and whether it stands for the real library at exit, so the driver registers its
# exit hook for it (`exit_hook`). It can reuse the number of a closed handle for the next open (`reuse_handles`), as the
# real library may. A feature is looked up as the library does, with ASCII spaces removed and case ignored.
module AndorSDK3Fake

using MicroscopeControl

const AS = MicroscopeControl.HardwareImplementations.AndorSDK3

export FakeAtCore, FakeCamera, zyla_camera, simcam_camera, inject!, clear_injections!, violations, calls, callnames,
       deliver!, pixel_value, queued_count, stepping_clock, still_clock

# --- the model ---------------------------------------------------------------------------------------------------
mutable struct Feature
    kind::Symbol                  # :int :float :bool :enum :string :command
    value::Any                    # Int, Float64, Bool, the enum option String, String
    lo::Any
    hi::Any
    options::Vector{String}
    readonly::Bool
    locked::Bool                  # not writable while acquiring
end

feature_int(v; lo = typemin(Int), hi = typemax(Int), ro = false, locked = false) =
    Feature(:int, v, lo, hi, String[], ro, locked)
feature_float(v; lo = -Inf, hi = Inf, ro = false, locked = false) = Feature(:float, v, lo, hi, String[], ro, locked)
feature_bool(v; ro = false, locked = false) = Feature(:bool, v, nothing, nothing, String[], ro, locked)
feature_enum(options, v; ro = false, locked = false) = Feature(:enum, v, nothing, nothing, collect(options), ro, locked)
feature_string(v) = Feature(:string, v, nothing, nothing, String[], true, false)
feature_command() = Feature(:command, nothing, nothing, nothing, String[], false, false)

mutable struct FakeCamera
    profile::Symbol
    features::Dict{String,Feature}
    open::Bool
    handle::Int
    acquiring::Bool
    input::Vector{Tuple{Ptr{UInt8},Int}}      # queued, not yet filled
    output::Vector{Tuple{Ptr{UInt8},Int}}     # filled, not yet returned by AT_WaitBuffer
    frames_done::Int                          # exposed since the last AcquisitionStart
    polls::Int                                # AT_WaitBuffer polls since the last AcquisitionStart
    stride_granularity::Int                   # bytes a row is padded up to
    open_code::Int                            # nonzero: AT_Open answers this (another program holds the camera)
    never_deliver::Bool
    bogus_address::Bool                       # AT_WaitBuffer returns an address that was never queued
    bogus::Vector{UInt8}
    idle_stop_code::Int                       # what AcquisitionStop answers when the camera is not acquiring
    needs_stop::Bool                          # AcquisitionStart is refused until a finished acquisition was stopped
    armed::Bool                               # started and not yet stopped, even if a fixed cycle has ended by itself
    short_return::Int                         # AT_WaitBuffer reports this many bytes fewer than were queued
    stride_override::Int                      # nonzero: the row length in bytes, whatever the width needs
    size_override::Int                        # nonzero: ImageSizeBytes, whatever the rows and the metadata come to
    memory::Vector{Int}                       # frames exposed while no buffer was queued (their index), oldest first
    memory_frames::Int                        # how many frames the camera's memory holds
    overflow_leaves_armed::Bool               # after an overflow CameraAcquiring reads true and the stop is accepted
    overflowed::Bool                          # it has: the acquisition ended and AT_WaitBuffer answers 100 when empty
    triggers::Int                             # software triggers sent and not yet used for a frame
    duplicate_after::Int                      # nonzero: after this many buffers returned, the last comes back once more
    returned::Int                             # buffers AT_WaitBuffer has returned since the start
    last_returned::Tuple{Ptr{UInt8},Int}      # the last of them
    unreadable::Vector{String}                # features implemented and not readable now
    overflow_silent::Bool                     # a full memory loses frames without a word (the USB 3 Zyla's way)
    dropped::Int                              # frames lost that way since the last AcquisitionStart
end

# A camera with the fake's defaults for everything a test sets afterwards.
new_camera(profile, features; granularity, idle_stop_code, needs_stop, overflow_silent) =
    FakeCamera(profile, features, false, 0, false, [], [], 0, 0, granularity, 0, false, false, UInt8[],
               idle_stop_code, needs_stop, false, 0, 0, 0, Int[], 32, true, false, 0, 0, 0, (Ptr{UInt8}(0), 0),
               String[], overflow_silent, 0)

struct Call
    n::Int
    name::Symbol
    handle::Int
    feature::String
    value::Any
end

mutable struct Injection
    call::Union{Nothing,Symbol}
    feature::Union{Nothing,String}
    nth::Union{Nothing,Int}
    code::Cint
    exception::Union{Nothing,Exception}
    remaining::Int                            # -1: always
    skip::Int                                 # matching calls let through before the injection starts
end

mutable struct FakeAtCore <: AS.SDK3Binding
    cameras::Vector{FakeCamera}
    initialised::Bool
    calls::Vector{Call}
    violations::Vector{String}
    injections::Vector{Injection}
    hook::Union{Nothing,Function}
    next_handle::Int
    polls_before_frame::Int
    system::Dict{String,Feature}
    after_hook::Union{Nothing,Function}       # run after the effect of the four lifecycle calls, before they return
    scratch::Union{Nothing,String}            # the folder the driver checks for another account's files
    uid::Int                                  # the account this "process" runs as
    bits::Int                                 # the word size this "Julia" has
    events::Vector{Symbol}                    # what the driver did around the library: `:load`, the library being loaded
    reuse_handles::Bool                       # AT_Open hands out the number of a handle that was closed, as a library may
    freed::Vector{Int}                        # the handle numbers AT_Close has released, newest last
    clock::Union{Nothing,Function}            # what the driver's waits read, in ns; nothing: the real clock (no test)
    exit_hook::Bool                           # stands for the real library at exit: the driver registers its exit hook
end

function FakeAtCore(cameras::FakeCamera...; polls_before_frame = 1)
    system = Dict("DeviceCount" => feature_int(length(cameras); ro = true),
                  "SoftwareVersion" => feature_string("3.15.fake"))
    return FakeAtCore(collect(FakeCamera, cameras), false, Call[], String[], Injection[], nothing, 100,
                      polls_before_frame, system, nothing, nothing, 1000, 64, Symbol[], false, Int[], stepping_clock(),
                      false)
end

# The stand-in clocks, in nanoseconds; no test reads the real one, so no test can fail on a slow machine. A wait's
# deadline is measured from its own first reading, so only the readings within one wait count against it.
# `stepping_clock`, every fake's default, moves `step_ns` (1 ms) at each reading: a wait whose frame comes after a few
# polls never nears its deadline, and one whose frame never comes ends at it after a bounded number of polls (two
# readings each, so a deadline of about a second in a few hundred). It is atomic, as the shared panel's reader reads it
# from another thread.
function stepping_clock(step_ns::Integer = 1_000_000)
    now = Threads.Atomic{UInt64}(0)
    return () -> Threads.atomic_add!(now, UInt64(step_ns)) + UInt64(step_ns)
end

# A clock that stands still, for a test that decides when time passes: it reads `now[]`, which the test moves (zero if
# it never does), or what `read` returns. After `readings` readings in a row at one value it jumps an hour ahead (and
# stays there), so a wait that a regression leaves without its frame on a clock nobody moves fails at its deadline
# instead of hanging.
const HOUR_NS = UInt64(3_600_000_000_000)
function still_clock(read::Function = () -> UInt64(0); readings::Integer = 5_000)
    last, count, ahead = Ref{Union{Nothing,UInt64}}(nothing), Ref(0), Ref(UInt64(0))
    return () -> begin
        t = UInt64(read())
        if t === last[]
            (count[] += 1) >= readings && (ahead[] += HOUR_NS; count[] = 0)
        else
            last[], count[] = t, 0
        end
        t + ahead[]
    end
end
still_clock(now::Ref; kwargs...) = still_clock(() -> now[]; kwargs...)

violations(f::FakeAtCore) = copy(f.violations)
calls(f::FakeAtCore) = copy(f.calls)
callnames(f::FakeAtCore) = Symbol[c.name for c in f.calls]
queued_count(c::FakeCamera) = length(c.input) + length(c.output)

function inject!(f::FakeAtCore; call = nothing, feature = nothing, nth = nothing, code = 0, exception = nothing,
                 times = 1, skip = 0)
    push!(f.injections, Injection(call, feature, nth, Cint(code), exception, times, skip))
    return nothing
end
clear_injections!(f::FakeAtCore) = empty!(f.injections)

# A camera of the Zyla profile. `width` x `height` is the sensor; rows are padded up to a multiple of `granularity` bytes.
function zyla_camera(; serial = "TEST-0001", width = 60, height = 40, granularity = 16)
    pix(v; kwargs...) = feature_int(v; kwargs...)
    features = Dict{String,Feature}(
        "CameraModel" => feature_string("ZYLA-4.2P-USB3"),
        "SerialNumber" => feature_string(serial),
        "FirmwareVersion" => feature_string("1.2.3.4"),
        "InterfaceType" => feature_string("USB3"),
        "SensorWidth" => feature_int(width; ro = true),
        "SensorHeight" => feature_int(height; ro = true),
        "PixelWidth" => feature_float(6.5; ro = true),
        "PixelHeight" => feature_float(6.5; ro = true),
        "AOIHBin" => feature_int(1; lo = 1, hi = 8, locked = true),
        "AOIVBin" => feature_int(1; lo = 1, hi = 8, locked = true),
        "AOIWidth" => feature_int(width; lo = 1, hi = width, locked = true),
        "AOILeft" => feature_int(1; lo = 1, hi = width, locked = true),
        "AOIHeight" => feature_int(height; lo = 1, hi = height, locked = true),
        "AOITop" => feature_int(1; lo = 1, hi = height, locked = true),
        "AOIStride" => feature_int(0; ro = true),              # derived
        "ImageSizeBytes" => feature_int(0; ro = true),         # derived
        "AccumulateCount" => feature_int(1; lo = 1, hi = 1000, locked = true),
        "MetadataEnable" => feature_bool(false; locked = true),
        "VerticallyCentreAOI" => feature_bool(false; locked = true),
        "SensorCooling" => feature_bool(false),
        "SensorTemperature" => feature_float(-5.0; ro = true),
        "TemperatureStatus" => feature_enum(["Cooler Off", "Stabilised", "Cooling", "Drift", "Not Stabilised", "Fault"],
                                            "Cooling"; ro = true),
        "ExposureTime" => feature_float(0.01; lo = 1e-5, hi = 30.0),
        "ReadoutTime" => feature_float(0.0095; ro = true),
        "FrameRate" => feature_float(50.0; lo = 1.0, hi = 100.0),
        "CycleMode" => feature_enum(["Fixed", "Continuous"], "Fixed"; locked = true),
        "FrameCount" => feature_int(1; lo = 1, hi = 2^31 - 1, locked = true),
        "TriggerMode" => feature_enum(["Internal", "Software", "External", "External Start", "External Exposure"],
                                      "Internal"; locked = true),
        "PixelEncoding" => feature_enum(["Mono12", "Mono12Packed", "Mono16", "Mono32"], "Mono16"; locked = true),
        "SimplePreAmpGainControl" => feature_enum(["11-bit (high well capacity) or 12-bit (high well capacity)",
                                                   "11-bit (low noise) or 12-bit (low noise)",
                                                   "16-bit (low noise & high well capacity)"],
                                                  "16-bit (low noise & high well capacity)"; locked = true),
        "AuxiliaryOutSource" => feature_enum(["FireRow1", "FireRowN", "FireAll", "FireAny"], "FireRow1"),
        "MultitrackCount" => feature_int(0; lo = 0, hi = 256, locked = true),
        "ExternalTriggerDelay" => feature_float(0.0; lo = 0.0, hi = 10.0, locked = true),
        "PixelReadoutRate" => feature_enum(["280 MHz", "100 MHz"], "280 MHz"; locked = true),
        "CameraAcquiring" => feature_bool(false; ro = true),   # derived
        "AcquisitionStart" => feature_command(),
        "AcquisitionStop" => feature_command(),
        "SoftwareTrigger" => feature_command(),
    )
    # as the real camera answers (found with a USB 3 Zyla, SDK3 3.15.30175): AcquisitionStop on an idle camera is
    # refused (5), a finished fixed cycle leaves CameraAcquiring true and AcquisitionStart refused until the stop, and
    # a full memory loses frames without reporting it
    return new_camera(:zyla, features; granularity, idle_stop_code = 5, needs_stop = true, overflow_silent = true)
end

# A camera of the Simcam profile: only the features of Andor's Simcam Feature Reference, no row padding.
function simcam_camera(; serial = "SIM-0001", width = 48, height = 36)
    features = Dict{String,Feature}(
        "CameraModel" => feature_string("SIMCAM CMOS"),
        "SerialNumber" => feature_string(serial),
        "SensorWidth" => feature_int(width; ro = true),
        "SensorHeight" => feature_int(height; ro = true),
        "PixelWidth" => feature_float(6.5; ro = true),
        "PixelHeight" => feature_float(6.5; ro = true),
        "AOIHBin" => feature_int(1; lo = 1, hi = 8, locked = true),
        "AOIVBin" => feature_int(1; lo = 1, hi = 8, locked = true),
        "AOIWidth" => feature_int(width; lo = 1, hi = width, locked = true),
        "AOILeft" => feature_int(1; lo = 1, hi = width, locked = true),
        "AOIHeight" => feature_int(height; lo = 1, hi = height, locked = true),
        "AOITop" => feature_int(1; lo = 1, hi = height, locked = true),
        "ImageSizeBytes" => feature_int(0; ro = true),         # derived
        "SensorCooling" => feature_bool(false),
        "SensorTemperature" => feature_float(20.0; ro = true),
        "ExposureTime" => feature_float(0.01; lo = 1e-5, hi = 30.0),
        "FrameRate" => feature_float(50.0; lo = 1.0, hi = 100.0),
        "CycleMode" => feature_enum(["Fixed", "Continuous"], "Fixed"; locked = true),
        "FrameCount" => feature_int(1; lo = 1, hi = 2^31 - 1, locked = true),
        "TriggerMode" => feature_enum(["Internal", "Software", "External", "External Start", "External Exposure",
                                       "Advanced"], "Internal"; locked = true),
        "PixelEncoding" => feature_enum(["Mono8", "Mono12", "Mono12Packed", "Mono16", "Mono32"], "Mono16";
                                        locked = true),
        "CameraAcquiring" => feature_bool(false; ro = true),   # derived
        "AcquisitionStart" => feature_command(),
        "AcquisitionStop" => feature_command(),
    )
    return new_camera(:simcam, features; granularity = 1, idle_stop_code = 0, needs_stop = false,
                      overflow_silent = false)
end

# --- derived values and the frame source -------------------------------------------------------------------------
const BYTES_PER_PIXEL = Dict("Mono8" => 1.0, "Mono12" => 2.0, "Mono16" => 2.0, "Mono32" => 4.0, "Mono12Packed" => 1.5)

fval(c::FakeCamera, name) = c.features[name].value

function row_stride(c::FakeCamera)
    c.stride_override > 0 && return c.stride_override
    row = ceil(Int, fval(c, "AOIWidth") * BYTES_PER_PIXEL[fval(c, "PixelEncoding")])
    return cld(row, c.stride_granularity) * c.stride_granularity
end
# Metadata, when on, is appended to the frame (M3 p.37): the image is bigger than stride times height.
image_size(c::FakeCamera) = c.size_override > 0 ? c.size_override :
    row_stride(c) * fval(c, "AOIHeight") + (haskey(c.features, "MetadataEnable") && fval(c, "MetadataEnable") ? 32 : 0)

# The camera is still acquiring, as far as it says, after a fixed cycle that ended by itself, until it is stopped (a
# camera with `needs_stop`; the simulated profile has none).
acquiring_flag(c::FakeCamera) = c.acquiring || (c.needs_stop && c.armed)

# A Zyla does not write `ExposureTime` while `TriggerMode` is "External Exposure": the pulse sets the exposure (found
# with a USB 3 Zyla, SDK3 3.15.30175: AT_SetFloat answers 5). The simulated profile has no such rule.
exposure_from_trigger(c::FakeCamera, key::AbstractString) =
    c.profile === :zyla && key == "ExposureTime" && fval(c, "TriggerMode") == "External Exposure"

function current_value(c::FakeCamera, name::String)
    name == "ImageSizeBytes" && return image_size(c)
    name == "AOIStride" && return row_stride(c)
    name == "CameraAcquiring" && return acquiring_flag(c)
    return fval(c, name)
end

"The 16-bit value of the sensor pixel at row `y`, column `x` (origin 1): a frame's content is a function of where on the sensor it is."
pixel_value(y, x) = UInt16(mod(1500 * y + 7 * x + 13, 65536))

# Write the frame the camera would write into `ptr`: rows from the top, leftmost pixel first, each row followed by
# padding bytes that are not zero, so a driver that does not drop them shows. Pixel `(y, x)` is `pixel_value(y, x)` plus
# the frame's index since the start (`index`), wrapped to 16 bits and, for the 12-bit encodings, cut to 12.
function write_frame!(c::FakeCamera, ptr::Ptr{UInt8}, size::Int, index::Int)
    bytes = unsafe_wrap(Array, ptr, size)
    fill!(bytes, 0xab)
    width, height = fval(c, "AOIWidth"), fval(c, "AOIHeight")
    left, top = fval(c, "AOILeft"), fval(c, "AOITop")
    stride = row_stride(c)
    encoding = fval(c, "PixelEncoding")
    stamp = UInt16(index % 65536)
    value(r, x) = pixel_value(top + r, left + x) + stamp
    if encoding in ("Mono16", "Mono12")
        for r in 0:height-1, x in 0:width-1
            v = value(r, x)
            encoding == "Mono12" && (v &= 0x0fff)
            offset = r * stride + 2x
            bytes[offset+1] = UInt8(v & 0xff)
            bytes[offset+2] = UInt8(v >> 8)
        end
    elseif encoding == "Mono12Packed"
        # two pixels in three bytes (M3 p.35): A = b0 << 4 + (b1 & 0xF), B = b2 << 4 + (b1 >> 4)
        for r in 0:height-1, x in 0:2:width-1
            a = value(r, x) & 0x0fff
            b = x + 1 < width ? value(r, x + 1) & 0x0fff : 0x0000
            offset = r * stride + 3 * (x ÷ 2)
            bytes[offset+1] = UInt8(a >> 4)
            bytes[offset+2] = UInt8((a & 0x000f) | ((b & 0x000f) << 4))
            x + 1 < width && (bytes[offset+3] = UInt8(b >> 4))
        end
    else
        fill!(view(bytes, 1:stride*height), 0x00)
    end
    return nothing
end

# Move the oldest queued buffer to the output queue with frame `index` written into it.
function fill_buffer!(c::FakeCamera, index::Int)
    ptr, size = popfirst!(c.input)
    write_frame!(c, ptr, size, index)
    push!(c.output, (ptr, size))
    return nothing
end

# The camera's memory is full, a frame has nowhere to go, and the camera reports it: the acquisition ends and the frames
# in memory are lost.
function overflow!(c::FakeCamera)
    c.overflowed = true
    c.acquiring = false
    empty!(c.memory)
    c.overflow_leaves_armed || (c.armed = false)
    return nothing
end

# Expose one frame: into the oldest queued buffer, else into the camera's memory, else lost without a word
# (`overflow_silent`) or an overflow. The camera stops by itself when a fixed cycle has exposed its frame count. In the
# software trigger mode a frame uses up a trigger. Returns whether a frame was exposed.
function expose!(c::FakeCamera)
    (c.acquiring && !c.overflowed) || return false
    software = fval(c, "TriggerMode") == "Software"
    software && c.triggers == 0 && return false
    index = c.frames_done
    c.frames_done += 1
    software && (c.triggers -= 1)
    if c.dropped > 0
        c.dropped += 1                         # after a silent loss no frame reaches a buffer again, queued or not
    elseif !isempty(c.input)
        fill_buffer!(c, index)
    elseif length(c.memory) < c.memory_frames
        push!(c.memory, index)
    elseif c.overflow_silent
        c.dropped += 1
    else
        overflow!(c)
        return true
    end
    if fval(c, "CycleMode") == "Fixed" && c.frames_done >= fval(c, "FrameCount")
        c.acquiring = false
    end
    return true
end

"Expose `n` frames on `camera`, as the camera would: each goes into a queued buffer, or waits in the camera's memory."
function deliver!(camera::FakeCamera, n::Integer = 1)
    for _ in 1:n
        expose!(camera) || break
    end
    return nothing
end

# --- the call plumbing -------------------------------------------------------------------------------------------
function matches(inj::Injection, call::Call)
    (inj.call === nothing || inj.call == call.name) &&
        (inj.feature === nothing || inj.feature == call.feature) &&
        (inj.nth === nothing || inj.nth == call.n)
end

# Record the call, run the hook, and apply an injection. Returns the code to return, or `nothing` to carry on.
function enter!(f::FakeAtCore, name::Symbol, handle = 0, feature = "", value = nothing)
    push!(f.calls, Call(length(f.calls) + 1, name, Int(handle), String(feature), value))
    call = f.calls[end]
    f.hook === nothing || f.hook(call)
    for inj in f.injections
        inj.remaining == 0 && continue
        matches(inj, call) || continue
        inj.skip > 0 && (inj.skip -= 1; continue)
        inj.remaining > 0 && (inj.remaining -= 1)
        inj.exception === nothing || throw(inj.exception)
        return inj.code
    end
    if name !== :AT_InitialiseLibrary && !f.initialised
        push!(f.violations, "$name called while the library is not initialised")
        return Cint(1)
    end
    return nothing
end

# The camera a handle belongs to, `:system` for the library's own handle, or a code (and a violation).
function owner(f::FakeAtCore, name::Symbol, handle::Integer)
    handle == AS.AT_HANDLE_SYSTEM && return :system
    for c in f.cameras
        c.open && c.handle == handle && return c
    end
    push!(f.violations, "$name called on handle $handle, which is not open")
    return Cint(12)
end

# The library reads a feature name with its ASCII spaces removed and its case ignored (3.15.30175): the table's own
# spelling of `feature`, or `nothing`.
function spelled(table, feature)
    haskey(table, feature) && return String(feature)
    wanted = AS.normalize_feature_name(feature)
    for key in keys(table)
        AS.normalize_feature_name(key) == wanted && return key
    end
    return nothing
end

# An external trigger takes the frame rate away from the application: FrameRate is not writable then (M3 p.20-21).
rate_taken(who, key) = who !== :system && key == "FrameRate" && haskey(who.features, "TriggerMode") &&
                       fval(who, "TriggerMode") in ("External", "External Exposure")

# Find a feature for a call that reads or writes it (`value`: a read of its value, refused when it is not readable).
# Returns `(code, owner, feature)`.
function lookup(f::FakeAtCore, name::Symbol, handle, feature, kinds::Tuple; write = false, value = false)
    code = enter!(f, name, handle, feature)
    code === nothing || return (code, nothing, nothing)
    who = owner(f, name, handle)
    who isa Cint && return (who, nothing, nothing)
    table = who === :system ? f.system : who.features
    key = spelled(table, feature)
    key === nothing && return (Cint(2), nothing, nothing)                      # AT_ERR_NOTIMPLEMENTED
    feat = table[key]
    feat.kind in kinds || return (Cint(2), nothing, nothing)
    value && who !== :system && key in who.unreadable && return (Cint(4), nothing, nothing)   # AT_ERR_NOTREADABLE
    if write
        feat.readonly && return (Cint(3), nothing, nothing)                     # AT_ERR_READONLY
        rate_taken(who, key) && return (Cint(5), nothing, nothing)              # AT_ERR_NOTWRITABLE
        if who !== :system && who.acquiring && feat.locked
            push!(f.violations, "$name set $feature while acquiring, when it is not writable")
            return (Cint(5), nothing, nothing)                                  # AT_ERR_NOTWRITABLE
        end
        if who !== :system && exposure_from_trigger(who, key)
            push!(f.violations, "$name set $feature while TriggerMode is External Exposure, when it is not writable")
            return (Cint(5), nothing, nothing)
        end
    end
    return (Cint(0), who, feat)
end

value_of(who, feat::Feature, feature) =
    who === :system ? feat.value : current_value(who, spelled(who.features, feature))

# The effect of a lifecycle call has happened; `after_hook` runs before the call returns, which is where a test runs
# another task between a call's effect and its return.
function leave!(f::FakeAtCore, name::Symbol)
    f.after_hook === nothing || f.after_hook(name)
    return Cint(0)
end

# What the driver asks of its binding before it uses a library (`AndorSDK3.word_size` and the two after it).
AS.word_size(f::FakeAtCore) = f.bits
AS.scratch_dir(f::FakeAtCore) = f.scratch
AS.current_uid(f::FakeAtCore) = f.uid
AS.require_library(f::FakeAtCore) = (push!(f.events, :load); nothing)
AS.clock_ns(f::FakeAtCore) = f.clock === nothing ? time_ns() : f.clock()
# Whether the driver registers its exit hook for this binding: with `exit_hook` set the fake stands for the real
# library, and the test watches the hook be registered (in `Base.atexit_hooks`) and run. Otherwise the driver's own
# answer for a binding that is not the real library, so a driver that registers a hook for every binding shows.
AS.registers_exit_hook(f::FakeAtCore) = f.exit_hook || invoke(AS.registers_exit_hook, Tuple{AS.SDK3Binding}, f)

# --- the raw functions -------------------------------------------------------------------------------------------
function AS.AT_InitialiseLibrary(f::FakeAtCore)
    code = enter!(f, :AT_InitialiseLibrary)
    code === nothing || return code
    f.initialised && push!(f.violations, "AT_InitialiseLibrary called while the library is already initialised")
    any(c -> c.name === :AT_FinaliseLibrary, f.calls) &&
        push!(f.violations, "AT_InitialiseLibrary called after AT_FinaliseLibrary (the real library hangs here)")
    f.initialised = true
    return leave!(f, :AT_InitialiseLibrary)
end

function AS.AT_FinaliseLibrary(f::FakeAtCore)
    code = enter!(f, :AT_FinaliseLibrary)
    code === nothing || return code
    any(c -> c.open, f.cameras) && push!(f.violations, "AT_FinaliseLibrary called with a camera handle open")
    f.initialised = false
    return leave!(f, :AT_FinaliseLibrary)
end

function AS.AT_Open(f::FakeAtCore, index::Integer, handle::Ref{Cint})
    code = enter!(f, :AT_Open, 0, "index $index", index)
    code === nothing || return code
    (0 <= index < length(f.cameras)) || return Cint(39)                         # AT_ERR_DEVICENOTFOUND
    c = f.cameras[index+1]
    c.open_code != 0 && return Cint(c.open_code)
    if c.open
        # the real library opens it again and returns a new handle (USB 3 Zyla, SDK3 3.15.30175); the driver never
        # does, so the fake records it as a fault
        push!(f.violations, "AT_Open called on index $index, which this process already holds")
        return Cint(38)                                                         # AT_ERR_DEVICEINUSE
    end
    if f.reuse_handles && !isempty(f.freed)
        c.handle = pop!(f.freed)
    else
        c.handle = f.next_handle
        f.next_handle += 1
    end
    c.open = true
    c.acquiring = false
    c.armed = false
    empty!(c.input)
    empty!(c.output)
    empty!(c.memory)
    handle[] = c.handle
    return leave!(f, :AT_Open)
end

function AS.AT_Close(f::FakeAtCore, handle::Integer)
    code = enter!(f, :AT_Close, handle)
    code === nothing || return code
    who = owner(f, :AT_Close, handle)
    (who isa Cint || who === :system) && return who isa Cint ? who : Cint(12)
    queued_count(who) == 0 || push!(f.violations, "AT_Close called with $(queued_count(who)) buffer(s) still queued")
    who.open = false
    who.acquiring = false
    who.armed = false
    empty!(who.input)
    empty!(who.output)
    empty!(who.memory)
    push!(f.freed, who.handle)
    return leave!(f, :AT_Close)
end

function bool_query(f::FakeAtCore, name::Symbol, handle, feature, out::Ref{Cint}, what::Symbol)
    code = enter!(f, name, handle, feature)
    code === nothing || return code
    who = owner(f, name, handle)
    who isa Cint && return who
    table = who === :system ? f.system : who.features
    key = spelled(table, feature)
    key === nothing && (out[] = 0; return Cint(0))
    feat = table[key]
    out[] = what === :implemented ? 1 :
            what === :readable ? Cint(feat.kind != :command && !(who !== :system && key in who.unreadable)) :
            Cint(!feat.readonly && !(who !== :system && who.acquiring && feat.locked) && !rate_taken(who, key) &&
                 !(who !== :system && exposure_from_trigger(who, key)))
    return Cint(0)
end
AS.AT_IsImplemented(f::FakeAtCore, h::Integer, feature::AbstractString, out::Ref{Cint}) =
    bool_query(f, :AT_IsImplemented, h, feature, out, :implemented)
AS.AT_IsReadable(f::FakeAtCore, h::Integer, feature::AbstractString, out::Ref{Cint}) =
    bool_query(f, :AT_IsReadable, h, feature, out, :readable)
AS.AT_IsWritable(f::FakeAtCore, h::Integer, feature::AbstractString, out::Ref{Cint}) =
    bool_query(f, :AT_IsWritable, h, feature, out, :writable)

function AS.AT_SetInt(f::FakeAtCore, h::Integer, feature::AbstractString, value::Int64)
    code, who, feat = lookup(f, :AT_SetInt, h, feature, (:int,); write = true)
    code == 0 || return code
    (feat.lo <= value <= feat.hi) || return Cint(6)                             # AT_ERR_OUTOFRANGE
    feat.value = Int(value)
    return Cint(0)
end
function AS.AT_GetInt(f::FakeAtCore, h::Integer, feature::AbstractString, out::Ref{Int64})
    code, who, feat = lookup(f, :AT_GetInt, h, feature, (:int,); value = true)
    code == 0 || return code
    out[] = value_of(who, feat, feature)
    return Cint(0)
end
function AS.AT_GetIntMax(f::FakeAtCore, h::Integer, feature::AbstractString, out::Ref{Int64})
    code, who, feat = lookup(f, :AT_GetIntMax, h, feature, (:int,))
    code == 0 || return code
    out[] = feat.hi
    return Cint(0)
end
function AS.AT_GetIntMin(f::FakeAtCore, h::Integer, feature::AbstractString, out::Ref{Int64})
    code, who, feat = lookup(f, :AT_GetIntMin, h, feature, (:int,))
    code == 0 || return code
    out[] = feat.lo
    return Cint(0)
end

function AS.AT_SetFloat(f::FakeAtCore, h::Integer, feature::AbstractString, value::Float64)
    code, who, feat = lookup(f, :AT_SetFloat, h, feature, (:float,); write = true)
    code == 0 || return code
    (feat.lo <= value <= feat.hi) || return Cint(6)
    feat.value = value
    return Cint(0)
end
function AS.AT_GetFloat(f::FakeAtCore, h::Integer, feature::AbstractString, out::Ref{Float64})
    code, who, feat = lookup(f, :AT_GetFloat, h, feature, (:float,); value = true)
    code == 0 || return code
    out[] = feat.value
    return Cint(0)
end
function AS.AT_GetFloatMax(f::FakeAtCore, h::Integer, feature::AbstractString, out::Ref{Float64})
    code, who, feat = lookup(f, :AT_GetFloatMax, h, feature, (:float,))
    code == 0 || return code
    out[] = feat.hi
    return Cint(0)
end
function AS.AT_GetFloatMin(f::FakeAtCore, h::Integer, feature::AbstractString, out::Ref{Float64})
    code, who, feat = lookup(f, :AT_GetFloatMin, h, feature, (:float,))
    code == 0 || return code
    out[] = feat.lo
    return Cint(0)
end

function AS.AT_SetBool(f::FakeAtCore, h::Integer, feature::AbstractString, value::Cint)
    code, who, feat = lookup(f, :AT_SetBool, h, feature, (:bool,); write = true)
    code == 0 || return code
    feat.value = value != 0
    return Cint(0)
end
function AS.AT_GetBool(f::FakeAtCore, h::Integer, feature::AbstractString, out::Ref{Cint})
    code, who, feat = lookup(f, :AT_GetBool, h, feature, (:bool,); value = true)
    code == 0 || return code
    out[] = value_of(who, feat, feature) ? 1 : 0
    return Cint(0)
end

function AS.AT_SetEnumString(f::FakeAtCore, h::Integer, feature::AbstractString, option::AbstractString)
    code, who, feat = lookup(f, :AT_SetEnumString, h, feature, (:enum,); write = true)
    code == 0 || return code
    String(option) in feat.options || return Cint(7)                            # AT_ERR_INDEXNOTAVAILABLE
    feat.value = String(option)
    return Cint(0)
end
function AS.AT_GetEnumIndex(f::FakeAtCore, h::Integer, feature::AbstractString, out::Ref{Cint})
    code, who, feat = lookup(f, :AT_GetEnumIndex, h, feature, (:enum,); value = true)
    code == 0 || return code
    out[] = findfirst(==(feat.value), feat.options) - 1
    return Cint(0)
end
function AS.AT_GetEnumCount(f::FakeAtCore, h::Integer, feature::AbstractString, out::Ref{Cint})
    code, who, feat = lookup(f, :AT_GetEnumCount, h, feature, (:enum,))
    code == 0 || return code
    out[] = length(feat.options)
    return Cint(0)
end

# Strings come back as wide characters (`Cwchar_t`), NUL-terminated, in the caller's buffer.
function write_wide!(buffer::Vector{Cwchar_t}, length::Integer, s::AbstractString)
    chars = collect(Cwchar_t, codeunits_wide(s))
    Base.length(chars) + 1 <= length || return Cint(9)                          # AT_ERR_EXCEEDEDMAXSTRINGLENGTH
    fill!(buffer, 0)
    buffer[1:Base.length(chars)] .= chars
    return Cint(0)
end
codeunits_wide(s) = sizeof(Cwchar_t) == 2 ? transcode(UInt16, String(s)) : UInt32.(collect(String(s)))

function AS.AT_GetEnumStringByIndex(f::FakeAtCore, h::Integer, feature::AbstractString, index::Integer,
                                    buffer::Vector{Cwchar_t}, length::Integer)
    code, who, feat = lookup(f, :AT_GetEnumStringByIndex, h, feature, (:enum,))
    code == 0 || return code
    (0 <= index < Base.length(feat.options)) || return Cint(7)
    return write_wide!(buffer, length, feat.options[index+1])
end

function AS.AT_GetString(f::FakeAtCore, h::Integer, feature::AbstractString, buffer::Vector{Cwchar_t}, length::Integer)
    code, who, feat = lookup(f, :AT_GetString, h, feature, (:string,); value = true)
    code == 0 || return code
    return write_wide!(buffer, length, feat.value)
end
function AS.AT_GetStringMaxLength(f::FakeAtCore, h::Integer, feature::AbstractString, out::Ref{Cint})
    code, who, feat = lookup(f, :AT_GetStringMaxLength, h, feature, (:string,))
    code == 0 || return code
    out[] = length(feat.value) + 1
    return Cint(0)
end

function AS.AT_Command(f::FakeAtCore, h::Integer, feature::AbstractString)
    code, who, feat = lookup(f, :AT_Command, h, feature, (:command,))
    code == 0 || return code
    if feature == "AcquisitionStart"
        if who.acquiring
            push!(f.violations, "AcquisitionStart sent while acquiring")
            return Cint(5)
        end
        if who.needs_stop && who.armed
            push!(f.violations, "AcquisitionStart sent to a camera whose finished acquisition was never stopped")
            return Cint(5)
        end
        who.acquiring = true
        who.armed = true
        who.frames_done = 0
        who.polls = 0
        who.triggers = 0
        who.overflowed = false
        who.dropped = 0
        who.returned = 0
        empty!(who.memory)
    elseif feature == "SoftwareTrigger"
        if !who.acquiring || fval(who, "TriggerMode") != "Software"
            push!(f.violations, "SoftwareTrigger sent when the camera is not acquiring in the Software trigger mode")
            return Cint(5)
        end
        isempty(who.input) &&
            push!(f.violations, "SoftwareTrigger sent with no buffer queued: the frame has nowhere to go")
        who.triggers += 1
        who.polls = 0
    elseif feature == "AcquisitionStop"
        was_acquiring = who.acquiring
        was_armed = who.armed
        lost = who.dropped > 0
        who.acquiring = false
        who.armed = false
        who.dropped = 0
        empty!(who.memory)
        # as a USB 3 Zyla answered the stop of a sequence whose full memory had lost frames: 5, and stopped
        lost && return Cint(5)
        was_acquiring || (who.needs_stop && was_armed) || return Cint(who.idle_stop_code)
    end
    return Cint(0)
end

function AS.AT_QueueBuffer(f::FakeAtCore, h::Integer, buffer::Ptr{UInt8}, size::Integer)
    code = enter!(f, :AT_QueueBuffer, h, "", (buffer, size))
    code === nothing || return code
    who = owner(f, :AT_QueueBuffer, h)
    who isa Cint && return who
    who === :system && return Cint(12)
    if UInt(buffer) % 8 != 0
        push!(f.violations, "AT_QueueBuffer refused a buffer that is not 8-byte aligned")
        return Cint(16)                                                         # AT_ERR_INVALIDALIGNMENT
    end
    if size != image_size(who)
        push!(f.violations, "AT_QueueBuffer refused a buffer of $size bytes; ImageSizeBytes is $(image_size(who))")
        return Cint(15)                                                         # AT_ERR_INVALIDSIZE
    end
    if any(p -> p[1] == buffer, who.input) || any(p -> p[1] == buffer, who.output)
        push!(f.violations, "AT_QueueBuffer queued a buffer that has not come back")
    end
    push!(who.input, (buffer, Int(size)))
    # a frame waiting in the camera's memory is written into the buffer the moment it is handed over
    isempty(who.memory) || fill_buffer!(who, popfirst!(who.memory))
    return Cint(0)
end

function AS.AT_WaitBuffer(f::FakeAtCore, h::Integer, buffer::Ref{Ptr{UInt8}}, size::Ref{Cint}, timeout_ms::Integer)
    code = enter!(f, :AT_WaitBuffer, h, "", timeout_ms)
    code === nothing || return code
    who = owner(f, :AT_WaitBuffer, h)
    who isa Cint && return who
    timeout_ms == 0 || push!(f.violations, "AT_WaitBuffer with a timeout of $timeout_ms ms: a blocking wait")
    if who.duplicate_after > 0 && who.returned == who.duplicate_after
        who.duplicate_after = 0                                                 # once: the last address returns again
        buffer[], size[] = who.last_returned[1], who.last_returned[2]
        return Cint(0)
    end
    if isempty(who.output) && who.acquiring && !who.never_deliver
        who.polls += 1
        who.polls > f.polls_before_frame && expose!(who)
    end
    if isempty(who.output)
        who.overflowed && return Cint(100)                                      # AT_ERR_HARDWARE_OVERFLOW
        return who.acquiring ? Cint(13) : Cint(11)                              # AT_ERR_TIMEDOUT or AT_ERR_NODATA
    end
    ptr, n = popfirst!(who.output)
    who.returned += 1
    who.last_returned = (ptr, n)
    n -= who.short_return
    if who.bogus_address
        who.bogus = zeros(UInt8, n)
        buffer[] = pointer(who.bogus)
    else
        buffer[] = ptr
    end
    size[] = n
    return Cint(0)
end

function AS.AT_Flush(f::FakeAtCore, h::Integer)
    code = enter!(f, :AT_Flush, h)
    code === nothing || return code
    who = owner(f, :AT_Flush, h)
    who isa Cint && return who
    who === :system && return Cint(12)
    empty!(who.input)
    empty!(who.output)
    return Cint(0)
end

end # module AndorSDK3Fake
