# The hardware check scripts in test/hardware/, run against the stand-ins the driver tests already use. Nothing here
# reaches a device or a vendor library.
#
# Each script is loaded into a module of its own without running it (it runs `main` only when it is the program
# file), its device is built on the driver's stand-in (`FakeDCAM`, `FakePIStage`, `FakeMCL`, `FakeKinesis`, and a
# DAQ stand-in written here), and the script's `check` function runs it. For every script the test shows both a
# passing run, in which every step prints one line and the check returns true, and failing runs, in each of which one
# fault injected into the stand-in makes the step that should catch it print FAILED and the check return false. A
# check that cannot fail checks nothing.
#
# This file is included last in runtests.jl, after the fakes it uses, which replace vendor wrappers for the rest of
# the process (see dcam4_fake_sdk.jl). What the stand-ins cannot model, and so no test here runs: a second Julia
# process (the restart step of daq_lights.jl starts one; the test stands in for it with a second light object
# initialized in the same process), a USB cable that is really unplugged (a flag on the DAQ stand-in is), a person
# who really presses a panel button (the test's answer presses it through Makie), and real timing of a camera, a
# stage or a laser (the stand-ins answer at the speed the test models).

module HardwareScriptTests

using Test
using MicroscopeControl
using GLMakie

const MC = MicroscopeControl
const HW = joinpath(@__DIR__, "hardware")

# Load a script into a module of its own, without running it.
function load_script(name)
    m = Module(Symbol("Script_", name))
    Base.include(m, joinpath(HW, string(name, ".jl")))
    return m
end

# `m.name(args...; kw...)` for a function of a module loaded just now (a call from this file's world must go through
# `invokelatest`, binding lookup included).
callm(m, name::Symbol, args...; kw...) = Base.invokelatest(Base.invokelatest(getproperty, m, name), args...; kw...)

# The printed step lines: label => statuses, in the order printed.
const STEP_LINE = r"^(\S.*?)\s+(PASSED|FAILED|NOT RUN)\s"
function outcomes(text)
    d = Dict{String,Vector{String}}()
    for l in split(text, '\n')
        m = match(STEP_LINE, l)
        m === nothing && continue
        push!(get!(d, String(m.captures[1]), String[]), String(m.captures[2]))
    end
    return d
end

# Run `f(io)` with the driver's warnings (the check's log tap writes them to stderr) out of the suite's output;
# HWS_VERBOSE=1 shows them.
function run_check(f)
    io = IOBuffer()
    ok = if get(ENV, "HWS_VERBOSE", "") == "1"
        f(io)
    else
        redirect_stderr(devnull) do
            f(io)
        end
    end
    return ok, String(take!(io))
end

# `expect(text, labels)`: every label printed once with the given status, and no other step line.
function expect(text, statuses::Pair{String,String}...)
    d = outcomes(text)
    @test sort(collect(keys(d))) == sort([first(p) for p in statuses])
    for (label, status) in statuses
        @test (label, get(d, label, nothing)) == (label, [status])
    end
end

# Every step line carries a status, and these steps FAILED.
failed_steps(text) = sort([l for (l, s) in outcomes(text) if "FAILED" in s])

# ==================================================================================================================
# The shared helper, and the scripts' own argument checks
# ==================================================================================================================

