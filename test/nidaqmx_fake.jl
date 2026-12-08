# A recording stand-in for the NI-DAQmx driver library under MicroscopeControl.NIDAQmx.
#
# The seam is the generated raw wrappers (`src/hardware_implementations/nidaq/nidaqmx/libnidaqmx.jl`): plain Julia
# functions with untyped arguments, each one `@ccall` into NI's library. Defining a method with the same arity into
# `MicroscopeControl.NIDAQmx` replaces a wrapper, so the Julia layer (`AITask`, `add_ci_count_edges!`, `read`, ...)
# and the `NIdaq` driver above it run unmodified against this recorder. Nothing in `src/` changes for the test.
#
# The recorder is stricter than a plain call log in one way that matters: each replaced wrapper converts every
# argument to the C type the header declares, exactly as `ccall` would (`Base.cconvert`, then
# `Base.unsafe_convert`), with the declared types read from the generated file itself. An argument `ccall` could not
# convert fails here as it would there, and an argument passed as a bare pointer (`Ptr`, other than `C_NULL` and a
# task handle) is recorded as such, so a test can require that none reaches the library.
#
# What this seam does NOT cover:
#
#   * The library itself: nothing here loads NI's driver, so whether `libnidaqmx.so`/`nicaiu.dll` is found, whether
#     a symbol exists in the installed version, and what the hardware does are untested. (One child-process test in
#     `nidaqmx.jl` does load a stub C library under the real name, to check that loading MicroscopeControl opens no
#     library and that a wrapper reaches one; it is not NI's.)
#   * How NI answers: the answers below (channel lists, ranges, buffer sizes, samples read, error codes and
#     messages) are this file's, written to NI's documented conventions, not read from a device.
#   * The replacements are global and permanent for the process, and replace only the wrappers listed in
#     `WRAPPED`. A call to any other raw wrapper still goes to `@ccall` and fails for want of the library. The file
#     must be included at top level into `Main` (like `tcube_fake_sdk.jl`), and before
#     `lightsource_modulation.jl`, which permanently replaces `NIdaq`'s discovery and task seams above this one.
#   * Finalizers: a `DAQTask` that is not cleared calls `DAQmxClearTask` when it is collected, at no predictable
#     point; tests read the log for one task handle at a time.
#   * Julia prints a "Method definition ... overwritten" warning per wrapper as this file is included.

"""
    FakeNIDAQmx

Recorder standing in for NI's NI-DAQmx library: every replaced call with its arguments, the tasks and channels it
has made, the answers it gives, and the failures it has been told to report.
"""
module FakeNIDAQmx

using MicroscopeControl
const N = MicroscopeControl.NIDAQmx

# ---- the declared C types of every generated wrapper, read from the generated file ----

"Wrapper name => (declared return type, declared argument types, whether each argument is a task handle)."
const SIGNATURES = Dict{Symbol,Tuple{Any,Vector{Any},Vector{Bool}}}()

function read_signatures!()
    file = joinpath(pkgdir(MicroscopeControl), "src", "hardware_implementations", "nidaq", "nidaqmx", "libnidaqmx.jl")
    walk(ex) = nothing
    function walk(ex::Expr)
        if ex.head === :macrocall && ex.args[1] === Symbol("@ccall")
            call = ex.args[end]
            c = call.args[1]
            name = c.args[1].args[2].value
            fixed = filter(a -> !(a isa Expr && a.head === :parameters), c.args[2:end])
            types = Any[Core.eval(N, a.args[2]) for a in fixed]
            handles = Bool[a.args[2] === :TaskHandle for a in fixed]
            SIGNATURES[name] = (Core.eval(N, call.args[2]), types, handles)
        else
            foreach(walk, ex.args)
        end
    end
    walk(Meta.parseall(read(file, String)))
    return SIGNATURES
end

# ---- what was called ----

"""
One replaced call: the wrapper; its arguments, as passed except that a task-handle argument is logged as the handle
NI would get; whether a bare pointer was passed where the C side takes a pointer; and whether every task-handle
argument was the `DAQTask` itself (which `ccall` keeps alive for the call) rather than its bare handle.
"""
struct Call
    name::Symbol
    args::Vector{Any}
    bare_pointer::Bool
    task_passed::Bool
end

"Every replaced call, in order, since the last `reset!`."
const calls = Call[]

"The wrappers called, in order."
names_called() = [c.name for c in calls]

"The calls that passed `handle` as their first argument."
for_task(handle) = [c for c in calls if !isempty(c.args) && c.args[1] == handle]

"The calls to `name`."
calls_to(name::Symbol) = [c for c in calls if c.name === name]

# ---- state the stand-in keeps between calls ----

