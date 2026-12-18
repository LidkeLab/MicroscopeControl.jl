# `MCLStage.initialize` against a fake Madlib.
#
# There is no Madlib library on any build machine. As in `dcam4_fake_sdk.jl`, the one-line library calls the driver
# makes (`_mcl_init`, `_mcl_release`, `_mcl_read`, `_mcl_calibration`, ...) are replaced by methods with the identical
# signature, so the driver's own `initialize`, `shutdown` and reads run against a table of axis positions. The replacements are global and permanent for the
# process, which is why runtests.jl includes this file last. It says nothing about the DLL or the real stage.
module FakeMCL
"The position each axis reads, in microns."
const positions = Dict(1 => 10.0, 2 => 20.0, 3 => 30.0)
const write_codes = Dict(1 => Cint(0), 2 => Cint(0), 3 => Cint(0))
"The calibrated range each axis reports."
const ranges = Dict(1 => 100.0, 2 => 100.0, 3 => 50.0)
"What MCL_DeviceAttached answers (1 attached) for a handle that is held."
const attached = Ref(1)
"What MCL_MonitorZ answers for a handle that is held."
const monitor_z_answer = Ref(30)
# The library's handles, as manual section 4.1.1 states: MCL_InitHandle fails, answering 0, while the library holds
# the handle of every attached device. `devices` is how many are attached, `held` the handles taken and not released,
# `events` every handle call in order, and `bad_releases` the releases of a handle that is not held.
const devices = Ref(1)
const next_handle = Ref(1)
const held = Set{Int}()
const events = Tuple[]
const bad_releases = Ref(0)
"Start a library with `n` devices attached and no handle held."
function reset!(n=1)
    devices[] = n
    next_handle[] = 1
    empty!(held)
    empty!(events)
    bad_releases[] = 0
    attached[] = 1
    return nothing
end
function init()
    push!(events, (:init,))
    length(held) < devices[] || return Cint(0)
    handle = next_handle[]
    next_handle[] += 1
    push!(held, handle)
    return Cint(handle)
end
function release(id)
    push!(events, (:release, id))
    id in held ? delete!(held, id) : (bad_releases[] += 1)
    return nothing
end
function release_all()
    push!(events, (:release_all,))
    empty!(held)
    return nothing
end
"The handle calls, in order, without their arguments."
calls() = [first(e) for e in events]
"A read, write or calibration with a handle that is not held answers MCL_INVALID_HANDLE (-8)."
valid(id) = id in held
end

@eval MicroscopeControl.HardwareImplementations.MadCityLabs begin
    _mcl_init() = Main.FakeMCL.init()
    _mcl_release(id::Int) = Main.FakeMCL.release(id)
    _mcl_release_all() = Main.FakeMCL.release_all()
    _mcl_monitor_z(position::Float64, id::Int) = Main.FakeMCL.valid(id) ? Main.FakeMCL.monitor_z_answer[] : -8
    _mcl_device_attached(wait_ms::Int, id::Int) = Main.FakeMCL.valid(id) ? Main.FakeMCL.attached[] : Cint(0)
    _mcl_read(axis::Int, id::Int) = Main.FakeMCL.valid(id) ? Main.FakeMCL.positions[axis] : -8.0
    _mcl_read_z(id::Int) = Main.FakeMCL.valid(id) ? Main.FakeMCL.positions[3] : -8.0
    _mcl_calibration(axis::Int, id::Int) = Main.FakeMCL.valid(id) ? Main.FakeMCL.ranges[axis] : -8.0
    _mcl_write(position::Float64, axis::Int, id::Int) = Main.FakeMCL.valid(id) ? Main.FakeMCL.write_codes[axis] : Cint(-8)
    _mcl_write_z(position::Float64, id::Int) = Main.FakeMCL.valid(id) ? Main.FakeMCL.write_codes[3] : Cint(-8)
end

# A stage that holds a handle of the fake library, without reading anything.
function held_stage(; kwargs...)
    stage = MicroscopeControl.HardwareImplementations.MadCityLabs.MCLStage(; kwargs...)
    MicroscopeControl.HardwareImplementations.MadCityLabs.inithandle(stage)
    return stage
end

