# A recording stand-in for the IDS peak comfortC library, for `IDSPeakCamera` (`test/ids_peak.jl`).
#
# The seam is a value, not method replacement: `IDSPeakCamera(sdk = fake)` holds a `FakePeak`, a subtype of
# `IDSPeak.PeakBinding` that implements the same raw functions as `IDSPeak.PeakComfort` (`peak.jl`) on its own type.
# Nothing is replaced globally, so this file can be included anywhere, and any number of fakes can exist at once. No
# test loads an IDS library.
#
# It models one library with a list of cameras, each answering as a U3-3040CP-M did (IDS peak comfortC 1.16; the facts
# are in the driver's `BINDING.md`): a 1456 x 1088 sensor whose default region is 1440 x 1080 at 8, 4; a region grid
# of even widths from 256 and even column offsets; the five mono pixel formats with their byte layouts, the buffer size
# rounded up to 8 bytes; trigger inputs on lines 0, 2 and 3 and a software trigger; an exposure time that is neither
# readable nor writable while a level-controlled exposure is enabled; a frame rate that is read-only while a trigger is
# enabled; generic write access that locks out every ordinary setter and getter while it is on, and generic writes that
# are refused while it is off; a start that wants three announced buffers and no unreleased frame; frames numbered from
# 0 at each start; a finite acquisition whose frames stay readable after it ends; and a frame that finds no free buffer
# counted as an underrun and lost, its number skipped.
#
# A frame is exposed when the test says (`expose!`), by a software trigger, or, with the trigger disabled and
# `free_run` set (the default), by the wait for a frame itself once `polls_before_frame` waits have found nothing:
# never on a clock, so no test depends on timing. A frame's pixel at sensor column X and row Y (both from 0) is
# `(X + 37 * Y + k) mod 2^bits` for the k-th frame since the start, so the region's offset, the orientation and the
# order of frames all show in the data.
#
# It records every call in order (`calls`), and reports as `violations` the things a correct driver never does: a call
# before the library is initialized or after it is exited, a call on a handle that is not open, an ordinary call while
# generic write access is on, a library exit with a camera open, a close with frames unreleased, a frame released
# twice, and a call made without the camera's lock held (when the test gives it the lock to look at). It can inject
# any status for any call (`fail!`, once or always, optionally from its n-th use on), and its clock is the test's
# (`clock`; see `stepping_clock`).

module FakePeakSDK

using MicroscopeControl
const IP = MicroscopeControl.HardwareImplementations.IDSPeak

export FakePeak, FakeCamera, expose!, fail!, heal!, violations, call_names, stepping_clock, expected_frame, reset_calls!

const SENSOR = (1456, 1088)
const FORMAT_CODES = Dict("Mono8" => 0x01080001, "Mono10" => 0x01100003, "Mono12" => 0x01100005,
                          "Mono10p" => 0x010A0046, "Mono12p" => 0x010C0047)
format_bits(code) = code == 0x01080001 ? 8 : code in (0x01100003, 0x010A0046) ? 10 : 12
format_packed(code) = code in (0x010A0046, 0x010C0047)

mutable struct FakeCamera
    id::UInt64
    model::String
    serial::String
    held_elsewhere::Bool                      # another program has it open
    handle::Ptr{Cvoid}                        # C_NULL when closed
    # the ordinary settings
    exposure_us::Float64
    frame_rate::Float64
    format::Cint
    formats::Vector{Cint}
    analog_gain::Float64
    digital_gain::Float64
    offset::Tuple{Int,Int}
    size::Tuple{Int,Int}
    trigger_enabled::Bool
    trigger_target::Cint
    trigger_channel::Cint
    trigger_edge::Cint
    # generic features
    gfa_write::Bool
    features::Dict{String,Any}
    options::Dict{String,Vector{String}}
    # acquisition
    acquiring::Bool
    frames_to_go::Int                         # -1: no end
    announced::Vector{Tuple{Ptr{UInt8},Int}}
    free::Vector{Ptr{UInt8}}
    ready::Vector{Tuple{Ptr{Cvoid},Ptr{UInt8},UInt64}}       # frame handle, buffer, frame number
    unreleased::Dict{Ptr{Cvoid},Tuple{Ptr{UInt8},UInt64}}
    next_number::UInt64
    polls::Int
    underrun::Int
    dropped::Int
    resets::Int
end

function default_features()
    return Dict{String,Any}("WidthMax" => 1456, "HeightMax" => 1088, "SensorPixelWidth" => 3.45,
                            "DeviceTemperature" => 38.5, "DeviceManufacturerInfo" => "U3-3040CP-M-GL Rev.2.2",
                            "DeviceFirmwareVersion" => "3.90.27889", "DeviceModelName" => "U3-304xCP-M",
                            "BlackLevel" => 0.125, "TestPattern" => "Off", "LineSelector" => "Line1",
                            "LineSource" => "Off", "ChunkModeActive" => false, "UserOutputValueAll" => 0)
end

