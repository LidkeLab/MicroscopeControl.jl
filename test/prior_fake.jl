# A recording stand-in for the operating system under the Prior HID link, for `test/prior_link.jl`.
#
# The seam is a value, not method replacement: `HidLink(sys = fake)` holds a `FakeHidraw`, a subtype of
# `PriorScientific.HidSys` that implements the `hid_*` operations (node, lock, pause and clock) on its own type, so
# nothing is replaced globally and several fakes can exist at once. No test opens a real node.
#
# It models hidraw nodes, each with a controller model: it decodes every output report byte by byte, answers the
# commands `?`, `DATE` and `VERSION` from texts of the shape in the ProScan II manual (section 6.2) and `E,5` to
# anything else (a NanoScanZ model answers `E,5` to `COMP`, `P`, `VERSION` and `RES,Z`, `0` to `$` and `PZ`, and four
# lines through `END` to `FOCUS`), and sends the answer as 32-byte input reports. Answers queue as a serial line's do:
# a command written while an earlier answer is still being sent is answered after it, and never replaces it.
#
# A node is locked as `flock` locks it: `hid_lock` succeeds for one handle at a time, and `lock_externally!` makes a
# node look held by another process. A handle reads, writes and sets features only while it holds the lock (otherwise a
# violation); a node may be opened more than once, as a second link or process would.
#
# Time is fake: `time` advances by the pauses the link asks for (`hid_pause`), by a fixed cost per read (10 us) and per
# write (2 ms), and by `advance!`. No test reads a real clock. The wire is modeled as the controllers behave: once its
# feature report is written a node emits one report per millisecond of fake time, continuously, an idle report (count
# 0) unless an answer is due, and none before; an answer starts `latency_ns` after the command was written, one report
# per slot. Each open node's input queue holds 63 reports (Linux's 64-report queue keeps one slot empty) and DROPS NEW
# reports when it is full, answer text included (`dropped_text` counts those). A link that does not drain the queue
# before it sends, or that pauses after reading an idle report, therefore loses answer text, as it would on Linux.
#
# The controllers send text in bursts, reports of up to 30 bytes about every 2 ms. The default `chunk = 1`, one byte in
# every report slot, is slower than that and the harder case for the link's timing rules (more reads per answer, longer
# answers); larger `chunk`s, with `idle_between` idle reports between, model the bursts and the bytes left in a report
# after a line. Closing a node does not stop its controller: it goes on sending its answer reports (`answer`), one per
# slot, into nothing; a node opened again finds only the reports whose slot has not yet come, and the kernel's input
# queue starts empty.
#
# A model can also be silent, answer in reports of chosen size with idle reports between, end lines with CR or CR LF,
# answer a command with `E,n` (`errors`), with a fixed text (`replies`) or with fixed reports (`raw_reports`), refuse to
# be opened (`open_errno`), read back a feature report that differs (`readback`), turn the idle stream off
# (`idle_stream`), and start a session with idle reports already in its input queue (`idle_backlog`). `push_input!`
# leaves text waiting, as a late answer would. `pauses` counts the link's pauses and `pauses_after_idle` those that
# directly followed a read of an idle report. A budget of reads and of pauses (`MAX_READS`, `MAX_PAUSES`) makes a link
# that never gives up fail with `BudgetExceeded` instead of hanging the suite; no correct exchange comes near it.
# `stall_read!` and `stall_write!` make the link's thread lose fake time inside its next read (before the report is
# taken from the wire) or write (after the report is accepted), and `stall_empty_read!` after its next read that finds
# nothing, as a garbage collection or another task that does not yield would, so the wire runs on while the link is
# away. `close_yields` makes closing a node yield to other tasks before it frees the node.
#
# It records every command (`commands`) and every report in order (`reports`: kind, node path, bytes), and lists as
# `violations` the things a correct driver never does: an output report before the feature report was written, a
# feature report other than 9600 baud 8N1, a malformed output report (wrong length, report number, line control,
# count, unterminated text or non-zero padding), a call on a node that is not open, a read or write by a handle that
# does not hold the node's lock, a command written while text waits unread in the node's input queue (the link's settle
# before a send must have read it), and any `SERIAL`. Every test asserts `violations(fake)` is empty, except one that
# writes into waiting text on purpose. The texts carry no dates, USB ports or serial numbers of any real controller.
module PriorFake

using MicroscopeControl

const PS = MicroscopeControl.HardwareImplementations.PriorScientific

export FakeHidraw, FakeNode, Model, proscan_node, nanoscanz_node, silent_node, violations, commands, reports,
       open_paths, push_input!, advance!, fake_time, lock_externally!, drain!, stall_read!, stall_write!,
       stall_empty_read!, BudgetExceeded, SLOT_NS, QUEUE_CAP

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
const FOCUS_LINES = ["FOCUS = PIEZO", "TYPE = 10", "MICRONS/REV = 100", "END"]   # the NanoScanZ's FOCUS answer

