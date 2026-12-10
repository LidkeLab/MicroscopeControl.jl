# Beam steering: the BeamSteerer interface, the Galvo and EOD devices, and the
# voltage/angle/scan arithmetic they share. Runs against RecordingBackend (see
# beam_steering_fake_backend.jl), so none of this needs hardware.

const MC = MicroscopeControl

@testset "Beam Steering" begin

    @testset "AngleCalibration" begin
        @test_throws ArgumentError AngleCalibration([1.0 0.0 0.0; 0.0 1.0 0.0])
        @test_throws ArgumentError AngleCalibration([1.0 2.0; 2.0 4.0])   # singular

        cal = AngleCalibration(mrad_per_volt_x=0.5, mrad_per_volt_y=0.25)
        @test MC.voltage_to_angle(cal, 2.0, 4.0) == (1.0, 1.0)
        @test MC.angle_to_voltage(cal, 1.0, 1.0) == (2.0, 4.0)

        # round trip with cross-coupling and a non-zero rest point
        c2 = AngleCalibration([0.451 0.012; -0.008 0.423], v_offset=[0.13, -0.05])
        vx, vy = MC.angle_to_voltage(c2, MC.voltage_to_angle(c2, 1.7, -2.3)...)
        @test vx ≈ 1.7 && vy ≈ -2.3
        @test MC.angle_to_voltage(c2, 0.0, 0.0) == (0.13, -0.05)
    end

    @testset "Galvo" begin
        b = RecordingBackend()
        galvo = Galvo(b, calibration=AngleCalibration(mrad_per_volt_x=0.5, mrad_per_volt_y=0.5),
            xlimits=(-2.0, 2.0), ylimits=(-2.0, 2.0), unique_id="TestGalvo")

        @test galvo isa BeamSteerer
        @test_throws ArgumentError setvoltage(galvo, 0.1, 0.1)   # not initialized yet

        @test initialize(galvo) === nothing
        @test getvoltage(galvo) == (0.0, 0.0)

        setvoltage(galvo, 1.5, -1.5)
        @test getvoltage(galvo) == (1.5, -1.5)
        @test b.writes[end] == (1.5, -1.5)

        # out of range throws and writes nothing
        n = length(b.writes)
        @test_throws ArgumentError setvoltage(galvo, 2.5, 0.0)
        @test length(b.writes) == n
        @test getvoltage(galvo) == (1.5, -1.5)

        setangle(galvo, 0.5, -0.5)
        @test getvoltage(galvo) == (1.0, -1.0)
        @test all(isapprox.(getangle(galvo), (0.5, -0.5)))
        @test_throws ArgumentError setangle(galvo, 1.5, 0.0)   # needs 3 V

        zeroaxes(galvo)
        @test getvoltage(galvo) == (0.0, 0.0)

        attrs, data, children = export_state(galvo)
        @test attrs["unique_id"] == "TestGalvo"
        @test attrs["calibration_matrix"] == [0.5 0.0; 0.0 0.5]

        @test shutdown(galvo) === nothing
        @test b.closed == 1
    end

    @testset "Scans" begin
        @test length(MC.gridpoints(1.0, 3)) == 9
        @test MC.gridpoints(1.0, 1) == [(0.0, 0.0)]
        @test_throws ArgumentError MC.gridpoints(1.0, 0)

        b = RecordingBackend()
        galvo = Galvo(b, xlimits=(-2.0, 2.0), ylimits=(-2.0, 2.0))
        initialize(galvo)
        setvoltage(galvo, 0.5, 0.5)

        visited = gridscan(galvo, 0.1, 3; settle=0.0)
        @test length(visited) == 9
        @test getvoltage(galvo) == (0.5, 0.5)   # returned to where it started

        out = gridscan(galvo, 0.1, 2; settle=0.0) do dev, x, y
            x + y
        end
        @test length(out) == 4 && eltype(out) == Float64

        # a grid that would run off the end fails before moving
        n = length(b.writes)
        @test_throws ArgumentError gridscan(galvo, 10.0, 3; settle=0.0)
        @test length(b.writes) == n
        @test_throws ArgumentError gridscan(galvo, 0.1, 3; units=:nonsense, settle=0.0)
    end

    @testset "EOD amplifier" begin
        eod = EOD(RecordingBackend(), amplifier_gain=20.0, invert=true, max_crystal_volts=150.0,
            xlimits=(-7.5, 7.5), ylimits=(-7.5, 7.5))
        initialize(eod)

        @test eod isa BeamSteerer
        @test MC.amplifier_factor(eod) == -20.0
        @test MC.tocrystal(eod, 5.0) == -100.0
        @test MC.todaq(eod, 100.0) == -5.0

        setcrystalvoltage(eod, 100.0, -40.0)
        @test getvoltage(eod) == (-5.0, 2.0)
        @test all(isapprox.(getcrystalvoltage(eod), (100.0, -40.0)))

        # an inverting amplifier swaps the ends of the range
        @test MC.crystal_limits(eod)[1] == (-150.0, 150.0)

        before = getvoltage(eod)
        @test_throws ArgumentError setcrystalvoltage(eod, 1000.0, 0.0)
        @test getvoltage(eod) == before

        @test_throws ArgumentError EOD(RecordingBackend(), calibration_basis=:bogus, max_crystal_volts=150.0)
        @test_throws ArgumentError EOD(RecordingBackend(), amplifier_gain=0, max_crystal_volts=150.0)
    end

    @testset "EOD angle basis" begin
        # The same matrix means different things depending on which voltage it was
        # measured against; getting it wrong is an error of the amplifier gain.
        cal = AngleCalibration(mrad_per_volt_x=0.003, mrad_per_volt_y=0.003)

        crystal = EOD(RecordingBackend(), calibration=cal, calibration_basis=:crystal,
            amplifier_gain=20.0, invert=true, max_crystal_volts=150.0, xlimits=(-7.5, 7.5), ylimits=(-7.5, 7.5))
        initialize(crystal)
        setangle(crystal, 0.3, 0.0)
        @test all(isapprox.(getvoltage(crystal), (-5.0, 0.0)))     # 100 crystal V
        @test all(isapprox.(getangle(crystal), (0.3, 0.0)))

        daqbasis = EOD(RecordingBackend(), calibration=cal, calibration_basis=:daq,
            amplifier_gain=20.0, invert=true, max_crystal_volts=150.0, xlimits=(-7.5, 7.5), ylimits=(-7.5, 7.5))
        initialize(daqbasis)
        setvoltage(daqbasis, 5.0, 0.0)
        @test all(isapprox.(getangle(daqbasis), (0.015, 0.0)))

        # gridscan's pre-flight check has to land on DAQ volts for an EOD too: 0.1 mrad
        # is 33.3 crystal V but only 1.67 DAQ V, which is inside the limit.
        setvoltage(crystal, 0.0, 0.0)
        @test length(gridscan(crystal, 0.1, 3; units=:angle, settle=0.0)) == 9
        @test_throws ArgumentError gridscan(crystal, 1.0, 5; units=:angle, settle=0.0)

        setvoltage(crystal, 5.0, 0.0)
        attrs, _, _ = export_state(crystal)
        @test attrs["amplifier_gain"] == 20.0
        @test attrs["calibration_basis"] == "crystal"
        @test isapprox(attrs["crystal_voltage_x"], -100.0)
    end

    @testset "Backends" begin
        # Range table: pure arithmetic, no device of any kind.
        @test MC.rangelimits(PLUSMINUS10) == (-10.0, 10.0)
        @test MC.rangelimits(PLUSMINUS2_5) == (-2.5, 2.5)
        @test MC.rangelimits(ZEROTOFIVE) == (0.0, 5.0)

        # The NI backend is constructed without touching a card: it only records the
        # channel names, and its tasks are created by initialize, so writing before that
        # is refused rather than reaching NI-DAQmx.
        daq = DAQmxBackend("Dev2/ao0", "Dev2/ao1"; vmin=-10.0, vmax=10.0)
        @test BeamSteeringInterface.backend_limits(daq) == ((-10.0, 10.0), (-10.0, 10.0))
        @test_throws ArgumentError BeamSteeringInterface.write_voltages!(daq, 1.0, 1.0)
        @test_throws ArgumentError DAQmxBackend("Dev2/ao0", "Dev2/ao0")
        @test_throws ArgumentError DAQmxBackend("Dev2/ao0", "Dev2/ao1"; vmin=5.0, vmax=-5.0)

        # `Triggerscope4()` needs a serial port the host lists, so these use `fake_triggerscope()`, a
        # Triggerscope4 on a never-opened port (see beam_steering_fake_backend.jl).
        scope = fake_triggerscope()

        # 16-bit DAC: the finest addressable step is the range span / 65535.
        @test isapprox(MC.min_voltage_step(TriggerscopeBackend(scope; range=PLUSMINUS10)), 20.0 / 65535)
        @test isapprox(MC.min_voltage_step(TriggerscopeBackend(scope; range=PLUSMINUS2_5)), 5.0 / 65535)

        @test BeamSteeringInterface.backend_limits(
            TriggerscopeBackend(scope; range=PLUSMINUS5)) == ((-5.0, 5.0), (-5.0, 5.0))
        @test_throws ArgumentError TriggerscopeBackend(scope; x_channel=3, y_channel=3)
        @test_throws ArgumentError TriggerscopeBackend(scope; x_channel=99)
    end
