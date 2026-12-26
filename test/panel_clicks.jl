# What a click on a panel starts does not run inside Makie's handling of the mouse event (`MicroscopeControl.gui_on`).
# On an instrument several windows are open, and each one's loop reads the mouse for all of them: while a command waits in
# the handling of a click, a movement of the mouse is handled inside it. The tests do the same with two tasks. The commands
# of the stand-ins wait for `GATE`.
module PanelClickTests
using MicroscopeControl, Test, GLMakie
using GLMakie.Makie: Mouse, MouseButtonEvent, events
const MC = MicroscopeControl
const Sim = MC.HardwareImplementations.SimulatedCamera

const GATE, STARTED = Ref(Base.Event()), Any[]
closed!() = (GATE[] = Base.Event(); empty!(STARTED))
waits(what) = (push!(STARTED, what); wait(GATE[]))
soon(f) = timedwait(f, 10.0; pollint = 0.005) === :ok

Base.@kwdef mutable struct GateCamera <: MC.Camera
    unique_id::String = "gate"
    exposure_time::Float64 = 0.001
    roi::CameraROI = CameraROI(0, 0, 8, 4)
    capture_mode::Sim.CaptureMode = Sim.LIVE
    trigger_mode::Sim.TriggerMode = first(instances(Sim.TriggerMode))
    sequence_length::Int = 3
    is_running::Int = 0
end
MC.abort(::GateCamera) = waits(:abort)

mutable struct GateLight <: MC.LightSource
    unique_id::String
    properties::LightSourceProperties
end
GateLight() = GateLight("gate", LightSourceProperties("mW", 0.0, false, 0.0, 10.0))
function MC.light_on(light::GateLight)
    before = length(STARTED)
    waits(:on)
    length(STARTED) > before + 1 && error("superseded")     # as a laser's `light_on` that a later `light_off` overtook
    light.properties.is_on = true
end
MC.light_off(light::GateLight) = (push!(STARTED, :off); light.properties.is_on = false; nothing)
MC.setpower(light::GateLight, power::Float64) = (waits(power); light.properties.power = power; nothing)

# As the ProScan's: `move` waits until the stage has arrived, and throws when it was stopped or got another target.
mutable struct GateStage <: MC.Stage
    stagelabel::String
    dimensions::Int
    connectionstatus::Bool
    at::Float64
    stopped::Bool
    real_x::Float64; real_y::Float64; real_z::Float64
    targ_x::Float64; targ_y::Float64; targ_z::Float64
    range_x::Tuple{Float64,Float64}; range_y::Tuple{Float64,Float64}; range_z::Tuple{Float64,Float64}
end
GateStage(n) = GateStage("gate", n, true, 0.0, false, zeros(6)..., (-100.0, 100.0), (-100.0, 100.0), (-100.0, 100.0))
function MC.move(s::GateStage, x::Float64, rest::Float64...)
    s.stopped = false
    waits((x, rest...))
    s.targ_x == x || error("another move was accepted")
    s.stopped && error("the move ended short")
    s.at = x
    return nothing
end
MC.stopmotion(s::GateStage) = (push!(STARTED, :stop); s.stopped = true; notify(GATE[]); nothing)
MC.getposition(s::GateStage) = (s.real_x = s.at; nothing)

# --- the mouse, on a panel that is open: the display's own mouse is taken off it
function opened(panel)
    screen = redirect_stdout(panel, devnull)
    GLMakie.Makie.disconnect!(screen, GLMakie.Makie.mouse_position)
    return current_figure()
end
the(fig, T, label = nothing) = only(filter(b -> b isa T && (label === nothing || b.label[] == label), fig.content))
function place(control, at = 0.5)
    box = control.layoutobservables.computedbbox[]
    return (minimum(box)[1] + at * widths(box)[1], minimum(box)[2] + widths(box)[2] / 2)
end
move_to(fig, p) = (events(fig).mouseposition[] = Float64.(p); nothing)
press(fig) = (events(fig).mousebutton[] = MouseButtonEvent(Mouse.left, Mouse.press); nothing)
release(fig) = (events(fig).mousebutton[] = MouseButtonEvent(Mouse.left, Mouse.release); nothing)

# Two clicks, with the mouse moved while what the first one started still waits.
function clicked_twice(fig, control)
    closed!()
    p = place(control)
    move_to(fig, p); press(fig)
    first_click = @async release(fig)
    @test soon(() -> length(STARTED) == 1)
    move_to(fig, p .+ 10); move_to(fig, p)
    notify(GATE[])
    @test soon(() -> istaskdone(first_click))
    sleep(0.05)
    press(fig); release(fig)
    sleep(0.05)
    return length(STARTED)
end

