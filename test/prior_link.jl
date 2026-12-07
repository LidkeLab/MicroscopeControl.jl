# The Prior link against a recording fake of the operating system (`test/prior_fake.jl`, included from
# `runtests.jl`). The fake is a value the link holds (`sys = fake`), so no test opens a real node or reaches a
# controller. Nothing here reads a real clock: the fake's time is the pauses the link asks for, so a deadline passes
# the same way on any machine, and the fake throws `BudgetExceeded` if a link reads or pauses without end, so a
# regression that removes a deadline fails a test instead of hanging the suite. Every test asserts the fake's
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

# `opened`, and one exchange done, so the link's next exchange is the one after a clean one.
function warm(nodes::FakeNode...; kwargs...)
    link, fake = opened(nodes...; kwargs...)
    @assert PS.ask(link, "VERSION") == "100"
    return link, fake
end

outputs(fake) = [r.bytes for r in reports(fake) if r.kind === :output]
quiet(fake) = violations(fake) == String[]
caught(f) = try f(); nothing catch e; e end
text(e) = sprint(showerror, e)

# The first line of the fake's `?` answer (the text is the shape of the manual's example, section 6.2).
const PROSCAN_FIRST = "PROSCAN INFORMATION"
const DATE_FIRST = "Prior Scientific Instruments ProScan test controller"
const DATE_SECOND = "Version 0.0 compiled Jan  1 2000 00:00:00"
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

    @testset "feature report first, locked, and read back whole" begin
        link, fake = opened(proscan_node("/dev/hidraw0"))
        first_three = [(r.kind, r.bytes) for r in reports(fake) if r.kind !== :input][1:3]
        @test first_three[1] == (:feature_set, UInt8[0x00, 0x80, 0x25, 0x00, 0x00, 0x03])
        @test first_three[2][1] === :feature_get
        @test first_three[3][1] === :output
        @test quiet(fake)
        PS.close!(link)

        for back in (UInt8[0x00, 0x80, 0x25, 0x00, 0x00, 0x01],      # different settings
                     UInt8[0xff, 0x80, 0x25, 0x00, 0x00, 0x03],      # the report number differs
                     UInt8[0x00, 0x80, 0x25])                        # the wrong length
            bad = FakeHidraw(proscan_node("/dev/hidraw0"; readback = back))
            err = caught(() -> PS.open_configured(bad, "/dev/hidraw0"))
            @test err isa ErrorException && occursin("read back", err.msg)
            @test isempty(open_paths(bad)) && isempty(outputs(bad)) && quiet(bad)
        end
    end

    @testset "a feature transfer must be the whole report, and errno is the one the call set" begin
        @test PS.check_transfer(6, 6, "ioctl", 0) === nothing
        err = caught(() -> PS.check_transfer(5, 6, "ioctl HIDIOCSFEATURE(6)", 0))
        @test err isa ErrorException && occursin("transferred 5 bytes; expected 6", err.msg)
        err = caught(() -> PS.check_transfer(7, 6, "ioctl HIDIOCGFEATURE(6)", 0))
        @test err isa ErrorException && occursin("transferred 7", err.msg)
        err = caught(() -> PS.check_transfer(-1, 6, "ioctl", Libc.EIO))
        @test err isa SystemError && err.errnum == Libc.EIO
    end

    @testset "an answer split over reports, idle ones between, any status byte" begin
        for status in (0xf0, 0x00, 0x13)
            link, fake = opened(proscan_node("/dev/hidraw0"; chunk = 5, idle_between = 2, status))
            @test PS.ask(link, "DATE"; lines = 2) == [DATE_FIRST, DATE_SECOND]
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
        @test PS.ask(link, "VERSION"; lines = 1) == "100"
        @test PS.ask(link, "DATE"; lines = 2) == [DATE_FIRST, DATE_SECOND]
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
        link, fake = warm(proscan_node("/dev/hidraw0"))                # the next exchange drains
        push_input!(fake, "/dev/hidraw0", "STALE ANSWER\rMORE STALE\r"; chunk = 4, idle_between = 1)
        @test PS.ask(link, "VERSION") == "100"
        push_input!(fake, "/dev/hidraw0", "100\r")           # a stale line that would pass for the answer
        @test PS.ask(link, "DATE"; lines = 2) == [DATE_FIRST, DATE_SECOND]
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
        @test PS.hid_lock(fake, h)
        advance!(fake, 50_000_000)
        @test PS.hid_read(fake, h) === nothing                   # no idle reports before the feature report
        PS.hid_set_feature(fake, h, copy(PS.FEATURE_9600_8N1))
        advance!(fake, 5_500_000)
        @test drain!(fake, h) == 5                               # one report per millisecond afterwards
        advance!(fake, 100_000_000)
        PS.hid_write(fake, h, UInt8[0, 0x30, 8, codeunits("VERSION\r")..., zeros(UInt8, 22)...])
        advance!(fake, 20_000_000)
        @test 63 <= drain!(fake, h) <= 64
        @test fake.nodes[1].dropped_text > 0                     # the answer found the queue full
        @test quiet(fake)
    end

    @testset "answers queue as a serial line's do: a late answer is not the next command's" begin
        link, fake = opened(proscan_node("/dev/hidraw0"); timeout_s = 0.05)
        model = fake.nodes[1].model
        model.latency_ns = 80_000_000                            # VERSION is answered after the deadline
        err = caught(() -> PS.ask(link, "VERSION"))
        @test err isa PS.IncompleteAnswer && err.reason === :timeout
        model.latency_ns = 1_000_000
        @test PS.ask(link, "DATE"; lines = 2) == [DATE_FIRST, DATE_SECOND]
        @test PS.ask(link, "VERSION") == "100"
        @test quiet(fake)
        PS.close!(link)

        # a two-line answer read for one line (from a command not in ANSWER_LINES) leaves its second line in the
        # report; VERSION is not answered with it
        link, fake = warm(proscan_node("/dev/hidraw0"; replies = Dict("TWOLINES" => DATE_FIRST * "\r" * DATE_SECOND * "\r")))
        @test PS.ask(link, "TWOLINES") == DATE_FIRST
        @test !link.clean
        @test PS.ask(link, "VERSION") == "100"
        @test PS.ask(link, "VERSION") == "100"
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "the quiet wait follows only an exchange that did not end cleanly" begin
        link, fake = opened(proscan_node("/dev/hidraw0"))
        # the first exchange after open! waits
        p0, t0 = fake.pauses, fake_time(fake)
        @test PS.ask(link, "VERSION") == "100"
        @test fake.pauses - p0 >= 20 && fake_time(fake) - t0 >= PS.QUIET_WINDOW_NS
        @test link.clean
        # a clean one is followed by a drain only
        p0, t0 = fake.pauses, fake_time(fake)
        @test PS.ask(link, "VERSION") == "100"
        @test fake.pauses - p0 <= 3 && fake_time(fake) - t0 < PS.QUIET_WINDOW_NS
        # an error answer, a silent controller and a stall each end an exchange unclean
        @test_throws PS.PriorError PS.ask(link, "BOGUS")
        @test !link.clean
        p0, t0 = fake.pauses, fake_time(fake)
        @test PS.ask(link, "VERSION") == "100"
        @test fake.pauses - p0 >= 20 && fake_time(fake) - t0 >= PS.QUIET_WINDOW_NS
        link.timeout_s = 0.05
        fake.nodes[1].model.silent = true
        @test caught(() -> PS.ask(link, "VERSION")) isa PS.IncompleteAnswer
        @test !link.clean
        fake.nodes[1].model.silent = false
        p0 = fake.pauses
        @test PS.ask(link, "VERSION") == "100"
        @test fake.pauses - p0 >= 20
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "a reader that was away while an answer was incomplete throws" begin
        link, fake = warm(proscan_node("/dev/hidraw0"; latency_ns = 5_000_000))
        t = @async advance!(fake, 100_000_000)                  # runs at the link's first pause, as a GC or another task would
        err = caught(() -> PS.ask(link, "?"; lines = :end))
        wait(t)
        @test err isa PS.IncompleteAnswer && err.reason === :stall
        @test occursin("\"?\"", text(err)) && occursin("stalled", text(err)) && occursin("dropped", text(err))
        @test !link.clean
        # the same gap before the first read after the write
        link2, fake2 = warm(proscan_node("/dev/hidraw0"; latency_ns = 5_000_000))
        fake2.nodes[1].model.latency_ns = 5_000_000
        t = @async advance!(fake2, 100_000_000)
        err = caught(() -> PS.ask(link2, "VERSION"))
        wait(t)
        @test err isa PS.IncompleteAnswer && err.reason === :stall
        # a pause of an ordinary exchange is not a stall
        link3, fake3 = warm(proscan_node("/dev/hidraw0"; latency_ns = 30_000_000))
        @test PS.ask(link3, "VERSION") == "100"
        @test quiet(fake) && quiet(fake2) && quiet(fake3)
    end

    @testset "nothing is accepted after the deadline, which counts from the send" begin
        # a complete reply read just after the deadline is refused
        # (no idle reports, so the first report read after the deadline is the text itself)
        link, fake = warm(proscan_node("/dev/hidraw0"; latency_ns = 3_000_000, idle_stream = false))
        link.timeout_s = 0.0005
        err = caught(() -> PS.ask(link, "VERSION"))
        @test err isa PS.IncompleteAnswer && err.reason === :timeout
        @test isempty(err.lines)
        link.timeout_s = 2.0
        @test PS.ask(link, "VERSION") == "100"                   # and the late reply was not this one's answer

        # the wait before the send does not use up the wait for the answer: the first exchange after open! waits
        # 50 ms for quiet, and the answer comes 78 ms after the send, inside a deadline of 100 ms from the send
        link, fake = opened(proscan_node("/dev/hidraw0"; latency_ns = 80_000_000); timeout_s = 0.1)
        @test PS.ask(link, "VERSION") == "100"
        @test quiet(fake)
    end

    @testset "silence runs out the deadline, counted from the send, in the seam's time" begin
        link, fake = opened(proscan_node("/dev/hidraw0"))        # timeout_s = 2.0
        fake.nodes[1].model.silent = true
        err = caught(() -> PS.ask(link, "VERSION"))
        elapsed = fake_time(fake) - fake.last_write_end
        @test err isa PS.IncompleteAnswer && occursin("within 2.0 s", text(err))
        @test 2_000_000_000 <= elapsed <= 2_005_000_000
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "the NanoScanZ model answers as the controller was seen to" begin
        link, fake = opened(:nanoscanz, nanoscanz_node("/dev/hidraw0"))
        for command in ("COMP", "P", "VERSION", "RES,Z")
            err = caught(() -> PS.ask(link, command))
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
        err = caught(() -> PS.ask(link, "BOGUS"))
        @test err isa PS.PriorError
        @test (err.command, err.code, err.name) == ("BOGUS", 5, "COMMAND NOT FOUND")
        @test occursin("COMMAND NOT FOUND", text(err)) && occursin("BOGUS", text(err))
        for (code, name) in ((1, "NO STAGE"), (8, "VALUE OUT OF RANGE"), (21, "INVALID CHECKSUM"), (60, "ENCODER ERROR"),
                             (61, "ENCODER RUN OFF"), (99, "unknown error code 99"))
            fake.nodes[1].model.errors["VERSION"] = code
            err = caught(() -> PS.ask(link, "VERSION"))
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
        err = caught(() -> PS.ask(link, "VERSION"))
        @test err isa PS.IncompleteAnswer && !(err isa PS.PriorError) && err.reason === :timeout
        @test occursin("\"VERSION\"", text(err)) && occursin("no complete line", text(err))
        fake.nodes[1].model.silent = false
        fake.nodes[1].model.replies["VERSION"] = "10\rpart"
        err = caught(() -> PS.ask(link, "VERSION"; lines = 2))
        @test err isa PS.IncompleteAnswer
        @test err.lines == ["10"] && err.partial == "part"
        @test occursin("\"VERSION\"", text(err)) && occursin("\"10\"", text(err)) && occursin("part", text(err))
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "a wait for an answer yields to other tasks" begin
        link, fake = warm(proscan_node("/dev/hidraw0"; latency_ns = 4_000_000))
        ran = Ref(false)
        t = @async (ran[] = true)
        p0 = fake.pauses
        @test PS.ask(link, "VERSION") == "100"
        @test ran[]
        @test fake.pauses - p0 >= 1                 # the wait went through the seam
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
        @test results[2] == results[5] == [DATE_FIRST, DATE_SECOND]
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

    @testset "a multi-line answer asked short, and VALUEDIS, are refused before anything is written" begin
        link, fake = opened(proscan_node("/dev/hidraw0"))
        before = (length(outputs(fake)), length(commands(fake)))
        for (command, lines) in (("STAGE", 1), ("stage", 2), ("?", 1), (" FOCUS ", 1), ("FILTER", 1), ("SHUTTER", 1),
                                 ("DATE", 1), ("DATE", :end))
            err = try PS.ask(link, command; lines) catch e e end
            @test err isa ArgumentError && occursin("ask it with lines =", err.msg)
        end
        for command in ("VALUEDIS", "valuedis")
            @test_throws ArgumentError PS.ask(link, command)
        end
        @test (length(outputs(fake)), length(commands(fake))) == before
        @test PS.ask(link, "?"; lines = :end)[end] == "END"            # the right count still asks
        PS.close!(link)
    end

    @testset "SERIAL is refused before anything is written" begin
        link, fake = opened(proscan_node("/dev/hidraw0"))
        before = (length(outputs(fake)), length(commands(fake)))
        for command in ("SERIAL", "serial", " Serial,1", "SERIAL,x")
            @test_throws ArgumentError PS.ask(link, command)
        end
        @test (length(outputs(fake)), length(commands(fake))) == before
        @test !any(c -> startswith(uppercase(c[2]), "SERIAL"), commands(fake))
        @test quiet(fake)
        PS.close!(link)
    end

    @testset "an input report claiming more than 30 text bytes throws" begin
        link, fake = opened(proscan_node("/dev/hidraw0"))
        bad = UInt8[0xf0, 31, zeros(UInt8, 30)...]
        fake.nodes[1].model.raw_reports = [bad]
        err = caught(() -> PS.ask(link, "VERSION"))
        @test err isa ErrorException && occursin("31", err.msg)
        # a report of the wrong length is refused too
        fake.nodes[1].model.raw_reports = [UInt8[0xf0, 2, 0x31, 0x0d]]
        err = caught(() -> PS.ask(link, "VERSION"))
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
                @test link.node == want && link.kind === kind && isopen(link) && !link.clean
                @test open_paths(fake) == [want]
                @test PS.ask(link, "?"; lines = :end)[1] == banner
                # only `?` was asked of each node to find it, and each answer was read through its END
                @test all(c -> c[2] == "?", commands(fake)[1:2])
                @test all(n -> isempty(n.queue), fake.nodes)
                @test !any(c -> startswith(c[2], "SERIAL"), commands(fake))
                @test quiet(fake)
                PS.close!(link)
                @test open_paths(fake) == String[]
            end
        end
    end

    @testset "a node another link or process holds is skipped and not written to" begin
        fake = FakeHidraw(proscan_node("/dev/hidraw0"))
        a = PS.HidLink(; sys = fake)
        b = PS.HidLink(; sys = fake)
        c = PS.HidLink(; sys = fake)
        PS.open!(a, :proscan)
        # a second controller of the same kind appears; the first is locked, so `b` finds only the new one
        push!(fake.nodes, proscan_node("/dev/hidraw1"))
        PS.open!(b, :proscan)
        @test (a.node, b.node) == ("/dev/hidraw0", "/dev/hidraw1")
        n_before = length(reports(fake))
        err = caught(() -> PS.open!(c, :proscan))
        @test err isa ErrorException && occursin("held by another link or process", err.msg)
        @test length(reports(fake)) == n_before                   # nothing was written to, or read from, a held node
        @test !isopen(c) && open_paths(fake) == ["/dev/hidraw0", "/dev/hidraw1"]
        # closing the holder frees the node
        PS.close!(a)
        @test PS.open!(c, :proscan).node == "/dev/hidraw0"
        # another process holds a node
        other = FakeHidraw(proscan_node("/dev/hidraw0"), nanoscanz_node("/dev/hidraw1"))
        lock_externally!(other, "/dev/hidraw0")
        d = PS.HidLink(; sys = other)
        err = caught(() -> PS.open!(d, :proscan))
        @test err isa ErrorException && occursin("held by another link or process", err.msg)
        @test all(r -> r.path == "/dev/hidraw1", reports(other)) && open_paths(other) == String[]
        @test PS.open!(d, :nanoscanz).node == "/dev/hidraw1"
        # a second open! on an open link is an error, and leaves it open
        @test_throws ErrorException PS.open!(d, :nanoscanz)
        @test isopen(d) && d.node == "/dev/hidraw1"
        @test quiet(fake) && quiet(other)
        foreach(PS.close!, (a, b, c, d))
        @test open_paths(fake) == String[] && open_paths(other) == String[]
    end

    @testset "none or two matches throw, listing every node, and close every node opened" begin
        # two of a kind
        fake = FakeHidraw(proscan_node("/dev/hidraw0"), proscan_node("/dev/hidraw1"), nanoscanz_node("/dev/hidraw2"))
        link = PS.HidLink(; sys = fake)
        err = caught(() -> PS.open!(link, :proscan))
        @test err isa ErrorException
        @test occursin("found 2", err.msg)
        for path in ("/dev/hidraw0", "/dev/hidraw1", "/dev/hidraw2")
            @test occursin(path, err.msg)
        end
        @test occursin("PIEZO INFORMATION", err.msg) && occursin("PROSCAN INFORMATION", err.msg)
        @test !isopen(link) && open_paths(fake) == String[]
        @test quiet(fake)

        # none of the kind
        fake = FakeHidraw(nanoscanz_node("/dev/hidraw0"))
        link = PS.HidLink(; sys = fake)
        err = caught(() -> PS.open!(link, :proscan))
        @test err isa ErrorException && occursin("found 0", err.msg) && occursin("PIEZO INFORMATION", err.msg)
        @test open_paths(fake) == String[] && !isopen(link)

        # no nodes at all
        link = PS.HidLink(; sys = FakeHidraw(FakeNode[]))
        err = caught(() -> PS.open!(link, :nanoscanz))
        @test err isa ErrorException && occursin("found 0 among 0", err.msg)

        # nodes that fail are listed with what they raised, and do not stop a match elsewhere
        fake = FakeHidraw(silent_node("/dev/hidraw0"), proscan_node("/dev/hidraw1"; open_errno = Libc.EACCES),
                          nanoscanz_node("/dev/hidraw2"))
        link = PS.HidLink(; sys = fake, timeout_s = 0.05)
        err = caught(() -> PS.open!(link, :proscan))
        @test err isa ErrorException && occursin("found 0", err.msg)
        @test occursin("/dev/hidraw0: error:", err.msg) && occursin("\"?\"", err.msg)
        @test occursin("/dev/hidraw1: error:", err.msg) && occursin("hidraw1", err.msg)
        @test occursin("/dev/hidraw2: PIEZO INFORMATION", err.msg)
        @test open_paths(fake) == String[]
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
        err = caught(() -> PS.open!(link, :proscan))
        @test err isa ErrorException && occursin("read back", err.msg)
        @test open_paths(fake) == String[]

        @test_throws ArgumentError PS.open!(PS.HidLink(; sys = fake), :stage)
    end

    @testset "a node that named itself and did not finish is a match" begin
        # one complete ProScan, one that gives the banner and no END: ambiguous, not the complete one
        fake = FakeHidraw(proscan_node("/dev/hidraw0"; replies = Dict("?" => "PROSCAN INFORMATION\r")),
                          proscan_node("/dev/hidraw1"))
        link = PS.HidLink(; sys = fake, timeout_s = 0.05)
        err = caught(() -> PS.open!(link, :proscan))
        @test err isa ErrorException && occursin("found 2", err.msg)
        @test occursin("/dev/hidraw0", err.msg) && occursin("/dev/hidraw1", err.msg)
        @test occursin("answer incomplete", err.msg)
        @test !isopen(link) && open_paths(fake) == String[]
        @test quiet(fake)

        # the same banner as a first line only, in the other order
        fake = FakeHidraw(proscan_node("/dev/hidraw0"),
                          proscan_node("/dev/hidraw1"; replies = Dict("?" => "PROSCAN INFORMATION\rDSP_1\r")))
        link = PS.HidLink(; sys = fake, timeout_s = 0.05)
        err = caught(() -> PS.open!(link, :proscan))
        @test err isa ErrorException && occursin("found 2", err.msg) && occursin("answer incomplete", err.msg)
        @test open_paths(fake) == String[]

        # the one node that named itself did not finish: no controller is opened
        fake = FakeHidraw(proscan_node("/dev/hidraw0"; replies = Dict("?" => "PROSCAN INFORMATION\r")),
                          nanoscanz_node("/dev/hidraw1"))
        link = PS.HidLink(; sys = fake, timeout_s = 0.05)
        err = caught(() -> PS.open!(link, :proscan))
        @test err isa ErrorException && occursin("found 1", err.msg) && occursin("none of them gave a complete answer", err.msg)
        @test !isopen(link) && open_paths(fake) == String[]

        # a node that is silent has not named itself: the other one is the match
        fake = FakeHidraw(silent_node("/dev/hidraw0"), proscan_node("/dev/hidraw1"))
        link = PS.HidLink(; sys = fake, timeout_s = 0.05)
        @test PS.open!(link, :proscan).node == "/dev/hidraw1"
        PS.close!(link)
    end

    @testset "a close that fails is reported" begin
        # listing: the failure is in the row, and the node is closed
        fake = FakeHidraw(proscan_node("/dev/hidraw0"; close_errno = Libc.EIO), proscan_node("/dev/hidraw1"))
        rows = PS.list_controllers(; sys = fake)
        @test rows[1].info == PROSCAN_FIRST && occursin("close failed", rows[1].error) && occursin("Input/output", rows[1].error)
        @test rows[2].error == ""
        @test open_paths(fake) == String[]

        # a search that releases an unselected node whose close fails throws, after closing the others
        fake = FakeHidraw(proscan_node("/dev/hidraw0"), nanoscanz_node("/dev/hidraw1"; close_errno = Libc.EIO))
        link = PS.HidLink(; sys = fake)
        err = caught(() -> PS.open!(link, :proscan))
        @test err isa ErrorException && occursin("did not close", err.msg) && occursin("/dev/hidraw1", err.msg)
        @test !isopen(link) && open_paths(fake) == String[]

        # close! of a failing node still leaves the link closed
        fake = FakeHidraw(proscan_node("/dev/hidraw0"; close_errno = Libc.EIO))
        link = PS.HidLink(; sys = fake)
        PS.open!(link, :proscan)
        @test_throws SystemError PS.close!(link)
        @test !isopen(link) && open_paths(fake) == String[]
        @test quiet(fake)
    end

    @testset "close! closes and releases the node" begin
        fake = FakeHidraw(proscan_node("/dev/hidraw0"))
        a = PS.HidLink(; sys = fake)
        PS.open!(a, :proscan)
        @test open_paths(fake) == ["/dev/hidraw0"]
        b = PS.HidLink(; sys = fake)
        @test occursin("held by another link or process", caught(() -> PS.open!(b, :proscan)).msg)
        @test PS.close!(a) === nothing
        @test !isopen(a) && a.node == "" && a.kind === :none
        @test open_paths(fake) == String[]
        # a new link finds it
        PS.open!(b, :proscan)
        @test b.node == "/dev/hidraw0"
        # closing a closed link does nothing, and does not close the node another link holds
        PS.close!(a)
        PS.close!(a)
        @test open_paths(fake) == ["/dev/hidraw0"]
        @test_throws ErrorException PS.ask(a, "VERSION")
        PS.close!(b)
        PS.close!(b)
        @test quiet(fake)
    end

    @testset "list_controllers closes every node" begin
        fake = FakeHidraw(proscan_node("/dev/hidraw0"; usb_port = "port-a"), nanoscanz_node("/dev/hidraw1"; usb_port = "port-b"),
                          silent_node("/dev/hidraw2"; usb_port = "port-c"),
                          proscan_node("/dev/hidraw3"; open_errno = Libc.EACCES, usb_port = "port-d"))
        rows = PS.list_controllers(; sys = fake, timeout_s = 0.05)
        @test [r.path for r in rows] == ["/dev/hidraw0", "/dev/hidraw1", "/dev/hidraw2", "/dev/hidraw3"]
        @test [r.usb_port for r in rows] == ["port-a", "port-b", "port-c", "port-d"]
        @test rows[1].info == PROSCAN_FIRST && rows[1].date == DATE_FIRST
        @test rows[2].info == "PIEZO INFORMATION" && rows[2].date == "Prior Scientific Instruments Piezo test controller"
        @test rows[1].error == "" && rows[2].error == ""
        @test rows[3].info == "" && occursin("\"?\"", rows[3].error)
        @test rows[4].info == "" && rows[4].error != ""
        @test open_paths(fake) == String[]
        @test fake.max_open == 1                                  # each node closed before the next opens
        asked = [c[2] for c in commands(fake)]
        @test sort(unique(asked)) == ["?", "DATE"]
        @test !any(startswith("SERIAL"), asked)
        @test quiet(fake)

        # DATE has two lines and both are read, however the reports come; the second is not left on the wire
        for chunk in (1, 7, 30)
            fake = FakeHidraw(proscan_node("/dev/hidraw0"; chunk), nanoscanz_node("/dev/hidraw1"; chunk))
            rows = PS.list_controllers(; sys = fake)
            @test [r.error for r in rows] == ["", ""]
            @test rows[1].date == DATE_FIRST
            @test all(n -> isempty(n.answer), fake.nodes)         # nothing of an answer was left to be sent
            @test quiet(fake)
        end

        # a missing second line is the row's error, with the first line still shown
        fake = FakeHidraw(proscan_node("/dev/hidraw0"; replies = Dict("DATE" => "only one line\r")))
        rows = PS.list_controllers(; sys = fake, timeout_s = 0.05)
        @test rows[1].date == "only one line" && occursin("\"DATE\"", rows[1].error)
        @test rows[1].info == PROSCAN_FIRST && open_paths(fake) == String[]

        # a node another link or process holds is not written to
        fake2 = FakeHidraw(proscan_node("/dev/hidraw0"), nanoscanz_node("/dev/hidraw1"))
        lock_externally!(fake2, "/dev/hidraw0")
        rows = PS.list_controllers(; sys = fake2)
        @test rows[1].error == "held by another link or process" && rows[1].info == "" && rows[1].date == ""
        @test rows[2].error == "" && rows[2].info == "PIEZO INFORMATION"
        @test all(r -> r.path == "/dev/hidraw1", reports(fake2))   # nothing went to or came from the held node
        @test quiet(fake2) && open_paths(fake2) == String[]
        fake3 = FakeHidraw(proscan_node("/dev/hidraw0"))
        a = PS.HidLink(; sys = fake3)
        PS.open!(a, :proscan)
        n_before = length(reports(fake3))
        rows = PS.list_controllers(; sys = fake3)
        @test rows[1].error == "held by another link or process" && rows[1].info == ""
        @test length(reports(fake3)) == n_before && length(commands(fake3)) == 1
        PS.close!(a)
        @test PS.list_controllers(; sys = fake3)[1].error == ""
        @test quiet(fake3)

        # timeout_s is checked before any node is opened
        fake4 = FakeHidraw(proscan_node("/dev/hidraw0"))
        @test_throws ArgumentError PS.list_controllers(; sys = fake4, timeout_s = 0)
        @test isempty(reports(fake4)) && isempty(commands(fake4)) && open_paths(fake4) == String[]
    end

    @testset "a link built wrong or used closed says so" begin
        @test_throws ArgumentError PS.HidLink(; timeout_s = 0)
        @test_throws ArgumentError PS.HidLink(; timeout_s = NaN)
        @test_throws ArgumentError PS.HidLink(; timeout_s = Inf)
        link = PS.HidLink(; sys = FakeHidraw(FakeNode[]))
        @test !isopen(link) && link.timeout_s == 2.0
        @test typeof(link) == PS.HidLink{FakeHidraw,Int} && !link.clean
        err = caught(() -> PS.ask(link, "VERSION"))
        @test err isa ErrorException && occursin("closed", err.msg)
        # the default seam is the Linux one, built without touching the system
        @test PS.HidLink().sys isa PS.LinuxHidraw && typeof(PS.HidLink()) == PS.HidLink{PS.LinuxHidraw,Cint}
        # a seam that implements nothing says which method is missing
        err = caught(() -> PS.hid_nodes(EmptySys()))
        @test err isa ErrorException && occursin("hid_nodes not implemented for", err.msg)
        @test PS.hid_handle_type(EmptySys()) === Any
    end

    @testset "the fake flags what a correct driver never does" begin
        fake = FakeHidraw(proscan_node("/dev/hidraw0"))
        h = PS.hid_open(fake, "/dev/hidraw0")
        report = UInt8[0, 0x30, 2, UInt8('?'), 0x0d, zeros(UInt8, 28)...]
        @test_throws SystemError PS.hid_write(fake, h, report)               # without the lock, and before the feature report
        @test PS.hid_lock(fake, h)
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
        h2 = PS.hid_open(fake, "/dev/hidraw0")                               # a second open is allowed; it cannot lock
        @test !PS.hid_lock(fake, h2)
        PS.hid_read(fake, h2)                                                # a read without the lock
        PS.hid_close(fake, h)
        @test PS.hid_lock(fake, h2)                                          # closing the holder freed the lock
        @test_throws SystemError PS.hid_write(fake, h, report)               # closed
        @test_throws SystemError PS.hid_close(fake, h)
        lock_externally!(fake, "/dev/hidraw0")
        PS.hid_close(fake, h2)
        h3 = PS.hid_open(fake, "/dev/hidraw0")
        @test !PS.hid_lock(fake, h3)
        PS.hid_close(fake, h3)
        v = violations(fake)
        for part in ("before the feature report", "expected 9600 baud 8N1", "length 5", "report number 255",
                     "line control 49", "not one CR-terminated command", "padding after the text", "count 0",
                     "SERIAL sent", "without holding its lock", "not open")
            @test any(contains(part), v)
        end
    end

    @testset "off Linux the link says so before it lists a node" begin
        sys = PS.LinuxHidraw(; kernel = :NT)
        err = caught(() -> PS.open!(PS.HidLink(; sys), :proscan))
        @test err isa ErrorException && occursin("works on Linux only", err.msg) && !occursin("found 0", err.msg)
        err = caught(() -> PS.list_controllers(; sys))
        @test err isa ErrorException && occursin("works on Linux only", err.msg)
        err = caught(() -> PS.hid_open(sys, "/dev/null"))
        @test err isa ErrorException && occursin("works on Linux only", err.msg)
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
            err = caught(() -> PS.hid_open(sys, "/no/such/hidraw"))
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
            err = caught(() -> PS.hid_set_feature(sys, rfd, copy(PS.FEATURE_9600_8N1)))
            @test err isa SystemError && err.errnum == Libc.ENOTTY
            err = caught(() -> PS.hid_get_feature(sys, rfd, 6))
            @test err isa SystemError && err.errnum == Libc.ENOTTY
            PS.hid_close(sys, wfd)
            PS.hid_close(sys, rfd)
            err = caught(() -> PS.hid_read(sys, rfd))
            @test err isa SystemError && err.errnum == Libc.EBADF
            err = caught(() -> PS.hid_write(sys, rfd, UInt8[1]))
            @test err isa SystemError && err.errnum == Libc.EBADF
            err = caught(() -> PS.hid_close(sys, rfd))
            @test err isa SystemError && err.errnum == Libc.EBADF
            @test PS.hid_clock_ns(sys) isa Int64
            t0 = PS.hid_clock_ns(sys)
            PS.hid_pause(sys, 0.001)
            @test PS.hid_clock_ns(sys) > t0
        end
    end

    @testset "LinuxHidraw: hid_open sets O_NONBLOCK and FD_CLOEXEC on the descriptor" begin
        if Sys.islinux()
            mktempdir() do dir
                path = joinpath(dir, "node")
                write(path, "")
                fd = PS.hid_open(PS.LinuxHidraw(), path)
                try
                    status = @ccall fcntl(fd::Cint, 3::Cint; 0::Cint)::Cint      # F_GETFL
                    fdflags = @ccall fcntl(fd::Cint, 1::Cint; 0::Cint)::Cint     # F_GETFD
                    @test status >= 0 && (status & Base.Filesystem.JL_O_NONBLOCK) != 0
                    @test (status & Base.Filesystem.JL_O_RDWR) != 0
                    @test fdflags >= 0 && (fdflags & 1) != 0                     # FD_CLOEXEC
                finally
                    PS.hid_close(PS.LinuxHidraw(), fd)
                end
            end
        end
    end

    @testset "LinuxHidraw: the lock is per open file, freed by close" begin
        if Sys.islinux()
            mktempdir() do dir
                path = joinpath(dir, "node")
                write(path, "")
                sys = PS.LinuxHidraw()
                a = PS.hid_open(sys, path)
                b = PS.hid_open(sys, path)
                try
                    @test PS.hid_lock(sys, a)
                    @test !PS.hid_lock(sys, b)                                   # held, here, by another descriptor
                    PS.hid_close(sys, a)
                    @test PS.hid_lock(sys, b)                                    # freed with the descriptor
                finally
                    PS.hid_close(sys, b)
                end
                err = caught(() -> PS.hid_lock(sys, b))                          # a closed descriptor is an error
                @test err isa SystemError && err.errnum == Libc.EBADF
            end
        end
    end
end

end # module PriorLinkTests
