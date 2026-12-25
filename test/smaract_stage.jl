# The SmarAct MCS2 stage on stand-ins for the vendor library's calls: what each move commands. Whichever of this file and
# `stage_exports.jl` comes first, no call reaches the library: that one replaces the driver's position read as well.
module FakeSmarAct
const moves = Tuple{Int,Int64}[]       # (channel, target in pm), in the order they were commanded
const stops = Int[]                    # channels, in the order they were stopped
const moving = Ref(false)              # whether every channel reports that it is moving
end

@eval MicroscopeControl.HardwareImplementations.MCS2Stage_mod begin
    SA_CTL_SetProperty_i32(dHandle, idx, pkey, value) = SA_CTL_Result_t(0)
    SA_CTL_GetProperty_i32(dHandle, idx, pkey, value, ioArraySize) = 
        (value[] = Main.FakeSmarAct.moving[] ? SA_CTL_CH_STATE_BIT_ACTIVELY_MOVING : 0; SA_CTL_Result_t(0))
    SA_CTL_GetProperty_i64(dHandle, idx, pkey, value, ioArraySize) = (value[] = 10_000_000; SA_CTL_Result_t(0))
    SA_CTL_Move(dHandle, idx, moveValue, tHandle) = (push!(Main.FakeSmarAct.moves, (Int(idx), moveValue)); SA_CTL_Result_t(0))
    SA_CTL_Stop(dHandle, idx, tHandle) = (push!(Main.FakeSmarAct.stops, Int(idx)); SA_CTL_Result_t(0))
end

@testset "SmarAct MCS2: a move commands the axes it names" begin
    moves = FakeSmarAct.moves
    commanded(f) = (empty!(moves); Base.CoreLogging.with_logger(f, Base.CoreLogging.NullLogger()); copy(moves))
    um(x) = round(Int64, x * 1e6)
    stage = MCS2Stage(connectionstatus = true, pos_pm = Int64[0, 0, um(10)])
    @test commanded(() -> move(stage, 1.0, 2.0, 80.0)) == [(0, um(1)), (1, um(2)), (2, um(80))]
    # z was last read at 10 um and is on its way to 80 um: a move in x and y leaves it alone
    @test commanded(() -> move(stage, 5.0, 6.0)) == [(0, um(5)), (1, um(6))]
    @test (stage.targ_x, stage.targ_y, stage.targ_z) == (5.0, 6.0, 80.0)
    # a channel without a positioner is skipped, and home moves every axis
    stage.connected[2] = false
    @test commanded(() -> move(stage, 7.0, 8.0)) == [(0, um(7))]
    stage.connected[2] = true
    @test commanded(() -> home(stage)) == [(0, 0), (1, 0), (2, 0)]
    # a stage with two channels
    flat = MCS2Stage(connectionstatus = true, n_channels = 2, channel_ids = Int32[0, 1], pos_pm = zeros(Int64, 2), dimensions = 2)
    @test commanded(() -> move(flat, 3.0, 4.0)) == [(0, um(3)), (1, um(4))]
end

@testset "SmarAct MCS2: the time limit of a move does not stop a later one" begin
    SA = MicroscopeControl.HardwareImplementations.MCS2Stage_mod
    quiet(f) = Base.CoreLogging.with_logger(f, Base.CoreLogging.NullLogger())
    F = FakeSmarAct
    stage = MCS2Stage(connectionstatus = true)
    empty!(F.stops)
    F.moving[] = true
    quiet() do
        SA.move_all!(stage, Int64[1, 2, 3]; timeout_s = 0.3)
        SA.move_all!(stage, Int64[4, 5]; timeout_s = 60.0)        # x and y have a new target, z is still in the first move
        @test timedwait(() -> !isempty(F.stops), 10.0; pollint = 0.01) === :ok
        sleep(0.2)
    end
    @test F.stops == [2]
    F.moving[] = false                                            # the second move arrives
    # one channel, moved again while the first call still waits
    empty!(F.stops)
    F.moving[] = true
    quiet() do
        first_move = @async SA.move_abs!(stage, 1, Int64(1); timeout_s = 0.3)
        yield()
        SA.move_all!(stage, Int64[7]; timeout_s = 60.0)
        @test_throws TaskFailedException wait(first_move)
    end
    @test isempty(F.stops)
    F.moving[] = false
end

@testset "SmarAct MCS2: a stop sent by a program is noted for the panels" begin
    SA = MicroscopeControl.HardwareImplementations.MCS2Stage_mod
    from(stage) = MicroscopeControl.HardwareInterfaces.StageInterface._step_from(stage, 3)
    quiet(f) = Base.CoreLogging.with_logger(f, Base.CoreLogging.NullLogger())
    quiet() do
        for (stop, short) in ((stopmotion, (1, 2, 3)), (stop_all!, (1, 2, 3)), (s -> stop_channel!(s, 3), (3,)))
            stage = MCS2Stage(connectionstatus = true)
            move(stage, 70.0, 80.0, 90.0)
            @test from(stage) == (70.0, 80.0, 90.0)
            stop(stage)
            getposition(stage)                                    # where the stand-in says that it is
            here = (stage.real_x, stage.real_y, stage.real_z)
            @test here != (70.0, 80.0, 90.0)
            @test from(stage) == ntuple(i -> i in short ? here[i] : (70.0, 80.0, 90.0)[i], 3)
            move(stage, 71.0, 81.0, 91.0)
            @test from(stage) == (71.0, 81.0, 91.0)
        end
    end
end
