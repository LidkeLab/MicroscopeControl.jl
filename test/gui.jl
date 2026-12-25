using GLMakie

# Regression tests for the lightsource_interface/gui.jl fix (CHANGELOG 0.2.1):
# constructing a device's control panel must not command the hardware. A
# `lift` evaluates immediately when it is created, so wiring a side effect
# (setpower, light_on/light_off, move, ...) to a widget's observable with
# `lift` instead of `on` used to push the widget's initial value to the
# device the instant the panel opened. `gui(::SimLight)` is the direct
# regression test: it must leave `properties.power` and `properties.is_on`
# untouched.
#
# `export_state` is used as a generic, per-device snapshot of observable
# state (attributes + data) rather than hand-listing fields, so this test
# doesn't need to know each device's field names.
function state_snapshot(device)
    attrs, data, _ = export_state(device)
    return (attrs, data)
end

# A state snapshot cannot, by itself, tell a real fix from a broken one:
# `SimLight()` starts at power `0.0` and off, which is exactly what the
# widgets now initialise from, so reverting both callbacks in
# `lightsource_interface/gui.jl` back to `lift` would re-issue
# `setpower(light, 0.0)` and `light_off(light)` while every state
# assertion below still passes. `RecordingLight` instead logs every
# `setpower`/`light_on`/`light_off` call it receives, so the test can
# assert directly that construction issues zero commands, regardless of
# what the starting state is.
mutable struct RecordingLight <: LightSource
    unique_id::String
    properties::LightSourceProperties
    log::Vector{Symbol}
end
RecordingLight(properties::LightSourceProperties) =
    RecordingLight("RecordingLight", properties, Symbol[])

MicroscopeControl.setpower(light::RecordingLight, ::Float64) = (push!(light.log, :setpower); nothing)
MicroscopeControl.light_on(light::RecordingLight) = (push!(light.log, :light_on); nothing)
MicroscopeControl.light_off(light::RecordingLight) = (push!(light.log, :light_off); nothing)

# A camera whose frame reads follow a script: `nothing` (a timeout, a refused read) or a frame, one per call. The
# loop needs only `is_running` and `getlastframe`; it stops being "running" once the script is used up.
mutable struct ScriptedCamera <: MicroscopeControl.Camera
    is_running::Int
    script::Vector{Any}
    reads::Int
end
ScriptedCamera(script...) = ScriptedCamera(1, collect(Any, script), 0)
function MicroscopeControl.getlastframe(camera::ScriptedCamera)
    camera.reads += 1
    frame = camera.script[camera.reads]
    camera.reads == length(camera.script) && (camera.is_running = 0)
    return frame
end

# A camera with every field the panel reads, whose commands can be made to throw.
Base.@kwdef mutable struct FaultyCamera <: MicroscopeControl.Camera
    unique_id::String = "faulty"
    exposure_time::Float64 = 0.001
    roi::CameraROI = CameraROI(0, 0, 8, 4)
    capture_mode::MicroscopeControl.HardwareImplementations.SimulatedCamera.CaptureMode = MicroscopeControl.HardwareImplementations.SimulatedCamera.LIVE
    trigger_mode::MicroscopeControl.HardwareImplementations.SimulatedCamera.TriggerMode = first(instances(MicroscopeControl.HardwareImplementations.SimulatedCamera.TriggerMode))
    sequence_length::Int = 3
    is_running::Int = 0
    fails::Set{Symbol} = Set{Symbol}()
    reads::Int = 0
    hold::Union{Nothing,Base.Event} = nothing   # a frame read waits for it
    restart_s::Float64 = 0.0                    # a start during a run stops it first and lets other tasks run, as DCAM4's can
end
function _restart(camera::FaultyCamera)
    camera.restart_s > 0 && camera.is_running == 1 || return
    camera.is_running = 0
    sleep(camera.restart_s)
end
_command(camera::FaultyCamera, name, running) =
    (camera.is_running = name in camera.fails ? camera.is_running : running; name in camera.fails && error("$name failed"); nothing)
