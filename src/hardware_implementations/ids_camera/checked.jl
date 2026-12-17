# The checked layer over `peak.jl`: one function per raw call that throws `IDSPeakError` when the library answered an
# error status, and returns the value the call produced. The driver calls only these, so a discarded status cannot be
# written. A status is a success (0), a warning (0x4000 to 0x4fff: the call did its work, `PEAK_STATUS_VALUE_ADJUSTED`
# for one) or an error (0x8000 and up); a warning is not thrown, and every setting is read back by the driver anyway.
# The only error statuses that are answers and not failures are the ones this file returns as values:
# `PEAK_STATUS_TIMEOUT` from the wait for a frame (no frame yet), and `PEAK_STATUS_NO_DATA` from a revoke of the
# buffers when none is announced.

# Names of the statuses of `ids_peak_comfort_c.h` (H: `peak_status`).
const PEAK_STATUS_NAMES = Dict{Int,String}(
    0x0000 => "PEAK_STATUS_SUCCESS", 0x4000 => "PEAK_STATUS_WARNING", 0x4001 => "PEAK_STATUS_VALUE_ADJUSTED",
    0x4002 => "PEAK_STATUS_WARNING_OVERFLOW", 0x4003 => "PEAK_STATUS_WARNING_OPERATION",
    0x8000 => "PEAK_STATUS_ERROR", 0x8001 => "PEAK_STATUS_NOT_INITIALIZED", 0x8002 => "PEAK_STATUS_NOT_IMPLEMENTED",
    0x8003 => "PEAK_STATUS_ACCESS_DENIED", 0x8004 => "PEAK_STATUS_CAMERA_NOT_FOUND",
    0x8005 => "PEAK_STATUS_CAMERA_NOT_AVAILABLE", 0x8006 => "PEAK_STATUS_INVALID_HANDLE",
    0x8007 => "PEAK_STATUS_INVALID_PARAMETER", 0x8008 => "PEAK_STATUS_OUT_OF_RANGE",
    0x8009 => "PEAK_STATUS_BUFFER_TOO_SMALL", 0x800A => "PEAK_STATUS_INVALID_CONFIGURATION",
    0x800B => "PEAK_STATUS_TIMEOUT", 0x800C => "PEAK_STATUS_ABORTED", 0x800D => "PEAK_STATUS_NO_DATA",
    0x800E => "PEAK_STATUS_INVALID_PEAK_INSTALLATION", 0x800F => "PEAK_STATUS_BUSY",
    0x8010 => "PEAK_STATUS_OUT_OF_MEMORY", 0x8011 => "PEAK_STATUS_IO", 0x8012 => "PEAK_STATUS_NOT_SUPPORTED")
const PEAK_STATUS_ACCESS_DENIED = 0x8003
const PEAK_STATUS_CAMERA_NOT_AVAILABLE = 0x8005
const PEAK_STATUS_TIMEOUT = 0x800B
const PEAK_STATUS_NO_DATA = 0x800D

# H: `PEAK_INFINITE`, the frame count of an acquisition that runs until it is stopped.
const PEAK_INFINITE = 0xffffffff

# H: `peak_access_status`, and the two bits `PEAK_IS_READABLE` and `PEAK_IS_WRITEABLE` test.
const PEAK_ACCESS_NOT_SUPPORTED = 0x0001
const PEAK_ACCESS_READWRITE = 0x3101
access_readable(status::Integer) = status & 0x1000 == 0x1000
access_writable(status::Integer) = status & 0x2000 == 0x2000
access_supported(status::Integer) = status != 0 && status != PEAK_ACCESS_NOT_SUPPORTED

# H: `peak_gfa_module`. The driver reads and writes the camera's own features only.
const GFA_REMOTE_DEVICE = Cint(0x1003)

# H: `peak_gain_type`, `peak_gain_channel`.
const GAIN_ANALOG = Cint(0x1001)
const GAIN_DIGITAL = Cint(0x2001)
const GAIN_CHANNEL_MASTER = Cint(0x0007)

# H: `peak_trigger_target`, `peak_io_channel`, `peak_trigger_edge`.
const TRIGGER_TARGET_FRAME_START = Cint(0x1001)
const TRIGGER_TARGET_LEVEL_CONTROLLED_EXPOSURE = Cint(0x2001)
const IO_CHANNEL_SOFTWARE = Cint(0x1101)
const IO_CHANNEL_LINE_0 = Cint(0x8000)
const TRIGGER_EDGES = Dict(:rising => Cint(1), :falling => Cint(2), :any => Cint(3))