@testset "the shared report helper" begin
    m = Module(:ReportHelperTest)
    Base.include(m, joinpath(HW, "helpers", "report.jl"))
    R = Base.invokelatest(getproperty, m, :HardwareReport)
    r(name, args...; kw...) = Base.invokelatest(Base.invokelatest(getproperty, R, name), args...; kw...)
    # The helper's functions that take a function first, for `do` blocks.
    rstep(f, report, label) = r(:step!, f, report, label)
    rtap(f, tap) = r(:with_log_tap, f, tap)
    spec = [r(:Arg, "serial", nothing, "the serial"; required = true), r(:Arg, "tol", "0.5", "a tolerance"),
        r(:Arg, "extra", nothing, "optional")]

    @testset "arguments" begin
        o = r(:parse_args, ["serial=a=b", "extra=1,2"], spec)
        @test o == Dict("serial" => "a=b", "tol" => "0.5", "extra" => "1,2")
        @test_throws "missing required argument serial=" r(:parse_args, String[], spec)
        @test_throws "unknown argument bogus" r(:parse_args, ["serial=1", "bogus=2"], spec)
        @test_throws "is not key=value" r(:parse_args, ["serial"], spec)
        @test_throws "has no value" r(:parse_args, ["serial="], spec)
        @test r(:number, o, "tol") == 0.5
        @test_throws "is not a number" r(:number, Dict("tol" => "fast"), "tol")
        @test r(:numbers, o, "extra") == [1.0, 2.0]
        @test_throws "comma-separated list of numbers" r(:numbers, Dict("x" => "1,b"), "x")
        text = r(:usage_text, "name", spec; summary = "What it checks.")
        @test occursin("usage: julia --project=<a MicroscopeControl checkout> test/hardware/name.jl", text)
        @test occursin("serial=", text) && occursin("(required)", text) && occursin("(default 0.5)", text) && occursin("(optional)", text)
        @test r(:round_sig, 10.0) == "10" && r(:round_sig, 12.5) == "12.5" && r(:round_sig, 0.00123456) == "0.001235" && r(:round_sig, 0.0) == "0"
    end

    @testset "steps print one line each" begin
        io = IOBuffer()
        report = r(:Report, io)
        @test rstep(report, "a step") do st
            st.details = ["a detail line"]
            "it worked, 3 mm"
        end
        @test !rstep(report, "a failing step") do st
            r(:fail, "expected 1 mm, saw 2 mm")
        end
        @test !rstep(report, "a throwing step") do st
            error("first line\nsecond line")
        end
        @test rstep(report, "a step that did not run") do st
            r(:NotRun, "no argument")
        end
        @test !r(:passed, report)
        text = String(take!(io))
        lines = split(text, '\n'; keepempty = false)
        @test length(lines) == 5   # four steps and one detail line
        @test occursin(r"^a step\s+PASSED\s+it worked, 3 mm$", lines[1])
        @test startswith(lines[2], "    a detail line")
        @test occursin(r"^a failing step\s+FAILED\s+expected 1 mm, saw 2 mm$", lines[3])
        @test occursin(r"^a throwing step\s+FAILED\s+ERROR first line \| second line$", lines[4])
        @test occursin(r"^a step that did not run\s+NOT RUN\s+no argument$", lines[5])
        @test !occursin("Stacktrace", text)
        # an interrupt is recorded and rethrown
        @test_throws InterruptException rstep(report, "interrupted") do st
            throw(InterruptException())
        end
        @test report.steps[end].status === :failed
        # only a step that did not run: the script passes
        report2 = r(:Report, IOBuffer())
        rstep(report2, "x") do st
            r(:NotRun, "why")
        end
        @test r(:passed, report2)
    end

    @testset "the person" begin
        io = IOBuffer()
        @test r(:prompt, "Which?"; io, input = IOBuffer("  yes\n")) == "yes"
        @test occursin("QUESTION  Which?", String(take!(io)))
        @test r(:prompt, "Which?"; io = IOBuffer(), input = IOBuffer("")) === nothing
        @test r(:ask_yes, q -> "Yes", "ok?") === true && r(:ask_yes, q -> "n", "ok?") === false
        @test r(:ask_yes, q -> "maybe", "ok?") === nothing && r(:ask_yes, q -> nothing, "ok?") === nothing
        @test r(:ask_number, q -> "2.5", "v?") == 2.5 && r(:ask_number, q -> "x", "v?") === nothing
    end

    @testset "the log tap records what a driver logs and shows warnings" begin
        tap = redirect_stderr(devnull) do
            t = r(:LogTap)   # shows warnings on the stderr it finds at construction
            rtap(t) do
                @info "an information line"
                @warn "a warning line"
            end
            t
        end
        @test [lvl for (lvl, msg) in tap.records] == [Base.CoreLogging.Info, Base.CoreLogging.Warn]
        @test [msg for (lvl, msg) in tap.records] == ["an information line", "a warning line"]
    end

    @testset "the closing block" begin
        io = IOBuffer()
        report = r(:Report, io)
        r(:fact!, report, "camera model", "ORCA-test")
        rstep(report, "a step") do st
            st.details = ["a detail"]
            "done"
        end
        take!(io)
        r(:closing_block, report; script = "name", package = MC)
        text = String(take!(io))
        @test occursin("record: paste into the BINDING.md of this model", text)
        @test occursin("test/hardware/name.jl", text)
        @test occursin(r"date \(UTC\):\s+\d{4}-\d\d-\d\d \d\d:\d\d:\d\d", text)
        @test occursin("Julia:             $(VERSION), ", text)
        @test occursin("MicroscopeControl: $(pkgversion(MC))", text)
        @test occursin("camera model:      ORCA-test", text)
        @test occursin(r"steps:\n  a step\s+PASSED\s+done\n      a detail", text)
        # from a git checkout the commit is named (a source tree without .git names none)
        isdir(joinpath(pkgdir(MC), ".git")) || isfile(joinpath(pkgdir(MC), ".git")) && @test occursin(r"commit [0-9a-f]{40}", text)
    end

    @testset "a script run with wrong arguments prints its usage, touches nothing and returns false" begin
        function main_output(script, args)
            mktemp() do path, io
                ok = redirect_stdout(io) do
                    callm(script, :main, args)
                end
                flush(io)
                return ok, read(path, String)
            end
        end
        for name in ("dcam4", "pi_stage", "mcl_stage", "tcube_modin", "daq_lights")
            ok, out = main_output(load_script(name), ["bogus=1"])
            @test ok === false
            @test occursin("arguments: ERROR ArgumentError: unknown argument bogus", out)
            @test occursin("usage: julia --project=<a MicroscopeControl checkout> test/hardware/$name.jl", out)
            @test !occursin("Stacktrace", out)
        end
        for name in ("pi_stage", "tcube_modin", "daq_lights")   # these three have required arguments
            ok, out = main_output(load_script(name), String[])
            @test ok === false
            @test occursin("arguments: ERROR ArgumentError: missing required argument", out)
        end
        ok, out = main_output(load_script("pi_stage"), ["reference=no"])   # the reference move is never implied
        @test ok === false
        @test occursin("arguments: ERROR ArgumentError: reference= must be yes", out)
    end
end

# ==================================================================================================================
# dcam4.jl, on FakeDCAM
# ==================================================================================================================

module DcamStandIn
using MicroscopeControl
const DC = MicroscopeControl.HardwareImplementations.DCAM4
const FK = Main.FakeDCAM
prop(p) = Int32(p)

