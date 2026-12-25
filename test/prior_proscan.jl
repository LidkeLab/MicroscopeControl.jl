# `ProScanStage` against the recording fake of the operating system under the Prior link (`test/prior_fake.jl`) with a
# stateful ProScan model (`ProScanCtl`): it moves per status poll, answers `R` when a move is accepted, does not move
# toward an active limit, stops on `I`, and can land a move elsewhere or never end one. No test reads a real clock: a
# move's timeout is on the fake's clock, and every wait on another task is a bounded count of yields, so a regression
# fails a test instead of hanging the suite. Every test asserts the fake's `violations` (a command in the driver's
# never-sent list, a malformed report) are empty.
module PriorProScanTests

using MicroscopeControl, Test, GLMakie
using Main.PriorFake

const PS = MicroscopeControl.HardwareImplementations.PriorScientific
const SI = MicroscopeControl.HardwareInterfaces.StageInterface

const RANGE_X = (-50_000.0, 50_000.0)
const RANGE_Y = (-35_000.0, 35_000.0)

# A stage on a fake with one ProScan; `ctl` is the controller's state, `node` its fake node.
function attached(; ctl = ProScanCtl(), kwargs...)
    node = proscan_stage_node("/dev/hidraw0"; ctl)
    fake = FakeHidraw(node)
    link = PS.HidLink(; sys = fake)
    stage = ProScanStage(; range_x = RANGE_X, range_y = RANGE_Y, link, kwargs...)
    return (; stage, fake, ctl, node)
end

# `attached`, initialized (the log lines `initialize` writes are tested where they matter, not here).
function ready(; kwargs...)
    t = attached(; kwargs...)
    Base.CoreLogging.with_logger(() -> initialize(t.stage), Base.CoreLogging.NullLogger())
    return t
end

cmds(fake) = last.(commands(fake))
quiet(fake) = violations(fake) == String[]
caught(f) = try f(); nothing catch e e end
text(e) = sprint(showerror, e)
# Wait, by yielding, for `done()`; a bounded count so a regression fails instead of hanging.
function wait_for(done; yields = 100_000)
    for _ in 1:yields
        done() && return true
        yield()
    end
    return done()
end

# the first `?` is the search's (`open!` asks each node what it is)
const INIT_COMMANDS = ["?", "DATE", "VERSION", "?", "STAGE", "COMP", "COMP,0", "ERROR,0", "COMP", "SMS", "SAS", "BLSH", "PS"]