end

@testset "Beam steering stubs throw" begin
    bare = _BareBackend()
    @test_throws "not implemented" BeamSteeringInterface.write_voltages!(bare, 0.0, 0.0)
    @test_throws "not implemented" BeamSteeringInterface.openbackend!(bare)
    @test_throws "not implemented" BeamSteeringInterface.closebackend!(bare)
    # A backend that cannot report its range must be given explicit limits rather than
    # silently defaulting to something the hardware may not be able to produce.
    @test BeamSteeringInterface.backend_limits(bare) === nothing
    @test_throws ArgumentError Galvo(bare)
end

@testset "EOD negative zero" begin
    # An inverting amplifier turns a commanded 0 V into -0.0, which displays as "-0.0 V"
    # and gets saved that way. The conversions normalise it.
    eod = EOD(RecordingBackend(), amplifier_gain=20.0, invert=true, max_crystal_volts=150.0,
        xlimits=(-7.5, 7.5), ylimits=(-7.5, 7.5))
    initialize(eod)
    @test !signbit(MC.tocrystal(eod, 0.0))
    @test !signbit(MC.todaq(eod, 0.0))
    @test all(!signbit, getcrystalvoltage(eod))
    attrs, _, _ = export_state(eod)
    @test !signbit(attrs["crystal_voltage_x"])
    # the sign of a real value is of course untouched
    @test MC.tocrystal(eod, 1.0) == -20.0
    @test MC.todaq(eod, -20.0) == 1.0