MicroscopeControl.live(camera::FaultyCamera) = (_restart(camera); _command(camera, :live, 1))
MicroscopeControl.sequence(camera::FaultyCamera) = (_restart(camera); _command(camera, :sequence, 1))
MicroscopeControl.abort(camera::FaultyCamera) = _command(camera, :abort, 0)
MicroscopeControl.capture(camera::FaultyCamera) = (_command(camera, :capture, 0); ones(UInt16, 4, 8))
function MicroscopeControl.getlastframe(camera::FaultyCamera)
    camera.reads += 1
    camera.hold === nothing || wait(camera.hold)
    :getlastframe in camera.fails && error("getlastframe failed")
    camera.capture_mode === MicroscopeControl.HardwareImplementations.SimulatedCamera.SEQUENCE && camera.reads >= camera.sequence_length && (camera.is_running = 0)
    return ones(UInt16, 4, 8)
end

# A camera type without `is_running`, which a single frame does not need.
struct FlaglessCamera <: MicroscopeControl.Camera
    roi::CameraROI
end
MicroscopeControl.capture(::FlaglessCamera) = ones(UInt16, 4, 8)

# End a child process in bounded time: SIGTERM, a grace period, then SIGKILL, then a bounded wait. A child stuck in exit
# cleanup can survive SIGTERM, and an unbounded `wait` would then hang the suite. Returns whether the process is gone.
function terminate_process!(proc; grace = 5.0, final = 10.0)
    process_running(proc) && kill(proc, Base.SIGTERM)
    timedwait(() -> !process_running(proc), grace; pollint = 0.05) === :ok && return true
    process_running(proc) && kill(proc, Base.SIGKILL)
    return timedwait(() -> !process_running(proc), final; pollint = 0.05) === :ok
end

