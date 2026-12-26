# What a click on a panel starts does not run inside Makie's handling of the mouse event (`MicroscopeControl.gui_on`).
# On an instrument several windows are open, and each one's loop reads the mouse for all of them: while a command waits in
# the handling of a click, a movement of the mouse is handled inside it. The tests do the same with two tasks. The commands
# of the stand-ins wait for `GATE`.
module PanelClickTests
using MicroscopeControl, Test, GLMakie
using GLMakie.Makie: Mouse, MouseButtonEvent, events
using GLMakie.Makie.Colors: red, green, blue
const MC = MicroscopeControl
const Sim = MC.HardwareImplementations.SimulatedCamera
const BS = MC.HardwareInterfaces.BeamSteeringInterface

const GATE, STARTED = Ref(Base.Event()), Any[]
closed!() = (GATE[] = Base.Event(); empty!(STARTED))
waits(what) = (push!(STARTED, what); wait(GATE[]))
# lets what waits go on; what it starts next waits at a new gate
pass() = (old = GATE[]; GATE[] = Base.Event(); notify(old); sleep(0.15))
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
    refuses::Bool
end
GateLight() = GateLight("gate", LightSourceProperties("mW", 0.0, false, 0.0, 10.0), false)
function MC.light_on(light::GateLight)
    before = length(STARTED)
    waits(:on)
    length(STARTED) > before + 1 && error("superseded")     # as a laser's `light_on` that a later `light_off` overtook
    light.properties.is_on = true
end
function MC.light_off(light::GateLight)
    push!(STARTED, :off)
    light.refuses && error("no answer")
    light.properties.is_on = false
    return nothing
end
MC.setpower(light::GateLight, power::Float64) = (waits(power); light.properties.power = power; nothing)

# As the ProScan's: `move` waits until the stage has arrived, and throws when it was stopped or got another target.
mutable struct GateStage <: MC.Stage
    stagelabel::String
    dimensions::Int
    connectionstatus::Bool
    at::Float64
    stopped::Bool
    stop_waits::Bool
    fails::Set{Float64}      # moves to these x end with an error
    real_x::Float64; real_y::Float64; real_z::Float64
    targ_x::Float64; targ_y::Float64; targ_z::Float64
    range_x::Tuple{Float64,Float64}; range_y::Tuple{Float64,Float64}; range_z::Tuple{Float64,Float64}
end
GateStage(n) = GateStage("gate", n, true, 0.0, false, false, Set{Float64}(), zeros(6)..., (-100.0, 100.0), (-100.0, 100.0), (-100.0, 100.0))
function MC.move(s::GateStage, x::Float64, rest::Float64...)
    s.stopped = false
    waits((x, rest...))
    s.targ_x == x || error("another move was accepted")
    s.stopped && error("the move ended short")
    x in s.fails && error("the move was refused")
    s.at = x
    return nothing
end
function MC.stopmotion(s::GateStage)
    s.stop_waits && return waits(:stop)
    push!(STARTED, :stop)
    s.stopped = true
    notify(GATE[])
    return nothing
end
MC.getposition(s::GateStage) = (yield(); s.real_x = s.at; nothing)
MC.initialize(::GateStage) = waits(:initialize)
MC.shutdown(::GateStage) = (push!(STARTED, :shutdown); nothing)

struct GateBackend <: MC.SteeringBackend end
BS.write_voltages!(::GateBackend, vx::Float64, vy::Float64) = waits((vx, vy))
BS.openbackend!(::GateBackend) = nothing
BS.closebackend!(::GateBackend) = nothing

# --- the mouse, on a panel that is open: the display's own mouse is taken off it, for Makie and for `gui_act_at_press`
function opened(panel)
    before = GLMakie.Makie.current_figure()
    shown = redirect_stdout(panel, devnull)
    fig = shown isa Figure ? shown : current_figure()
    @assert fig !== before
    screen = GLMakie.Makie.getscreen(fig.scene)
    GLMakie.Makie.disconnect!(screen, GLMakie.Makie.mouse_position)
    calm(fig)
    GLMakie.GLFW.SetCursorPosCallback(GLMakie.to_native(screen), nothing)
    GLMakie.Makie.disconnect!(GLMakie.to_native(screen), GLMakie.Makie.hasfocus)      # the test says which window is in front
    in_front(fig, true)
    move_to(fig, (1.0, 1.0))
    return fig
