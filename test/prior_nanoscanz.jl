# `NanoScanZStage` against the recording fake of the operating system under the Prior link (`test/prior_fake.jl`) with a
# stateful NanoScanZ model (`NanoScanZCtl`): it answers the manual's commands, reports `$` `4` while it settles, `E,8`
# outside its range and `E,5` for anything else, and `PZ` is the commanded position, as on the real controller. No test
# reads a real clock (a move's timeout is on the fake's clock) and every wait is bounded. Every test asserts the fake's
# `violations` (a command in the never-sent list, a malformed report) are empty.
module PriorNanoScanZTests

using MicroscopeControl, Test, GLMakie
using Main.PriorFake

const PS = MicroscopeControl.HardwareImplementations.PriorScientific
const SI = MicroscopeControl.HardwareInterfaces.StageInterface

# The panel builds its figure and hands it to `_show_stage_panel`; here that returns the figure, so a test can click its
# buttons without a window (as the PI stage's panel test does).
SI._show_stage_panel(fig, ::NanoScanZStage) = fig

function attached(; ctl = NanoScanZCtl(), kwargs...)
    node = nanoscanz_stage_node("/dev/hidraw0"; ctl)
    fake = FakeHidraw(node)
    link = PS.HidLink(; sys = fake)
    stage = NanoScanZStage(; link, kwargs...)
    return (; stage, fake, ctl, node)
end

function ready(; kwargs...)
    t = attached(; kwargs...)
    initialize(t.stage)
    return t
end

cmds(fake) = last.(commands(fake))
quiet(fake) = violations(fake) == String[]
still(fake) = (n = length(cmds(fake)); sleep(0.1); length(cmds(fake)) == n)     # a click's move, which polls, has ended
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

# The commands the driver may send: the manual's, none of the never-sent ones. `V,n` is any move.
const ALLOWED = Set(["DATE", "?", "FOCUS", "VER", "PIEZORANGE", "PZ", "\$"])
allowed(c) = c in ALLOWED || startswith(c, "V,")

