# The raw binding to Andor's SDK3 core library, `atcore`: one function per vendor function the driver uses, each a
# single `@ccall` with the argument types of `atcore.h` (the Linux `include/linux-3.15.30175.0/atcore.h` in the lab
# instrument archive, byte-identical to the Windows header), returning the vendor's `int` code. Nothing here checks a
# code: `checked.jl` does, and the driver calls only `checked.jl`'s functions (`test/andor_sdk3.jl` scans the
# driver's sources for a raw name outside these two files).
#
# The first argument is the test seam (`SDK3Binding`). `AtCore` is the real library; a test passes a recorder that
# implements the same functions on its own subtype (`test/andor_sdk3_fake.jl`), so no test loads `atcore`.
#
# Types, from the header: `AT_H` and `AT_BOOL` are `int`; `AT_64` is `long long`; a buffer size and an enumerated
# index are `int`; a timeout is `unsigned int`; every function returns `int`. `AT_WC` is `wchar_t`, 16 bits on
# Windows and 32 on Linux, so every feature name and string goes as a Julia `String` through `Cwstring` (which
# converts to the platform's `wchar_t` and terminates it) and every string result is read into a `Cwchar_t` buffer.
# Outputs are `Ref`s of the header's pointee type.

"""
The test seam of [`AndorSDK3Camera`](@ref): the object whose methods make the calls into Andor's `atcore` library.
`AtCore` is the library; a test passes its own subtype.
"""
abstract type SDK3Binding end

"The real `atcore` library, named by `Libraries.libatcore`. Its methods are the only calls into it."
struct AtCore <: SDK3Binding end

# The handle of the library itself, for the system features (`DeviceCount`, `SoftwareVersion`); H3:`AT_HANDLE_SYSTEM`.
const AT_HANDLE_SYSTEM = Cint(1)
# A closed camera's handle; H3:`AT_HANDLE_UNINITIALISED`.
const AT_HANDLE_UNINITIALISED = Cint(-1)

AT_InitialiseLibrary(::AtCore) = @ccall libatcore.AT_InitialiseLibrary()::Cint
AT_FinaliseLibrary(::AtCore) = @ccall libatcore.AT_FinaliseLibrary()::Cint

AT_Open(::AtCore, index::Integer, handle::Ref{Cint}) =
    @ccall libatcore.AT_Open(index::Cint, handle::Ref{Cint})::Cint
AT_Close(::AtCore, handle::Integer) = @ccall libatcore.AT_Close(handle::Cint)::Cint

AT_IsImplemented(::AtCore, handle::Integer, feature::AbstractString, out::Ref{Cint}) =
    @ccall libatcore.AT_IsImplemented(handle::Cint, feature::Cwstring, out::Ref{Cint})::Cint
AT_IsReadable(::AtCore, handle::Integer, feature::AbstractString, out::Ref{Cint}) =
    @ccall libatcore.AT_IsReadable(handle::Cint, feature::Cwstring, out::Ref{Cint})::Cint
AT_IsWritable(::AtCore, handle::Integer, feature::AbstractString, out::Ref{Cint}) =
    @ccall libatcore.AT_IsWritable(handle::Cint, feature::Cwstring, out::Ref{Cint})::Cint

AT_SetInt(::AtCore, handle::Integer, feature::AbstractString, value::Int64) =
    @ccall libatcore.AT_SetInt(handle::Cint, feature::Cwstring, value::Int64)::Cint
AT_GetInt(::AtCore, handle::Integer, feature::AbstractString, out::Ref{Int64}) =
    @ccall libatcore.AT_GetInt(handle::Cint, feature::Cwstring, out::Ref{Int64})::Cint
AT_GetIntMax(::AtCore, handle::Integer, feature::AbstractString, out::Ref{Int64}) =
    @ccall libatcore.AT_GetIntMax(handle::Cint, feature::Cwstring, out::Ref{Int64})::Cint
AT_GetIntMin(::AtCore, handle::Integer, feature::AbstractString, out::Ref{Int64}) =
    @ccall libatcore.AT_GetIntMin(handle::Cint, feature::Cwstring, out::Ref{Int64})::Cint