end

@testset "Beam steering limits" begin
    # An explicit limit the backend cannot produce is refused, not warned about: on a
    # Triggerscope it would go out as a DAC code outside the 16-bit protocol.
    @test_throws ArgumentError Galvo(RecordingBackend(), xlimits=(-11.0, 2.0), ylimits=(-2.0, 2.0))
    @test_throws ArgumentError Galvo(RecordingBackend(), xlimits=(-2.0, 2.0), ylimits=(-2.0, 10.5))
    @test_throws ArgumentError Galvo(RecordingBackend(), xlimits=(2.0, -2.0))
    @test Galvo(RecordingBackend()).xlimits == (-10.0, 10.0)

    # A quantizing backend's limits move inward onto its grid, so rounding a command to the
    # nearest code cannot cross a limit. One narrower than a step holds nothing and throws.
    g = Galvo(QuantizedBackend(), xlimits=(-1.1, 1.1), ylimits=(-2.0, 2.0))
    @test g.xlimits == (-1.0, 1.0)
    @test g.ylimits == (-2.0, 2.0)
    @test_throws ArgumentError Galvo(QuantizedBackend(), xlimits=(0.05, 0.2))
end

@testset "EOD crystal ceiling" begin
    # Optional: the package imposes no ceiling, so without one the limits are the backend's range.
    # A ceiling that is given must make sense.
    @test_throws ArgumentError EOD(RecordingBackend(), max_crystal_volts=0.0)
    @test_throws ArgumentError EOD(RecordingBackend(), max_crystal_volts=-150.0)

    # Omitted limits are the backend range narrowed to the ceiling, in DAQ volts.
    eod = EOD(RecordingBackend(), amplifier_gain=20.0, invert=true, max_crystal_volts=150.0)
    @test eod.xlimits == (-7.5, 7.5) && eod.ylimits == (-7.5, 7.5)
    @test MC.crystal_limits(eod) == ((-150.0, 150.0), (-150.0, 150.0))

    # Explicit limits beyond the ceiling throw; inside it they are kept.
    @test_throws ArgumentError EOD(RecordingBackend(), max_crystal_volts=150.0, xlimits=(-8.0, 8.0))
    @test EOD(RecordingBackend(), max_crystal_volts=150.0, xlimits=(-2.0, 5.0)).xlimits == (-2.0, 5.0)

    # And it is enforced: 160 crystal V needs 8 DAQ V, past the 7.5 V the ceiling allows.
    initialize(eod)
    @test_throws ArgumentError setcrystalvoltage(eod, 160.0, 0.0)
    @test getvoltage(eod) == (0.0, 0.0)
    @test export_state(eod)[1]["max_crystal_volts"] == 150.0