@testset "a click on Abort, Stop or a light's switch acts also when the mouse moved during the click before" begin
    fig = opened(() -> gui(GateCamera()))
    @test clicked_twice(fig, the(fig, Button, "Abort")) == 2
    GLMakie.closeall()
    for n in 1:3
        fig = opened(() -> gui(GateStage(n)))
        type = first(filter(b -> b isa Textbox, fig.content))
        closed!()
        type.stored_string[] = join(fill("5", n), ",")          # a move that waits, in a window of its own
        @test soon(() -> length(STARTED) == 1)
        move_to(fig, place(the(fig, Button, "Stop Motion"))); press(fig); release(fig)
        @test soon(() -> :stop in STARTED)                       # Stop acts during the move
        GLMakie.closeall()
    end
    fig = opened(() -> gui(GateLight()))
    @test clicked_twice(fig, the(fig, Toggle)) == 2 && STARTED == [:on, :off]
    GLMakie.closeall()
end

@testset "a light's switch during a command" begin
    light = GateLight()
    fig = opened(() -> gui(light))
    toggle = the(fig, Toggle)
    message = only(filter(b -> b isa Label && isempty(b.text[]), fig.content))
    closed!()
    click() = (move_to(fig, place(toggle)); press(fig); release(fig))
    @test_logs (:info, r"later click overtook") match_mode = :any begin
        click()
        @test soon(() -> STARTED == [:on])
        sleep(1.2)                                               # the panel reads the light every 0.5 s, and it is not on yet
        @test toggle.active[]
        click()                                                  # so this is a switch-off, and it does not wait
        @test soon(() -> STARTED == [:on, :off]) && !toggle.active[]
        notify(GATE[]); sleep(0.05)
    end
    @test !light.properties.is_on && !toggle.active[] && message.text[] == ""
    GLMakie.closeall()
end

@testset "a light's slider is let go when the button is, and sends the newest level" begin
    fig = opened(() -> gui(GateLight()))
    slider = the(fig, Slider)
    closed!()
    move_to(fig, place(slider, 0.3))
    pressed = @async press(fig)
    @test soon(() -> length(STARTED) == 1)
    release(fig)                                                 # while the command of the press still waits
    notify(GATE[])
    @test soon(() -> istaskdone(pressed))
    level = slider.value[]
    foreach(at -> move_to(fig, place(slider, at)), 0.4:0.1:0.7)
    sleep(0.05)
    @test slider.value[] == level && STARTED == [level]          # it does not follow the mouse
    # dragged: one command at a time, and after it the level that the slider has then
    closed!()
    move_to(fig, place(slider, 0.2)); press(fig)
    @test soon(() -> length(STARTED) == 1)
    foreach(at -> move_to(fig, place(slider, at)), 0.4:0.1:0.8)
    sleep(0.05)
    @test length(STARTED) == 1
    release(fig)
    notify(GATE[])
    @test soon(() -> length(STARTED) == 2) && last(STARTED) == slider.value[]
    sleep(0.05)
    @test length(STARTED) == 2
    GLMakie.closeall()
end

@testset "a stage whose move waits for the end: clicks during it" begin
    stage = GateStage(1)
    fig = opened(() -> gui(stage))
    # a second click within 0.2 s is a double click to Makie, and no click
    click(label) = (sleep(0.25); move_to(fig, place(the(fig, Button, label))); press(fig); release(fig); sleep(0.05))
    # the steps of two clicks add up, and the move that the second one replaced is not an error
    closed!()
    logs, _ = Test.collect_test_logs() do
        click("---->"); click("---->")
        notify(GATE[]); sleep(0.05)
    end
    @test STARTED == [(0.1,), (0.2,)] && stage.targ_x == 0.2 && stage.at == 0.2
    @test !any(l -> l.level >= Base.CoreLogging.Warn, logs)
    # after a Stop an arrow steps from where the stage stands, not from where the stopped move began or was to end
    closed!()
    click("---->")
    @test STARTED == [(0.2 + 0.1,)]
    stage.at = 7.0
    Test.collect_test_logs(() -> click("Stop Motion"))
    closed!()
    click("---->")
    @test STARTED == [(7.1,)]
    notify(GATE[]); sleep(0.05)
    GLMakie.closeall()
end

@testset "a command of a panel that throws is logged with its name" begin
    @test_logs (:error, "Panel: Stop failed") wait(MC.gui_action(() -> error("no answer"), "Panel: Stop"))
    newest, done = MC.GuiNewest("Slider"), Any[]
    @test_logs (:error, "Slider failed") begin
        newest(() -> error("refused")); newest(() -> push!(done, :x), :x); newest(() -> push!(done, :y), :y)
        sleep(0.05)
    end
    @test done == [:x, :y]                                       # one that throws does not end the ones that follow
end
end # module PanelClickTests
