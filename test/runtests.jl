using MicroscopeControl
using Test

# The world age after the package is loaded and before any test file: the "Package doors" testset walks the methods the
# package itself defined, not what a test fake adds to a package module later.
const PACKAGE_WORLD = Base.get_world_counter()

const HDF5 = MicroscopeControl.HDF5

# Replaces the TCube laser's Kinesis wrappers with a recorder, so the driver's
# own `initialize`/`setpower`/`shutdown` can be run without a controller. Must
# be included at top level, before the testsets. See the file for the seam.
# A made-up W/A calibration for the closed-loop laser tests: not a round number and not exact
# in Float32, so the tests see the driver's Cfloat round trip to the controller.
const TEST_WA_CALIBRATION = 213.7
include("tcube_fake_sdk.jl")

# Likewise for the PI N-472's GCS2 wrappers, so `initialize`/`shutdown` run
# against a recorder and never a rig's controller. Top level, before the testsets.
include("pi_n472_fake_sdk.jl")
# Same seam for the PI stage's GCS2 wrappers; see the file.
include("pi_stage_fake_sdk.jl")

# Replaces MicroscopeControl.NIDAQmx's raw NI-DAQmx wrappers with a recorder that converts each argument to the C
# type the header declares, as `ccall` would. Top level, before the testsets; see the file.
include("nidaqmx_fake.jl")

# The recording fake of Andor's `atcore` library. Unlike the fakes above it replaces no method: `AndorSDK3Camera`
# holds it as a value (`sdk = fake`), so it can be included anywhere and several can exist at once.
include("andor_sdk3_fake.jl")

# The recording fake of the IDS peak comfortC library, held by `IDSPeakCamera` as a value in the same way.
include("ids_peak_fake.jl")

# The recording fake of the operating system under the Prior controllers' HID link; a value the link holds, so it can
# be included anywhere and several can exist at once.
include("prior_fake.jl")
# Records beam-steering writes instead of driving a Triggerscope or an NI card, so the
# Galvo/EOD logic runs with nothing attached. Top level, before the testsets.
include("beam_steering_fake_backend.jl")

# `acted`: a click on a panel, and what it started.
include("panel_use.jl")

# Writes the lab test record summary when LAB_TEST_SUMMARY is set; see the file.
include("lab_summary.jl")