end
the(fig, T, label = nothing) = only(filter(b -> b isa T && (label === nothing || b.label[] == label), fig.content))
function place(control, at = 0.5)
    box = control.layoutobservables.computedbbox[]
    return (minimum(box)[1] + at * widths(box)[1], minimum(box)[2] + widths(box)[2] / 2)
end
# Each event comes in a task of its own, as from the loop of another window. A panel that waits inside the handling of one
# does not hold up the test, which goes on after half a second.
event(f) = (task = @async f(); timedwait(() -> istaskdone(task), 0.5; pollint = 0.005); nothing)
in_front(fig, yes) = (events(fig).hasfocus[] = yes; calm(fig))
# `seen`: also by Makie, which reads the mouse once a frame, and not while another window has the keyboard
move_to(fig, p; seen = true) = event() do
    haskey(MC._MOUSE, fig.scene) && (MC._MOUSE[fig.scene].place = Float64.(p))
    seen && (events(fig).mouseposition[] = Float64.(p))
end
press(fig) = event(() -> events(fig).mousebutton[] = MouseButtonEvent(Mouse.left, Mouse.press))
release(fig) = event(() -> events(fig).mousebutton[] = MouseButtonEvent(Mouse.left, Mouse.release))
# To Makie a second click within 0.2 s of the window's own time is a double click, and no click.
calm(fig) = (from = events(fig).tick[].time; soon(() -> events(fig).tick[].time > from + 0.25))
click(fig, control) = (calm(fig); move_to(fig, place(control)); press(fig); release(fig); sleep(0.15))

# How many commands two clicks start, with the mouse moved while what the first one started still waits.
function clicked_twice(fig, control)
    closed!()
    click(fig, control)
    @test soon(() -> length(STARTED) == 1)
    p = place(control)
    move_to(fig, p .+ 10); move_to(fig, p)
    pass()
    click(fig, control)
    pass()
    return length(STARTED)
end

@testset "a click on Abort, Stop or a light's switch acts also when the mouse moved during the click before" begin
    fig = opened(() -> gui(GateCamera()))
    @test clicked_twice(fig, the(fig, Button, "Abort")) == 2
    GLMakie.closeall()
    for n in 1:3
        stage = GateStage(n)
        fig = opened(() -> gui(stage))
        stop = the(fig, Button, "Stop Motion")
        stage.stop_waits = true
        @test clicked_twice(fig, stop) == 2
        stage.stop_waits = false
        # and Stop acts during a move that waits, with this window alone
        closed!()
        event(() -> first(filter(b -> b isa Textbox, fig.content)).stored_string[] = join(fill("5", n), ","))
        @test soon(() -> length(STARTED) == 1)
        Test.collect_test_logs(() -> click(fig, stop))
        @test last(STARTED) == :stop && length(STARTED) == 2
        GLMakie.closeall()
    end
    fig = opened(() -> gui(GateLight()))
    @test clicked_twice(fig, the(fig, Toggle)) == 2 && STARTED == [:on, :off]
    GLMakie.closeall()
end

# One press and release, the hand moving by `pixels` in between; `off`: it leaves the control before it lets go. The number of
# commands begun before the release, and after it.
function by_a_moving_hand(fig, control, pixels; off = false)
    calm(fig)
    control isa Toggle && sleep(0.4)                             # two clicks on a switch within 0.5 s can be a double click
    empty!(STARTED)
    p = place(control)
    move_to(fig, p); press(fig)
    move_to(fig, p .+ (pixels / 2, 0)); move_to(fig, p .+ (pixels, 0))
    off && move_to(fig, p .+ (0, 100))
    sleep(0.02)
    before = length(STARTED)
    release(fig)
    sleep(0.02)
    return before, length(STARTED)
end