@testset "GUI panels" begin
    @testset "Simulated Camera" begin
        cam = SimCamera()
        before = state_snapshot(cam)
        gui(cam)
        GLMakie.closeall()
        @test state_snapshot(cam) == before
    end

    @testset "Camera panel on a camera whose id is bytes" begin
        CSC = MicroscopeControl.HardwareImplementations.ThorCamCSC
        # Positional construction bypasses SDK initialization; the keyword constructor opens hardware.
        cam = CSC.ThorCamCSCCamera(C_NULL, 3_000_000, Cint(1000), UInt8[0x31, 0x32, 0x33, 0x00, 0x7a], Cint(5),
            CameraFormat(8, 6, 1, 0, "CMOS"), Cint(2), Cint(0), Cint(1), Cint(30),
            CameraROI(3, 2, 4, 3), 3, CSC.SEQUENCE, CSC.SOFTWARE_TRIGGER, Cint(9), Cint(7), 0)
        before = state_snapshot(cam)
        screen = try
            gui(cam)
        finally
            GLMakie.closeall()
        end
        @test screen.config.title == "123"   # up to the first NUL, as export_state reports it
        @test state_snapshot(cam) == before
        @test cam.unique_id == UInt8[0x31, 0x32, 0x33, 0x00, 0x7a]

        screen = try
            gui(SimCamera())
        finally
            GLMakie.closeall()
        end
        @test screen.config.title == SimCamera().unique_id
    end

    @testset "Camera panel buttons log a command that throws" begin
        CI = MicroscopeControl.HardwareInterfaces.CameraInterface
        fig = Figure()
        cam = SimCamera()
        # A CSC capture whose frame wait times out throws; the button logs it and the window keeps working.
        button = CI.create_button(fig, 1, 1, "Start Capture", c -> error("frame wait timed out"), cam)
        @test_logs (:error, r"Camera panel: Start Capture failed") button.clicks[] = button.clicks[] + 1
        calls = Ref(0)
        ok = CI.create_button(fig, 2, 1, "Abort", c -> (calls[] += 1), cam)
        ok.clicks[] = ok.clicks[] + 1
        @test calls[] == 1
    end

    @testset "Camera live display" begin
        CI = MicroscopeControl.HardwareInterfaces.CameraInterface
        quiet(f) = Base.CoreLogging.with_logger(f, Base.CoreLogging.NullLogger())
        ended(tasks...) = timedwait(() -> all(istaskdone, tasks), 10.0; pollint = 0.005) === :ok

        # The frame loop: the blocking read on its own task, the display callback on this thread's.
        cam = SimCamera(exposure_time = 0.001, roi = CameraROI(0, 0, 8, 4))
        live(cam)
        shown = Matrix{UInt16}[]
        show_tids = Int[]
        reader, display_task, _ = CI.run_live_loop(cam; fps = 200) do frame
            push!(shown, frame)
            push!(show_tids, Threads.threadid())
        end
        @test timedwait(() -> length(shown) >= 3, 10.0; pollint = 0.005) === :ok
        @test size(first(shown)) == (4, 8)
        abort(cam)
        @test ended(reader, display_task)
        @test all(==(Threads.threadid()), show_tids)   # `@async` runs on the thread that made it: only it updates Observables

        # A nothing frame does not end the loop, and a display callback that throws does not either.
        frame = ones(UInt16, 2, 2)
        shown = Matrix{UInt16}[]
        scripted = ScriptedCamera(nothing, nothing, frame, frame, nothing, frame)
        quiet() do
            reader, display_task, _ = CI.run_live_loop(scripted; fps = 500) do f
                push!(shown, f)
                length(shown) == 1 && error("the display failed on the first frame")
            end
            @test ended(reader, display_task)
            @test !istaskfailed(reader) && !istaskfailed(display_task)
        end
        @test scripted.reads == 6
        @test length(shown) == 3

        # `stop` ends the reader without `abort`.
        cam = SimCamera(exposure_time = 0.001, roi = CameraROI(0, 0, 8, 4))
        live(cam)
        reader, display_task, stop = CI.run_live_loop(_ -> nothing, cam; fps = 200)
        stop[] = true
        @test ended(reader, display_task)
        @test cam.is_running == 1
        abort(cam)

        # The reader runs on its own thread: a read that blocks in a foreign call must not stop the render side. That
        # needs a second thread, so it runs in a `julia -t 2,1` subprocess (see the file), where `Pkg.test()` and CI
        # exercise it. The child's waits have deadlines; the parent kills it after 60 s and fails.
        check = joinpath(@__DIR__, "gui_threads_check.jl")
        outfile = tempname()
        proc = run(pipeline(ignorestatus(`$(Base.julia_cmd()) -t 2,1 --project=$(Base.active_project()) $check`); stdout = outfile, stderr = outfile); wait = false)
        finished_in_time = timedwait(() -> !process_running(proc), 60.0; pollint = 0.1) === :ok
        finished_in_time || terminate_process!(proc)
        ok = finished_in_time && !process_running(proc) && success(proc)
        ok || print(read(outfile, String))
        rm(outfile; force = true)
        @test finished_in_time
        @test ok

        # The escalation itself: a child that ignores SIGTERM is still ended, in bounded time.
        if Sys.islinux()
            stubborn = run(`bash -c 'trap "" TERM; while true; do sleep 0.2; done'`; wait = false)
            sleep(0.5)
            t0 = time()
            @test terminate_process!(stubborn; grace = 1.0, final = 10.0)
            @test !process_running(stubborn) && time() - t0 < 8
        end

        # The whole display, on the simulated camera: it runs, and closing the window stops the camera and the loop.
        cam = SimCamera(exposure_time = 0.001, roi = CameraROI(0, 0, 64, 48))
        task = quiet(() -> CI.start_live(cam))
        @test cam.is_running == 1
        sleep(0.2)
        GLMakie.closeall()
        @test timedwait(() -> cam.is_running == 0 && istaskdone(task), 10.0; pollint = 0.01) === :ok
    end

    @testset "The camera panel tells the instrument that a person stopped the camera or that it failed" begin
        CI = MicroscopeControl.HardwareInterfaces.CameraInterface
        SEQUENCE = MicroscopeControl.HardwareImplementations.SimulatedCamera.SEQUENCE
        quiet(f) = Base.CoreLogging.with_logger(f, Base.CoreLogging.NullLogger())
        soon(f) = timedwait(f, 10.0; pollint = 0.005) === :ok
        # The panel of `cam`: a function that clicks a button, the panel's window, and its line for errors.
        function panel(cam; kwargs...)
            screen = quiet(() -> gui(cam; kwargs...))
            blocks = current_figure().content
            click(label) = quiet() do
                button = only(filter(b -> b isa Button && b.label[] == label, blocks))
                button.clicks[] = button.clicks[] + 1
            end
            warning = only(filter(b -> b isa Label && b.text[] == "", blocks))
            return click, screen, warning
        end
        for start in ("Start Live", "Start Sequence")
            cam, told = FaultyCamera(), Ref(0)
            click, _, warning = panel(cam; on_stop = () -> (told[] += 1))
            @test told[] == 0                             # opening the panel says nothing
            click(start)
            @test cam.is_running == 1 && told[] == 0      # not while the camera runs
            click("Abort")
            @test cam.is_running == 0 && told[] == 1      # at once
            GLMakie.closeall()
            @test warning.text[] == ""
        end
        # ordinary use tells nothing, so no light goes off by itself: single frames, a sequence that ends, the window of a
        # run that is over, and a run that other code stops to begin its own
        cam, told = FaultyCamera(), Ref(0)
        click, _, _ = panel(cam; on_stop = () -> (told[] += 1))
        click("Start Capture"); click("Start Capture")
        cam.capture_mode = SEQUENCE
        click("Start Sequence")
        @test soon(() -> cam.is_running == 0)             # the last frame came, with the window still open
        cam.capture_mode, cam.reads = instances(typeof(SEQUENCE))[1], 0
        sleep(0.1)
        GLMakie.Makie.events(current_figure()).window_open[] = false
        click("Start Live")
        abort(cam)
        sleep(0.2)
        live(cam)
        sleep(0.2)
        @test told[] == 0 && cam.is_running == 1
        # ... whose window is over too: closing it leaves the other run alone
        GLMakie.Makie.events(current_figure()).window_open[] = false
        @test told[] == 0 && cam.is_running == 1
        quiet(GLMakie.closeall)
        abort(cam)
        # the window of an old run, closed while the camera is in a new one that another window shows; also when the old
        # window's reader has not noticed, and reads on. Closing the new window stops the camera.
        for restart in (true, false)
            cam, told, closed = FaultyCamera(), Ref(0), Ref(0)
            on_stop() = (told[] += 1)
            quiet(() -> CI.start_live(cam; on_stop, on_close = () -> (closed[] += 1)))
            old = GLMakie.Makie.events(current_figure()).window_open
            restart || (abort(cam); sleep(0.2))
            quiet(() -> CI.start_sequence(cam; on_stop))
            new = GLMakie.Makie.events(current_figure()).window_open
            old[] = false
            sleep(0.1)
            @test cam.is_running == 1 && told[] == closed[] == 0
            new[] = false
            @test cam.is_running == 0 && told[] == 1
            quiet(GLMakie.closeall)
        end
        # the window of a start that the camera refused because of a run that goes on
        cam, told = FaultyCamera(), Ref(0)
        live(cam)
        push!(cam.fails, :live)
        @test_throws "live failed" quiet(() -> CI.start_live(cam; on_stop = () -> (told[] += 1)))
        quiet(GLMakie.closeall)
        @test cam.is_running == 1 && told[] == 0
        abort(cam)
        # closing the live window, also when the abort throws; the camera is then still running, and the light goes off
        for fails in (Set{Symbol}(), Set([:abort]))
            cam, told, closed = FaultyCamera(; fails), Ref(0), Ref(0)
            quiet(() -> CI.start_live(cam; on_stop = () -> (told[] += 1), on_close = () -> (closed[] += 1)))
            quiet(GLMakie.closeall)                       # the failed abort is logged, not thrown
            @test told[] >= 1 && closed[] == 1
            cam.is_running = 0
        end
        # on_close runs before the camera is stopped, which may fail or not return. An error in it is logged before the
        # camera is asked to stop, and does not keep it from being stopped. Each runs once, also for a close reported twice,
        # as a click on the window's close button is.
        for fails in (false, true)
            cam, order = FaultyCamera(), Any[]
            close_it() = (window = GLMakie.Makie.events(current_figure()).window_open; window[] = false; notify(window))
            quiet(() -> CI.create_display(cam, CI.live; on_stop = () -> push!(order, :on_stop => cam.is_running),
                on_close = () -> (push!(order, :on_close => cam.is_running); fails && error("a light refused"))))
            logs, _ = Test.collect_test_logs(close_it)
            @test order == [:on_close => 1, :on_stop => 0] && cam.is_running == 0
            @test count(l -> occursin("on_close failed", string(l.message)), logs) == fails
            quiet(GLMakie.closeall)
        end
        # while on_close waits, the frames end and the camera is not yet asked to stop
        cam, go = FaultyCamera(), Base.Event()
        shown = quiet(() -> CI.create_display(cam, CI.sequence; on_close = () -> wait(go)))
        window = GLMakie.Makie.events(current_figure()).window_open
        closing = @async (window[] = false)
        @test soon(() -> istaskdone(shown)) && cam.is_running == 1
        notify(go)
        @test soon(() -> istaskdone(closing)) && cam.is_running == 0
        quiet(GLMakie.closeall)
        # a button that the camera refuses because it is running leaves that run and its light alone
        for (button, refused) in (("Start Capture", :capture), ("Start Live", :live), ("Start Sequence", :sequence))
            cam, told = FaultyCamera(), Ref(0)
            click, _, _ = panel(cam; on_stop = () -> (told[] += 1))
            click("Start Live")
            push!(cam.fails, refused)
            click(button)
            sleep(0.2)
            @test told[] == 0 && cam.is_running == 1
            click("Abort")
            quiet(GLMakie.closeall)
        end
        # Abort while the window's reader still waits for a frame: the light does not wait for the reader
        cam, told = FaultyCamera(; hold = Base.Event()), Ref(0)
        click, _, _ = panel(cam; on_stop = () -> (told[] += 1))
        click("Start Live")
        @test soon(() -> cam.reads == 1) && told[] == 0
        click("Abort")
        @test told[] == 1 && cam.reads == 1
        # a new run, and then the old reader gets its frame: the light of the new run stays on
        click("Start Live")
        @test soon(() -> cam.reads == 2)
        notify(cam.hold)
        @test soon(() -> cam.reads > 4)
        @test told[] == 1 && cam.is_running == 1
        click("Abort")
        quiet(GLMakie.closeall)
        # a start during a run that stops it first, with other tasks running in between: the new run keeps its light
        for button in ("Start Live", "Start Sequence")
            cam, told = FaultyCamera(; restart_s = 0.3), Ref(0)
            click, _, _ = panel(cam; on_stop = () -> (told[] += 1))
            click("Start Live")
            sleep(0.1)
            click(button)
            sleep(0.2)
            @test told[] == 0 && cam.is_running == 1
            click("Abort")
            @test told[] >= 1
            quiet(GLMakie.closeall)
        end
        # a start that throws before the camera is asked, since the window cannot be made
        cam, told = FaultyCamera(; roi = CameraROI(0, 0, -8, 4)), Ref(0)
        click, _, _ = panel(cam; on_stop = () -> (told[] += 1))
        click("Start Live")
        @test told[] == 1
        quiet(GLMakie.closeall)
        # without on_stop a single frame does not ask for a running flag
        @test quiet(() -> CI.start_capture(FlaglessCamera(CameraROI(0, 0, 8, 4)))) isa GLMakie.Screen
        quiet(GLMakie.closeall)
        # the functions called without the panel tell it too when the start throws, and still throw
        for (f, fails) in ((CI.start_live, :live), (CI.start_sequence, :sequence), (CI.start_capture, :capture))
            cam, told = FaultyCamera(; fails = Set([fails])), Ref(0)
            @test_throws "$fails failed" quiet(() -> f(cam; on_stop = () -> (told[] += 1)))
            @test told[] == 1
            quiet(GLMakie.closeall)
        end
        # a start that fails without an error, as a driver that only logs it
        cam, told = FaultyCamera(), Ref(0)
        quiet(() -> CI.create_display(cam, _ -> nothing; on_stop = () -> (told[] += 1)))
        @test told[] == 1
        quiet(GLMakie.closeall)
        # a camera that fails while it runs, and commands that throw
        for (button, fails) in (("Start Live", [:getlastframe]), ("Start Capture", [:capture]),
                ("Start Live", [:live]), ("Start Sequence", [:sequence]), ("Abort", [:abort]))
            cam, told = FaultyCamera(; fails = Set(fails)), Ref(0)
            click, _, _ = panel(cam; on_stop = () -> (told[] += 1))
            click(button)
            @test soon(() -> told[] >= 1)
            cam.is_running = 0
            quiet(GLMakie.closeall)
        end
        # an error in on_stop is shown in the panel, does not end it, and goes away when a later call works
        cam, broken = FaultyCamera(), Ref(true)
        click, _, warning = panel(cam; on_stop = () -> broken[] && error("the laser did not answer"))
        click("Abort")
        @test occursin("may still be on", warning.text[]) && occursin("the laser did not answer", warning.text[])
        broken[] = false
        click("Abort")
        @test warning.text[] == ""
        quiet(GLMakie.closeall)
        # without it the panel works as it did
        cam = FaultyCamera()
        click, _, _ = panel(cam)
        click("Start Live")
        @test cam.is_running == 1
        click("Abort")
        @test cam.is_running == 0
        quiet(GLMakie.closeall)
    end

    @testset "Simulated Light Source" begin
        light = SimLight()
        before = state_snapshot(light)
        screen = gui(light)
        @test screen isa GLMakie.Screen
        close(screen)
        GLMakie.closeall()
        @test state_snapshot(light) == before
        # Belt-and-suspenders check naming the exact fields item 1 was about.
        @test light.properties.power == before[1]["power"]
        @test light.properties.is_on == before[1]["is_on"]

        # Command-based check, using starting states a snapshot can't
        # probe: on at construction; stored power off the slider's
        # `min_power:0.1:max_power` grid; stored power outside
        # `min_power..max_power` entirely. Each must still issue zero
        # commands when the panel is merely constructed.
        cases = (
            on_at_start = LightSourceProperties("mW", 0.0, true, 0.0, 100.0),
            off_grid_power = LightSourceProperties("mW", 33.33, false, 0.0, 100.0),
            out_of_range_power = LightSourceProperties("mW", 150.0, false, 0.0, 100.0),
        )
        for (name, properties) in pairs(cases)
            rec = RecordingLight(properties)
            gui(rec)
            GLMakie.closeall()
            @test isempty(rec.log)
        end
    end

    @testset "Simulated Stage" begin
        # The panel titles its window with the stage's label: `stagelabel` on a real stage, `label` on the
        # simulated ones. Opening it must not touch the stage.
        for (ctor, label) in ((SimStage3d, "Simulated 3D Stage"), (SimStage2d, "Simulated 2D Stage"),
                              (SimStage1d, "Simulated 1D Stage"))
            stage = ctor()
            before = state_snapshot(stage)
            screen = try
                gui(stage)
            finally
                GLMakie.closeall()
            end
            @test screen.config.title == label
            @test state_snapshot(stage) == before
        end
        let stage = SimStage2d(label="Custom label")
            screen = try
                gui(stage)
            finally
                GLMakie.closeall()
            end
            @test screen.config.title == "Custom label"
        end
    end

    # The DiodeLaser panels extend the no-commands-on-open rule to reads: a
    # panel must issue neither a command nor a poll until the user asks.
    # `SimDiodeLaser` logs reads as well as commands, and the fake Kinesis SDK
    # records every call, so both halves are assertable on both.
    @testset "Diode laser panels issue nothing on open" begin
        cp_props() = LightSourceProperties("mW", 0.0, false, 1.0, 70.0)
        sims = (SimDiodeLaser(; mode=ConstantCurrent(), min_current=70.0, max_current=150.0),
                SimDiodeLaser(; mode=ConstantPhotocurrent(), max_current=160.0, wa_calibration=TEST_WA_CALIBRATION, tia_range=1e-3,
                              tec_stabilised=missing, properties=cp_props()))
        for sim in sims
            initialize(sim)
            empty!(sim.log)
            before = state_snapshot(sim)
            gui(sim)
            GLMakie.closeall()
            @test isempty(sim.log)
            @test isequal(state_snapshot(sim), before)
        end

        FakeKinesis.reset!()
        for laser in (TCubeLaser("00000000"; mode=ConstantCurrent()),
                      TCubeLaser("00000000"; mode=ConstantPhotocurrent(), wa_calibration=TEST_WA_CALIBRATION,
                                 tia_range=1e-3, tec_stabilised=missing, properties=cp_props(), max_current=160.0,
                                 lock_check_s=0.1))
            gui(laser)
            GLMakie.closeall()
        end
        @test isempty(FakeKinesis.calls)
    end

    # The beam-steering panel wires its sliders with `on`, so opening it writes nothing;
    # moving a slider writes both axes, and Zero writes 0 V without the sliders' grid-rounded
    # values following it out.
    @testset "Beam steering panel" begin
        b = RecordingBackend()
        galvo = Galvo(b; xlimits = (-2.0, 2.0), ylimits = (-1.0, 3.0))
        eod = EOD(RecordingBackend())
        for dev in (galvo, eod)
            initialize(dev)
            setvoltage(dev, 0.5, 0.25)
        end
        n = length(b.writes)
        fig = gui(galvo)
        @test length(b.writes) == n
        @test occursin("crystal", MicroscopeControl.HardwareInterfaces.BeamSteeringInterface.panel_readout(eod))
        gui(eod)

        sliders = [c for c in fig.content if c isa Slider]
        @test length(sliders) == 2
        set_close_to!(sliders[1], 1.0)
        @test length(b.writes) == n + 1
        @test b.writes[end][1] ≈ 1.0 atol = 0.01
        # The axis that was not dragged keeps the device's commanded value, not its slider's grid-rounded one.
        @test b.writes[end][2] == 0.25
        # A move made behind the panel's back (a script) is not undone by the next drag of the other axis.
        setvoltage(galvo, 1.0, -0.5)
        set_close_to!(sliders[1], 0.5)
        @test b.writes[end][2] == -0.5
        buttons = [c for c in fig.content if c isa Button]
        buttons[1].clicks[] += 1
        @test b.writes[end] == (0.0, 0.0)
        @test getvoltage(galvo) == (0.0, 0.0)
        GLMakie.closeall()
    end

    # The toggle's label follows the driver's `is_on`, not the click: a
    # `light_off` that fails leaves the diode on, and the panel must say so.
    @testset "Output toggle reports the driver's state, not the click" begin
        FakeKinesis.reset!()
        laser = TCubeLaser("00000000"; mode=ConstantCurrent())
        initialize(laser)
        light_on(laser)
        fig = Figure()
        message = Label(fig[1, 1], "")
        (; toggle, status, poll_task) = MicroscopeControl.LightSourceInterface._attach_output_toggle!(fig, 2, laser, message)
        @test toggle.active[] && status[] == "output on"
        FakeKinesis.fail!("LD_DisableOutput")
        toggle.active[] = false
        @test laser.properties.is_on
        @test status[] == "output on"
        @test toggle.active[]
        @test startswith(message.text[], "refused")
        # A command that works is followed by the label.
        delete!(FakeKinesis.status, "LD_DisableOutput")
        toggle.active[] = false
        @test !laser.properties.is_on && status[] == "output off" && !toggle.active[]
        fig.scene.events.window_open[] = false
        @test timedwait(() -> istaskdone(poll_task), 1.5; pollint=0.01) === :ok
        GLMakie.closeall()
    end
end