function FakeCamera(serial::AbstractString; model = "U3-304xCP-M", id = 1)
    return FakeCamera(UInt64(id), model, String(serial), false, C_NULL,
                      15000.0, 20.0, 0x01080001, Cint[0x01080001, 0x010A0046, 0x010C0047, 0x01100003, 0x01100005],
                      1.0, 1.0, (8, 4), (1440, 1080), false, 0x1001, 0x8000, 1,
                      false, default_features(),
                      Dict("TestPattern" => ["Off", "GreyHorizontalRamp"], "LineSelector" => ["Line0", "Line1", "Line2", "Line3"],
                           "LineSource" => ["Off", "ExposureActive", "FlashActive"]),
                      false, 0, Tuple{Ptr{UInt8},Int}[], Ptr{UInt8}[], Tuple{Ptr{Cvoid},Ptr{UInt8},UInt64}[],
                      Dict{Ptr{Cvoid},Tuple{Ptr{UInt8},UInt64}}(), 0, 0, 0, 0, 0)
end

mutable struct FakePeak <: IP.PeakBinding
    cameras::Vector{FakeCamera}
    inits::Int                                # peak_Library_Init minus peak_Library_Exit
    exited::Bool
    calls::Vector{Tuple}
    violations::Vector{String}
    failures::Dict{Symbol,Vector{Any}}        # call => [(code, skip, sticky)]
    clock::Any                                # () -> UInt64
    watch_lock::Any                           # a camera's ReentrantLock, or nothing
    free_run::Bool
    polls_before_frame::Int
    next_handle::UInt
    exit_hook::Bool
    last_message::String
end

FakePeak(cameras::FakeCamera...) =
    FakePeak(collect(cameras), 0, false, Tuple[], String[], Dict{Symbol,Vector{Any}}(), time_ns, nothing, true, 0,
             0x1000, false, "No Error")

IP.clock_ns(f::FakePeak) = UInt64(f.clock())
IP.registers_exit_hook(f::FakePeak) = f.exit_hook

"A clock that advances `step_ns` at every reading, so a deadline is reached after a known number of readings."
function stepping_clock(step_ns::Integer)
    now = Ref(UInt64(0))
    return () -> (now[] += UInt64(step_ns))
end

violations(f::FakePeak) = f.violations
call_names(f::FakePeak) = Symbol[c[1] for c in f.calls]
reset_calls!(f::FakePeak) = (empty!(f.calls); f)

"Make `call` answer `code`: once, or always with `sticky`; from its `skip + 1`-th use on."
function fail!(f::FakePeak, call::Symbol, code::Integer; skip::Integer = 0, sticky::Bool = false)
    push!(get!(() -> Any[], f.failures, call), Any[Cint(code), Int(skip), sticky])
    return f
end
heal!(f::FakePeak) = (empty!(f.failures); f)

# Record a call; return the status to answer if one was injected, else 0.
function hit!(f::FakePeak, call::Symbol, detail...)
    push!(f.calls, (call, detail...))
    call in (:peak_Library_Init, :peak_Library_GetLastError) || f.inits > 0 ||
        push!(f.violations, "$call with the library not initialized")
    f.watch_lock === nothing || islocked(f.watch_lock) || call in (:peak_Library_Init, :peak_Library_Exit) ||
        push!(f.violations, "$call without the camera's lock")
    pending = get(f.failures, call, nothing)
    pending === nothing && return Cint(0)
    for (i, entry) in enumerate(pending)
        if entry[2] > 0
            entry[2] -= 1
            continue
        end
        entry[3] || deleteat!(pending, i)
        f.last_message = "injected failure of $call"
        return entry[1]::Cint
    end
    return Cint(0)
end

const OK = Cint(0)
denied(f::FakePeak, why::String) = (f.last_message = why; Cint(0x8003))

function camera_of(f::FakePeak, handle::Ptr{Cvoid}, call::Symbol)
    at = findfirst(c -> c.handle == handle && handle != C_NULL, f.cameras)
    at === nothing && (push!(f.violations, "$call on a handle that is not open"); return nothing)
    return f.cameras[at]
end

# An ordinary (non-generic) call: refused while generic write access is on, and a correct driver never makes one then.
function ordinary(f::FakePeak, handle::Ptr{Cvoid}, call::Symbol)
    cam = camera_of(f, handle, call)
    cam === nothing && return nothing
    if cam.gfa_write
        push!(f.violations, "$call while generic write access is on")
        f.last_message = "Getting the lock for convenience access failed."
        return nothing
    end
    return cam
end

put!(bytes::Vector{UInt8}, at::Int, text::String) = copyto!(bytes, at + 1, codeunits(text), 1, min(sizeof(text), 63))
put!(bytes::Vector{UInt8}, at::Int, value::Union{UInt32,UInt64,Float64}) =
    copyto!(bytes, at + 1, reinterpret(UInt8, [value]), 1, sizeof(value))

# --- what a frame holds ----------------------------------------------------------------------------------------
pixel_bytes(code, width, height) =
    format_packed(code) ? cld(width * height * format_bits(code), 8) : (format_bits(code) == 8 ? 1 : 2) * width * height