@testset "a click by a hand that moves counts, and Abort and Stop act at the press" begin
    GATE[] = Base.Event(); notify(GATE[])                        # nothing waits here
    fig = opened(() -> gui(GateCamera()))
    foreach(pixels -> (@test by_a_moving_hand(fig, the(fig, Button, "Abort"), pixels) == (1, 1)), (0, 3, 10))
    @test by_a_moving_hand(fig, the(fig, Button, "Abort"), 0; off = true) == (1, 1)
    GLMakie.closeall()
    for n in 1:3
        fig = opened(() -> gui(GateStage(n)))
        stop, arrow = the(fig, Button, "Stop Motion"), the(fig, Button, n == 1 ? "---->" : ">")
        foreach(pixels -> (@test by_a_moving_hand(fig, stop, pixels) == (1, 1)), (0, 3, 10))
        foreach(pixels -> (@test by_a_moving_hand(fig, arrow, pixels) == (0, 1)), (0, 3, 10))
        @test by_a_moving_hand(fig, arrow, 3; off = true) == (0, 0)      # letting go beside it takes the click back
        GLMakie.closeall()
    end
    fig = opened(() -> gui(GateLight()))
    for pixels in (0, 3, 10)      # on when it is let go, and off at the press; it stays off
        @test by_a_moving_hand(fig, the(fig, Toggle), pixels) == (0, 1) && STARTED == [:on]
        @test by_a_moving_hand(fig, the(fig, Toggle), pixels) == (1, 1) && STARTED == [:off]
    end
    @test by_a_moving_hand(fig, the(fig, Toggle), 3; off = true) == (0, 0)
    GLMakie.closeall()
end

@testset "a stop acts from another window, and only when it is clicked" begin
    GATE[] = Base.Event(); notify(GATE[])
    # Makie saw the mouse at `seen` last; then it goes to `at`, with another window in front, and clicks. The commands begun.
    function from_another_window(fig, seen, at)
        in_front(fig, true)
        move_to(fig, seen)
        in_front(fig, false)
        empty!(STARTED)
        move_to(fig, at; seen = false)
        event(() -> events(fig).hasfocus[] = true)               # the click brings the window to the front ...
        press(fig); release(fig)                                 # ... and is over before the next picture
        sleep(0.05)
        return copy(STARTED)
    end
    # The window is in front; the mouse goes from `seen` to `at` and clicks before the next picture.
    function at_once(fig, seen, at)
        in_front(fig, true)
        move_to(fig, seen)
        empty!(STARTED)
        move_to(fig, at; seen = false); press(fig); release(fig)
        sleep(0.05)
        return copy(STARTED)
    end
    beside = (1.0, 1.0)
    for (panel, stop, started, other) in ((GateCamera(), "Abort", :abort, "Start Live"), (GateStage(1), "Stop Motion", :stop, "Home"),
                                          (GateStage(2), "Stop Motion", :stop, "Home"), (GateStage(3), "Stop Motion", :stop, "Home"))
        fig = opened(() -> gui(panel))
        control, ordinary = place(the(fig, Button, stop)), place(the(fig, Button, other))
        @test from_another_window(fig, beside, control) == [started]
        @test from_another_window(fig, control, beside) == []            # the mouse was last seen on it, and is elsewhere
        @test from_another_window(fig, control, ordinary) == []          # the other buttons need the window in front, as it was
        @test at_once(fig, beside, control) == [started]
        @test at_once(fig, control, beside) == at_once(fig, ordinary, beside) == []
        GLMakie.closeall()
    end
    light = GateLight()
    fig = opened(() -> gui(light))
    switch = place(the(fig, Toggle))
    @test from_another_window(fig, beside, switch) == [] && !light.properties.is_on
    @test by_a_moving_hand(fig, the(fig, Toggle), 0) == (0, 1) && light.properties.is_on
    @test from_another_window(fig, switch, beside) == [] && light.properties.is_on
    @test at_once(fig, switch, beside) == [] && light.properties.is_on
    @test from_another_window(fig, beside, switch) == [:off] && !light.properties.is_on
    @test at_once(fig, switch, beside) == [] && at_once(fig, beside, switch) == [:on]
    GLMakie.closeall()
end