end

@testset "Beam steering lifecycle" begin
    b = RecordingBackend()
    galvo = Galvo(b, xlimits=(-2.0, 2.0), ylimits=(-2.0, 2.0))
    @test shutdown(galvo) === nothing          # not initialized: nothing to release
    @test b.closed == 0

    initialize(galvo)
    @test_throws ArgumentError initialize(galvo)   # a second initialize would re-open the backend
    @test b.opened == 1
    shutdown(galvo)
    @test !galvo.isopen && b.closed == 1
    initialize(galvo)                              # and after shutdown it can be opened again
    @test b.opened == 2
    shutdown(galvo)
end

@testset "Beam steering partial failures" begin
    # X went out and Y did not: the axes are somewhere unknown, so the record says NaN
    # rather than keeping the previous pair.
    b = FailingBackend()
    galvo = Galvo(b, xlimits=(-2.0, 2.0), ylimits=(-2.0, 2.0))
    initialize(galvo)
    setvoltage(galvo, 0.5, 0.5)
    b.fail_y = true
    @test_throws ErrorException setvoltage(galvo, 1.0, 1.0)
    @test b.writes[end] == (:x, 1.0)
    @test all(isnan, getvoltage(galvo))
    @test all(isnan, getangle(galvo))
    b.fail_y = false
    setvoltage(galvo, 0.25, 0.25)                  # the next good write makes it known again
    @test getvoltage(galvo) == (0.25, 0.25)

    # A failed park throws from shutdown after the backend is released, and the record
    # says NaN rather than (0, 0).
    b.fail_park = true
    @test_throws ErrorException shutdown(galvo)
    @test b.closed == 1
    @test !galvo.isopen
    @test all(isnan, getvoltage(galvo))

    # A scan that fails partway still goes back to where it started, and throws.
    b2 = RecordingBackend()
    g2 = Galvo(b2, xlimits=(-2.0, 2.0), ylimits=(-2.0, 2.0))
    initialize(g2)
    setvoltage(g2, 0.5, -0.5)
    calls = Ref(0)
    @test_throws ErrorException gridscan(g2, 0.1, 3; settle=0.0) do dev, x, y
        (calls[] += 1) == 3 && error("fake camera failure")
        nothing
    end
    @test calls[] == 3
    @test getvoltage(g2) == (0.5, -0.5)
    @test b2.writes[end] == (0.5, -0.5)
end

@testset "Triggerscope backend limits" begin
    scope = fake_triggerscope()
    begin
        # Snapped limits sit on whole DAC codes, so every voltage inside them rounds to a
        # code inside them.
        tb = TriggerscopeBackend(scope; range=PLUSMINUS10)
        step = MC.min_voltage_step(tb)
        lo, hi = MC.snap_limits(tb, (-1.0, 1.0))
        @test -1.0 <= lo && hi <= 1.0
        @test isapprox((lo + 10.0) / step, round((lo + 10.0) / step); atol=1e-6)
        @test isapprox((hi + 10.0) / step, round((hi + 10.0) / step); atol=1e-6)
        @test MC.snap_limits(tb, (-10.0, 10.0))[1] == -10.0
        @test isapprox(MC.snap_limits(tb, (-10.0, 10.0))[2], 10.0)

        # A ±2.5 V Triggerscope cannot take ±10 V limits; this was a warning, and sent
        # DAC1,98302 for 5 V.
        @test_throws ArgumentError Galvo(TriggerscopeBackend(scope; range=PLUSMINUS2_5),
            xlimits=(-10.0, 10.0), ylimits=(-2.0, 2.0))
    end
end

@testset "Beam steering state before the first write" begin
    # A new device has written nothing, so where its axes are is unknown, not (0, 0).
    galvo = Galvo(RecordingBackend())
    eod = EOD(RecordingBackend())
    for dev in (galvo, eod)
        @test all(isnan, getvoltage(dev))
        @test all(isnan, getangle(dev))
        initialize(dev)                      # parks both axes at 0 V
        @test getvoltage(dev) == (0.0, 0.0)
    end