# A texture the camera "sees": one value per sensor pixel, 1-based (y, x).
scene(y, x) = UInt16(200 + 9 * ((3x + 5y) % 23))
flat_scene(y, x) = UInt16(500)

"""
A camera of `W` x `H` pixels on the fake SDK that behaves as a real one in the ways the check reads: each capture start
builds the row-major buffer the camera would write for the region currently set (rows padded to 64 bytes, the padding
filled with a value no scene has), the frame wait answers every few ms unless the trigger source is external, and a
sequence reads BUSY for as long as its frames take. Faults: `trigger_blocks = false` (the camera ignores the external
trigger source), `shear = true` (a padded region is read with the wrong stride), `instant = true` (a sequence ends
at once), `scene` (a flat scene), `readout_code` (the camera fails to report its readout time).
"""
function camera(; W = 128, H = 96, trigger_blocks = true, shear = false, instant = false, scene = scene, readout_code = nothing,
        wait_mode = :block, cameras = Any[])
    FK.reset!()
    FK.values[prop(DC.DCAM_IDPROP_IMAGE_WIDTH)] = W
    FK.values[prop(DC.DCAM_IDPROP_IMAGE_HEIGHT)] = H
    FK.values[prop(DC.DCAM_IDPROP_IMAGE_ROWBYTES)] = 2W
    FK.values[prop(DC.DCAM_IDPROP_IMAGE_PIXELTYPE)] = Float64(Int32(DC.DCAM_PIXELTYPE_MONO16))
    FK.values[prop(DC.DCAM_IDPROP_TIMING_READOUTTIME)] = 0.004
    FK.values[prop(DC.DCAM_IDPROP_EXPOSURETIME)] = 0.1
    FK.values[prop(DC.DCAM_IDPROP_TRIGGERSOURCE)] = 1.0
    readout_code === nothing || (FK.read_codes[prop(DC.DCAM_IDPROP_TIMING_READOUTTIME)] = readout_code)
    FK.frames_transferred[] = 1000
    FK.wait_mode[] = wait_mode
    cam = DC.DCAM4Camera(0)
    push!(cameras, cam)
    t_start = Ref(0.0)
    counter = Ref(0)
    # What the camera reports about its image follows the region currently set, as a camera's does.
    function refresh!()
        v(p) = get(FK.values, prop(p), 0.0)
        sub = v(DC.DCAM_IDPROP_SUBARRAYMODE) == 2
        w, h = sub ? Int(v(DC.DCAM_IDPROP_SUBARRAYHSIZE)) : W, sub ? Int(v(DC.DCAM_IDPROP_SUBARRAYVSIZE)) : H
        x0, y0 = sub ? Int(v(DC.DCAM_IDPROP_SUBARRAYHPOS)) : 0, sub ? Int(v(DC.DCAM_IDPROP_SUBARRAYVPOS)) : 0
        rowbytes = 64 * cld(2w, 64)
        FK.values[prop(DC.DCAM_IDPROP_IMAGE_WIDTH)] = w
        FK.values[prop(DC.DCAM_IDPROP_IMAGE_HEIGHT)] = h
        FK.values[prop(DC.DCAM_IDPROP_IMAGE_ROWBYTES)] = rowbytes
        return w, h, x0, y0, rowbytes ÷ 2
    end
    FK.on_prop[] = op -> op == "dcamprop_getvalue" && refresh!()
    FK.on_start[] = function (mode)
        t_start[] = time()
        w, h, x0, y0, stride = refresh!()
        buf = fill(0xffff, stride * h)
        counter[] += 1
        for y in 1:h, x in 1:w
            sx = shear && stride != w ? x + y : x
            buf[(y - 1) * stride + x] = scene(y0 + y, x0 + sx) + UInt16((7 * counter[] + 13y + 3x) % 3)
        end
        FK.frame[] = buf
        # A frame arrives, unless the trigger source is external; clear any readiness left from before the start.
        trigger_blocks && get(FK.values, prop(DC.DCAM_IDPROP_TRIGGERSOURCE), 1.0) == 2.0 && (FK.ready_now[] = false)
    end
    FK.on_status[] = function ()
        FK.status[] = cam.capture_mode == DC.LIVE ? DC.DCAMCAP_STATUS_BUSY :
            (cam.capture_mode == DC.SEQUENCE && !instant &&
             time() - t_start[] < cam.sequence_length * (cam.exposure_time + 0.004)) ?
            DC.DCAMCAP_STATUS_BUSY : DC.DCAMCAP_STATUS_STABLE
    end
    # A frame arrives every few ms, except while the trigger source is external and while no camera has a capture to
    # wait on (a live view that was stopped has released its buffer: a wait on it ends only at an abort or its timeout).
    capturing(c) = !(c.capture_mode == DC.LIVE && !c.is_running)
    timer = Timer(0.0; interval = 0.004) do _
        external = trigger_blocks && get(FK.values, prop(DC.DCAM_IDPROP_TRIGGERSOURCE), 1.0) == 2.0
        FK.ready_now[] = (external || !any(capturing, cameras)) ? false : !FK.ready_now[]
    end
    return cam, timer, cameras
end
end # module DcamStandIn