const next_handle = Ref{UInt}(0x1000)
"Task handles made and not cleared."
const live = Set{Ptr{Cvoid}}()
"Virtual channel names per task handle, in the order they were made."
const channels = Dict{Ptr{Cvoid},Vector{String}}()
"Calls that fail: wrapper => NI status to return (negative). Each entry is used once, then removed."
const fail_once = Dict{Symbol,Int32}()
"String answers of the string getters, keyed by wrapper and its leading string argument (a device), or by wrapper alone."
const strings = Dict{Any,String}()
"Range answers (min, max pairs) of the range getters, keyed by (wrapper, device)."
const ranges = Dict{Any,Vector{Float64}}()
"What the scalar readers answer."
const scalar = Dict{Symbol,Any}()
"Samples the array readers return per channel, interleaved by scan (one row per sample), FIFO per wrapper."
const samples = Dict{Symbol,Vector{Any}}()
"The input buffer size per channel `DAQmxGetBufInputBufSize` reports."
const input_buffer = Ref{UInt32}(4096)
"The extended error information `DAQmxGetExtendedErrorInfo` reports after a failure."
const extended = Ref{String}("")
"Whether a failure leaves extended error information (NI's driver does; `false` exercises the short-message fallback)."
const give_extended = Ref(true)

function reset!()
    empty!(calls)
    empty!(live)
    empty!(channels)
    empty!(terminals)
    empty!(collect_during)
    empty!(fail_once)
    empty!(strings)
    empty!(ranges)
    empty!(scalar)
    empty!(samples)
    input_buffer[] = 4096
    extended[] = ""
    give_extended[] = true
    strings[:DAQmxGetSysDevNames] = "Dev1, Dev2"
    return nothing
end

# Convert every argument to its declared C type as `ccall` would. Returns the arguments as NI would see the task
# handles (a task passed for a handle becomes its handle; everything else as passed, buffers being the same object
# NI writes into), whether a bare pointer was passed for a pointer, and whether every handle came as the task itself.
function convert_args(name::Symbol, args)
    haskey(SIGNATURES, name) || error("FakeNIDAQmx: no generated wrapper named $name")
    _, types, handles = SIGNATURES[name]
    length(args) == length(types) || throw(MethodError(getfield(N, name), Tuple(args)))
    bare = false
    task_passed = true
    seen = Any[]
    for (arg, T, ishandle) in zip(args, types, handles)
        converted = Base.cconvert(T, arg)
        c = GC.@preserve converted Base.unsafe_convert(T, converted)
        if ishandle
            arg isa N.DAQTask || (task_passed = false)
            push!(seen, c)
        else
            push!(seen, arg)
        end
        if T <: Ptr && !ishandle && arg isa Ptr && arg != C_NULL
            bare = true
        end
    end
    return seen, bare, task_passed
end

"Wrappers during which the stand-in runs the garbage collector, as a long NI call would let it run."
const collect_during = Set{Symbol}()

"The status a call returns: a failure set for it once, else 0."
function status!(name::Symbol)
    code = pop!(fail_once, name, Int32(0))
    code < 0 && (extended[] = give_extended[] ? "Fake NI-DAQmx: $name failed with status $code." : "")
    return Int32(code)
end

# Write `s` into a caller's buffer as NI does: called with C_NULL/0, answer the size needed (NUL included).
function answer_string(s::String, buf, bufsize)
    (buf === C_NULL || bufsize == 0) && return Int32(ncodeunits(s) + 1)
    bytes = codeunits(s)
    n = min(length(bytes), Int(bufsize) - 1)
    for i in 1:n
        buf[i] = bytes[i]
    end
    buf[n + 1] = 0x00
    return Int32(0)
end

function answer_array(values::Vector{Float64}, buf, bufsize)
    (buf === C_NULL || bufsize == 0) && return Int32(length(values))
    n = min(length(values), Int(bufsize))
    buf[1:n] .= values[1:n]
    return Int32(0)
end

new_channel!(handle, physical::String, assigned::String) =
    push!(get!(channels, handle, String[]), isempty(assigned) ? physical : assigned)

# ---- answers per wrapper (anything not here records and returns its status) ----

answer(::Val, args...) = nothing

function answer(::Val{:DAQmxCreateTask}, name, ref)
    next_handle[] += 1
    h = Ptr{Cvoid}(next_handle[])
    push!(live, h)
    channels[h] = String[]
    ref[] = h
    return nothing
end
answer(::Val{:DAQmxClearTask}, h) = (delete!(live, h); nothing)
answer(::Val{:DAQmxGetTaskNumChans}, h, ref) = (ref[] = length(get(channels, h, String[])); nothing)
answer(::Val{:DAQmxGetTaskChannels}, h, buf, size) = answer_string(join(get(channels, h, String[]), ", "), buf, size)