const SLOT_NS = 1_000_000                         # one report per millisecond from a controller
const QUEUE_CAP = 63                              # reports a hidraw queue holds before it drops new ones
const READ_COST_NS = 10_000
const WRITE_COST_NS = 2_000_000
const MAX_READS = 400_000
const MAX_PAUSES = 100_000

"A link read or paused more often than any correct exchange does: it is not going to give up."
struct BudgetExceeded <: Exception
    what::String
end
Base.showerror(io::IO, e::BudgetExceeded) = print(io, "BudgetExceeded: ", e.what)
const FEATURE_OK = UInt8[0x00, 0x80, 0x25, 0x00, 0x00, 0x03]

mutable struct Model
    kind::Symbol                                  # :proscan or :nanoscanz
    silent::Bool                                  # never answers
    chunk::Int                                    # text bytes per answer report (1 to 30); the default 1 is slowest
    idle_between::Int                             # idle reports queued between answer reports
    eol::String                                   # what ends a line: "\r" or "\r\n"
    status::UInt8                                 # the status byte of every report it sends
    errors::Dict{String,Int}                      # command => answer E,n
    replies::Dict{String,String}                  # command => this raw text instead of the real answer
    raw_reports::Union{Nothing,Vector{Vector{UInt8}}}   # answer every command with exactly these reports
    readback::Union{Nothing,Vector{UInt8}}        # the feature report read back, if not what was written
    idle_backlog::Int                             # idle reports in the queue when a session starts
    open_errno::Int                               # nonzero: opening the node fails with this errno
    latency_ns::Int                               # from the command written to the first answer report
    idle_stream::Bool                             # idle reports every slot once configured
    close_errno::Int                              # nonzero: closing the node (which still closes) fails with this
    close_yields::Int                             # times closing the node yields to other tasks before it frees it
end

Model(kind::Symbol; silent = false, chunk = 1, idle_between = 0, eol = "\r", status = 0xf0,
      errors = Dict{String,Int}(), replies = Dict{String,String}(), raw_reports = nothing, readback = nothing,
      idle_backlog = 0, open_errno = 0, latency_ns = SLOT_NS, idle_stream = true, close_errno = 0, close_yields = 0) =
    Model(kind, silent, chunk, idle_between, eol, UInt8(status), errors, replies, raw_reports, readback,
          idle_backlog, open_errno, latency_ns, idle_stream, close_errno, close_yields)

mutable struct FakeNode
    path::String
    usb_port::String
    model::Model
    handles::Vector{Int}                          # open handles on the node
    lock_owner::Int                               # the handle that holds the lock, 0 if none
    external_lock::Bool                           # another process holds the lock
    configured::Bool                              # the feature report was written in this session
    feature::Vector{UInt8}
    queue::Vector{Vector{UInt8}}                  # input reports waiting (at most QUEUE_CAP)
    epoch::Int                                    # fake time the feature report was written, -1 before
    slots::Int                                    # report slots elapsed since the epoch
    answer::Vector{Tuple{Int,Vector{UInt8}}}      # answer reports still to be sent, one per slot: (ready time, report)
    dropped_text::Int                             # non-idle reports dropped because the queue was full
end

FakeNode(path, usb_port, model) =
    FakeNode(path, usb_port, model, Int[], 0, false, false, UInt8[], Vector{UInt8}[], -1, 0,
             Tuple{Int,Vector{UInt8}}[], 0)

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
    time::Int                                     # fake time, ns
    pauses::Int
    pauses_after_idle::Int
    last_read::Symbol                             # :none, :nothing, :idle or :text
    reads::Int
    last_write_end::Int                           # fake time the last output report finished writing
    read_stall::Int                               # ns the next read loses, once `read_stall_after` texts were read
    read_stall_after::Int
    read_stall_writes::Int                        # ... and the number of commands written has reached this
    texts_read::Int                               # text reports read since `stall_read!`
    write_stall::Int                              # ns the next write loses
    empty_read_stall::Int                         # ns lost after the next read that finds nothing
end

FakeHidraw(nodes::Vector{FakeNode}) =
    FakeHidraw(nodes, Dict{Int,FakeNode}(), 100, Tuple{String,String}[], LogEntry[], String[], 0, 0, 0, 0, :none, 0, 0,
               0, 0, 0, 0, 0, 0)
FakeHidraw(nodes::FakeNode...) = FakeHidraw(collect(nodes))

violations(f::FakeHidraw) = copy(f.violations)
commands(f::FakeHidraw) = copy(f.commands)
reports(f::FakeHidraw) = copy(f.log)
open_paths(f::FakeHidraw) = sort!([n.path for n in f.nodes if !isempty(n.handles)])

