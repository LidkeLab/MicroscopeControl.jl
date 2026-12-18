# The raw binding to the IDS peak comfortC library, `ids_peak_comfort_c`: one function per vendor function the driver
# uses, each a single call with the argument types of `ids_peak_comfort_c.h` (IDS peak 2.x; the library reports itself
# as 1.16), returning the vendor's `peak_status`, `peak_access_status` or `peak_bool`. Nothing here checks a status:
# `checked.jl` does, and the driver calls only `checked.jl`'s functions.
#
# The first argument is the test seam (`PeakBinding`). `PeakComfort` is the real library; a test passes a recorder
# that implements the same functions on its own subtype (`test/ids_peak_fake.jl`), so no test loads the library.
#
# Types, from the header (H: `ids_peak_comfort_c.h`):
# - `peak_status`, `peak_access_status` and every other enumeration are C `enum`s: `Cint`.
# - `peak_bool` is `uint8_t`, as an argument and as a return value (H: `typedef uint8_t peak_bool`).
# - `peak_camera_handle` and `peak_frame_handle` are pointers to opaque structs: `Ptr{Cvoid}`.
# - `peak_camera_id` is `uint64_t`; 0 is `PEAK_INVALID_CAMERA_ID`.
# - `peak_position`, `peak_size`, `peak_roi` and `peak_trigger_mode` are passed BY VALUE. All their members are 32-bit,
#   so `#pragma pack(1)` changes nothing and the Julia structs below have the header's layout.
# - `peak_buffer` (pointer, `size_t`, pointer) is packed and naturally aligned on a 64-bit system: 24 bytes.
# - `peak_camera_descriptor` IS changed by `#pragma pack(1)`: it is 652 bytes, where natural alignment would make it
#   656, so it is read from a byte buffer at the header's offsets (`checked.jl`), never through a Julia struct.
# - `peak_gfa_enumeration_entry` (`char[64]`, `int64_t`) is not packed: 72 bytes, also read from a byte buffer.
# - A feature name and a symbolic value are `const char*`: a Julia `String` through `Cstring`.
# - Sizes and counts are `size_t`; a frame count and a timeout are `uint32_t`.

"""
The test seam of [`IDSPeakCamera`](@ref): the object whose methods make the calls into the IDS peak comfortC library.
`PeakComfort` is the library; a test passes its own subtype.
"""
abstract type PeakBinding end

"The real IDS peak comfortC library, named by `Libraries.libidspeak`. Its methods are the only calls into it."
struct PeakComfort <: PeakBinding end

struct PeakPosition
    x::UInt32
    y::UInt32
end
struct PeakSize
    width::UInt32
    height::UInt32
end
struct PeakROI
    offset::PeakPosition
    size::PeakSize
end
struct PeakTriggerMode
    target::Cint
    channel::Cint
end
struct PeakBuffer
    address::Ptr{UInt8}
    size::Csize_t
    context::Ptr{Cvoid}
end

const PeakHandle = Ptr{Cvoid}

# sizes of the two structs read from byte buffers (H: `peak_camera_descriptor`, `peak_gfa_enumeration_entry`)
const CAMERA_DESCRIPTOR_BYTES = 652
const ENUMERATION_ENTRY_BYTES = 72
# H: `peak_acquisition_info`, packed: three `uint32_t`, a `double`, 256 reserved bytes
const ACQUISITION_INFO_BYTES = 276

# --- library ---------------------------------------------------------------------------------------------------
peak_Library_Init(::PeakComfort) = @ccall libidspeak.peak_Library_Init()::Cint
peak_Library_Exit(::PeakComfort) = @ccall libidspeak.peak_Library_Exit()::Cint
peak_Library_GetVersion(::PeakComfort, major::Ref{UInt32}, minor::Ref{UInt32}, patch::Ref{UInt32},
                        legacy::Ref{UInt32}) =
    @ccall libidspeak.peak_Library_GetVersion(major::Ref{UInt32}, minor::Ref{UInt32}, patch::Ref{UInt32},
                                              legacy::Ref{UInt32})::Cint
# the message is kept per thread by the library: ask on the thread whose call failed, right after it
peak_Library_GetLastError(::PeakComfort, code::Ref{Cint}, message::Union{Vector{UInt8},Ptr{Cvoid}}, size::Ref{Csize_t}) =
    @ccall libidspeak.peak_Library_GetLastError(code::Ref{Cint}, message::Ptr{UInt8}, size::Ref{Csize_t})::Cint