# `model` is passed to the stand-in camera, the rest to the script's `check`.
function dcam_run(; second = false, model = NamedTuple(), setup = nothing, opts...)
    cam, timer, cameras = DcamStandIn.camera(; model...)
    cam2 = second ? MC.HardwareImplementations.DCAM4.DCAM4Camera(1) : nothing
    cam2 === nothing || push!(cameras, cam2)
    setup === nothing || setup(cam)
    m = load_script("dcam4")
    o = merge((exposures = (0.01, 0.02), captures = 3, padwidths = (32, 36), stall_limit = 1.0, stall_seconds = 0.8,
        long_exposure = 0.3, nthreads = 2), NamedTuple(opts))
    try
        return run_check(io -> callm(m, :check, cam, io, nothing; second = cam2, o...))
    finally
        close(timer)
    end
end

const DCAM_STEPS = [
    "capture, 100 ms", "capture, 12.5 ms", "forced timeout (external trigger)", "trigger source back to internal",
    "readout named in the error", "capture after the timeout", "during live: capture, getdata, still running",
    "sequence of 100 frames at 12.5 ms", "reader thread across switches",
    "frame time, full sensor, 10 ms", "frame time, full sensor, 20 ms",
    "frame time, region 64 x 12, 10 ms", "frame time, region 64 x 12, 20 ms",
    "padded rows: size and content", "two cameras in one process", "long exposure, no stall", "no readout warning",
]

@testset "dcam4.jl on the fake DCAM SDK" begin
    DC = MC.HardwareImplementations.DCAM4
    FK = Main.FakeDCAM
    @testset "a passing run prints every step and returns true" begin
        ok, text = dcam_run(second = true)
        @test ok
        expect(text, (s => "PASSED" for s in DCAM_STEPS)...)
    end

    @testset "steps that need what is not given report NOT RUN, and the check still passes" begin
        ok, text = dcam_run(long_exposure = nothing, nthreads = 1)
        @test ok
        d = outcomes(text)
        @test d["reader thread across switches"] == ["NOT RUN"]
        @test d["long exposure, no stall"] == ["NOT RUN"]
        @test d["two cameras in one process"] == ["NOT RUN"]
        @test occursin("run with julia -t 2", text)
        # a flat scene cannot tell a sheared frame from a good one
        ok, text = dcam_run(model = (scene = DcamStandIn.flat_scene,))
        @test ok
        @test outcomes(text)["padded rows: size and content"] == ["NOT RUN"]
        @test occursin("too little structure", text)
        # no width pads the rows
        ok, text = dcam_run(padwidths = (32, 64))
        @test ok
        @test outcomes(text)["padded rows: size and content"] == ["NOT RUN"]
    end

    @testset "injected faults are caught by their steps" begin
        # the camera ignores the external trigger source: no timeout error
        ok, text = dcam_run(model = (trigger_blocks = false,))
        @test !ok
        @test "forced timeout (external trigger)" in failed_steps(text)
        @test occursin("capture returned although no trigger was sent", text)
        # a region read with the wrong stride is sheared
        ok, text = dcam_run(model = (shear = true,))
        @test !ok
        @test failed_steps(text) == ["padded rows: size and content"]
        # a sequence that ends at once is faster than its exposure
        ok, text = dcam_run(model = (instant = true,))
        @test !ok
        @test !isempty(failed_steps(text)) && all(startswith("frame time"), failed_steps(text))
        # the camera does not report its readout time: the driver warns, and the step that reads the log says so
        ok, text = dcam_run(model = (readout_code = DC.DCAMERR_NOTREADY,))
        @test !ok
        @test "no readout warning" in failed_steps(text)
        # the camera hands back no frame
        ok, text = dcam_run(setup = _ -> (FK.codes["dcambuf_copyframe"] = DC.DCAMERR_NOTREADY))
        @test !ok
        @test "capture, 100 ms" in failed_steps(text)
        # a switch that throws: the camera cannot open a frame wait, so `capture` throws
        ok, text = dcam_run(setup = _ -> (FK.codes["dcamwait_open"] = DC.DCAMERR_NOTREADY))
        @test !ok
        @test "reader thread across switches" in failed_steps(text)
        @test occursin("capture:", text)
        # A frame wait that holds the one thread for longer than the limit during the long exposure. With more than
        # one thread a ticker would simply run elsewhere, so the fault only shows on a single-threaded process.
        if Threads.nthreads() == 1
            stalled = Ref(false)
            ok, text = dcam_run(setup = cam -> (FK.after_wait[] = () ->
                (cam.exposure_time == 0.3 && !stalled[] && (stalled[] = true; Libc.systemsleep(1.4)))))
            @test !ok
            @test failed_steps(text) == ["long exposure, no stall"]
        else
            @test_skip "the stall injection needs a single-threaded process"
        end
    end
end

# ==================================================================================================================
# pi_stage.jl, on FakePIStage
# ==================================================================================================================

module PiStandIn
using MicroscopeControl
const F = Main.FakePIStage
"Whether the controller takes a target beyond its travel (a fault), and whether the stage fails to move (a fault)."
const accept_all = Ref(false)
const frozen = Ref(false)
const travel = (0.0, 25.0)
end

