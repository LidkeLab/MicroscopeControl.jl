# The LCC1620 attenuator on the fake Triggerscope port of `triggerscope.jl`, so this file is included after it.
#
# The rules under test: a call that returns has sent its command; a call that did not send it throws and leaves the
# attenuator's record as it was; and after a command that failed on the way the record says that the voltage is not
# known. The driver asks the scope's port only whether it is open, which is a field, so a test opens and closes it by
# building the port object with that field set.

module AttenuatorTests

using MicroscopeControl, Test
using GLMakie

const AI = MicroscopeControl.HardwareInterfaces.AttenuatorInterface
const TS = MicroscopeControl.HardwareImplementations.Triggerscope
const Fake = Main.FakeTriggerscopePort

# Marked closed again at the end: the library would try to close a port that is open when it is collected.
const PORTS = TS.LibSerialPort.SerialPort[]
port(open::Bool) = push!(PORTS, TS.LibSerialPort.SerialPort(Ptr{TS.LibSerialPort.Lib.SPPort}(C_NULL), false, open))[end]

function openscope()
    Fake.reset!()
    scope = TS.Triggerscope4(portname = "COM_FAKE", compause = 0.0)
    scope.sp = port(true)
    return scope
end

function attenuator(; kwargs...)
    att = LCC1620(; unique_id = "test attenuator", scope = openscope(), dac_channel = 2, kwargs...)
    initialize(att)
    Fake.reset!()
    return att
end

"The command strings sent since the last `reset!`."
sent() = [String(e[2][2]) for e in Fake.events() if e[1] === :send]
code(volts) = round(Int, volts * 65535 / 5)
"The same on the range from -10 to 10 V, which a scope has on record until it is told another."
wide_code(volts) = round(Int, (volts + 10) * 65535 / 20)

"The error `f()` throws, or `nothing`."
thrown(f) = try
    f()
    nothing
catch e
    e
end

