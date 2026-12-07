# The link to a Prior controller: HID reports in and out, the text exchange over them, and the search for a controller.
#
# Layers, bottom up:
#   - `HidSys` is the seam: the nine operations the link needs from the operating system (seven for the node, a pause
#     and a clock). `LinuxHidraw` is the only code that calls libc; a test holds a recording fake instead
#     (`test/prior_fake.jl`), whose time is the pauses the link asks for.
#   - `HidLink` frames text into 33-byte output reports and takes text out of 32-byte input reports
#     (`link_send`, `link_receive`, `link_pause`, `link_clock_ns`). A serial link would implement the same methods.
#   - `ask` is the exchange, written against `PriorLink` and those two methods only.
#   - `open!` finds the controller of a kind among the hidraw nodes; `list_controllers` shows what is there.
#
# What the controllers do on the wire, as read on both: once the feature report is written each sends an idle input
# report (count 0) about every millisecond, continuously, and none before. Linux's hidraw keeps 64 reports per open file
# (63 usable) and drops NEW reports when that queue is full, so between commands the queue fills with idle reports in
# about 63 ms and anything the controller sends after that, answer text included, is lost until it is read. Hence the
# two rules of `ask`: drain the queue before sending, and while reading an answer read every waiting report back to
# back, pausing only when a read finds nothing.
#
# The framing is the Cypress HID-to-serial bridge's (packet format 1 of the Linux kernel's `cypress_m8`), as
# confirmed on both controllers: the 5-byte feature report holds the baud rate and line settings and must be written
# before any output report; an output report is a report number 0, a line-control byte, a count and the text.

# --- constants -------------------------------------------------------------------------------------------------------
const VENDOR_PRODUCT = ":10DB:1234."          # as it appears in the sysfs path of the HID device, upper case
const REPORT_BYTES = 32                       # one input report, and the payload of one output report
const OUTPUT_BYTES = REPORT_BYTES + 1         # the report number 0 goes in front of an output report
const MAX_TEXT = REPORT_BYTES - 2             # text bytes in one report: after the status or line-control byte and the count
const LINE_CONTROL = 0x30                     # DTR (0x20) | RTS (0x10)
const FEATURE_BYTES = 6                       # the report number 0, then the 5 bytes below
const FEATURE_9600_8N1 = UInt8[0x00, 0x80, 0x25, 0x00, 0x00, 0x03]   # 9600 baud little endian, then 8 data bits, 1 stop, no parity
const CR = 0x0d
const LF = 0x0a
const EMPTY_READ_PAUSE_S = 0.002
const MAX_ANSWER_BYTES = 65536                # an answer longer than this is a device that never ends a line

# The controllers' error answers `E,n` (ProScan II manual, section 6.10).
const ERROR_NAMES = Dict{Int,String}(
    1 => "NO STAGE", 2 => "NOT IDLE", 3 => "NO DRIVE", 4 => "STRING PARSE", 5 => "COMMAND NOT FOUND",
    6 => "INVALID SHUTTER", 7 => "NO FOCUS", 8 => "VALUE OUT OF RANGE", 9 => "INVALID WHEEL",
    10 => "ARG1 OUT OF RANGE", 11 => "ARG2 OUT OF RANGE", 12 => "ARG3 OUT OF RANGE", 13 => "ARG4 OUT OF RANGE",
    14 => "ARG5 OUT OF RANGE", 15 => "ARG6 OUT OF RANGE", 16 => "INCORRECT STATE", 17 => "WHEEL NOT FITTED",
    18 => "QUEUE FULL", 19 => "COMPATIBILITY MODE SET", 20 => "SHUTTER NOT FITTED", 21 => "INVALID CHECKSUM",
    60 => "ENCODER ERROR", 61 => "ENCODER RUN OFF")

# The first line of the answer to `?`, by kind of controller.
const BANNERS = Dict{Symbol,String}(:proscan => "PROSCAN INFORMATION", :nanoscanz => "PIEZO INFORMATION")

"""
    PriorScientific.PriorError(command, code, name)

A Prior controller answered `command` with `E,code`. `name` is that code's name in the ProScan II manual's error
table (section 6.10), for example `"COMMAND NOT FOUND"` for 5.
"""
struct PriorError <: Exception
    command::String
    code::Int
    name::String
end

PriorError(command::AbstractString, code::Integer) =
    PriorError(String(command), Int(code), get(ERROR_NAMES, Int(code), "unknown error code $(Int(code))"))