buffer_bytes(cam::FakeCamera) = 8 * cld(pixel_bytes(cam.format, cam.size...), 8)

"The frame the fake writes as its `k`-th since the start, `(height, width)` indexed `[y, x]`."
function expected_frame(cam::FakeCamera, k::Integer; offset = cam.offset, size = cam.size, format = cam.format)
    mask = (1 << format_bits(format)) - 1
    return UInt16[(offset[1] + x + 37 * (offset[2] + y) + k) & mask for y in 0:size[2]-1, x in 0:size[1]-1]
end

function write_frame!(cam::FakeCamera, address::Ptr{UInt8}, k::Integer)
    width, height = cam.size
    bits = format_bits(cam.format)
    out = unsafe_wrap(Array, address, buffer_bytes(cam))
    fill!(out, 0x00)
    image = expected_frame(cam, k)
    if format_packed(cam.format)
        for y in 0:height-1, x in 0:width-1
            bit = (y * width + x) * bits
            value = UInt32(image[y+1, x+1]) << (bit & 7)
            at = bit >> 3
            out[at+1] |= value % UInt8
            (value >> 8) == 0 || (out[at+2] |= (value >> 8) % UInt8)
        end
    elseif bits == 8
        for y in 0:height-1, x in 0:width-1
            out[y*width+x+1] = image[y+1, x+1] % UInt8
        end
    else
        for y in 0:height-1, x in 0:width-1
            out[2*(y*width+x)+1] = image[y+1, x+1] % UInt8
            out[2*(y*width+x)+2] = (image[y+1, x+1] >> 8) % UInt8
        end
    end
    return nothing
end

"Expose one frame on `cam` (a trigger pulse, or the camera's own timer). Returns whether a buffer took it."
function expose!(f::FakePeak, cam::FakeCamera = f.cameras[1])
    (cam.acquiring && cam.frames_to_go != 0) || return false
    number = cam.next_number
    cam.next_number += 1
    cam.frames_to_go > 0 && (cam.frames_to_go -= 1)
    cam.frames_to_go == 0 && (cam.acquiring = false)        # a finite acquisition ends itself; its frames stay
    if isempty(cam.free)
        cam.underrun += 1
        return false
    end
    address = popfirst!(cam.free)
    write_frame!(cam, address, number)
    f.next_handle += 1
    push!(cam.ready, (Ptr{Cvoid}(f.next_handle), address, number))
    return true
end

function reset!(cam::FakeCamera)
    cam.exposure_us, cam.frame_rate, cam.format = 15000.0, 20.0, 0x01080001
    cam.analog_gain = cam.digital_gain = 1.0
    cam.offset, cam.size = (8, 4), (1440, 1080)
    cam.trigger_enabled, cam.trigger_target, cam.trigger_channel, cam.trigger_edge = false, 0x1001, 0x8000, 1
    cam.features = default_features()
    cam.resets += 1
    return nothing
end

# --- library ---------------------------------------------------------------------------------------------------
function IP.peak_Library_Init(f::FakePeak)
    code = hit!(f, :peak_Library_Init)
    code != 0 && return code
    f.inits += 1
    f.exited = false
    return OK
end
function IP.peak_Library_Exit(f::FakePeak)
    code = hit!(f, :peak_Library_Exit)
    code != 0 && return code
    f.inits > 0 || return Cint(0x8001)
    any(c -> c.handle != C_NULL, f.cameras) && push!(f.violations, "peak_Library_Exit with a camera open")
    f.inits -= 1
    f.exited = f.inits == 0
    return OK
end
function IP.peak_Library_GetVersion(f::FakePeak, major, minor, patch, legacy)
    code = hit!(f, :peak_Library_GetVersion)
    code != 0 && return code
    major[], minor[], patch[], legacy[] = 1, 16, 0, 0
    return OK
end
function IP.peak_Library_GetLastError(f::FakePeak, code, message, size)
    push!(f.calls, (:peak_Library_GetLastError,))
    message isa Vector{UInt8} && (fill!(message, 0x00); put!(message, 0, f.last_message))
    return OK
end

# --- cameras ---------------------------------------------------------------------------------------------------
function IP.peak_CameraList_Update(f::FakePeak, count)
    code = hit!(f, :peak_CameraList_Update)
    code != 0 && return code
    count[] = length(f.cameras)
    return OK
end
function IP.peak_CameraList_Get(f::FakePeak, list, count)
    code = hit!(f, :peak_CameraList_Get)
    code != 0 && return code
    list isa Vector{UInt8} || (count[] = length(f.cameras); return OK)
    length(list) >= 652 * length(f.cameras) || return Cint(0x8009)
    for (i, cam) in enumerate(f.cameras)
        at = 652 * (i - 1)
        put!(list, at, cam.id)
        put!(list, at + 8, UInt32(0x2101))
        put!(list, at + 12, cam.model)
        put!(list, at + 76, cam.serial)
        put!(list, at + 204, UInt32(2))
    end
    count[] = length(f.cameras)
    return OK