@testset "MCLStage initialize (fake Madlib)" begin
    FakeMCL.reset!()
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
        FakeMCL.reset!()
        stage = held_stage(real_x=11.0, real_y=22.0, real_z=33.0,
                           targ_x=11.0, targ_y=22.0, targ_z=33.0)
        old = FakeMCL.positions[axis]
        FakeMCL.positions[axis] = -5.0
        @test_throws "MCL_DEV_NOT_READY" MCL.singleread(stage, axis)
        @test (stage.real_x, stage.real_y, stage.real_z) == (11.0, 22.0, 33.0)
        @test_throws "MCL_DEV_NOT_READY" initialize(stage)
        @test (stage.targ_x, stage.targ_y, stage.targ_z) == (11.0, 22.0, 33.0)
        FakeMCL.positions[axis] = old
        MCL.inithandle(stage)                      # the failed initialize released the handle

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
    FakeMCL.reset!()
    stage = held_stage(real_z=12.0, targ_z=13.0)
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
    FakeMCL.reset!()
    stage = held_stage()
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

    FakeMCL.reset!()
    stage = held_stage(range_x=(0.0, 100.0))
    FakeMCL.ranges[1] = -0.005
    @test_throws "MCLStage calibration axis 1 failed" MCL.getcalibration(stage, 1)
    @test stage.range_x == (0.0, 100.0)
    FakeMCL.ranges[1] = 100.0
end

@testset "MCLStage handle: one owner, released once" begin
    MCL = MicroscopeControl.HardwareImplementations.MadCityLabs
    FakeMCL.reset!()
    stage = MCL.MCLStage()
    @test MicroscopeControl.initialize(stage) === Cint(1)

    # A second initialize keeps the live handle: the library is not asked again (the device is taken, so it would
    # answer 0), and the range and position are read again.
    FakeMCL.positions[1] = 11.0
    @test MicroscopeControl.initialize(stage) === Cint(1)
    @test MCL.inithandle(stage) === Cint(1)
    @test (stage.id, stage.connectionstatus) == (1, true)
    @test (stage.targ_x, stage.real_x) == (11.0, 11.0)
    @test FakeMCL.calls() == [:init]
    FakeMCL.positions[1] = 10.0

    # isdeviceattached sets the flag to the device's answer and leaves the handle alone.
    FakeMCL.attached[] = 0
    @test (@test_logs (:error, "Device Not Attached") MCL.isdeviceattached(stage)) == false
    @test (stage.id, stage.connectionstatus) == (1, false)
    FakeMCL.attached[] = 1
    @test (@test_logs (:info, "Device Attached") MCL.isdeviceattached(stage)) == true
    @test (stage.id, stage.connectionstatus) == (1, true)

    # shutdown releases the handle once and clears the id and the flag; a second shutdown releases nothing.
    @test shutdown(stage) === nothing
    @test FakeMCL.calls() == [:init, :release]
    @test (stage.id, stage.connectionstatus) == (0, false)
    shutdown(stage)
    @test FakeMCL.calls() == [:init, :release]
    @test FakeMCL.bad_releases[] == 0

    # A stage reported absent still holds its handle, so shutdown releases it without the device coming back.
    @test MicroscopeControl.initialize(stage) === Cint(2)
    FakeMCL.attached[] = 0
    @test (@test_logs (:error, "Device Not Attached") MCL.isdeviceattached(stage)) == false
    @test (stage.id, stage.connectionstatus) == (2, false)
    shutdown(stage)
    @test (stage.id, stage.connectionstatus) == (0, false)
    @test 2 ∉ FakeMCL.held
    @test FakeMCL.bad_releases[] == 0
    FakeMCL.attached[] = 1

    # No stage found: the library answers 0 while the device is held. Logged, returned as a Cint 0, the flag and id
    # cleared even where the stage said it was connected, nothing to release.
    other = held_stage()
    empty!(FakeMCL.events)
    stage = MCL.MCLStage(connectionstatus=true)
    @test_logs (:info, "Initializing stage") (:error, "Stage Not Found") (:error, "Stage failed to initialize") begin
        @test MicroscopeControl.initialize(stage) === Cint(0)
    end
    @test (stage.id, stage.connectionstatus) == (0, false)
    stage.connectionstatus = true
    @test_logs (:error, "Stage Not Found") @test MCL.inithandle(stage) === Cint(0)
    @test (stage.id, stage.connectionstatus) == (0, false)
    shutdown(stage)
    @test FakeMCL.calls() == [:init, :init]
    @test FakeMCL.bad_releases[] == 0
    shutdown(other)

    # An initialize that fails after taking the handle releases it, so a retry can take it again.
    FakeMCL.reset!()
    FakeMCL.positions[2] = -5.0
    @test_throws "MCL_DEV_NOT_READY" MicroscopeControl.initialize(stage)
    @test FakeMCL.calls() == [:init, :release]
    @test isempty(FakeMCL.held)
    @test (stage.id, stage.connectionstatus) == (0, false)
    FakeMCL.positions[2] = 20.0
    @test MicroscopeControl.initialize(stage) === Cint(2)
    @test (stage.id, stage.connectionstatus) == (2, true)
    shutdown(stage)