lab_summary("Core") do
@testset "MicroscopeControl.jl" begin
    @testset "Simulated Camera" begin
        cam = SimCamera(exposure_time=0.01)

        @test cam isa Camera
        @test cam.exposure_time ≈ 0.01
        @test cam.roi.width == 1024
        @test cam.roi.height == 1024

        # Single frame capture: data follows the (H, W) convention
        capture(cam)
        @test cam.capture_mode == MicroscopeControl.HardwareImplementations.SimulatedCamera.SINGLE_FRAME
        @test size(getdata(cam)) == (1024, 1024)

        # ROI change is reflected in the returned frame size (H, W)
        cam.roi = CameraROI(1, 1, 100, 50)
        @test size(getdata(cam)) == (50, 100)
        @test size(getlastframe(cam)) == (50, 100)

        # Sequence acquisition returns (H, W, N)
        cam.sequence_length = 3
        sequence(cam)
        @test cam.is_running == true
        @test size(getdata(cam)) == (50, 100, 3)
        abort(cam)
        @test cam.is_running == false

        # Live mode returns a single (H, W) frame
        live(cam)
        @test size(getdata(cam)) == (50, 100)
        abort(cam)
    end

    @testset "Simulated Camera: an aborted or replaced sequence leaves a later acquisition alone" begin
        # The later acquisition runs about 5 s unless this test ends it, so a slow scheduler cannot finish it first.
        cam = SimCamera(exposure_time = 0.01)
        cam.sequence_length = 2
        old = sequence(cam)
        yield()                                  # the first sequence's timer is under way
        abort(cam)
        @test cam.is_running == false
        cam.sequence_length = 500
        later = sequence(cam)
        @test cam.is_running == true
        @test fetch(old) === 0                   # the task's result is 0 whether or not it cleared the flag
        @test cam.is_running == true             # the aborted sequence's timer did not clear the later flag
        cam.exposure_time = 0.001                # the later timer reads this again for each exposure
        @test fetch(later) === 0
        @test cam.is_running == false            # the latest sequence still clears its own flag

        # A sequence replaced by a later one, without an abort between them.
        cam.sequence_length = 2
        first_one = sequence(cam)
        yield()
        cam.sequence_length = 500
        cam.exposure_time = 0.01
        second_one = sequence(cam)
        wait(first_one)
        @test cam.is_running == true
        cam.exposure_time = 0.001
        wait(second_one)
        @test cam.is_running == false

        # A live view started after an aborted sequence is not stopped by that sequence's timer.
        cam.exposure_time = 0.01
        cam.sequence_length = 2
        stale = sequence(cam)
        yield()
        abort(cam)
        live(cam)
        wait(stale)
        @test cam.is_running == true
        abort(cam)
        @test cam.is_running == false

        # A live view started over a running sequence, without an abort between them.
        replaced = sequence(cam)
        yield()
        live(cam)
        wait(replaced)
        @test cam.is_running == true
        abort(cam)
    end

    @testset "Simulated Stage" begin
        stage = SimStage3d()

        @test stage isa Stage
        @test stage.connectionstatus == false
        initialize(stage)
        @test stage.connectionstatus == true

        # Motion updates the target, getposition syncs the real position
        move(stage, 1.0, 2.0, 3.0)
        @test (stage.targ_x, stage.targ_y, stage.targ_z) == (1.0, 2.0, 3.0)
        getposition(stage)
        @test (stage.real_x, stage.real_y, stage.real_z) == (1.0, 2.0, 3.0)

        # Range limits: one (min, max) tuple per axis
        r = getrange(stage)
        @test length(r) == 3
        @test all(length(ax) == 2 for ax in r)

        home(stage)
        @test (stage.real_x, stage.real_y, stage.real_z) == (0.0, 0.0, 0.0)

        servo(stage, true, false, true)
        @test stage.servostatus == (true, false, true)

        stopmotion(stage)
        shutdown(stage)
        @test stage.connectionstatus == false

        # Lower-dimensional variants share the same contract
        s2 = SimStage2d()
        initialize(s2)
        move(s2, 5.0, 6.0)
        getposition(s2)
        @test (s2.real_x, s2.real_y) == (5.0, 6.0)
        @test length(getrange(s2)) == 2
        shutdown(s2)

        s1 = SimStage1d()
        initialize(s1)
        move(s1, 7.0)
        getposition(s1)
        @test s1.real_x == 7.0
        shutdown(s1)
    end

    @testset "Simulated stages are quiet by default and log status lines at debug level" begin
        # Every method of the three simulated stages that has a status line, each with its dimension's arguments.
        # Each call runs under its own test logger (so the result does not depend on JULIA_DEBUG or on the logger
        # the process holds), with stdout and stderr redirected to a file.
        Debug, Info = Base.CoreLogging.Debug, Base.CoreLogging.Info
        calls(s, pos, flags) = (
            "initialize" => () -> initialize(s),
            "move" => () -> move(s, pos...),
            "getposition" => () -> getposition(s),
            "getrange" => () -> getrange(s),
            "home" => () -> home(s),
            "stopmotion" => () -> stopmotion(s),
            "servo" => () -> servo(s, flags...),
            "driftcorrection" => () -> driftcorrection(s, flags...),
            "shutdown" => () -> shutdown(s),
        )
        stages = ((SimStage1d(), (1.0,), (true,)),
            (SimStage2d(), (1.0, 2.0), (true, false)),
            (SimStage3d(), (1.0, 2.0, 3.0), (true, false, true)))
        for (s, pos, flags) in stages, (name, f) in calls(s, pos, flags)
            label = "$(nameof(typeof(s))) $name"
            logger = Test.TestLogger(min_level = Debug)
            out = mktemp() do path, io
                redirect_stdout(io) do
                    redirect_stderr(io) do
                        Base.CoreLogging.with_logger(f, logger)
                    end
                end
                flush(io)
                read(path, String)
            end
            @test (label, out) == (label, "")                                                  # nothing printed
            @test (label, any(r -> r.level == Debug, logger.logs)) == (label, true)            # its line, at debug
            @test (label, all(r -> r.level < Info, logger.logs)) == (label, true)              # nothing at info or above
        end
    end

    @testset "Simulated Light Source" begin
        light = SimLight()

        @test light isa LightSource
        initialize(light)
        @test light.properties.is_on == true

        setpower(light, 50.0)
        @test light.properties.power ≈ 50.0

        light_off(light)
        @test light.properties.is_on == false
        light_on(light)
        @test light.properties.is_on == true

        shutdown(light)
        @test light.properties.is_on == false
    end

    include("tcube_laser.jl")

    include("simulated_diode_laser.jl")

    @testset "NIdaq digital output" begin
        # Digital scalar writes are PORT format: bit n is line n of the port,
        # even for a single-line task. Confirmed on hardware (NI-DAQmx 23.5,
        # USB-6008): a shutter on port0/line1 ignored 1 and responded to 2.
        # `do_port_word` is the whole of the fix and is testable without a DAQ.
        DAQ = MicroscopeControl.HardwareImplementations.NIDAQcard

        # A line task: the value is a level and lands on that line's bit.
        @test DAQ.do_port_word(["Dev1/port0/line0"], 1.0) === UInt32(1)
        @test DAQ.do_port_word(["Dev1/port0/line1"], 1.0) === UInt32(2)
        @test DAQ.do_port_word(["Dev1/port0/line3"], 1.0) === UInt32(8)
        @test DAQ.do_port_word(["Dev1/port1/line2"], 1.0) === UInt32(4)
        @test DAQ.do_port_word(["Dev1/port0/line7"], 1.0) === UInt32(128)
        # Zero clears that line, whichever line it is.
        @test DAQ.do_port_word(["Dev1/port0/line5"], 0.0) === UInt32(0)

        # The defect itself: before the fix every one of these was UInt32(1),
        # so only line0 could ever be driven.
        @test DAQ.do_port_word(["Dev1/port0/line1"], 1.0) != UInt32(1)

        # A pre-shifted port word on a line task is refused, because shifting
        # it again would drive a different line.
        @test_throws ErrorException DAQ.do_port_word(["Dev1/port0/line1"], 2.0)
        @test_throws ErrorException DAQ.do_port_word(["Dev1/port0/line3"], 8.0)

        # A port-wide task keeps the old pass-through: the value IS the word.
        @test DAQ.do_port_word(["Dev1/port0"], 8.0) === UInt32(8)
        @test DAQ.do_port_word(["Dev1/port1"], 0.0) === UInt32(0)

        # Several channels in one task is ambiguous and is refused.
        @test_throws ErrorException DAQ.do_port_word(
            ["Dev1/port0/line0", "Dev1/port0/line1"], 1.0)

        # `setvoltage` passes the physical channels NI names for the task, so a
        # line given a name of its own arrives as its line (see
        # nidaq_driver.jl). Exactly one line, in any case, is a level:
        @test DAQ.do_port_word(["Dev1/Port0/Line3"], 1.0) === UInt32(8)
        @test DAQ.do_port_word(["DEV1/PORT1/LINE2"], 1.0) === UInt32(4)
        # A line with no port still reads as a line.
        @test DAQ.do_port_word(["Dev1/line5"], 1.0) === UInt32(32)
        # Several lines grouped into ONE channel, as a range or a list, take
        # port format, as NI's data for such a channel is: the value is the
        # word. Only the trailing line of a list used to be read, so a list
        # ending in line3 turned 1 into 8.
        @test DAQ.do_port_word(["Dev1/port0/line0:3"], 5.0) === UInt32(5)
        @test DAQ.do_port_word(["Dev1/port0/line0,Dev1/port0/line3"], 9.0) === UInt32(9)
        @test DAQ.do_port_word(["Dev1/port0/line0,Dev1/port0/line3"], 1.0) === UInt32(1)
        # A port word must be one: not negative, fractional or wider than 32 bits.
        @test_throws InexactError DAQ.do_port_word(["Dev1/port0/line0:3"], -1.0)
        @test_throws InexactError DAQ.do_port_word(["Dev1/port0"], 1.5)

        # The single-line test itself: exactly one line, case-insensitive, no
        # `,` or `:` anywhere.
        @test DAQ.single_line("Dev1/port0/line7") == 7
        @test DAQ.single_line("cDAQ1Mod1/Port0/LINE12") == 12
        @test DAQ.single_line("Dev1/port0") === nothing
        @test DAQ.single_line("Dev1/port0/line0:3") === nothing
        @test DAQ.single_line("Dev1/port0/line3:3") === nothing
        @test DAQ.single_line("Dev1/port0/line0,Dev1/port0/line3") === nothing
        @test DAQ.single_line("shutter") === nothing
    end

    @testset "Export State" begin
        devices = [SimCamera(), SimStage3d(), SimStage2d(), SimStage1d(), SimLight()]

        for device in devices
            attrs, data, children = export_state(device)
            @test attrs isa Dict{String,Any}
            @test !isempty(attrs)
            @test children isa Dict
        end

        # Round trip through HDF5 using the export_state tuple format
        mktempdir() do dir
            for device in devices
                filename = joinpath(dir, "$(device isa SimCamera ? "cam" : device isa SimLight ? "light" : "stage_$(device.dimensions)d").h5")
                attrs, data, children = export_state(device)
                save_attributes_and_data(filename, "Main", attrs, data, children)
                @test isfile(filename)
                HDF5.h5open(filename, "r") do h5
                    @test haskey(h5, "Main")
                    saved = HDF5.attrs(h5["Main"])
                    for (k, v) in attrs
                        @test haskey(saved, k)
                    end
                end
            end
        end
    end

    # Before lightsource_modulation.jl, which permanently replaces NIdaq's discovery and task seams.
    include("nidaqmx.jl")
    include("nidaq_driver.jl")
    include("shutter_ttl.jl")
    include("nidaqmx_load.jl")

    include("pi_n472.jl")
    include("pi_stage.jl")
    include("coherent_sapphire.jl")

    include("dcam4_pure.jl")
    include("image_layout.jl")
    include("h5_saving.jl")

    include("meadowlark_binding.jl")

    include("contract.jl")
    include("package_doors.jl")
    include("skills.jl")
    include("gui.jl")
    include("driver_panels.jl")
    include("panel_clicks.jl")
    include("beam_steering.jl")
    include("lightsource_modulation.jl")
    include("daq_lights.jl")
    include("andor_sdk3.jl")
    include("ids_peak.jl")
    include("prior_link.jl")
    include("prior_proscan.jl")
    include("prior_nanoscanz.jl")
    include("agent_commands.jl")

    # LAST, after every other testset: the fake DCAM SDK replaces the DCAM4 wrappers for the rest of the
    # process (same seam as tcube_fake_sdk.jl; see the file), so no other test runs against it.
    include("dcam4_fake_sdk.jl")
    include("dcam4_fake_paths.jl")
    include("driver_readback.jl")
    include("csc_failures.jl")
    include("image_layout_fakes.jl")
    # Likewise for the MCL stage's Madlib wrappers (see the file).
    include("mcl_stage.jl")
    include("stage_exports.jl")
    include("smaract_stage.jl")
    # The hardware check scripts of test/hardware/ against the stand-ins above, so after every fake they use.
    include("hardware_scripts.jl")

    # No test called an NI-DAQmx wrapper the stand-in does not answer, even one whose error a layer caught.
    @testset "no call reached NI-DAQmx's library" begin
        @test FakeNIDAQmx.unexpected == Symbol[]
    end
    # Likewise for the Triggerscope serial port (see the file).
    include("triggerscope.jl")
    include("attenuator.jl")
end
end  # lab_summary