@testset "LCC1620 attenuator (fake serial port)" begin
    @testset "initialize and shutdown" begin
        att = LCC1620(scope = openscope(), dac_channel = 3, min_voltage = 0.5)
        @test initialize(att) === nothing
        @test sent() == ["RANGE3,1\n", "DAC3,$(code(0.5))\n"] && Fake.count_events(:open) == 0
        @test getdrivevoltage(att) == 0.5
        setdrivevoltage(att, 2.0)
        Fake.reset!()
        @test shutdown(att) === nothing
        @test sent() == ["DAC3,$(code(0.5))\n"] && getdrivevoltage(att) == 0.5
        @test isopen(att.scope.sp) && Fake.count_events(:close) == 0      # another attenuator may still use the port
        # initialize opens a closed port, and a step of it that fails throws
        att.scope.sp = port(false)
        Fake.reset!()
        e = thrown(() -> initialize(att))            # the fake records the opening and leaves the port closed
        @test Fake.count_events(:open) == 1 && e isa ErrorException && occursin("not open", e.msg)
        att.scope.sp = port(true)
        Fake.reset!()
        Fake.STATE.fail_send = true
        @test thrown(() -> initialize(att)) isa ErrorException && isnan(getdrivevoltage(att))
        @test_throws ArgumentError LCC1620(scope = openscope(), dac_channel = 17)
    end

    @testset "only initialize sends a range: a command to go dark is not refused, and opens no other attenuator" begin
        # the board as some versions of its firmware have it: a range command sets every other output to its lowest voltage
        lines = fill(0.0, 16)
        function board(command)
            m = match(r"^(DAC|RANGE)(\d+),(\d+)\n$", command)
            m === nothing && return "!OK"
            channel, n = parse(Int, m[2]), parse(Int, m[3])
            m[1] == "RANGE" ? (lines[setdiff(1:16, channel)] .= 0.0) : (lines[channel] = n)
            return "!OK"
        end
        replay() = (fill!(lines, 0.0); foreach(board, sent()); lines)
        scope = openscope()
        a, b = LCC1620(; scope, dac_channel = 1), LCC1620(; scope, dac_channel = 2)
        set_calibration!(b, [0.0, 3.0], [1.0, 0.0])
        initialize(a)
        setdrivevoltage(a, 5.0)
        setdrivevoltage(b, 5.0)                      # never initialized: sent for the range on record, -10 to 10 V
        @test sent() == ["RANGE1,1\n", "DAC1,0\n", "DAC1,65535\n", "DAC2,49151\n"]
        @test replay()[1] == 65535                   # the first attenuator is still dark, as its record says
        @test getdrivevoltage(a) == 5.0 && isnan(getdrivevoltage(b)) && isnan(gettransmission(b))
        Fake.reset!()
        @test shutdown(b) === nothing                # teardown takes one that was never initialized
        @test sent() == ["DAC2,32768\n"] && isnan(getdrivevoltage(b))
        initialize(b)
        setdrivevoltage(b, 5.0)
        @test sent()[end] == "DAC2,65535\n" && getdrivevoltage(b) == 5.0 && gettransmission(b) == 0.0
        # someone changed the range on the scope: the right voltage goes out, and is not taken for known
        TS.setrange(scope, 1, TS.ZEROTOTEN)
        Fake.reset!()
        setdrivevoltage(a, 5.0)
        @test sent() == ["DAC1,32768\n"] && isnan(getdrivevoltage(a))
    end

    @testset "a command waits while another attenuator's failure resets the port" begin
        for (command, volts) in ((a -> setdrivevoltage(a, 5.0), 5.0), (shutdown, 0.0))
            att = attenuator()
            setdrivevoltage(att, 1.0)
            task = lock(att.scope.lock) do           # as the scope does it: closed and opened again under its lock
                att.scope.sp = port(false)
                t = @async command(att)
                sleep(0.05)
                @test !istaskdone(t)
                att.scope.sp = port(true)
                t
            end
            wait(task)
            @test sent()[end] == "DAC2,$(code(volts))\n" && getdrivevoltage(att) == volts
        end
    end

    @testset "after the scope was shut down and initialized again, a voltage is sent and not taken for known" begin
        att = attenuator()
        MicroscopeControl.shutdown(att.scope)
        initialize(att.scope)                        # the board is on the ranges on its card again
        Fake.reset!()
        setdrivevoltage(att, 1.0)
        @test sent() == ["DAC2,$(wide_code(1.0))\n"] && isnan(getdrivevoltage(att))
        initialize(att)
        setdrivevoltage(att, 1.0)
        @test sent()[end] == "DAC2,$(code(1.0))\n" && getdrivevoltage(att) == 1.0
    end

    @testset "a command that returns was sent, and is recorded" begin
        att = attenuator()
        @test setdrivevoltage(att, 1.25) === nothing
        @test sent() == ["DAC2,$(code(1.25))\n"]
        @test getdrivevoltage(att) == 1.25 && isnan(gettransmission(att))
        set_calibration!(att, [0.0, 1.0, 2.0], [1.0, 0.5, 0.0])
        @test gettransmission(att) == 0.375          # the voltage already set, read in the new table
        @test settransmission(att, 0.75) === nothing
        @test sent()[end] == "DAC2,$(code(0.5))\n"
        @test getdrivevoltage(att) == 0.5 && gettransmission(att) == 0.75
    end

    @testset "a closed port: the command throws, nothing is sent, the record stays" begin
        att = attenuator()
        set_calibration!(att, [0.0, 1.0, 2.0], [1.0, 0.5, 0.0])
        settransmission(att, 0.25)
        att.scope.sp = port(false)
        Fake.reset!()
        for command in (() -> setdrivevoltage(att, 0.5), () -> settransmission(att, 0.75))
            e = thrown(command)
            @test e isa ErrorException
            @test occursin("test attenuator", e.msg) && occursin("COM_FAKE", e.msg) && occursin("not sent", e.msg)
        end
        @test isempty(Fake.events())                 # nor was the port opened on the way
        @test getdrivevoltage(att) == 1.5 && gettransmission(att) == 0.25
        # shutdown after the scope was shut down has nothing to send to: quiet, and the record stays as it is
        @test shutdown(att) === nothing
        @test isempty(Fake.events()) && getdrivevoltage(att) == 1.5
    end

    @testset "a value the attenuator cannot take throws and is not sent" begin
        att = attenuator(max_voltage = 3.0)
        for v in (-0.1, 3.1, NaN, Inf)
            e = thrown(() -> setdrivevoltage(att, v))
            @test e isa ArgumentError && occursin("0.0 to 3.0 V", e.msg)
        end
        # no table: a transmission cannot be turned into a voltage
        e = thrown(() -> settransmission(att, 0.5))
        @test e isa ErrorException && occursin("set_calibration!", e.msg)
        set_calibration!(att, [0.0, 1.0], [1.0, 0.0])
        for t in (-0.01, 1.01, NaN)
            @test thrown(() -> settransmission(att, t)) isa ArgumentError
        end
        @test isempty(sent()) && getdrivevoltage(att) == 0.0
    end

    @testset "a calibration table that cannot be used throws, and the old one stays" begin
        att = attenuator()
        set_calibration!(att, [0.0, 1.0], [1.0, 0.0])
        @test thrown(() -> set_calibration!(att, [0.0, 1.0, 2.0], [1.0, 0.0])) isa DimensionMismatch
        @test thrown(() -> set_calibration!(att, [0.0], [1.0])) isa ArgumentError
        @test thrown(() -> set_calibration!(att, [1.0, 0.0], [1.0, 0.0])) isa ArgumentError
        @test thrown(() -> set_calibration!(att, [0.0, 1.0, 2.0], [1.0, 0.2, 0.5])) isa ArgumentError
        # NaN, which `issorted` takes as the largest number: a table that starts or ends with one passed
        for (v, t) in (([0.0, 1.0, 2.0], [NaN, 0.9, 0.0]), ([0.0, 1.0, 2.0], [0.0, 0.9, NaN]), ([0.0, 1.0, NaN], [1.0, 0.5, 0.0]),
                ([0.0, 1.0], [NaN, NaN]))
            @test thrown(() -> set_calibration!(att, v, t)) isa ArgumentError
        end
        @test att.properties.cal_voltages == [0.0, 1.0] && att.properties.cal_transmissions == [1.0, 0.0]
    end

    @testset "after a command that failed on the way, the voltage is unknown" begin
        lost_reply() = Fake.reset!(cost_s = 100.0)   # the write goes out and the read of its reply times out
        for (command, volts) in ((a -> setdrivevoltage(a, 0.0), 0.0), (shutdown, 0.0), (a -> settransmission(a, 0.5), 1.0))
            att = attenuator()
            set_calibration!(att, [0.0, 1.0, 2.5], [1.0, 0.5, 0.0])
            setdrivevoltage(att, 2.5)
            lost_reply()
            @test thrown(() -> command(att)) isa ErrorException
            @test sent() == ["DAC2,$(code(volts))\n"]    # it went out
            @test isnan(getdrivevoltage(att)) && isnan(gettransmission(att))
            set_calibration!(att, [0.0, 2.0], [1.0, 0.0])   # a new table does not make it known
            @test isnan(gettransmission(att))
            Fake.reset!()
            setdrivevoltage(att, 1.0)                # and the next command does
            @test sent() == ["DAC2,$(code(1.0))\n"]  # no range command, which may move the board's other outputs
            @test getdrivevoltage(att) == 1.0 && gettransmission(att) == 0.5
        end
        att = attenuator()
        Fake.STATE.fail_send = true
        e = thrown(() -> setdrivevoltage(att, 2.0))
        @test e isa ErrorException && occursin("fake serial write failure", e.msg) && isnan(getdrivevoltage(att))
        # the port was opened anew, and the board is on the range on its card: the voltage goes out for that one
        Fake.reset!()
        setdrivevoltage(att, 2.0)
        @test sent() == ["DAC2,$(wide_code(2.0))\n"] && isnan(getdrivevoltage(att))
        initialize(att)
        setdrivevoltage(att, 2.0)
        @test sent()[end] == "DAC2,$(code(2.0))\n" && getdrivevoltage(att) == 2.0
        # a Ctrl-C comes through as one
        Fake.STATE.fail_receive = InterruptException()
        @test thrown(() -> setdrivevoltage(att, 1.0)) isa InterruptException && isnan(getdrivevoltage(att))
    end

    @testset "a command the board does not take throws, and the voltage is unknown" begin
        att = attenuator()
        setdrivevoltage(att, 1.0)
        Fake.STATE.answer = _ -> "?"
        e = thrown(() -> setdrivevoltage(att, 2.0))
        @test e isa ErrorException && occursin("DAC2,$(code(2.0)) was not accepted", e.msg)
        @test isnan(getdrivevoltage(att))            # what the board does with a command it refuses is not known
        @test thrown(() -> initialize(att)) isa ErrorException   # the range is refused: the voltages would mean something else
    end

    @testset "the panel shows why a voltage was not sent, and goes on" begin
        att = attenuator()
        fig = AI._attenuator_panel(att)
        slider = only(filter(x -> x isa Slider, fig.content))
        message = only(filter(x -> x isa Label && x.text[] == "", fig.content))
        set_close_to!(slider, 1.0)
        @test sent() == ["DAC2,$(code(1.0))\n"] && message.text[] == ""
        att.scope.sp = port(false)
        set_close_to!(slider, 2.0)                   # a throw here would end the window's event loop
        @test occursin("not sent", message.text[]) && getdrivevoltage(att) == 1.0
        att.scope.sp = port(true)
        textbox = only(filter(x -> x isa Textbox, fig.content))
        textbox.stored_string[] = "2.0"              # typed again: the slider is there already, and it is sent
        @test sent()[end] == "DAC2,$(code(2.0))\n" && message.text[] == "" && getdrivevoltage(att) == 2.0
        textbox.stored_string[] = "3.0"
        @test sent()[end] == "DAC2,$(code(3.0))\n" && length(sent()) == 3 && getdrivevoltage(att) == 3.0
        @test textbox.validator[]("5.0") && !any(textbox.validator[], ("7", "-1", "NaN", "x"))
        @test slider.startvalue[] == 3.0             # where a double click goes: it stays at the voltage that was set
        Fake.STATE.fail_send = true
        set_close_to!(slider, 4.0)
        @test occursin("fake serial write failure", message.text[]) && occursin("not known", message.text[])
        Fake.reset!()
    end

    @testset "a panel opened after a failed command says that the voltage is not known" begin
        att = attenuator()
        Fake.STATE.answer = _ -> "?"                 # refused: the port stays open, and the channel on its range
        @test thrown(() -> setdrivevoltage(att, 1.0)) isa ErrorException
        Fake.reset!()
        fig = AI._attenuator_panel(att)
        textbox = only(filter(x -> x isa Textbox, fig.content))
        message = only(filter(x -> x isa Label && occursin("not known", x.text[]), fig.content))
        @test textbox.placeholder[] == "unknown" && isempty(sent())
        textbox.stored_string[] = "0.0"              # the slider is there already, and it is sent
        @test sent() == ["DAC2,0\n"] && message.text[] == "" && getdrivevoltage(att) == 0.0
        # and one on an attenuator that was never initialized says so after a voltage was sent
        other = LCC1620(; scope = att.scope, dac_channel = 5)
        fig = AI._attenuator_panel(other)
        set_close_to!(only(filter(x -> x isa Slider, fig.content)), 5.0)
        @test startswith(sent()[end], "DAC5,") && any(x -> x isa Label && occursin("not initialized", x.text[]), fig.content)
    end
    foreach(p -> p.is_open = false, PORTS)
end

end # module AttenuatorTests