"""
    IDSPeak.IDSPeakError(call, detail, code, name, message)

A call into the IDS peak comfortC library answered an error status. `call` is the library function
(`"peak_ExposureTime_Set"`), `detail` what it was asked for (a feature name, a value; `""` when there is nothing to
say), `code` the status it returned, `name` that status's name in `ids_peak_comfort_c.h`
(`"PEAK_STATUS_OUT_OF_RANGE"`) and `message` the library's own description of its last error (`""` when it gave none).
"""
struct IDSPeakError <: Exception
    call::String
    detail::String
    code::Int
    name::String
    message::String
end

function Base.showerror(io::IO, e::IDSPeakError)
    print(io, "IDSPeakError: ", e.call)
    isempty(e.detail) || print(io, "(", e.detail, ")")
    print(io, " returned 0x", string(e.code, base = 16), " (", e.name, ")")
    isempty(e.message) || print(io, ": ", e.message)
end

status_name(code::Integer) = get(PEAK_STATUS_NAMES, Int(code), "unknown status 0x$(string(Int(code), base = 16))")
is_error(code::Integer) = code & 0xf000 >= 0x8000 || code < 0

# A C string in a byte buffer, up to its first NUL.
from_cstring(bytes::AbstractVector{UInt8}) =
    String(bytes[1:something(findfirst(==(0x00), bytes), length(bytes) + 1)-1])

# The library's description of the last error on this thread (H: `peak_Library_GetLastError`). It is a courtesy: when
# it cannot be read the error still carries the status.
const LAST_ERROR_BYTES = 1024
function last_error_message(sdk::PeakBinding)
    buffer = zeros(UInt8, LAST_ERROR_BYTES)
    size = Ref{Csize_t}(LAST_ERROR_BYTES)
    is_error(peak_Library_GetLastError(sdk, Ref{Cint}(0), buffer, size)) && return ""
    return from_cstring(buffer)
end

function check(sdk::PeakBinding, code::Integer, call::AbstractString, detail = "")
    is_error(code) || return nothing
    message = try
        last_error_message(sdk)
    catch
        ""
    end
    throw(IDSPeakError(call, string(detail), Int(code), status_name(code), message))
end

# --- library ---------------------------------------------------------------------------------------------------
init_library(sdk::PeakBinding) = check(sdk, peak_Library_Init(sdk), "peak_Library_Init")
exit_library(sdk::PeakBinding) = check(sdk, peak_Library_Exit(sdk), "peak_Library_Exit")
function library_version(sdk::PeakBinding)
    parts = ntuple(_ -> Ref{UInt32}(0), 4)
    check(sdk, peak_Library_GetVersion(sdk, parts...), "peak_Library_GetVersion")
    return join((Int(parts[1][]), Int(parts[2][]), Int(parts[3][])), ".")
end

# --- cameras ---------------------------------------------------------------------------------------------------
# One camera of the library's list (H: `peak_camera_descriptor`, 652 bytes packed: the id at 0, the type at 8, three
# 64-byte strings from 12, the interface technology at 204).
struct CameraDescriptor
    id::UInt64
    model::String
    serial::String
    user_name::String
end

# Ask the library to look for cameras again, and return what it found.
function camera_descriptors(sdk::PeakBinding)
    count = Ref{Csize_t}(0)
    check(sdk, peak_CameraList_Update(sdk, count), "peak_CameraList_Update")
    count[] == 0 && return CameraDescriptor[]
    bytes = zeros(UInt8, CAMERA_DESCRIPTOR_BYTES * count[])
    check(sdk, peak_CameraList_Get(sdk, bytes, count), "peak_CameraList_Get")
    list = CameraDescriptor[]
    for i in 0:Int(count[])-1
        at = CAMERA_DESCRIPTOR_BYTES * i
        push!(list, CameraDescriptor(only(reinterpret(UInt64, bytes[at+1:at+8])), from_cstring(view(bytes, at+13:at+76)),
                                     from_cstring(view(bytes, at+77:at+140)), from_cstring(view(bytes, at+141:at+204))))
    end
    return list
end

# Whether the camera can be opened now: another program, or this one, holding it makes it not available.
camera_available(sdk::PeakBinding, id::UInt64) = peak_Camera_GetAccessStatus(sdk, id) == PEAK_ACCESS_READWRITE