end
function IP.peak_Camera_GetAccessStatus(f::FakePeak, id::UInt64)
    hit!(f, :peak_Camera_GetAccessStatus, id)
    at = findfirst(c -> c.id == id, f.cameras)
    at === nothing && return Cint(0)
    cam = f.cameras[at]
    return (cam.held_elsewhere || cam.handle != C_NULL) ? Cint(0x0101) : Cint(0x3101)
end
function IP.peak_Camera_Open(f::FakePeak, id::UInt64, handle)
    code = hit!(f, :peak_Camera_Open, id)
    code != 0 && return code
    at = findfirst(c -> c.id == id, f.cameras)
    at === nothing && return Cint(0x8004)
    cam = f.cameras[at]
    (cam.held_elsewhere || cam.handle != C_NULL) && (f.last_message = "The camera with id $id is already opened."; return Cint(0x8005))
    f.next_handle += 1
    cam.handle = Ptr{Cvoid}(f.next_handle)
    handle[] = cam.handle
    return OK
end
function IP.peak_Camera_Close(f::FakePeak, handle)
    code = hit!(f, :peak_Camera_Close)
    code != 0 && return code
    cam = camera_of(f, handle, :peak_Camera_Close)
    cam === nothing && return Cint(0x8006)
    isempty(cam.unreleased) || push!(f.violations, "peak_Camera_Close with frames unreleased")
    cam.acquiring = false
    empty!(cam.announced); empty!(cam.free); empty!(cam.ready); empty!(cam.unreleased)
    cam.gfa_write = false
    cam.handle = C_NULL
    return OK
end
function IP.peak_Camera_ResetToDefaultSettings(f::FakePeak, handle)
    code = hit!(f, :peak_Camera_ResetToDefaultSettings)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_Camera_ResetToDefaultSettings)
    cam === nothing && return Cint(0x8003)
    reset!(cam)
    return OK
end

# --- acquisition and buffers -----------------------------------------------------------------------------------
function IP.peak_Acquisition_Start(f::FakePeak, handle, frames::UInt32)
    code = hit!(f, :peak_Acquisition_Start, Int(frames))
    code != 0 && return code
    cam = ordinary(f, handle, :peak_Acquisition_Start)
    cam === nothing && return Cint(0x8003)
    cam.acquiring && return denied(f, "There is already a running acquisition.")
    isempty(cam.unreleased) || return denied(f, "There are $(length(cam.unreleased)) unreleased frames!")
    frames == 0 && return Cint(0x8007)
    length(cam.announced) >= 3 ||
        (f.last_message = "There are only $(length(cam.announced)) buffers announced but 3 are required"; return Cint(0x800A))
    all(b -> b[2] >= buffer_bytes(cam), cam.announced) || return Cint(0x800A)
    cam.acquiring = true
    cam.frames_to_go = frames == 0xffffffff ? -1 : Int(frames)
    cam.free = [b[1] for b in cam.announced]
    empty!(cam.ready)
    cam.next_number = 0
    cam.polls = cam.underrun = cam.dropped = 0
    return OK
end
function IP.peak_Acquisition_Stop(f::FakePeak, handle)
    code = hit!(f, :peak_Acquisition_Stop)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_Acquisition_Stop)
    cam === nothing && return Cint(0x8003)
    cam.acquiring = false
    cam.frames_to_go = 0
    empty!(cam.ready)
    return OK
end
function IP.peak_Acquisition_WaitForFrame(f::FakePeak, handle, timeout_ms::UInt32, frame)
    code = hit!(f, :peak_Acquisition_WaitForFrame, Int(timeout_ms))
    code != 0 && return code
    cam = ordinary(f, handle, :peak_Acquisition_WaitForFrame)
    cam === nothing && return Cint(0x8003)
    timeout_ms == 0 && return Cint(0x8007)
    if isempty(cam.ready)
        cam.acquiring || return denied(f, "There is no running acquisition or a stop is in progress.")
        if f.free_run && !cam.trigger_enabled
            cam.polls += 1
            cam.polls > f.polls_before_frame && expose!(f, cam)
        end
        isempty(cam.ready) && return Cint(0x800B)
    end
    handle_, address, number = popfirst!(cam.ready)
    cam.unreleased[handle_] = (address, number)
    frame[] = handle_
    return OK
end
function IP.peak_Acquisition_GetInfo(f::FakePeak, handle, info)
    code = hit!(f, :peak_Acquisition_GetInfo)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_Acquisition_GetInfo)
    cam === nothing && return Cint(0x8003)
    put!(info, 0, UInt32(cam.underrun)); put!(info, 4, UInt32(cam.dropped)); put!(info, 8, UInt32(0))
    return OK
end
function IP.peak_Acquisition_Buffer_GetRequiredSize(f::FakePeak, handle, size)
    code = hit!(f, :peak_Acquisition_Buffer_GetRequiredSize)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_Acquisition_Buffer_GetRequiredSize)
    cam === nothing && return Cint(0x8003)
    size[] = buffer_bytes(cam)
    return OK