"Make the node at `path` look locked by another process."
function lock_externally!(f::FakeHidraw, path::AbstractString)
    only(n for n in f.nodes if n.path == path).external_lock = true
    return nothing
end

"Read `handle` until it has nothing, at most `budget` reads; returns how many reports came."
function drain!(f::FakeHidraw, handle; budget = 1000)
    n = 0
    while PS.hid_read(f, handle) !== nothing
        n += 1
        n > budget && throw(BudgetExceeded("a drain of the fake's queue read more than $budget reports"))
    end
    return n
end

"""
    stall_read!(fake, ns; after_text = 0, after_write = false)

The link's thread loses `ns` of fake time inside its next `hid_read`, before the report is taken from the wire, once
`after_text` text reports have been read since this call and, with `after_write`, a command has been written since it.
"""
function stall_read!(f::FakeHidraw, ns::Integer; after_text::Integer = 0, after_write::Bool = false)
    f.read_stall = ns
    f.read_stall_after = after_text
    f.read_stall_writes = length(f.commands) + (after_write ? 1 : 0)
    f.texts_read = 0
    return nothing
end

"The link's thread loses `ns` of fake time inside its next `hid_write`, after the report is accepted."
stall_write!(f::FakeHidraw, ns::Integer) = (f.write_stall = ns; nothing)

"""
    stall_empty_read!(fake, ns)

The link's thread loses `ns` of fake time right after its next `hid_read` that found nothing, before the read returns:
the clock is read only after the pause, though the queue was looked at before it.
"""
stall_empty_read!(f::FakeHidraw, ns::Integer) = (f.empty_read_stall = ns; nothing)

"Let `ns` nanoseconds of fake time pass."
advance!(f::FakeHidraw, ns::Integer) = (f.time += ns; nothing)
fake_time(f::FakeHidraw) = f.time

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
    if m.kind === :nanoscanz
        command in ("COMP", "P", "VERSION", "RES,Z") && return "E,5" * m.eol
        command in ("\$", "PZ") && return "0" * m.eol
        command == "FOCUS" && return lines_text(FOCUS_LINES, m.eol)
    else
        command == "VERSION" && return VERSION_LINE * m.eol
    end
    return "E,5" * m.eol
end

# Emit the report slots that have elapsed on this node, in order: the next answer report if one is due, else an idle
# report; a report that finds the queue full is dropped.
function tick!(f::FakeHidraw, node::FakeNode)
    node.epoch < 0 && return nothing
    while true
        ts = node.epoch + (node.slots + 1) * SLOT_NS
        ts > f.time && break
        node.slots += 1
        due = !isempty(node.answer) && ts >= node.answer[1][1]
        report = if due
            popfirst!(node.answer)[2]
        elseif node.model.idle_stream
            input_report(node.model.status, UInt8[])
        elseif isempty(node.answer)
            break
        else
            continue
        end
        if length(node.queue) < QUEUE_CAP
            push!(node.queue, report)
        elseif report[2] != 0
            node.dropped_text += 1
        end
    end
    return nothing
end

"""
    push_input!(fake, path, text; chunk = 30, idle_between = 0)

Leave `text` waiting in the input queue of the node at `path`, as reports of at most `chunk` bytes (at most the
queue's capacity is kept).
"""
function push_input!(f::FakeHidraw, path::AbstractString, text::AbstractString; chunk = PS.MAX_TEXT, idle_between = 0)
    node = only(n for n in f.nodes if n.path == path)
    for report in text_reports(text, chunk, idle_between, node.model.status)
        length(node.queue) < QUEUE_CAP && push!(node.queue, report)
    end
    return nothing
end

# --- the seam ----------------------------------------------------------------------------------------------------
# The controller kept sending while no one held the node: the answer reports whose slot has passed went nowhere.
function sent_while_closed!(f::FakeHidraw, node::FakeNode)
    node.epoch < 0 && return nothing
    while true
        ts = node.epoch + (node.slots + 1) * SLOT_NS
        ts > f.time && break
        if isempty(node.answer)
            node.model.idle_stream || break
        elseif ts >= node.answer[1][1]
            popfirst!(node.answer)
        end
        node.slots += 1
    end
    return nothing
end

PS.hid_nodes(f::FakeHidraw) = [PS.HidNode(n.path, n.usb_port) for n in f.nodes]

# The node a handle is open on. Reads, writes and feature reports need the lock (`need_lock`): another process holding
# the node, or this handle not holding it, is a violation, because the other holder would receive the text.
function session(f::FakeHidraw, handle, what; need_lock = true)
    if !haskey(f.sessions, handle)
        push!(f.violations, "$what on a node that is not open (handle $handle)")
        throw(SystemError(what, Libc.EBADF))
    end
    node = f.sessions[handle]
    if need_lock && (node.lock_owner != handle || node.external_lock)
        push!(f.violations, "$what on $(node.path) without holding its lock")
    end
    return node
