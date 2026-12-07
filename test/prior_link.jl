# The Prior link against a recording fake of the operating system (`test/prior_fake.jl`, included from
# `runtests.jl`). The fake is a value the link holds (`sys = fake`), so no test opens a real node or reaches a
# controller. Nothing here depends on timing: answers are there when the command has been written (or after a counted
# number of empty reads), and the one wait that expires (silence) expires on any machine. Every test asserts the fake's
# `violations` are empty.
module PriorLinkTests

using MicroscopeControl, Test
using Main.PriorFake

const PS = MicroscopeControl.HardwareImplementations.PriorScientific

struct EmptySys <: PS.HidSys end

# A fake with the given nodes and a link opened on the first controller of `kind`.
function opened(kind::Symbol, nodes::FakeNode...; timeout_s = 2.0)
    fake = FakeHidraw(nodes...)
    link = PS.HidLink(; sys = fake, timeout_s)
    PS.open!(link, kind)
    return link, fake
end
opened(nodes::FakeNode...; kwargs...) = opened(:proscan, nodes...; kwargs...)

outputs(fake) = [r.bytes for r in reports(fake) if r.kind === :output]
quiet(fake) = violations(fake) == String[]

# The first line of the fake's `?` answer (the text is the shape of the manual's example, section 6.2).
const PROSCAN_FIRST = "PROSCAN INFORMATION"
OUTPUT_PAD(n) = zeros(UInt8, PS.OUTPUT_BYTES - n)