end
function IP.peak_Acquisition_Buffer_GetRequiredCount(f::FakePeak, handle, count)
    code = hit!(f, :peak_Acquisition_Buffer_GetRequiredCount)
    code != 0 && return code
    ordinary(f, handle, :peak_Acquisition_Buffer_GetRequiredCount) === nothing && return Cint(0x8003)
    count[] = 3
    return OK
end
function IP.peak_Acquisition_Buffer_Announce(f::FakePeak, handle, address::Ptr{UInt8}, size)
    code = hit!(f, :peak_Acquisition_Buffer_Announce, Int(size))
    code != 0 && return code
    cam = ordinary(f, handle, :peak_Acquisition_Buffer_Announce)
    cam === nothing && return Cint(0x8003)
    cam.acquiring && return denied(f, "An acquisition is running!")
    any(b -> b[1] == address, cam.announced) && return Cint(0x8000)
    push!(cam.announced, (address, Int(size)))
    return OK
end
function IP.peak_Acquisition_Buffer_RevokeAll(f::FakePeak, handle)
    code = hit!(f, :peak_Acquisition_Buffer_RevokeAll)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_Acquisition_Buffer_RevokeAll)
    cam === nothing && return Cint(0x8003)
    cam.acquiring && return denied(f, "An acquisition is running!")
    isempty(cam.announced) && return Cint(0x800D)
    empty!(cam.announced); empty!(cam.free)
    return OK
end

# --- frames ----------------------------------------------------------------------------------------------------
function frame_of(f::FakePeak, frame, call::Symbol)
    for cam in f.cameras
        haskey(cam.unreleased, frame) && return (cam, cam.unreleased[frame])
    end
    push!(f.violations, "$call on a frame that is not held")
    return nothing
end
function IP.peak_Frame_Release(f::FakePeak, handle, frame)
    code = hit!(f, :peak_Frame_Release)
    code != 0 && return code
    found = frame_of(f, frame, :peak_Frame_Release)
    found === nothing && return Cint(0x8006)
    cam, (address, _) = found
    delete!(cam.unreleased, frame)
    any(b -> b[1] == address, cam.announced) && push!(cam.free, address)
    return OK
end
function IP.peak_Frame_Buffer_Get(f::FakePeak, frame, buffer)
    code = hit!(f, :peak_Frame_Buffer_Get)
    code != 0 && return code
    found = frame_of(f, frame, :peak_Frame_Buffer_Get)
    found === nothing && return Cint(0x8006)
    cam, (address, _) = found
    buffer[] = IP.PeakBuffer(address, buffer_bytes(cam), C_NULL)
    return OK
end
function IP.peak_Frame_ID_Get(f::FakePeak, frame, id)
    code = hit!(f, :peak_Frame_ID_Get)
    code != 0 && return code
    found = frame_of(f, frame, :peak_Frame_ID_Get)
    found === nothing && return Cint(0x8006)
    id[] = found[2][2]
    return OK
end
function IP.peak_Frame_ROI_Get(f::FakePeak, frame, roi)
    code = hit!(f, :peak_Frame_ROI_Get)
    code != 0 && return code
    found = frame_of(f, frame, :peak_Frame_ROI_Get)
    found === nothing && return Cint(0x8006)
    cam = found[1]
    roi[] = IP.PeakROI(IP.PeakPosition(cam.offset...), IP.PeakSize(cam.size...))
    return OK
end
function IP.peak_Frame_PixelFormat_Get(f::FakePeak, frame, format)
    code = hit!(f, :peak_Frame_PixelFormat_Get)
    code != 0 && return code
    found = frame_of(f, frame, :peak_Frame_PixelFormat_Get)
    found === nothing && return Cint(0x8006)
    format[] = found[1].format
    return OK
end
function IP.peak_Frame_IsComplete(f::FakePeak, frame)
    code = hit!(f, :peak_Frame_IsComplete)
    return code != 0 ? 0x00 : 0x01              # an injected status makes the frame incomplete
end

# --- the settings ----------------------------------------------------------------------------------------------
# With a level-controlled exposure enabled the camera neither reads nor writes its exposure time.
exposure_locked(cam::FakeCamera) = cam.trigger_enabled && cam.trigger_target == 0x2001
function IP.peak_ExposureTime_GetAccessStatus(f::FakePeak, handle)
    hit!(f, :peak_ExposureTime_GetAccessStatus)
    cam = ordinary(f, handle, :peak_ExposureTime_GetAccessStatus)
    cam === nothing && return Cint(0x0201)
    return exposure_locked(cam) ? Cint(0x0101) : Cint(0x3101)
end
function IP.peak_ExposureTime_GetRange(f::FakePeak, handle, low, high, step)
    code = hit!(f, :peak_ExposureTime_GetRange)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_ExposureTime_GetRange)
    (cam === nothing || exposure_locked(cam)) && return denied(f, "The ExposureTime feature is not readable!")
    low[], high[], step[] = 21.0, 2.0e6, 0.5
    return OK