function open_camera(sdk::PeakBinding, id::UInt64)
    handle = Ref{PeakHandle}(C_NULL)
    check(sdk, peak_Camera_Open(sdk, id, handle), "peak_Camera_Open", "camera id $id")
    return handle[]
end
close_camera(sdk::PeakBinding, handle::PeakHandle) = check(sdk, peak_Camera_Close(sdk, handle), "peak_Camera_Close")
reset_camera(sdk::PeakBinding, handle::PeakHandle) =
    check(sdk, peak_Camera_ResetToDefaultSettings(sdk, handle), "peak_Camera_ResetToDefaultSettings")

# --- acquisition and buffers -----------------------------------------------------------------------------------
start_frames(sdk::PeakBinding, handle::PeakHandle, frames::Integer) =
    check(sdk, peak_Acquisition_Start(sdk, handle, UInt32(frames)), "peak_Acquisition_Start", "$frames frames")
stop_frames(sdk::PeakBinding, handle::PeakHandle) =
    check(sdk, peak_Acquisition_Stop(sdk, handle), "peak_Acquisition_Stop")

# Wait up to `timeout_ms` (at least 1: the library refuses 0) for the oldest finished frame. Returns its handle, or
# `nothing` when none came (`PEAK_STATUS_TIMEOUT`). The frame must be released (`release_frame`).
function wait_frame(sdk::PeakBinding, handle::PeakHandle, timeout_ms::Integer)
    frame = Ref{PeakHandle}(C_NULL)
    code = peak_Acquisition_WaitForFrame(sdk, handle, UInt32(max(timeout_ms, 1)), frame)
    code == PEAK_STATUS_TIMEOUT && return nothing
    check(sdk, code, "peak_Acquisition_WaitForFrame")
    return frame[]
end

# Frames the acquisition lost, as the library counts them (H: `peak_acquisition_info`): `underrun`, no free buffer
# when a frame came; `dropped`, lost in transfer; `incomplete`.
function acquisition_losses(sdk::PeakBinding, handle::PeakHandle)
    bytes = zeros(UInt8, ACQUISITION_INFO_BYTES)
    check(sdk, peak_Acquisition_GetInfo(sdk, handle, bytes), "peak_Acquisition_GetInfo")
    counts = reinterpret(UInt32, bytes[1:12])
    return (underrun = Int(counts[1]), dropped = Int(counts[2]), incomplete = Int(counts[3]))
end

function required_buffer_size(sdk::PeakBinding, handle::PeakHandle)
    out = Ref{Csize_t}(0)
    check(sdk, peak_Acquisition_Buffer_GetRequiredSize(sdk, handle, out), "peak_Acquisition_Buffer_GetRequiredSize")
    return Int(out[])
end
function required_buffer_count(sdk::PeakBinding, handle::PeakHandle)
    out = Ref{Csize_t}(0)
    check(sdk, peak_Acquisition_Buffer_GetRequiredCount(sdk, handle, out), "peak_Acquisition_Buffer_GetRequiredCount")
    return Int(out[])
end
announce_buffer(sdk::PeakBinding, handle::PeakHandle, address::Ptr{UInt8}, size::Integer) =
    check(sdk, peak_Acquisition_Buffer_Announce(sdk, handle, address, Csize_t(size)), "peak_Acquisition_Buffer_Announce")
# Take every announced buffer back from the library. With none announced it answers `PEAK_STATUS_NO_DATA`, which is
# the same end state.
function revoke_buffers(sdk::PeakBinding, handle::PeakHandle)
    code = peak_Acquisition_Buffer_RevokeAll(sdk, handle)
    code == PEAK_STATUS_NO_DATA && return nothing
    check(sdk, code, "peak_Acquisition_Buffer_RevokeAll")
end

# --- frames ----------------------------------------------------------------------------------------------------
release_frame(sdk::PeakBinding, handle::PeakHandle, frame::PeakHandle) =
    check(sdk, peak_Frame_Release(sdk, handle, frame), "peak_Frame_Release")
function frame_buffer(sdk::PeakBinding, frame::PeakHandle)
    out = Ref(PeakBuffer(C_NULL, 0, C_NULL))
    check(sdk, peak_Frame_Buffer_Get(sdk, frame, out), "peak_Frame_Buffer_Get")
    return (out[].address, Int(out[].size))
end
function frame_id(sdk::PeakBinding, frame::PeakHandle)
    out = Ref{UInt64}(0)
    check(sdk, peak_Frame_ID_Get(sdk, frame, out), "peak_Frame_ID_Get")
    return out[]
