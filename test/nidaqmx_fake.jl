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
#   * The replacements are global and permanent for the process. The wrappers listed in `WRAPPED` answer; every other
#     generated wrapper is replaced by a stub that records the call in `unexpected` and throws, so no test reaches
#     NI's library. The file must be included at top level into `Main` (like `tcube_fake_sdk.jl`), and before
#     `lightsource_modulation.jl`, which permanently replaces `NIdaq`'s discovery and task seams above this one.
#   * Finalizers: a `DAQTask` that is not cleared calls `DAQmxClearTask` when it is collected, at no predictable
#     point. `reset!` collects first, and a clear of a handle that is not live (a task from before the last `reset!`)
#     goes to `stale_clears`, not `calls`.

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
"The wrappers of NI's variadic functions (their `@ccall` has a `;` part): the arguments above are the fixed ones."
const VARIADIC = Set{Symbol}()

function read_signatures!()
    file = joinpath(pkgdir(MicroscopeControl), "src", "hardware_implementations", "nidaq", "nidaqmx", "libnidaqmx.jl")
    walk(ex) = nothing
    function walk(ex::Expr)
        if ex.head === :macrocall && ex.args[1] === Symbol("@ccall")
            call = ex.args[end]
            c = call.args[1]
            name = c.args[1].args[2].value
            fixed = filter(a -> !(a isa Expr && a.head === :parameters), c.args[2:end])
            length(fixed) < length(c.args) - 1 && push!(VARIADIC, name)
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

"Calls to a wrapper the stand-in does not answer, which would have reached NI's library. Never reset: `runtests.jl`
requires it empty at the end, which catches a call whose error a layer caught."
const unexpected = Symbol[]
function unexpected!(name::Symbol)
    push!(unexpected, name)
    error("FakeNIDAQmx: the test called $name, which the stand-in does not answer; without it the call would reach NI's library")
end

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
"Calls that do their work and then fail: wrapper => NI status returned after the answer, so a read or write reports the samples it moved together with the error. Each entry is used once."
const fail_after = Dict{Symbol,Int32}()
"Timing per task handle, as the timing calls set it: (timing type, sample mode, samples per channel). A task with none is on demand."
const timing = Dict{Ptr{Cvoid},Tuple{Int32,Int32,UInt64}}()
"The channels a read covers, per task handle, where `DAQmxSetReadChannelsToRead` selected some."
const read_channels = Dict{Ptr{Cvoid},Vector{String}}()
"Task handles started and not stopped."
const started = Set{Ptr{Cvoid}}()
"Samples per channel written to each task handle by array writes."
const written = Dict{Ptr{Cvoid},Int}()
"The most samples per channel one array write moves (fewer than asked models a write NI cut short)."
const write_limit = Ref{Int}(typemax(Int))
"Samples per channel a started finite task has still to give, per task handle: set by the start, spent by array reads."
const remaining = Dict{Ptr{Cvoid},Int}()
"Task handles whose `DAQmx_Read_ReadAllAvailSamp` is set."
const read_all_available = Set{Ptr{Cvoid}}()

"Handles of tasks an earlier test left behind, cleared by their finalizers after `reset!`: kept out of `calls`."
const stale_clears = Ptr{Cvoid}[]

function reset!()
    # Collect what earlier tests left, so those tasks' finalizers run now rather than inside a later test's calls.
    GC.gc(true); GC.gc(true)
    empty!(stale_clears)
    empty!(calls)
    empty!(live)
    empty!(channels)
    empty!(physical)
    empty!(grouping)
    empty!(terminals)
    empty!(collect_during)
    empty!(before)
    empty!(fail_after)
    empty!(timing)
    empty!(read_channels)
    empty!(started)
    empty!(written)
    write_limit[] = typemax(Int)
    empty!(remaining)
    empty!(read_all_available)
    empty!(fail_once)
    empty!(strings)
    empty!(ranges)
    empty!(grows)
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

"Wrapper name => a function the stand-in runs, once, before it answers that wrapper's next call (to pause a task or set a failure)."
const before = Dict{Symbol,Function}()

"Wrappers during which the stand-in runs the garbage collector, as a long NI call would let it run."
const collect_during = Set{Symbol}()

"The status a call returns: a failure set for it once, else 0."
function status!(name::Symbol)
    code = pop!(fail_once, name, Int32(0))
    code < 0 && (extended[] = give_extended[] ? "Fake NI-DAQmx: $name failed with status $code." : "")
    return Int32(code)