end

@testset "MCLStage handle: the library's handles belong to the process" begin
    MCL = MicroscopeControl.HardwareImplementations.MadCityLabs

    # 1. inithandle, then initialize: the reads still run, so the targets start where the stage is.
    FakeMCL.reset!()
    stage = MCL.MCLStage()
    MCL.inithandle(stage)
    @test MicroscopeControl.initialize(stage) === Cint(1)
    @test (stage.targ_x, stage.targ_y, stage.targ_z) == (10.0, 20.0, 30.0)
    @test stage.range_z == (0.0, 50.0)
    @test FakeMCL.calls() == [:init]

    # 2. A stage built with an id it never took is not holding it: initialize asks the library and reads.
    FakeMCL.reset!()
    stage = MCL.MCLStage(id=5)
    @test MicroscopeControl.initialize(stage) === Cint(1)
    @test (stage.id, stage.connectionstatus) == (1, true)
    @test (stage.targ_x, stage.targ_y, stage.targ_z) == (10.0, 20.0, 30.0)
    @test FakeMCL.calls() == [:init]

    # 3. The device was reported absent while the handle is held: initialize does not report success and leave the
    # flag false; it keeps the handle, reads, and sets the flag.
    FakeMCL.reset!()
    stage = MCL.MCLStage()
    MicroscopeControl.initialize(stage)
    FakeMCL.attached[] = 0
    @test (@test_logs (:error, "Device Not Attached") MCL.isdeviceattached(stage)) == false
    @test (stage.id, stage.connectionstatus) == (1, false)
    FakeMCL.attached[] = 1
    stage.targ_x = 0.0
    @test MicroscopeControl.initialize(stage) === Cint(1)
    @test (stage.id, stage.connectionstatus, stage.targ_x) == (1, true, 10.0)
    @test FakeMCL.calls() == [:init]

    # 4. Two stages, then releaseallhandles(A): the library releases every handle, so B no longer holds its handle
    # and its initialize takes a new one. One release-all, no single release.
    FakeMCL.reset!(2)
    a, b = MCL.MCLStage(), MCL.MCLStage()
    @test MicroscopeControl.initialize(a) === Cint(1)
    @test MicroscopeControl.initialize(b) === Cint(2)
    empty!(FakeMCL.events)
    MCL.releaseallhandles(a)
    @test FakeMCL.calls() == [:release_all]
    @test isempty(FakeMCL.held)
    @test (a.id, a.connectionstatus) == (0, false)
    @test (b.id, b.connectionstatus) == (0, false)
    @test MicroscopeControl.initialize(b) === Cint(3)
    @test (b.id, b.connectionstatus) == (3, true)
    @test (b.targ_x, b.targ_y, b.targ_z) == (10.0, 20.0, 30.0)
    shutdown(b)
    shutdown(a)
    @test FakeMCL.bad_releases[] == 0
    @test FakeMCL.calls() == [:release_all, :init, :release]

    # A handle the caller took with a library call of its own and put in `id` (the driver wraps no by-serial call)
    # is released by shutdown, once; a release-all by another stage does not know it and leaves its id alone.
    FakeMCL.reset!(2)
    own = MCL.MCLStage(id=Int(FakeMCL.init()))
    other = held_stage()
    MCL.releaseallhandles(other)
    @test (own.id, other.id) == (1, 0)
    FakeMCL.reset!()
    own = MCL.MCLStage(id=Int(FakeMCL.init()))
    @test MCL.singleread(own, 1) == 10.0
    shutdown(own)
    @test isempty(FakeMCL.held) && own.id == 0
    shutdown(own)
    @test FakeMCL.calls() == [:init, :release]
    @test FakeMCL.bad_releases[] == 0

    # Two stages hold two different handles, and each releases its own.
    FakeMCL.reset!(2)
    a, b = held_stage(), held_stage()
    @test (a.id, b.id) == (1, 2)
    shutdown(a)
    @test FakeMCL.held == Set([2])
    shutdown(b)
    @test isempty(FakeMCL.held)
    FakeMCL.reset!()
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
    FakeMCL.reset!()
    stage = held_stage(real_z=12.0, targ_z=13.0)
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

FakeMCL.reset!()
