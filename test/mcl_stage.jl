# `MCLStage.initialize` against a fake Madlib.
#
# There is no Madlib library on any build machine. As in `dcam4_fake_sdk.jl`, the one-line library calls the driver
# makes (`_mcl_init`, `_mcl_release`, `_mcl_read`, `_mcl_calibration`, ...) are replaced by methods with the identical
# signature, so the driver's own `initialize`, `shutdown` and reads run against a table of axis positions. The replacements are global and permanent for the
# process, which is why runtests.jl includes this file last. It says nothing about the DLL or the real stage.
module FakeMCL
"The position each axis reads, in microns."
const positions = Dict(1 => 10.0, 2 => 20.0, 3 => 30.0)
"The calibrated range each axis reports."
const write_codes = Dict(1 => Cint(0), 2 => Cint(0), 3 => Cint(0))
const ranges = Dict(1 => 100.0, 2 => 100.0, 3 => 50.0)
"What MCL_InitHandle answers, and how often it was asked."
const init_answer = Ref(1)
const init_calls = Ref(0)
"The handles MCL_ReleaseHandle was given, in order."
const released = Int[]
"How often MCL_ReleaseAllHandles was called."
const released_all = Ref(0)
"What MCL_DeviceAttached answers (1 attached)."
const attached = Ref(1)
"What MCL_MonitorZ answers."
const monitor_z_answer = Ref(30)
end

@eval MicroscopeControl.HardwareImplementations.MadCityLabs begin
    function _mcl_init()
        Main.FakeMCL.init_calls[] += 1
        return Main.FakeMCL.init_answer[]
    end
    _mcl_release(id::Int) = push!(Main.FakeMCL.released, id)
    _mcl_release_all() = (Main.FakeMCL.released_all[] += 1; nothing)
    _mcl_monitor_z(position::Float64, id::Int) = Main.FakeMCL.monitor_z_answer[]
    _mcl_device_attached(wait_ms::Int, id::Int) = Main.FakeMCL.attached[]
    _mcl_read(axis::Int, id::Int) = Main.FakeMCL.positions[axis]
    _mcl_read_z(id::Int) = Main.FakeMCL.positions[3]
    _mcl_calibration(axis::Int, id::Int) = Main.FakeMCL.ranges[axis]
    _mcl_write(position::Float64, axis::Int, id::Int) = Main.FakeMCL.write_codes[axis]
    _mcl_write_z(position::Float64, id::Int) = Main.FakeMCL.write_codes[3]

end

@testset "MCLStage initialize (fake Madlib)" begin
    stage = MicroscopeControl.HardwareImplementations.MadCityLabs.MCLStage()
    @test (stage.targ_x, stage.targ_y, stage.targ_z) == (0.0, 0.0, 0.0)
    @test MicroscopeControl.initialize(stage) == 1
    # The 3D panel's step buttons move to (targ_x, targ_y, targ_z): the targets start where the stage is, so the
    # first X step leaves Y and Z where they are.
    @test (stage.targ_x, stage.targ_y, stage.targ_z) == (10.0, 20.0, 30.0)
    @test (stage.real_x, stage.real_y, stage.real_z) == (10.0, 20.0, 30.0)
    @test stage.range_z == (0.0, 50.0)
    @test (stage.id, stage.connectionstatus) == (1, true)
end