end
function frame_roi(sdk::PeakBinding, frame::PeakHandle)
    out = Ref(PeakROI(PeakPosition(0, 0), PeakSize(0, 0)))
    check(sdk, peak_Frame_ROI_Get(sdk, frame, out), "peak_Frame_ROI_Get")
    return out[]
end
function frame_pixel_format(sdk::PeakBinding, frame::PeakHandle)
    out = Ref{Cint}(0)
    check(sdk, peak_Frame_PixelFormat_Get(sdk, frame, out), "peak_Frame_PixelFormat_Get")
    return out[]
end
frame_complete(sdk::PeakBinding, frame::PeakHandle) = peak_Frame_IsComplete(sdk, frame) != 0

# --- the settings ----------------------------------------------------------------------------------------------
# A range the library reports: lowest, highest and step.
function float_range(sdk::PeakBinding, call::AbstractString, get_range)
    low, high, step = Ref(0.0), Ref(0.0), Ref(0.0)
    check(sdk, get_range(low, high, step), call)
    return (low = low[], high = high[], step = step[])
end

# With the exposure controlled by the trigger line's level and the trigger enabled, the camera neither reads nor writes
# its exposure time (found on a U3-3040CP: `peak_ExposureTime_Get` answers `PEAK_STATUS_ACCESS_DENIED`).
exposure_readable(sdk::PeakBinding, handle::PeakHandle) = access_readable(peak_ExposureTime_GetAccessStatus(sdk, handle))
exposure_writable(sdk::PeakBinding, handle::PeakHandle) = access_writable(peak_ExposureTime_GetAccessStatus(sdk, handle))
exposure_range_us(sdk::PeakBinding, handle::PeakHandle) =
    float_range(sdk, "peak_ExposureTime_GetRange", (l, h, s) -> peak_ExposureTime_GetRange(sdk, handle, l, h, s))
set_exposure_us(sdk::PeakBinding, handle::PeakHandle, microseconds::Real) =
    check(sdk, peak_ExposureTime_Set(sdk, handle, Float64(microseconds)), "peak_ExposureTime_Set", "$microseconds us")
function get_exposure_us(sdk::PeakBinding, handle::PeakHandle)
    out = Ref(0.0)
    check(sdk, peak_ExposureTime_Get(sdk, handle, out), "peak_ExposureTime_Get")
    return out[]
end

# The frame rate is the camera's to set only without a trigger: with one enabled it is read-only.
frame_rate_writable(sdk::PeakBinding, handle::PeakHandle) = access_writable(peak_FrameRate_GetAccessStatus(sdk, handle))
frame_rate_readable(sdk::PeakBinding, handle::PeakHandle) = access_readable(peak_FrameRate_GetAccessStatus(sdk, handle))
frame_rate_range(sdk::PeakBinding, handle::PeakHandle) =
    float_range(sdk, "peak_FrameRate_GetRange", (l, h, s) -> peak_FrameRate_GetRange(sdk, handle, l, h, s))
set_frame_rate(sdk::PeakBinding, handle::PeakHandle, hertz::Real) =
    check(sdk, peak_FrameRate_Set(sdk, handle, Float64(hertz)), "peak_FrameRate_Set", "$hertz Hz")
function get_frame_rate(sdk::PeakBinding, handle::PeakHandle)
    out = Ref(0.0)
    check(sdk, peak_FrameRate_Get(sdk, handle, out), "peak_FrameRate_Get")
    return out[]
end

function pixel_format_codes(sdk::PeakBinding, handle::PeakHandle)
    count = Ref{Csize_t}(0)
    check(sdk, peak_PixelFormat_GetList(sdk, handle, C_NULL, count), "peak_PixelFormat_GetList")
    list = zeros(Cint, count[])
    isempty(list) && return list
    check(sdk, peak_PixelFormat_GetList(sdk, handle, list, count), "peak_PixelFormat_GetList")
    return list[1:count[]]
end
set_pixel_format_code(sdk::PeakBinding, handle::PeakHandle, code::Integer) =
    check(sdk, peak_PixelFormat_Set(sdk, handle, Cint(code)), "peak_PixelFormat_Set", "0x$(string(code, base = 16))")
function get_pixel_format_code(sdk::PeakBinding, handle::PeakHandle)
    out = Ref{Cint}(0)
    check(sdk, peak_PixelFormat_Get(sdk, handle, out), "peak_PixelFormat_Get")
    return out[]
end