# --- cameras ---------------------------------------------------------------------------------------------------
peak_CameraList_Update(::PeakComfort, count::Ref{Csize_t}) =
    @ccall libidspeak.peak_CameraList_Update(count::Ref{Csize_t})::Cint
peak_CameraList_Get(::PeakComfort, list::Union{Vector{UInt8},Ptr{Cvoid}}, count::Ref{Csize_t}) =
    @ccall libidspeak.peak_CameraList_Get(list::Ptr{UInt8}, count::Ref{Csize_t})::Cint
peak_Camera_GetAccessStatus(::PeakComfort, id::UInt64) =
    @ccall libidspeak.peak_Camera_GetAccessStatus(id::UInt64)::Cint
peak_Camera_Open(::PeakComfort, id::UInt64, handle::Ref{PeakHandle}) =
    @ccall libidspeak.peak_Camera_Open(id::UInt64, handle::Ref{PeakHandle})::Cint
peak_Camera_Close(::PeakComfort, handle::PeakHandle) = @ccall libidspeak.peak_Camera_Close(handle::PeakHandle)::Cint
peak_Camera_ResetToDefaultSettings(::PeakComfort, handle::PeakHandle) =
    @ccall libidspeak.peak_Camera_ResetToDefaultSettings(handle::PeakHandle)::Cint

# --- acquisition and buffers -----------------------------------------------------------------------------------
peak_Acquisition_Start(::PeakComfort, handle::PeakHandle, frames::UInt32) =
    @ccall libidspeak.peak_Acquisition_Start(handle::PeakHandle, frames::UInt32)::Cint
peak_Acquisition_Stop(::PeakComfort, handle::PeakHandle) =
    @ccall libidspeak.peak_Acquisition_Stop(handle::PeakHandle)::Cint

# The one call that waits. The library refuses a timeout of 0 and, on a U3-3040CP, comes back from a wait shorter
# than about 10 ms only after about 10 ms when no frame arrives, so the wait is made on a thread of libuv's pool
# (`@threadcall`): the task yields, and the session's other tasks (a GUI's render loop) run meanwhile. `@threadcall`
# wants the function's address, looked up once per process.
const WAIT_FOR_FRAME = Ref{Ptr{Cvoid}}(C_NULL)
function wait_for_frame_address()
    WAIT_FOR_FRAME[] == C_NULL &&
        (WAIT_FOR_FRAME[] = Libc.Libdl.dlsym(Libc.Libdl.dlopen(libidspeak), :peak_Acquisition_WaitForFrame))
    return WAIT_FOR_FRAME[]
end
peak_Acquisition_WaitForFrame(::PeakComfort, handle::PeakHandle, timeout_ms::UInt32, frame::Ref{PeakHandle}) =
    @threadcall(wait_for_frame_address(), Cint, (PeakHandle, UInt32, Ptr{PeakHandle}), handle, timeout_ms, frame)

peak_Acquisition_GetInfo(::PeakComfort, handle::PeakHandle, info::Union{Vector{UInt8},Ptr{Cvoid}}) =
    @ccall libidspeak.peak_Acquisition_GetInfo(handle::PeakHandle, info::Ptr{UInt8})::Cint
peak_Acquisition_Buffer_GetRequiredSize(::PeakComfort, handle::PeakHandle, size::Ref{Csize_t}) =
    @ccall libidspeak.peak_Acquisition_Buffer_GetRequiredSize(handle::PeakHandle, size::Ref{Csize_t})::Cint
peak_Acquisition_Buffer_GetRequiredCount(::PeakComfort, handle::PeakHandle, count::Ref{Csize_t}) =
    @ccall libidspeak.peak_Acquisition_Buffer_GetRequiredCount(handle::PeakHandle, count::Ref{Csize_t})::Cint
peak_Acquisition_Buffer_Announce(::PeakComfort, handle::PeakHandle, address::Ptr{UInt8}, size::Csize_t) =
    @ccall libidspeak.peak_Acquisition_Buffer_Announce(handle::PeakHandle, address::Ptr{UInt8}, size::Csize_t,
                                                       C_NULL::Ptr{Cvoid})::Cint