@testset "S5: MCL errors never become positions or accepted targets" begin
    MCL = MicroscopeControl.HardwareImplementations.MadCityLabs
    for axis in 1:3
        stage = MCL.MCLStage(real_x=11.0, real_y=22.0, real_z=33.0,
                             targ_x=11.0, targ_y=22.0, targ_z=33.0)
        old = FakeMCL.positions[axis]
        FakeMCL.positions[axis] = -5.0
        @test_throws "MCL_DEV_NOT_READY" MCL.singleread(stage, axis)
        @test (stage.real_x, stage.real_y, stage.real_z) == (11.0, 22.0, 33.0)
        @test_throws "MCL_DEV_NOT_READY" initialize(stage)
        @test (stage.targ_x, stage.targ_y, stage.targ_z) == (11.0, 22.0, 33.0)
        FakeMCL.positions[axis] = old

        accepted_range = getfield(stage, (:range_x, :range_y, :range_z)[axis])
        old = FakeMCL.ranges[axis]
        FakeMCL.ranges[axis] = -8.0
        @test_throws "MCL_INVALID_HANDLE" MCL.getcalibration(stage, axis)
        @test getfield(stage, (:range_x, :range_y, :range_z)[axis]) == accepted_range
        FakeMCL.ranges[axis] = old

        FakeMCL.write_codes[axis] = Cint(-5)
        @test_throws "MCL_DEV_NOT_READY" MCL.singlewrite(stage, axis, 50.0)
        @test (stage.targ_x, stage.targ_y, stage.targ_z) == (11.0, 22.0, 33.0)
        FakeMCL.write_codes[axis] = Cint(0)
        @test MCL.singlewrite(stage, axis, 50.0) == "MCL_SUCCESS"
        @test getfield(stage, (:targ_x, :targ_y, :targ_z)[axis]) == 50.0
    end
    stage = MCL.MCLStage(real_z=12.0, targ_z=13.0)
    FakeMCL.positions[3] = -7.0
    @test_throws "MCL_INVALID_AXIS" MCL.singlereadZ(stage)
    @test stage.real_z == 12.0
    FakeMCL.positions[3] = 30.0
    FakeMCL.write_codes[3] = Cint(-5)
    @test_throws "MCL_DEV_NOT_READY" MCL.singlewriteZ(stage, 20.0)
    @test stage.targ_z == 13.0
    FakeMCL.write_codes[3] = Cint(0)
end

@testset "MCLStage: a position near zero is not an error code" begin
    MCL = MicroscopeControl.HardwareImplementations.MadCityLabs
    stage = MCL.MCLStage()
    old = FakeMCL.positions[1]
    FakeMCL.positions[1] = -0.005
    @test MCL.singleread(stage, 1) == -0.005
    @test stage.real_x == -0.005
    @test MicroscopeControl.initialize(stage) == 1
    @test stage.targ_x == -0.005
    FakeMCL.positions[1] = -9.0
    @test_throws "unknown error" MCL.singleread(stage, 1)
    @test stage.real_x == -0.005
    FakeMCL.positions[1] = old

    stage = MCL.MCLStage(range_x=(0.0, 100.0))
    FakeMCL.ranges[1] = -0.005
    @test_throws "MCLStage calibration axis 1 failed" MCL.getcalibration(stage, 1)
    @test stage.range_x == (0.0, 100.0)
    FakeMCL.ranges[1] = 100.0
end