end
function IP.peak_ExposureTime_Set(f::FakePeak, handle, microseconds::Float64)
    code = hit!(f, :peak_ExposureTime_Set, microseconds)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_ExposureTime_Set)
    (cam === nothing || exposure_locked(cam)) && return denied(f, "The ExposureTime feature is not writable!")
    21.0 <= microseconds <= 2.0e6 || return Cint(0x8008)
    cam.exposure_us = round(microseconds * 2) / 2 + 0.25            # the camera's own grid: never quite the request
    cam.frame_rate = min(cam.frame_rate, 1e6 / cam.exposure_us)
    return OK
end
function IP.peak_ExposureTime_Get(f::FakePeak, handle, microseconds)
    code = hit!(f, :peak_ExposureTime_Get)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_ExposureTime_Get)
    (cam === nothing || exposure_locked(cam)) && return denied(f, "The ExposureTime feature is not readable!")
    microseconds[] = cam.exposure_us
    return OK
end

function IP.peak_FrameRate_GetAccessStatus(f::FakePeak, handle)
    hit!(f, :peak_FrameRate_GetAccessStatus)
    cam = ordinary(f, handle, :peak_FrameRate_GetAccessStatus)
    cam === nothing && return Cint(0x0201)
    return cam.trigger_enabled ? Cint(0x1101) : Cint(0x3101)
end
max_rate(cam::FakeCamera) = min(1000.0, 1e6 / cam.exposure_us)
function IP.peak_FrameRate_GetRange(f::FakePeak, handle, low, high, step)
    code = hit!(f, :peak_FrameRate_GetRange)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_FrameRate_GetRange)
    cam === nothing && return Cint(0x8003)
    low[], high[], step[] = 0.5, max_rate(cam), 0.01
    return OK
end
function IP.peak_FrameRate_Set(f::FakePeak, handle, hertz::Float64)
    code = hit!(f, :peak_FrameRate_Set, hertz)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_FrameRate_Set)
    (cam === nothing || cam.trigger_enabled) && return denied(f, "The frame rate is not writable.")
    0.5 <= hertz <= max_rate(cam) || return Cint(0x8008)
    cam.frame_rate = hertz
    return OK
end
function IP.peak_FrameRate_Get(f::FakePeak, handle, hertz)
    code = hit!(f, :peak_FrameRate_Get)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_FrameRate_Get)
    cam === nothing && return Cint(0x8003)
    hertz[] = cam.frame_rate
    return OK
end

function IP.peak_PixelFormat_GetList(f::FakePeak, handle, list, count)
    code = hit!(f, :peak_PixelFormat_GetList)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_PixelFormat_GetList)
    cam === nothing && return Cint(0x8003)
    list isa Vector && copyto!(list, cam.formats)
    count[] = length(cam.formats)
    return OK
end
function IP.peak_PixelFormat_Set(f::FakePeak, handle, format::Cint)
    code = hit!(f, :peak_PixelFormat_Set, format)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_PixelFormat_Set)
    (cam === nothing || cam.acquiring) && return Cint(0x8003)
    format in cam.formats || return Cint(0x8008)
    cam.format = format
    return OK
end
function IP.peak_PixelFormat_Get(f::FakePeak, handle, format)
    code = hit!(f, :peak_PixelFormat_Get)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_PixelFormat_Get)
    cam === nothing && return Cint(0x8003)
    format[] = cam.format
    return OK
end

gain_limit(type) = type == 0x1001 ? 25.409727096557617 : 15.99609375
function IP.peak_Gain_GetRange(f::FakePeak, handle, type::Cint, channel::Cint, low, high, step)
    code = hit!(f, :peak_Gain_GetRange, type)
    code != 0 && return code
    ordinary(f, handle, :peak_Gain_GetRange) === nothing && return Cint(0x8003)
    low[], high[], step[] = 1.0, gain_limit(type), 0.01
    return OK
end
function IP.peak_Gain_Set(f::FakePeak, handle, type::Cint, channel::Cint, gain::Float64)
    code = hit!(f, :peak_Gain_Set, type, gain)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_Gain_Set)
    cam === nothing && return Cint(0x8003)
    1.0 <= gain <= gain_limit(type) || return Cint(0x8008)
    type == 0x1001 ? (cam.analog_gain = Float64(Float32(gain))) : (cam.digital_gain = Float64(Float32(gain)))
    return OK
end
function IP.peak_Gain_Get(f::FakePeak, handle, type::Cint, channel::Cint, gain)
    code = hit!(f, :peak_Gain_Get, type)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_Gain_Get)
    cam === nothing && return Cint(0x8003)
    gain[] = type == 0x1001 ? cam.analog_gain : cam.digital_gain
    return OK
end

function IP.peak_ROI_Offset_GetRange(f::FakePeak, handle, low, high, step)
    code = hit!(f, :peak_ROI_Offset_GetRange)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_ROI_Offset_GetRange)
    cam === nothing && return Cint(0x8003)
    low[] = IP.PeakPosition(0, 0)
    high[] = IP.PeakPosition(SENSOR[1] - cam.size[1], SENSOR[2] - cam.size[2])
    step[] = IP.PeakPosition(2, 1)
    return OK
