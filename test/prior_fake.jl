# A recording stand-in for the operating system under the Prior HID link, for `test/prior_link.jl`.
#
# The seam is a value, not method replacement: `HidLink(sys = fake)` holds a `FakeHidraw`, a subtype of
# `PriorScientific.HidSys` that implements the seven `hid_*` operations on its own type, so nothing is replaced
# globally and several fakes can exist at once. No test opens a real node.
#
# It models hidraw nodes, each with a controller model: it decodes every output report byte by byte, answers the
# commands `?`, `DATE` and `VERSION` from texts of the shape in the ProScan II manual (section 6.2) and `E,5` to
# anything else, and puts the answer in the node's input queue as 32-byte reports. Nothing runs on a clock: the
# answer is there when the command has been written, or, with `delay_reads`, after that many empty reads. A model can
# be silent, answer in reports of chosen size with idle reports (count 0) between, end lines with CR or CR LF, answer
# a command with `E,n` (`errors`), with a fixed text (`replies`) or with fixed reports (`raw_reports`), refuse to be
# opened (`open_errno`), read back a feature report that differs (`readback`), and start a session with idle reports
# already in its input queue (`idle_backlog`). `push_input!` leaves text waiting, as a late answer would.
#
# It records every command (`commands`) and every report in order (`reports`: kind, node path, bytes), and lists as
# `violations` the things a correct driver never does: an output report before the feature report was written, a
# feature report other than 9600 baud 8N1, a malformed output report (wrong length, report number, line control,
# count, unterminated text or non-zero padding), a call on a node that is not open, a node opened twice at once, and
# any `SERIAL`. Every test asserts `violations(fake)` is empty. The texts carry no dates, USB ports or serial numbers
# of any real controller.
module PriorFake

using MicroscopeControl

const PS = MicroscopeControl.HardwareImplementations.PriorScientific

export FakeHidraw, FakeNode, Model, proscan_node, nanoscanz_node, silent_node, violations, commands, reports,
       open_paths, push_input!

const PROSCAN_INFO = [
    "PROSCAN INFORMATION", "DSP_1 IS 4-AXIS STEPPER VERSION 2.7", "DSP_2 IS 2-AXIS STEPPER VERSION 2.7",
    "DRIVE CHIPS 010111 (F2 F1 A Z Y X) 0 = Not Fitted", "JOYSTICK ACTIVE", "STAGE = H101/2", "FOCUS = NORMAL",
    "FILTER_1 = NONE", "FILTER_2 = HF110-10", "SHUTTERS = 001 (S3 S2 S1) 0 = Not Fitted", "AUTOFOCUS = FITTED",
    "VIDEO = NONE", "END"]
const NANOSCANZ_INFO = [
    "PIEZO INFORMATION", "DSP_1 IS NOT FITTED", "DSP_2 IS NOT FITTED", "DRIVE CHIPS 000100", "JOYSTICK NOT FITTED",
    "STAGE = NONE", "FOCUS = PIEZO", "FOURTH = NONE", "FILTER_1 = NONE", "FILTER_2 = NONE", "SHUTTERS = 000", "END"]
const DATE_LINES = Dict(:proscan => ["Prior Scientific Instruments ProScan test controller",
                                     "Version 0.0 compiled Jan  1 2000 00:00:00"],
                        :nanoscanz => ["Prior Scientific Instruments Piezo test controller",
                                       "Version 0.0 compiled Jan  1 2000 00:00:00"])
const VERSION_LINE = "100"
const FEATURE_OK = UInt8[0x00, 0x80, 0x25, 0x00, 0x00, 0x03]

mutable struct Model
    kind::Symbol                                  # :proscan or :nanoscanz
    silent::Bool                                  # never answers
    chunk::Int                                    # text bytes per answer report (1 to 30)
    idle_between::Int                             # idle reports queued between answer reports
    eol::String                                   # what ends a line: "\r" or "\r\n"
    status::UInt8                                 # the status byte of every report it sends
    errors::Dict{String,Int}                      # command => answer E,n
    replies::Dict{String,String}                  # command => this raw text instead of the real answer
    raw_reports::Union{Nothing,Vector{Vector{UInt8}}}   # answer every command with exactly these reports
    readback::Union{Nothing,Vector{UInt8}}        # the feature report read back, if not what was written
    idle_backlog::Int                             # idle reports in the queue when a session starts
    open_errno::Int                               # nonzero: opening the node fails with this errno
    delay_reads::Int                              # empty reads before an answer shows
end

