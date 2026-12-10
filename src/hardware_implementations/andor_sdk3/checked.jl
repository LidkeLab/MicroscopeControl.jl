# The checked layer over `atcore.jl`: one function per raw call that throws `AndorSDK3Error` unless the library
# answered `AT_SUCCESS` (0), and returns the value the call produced. The driver calls only these, so a discarded
# return code cannot be written. The only codes that are answers and not failures are the ones this file returns as
# values: `AT_WaitBuffer`'s `AT_ERR_TIMEDOUT` (no buffer yet).

# Names of the codes of `atcore.h` (H3:`AT_ERR_*`).
const AT_ERROR_NAMES = Dict{Int,String}(
    0 => "AT_SUCCESS", 1 => "AT_ERR_NOTINITIALISED", 2 => "AT_ERR_NOTIMPLEMENTED", 3 => "AT_ERR_READONLY",
    4 => "AT_ERR_NOTREADABLE", 5 => "AT_ERR_NOTWRITABLE", 6 => "AT_ERR_OUTOFRANGE", 7 => "AT_ERR_INDEXNOTAVAILABLE",
    8 => "AT_ERR_INDEXNOTIMPLEMENTED", 9 => "AT_ERR_EXCEEDEDMAXSTRINGLENGTH", 10 => "AT_ERR_CONNECTION",
    11 => "AT_ERR_NODATA", 12 => "AT_ERR_INVALIDHANDLE", 13 => "AT_ERR_TIMEDOUT", 14 => "AT_ERR_BUFFERFULL",
    15 => "AT_ERR_INVALIDSIZE", 16 => "AT_ERR_INVALIDALIGNMENT", 17 => "AT_ERR_COMM",
    18 => "AT_ERR_STRINGNOTAVAILABLE", 19 => "AT_ERR_STRINGNOTIMPLEMENTED", 20 => "AT_ERR_NULL_FEATURE",
    21 => "AT_ERR_NULL_HANDLE", 22 => "AT_ERR_NULL_IMPLEMENTED_VAR", 23 => "AT_ERR_NULL_READABLE_VAR",
    24 => "AT_ERR_NULL_READONLY_VAR", 25 => "AT_ERR_NULL_WRITABLE_VAR", 26 => "AT_ERR_NULL_MINVALUE",
    27 => "AT_ERR_NULL_MAXVALUE", 28 => "AT_ERR_NULL_VALUE", 29 => "AT_ERR_NULL_STRING",
    30 => "AT_ERR_NULL_COUNT_VAR", 31 => "AT_ERR_NULL_ISAVAILABLE_VAR", 32 => "AT_ERR_NULL_MAXSTRINGLENGTH",
    33 => "AT_ERR_NULL_EVCALLBACK", 34 => "AT_ERR_NULL_QUEUE_PTR", 35 => "AT_ERR_NULL_WAIT_PTR",
    36 => "AT_ERR_NULL_PTRSIZE", 37 => "AT_ERR_NOMEMORY", 38 => "AT_ERR_DEVICEINUSE", 39 => "AT_ERR_DEVICENOTFOUND",
    100 => "AT_ERR_HARDWARE_OVERFLOW")
const AT_ERR_NOTWRITABLE = 5
const AT_ERR_NODATA = 11
const AT_ERR_TIMEDOUT = 13
const AT_ERR_DEVICEINUSE = 38
const AT_ERR_HARDWARE_OVERFLOW = 100

"""
    AndorSDK3.AndorSDK3Error(call, feature, code, name)

A call into Andor's SDK3 library answered something other than `AT_SUCCESS`. `call` is the library function
(`"AT_SetFloat"`), `feature` the feature it named (`""` for a call that takes none), `code` the integer it returned and
`name` that code's name in `atcore.h` (`"AT_ERR_OUTOFRANGE"`).
"""
struct AndorSDK3Error <: Exception
    call::String
    feature::String
    code::Int
    name::String
end

function Base.showerror(io::IO, e::AndorSDK3Error)
    print(io, "AndorSDK3Error: ", e.call)
    isempty(e.feature) || print(io, "(\"", e.feature, "\")")
    print(io, " returned ", e.code, " (", e.name, ")")
