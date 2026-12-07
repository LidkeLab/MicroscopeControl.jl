# The link to a Prior controller: HID reports in and out, the text exchange over them, and the search for a controller.
#
# Layers, bottom up:
#   - `HidSys` is the seam: the operations the link needs from the operating system (seven on a node, including its
#     lock, and a pause and a clock). `LinuxHidraw` is the only code that calls libc; a test holds a recording fake
#     instead (`test/prior_fake.jl`), whose time is the pauses the link asks for.
#   - `HidLink` frames text into 33-byte output reports and takes text out of 32-byte input reports. Its byte-level
#     methods are `link_send`, `link_receive`, `link_pause`, `link_clock_ns` and `max_payload`; a serial link would
#     implement the same ones.
#   - `ask` is the exchange, written against `PriorLink` and those methods.
#   - `open!` finds the controller of a kind among the hidraw nodes; `list_controllers` shows what is there.
#
# What the controllers do on the wire, as read on both: once the feature report is written each sends an idle input
# report (count 0) about every millisecond, continuously, and none before. Linux's hidraw keeps 64 reports per open file
# (63 usable) and drops NEW reports when that queue is full, so between commands the queue fills with idle reports in
# about 63 ms and anything the controller sends after that, answer text included, is lost until it is read. Hence the
# rules of `ask`: drain the queue before sending; while reading an answer read every waiting report back to back,
# pausing only when a read finds nothing; and treat a gap in the reading long enough to fill the queue as an error.
#
# A controller's answer is a serial line: a command sent while an earlier answer is still on its way is answered after
# it. So an exchange that did not end cleanly (an answer incomplete, a stall, an error) is followed by a wait until the
# controller has been quiet for `QUIET_WINDOW_NS` before the next command goes out.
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

"""
    PriorScientific.QUIET_WINDOW_NS

After an exchange that did not end cleanly, and before the first exchange after `open!`, [`ask`](@ref) reads and
discards until the controller has sent nothing but idle reports for this long (50 ms, on the link's clock), so that the
rest of an earlier answer, still on its way, is not taken for the answer to the next command.
"""
const QUIET_WINDOW_NS = Int64(50_000_000)

"""
    PriorScientific.STALL_NS

While an answer is incomplete, a gap of more than this (40 ms, on the link's clock) between the write and a read, or
between two reads, is an error: Linux's queue of input reports holds 63 and drops new reports when full, which a
controller sending one idle report per millisecond fills in about 63 ms, so text may have been lost.
"""
const STALL_NS = Int64(40_000_000)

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

"""
    PriorScientific.IncompleteAnswer(command, reason, lines, partial)

An answer to `command` did not complete. `reason` is `:timeout` (the answer was not complete by the deadline, or
what arrived after it is refused) or `:stall` (the reader was away longer than [`STALL_NS`](@ref) while the answer
was incomplete, so the kernel may have dropped text). `lines` holds the complete lines that had arrived and `partial`
the text of a line that had not ended.
"""
struct IncompleteAnswer <: Exception
    command::String
    reason::Symbol
    lines::Vector{String}
    partial::String
    detail::String
end

function Base.showerror(io::IO, e::IncompleteAnswer)
    shown = isempty(e.lines) ? "no complete line" : "lines " * repr(e.lines)
    isempty(e.partial) || (shown *= " and the partial line " * repr(e.partial))
    print(io, "IncompleteAnswer: ", e.detail, "; received ", shown)
end

# --- the seam --------------------------------------------------------------------------------------------------------
"""
    PriorScientific.PriorLink

The supertype of the ways to reach a Prior controller. A link holds a `ReentrantLock` in its `lock` field, held for the
whole of one exchange, a `clean` flag that records whether its last exchange ended cleanly, and implements `isopen`,
`link_send`, `link_receive`, `link_pause`, `link_clock_ns` and `max_payload`; [`ask`](@ref) is written against those.
[`HidLink`](@ref) is the only one so far.
"""
abstract type PriorLink end