end

# Write `s` into a caller's buffer as NI does: called with C_NULL/0, answer the size needed (NUL included); given a
# buffer too small, fill it with what fits and answer NI's warning that the string was truncated.
function answer_string(s::String, buf, bufsize)
    (buf === C_NULL || bufsize == 0) && return Int32(ncodeunits(s) + 1)
    length(buf) >= bufsize || error("FakeNIDAQmx: a string getter was told its buffer holds $bufsize bytes; it holds $(length(buf))")
    bytes = codeunits(s)
    n = min(length(bytes), Int(bufsize) - 1)
    for i in 1:n
        buf[i] = bytes[i]
    end
    buf[n + 1] = 0x00
    return length(bytes) + 1 > bufsize ? Int32(N.DAQmxWarningCAPIStringTruncatedToFitBuffer) : Int32(0)
end

# An array getter: called with C_NULL/0, the element count; given a buffer too small, an error. (Which "too small" error
# NI answers an array getter with is not recorded; the layer asks again on either of NI's two.)
function answer_array(values::Vector{Float64}, buf, bufsize)
    (buf === C_NULL || bufsize == 0) && return Int32(length(values))
    length(buf) >= bufsize || error("FakeNIDAQmx: an array getter was told its buffer holds $bufsize values; it holds $(length(buf))")
    length(values) <= bufsize || return Int32(N.DAQmxErrorReadBufferTooSmall)
    buf[1:length(values)] .= values
    return Int32(0)
end

"Values that grow between a size query and its fill: after each size query of a key of `strings` or `ranges`, the key takes the next value queued here."
const grows = Dict{Any,Vector{Any}}()
function stored_answer(store, key, buf, size)
    a = (store === strings ? answer_string : answer_array)(get(store, key, store === strings ? "" : Float64[]), buf, size)
    if buf === C_NULL && !isempty(get(grows, key, Any[]))
        store[key] = popfirst!(grows[key])
    end
    return a
end

"The physical channel string behind each virtual channel, per (task handle, virtual name)."
const physical = Dict{Tuple{Ptr{Cvoid},String},String}()
"The line grouping each digital channel was made with, per (task handle, virtual name)."
const grouping = Dict{Tuple{Ptr{Cvoid},String},Int32}()

# The stand-in's own reading of NI's channel lists, kept apart from the layer's so a test of the layer's expansion
# checks something: a comma list, each entry one name or a range `prefixN:M` (either direction).
function expand_list(list::AbstractString)
    out = String[]
    for entry in strip.(split(list, ','))
        isempty(entry) && continue
        m = match(r"^(.*\D)(\d+):(\d+)$", entry)
        if m === nothing
            push!(out, String(entry))
        else
            a, b = parse(Int, m.captures[2]), parse(Int, m.captures[3])
            append!(out, [string(m.captures[1], k) for k in a:(a <= b ? 1 : -1):b])
        end
    end
    return out
end

# NI's answer to a task's channel list: consecutive names that differ only in a trailing number are compressed into a
# range (`gate0, gate1` -> `gate0:1`), as NI's flatten does, so every test reads the list through the layer's expansion.
function flatten(names::Vector{String})
    split_number(name) = (m = match(r"^(.*\D)?(\d+)$", name); m === nothing ? nothing : (something(m.captures[1], ""), m.captures[2]))
    out = String[]
    i = 1
    while i <= length(names)
        head = split_number(names[i])
        j = i
        while head !== nothing && j < length(names)
            following = split_number(names[j + 1])
            (following !== nothing && following[1] == head[1] &&
             parse(Int, following[2]) == parse(Int, head[2]) + (j + 1 - i)) || break
            j += 1
        end
        push!(out, j == i ? names[i] : string(names[i], ":", split_number(names[j])[2]))
        i = j + 1
    end
    return join(out, ", ")
end

# The virtual channels one create call makes, named as NI names them (the rule nidaqmx-python's channel collections
# follow when the driver cannot say): one channel per member of the physical list, named after it, or `name0`,
# `name1`, ... when one name is assigned to several; a digital channel for all lines covers the whole list, named the
# assigned name, or its physical name for one line, or the first line followed by `...` for several.
function new_channels!(handle, phys::String, assigned::String; one_channel::Bool = false)
    members = expand_list(phys)
    made = if one_channel
        [(!isempty(assigned) ? assigned : length(members) == 1 ? phys : members[1] * "...") => phys]
    elseif isempty(assigned)
        [m => m for m in members]
    elseif length(members) == 1
        [assigned => phys]
    else
        [string(assigned, k - 1) => m for (k, m) in enumerate(members)]
    end
    for (name, p) in made
        push!(get!(channels, handle, String[]), name)
        physical[(handle, name)] = p
    end
    return first.(made)