peak_Acquisition_Buffer_RevokeAll(::PeakComfort, handle::PeakHandle) =
    @ccall libidspeak.peak_Acquisition_Buffer_RevokeAll(handle::PeakHandle)::Cint

# --- frames ----------------------------------------------------------------------------------------------------
peak_Frame_Release(::PeakComfort, handle::PeakHandle, frame::PeakHandle) =
    @ccall libidspeak.peak_Frame_Release(handle::PeakHandle, frame::PeakHandle)::Cint
peak_Frame_Buffer_Get(::PeakComfort, frame::PeakHandle, buffer::Ref{PeakBuffer}) =
    @ccall libidspeak.peak_Frame_Buffer_Get(frame::PeakHandle, buffer::Ref{PeakBuffer})::Cint
peak_Frame_ID_Get(::PeakComfort, frame::PeakHandle, id::Ref{UInt64}) =
    @ccall libidspeak.peak_Frame_ID_Get(frame::PeakHandle, id::Ref{UInt64})::Cint
peak_Frame_ROI_Get(::PeakComfort, frame::PeakHandle, roi::Ref{PeakROI}) =
    @ccall libidspeak.peak_Frame_ROI_Get(frame::PeakHandle, roi::Ref{PeakROI})::Cint
peak_Frame_PixelFormat_Get(::PeakComfort, frame::PeakHandle, format::Ref{Cint}) =
    @ccall libidspeak.peak_Frame_PixelFormat_Get(frame::PeakHandle, format::Ref{Cint})::Cint
peak_Frame_IsComplete(::PeakComfort, frame::PeakHandle) =
    @ccall libidspeak.peak_Frame_IsComplete(frame::PeakHandle)::UInt8

# --- the settings ----------------------------------------------------------------------------------------------
peak_ExposureTime_GetAccessStatus(::PeakComfort, handle::PeakHandle) =
    @ccall libidspeak.peak_ExposureTime_GetAccessStatus(handle::PeakHandle)::Cint
peak_ExposureTime_GetRange(::PeakComfort, handle::PeakHandle, low::Ref{Float64}, high::Ref{Float64},
                           step::Ref{Float64}) =
    @ccall libidspeak.peak_ExposureTime_GetRange(handle::PeakHandle, low::Ref{Float64}, high::Ref{Float64},
                                                 step::Ref{Float64})::Cint
peak_ExposureTime_Set(::PeakComfort, handle::PeakHandle, microseconds::Float64) =
    @ccall libidspeak.peak_ExposureTime_Set(handle::PeakHandle, microseconds::Float64)::Cint
peak_ExposureTime_Get(::PeakComfort, handle::PeakHandle, microseconds::Ref{Float64}) =
    @ccall libidspeak.peak_ExposureTime_Get(handle::PeakHandle, microseconds::Ref{Float64})::Cint

peak_FrameRate_GetAccessStatus(::PeakComfort, handle::PeakHandle) =
    @ccall libidspeak.peak_FrameRate_GetAccessStatus(handle::PeakHandle)::Cint
peak_FrameRate_GetRange(::PeakComfort, handle::PeakHandle, low::Ref{Float64}, high::Ref{Float64},
                        step::Ref{Float64}) =
    @ccall libidspeak.peak_FrameRate_GetRange(handle::PeakHandle, low::Ref{Float64}, high::Ref{Float64},
                                              step::Ref{Float64})::Cint
peak_FrameRate_Set(::PeakComfort, handle::PeakHandle, hertz::Float64) =
    @ccall libidspeak.peak_FrameRate_Set(handle::PeakHandle, hertz::Float64)::Cint
peak_FrameRate_Get(::PeakComfort, handle::PeakHandle, hertz::Ref{Float64}) =
    @ccall libidspeak.peak_FrameRate_Get(handle::PeakHandle, hertz::Ref{Float64})::Cint

peak_PixelFormat_GetList(::PeakComfort, handle::PeakHandle, list::Union{Vector{Cint},Ptr{Cvoid}}, count::Ref{Csize_t}) =
    @ccall libidspeak.peak_PixelFormat_GetList(handle::PeakHandle, list::Ptr{Cint}, count::Ref{Csize_t})::Cint
