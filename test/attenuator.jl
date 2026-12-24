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
        @test thrown(() -> initialize(att)) isa ErrorException
        @test_throws ArgumentError LCC1620(scope = openscope(), dac_channel = 17)
    end

    @testset "two attenuators on one scope: an open port does not make both ready" begin
        scope = openscope()
        first_att, second = LCC1620(; scope, dac_channel = 1), LCC1620(; scope, dac_channel = 2, unique_id = "second")
        initialize(first_att)
        Fake.reset!()
        e = thrown(() -> setdrivevoltage(second, 1.25))
        @test e isa ErrorException && occursin("second", e.msg) && occursin("DAC 2", e.msg) && occursin("initialize", e.msg)
        @test isempty(sent()) && getdrivevoltage(second) == 0.0
        @test shutdown(second) === nothing           # teardown takes one that was never initialized
        initialize(second)
        setdrivevoltage(second, 1.25)
        @test sent()[end] == "DAC2,$(code(1.25))\n"
    end

    @testset "after the scope was shut down and initialized again, each attenuator needs its own initialize" begin
        att = attenuator()
        MicroscopeControl.shutdown(att.scope)
        initialize(att.scope)                        # the board is on the ranges on its card again
        Fake.reset!()
        e = thrown(() -> setdrivevoltage(att, 1.0))
        @test e isa ErrorException && occursin("call initialize first", e.msg) && isempty(sent())
        initialize(att)
        setdrivevoltage(att, 1.0)
        @test sent()[end] == "DAC2,$(code(1.0))\n"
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
            @test getdrivevoltage(att) == 1.0 && gettransmission(att) == 0.5
        end
        att = attenuator()
        Fake.STATE.fail_send = true
        e = thrown(() -> setdrivevoltage(att, 2.0))
        @test e isa ErrorException && occursin("fake serial write failure", e.msg) && isnan(getdrivevoltage(att))
        # the port was opened anew, and the board is on the range on its card: a voltage would go out for another range
        Fake.reset!()
        e = thrown(() -> setdrivevoltage(att, 2.0))
        @test e isa ErrorException && occursin("call initialize first", e.msg) && isempty(sent())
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
    end
    foreach(p -> p.is_open = false, PORTS)
end

end # module AttenuatorTests