end
new_channel!(handle, phys::String, assigned::String) = new_channels!(handle, phys, assigned)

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
answer(::Val{:DAQmxClearTask}, h) = (delete!(live, h); delete!(started, h); delete!(remaining, h); nothing)
# Starting a finite task starts one acquisition of its samples per channel; a read past them is refused (`read_block!`).
function answer(::Val{:DAQmxStartTask}, h)
    push!(started, h)
    haskey(timing, h) && timing[h][2] == N.DAQmx_Val_FiniteSamps && (remaining[h] = Int(timing[h][3]))
    return nothing
end
answer(::Val{:DAQmxStopTask}, h) = (delete!(started, h); delete!(remaining, h); nothing)
answer(::Val{:DAQmxGetTaskNumChans}, h, ref) = (ref[] = length(get(channels, h, String[])); nothing)

# Timing: what the timing calls set, and what the timing getters answer from it.
answer(::Val{:DAQmxCfgSampClkTiming}, h, source, rate, edge, mode, n) =
    (timing[h] = (Int32(N.DAQmx_Val_SampClk), Int32(mode), UInt64(n)); nothing)
answer(::Val{:DAQmxCfgImplicitTiming}, h, mode, n) = (timing[h] = (Int32(N.DAQmx_Val_Implicit), Int32(mode), UInt64(n)); nothing)
answer(::Val{:DAQmxGetSampTimingType}, h, ref) = (ref[] = haskey(timing, h) ? timing[h][1] : N.DAQmx_Val_OnDemand; nothing)
answer(::Val{:DAQmxGetSampQuantSampMode}, h, ref) = (ref[] = haskey(timing, h) ? timing[h][2] : N.DAQmx_Val_FiniteSamps; nothing)
answer(::Val{:DAQmxGetSampQuantSampPerChan}, h, ref) = (ref[] = haskey(timing, h) ? timing[h][3] : 1000; nothing)

# The channels a read covers: those selected, else the task's.
read_channel_count(h) = length(get(read_channels, h, get(channels, h, String[])))
answer(::Val{:DAQmxSetReadChannelsToRead}, h, list) = (read_channels[h] = String.(strip.(split(list, ","))); nothing)
answer(::Val{:DAQmxGetReadNumChans}, h, ref) = (ref[] = read_channel_count(h); nothing)
answer(::Val{:DAQmxGetTaskChannels}, h, buf, size) = answer_string(flatten(get(channels, h, String[])), buf, size)

for f in (:DAQmxCreateDIChan, :DAQmxCreateDOChan)
    @eval function answer(::Val{$(QuoteNode(f))}, h, phys, assigned, lines)
        for name in new_channels!(h, phys, assigned; one_channel = lines == N.DAQmx_Val_ChanForAllLines)
            grouping[(h, name)] = Int32(lines)
        end
        return nothing
    end
end
answer(::Val{:DAQmxGetPhysicalChanName}, h, channel, buf, size) =
    haskey(physical, (h, channel)) ? answer_string(physical[(h, channel)], buf, size) : Int32(-200486)  # NI: no such channel
for f in (:DAQmxCreateAIVoltageChan, :DAQmxCreateAOVoltageChan,
          :DAQmxCreateCICountEdgesChan, :DAQmxCreateCIPulseWidthChan, :DAQmxCreateCOPulseChanFreq,
          :DAQmxCreateCOPulseChanTime, :DAQmxCreateCOPulseChanTicks, :DAQmxCreateAIThrmcplChan,
          :DAQmxCreateCIPeriodChan, :DAQmxCreateAIRTDChan, :DAQmxCreateAIResistanceChan, :DAQmxCreateAIAccelChan)
    @eval answer(::Val{$(QuoteNode(f))}, h, physical, assigned, rest...) = (new_channel!(h, physical, assigned); nothing)
end

for f in (:DAQmxGetSysDevNames,)
    @eval answer(::Val{$(QuoteNode(f))}, buf, size) = stored_answer(strings, $(QuoteNode(f)), buf, size)