peak_PixelFormat_Set(::PeakComfort, handle::PeakHandle, format::Cint) =
    @ccall libidspeak.peak_PixelFormat_Set(handle::PeakHandle, format::Cint)::Cint
peak_PixelFormat_Get(::PeakComfort, handle::PeakHandle, format::Ref{Cint}) =
    @ccall libidspeak.peak_PixelFormat_Get(handle::PeakHandle, format::Ref{Cint})::Cint

peak_Gain_GetRange(::PeakComfort, handle::PeakHandle, type::Cint, channel::Cint, low::Ref{Float64},
                   high::Ref{Float64}, step::Ref{Float64}) =
    @ccall libidspeak.peak_Gain_GetRange(handle::PeakHandle, type::Cint, channel::Cint, low::Ref{Float64},
                                         high::Ref{Float64}, step::Ref{Float64})::Cint
peak_Gain_Set(::PeakComfort, handle::PeakHandle, type::Cint, channel::Cint, gain::Float64) =
    @ccall libidspeak.peak_Gain_Set(handle::PeakHandle, type::Cint, channel::Cint, gain::Float64)::Cint
peak_Gain_Get(::PeakComfort, handle::PeakHandle, type::Cint, channel::Cint, gain::Ref{Float64}) =
    @ccall libidspeak.peak_Gain_Get(handle::PeakHandle, type::Cint, channel::Cint, gain::Ref{Float64})::Cint

peak_ROI_Offset_GetRange(::PeakComfort, handle::PeakHandle, low::Ref{PeakPosition}, high::Ref{PeakPosition},
                         step::Ref{PeakPosition}) =
    @ccall libidspeak.peak_ROI_Offset_GetRange(handle::PeakHandle, low::Ref{PeakPosition}, high::Ref{PeakPosition},
                                               step::Ref{PeakPosition})::Cint
peak_ROI_Size_GetRange(::PeakComfort, handle::PeakHandle, low::Ref{PeakSize}, high::Ref{PeakSize},
                       step::Ref{PeakSize}) =
    @ccall libidspeak.peak_ROI_Size_GetRange(handle::PeakHandle, low::Ref{PeakSize}, high::Ref{PeakSize},
                                             step::Ref{PeakSize})::Cint
peak_ROI_Set(::PeakComfort, handle::PeakHandle, roi::PeakROI) =
    @ccall libidspeak.peak_ROI_Set(handle::PeakHandle, roi::PeakROI)::Cint
peak_ROI_Get(::PeakComfort, handle::PeakHandle, roi::Ref{PeakROI}) =
    @ccall libidspeak.peak_ROI_Get(handle::PeakHandle, roi::Ref{PeakROI})::Cint

# --- trigger ---------------------------------------------------------------------------------------------------
peak_Trigger_Enable(::PeakComfort, handle::PeakHandle, enabled::UInt8) =
    @ccall libidspeak.peak_Trigger_Enable(handle::PeakHandle, enabled::UInt8)::Cint
peak_Trigger_IsEnabled(::PeakComfort, handle::PeakHandle) =
    @ccall libidspeak.peak_Trigger_IsEnabled(handle::PeakHandle)::UInt8
peak_Trigger_Execute(::PeakComfort, handle::PeakHandle) =
    @ccall libidspeak.peak_Trigger_Execute(handle::PeakHandle)::Cint
peak_Trigger_Mode_GetAccessStatus(::PeakComfort, handle::PeakHandle, mode::PeakTriggerMode) =
    @ccall libidspeak.peak_Trigger_Mode_GetAccessStatus(handle::PeakHandle, mode::PeakTriggerMode)::Cint
peak_Trigger_Mode_Set(::PeakComfort, handle::PeakHandle, mode::PeakTriggerMode) =
    @ccall libidspeak.peak_Trigger_Mode_Set(handle::PeakHandle, mode::PeakTriggerMode)::Cint
peak_Trigger_Mode_Config_Get(::PeakComfort, handle::PeakHandle, mode::Ref{PeakTriggerMode}) =
    @ccall libidspeak.peak_Trigger_Mode_Config_Get(handle::PeakHandle, mode::Ref{PeakTriggerMode})::Cint
peak_Trigger_Edge_Set(::PeakComfort, handle::PeakHandle, edge::Cint) =
    @ccall libidspeak.peak_Trigger_Edge_Set(handle::PeakHandle, edge::Cint)::Cint
