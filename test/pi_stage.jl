# PIStage against the fake GCS2 library in `pi_stage_fake_sdk.jl`: initialize's
# ordering and cleanup, and shutdown's id handling. No hardware.
@testset "PI stage (fake GCS2)" begin
    PI = MicroscopeControl.HardwareImplementations.PI
    F = Main.FakePIStage
    ncalls(op) = count(==(op), F.calls)
    saved_timeout = PI.REFERENCE_TIMEOUT_S[]
    PI.REFERENCE_TIMEOUT_S[] = 0.3

    try
        @testset "never-initialized stage has no id" begin
            F.reset!()
            stage = PIStage()
            @test stage.id == -1
            shutdown(stage)
            @test ncalls("PI_CloseConnection") == 0
        end

        @testset "successful initialize" begin
            F.reset!()
            F.not_ready_polls[] = 2
            F.unreferenced_polls[] = 2
            push!(F.connect_ids, 5)
            stage = PIStage()
            seen = Ref{Any}(nothing)
            F.frf_hook[] = () -> (seen[] = stage.connectionstatus)
            initialize(stage)
            @test stage.connectionstatus
            @test stage.id == 5
            @test seen[] == false
            iFRF = findfirst(==("PI_FRF"), F.calls)
            @test iFRF < findfirst(==("PI_IsControllerReady"), F.calls)
            @test findlast(==("PI_IsControllerReady"), F.calls) < findfirst(==("PI_qFRF"), F.calls)
            @test stage.range_x == (0.0, 25.0)
            @test stage.range_y == (0.0, 25.0)
            @test ncalls("PI_IsControllerReady") == 3
            # The position is read last, after the velocity is set.
            @test findlast(==("PI_qVEL"), F.calls) < findfirst(==("PI_qPOS"), F.calls)
            @test ncalls("PI_qPOS") == 1 && F.calls[end] == "PI_qPOS"
        end

        @testset "connect: the one controller's description as a String; two controllers are refused by name" begin
            F.reset!()
            F.enum_bytes[] = UInt8[codeunits("first-ctrl\nsecond-ctrl\n")..., 0x00]
            F.enum_count[] = 2
            stage = PIStage()
            @test_throws "2 PI C-867 controllers found (first-ctrl; second-ctrl)" initialize(stage)
            @test F.calls == ["PI_EnumerateUSB"]   # nothing was connected to, and nothing moved
            @test !stage.connectionstatus && stage.id == -1

            # One controller: the description ends at the first NUL, without the line break before it.
            F.reset!()
            F.enum_bytes[] = UInt8[codeunits("only-ctrl\n")..., 0x00, codeunits("left over")...]
            F.enum_count[] = 1
            push!(F.connect_ids, 5)
            initialize(PIStage())
            @test F.connect_args == ["only-ctrl"]
            @test F.connect_args[1] isa String
        end

        @testset "initialize starts the targets at the stage's position" begin
            F.reset!()
            push!(F.connect_ids, 5)
            F.position .= (3.0, 20.0)
            stage = PIStage()
            initialize(stage)
            @test F.qpos_queries == [(5, "1 2")]   # this controller, X then Y
            @test (stage.real_x, stage.real_y) == (3.0, 20.0)
            @test (stage.targ_x, stage.targ_y) == (3.0, 20.0)
            # The stage panel's X step moves to (targ_x, targ_y): Y must stay where it was.
            stage.targ_x += 1.0
            move(stage, stage.targ_x, stage.targ_y)
            @test F.moves == [("1 2", [4.0, 20.0])]
        end

        @testset "position read fails" begin
            F.reset!()
            push!(F.connect_ids, 5)
            F.fail!("PI_qPOS")
            stage = PIStage()
            @test_throws "position unknown" initialize(stage)
            @test ncalls("PI_CloseConnection") == 1
            @test !stage.connectionstatus
            @test stage.id == -1
        end

        @testset "refused PI_FRF" begin
            F.reset!()
            push!(F.connect_ids, 5)
            F.fail!("PI_FRF")
            stage = PIStage()
            @test_throws ErrorException initialize(stage)
            @test ncalls("PI_CloseConnection") == 1
            @test !stage.connectionstatus
            @test stage.id == -1
        end

        @testset "controller never ready" begin
            F.reset!()
            push!(F.connect_ids, 5)
            F.not_ready_polls[] = typemax(Int)
            stage = PIStage()
            @test_throws "not ready" initialize(stage)
            @test ncalls("PI_CloseConnection") == 1
            @test !stage.connectionstatus
        end

        @testset "axes never referenced" begin
            F.reset!()
            push!(F.connect_ids, 5)
            F.unreferenced_polls[] = typemax(Int)
            stage = PIStage()
            @test_throws "not referenced" initialize(stage)
            @test ncalls("PI_CloseConnection") == 1
            @test !stage.connectionstatus
        end

        @testset "throw after the reference" begin
            F.reset!()
            push!(F.connect_ids, 5)
            F.throw!("PI_qTMN")
            stage = PIStage()
            @test_throws "PI_qTMN threw" initialize(stage)
            @test ncalls("PI_CloseConnection") == 1
            @test !stage.connectionstatus
        end

        @testset "failed close keeps the id; a retry reclaims it" begin
            F.reset!()
            push!(F.connect_ids, 5)
            F.fail!("PI_FRF")
            F.close_leaves_open[] = true
            stage = PIStage()
            @test_throws ErrorException initialize(stage)
            @test !stage.connectionstatus
            @test stage.id == 5
            F.close_leaves_open[] = false
            delete!(F.failing, "PI_FRF")
            push!(F.connect_ids, 6)
            empty!(F.calls)
            initialize(stage)
            @test stage.connectionstatus
            @test stage.id == 6
            @test findfirst(==("PI_CloseConnection"), F.calls) < findfirst(==("PI_EnumerateUSB"), F.calls)
        end

        @testset "reclaim fails: no reconnect" begin
            F.reset!()
            push!(F.connect_ids, 5)
            F.fail!("PI_FRF")
            F.close_leaves_open[] = true
            stage = PIStage()
            @test_throws ErrorException initialize(stage)
            @test stage.id == 5
            empty!(F.calls)
            initialize(stage)
            @test !stage.connectionstatus
            @test stage.id == 5
            @test ncalls("PI_EnumerateUSB") == 0
        end

        @testset "controller-ready query fails" begin
            F.reset!()
            push!(F.connect_ids, 5)
            F.fail!("PI_IsControllerReady")
            stage = PIStage()
            @test_throws "PI_IsControllerReady failed" initialize(stage)
            @test ncalls("PI_CloseConnection") == 1
            @test !stage.connectionstatus
            @test stage.id == -1
        end

        @testset "nothing enumerated" begin
            F.reset!()
            F.enum_count[] = 0
            stage = PIStage()
            @test initialize(stage) === nothing
            @test !stage.connectionstatus
            @test stage.id == -1
            @test ncalls("PI_ConnectUSB") == 0
        end

        @testset "connect fails" begin
            F.reset!()
            push!(F.connect_ids, -1)
            stage = PIStage()
            @test initialize(stage) === nothing
            @test !stage.connectionstatus
            @test stage.id == -1
            @test ncalls("PI_SVO") == 0
        end

        @testset "range read fails" begin
            for op in ("PI_qTMN", "PI_qTMX")
                F.reset!()
                push!(F.connect_ids, 5)
                F.fail!(op)
                stage = PIStage()
                @test_throws "travel range unknown" initialize(stage)
                @test ncalls("PI_CloseConnection") == 1
                @test !stage.connectionstatus
            end
        end

        @testset "velocity set fails" begin
            for op in ("PI_VEL", "PI_qVEL")
                F.reset!()
                push!(F.connect_ids, 5)
                F.fail!(op)
                stage = PIStage()
                @test_throws "velocity not set" initialize(stage)
                @test ncalls("PI_CloseConnection") == 1
                @test !stage.connectionstatus
            end
        end

        @testset "motion stops after polls" begin
            F.reset!()
            push!(F.connect_ids, 5)
            F.moving_polls[] = 2
            stage = PIStage()
            initialize(stage)
            @test stage.connectionstatus
            @test ncalls("PI_IsMoving") == 3
        end

        @testset "motion never stops" begin
            F.reset!()
            push!(F.connect_ids, 5)
            F.moving_polls[] = typemax(Int)
            stage = PIStage()
            @test_throws "still moving" initialize(stage)
            @test ncalls("PI_CloseConnection") == 1
            @test !stage.connectionstatus
        end

        @testset "IsMoving query fails" begin
            F.reset!()
            push!(F.connect_ids, 5)
            F.fail!("PI_IsMoving")
            stage = PIStage()
            @test_throws "PI_IsMoving failed" initialize(stage)
            @test ncalls("PI_CloseConnection") == 1
            @test !stage.connectionstatus
        end

        @testset "GUI guard" begin
            G = MicroscopeControl.gui_initialize
            F.reset!()
            push!(F.connect_ids, 5)
            stage = PIStage()
            @test G(stage, "stage") === true

            F.reset!()
            F.enum_count[] = 0
            stage = PIStage()
            @test G(stage, "stage") === false

            F.reset!()
            push!(F.connect_ids, 5)
            F.fail!("PI_FRF")
            stage = PIStage()
            r = @test_logs (:error, r"Failed to initialize the stage") match_mode=:any G(stage, "stage")
            @test r === false
        end

        @testset "shutdown after initialize" begin
            F.reset!()
            push!(F.connect_ids, 5)
            stage = PIStage()
            initialize(stage)
            shutdown(stage)
            @test ncalls("PI_CloseConnection") == 1
            @test !stage.connectionstatus
            @test stage.id == -1
            shutdown(stage)
            @test ncalls("PI_CloseConnection") == 1
        end
    finally
        PI.REFERENCE_TIMEOUT_S[] = saved_timeout
        F.reset!()
    end
end

@testset "S1: refused PI moves preserve targets" begin
    PI = MicroscopeControl.HardwareImplementations.PI
    F = Main.FakePIStage
    for command in (s -> move(s, 20.0, 21.0), s -> PI.moveandwait(s, 20.0, 21.0),
                    s -> PI.movex(s, 20.0), s -> PI.movey(s, 21.0))
        F.reset!()
        stage = PIStage(targ_x=12.5, targ_y=12.5)
        F.fail!("PI_MOV")
        @test_throws "PI_MOV refused" command(stage)
        @test (stage.targ_x, stage.targ_y) == (12.5, 12.5)
        @test export_state(stage)[1]["target_x"] == 12.5
        @test !("PI_IsMoving" in F.calls)
    end
    F.reset!()
    stage = PIStage()
    PI.movex(stage, 10.0)
    PI.movey(stage, 11.0)
    @test (stage.targ_x, stage.targ_y) == (10.0, 11.0)
    PI.moveandwait(stage, 20.0, 21.0)
    @test (stage.targ_x, stage.targ_y) == (20.0, 21.0)
end
