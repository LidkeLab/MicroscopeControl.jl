# ShutterTTL through the production NIdaq driver and MicroscopeControl.NIDAQmx, against the recording stand-in
# (`nidaqmx_fake.jl`). Must run before `lightsource_modulation.jl`, which permanently replaces NIdaq's task seams.
module ShutterTTLTests

using Test
using MicroscopeControl
using GLMakie
const N = MicroscopeControl.NIDAQmx
const FK = Main.FakeNIDAQmx
const SH = MicroscopeControl.HardwareImplementations.ShutterTTLControl

# The words the shutter's line was written, in order (a line's level is its bit of the port word).
written_words() = [c.args[4] for c in FK.calls_to(:DAQmxWriteDigitalScalarU32)]

@testset "ShutterTTL" begin
    @testset "construction writes nothing and names the channel" begin
        FK.reset!()
        sh = ShutterTTL("Dev1/port0/line3")
        @test isempty(FK.calls)
        @test sh.is_open_requested === nothing
        a, d, c = export_state(sh)
        @test a["channel"] == "Dev1/port0/line3" && !haskey(a, "is_open_requested")
        @test occursin("Dev1_port0_line3", sh.unique_id)
        @test sh.unique_id != ShutterTTL("Dev1/port0/line4").unique_id
        @test ShutterTTL("Dev1/port0/line3"; unique_id = "excitation shutter").unique_id == "excitation shutter"
        @test sh.daq isa MicroscopeControl.DAQ
        @test isempty(FK.calls)
    end

    @testset "one line only" begin
        FK.reset!()
        for channel in ("Dev1/port0", "Dev1/port0/line0:3", "Dev1/port0/line0, Dev1/port0/line1", "shutter", "")
            @test_throws ArgumentError ShutterTTL(channel)
        end
        @test ShutterTTL("Dev1/Port0/Line5") isa ShutterTTL   # NI's names are case-insensitive
        @test isempty(FK.calls)
    end

    @testset "initialize closes, open and close write the line's bit" begin
        FK.reset!()
        sh = ShutterTTL("Dev1/port0/line3")
        initialize(sh)
        @test written_words() == [UInt32(0)] && sh.is_open_requested === false
        open_shutter(sh)
        @test written_words()[end] == UInt32(0x08) && sh.is_open_requested === true
        @test export_state(sh)[1]["is_open_requested"] == true
        close_shutter(sh)
        @test written_words()[end] == UInt32(0) && sh.is_open_requested === false
        open_shutter(sh)
        shutdown(sh)
        @test written_words()[end] == UInt32(0) && sh.is_open_requested === false
        # every operation made its own task and cleared it
        @test length(FK.calls_to(:DAQmxCreateDOChan)) == length(FK.calls_to(:DAQmxClearTask)) == 5
        @test isempty(FK.live)
    end

    @testset "a failed clear reaches the caller, and what the shutter was told is then not known" begin
        FK.reset!()
        sh = ShutterTTL("Dev1/port0/line3")
        close_shutter(sh)
        FK.fail_once[:DAQmxClearTask] = Int32(-200088)
        err = try open_shutter(sh); nothing catch e e end
        @test err isa N.DAQmxError && err.code == -200088
        @test written_words()[end] == UInt32(0x08)          # the line is high: "closed" would be wrong
        @test sh.is_open_requested === nothing && !haskey(export_state(sh)[1], "is_open_requested")
        close_shutter(sh)
        @test sh.is_open_requested === false                # known again after the next command
        during = Any[]                                      # a command that has not returned: the line may be high already
        FK.before[:DAQmxClearTask] = () -> push!(during, sh.is_open_requested, haskey(export_state(sh)[1], "is_open_requested"))
        open_shutter(sh)
        @test during == [nothing, false] && sh.is_open_requested === true
    end

    @testset "a failed write clears the task, is the error thrown, and leaves the state not known" begin
        FK.reset!()
        sh = ShutterTTL("Dev1/port0/line3")
        open_shutter(sh)
        FK.fail_once[:DAQmxWriteDigitalScalarU32] = Int32(-200077)
        err = try close_shutter(sh); nothing catch e e end
        @test err isa N.DAQmxError && err.code == -200077
        @test sh.is_open_requested === nothing
        @test FK.calls_to(:DAQmxClearTask) |> length == 2 && isempty(FK.live)
        # the write and the clear both fail: the write's error is the one the caller gets
        FK.fail_once[:DAQmxWriteDigitalScalarU32] = Int32(-200077)
        FK.fail_once[:DAQmxClearTask] = Int32(-200088)
        err = try close_shutter(sh); nothing catch e e end
        @test err isa N.DAQmxError && err.code == -200077
        @test sh.is_open_requested === nothing
        # the first command of a new object fails
        fresh = ShutterTTL("Dev1/port0/line4")
        FK.fail_once[:DAQmxWriteDigitalScalarU32] = Int32(-200077)
        @test_throws N.DAQmxError open_shutter(fresh)
        @test fresh.is_open_requested === nothing
    end

    @testset "a task that cannot be made throws and records nothing" begin
        FK.reset!()
        sh = ShutterTTL("Dev1/port0/line3")
        FK.fail_once[:DAQmxCreateDOChan] = Int32(-200170)
        @test_throws N.DAQmxError open_shutter(sh)
        @test sh.is_open_requested === nothing && isempty(written_words())
    end

    @testset "the panel commands through the driver and shows the requested state" begin
        FK.reset!()
        sh = ShutterTTL("Dev1/port0/line3")
        fig = SH._shutter_panel(sh)
        buttons = Dict(b.label[] => b for b in filter(x -> x isa Button, fig.content))
        labels = [x for x in fig.content if x isa Label]
        status() = only(l for l in labels if startswith(l.text[], "requested")).text[]
        message() = last(labels).text[]
        @test sort(collect(keys(buttons))) == ["Close", "Open"]
        @test status() == "requested: not known"
        @test isempty(FK.calls)                       # building the panel commands nothing
        buttons["Open"].clicks[] += 1
        @test written_words() == [UInt32(0x08)] && status() == "requested: open"
        buttons["Close"].clicks[] += 1
        @test written_words() == [UInt32(0x08), UInt32(0)] && status() == "requested: closed"
        # a command that fails is shown, not thrown into the event loop, and the state text follows the driver
        FK.fail_once[:DAQmxWriteDigitalScalarU32] = Int32(-200077)
        buttons["Open"].clicks[] += 1
        @test startswith(message(), "failed: ") && status() == "requested: not known" && sh.is_open_requested === nothing
        # a command from a program shows within the panel's 0.5 s
        open_shutter(sh)
        @test timedwait(() -> status() == "requested: open", 10.0; pollint = 0.05) === :ok
        n = length(FK.calls)
        sleep(0.7)
        @test length(FK.calls) == n                   # reading the record commands nothing
        fig.scene.events.window_open[] = false        # ends the reading
        close_shutter(sh)
        sleep(0.7)
        @test status() == "requested: open"
        # a window opens on gui and issues no command
        FK.reset!()
        @test gui(sh) isa GLMakie.Screen
        @test isempty(FK.calls)
        GLMakie.closeall()
    end
end

end