peak_Trigger_Edge_Get(::PeakComfort, handle::PeakHandle, edge::Ref{Cint}) =
    @ccall libidspeak.peak_Trigger_Edge_Get(handle::PeakHandle, edge::Ref{Cint})::Cint

# --- generic feature access (the camera's GenICam features by name) ----------------------------------------------
peak_GFA_EnableWriteAccess(::PeakComfort, handle::PeakHandle, enabled::UInt8) =
    @ccall libidspeak.peak_GFA_EnableWriteAccess(handle::PeakHandle, enabled::UInt8)::Cint
peak_GFA_Feature_GetAccessStatus(::PeakComfort, handle::PeakHandle, mod::Cint, name::AbstractString) =
    @ccall libidspeak.peak_GFA_Feature_GetAccessStatus(handle::PeakHandle, mod::Cint, name::Cstring)::Cint
peak_GFA_Float_Set(::PeakComfort, handle::PeakHandle, mod::Cint, name::AbstractString, value::Float64) =
    @ccall libidspeak.peak_GFA_Float_Set(handle::PeakHandle, mod::Cint, name::Cstring, value::Float64)::Cint
peak_GFA_Float_Get(::PeakComfort, handle::PeakHandle, mod::Cint, name::AbstractString, value::Ref{Float64}) =
    @ccall libidspeak.peak_GFA_Float_Get(handle::PeakHandle, mod::Cint, name::Cstring, value::Ref{Float64})::Cint
peak_GFA_Integer_Set(::PeakComfort, handle::PeakHandle, mod::Cint, name::AbstractString, value::Int64) =
    @ccall libidspeak.peak_GFA_Integer_Set(handle::PeakHandle, mod::Cint, name::Cstring, value::Int64)::Cint
peak_GFA_Integer_Get(::PeakComfort, handle::PeakHandle, mod::Cint, name::AbstractString, value::Ref{Int64}) =
    @ccall libidspeak.peak_GFA_Integer_Get(handle::PeakHandle, mod::Cint, name::Cstring, value::Ref{Int64})::Cint
peak_GFA_Boolean_Set(::PeakComfort, handle::PeakHandle, mod::Cint, name::AbstractString, value::UInt8) =
    @ccall libidspeak.peak_GFA_Boolean_Set(handle::PeakHandle, mod::Cint, name::Cstring, value::UInt8)::Cint
peak_GFA_Boolean_Get(::PeakComfort, handle::PeakHandle, mod::Cint, name::AbstractString, value::Ref{UInt8}) =
    @ccall libidspeak.peak_GFA_Boolean_Get(handle::PeakHandle, mod::Cint, name::Cstring, value::Ref{UInt8})::Cint
peak_GFA_String_Get(::PeakComfort, handle::PeakHandle, mod::Cint, name::AbstractString, value::Union{Vector{UInt8},Ptr{Cvoid}},
                    size::Ref{Csize_t}) =
    @ccall libidspeak.peak_GFA_String_Get(handle::PeakHandle, mod::Cint, name::Cstring, value::Ptr{UInt8},
                                          size::Ref{Csize_t})::Cint
peak_GFA_Enumeration_SetBySymbolicValue(::PeakComfort, handle::PeakHandle, mod::Cint, name::AbstractString,
                                        value::AbstractString) =
    @ccall libidspeak.peak_GFA_Enumeration_SetBySymbolicValue(handle::PeakHandle, mod::Cint, name::Cstring,
                                                              value::Cstring)::Cint
peak_GFA_Enumeration_Get(::PeakComfort, handle::PeakHandle, mod::Cint, name::AbstractString, entry::Union{Vector{UInt8},Ptr{Cvoid}}) =
    @ccall libidspeak.peak_GFA_Enumeration_Get(handle::PeakHandle, mod::Cint, name::Cstring, entry::Ptr{UInt8})::Cint
peak_GFA_Enumeration_GetList(::PeakComfort, handle::PeakHandle, mod::Cint, name::AbstractString, list::Union{Vector{UInt8},Ptr{Cvoid}},
                             count::Ref{Csize_t}) =
    @ccall libidspeak.peak_GFA_Enumeration_GetList(handle::PeakHandle, mod::Cint, name::Cstring, list::Ptr{UInt8},
                                                   count::Ref{Csize_t})::Cint