Model(kind::Symbol; silent = false, chunk = PS.MAX_TEXT, idle_between = 0, eol = "\r", status = 0xf0,
      errors = Dict{String,Int}(), replies = Dict{String,String}(), raw_reports = nothing, readback = nothing,
      idle_backlog = 0, open_errno = 0, delay_reads = 0) =
    Model(kind, silent, chunk, idle_between, eol, UInt8(status), errors, replies, raw_reports, readback,
          idle_backlog, open_errno, delay_reads)

mutable struct FakeNode
    path::String
    usb_port::String
    model::Model
    handle::Int                                   # the open session's handle, 0 when closed
    configured::Bool                              # the feature report was written in this session
    feature::Vector{UInt8}
    queue::Vector{Vector{UInt8}}                  # input reports waiting
    pending::Vector{Vector{UInt8}}                # an answer held back by `delay_reads`
    wait_left::Int
end

FakeNode(path, usb_port, model) = FakeNode(path, usb_port, model, 0, false, UInt8[], Vector{UInt8}[], Vector{UInt8}[], 0)

proscan_node(path; usb_port = "port-a", kwargs...) = FakeNode(path, usb_port, Model(:proscan; kwargs...))
nanoscanz_node(path; usb_port = "port-b", kwargs...) = FakeNode(path, usb_port, Model(:nanoscanz; kwargs...))
silent_node(path; usb_port = "port-c", kwargs...) = FakeNode(path, usb_port, Model(:proscan; silent = true, kwargs...))

const LogEntry = NamedTuple{(:kind, :path, :bytes),Tuple{Symbol,String,Vector{UInt8}}}

mutable struct FakeHidraw <: PS.HidSys
    nodes::Vector{FakeNode}
    sessions::Dict{Int,FakeNode}                  # open handles
    next_handle::Int
    commands::Vector{Tuple{String,String}}        # (node path, command) in order
    log::Vector{LogEntry}
    violations::Vector{String}
    max_open::Int                                 # the most nodes open at once
end

FakeHidraw(nodes::Vector{FakeNode}) =
    FakeHidraw(nodes, Dict{Int,FakeNode}(), 100, Tuple{String,String}[], LogEntry[], String[], 0)
FakeHidraw(nodes::FakeNode...) = FakeHidraw(collect(nodes))

violations(f::FakeHidraw) = copy(f.violations)
commands(f::FakeHidraw) = copy(f.commands)
reports(f::FakeHidraw) = copy(f.log)
open_paths(f::FakeHidraw) = sort!([n.path for n in f.nodes if n.handle != 0])

record!(f, kind, node, bytes) = push!(f.log, (kind = kind, path = node.path, bytes = copy(bytes)))

# --- reports and answers -----------------------------------------------------------------------------------------
input_report(status::UInt8, text::AbstractVector{UInt8}) =
    UInt8[status; UInt8(length(text)); text; zeros(UInt8, PS.MAX_TEXT - length(text))]

# `text` as input reports of at most `chunk` bytes, `idle` idle reports between them.
function text_reports(text::AbstractString, chunk::Int, idle::Int, status::UInt8)
    bytes = Vector{UInt8}(codeunits(text))
    out = Vector{UInt8}[]
    for first in 1:chunk:length(bytes)
        isempty(out) || for _ in 1:idle
            push!(out, input_report(status, UInt8[]))
        end
        push!(out, input_report(status, bytes[first:min(first + chunk - 1, end)]))
    end
    return out
end

lines_text(lines, eol) = join(lines .* eol)

function answer_text(m::Model, command::String)
    haskey(m.replies, command) && return m.replies[command]
    haskey(m.errors, command) && return "E,$(m.errors[command])" * m.eol
    command == "?" && return lines_text(m.kind === :proscan ? PROSCAN_INFO : NANOSCANZ_INFO, m.eol)
    command == "DATE" && return lines_text(DATE_LINES[m.kind], m.eol)
    command == "VERSION" && return VERSION_LINE * m.eol
    return "E,5" * m.eol
end

"""
    push_input!(fake, path, text; chunk = 30, idle_between = 0)

Leave `text` waiting in the input queue of the node at `path`, as reports of at most `chunk` bytes.
"""
function push_input!(f::FakeHidraw, path::AbstractString, text::AbstractString; chunk = PS.MAX_TEXT, idle_between = 0)
    node = only(n for n in f.nodes if n.path == path)
    append!(node.queue, text_reports(text, chunk, idle_between, node.model.status))
    return nothing
end

# --- the seam ----------------------------------------------------------------------------------------------------
PS.hid_nodes(f::FakeHidraw) = [PS.HidNode(n.path, n.usb_port) for n in f.nodes]