@testset "`gui_on` in a window outside the package" begin
    fig = opened() do
        figure = Figure()
        stop, go = Button(figure[1, 1]; label = "Stop"), Button(figure[2, 1]; label = "Go")
        for _ in 1:2      # a second listener acts beside the first one, and no click counts twice
            MC.gui_on(_ -> push!(STARTED, :stop), stop; at_press = true)
            MC.gui_on(_ -> push!(STARTED, :go), go)
        end
        display(GLMakie.Screen(), figure)
        figure
    end
    stop, go = the(fig, Button, "Stop"), the(fig, Button, "Go")
    hover = stop.buttoncolor_hover[]
    foreach(pixels -> (@test by_a_moving_hand(fig, stop, pixels) == (2, 2)), (0, 5))
    foreach(pixels -> (@test by_a_moving_hand(fig, go, pixels) == (0, 2)), (0, 5))
    @test stop.buttoncolor_hover[] == hover
    empty!(STARTED)
    Main.acted(() -> (stop.clicks[] += 1)); Main.acted(() -> (go.clicks[] += 1))     # by a program
    @test STARTED == [:stop, :stop, :go, :go]
    GLMakie.closeall()
end

@testset "a light's switch" begin
    light = GateLight()
    fig = opened(() -> gui(light))
    toggle, slider = the(fig, Toggle), the(fig, Slider)
    message = only(filter(b -> b isa Label && isempty(b.text[]), fig.content))
    # off during the switch-on: it does not wait, and the light ends off
    closed!()
    @test_logs (:info, r"later click overtook") match_mode = :any begin
        click(fig, toggle)
        @test STARTED == [:on]
        sleep(1.2)                                               # the panel reads the light every 0.5 s, and it is not on yet
        @test toggle.active[]
        click(fig, toggle)
        @test STARTED == [:on, :off] && !toggle.active[]
        pass()
    end
    @test !light.properties.is_on && !toggle.active[] && message.text[] == ""
    # on after a level that waits for the one before it: the light comes on at the newest level
    closed!()
    event(() -> set_close_to!(slider, 8.0)); sleep(0.15)
    event(() -> set_close_to!(slider, 2.0))
    click(fig, toggle)
    @test STARTED == [8.0]
    pass(); pass(); pass()
    @test STARTED == [8.0, 2.0, :on] && light.properties.is_on && light.properties.power == 2.0
    # on, with a level asked for before it and one after it, while an earlier level is being sent: on at the one before
    event(() -> MC.light_off(light)); closed!()
    @test soon(() -> !toggle.active[])
    event(() -> set_close_to!(slider, 9.0)); sleep(0.15)
    event(() -> set_close_to!(slider, 1.0))
    click(fig, toggle)
    event(() -> set_close_to!(slider, 4.0)); event(() -> set_close_to!(slider, 5.0))
    foreach(_ -> pass(), 1:4)
    @test STARTED == [9.0, 1.0, :on, 5.0] && light.properties.is_on && light.properties.power == 5.0
    # on, and off again before its turn has come: it is not sent
    event(() -> MC.light_off(light)); closed!()
    @test soon(() -> !toggle.active[])
    event(() -> set_close_to!(slider, 3.0))
    click(fig, toggle); click(fig, toggle)
    pass(); pass()
    @test STARTED == [3.0, :off] && !light.properties.is_on
    GLMakie.closeall()
end

@testset "a double click on a light's switch counts once" begin
    GATE[] = Base.Event(); notify(GATE[])
    light = GateLight()
    fig = opened(() -> gui(light))
    toggle = the(fig, Toggle)
    function clicks(n)
        sleep(0.6); calm(fig)
        empty!(STARTED)
        move_to(fig, place(toggle))
        foreach(_ -> (press(fig); release(fig)), 1:n)
        sleep(0.1)
        return copy(STARTED)
    end
    @test clicks(2) == [:on] && light.properties.is_on && toggle.active[]
    @test clicks(2) == [:off] && !light.properties.is_on && !toggle.active[]
    @test clicks(1) == [:on] && clicks(1) == [:off]
    @test clicks(1) == [:on]
    sleep(0.3); empty!(STARTED); press(fig); release(fig); sleep(0.05)      # later than a double click: an off is an off
    @test STARTED == [:off] && !light.properties.is_on
    GLMakie.closeall()
end