AT_SetFloat(::AtCore, handle::Integer, feature::AbstractString, value::Float64) =
    @ccall libatcore.AT_SetFloat(handle::Cint, feature::Cwstring, value::Float64)::Cint
AT_GetFloat(::AtCore, handle::Integer, feature::AbstractString, out::Ref{Float64}) =
    @ccall libatcore.AT_GetFloat(handle::Cint, feature::Cwstring, out::Ref{Float64})::Cint
AT_GetFloatMax(::AtCore, handle::Integer, feature::AbstractString, out::Ref{Float64}) =
    @ccall libatcore.AT_GetFloatMax(handle::Cint, feature::Cwstring, out::Ref{Float64})::Cint
AT_GetFloatMin(::AtCore, handle::Integer, feature::AbstractString, out::Ref{Float64}) =
    @ccall libatcore.AT_GetFloatMin(handle::Cint, feature::Cwstring, out::Ref{Float64})::Cint

AT_SetBool(::AtCore, handle::Integer, feature::AbstractString, value::Cint) =
    @ccall libatcore.AT_SetBool(handle::Cint, feature::Cwstring, value::Cint)::Cint
AT_GetBool(::AtCore, handle::Integer, feature::AbstractString, out::Ref{Cint}) =
    @ccall libatcore.AT_GetBool(handle::Cint, feature::Cwstring, out::Ref{Cint})::Cint

AT_SetEnumString(::AtCore, handle::Integer, feature::AbstractString, option::AbstractString) =
    @ccall libatcore.AT_SetEnumString(handle::Cint, feature::Cwstring, option::Cwstring)::Cint
AT_GetEnumIndex(::AtCore, handle::Integer, feature::AbstractString, out::Ref{Cint}) =
    @ccall libatcore.AT_GetEnumIndex(handle::Cint, feature::Cwstring, out::Ref{Cint})::Cint
AT_GetEnumCount(::AtCore, handle::Integer, feature::AbstractString, out::Ref{Cint}) =
    @ccall libatcore.AT_GetEnumCount(handle::Cint, feature::Cwstring, out::Ref{Cint})::Cint
AT_GetEnumStringByIndex(::AtCore, handle::Integer, feature::AbstractString, index::Integer,
                        buffer::Vector{Cwchar_t}, length::Integer) =
    @ccall libatcore.AT_GetEnumStringByIndex(handle::Cint, feature::Cwstring, index::Cint,
                                             buffer::Ptr{Cwchar_t}, length::Cint)::Cint

AT_Command(::AtCore, handle::Integer, feature::AbstractString) =
    @ccall libatcore.AT_Command(handle::Cint, feature::Cwstring)::Cint

AT_GetString(::AtCore, handle::Integer, feature::AbstractString, buffer::Vector{Cwchar_t}, length::Integer) =
    @ccall libatcore.AT_GetString(handle::Cint, feature::Cwstring, buffer::Ptr{Cwchar_t}, length::Cint)::Cint
AT_GetStringMaxLength(::AtCore, handle::Integer, feature::AbstractString, out::Ref{Cint}) =
    @ccall libatcore.AT_GetStringMaxLength(handle::Cint, feature::Cwstring, out::Ref{Cint})::Cint

AT_QueueBuffer(::AtCore, handle::Integer, buffer::Ptr{UInt8}, size::Integer) =
    @ccall libatcore.AT_QueueBuffer(handle::Cint, buffer::Ptr{UInt8}, size::Cint)::Cint
AT_WaitBuffer(::AtCore, handle::Integer, buffer::Ref{Ptr{UInt8}}, size::Ref{Cint}, timeout_ms::Integer) =
    @ccall libatcore.AT_WaitBuffer(handle::Cint, buffer::Ref{Ptr{UInt8}}, size::Ref{Cint}, timeout_ms::Cuint)::Cint
AT_Flush(::AtCore, handle::Integer) = @ccall libatcore.AT_Flush(handle::Cint)::Cint