gain_range(sdk::PeakBinding, handle::PeakHandle, type::Cint) =
    float_range(sdk, "peak_Gain_GetRange",
                (l, h, s) -> peak_Gain_GetRange(sdk, handle, type, GAIN_CHANNEL_MASTER, l, h, s))
set_gain(sdk::PeakBinding, handle::PeakHandle, type::Cint, gain::Real) =
    check(sdk, peak_Gain_Set(sdk, handle, type, GAIN_CHANNEL_MASTER, Float64(gain)), "peak_Gain_Set", gain)
function get_gain(sdk::PeakBinding, handle::PeakHandle, type::Cint)
    out = Ref(0.0)
    check(sdk, peak_Gain_Get(sdk, handle, type, GAIN_CHANNEL_MASTER, out), "peak_Gain_Get")
    return out[]
end

function roi_size_range(sdk::PeakBinding, handle::PeakHandle)
    low, high, step = (Ref(PeakSize(0, 0)) for _ in 1:3)
    check(sdk, peak_ROI_Size_GetRange(sdk, handle, low, high, step), "peak_ROI_Size_GetRange")
    return (low = low[], high = high[], step = step[])
end
function roi_offset_range(sdk::PeakBinding, handle::PeakHandle)
    low, high, step = (Ref(PeakPosition(0, 0)) for _ in 1:3)
    check(sdk, peak_ROI_Offset_GetRange(sdk, handle, low, high, step), "peak_ROI_Offset_GetRange")
    return (low = low[], high = high[], step = step[])
end
set_roi(sdk::PeakBinding, handle::PeakHandle, roi::PeakROI) =
    check(sdk, peak_ROI_Set(sdk, handle, roi), "peak_ROI_Set",
          "offset $(Int(roi.offset.x)), $(Int(roi.offset.y)), size $(Int(roi.size.width)) x $(Int(roi.size.height))")
function get_roi(sdk::PeakBinding, handle::PeakHandle)
    out = Ref(PeakROI(PeakPosition(0, 0), PeakSize(0, 0)))
    check(sdk, peak_ROI_Get(sdk, handle, out), "peak_ROI_Get")
    return out[]
end

# --- trigger ---------------------------------------------------------------------------------------------------
enable_trigger(sdk::PeakBinding, handle::PeakHandle, enabled::Bool) =
    check(sdk, peak_Trigger_Enable(sdk, handle, UInt8(enabled)), "peak_Trigger_Enable", enabled)
trigger_enabled(sdk::PeakBinding, handle::PeakHandle) = peak_Trigger_IsEnabled(sdk, handle) != 0
execute_trigger(sdk::PeakBinding, handle::PeakHandle) =
    check(sdk, peak_Trigger_Execute(sdk, handle), "peak_Trigger_Execute")
trigger_mode_settable(sdk::PeakBinding, handle::PeakHandle, mode::PeakTriggerMode) =
    access_writable(peak_Trigger_Mode_GetAccessStatus(sdk, handle, mode))
set_trigger_mode(sdk::PeakBinding, handle::PeakHandle, mode::PeakTriggerMode) =
    check(sdk, peak_Trigger_Mode_Set(sdk, handle, mode), "peak_Trigger_Mode_Set",
          "target 0x$(string(mode.target, base = 16)), channel 0x$(string(mode.channel, base = 16))")
function get_trigger_mode(sdk::PeakBinding, handle::PeakHandle)
    out = Ref(PeakTriggerMode(0, 0))
    check(sdk, peak_Trigger_Mode_Config_Get(sdk, handle, out), "peak_Trigger_Mode_Config_Get")
    return out[]
end
set_trigger_edge(sdk::PeakBinding, handle::PeakHandle, edge::Cint) =
    check(sdk, peak_Trigger_Edge_Set(sdk, handle, edge), "peak_Trigger_Edge_Set", edge)
function get_trigger_edge(sdk::PeakBinding, handle::PeakHandle)
    out = Ref{Cint}(0)
    check(sdk, peak_Trigger_Edge_Get(sdk, handle, out), "peak_Trigger_Edge_Get")
    return out[]
end

# --- generic feature access ------------------------------------------------------------------------------------
enable_feature_writes(sdk::PeakBinding, handle::PeakHandle, enabled::Bool) =
    check(sdk, peak_GFA_EnableWriteAccess(sdk, handle, UInt8(enabled)), "peak_GFA_EnableWriteAccess", enabled)