end

function PS.hid_open(f::FakeHidraw, path::AbstractString)
    i = findfirst(n -> n.path == path, f.nodes)
    i === nothing && throw(SystemError("open $path", Libc.ENOENT))
    node = f.nodes[i]
    node.model.open_errno == 0 || throw(SystemError("open $path", node.model.open_errno))
    handle = f.next_handle += 1
    if isempty(node.handles)                      # the first open starts a session; a second sees the same wire
        sent_while_closed!(f, node)
        node.configured = false
        node.feature = UInt8[]
        node.queue = [input_report(node.model.status, UInt8[]) for _ in 1:min(node.model.idle_backlog, QUEUE_CAP)]
        node.epoch = -1
        node.slots = 0                                # `node.answer` stays: the controller is still sending it
    end
    push!(node.handles, handle)
    f.sessions[handle] = node
    f.max_open = max(f.max_open, length(f.sessions))
    return handle
end

PS.hid_handle_type(::FakeHidraw) = Int

function PS.hid_lock(f::FakeHidraw, handle)
    node = session(f, handle, "lock"; need_lock = false)
    (node.external_lock || (node.lock_owner != 0 && node.lock_owner != handle)) && return false
    node.lock_owner = handle
    return true
end

function PS.hid_set_feature(f::FakeHidraw, handle, report::Vector{UInt8})
    node = session(f, handle, "set feature report")
    record!(f, :feature_set, node, report)
    if report != FEATURE_OK
        push!(f.violations, "feature report $(bytes2hex(report)) written to $(node.path); expected 9600 baud 8N1")
    else
        node.configured = true
        node.epoch = f.time
        node.slots = 0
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
    any(r -> r[2] != 0, node.queue) &&
        push!(f.violations, "command written to $(node.path) while text waits unread in its input queue")
    tick!(f, node)
    command, problem = decode_output(report)
    if command === nothing
        push!(f.violations, "malformed output report to $(node.path): $problem")
        return nothing
    end
    push!(f.commands, (node.path, command))
    startswith(command, "SERIAL") && push!(f.violations, "SERIAL sent to $(node.path)")
    m = node.model
    if !m.silent
        sent = m.raw_reports === nothing ?
                  text_reports(answer_text(m, command), m.chunk, m.idle_between, m.status) : copy(m.raw_reports)
        ready = f.time + m.latency_ns
        append!(node.answer, [(ready, r) for r in sent])   # queued behind an answer still being sent
    end
    f.time += f.write_stall                       # the thread was away after the report was accepted
    f.write_stall = 0
    f.time += WRITE_COST_NS                       # the write takes time, and the node keeps sending meanwhile
    tick!(f, node)
    f.last_write_end = f.time
    return nothing
end

function PS.hid_read(f::FakeHidraw, handle)
    node = session(f, handle, "read")
    (f.reads += 1) > MAX_READS && throw(BudgetExceeded("the link read more than $MAX_READS reports"))
    if f.read_stall > 0 && f.texts_read >= f.read_stall_after && length(f.commands) >= f.read_stall_writes
        f.time += f.read_stall                    # the thread was away; the wire ran on
        f.read_stall = 0
    end
    tick!(f, node)
    f.time += READ_COST_NS
    if isempty(node.queue)
        f.last_read = :nothing
        f.time += f.empty_read_stall              # the thread was away after it looked
        f.empty_read_stall = 0
        return nothing
    end
    report = popfirst!(node.queue)
    f.last_read = report[2] == 0 ? :idle : :text
    report[2] == 0 || (f.texts_read += 1)
    record!(f, :input, node, report)
    return report
end

function PS.hid_pause(f::FakeHidraw, seconds::Real)
    (f.pauses += 1) > MAX_PAUSES && throw(BudgetExceeded("the link paused more than $MAX_PAUSES times"))
    f.last_read === :idle && (f.pauses_after_idle += 1)
    f.time += round(Int, seconds * 1e9)
    yield()                                       # another task may run while this one waits
    return nothing
end

PS.hid_clock_ns(f::FakeHidraw) = f.time

function PS.hid_close(f::FakeHidraw, handle)
    if !haskey(f.sessions, handle)
        push!(f.violations, "close of a node that is not open (handle $handle)")
        throw(SystemError("close hidraw", Libc.EBADF))
    end
    node = f.sessions[handle]
    for _ in 1:node.model.close_yields
        yield()                                   # another task may run while the node is still held
    end
    pop!(f.sessions, handle)
    filter!(!=(handle), node.handles)
    node.lock_owner == handle && (node.lock_owner = 0)
    node.model.close_errno == 0 || throw(SystemError("close hidraw", node.model.close_errno))   # the node is closed
    return nothing
end

end # module PriorFake