function session(f::FakeHidraw, handle, what)
    if haskey(f.sessions, handle)
        return f.sessions[handle]
    end
    push!(f.violations, "$what on a node that is not open (handle $handle)")
    throw(SystemError(what, Libc.EBADF))
end

function PS.hid_open(f::FakeHidraw, path::AbstractString)
    i = findfirst(n -> n.path == path, f.nodes)
    i === nothing && throw(SystemError("open $path", Libc.ENOENT))
    node = f.nodes[i]
    node.model.open_errno == 0 || throw(SystemError("open $path", node.model.open_errno))
    node.handle == 0 || push!(f.violations, "$path opened while it was already open")
    handle = f.next_handle += 1
    node.handle = handle
    node.configured = false
    node.feature = UInt8[]
    node.queue = [input_report(node.model.status, UInt8[]) for _ in 1:node.model.idle_backlog]
    node.pending = Vector{UInt8}[]
    node.wait_left = 0
    f.sessions[handle] = node
    f.max_open = max(f.max_open, length(f.sessions))
    return handle
end

function PS.hid_set_feature(f::FakeHidraw, handle, report::Vector{UInt8})
    node = session(f, handle, "set feature report")
    record!(f, :feature_set, node, report)
    if report != FEATURE_OK
        push!(f.violations, "feature report $(bytes2hex(report)) written to $(node.path); expected 9600 baud 8N1")
    else
        node.configured = true
    end
    node.feature = copy(report)
    return nothing
end

function PS.hid_get_feature(f::FakeHidraw, handle, nbytes::Integer)
    node = session(f, handle, "get feature report")
    back = something(node.model.readback, isempty(node.feature) ? zeros(UInt8, nbytes) : node.feature)
    record!(f, :feature_get, node, back)
    return copy(back)
end

# An output report is valid when it is 33 bytes: report number 0, line control 0x30, a count of 1 to 30, that many
# text bytes ending in a carriage return and holding no other, and zeros after.
function decode_output(report::Vector{UInt8})
    length(report) == PS.OUTPUT_BYTES || return nothing, "length $(length(report)), expected $(PS.OUTPUT_BYTES)"
    report[1] == 0x00 || return nothing, "report number $(report[1]), expected 0"
    report[2] == 0x30 || return nothing, "line control $(report[2]), expected 0x30"
    n = Int(report[3])
    1 <= n <= PS.MAX_TEXT || return nothing, "count $n, expected 1 to $(PS.MAX_TEXT)"
    text = report[4:3+n]
    (text[end] == PS.CR && count(==(PS.CR), text) == 1) || return nothing, "text not one CR-terminated command"
    all(iszero, report[4+n:end]) || return nothing, "padding after the text is not zero"
    return String(text[1:end-1]), ""
end

function PS.hid_write(f::FakeHidraw, handle, report::Vector{UInt8})
    node = session(f, handle, "write")
    record!(f, :output, node, report)
    if !node.configured
        push!(f.violations, "output report written to $(node.path) before the feature report")
        throw(SystemError("write to hidraw", Libc.ETIMEDOUT))
    end
    command, problem = decode_output(report)
    if command === nothing
        push!(f.violations, "malformed output report to $(node.path): $problem")
        return nothing
    end
    push!(f.commands, (node.path, command))
    startswith(command, "SERIAL") && push!(f.violations, "SERIAL sent to $(node.path)")
    m = node.model
    m.silent && return nothing
    answer = m.raw_reports === nothing ? text_reports(answer_text(m, command), m.chunk, m.idle_between, m.status) :
             copy(m.raw_reports)
    if m.delay_reads == 0
        append!(node.queue, answer)
    else
        node.pending = answer
        node.wait_left = m.delay_reads
    end
    return nothing
end

function PS.hid_read(f::FakeHidraw, handle)
    node = session(f, handle, "read")
    if isempty(node.queue) && !isempty(node.pending)
        if node.wait_left > 0
            node.wait_left -= 1
        else
            append!(node.queue, node.pending)
            node.pending = Vector{UInt8}[]
        end
    end
    isempty(node.queue) && return nothing
    report = popfirst!(node.queue)
    record!(f, :input, node, report)
    return report
end

function PS.hid_close(f::FakeHidraw, handle)
    if !haskey(f.sessions, handle)
        push!(f.violations, "close of a node that is not open (handle $handle)")
        throw(SystemError("close hidraw", Libc.EBADF))
    end
    node = pop!(f.sessions, handle)
    node.handle = 0
    return nothing
end

end # module PriorFake