for f in (:DAQmxCreateAIVoltageChan, :DAQmxCreateAOVoltageChan, :DAQmxCreateDIChan, :DAQmxCreateDOChan,
          :DAQmxCreateCICountEdgesChan, :DAQmxCreateCIPulseWidthChan, :DAQmxCreateCOPulseChanFreq,
          :DAQmxCreateCOPulseChanTime, :DAQmxCreateCOPulseChanTicks, :DAQmxCreateAIThrmcplChan,
          :DAQmxCreateCIPeriodChan)
    @eval answer(::Val{$(QuoteNode(f))}, h, physical, assigned, rest...) = (new_channel!(h, physical, assigned); nothing)
end

for f in (:DAQmxGetSysDevNames,)
    @eval answer(::Val{$(QuoteNode(f))}, buf, size) = answer_string(get(strings, $(QuoteNode(f)), ""), buf, size)
end
for f in (:DAQmxGetDevAIPhysicalChans, :DAQmxGetDevAOPhysicalChans, :DAQmxGetDevDILines, :DAQmxGetDevDOLines,
          :DAQmxGetDevCIPhysicalChans, :DAQmxGetDevCOPhysicalChans, :DAQmxGetDevProductType)
    @eval answer(::Val{$(QuoteNode(f))}, device, buf, size) =
        answer_string(get(strings, ($(QuoteNode(f)), device), ""), buf, size)
end
for f in (:DAQmxGetDevAIVoltageRngs, :DAQmxGetDevAOVoltageRngs)
    @eval answer(::Val{$(QuoteNode(f))}, device, buf, size) =
        answer_array(get(ranges, ($(QuoteNode(f)), device), Float64[]), buf, size)
end

# Counter-input terminals: what a ...Term setter set, a ...Term getter reads back.
"Terminals set per (setter kind, task handle, channel)."
const terminals = Dict{Any,String}()
for (setter, getter, kind) in ((:DAQmxSetCICountEdgesTerm, :DAQmxGetCICountEdgesTerm, :count_edges),
                               (:DAQmxSetCIPulseWidthTerm, :DAQmxGetCIPulseWidthTerm, :pulse_width),
                               (:DAQmxSetCIPeriodTerm, :DAQmxGetCIPeriodTerm, :period))
    @eval answer(::Val{$(QuoteNode(setter))}, h, channel, term) =
        (terminals[($(QuoteNode(kind)), h, channel)] = term; nothing)
    @eval answer(::Val{$(QuoteNode(getter))}, h, channel, buf, size) =
        answer_string(get(terminals, ($(QuoteNode(kind)), h, channel), ""), buf, size)
end

answer(::Val{:DAQmxGetErrorString}, code, buf, size) = answer_string("Fake NI-DAQmx error $code.", buf, size)
answer(::Val{:DAQmxGetExtendedErrorInfo}, buf, size) = answer_string(extended[], buf, size)

answer(::Val{:DAQmxReadAnalogScalarF64}, h, timeout, ref, reserved) = (ref[] = get(scalar, :ai, 0.0); nothing)
answer(::Val{:DAQmxReadDigitalScalarU32}, h, timeout, ref, reserved) = (ref[] = get(scalar, :di, 0x0); nothing)
answer(::Val{:DAQmxReadCounterScalarU32}, h, timeout, ref, reserved) = (ref[] = get(scalar, :ci, 0x0); nothing)
answer(::Val{:DAQmxGetBufInputBufSize}, h, ref) = (ref[] = input_buffer[]; nothing)
answer(::Val{:DAQmxIsTaskDone}, h, ref) = (ref[] = get(scalar, :done, 0x0); nothing)
answer(::Val{:DAQmxGetReadAvailSampPerChan}, h, ref) = (ref[] = get(scalar, :available, 0x0); nothing)
answer(::Val{:DAQmxGetWriteTotalSampPerChanGenerated}, h, ref) = (ref[] = get(scalar, :generated, 0x0); nothing)

# Array readers: the next queued block (rows are samples, columns channels), written in the layout asked for.
function read_block!(name, h, nsamps, buf, bufsize, nread; fill_mode = nothing)
    queue = get(samples, name, Any[])
    block = isempty(queue) ? zeros(0, max(1, length(get(channels, h, String[])))) : popfirst!(queue)
    block = block isa AbstractVector ? reshape(block, :, 1) : block
    n, nchan = size(block)
    room = Int(bufsize) ÷ nchan
    n <= room || return Int32(-200229)   # NI: the read array is too small for the data
    if fill_mode === nothing || fill_mode == 1   # by scan: one sample's channels together
        buf[1:(n * nchan)] .= vec(permutedims(block))
    else                                         # by channel: one block of `room` samples per channel
        for c in 1:nchan
            buf[((c - 1) * room + 1):((c - 1) * room + n)] .= block[:, c]
        end
    end
    nread[] = n
    return nothing