end

error_name(code::Integer) = get(AT_ERROR_NAMES, Int(code), "unknown code $(Int(code))")

function check(code::Integer, call::AbstractString, feature::AbstractString = "")
    code == 0 || throw(AndorSDK3Error(call, feature, Int(code), error_name(code)))
    return nothing
end

# Wide strings come back as `Cwchar_t` (16 bits on Windows, 32 on Linux) up to the first NUL.
function from_wide(buffer::AbstractVector{<:Integer})
    n = something(findfirst(==(0), buffer), length(buffer) + 1) - 1
    return sizeof(Cwchar_t) == 2 ? transcode(String, UInt16.(buffer[1:n])) :
           String(Char.(UInt32.(buffer[1:n])))
end

initialise_library(sdk::SDK3Binding) = check(AT_InitialiseLibrary(sdk), "AT_InitialiseLibrary")
finalise_library(sdk::SDK3Binding) = check(AT_FinaliseLibrary(sdk), "AT_FinaliseLibrary")

function open_camera(sdk::SDK3Binding, index::Integer)
    handle = Ref{Cint}(AT_HANDLE_UNINITIALISED)
    check(AT_Open(sdk, index, handle), "AT_Open", "index $index")
    return handle[]
end
close_camera(sdk::SDK3Binding, handle::Integer) = check(AT_Close(sdk, handle), "AT_Close")

function is_implemented(sdk::SDK3Binding, handle::Integer, feature::AbstractString)
    out = Ref{Cint}(0)
    check(AT_IsImplemented(sdk, handle, feature, out), "AT_IsImplemented", feature)
    return out[] != 0
end
function is_readable(sdk::SDK3Binding, handle::Integer, feature::AbstractString)
    out = Ref{Cint}(0)
    check(AT_IsReadable(sdk, handle, feature, out), "AT_IsReadable", feature)
    return out[] != 0
end
function is_writable(sdk::SDK3Binding, handle::Integer, feature::AbstractString)
    out = Ref{Cint}(0)
    check(AT_IsWritable(sdk, handle, feature, out), "AT_IsWritable", feature)
    return out[] != 0
end

set_int(sdk::SDK3Binding, handle::Integer, feature::AbstractString, value::Integer) =
    check(AT_SetInt(sdk, handle, feature, Int64(value)), "AT_SetInt", feature)
function get_int(sdk::SDK3Binding, handle::Integer, feature::AbstractString)
    out = Ref{Int64}(0)
    check(AT_GetInt(sdk, handle, feature, out), "AT_GetInt", feature)
    return Int(out[])
end
function get_int_max(sdk::SDK3Binding, handle::Integer, feature::AbstractString)
    out = Ref{Int64}(0)
    check(AT_GetIntMax(sdk, handle, feature, out), "AT_GetIntMax", feature)
    return Int(out[])
end
function get_int_min(sdk::SDK3Binding, handle::Integer, feature::AbstractString)
    out = Ref{Int64}(0)
    check(AT_GetIntMin(sdk, handle, feature, out), "AT_GetIntMin", feature)
    return Int(out[])
end

set_float(sdk::SDK3Binding, handle::Integer, feature::AbstractString, value::Real) =
    check(AT_SetFloat(sdk, handle, feature, Float64(value)), "AT_SetFloat", feature)
function get_float(sdk::SDK3Binding, handle::Integer, feature::AbstractString)
    out = Ref{Float64}(0.0)
    check(AT_GetFloat(sdk, handle, feature, out), "AT_GetFloat", feature)
    return out[]
end
function get_float_max(sdk::SDK3Binding, handle::Integer, feature::AbstractString)
    out = Ref{Float64}(0.0)
    check(AT_GetFloatMax(sdk, handle, feature, out), "AT_GetFloatMax", feature)
    return out[]
end
function get_float_min(sdk::SDK3Binding, handle::Integer, feature::AbstractString)
    out = Ref{Float64}(0.0)
    check(AT_GetFloatMin(sdk, handle, feature, out), "AT_GetFloatMin", feature)
    return out[]
end