@testset "MCLStage handle: one owner, released once" begin
    MCL = MicroscopeControl.HardwareImplementations.MadCityLabs
    empty!(FakeMCL.released)
    FakeMCL.init_answer[] = 1
    FakeMCL.init_calls[] = 0
    stage = MCL.MCLStage()
    @test MicroscopeControl.initialize(stage) == 1

    # A second initialize keeps the live handle: the library is not asked again, so a different answer cannot
    # overwrite the handle held.
    FakeMCL.init_answer[] = 2
    @test MicroscopeControl.initialize(stage) == 1
    @test MCL.inithandle(stage) == 1
    @test (stage.id, stage.connectionstatus) == (1, true)
    @test FakeMCL.init_calls[] == 1

    # isdeviceattached sets the flag to the device's answer and leaves the handle alone; a stage still holding its
    # handle keeps it through another initialize, so shutdown still releases it.
    FakeMCL.attached[] = 0
    @test (@test_logs (:error, "Device Not Attached") MCL.isdeviceattached(stage)) == false
    @test (stage.id, stage.connectionstatus) == (1, false)
    @test MicroscopeControl.initialize(stage) == 1
    @test FakeMCL.init_calls[] == 1
    FakeMCL.attached[] = 1
    @test (@test_logs (:info, "Device Attached") MCL.isdeviceattached(stage)) == true
    @test (stage.id, stage.connectionstatus) == (1, true)

    # shutdown releases the handle once and clears the id and the flag; a second shutdown releases nothing.
    @test shutdown(stage) === nothing
    @test FakeMCL.released == [1]
    @test (stage.id, stage.connectionstatus) == (0, false)
    shutdown(stage)
    @test FakeMCL.released == [1]

    # No stage found: logged, returned as 0, nothing held, nothing to release.
    FakeMCL.init_answer[] = 0
    @test_logs (:info, "Initializing stage") (:error, "Stage Not Found") (:error, "Stage failed to initialize") begin
        @test MicroscopeControl.initialize(stage) == 0
    end
    @test (stage.id, stage.connectionstatus) == (0, false)
    shutdown(stage)
    @test FakeMCL.released == [1]

    # An initialize that fails after taking the handle releases it, so a retry can take it again.
    FakeMCL.init_answer[] = 3
    FakeMCL.positions[2] = -5.0
    @test_throws "MCL_DEV_NOT_READY" MicroscopeControl.initialize(stage)
    @test FakeMCL.released == [1, 3]
    @test (stage.id, stage.connectionstatus) == (0, false)
    FakeMCL.positions[2] = 20.0
    @test MicroscopeControl.initialize(stage) == 3
    @test (stage.id, stage.connectionstatus) == (3, true)

    # releaseallhandles releases every handle and leaves this stage clear.
    MCL.releaseallhandles(stage)
    @test (stage.id, stage.connectionstatus) == (0, false)
    @test FakeMCL.released == [1, 3, 3]
    @test FakeMCL.released_all[] == 1
    FakeMCL.init_answer[] = 1
end

@testset "MCLStage: a bad axis throws and changes nothing" begin
    MCL = MicroscopeControl.HardwareImplementations.MadCityLabs
    stage = MCL.MCLStage(real_x=1.0, real_y=2.0, real_z=3.0, targ_x=4.0, targ_y=5.0, targ_z=6.0,
                         range_x=(0.0, 7.0), range_y=(0.0, 8.0), range_z=(0.0, 9.0))
    before = [getfield(stage, f) for f in fieldnames(MCL.MCLStage)]
    for axis in (0, 4, -1)
        @test_throws ArgumentError MCL.singleread(stage, axis)
        @test_throws ArgumentError MCL.singlewrite(stage, axis, 5.0)
        @test_throws ArgumentError MCL.getcalibration(stage, axis)
    end
    @test [getfield(stage, f) for f in fieldnames(MCL.MCLStage)] == before
end

@testset "MCLStage: the Z-only calls and monitorZ keep the same checks" begin
    MCL = MicroscopeControl.HardwareImplementations.MadCityLabs
    stage = MCL.MCLStage(real_z=12.0, targ_z=13.0)
    @test MCL.singlereadZ(stage) == 30.0
    @test stage.real_z == 30.0
    @test MCL.singlewriteZ(stage, 20.0) == "MCL_SUCCESS"
    @test stage.targ_z == 20.0
    @test MCL.move_to_z(stage, 21.0) == "MCL_SUCCESS"
    @test stage.targ_z == 21.0
    @test MCL.get_z_position(stage) == 30.0

    FakeMCL.monitor_z_answer[] = 25
    @test MCL.monitorZ(stage, 24.0) == 25
    @test (stage.targ_z, stage.real_z) == (24.0, 25.0)
    FakeMCL.monitor_z_answer[] = -5
    @test_throws "MCL_DEV_NOT_READY" MCL.monitorZ(stage, 26.0)
    @test (stage.targ_z, stage.real_z) == (24.0, 25.0)
    FakeMCL.monitor_z_answer[] = 30
end