# The fake library records `PI_MOV` and moves nothing. This one moves the fake's stage to the target, and refuses a
# target beyond the travel with GCS error 7, as the controller does, unless a test has made it faulty.
@eval MicroscopeControl.HardwareImplementations.PI begin
    function PI_MOV(ID, axes, values)
        S = $(PiStandIn)
        st = S.F.status!("PI_MOV")
        push!(S.F.moves, (String(axes), Float64.(values)))
        st == 1 || return st
        order = parse.(Int, split(String(axes)))
        if !(S.accept_all[] || all(v -> S.travel[1] <= v <= S.travel[2], values))
            S.F.error_code[] = 7
            return Cint(0)
        end
        S.frozen[] || for (i, a) in enumerate(order)
            S.F.position[a] = values[i]
        end
        return Cint(1)
    end
end

function pi_run(; setup = nothing, opts...)
    PI = MC.HardwareImplementations.PI
    F = Main.FakePIStage
    F.reset!()
    push!(F.connect_ids, 5, 6)
    F.position .= (5.0, 20.0)
    PiStandIn.accept_all[] = false
    PiStandIn.frozen[] = false
    setup === nothing || setup()
    stage = PI.PIStage()
    m = load_script("pi_stage")
    saved = PI.REFERENCE_TIMEOUT_S[]
    PI.REFERENCE_TIMEOUT_S[] = 0.5
    try
        o = merge((move = 0.5, tol = 0.01, stop_timeout = 2.0), NamedTuple(opts))
        return run_check(io -> callm(m, :check, stage, io, nothing; o...))
    finally
        PI.REFERENCE_TIMEOUT_S[] = saved
    end
end

const PI_STEPS = ["initialize", "position after initialize", "travel range", "move X and back",
    "target beyond travel refused", "shutdown", "second initialize"]

@testset "pi_stage.jl on the fake GCS2 library" begin
    F = Main.FakePIStage
    @testset "a passing run prints every step and returns true" begin
        ok, text = pi_run()
        @test ok
        expect(text, (s => "PASSED" for s in PI_STEPS)...)
        @test occursin("X moved 0.5 mm and back", text)
        @test occursin("was refused (GCS error code 7)", text)
        @test F.moves[1] == ("1 2", [5.5, 20.0]) && F.moves[2] == ("1 2", [5.0, 20.0])
    end
    @testset "without move= the two move steps report NOT RUN and the check passes" begin
        ok, text = pi_run(move = nothing)
        @test ok
        d = outcomes(text)
        @test d["move X and back"] == ["NOT RUN"] && d["target beyond travel refused"] == ["NOT RUN"]
        @test isempty(F.moves)   # nothing moved but the reference move inside initialize (the fake does not record it)
    end
    @testset "injected faults are caught by their steps" begin
        ok, text = pi_run(setup = () -> (PiStandIn.accept_all[] = true))
        @test !ok
        @test failed_steps(text) == ["target beyond travel refused"]
        @test occursin("the controller accepted it", text)
        ok, text = pi_run(setup = () -> (PiStandIn.frozen[] = true))
        @test !ok
        @test "move X and back" in failed_steps(text)
        ok, text = pi_run(setup = () -> (F.close_leaves_open[] = true))
        @test !ok
        @test failed_steps(text) == ["shutdown"]
        ok, text = pi_run(setup = () -> F.fail!("PI_FRF"))
        @test !ok
        @test failed_steps(text) == ["initialize"]
        @test outcomes(text)["position after initialize"] == ["NOT RUN"]
    end
end

# ==================================================================================================================
# mcl_stage.jl, on FakeMCL
# ==================================================================================================================

# The fake library answers a write with its code and moves nothing. This one also moves the fake's axis.
@eval MicroscopeControl.HardwareImplementations.MadCityLabs begin
    _mcl_write(position::Float64, axis::Int, id::Int) = Main.FakeMCL.valid(id) ?
        (Main.FakeMCL.positions[axis] = position; Main.FakeMCL.write_codes[axis]) : Cint(-8)
end
# The three-axis panel returns its figure instead of opening a window, so the test presses its buttons.
@eval MicroscopeControl.HardwareInterfaces.StageInterface _show_stage_panel(fig, ::MicroscopeControl.HardwareImplementations.MadCityLabs.MCLStage) = fig

function mcl_run(; setup = nothing, before_press = nothing, press = true, opts...)
    MCL = MC.HardwareImplementations.MadCityLabs
    FK = Main.FakeMCL
    FK.reset!()
    FK.positions[1], FK.positions[2], FK.positions[3] = 10.0, 20.0, 30.0
    FK.ranges[1], FK.ranges[2], FK.ranges[3] = 100.0, 100.0, 50.0
    setup === nothing || setup()
    stage = MCL.MCLStage()
    figure = Ref{Any}(nothing)
    panel = s -> (figure[] = MC.gui(s))
    step = haskey(opts, :step) ? opts[:step] : 1.0
    ask = function (question)
        before_press === nothing || before_press(stage)
        if press && step !== nothing
            fig = figure[]
            x_box = first(filter(x -> x isa Makie.Textbox && x.placeholder[] == "0.1", fig.content))   # the X step box is first
            x_right = only(filter(x -> x isa Makie.Button && x.label[] == ">", fig.content))
            x_box.stored_string[] = string(step)
            x_right.clicks[] += 1
        end
        return ""
    end
    m = load_script("mcl_stage")
    o = merge((step = 1.0, tol = 0.2, edge = 1.0, settle = 0.0, panel = panel), NamedTuple(opts))
    return run_check(io -> callm(m, :check, stage, io, ask; o...))