set_bool(sdk::SDK3Binding, handle::Integer, feature::AbstractString, value::Bool) =
    check(AT_SetBool(sdk, handle, feature, Cint(value)), "AT_SetBool", feature)
function get_bool(sdk::SDK3Binding, handle::Integer, feature::AbstractString)
    out = Ref{Cint}(0)
    check(AT_GetBool(sdk, handle, feature, out), "AT_GetBool", feature)
    return out[] != 0
end

set_enum_string(sdk::SDK3Binding, handle::Integer, feature::AbstractString, option::AbstractString) =
    check(AT_SetEnumString(sdk, handle, feature, option), "AT_SetEnumString", feature)
function get_enum_index(sdk::SDK3Binding, handle::Integer, feature::AbstractString)
    out = Ref{Cint}(0)
    check(AT_GetEnumIndex(sdk, handle, feature, out), "AT_GetEnumIndex", feature)
    return Int(out[])
end
function get_enum_count(sdk::SDK3Binding, handle::Integer, feature::AbstractString)
    out = Ref{Cint}(0)
    check(AT_GetEnumCount(sdk, handle, feature, out), "AT_GetEnumCount", feature)
    return Int(out[])
end
const ENUM_STRING_LENGTH = 256
function get_enum_string_by_index(sdk::SDK3Binding, handle::Integer, feature::AbstractString, index::Integer)
    buffer = zeros(Cwchar_t, ENUM_STRING_LENGTH)
    check(AT_GetEnumStringByIndex(sdk, handle, feature, index, buffer, ENUM_STRING_LENGTH),
          "AT_GetEnumStringByIndex", feature)
    return from_wide(buffer)
end
# The option an enumerated feature is set to, as the string; never the index, which differs between SDK versions and cameras.
get_enum_string(sdk::SDK3Binding, handle::Integer, feature::AbstractString) =
    get_enum_string_by_index(sdk, handle, feature, get_enum_index(sdk, handle, feature))
function enum_options(sdk::SDK3Binding, handle::Integer, feature::AbstractString)
    return [get_enum_string_by_index(sdk, handle, feature, i) for i in 0:get_enum_count(sdk, handle, feature)-1]
end

command(sdk::SDK3Binding, handle::Integer, feature::AbstractString) =
    check(AT_Command(sdk, handle, feature), "AT_Command", feature)

function get_string_max_length(sdk::SDK3Binding, handle::Integer, feature::AbstractString)
    out = Ref{Cint}(0)
    check(AT_GetStringMaxLength(sdk, handle, feature, out), "AT_GetStringMaxLength", feature)
    return Int(out[])
end
function get_string(sdk::SDK3Binding, handle::Integer, feature::AbstractString)
    # the manual does not say whether the maximum length counts the terminating NUL (M3 p.29): one more costs nothing
    n = max(get_string_max_length(sdk, handle, feature), 1) + 1
    buffer = zeros(Cwchar_t, n)
    check(AT_GetString(sdk, handle, feature, buffer, n), "AT_GetString", feature)
    return from_wide(buffer)
end

function queue_buffer(sdk::SDK3Binding, handle::Integer, buffer::Ptr{UInt8}, size::Integer)
    typemin(Cint) <= size <= typemax(Cint) ||
        throw(ArgumentError("a buffer of $size bytes does not fit AT_QueueBuffer's `int` size"))
    check(AT_QueueBuffer(sdk, handle, buffer, size), "AT_QueueBuffer")
end

# `AT_WaitBuffer` with a timeout of 0 only tests the output queue. Returns `nothing` when no buffer is ready
# (`AT_ERR_TIMEDOUT`), else the address and size of the one it returned.
function poll_buffer(sdk::SDK3Binding, handle::Integer)
    address = Ref{Ptr{UInt8}}(C_NULL)
    size = Ref{Cint}(0)
    code = AT_WaitBuffer(sdk, handle, address, size, 0)
    code == AT_ERR_TIMEDOUT && return nothing
    check(code, "AT_WaitBuffer")
    return (address[], Int(size[]))
end

flush_buffers(sdk::SDK3Binding, handle::Integer) = check(AT_Flush(sdk, handle), "AT_Flush")