@testset "NanoScanZStage" begin
    @testset "constructor is pure and takes keywords" begin
        fake = FakeHidraw(nanoscanz_stage_node("/dev/hidraw0"))
        link = PS.HidLink(; sys = fake)
        s = NanoScanZStage(; link)
        @test s isa Stage
        @test s.dimensions == 1 && s.units == "um" && s.stagelabel == "NanoScanZ"
        @test s.range_x === (0.0, 0.0) && !s.range_given
        @test s.tolerance == 0.1 && s.move_timeout_s == 5.0 && !s.connectionstatus
        @test isempty(commands(fake)) && isempty(open_paths(fake))
        @test NanoScanZStage(; link, range_x = (0, 200)).range_x === (0.0, 200.0)
        @test_throws ArgumentError NanoScanZStage(; link, range_x = (3, 3))
        for bad in ((0, "a"), "ab", 5)
            @test_throws ArgumentError NanoScanZStage(; link, range_x = bad)
        end
        @test_throws ArgumentError NanoScanZStage(; link, tolerance = -1)
        @test_throws ArgumentError NanoScanZStage(; link, move_timeout_s = NaN)
    end

    @testset "found beside a ProScan on one bus, in either order" begin
        for order in ((:proscan, :nanoscanz), (:nanoscanz, :proscan))
            fake = FakeHidraw(proscan_stage_node("/dev/hidraw0"), nanoscanz_stage_node("/dev/hidraw1"))
            pro = ProScanStage(; range_x = (-10.0, 10.0), range_y = (-10.0, 10.0), link = PS.HidLink(; sys = fake))
            nano = NanoScanZStage(; link = PS.HidLink(; sys = fake))
            for kind in order
                Base.CoreLogging.with_logger(Base.CoreLogging.NullLogger()) do
                    initialize(kind === :proscan ? pro : nano)
                end
            end
            @test pro.connectionstatus && nano.connectionstatus
            @test open_paths(fake) == ["/dev/hidraw0", "/dev/hidraw1"]
            on_nano = [c for (p, c) in commands(fake) if p == "/dev/hidraw1"]
            # the first `?` is the search's; a ProScan initialized first also probed this node, and a held one is skipped
            @test on_nano[end-6:end] == ["?", "DATE", "?", "FOCUS", "VER", "PIEZORANGE", "PZ"]
            @test occursin("PIEZO INFORMATION", nano.info["controller"])
            @test occursin("PROSCAN INFORMATION", pro.info["controller"])
            move(nano, 5.0)
            move(pro, 100.0, 100.0)
            @test getposition(nano) == (5.0,) && getposition(pro) == (100.0, 100.0)
            shutdown(pro); shutdown(nano)
            @test isempty(open_paths(fake)) && quiet(fake)
        end
    end

    @testset "initialize reads PIEZORANGE for range_x and PZ for the position" begin
        (; stage, fake, ctl) = attached(ctl = NanoScanZCtl(pz = 12.5, range = 200.0))
        initialize(stage)
        @test cmds(fake) == ["?", "DATE", "?", "FOCUS", "VER", "PIEZORANGE", "PZ"]
        @test stage.range_x === (0.0, 200.0) && getrange(stage) === (0.0, 200.0)
        @test (stage.real_x, stage.targ_x) == (12.5, 12.5)
        @test stage.info["version"] == "100" && stage.info["piezorange"] == "200"
        @test startswith(stage.info["controller"], "PIEZO INFORMATION")
        @test startswith(stage.info["focus"], "FOCUS = PIEZO") && endswith(stage.info["focus"], "END")
        @test startswith(stage.info["date"], "Prior Scientific Instruments Piezo") && occursin("; ", stage.info["date"])
        @test stage.connectionstatus && open_paths(fake) == ["/dev/hidraw0"]
        @test_throws ErrorException initialize(stage)            # already initialized
        # a range given by the caller is kept
        t = ready(range_x = (1.0, 50.0))
        @test t.stage.range_x === (1.0, 50.0)
        @test quiet(fake) && quiet(t.fake)
    end

    @testset "PIEZORANGE must be a number, and a failed initialize closes the link" begin
        for bad in ("abc", "-5", "0", "NaN")
            (; stage, fake, node) = attached()
            node.model.replies["PIEZORANGE"] = bad * "\r"
            err = caught(() -> initialize(stage))
            @test err isa ErrorException && occursin("PIEZORANGE", text(err)) && occursin(repr(bad), text(err))
            @test occursin("positive number", text(err))
            @test !stage.connectionstatus && isempty(open_paths(fake))
        end
        (; stage, fake, node) = attached()
        node.model.errors["VER"] = 5
        @test caught(() -> initialize(stage)) isa PS.PriorError
        @test !stage.connectionstatus && isempty(open_paths(fake))
        delete!(node.model.errors, "VER")
        initialize(stage)
        @test stage.connectionstatus
    end

    @testset "move sends three decimals, waits on the status, and checks PZ" begin
        (; stage, fake, ctl) = ready(ctl = NanoScanZCtl(settle_polls = 2))
        n = length(cmds(fake))
        @test move(stage, 12.3456) === nothing
        c = cmds(fake)[n+1:end]
        @test c[1] == "V,12.346"
        @test all(in(("PZ", "\$")), c[2:end]) && c[end] == "PZ"
        @test count(==("PZ"), c) == count(==("\$"), c) + 1        # the position is read during the wait and once after
        @test count(==("\$"), c) == 3                              # reads 4, 4, then 0
        @test ctl.pz == 12.346 && ctl.moving_left == 0
        @test (stage.targ_x, stage.real_x) == (12.346, 12.346)
        move(stage, 10)
        move(stage, -0.0001)                                       # rounds to zero, without the sign
        @test filter(startswith("V,"), cmds(fake)) == ["V,12.346", "V,10.0", "V,0.0"]
        @test @inferred(getposition(stage)) === (0.0,)
        @test quiet(fake)
    end

    @testset "a move that finishes at once is still checked" begin
        (; stage, fake, ctl) = ready(ctl = NanoScanZCtl(settle_polls = 0))
        n = length(cmds(fake))
        move(stage, 50.0)
        @test cmds(fake)[n+1:end] == ["V,50.0", "PZ", "\$", "PZ"]
        @test quiet(fake)
    end

    @testset "E,8 outside the travel throws and leaves the target" begin
        (; stage, fake, node, ctl) = ready()
        move(stage, 40.0)
        for z in (101.0, -1.0)
            err = caught(() -> move(stage, z))
            @test err isa PS.PriorError && err.code == 8 && startswith(err.command, "V,")
            @test stage.targ_x == 40.0 && ctl.pz == 40.0
        end
        node.model.replies["V,5.0"] = "0\r"                        # an answer other than R is not an accepted move
        err = caught(() -> move(stage, 5.0))
        @test err isa ErrorException && occursin("\"V,5.0\"", text(err)) && occursin("\"R\"", text(err))
        @test stage.targ_x == 40.0
        @test_throws ArgumentError move(stage, NaN)
        @test_throws ArgumentError move(stage, Inf)
        @test quiet(fake)
    end

    @testset "move never sends V in exponent form" begin
        (; stage, fake, ctl) = ready()
        n = length(cmds(fake))
        for bad in (1e6, -1e6, 2.5e7, -1e300)
            @test_throws ArgumentError move(stage, bad)
        end
        @test length(cmds(fake)) == n
        err = caught(() -> move(stage, 999_999.5))                  # fixed point, and outside the travel: E,8
        @test err isa PS.PriorError && err.code == 8 && err.command == "V,999999.5"
        @test quiet(fake)
    end

    @testset "shutdown closes the link only when this stage opened it" begin
        (; stage, fake) = ready()
        other = NanoScanZStage(; link = stage.link)
        err = caught(() -> initialize(other))                      # the link is already open, held by `stage`
        @test err isa ErrorException && occursin("already open", text(err))
        shutdown(other)
        shutdown(NanoScanZStage(; link = stage.link))               # never initialized
        @test open_paths(fake) == ["/dev/hidraw0"] && isopen(stage.link) && stage.connectionstatus
        @test getposition(stage) == (0.0,)
        shutdown(stage)
        @test isempty(open_paths(fake)) && !isopen(stage.link)
        @test quiet(fake)
    end

    @testset "a waiting move checks its own target; a move accepted meanwhile makes it throw" begin
        (; stage, fake, ctl) = ready(ctl = NanoScanZCtl(settle_polls = 5))
        mover = @async try
            move(stage, 75.0)
            nothing
        catch e
            e
        end
        @test wait_for(() -> ctl.polls >= 1)
        move(stage, 20.0; wait = false)                              # the controller takes the new target at once
        done = wait_for(() -> istaskdone(mover))
        @test done
        err = done ? fetch(mover) : nothing
        @test err isa ErrorException && occursin("another move was accepted", text(err))
        @test occursin("target 75.0 um", text(err)) && occursin("now 20.0 um", text(err))
        PS.wait_idle(stage)
        @test ctl.pz == 20.0 && stage.real_x == 20.0
        @test quiet(fake)
    end

    @testset "a position that is not a finite number is an error and is never stored" begin
        (; stage, fake, node, ctl) = ready(ctl = NanoScanZCtl(pz = 30.0))
        @test getposition(stage) == (30.0,)
        for bad in ("NaN", "Inf", "-Inf")
            node.model.replies["PZ"] = bad * "\r"
            err = caught(() -> getposition(stage))
            @test err isa ErrorException && occursin("finite", text(err)) && occursin(repr(bad), text(err))
            @test stage.real_x == 30.0
        end
        node.model.replies["PZ"] = "NaN\r"
        @test caught(() -> move(stage, 31.0)) isa ErrorException
        failed = @test_logs (:warn, r"Could not refresh stage position") match_mode = :any export_state(stage)[1]
        @test failed["position_fresh"] === false && failed["position_x"] == 30.0
        @test quiet(fake)
    end

    @testset "wait = false returns after R; wait_idle then waits and checks" begin
        (; stage, fake, ctl) = ready(ctl = NanoScanZCtl(settle_polls = 2))
        move(stage, 20.0; wait = false)
        @test cmds(fake)[end] == "V,20.0"
        @test ctl.moving_left == 2 && stage.real_x == 0.0 && stage.targ_x == 20.0
        @test PS.wait_idle(stage) === nothing
        @test ctl.moving_left == 0 && stage.real_x == 20.0
        @test quiet(fake)
    end

    @testset "a PZ that is not the target throws" begin
        (; stage, fake, node) = ready()
        node.model.replies["PZ"] = "50\r"
        err = caught(() -> move(stage, 20.0))
        @test err isa ErrorException && occursin("50.0", text(err)) && occursin("20.0", text(err))
        @test occursin("tolerance of 0.1 um", text(err)) && occursin("relative display mode", text(err))
        node.model.replies["PZ"] = "20.09\r"                        # within the tolerance
        move(stage, 20.0)
        node.model.replies["PZ"] = "20.2\r"
        @test_throws ErrorException move(stage, 20.0)
        @test quiet(fake)
    end

    @testset "a status that never reads zero stops waiting at move_timeout_s, on the fake's clock" begin
        (; stage, fake) = ready(ctl = NanoScanZCtl(settle_polls = 10^9), move_timeout_s = 0.5)
        t0 = fake_time(fake)
        err = caught(() -> move(stage, 20.0))
        @test err isa ErrorException && occursin("had not ended after 0.5 s", text(err))
        @test 0.5 <= (fake_time(fake) - t0) / 1e9 < 1.5
        @test quiet(fake)
    end

    @testset "stopmotion throws: the controller has no stop command" begin
        (; stage, fake) = ready()
        n = length(cmds(fake))
        err = caught(() -> stopmotion(stage))
        @test err isa ArgumentError && occursin("no stop command", text(err)) && occursin("10 ms", text(err))
        @test length(cmds(fake)) == n
        @test quiet(fake)
    end

    @testset "nothing outside the manual's command set is sent" begin
        (; stage, fake, node) = attached()
        initialize(stage)
        move(stage, 33.3)
        move(stage, 5.0; wait = false)
        PS.wait_idle(stage)
        getposition(stage)
        getrange(stage)
        export_state(stage)
        node.model.silent = true
        Base.CoreLogging.with_logger(Base.CoreLogging.NullLogger()) do
            export_state(stage)                                    # a failed read
        end
        node.model.silent = false
        shutdown(stage)
        sent = cmds(fake)
        @test all(allowed, sent)
        @test !any(c -> c in ("Z", "M", "BAUD", "VALUEDIS", "VERSION") || startswith(c, "PZ,") || startswith(c, "PIEZORANGE,"),
                   sent)
        @test quiet(fake)
    end

    @testset "never-sent commands are caught by the fake" begin
        fake = FakeHidraw(nanoscanz_stage_node("/dev/hidraw0"))
        link = PS.HidLink(; sys = fake)
        PS.open!(link, :nanoscanz)
        for c in ("PZ,5", "Z", "PIEZORANGE,50", "BAUD,9600", "M")
            caught(() -> PS.ask(link, c))
        end
        @test length(violations(fake)) == 5
        # the link itself refuses VALUEDIS before it sends anything, so the fake never sees it
        @test_throws ArgumentError PS.ask(link, "VALUEDIS")
        @test length(violations(fake)) == 5 && !("VALUEDIS" in last.(commands(fake)))
        fake2 = FakeHidraw(nanoscanz_stage_node("/dev/hidraw0"))
        link2 = PS.HidLink(; sys = fake2)
        PS.open!(link2, :nanoscanz)
        for c in ("PZ", "PIEZORANGE", "VER", "\$", "FOCUS", "DATE")
            PS.ask(link2, c; lines = c in ("FOCUS",) ? :end : c == "DATE" ? 2 : 1)
        end
        @test quiet(fake2)
    end

    @testset "export_state reads the position and survives a failed read" begin
        (; stage, fake, node, ctl) = ready()
        ctl.pz = 7.25
        attributes, data, children = export_state(stage)
        @test data === nothing && isempty(children)
        @test attributes["position_x"] == 7.25 && attributes["position_fresh"] === true
        @test attributes["units"] == "um" && attributes["dimensions"] == 1 && attributes["connected"] === true
        @test attributes["range_x"] == [0.0, 100.0] && attributes["tolerance"] == 0.1
        @test attributes["info_version"] == "100" && attributes["info_piezorange"] == "100"
        node.model.silent = true
        failed = @test_logs (:warn, r"Could not refresh stage position") match_mode = :any export_state(stage)[1]
        @test failed["position_fresh"] === false && failed["position_x"] == 7.25
        @test failed["info_version"] == "100"
        @test quiet(fake)
    end

    @testset "the interface stubs and the panel" begin
        (; stage, fake) = attached()
        @test_throws "not implemented" home(stage)
        fig = gui(stage)
        @test fig isa Figure
        @test isempty(commands(fake)) && isempty(reports(fake))   # opening the panel sends nothing
        initialize(stage)
        n = length(cmds(fake))
        fig = gui(stage)
        @test length(cmds(fake)) == n
        # a target in the textbox moves the stage; a click on Stop reports that there is no stop command
        box = only(filter(x -> x isa Textbox && x.placeholder[] == "Enter X", fig.content))
        Main.acted(() -> (box.stored_string[] = "25.5"); until = () -> still(fake))
        @test cmds(fake)[n+1] == "V,25.5" && stage.targ_x == 25.5
        stop = only(filter(x -> x isa Button && x.label[] == "Stop Motion", fig.content))
        m = length(cmds(fake))
        logs, _ = Test.collect_test_logs(() -> Main.acted(() -> (stop.clicks[] += 1); until = () -> still(fake)))
        @test any(l -> occursin("no stop command", sprint(showerror, first(l.kwargs[:exception]))), logs)
        @test length(cmds(fake)) == m
        @test quiet(fake)
    end
end

end # module PriorNanoScanZTests