"""
    PriorScientific.HidSys

The operating system as the HID link sees it: [`hid_nodes`](@ref), [`hid_open`](@ref), [`hid_lock`](@ref),
[`hid_set_feature`](@ref), [`hid_get_feature`](@ref), [`hid_write`](@ref), [`hid_read`](@ref), [`hid_close`](@ref), and
the pause and clock the link waits by, [`hid_pause`](@ref) and [`hid_clock_ns`](@ref). [`LinuxHidraw`](@ref) is the real
one; a test supplies a recording fake whose time is the pauses the link asks for. A handle is whatever `hid_open`
returns, passed back to the node methods; [`hid_handle_type`](@ref) names its type.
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
    PriorScientific.hid_lock(sys, handle) -> Bool

Take an exclusive advisory lock on the open node without waiting: `true` if this handle now holds it, `false` if
another handle, in this process or another, holds it. The lock goes with the handle, so it is freed when the handle is
closed or the process ends. Only the holder reads from or writes to the node.
"""
function hid_lock end

"""
    PriorScientific.hid_set_feature(sys, handle, report::Vector{UInt8})

Send `report`, the report number 0 followed by the feature report's bytes, to the open node. Throws unless the whole
report was transferred.
"""
function hid_set_feature end

"""
    PriorScientific.hid_get_feature(sys, handle, nbytes::Integer) -> Vector{UInt8}

Read the feature report of the open node: `nbytes` bytes, the first being the report number 0. Throws unless
`nbytes` were transferred.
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

Close the open node, which frees its lock.
"""
function hid_close end

"""
    PriorScientific.hid_pause(sys, seconds)

Wait `seconds`. The link waits only through this, so a fake can count the wait as time.
"""
function hid_pause end

"""
    PriorScientific.hid_clock_ns(sys) -> Int64

The clock the link's deadlines read, in nanoseconds, on the same time `hid_pause` advances.
"""
function hid_clock_ns end

"""
    PriorScientific.hid_handle_type(sys)

The type of the handles `hid_open` returns for `sys`, which a [`HidLink`](@ref) uses for its concrete `handle` field.
`Any` unless a seam says otherwise.
"""
hid_handle_type(::HidSys) = Any