end

const MCL_STEPS = ["initialize", "position as read", "range", "X step from the panel", "shutdown", "second initialize"]

@testset "mcl_stage.jl on the fake Madlib" begin
    FK = Main.FakeMCL
    @testset "a passing run prints every step and returns true" begin
        ok, text = mcl_run()
        @test ok
        expect(text, (s => "PASSED" for s in MCL_STEPS)...)
        @test occursin("X 10 um, Y 20 um, Z 30 um", text)
        @test occursin("X moved 1 um for a step of 1 um", text)
    end
    @testset "a reading slightly below zero is printed as it is" begin
        ok, text = mcl_run(setup = () -> (FK.positions[1] = -0.005), step = nothing)
        @test ok
        @test occursin("X -0.005 um", text)
        @test outcomes(text)["X step from the panel"] == ["NOT RUN"]
    end
    @testset "injected faults are caught by their steps" begin
        # the panel's step finds Y's target at zero, as it did before initialize read the position: Y is driven there
        ok, text = mcl_run(before_press = s -> (s.targ_y = 0.0))
        @test !ok
        @test failed_steps(text) == ["X step from the panel"]
        @test occursin("Y moved -20 um", text)
        # the person presses nothing
        ok, text = mcl_run(press = false)
        @test !ok
        @test failed_steps(text) == ["X step from the panel"]
        # a position far outside the range
        ok, text = mcl_run(setup = () -> (FK.positions[1] = 1.0e6))
        @test !ok
        @test "position as read" in failed_steps(text)
        # no stage found: initialize returns 0
        ok, text = mcl_run(setup = () -> (FK.devices[] = 0))
        @test !ok
        @test "initialize" in failed_steps(text)
        @test outcomes(text)["shutdown"] == ["NOT RUN"]
    end
end

# ==================================================================================================================
# tcube_modin.jl, on FakeKinesis
# ==================================================================================================================

module TcubeStandIn
using MicroscopeControl
const MC = MicroscopeControl
const FK = Main.FakeKinesis
const LSI = MC.HardwareInterfaces.LightSourceInterface
const TC = MC.HardwareImplementations.TCubeLaserControl
"Register words that one volt on MOD IN adds."
const WORDS_PER_VOLT = 1000
volts_to_words(p) = round(Int, p * WORDS_PER_VOLT)

function laser(kind, sink)
    modulator = MC.RecordingModulator(id = "hardware-check-$kind", sink = sink)
    kind === :open && return MC.TCubeLaser("00000000"; mode = MC.ConstantCurrent(), max_current = 160.0, modulator)
    return MC.TCubeLaser("00000000"; mode = MC.ConstantPhotocurrent(), wa_calibration = Main.TEST_WA_CALIBRATION,
        tia_range = 1e-3, tec_stabilised = missing, properties = MC.LightSourceProperties("mW", 0.0, false, 0.0, 70.0),
        max_current = 160.0, lock_check_s = 0.1, ramp_step_s = 0.0, modulator)
end

"A fresh controller, and a polling timer that keeps its reading caches current, as the driver's polling does."
function controller(kinds; sink, current_offset = 0)
    FK.reset!()
    FK.strict_handle[] = true
    FK.require_zero_mod[] = true
    empty!(LSI.MODULATOR_OUTPUTS)
    :closed in kinds && (FK.limit_follows_pot[] = true)
    TC.MOD_SETTLE_S[] = 0.0
    lasers = [laser(k, sink) for k in kinds]
    timer = Timer(0.0; interval = 0.01) do _
        FK.current_raw[] = (FK.enabled() ? FK.held_total() : 0) + current_offset
        FK.poll!()
    end
    return lasers, timer
end
end

function tcube_run(kinds = (:open, :closed); sink = p -> Main.FakeKinesis.apply_ext!(TcubeStandIn.volts_to_words(p)),
        current_offset = 0, opts...)
    lasers, timer = TcubeStandIn.controller(kinds; sink, current_offset)
    m = load_script("tcube_modin")
    o = merge((vmax = 3.0, points = 5, dwell = 0.05, tol_words = 30, tol_fraction = 0.03, settle_limit = 0.3,
        register_limit = 0.5), NamedTuple(opts))
    try
        return run_check(io -> callm(m, :check, lasers, io, nothing; o...))
    finally
        close(timer)
    end
end

tcube_steps(tag) = ["initialize [$tag]", "light_on at 0 V [$tag]", "P8 MOD IN armed [$tag]", "P7 sweep [$tag]",
    "P7 dark at 0 V [$tag]", "P7 straight line from zero [$tag]", "P5 readings settle [$tag]",
    "P9 setpoint shows the step [$tag]", "light_off and shutdown [$tag]"]