end
for f in (:DAQmxGetDevAIPhysicalChans, :DAQmxGetDevAOPhysicalChans, :DAQmxGetDevDILines, :DAQmxGetDevDOLines,
          :DAQmxGetDevCIPhysicalChans, :DAQmxGetDevCOPhysicalChans, :DAQmxGetDevProductType)
    @eval answer(::Val{$(QuoteNode(f))}, device, buf, size) =
        stored_answer(strings, ($(QuoteNode(f)), device), buf, size)
end
for f in (:DAQmxGetDevAIVoltageRngs, :DAQmxGetDevAOVoltageRngs)
    @eval answer(::Val{$(QuoteNode(f))}, device, buf, size) =
        stored_answer(ranges, ($(QuoteNode(f)), device), buf, size)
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
answer(::Val{:DAQmxGetReadAvailSampPerChan}, h, ref) = (ref[] = get(scalar, :available, 0x0); nothing)
answer(::Val{:DAQmxSetReadReadAllAvailSamp}, h, on) = ((on != 0 ? push! : delete!)(read_all_available, h); nothing)
answer(::Val{:DAQmxGetReadReadAllAvailSamp}, h, ref) = (ref[] = h in read_all_available; nothing)
# A started finite task has generated all it was written, and is done; a continuous one is never done.
answer(::Val{:DAQmxGetWriteTotalSampPerChanGenerated}, h, ref) = (ref[] = h in started ? get(written, h, 0) : 0; nothing)
answer(::Val{:DAQmxIsTaskDone}, h, ref) =
    (ref[] = (h in started && get(timing, h, (0, Int32(N.DAQmx_Val_FiniteSamps), 0))[2] == N.DAQmx_Val_FiniteSamps); nothing)

# Array readers: the next queued block, rows the samples and columns the channels the read covers, written as NI
# writes it: the first rows x channels elements, scan by scan, or channel by channel with each channel's samples
# together (spaced by the samples read). The rest of the array holds `unwritten`, which no correct read returns.
unwritten(::Type{T}) where {T<:AbstractFloat} = T(-999)
unwritten(::Type{T}) where {T<:Integer} = typemax(T)
function read_block!(name, h, nsamps, buf, bufsize, nread; fill_mode = nothing)
    length(buf) >= bufsize || error("FakeNIDAQmx: $name was told its array holds $bufsize samples; it holds $(length(buf))")
    nchan = read_channel_count(h)
    queue = get(samples, name, Any[])
    block = isempty(queue) ? zeros(eltype(buf), 0, nchan) : popfirst!(queue)
    block = block isa AbstractVector ? reshape(block, :, 1) : block
    n = size(block, 1)
    size(block, 2) == nchan ||
        error("FakeNIDAQmx: the block queued for $name has $(size(block, 2)) channels; the read covers $nchan")
    nsamps == -1 || n <= nsamps || error("FakeNIDAQmx: the block queued for $name has $n samples; $nsamps were asked for")
    # A started finite acquisition holds its samples per channel and no more: NI refuses a read past its end.
    haskey(remaining, h) && (nsamps == -1 ? n : nsamps) > remaining[h] &&
        return Int32(N.DAQmxErrorSamplesWillNeverBeAvailable)
    bufsize >= (nsamps == -1 ? n : nsamps) * nchan || return Int32(-200229)   # NI: the array is too small
    fill!(buf, unwritten(eltype(buf)))
    by_scan = fill_mode === nothing || fill_mode == N.DAQmx_Val_GroupByScanNumber
    buf[1:(n * nchan)] .= by_scan ? vec(permutedims(block)) : vec(block)
    nread[] = n
    haskey(remaining, h) && (remaining[h] -= n)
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
# Array writers: NI reads samples x channels elements from the array, so a shorter one is a layer bug.
function write_block!(name, h, nsamps, autostart, buf, nwritten)
    need = Int(nsamps) * length(get(channels, h, String[]))
    length(buf) >= need || error("FakeNIDAQmx: $name would read $need samples from an array of $(length(buf))")
    n = min(Int(nsamps), write_limit[])
    written[h] = get(written, h, 0) + n
    nwritten[] = n
    autostart != 0 && push!(started, h)
    return nothing
end
for f in (:DAQmxWriteAnalogF64, :DAQmxWriteDigitalU8, :DAQmxWriteDigitalU32)
    @eval answer(::Val{$(QuoteNode(f))}, h, nsamps, autostart, timeout, layout, buf, nwritten, reserved) =
        write_block!($(QuoteNode(f)), h, nsamps, autostart, buf, nwritten)
