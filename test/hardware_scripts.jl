# The hardware check scripts in test/hardware/, run against the stand-ins the driver tests already use. Nothing here
# reaches a device or a vendor library.
#
# Each script is loaded into a module of its own without running it (it runs `main` only when it is the program
# file), its device is built on the driver's stand-in (`FakeDCAM`, `FakePIStage`, `FakeMCL`, `FakeKinesis`, `FakeTriggerscopePort`, and a
# DAQ stand-in written here), and the script's `check` function runs it. For every script the test shows both a
# passing run, in which every step prints one line and the check returns true, and failing runs, in each of which one
# fault injected into the stand-in makes the step that should catch it print FAILED and the check return false. A
# check that cannot fail checks nothing.
#
# This file is included in runtests.jl after the fakes it uses (the last of them is triggerscope.jl) and before the check that no
# call reached NI-DAQmx; the fakes replace vendor wrappers for the rest of the process (see
# dcam4_fake_sdk.jl), and so do the few wrappers this file replaces. What the stand-ins cannot model, and so no test here runs: a second Julia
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

# Load a script into a module of its own, without running it. A script is loaded once: it holds no state between
# runs, and loading it again for every run would compile its check again each time.
const SCRIPTS = Dict{String,Module}()
load_script(name) = get!(SCRIPTS, String(name)) do
    m = Module(Symbol("Script_", name))
    Base.include(m, joinpath(HW, string(name, ".jl")))
    m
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

# For a run that should pass: whether it did, and its step lines in the suite's output when it did not. Some steps
# depend on timing (a reader on another thread, a tick every 100 ms), so a failure here must name its step.
passing(ok, text) = (ok === true || println("a check that should have passed did not:\n", text); ok === true)

# Every step line carries a status, and these steps FAILED.
failed_steps(text) = sort([l for (l, s) in outcomes(text) if "FAILED" in s])

"""
One Ctrl-C at a chosen device call of a run. A stand-in passes each device call through `device_call`; while `counting`,
the call numbered `at` throws an `InterruptException`, before it takes effect or (`after`) once it has.
"""
module CtrlC
"An output on which the first `presses` writes that hold `word` are each cut off by a Ctrl-C."
mutable struct PressedIO <: IO
    out::IOBuffer
    word::String
    presses::Int
end
function Base.unsafe_write(io::PressedIO, p::Ptr{UInt8}, n::UInt)
    if io.presses > 0 && occursin(io.word, unsafe_string(p, n))
        io.presses -= 1
        throw(InterruptException())
    end
    return unsafe_write(io.out, p, n)
end
Base.write(io::PressedIO, b::UInt8) = write(io.out, b)
Base.flush(::PressedIO) = nothing
const counting = Ref(false)
const calls = Ref(0)
const at = Ref(0)
const after = Ref(false)
arm!(k, late; now) = (calls[] = 0; at[] = k; after[] = late; counting[] = now; nothing)
function device_call(f)
    counting[] || return f()
    here = (calls[] += 1) == at[]
    here && !after[] && throw(InterruptException())
    result = f()
    here && throw(InterruptException())
    return result
end
end

# Run `run(now)` once to count its device calls, then with a Ctrl-C at each of them, before and after it takes effect.
# `now` is whether the calls count from the start; if not, `run` starts the count itself. Returns the number of
# interrupted runs and those for which `ended_off()` was false.
function interrupt_every_call(run, ended_off; now)
    CtrlC.arm!(0, false; now)
    run()
    total = CtrlC.calls[]
    bad = Tuple{Int,Bool}[]
    for k in 1:total, late in (false, true)
        CtrlC.arm!(k, late; now)
        run()
        ended_off() || push!(bad, (k, late))
    end
    CtrlC.counting[] = false
    return 2total, bad