@testset "tcube_modin.jl on the fake Kinesis SDK" begin
    FK = Main.FakeKinesis
    @testset "the lasers the script builds from its arguments" begin
        m = load_script("tcube_modin")
        base = Dict("serial" => "00000000", "channel" => "Dev1/ao0", "vmax" => "3", "vrange" => "0,5")
        open_args = merge(base, Dict("open_max_current" => "130"))
        closed_args = merge(base, Dict("wa" => "200", "tia" => "1e-3", "closed_max_current" => "130", "max_power" => "50"))
        lasers = callm(m, :build_lasers, open_args)
        @test length(lasers) == 1 && lasers[1] isa MC.TCubeLaser{MC.ConstantCurrent} && lasers[1].modulator isa MC.NIDAQModulator
        lasers = callm(m, :build_lasers, closed_args)
        @test length(lasers) == 1 && lasers[1] isa MC.TCubeLaser{MC.ConstantPhotocurrent}
        both = callm(m, :build_lasers, merge(open_args, closed_args))
        @test length(both) == 2 && both[1] isa MC.TCubeLaser{MC.ConstantCurrent} && both[2] isa MC.TCubeLaser{MC.ConstantPhotocurrent}
        @test_throws "all of wa=, tia=, closed_max_current= and max_power=" callm(m, :build_lasers, merge(base, Dict("wa" => "200")))
        @test_throws "give open_max_current=" callm(m, :build_lasers, base)
    end
    @testset "a passing run in both loops prints every step and returns true" begin
        ok, text = tcube_run()
        @test ok
        expect(text, (s => "PASSED" for tag in ("open loop", "closed loop") for s in tcube_steps(tag))...)
        @test occursin("slope", text) && occursin("mA/V", text) && occursin("mW/V", text)
        @test !FK.enabled() && FK.ext_words[] == 0 && isempty(FK.violations)
    end
    @testset "injected faults are caught by their steps" begin
        # MOD IN does nothing: not armed, no rise, no response
        ok, text = tcube_run((:open,); sink = p -> nothing)
        @test !ok
        @test failed_steps(text) == ["P5 readings settle [open loop]", "P7 straight line from zero [open loop]",
            "P8 MOD IN armed [open loop]", "P9 setpoint shows the step [open loop]"]
        # MOD IN is not a straight line
        ok, text = tcube_run((:open,); sink = p -> Main.FakeKinesis.apply_ext!(round(Int, 300 * p^2)))
        @test !ok
        @test failed_steps(text) == ["P7 straight line from zero [open loop]"]
        # the reading is not dark at 0 V
        ok, text = tcube_run((:open,); current_offset = 500)
        @test !ok
        @test "P7 dark at 0 V [open loop]" in failed_steps(text)
        # MOD IN acts half a second late: the readings and the register settle after the limits
        ok, text = tcube_run((:open,); sink = p -> (@async (sleep(0.5); Main.FakeKinesis.apply_ext!(TcubeStandIn.volts_to_words(p)))))
        @test !ok
        @test "P5 readings settle [open loop]" in failed_steps(text) && "P9 setpoint shows the step [open loop]" in failed_steps(text)
        sleep(0.6)   # let the late writes land before the next test resets the controller
        # the controller refuses to open
        lasers, timer = TcubeStandIn.controller((:open,); sink = p -> nothing)
        FK.fail!("LD_Open")
        m = load_script("tcube_modin")
        ok, text = try
            run_check(io -> callm(m, :check, lasers, io, nothing; vmax = 3.0, points = 5, dwell = 0.05))
        finally
            close(timer)
        end
        @test !ok
        @test failed_steps(text) == ["initialize [open loop]"]
        @test length(outcomes(text)) == 1   # nothing else runs on a controller that did not open
    end
end

# ==================================================================================================================
# daq_lights.jl, on a DAQ stand-in
# ==================================================================================================================

module DaqStandIn
using MicroscopeControl
const MC = MicroscopeControl

struct Task
    kind::String
    channel::String
end

"""
A DAQ whose output lines hold what was written, whose inputs read the output they are wired to, and whose devices can
be unplugged (every call to a line on an unplugged device throws, as NI-DAQmx's error for a device that is gone does).
`stuck` makes an output read back a level other than the one written.
"""
mutable struct ScriptDAQ <: MC.DAQ
    lines::Dict{String,Float64}
    unplugged::Set{String}
    wires::Dict{String,String}
    stuck::Dict{String,Float64}
end
ScriptDAQ(; wires = Dict{String,String}()) = ScriptDAQ(Dict{String,Float64}(), Set{String}(), wires, Dict{String,Float64}())

device(channel) = String(first(split(channel, '/')))
function gate(d::ScriptDAQ, channel)
    device(channel) in d.unplugged && error("DAQmx error -200220: the device $(device(channel)) is not present")
    return nothing
end
MC.createtask(d::ScriptDAQ, kind::String, channel::String; min_val = nothing, max_val = nothing) = (gate(d, channel); Task(kind, channel))
MC.setvoltage(d::ScriptDAQ, t::Task, v::Float64) = (gate(d, t.channel); d.lines[t.channel] = v; 1)
function MC.readvoltage(d::ScriptDAQ, t::Task)
    gate(d, t.channel)
    source = d.wires[t.channel]
    return get(d.stuck, source, get(d.lines, source, 0.0))
end
MC.deletetask(d::ScriptDAQ, t::Task) = nothing
MC.export_state(d::ScriptDAQ) = (Dict{String,Any}("unique_id" => "ScriptDAQ"), nothing, Dict{String,Any}())

ao_of(light) = hasproperty(light, :ao_channel) ? light.ao_channel : light.channel
has_do(light) = hasproperty(light, :do_channel) && !isempty(light.do_channel)
"Whether the light emits: the enable line is high, or (one analog line) the analog line is above zero."
emits(d::ScriptDAQ, light) = has_do(light) ? get(d.lines, light.do_channel, 0.0) != 0 : get(d.lines, ao_of(light), 0.0) > 0.0