@testset "Initialize clicked twice on a stage: the second waits for the first, and Stop for neither" begin
    for n in 1:3
        fig = opened(() -> gui(GateStage(n)))
        closed!()
        click(fig, the(fig, Button, "Initialize")); click(fig, the(fig, Button, "Initialize")); click(fig, the(fig, Button, "Shutdown"))
        @test STARTED == [:initialize]
        click(fig, the(fig, Button, "Stop Motion"))              # its `stopmotion` lets what waits go on
        @test STARTED[1:2] == [:initialize, :stop]
        @test soon(() -> last(STARTED) == :shutdown) && STARTED == [:initialize, :stop, :initialize, :shutdown]
        GLMakie.closeall()
    end
end

@testset "a switch-off that the light refuses at once: the switch is drawn as on again" begin
    light = GateLight()
    light.properties.is_on = light.refuses = true
    fig = opened(() -> gui(light))
    toggle, screen = the(fig, Toggle), GLMakie.Makie.getscreen(fig.scene)
    calm(fig)
    function drawn()
        image, box = GLMakie.colorbuffer(screen), toggle.layoutobservables.computedbbox[]
        rows, columns = ((extrema(box)[1][i], extrema(box)[2][i]) for i in (2, 1))
        height = size(image, 1)
        return image[round(Int, height - rows[2]):round(Int, height - rows[1]), round(Int, columns[1]):round(Int, columns[2])]
    end
    on = drawn()
    closed!()
    event(() -> toggle.active[] = false)
    @test soon(() -> toggle.active[]) && STARTED == [:off]
    calm(fig); calm(fig)
    apart(a, b) = maximum(abs, Float64.((red(a) - red(b), green(a) - green(b), blue(a) - blue(b))))
    @test count(apart.(on, drawn()) .> 0.1) < 0.3 * length(on)   # drawn as off, three quarters of them differ
    GLMakie.closeall()
end

@testset "a light's slider is let go when the button is, and sends the newest level" begin
    fig = opened(() -> gui(GateLight()))
    slider, box = the(fig, Slider), the(fig, Textbox)
    closed!()
    move_to(fig, place(slider, 0.3))
    press(fig)
    @test soon(() -> length(STARTED) == 1)
    release(fig)                                                 # while the command of the press still waits
    pass()
    level = slider.value[]
    foreach(at -> move_to(fig, place(slider, at)), 0.4:0.1:0.7)
    sleep(0.15)
    @test slider.value[] == level && STARTED == [level]          # it does not follow the mouse
    # dragged: one command at a time, and after it the level that the slider has then; a level that was typed is sent too
    closed!()
    move_to(fig, place(slider, 0.2)); press(fig)
    @test soon(() -> length(STARTED) == 1)
    foreach(at -> move_to(fig, place(slider, at)), 0.4:0.1:0.8)
    release(fig)
    dragged = slider.value[]
    event(() -> box.stored_string[] = "1.0"); event(() -> box.stored_string[] = "2.0")
    @test length(STARTED) == 1
    foreach(_ -> pass(), 1:5)
    @test STARTED[2:end] == [dragged, 1.0, 2.0]
    GLMakie.closeall()
end

@testset "a stage whose move waits for the end: clicks during it" begin
    stage = GateStage(1)
    fig = opened(() -> gui(stage))
    button(label) = the(fig, Button, label)
    # the steps of two clicks add up, and the move that the second one replaced is not an error
    closed!()
    logs, _ = Test.collect_test_logs() do
        click(fig, button("---->")); click(fig, button("---->"))
        pass()
    end
    @test STARTED == [(0.1,), (0.2,)] && stage.targ_x == 0.2 && stage.at == 0.2
    @test !any(l -> l.level >= Base.CoreLogging.Warn, logs)
    # after a Stop an arrow steps from where the stage stands, not from where the stopped move began or was to end; two
    # clicks add up, though the driver is asked for the position meanwhile; a move that Stop ended is not an error
    closed!()
    click(fig, button("---->"))
    @test STARTED == [(0.2 + 0.1,)]
    stage.at = 7.0
    logs, _ = Test.collect_test_logs(() -> click(fig, button("Stop Motion")))
    @test !any(l -> l.level >= Base.CoreLogging.Warn, logs)
    closed!()
    Test.collect_test_logs() do
        event(() -> (button("---->").clicks[] += 1; button("---->").clicks[] += 1)); sleep(0.15)
        pass()
    end
    @test STARTED == [(7.1,), (7.1 + 0.1,)]
    # a move that fails after a later command was refused: the stage has the target from before both
    target = stage.targ_x
    closed!()
    push!(stage.fails, target + 0.1)
    logs, _ = Test.collect_test_logs() do
        click(fig, button("---->")); click(fig, button("Home"))      # `home` is not implemented here
        pass()
    end
    @test count(l -> l.message == "Stage move refused", logs) == 2 && stage.targ_x == target
    # and the same when the later one is refused last
    push!(stage.fails, target + 0.1 + 0.1)
    closed!()
    Test.collect_test_logs() do
        click(fig, button("---->"))
        first_gate = GATE[]
        GATE[] = Base.Event()
        click(fig, button("---->"))
        notify(first_gate); sleep(0.15)
        pass()
    end
    @test STARTED == [(target + 0.1,), (target + 0.1 + 0.1,)] && stage.targ_x == target
    GLMakie.closeall()