function Base.showerror(io::IO, e::PriorError)
    print(io, "PriorError: ", repr(e.command), " answered E,", e.code, " (", e.name, ")")
end

# --- the seam --------------------------------------------------------------------------------------------------------
"""
    PriorScientific.PriorLink

The supertype of the ways to reach a Prior controller. A link holds a `ReentrantLock` in its `lock` field, held for the
whole of one exchange, and implements `link_send`, `link_receive`, `link_pause`, `link_clock_ns` and `max_payload`;
[`ask`](@ref) is written against those. [`HidLink`](@ref) is the only one so far.
"""
abstract type PriorLink end

"""
    PriorScientific.HidSys

The operating system as the HID link sees it: [`hid_nodes`](@ref), [`hid_open`](@ref), [`hid_set_feature`](@ref),
[`hid_get_feature`](@ref), [`hid_write`](@ref), [`hid_read`](@ref), [`hid_close`](@ref), and the pause and clock the link
waits by, [`hid_pause`](@ref) and [`hid_clock_ns`](@ref). [`LinuxHidraw`](@ref) is the real one; a test supplies a
recording fake whose time is the pauses the link asks for. A handle is whatever `hid_open` returns, passed back to the
node methods.
"""
abstract type HidSys end

"""
    PriorScientific.HidNode(path, usb_port)

One hidraw node of USB ID 10db:1234: the device `path` to open and the name of the USB port it hangs from.
"""
struct HidNode
    path::String
    usb_port::String
end

"""
    PriorScientific.hid_nodes(sys) -> Vector{HidNode}

The hidraw nodes of USB ID 10db:1234 that `sys` presents, in a fixed order.
"""
function hid_nodes end

"""
    PriorScientific.hid_open(sys, path)

Open the node at `path` for reading and writing without blocking, and return its handle. Throws `SystemError`.
"""
function hid_open end

"""
    PriorScientific.hid_set_feature(sys, handle, report::Vector{UInt8})

Send `report`, the report number 0 followed by the feature report's bytes, to the open node.
"""
function hid_set_feature end

"""
    PriorScientific.hid_get_feature(sys, handle, nbytes::Integer) -> Vector{UInt8}

Read the feature report of the open node: `nbytes` bytes, the first being the report number 0.
"""
function hid_get_feature end

"""
    PriorScientific.hid_write(sys, handle, report::Vector{UInt8})

Write one output report (33 bytes, the report number 0 first) to the open node.
"""
function hid_write end

"""
    PriorScientific.hid_read(sys, handle) -> Union{Nothing,Vector{UInt8}}

Read one input report from the open node without blocking: its bytes, or `nothing` when no report is waiting.
"""
function hid_read end

"""
    PriorScientific.hid_close(sys, handle)

Close the open node.
"""
function hid_close end

"""
    PriorScientific.hid_pause(sys, seconds)

Wait `seconds`. The link waits only through this, so a fake can count the wait as time.
"""
function hid_pause end

"""
    PriorScientific.hid_clock_ns(sys) -> Int

The clock the link's deadlines read, in integer nanoseconds, on the same time `hid_pause` advances.
"""
function hid_clock_ns end

for f in (:hid_nodes, :hid_open, :hid_set_feature, :hid_get_feature, :hid_write, :hid_read, :hid_close,
          :hid_pause, :hid_clock_ns)
    @eval $f(sys::HidSys, args...) = error($(string(f)) * " not implemented for " * string(typeof(sys)))
end

# --- Linux hidraw ----------------------------------------------------------------------------------------------------
# `_IOC(dir, type, nr, size)` of the kernel's asm-generic/ioctl.h: nr in bits 0-7, type in 8-15, size in 16-29,
# direction in 30-31 (write = 1, read = 2). hidraw.h defines both feature requests with `_IOC_WRITE|_IOC_READ`.
ioc(dir::Integer, type::Char, nr::Integer, size::Integer) =
    UInt32(dir) << 30 | UInt32(size) << 16 | UInt32(type) << 8 | UInt32(nr)

"`HIDIOCSFEATURE(len)` of `linux/hidraw.h`."
hidiocsfeature(len::Integer) = ioc(3, 'H', 0x06, len)
"`HIDIOCGFEATURE(len)` of `linux/hidraw.h`."
hidiocgfeature(len::Integer) = ioc(3, 'H', 0x07, len)

