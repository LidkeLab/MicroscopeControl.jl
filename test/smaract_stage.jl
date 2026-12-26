# The SmarAct MCS2 stage on stand-ins for the vendor library's calls: what each move commands. Whichever of this file and
# `stage_exports.jl` comes first, no call reaches the library: that one replaces the driver's position read as well.
module FakeSmarAct
const moves = Tuple{Int,Int64}[]       # (channel, target in pm), in the order they were commanded
end

@eval MicroscopeControl.HardwareImplementations.MCS2Stage_mod begin
    SA_CTL_SetProperty_i32(dHandle, idx, pkey, value) = SA_CTL_Result_t(0)
    SA_CTL_GetProperty_i32(dHandle, idx, pkey, value, ioArraySize) = (value[] = 0; SA_CTL_Result_t(0))   # standing still
    SA_CTL_GetProperty_i64(dHandle, idx, pkey, value, ioArraySize) = (value[] = 10_000_000; SA_CTL_Result_t(0))
    SA_CTL_Move(dHandle, idx, moveValue, tHandle) = (push!(Main.FakeSmarAct.moves, (Int(idx), moveValue)); SA_CTL_Result_t(0))
    SA_CTL_Stop(dHandle, idx, tHandle) = SA_CTL_Result_t(0)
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