feature_access(sdk::PeakBinding, handle::PeakHandle, name::AbstractString) =
    peak_GFA_Feature_GetAccessStatus(sdk, handle, GFA_REMOTE_DEVICE, name)

set_feature_float(sdk::PeakBinding, handle::PeakHandle, name::AbstractString, value::Real) =
    check(sdk, peak_GFA_Float_Set(sdk, handle, GFA_REMOTE_DEVICE, name, Float64(value)), "peak_GFA_Float_Set", name)
function get_feature_float(sdk::PeakBinding, handle::PeakHandle, name::AbstractString)
    out = Ref(0.0)
    check(sdk, peak_GFA_Float_Get(sdk, handle, GFA_REMOTE_DEVICE, name, out), "peak_GFA_Float_Get", name)
    return out[]
end
set_feature_int(sdk::PeakBinding, handle::PeakHandle, name::AbstractString, value::Integer) =
    check(sdk, peak_GFA_Integer_Set(sdk, handle, GFA_REMOTE_DEVICE, name, Int64(value)), "peak_GFA_Integer_Set", name)
function get_feature_int(sdk::PeakBinding, handle::PeakHandle, name::AbstractString)
    out = Ref{Int64}(0)
    check(sdk, peak_GFA_Integer_Get(sdk, handle, GFA_REMOTE_DEVICE, name, out), "peak_GFA_Integer_Get", name)
    return Int(out[])
end
set_feature_bool(sdk::PeakBinding, handle::PeakHandle, name::AbstractString, value::Bool) =
    check(sdk, peak_GFA_Boolean_Set(sdk, handle, GFA_REMOTE_DEVICE, name, UInt8(value)), "peak_GFA_Boolean_Set", name)
function get_feature_bool(sdk::PeakBinding, handle::PeakHandle, name::AbstractString)
    out = Ref{UInt8}(0)
    check(sdk, peak_GFA_Boolean_Get(sdk, handle, GFA_REMOTE_DEVICE, name, out), "peak_GFA_Boolean_Get", name)
    return out[] != 0
end
# A string feature, by the library's two-stage query: the size first (it counts the terminating NUL), then the text.
function get_feature_string(sdk::PeakBinding, handle::PeakHandle, name::AbstractString)
    size = Ref{Csize_t}(0)
    check(sdk, peak_GFA_String_Get(sdk, handle, GFA_REMOTE_DEVICE, name, C_NULL, size), "peak_GFA_String_Get", name)
    buffer = zeros(UInt8, size[] + 1)
    size[] = length(buffer)
    check(sdk, peak_GFA_String_Get(sdk, handle, GFA_REMOTE_DEVICE, name, buffer, size), "peak_GFA_String_Get", name)
    return from_cstring(buffer)
end
set_feature_enum(sdk::PeakBinding, handle::PeakHandle, name::AbstractString, value::AbstractString) =
    check(sdk, peak_GFA_Enumeration_SetBySymbolicValue(sdk, handle, GFA_REMOTE_DEVICE, name, value),
          "peak_GFA_Enumeration_SetBySymbolicValue", "$name = $value")
# An enumerated feature's current entry, as its symbolic name (H: `peak_gfa_enumeration_entry`, the name in its first
# 64 bytes).
function get_feature_enum(sdk::PeakBinding, handle::PeakHandle, name::AbstractString)
    entry = zeros(UInt8, ENUMERATION_ENTRY_BYTES)
    check(sdk, peak_GFA_Enumeration_Get(sdk, handle, GFA_REMOTE_DEVICE, name, entry), "peak_GFA_Enumeration_Get", name)
    return from_cstring(view(entry, 1:64))
end
function feature_enum_options(sdk::PeakBinding, handle::PeakHandle, name::AbstractString)
    count = Ref{Csize_t}(0)
    check(sdk, peak_GFA_Enumeration_GetList(sdk, handle, GFA_REMOTE_DEVICE, name, C_NULL, count),
          "peak_GFA_Enumeration_GetList", name)
    count[] == 0 && return String[]
    bytes = zeros(UInt8, ENUMERATION_ENTRY_BYTES * count[])
    check(sdk, peak_GFA_Enumeration_GetList(sdk, handle, GFA_REMOTE_DEVICE, name, bytes, count),
          "peak_GFA_Enumeration_GetList", name)
    return [from_cstring(view(bytes, ENUMERATION_ENTRY_BYTES*i+1:ENUMERATION_ENTRY_BYTES*i+64)) for i in 0:Int(count[])-1]
end
