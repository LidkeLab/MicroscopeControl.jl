# MicroscopeControl.NIDAQmx against the recording stand-in (`nidaqmx_fake.jl`, included at the top of runtests.jl).
#
# Covered: the generated module's size and a few named wrappers; the Julia layer's paths an instrument with counters and
# clocked outputs uses; the DAQmx.jl defects fixed in the move, each with a test that fails on DAQmx.jl's code.
# Must run before `lightsource_modulation.jl`, which permanently replaces NIdaq's discovery and task seams.
module NIDAQmxTests

using Test
using MicroscopeControl
import TOML
const MC = MicroscopeControl
const N = MicroscopeControl.NIDAQmx
const FK = Main.FakeNIDAQmx

# The calls one task made, as (wrapper, arguments after the handle).
task_calls(t) = [(c.name, c.args[2:end]) for c in FK.for_task(t.handle)]
task_call_names(t) = first.(task_calls(t))

# A task made and waited on inside one compiled call: the call in progress is its only reference.
@noinline leave_task() = (N.DOTask("Dev1/port0/line0"); nothing)
@noinline wait_on_temporary_task() = (N.wait_until_done(N.DOTask("Dev1/port0/line0"); timeout = 1.0); GC.gc(true))

@testset "NIDAQmx" begin
    @testset "generated module: every function and constant in the header" begin
        funcs = [n for n in names(N; all = true) if startswith(string(n), "DAQmx") && getfield(N, n) isa Function]
        @test length(funcs) >= 3438        # 3397 plain functions and 41 variadic ones in NIDAQmx.h 26.8
        consts = [n for n in names(N; all = true) if startswith(string(n), "DAQmx_")]   # integers, some strings and floats
        @test length(consts) >= 1837
        @test count(n -> startswith(string(n), "DAQmxError") && getfield(N, n) isa Integer, names(N; all = true)) >= 1764
        for f in (:DAQmxCreateTask, :DAQmxCreateCICountEdgesChan, :DAQmxSetCICountEdgesTerm, :DAQmxSetCIPulseWidthTerm,
                  :DAQmxCfgSampClkTiming, :DAQmxReadAnalogF64, :DAQmxWriteDigitalScalarU32, :DAQmxGetExtendedErrorInfo,
                  :DAQmxGetTaskAttribute, :DAQmxSetChanAttribute)
            @test isdefined(N, f) && Base.ispublic(N, f) && !Base.isexported(N, f)
        end
        @test N.DAQmx_Val_Volts == 10348 && N.DAQmx_Val_ChanPerLine == 0 && N.DAQmxSuccess == 0
        @test N.DAQmxErrorInvalidAttributeValue < 0
        @test N.int32 === Int32 && N.uInt64 === UInt64 && N.bool32 === UInt32 && N.TaskHandle === Ptr{Cvoid}
        @test sizeof(N.CVITime) == 16 && sizeof(N.CVIAbsoluteTime) == 16
        # C's default argument promotions for a variadic call: narrow integers and Bool as an int, as a C compiler
        # passes them; NI's bool32 passed explicitly stays 32 bits unsigned.
        for T in (Bool, Int8, Int16, UInt8, UInt16)
            @test N.to_c_type(T) === Cint
        end
        @test N.to_c_type(UInt32) === UInt32 && N.to_c_type(Float32) === Float64 && N.to_c_type(Int64) === Int64
        # The generated file says how it was made, and the generator's environment pins the Clang.jl that made it.
        # Line endings normalized: a Windows checkout with core.autocrlf reads the sources with CRLF.
        stamp = first(replace(read(joinpath(pkgdir(MC), "src", "hardware_implementations", "nidaq", "nidaqmx",
                                            "libnidaqmx.jl"), String), "\r\n" => "\n"), 2000)
        m = match(r"(?m)^#   command:  julia --project=gen/nidaqmx gen/nidaqmx/generator\.jl (\S+NIDAQmx\.h) version=(\S+)",
                  stamp)
        @test m !== nothing && occursin(m.captures[2], m.captures[1])
        clang = match(r"(?m)^#   Clang\.jl: v(\S+)$", stamp)
        compat = TOML.parsefile(joinpath(pkgdir(MC), "gen", "nidaqmx", "Project.toml"))["compat"]["Clang"]
        @test clang !== nothing && compat == "=" * clang.captures[1]
        # The layer's names are exported from NIDAQmx; MicroscopeControl exports none of them, and NIDAQmx is public.
        @test Base.isexported(N, :DAQTask) && Base.isexported(N, :add_ci_count_edges!)
        @test Base.ispublic(MC, :NIDAQmx) && !Base.isexported(MC, :NIDAQmx)
        @test !isdefined(MC, :add_ci_count_edges!) && !isdefined(MC, :DAQTask)
        @test N.libnidaq == (Sys.iswindows() ? "nicaiu.dll" : Sys.isapple() ?
                               "/Library/Frameworks/nidaqmx.framework/nidaqmx" : "libnidaqmx.so")
    end

    @testset "defect 1: no bare pointer reaches the library" begin
        # DAQmx.jl passed strings as `Ptr{Cchar}(pointer(s))` and buffers as `pointer(v)`, unrooted. Every call made
        # through the paths below is checked by the stand-in; none may pass a pointer other than C_NULL or a handle.
        FK.reset!()
        FK.strings[(:DAQmxGetDevAOPhysicalChans, "Dev1")] = "Dev1/ao0, Dev1/ao1"
        FK.ranges[(:DAQmxGetDevAOVoltageRngs, "Dev1")] = [-10.0, 10.0]
        N.devices(); N.ao_channels("Dev1"); N.ao_voltage_ranges("Dev1")
        t = N.AOTask("Dev1/ao0"; min_val = 0, max_val = 5)
        N.write_scalar(t, 1.0); N.write(t, [0.0, 1.0]); N.channel_names(t)
        c = N.CITask("Dev1/ctr0"; terminal = "/Dev1/PFI8")
        FK.samples[:DAQmxReadCounterU32] = Any[UInt32[1, 2, 3]]
        N.read(c; samples_per_channel = 3)
        N.clear!(t); N.clear!(c)
        @test !isempty(FK.calls)
        @test !any(c -> c.bare_pointer, FK.calls)
        # The check is live: a bare pointer, as DAQmx.jl passed, is flagged.
        s = "Dev1"
        GC.@preserve s N.DAQmxGetDevAOPhysicalChans(Ptr{Cchar}(pointer(s)), C_NULL, UInt32(0))
        @test FK.calls[end].bare_pointer
        # No `pointer(` in the hand-written layer: it passes Strings, Vectors and Refs. Its one `unsafe_convert` is the
        # task-to-handle conversion, which `ccall` applies to a task it keeps alive.
        dir = joinpath(pkgdir(MC), "src", "hardware_implementations", "nidaq", "nidaqmx")
        for f in readdir(dir; join = true)
            (endswith(f, ".jl") && basename(f) != "libnidaqmx.jl") || continue
            text = replace(read(f, String), "\r\n" => "\n")   # CRLF on a Windows checkout with core.autocrlf
            @test (basename(f), occursin(r"\bpointer\(", text)) == (basename(f), false)
            unsafe = [m.match for m in eachmatch(r"(?m)^(?!\s*#)[^\n]*unsafe_convert[^\n]*", text)]
            @test (basename(f), unsafe) == (basename(f), basename(f) == "types.jl" ?
                ["Base.unsafe_convert(::Type{TaskHandle}, task::DAQTask) = task.handle"] : String[])
        end
    end

    @testset "a task stays alive for every NI call that uses its handle" begin
        # The layer passes the task itself where NI takes a handle, so `ccall` keeps it alive for the call. Passing
        # `task.handle` let a task whose last use was that call be finalized, and its handle cleared, during the call.
        FK.reset!()
        ai = N.AITask("Dev1/ai0")
        N.configure_timing!(ai; rate = 100, samples_per_channel = 2)
        N.start!(ai); N.is_done(ai); N.wait_until_done(ai; timeout = 1); N.stop!(ai)
        FK.samples[:DAQmxReadAnalogF64] = Any[[1.0, 2.0]]
        N.read(ai; samples_per_channel = 2); N.read_scalar(ai); N.channel_names(ai); N.num_channels(ai)
        co = N.COTask("Dev1/ctr0"; method = :pulse_time, terminal = "/Dev1/PFI12")
        N.configure_implicit_timing!(co; samples_per_channel = 5)
        d = N.DOTask("Dev1/port0/line0"); N.write_scalar(d, 1); N.write(d, UInt32[0, 1])
        N.clear!(ai); N.clear!(co); N.clear!(d)
        handled = [c for c in FK.calls if !isempty(FK.SIGNATURES[c.name][3]) && any(FK.SIGNATURES[c.name][3])]
        @test length(handled) >= 15
        @test [c.name for c in handled if !c.task_passed] == Symbol[]
        # The conversion `ccall` applies to a task: `cconvert` hands back the task itself, which `ccall` keeps alive
        # for the call, and only `unsafe_convert` takes its handle. A `cconvert` that returned the bare handle would
        # pass the same pointer while leaving the task free to be finalized, and cleared, during the call.
        t = N.AITask()
        @test Base.cconvert(N.TaskHandle, t) === t
        @test Base.unsafe_convert(N.TaskHandle, Base.cconvert(N.TaskHandle, t)) === t.handle
        @test t.handle isa N.TaskHandle && t.handle != C_NULL
        N.clear!(t)
        # A task whose only reference is the call in progress: NI still has a valid handle when the collector runs
        # during the call (the stand-in answers -200088, as NI would for a cleared handle, if it was finalized).
        FK.reset!()
        push!(FK.collect_during, :DAQmxWaitUntilTaskDone)
        @test wait_on_temporary_task() === nothing
        @test FK.calls_to(:DAQmxWaitUntilTaskDone)[1].task_passed
        # A task an earlier test left uncleared: its finalizer's clear never lands in a later test's call log.
        leave_task()
        FK.reset!()
        GC.gc(true); GC.gc(true)
        @test isempty(FK.calls)
    end

    @testset "no test reaches NI's library" begin
        # Every generated wrapper the stand-in does not answer is a stub that records the call and throws.
        @test length(FK.VARIADIC) == 41 && all(n -> haskey(FK.SIGNATURES, n), FK.WRAPPED)
        before = copy(FK.unexpected)
        @test_throws ErrorException N.DAQmxSelfCal("Dev1")
        buf = zeros(UInt8, 64)
        @test_throws ErrorException N.DAQmxGetDeviceAttribute("Dev1", N.DAQmx_Dev_ProductType, buf, UInt32(64))
        @test FK.unexpected == vcat(before, [:DAQmxSelfCal, :DAQmxGetDeviceAttribute])
        resize!(FK.unexpected, length(before))   # these two were this test's own
        # Asking the driver for its version is a call the stand-in does not answer: it throws here, not in NI's library.
        @test_throws ErrorException N.library_version()
        pop!(FK.unexpected)
        @test FK.unexpected == before
    end

    @testset "defect 2: no exported Task (or other Base name); the task type is DAQTask" begin
        @test !isdefined(N, :Task) || N.Task === Base.Task
        @test !Base.isexported(N, :Task)
        m = Module(:UsesNIDAQmx)
        Core.eval(m, :(using MicroscopeControl.NIDAQmx))
        @test Core.eval(m, :Task) === Base.Task                 # `using DAQmx` made `Task` ambiguous
        # The same class: no exported name collides with Base's (DAQmx.jl also exported `AbstractChannel`) or with
        # MicroscopeControl's or its agent layer's, so every one resolves beside them.
        exported(x) = [n for n in names(x) if Base.isexported(x, n) && n !== nameof(x)]
        @test isempty(intersect(exported(N), names(Base)))
        @test isempty(intersect(exported(N), exported(MC))) && isempty(intersect(exported(N), exported(MC.Agent)))
        Core.eval(m, :(using MicroscopeControl, MicroscopeControl.Agent))
        @test isempty([n for n in exported(N) if !isdefined(m, n)])
        @test Core.eval(m, :AbstractChannel) === Base.AbstractChannel
        @test Core.eval(m, :(AnalogChannel <: DAQChannel))
        @test Core.eval(m, :(AITask === DAQTask{AnalogInputKind}))
        @test Core.eval(m, :(COTask === DAQTask{CounterOutputKind}))
    end

    @testset "defect 3: a units constant reaches an int32 parameter" begin
        # DAQmx.jl's typed wrapper took `units::int32` and was handed an Int64 constant: MethodError.
        FK.reset!()
        t = N.CITask()
        @test N.add_ci_pulse_width!(t, "Dev1/ctr1"; units = :Seconds, min_val = 1e-6, max_val = 0.1) === t
        (name, args) = task_calls(t)[end]
        @test name === :DAQmxCreateCIPulseWidthChan
        @test args == Any["Dev1/ctr1", "", 1e-6, 0.1, Int32(N.DAQmx_Val_Seconds), Int32(N.DAQmx_Val_Rising), C_NULL]
        N.add_ci_pulse_width!(t, "Dev1/ctr2"; units = :Ticks)
        @test task_calls(t)[end][2][5] == N.DAQmx_Val_Ticks
        # The same class elsewhere: frequency, two-edge separation, counter output, analog window trigger.
        co = N.add_co_pulse_freq!(N.COTask(), "Dev1/ctr0"; freq = 100)
        @test FK.calls_to(:DAQmxCreateCOPulseChanFreq)[end].args[4] == N.DAQmx_Val_Hz
        N.clear!(t); N.clear!(co)
        @test isempty(FK.live)
    end

    @testset "defect 4: a counter input counts the terminal it is given" begin
        FK.reset!()
        t = N.CITask()
        N.add_ci_count_edges!(t, "Dev1/ctr0"; edge = N.Falling, terminal = "/Dev1/PFI8")
        @test task_calls(t)[end-1] == (:DAQmxCreateCICountEdgesChan,
                                       Any["Dev1/ctr0", "", Int32(N.DAQmx_Val_Falling), UInt32(0), Int32(N.DAQmx_Val_CountUp)])
        @test task_calls(t)[end] == (:DAQmxSetCICountEdgesTerm, Any["Dev1/ctr0", "/Dev1/PFI8"])
        # The channel's assigned name, when it has one, is what the terminal is set on.
        N.add_ci_pulse_width!(t, "Dev1/ctr1"; name = "exposure", terminal = "/Dev1/PFI9")
        @test task_calls(t)[end] == (:DAQmxSetCIPulseWidthTerm, Any["exposure", "/Dev1/PFI9"])
        # No terminal: NI's default stands, and no setter is called.
        n = length(FK.calls)
        N.add_ci_count_edges!(t, "Dev1/ctr2")
        @test FK.names_called()[(n + 1):end] == [:DAQmxCreateCICountEdgesChan]
        # A refused terminal throws NI's error; the channel stays in the task.
        FK.fail_once[:DAQmxSetCICountEdgesTerm] = -89120
        err = try N.add_ci_count_edges!(t, "Dev1/ctr3"; terminal = "/Dev1/PFI99"); nothing catch e; e end
        @test err isa N.DAQmxError && err.code == -89120
        @test "Dev1/ctr3" in N.channel_names(t)
        # Raw access to every other ...Term setter is there too.
        @test isdefined(N, :DAQmxSetCIPeriodTerm) && isdefined(N, :DAQmxSetCIEncoderAInputTerm)
        N.clear!(t)
    end

    @testset "errors: NI's code and extended message" begin
        FK.reset!()
        FK.fail_once[:DAQmxCreateAOVoltageChan] = -200077
        err = try N.AOTask("Dev1/ao0"; min_val = 0, max_val = 10); nothing catch e; e end
        @test err isa N.DAQmxError
        @test err.code == -200077
        @test err.message == "Fake NI-DAQmx: DAQmxCreateAOVoltageChan failed with status -200077."
        @test occursin("DAQmxError (-200077)", sprint(showerror, err))
        # The convenience constructor cleared the task it made before rethrowing.
        @test FK.names_called() == [:DAQmxCreateTask, :DAQmxCreateAOVoltageChan, :DAQmxGetExtendedErrorInfo,
                                    :DAQmxGetExtendedErrorInfo, :DAQmxClearTask]
        @test isempty(FK.live)
        # A warning is logged, not thrown.
        @test_logs (:warn, "NI-DAQmx warning") N.check_error(200015)
        @test N.check_error(0) === nothing
        # A failed size query of a list throws instead of answering an empty list (DAQmx.jl returned []).
        FK.fail_once[:DAQmxGetDevAIPhysicalChans] = -200220
        @test_throws N.DAQmxError N.ai_channels("NoSuchDev")
        FK.fail_once[:DAQmxGetDevAIVoltageRngs] = -200220
        @test_throws N.DAQmxError N.ai_voltage_ranges("NoSuchDev")
    end

    @testset "counter output pulses" begin
        FK.reset!()
        t = N.COTask("Dev1/ctr0"; method = :pulse_time, low_time = 0.002, high_time = 0.001, initial_delay = 0.5,
                     idle_state = N.High, terminal = "/Dev1/PFI12")
        N.configure_implicit_timing!(t; sample_mode = N.FiniteSamples, samples_per_channel = 25)
        N.start!(t)
        N.wait_until_done(t; timeout = 5)
        N.stop!(t)
        h = t.handle
        N.clear!(t)
        @test [(c.name, c.args[2:end]) for c in FK.for_task(h)] == [
            (:DAQmxCreateCOPulseChanTime, Any["Dev1/ctr0", "", Int32(N.DAQmx_Val_Seconds), Int32(N.DAQmx_Val_High),
                                              0.5, 0.002, 0.001]),
            (:DAQmxSetCOPulseTerm, Any["Dev1/ctr0", "/Dev1/PFI12"]),
            (:DAQmxCfgImplicitTiming, Any[Int32(N.DAQmx_Val_FiniteSamps), UInt64(25)]),
            (:DAQmxStartTask, Any[]),
            (:DAQmxWaitUntilTaskDone, Any[5.0]),
            (:DAQmxStopTask, Any[]),
            (:DAQmxClearTask, Any[]),
        ]
        @test t.handle == C_NULL
        c = N.COTask("Dev1/ctr1"; freq = 2000.0, duty_cycle = 0.25)
        @test task_calls(c)[1] == (:DAQmxCreateCOPulseChanFreq, Any["Dev1/ctr1", "", Int32(N.DAQmx_Val_Hz),
                                                                    Int32(N.DAQmx_Val_Low), 0.0, 2000.0, 0.25])
        N.clear!(c)
    end

    @testset "analog output on a sample clock with a start trigger" begin
        FK.reset!()
        t = N.AOTask("Dev1/ao0"; min_val = -5.0, max_val = 5.0)
        N.add_ao_voltage!(t, "Dev1/ao1"; min_val = -5.0, max_val = 5.0)
        N.configure_timing!(t; source = "/Dev1/PFI1", rate = 1e4, sample_mode = N.FiniteSamples,
                            samples_per_channel = 3)
        N.configure_digital_start_trigger!(t, "/Dev1/PFI0"; edge = N.Falling)
        wave = [0.0 1.0; 0.5 1.5; 1.0 2.0]   # samples x channels
        @test N.write(t, wave; auto_start = false) == 3
        N.start!(t)
        @test task_call_names(t) == [:DAQmxCreateAOVoltageChan, :DAQmxCreateAOVoltageChan, :DAQmxCfgSampClkTiming,
                                     :DAQmxCfgDigEdgeStartTrig, :DAQmxGetTaskNumChans, :DAQmxWriteAnalogF64,
                                     :DAQmxStartTask]
        calls = Dict(task_calls(t))
        @test calls[:DAQmxCfgSampClkTiming] == Any["/Dev1/PFI1", 1e4, Int32(N.DAQmx_Val_Rising),
                                                  Int32(N.DAQmx_Val_FiniteSamps), UInt64(3)]
        @test calls[:DAQmxCfgDigEdgeStartTrig] == Any["/Dev1/PFI0", Int32(N.DAQmx_Val_Falling)]
        args = calls[:DAQmxWriteAnalogF64]
        @test args[1:4] == Any[Int32(3), UInt32(0), 10.0, Int32(N.DAQmx_Val_GroupByChannel)]
        @test args[5] == [0.0, 0.5, 1.0, 1.0, 1.5, 2.0]      # channel by channel
        # Interleaved on request: the same matrix, scan by scan.
        N.write(t, wave; data_layout = N.GroupByScanNumber)
        @test task_calls(t)[end][2][5] == [0.0, 1.0, 0.5, 1.5, 1.0, 2.0]
        # A vector is one channel's samples; on a two-channel task it is refused before NI reads past its end.
        @test_throws ArgumentError N.write(t, [1.0, 2.0])
        @test_throws ArgumentError N.write(t, [1.0 2.0 3.0])
        # The default clock is NULL, NI's onboard clock.
        N.configure_timing!(t; rate = 100)
        @test task_calls(t)[end][2][1] === C_NULL
        N.clear!(t)
    end

    @testset "finite and continuous reads" begin
        FK.reset!()
        # Finite analog input, two channels, configured for four samples: each start is one acquisition of four
        # samples per channel, and the stand-in refuses a read past them as NI does. Read with an explicit count, then
        # (a new acquisition) with -1, which is the task's four (the stand-in fills the array past the samples it read
        # with -999).
        t = N.AITask("Dev1/ai0"; terminal_config = N.RSE, min_val = -1, max_val = 1)
        N.add_ai_voltage!(t, "Dev1/ai1")
        N.configure_timing!(t; rate = 1000, samples_per_channel = 4)
        N.start!(t)
        block = [1.0 10.0; 2.0 20.0; 3.0 30.0; 4.0 40.0]
        FK.samples[:DAQmxReadAnalogF64] = Any[block]
        @test N.read(t; samples_per_channel = 4, timeout = 2) == block
        (name, args) = task_calls(t)[end]
        @test name === :DAQmxReadAnalogF64
        @test args[1:3] == Any[Int32(4), 2.0, Int32(N.DAQmx_Val_GroupByScanNumber)]
        @test length(args[4]) == 8 && args[5] == UInt32(8)
        # The acquisition is spent: one more sample is past its end.
        FK.samples[:DAQmxReadAnalogF64] = Any[block[1:1, :]]
        err = try N.read(t; samples_per_channel = 1); nothing catch e; e end
        @test err isa N.DAQmxError && err.code == N.DAQmxErrorSamplesWillNeverBeAvailable
        empty!(FK.samples[:DAQmxReadAnalogF64])
        N.stop!(t); N.start!(t)
        FK.samples[:DAQmxReadAnalogF64] = Any[block]
        @test N.read(t) == block
        @test task_calls(t)[end][2][1] == Int32(4) && length(task_calls(t)[end][2][4]) == 8
        @test :DAQmxGetReadReadAllAvailSamp in task_call_names(t)
        # Grouped by channel, NI reading fewer than asked: NI packs each channel's samples together, spaced by the
        # count read (2 here), not by the array's room for 4.
        N.stop!(t); N.start!(t)
        FK.samples[:DAQmxReadAnalogF64] = Any[block[1:2, :]]
        @test N.read(t; samples_per_channel = 4, fill_mode = N.GroupByChannel) == block[1:2, :]
        @test task_calls(t)[end][2][4][1:4] == [1.0, 2.0, 10.0, 20.0]
        N.clear!(t)

        # A finite task set to read all available samples: -1 is what is waiting now, not the whole acquisition, as
        # NI's own -1 is; unset, it is the task's count again.
        t = N.AITask("Dev1/ai0")
        N.configure_timing!(t; rate = 1000, samples_per_channel = 1000)
        @test N.DAQmxSetReadReadAllAvailSamp(t, true) == 0
        N.start!(t)
        FK.scalar[:available] = UInt32(20)
        FK.samples[:DAQmxReadAnalogF64] = Any[collect(1.0:20.0)]
        @test N.read(t) == collect(1.0:20.0)
        @test task_calls(t)[end][2][1] == Int32(20) && length(task_calls(t)[end][2][4]) == 20
        @test N.DAQmxSetReadReadAllAvailSamp(t, false) == 0
        N.stop!(t); N.start!(t)
        FK.samples[:DAQmxReadAnalogF64] = Any[collect(1.0:1000.0)]
        @test N.read(t) == collect(1.0:1000.0)
        @test task_calls(t)[end][2][1] == Int32(1000)
        N.clear!(t)

        # Continuous analog input: -1 is the samples waiting now, asked for by count. No buffer-sized array.
        t = N.AITask("Dev1/ai0")
        N.add_ai_voltage!(t, "Dev1/ai1")
        N.configure_timing!(t; rate = 1e4, sample_mode = N.ContinuousSamples, samples_per_channel = 100_000)
        N.start!(t)
        long = hcat(collect(1.0:5000.0), collect(5001.0:10000.0))
        FK.scalar[:available] = UInt32(5000)
        FK.samples[:DAQmxReadAnalogF64] = Any[long]
        @test N.read(t) == long
        @test task_calls(t)[end][1] === :DAQmxReadAnalogF64
        @test task_calls(t)[end][2][1] == Int32(5000) && length(task_calls(t)[end][2][4]) == 10000
        @test :DAQmxGetReadAvailSampPerChan in task_call_names(t) && !(:DAQmxGetBufInputBufSize in FK.names_called())
        FK.samples[:DAQmxReadAnalogF64] = Any[long]
        @test N.read(t; fill_mode = N.GroupByChannel) == long
        N.clear!(t)

        # A two-channel task with one channel selected for reading: one channel's samples, in either fill mode.
        t = N.AITask("Dev1/ai0")
        N.add_ai_voltage!(t, "Dev1/ai1")
        @test N.DAQmxSetReadChannelsToRead(t, "Dev1/ai1") == 0
        for mode in (N.GroupByScanNumber, N.GroupByChannel)
            FK.samples[:DAQmxReadAnalogF64] = Any[[10.0, 20.0, 30.0]]
            @test N.read(t; samples_per_channel = 3, fill_mode = mode) == [10.0, 20.0, 30.0]
            @test length(task_calls(t)[end][2][4]) == 3
        end
        N.clear!(t)

        # An untimed task: -1 reads one sample. One channel: a vector. Raw codes as Int16.
        a = N.AITask("Dev1/ai2")
        FK.samples[:DAQmxReadAnalogF64] = Any[[0.5]]
        @test N.read(a) == [0.5]
        @test task_calls(a)[end][2][1] == Int32(1) && length(task_calls(a)[end][2][4]) == 1
        FK.samples[:DAQmxReadBinaryI16] = Any[Int16[3, -2]]
        @test N.read(a, Int16; samples_per_channel = 2) == Int16[3, -2]
        FK.scalar[:ai] = 0.25
        @test N.read_scalar(a) == 0.25
        N.clear!(a)

        # Continuous counter input: edges counted on a terminal, a sample clock from another signal.
        FK.reset!()
        c = N.CITask("Dev1/ctr0"; method = :count_edges, terminal = "/Dev1/PFI8")
        N.configure_timing!(c; source = "/Dev1/ai/SampleClock", rate = 1000, sample_mode = N.ContinuousSamples,
                            samples_per_channel = 1000)
        N.start!(c)
        FK.scalar[:available] = UInt32(3)
        FK.samples[:DAQmxReadCounterU32] = Any[UInt32[5, 9, 14]]
        @test N.read(c) == UInt32[5, 9, 14]
        @test task_calls(c)[end][2][1:2] == Any[Int32(3), 10.0] && length(task_calls(c)[end][2][3]) == 3
        FK.samples[:DAQmxReadCounterF64] = Any[[0.5, 0.25]]
        @test N.read(c, Float64; samples_per_channel = 2) == [0.5, 0.25]
        FK.scalar[:ci] = UInt32(42)
        @test N.read_scalar(c) == 42
        N.stop!(c)
        N.clear!(c)
        # An untimed counter: -1 reads one count, with no buffer query (an untimed task has no buffer).
        u = N.CITask("Dev1/ctr1")
        FK.samples[:DAQmxReadCounterU32] = Any[UInt32[7]]
        @test N.read(u) == UInt32[7]
        @test task_calls(u)[end][2][1] == Int32(1) && length(task_calls(u)[end][2][3]) == 1
        @test !(:DAQmxGetBufInputBufSize in FK.names_called())
        N.clear!(u)
        @test isempty(FK.live)
    end

    @testset "an error after part of a read or write says how much moved" begin
        FK.reset!()
        t = N.AITask("Dev1/ai0")
        N.add_ai_voltage!(t, "Dev1/ai1")
        N.configure_timing!(t; rate = 1000, samples_per_channel = 4)
        FK.samples[:DAQmxReadAnalogF64] = Any[[1.0 10.0; 2.0 20.0]]
        FK.fail_after[:DAQmxReadAnalogF64] = -200284              # NI: a timeout, 2 of 4 read
        err = try N.read(t; samples_per_channel = 4); nothing catch e; e end
        @test err isa N.DAQmxError && err.code == -200284
        @test endswith(err.message, "(NI-DAQmx had read 2 samples per channel before this error)")
        # No samples, no count in the message.
        FK.fail_once[:DAQmxReadAnalogF64] = -200284
        err = try N.read(t; samples_per_channel = 4); nothing catch e; e end
        @test err.message == "Fake NI-DAQmx: DAQmxReadAnalogF64 failed with status -200284."
        o = N.AOTask("Dev1/ao0")
        FK.write_limit[] = 3
        FK.fail_after[:DAQmxWriteAnalogF64] = -200292              # NI: a write timeout, 3 of 5 written
        err = try N.write(o, collect(1.0:5.0)); nothing catch e; e end
        @test err isa N.DAQmxError && endswith(err.message, "(NI-DAQmx had written 3 samples per channel before this error)")
        FK.samples[:DAQmxReadCounterU32] = Any[UInt32[4]]
        FK.fail_after[:DAQmxReadCounterU32] = -200284
        c = N.CITask("Dev1/ctr0")
        err = try N.read(c; samples_per_channel = 2); nothing catch e; e end
        @test err isa N.DAQmxError && occursin("had read 1 sample per channel", err.message)
        foreach(N.clear!, (t, o, c))
    end

    @testset "digital and devices" begin
        FK.reset!()
        FK.strings[(:DAQmxGetDevDOLines, "Dev1")] = "Dev1/port0/line0, Dev1/port0/line1"
        FK.strings[(:DAQmxGetDevCIPhysicalChans, "Dev1")] = "Dev1/ctr0,Dev1/ctr1"
        FK.ranges[(:DAQmxGetDevAIVoltageRngs, "Dev1")] = [-1.0, 1.0, -10.0, 10.0]
        @test N.devices() == [N.Device("Dev1"), N.Device("Dev2")]
        @test N.device_names() == ["Dev1", "Dev2"]
        @test N.do_lines("Dev1") == ["Dev1/port0/line0", "Dev1/port0/line1"]
        @test N.ci_channels(N.Device("Dev1")) == ["Dev1/ctr0", "Dev1/ctr1"]
        @test N.ai_voltage_ranges("Dev1") == [-1.0 1.0; -10.0 10.0]
        @test N.ao_voltage_ranges("Dev2") == zeros(0, 2)
        d = N.DOTask("Dev1/port0/line1")
        N.write_scalar(d, 2)
        @test task_calls(d)[end] == (:DAQmxWriteDigitalScalarU32, Any[UInt32(1), 10.0, UInt32(2), C_NULL])
        @test N.channel_names(d) == ["Dev1/port0/line1"]
        N.write(d, UInt8[0, 2, 0]; timeout = 1)
        @test task_calls(d)[end][1] === :DAQmxWriteDigitalU8 && task_calls(d)[end][2][5] == UInt8[0, 2, 0]
        di = N.DITask("Dev1/port0"; line_grouping = N.ChannelForAllLines)
        @test task_calls(di)[1] == (:DAQmxCreateDIChan, Any["Dev1/port0", "", Int32(N.DAQmx_Val_ChanForAllLines)])
        FK.scalar[:di] = UInt32(5)
        @test N.read_scalar(di) == UInt32(5)
        N.clear!(d); N.clear!(di)
        # A cleared task is cleared once.
        n = length(FK.calls)
        N.clear!(d)
        @test length(FK.calls) == n
        # A refused clear keeps the handle, for another try.
        e = N.DOTask("Dev1/port0/line0")
        FK.fail_once[:DAQmxClearTask] = -200088
        @test_throws N.DAQmxError N.clear!(e)
        @test e.handle != C_NULL
        N.clear!(e)
        @test e.handle == C_NULL
    end

    @testset "the calls a counter-and-clocked-output instrument makes" begin
        # The names and shapes an instrument package that counts photons on counter inputs and clocks digital
        # outputs uses (its own list), on one gated-counting cycle.
        FK.reset!()
        ci = N.CITask()
        N.add_ci_count_edges!(ci, "Dev1/ctr0"; edge = N.Rising, terminal = "/Dev1/PFI8")
        N.configure_timing!(ci; source = "/Dev1/PFI12", active_edge = N.Falling, sample_mode = N.ContinuousSamples,
                            samples_per_channel = 2000)
        p = N.CITask()
        N.add_ci_period!(p, "Dev1/ctr2"; units = :Seconds, meas_method = :LowFreq1Ctr, terminal = "/Dev1/PFI10")
        @test task_calls(p) == [
            (:DAQmxCreateCIPeriodChan, Any["Dev1/ctr2", "", 1e-6, 1.0, Int32(N.DAQmx_Val_Seconds),
                                           Int32(N.DAQmx_Val_Rising), Int32(N.DAQmx_Val_LowFreq1Ctr), 0.001,
                                           UInt32(4), C_NULL]),
            (:DAQmxSetCIPeriodTerm, Any["Dev1/ctr2", "/Dev1/PFI10"])]
        # Clocked digital output: a sample clock from a terminal, the waveform written into the buffer without
        # starting, then started. The stand-in counts what a started finite task has generated from what was written.
        d = N.DOTask("Dev1/port0/line0:7"; line_grouping = N.ChannelForAllLines)
        N.configure_timing!(d; source = "/Dev1/PFI0", rate = 1e4, active_edge = N.Falling,
                            sample_mode = N.FiniteSamples, samples_per_channel = 3)
        @test N.write(d, UInt32[1, 0, 1]; auto_start = false) == 3
        @test N.total_samples_generated(d) == 0 && !N.is_done(d)          # written, not started: nothing out yet
        N.start!(ci); N.start!(d)
        @test task_call_names(d) == [:DAQmxCreateDOChan, :DAQmxCfgSampClkTiming, :DAQmxGetTaskNumChans,
                                     :DAQmxWriteDigitalU32, :DAQmxGetWriteTotalSampPerChanGenerated,
                                     :DAQmxIsTaskDone, :DAQmxStartTask]
        calls = Dict(task_calls(d))
        @test calls[:DAQmxCfgSampClkTiming] == Any["/Dev1/PFI0", 1e4, Int32(N.DAQmx_Val_Falling),
                                                  Int32(N.DAQmx_Val_FiniteSamps), UInt64(3)]
        @test calls[:DAQmxWriteDigitalU32][[1, 2, 5]] == Any[Int32(3), UInt32(0), UInt32[1, 0, 1]]
        FK.scalar[:available] = UInt32(2)
        @test N.available_samples(ci) == 2
        @test N.total_samples_generated(d) == 3
        @test N.is_done(d) === true
        # An untimed line task takes one word at a time.
        s = N.DOTask("Dev1/port0/line0:7"; line_grouping = N.ChannelForAllLines)
        N.write_scalar(s, UInt32(0x81))
        @test task_calls(s)[end] == (:DAQmxWriteDigitalScalarU32, Any[UInt32(1), 10.0, UInt32(0x81), C_NULL])
        N.clear!(s)
        FK.samples[:DAQmxReadCounterF64] = Any[[100.0, 250.0]]
        @test N.read(ci, Float64; samples_per_channel = 2, timeout = 1.0) == [100.0, 250.0]
        di = N.DITask("Dev1/port1/line0:3"; line_grouping = N.ChannelForAllLines)
        FK.samples[:DAQmxReadDigitalU32] = Any[UInt32[0x5, 0xa]]
        @test N.read(di, UInt32; samples_per_channel = 2) == UInt32[0x5, 0xa]
        @test task_calls(di)[end][2][3] == Int32(N.DAQmx_Val_GroupByScanNumber)
        FK.scalar[:di] = UInt32(0x3)
        @test N.read_scalar(di) == 0x3
        FK.scalar[:ci] = UInt32(7)
        @test N.read_scalar(ci) == 7
        # Raw calls it made itself, now through the generated wrappers, with `task.handle` and NI's constants as it
        # passed them (Int64 constants into int32 parameters, a Bool into a bool32, a buffer for a string getter).
        @test N.libnidaq isa String && ci.handle isa N.TaskHandle
        @test N.DAQmx_Val_LowFreq1Ctr == 10105 && N.DAQmx_Val_Seconds == 10364
        buf = zeros(UInt8, 64)
        string_in(buf) = String(buf[1:(findfirst(iszero, buf) - 1)])
        @test N.DAQmxGetCICountEdgesTerm(ci.handle, "Dev1/ctr0", buf, UInt32(64)) == 0
        @test string_in(buf) == "/Dev1/PFI8"                    # set by the `terminal` keyword above
        pw = N.CITask()
        @test N.DAQmxCreateCIPulseWidthChan(pw.handle, "Dev1/ctr1", "", 1e-6, 0.1, N.DAQmx_Val_Seconds,
                                            N.DAQmx_Val_Rising, C_NULL) == 0
        @test N.DAQmxSetCIPulseWidthTerm(pw.handle, "Dev1/ctr1", "/Dev1/PFI9") == 0
        @test N.DAQmxGetCIPulseWidthTerm(pw.handle, "Dev1/ctr1", buf, UInt32(64)) == 0 && string_in(buf) == "/Dev1/PFI9"
        @test N.DAQmxCreateCIPeriodChan(pw.handle, "Dev1/ctr3", "", 1e-6, 1.0, N.DAQmx_Val_Seconds, N.DAQmx_Val_Rising,
                                        N.DAQmx_Val_LowFreq1Ctr, 0.001, UInt32(4), C_NULL) == 0
        @test N.DAQmxSetCIPeriodTerm(pw.handle, "Dev1/ctr3", "/Dev1/PFI10") == 0
        @test N.DAQmxGetCIPeriodTerm(pw.handle, "Dev1/ctr3", buf, UInt32(64)) == 0 && string_in(buf) == "/Dev1/PFI10"
        @test N.DAQmxSetDOTristate(d.handle, "Dev1/port0/line0:7", true) == 0
        @test FK.calls[end].args == Any[d.handle, "Dev1/port0/line0:7", true]
        @test !any(c -> c.bare_pointer, FK.calls)
        N.clear!(pw)
        foreach(N.stop!, (ci, d)); foreach(N.clear!, (ci, p, d, di))
        @test isempty(FK.live)
    end

    @testset "thermocouple CJC source values" begin
        # DAQmx.jl sent DAQmx_Val_External for :ConstVal and 10232, no NI value, for :Chan.
        FK.reset!()
        t = N.AITask()
        for (sym, code) in ((:BuiltIn, N.DAQmx_Val_BuiltIn), (:ConstVal, N.DAQmx_Val_ConstVal), (:Chan, N.DAQmx_Val_Chan))
            N.add_ai_thermocouple!(t, "Dev1/ai0"; cjc_source = sym, cjc_channel = sym === :Chan ? "Dev1/ai1" : "")
            @test task_calls(t)[end][2][7] == code
        end
        @test task_calls(t)[end][2][9] == "Dev1/ai1"
        N.clear!(t)
    end

    @testset "sensor channels send NI's codes; the excitation source includes none" begin
        FK.reset!()
        t = N.AITask()
        N.add_ai_rtd!(t, "Dev1/ai0")
        @test task_calls(t)[end] == (:DAQmxCreateAIRTDChan,
            Any["Dev1/ai0", "", 0.0, 100.0, Int32(N.DAQmx_Val_DegC), Int32(N.DAQmx_Val_Pt3851), Int32(N.DAQmx_Val_4Wire),
                Int32(N.DAQmx_Val_Internal), 0.001, 100.0])
        N.add_ai_resistance!(t, "Dev1/ai1"; resistance_config = N.ThreeWire, current_excit_source = N.ExcitationNone)
        @test task_calls(t)[end] == (:DAQmxCreateAIResistanceChan,
            Any["Dev1/ai1", "", 0.0, 1000.0, Int32(N.DAQmx_Val_Ohms), Int32(N.DAQmx_Val_3Wire), Int32(10230), 0.001, C_NULL])
        N.add_ai_accel!(t, "Dev1/ai2"; current_excit_source = N.ExcitationExternal, sensitivity_units = :VoltsPerG)
        @test task_calls(t)[end] == (:DAQmxCreateAIAccelChan,
            Any["Dev1/ai2", "", Int32(N.DAQmx_Val_Diff), -5.0, 5.0, Int32(N.DAQmx_Val_g), 100.0,
                Int32(N.DAQmx_Val_VoltsPerG), Int32(N.DAQmx_Val_External), 0.002, C_NULL])
        N.add_ai_rtd!(t, "Dev1/ai3"; current_excit_source = N.ExcitationDefault)
        @test task_calls(t)[end][2][8] == Int32(-1)
        @test Int.(instances(N.ExcitationSource)) == (10200, 10167, 10230, -1)
        N.clear!(t)
        # Names that were never used, gone.
        @test !isdefined(N, :SampleTimingType) && !isdefined(N, :TriggerType) && !isdefined(N, :TriggerDigitalEdge)
        @test !isdefined(MC.HardwareImplementations.NIDAQcard, :taskfunctions)
    end
end

end # module NIDAQmxTests