end

@testset "Beam steering export_state saves" begin
    # `save_h5` cannot write a Dict in the data slot (an empty one threw "does not have a definite size"),
    # alone or as a child of a system's state.
    galvo = Galvo(RecordingBackend(); unique_id="G")
    eod = EOD(RecordingBackend(); unique_id="E", max_crystal_volts=150.0)
    for dev in (galvo, eod)
        initialize(dev)
        setvoltage(dev, 0.5, -0.25)
    end
    @test export_state(galvo)[2] === nothing
    mktempdir() do dir
        for dev in (galvo, eod)
            path = joinpath(dir, "$(dev.unique_id).h5")
            wait(save_h5(path, export_state(dev)))
            MC.HDF5.h5open(path, "r") do f
                @test read(MC.HDF5.attributes(f["Main"]), "voltage_x") == 0.5
            end
        end
        path = joinpath(dir, "system.h5")
        wait(save_h5(path, (Dict{String,Any}("name" => "system"), nothing,
            Dict{String,Any}("galvo" => export_state(galvo), "eod" => export_state(eod)))))
        MC.HDF5.h5open(path, "r") do f
            @test read(MC.HDF5.attributes(f["Main/eod"]), "voltage_y") == -0.25
            @test read(MC.HDF5.attributes(f["Main/galvo"]), "unique_id") == "G"
        end
    end
end

@testset "EOD ceiling is optional" begin
    eod = EOD(RecordingBackend(), amplifier_gain=20.0, invert=true)
    @test eod.max_crystal_volts === nothing
    # No ceiling: the limits are the backend's range, which is ±200 V on the crystal at gain 20.
    @test eod.xlimits == (-10.0, 10.0) && eod.ylimits == (-10.0, 10.0)
    @test MC.crystal_limits(eod) == ((-200.0, 200.0), (-200.0, 200.0))
    initialize(eod)
    setcrystalvoltage(eod, 180.0, -180.0)
    @test getvoltage(eod) == (-9.0, 9.0)
    @test !haskey(export_state(eod)[1], "max_crystal_volts")

    # What the backend cannot produce stays refused, ceiling or not, and so do limits the caller passes.
    @test_throws ArgumentError setcrystalvoltage(eod, 220.0, 0.0)
    @test_throws ArgumentError EOD(RecordingBackend(), xlimits=(-11.0, 5.0))
    capped = EOD(RecordingBackend(), xlimits=(-2.0, 2.0))
    initialize(capped)
    @test_throws ArgumentError setvoltage(capped, 3.0, 0.0)

    # A ceiling that is passed is still enforced and saved.
    held = EOD(RecordingBackend(), max_crystal_volts=100.0)
    @test held.xlimits == (-5.0, 5.0)
    @test export_state(held)[1]["max_crystal_volts"] == 100.0
end

@testset "Beam steering serializes the two axis writes" begin
    # Each backend write yields between X and Y. Without one lock over both writes and the cache update, two
    # callers interleave: the outputs end at a pair neither asked for while `getvoltage` reports the other's.
    b = SlowBackend()
    galvo = Galvo(b, xlimits=(-5.0, 5.0), ylimits=(-5.0, 5.0))
    initialize(galvo)
    @sync begin
        for k in 1:4
            @async for i in 1:5
                setvoltage(galvo, Float64(k), Float64(-k))
            end
        end
    end
    xs = [v for (axis, v) in b.writes if axis === :x]
    ys = [v for (axis, v) in b.writes if axis === :y]
    @test length(xs) == length(ys) == 20
    @test all(((axis, _),) -> axis === :x, b.writes[1:2:end]) &&
          all(((axis, _),) -> axis === :y, b.writes[2:2:end])   # the pairs never interleave
    @test all(i -> xs[i] == -ys[i], eachindex(xs))
    @test getvoltage(galvo) == (xs[end], ys[end])
end

@testset "Triggerscope reply check" begin
    check = BeamSteeringBackends.check_reply
    @test check("!DAC1,65535", "DAC1,65535") === nothing
    @test check("!DAC1, 65535\r", "DAC1,65535") === nothing        # whitespace is not significant
    for bad in ("", "?", "DAC1,65535", "!DAC2,65535", "!DAC1,6553", "!RANGE1,4", nothing, 3)
        @test_throws ErrorException check(bad, "DAC1,65535")
    end
    @test_throws "did not accept DAC1,65535" check("?", "DAC1,65535")