"The person: answers what the model says, and unplugs and plugs the device the test names."
function person(d::ScriptDAQ, lights; device = "DevA", unplug_works = true, skip_unplug = false)
    return function (question)
        if startswith(question, "Unplug")
            skip_unplug && return "skip"
            unplug_works && push!(d.unplugged, device)
            return ""
        elseif startswith(question, "Plug")
            empty!(d.unplugged)
            return ""
        end
        light = first(l for l in lights if occursin(l.unique_id, question))
        occursin("dark", question) && return emits(d, light) ? "n" : "y"
        occursin("lit?", question) && return emits(d, light) ? "y" : "n"
        occursin("voltmeter", question) && return string(get(d.lines, ao_of(light), 0.0))
        return error("the stand-in person does not know how to answer: $question")
    end
end
end

function daq_run(kinds; second = nothing, wires = ((nothing, nothing), (nothing, nothing)), do1 = nothing, levels = (2.0, 2.0), same_device = false,
        unplug_works = true, skip_unplug = false, restart_works = true, stuck = nothing, opts...)
    DS = DaqStandIn
    wire_map = Dict{String,String}("DevA/ai0" => "DevA/ao0", "DevA/port0/line2" => "DevA/port0/line1", "DevB/ai0" => "DevB/ao0")
    daq = DS.ScriptDAQ(; wires = wire_map)
    stuck === nothing || (daq.stuck["DevA/ao0"] = stuck)
    m = load_script("daq_lights")
    build(kind, channel, doline, id) = callm(m, :build_light, kind, channel, doline; unique_id = id, daq)
    lights = Any[build(kinds, "DevA/ao0", do1, "first light")]
    w = Any[callm(m, :Wires, wires[1]...)]
    if second !== nothing
        push!(lights, build(second.kind, same_device ? "DevA/ao1" : "DevB/ao0", get(second, :do, nothing), "second light"))
        push!(w, callm(m, :Wires, wires[2]...))
    end
    restart = restart_works ? () -> Base.invokelatest(MC.initialize, build(kinds, "DevA/ao0", do1, "first light")) : () -> nothing
    ask = DS.person(daq, lights; unplug_works, skip_unplug)
    o = merge((levels = levels, tol_v = 0.05, restart = restart, wires = Tuple(w)), NamedTuple(opts))
    ok, text = run_check(io -> callm(m, :check, lights, io, ask; o...))
    return ok, text, daq
end

const DAQ_STEPS = ["initialize, then setpower while off", "setpower then light_on", "light_off with the DAQ unplugged",
    "light_off after replug", "restart goes dark at initialize", "lights_off with one device unplugged"]

@testset "daq_lights.jl on a DAQ stand-in" begin
    DS = DaqStandIn
    @testset "a one-line light, the analog input wired, no second light" begin
        ok, text, daq = daq_run("crysta"; wires = (("DevA/ai0", nothing), (nothing, nothing)))
        @test ok
        expect(text, (s => (s == "lights_off with one device unplugged" ? "NOT RUN" : "PASSED") for s in DAQ_STEPS)...)
        @test isempty(daq.unplugged)
    end
    @testset "an enable-line light, both inputs wired, a second light on another device" begin
        ok, text, daq = daq_run("vortran"; do1 = "DevA/port0/line1", second = (kind = "crysta",),
            wires = (("DevA/ai0", "DevA/port0/line2"), ("DevB/ai0", nothing)))
        @test ok
        expect(text, (s => "PASSED" for s in DAQ_STEPS)...)
        @test occursin("naming only \"first light\"", text)
    end
    @testset "no wires: the person answers" begin
        for (kind, doline) in (("daqtr", nothing), ("daqtr", "DevA/port0/line1"))
            ok, text, daq = daq_run(kind; do1 = doline)
            @test ok
            @test count(l -> occursin("PASSED", l), split(text, '\n')) == 5
        end
    end
    @testset "a device that cannot be unplugged: the person types skip" begin
        ok, text, daq = daq_run("crysta"; second = (kind = "crysta",), skip_unplug = true)
        @test ok
        expect(text, (s => (occursin("unplugged", s) ? "NOT RUN" : "PASSED") for s in DAQ_STEPS)...)
        @test occursin("the unplug was skipped", text)
        @test all(<=(0.0), values(daq.lines))   # both one-line lights end dark
    end
    @testset "injected faults are caught by their steps" begin
        # the cable is not really unplugged, so light_off does not throw
        ok, text, _ = daq_run("crysta"; unplug_works = false)
        @test !ok
        @test failed_steps(text) == ["light_off with the DAQ unplugged"]
        # a light left lit that the second process's initialize does not darken
        ok, text, _ = daq_run("crysta"; restart_works = false)
        @test !ok
        @test failed_steps(text) == ["restart goes dark at initialize"]
        # the analog line carries a level other than the one written
        ok, text, _ = daq_run("crysta"; wires = (("DevA/ai0", nothing), (nothing, nothing)), stuck = 1.0)
        @test !ok
        @test "setpower then light_on" in failed_steps(text)
        # both lights on the unplugged device: lights_off cannot darken the second
        ok, text, _ = daq_run("crysta"; second = (kind = "crysta",), same_device = true)
        @test !ok
        @test failed_steps(text) == ["lights_off with one device unplugged"]
    end
end

end # module HardwareScriptTests