end
function IP.peak_ROI_Size_GetRange(f::FakePeak, handle, low, high, step)
    code = hit!(f, :peak_ROI_Size_GetRange)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_ROI_Size_GetRange)
    cam === nothing && return Cint(0x8003)
    low[] = IP.PeakSize(256, 1)
    high[] = IP.PeakSize(SENSOR[1] - cam.offset[1], SENSOR[2] - cam.offset[2])     # what fits from the offset it has
    step[] = IP.PeakSize(2, 1)
    return OK
end
function IP.peak_ROI_Set(f::FakePeak, handle, roi::IP.PeakROI)
    x, y, width, height = Int(roi.offset.x), Int(roi.offset.y), Int(roi.size.width), Int(roi.size.height)
    code = hit!(f, :peak_ROI_Set, x, y, width, height)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_ROI_Set)
    (cam === nothing || cam.acquiring) && return Cint(0x8003)
    (isodd(width) || isodd(x)) && return Cint(0x8007)
    (width >= 256 && height >= 1 && x + width <= SENSOR[1] && y + height <= SENSOR[2]) || return Cint(0x8008)
    cam.offset, cam.size = (x, y), (width, height)
    return OK
end
function IP.peak_ROI_Get(f::FakePeak, handle, roi)
    code = hit!(f, :peak_ROI_Get)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_ROI_Get)
    cam === nothing && return Cint(0x8003)
    roi[] = IP.PeakROI(IP.PeakPosition(cam.offset...), IP.PeakSize(cam.size...))
    return OK
end

# --- trigger ---------------------------------------------------------------------------------------------------
function IP.peak_Trigger_Enable(f::FakePeak, handle, enabled::UInt8)
    code = hit!(f, :peak_Trigger_Enable, enabled != 0)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_Trigger_Enable)
    (cam === nothing || cam.acquiring) && return Cint(0x8003)
    cam.trigger_enabled = enabled != 0
    return OK
end
function IP.peak_Trigger_IsEnabled(f::FakePeak, handle)
    hit!(f, :peak_Trigger_IsEnabled)
    cam = ordinary(f, handle, :peak_Trigger_IsEnabled)
    return cam !== nothing && cam.trigger_enabled ? 0x01 : 0x00
end
function IP.peak_Trigger_Execute(f::FakePeak, handle)
    code = hit!(f, :peak_Trigger_Execute)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_Trigger_Execute)
    (cam === nothing || !cam.trigger_enabled || !cam.acquiring) && return denied(f, "The trigger is not executable.")
    expose!(f, cam)
    return OK
end
trigger_offered(target, channel) =
    (target == 0x1001 && channel in (0x1101, 0x8000, 0x8002, 0x8003)) || (target == 0x2001 && channel in (0x8000, 0x8002, 0x8003))
function IP.peak_Trigger_Mode_GetAccessStatus(f::FakePeak, handle, mode::IP.PeakTriggerMode)
    hit!(f, :peak_Trigger_Mode_GetAccessStatus, mode.target, mode.channel)
    ordinary(f, handle, :peak_Trigger_Mode_GetAccessStatus) === nothing && return Cint(0x0201)
    return trigger_offered(mode.target, mode.channel) ? Cint(0x3101) : Cint(0x0001)
end
function IP.peak_Trigger_Mode_Set(f::FakePeak, handle, mode::IP.PeakTriggerMode)
    code = hit!(f, :peak_Trigger_Mode_Set, mode.target, mode.channel)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_Trigger_Mode_Set)
    (cam === nothing || cam.acquiring) && return Cint(0x8003)
    trigger_offered(mode.target, mode.channel) || return Cint(0x8012)
    cam.trigger_target, cam.trigger_channel = mode.target, mode.channel
    return OK
end
function IP.peak_Trigger_Mode_Config_Get(f::FakePeak, handle, mode)
    code = hit!(f, :peak_Trigger_Mode_Config_Get)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_Trigger_Mode_Config_Get)
    cam === nothing && return Cint(0x8003)
    mode[] = IP.PeakTriggerMode(cam.trigger_target, cam.trigger_channel)
    return OK
end
function IP.peak_Trigger_Edge_Set(f::FakePeak, handle, edge::Cint)
    code = hit!(f, :peak_Trigger_Edge_Set, edge)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_Trigger_Edge_Set)
    (cam === nothing || cam.acquiring) && return Cint(0x8003)
    cam.trigger_edge = edge
    return OK
end
function IP.peak_Trigger_Edge_Get(f::FakePeak, handle, edge)
    code = hit!(f, :peak_Trigger_Edge_Get)
    code != 0 && return code
    cam = ordinary(f, handle, :peak_Trigger_Edge_Get)
    cam === nothing && return Cint(0x8003)
    edge[] = cam.trigger_edge
    return OK
end

# --- generic feature access ------------------------------------------------------------------------------------
function IP.peak_GFA_EnableWriteAccess(f::FakePeak, handle, enabled::UInt8)
    code = hit!(f, :peak_GFA_EnableWriteAccess, enabled != 0)
    code != 0 && return code
    cam = camera_of(f, handle, :peak_GFA_EnableWriteAccess)
    cam === nothing && return Cint(0x8006)
    cam.acquiring && return Cint(0x8003)
    cam.gfa_write = enabled != 0
    return OK