@testset "ProScanStage" begin
    @testset "constructor is pure and takes keywords" begin
        @test_throws UndefKeywordError ProScanStage(; range_x = RANGE_X)
        @test_throws UndefKeywordError ProScanStage(; range_y = RANGE_Y)
        fake = FakeHidraw(proscan_stage_node("/dev/hidraw0"))
        link = PS.HidLink(; sys = fake)
        s = ProScanStage(; range_x = (-5, 5), range_y = (0, 10), link)
        @test s isa Stage
        @test s.dimensions == 2 && s.units == "um" && s.stagelabel == "ProScan II"
        @test s.range_x === (-5.0, 5.0) && s.range_y === (0.0, 10.0)
        @test s.speed === nothing && s.acceleration === nothing
        @test s.tolerance == 1.0 && s.move_timeout_s == 600.0
        @test !s.connectionstatus
        @test isempty(commands(fake)) && isempty(open_paths(fake))
        @test ProScanStage(; range_x = RANGE_X, range_y = RANGE_Y, link, speed = 40.0, acceleration = 100).speed === 40
        for bad in (0, 101, 1.5, "fast", -3)
            @test_throws ArgumentError ProScanStage(; range_x = RANGE_X, range_y = RANGE_Y, link, speed = bad)
            @test_throws ArgumentError ProScanStage(; range_x = RANGE_X, range_y = RANGE_Y, link, acceleration = bad)
        end
        @test_throws ArgumentError ProScanStage(; range_x = (5, 5), range_y = RANGE_Y, link)
        @test_throws ArgumentError ProScanStage(; range_x = RANGE_X, range_y = (NaN, 1), link)
        for bad in ((0, "a"), "ab", nothing, 5, (1, 2, 3))
            @test_throws ArgumentError ProScanStage(; range_x = bad, range_y = RANGE_Y, link)
        end
        @test_throws ArgumentError ProScanStage(; range_x = RANGE_X, range_y = RANGE_Y, link, tolerance = 0)
        @test_throws ArgumentError ProScanStage(; range_x = RANGE_X, range_y = RANGE_Y, link, move_timeout_s = Inf)
    end

    @testset "initialize on a controller found in compatibility mode" begin
        (; stage, fake, ctl) = attached(ctl = ProScanCtl(comp = 1, x = 1500, y = -2500))
        @test_logs (:info, r"COMP was 1") match_mode = :any initialize(stage)
        @test cmds(fake) == INIT_COMMANDS
        @test stage.info["comp_found"] == "1" && stage.info["comp"] == "0"
        @test ctl.comp == 0 && ctl.error_mode == 0
        @test stage.info["sms_found"] == "100" && stage.info["sas_found"] == "100" && stage.info["blsh"] == "1,100"
        @test ctl.sms == 100 && ctl.sas == 100                 # no keyword: the speed and acceleration are left alone
        @test !any(startswith.(cmds(fake), "SMS,")) && !any(startswith.(cmds(fake), "SAS,"))
        @test stage.info["version"] == "300"
        @test startswith(stage.info["date"], "Prior Scientific Instruments ProScan") && occursin("; ", stage.info["date"])
        @test startswith(stage.info["controller"], "PROSCAN INFORMATION") && endswith(stage.info["controller"], "END")
        @test occursin("SIZE_X = 100 MM", stage.info["stage"])
        @test stage.connectionstatus
        @test (stage.real_x, stage.real_y, stage.targ_x, stage.targ_y) == (1500.0, -2500.0, 1500.0, -2500.0)
        @test open_paths(fake) == ["/dev/hidraw0"]
        @test quiet(fake)
    end

    @testset "initialize on a controller already in standard mode logs no COMP change" begin
        (; stage, fake, ctl) = attached(ctl = ProScanCtl(comp = 0))
        @test_logs (:info, r"ERROR,0") initialize(stage)
        @test stage.info["comp_found"] == "0" && ctl.comp == 0
        @test quiet(fake)
    end

    @testset "speed and acceleration are set only when given, and read back" begin
        (; stage, fake, ctl) = attached(speed = 40, acceleration = 30)
        @test_logs (:info, r"SMS was 100, set to 40") (:info, r"SAS was 100, set to 30") match_mode = :any initialize(stage)
        c = cmds(fake)
        @test c == ["?", "DATE", "VERSION", "?", "STAGE", "COMP", "COMP,0", "ERROR,0", "COMP", "SMS", "SAS", "BLSH",
                    "SMS,40", "SMS", "SAS,30", "SAS", "PS"]
        @test ctl.sms == 40 && ctl.sas == 30
        @test stage.info["sms_found"] == "100" && stage.info["sms"] == "40"
        @test stage.info["sas_found"] == "100" && stage.info["sas"] == "30"
        @test quiet(fake)
        # a controller that does not take the value fails the read-back
        t = attached(speed = 40)
        t.node.model.replies["SMS,40"] = "0\r"                  # acknowledged, not applied: SMS still reads 100
        err = caught(() -> initialize(t.stage))
        @test err isa ErrorException && occursin("SMS,40", text(err)) && occursin("\"100\"", text(err))
        @test !t.stage.connectionstatus && isempty(open_paths(t.fake))
    end

    @testset "a speed outside 1 to 100 is refused before anything is sent" begin
        for field in (:speed, :acceleration), bad in (0, 101, -1)
            (; stage, fake) = attached()
            setfield!(stage, field, bad)                      # the fields are mutable: bypass the constructor
            @test_throws ArgumentError initialize(stage)
            @test isempty(commands(fake)) && isempty(open_paths(fake)) && !stage.connectionstatus
            @test isempty(reports(fake))
        end
    end

    @testset "a failed initialize closes the link and can be tried again" begin
        (; stage, fake, node) = attached()
        node.model.errors["ERROR,0"] = 5
        err = caught(() -> initialize(stage))
        @test err isa PS.PriorError && err.code == 5 && err.command == "ERROR,0"
        @test !stage.connectionstatus && isempty(open_paths(fake))
        delete!(node.model.errors, "ERROR,0")
        initialize(stage)
        @test stage.connectionstatus && open_paths(fake) == ["/dev/hidraw0"]
        @test_throws ErrorException initialize(stage)         # already initialized
        @test stage.connectionstatus
        @test quiet(fake)
    end

    @testset "COMP must read back 0" begin
        (; stage, fake, node) = attached()
        node.model.replies["COMP,0"] = "0\r"                  # acknowledged, but COMP stays 1
        err = caught(() -> initialize(stage))
        @test err isa ErrorException && occursin("COMP", text(err)) && occursin("\"1\"", text(err))
        @test !stage.connectionstatus && isempty(open_paths(fake))
    end

    @testset "shutdown closes the link and restores nothing" begin
        (; stage, fake, ctl) = ready(speed = 40)
        before = copy(cmds(fake))
        shutdown(stage)
        @test cmds(fake) == before                             # nothing was sent: no COMP,1, no SMS,100
        @test ctl.comp == 0 && ctl.sms == 40
        @test !stage.connectionstatus && isempty(open_paths(fake))
        shutdown(stage)                                        # closing a closed stage does nothing
        Base.CoreLogging.with_logger(() -> initialize(stage), Base.CoreLogging.NullLogger())   # and initialized again
        @test stage.connectionstatus
        @test quiet(fake)
    end

    @testset "shutdown closes the link only when this stage opened it" begin
        (; stage, fake, ctl) = ready()
        other = ProScanStage(; range_x = RANGE_X, range_y = RANGE_Y, link = stage.link)
        err = caught(() -> initialize(other))                  # the link is already open, held by `stage`
        @test err isa ErrorException && occursin("already open", text(err))
        @test !other.connectionstatus
        n = length(cmds(fake))
        shutdown(other)                                         # failed initialize: nothing to close
        never = ProScanStage(; range_x = RANGE_X, range_y = RANGE_Y, link = stage.link)
        shutdown(never)                                         # never initialized: nothing to close
        @test open_paths(fake) == ["/dev/hidraw0"] && isopen(stage.link) && stage.connectionstatus
        @test getposition(stage) == (0.0, 0.0)
        shutdown(stage)
        @test isempty(open_paths(fake)) && !isopen(stage.link)
        @test quiet(fake)
    end

    @testset "move sends rounded whole um, waits, and ends at the target" begin
        (; stage, fake, ctl) = ready()
        n = length(cmds(fake))
        @test move(stage, 1000.4, -250.0) === nothing
        c = cmds(fake)[n+1:end]
        @test c[1] == "G,1000,-250"
        @test all(in(("PS", "\$,S")), c[2:end]) && c[end] == "PS"
        # the position is read during the move and once more after it: one PS more than status polls
        @test count(==("PS"), c) == count(==("\$,S"), c) + 1
        @test count(==("\$,S"), c) >= 3                       # a 1000 um move at 250 um per poll
        @test (ctl.x, ctl.y, ctl.moving) == (1000, -250, false)
        @test (stage.targ_x, stage.targ_y, stage.real_x, stage.real_y) == (1000.0, -250.0, 1000.0, -250.0)
        move(stage, 999.6, -249.4)                             # rounds, not truncates
        @test filter(startswith("G,"), cmds(fake)) == ["G,1000,-250", "G,1000,-249"]
        @test (ctl.x, ctl.y) == (1000, -249)
        @test quiet(fake)
    end

    @testset "move: wrong arguments throw before anything is sent" begin
        (; stage, fake) = ready()
        n = length(cmds(fake))
        for bad in (NaN, Inf, -Inf, 1e30, -1e30, 2.0^63, Float64(typemax(Int)))
            @test_throws ArgumentError move(stage, bad, 0.0)
            @test_throws ArgumentError move(stage, 0.0, bad)
        end
        @test_throws ArgumentError move(stage, -1e18, -1e18)     # rounds, but the command is longer than one report
        @test length(cmds(fake)) == n
        @test quiet(fake)
    end

    @testset "targets round to the nearest whole number, ties to even, with no cutoff below the report size" begin
        (; stage, fake) = ready()
        move(stage, 0.5, 2.5; wait = false)
        move(stage, 1.5, 3.5; wait = false)
        move(stage, 1e9, -1e9; wait = false)                    # the old nine-digit cutoff refused 1e9
        move(stage, typemin(Int), 0; wait = false)
        @test filter(startswith("G,"), cmds(fake)) == ["G,0,2", "G,2,4", "G,1000000000,-1000000000",
                                                      "G,$(typemin(Int)),0"]
        @test quiet(fake)
    end

    @testset "a refused command (E,8) leaves the target alone" begin
        (; stage, fake, node, ctl) = ready()
        move(stage, 300.0, 300.0)
        node.model.errors["G,1000,-250"] = 8
        err = caught(() -> move(stage, 1000.4, -250.0))
        @test err isa PS.PriorError && err.code == 8 && err.command == "G,1000,-250"
        @test (stage.targ_x, stage.targ_y) == (300.0, 300.0)
        @test (ctl.x, ctl.y) == (300, 300)
        # an answer other than R is not an accepted move either
        delete!(node.model.errors, "G,1000,-250")
        node.model.replies["G,1000,-250"] = "0\r"
        err = caught(() -> move(stage, 1000.4, -250.0))
        @test err isa ErrorException && occursin("\"G,1000,-250\"", text(err)) && occursin("\"R\"", text(err))
        @test (stage.targ_x, stage.targ_y) == (300.0, 300.0)
        @test quiet(fake)
    end

    @testset "a move toward an active limit throws and names LMT" begin
        (; stage, fake, ctl) = ready(ctl = ProScanCtl(limits = LIMIT_YM))
        err = caught(() -> move(stage, 0.0, -100.0))
        @test err isa ErrorException
        msg = text(err)
        @test occursin("(0.0, 0.0) um", msg) && occursin("(0.0, -100.0) um", msg) && occursin("LMT answered 08", msg)
        @test cmds(fake)[end] == "LMT"
        # one axis arrives, the other is held by the limit: still an error
        @test occursin("LMT answered 08", text(caught(() -> move(stage, 500.0, -100.0))))
        @test (ctl.x, ctl.y) == (500, 0)
        # away from the limit it moves
        move(stage, 500.0, 100.0)
        @test (ctl.x, ctl.y) == (500, 100)
        @test quiet(fake)
    end

    @testset "a limit that ends a move during travel throws and names LMT" begin
        (; stage, fake, ctl) = ready(ctl = ProScanCtl(stop_at = Dict(:xp => 600)))
        err = caught(() -> move(stage, 2000.0, 0.0))
        @test err isa ErrorException
        msg = text(err)
        @test occursin("(600.0, 0.0) um", msg) && occursin("target (2000.0, 0.0) um", msg) && occursin("LMT answered 01", msg)
        @test (ctl.x, ctl.y, ctl.moving) == (600, 0, false) && ctl.limits == LIMIT_XP
        @test (stage.real_x, stage.targ_x) == (600.0, 2000.0)
        # the same move to a target short of the limit position arrives
        move(stage, -300.0, 100.0)
        @test (ctl.x, ctl.y) == (-300, 100)
        @test quiet(fake)
    end

    @testset "a move that lands elsewhere throws; tolerance decides" begin
        (; stage, fake, ctl) = ready(ctl = ProScanCtl(lands_at = (7_000, 0)))
        err = caught(() -> move(stage, 100.0, 0.0))
        @test err isa ErrorException
        @test occursin("(7000.0, 0.0) um", text(err)) && occursin("target (100.0, 0.0) um", text(err))
        @test occursin("tolerance of 1.0 um", text(err))
        @test (stage.real_x, stage.targ_x) == (7_000.0, 100.0)  # the position read is kept, the target as sent
        ctl.lands_at = (101, 0)                                  # one um off: within the default tolerance
        move(stage, 100.0, 0.0)
        ctl.lands_at = (102, 0)
        @test_throws ErrorException move(stage, 100.0, 0.0)
        s5 = ready(ctl = ProScanCtl(lands_at = (104, -4)), tolerance = 5.0)
        move(s5.stage, 100.0, 0.0)                               # off by 4 on each axis, tolerance 5
        s5.ctl.lands_at = (106, 0)
        @test_throws ErrorException move(s5.stage, 100.0, 0.0)
        @test quiet(fake) && quiet(s5.fake)
    end

    @testset "wait = false returns after R, and wait_idle then waits and checks" begin
        (; stage, fake, ctl) = ready()
        move(stage, 5000.0, 0.0; wait = false)
        @test cmds(fake)[end] == "G,5000,0"                     # nothing after the R
        @test ctl.moving && ctl.x == 0 && stage.real_x == 0.0
        @test stage.targ_x == 5000.0
        @test PS.wait_idle(stage) === nothing
        @test !ctl.moving && ctl.x == 5000 && stage.real_x == 5000.0
        ctl.lands_at = (4000, 0)
        move(stage, 6000.0, 0.0; wait = false)
        err = caught(() -> PS.wait_idle(stage))
        @test err isa ErrorException && occursin("(4000.0, 0.0) um", text(err))
        @test quiet(fake)
    end

    @testset "stopmotion sends I and requires R" begin
        (; stage, fake, node, ctl) = ready()
        stopmotion(stage)
        @test cmds(fake)[end] == "I"
        node.model.replies["I"] = "0\r"
        err = caught(() -> stopmotion(stage))
        @test err isa ErrorException && occursin("\"I\"", text(err)) && occursin("\"R\"", text(err))
        delete!(node.model.replies, "I")
        node.model.errors["I"] = 5
        @test caught(() -> stopmotion(stage)) isa PS.PriorError
        @test quiet(fake)
    end

    @testset "a stop whose answer is lost is noted for the panel" begin
        (; stage, fake, node, ctl) = ready(ctl = ProScanCtl(step = 10))
        move(stage, 20_000.0, 0.0; wait = false)
        for _ in 1:3
            PS.ask(stage.link, "\$,S")
        end
        @test ctl.moving && SI._step_from(stage, 2) == (20_000.0, 0.0)
        node.model.latency_ns = 70_000_000                       # the answer comes after the queue has filled with idle reports
        stall_read!(fake, 100_000_000; after_write = true)
        @test caught(() -> stopmotion(stage)) isa PS.IncompleteAnswer
        node.model.latency_ns = 1_000_000
        @test !ctl.moving && 0 < ctl.x < 20_000                   # the controller did stop
        @test SI._step_from(stage, 2) == (ctl.x, ctl.y)
        @test quiet(fake)
    end

    @testset "stopmotion from another task stops a waiting move, which then throws" begin
        (; stage, fake, ctl) = ready(ctl = ProScanCtl(step = 10))
        mover = @async try
            move(stage, 20_000.0, 0.0)
            nothing
        catch e
            e
        end
        @test wait_for(() -> ctl.polls >= 3)
        @test !istaskdone(mover) && ctl.moving
        stopper = @async try                                    # runs between two polls of the waiting move
            stopmotion(stage)
            nothing
        catch e
            e
        end
        @test wait_for(() -> istaskdone(stopper))
        @test istaskdone(stopper) && fetch(stopper) === nothing
        done = wait_for(() -> istaskdone(mover))
        @test done
        err = done ? fetch(mover) : nothing
        @test err isa ErrorException && occursin("target (20000.0, 0.0) um", text(err))
        @test !ctl.moving && 0 < ctl.x < 20_000
        @test "I" in cmds(fake)
        @test quiet(fake)
    end

    @testset "a waiting move checks its own target; a move accepted meanwhile makes it throw" begin
        (; stage, fake, ctl) = ready(ctl = ProScanCtl(step = 10))
        mover = @async try
            move(stage, 20_000.0, 0.0)
            nothing
        catch e
            e
        end
        @test wait_for(() -> ctl.polls >= 3)
        move(stage, 500.0, 0.0; wait = false)                   # the controller takes the new target at once
        done = wait_for(() -> istaskdone(mover))
        @test done
        err = done ? fetch(mover) : nothing
        @test err isa ErrorException && occursin("another move was accepted", text(err))
        @test occursin("(20000.0, 0.0) um", text(err)) && occursin("(500.0, 0.0) um", text(err))
        @test stage.targ_x == 500.0
        PS.wait_idle(stage)                                     # waiting on the second move alone succeeds
        @test (ctl.x, ctl.y) == (500, 0)
        @test quiet(fake)
    end

    @testset "a move that never ends stops waiting at move_timeout_s, on the fake's clock" begin
        (; stage, fake, ctl) = ready(ctl = ProScanCtl(stuck = true), move_timeout_s = 0.5)
        t0 = fake_time(fake)
        err = caught(() -> move(stage, 1000.0, 0.0))
        @test err isa ErrorException && occursin("had not ended after 0.5 s", text(err))
        @test occursin("was not told to stop", text(err))
        elapsed = (fake_time(fake) - t0) / 1e9
        @test 0.5 <= elapsed < 1.5
        @test !("I" in cmds(fake))
        @test quiet(fake)
    end

    @testset "getposition, getrange and the interface stubs" begin
        (; stage, fake, ctl) = ready(ctl = ProScanCtl(x = 12, y = -7))
        ctl.x, ctl.y = 100, 200
        @test getposition(stage) == (100.0, 200.0)
        @test (stage.real_x, stage.real_y) == (100.0, 200.0)
        @test @inferred(getposition(stage)) === (100.0, 200.0)
        @test getrange(stage) == (RANGE_X, RANGE_Y)
        @test_throws "not implemented" home(stage)
        @test_throws "not implemented" servo(stage, true, true, true)
        @test_throws "not implemented" driftcorrection(stage, true, true, true)
        @test quiet(fake)
        # a malformed answer is an error that quotes it
        fake.nodes[1].model.replies["PS"] = "12\r"
        err = caught(() -> getposition(stage))
        @test err isa ErrorException && occursin("\"12\"", text(err))
    end

    @testset "a position that is not a finite number is an error and is never stored" begin
        (; stage, fake, node, ctl) = ready(ctl = ProScanCtl(x = 200, y = 300))
        @test getposition(stage) == (200.0, 300.0)
        for bad in ("NaN,0", "0,Inf", "-Inf,5")
            node.model.replies["PS"] = bad * "\r"
            err = caught(() -> getposition(stage))
            @test err isa ErrorException && occursin("finite", text(err)) && occursin(repr(bad), text(err))
            @test (stage.real_x, stage.real_y) == (200.0, 300.0)
        end
        node.model.replies["PS"] = "NaN,0\r"
        @test caught(() -> move(stage, 400.0, 300.0)) isa ErrorException   # a waiting move cannot pass on a NaN
        failed = @test_logs (:warn, r"Could not refresh stage position") match_mode = :any export_state(stage)[1]
        @test failed["position_fresh"] === false && failed["position_x"] == 200.0
        @test quiet(fake)
    end

    @testset "export_state reads the position and survives a failed read" begin
        (; stage, fake, node, ctl) = ready(speed = 20)
        ctl.x, ctl.y = 40, 50
        attributes, data, children = export_state(stage)
        @test data === nothing && isempty(children)
        @test attributes["position_x"] == 40.0 && attributes["position_y"] == 50.0 && attributes["position_fresh"] === true
        @test attributes["units"] == "um" && attributes["dimensions"] == 2 && attributes["connected"] === true
        @test attributes["range_x"] == collect(RANGE_X) && attributes["tolerance"] == 1.0
        @test attributes["speed_requested"] == 20 && !haskey(attributes, "acceleration_requested")
        @test attributes["info_comp_found"] == "1" && attributes["info_sms_found"] == "100"
        @test attributes["info_version"] == "300" && haskey(attributes, "info_stage")
        node.model.silent = true                                # the read fails: no answer
        failed = @test_logs (:warn, r"Could not refresh stage position") match_mode = :any export_state(stage)[1]
        @test failed["position_fresh"] === false
        @test failed["position_x"] == 40.0 && failed["position_y"] == 50.0
        @test failed["info_comp_found"] == "1"
        node.model.silent = false
        shutdown(stage)
        @test_logs (:warn, r"Could not refresh stage position") match_mode = :any begin
            @test export_state(stage)[1]["position_fresh"] === false
        end
        @test quiet(fake)
    end

    @testset "never-sent commands are caught by the fake" begin
        fake = FakeHidraw(proscan_stage_node("/dev/hidraw0"))
        link = PS.HidLink(; sys = fake)
        PS.open!(link, :proscan)
        for c in ("SS,100", "RES,S", "BAUD,9600", "K", "M", "Z", "SIS", "RIS", "GR,0,5", "P,1,2,3", "PS,1,2", "BLSH,0")
            caught(() -> PS.ask(link, c))                     # most are answered E,5: the fake still records them
        end
        @test length(violations(fake)) == 12
        # reads that look similar are not violations
        fake2 = FakeHidraw(proscan_stage_node("/dev/hidraw0"))
        link2 = PS.HidLink(; sys = fake2)
        PS.open!(link2, :proscan)
        for c in ("PS", "BLSH", "COMP", "SMS", "LMT")
            PS.ask(link2, c)
        end
        @test quiet(fake2)
    end

    @testset "the panel opens and issues no command; its first step moves the stage one um; Home is refused" begin
        (; stage, fake, ctl) = attached()
        screen = gui(stage)
        @test screen isa GLMakie.Screen
        GLMakie.closeall()
        @test isempty(commands(fake)) && isempty(reports(fake))
        Base.CoreLogging.with_logger(() -> initialize(stage), Base.CoreLogging.NullLogger())
        n = length(cmds(fake))
        screen = gui(stage)
        fig = GLMakie.Makie.current_figure()
        @test length(cmds(fake)) == n
        @test SI.panel_step(stage) == 1.0
        boxes = filter(x -> x isa Textbox && x.placeholder[] == "1.0", fig.content)
        @test length(boxes) == 2                                # both step boxes show the 1 um default
        button(label) = only(filter(x -> x isa Button && x.label[] == label, fig.content))
        button(">").clicks[] += 1                               # the first arrow click, before any step is typed
        @test cmds(fake)[n+1] == "G,1,0" && (ctl.x, ctl.y) == (1, 0)
        button("^").clicks[] += 1
        @test filter(startswith("G,"), cmds(fake))[end] == "G,1,1" && (ctl.x, ctl.y) == (1, 1)
        m = length(cmds(fake))
        @test_logs (:error, r"Stage move refused") match_mode = :any (button("Home").clicks[] += 1)   # `home` is not implemented
        @test length(cmds(fake)) == m
        GLMakie.closeall()
        @test quiet(fake)
        # any other stage keeps the shared default
        @test SI.panel_step(NanoScanZStage()) == 0.1
    end
end

end # module PriorProScanTests