for f in (:hid_nodes, :hid_open, :hid_lock, :hid_set_feature, :hid_get_feature, :hid_write, :hid_read, :hid_close,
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

const LOCK_EX = Cint(2)                        # sys/file.h
const LOCK_NB = Cint(4)

"""
    PriorScientific.LinuxHidraw(; sysfs = "/sys/class/hidraw", dev = "/dev", kernel = Sys.KERNEL)

The Linux `hidraw` interface, through libc `open`, `flock`, `ioctl`, `read`, `write` and `close`: the only code of
this module that calls libc. Nodes are found through `sysfs` and opened at `dev`. `kernel` is the operating system it
believes it runs on; anything but `:Linux` makes `hid_nodes` and `hid_open` throw that the HID link works only on
Linux. The account needs read-write access to the `hidraw` nodes of USB ID 10db:1234 (for example a udev rule);
without it `hid_open` throws a `SystemError` that says so.
"""
struct LinuxHidraw <: HidSys
    sysfs::String
    dev::String
    kernel::Symbol
end
LinuxHidraw(; sysfs::AbstractString = "/sys/class/hidraw", dev::AbstractString = "/dev", kernel::Symbol = Sys.KERNEL) =
    LinuxHidraw(String(sysfs), String(dev), kernel)

hid_handle_type(::LinuxHidraw) = Cint

function require_linux(sys::LinuxHidraw)
    sys.kernel === :Linux || error("the hidraw link works on Linux only; this is $(sys.kernel)")
    return nothing
end

# A negative return is the kernel's error, with `err` read before anything else could change it; a nonnegative one
# must be the number of bytes asked for.
function check_transfer(rc::Integer, wanted::Integer, what::AbstractString, err::Integer)
    rc < 0 && throw(SystemError(what, err))
    rc == wanted || error("$what transferred $rc bytes; expected $wanted")
    return nothing
end

"The hidraw nodes of USB ID 10db:1234 under `sys.sysfs`, in numeric order. Throws off Linux."
function hid_nodes(sys::LinuxHidraw)
    require_linux(sys)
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

const PERMISSION_HINT = "the account needs read-write access to the hidraw nodes of USB ID 10db:1234 " *
                        "(for example a udev rule)"

"`open(2)` of `path` read-write, non-blocking and close-on-exec."
function hid_open(sys::LinuxHidraw, path::AbstractString)
    require_linux(sys)
    flags = Cint(Base.Filesystem.JL_O_RDWR | Base.Filesystem.JL_O_NONBLOCK | Base.Filesystem.JL_O_CLOEXEC)
    fd = @ccall open(String(path)::Cstring, flags::Cint; 0::Cuint)::Cint
    err = Libc.errno()
    if fd < 0
        hint = err in (Libc.EACCES, Libc.EPERM) ? ": " * PERMISSION_HINT : ""
        throw(SystemError("open " * path * hint, err))
    end
    return fd
end

"`flock(2)` with `LOCK_EX | LOCK_NB`: `false` when another open file description holds the lock."
function hid_lock(::LinuxHidraw, fd::Cint)
    rc = @ccall flock(fd::Cint, (LOCK_EX | LOCK_NB)::Cint)::Cint
    err = Libc.errno()
    rc == 0 && return true
    err == Libc.EAGAIN && return false           # EWOULDBLOCK is EAGAIN on Linux
    throw(SystemError("flock on hidraw", err))
end

"`HIDIOCSFEATURE`: the whole report must be transferred."
function hid_set_feature(::LinuxHidraw, fd::Cint, report::Vector{UInt8})
    buf = copy(report)
    req = Culong(hidiocsfeature(length(buf)))
    rc = GC.@preserve buf @ccall ioctl(fd::Cint, req::Culong; pointer(buf)::Ptr{UInt8})::Cint
    err = Libc.errno()
    check_transfer(rc, length(buf), "ioctl HIDIOCSFEATURE($(length(buf)))", err)
end

"`HIDIOCGFEATURE`: `nbytes` must be transferred; byte 1 is the report number 0."
function hid_get_feature(::LinuxHidraw, fd::Cint, nbytes::Integer)
    buf = zeros(UInt8, nbytes)
    req = Culong(hidiocgfeature(nbytes))
    rc = GC.@preserve buf @ccall ioctl(fd::Cint, req::Culong; pointer(buf)::Ptr{UInt8})::Cint
    err = Libc.errno()
    check_transfer(rc, nbytes, "ioctl HIDIOCGFEATURE($nbytes)", err)
    return buf
end

"`write(2)` of one output report; a short write throws."
function hid_write(::LinuxHidraw, fd::Cint, report::Vector{UInt8})
    n = GC.@preserve report @ccall write(fd::Cint, pointer(report)::Ptr{UInt8}, length(report)::Csize_t)::Cssize_t
    err = Libc.errno()
    check_transfer(n, length(report), "write to hidraw", err)
end

"`read(2)` of one input report; `EAGAIN` is `nothing`."
function hid_read(::LinuxHidraw, fd::Cint)
    buf = zeros(UInt8, REPORT_BYTES)
    n = GC.@preserve buf @ccall read(fd::Cint, pointer(buf)::Ptr{UInt8}, REPORT_BYTES::Csize_t)::Cssize_t
    err = Libc.errno()
    if n < 0
        err == Libc.EAGAIN && return nothing
        throw(SystemError("read from hidraw", err))
    end
    return resize!(buf, n)
end

"`sleep`."
hid_pause(::LinuxHidraw, seconds::Real) = sleep(seconds)

"The monotonic clock, `time_ns`, as an `Int64`."
hid_clock_ns(::LinuxHidraw) = Int64(time_ns())

"`close(2)`, which also frees the node's lock."
function hid_close(::LinuxHidraw, fd::Cint)
    rc = @ccall close(fd::Cint)::Cint
    err = Libc.errno()
    rc < 0 && throw(SystemError("close hidraw", err))
    return nothing
end

# --- the HID link ----------------------------------------------------------------------------------------------------
"""
    PriorScientific.HidLink(; sys = LinuxHidraw(), timeout_s = 2.0)

A link to one Prior controller over its USB HID interface. Constructing it opens nothing; [`open!`](@ref) finds a
controller and [`close!`](@ref) releases it. `sys` is the [`HidSys`](@ref) it talks through; `timeout_s` is how long
[`ask`](@ref) waits for an answer after sending its command. The node it holds is locked against any other link or
process (`hid_lock`) until `close!`, or until its handle is closed some other way. Not exported.
"""
mutable struct HidLink{S<:HidSys,H} <: PriorLink
    sys::S
    timeout_s::Float64
    lock::ReentrantLock
    handle::Union{Nothing,H}       # `nothing` while closed
    node::String                   # the path of the node held
    kind::Symbol                   # `:proscan` or `:nanoscanz` while open, else `:none`
    clean::Bool                    # whether the last exchange ended cleanly; false from `open!` until one does
end

function check_timeout(timeout_s::Real)
    isfinite(timeout_s) && timeout_s > 0 || throw(ArgumentError("timeout_s must be positive and finite, got $timeout_s"))
    return Float64(timeout_s)
end

function HidLink(; sys::HidSys = LinuxHidraw(), timeout_s::Real = 2.0)
    return HidLink{typeof(sys),hid_handle_type(sys)}(sys, check_timeout(timeout_s), ReentrantLock(), nothing, "", :none,
                                                      false)
end

"Whether `link` holds a node."
Base.isopen(link::HidLink) = link.handle !== nothing

"""
    PriorScientific.max_payload(link) -> Int

The most text bytes, carriage return included, that one command to `link` may have.
"""
max_payload(::HidLink) = MAX_TEXT

"""
    PriorScientific.ANSWER_LINES

The commands whose answer has more than one line, and how many: a bare `?`, `STAGE`, `FOCUS`, `FILTER` or `SHUTTER`
answers through a line `END` (ProScan II manual 6.2 p.38, 6.3 p.45; NanoScanZ manual 6.2), `DATE` with two lines.
[`ask`](@ref) refuses any other `lines` for them: a multi-line answer read short leaves its other lines to arrive after
the next command, and every later answer is then one command late.
"""
const ANSWER_LINES = Dict{String,Union{Int,Symbol}}(
    "?" => :end, "STAGE" => :end, "FOCUS" => :end, "FILTER" => :end, "SHUTTER" => :end, "DATE" => 2)

# The text of a command as bytes, with its carriage return. Refused before anything is sent: a command that is not
# ASCII, holds a CR or LF (which would send a second command), is `SERIAL` (no code in this module asks a controller its
# serial number), is `VALUEDIS` (the NanoScanZ answers it with a stream of lines that has no end, which no exchange can
# frame), or does not fit one report.
function encode_command(link::PriorLink, command::AbstractString)
    isascii(command) || throw(ArgumentError("a Prior command is ASCII, got $(repr(command))"))
    any(c -> c == '\r' || c == '\n', command) &&
        throw(ArgumentError("a Prior command holds no carriage return or line feed, got $(repr(command))"))
    startswith(uppercase(strip(command)), "SERIAL") &&
        throw(ArgumentError("this module never asks a controller its serial number, got $(repr(command))"))
    startswith(uppercase(strip(command)), "VALUEDIS") &&
        throw(ArgumentError("VALUEDIS answers with lines that do not end, which an exchange cannot frame; " *
                            "read it on a terminal, got $(repr(command))"))
    payload = push!(Vector{UInt8}(codeunits(command)), CR)
    length(payload) <= max_payload(link) ||
        throw(ArgumentError("command $(repr(command)) is $(length(payload)) bytes with its carriage return; " *
                            "one report carries at most $(max_payload(link))"))
    return payload
end

"""
    PriorScientific.link_send(link, payload::Vector{UInt8})

Send `payload`, a command's bytes with their carriage return, as one output report: report number 0, line control,
count, text, zeros to 33 bytes.
"""
function link_send(link::HidLink, payload::Vector{UInt8})
    report = zeros(UInt8, OUTPUT_BYTES)
    report[2] = LINE_CONTROL
    report[3] = length(payload)
    copyto!(report, 4, payload, 1, length(payload))
    hid_write(link.sys, link.handle, report)
    return nothing
end

"""
    PriorScientific.link_pause(link, seconds)

Wait `seconds` on the link's clock.
"""
link_pause(link::HidLink, seconds::Real) = hid_pause(link.sys, seconds)

"""
    PriorScientific.link_clock_ns(link) -> Int64

The link's clock in nanoseconds; every deadline and window is measured on it.
"""
link_clock_ns(link::HidLink) = hid_clock_ns(link.sys)

"""
    PriorScientific.link_receive(link) -> Union{Nothing,Vector{UInt8}}

One input report's text: `nothing` when no report waits, an empty vector for an idle report (count 0), else the text.
The status byte is not interpreted. A report that is not 32 bytes, or claims more than 30 text bytes, throws.
"""
function link_receive(link::HidLink)
    report = hid_read(link.sys, link.handle)
    report === nothing && return nothing
    length(report) == REPORT_BYTES ||
        error("Prior input report of $(length(report)) bytes; expected $REPORT_BYTES")
    count = Int(report[2])
    count > MAX_TEXT && error("Prior input report claims $count text bytes; a report carries at most $MAX_TEXT")
    return report[3:2+count]
end

"""
    PriorScientific.link_discard!(link, deadline)

Read and throw away what is waiting, idle reports included, until a read finds nothing. Past `deadline` (the link's
clock, ns) it throws, so a node that never stops talking is an error and not a hang.
"""
function link_discard!(link::PriorLink, deadline::Int64)
    while link_receive(link) !== nothing
        link_clock_ns(link) < deadline || error("the controller never stopped sending before the command went out")
    end
    return nothing
end

"""
    PriorScientific.link_quiet!(link, deadline)

Read and throw away text until the controller has sent nothing but idle reports for [`QUIET_WINDOW_NS`](@ref). Past
`deadline` (the link's clock, ns) it throws.
"""
function link_quiet!(link::PriorLink, deadline::Int64)
    last_text = link_clock_ns(link)
    while true
        chunk = link_receive(link)
        now = link_clock_ns(link)
        chunk === nothing || isempty(chunk) || (last_text = now)
        now - last_text >= QUIET_WINDOW_NS && return nothing
        now < deadline || error("the controller never went quiet before the command went out")
        chunk === nothing && link_pause(link, EMPTY_READ_PAUSE_S)
    end
end

# --- the exchange ----------------------------------------------------------------------------------------------------
function incomplete(command, reason, done, partial, detail)
    return IncompleteAnswer(command, reason, copy(done), String(copy(partial)), detail)
end

"""
    PriorScientific.ask(link, command; lines = 1)

Send `command` to the controller and return its answer: a `String` for `lines = 1`, a `Vector{String}` of that many
lines for a larger number, or every line through the one that says `END` for `lines = :end` (as `?` answers). Ask for
every line the controller sends: `DATE` answers two. A line ends at a carriage return; line feeds are dropped. The
whole exchange runs under the link's lock:

  - Before the command goes out, text still on its way is dealt with. After a clean exchange (every expected line read,
    nothing thrown, and nothing left over in the last report) the link drains what is waiting. After any other ending,
    and at the first exchange after [`open!`](@ref), it reads and discards until the controller has sent only idle
    reports for [`QUIET_WINDOW_NS`](@ref), because an answer is a serial line and a command sent while an earlier answer
    is still on its way is answered after it. The first is essential: a controller streams idle reports and Linux
    drops new ones while its queue is full.
  - The command goes out with its carriage return, and the link is read until the lines are complete, every waiting
    report back to back and a pause only when a read finds nothing.
  - The deadline is `timeout_s` from the send and is checked after every read, before its text is accepted: nothing
    that arrives after it is returned. Past it, `ask` throws [`IncompleteAnswer`](@ref) naming the command and what had
    arrived.
  - While the answer is incomplete, a gap of more than [`STALL_NS`](@ref) between the write and a read, or between two
    reads, also throws [`IncompleteAnswer`](@ref) (`:stall`): the reader was away long enough for the kernel to have
    dropped text.
  - An answer `E,n` throws [`PriorError`](@ref).

A command whose text with its carriage return does not fit one 30-byte report, one that is not ASCII, one with a
carriage return or line feed in it, `SERIAL`, `VALUEDIS`, and a command in [`ANSWER_LINES`](@ref) asked with another
`lines` (`STAGE` with `lines = 1`, say) throw `ArgumentError` before anything is sent.

`[limitation]` An answer that starts after the next command has gone out cannot be told from that command's answer by
any drain or wait. Allow for it where an answer may come late (a move, a deadline shorter than the controller needs).
"""
function ask(link::PriorLink, command::AbstractString; lines::Union{Int,Symbol} = 1)
    (lines === :end || (lines isa Int && lines >= 1)) ||
        throw(ArgumentError("lines must be a positive integer or :end, got $(repr(lines))"))
    expected = get(ANSWER_LINES, uppercase(strip(command)), lines)
    expected == lines || throw(ArgumentError("$(repr(command)) answers " *
                                             (expected === :end ? "through a line END" : "$expected lines") *
                                             "; ask it with lines = $(repr(expected)), got $(repr(lines))"))
    payload = encode_command(link, command)
    command = String(command)
    lock(link.lock) do
        isopen(link) || error("the Prior link is closed; ask $(repr(command)) needs an open link")
        limit_ns = round(Int64, link.timeout_s * 1e9)
        was_clean = link.clean
        link.clean = false                            # stays false unless this exchange ends cleanly
        start = link_clock_ns(link)
        if was_clean
            link_discard!(link, start + limit_ns)
        else
            link_quiet!(link, start + limit_ns + 2 * QUIET_WINDOW_NS)
        end
        link_send(link, payload)
        sent = link_clock_ns(link)
        deadline = sent + limit_ns
        last = sent                                   # when the previous read, or the write, finished
        done = String[]
        partial = UInt8[]
        while true
            before = link_clock_ns(link)
            before - last > STALL_NS &&
                throw(incomplete(command, :stall, done, partial,
                                 "the reader stalled for $(round((before - last) / 1e6; digits = 1)) ms while " *
                                 "waiting for the answer to $(repr(command)); the kernel may have dropped answer text"))
            chunk = link_receive(link)
            last = link_clock_ns(link)
            last >= deadline &&
                throw(incomplete(command, :timeout, done, partial,
                                 "Prior controller gave no complete answer to $(repr(command)) within " *
                                 "$(link.timeout_s) s"))
            if chunk === nothing || isempty(chunk)
                # Pause only when nothing is waiting. After an idle report read the next at once: a pause there lets
                # the queue fill with idle reports, and the answer behind them is dropped.
                chunk === nothing && link_pause(link, EMPTY_READ_PAUSE_S)
                continue
            end
            for (i, byte) in enumerate(chunk)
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
                if complete
                    # Bytes left in this report after the last line mean the controller sent more than was asked for.
                    link.clean = all(==(LF), view(chunk, i+1:length(chunk)))
                    return lines == 1 ? done[1] : done
                end
            end
        end
    end
end

# --- finding a controller --------------------------------------------------------------------------------------------
# Open the node, take its lock, write the feature report (9600 baud, 8 data bits, 1 stop bit, no parity) and read it back;
# a read-back that differs from what was written, report number included, throws. Returns `nothing`, with the node
# closed and nothing written to it, when another link or process holds the lock. The node is closed again on any failure.
function open_configured(sys::HidSys, path::AbstractString)
    handle = hid_open(sys, path)
    locked = try
        hid_lock(sys, handle)
    catch
        close_quietly(sys, handle)
        rethrow()
    end
    if !locked
        hid_close(sys, handle)
        return nothing
    end
    try
        hid_set_feature(sys, handle, copy(FEATURE_9600_8N1))
        back = hid_get_feature(sys, handle, FEATURE_BYTES)
        back == FEATURE_9600_8N1 ||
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

# Cleanup on a path that succeeded: a close error is reported, as text, to the caller to place.
function close_reporting(sys::HidSys, handle)
    try
        hid_close(sys, handle)
    catch e
        e isa InterruptException && rethrow()
        return "close failed: " * error_text(e)
    end
    return ""
end

# A throwaway link on an open handle, to ask a node what it is before it belongs to anyone.
function probe_link(sys::S, timeout_s::Real, handle, path::AbstractString) where {S<:HidSys}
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
10db:1234 is opened and locked (`hid_lock`); a node another link or process holds is skipped, without anything being
written to it. The others are given their feature report and asked `?`; the first line of the answer
(`PROSCAN INFORMATION` or `PIEZO INFORMATION`) says which controller it is. A node that gives the requested first line
counts as a match even if the rest of its answer did not complete, so a complete match beside an incomplete one is an
ambiguity. Exactly one match, and a complete one, stays open and the other nodes are closed. Otherwise `open!` throws an
error that lists every node with the first line it gave or the error it raised, and which answers were incomplete; so
does a link that is already open, and a close that fails on a node it releases (after the others are closed). Any
failure closes what this call opened. The first exchange after `open!` waits for the controller to be quiet. Returns
`link`.
"""
function open!(link::HidLink, kind::Symbol)
    haskey(BANNERS, kind) || throw(ArgumentError("kind must be :proscan or :nanoscanz, got $(repr(kind))"))
    banner = BANNERS[kind]
    lock(link.lock) do
        isopen(link) && error("the Prior link is already open on $(link.node)")
        nodes = hid_nodes(link.sys)
        report = String[]
        named = String[]                           # nodes whose first line is the banner, complete or not
        close_errors = String[]
        chosen = nothing                           # (path, handle) of the first complete match, kept open
        try
            for node in nodes
                handle = nothing
                try
                    handle = open_configured(link.sys, node.path)
                    if handle === nothing
                        push!(report, "$(node.path): held by another link or process")
                        continue
                    end
                    first_line = ""
                    status = ""
                    try
                        answer = ask(probe_link(link.sys, link.timeout_s, handle, node.path), "?"; lines = :end)
                        first_line = strip(answer[1])
                    catch e
                        e isa IncompleteAnswer || rethrow()
                        isempty(e.lines) || (first_line = strip(e.lines[1]))
                        status = first_line == banner ? " (answer incomplete: $(e.reason))" :
                                 ": error: $(error_text(e))"
                        first_line == banner || (first_line = "")
                    end
                    if first_line == banner
                        push!(named, node.path)
                        if isempty(status) && chosen === nothing
                            chosen = (node.path, handle)
                            handle = nothing
                        end
                    end
                    push!(report, isempty(first_line) ? "$(node.path)$status" : "$(node.path): $first_line$status")
                catch e
                    e isa InterruptException && rethrow()
                    push!(report, "$(node.path): error: $(error_text(e))")
                finally
                    if handle !== nothing
                        problem = close_reporting(link.sys, handle)
                        isempty(problem) || push!(close_errors, "$(node.path): $problem")
                    end
                end
            end
            length(named) == 1 && chosen !== nothing ||
                error("expected one Prior $kind controller (first line $(repr(banner))), found " *
                      "$(length(named)) among $(length(nodes)) hidraw node(s) of USB ID 10db:1234" *
                      (isempty(named) || chosen !== nothing ? "" : " (none of them gave a complete answer)") *
                      join("\n  " .* report) * join("\n  " .* close_errors))
            isempty(close_errors) ||
                error("Prior $kind controller found, but a node released by the search did not close:" *
                      join("\n  " .* close_errors))
            link.handle = chosen[2]
            link.node = chosen[1]
            link.kind = kind
            link.clean = false
            chosen = nothing
        finally
            chosen === nothing || close_quietly(link.sys, chosen[2])
        end
    end
    return link
end

"""
    PriorScientific.close!(link::HidLink)

Close the node `link` holds, which frees its lock for another link or process to find. Closing a closed link does
nothing.
"""
function close!(link::HidLink)
    lock(link.lock) do
        link.handle === nothing && return nothing
        handle = link.handle
        link.handle = nothing
        link.node = ""
        link.kind = :none
        hid_close(link.sys, handle)
        return nothing
    end
end

"""
    PriorScientific.list_controllers(; sys = LinuxHidraw(), timeout_s = 2.0)

Show what is attached, for a person trying the link on an instrument. Opens each hidraw node of USB ID 10db:1234 in
turn and returns, per node, a named tuple `(path, usb_port, info, date, error)`: the node's path, its USB port, the
first line of the answer to `?` and the first line of the answer to `DATE` (which has two lines, both read). Each node
is closed before the next is opened. A node that fails gives the failure in `error` (and what it had answered before
failing); so does a close that fails, and a missing second `DATE` line. A node that another link or process holds is
not written to and says so in `error`. It never asks `SERIAL`. `timeout_s` is checked before any node is opened.
"""
function list_controllers(; sys::HidSys = LinuxHidraw(), timeout_s::Real = 2.0)
    check_timeout(timeout_s)
    rows = NamedTuple{(:path, :usb_port, :info, :date, :error),NTuple{5,String}}[]
    for node in hid_nodes(sys)
        info = date = failure = ""
        handle = nothing
        try
            handle = open_configured(sys, node.path)
            if handle === nothing
                failure = "held by another link or process"
            else
                link = probe_link(sys, timeout_s, handle, node.path)
                info = strip(ask(link, "?"; lines = :end)[1])
                try
                    date = strip(ask(link, "DATE"; lines = 2)[1])
                catch e
                    e isa IncompleteAnswer && !isempty(e.lines) && (date = strip(e.lines[1]))
                    rethrow()
                end
            end
        catch e
            e isa InterruptException && rethrow()
            failure = error_text(e)
        finally
            if handle !== nothing
                problem = close_reporting(sys, handle)
                isempty(problem) || (failure = isempty(failure) ? problem : failure * "; " * problem)
            end
        end
        push!(rows, (path = node.path, usb_port = node.usb_port, info = String(info), date = String(date),
                     error = String(failure)))
    end
    return rows
end