end

failed!(name, code) = (extended[] = give_extended[] ? "Fake NI-DAQmx: $name failed with status $code." : ""; code)

"Run a replaced wrapper: convert, log, answer, return its status."
function call!(name::Symbol, args...)
    seen, bare, task_passed = convert_args(name, args)
    hook = pop!(before, name, nothing)
    hook === nothing || hook()
    if name === :DAQmxClearTask && !(seen[1] in live)
        # A task from before the last reset! (its finalizer, as a rule): not this test's call.
        push!(stale_clears, seen[1])
        return Int32(0)
    end
    push!(calls, Call(name, seen, bare, task_passed))
    if name in collect_during
        # A finalizer that clears a task NI is still using shows here as a handle that is no longer live.
        GC.gc(true); GC.gc(true)
        h = seen[1]
        h in live || return failed!(name, Int32(-200088))   # NI: the task handle is not valid
    end
    code = status!(name)
    code < 0 && return code
    a = answer(Val(name), seen...)
    after = pop!(fail_after, name, Int32(0))
    after < 0 && return failed!(name, after)
    a isa Integer && a < 0 && return failed!(name, Int32(a))
    return a isa Integer ? Int32(a) : code
end

"The wrappers this stand-in replaces."
const WRAPPED = [
    :DAQmxCreateTask, :DAQmxClearTask, :DAQmxStartTask, :DAQmxStopTask, :DAQmxWaitUntilTaskDone,
    :DAQmxIsTaskDone, :DAQmxGetTaskNumChans, :DAQmxGetTaskChannels,
    :DAQmxCreateAIVoltageChan, :DAQmxCreateAOVoltageChan, :DAQmxCreateDIChan, :DAQmxCreateDOChan,
    :DAQmxCreateCICountEdgesChan, :DAQmxCreateCIPulseWidthChan,
    :DAQmxCreateCOPulseChanFreq, :DAQmxCreateCOPulseChanTime, :DAQmxCreateCOPulseChanTicks,
    :DAQmxCreateAIRTDChan, :DAQmxCreateAIResistanceChan, :DAQmxCreateAIAccelChan,
    :DAQmxCreateAIThrmcplChan, :DAQmxCreateCIPeriodChan, :DAQmxSetCICountEdgesTerm, :DAQmxSetCIPulseWidthTerm,
    :DAQmxSetCIPeriodTerm, :DAQmxGetCICountEdgesTerm, :DAQmxGetCIPulseWidthTerm, :DAQmxGetCIPeriodTerm,
    :DAQmxSetDOTristate, :DAQmxResetDevice, :DAQmxSetCOPulseTerm,
    :DAQmxGetReadAvailSampPerChan, :DAQmxGetWriteTotalSampPerChanGenerated,
    :DAQmxSetReadReadAllAvailSamp, :DAQmxGetReadReadAllAvailSamp,
    :DAQmxCfgSampClkTiming, :DAQmxCfgImplicitTiming, :DAQmxCfgDigEdgeStartTrig,
    :DAQmxGetSampTimingType, :DAQmxGetSampQuantSampMode, :DAQmxGetSampQuantSampPerChan,
    :DAQmxSetReadChannelsToRead, :DAQmxGetReadNumChans, :DAQmxGetPhysicalChanName,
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

# Replace each listed wrapper with a method of the same arity that runs the recorder, and every other wrapper with one
# that records the call as unexpected and throws: no test reaches NI's library, and one that tries fails. The
# thousands of "Method definition ... overwritten" warnings this prints under `--warn-overwrite=yes` are dropped.
redirect_stderr(devnull) do
    for (name, (_, types, _)) in FakeNIDAQmx.SIGNATURES
        params = [Symbol(:a, i) for i in 1:length(types)]
        if name in FakeNIDAQmx.WRAPPED
            name in FakeNIDAQmx.VARIADIC && error("FakeNIDAQmx: a variadic wrapper ($name) cannot be answered")
            @eval MicroscopeControl.NIDAQmx $name($(params...)) = Main.FakeNIDAQmx.call!($(QuoteNode(name)), $(params...))
        else
            rest = name in FakeNIDAQmx.VARIADIC ? [:(rest...)] : Symbol[]
            @eval MicroscopeControl.NIDAQmx $name($(params...), $(rest...)) = Main.FakeNIDAQmx.unexpected!($(QuoteNode(name)))
        end
    end
end