"""
    PriorScientific.LinuxHidraw(; sysfs = "/sys/class/hidraw", dev = "/dev")

The Linux `hidraw` interface, through libc `open`, `ioctl`, `read`, `write` and `close`: the only code of this module
that calls libc. Nodes are found through `sysfs` and opened at `dev`. The account needs read-write access to the
`hidraw` nodes of USB ID 10db:1234 (for example a udev rule); without it `hid_open` throws a `SystemError` that says so.
It has not run on a controller from this repository's tests; they use a recording fake.
"""
struct LinuxHidraw <: HidSys
    sysfs::String
    dev::String
end
LinuxHidraw(; sysfs::AbstractString = "/sys/class/hidraw", dev::AbstractString = "/dev") =
    LinuxHidraw(String(sysfs), String(dev))

function hid_nodes(sys::LinuxHidraw)
    isdir(sys.sysfs) || return HidNode[]
    found = Tuple{Int,HidNode}[]
    for name in readdir(sys.sysfs)
        m = match(r"^hidraw(\d+)$", name)
        m === nothing && continue
        link = joinpath(sys.sysfs, name, "device")
        ispath(link) || continue
        target = realpath(link)
        occursin(VENDOR_PRODUCT, uppercase(target)) || continue
        # .../<usb port>/<usb port>:1.0/<hid device>: the port is the third component from the end.
        parts = split(target, '/')
        port = length(parts) >= 3 ? String(parts[end-2]) : "?"
        push!(found, (parse(Int, m[1]), HidNode(joinpath(sys.dev, name), port)))
    end
    return [node for (_, node) in sort!(found; by = first)]
end

function require_linux()
    Sys.islinux() || error("the hidraw link works on Linux only; this is $(Sys.KERNEL)")
end

const PERMISSION_HINT = "the account needs read-write access to the hidraw nodes of USB ID 10db:1234 " *
                        "(for example a udev rule)"

function hid_open(::LinuxHidraw, path::AbstractString)
    require_linux()
    flags = Cint(Base.Filesystem.JL_O_RDWR | Base.Filesystem.JL_O_NONBLOCK | Base.Filesystem.JL_O_CLOEXEC)
    fd = @ccall open(String(path)::Cstring, flags::Cint; 0::Cuint)::Cint
    if fd < 0
        err = Libc.errno()
        hint = err in (Libc.EACCES, Libc.EPERM) ? ": " * PERMISSION_HINT : ""
        throw(SystemError("open " * path * hint, err))
    end
    return fd
end

function hid_set_feature(::LinuxHidraw, fd::Cint, report::Vector{UInt8})
    buf = copy(report)
    req = Culong(hidiocsfeature(length(buf)))
    rc = GC.@preserve buf @ccall ioctl(fd::Cint, req::Culong; pointer(buf)::Ptr{UInt8})::Cint
    rc < 0 && throw(SystemError("ioctl HIDIOCSFEATURE($(length(buf)))", Libc.errno()))
    return nothing
end

function hid_get_feature(::LinuxHidraw, fd::Cint, nbytes::Integer)
    buf = zeros(UInt8, nbytes)       # byte 1 is the report number 0
    req = Culong(hidiocgfeature(nbytes))
    rc = GC.@preserve buf @ccall ioctl(fd::Cint, req::Culong; pointer(buf)::Ptr{UInt8})::Cint
    rc < 0 && throw(SystemError("ioctl HIDIOCGFEATURE($nbytes)", Libc.errno()))
    return buf
end

function hid_write(::LinuxHidraw, fd::Cint, report::Vector{UInt8})
    n = GC.@preserve report @ccall write(fd::Cint, pointer(report)::Ptr{UInt8}, length(report)::Csize_t)::Cssize_t
    n < 0 && throw(SystemError("write to hidraw", Libc.errno()))
    n == length(report) || error("short write to hidraw: $n of $(length(report)) bytes")
    return nothing
end

function hid_read(::LinuxHidraw, fd::Cint)
    buf = zeros(UInt8, REPORT_BYTES)
    n = GC.@preserve buf @ccall read(fd::Cint, pointer(buf)::Ptr{UInt8}, REPORT_BYTES::Csize_t)::Cssize_t
    if n < 0
        err = Libc.errno()
        err == Libc.EAGAIN && return nothing
        throw(SystemError("read from hidraw", err))
    end
    return resize!(buf, n)
end

