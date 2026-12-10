# NI-DAQmx status codes as Julia errors and warnings.
#
# Every NI-DAQmx function returns an int32 status: 0 success, negative an error, positive a warning. A string or array
# getter called with a NULL buffer and size 0 returns instead the size it needs (positive), or an error (negative).
# These are NI facts recorded, with their sources, in the lab's instrument archive:
# `NationalInstruments/SDK/nidaqmx/BINDING.md`, "Calls and answers".

"""
    DAQmxError <: Exception

An NI-DAQmx function returned a negative status. `code` is NI's error code (`DAQmxError...` constants name them);
`message` is NI's extended error information for the failed call (task, channel and device included), or, when the
driver gives none, the code's own description.
"""
struct DAQmxError <: Exception
    code::Int32
    message::String
end

Base.showerror(io::IO, e::DAQmxError) = print(io, "DAQmxError (", e.code, "): ", e.message)

"""
    DAQmxWarning

An NI-DAQmx function returned a positive status: logged with `@warn`, never thrown.
"""
struct DAQmxWarning
    code::Int32
    message::String
end

Base.show(io::IO, w::DAQmxWarning) = print(io, "DAQmxWarning (", w.code, "): ", w.message)

# The text in a NUL-terminated byte buffer that NI filled, up to the first NUL.
function _buffer_string(buf::Vector{UInt8})
    n = findfirst(iszero, buf)
    return String(buf[1:(n === nothing ? length(buf) : n - 1)])
end

# NI's answers to a fill call whose buffer is too small for the value, which happens when the value grew after NI
# answered its size (a device added between the two calls): an error, or a warning with the value truncated.
const _STRING_TOO_SMALL = (DAQmxErrorBufferTooSmallForString, DAQmxWarningCAPIStringTruncatedToFitBuffer)
const _ARRAY_TOO_SMALL = (DAQmxErrorWriteBufferTooSmall, DAQmxErrorReadBufferTooSmall)

# Run `query()` (a size query and a fill, returning (status, value)); when NI says the buffer was too small,
# ask once more. A second too-small answer throws, a truncation warning included, rather than return part of a value.
function _sized_query(query, too_small)
    status, value = query()
    status in too_small || (check_error(status); return value)
    status, value = query()
    status in too_small || (check_error(status); return value)
    throw(DAQmxError(status, string(get_error_message(status),
                                    " (twice: the value grew between NI's answer of its size and the read)")))
end

"""
    _get_string(get) -> String

Call `get(buffer, size)`, a raw string getter with its other arguments bound, twice: once with `C_NULL` and `0`,
which NI answers with the size the string needs (its NUL included), then with a buffer of that size. A negative
answer to either call throws a [`DAQmxError`](@ref). If NI answers the second call that the buffer was too small (the
string grew in between), both calls are made once more.
"""
_get_string(get) = _sized_query(() -> _string_once(get), _STRING_TOO_SMALL)

function _string_once(get)
    n = get(C_NULL, UInt32(0))
    n < 0 && check_error(n)
    n == 0 && return (Int32(0), "")
    buf = zeros(UInt8, n)
    status = get(buf, UInt32(n))
    return (status, _buffer_string(buf))
end

"""
    get_error_message(code::Integer) -> String

NI's description of an error or warning code (`DAQmxGetErrorString`).
"""
function get_error_message(code::Integer)
    n = DAQmxGetErrorString(code, C_NULL, UInt32(0))
    n <= 0 && return "Unknown NI-DAQmx error (code: $code)"
    buf = zeros(UInt8, n)
    DAQmxGetErrorString(code, buf, UInt32(n))
    return _buffer_string(buf)
end

"""
    get_extended_error_info() -> String

NI's extended information on the last error in this thread (`DAQmxGetExtendedErrorInfo`): the description plus the
task, channel and device it concerns. Empty when there is none.
"""
function get_extended_error_info()
    n = DAQmxGetExtendedErrorInfo(C_NULL, UInt32(0))
    n <= 0 && return ""
    buf = zeros(UInt8, n)
    DAQmxGetExtendedErrorInfo(buf, UInt32(n))
    return _buffer_string(buf)
end

"""
    check_error(code::Integer)

Act on an NI-DAQmx status: `0` returns `nothing`; a positive code is logged with `@warn` and returns `nothing`; a
negative code throws a [`DAQmxError`](@ref) carrying the code and NI's extended error information (read at once, so
it is this call's). If the message itself cannot be read, the error still carries the code.
"""
function check_error(code::Integer)
    code == 0 && return nothing
    if code > 0
        message = try
            get_error_message(code)
        catch
            "NI-DAQmx warning (code: $code)"
        end
        @warn "NI-DAQmx warning" code message
        return nothing
    end
    message = try
        extended = get_extended_error_info()
        isempty(extended) ? get_error_message(code) : extended
    catch
        "NI-DAQmx error (code: $code)"
    end
    throw(DAQmxError(Int32(code), message))
end

"""
    @check expr

`check_error(expr)`: run a raw wrapper and act on its status.
"""
macro check(expr)
    return :(check_error($(esc(expr))))
end
