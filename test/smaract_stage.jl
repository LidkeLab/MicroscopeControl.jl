# The SmarAct MCS2 stage on stand-ins for the vendor library's calls: what each move commands. Whichever of this file and
# `stage_exports.jl` comes first, no call reaches the library: that one replaces the driver's position read as well.
module FakeSmarAct
const moves = Tuple{Int,Int64}[]       # (channel, target in pm), in the order they were commanded
const stops = Int[]                    # channels, in the order they were stopped
const moving = Set{Int}()              # channels that report that they move; a stop ends that
const refusing = Set{Int}()            # channels that refuse a move or a referencing
const at_stop = Ref{Any}(nothing)      # called with the channel at each stop
const REFUSAL = "refused by the stand-in"
answer(ch) = ch in refusing ? 1 : 0
stop!(ch) = (push!(stops, ch); delete!(moving, ch); at_stop[] === nothing || at_stop[](ch))
reset!() = (foreach(empty!, (moves, stops, moving, refusing)); at_stop[] = nothing)
end

@eval MicroscopeControl.HardwareImplementations.MCS2Stage_mod begin
    SA_CTL_SetProperty_i32(dHandle, idx, pkey, value) = SA_CTL_Result_t(0)
    SA_CTL_GetProperty_i32(dHandle, idx, pkey, value, ioArraySize) = 
        (value[] = Int(idx) in Main.FakeSmarAct.moving ? SA_CTL_CH_STATE_BIT_ACTIVELY_MOVING : 0; SA_CTL_Result_t(0))
    SA_CTL_GetProperty_i64(dHandle, idx, pkey, value, ioArraySize) = (value[] = 10_000_000; SA_CTL_Result_t(0))
    SA_CTL_Move(dHandle, idx, moveValue, tHandle) =
        (push!(Main.FakeSmarAct.moves, (Int(idx), moveValue)); SA_CTL_Result_t(Main.FakeSmarAct.answer(Int(idx))))
    SA_CTL_Reference(dHandle, idx, tHandle) = SA_CTL_Result_t(Main.FakeSmarAct.answer(Int(idx)))
    SA_CTL_Stop(dHandle, idx, tHandle) = (Main.FakeSmarAct.stop!(Int(idx)); SA_CTL_Result_t(0))
    SA_CTL_GetResultInfo(result) = pointer(Main.FakeSmarAct.REFUSAL)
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

@testset "SmarAct MCS2: the time limit of a move stops what still moves in it, and no later move" begin
    SA, F = MicroscopeControl.HardwareImplementations.MCS2Stage_mod, FakeSmarAct
    StageInterface = MicroscopeControl.HardwareInterfaces.StageInterface
    quiet(f) = Base.CoreLogging.with_logger(f, Base.CoreLogging.NullLogger())
    caught(f) = try quiet(f); "" catch e sprint(showerror, e isa TaskFailedException ? e.task.exception : e) end
    LIMIT, LONG = 0.3, 60.0
    # the stops sent while `f` runs on a stage whose channels `moving` move, and until well after the short limit
    function stops(f; moving = (0, 1, 2))
        F.reset!()
        stage = MCS2Stage(connectionstatus = true, is_referenced = fill(true, 3))
        union!(F.moving, moving)
        quiet(() -> f(stage))
        sleep(LIMIT + 0.3)
        sent = copy(F.stops)
        @test haskey(StageInterface._STOPPED_SHORT_OF, stage) == !isempty(sent)      # each stop is noted for the panels
        F.reset!()                                                # so that tasks with the long limit end
        return sent
    end
    short(stage) = SA.move_all!(stage, Int64[1, 2, 3]; timeout_s = LIMIT)
    @test stops(short) == [0, 1, 2]
    @test stops(short; moving = (1,)) == [1]                      # the others have arrived, and hold their place
    # a later move in x and y; z is still in the first
    @test stops(s -> (short(s); SA.move_all!(s, Int64[4, 5]; timeout_s = LONG))) == [2]
    # the later move is refused on y: there the first goes on, and x has the limit of the later one
    @test stops(s -> (short(s); push!(F.refusing, 1); @test occursin("refused by the stand-in",
        caught(() -> SA.move_all!(s, Int64[4, 5, 6]; timeout_s = LONG))))) == [1, 2]
    @test stops(s -> (push!(F.refusing, 1); caught(() -> short(s)))) == [0]
    # the later move comes while the channels are being stopped
    @test stops(s -> (F.at_stop[] = ch -> ch == 0 && SA.move_all!(s, Int64[4, 5]; timeout_s = LONG); short(s))) == [0, 2]
    # one channel, and a call that waits
    alone(s) = caught(() -> SA.move_abs!(s, 1, Int64(1); timeout_s = LIMIT))
    @test stops(s -> (@test occursin("stop sent", alone(s)))) == [0]
    function overtaken(s, call)
        first_call = @async call(s)
        yield()
        SA.move_all!(s, Int64[7]; timeout_s = LONG)
        @test occursin("a later move", fetch(first_call))
    end
    @test stops(s -> overtaken(s, alone)) == []
    # referencing and the search for the travel range are moves too
    reference(s) = caught(() -> SA.find_reference!(s, 1))
    @test stops(s -> (short(s); @test reference(s) == "")) == [1, 2]
    @test stops(s -> (short(s); push!(F.refusing, 0); @test occursin("refused by", reference(s)))) == [0, 1, 2]
    @test stops(s -> overtaken(s, s -> caught(() -> SA.find_travel_range!(s, 1; timeout_s = LIMIT)))) == []
end

@testset "SmarAct MCS2: a stop sent by a program is noted for the panels" begin
    SA = MicroscopeControl.HardwareImplementations.MCS2Stage_mod
    from(stage) = MicroscopeControl.HardwareInterfaces.StageInterface._step_from(stage, 3)
    quiet(f) = Base.CoreLogging.with_logger(f, Base.CoreLogging.NullLogger())
    quiet() do
        for (stop, short) in ((stopmotion, (1, 2, 3)), (stop_all!, (1, 2, 3)), (s -> stop_channel!(s, 3), (3,)))
            FakeSmarAct.reset!()
            stage = MCS2Stage(connectionstatus = true)
            move(stage, 70.0, 80.0, 90.0)
            @test from(stage) == (70.0, 80.0, 90.0)
            stop(stage)
            @test FakeSmarAct.stops == collect(short) .- 1
            getposition(stage)                                    # where the stand-in says that it is
            here = (stage.real_x, stage.real_y, stage.real_z)
            @test here != (70.0, 80.0, 90.0)
            @test from(stage) == ntuple(i -> i in short ? here[i] : (70.0, 80.0, 90.0)[i], 3)
            move(stage, 71.0, 81.0, 91.0)
            @test from(stage) == (71.0, 81.0, 91.0)
        end
    end
end