hid_pause(::LinuxHidraw, seconds::Real) = sleep(seconds)
hid_clock_ns(::LinuxHidraw) = Int(time_ns())

function hid_close(::LinuxHidraw, fd::Cint)
    rc = @ccall close(fd::Cint)::Cint
    rc < 0 && throw(SystemError("close hidraw", Libc.errno()))
    return nothing
end

# --- the HID link ----------------------------------------------------------------------------------------------------
"""
    PriorScientific.HidLink(; sys = LinuxHidraw(), timeout_s = 2.0)

A link to one Prior controller over its USB HID interface. Constructing it opens nothing; [`open!`](@ref) finds a
controller and [`close!`](@ref) releases it. `sys` is the [`HidSys`](@ref) it talks through; `timeout_s` is how long
[`ask`](@ref) waits for an answer after sending its command. Not exported.
"""
mutable struct HidLink <: PriorLink
    sys::HidSys
    timeout_s::Float64
    lock::ReentrantLock
    handle::Any            # `nothing` while closed
    node::String           # the path of the node held
    kind::Symbol           # `:proscan` or `:nanoscanz` while open, else `:none`
end

function HidLink(; sys::HidSys = LinuxHidraw(), timeout_s::Real = 2.0)
    isfinite(timeout_s) && timeout_s > 0 || throw(ArgumentError("timeout_s must be positive and finite, got $timeout_s"))
    return HidLink(sys, Float64(timeout_s), ReentrantLock(), nothing, "", :none)
end

Base.isopen(link::HidLink) = link.handle !== nothing

# The nodes this process holds, as (sys, path): `open!` skips them. The lock also serializes searches, so two
# threads do not probe the same node at once. Lock order: a link's own lock, then this one.
const HELD = Set{Tuple{Any,String}}()
const HELD_LOCK = ReentrantLock()

# The text of a command as bytes, with its carriage return; a command that does not fit one report is refused here,
# before anything is sent. ASCII only, and no CR or LF inside, which would send a second command.
max_payload(::HidLink) = MAX_TEXT

function encode_command(link::PriorLink, command::AbstractString)
    isascii(command) || throw(ArgumentError("a Prior command is ASCII, got $(repr(command))"))
    any(c -> c == '\r' || c == '\n', command) &&
        throw(ArgumentError("a Prior command holds no carriage return or line feed, got $(repr(command))"))
    payload = push!(Vector{UInt8}(codeunits(command)), CR)
    length(payload) <= max_payload(link) ||
        throw(ArgumentError("command $(repr(command)) is $(length(payload)) bytes with its carriage return; " *
                            "one report carries at most $(max_payload(link))"))
    return payload
end

# Send `payload` (at most `max_payload` bytes) as one output report: report number 0, line control, count, text,
# zeros to 33 bytes.
function link_send(link::HidLink, payload::Vector{UInt8})
    length(payload) <= MAX_TEXT || throw(ArgumentError("a report carries at most $MAX_TEXT text bytes"))
    report = zeros(UInt8, OUTPUT_BYTES)
    report[2] = LINE_CONTROL
    report[3] = length(payload)
    copyto!(report, 4, payload, 1, length(payload))
    hid_write(link.sys, link.handle, report)
    return nothing
end

link_pause(link::HidLink, seconds::Real) = hid_pause(link.sys, seconds)
link_clock_ns(link::HidLink) = hid_clock_ns(link.sys)

# One input report's text: `nothing` when no report waits, an empty vector for an idle report (count 0), else the
# text. The status byte is not interpreted.
function link_receive(link::HidLink)
    report = hid_read(link.sys, link.handle)
    report === nothing && return nothing
    length(report) == REPORT_BYTES ||
        error("Prior input report of $(length(report)) bytes; expected $REPORT_BYTES")
    count = Int(report[2])
    count > MAX_TEXT && error("Prior input report claims $count text bytes; a report carries at most $MAX_TEXT")
    return report[3:2+count]
end

# Throw away what is waiting, idle reports included, until the node has nothing. Bounded by `deadline` (ns), so a
# node that never stops talking is an error and not a hang.
function link_discard!(link::PriorLink, deadline::Int)
    while link_receive(link) !== nothing
        link_clock_ns(link) < deadline || error("the controller never stopped sending before the command went out")
    end
    return nothing
end

# --- the exchange ----------------------------------------------------------------------------------------------------
function describe_arrival(lines, partial)
    shown = isempty(lines) ? "no complete line" : "lines " * repr(lines)
    return isempty(partial) ? shown : shown * " and the partial line " * repr(String(copy(partial)))