end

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
        # a bare Enter is asked again, up to three times; the question says so
        seen = String[]
        answers = ["", "", "y"]
        @test r(:ask_yes, q -> (push!(seen, q); popfirst!(answers)), "ok?") === true
        @test length(seen) == 3 && !startswith(seen[1], "Please") && startswith(seen[2], "Please answer y or n.")
        # three answers that are neither yes nor no: NoAnswer with the true reason; a closed input says so
        err = try
            r(:ask_yes, q -> "maybe", "ok?")
        catch e
            e
        end
        @test err isa Exception && occursin("no yes or no answer to \"ok?\" after 3 tries", err.reason)
        err = try
            r(:ask_yes, q -> nothing, "ok?")
        catch e
            e
        end
        @test err isa Exception && occursin("standard input is closed", err.reason)
        @test r(:ask_number, q -> "2.5", "v?") == 2.5
        err = try
            r(:ask_number, q -> "x", "v?")
        catch e
            e
        end
        @test err isa Exception && occursin("no number as the answer", err.reason)
        # a step whose question goes unanswered is NOT RUN, with that reason
        report = r(:Report, IOBuffer())
        rstep(report, "asks") do st
            r(:ask_yes, q -> "", "ok?")
        end
        @test report.steps[1].status === :notrun && occursin("after 3 tries", report.steps[1].text) && r(:passed, report)
    end

    @testset "closing actions: a failure is a failed step, silent otherwise" begin
        io = IOBuffer()
        report = r(:Report, io)
        @test r(:cleanup!, () -> nothing, report, "quiet")
        @test isempty(report.steps) && isempty(String(take!(io)))
        @test !r(:cleanup!, () -> error("close failed\nbadly"), report, "shutdown at the end")
        @test !r(:passed, report)
        @test occursin(r"^shutdown at the end\s+FAILED\s+ERROR close failed \| badly$", String(take!(io)))
        @test_throws InterruptException r(:cleanup!, () -> throw(InterruptException()), report, "interrupted")
        @test report.steps[end].label == "interrupted" && report.steps[end].status === :failed
        # an interrupt that a driver reports inside another error counts as one
        @test_throws InterruptException r(:cleanup!, () -> error("shutdown failed: DO: InterruptException:"), report, "wrapped")
    end

    @testset "closing!: an interrupt runs the closing actions again; what is still on is said" begin
        # Runs `f(try number, report)` as the closing actions of a lamp that `lit` describes. Returns what was thrown,
        # the number of tries, and the text of the step `closing actions` (nothing when there is none).
        function closing(f; lit)
            report, tried = r(:Report, IOBuffer()), Ref(0)
            thrown = try
                r(:closing!, () -> f(tried[] += 1, report), report; unfinished = () -> lit[] ? "the lamp may still be on" : nothing)
                nothing
            catch e
                e
            end
            said = [s.text for s in report.steps if s.label == "closing actions"]
            @test length(said) <= 1 && r(:passed, report) == isempty(report.steps)
            return thrown, tried[], isempty(said) ? nothing : only(said)
        end
        clean(f, report) = r(:cleanup!, f, report, "lamp off")
        ctrl_c() = throw(InterruptException())
        # finished at the first try, or after two interrupts: no word about the lamp
        lit = Ref(true)
        @test closing((n, report) -> (lit[] = false); lit) == (nothing, 1, nothing)
        lit[] = true
        thrown, n, said = closing((n, report) -> clean(() -> n < 3 ? ctrl_c() : (lit[] = false), report); lit)
        @test thrown isa InterruptException && (n, said) == (3, nothing)
        # an action failed and the lamp is on; it failed and a later one put the lamp out
        lit[] = true
        @test closing((n, report) -> clean(() -> error("no reply"), report); lit) == (nothing, 1, "the lamp may still be on")
        @test closing((n, report) -> (clean(() -> error("no reply"), report); lit[] = false); lit) == (nothing, 1, nothing)
        # every try interrupted, with the lamp on and with nothing recorded as on
        lit[] = true
        thrown, n, said = closing((n, report) -> ctrl_c(); lit)
        @test thrown isa InterruptException && n == 5
        @test said == "Ctrl-C stopped the closing actions 5 times; the lamp may still be on"
        lit[] = false
        thrown, n, said = closing((n, report) -> ctrl_c(); lit)
        @test thrown isa InterruptException && startswith(said, "Ctrl-C stopped the closing actions 5 times; check the device")
        # further presses while the message is worked out and while it is printed: it is still said
        out = CtrlC.PressedIO(IOBuffer(), "the lamp may still be on", 3)
        asked = Ref(0)
        @test_throws InterruptException r(:closing!, ctrl_c, r(:Report, out);
            unfinished = () -> (asked[] += 1) <= 3 ? ctrl_c() : "the lamp may still be on")
        @test out.presses == 0 && asked[] == 7
        @test occursin(r"closing actions\s+FAILED\s+Ctrl-C stopped the closing actions 5 times; the lamp may still be on\n", String(take!(out.out)))
        # an error outside any action is not repeated
        lit[] = true
        thrown, n, said = closing((n, report) -> error("not an interrupt"); lit)
        @test thrown isa ErrorException && (n, said) == (1, "an error ended the closing actions; the lamp may still be on")
    end

    @testset "the program entry: a Ctrl-C ends the step, runs the cleanup and exits with status 1" begin
        # status without the exit
        out = mktemp() do path, io
            redirect_stdout(io) do
                @test r(:program_status, args -> true, String[]) == 0
                @test r(:program_status, args -> false, String[]) == 1
                @test r(:program_status, args -> error("boom\nline"), String[]) == 1
                @test r(:program_status, args -> throw(InterruptException()), String[]) == 1
            end
            flush(io)
            read(path, String)
        end
        @test occursin("ERROR boom | line", out) && occursin("interrupted: the script ends", out) && !occursin("Stacktrace", out)
        # a real SIGINT to a process that runs a script through `run_program`
        if !Sys.iswindows()
            mktempdir() do dir
                script = joinpath(dir, "interrupt.jl")
                write(script, """
                    Base.include(Main, $(repr(joinpath(HW, "helpers", "report.jl"))))
                    using .HardwareReport
                    function main(args)
                        try
                            println("started"); flush(stdout)
                            sleep(60)
                            return true
                        finally
                            println("closing actions ran"); flush(stdout)
                        end
                    end
                    run_program(main, ARGS)
                    """)
                proc = open(`$(Base.julia_cmd()) --startup-file=no $script`, "r")
                @test readline(proc) == "started"
                kill(proc, Base.SIGINT)
                rest = read(proc, String)
                wait(proc)
                @test proc.exitcode == 1
                @test occursin("closing actions ran", rest) && occursin("interrupted: the script ends", rest)
                @test !occursin("Stacktrace", rest) && !occursin("InterruptException", rest)
            end
        end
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
        # an exception given with a message is recorded with it
        tap2 = redirect_stderr(devnull) do
            t = r(:LogTap)
            rtap(t) do
                @warn "error in renderloop" exception = (ErrorException("a refused write"), nothing)
            end
            t
        end
        @test tap2.records[1][2] == "error in renderloop: a refused write"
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
        if isdir(joinpath(pkgdir(MC), ".git")) || isfile(joinpath(pkgdir(MC), ".git"))
            @test occursin(r"commit [0-9a-f]{40}", text)
        end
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
        for name in ("dcam4", "pi_stage", "mcl_stage", "tcube_modin", "daq_lights", "triggerscope")
            ok, out = main_output(load_script(name), ["bogus=1"])
            @test ok === false
            @test occursin("arguments: ERROR ArgumentError: unknown argument bogus", out)
            @test occursin("usage: julia --project=<a MicroscopeControl checkout> test/hardware/$name.jl", out)
            @test !occursin("Stacktrace", out)
        end
        for name in ("pi_stage", "tcube_modin", "daq_lights", "triggerscope")   # these four have required arguments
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
at once), `scene` (a flat scene), `readout_code` (the camera fails to report its readout time), `startup` (seconds a
sequence takes before its first frame), `ignore_roi` (the camera hands back the full sensor whatever region was set),
`mono8` (8-bit pixels, so one byte per pixel and row bytes of 64).
"""
function camera(; W = 128, H = 96, trigger_blocks = true, shear = false, instant = false, scene = scene, readout_code = nothing,
        wait_mode = :block, startup = 0.0, ignore_roi = false, mono8 = false, cameras = Any[])
    FK.reset!()
    T = mono8 ? UInt8 : UInt16
    bpp = sizeof(T)
    FK.values[prop(DC.DCAM_IDPROP_IMAGE_WIDTH)] = W
    FK.values[prop(DC.DCAM_IDPROP_IMAGE_HEIGHT)] = H
    FK.values[prop(DC.DCAM_IDPROP_IMAGE_ROWBYTES)] = bpp * W
    FK.values[prop(DC.DCAM_IDPROP_IMAGE_PIXELTYPE)] = Float64(Int32(mono8 ? DC.DCAM_PIXELTYPE_MONO8 : DC.DCAM_PIXELTYPE_MONO16))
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
        sub = !ignore_roi && v(DC.DCAM_IDPROP_SUBARRAYMODE) == 2
        w, h = sub ? Int(v(DC.DCAM_IDPROP_SUBARRAYHSIZE)) : W, sub ? Int(v(DC.DCAM_IDPROP_SUBARRAYVSIZE)) : H
        x0, y0 = sub ? Int(v(DC.DCAM_IDPROP_SUBARRAYHPOS)) : 0, sub ? Int(v(DC.DCAM_IDPROP_SUBARRAYVPOS)) : 0
        rowbytes = 64 * cld(bpp * w, 64)
        FK.values[prop(DC.DCAM_IDPROP_IMAGE_WIDTH)] = w
        FK.values[prop(DC.DCAM_IDPROP_IMAGE_HEIGHT)] = h
        FK.values[prop(DC.DCAM_IDPROP_IMAGE_ROWBYTES)] = rowbytes
        return w, h, x0, y0, rowbytes ÷ bpp
    end
    FK.on_prop[] = op -> op == "dcamprop_getvalue" && refresh!()
    FK.on_start[] = function (mode)
        t_start[] = time()
        w, h, x0, y0, stride = refresh!()
        buf = fill(typemax(T), stride * h)
        counter[] += 1
        for y in 1:h, x in 1:w
            sx = shear && stride != w ? x + y : x
            buf[(y - 1) * stride + x] = T((Int(scene(y0 + y, x0 + sx)) + (7 * counter[] + 13y + 3x) % 3) % (Int(typemax(T)) + 1))
        end
        FK.frame[] = buf
        # A frame arrives, unless the trigger source is external; clear any readiness left from before the start.
        trigger_blocks && get(FK.values, prop(DC.DCAM_IDPROP_TRIGGERSOURCE), 1.0) == 2.0 && (FK.ready_now[] = false)
    end
    FK.on_status[] = function ()
        FK.status[] = cam.capture_mode == DC.LIVE ? DC.DCAMCAP_STATUS_BUSY :
            (cam.capture_mode == DC.SEQUENCE && !instant &&
             time() - t_start[] < startup + cam.sequence_length * (cam.exposure_time + 0.004)) ?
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

# `model` is passed to the stand-in camera, `setup` is called with the camera, the rest goes to the script's `check`.
# The returned report holds the facts the check recorded.
function dcam_run(; second = false, model = NamedTuple(), setup = nothing, opts...)
    cam, timer, cameras = DcamStandIn.camera(; model...)
    cam2 = second ? MC.HardwareImplementations.DCAM4.DCAM4Camera(1) : nothing
    cam2 === nothing || push!(cameras, cam2)
    setup === nothing || setup(cam)
    m = load_script("dcam4")
    o = merge((exposures = (0.01, 0.02), captures = 3, padwidths = (32, 36), stall_limit = 1.0, stall_seconds = 0.8,
        long_exposure = 0.3, readout = 0.004, nthreads = 2, julia_version = v"1.13.0"), NamedTuple(opts))
    try
        return run_check(io -> callm(m, :check, cam, io, nothing; second = cam2, o...))
    finally
        close(timer)
    end
end

# The options that shorten a run whose point is one step. One thread: the reader-thread step and the long-exposure
# step, which depend on timing between threads, report NOT RUN. The runs that are about those two steps add
# `DCAM_THREADS`.
const DCAM_QUICK = (exposures = (0.01,), captures = 1, nthreads = 1)
const DCAM_THREADS = (nthreads = 2, stall_seconds = 0.4)

const DCAM_STEPS = [
    "capture, 100 ms", "capture, 12.5 ms", "forced timeout (external trigger)", "trigger source back to internal",
    "readout named in the error", "capture after the timeout", "during live: capture, getdata, still running",
    "sequence of 100 frames at 12.5 ms", "reader thread across switches",
    "frame time, full sensor, 10 ms", "frame time, full sensor, 20 ms",
    "frame time, region 64 x 12, 10 ms", "frame time, region 64 x 12, 20 ms",
    "padded rows: size and content", "long exposure, no stall", "two cameras in one process", "no readout warning",
]

@testset "dcam4.jl on the fake DCAM SDK" begin
    DC = MC.HardwareImplementations.DCAM4
    FK = Main.FakeDCAM
    @testset "a passing run prints every step and returns true" begin
        ok, text = dcam_run(second = true)
        @test passing(ok, text)
        expect(text, (s => "PASSED" for s in DCAM_STEPS)...)
        # the two-camera step comes after the long-exposure step and only the log step follows it
        @test findfirst("long exposure, no stall", text).start < findfirst("two cameras in one process", text).start <
              findfirst("no readout warning", text).start
    end

    @testset "steps that need what is not given report NOT RUN, and the check still passes" begin
        ok, text = dcam_run(long_exposure = nothing, nthreads = 1)
        @test passing(ok, text)
        d = outcomes(text)
        @test d["reader thread across switches"] == ["NOT RUN"]
        @test d["long exposure, no stall"] == ["NOT RUN"]
        @test d["two cameras in one process"] == ["NOT RUN"]
        @test occursin("run with julia -t 2", text)
        # Julia 1.11 has no gc_safe frame wait: the step says so on its own, whatever Julia runs this test
        ok, text = dcam_run(; DCAM_QUICK..., DCAM_THREADS..., julia_version = v"1.11.5")
        @test passing(ok, text)
        @test outcomes(text)["long exposure, no stall"] == ["NOT RUN"] && occursin("Julia 1.12 and later; this is Julia 1.11.5", text)
        # a flat scene cannot tell a sheared frame from a good one
        ok, text = dcam_run(model = (scene = DcamStandIn.flat_scene,); DCAM_QUICK...)
        @test passing(ok, text)
        @test outcomes(text)["padded rows: size and content"] == ["NOT RUN"]
        @test occursin("too little structure", text)
        # no width pads the rows
        ok, text = dcam_run(padwidths = (32, 64); DCAM_QUICK...)
        @test passing(ok, text)
        @test outcomes(text)["padded rows: size and content"] == ["NOT RUN"]
        # without readout=, the readout step is NOT RUN and its reason carries the readout the error named
        ok, text = dcam_run(readout = nothing; DCAM_QUICK...)
        @test passing(ok, text)
        @test outcomes(text)["readout named in the error"] == ["NOT RUN"] && occursin("the error named 4 ms", text)
    end

    @testset "a slow start of a sequence does not fail the frame-time step" begin
        # 0.3 s of start-up over 20 frames adds 15 ms to each frame: more than twice (exposure + readout) at 10 ms
        ok, text = dcam_run(model = (startup = 0.3,); DCAM_QUICK...)
        @test passing(ok, text)
        @test outcomes(text)["frame time, full sensor, 10 ms"] == ["PASSED"]
    end

    @testset "8-bit pixels: the bytes per pixel come from the pixel type" begin
        # at 8 bits a 32-pixel row is 32 bytes in 64: padded, which a fixed 2 bytes per pixel (64 bytes, not padded) would not see
        ok, text = dcam_run(model = (mono8 = true,); DCAM_QUICK...)
        @test passing(ok, text)
        @test outcomes(text)["padded rows: size and content"] == ["PASSED"] && occursin("region 32 x 64 (row bytes 64)", text)
    end

    @testset "injected faults are caught by their steps" begin
        # the camera ignores the external trigger source: no timeout error
        ok, text = dcam_run(model = (trigger_blocks = false,); DCAM_QUICK...)
        @test !ok
        @test "forced timeout (external trigger)" in failed_steps(text)
        @test occursin("capture returned although no trigger was sent", text)
        # a region read with the wrong stride is sheared
        ok, text = dcam_run(model = (shear = true,); DCAM_QUICK...)
        @test !ok
        @test failed_steps(text) == ["padded rows: size and content"]
        # a sequence that ends at once is faster than its exposure
        ok, text = dcam_run(model = (instant = true,); DCAM_QUICK...)
        @test !ok
        @test !isempty(failed_steps(text)) && all(startswith("frame time"), failed_steps(text))
        # the camera hands back the full sensor whatever region was set: all three dimensions are tested
        ok, text = dcam_run(model = (ignore_roi = true,); DCAM_QUICK...)
        @test !ok
        @test "frame time, region 64 x 12, 10 ms" in failed_steps(text) && occursin("expected (12, 64, 20)", text)
        # the camera does not report its readout time: the driver warns, and the step that reads the log says so
        ok, text = dcam_run(model = (readout_code = DC.DCAMERR_NOTREADY,); DCAM_QUICK...)
        @test !ok
        @test "no readout warning" in failed_steps(text)
        # the camera hands back no frame
        ok, text = dcam_run(setup = _ -> (FK.codes["dcambuf_copyframe"] = DC.DCAMERR_NOTREADY); DCAM_QUICK...)
        @test !ok
        @test "capture, 100 ms" in failed_steps(text)
        # a switch that throws: the camera cannot open a frame wait, so `capture` throws
        ok, text = dcam_run(setup = _ -> (FK.codes["dcamwait_open"] = DC.DCAMERR_NOTREADY); DCAM_QUICK..., DCAM_THREADS...)
        @test !ok
        @test "reader thread across switches" in failed_steps(text)
        @test occursin("capture:", text)
        # the readout the error names is not the one the person gave (before, the driver was compared with itself)
        ok, text = dcam_run(readout = 0.02; DCAM_QUICK...)
        @test !ok
        @test failed_steps(text) == ["readout named in the error"]
        @test occursin("the error names a readout of 4 ms; the number given is 20 ms", text)
        # the device handle changes during the forced timeout (a reconnect): the handle was saved before it
        ok, text = dcam_run(setup = cam -> (old = FK.on_start[];
                FK.on_start[] = mode -> (old(mode); get(FK.values, DcamStandIn.prop(DC.DCAM_IDPROP_TRIGGERSOURCE), 1.0) == 2.0 &&
                    (cam.camera_handle = Ptr{Cvoid}(UInt(0x999))))); DCAM_QUICK...)
        @test !ok
        @test "capture after the timeout" in failed_steps(text) && occursin("device handle changed", text)
        # the camera keeps a shorter exposure than the requested 12.5 ms
        ok, text = dcam_run(setup = _ -> (old = FK.on_prop[];
                FK.on_prop[] = op -> (old(op); op == "dcamprop_getvalue" &&
                    (FK.values[DcamStandIn.prop(DC.DCAM_IDPROP_EXPOSURETIME)] = max(FK.values[DcamStandIn.prop(DC.DCAM_IDPROP_EXPOSURETIME)], 0.05)))); DCAM_QUICK...)
        @test !ok
        @test "capture, 12.5 ms" in failed_steps(text)
        @test occursin("the camera accepted an exposure of 50 ms for the requested 12.5 ms", text)
        # the live view stops after the first frame: a refused capture and a getdata do not show it running
        ok, text = dcam_run(setup = cam -> (n = Ref(0); FK.after_wait[] = () ->
                (cam.capture_mode == DC.LIVE && cam.is_running && (n[] += 1; n[] == 1 && (FK.codes["dcamwait_event"] = DC.DCAMERR_NOTREADY)))); DCAM_QUICK...)
        @test !ok
        @test "during live: capture, getdata, still running" in failed_steps(text)
        @test occursin("the live view is not running", text)
        # no frame after the reader's `live` switch: frames stop arriving from the third live start on, until
        # a single-frame capture starts (which the reader step's last switch does)
        ok, text = dcam_run(setup = cam -> (starts = Ref(0); old = FK.on_start[];
                FK.on_start[] = mode -> (old(mode);
                    mode == Int32(DC.DCAMCAP_START_SEQUENCE) && (starts[] += 1) >= 3 && (FK.codes["dcamwait_event"] = DC.DCAMERR_NOTREADY);
                    mode == Int32(DC.DCAMCAP_START_SNAP) && delete!(FK.codes, "dcamwait_event"))); DCAM_QUICK..., DCAM_THREADS...)
        @test !ok
        @test "reader thread across switches" in failed_steps(text)
        @test occursin("the reader returned no frame in the 0.2 s windows after: live", text)
        # an interrupt while a width is tried is not a refused width: it ends the run
        io = IOBuffer()
        cam, timer, _ = DcamStandIn.camera()
        old = FK.on_prop[]
        FK.on_prop[] = op -> (old(op); op == "dcamprop_setvalue" && cam.roi.width == 36 && throw(InterruptException()))
        m = load_script("dcam4")
        try
            redirect_stderr(devnull) do
                @test_throws InterruptException callm(m, :check, cam, io, nothing; DCAM_QUICK..., padwidths = (36,), nthreads = 1)
            end
        finally
            close(timer)
        end
        @test occursin(r"padded rows: size and content\s+FAILED\s+ERROR InterruptException", String(take!(io)))
        # no frame comes in the long exposure: the step no longer passes on a camera that delivers nothing
        ok, text = dcam_run(second = true, setup = cam -> (old = FK.on_start[];
                FK.on_start[] = mode -> (old(mode); cam.exposure_time == 0.3 && (FK.codes["dcamwait_event"] = DC.DCAMERR_NOTREADY))),
            exposures = (0.01,), captures = 1)
        @test !ok
        @test "long exposure, no stall" in failed_steps(text) && occursin("no frame came in", text)
        # a camera whose shutdown throws is a failed step
        ok, text = dcam_run(setup = _ -> (FK.before_dev_close[] = () -> error("injected close failure")); DCAM_QUICK...)
        @test !ok
        @test "shutdown of the camera" in failed_steps(text)
        # A frame wait that holds the thread for longer than the limit during the long exposure, once the ticker has begun.
        # With more than one thread a ticker would simply run elsewhere, so the fault only shows on a single-threaded
        # process (on Julia 1.12 and later the main task has a thread of its own, and the loader's garbage collection
        # is what waits for the blocked wait; on 1.11 the one thread is shared and the stall holds the ticker itself).
        if Threads.nthreads() == 1
            waits = Ref(0)
            ok, text = dcam_run(setup = cam -> (FK.after_wait[] = () ->
                (cam.exposure_time == 0.3 && (waits[] += 1; waits[] == 3 && Libc.systemsleep(1.4)))); DCAM_QUICK..., DCAM_THREADS...)
            @test !ok
            @test failed_steps(text) == ["long exposure, no stall"]
        else
            @test_skip "the stall injection needs a single-threaded process"
        end
    end

    @testset "arguments are read before a camera is opened" begin
        m = load_script("dcam4")
        FK.reset!()
        out = mktemp() do path, io
            ok = redirect_stdout(io) do
                callm(m, :main, ["captures=0"])
            end
            flush(io)
            @test ok === false
            read(path, String)
        end
        @test occursin("arguments: ERROR ArgumentError: captures= must be at least 1", out)
        @test isempty(FK.calls)   # no DCAM call: the library was never initialized
        @test_throws ArgumentError callm(m, :check, nothing, IOBuffer(), nothing; captures = 0)
        # a Ctrl-C while the second camera opens: the first one is closed too
        cam, timer, _ = DcamStandIn.camera()
        MC.shutdown(cam)
        close(timer)
        empty!(FK.calls)
        FK.on_prop[] = op -> count(==("dcamdev_open"), FK.calls) == 2 && count(==("dcamdev_close"), FK.calls) == 0 && throw(InterruptException())
        out = mktemp() do path, io
            ok = redirect_stdout(() -> callm(m, :main, ["second=1"]), io)
            flush(io)
            @test ok === false
            read(path, String)
        end
        FK.on_prop[] = op -> nothing
        @test occursin(r"open the second camera\s+FAILED\s+ERROR InterruptException", out)
        @test count(==("dcamdev_open"), FK.calls) == 2 && count(==("dcamdev_close"), FK.calls) == 2
        # and the counting rule of the reader step: an attempt that never saw the reader inside a wait counts for nothing
        @test callm(m, :counted_nothings, true, 5) == 5 && callm(m, :counted_nothings, false, 5) == 0
    end
end

# ==================================================================================================================
# pi_stage.jl, on FakePIStage
# ==================================================================================================================

module PiStandIn
using MicroscopeControl
const F = Main.FakePIStage
"Faults: the controller takes a target beyond its travel; the stage does not move; after the first move it never reports stopped."
const accept_all = Ref(false)
const frozen = Ref(false)
const moving_forever = Ref(false)
"A refused move that changes the recorded Y target of this stage (a driver fault)."
const stage = Ref{Any}(nothing)
const corrupt_y_on_refusal = Ref(false)
"The calls of `PI_qTMN` that fail (numbered from 1 in a run), the calls so far, and the stops sent (`PI_HLT`)."
const qtmn_fail_calls = Set{Int}()
const qtmn_calls = Ref(0)
const halts = Ref(0)
"The range read, numbered from 1 in a run, in which `PI_qTMX` fails (0: none); a Ctrl-C in the wait for a move."
const qtmx_fails_on = Ref(0)
const interrupt_move = Ref(false)
"Whether the device calls after that Ctrl-C are counted, for a second one."
const count_closing = Ref(false)
const travel = (0.0, 25.0)
end

# Every call to the fake library can be the one a Ctrl-C lands in.
@eval Main.FakePIStage function record!(op)
    $(CtrlC).device_call(() -> push!(calls, op))
    op in throwing && error("FakePIStage: $op threw")
    return nothing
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
            S.corrupt_y_on_refusal[] && (S.stage[].targ_y += 1.0)
            return Cint(0)
        end
        S.frozen[] || for (i, a) in enumerate(order)
            S.F.position[a] = values[i]
        end
        if S.moving_forever[] || S.interrupt_move[]
            S.F.moving_polls[] = 10^9
            S.F.moving_count[] = 0
        end
        return Cint(1)
    end
    function PI_IsMoving(ID, axes, values)
        S = $(PiStandIn)
        st = S.F.status!("PI_IsMoving")
        if S.interrupt_move[] && !isempty(S.F.moves)   # Ctrl-C in the wait for a move; the calls after it are the closing ones
            S.interrupt_move[] = false
            S.count_closing[] && ($(CtrlC).counting[] = true)
            throw(InterruptException())
        end
        S.F.moving_count[] += 1
        st == 1 && (values[1] = values[2] = S.F.moving_count[] <= S.F.moving_polls[] ? 1 : 0)
        return st
    end
    function PI_qTMX(ID, axes, values)
        S = $(PiStandIn)
        st = S.F.status!("PI_qTMX")
        S.qtmn_calls[] == S.qtmx_fails_on[] && return Cint(0)
        st == 1 && (values[1] = values[2] = 25.0)
        return st
    end
    # The range read fails on chosen calls, so `initialize` can read it and the step cannot.
    function PI_qTMN(ID, axes, values)
        S = $(PiStandIn)
        st = S.F.status!("PI_qTMN")
        S.qtmn_calls[] += 1
        S.qtmn_calls[] in S.qtmn_fail_calls && return Cint(0)
        st == 1 && (values[1] = values[2] = 0.0)
        return st
    end
    # The fake leaves a stop unmodelled; this one counts it, and a stop that is not refused ends the motion.
    function PI_HLT(ID, axes)
        S = $(PiStandIn)
        S.halts[] += 1
        st = S.F.status!("PI_HLT")
        st == 1 && (S.F.moving_polls[] = 0)
        return st
    end
end

function pi_run(; setup = nothing, opts...)
    PI = MC.HardwareImplementations.PI
    F = Main.FakePIStage
    F.reset!()
    push!(F.connect_ids, 5, 6)
    F.position .= (5.0, 20.0)
    for r in (PiStandIn.accept_all, PiStandIn.frozen, PiStandIn.moving_forever, PiStandIn.corrupt_y_on_refusal,
            PiStandIn.interrupt_move)
        r[] = false
    end
    empty!(PiStandIn.qtmn_fail_calls)
    PiStandIn.qtmn_calls[] = 0
    PiStandIn.halts[] = 0
    PiStandIn.qtmx_fails_on[] = 0
    setup === nothing || setup()
    stage = PI.PIStage()
    PiStandIn.stage[] = stage
    m = load_script("pi_stage")
    saved = PI.REFERENCE_TIMEOUT_S[]
    PI.REFERENCE_TIMEOUT_S[] = 0.5
    try
        o = merge((move = 0.5, tol = 0.01, stop_timeout = 2.0), NamedTuple(opts))
        return run_check() do io
            try
                callm(m, :check, stage, io, nothing; o...)
            catch e
                e isa InterruptException || rethrow()
                :interrupted
            end
        end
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
        @test passing(ok, text)
        expect(text, (s => "PASSED" for s in PI_STEPS)...)
        @test occursin("X moved 0.5 mm and back", text)
        @test occursin("was refused (GCS error code 7)", text)
        @test F.moves[1] == ("1 2", [5.5, 20.0]) && F.moves[2] == ("1 2", [5.0, 20.0])
        @test PiStandIn.halts[] == 0
    end
    @testset "without move= the two move steps report NOT RUN and the check passes" begin
        ok, text = pi_run(move = nothing)
        @test passing(ok, text)
        d = outcomes(text)
        @test d["move X and back"] == ["NOT RUN"] && d["target beyond travel refused"] == ["NOT RUN"]
        @test isempty(F.moves)   # nothing moved but the reference move inside initialize (the fake does not record it)
    end
    @testset "a move no larger than twice the tolerance is an argument error" begin
        m = load_script("pi_stage")
        for bad in (0.0, -0.5, 0.02, 0.015, NaN)
            @test_throws ArgumentError callm(m, :check, nothing, IOBuffer(), nothing; move = bad, tol = 0.01)
        end
        out = mktemp() do path, io
            ok = redirect_stdout(io) do
                callm(m, :main, ["reference=yes", "move=0"])
            end
            flush(io)
            @test ok === false
            read(path, String)
        end
        @test occursin("move= must be above twice tol=", out) && occursin("usage:", out)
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
        @test failed_steps(text) == ["shutdown", "shutdown at the end"]
        ok, text = pi_run(setup = () -> F.fail!("PI_FRF"))
        @test !ok
        # `initialize` does not say whether its reference move had begun, so a failed one is always "may be moving"
        @test failed_steps(text) == ["closing actions", "initialize"]
        # the controller stops answering during the reference move
        for call in ("PI_IsControllerReady", "PI_qFRF", "PI_IsMoving")
            ok, text = pi_run(setup = () -> F.fail!(call))
            @test (call, ok, PiStandIn.halts[]) == (call, false, 0)
            @test (call, failed_steps(text)) == (call, ["closing actions", "initialize"])
            @test occursin("THE STAGE MAY STILL BE MOVING", text)
        end
        # no controller found: `initialize` logs it and returns, and nothing moved
        ok, text = pi_run(setup = () -> (F.enum_count[] = 0))
        @test !ok && failed_steps(text) == ["initialize"]
        # the reference move does not end in time: the driver closes the connection and sends no stop
        ok, text = pi_run(setup = () -> (F.moving_polls[] = 10^9))
        @test !ok
        @test failed_steps(text) == ["closing actions", "initialize"] && occursin("THE STAGE MAY STILL BE MOVING", text)
        @test outcomes(text)["position after initialize"] == ["NOT RUN"]
        # a failed shutdown at the end is a failed step, not only a printed line
        ok, text = pi_run(setup = () -> F.throw!("PI_CloseConnection"))
        @test !ok
        @test "shutdown at the end" in failed_steps(text)
        # the range read fails in the step (the second PI_qTMN call; initialize made the first): the ranges
        # `initialize` cached cannot pass
        ok, text = pi_run(setup = () -> push!(PiStandIn.qtmn_fail_calls, 2))
        @test !ok
        @test failed_steps(text) == ["travel range"] && occursin("the travel range read failed", text)
        # the same for the maximum alone: with no travel read, no move is commanded (one was sent to NaN)
        ok, text = pi_run(setup = () -> (PiStandIn.qtmx_fails_on[] = 2))
        @test !ok
        @test failed_steps(text) == ["travel range"] && isempty(F.moves)
        @test all(s -> outcomes(text)[s] == ["NOT RUN"], ("move X and back", "target beyond travel refused"))
        # a refused move that changes the recorded Y target: both targets are compared, not X alone
        ok, text = pi_run(setup = () -> (PiStandIn.corrupt_y_on_refusal[] = true))
        @test !ok
        @test failed_steps(text) == ["target beyond travel refused"] && occursin("changed the recorded targets", text)
        # the stage never reports stopped after the first move: one stop, no move back, no move beyond, no second initialize
        ok, text = pi_run(setup = () -> (PiStandIn.moving_forever[] = true), stop_timeout = 0.3)
        @test !ok
        d = outcomes(text)
        @test failed_steps(text) == ["move X and back"]
        @test d["target beyond travel refused"] == ["NOT RUN"] && d["second initialize"] == ["NOT RUN"]
        @test occursin("did not report stopped earlier", text)
        @test PiStandIn.halts[] == 1 && !occursin("MAY STILL BE MOVING", text)   # the stop was accepted
        @test F.moves == [("1 2", [5.5, 20.0])]   # the move to X + move only: nothing was commanded after the stop
    end
    @testset "Ctrl-C while the script waits for a move stops the stage, then closes it" begin
        ok, text = pi_run(setup = () -> (PiStandIn.interrupt_move[] = true))
        @test ok === :interrupted && !occursin("MAY STILL BE MOVING", text)
        @test PiStandIn.halts[] == 1
        @test F.moves == [("1 2", [5.5, 20.0])]
        @test findlast(==("PI_HLT"), F.calls) < findlast(==("PI_CloseConnection"), F.calls)
        @test !PiStandIn.stage[].connectionstatus
        # the controller refuses the stop, which the driver only logs
        ok, text = pi_run(setup = () -> (PiStandIn.interrupt_move[] = true; F.fail!("PI_HLT")))
        @test ok === :interrupted
        @test ["closing actions", "stop at the end"] ⊆ failed_steps(text) && occursin("THE STAGE MAY STILL BE MOVING", text)
        # a Ctrl-C during the reference move
        ok, text = pi_run(setup = () -> (F.frf_hook[] = () -> throw(InterruptException())))
        @test ok === :interrupted && PiStandIn.halts[] == 0
        @test failed_steps(text) == ["closing actions", "initialize"] && occursin("THE STAGE MAY STILL BE MOVING", text)
    end
    @testset "a second Ctrl-C at any call of the closing actions: the stop is sent and the connection closed" begin
        PiStandIn.count_closing[] = true
        n, bad = interrupt_every_call(() -> PiStandIn.halts[] >= 1 && isempty(F.open_ids); now = false) do
            @test first(pi_run(setup = () -> (PiStandIn.interrupt_move[] = true))) === :interrupted
        end
        PiStandIn.count_closing[] = false
        @test n >= 6 && isempty(bad)
    end
end

# ==================================================================================================================
# mcl_stage.jl, on FakeMCL
# ==================================================================================================================

module MclStandIn
"The serial number the fake library reports (a negative one is a Madlib error code), and a release that fails."
const serial = Ref(5551234)
const release_fails = Ref(false)
end

# The fake library answers a write with its code and moves nothing. This one also moves the fake's axis.
@eval MicroscopeControl.HardwareImplementations.MadCityLabs begin
    _mcl_write(position::Float64, axis::Int, id::Int) = Main.FakeMCL.valid(id) ?
        (Main.FakeMCL.positions[axis] = position; Main.FakeMCL.write_codes[axis]) : Cint(-8)
    # No fake replaces the serial-number call; without this one `getserialnumber` would reach the real library.
    _mcl_serial_number(id::Int) = Main.FakeMCL.valid(id) ? Cint($(MclStandIn).serial[]) : Cint(-8)
    # A release that fails when a test says so.
    _mcl_release(id::Int) = ($(MclStandIn).release_fails[] && error("injected release failure"); Main.FakeMCL.release(id))
end
# The three-axis panel returns its figure instead of opening a window, so the test presses its buttons.
@eval MicroscopeControl.HardwareInterfaces.StageInterface _show_stage_panel(fig, ::MicroscopeControl.HardwareImplementations.MadCityLabs.MCLStage) = fig

# Returns (ok, text, facts): the facts the check recorded for the closing block.
function mcl_run(; setup = nothing, before_press = nothing, press = true, opts...)
    MCL = MC.HardwareImplementations.MadCityLabs
    FK = Main.FakeMCL
    FK.reset!()
    FK.positions[1], FK.positions[2], FK.positions[3] = 10.0, 20.0, 30.0
    FK.ranges[1], FK.ranges[2], FK.ranges[3] = 100.0, 100.0, 50.0
    MclStandIn.serial[] = 5551234
    MclStandIn.release_fails[] = false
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
            # Under GLMakie an exception out of a button callback is raised inside GLFW's event polling and logged by
            # the render loop as "error in renderloop"; the press here does the same.
            try
                x_right.clicks[] += 1
            catch e
                @warn "error in renderloop" exception = (e, catch_backtrace())
            end
        end
        return ""
    end
    m = load_script("mcl_stage")
    o = merge((step = 1.0, tol = 0.2, edge = 1.0, settle = 0.0, panel = panel), NamedTuple(opts))
    facts = Ref{Any}(nothing)
    ok, text = run_check() do io
        report = callm(m, :Report, io)
        result = callm(m, :check, stage, io, ask; report, o...)
        facts[] = copy(report.facts)
        return result
    end
    return ok, text, facts[]
end

const MCL_STEPS = ["initialize", "position as read", "range", "X step from the panel", "shutdown", "second initialize"]

@testset "mcl_stage.jl on the fake Madlib" begin
    FK = Main.FakeMCL
    @testset "a passing run prints every step and returns true" begin
        ok, text, facts = mcl_run()
        @test passing(ok, text)
        expect(text, (s => "PASSED" for s in MCL_STEPS)...)
        @test occursin("X 10 um, Y 20 um, Z 30 um", text)
        @test occursin("X moved 1 um for a step of 1 um", text)
        @test occursin("targets before the press (10, 20, 30)", text) && !occursin("below zero", text)
        # the closing block's serial number comes from the fake library
        @test ("serial number" => "5551234") in facts
    end
    @testset "a reading slightly below zero is printed as it is" begin
        ok, text, _ = mcl_run(setup = () -> (FK.positions[1] = -0.005), step = nothing)
        @test passing(ok, text)
        @test occursin("X -0.005 um", text)
        @test outcomes(text)["X step from the panel"] == ["NOT RUN"]
        # the panel would write that small negative back to the axis: the step says so beside the targets
        ok, text, _ = mcl_run(setup = () -> (FK.positions[2] = -0.005))
        @test occursin("targets before the press (10, -0.005, 30), one of them below zero", text)
    end
    @testset "a negative serial number is an error code, not a serial" begin
        ok, text, facts = mcl_run(setup = () -> (MclStandIn.serial[] = -3), step = nothing)
        @test passing(ok, text)
        @test ("serial number" => "not reported (Madlib returned -3)") in facts
    end
    @testset "the step must be above twice the tolerance" begin
        m = load_script("mcl_stage")
        for bad in (0.4, 0.0, -1.0)
            @test_throws ArgumentError callm(m, :check, nothing, IOBuffer(), nothing; step = bad, tol = 0.2)
        end
    end
    @testset "injected faults are caught by their steps" begin
        # the panel's step finds Y's target at zero, as it did before initialize read the position: Y is driven there
        ok, text, _ = mcl_run(before_press = s -> (s.targ_y = 0.0))
        @test !ok
        @test failed_steps(text) == ["X step from the panel"]
        @test occursin("Y moved -20 um", text)
        # the panel writes X, then Y, and Y is refused: X moved and Y stayed, which the positions alone cannot tell from
        # a good step; the error the panel raised is what fails the step
        ok, text, _ = mcl_run(before_press = _ -> (FK.write_codes[2] = Cint(-5)))
        @test !ok
        @test failed_steps(text) == ["X step from the panel"]
        @test occursin("the panel's step raised or logged an error", text) && occursin("MCL_DEV_NOT_READY", text)
        @test occursin("X moved 1 um, Y 0 um, Z 0 um", text)
        # the person presses nothing
        ok, text, _ = mcl_run(press = false)
        @test !ok
        @test failed_steps(text) == ["X step from the panel"]
        # a position far outside the range
        ok, text, _ = mcl_run(setup = () -> (FK.positions[1] = 1.0e6))
        @test !ok
        @test "position as read" in failed_steps(text)
        # no stage found: initialize returns 0
        ok, text, _ = mcl_run(setup = () -> (FK.devices[] = 0))
        @test !ok
        @test "initialize" in failed_steps(text)
        @test outcomes(text)["shutdown"] == ["NOT RUN"]
        # a release that fails: the shutdown step and the closing shutdown are failed steps
        ok, text, _ = mcl_run(setup = () -> (MclStandIn.release_fails[] = true), step = nothing)
        @test !ok
        @test "shutdown" in failed_steps(text) && "shutdown at the end" in failed_steps(text)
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

"""
A fresh controller, and a polling timer that keeps its reading caches current, as the driver's polling does. In open
loop the drive-current reading is `reading(setpoint words) + current_offset`.
"""
function controller(kinds; sink, current_offset = 0, reading = held -> held)
    FK.reset!()
    FK.strict_handle[] = true
    FK.require_zero_mod[] = true
    empty!(LSI.MODULATOR_OUTPUTS)
    :closed in kinds && (FK.limit_follows_pot[] = true)
    TC.MOD_SETTLE_S[] = 0.0
    lasers = [laser(k, sink) for k in kinds]
    timer = Timer(0.0; interval = 0.01) do _
        FK.current_raw[] = reading(FK.enabled() ? FK.held_total() : 0) + current_offset
        FK.poll!()
    end
    return lasers, timer
end
end

# Every task a test sink starts is kept here, and the test waits for all of them before it goes on.
const LATE_WRITES = Task[]
settle_late_writes() = (foreach(wait, LATE_WRITES); empty!(LATE_WRITES); nothing)

default_sink(p) = Main.FakeKinesis.apply_ext!(TcubeStandIn.volts_to_words(p))

function tcube_run(kinds = (:open, :closed); sink = default_sink, current_offset = 0, reading = held -> held, opts...)
    lasers, timer = TcubeStandIn.controller(kinds; sink, current_offset, reading)
    m = load_script("tcube_modin")
    o = merge((vmax = 3.0, points = 5, dwell = 0.05, tol_words = 30, tol_fraction = 0.03, settle_limit = 0.3,
        register_limit = 0.5), NamedTuple(opts))
    try
        return run_check(io -> callm(m, :check, lasers, io, nothing; o...))
    finally
        close(timer)
        settle_late_writes()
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
    @testset "the step may not exceed vmax" begin
        m = load_script("tcube_modin")
        for bad in (3.5, 0.0, -1.0)
            @test_throws ArgumentError callm(m, :check, Any[], IOBuffer(), nothing; vmax = 3.0, vstep = bad)
        end
        out = mktemp() do path, io
            ok = redirect_stdout(io) do
                callm(m, :main, ["serial=00000000", "channel=Dev1/ao0", "vmax=3", "open_max_current=130", "step=4"])
            end
            flush(io)
            @test ok === false
            read(path, String)
        end
        @test occursin("step= must be above 0 and at most vmax=", out)
    end
    @testset "a passing run in both loops prints every step and returns true" begin
        ok, text = tcube_run()
        @test passing(ok, text)
        expect(text, (s => "PASSED" for tag in ("open loop", "closed loop") for s in tcube_steps(tag))...)
        @test occursin("slope", text) && occursin("mA/V", text) && occursin("mW/V", text)
        @test !FK.enabled() && FK.ext_words[] == 0 && isempty(FK.violations)
    end
    @testset "a step with no sample outside the band after the limit is NOT RUN" begin
        # MOD IN acts at once and the reading caches follow it at once, so no sample lies outside the band; the first one
        # comes later than a nanosecond
        instant(p) = (default_sink(p); FK.current_raw[] = FK.enabled() ? FK.held_total() : 0; FK.poll!(); nothing)
        ok, text = tcube_run((:open,); sink = instant, settle_limit = 1e-9, register_limit = 1e-9)
        @test passing(ok, text)
        d = outcomes(text)
        @test d["P5 readings settle [open loop]"] == ["NOT RUN"] && d["P9 setpoint shows the step [open loop]"] == ["NOT RUN"]
        @test occursin("the first sample came", text) && occursin("cannot be told", text)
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
        # the reading falls when the setpoint rises: P5 needs a rise, not a change
        ok, text = tcube_run((:open,); reading = held -> 3000 - held)
        @test !ok
        @test "P5 readings settle [open loop]" in failed_steps(text) && occursin("did not rise after a step", text)
        # MOD IN acts half a second late: the readings and the register settle after the limits; the late writes are waited for
        ok, text = tcube_run((:open,); sink = p -> (push!(LATE_WRITES, @async(begin
            sleep(0.5)
            default_sink(p)
        end)); nothing))
        @test !ok
        @test "P5 readings settle [open loop]" in failed_steps(text) && "P9 setpoint shows the step [open loop]" in failed_steps(text)
        # the photodiode reads its over-range word from the step on: dark, the line and the trace all say so
        ok, text = tcube_run((:closed,); sink = p -> (p >= 1.4 && (FK.photocurrent_raw[] = -32768); default_sink(p)))
        @test !ok
        failed = failed_steps(text)
        @test all(in(failed), ["P7 dark at 0 V [closed loop]", "P7 straight line from zero [closed loop]", "P5 readings settle [closed loop]"])
        @test count(l -> occursin("over-range word", l), split(text, '\n')) >= 3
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
    @testset "the cleanup runs whatever happened, step by step" begin
        # An interrupt in the sweep, and then 0 V writes that fail, or a second Ctrl-C in the first of them: the 0 V
        # write is a failed step, light_off is still attempted and the controller is still closed.
        m = load_script("tcube_modin")
        for second in (:error, :interrupt)
            mode = Ref(:interrupt_at_step)
            sink = function (p)
                mode[] == :interrupt_at_step && p >= 1.4 && (mode[] = second; throw(InterruptException()))
                mode[] == :error && p == 0.0 && error("modulator write failed")
                mode[] == :interrupt && p == 0.0 && (mode[] = :ok; throw(InterruptException()))
                default_sink(p)
            end
            lasers, timer = TcubeStandIn.controller((:open,); sink)
            io = IOBuffer()
            try
                redirect_stderr(devnull) do
                    @test_throws InterruptException callm(m, :check, lasers, io, nothing; vmax = 3.0, points = 5, dwell = 0.05)
                end
            finally
                close(timer)
            end
            text = String(take!(io))
            @test "0 V at the end [open loop]" in failed_steps(text)
            @test "LD_DisableOutput" in FK.calls[something(findlast(==("LD_SetLaserSetPoint"), FK.calls), 1):end]   # light_off ran after the failure
            @test !FK.opened[] && !lasers[1].connected   # and shutdown closed the controller
        end
        # a second Ctrl-C at each Kinesis call of the closing actions
        for op in ("LD_DisableOutput", "LD_StopPolling", "LD_Close")
            fired = Ref(false)
            sink = function (p)
                if !fired[] && p >= 1.4
                    fired[] = true
                    FK.hook!(op, get(FK.op_counts, op, 0) + 1, () -> throw(InterruptException()))
                    throw(InterruptException())
                end
                default_sink(p)
            end
            lasers, timer = TcubeStandIn.controller((:open,); sink)
            io = IOBuffer()
            try
                redirect_stderr(devnull) do
                    @test_throws InterruptException callm(m, :check, lasers, io, nothing; vmax = 3.0, points = 5, dwell = 0.05)
                end
            finally
                close(timer)
            end
            @test (op, FK.enabled(), FK.opened[], lasers[1].connected) == (op, false, false, false)
        end
        # a controller whose close fails: its cleanup is a failed step and the second loop does not start
        lasers, timer = TcubeStandIn.controller((:open, :closed); sink = default_sink)
        FK.throw!("LD_Close", "close failed")
        io = IOBuffer()
        ok = try
            redirect_stderr(devnull) do
                callm(m, :check, lasers, io, nothing; vmax = 3.0, points = 5, dwell = 0.05, settle_limit = 0.3, register_limit = 0.5)
            end
        finally
            close(timer)
        end
        text = String(take!(io))
        @test !ok
        @test "shutdown at the end [open loop]" in failed_steps(text)
        @test !FK.enabled() && !occursin("MAY STILL BE ON", text)   # the close failed after the output went off
        @test outcomes(text)["loop not started: closed loop"] == ["NOT RUN"]
        @test count(==("LD_Open"), FK.calls) == 1 && !any(startswith("initialize [closed"), keys(outcomes(text)))
        # a disable that the controller refuses once, and one that it refuses every time: only then is the laser still on
        for once in (true, false)
            armed = Ref(true)
            sink = function (p)
                if armed[] && p >= 1.4
                    armed[] = false
                    n = get(FK.op_counts, "LD_DisableOutput", 0)
                    for k in 1:(once ? 1 : 50)
                        FK.hook!("LD_DisableOutput", n + k, () -> error("disable refused"))
                    end
                    throw(InterruptException())
                end
                default_sink(p)
            end
            lasers, timer = TcubeStandIn.controller((:open,); sink)
            io = IOBuffer()
            try
                redirect_stderr(devnull) do
                    @test_throws InterruptException callm(m, :check, lasers, io, nothing; vmax = 3.0, points = 5, dwell = 0.05)
                end
            finally
                close(timer)
            end
            text = String(take!(io))
            @test "light_off at the end [open loop]" in failed_steps(text)
            @test (once, FK.enabled()) == (once, !once)
            @test (once, occursin("THE LASER MAY STILL BE ON", text)) == (once, !once)
        end
    end
end

# ==================================================================================================================
# daq_lights.jl, on a DAQ stand-in
# ==================================================================================================================

module DaqStandIn
using MicroscopeControl
using ..CtrlC
using ..CtrlC: device_call
const MC = MicroscopeControl

struct Task
    kind::String
    channel::String
end

"""
A DAQ whose output lines hold what was written (every write is kept in `writes`), whose inputs read the output they are
wired to, and whose devices can be unplugged (every call to a line on an unplugged device throws, as NI-DAQmx's error
for a device that is gone does). `stuck` makes an output read back a level other than the one written.
"""
mutable struct ScriptDAQ <: MC.DAQ
    lines::Dict{String,Float64}
    unplugged::Set{String}
    wires::Dict{String,String}
    stuck::Dict{String,Float64}
    writes::Vector{Tuple{String,Float64}}
    interrupt::Base.RefValue{Bool}   # the next call is where a Ctrl-C lands
end
ScriptDAQ(; wires = Dict{String,String}()) =
    ScriptDAQ(Dict{String,Float64}(), Set{String}(), wires, Dict{String,Float64}(), Tuple{String,Float64}[], Ref(false))

device(channel) = String(first(split(channel, '/')))
function gate(d::ScriptDAQ, channel)
    d.interrupt[] && (d.interrupt[] = false; throw(InterruptException()))
    device(channel) in d.unplugged && error("DAQmx error -200220: the device $(device(channel)) is not present")
    return nothing
end
MC.createtask(d::ScriptDAQ, kind::String, channel::String; min_val = nothing, max_val = nothing) =
    device_call(() -> (gate(d, channel); Task(kind, channel)))
MC.setvoltage(d::ScriptDAQ, t::Task, v::Float64) =
    device_call(() -> (gate(d, t.channel); push!(d.writes, (t.channel, v)); d.lines[t.channel] = v; 1))
function MC.readvoltage(d::ScriptDAQ, t::Task)
    gate(d, t.channel)
    source = d.wires[t.channel]
    return get(d.stuck, source, get(d.lines, source, 0.0))
end
MC.deletetask(d::ScriptDAQ, t::Task) = device_call(() -> nothing)
MC.export_state(d::ScriptDAQ) = (Dict{String,Any}("unique_id" => "ScriptDAQ"), nothing, Dict{String,Any}())

ao_of(light) = hasproperty(light, :ao_channel) ? light.ao_channel : light.channel
has_do(light) = hasproperty(light, :do_channel) && !isempty(light.do_channel)
"Whether the light emits: the enable line is high, or (one analog line) the analog line is above zero."
emits(d::ScriptDAQ, light) = has_do(light) ? get(d.lines, light.do_channel, 0.0) != 0 : get(d.lines, ao_of(light), 0.0) > 0.0

"""
The person: answers what the model says, and unplugs and plugs the device the test names. `skip_unplug` types skip at an
unplug prompt; `enter_first` answers each yes or no question with a bare Enter the first time it is asked; `junk`
answers every yes or no question with a bare Enter; `unlit` says no to "is the light lit?"; `plug_works = false` leaves
the cable out when asked to plug it back in; `mute_plug` gives no answer when the closing actions ask for that;
`interrupt_plug` presses Ctrl-C at every request to plug the cable back in,
after doing so; `interrupt_off` presses it in the `light_off` that follows an unplug;
`interrupt_lit` presses it at the last question asked with every light on, and counts the device calls after it.
"""
function person(d::ScriptDAQ, lights; device = "DevA", unplug_works = true, skip_unplug = false, enter_first = false,
        junk = false, unlit = false, plug_works = true, mute_plug = false, interrupt_plug = false, interrupt_off = false,
        interrupt_lit = false)
    asked = Set{String}()
    return function (question)
        if interrupt_lit && occursin(length(lights) == 1 ? "(the light stays on)" : "carries the FIRST light", question)
            CtrlC.counting[] = true
            throw(InterruptException())
        end
        if startswith(question, "Unplug")
            skip_unplug && return "skip"
            unplug_works && push!(d.unplugged, device)
            interrupt_off && (d.interrupt[] = true)
            return ""
        elseif startswith(question, "Plug") || occursin("Plug it back in", question)
            plug_works && delete!(d.unplugged, device)
            interrupt_plug && throw(InterruptException())
            mute_plug && occursin("Plug it back in", question) && return nothing
            return ""
        end
        if endswith(question, "[y/n]")
            junk && return ""
            key = replace(question, "Please answer y or n. " => "")
            if enter_first && !(key in asked)
                push!(asked, key)
                return ""
            end
        end
        light = first(l for l in lights if occursin(l.unique_id, question))
        occursin("dark", question) && return emits(d, light) ? "n" : "y"
        occursin("lit?", question) && return (emits(d, light) && !unlit) ? "y" : "n"
        occursin("voltmeter", question) && return string(get(d.lines, ao_of(light), 0.0))
        return error("the stand-in person does not know how to answer: $question")
    end
end
end

# Returns (ok, text, daq, facts); `ok` is `:interrupted` when the check ended on an interrupt; `unplugged0` are devices
# unplugged from the start.
function daq_run(kinds; second = nothing, wires = ((nothing, nothing), (nothing, nothing)), do1 = nothing, levels = (2.0, 2.0),
        same_device = false, unplug_works = true, skip_unplug = false, restart_works = true, stuck = Dict{String,Float64}(),
        unplugged0 = (), person_opts = NamedTuple(), opts...)
    DS = DaqStandIn
    wire_map = Dict{String,String}("DevA/ai0" => "DevA/ao0", "DevA/port0/line2" => "DevA/port0/line1", "DevB/ai0" => "DevB/ao0")
    daq = DS.ScriptDAQ(; wires = wire_map)
    merge!(daq.stuck, stuck)
    union!(daq.unplugged, unplugged0)
    m = load_script("daq_lights")
    build(kind, channel, doline, id) = callm(m, :build_light, kind, channel, doline; unique_id = id, daq)
    lights = Any[build(kinds, "DevA/ao0", do1, "first light")]
    w = Any[callm(m, :Wires, wires[1]...)]
    if second !== nothing
        push!(lights, build(second.kind, same_device ? "DevA/ao1" : "DevB/ao0", get(second, :do, nothing), "second light"))
        push!(w, callm(m, :Wires, wires[2]...))
    end
    restart = restart_works ? () -> Base.invokelatest(MC.initialize, build(kinds, "DevA/ao0", do1, "first light")) : () -> nothing
    ask = DS.person(daq, lights; unplug_works, skip_unplug, person_opts...)
    o = merge((levels = levels, tol_v = 0.05, restart = restart, wires = Tuple(w), product = d -> "USB-TEST ($d)"), NamedTuple(opts))
    facts = Ref{Any}(nothing)
    ok, text = run_check() do io
        report = callm(m, :Report, io)
        result = try
            callm(m, :check, lights, io, ask; report, o...)
        catch e
            e isa InterruptException || rethrow()
            :interrupted
        end
        facts[] = copy(report.facts)
        return result
    end
    return ok, text, daq, facts[]
end

const DAQ_STEPS = ["initialize, then setpower while off", "setpower then light_on", "light_off with the DAQ unplugged",
    "light_off after replug", "restart goes dark at initialize", "lights_off with one device unplugged"]

@testset "daq_lights.jl on a DAQ stand-in" begin
    DS = DaqStandIn
    @testset "a one-line light, the analog input wired, no second light" begin
        ok, text, daq, facts = daq_run("crysta"; wires = (("DevA/ai0", nothing), (nothing, nothing)))
        @test passing(ok, text)
        expect(text, (s => (s == "lights_off with one device unplugged" ? "NOT RUN" : "PASSED") for s in DAQ_STEPS)...)
        @test isempty(daq.unplugged)
        @test all(==(0.0), values(daq.lines))
        # the closing block names the NI device's product type
        @test ("NI device DevA" => "USB-TEST (DevA)") in facts
    end
    @testset "an enable-line light, both inputs wired, a second light on another device" begin
        ok, text, daq, facts = daq_run("vortran"; do1 = "DevA/port0/line1", second = (kind = "crysta",),
            wires = (("DevA/ai0", "DevA/port0/line2"), ("DevB/ai0", nothing)))
        @test passing(ok, text)
        expect(text, (s => "PASSED" for s in DAQ_STEPS)...)
        @test occursin("naming only \"first light\"", text)
        # every analog line ends at 0 V: the Vortran's `light_off` writes only its enable line, its `shutdown` both
        @test all(==(0.0), values(daq.lines))
        @test ("NI device DevA" => "USB-TEST (DevA)") in facts && ("NI device DevB" => "USB-TEST (DevB)") in facts
    end
    @testset "this process's light is initialized again after the restart, the second one before it is used" begin
        ok, text, daq, _ = daq_run("crysta"; second = (kind = "crysta",))
        @test passing(ok, text)
        # without the second initialize the light fell back to the driver's default level of 1 V after the restart
        @test !any(==(("DevA/ao0", 1.0)), daq.writes)
        # the second light's first write is its initialize, 0 V, before its level
        second_writes = [v for (c, v) in daq.writes if c == "DevB/ao0"]
        @test first(second_writes) == 0.0 && 2.0 in second_writes
    end
    @testset "no wires: the person answers" begin
        for (kind, doline) in (("daqtr", nothing), ("daqtr", "DevA/port0/line1"))
            ok, text, daq, _ = daq_run(kind; do1 = doline)
            @test passing(ok, text)
            @test count(l -> occursin("PASSED", l), split(text, '\n')) == 5
        end
    end
    @testset "a bare Enter at a yes or no question is asked again" begin
        ok, text, _, _ = daq_run("daqtr"; person_opts = (enter_first = true,))
        @test passing(ok, text)
        @test count(l -> occursin("PASSED", l), split(text, '\n')) == 5
        @test !occursin("standard input is closed", text)
        # nothing but Enter: the step is NOT RUN with the true reason, not "standard input is closed"
        ok, text, _, _ = daq_run("daqtr"; person_opts = (junk = true,))
        @test passing(ok, text)
        @test outcomes(text)["initialize, then setpower while off"] == ["NOT RUN"]
        @test occursin("no yes or no answer", text) && occursin("after 3 tries", text) && !occursin("standard input is closed", text)
    end
    @testset "a device that cannot be unplugged: the person types skip" begin
        ok, text, daq, _ = daq_run("crysta"; second = (kind = "crysta",), skip_unplug = true)
        @test passing(ok, text)
        expect(text, (s => (occursin("unplugged", s) ? "NOT RUN" : "PASSED") for s in DAQ_STEPS)...)
        @test occursin("the unplug was skipped", text)
        @test all(<=(0.0), values(daq.lines))   # both one-line lights end dark
    end
    @testset "arguments: levels, the digital input, and the second process's time" begin
        m = load_script("daq_lights")
        main_out(args) = mktemp() do path, io
            ok = redirect_stdout(io) do
                callm(m, :main, args)
            end
            flush(io)
            @test ok === false
            read(path, String)
        end
        base = ["light=vortran", "channel=Dev1/ao0", "do=Dev1/port0/line1", "level=2"]
        @test occursin("di= Dev1/port0/line1 is an enable line", main_out([base; "di=Dev1/port0/line1"]))
        @test occursin("di= dev1/port0/line1 is an enable line", main_out([base; "di=dev1/port0/line1"]) |> lowercase)
        @test occursin("level= must be above tol_v=", main_out(["light=crysta", "channel=Dev1/ao0", "level=0.01"]))
        @test occursin("level2= must be above tol_v=", main_out([base; ["light2=crysta", "channel2=Dev2/ao0", "level2=0.04"]]))
        @test_throws ArgumentError callm(m, :check, Any[], IOBuffer(), nothing; levels = (0.03,), tol_v = 0.05)
        # an overdue second process is stopped and fails the step; one that ends with a failure status fails it too
        slow = run(`$(Base.julia_cmd()) --startup-file=no -e "sleep(60)"`; wait = false)
        err = try
            callm(m, :wait_for_child, slow, 1.0)
        catch e
            e
        end
        @test err isa ErrorException && occursin("did not finish within 1.0 s (child_timeout=) and was stopped", err.msg)
        @test !process_running(slow)
        bad = run(`$(Base.julia_cmd()) --startup-file=no -e "exit(3)"`; wait = false)
        @test_throws "failed or left the light's record on" callm(m, :wait_for_child, bad, 60.0)
        good = run(`$(Base.julia_cmd()) --startup-file=no -e "exit(0)"`; wait = false)
        @test callm(m, :wait_for_child, good, 60.0) === nothing
    end
    @testset "injected faults are caught by their steps" begin
        # the cable is not really unplugged, so light_off does not throw
        ok, text, _, _ = daq_run("crysta"; unplug_works = false)
        @test !ok
        @test failed_steps(text) == ["light_off with the DAQ unplugged"]
        # a light left lit that the second process's initialize does not darken
        ok, text, _, _ = daq_run("crysta"; restart_works = false)
        @test !ok
        @test failed_steps(text) == ["restart goes dark at initialize"]
        # the analog line carries a level other than the one written
        ok, text, _, _ = daq_run("crysta"; wires = (("DevA/ai0", nothing), (nothing, nothing)), stuck = Dict("DevA/ao0" => 1.0))
        @test !ok
        @test "setpower then light_on" in failed_steps(text)
        # the light is not lit when the restart step starts: it would certify a transition that never happened
        ok, text, _, _ = daq_run("crysta"; wires = (("DevA/ai0", nothing), (nothing, nothing)), stuck = Dict("DevA/ao0" => 0.0))
        @test "restart goes dark at initialize" in failed_steps(text) && occursin("is not lit before the restart", text)
        ok, text, _, _ = daq_run("daqtr"; person_opts = (unlit = true,))
        @test "restart goes dark at initialize" in failed_steps(text) && occursin("is not lit before the restart", text)
        # the second light is not lit before the unplug: nobody is asked to unplug anything
        ok, text, daq, _ = daq_run("crysta"; second = (kind = "crysta",), wires = (("DevA/ai0", nothing), ("DevB/ai0", nothing)),
            stuck = Dict("DevB/ao0" => 0.0))
        @test !ok
        @test failed_steps(text) == ["lights_off with one device unplugged"] && occursin("is not lit before the unplug", text)
        @test isempty(daq.unplugged)
        # both lights on the unplugged device: lights_off cannot darken the second; the cable is still out when the step
        # ends, so the closing actions ask for it to be plugged back in before they shut the lights down
        ok, text, daq, _ = daq_run("crysta"; second = (kind = "crysta",), same_device = true)
        @test !ok
        @test failed_steps(text) == ["lights_off with one device unplugged"]
        @test isempty(daq.unplugged) && all(==(0.0), values(daq.lines))
        # the second light cannot be initialized (its device is out from the start): the step ends before any write to the first light
        ok, text, daq, _ = daq_run("crysta"; second = (kind = "crysta",), unplugged0 = ("DevB",))
        @test !ok
        @test failed_steps(text) == ["closing actions", "lights_off with one device unplugged", "shutdown of second light"]   # its device is still out at the end
        @test occursin("A LIGHT MAY STILL BE ON (second light)", text)
        @test count(==(("DevA/ao0", 2.0)), daq.writes) == 2   # the first light's two earlier lightings, none in this step
        # the person cannot plug the cable back in: the first light's shutdown fails and is a failed step; the second
        # light is shut down all the same
        ok, text, daq, _ = daq_run("crysta"; second = (kind = "crysta",), person_opts = (plug_works = false,))
        @test !ok
        @test "shutdown of first light" in failed_steps(text) && !("shutdown of second light" in failed_steps(text))
        @test daq.lines["DevB/ao0"] == 0.0
        @test occursin("A LIGHT MAY STILL BE ON (first light)", text)
        # the same with an enable line, the emission of which is the line and not the level
        ok, text, daq, _ = daq_run("vortran"; do1 = "DevA/port0/line1", second = (kind = "crysta",), person_opts = (plug_works = false,))
        @test !ok && daq.lines["DevA/port0/line1"] == 1.0
        @test occursin("A LIGHT MAY STILL BE ON (first light)", text)
        # the cable is back in, and nobody says so: the question is a failed step, and the lights are off
        ok, text, daq, _ = daq_run("crysta"; second = (kind = "crysta",), same_device = true, person_opts = (mute_plug = true,))
        @test !ok && all(==(0.0), values(daq.lines))
        @test failed_steps(text) == ["lights_off with one device unplugged", "plug the cable back in"]
        @test !occursin("MAY STILL BE ON", text)
        # nobody answers and the cable is still out: nothing says that the lights are off
        ok, text, daq, _ = daq_run("crysta"; second = (kind = "crysta",), same_device = true, person_opts = (mute_plug = true, plug_works = false))
        @test !ok && !all(==(0.0), values(daq.lines))
        @test occursin("A LIGHT MAY STILL BE ON", text) && !occursin("are shut down", text)
    end
    @testset "Ctrl-C: the lights end dark, and an interrupted light_off is not a passed step" begin
        # Ctrl-C at the request to plug the cable back in, and a second one when the closing actions ask again
        ok, text, daq, _ = daq_run("crysta"; person_opts = (interrupt_plug = true,))
        @test ok === :interrupted
        @test "plug the cable back in" in failed_steps(text) && !occursin("MAY STILL BE ON", text)   # the second try finished
        @test daq.lines["DevA/ao0"] == 0.0
        # Ctrl-C inside the light_off that should fail because the cable is out
        ok, text, daq, _ = daq_run("crysta"; person_opts = (interrupt_off = true,))
        @test ok === :interrupted
        @test failed_steps(text) == ["light_off with the DAQ unplugged"]
        @test daq.lines["DevA/ao0"] == 0.0
    end
    @testset "Ctrl-C at every device call: the lights end dark" begin
        for opts in ((kind = "crysta",), (kind = "vortran", do1 = "DevA/port0/line1"), (kind = "crysta", second = (kind = "crysta",)))
            daq = Ref{Any}(nothing)
            dark() = all(==(0.0), values(daq[].lines))
            run_it(; more...) = (daq[] = daq_run(opts.kind; Base.structdiff(opts, (kind = 0,))..., more...)[3])
            # the only Ctrl-C, anywhere in the run
            n, bad = interrupt_every_call(run_it, dark; now = true)
            @test (opts.kind, n > 40, bad) == (opts.kind, true, [])
            # a second one in the closing actions, after one at a question asked with every light on
            n, bad = interrupt_every_call(() -> run_it(person_opts = (interrupt_lit = true,)), dark; now = false)
            @test (opts.kind, n >= 6, bad) == (opts.kind, true, [])
        end
    end
end

# ==================================================================================================================
# triggerscope.jl, on FakeTriggerscopePort
# ==================================================================================================================

module TriggerscopeStandIn
using MicroscopeControl
const F = Main.FakeTriggerscopePort
"Faults: closing the port leaves it open; opening it throws."
const stays_open = Ref(false)
const open_fails = Ref(false)
"The code last sent to output 3 and its range, as a board that takes every command has them."
const output = Ref((code = -1, range = 4))
"The volts on output 7, which the person reads, and the fault that a range command to another output drops them to 0 V."
const watched = Ref(NaN)
const range_drops = Ref(false)
const FIRMWARE = "ARC TRIGGERSCOPE 16 R3C BOARD 4v.610"
const REFUSED = r"^(DAC\d+,65536|RANGE\d+,9|NOSUCHCOMMAND)\n$"
"A board that answers `?` to what the vendor's specification calls invalid. No line comes that nothing asked for."
answer(command) = startswith(command, "*") ? FIRMWARE : occursin(REFUSED, command) ? "?" : F.board(command)
"The same board, which sends `!SAFE` a while after ARM."
armed(command) = command == "ARM\n" ? [0.0 => "!ARM", 0.005 => "!SAFE"] : answer(command)
function track!(command)
    m = match(r"^DAC7,(\d+)\n$", command)
    m === nothing || (watched[] = round(parse(Int, m[1]) * 5 / 65535; digits = 3))
    range_drops[] && startswith(command, "RANGE") && !startswith(command, "RANGE7,") && (watched[] = 0.0)
    m = match(r"^(DAC|RANGE)3,(\d+)\n$", command)
    m === nothing && return nothing
    n = parse(Int, m[2])
    m[1] == "DAC" ? n <= 65535 && (output[] = (; output[]..., code = n)) : n <= 5 && (output[] = (; output[]..., range = n))
    return nothing
end
end

# The recorder's port, which also opens and closes: the script's last step reads whether the port is open. Every call that
# reaches the port can be where a Ctrl-C lands.
@eval MicroscopeControl.HardwareImplementations.Triggerscope begin
    _open!(scope) = $(CtrlC).device_call() do
        $(TriggerscopeStandIn).open_fails[] && error("injected open failure")
        Main.FakeTriggerscopePort.record!(:open, scope.portname)
        scope.sp.is_open = true
        nothing
    end
    closeport(scope::Triggerscope4) = $(CtrlC).device_call() do
        Main.FakeTriggerscopePort.record!(:close, scope.portname)
        $(TriggerscopeStandIn).stays_open[] || (scope.sp.is_open = false)
        nothing
    end
    _send!(sp, commandstring) = $(CtrlC).device_call() do
        Main.FakeTriggerscopePort.send!(commandstring)
        $(TriggerscopeStandIn).track!(commandstring)
    end
    function _receive!(sp)   # a read that times out returns its error first, so a Ctrl-C can land after it too
        line = $(CtrlC).device_call(() -> try Main.FakeTriggerscopePort.receive!() catch e; e end)
        return line isa Exception ? throw(line) : line
    end
end

# Returns (ok, text, facts, the commands sent, the scope); `ok` is `:interrupted` when a Ctrl-C ended the run. The limits
# are long, so that a pause of a busy computer is not a late answer; the fake port does not wait for a line that is not
# coming.
function triggerscope_run(; answer = TriggerscopeStandIn.answer, setup = nothing, person = _ -> string(TriggerscopeStandIn.watched[]),
        opts...)
    T, F = TriggerscopeStandIn, Main.FakeTriggerscopePort
    F.reset!()
    F.STATE.answer = answer
    T.stays_open[] = T.open_fails[] = T.range_drops[] = false
    T.watched[] = NaN
    T.output[] = (code = -1, range = 4)
    scope = Triggerscope4(portname = "COM_FAKE", compause = 0.0, replytimeout = 10.0)
    setup === nothing || setup(scope)
    m = load_script("triggerscope")
    facts = Ref{Any}(nothing)
    try
        ok, text = run_check() do io
            report = callm(m, :Report, io)
            result = try
                callm(m, :check, scope, io, person; report, dac = 3, repeats = 3, wait = 10.0, limit = 0.05, opts...)
            catch e
                e isa InterruptException || rethrow()
                :interrupted
            end
            facts[] = copy(report.facts)
            return result
        end
        return ok, text, facts[], F.sent(), scope
    finally
        scope.sp.is_open = false   # the fake's port has nothing to close when it is collected
    end
end

const TRIGGERSCOPE_STEPS = ["firmware", "accepted commands", "reply time", "refused commands", "range and other outputs",
    "no stray lines", "armed board", "driver takes and refuses", "attenuator on the output"]

@testset "triggerscope.jl on the fake port" begin
    T, F = TriggerscopeStandIn, Main.FakeTriggerscopePort
    "What the board answers, with `late(command)` seconds of delay for each command."
    delayed(late; board = T.answer) = c -> [late(c) => board(c)]
    @testset "a passing run prints every step, and every line word for word" begin
        ok, text, facts, sent, _ = triggerscope_run(answer = T.armed, watch = 7, ttl = 5, program = true, arm = true)
        @test passing(ok, text)
        expect(text, (s => "PASSED" for s in TRIGGERSCOPE_STEPS)...)
        @test ("firmware" => repr(T.FIRMWARE)) in facts
        @test occursin("RANGE3,1 -> \"!RANGE3,1\" after ", text) && occursin("NOSUCHCOMMAND -> \"?\" after ", text)
        @test occursin("after that -> \"!SAFE\" after ", text)
        # every command goes to the outputs that were named
        outputs = [match(r"^(?:DAC|RANGE|PROG_DAC,1,)(\d+)", c) for c in sent]
        @test Set(o.captures[1] for o in outputs if o !== nothing) == Set(["3", "7"])
        @test occursin("output 7: 2.5 V before RANGE3,1 and 2.5 V after it", text) && T.watched[] == 0.0
        @test all(c -> startswith(c, "TTL5,") || startswith(c, "PROG_TTL,1,5,"), filter(contains("TTL"), sent))
        @test !any(startswith("SAVE"), sent)
        # the program is cleared again after the arming; closed on the way out, with the output at 0 V
        @test findlast(==("CLEAR_ALL"), sent) > findlast(==("ARM"), sent)
        @test T.output[] == (code = 0, range = 1) && F.count_events(:close) >= 1
    end
    @testset "what was not asked for is not sent, and is named" begin
        ok, text, _, sent, _ = triggerscope_run()
        @test passing(ok, text)
        expect(text, (s => (s in ("armed board", "range and other outputs") ? "NOT RUN" : "PASSED") for s in TRIGGERSCOPE_STEPS)...)
        @test !any(c -> occursin("TTL", c) || occursin("PROG", c) || occursin("CLEAR", c) || c == "ARM", sent)
        @test occursin("not asked: TTL (ttl= was not given), the program commands (program=yes was not given), FOCUS", text)
        @test !("ARM" in triggerscope_run(program = true)[4])
    end
    @testset "a late answer is printed with its own command" begin
        limit(s) = (s.replytimeout = 0.02)
        "Each command of the accepted ones with the one line that came for it, and the time in ms."
        pairs(text) = [m.captures for m in eachmatch(r"^    (\S+) -> \"!(\S+)\" after (\S+) ms$"m, text)]
        # one slow command
        ok, text, _ = triggerscope_run(answer = delayed(c -> c == "CLEAR_ALL\n" ? 0.05 : 0.0), setup = limit, program = true)
        @test !ok && "accepted commands" in failed_steps(text)
        @test occursin(r"echoed later than the 0.02 s that the driver waits: .*CLEAR_ALL", text) && !occursin("not echoed in", text)
        @test length(pairs(text)) == 11 && all(((sent, came, _),) -> sent == came, pairs(text))
        # every command slow: the times are the true ones
        ok, text, _ = triggerscope_run(answer = delayed(_ -> 0.05), setup = limit)
        @test !ok && issubset(["accepted commands", "reply time", "driver takes and refuses"], failed_steps(text))
        @test length(pairs(text)) == 4 && all(((sent, came, t),) -> sent == came && parse(Float64, t) >= 45, pairs(text))
        # a board that needs a while after its port is opened, and then answers each `*` it was sent
        ok, text, _ = triggerscope_run(answer = c -> startswith(c, "*") ? [0.05 => T.FIRMWARE, 0.07 => T.FIRMWARE] : T.answer(c))
        @test passing(ok, text)
    end
    @testset "injected faults are caught by their steps" begin
        # no answer at all: the one step fails, the rest would fail for the same reason and is not run
        ok, text, _ = triggerscope_run(answer = _ -> nothing, wait = 0.05)
        @test !ok && failed_steps(text) == ["firmware", "output 3 to 0 V"] && occursin("measure the output", text)
        ok, text, _ = triggerscope_run(setup = _ -> (T.open_fails[] = true))
        @test !ok && failed_steps(text) == ["firmware"] && occursin("injected open failure", text)
        # a firmware that answers a good command in another way: the driver would throw at every one
        ok, text, _ = triggerscope_run(answer = c -> (r = T.answer(c); startswith(r, "!") ? "OK" : r))
        @test !ok && "accepted commands" in failed_steps(text)
        @test occursin("DAC3,0 -> \"OK\"", text) && occursin("not echoed in 10 s: RANGE3,1, DAC3,0, DAC3,13107", text)
        # a reply that takes more than half the driver's limit
        ok, text, _ = triggerscope_run(answer = delayed(c -> startswith(c, "DAC") ? 0.05 : 0.0), setup = s -> (s.replytimeout = 0.09))
        @test !ok && "reply time" in failed_steps(text) && occursin("give the scope a longer replytimeout", text)
        # a board that echoes values out of range, which the driver never sends, and one that echoes whatever it gets
        ok, text, _ = triggerscope_run(answer = c -> contains(c, "65536") ? F.board(c) : T.answer(c))
        @test passing(ok, text) && occursin("DAC3,65536 echoed, though out of range", text)
        ok, text, _ = triggerscope_run(answer = c -> startswith(c, "*") ? "firmware" : F.board(c))
        @test !ok && failed_steps(text) == ["driver takes and refuses", "refused commands"]
        # a board whose range command to one output drops the others; a voltmeter that is not on the output; nobody there
        ok, text, _ = triggerscope_run(setup = _ -> (T.range_drops[] = true), watch = 7)
        @test !ok && failed_steps(text) == ["range and other outputs"] && occursin("moved output 7 from 2.5 V to 0.0 V", text)
        ok, text, _ = triggerscope_run(person = _ -> "0.02", watch = 7)
        @test !ok && failed_steps(text) == ["range and other outputs"] && occursin("is the voltmeter on it?", text) && T.watched[] == 0.0
        ok, text, _ = triggerscope_run(person = _ -> nothing, watch = 7)
        @test passing(ok, text) && occursin(r"range and other outputs +NOT RUN", text) && T.watched[] == 0.0
        # a line nobody asked for, which does not disturb the commands
        ok, text, _ = triggerscope_run(answer = c -> c == "DAC3,0\n" ? [0.0 => T.answer(c), 0.02 => "!SAFE"] : T.answer(c))
        @test !ok && failed_steps(text) == ["no stray lines"] && occursin("\"!SAFE\"", text)
        # a board that is deaf while it is armed, takes the voltage afterward, or never says that it stopped waiting
        deaf = c -> c == "DAC3,6554\n" ? [0.05 => "!SAFE", 0.06 => T.answer(c)] : T.answer(c)
        ok, text, _ = triggerscope_run(answer = deaf, setup = s -> (s.replytimeout = 0.04), program = true, arm = true)
        @test !ok && "armed board" in failed_steps(text) && occursin("so the driver would throw after 0.04 s", text)
        ok, text, _ = triggerscope_run(program = true, arm = true)
        @test !ok && failed_steps(text) == ["armed board"] && occursin("no !SAFE came", text)
        # an open port after the scope was shut down: the attenuator's voltage goes out
        ok, text, _ = triggerscope_run(setup = _ -> (T.stays_open[] = true))
        @test !ok && failed_steps(text) == ["attenuator on the output"]
    end
    @testset "a Ctrl-C at any call to the port: the output ends at 0 V, the port is closed, and the run did not pass" begin
        last = Ref{Any}(nothing)
        run_it() = (last[] = triggerscope_run(answer = T.armed, watch = 7, program = true, arm = true, repeats = 1, limit = 0.001))
        # a port that was opened is closed again, with the output at 0 V if anything was sent to it
        ended() = (T.output[] == (code = 0, range = 1) || T.output[].code == -1) && (T.watched[] == 0.0 || isnan(T.watched[])) &&
            F.count_events(:open) <= F.count_events(:close) && (!CtrlC.counting[] || last[][1] !== true)
        n, bad = interrupt_every_call(run_it, ended; now = true)
        @test n > 100 && isempty(bad)
    end
    @testset "arguments are read before the port is opened" begin
        m = load_script("triggerscope")
        F.reset!()
        for bad in (["port=COM_FAKE", "dac=17"], ["port=COM_FAKE", "dac=2.5"], ["port=COM_FAKE", "dac=3", "program=no"], ["dac=3"],
                ["port=COM_FAKE", "dac=3", "arm=yes"], ["port=COM_FAKE", "dac=3", "wait=0"], ["port=COM_FAKE", "dac=3", "watch=3"])
            out = mktemp() do path, io
                ok = redirect_stdout(() -> callm(m, :main, bad), io)
                flush(io)
                @test ok === false
                read(path, String)
            end
            @test occursin("arguments: ERROR ArgumentError", out)
        end
        @test isempty(F.events())
    end
end

end # module HardwareScriptTests