end
for f in (:DAQmxReadAnalogF64, :DAQmxReadDigitalU32, :DAQmxReadBinaryI16)
    @eval answer(::Val{$(QuoteNode(f))}, h, nsamps, timeout, fill, buf, size, nread, reserved) =
        read_block!($(QuoteNode(f)), h, nsamps, buf, size, nread; fill_mode = fill)
end
for f in (:DAQmxReadCounterU32, :DAQmxReadCounterF64)
    @eval answer(::Val{$(QuoteNode(f))}, h, nsamps, timeout, buf, size, nread, reserved) =
        read_block!($(QuoteNode(f)), h, nsamps, buf, size, nread)
end
for f in (:DAQmxWriteAnalogF64, :DAQmxWriteDigitalU8, :DAQmxWriteDigitalU32)
    @eval answer(::Val{$(QuoteNode(f))}, h, nsamps, autostart, timeout, layout, buf, written, reserved) =
        (written[] = nsamps; nothing)
end

"Run a replaced wrapper: convert, log, answer, return its status."
function call!(name::Symbol, args...)
    seen, bare, task_passed = convert_args(name, args)
    push!(calls, Call(name, seen, bare, task_passed))
    if name in collect_during
        # A finalizer that clears a task NI is still using shows here as a handle that is no longer live.
        GC.gc(true); GC.gc(true)
        h = seen[1]
        h in live || return Int32(-200088)   # NI: the task handle is not valid
    end
    code = status!(name)
    code < 0 && return code
    a = answer(Val(name), seen...)
    return a isa Integer ? Int32(a) : code
end

"The wrappers this stand-in replaces."
const WRAPPED = [
    :DAQmxCreateTask, :DAQmxClearTask, :DAQmxStartTask, :DAQmxStopTask, :DAQmxWaitUntilTaskDone,
    :DAQmxIsTaskDone, :DAQmxGetTaskNumChans, :DAQmxGetTaskChannels,
    :DAQmxCreateAIVoltageChan, :DAQmxCreateAOVoltageChan, :DAQmxCreateDIChan, :DAQmxCreateDOChan,
    :DAQmxCreateCICountEdgesChan, :DAQmxCreateCIPulseWidthChan,
    :DAQmxCreateCOPulseChanFreq, :DAQmxCreateCOPulseChanTime, :DAQmxCreateCOPulseChanTicks,
    :DAQmxCreateAIThrmcplChan, :DAQmxCreateCIPeriodChan, :DAQmxSetCICountEdgesTerm, :DAQmxSetCIPulseWidthTerm,
    :DAQmxSetCIPeriodTerm, :DAQmxGetCICountEdgesTerm, :DAQmxGetCIPulseWidthTerm, :DAQmxGetCIPeriodTerm,
    :DAQmxSetDOTristate, :DAQmxResetDevice, :DAQmxSetCOPulseTerm,
    :DAQmxGetReadAvailSampPerChan, :DAQmxGetWriteTotalSampPerChanGenerated,
    :DAQmxCfgSampClkTiming, :DAQmxCfgImplicitTiming, :DAQmxCfgDigEdgeStartTrig,
    :DAQmxGetBufInputBufSize,
    :DAQmxReadAnalogScalarF64, :DAQmxReadDigitalScalarU32, :DAQmxReadCounterScalarU32,
    :DAQmxReadAnalogF64, :DAQmxReadDigitalU32, :DAQmxReadBinaryI16, :DAQmxReadCounterU32, :DAQmxReadCounterF64,
    :DAQmxWriteAnalogScalarF64, :DAQmxWriteDigitalScalarU32,
    :DAQmxWriteAnalogF64, :DAQmxWriteDigitalU8, :DAQmxWriteDigitalU32,
    :DAQmxGetSysDevNames, :DAQmxGetDevAIPhysicalChans, :DAQmxGetDevAOPhysicalChans, :DAQmxGetDevDILines,
    :DAQmxGetDevDOLines, :DAQmxGetDevCIPhysicalChans, :DAQmxGetDevCOPhysicalChans, :DAQmxGetDevProductType,
    :DAQmxGetDevAIVoltageRngs, :DAQmxGetDevAOVoltageRngs,
    :DAQmxGetErrorString, :DAQmxGetExtendedErrorInfo,
]

end # module FakeNIDAQmx

FakeNIDAQmx.read_signatures!()
FakeNIDAQmx.reset!()

# Replace each listed wrapper with a method of the same arity that runs the recorder.
for name in FakeNIDAQmx.WRAPPED
    arity = length(FakeNIDAQmx.SIGNATURES[name][2])
    params = [Symbol(:a, i) for i in 1:arity]
    @eval MicroscopeControl.NIDAQmx $name($(params...)) = Main.FakeNIDAQmx.call!($(QuoteNode(name)), $(params...))
end