end

"""
    PriorScientific.ask(link, command; lines = 1)

Send `command` to the controller and return its answer: a `String` for `lines = 1`, a `Vector{String}` of that many
lines for a larger number, or every line through the one that says `END` for `lines = :end` (as `?` answers). A line
ends at a carriage return; line feeds are dropped. The whole exchange runs under the link's lock: input already waiting
is discarded (essential: a controller streams idle reports and Linux drops new ones while its queue is full), the
command goes out with its carriage return, and the link is read until the lines are complete, every waiting report
back to back and a pause only when a read finds nothing. An
answer `E,n` throws [`PriorError`](@ref). The wait is `timeout_s` from the send; past it, `ask` throws an error that names
the command and says what had arrived. A command whose text with its carriage return does not fit one 30-byte report
throws `ArgumentError` before anything is sent.
"""
function ask(link::PriorLink, command::AbstractString; lines::Union{Int,Symbol} = 1)
    (lines === :end || (lines isa Int && lines >= 1)) ||
        throw(ArgumentError("lines must be a positive integer or :end, got $(repr(lines))"))
    payload = encode_command(link, command)
    command = String(command)
    lock(link.lock) do
        isopen(link) || error("the Prior link is closed; ask $(repr(command)) needs an open link")
        limit_ns = round(Int, link.timeout_s * 1e9)
        link_discard!(link, link_clock_ns(link) + limit_ns)
        link_send(link, payload)
        deadline = link_clock_ns(link) + limit_ns
        done = String[]
        partial = UInt8[]
        received = 0
        while true
            chunk = link_receive(link)
            if chunk === nothing || isempty(chunk)
                link_clock_ns(link) >= deadline &&
                    error("Prior controller gave no complete answer to $(repr(command)) within $(link.timeout_s) s; " *
                          "received " * describe_arrival(done, partial))
                # Pause only when nothing is waiting. After an idle report read the next at once: a pause there lets
                # the queue fill with idle reports, and the answer behind them is dropped.
                chunk === nothing && link_pause(link, EMPTY_READ_PAUSE_S)
                continue
            end
            received += length(chunk)
            received > MAX_ANSWER_BYTES &&
                error("Prior controller sent more than $MAX_ANSWER_BYTES bytes without finishing its answer to " *
                      "$(repr(command)); received " * describe_arrival(done, partial))
            for byte in chunk
                byte == LF && continue
                if byte != CR
                    push!(partial, byte)
                    continue
                end
                line = String(copy(partial))
                empty!(partial)
                m = match(r"^E,(\d+)$", line)
                m === nothing || throw(PriorError(command, parse(Int, m[1])))
                push!(done, line)
                complete = lines === :end ? strip(line) == "END" : length(done) == lines
                complete && return lines == 1 ? done[1] : done
            end
        end
    end
end

# --- finding a controller --------------------------------------------------------------------------------------------
# Open the node, write the feature report (9600 baud, 8 data bits, 1 stop bit, no parity) and read it back; a
# read-back that differs throws. The node is closed again on any failure.
function open_configured(sys::HidSys, path::AbstractString)
    handle = hid_open(sys, path)
    try
        hid_set_feature(sys, handle, copy(FEATURE_9600_8N1))
        back = hid_get_feature(sys, handle, FEATURE_BYTES)
        length(back) == FEATURE_BYTES && back[2:end] == FEATURE_9600_8N1[2:end] ||
            error("feature report of $path read back as $(bytes2hex(back)); wrote $(bytes2hex(FEATURE_9600_8N1))")
    catch
        close_quietly(sys, handle)
        rethrow()
    end
    return handle
end

# Cleanup after a failure: the failure is the story, so a close error is not allowed to replace it.
function close_quietly(sys::HidSys, handle)
    try
        hid_close(sys, handle)
    catch
    end
    return nothing
end

# A throwaway link on an open handle, to ask a node what it is before it belongs to anyone.
function probe_link(sys::HidSys, timeout_s::Real, handle, path::AbstractString)
    link = HidLink(; sys, timeout_s)
    link.handle = handle
    link.node = String(path)
    return link
end

function error_text(e)
    return strip(sprint(showerror, e))
end

