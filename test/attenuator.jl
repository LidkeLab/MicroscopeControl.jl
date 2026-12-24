# The LCC1620 attenuator on the fake Triggerscope port of `triggerscope.jl`, so this file is included after it.
#
# The rule under test: a call that returns has sent its command, and a call that did not send it throws and leaves
# the attenuator's record as it was. The driver asks the scope's port only whether it is open, which is a field, so a
# test opens and closes it by building the port object with that field set.

module AttenuatorTests

using MicroscopeControl, Test
using GLMakie

const AI = MicroscopeControl.HardwareInterfaces.AttenuatorInterface
const TS = MicroscopeControl.HardwareImplementations.Triggerscope
const Fake = Main.FakeTriggerscopePort

# Marked closed again at the end: the library would try to close a port that is open when it is collected.
const PORTS = TS.LibSerialPort.SerialPort[]
port(open::Bool) = push!(PORTS, TS.LibSerialPort.SerialPort(Ptr{TS.LibSerialPort.Lib.SPPort}(C_NULL), false, open))[end]

function attenuator(; open = true, dac_channel = 2, kwargs...)
    scope = TS.Triggerscope4(portname = "COM_FAKE", compause = 0.0)
    scope.sp = port(open)
    att = LCC1620(; unique_id = "test attenuator", scope, dac_channel, kwargs...)
    open && initialize(att)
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
        # shutdown after the scope was shut down has nothing to send to: quiet, and the record stays the last value sent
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
        @test att.properties.cal_voltages == [0.0, 1.0] && att.properties.cal_transmissions == [1.0, 0.0]
    end

    @testset "a serial failure passes through, and the record stays" begin
        att = attenuator()
        setdrivevoltage(att, 1.0)
        Fake.STATE.fail_send = true
        e = thrown(() -> setdrivevoltage(att, 2.0))
        @test e isa ErrorException && occursin("fake serial write failure", e.msg)
        @test getdrivevoltage(att) == 1.0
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
        set_close_to!(slider, 3.0)
        @test message.text[] == "" && getdrivevoltage(att) == 3.0
    end
    foreach(p -> p.is_open = false, PORTS)
end

end # module AttenuatorTests