end

@testset "a beam steering slider that is moved while Zero is under way keeps its value" begin
    galvo = Galvo(GateBackend(); xlimits = (-2.0, 2.0), ylimits = (-2.0, 2.0))
    closed!(); notify(GATE[])
    Test.collect_test_logs(() -> initialize(galvo))
    fig = opened(() -> gui(galvo))
    slider = first(filter(b -> b isa Slider, fig.content))
    event(() -> set_close_to!(slider, -1.0)); sleep(0.15)
    closed!()
    click(fig, the(fig, Button, "Zero"))
    event(() -> set_close_to!(slider, 1.0))
    foreach(_ -> pass(), 1:3)
    @test length(STARTED) == 2 && STARTED[1] == (0.0, 0.0)
    @test last(STARTED)[1] == slider.value[] && isapprox(slider.value[], 1.0; atol = 0.01)
    GLMakie.closeall()
end

function levels_around_a_switch_on(queue, done)
    foreach(level -> queue(() -> push!(done, level), :level), (1, 2))
    queue(() -> push!(done, :on))
    foreach(level -> queue(() -> push!(done, level), :level), (3, 4))
end

@testset "a command of a panel that throws is logged with its name" begin
    @test_logs (:error, "Panel: Stop failed") wait(MC.gui_action(() -> error("no answer"), "Panel: Stop"))
    queue, done = MC.GuiQueue("Slider"), Any[]
    @test_logs (:error, "Slider failed") begin
        queue(() -> error("refused")); queue(() -> push!(done, :x), :x); queue(() -> push!(done, :y), :y)
        queue(() -> push!(done, :newer_x), :x); queue(() -> push!(done, :z)); queue(() -> push!(done, :z))
        sleep(0.15)
    end
    @test done == [:y, :newer_x, :z, :z]                         # one that throws does not end the ones that follow
    empty!(done)
    levels_around_a_switch_on(queue, done)
    sleep(0.15)
    @test done == [2, :on, 4]                                    # the newest one before a command without a key stays
end

@testset "a control's listener hands its command over" begin
    # Every listener to a button, a switch or a slider in `src`. A new one goes through `gui_on`, `gui_action` or a queue; the
    # ones listed here do.
    known = ["attenuator_interface: on(slider.value) do x", "beam_steering_interface: on(slider.value) do _",
             "beam_steering_interface: on(zero_button.clicks) do _", "lightsource_interface: on(poll.active) do active",
             "lightsource_interface: on(slider.value) do x", "lightsource_interface: on(toggle.active) do x"]
    found = String[]
    for (folder, _, files) in walkdir(joinpath(pkgdir(MicroscopeControl), "src")), file in files
        endswith(file, ".jl") && !(file in ("panel_events.jl", "oldgui.jl")) || continue    # no file includes oldgui.jl
        for line in eachline(joinpath(folder, file))
            occursin(r"(?<!gui_)\bon(any)?\(.*\.(clicks|active|value)\b", line) && push!(found, basename(folder) * ": " * strip(line))
        end
    end
    @test sort(found) == known
end
end # module PanelClickTests