end
function IP.peak_GFA_Feature_GetAccessStatus(f::FakePeak, handle, mod::Cint, name)
    hit!(f, :peak_GFA_Feature_GetAccessStatus, String(name))
    cam = camera_of(f, handle, :peak_GFA_Feature_GetAccessStatus)
    (cam === nothing || !haskey(cam.features, name)) && return Cint(0x0001)
    return cam.gfa_write && !startswith(name, "Device") && !endswith(name, "Max") ? Cint(0x3101) : Cint(0x1101)
end
function gfa_set(f::FakePeak, handle, call::Symbol, name, value, T)
    code = hit!(f, call, String(name), value)
    code != 0 && return code
    cam = camera_of(f, handle, call)
    cam === nothing && return Cint(0x8006)
    cam.gfa_write || return denied(f, "Getting the lock for gfa-write access failed.")
    (haskey(cam.features, name) && cam.features[name] isa T) || return Cint(0x8003)
    T === String && !(value in get(cam.options, name, String[])) && return Cint(0x8008)
    cam.features[String(name)] = name == "BlackLevel" ? round(value * 8) / 8 : value
    return OK
end
function gfa_get(f::FakePeak, handle, call::Symbol, name, T)
    code = hit!(f, call, String(name))
    code != 0 && return (code, nothing)
    cam = camera_of(f, handle, call)
    cam === nothing && return (Cint(0x8006), nothing)
    (haskey(cam.features, name) && cam.features[name] isa T) || return (Cint(0x8003), nothing)
    return (OK, cam.features[name])
end
IP.peak_GFA_Float_Set(f::FakePeak, handle, mod::Cint, name, value::Float64) =
    gfa_set(f, handle, :peak_GFA_Float_Set, name, value, Float64)
IP.peak_GFA_Integer_Set(f::FakePeak, handle, mod::Cint, name, value::Int64) =
    gfa_set(f, handle, :peak_GFA_Integer_Set, name, Int(value), Int)
IP.peak_GFA_Boolean_Set(f::FakePeak, handle, mod::Cint, name, value::UInt8) =
    gfa_set(f, handle, :peak_GFA_Boolean_Set, name, value != 0, Bool)
IP.peak_GFA_Enumeration_SetBySymbolicValue(f::FakePeak, handle, mod::Cint, name, value) =
    gfa_set(f, handle, :peak_GFA_Enumeration_SetBySymbolicValue, name, String(value), String)
function IP.peak_GFA_Float_Get(f::FakePeak, handle, mod::Cint, name, value)
    code, got = gfa_get(f, handle, :peak_GFA_Float_Get, name, Float64)
    code == 0 && (value[] = got)
    return code
end
function IP.peak_GFA_Integer_Get(f::FakePeak, handle, mod::Cint, name, value)
    code, got = gfa_get(f, handle, :peak_GFA_Integer_Get, name, Int)
    code == 0 && (value[] = got)
    return code
end
function IP.peak_GFA_Boolean_Get(f::FakePeak, handle, mod::Cint, name, value)
    code, got = gfa_get(f, handle, :peak_GFA_Boolean_Get, name, Bool)
    code == 0 && (value[] = got)
    return code
end
function IP.peak_GFA_String_Get(f::FakePeak, handle, mod::Cint, name, value, size)
    code, got = gfa_get(f, handle, :peak_GFA_String_Get, name, String)
    code != 0 && return code
    haskey(f.cameras[1].options, name) && return Cint(0x8003)          # an enumeration is not a string feature
    value isa Vector{UInt8} || (size[] = sizeof(got) + 1; return OK)
    size[] >= sizeof(got) + 1 || return Cint(0x8009)
    fill!(value, 0x00); copyto!(value, 1, codeunits(got), 1, sizeof(got))
    size[] = sizeof(got) + 1
    return OK
end
function IP.peak_GFA_Enumeration_Get(f::FakePeak, handle, mod::Cint, name, entry)
    code, got = gfa_get(f, handle, :peak_GFA_Enumeration_Get, name, String)
    code != 0 && return code
    haskey(f.cameras[1].options, name) || return Cint(0x8003)          # a string feature is not an enumeration
    fill!(entry, 0x00); put!(entry, 0, got)
    return OK
end
function IP.peak_GFA_Enumeration_GetList(f::FakePeak, handle, mod::Cint, name, list, count)
    code = hit!(f, :peak_GFA_Enumeration_GetList, String(name))
    code != 0 && return code
    cam = camera_of(f, handle, :peak_GFA_Enumeration_GetList)
    (cam === nothing || !haskey(cam.options, name)) && return Cint(0x8003)
    options = cam.options[name]
    if list isa Vector{UInt8}
        fill!(list, 0x00)
        for (i, option) in enumerate(options)
            put!(list, 72 * (i - 1), option)
        end
    end
    count[] = length(options)
    return OK
end

end # module