end

@testset "Triggerscope backend checks the board's reply" begin
    scope = fake_triggerscope()
    function newgalvo()
        FakeBoard.reset!()
        g = Galvo(TriggerscopeBackend(scope; range=PLUSMINUS5, owns_device=false), xlimits=(-4.0, 4.0), ylimits=(-4.0, 4.0))
        initialize(g)
        return g
    end

    # The board echoes everything: open sets both ranges and parks both axes, a move writes X then Y.
    galvo = newgalvo()
    @test FakeBoard.commands == ["RANGE1,3", "RANGE2,3", "DAC1,32768", "DAC2,32768"]
    setvoltage(galvo, 1.0, -1.0)
    @test FakeBoard.commands[end-1:end] == ["DAC1,39321", "DAC2,26214"]
    @test getvoltage(galvo) == (1.0, -1.0)

    # A refused Y write throws, and the pair is recorded as unknown rather than as set.
    push!(FakeBoard.refuse, "DAC2,")
    @test_throws ErrorException setvoltage(galvo, 2.0, 2.0)
    @test all(isnan, getvoltage(galvo))
    empty!(FakeBoard.refuse)

    # A refused park throws from shutdown, after the device is closed.
    push!(FakeBoard.refuse, "DAC1,")
    @test_throws "did not accept DAC1,32768" shutdown(galvo)
    @test !galvo.isopen
    @test all(isnan, getvoltage(galvo))

    # A refused RANGE fails initialize before anything is written, and the device stays closed.
    FakeBoard.reset!()
    push!(FakeBoard.refuse, "RANGE2,")
    g2 = Galvo(TriggerscopeBackend(scope; range=PLUSMINUS5, owns_device=false))
    @test_throws ErrorException initialize(g2)
    @test !g2.isopen && FakeBoard.commands == ["RANGE1,3", "RANGE2,3"]

    # An empty reply is refused the same way.
    FakeBoard.reset!()
    FakeBoard.reply[] = ""
    @test_throws ErrorException initialize(Galvo(TriggerscopeBackend(scope; owns_device=false)))
    FakeBoard.reset!()
end

@testset "NI backend through a Galvo: writes, a failed clear, a retry" begin
    FK = Main.FakeNIDAQmx
    FK.reset!()
    galvo = Galvo(DAQmxBackend("Dev1/ao0", "Dev1/ao1"; vmin=-5.0, vmax=5.0); xlimits=(-4.0, 4.0), ylimits=(-4.0, 4.0))
    initialize(galvo)
    setvoltage(galvo, 1.5, -2.5)

    # Two tasks, one channel each, started once; every write is one scalar on the task of its axis.
    @test FK.names_called()[1:7] == [:DAQmxCreateTask, :DAQmxCreateAOVoltageChan, :DAQmxCreateTask,
        :DAQmxCreateAOVoltageChan, :DAQmxStartTask, :DAQmxStartTask, :DAQmxWriteAnalogScalarF64]
    writes = [(c.args[1], c.args[4]) for c in FK.calls_to(:DAQmxWriteAnalogScalarF64)]
    xh, yh = writes[1][1], writes[2][1]
    @test xh != yh
    @test [w[2] for w in writes] == [0.0, 0.0, 1.5, -2.5]          # park on open, then the move
    @test [w[1] for w in writes] == [xh, yh, xh, yh]
    @test getvoltage(galvo) == (1.5, -2.5)

    # NI refuses to clear one task. Both clears are attempted, shutdown throws, and the task that was not
    # cleared is kept, so the device stays open.
    FK.fail_once[:DAQmxClearTask] = Int32(-200088)
    @test_throws ErrorException shutdown(galvo)
    @test length(FK.calls_to(:DAQmxClearTask)) == 2
    @test galvo.isopen
    @test length(FK.live) == 1
    @test all(isnan, getvoltage(galvo))
    @test [c.args[4] for c in FK.calls_to(:DAQmxWriteAnalogScalarF64)][5:6] == [0.0, 0.0]   # both axes parked

    # The retry releases the one left, and the device closes.
    @test shutdown(galvo) === nothing
    @test isempty(FK.live)
    @test !galvo.isopen
    @test length(FK.calls_to(:DAQmxClearTask)) == 3
    # and it can be opened again
    initialize(galvo)
    @test length(FK.live) == 2
    shutdown(galvo)
    @test isempty(FK.live)

    FK.reset!()
end