"""
    PriorScientific.open!(link::HidLink, kind::Symbol)

Find the controller of `kind` (`:proscan` or `:nanoscanz`) and keep its node open in `link`. Each hidraw node of USB ID
10db:1234 that no link in this process holds is opened, given its feature report and asked `?`; the first line of the
answer (`PROSCAN INFORMATION` or `PIEZO INFORMATION`) says which controller it is. The one match stays open and the
other nodes are closed. No match, or more than one, throws an error that lists every node with the first line it gave
or the error it raised; so does a link that is already open. Any failure closes what this call opened. Returns `link`.
"""
function open!(link::HidLink, kind::Symbol)
    haskey(BANNERS, kind) || throw(ArgumentError("kind must be :proscan or :nanoscanz, got $(repr(kind))"))
    banner = BANNERS[kind]
    lock(link.lock) do
        isopen(link) && error("the Prior link is already open on $(link.node)")
        lock(HELD_LOCK) do
            nodes = hid_nodes(link.sys)
            report = String[]
            matches = String[]
            chosen = nothing                       # (path, handle) of the first match, kept open
            try
                for node in nodes
                    if (link.sys, node.path) in HELD
                        push!(report, "$(node.path): held by a link in this process")
                        continue
                    end
                    handle = nothing
                    try
                        handle = open_configured(link.sys, node.path)
                        answer = ask(probe_link(link.sys, link.timeout_s, handle, node.path), "?"; lines = :end)
                        first_line = strip(answer[1])
                        if first_line == banner
                            push!(matches, node.path)
                            if chosen === nothing
                                chosen = (node.path, handle)
                                handle = nothing
                            end
                        end
                        push!(report, "$(node.path): $first_line")
                    catch e
                        e isa InterruptException && rethrow()
                        push!(report, "$(node.path): error: $(error_text(e))")
                    finally
                        handle === nothing || close_quietly(link.sys, handle)
                    end
                end
                length(matches) == 1 ||
                    error("expected one Prior $kind controller (first line $(repr(banner))), found " *
                          "$(length(matches)) among $(length(nodes)) hidraw node(s) of USB ID 10db:1234" *
                          join("\n  " .* report))
                link.handle = chosen[2]
                link.node = chosen[1]
                link.kind = kind
                push!(HELD, (link.sys, chosen[1]))
                chosen = nothing
            finally
                chosen === nothing || close_quietly(link.sys, chosen[2])
            end
        end
    end
    return link
end

"""
    PriorScientific.close!(link::HidLink)

Close the node `link` holds and release it for another link to find. Closing a closed link does nothing.
"""
function close!(link::HidLink)
    lock(link.lock) do
        link.handle === nothing && return nothing
        handle, path = link.handle, link.node
        link.handle = nothing
        link.node = ""
        link.kind = :none
        try
            hid_close(link.sys, handle)
        finally
            lock(HELD_LOCK) do
                delete!(HELD, (link.sys, path))
            end
        end
        return nothing
    end
end

"""
    PriorScientific.list_controllers(; sys = LinuxHidraw(), timeout_s = 2.0)

Show what is attached, for a person trying the link on an instrument. Opens each hidraw node of USB ID 10db:1234 in
turn and returns, per node, a named tuple `(path, usb_port, info, date, error)`: the node's path, its USB port, the
first line of the answer to `?` and the first line of the answer to `DATE`. Each node is closed before the next is
opened. A node that fails gives the failure in `error` (and what it had answered before failing); a node that a link in
this process holds is not opened and says so in `error`. It never asks `SERIAL`.
"""
function list_controllers(; sys::HidSys = LinuxHidraw(), timeout_s::Real = 2.0)
    rows = NamedTuple{(:path, :usb_port, :info, :date, :error),NTuple{5,String}}[]
    lock(HELD_LOCK) do
        for node in hid_nodes(sys)
            info = date = failure = ""
            if (sys, node.path) in HELD
                failure = "held by a link in this process"
            else
                handle = nothing
                try
                    handle = open_configured(sys, node.path)
                    link = probe_link(sys, timeout_s, handle, node.path)
                    info = strip(ask(link, "?"; lines = :end)[1])
                    date = strip(ask(link, "DATE"))
                catch e
                    e isa InterruptException && rethrow()
                    failure = error_text(e)
                finally
                    handle === nothing || close_quietly(sys, handle)
                end
            end
            push!(rows, (path = node.path, usb_port = node.usb_port, info = String(info), date = String(date),
                         error = String(failure)))
        end
    end
    return rows
end
