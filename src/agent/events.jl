# The event log: what an instrument's commands did, appended on the body thread only, and optionally teed line by
# line to an open file.

const Event = NamedTuple{(:timestamp, :kind, :message),Tuple{DateTime,Symbol,String}}

"""
    EventLog()

An instrument's event log: `events`, a vector of `(timestamp, kind, message)` named tuples appended by
[`log_event!`](@ref), and `tee`, a `Ref` to an open `IOStream` (or `nothing`) that receives each event as one
[`write_event_line`](@ref) line, flushed at once. The log is not thread-safe: only the body thread appends to it.

`[limitation]` The body thread waits for that write. A write that fails is reported and stops nothing, but one that does not
return (a file on a network folder that has stopped answering) holds up everything on that thread, an abort included:
`:abort` logs its arrival before it calls `on_abort`. Give the tee a file on a local disk, and copy it from there.
"""
struct EventLog
    events::Vector{Event}
    tee::Base.RefValue{Union{Nothing,IOStream}}
end
EventLog() = EventLog(Event[], Ref{Union{Nothing,IOStream}}(nothing))

"""
    log_event!(log::EventLog, kind::Symbol, message) -> nothing

Append one event, stamped now, and write it to the tee if one is set. Body thread only (thread 1, in a sticky task):
the log is not thread-safe, so a call anywhere else throws [`OffThread`](@ref) and appends nothing.
"""
function log_event!(log::EventLog, kind::Symbol, message::AbstractString)::Nothing
    _on_thread1("log_event!")
    push!(log.events, (timestamp=Dates.now(), kind=kind, message=String(message)))
    io = log.tee[]
    io === nothing || (write_event_line(io, length(log.events), last(log.events)); flush(io))
    return nothing
end

# The layer's own record keeping. The event log is a record, not an interlock: a failure to write an event (a full
# disk) is reported with `@error` (a logger that fails there too is ignored) and never stops what the layer does
# next, such as a command, an abort, `make_safe!` or the end of a command; the event stays in memory. The body counts
# these failures in its heartbeat. An interrupt is never swallowed.
function _log!(log::EventLog, kind::Symbol, message::AbstractString)::Nothing
    try
        log_event!(log, kind, message)
    catch e
        e isa InterruptException && rethrow()
        try
            @error "event log write failed" kind exception = e
        catch e2
            e2 isa InterruptException && rethrow()    # a logger that itself fails has nowhere to report to
        end
    end
    return nothing
end

"""
    escape_event(s) -> String

`s` with backslash, tab, newline and carriage return escaped as `\\\\`, `\\t`, `\\n` and `\\r`, so a message is one
field of one line. [`unescape_event`](@ref) inverts it.
"""
escape_event(s::AbstractString)::String = replace(s, '\\' => "\\\\", '\t' => "\\t", '\n' => "\\n", '\r' => "\\r")

"""
    unescape_event(s) -> String

The inverse of [`escape_event`](@ref).
"""
unescape_event(s::AbstractString)::String =
    replace(s, r"\\\\|\\t|\\n|\\r" => m -> m == "\\\\" ? "\\" : m == "\\t" ? "\t" : m == "\\n" ? "\n" : "\r")

"""
    write_event_line(io, seq::Int, e) -> nothing

Write event `e` (a `(timestamp, kind, message)` named tuple) as one line of four tab-separated fields: `seq`, the
timestamp as `yyyy-mm-ddTHH:MM:SS.sss`, the kind, and the message escaped by [`escape_event`](@ref).
"""
write_event_line(io::IO, seq::Int, e)::Nothing =
    println(io, seq, '\t', Dates.format(e.timestamp, dateformat"yyyy-mm-ddTHH:MM:SS.sss"), '\t', e.kind, '\t',
        escape_event(e.message))