@testset "Prior link" begin
    @testset "ioctl request numbers match linux/hidraw.h" begin
        # `_IOC(_IOC_WRITE|_IOC_READ, 'H', nr, len)`, `_IOR('H', 1, int)` and `_IOR('H', 3, struct hidraw_devinfo)`,
        # worked out from the header and checked once against a C compiler's value of each macro.
        @test PS.hidiocsfeature(6) == 0xc0064806
        @test PS.hidiocgfeature(6) == 0xc0064807
        @test PS.ioc(2, 'H', 1, 4) == 0x80044801
        @test PS.ioc(2, 'H', 3, 8) == 0x80084803
    end

    @testset "output report bytes" begin
        link, fake = opened(proscan_node("/dev/hidraw0"))
        PS.ask(link, "VERSION")
        report = outputs(fake)[end]
        @test report == UInt8[0x00, 0x30, 0x08, codeunits("VERSION")..., 0x0d, OUTPUT_PAD(11)...]
        @test length(report) == 33
        # the probe's `?`: report number 0, line control 0x30, count 2, the text and its carriage return
        @test outputs(fake)[1] == UInt8[0x00, 0x30, 0x02, UInt8('?'), 0x0d, OUTPUT_PAD(5)...]
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "feature report first, and read back" begin
        link, fake = opened(proscan_node("/dev/hidraw0"))
        first_three = [(r.kind, r.bytes) for r in reports(fake)][1:3]
        @test first_three[1] == (:feature_set, UInt8[0x00, 0x80, 0x25, 0x00, 0x00, 0x03])
        @test first_three[2][1] === :feature_get
        @test first_three[3][1] === :output
        @test quiet(fake)
        PS.close!(link)

        bad = FakeHidraw(proscan_node("/dev/hidraw0"; readback = UInt8[0x00, 0x80, 0x25, 0x00, 0x00, 0x01]))
        err = try PS.open_configured(bad, "/dev/hidraw0"); nothing catch e; e end
        @test err isa ErrorException && occursin("read back", err.msg)
        @test isempty(open_paths(bad))
        @test isempty(outputs(bad))
        @test quiet(bad)

        # a read-back of the wrong length differs too
        short = FakeHidraw(proscan_node("/dev/hidraw0"; readback = UInt8[0x00, 0x80, 0x25]))
        @test_throws ErrorException PS.open_configured(short, "/dev/hidraw0")
        @test isempty(open_paths(short))
    end

    @testset "an answer split over reports, idle ones between, any status byte" begin
        for status in (0xf0, 0x00, 0x13)
            link, fake = opened(proscan_node("/dev/hidraw0"; chunk = 5, idle_between = 2, status))
            @test PS.ask(link, "DATE"; lines = 2) == ["Prior Scientific Instruments ProScan test controller",
                                                      "Version 0.0 compiled Jan  1 2000 00:00:00"]
            @test PS.ask(link, "VERSION") == "100"
            @test quiet(fake)
            PS.close!(link)
        end
        link, fake = opened(proscan_node("/dev/hidraw0"; chunk = 1))     # one byte per report
        @test PS.ask(link, "VERSION") == "100"
        @test quiet(fake)
        PS.close!(link)
        # idle reports waiting when the session starts (the kernel's buffer) are skipped
        link, fake = opened(proscan_node("/dev/hidraw0"; idle_backlog = 20))
        @test PS.ask(link, "VERSION") == "100"
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "? is read through END" begin
        link, fake = opened(proscan_node("/dev/hidraw0"; chunk = 7))
        answer = PS.ask(link, "?"; lines = :end)
        @test answer isa Vector{String}
        @test answer == Main.PriorFake.PROSCAN_INFO
        @test answer[1] == PROSCAN_FIRST && answer[end] == "END" && length(answer) == 13
        # not the first line, not a count of lines
        @test PS.ask(link, "DATE"; lines = 1) == "Prior Scientific Instruments ProScan test controller"
        @test PS.ask(link, "?"; lines = 3) == Main.PriorFake.PROSCAN_INFO[1:3]
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "lines end at a carriage return; a line feed is dropped" begin
        link, fake = opened(proscan_node("/dev/hidraw0"; eol = "\r\n", chunk = 3))
        answer = PS.ask(link, "?"; lines = :end)
        @test answer == Main.PriorFake.PROSCAN_INFO
        @test !any(l -> occursin('\n', l) || occursin('\r', l), answer)
        @test PS.ask(link, "VERSION") == "100"
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "stale input is discarded before a command" begin
        link, fake = opened(proscan_node("/dev/hidraw0"))
        push_input!(fake, "/dev/hidraw0", "STALE ANSWER\rMORE STALE\r"; chunk = 4, idle_between = 1)
        @test PS.ask(link, "VERSION") == "100"
        push_input!(fake, "/dev/hidraw0", "100\r")           # a stale line that would pass for the answer
        @test PS.ask(link, "DATE") == "Prior Scientific Instruments ProScan test controller"
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "an answer survives the idle stream and a full queue" begin
        # A controller sends an idle report every millisecond; the 63-report queue is full of them within 63 ms, and a
        # report that arrives while it is full is dropped. The fake models both (see its header).
        link, fake = opened(proscan_node("/dev/hidraw0"; chunk = 5, idle_between = 2))
        node = fake.nodes[1]
        for _ in 1:3
            advance!(fake, 200_000_000)
            @test PS.ask(link, "?"; lines = :end) == Main.PriorFake.PROSCAN_INFO     # about 200 report slots long
            advance!(fake, 200_000_000)
            @test PS.ask(link, "VERSION") == "100"
        end
        @test node.dropped_text == 0
        @test fake.pauses > 0 && fake.pauses_after_idle == 0     # never a pause straight after an idle report
        @test quiet(fake)
        PS.close!(link)

        # a controller that answers a ?-sized text in one-byte reports through the same stream
        link, fake = opened(proscan_node("/dev/hidraw0"; chunk = 1, latency_ns = 30_000_000))
        advance!(fake, 100_000_000)
        @test PS.ask(link, "?"; lines = :end) == Main.PriorFake.PROSCAN_INFO
        @test fake.nodes[1].dropped_text == 0 && fake.pauses_after_idle == 0
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "the fake's queue holds 63 reports and drops new ones" begin
        fake = FakeHidraw(proscan_node("/dev/hidraw0"))
        h = PS.hid_open(fake, "/dev/hidraw0")
        advance!(fake, 50_000_000)
        @test PS.hid_read(fake, h) === nothing                   # no idle reports before the feature report
        PS.hid_set_feature(fake, h, copy(PS.FEATURE_9600_8N1))
        advance!(fake, 5_500_000)
        n = 0
        while PS.hid_read(fake, h) !== nothing
            n += 1
        end
        @test n == 5                                             # one report per millisecond afterwards
        advance!(fake, 100_000_000)
        PS.hid_write(fake, h, UInt8[0, 0x30, 8, codeunits("VERSION\r")..., zeros(UInt8, 22)...])
        advance!(fake, 20_000_000)
        n = 0
        while PS.hid_read(fake, h) !== nothing
            n += 1
        end
        @test 63 <= n <= 64
        @test fake.nodes[1].dropped_text > 0                     # the answer found the queue full
        @test quiet(fake)
    end

    @testset "silence runs out the deadline, counted from the send, in the seam's time" begin
        link, fake = opened(proscan_node("/dev/hidraw0"))        # timeout_s = 2.0
        fake.nodes[1].model.silent = true
        t0 = fake_time(fake)
        err = try PS.ask(link, "VERSION"); nothing catch e; e end
        elapsed = fake_time(fake) - t0
        @test err isa ErrorException && occursin("within 2.0 s", err.msg)
        @test 2_000_000_000 <= elapsed <= 2_020_000_000
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "the NanoScanZ model answers as the controller was seen to" begin
        link, fake = opened(:nanoscanz, nanoscanz_node("/dev/hidraw0"))
        for command in ("COMP", "P", "VERSION", "RES,Z")
            err = try PS.ask(link, command); nothing catch e; e end
            @test err isa PS.PriorError && err.code == 5
        end
        @test PS.ask(link, "\$") == "0"
        @test PS.ask(link, "PZ") == "0"
        focus = PS.ask(link, "FOCUS"; lines = :end)
        @test length(focus) == 4 && focus[end] == "END"
        @test PS.ask(link, "?"; lines = :end)[1] == "PIEZO INFORMATION"
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "E,n throws PriorError named from the manual's table" begin
        link, fake = opened(proscan_node("/dev/hidraw0"))
        err = try PS.ask(link, "BOGUS"); nothing catch e; e end
        @test err isa PS.PriorError
        @test (err.command, err.code, err.name) == ("BOGUS", 5, "COMMAND NOT FOUND")
        @test occursin("COMMAND NOT FOUND", sprint(showerror, err)) && occursin("BOGUS", sprint(showerror, err))
        for (code, name) in ((1, "NO STAGE"), (8, "VALUE OUT OF RANGE"), (21, "INVALID CHECKSUM"), (60, "ENCODER ERROR"),
                             (61, "ENCODER RUN OFF"), (99, "unknown error code 99"))
            fake.nodes[1].model.errors["VERSION"] = code
            err = try PS.ask(link, "VERSION"); nothing catch e; e end
            @test err isa PS.PriorError && (err.code, err.name) == (code, name)
        end
        # `?` answered with an error has no END; the error is not waited out
        fake.nodes[1].model.errors["?"] = 3
        @test_throws PS.PriorError PS.ask(link, "?"; lines = :end)
        # and an error does not leave the link out of step
        delete!(fake.nodes[1].model.errors, "VERSION")
        @test PS.ask(link, "VERSION") == "100"
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "silence throws, naming the command and what arrived" begin
        link, fake = opened(proscan_node("/dev/hidraw0"); timeout_s = 0.05)
        fake.nodes[1].model.silent = true
        err = try PS.ask(link, "VERSION"); nothing catch e; e end
        @test err isa ErrorException && !(err isa PS.PriorError)
        @test occursin("\"VERSION\"", err.msg) && occursin("no complete line", err.msg)
        fake.nodes[1].model.silent = false
        fake.nodes[1].model.replies["VERSION"] = "10\rpart"
        err = try PS.ask(link, "VERSION"; lines = 2); nothing catch e; e end
        @test err isa ErrorException
        @test occursin("\"VERSION\"", err.msg) && occursin("\"10\"", err.msg) && occursin("part", err.msg)
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "a wait for an answer yields to other tasks" begin
        link, fake = opened(proscan_node("/dev/hidraw0"; latency_ns = 4_000_000))
        ran = Ref(false)
        t = @async (ran[] = true)
        @test PS.ask(link, "VERSION") == "100"
        @test ran[]
        @test fake.pauses >= 1                      # the wait went through the seam
        wait(t)
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "an exchange holds the link's lock from the send to the last line" begin
        link, fake = opened(proscan_node("/dev/hidraw0"; latency_ns = 3_000_000))
        tasks = [@async(try
                            c == "DATE" ? PS.ask(link, "DATE"; lines = 2) : PS.ask(link, c)
                        catch e
                            e
                        end) for c in ("VERSION", "DATE", "BOGUS", "VERSION", "DATE", "BOGUS")]
        results = fetch.(tasks)
        @test results[1] == results[4] == "100"
        @test results[2] == results[5] == ["Prior Scientific Instruments ProScan test controller",
                                           "Version 0.0 compiled Jan  1 2000 00:00:00"]
        @test results[3] isa PS.PriorError && results[6] isa PS.PriorError
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "a command too long for one report throws before any write" begin
        link, fake = opened(proscan_node("/dev/hidraw0"))
        before = (length(outputs(fake)), length(commands(fake)))
        @test_throws ArgumentError PS.ask(link, "X"^30)            # 31 bytes with its carriage return
        @test_throws ArgumentError PS.ask(link, "X"^200)
        @test (length(outputs(fake)), length(commands(fake))) == before
        @test_throws PS.PriorError PS.ask(link, "X"^29)            # 30 bytes: sent whole, and refused by the controller
        @test commands(fake)[end] == ("/dev/hidraw0", "X"^29)
        @test outputs(fake)[end][3] == 30
        # what a command may hold
        @test_throws ArgumentError PS.ask(link, "café")
        @test_throws ArgumentError PS.ask(link, "A\rB")
        @test_throws ArgumentError PS.ask(link, "A\nB")
        @test_throws ArgumentError PS.ask(link, "DATE"; lines = 0)
        @test_throws ArgumentError PS.ask(link, "DATE"; lines = :all)
        @test length(commands(fake)) == before[2] + 1
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "an input report claiming more than 30 text bytes throws" begin
        link, fake = opened(proscan_node("/dev/hidraw0"))
        bad = UInt8[0xf0, 31, zeros(UInt8, 30)...]
        fake.nodes[1].model.raw_reports = [bad]
        err = try PS.ask(link, "VERSION"); nothing catch e; e end
        @test err isa ErrorException && occursin("31", err.msg)
        # a report of the wrong length is refused too
        fake.nodes[1].model.raw_reports = [UInt8[0xf0, 2, 0x31, 0x0d]]
        err = try PS.ask(link, "VERSION"); nothing catch e; e end
        @test err isa ErrorException && occursin("4 bytes", err.msg)
        # count 30 is the largest, and a count-0 report is idle even with text bytes behind it
        full = UInt8[0xf0, 30, codeunits("12345678901234567890123456789\r")...]
        fake.nodes[1].model.raw_reports = [UInt8[0xf0, 0, fill(UInt8('x'), 30)...], full]
        @test PS.ask(link, "VERSION") == "12345678901234567890123456789"
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "each kind is found among two nodes" begin
        for nodes in ((proscan_node("/dev/hidraw0"), nanoscanz_node("/dev/hidraw1")),
                      (nanoscanz_node("/dev/hidraw0"), proscan_node("/dev/hidraw1")))
            for (kind, banner) in ((:proscan, "PROSCAN INFORMATION"), (:nanoscanz, "PIEZO INFORMATION"))
                fake = FakeHidraw(nodes...)
                link = PS.HidLink(; sys = fake)
                @test PS.open!(link, kind) === link
                want = only(n.path for n in nodes if n.model.kind === kind)
                @test link.node == want && link.kind === kind && isopen(link)
                @test open_paths(fake) == [want]
                @test PS.ask(link, "?"; lines = :end)[1] == banner
                # only `?` was asked of each node to find it, and each answer was read through its END
                @test all(c -> c[2] == "?", commands(fake)[1:2])
                @test all(n -> isempty(n.queue), fake.nodes)
                @test !any(c -> startswith(c[2], "SERIAL"), commands(fake))
                @test quiet(fake)
                PS.close!(link)
                @test open_paths(fake) == String[] && isempty(PS.HELD)
            end
        end
    end

    @testset "a node held by another link is skipped" begin
        fake = FakeHidraw(proscan_node("/dev/hidraw0"))
        a = PS.HidLink(; sys = fake)
        b = PS.HidLink(; sys = fake)
        c = PS.HidLink(; sys = fake)
        PS.open!(a, :proscan)
        # a second controller of the same kind appears; the first is held, so `b` finds only the new one
        push!(fake.nodes, proscan_node("/dev/hidraw1"))
        PS.open!(b, :proscan)
        @test (a.node, b.node) == ("/dev/hidraw0", "/dev/hidraw1")
        err = try PS.open!(c, :proscan); nothing catch e; e end
        @test err isa ErrorException && occursin("held by a link in this process", err.msg)
        @test !isopen(c)
        @test open_paths(fake) == ["/dev/hidraw0", "/dev/hidraw1"]
        # the held node of one fake does not hide the same path on another
        other = FakeHidraw(proscan_node("/dev/hidraw0"))
        d = PS.HidLink(; sys = other)
        @test PS.open!(d, :proscan).node == "/dev/hidraw0"
        # a second open! on an open link is an error, and leaves it open
        @test_throws ErrorException PS.open!(a, :proscan)
        @test isopen(a) && a.node == "/dev/hidraw0"
        @test quiet(fake) && quiet(other)
        foreach(PS.close!, (a, b, c, d))
        @test isempty(PS.HELD)
    end

    @testset "none or two matches throw, listing every node, and close every node opened" begin
        # two of a kind
        fake = FakeHidraw(proscan_node("/dev/hidraw0"), proscan_node("/dev/hidraw1"), nanoscanz_node("/dev/hidraw2"))
        link = PS.HidLink(; sys = fake)
        err = try PS.open!(link, :proscan); nothing catch e; e end
        @test err isa ErrorException
        @test occursin("found 2", err.msg)
        for path in ("/dev/hidraw0", "/dev/hidraw1", "/dev/hidraw2")
            @test occursin(path, err.msg)
        end
        @test occursin("PIEZO INFORMATION", err.msg) && occursin("PROSCAN INFORMATION", err.msg)
        @test !isopen(link) && open_paths(fake) == String[] && isempty(PS.HELD)
        @test quiet(fake)

        # none of the kind
        fake = FakeHidraw(nanoscanz_node("/dev/hidraw0"))
        link = PS.HidLink(; sys = fake)
        err = try PS.open!(link, :proscan); nothing catch e; e end
        @test err isa ErrorException && occursin("found 0", err.msg) && occursin("PIEZO INFORMATION", err.msg)
        @test open_paths(fake) == String[] && !isopen(link)

        # no nodes at all
        link = PS.HidLink(; sys = FakeHidraw(FakeNode[]))
        err = try PS.open!(link, :nanoscanz); nothing catch e; e end
        @test err isa ErrorException && occursin("found 0 among 0", err.msg)

        # nodes that fail are listed with what they raised, and do not stop a match elsewhere
        fake = FakeHidraw(silent_node("/dev/hidraw0"), proscan_node("/dev/hidraw1"; open_errno = Libc.EACCES),
                          nanoscanz_node("/dev/hidraw2"))
        link = PS.HidLink(; sys = fake, timeout_s = 0.05)
        err = try PS.open!(link, :proscan); nothing catch e; e end
        @test err isa ErrorException && occursin("found 0", err.msg)
        @test occursin("/dev/hidraw0: error:", err.msg) && occursin("\"?\"", err.msg)
        @test occursin("/dev/hidraw1: error:", err.msg) && occursin("hidraw1", err.msg)
        @test occursin("/dev/hidraw2: PIEZO INFORMATION", err.msg)
        @test open_paths(fake) == String[] && isempty(PS.HELD)
        @test quiet(fake)

        fake = FakeHidraw(silent_node("/dev/hidraw0"), proscan_node("/dev/hidraw1"))
        link = PS.HidLink(; sys = fake, timeout_s = 0.05)
        PS.open!(link, :proscan)
        @test link.node == "/dev/hidraw1" && open_paths(fake) == ["/dev/hidraw1"]
        @test quiet(fake)
        PS.close!(link)

        # a node whose feature report cannot be read back is a listed failure too
        fake = FakeHidraw(proscan_node("/dev/hidraw0"; readback = zeros(UInt8, 6)))
        link = PS.HidLink(; sys = fake)
        err = try PS.open!(link, :proscan); nothing catch e; e end
        @test err isa ErrorException && occursin("read back", err.msg)
        @test open_paths(fake) == String[]

        @test_throws ArgumentError PS.open!(PS.HidLink(; sys = fake), :stage)
    end

    @testset "close! closes and releases the node" begin
        fake = FakeHidraw(proscan_node("/dev/hidraw0"))
        a = PS.HidLink(; sys = fake)
        PS.open!(a, :proscan)
        @test open_paths(fake) == ["/dev/hidraw0"]
        @test PS.close!(a) === nothing
        @test !isopen(a) && a.node == "" && a.kind === :none
        @test open_paths(fake) == String[] && isempty(PS.HELD)
        # a new link finds it
        b = PS.HidLink(; sys = fake)
        PS.open!(b, :proscan)
        @test b.node == "/dev/hidraw0"
        # closing a closed link does nothing, and does not close the node another link holds
        PS.close!(a)
        PS.close!(a)
        @test open_paths(fake) == ["/dev/hidraw0"]
        @test_throws ErrorException PS.ask(a, "VERSION")
        PS.close!(b)
        PS.close!(b)
        @test quiet(fake) && isempty(PS.HELD)
    end

    @testset "list_controllers closes every node" begin
        fake = FakeHidraw(proscan_node("/dev/hidraw0"; usb_port = "port-a"), nanoscanz_node("/dev/hidraw1"; usb_port = "port-b"),
                          silent_node("/dev/hidraw2"; usb_port = "port-c"),
                          proscan_node("/dev/hidraw3"; open_errno = Libc.EACCES, usb_port = "port-d"))
        rows = PS.list_controllers(; sys = fake, timeout_s = 0.05)
        @test [r.path for r in rows] == ["/dev/hidraw0", "/dev/hidraw1", "/dev/hidraw2", "/dev/hidraw3"]
        @test [r.usb_port for r in rows] == ["port-a", "port-b", "port-c", "port-d"]
        @test rows[1].info == "PROSCAN INFORMATION" && rows[1].date == "Prior Scientific Instruments ProScan test controller"
        @test rows[2].info == "PIEZO INFORMATION" && rows[2].date == "Prior Scientific Instruments Piezo test controller"
        @test rows[1].error == "" && rows[2].error == ""
        @test rows[3].info == "" && occursin("\"?\"", rows[3].error)
        @test rows[4].info == "" && rows[4].error != ""
        @test open_paths(fake) == String[]
        @test fake.max_open == 1                                  # each node closed before the next opens
        asked = [c[2] for c in commands(fake)]
        @test sort(unique(asked)) == ["?", "DATE"]
        @test !any(startswith("SERIAL"), asked)
        @test quiet(fake) && isempty(PS.HELD)

        # a node a link holds is not opened
        fake2 = FakeHidraw(proscan_node("/dev/hidraw0"))
        a = PS.HidLink(; sys = fake2)
        PS.open!(a, :proscan)
        before = length(commands(fake2))
        rows = PS.list_controllers(; sys = fake2)
        @test rows[1].error == "held by a link in this process" && rows[1].info == ""
        @test length(commands(fake2)) == before
        PS.close!(a)
        @test quiet(fake2)
    end

    @testset "a link built wrong or used closed says so" begin
        @test_throws ArgumentError PS.HidLink(; timeout_s = 0)
        @test_throws ArgumentError PS.HidLink(; timeout_s = NaN)
        @test_throws ArgumentError PS.HidLink(; timeout_s = Inf)
        link = PS.HidLink(; sys = FakeHidraw(FakeNode[]))
        @test !isopen(link) && link.timeout_s == 2.0
        err = try PS.ask(link, "VERSION"); nothing catch e; e end
        @test err isa ErrorException && occursin("closed", err.msg)
        # the default seam is the Linux one, built without touching the system
        @test PS.HidLink().sys isa PS.LinuxHidraw
        # a seam that implements nothing says which method is missing
        err = try PS.hid_nodes(EmptySys()); nothing catch e; e end
        @test err isa ErrorException && occursin("hid_nodes not implemented for", err.msg)
    end

    @testset "the fake flags what a correct driver never does" begin
        fake = FakeHidraw(proscan_node("/dev/hidraw0"))
        h = PS.hid_open(fake, "/dev/hidraw0")
        report = UInt8[0, 0x30, 2, UInt8('?'), 0x0d, zeros(UInt8, 28)...]
        @test_throws SystemError PS.hid_write(fake, h, report)               # before the feature report
        PS.hid_set_feature(fake, h, UInt8[0, 0x80, 0x25, 0, 0, 0x01])        # not 8N1
        PS.hid_set_feature(fake, h, UInt8[0, 0x80, 0x25, 0, 0, 0x03])
        PS.hid_write(fake, h, UInt8[0, 0x30, 2, UInt8('?'), 0x0d])           # wrong length
        PS.hid_write(fake, h, UInt8[0xff; report[2:end]])                    # report number
        PS.hid_write(fake, h, UInt8[0; 0x31; report[3:end]])                 # line control
        PS.hid_write(fake, h, UInt8[0, 0x30, 3, UInt8('?'), 0x0d, 0x00, zeros(UInt8, 27)...])   # text not CR-terminated
        PS.hid_write(fake, h, UInt8[0, 0x30, 2, UInt8('?'), 0x0d, 0x01, zeros(UInt8, 27)...])   # padding
        PS.hid_write(fake, h, UInt8[0, 0x30, 0, zeros(UInt8, 30)...])        # count 0
        PS.hid_write(fake, h, UInt8[0, 0x30, 7, codeunits("SERIAL\r")..., zeros(UInt8, 23)...])
        @test PS.hid_open(fake, "/dev/hidraw0") isa Int                       # opened twice at once
        PS.hid_close(fake, h)
        @test_throws SystemError PS.hid_write(fake, h, report)               # closed
        @test_throws SystemError PS.hid_close(fake, h)
        v = violations(fake)
        for part in ("before the feature report", "expected 9600 baud 8N1", "length 5", "report number 255",
                     "line control 49", "not one CR-terminated command", "padding after the text", "count 0",
                     "SERIAL sent", "already open", "not open")
            @test any(contains(part), v)
        end
    end

    @testset "LinuxHidraw: nodes found through sysfs" begin
        if Sys.islinux()
            mktempdir() do root
                sysfs = joinpath(root, "class", "hidraw")
                mkpath(sysfs)
                function add_node(n, hiddev)
                    dir = joinpath(root, "devices", "usbport-$n", "usbport-$n:1.0", hiddev, "hidraw", "hidraw$n")
                    mkpath(dir)
                    symlink("../..", joinpath(dir, "device"))               # the HID device above the hidraw directory
                    symlink(relpath(dir, sysfs), joinpath(sysfs, "hidraw$n"))
                end
                add_node(10, "0003:10DB:1234.0002")
                add_node(2, "0003:10db:1234.0001")                          # case of the ID does not matter
                add_node(3, "0003:046D:C52B.0003")                          # another device
                mkpath(joinpath(sysfs, "notanode"))
                nodes = PS.hid_nodes(PS.LinuxHidraw(; sysfs, dev = "/devfake"))
                @test [n.path for n in nodes] == ["/devfake/hidraw2", "/devfake/hidraw10"]    # numeric order
                @test [n.usb_port for n in nodes] == ["usbport-2", "usbport-10"]
            end
            @test PS.hid_nodes(PS.LinuxHidraw(; sysfs = "/no/such/sysfs")) == PS.HidNode[]
        end
    end

    @testset "LinuxHidraw: libc calls on files and pipes" begin
        if Sys.islinux()
            sys = PS.LinuxHidraw()
            err = try PS.hid_open(sys, "/no/such/hidraw"); nothing catch e; e end
            @test err isa SystemError && err.errnum == Libc.ENOENT
            # a file the account cannot open names the udev rule (skipped for an account that can open anything)
            mktempdir() do dir
                path = joinpath(dir, "node")
                write(path, "")
                chmod(path, 0o000)
                try
                    fd = PS.hid_open(sys, path)
                    PS.hid_close(sys, fd)
                catch e
                    @test e isa SystemError && e.errnum == Libc.EACCES && occursin("udev rule", e.prefix)
                end
            end
            # a non-blocking pipe stands in for a node: an empty read is `nothing`, a report is what read(2) gave
            fds = Cint[0, 0]
            rc = @ccall pipe2(fds::Ptr{Cint}, Base.Filesystem.JL_O_NONBLOCK::Cint)::Cint
            @test rc == 0
            rfd, wfd = fds
            @test PS.hid_read(sys, rfd) === nothing
            PS.hid_write(sys, wfd, UInt8[1:33;])
            @test PS.hid_read(sys, rfd) == UInt8[1:32;]
            @test PS.hid_read(sys, rfd) == UInt8[33]
            @test PS.hid_read(sys, rfd) === nothing
            # the controller's own requests are refused by a pipe, and the errno is the kernel's
            err = try PS.hid_set_feature(sys, rfd, copy(PS.FEATURE_9600_8N1)); nothing catch e; e end
            @test err isa SystemError && err.errnum == Libc.ENOTTY
            err = try PS.hid_get_feature(sys, rfd, 6); nothing catch e; e end
            @test err isa SystemError && err.errnum == Libc.ENOTTY
            PS.hid_close(sys, wfd)
            PS.hid_close(sys, rfd)
            err = try PS.hid_read(sys, rfd); nothing catch e; e end
            @test err isa SystemError && err.errnum == Libc.EBADF
            err = try PS.hid_write(sys, rfd, UInt8[1]); nothing catch e; e end
            @test err isa SystemError && err.errnum == Libc.EBADF
            err = try PS.hid_close(sys, rfd); nothing catch e; e end
            @test err isa SystemError && err.errnum == Libc.EBADF
        end
    end

    @test isempty(PS.HELD)
end

end # module PriorLinkTests
