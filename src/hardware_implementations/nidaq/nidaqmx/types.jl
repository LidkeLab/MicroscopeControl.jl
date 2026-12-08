# Task types, channel descriptors and the enumerations the Julia layer takes.

"""
    TaskKind

Abstract supertype of the task-kind parameter of [`DAQTask`](@ref).
"""
abstract type TaskKind end

struct AnalogInputKind <: TaskKind end
struct AnalogOutputKind <: TaskKind end
struct DigitalInputKind <: TaskKind end
struct DigitalOutputKind <: TaskKind end
struct CounterInputKind <: TaskKind end
struct CounterOutputKind <: TaskKind end

"""
    DAQTask{K<:TaskKind}

An NI-DAQmx task. `K` says what the task does, so channel and I/O functions dispatch on it; the aliases are
`AITask`, `AOTask`, `DITask`, `DOTask`, `CITask` and `COTask`.

Fields: `handle`, NI's task handle (`C_NULL` once cleared), and `name`.

[`clear!`](@ref) releases the task in NI-DAQmx. A task not cleared is cleared by its finalizer when it is garbage
collected; a finalizer's failure is not reported.

A task can be passed to a raw wrapper wherever NI takes a `TaskHandle` (`DAQmxStartTask(task)`): `ccall` converts it
to its handle and keeps the task alive for the call, so its finalizer cannot clear the handle while NI is using it.
Every call in the Julia layer passes the task this way. A caller that passes `task.handle` instead must keep `task`
alive itself (`GC.@preserve task DAQmxStartTask(task.handle)`).
"""
mutable struct DAQTask{K<:TaskKind}
    handle::TaskHandle
    name::String

    function DAQTask{K}(handle::TaskHandle, name::AbstractString = "") where {K<:TaskKind}
        task = new{K}(handle, String(name))
        finalizer(task) do t
            if t.handle != C_NULL
                DAQmxClearTask(t)
                t.handle = C_NULL
            end
        end
        return task
    end
end

# A task where NI takes a TaskHandle: `ccall` keeps the result of `cconvert` (the task) alive for the call and passes
# what `unsafe_convert` makes of it (the handle).
Base.cconvert(::Type{TaskHandle}, task::DAQTask) = task
Base.unsafe_convert(::Type{TaskHandle}, task::DAQTask) = task.handle

const AITask = DAQTask{AnalogInputKind}
const AOTask = DAQTask{AnalogOutputKind}
const DITask = DAQTask{DigitalInputKind}
const DOTask = DAQTask{DigitalOutputKind}
const CITask = DAQTask{CounterInputKind}
const COTask = DAQTask{CounterOutputKind}

const _KIND_NAMES = Dict{Type,String}(
    AnalogInputKind => "AnalogInput", AnalogOutputKind => "AnalogOutput",
    DigitalInputKind => "DigitalInput", DigitalOutputKind => "DigitalOutput",
    CounterInputKind => "CounterInput", CounterOutputKind => "CounterOutput",
)

function Base.show(io::IO, task::DAQTask{K}) where {K}
    print(io, "DAQTask{", get(_KIND_NAMES, K, string(K)), "}")
    isempty(task.name) || print(io, " \"", task.name, "\"")
    task.handle == C_NULL && print(io, " (cleared)")
end

"""
    create_task(name::AbstractString = "") -> TaskHandle

Create an NI-DAQmx task (`DAQmxCreateTask`) and return its handle. An empty name lets NI name it.
"""
function create_task(name::AbstractString = "")
    handle = Ref{TaskHandle}(C_NULL)
    @check DAQmxCreateTask(String(name), handle)
    return handle[]
end

# An empty task of each kind, no channels yet.
for kind in (:AnalogInputKind, :AnalogOutputKind, :DigitalInputKind, :DigitalOutputKind,
             :CounterInputKind, :CounterOutputKind)
    @eval DAQTask{$kind}() = DAQTask{$kind}(create_task(""), "")
end

# ============================================================================
# Channel descriptors
# ============================================================================

"""
    DAQChannel

Abstract supertype of the channel descriptors below. The Julia layer's functions take channel names as strings;
these types are for callers who want to carry a channel with its assigned name. (DAQmx.jl called it
`AbstractChannel`, which collides with `Base.AbstractChannel`.)
"""
abstract type DAQChannel end

"""
    AnalogChannel(physical_channel, name = "")

An analog channel: its physical name (`"Dev1/ai0"`) and the name assigned to it.
"""
struct AnalogChannel <: DAQChannel
    physical_channel::String
    name::String
end
AnalogChannel(physical_channel::AbstractString) = AnalogChannel(physical_channel, "")

"""
    DigitalChannel(lines, name = "")

A digital channel: its lines (`"Dev1/port0/line0:7"`) and the name assigned to it.
"""
struct DigitalChannel <: DAQChannel
    lines::String
    name::String
end
DigitalChannel(lines::AbstractString) = DigitalChannel(lines, "")

"""
    CounterChannel(counter, name = "")

A counter channel: its counter (`"Dev1/ctr0"`) and the name assigned to it.
"""
struct CounterChannel <: DAQChannel
    counter::String
    name::String
end
CounterChannel(counter::AbstractString) = CounterChannel(counter, "")

# ============================================================================
# Enumerations, each value NI's constant
# ============================================================================

"Terminal configuration of an analog input channel."
@enum TerminalConfig::Int32 begin
    TerminalDefault = DAQmx_Val_Cfg_Default
    RSE = DAQmx_Val_RSE
    NRSE = DAQmx_Val_NRSE
    Differential = DAQmx_Val_Diff
    PseudoDifferential = DAQmx_Val_PseudoDiff
end

"Signal edge, for counting, timing and triggers."
@enum Edge::Int32 begin
    Rising = DAQmx_Val_Rising
    Falling = DAQmx_Val_Falling
end

"Whether a task acquires or generates a finite number of samples, continuously, or one hardware-timed point at a time."
@enum SampleMode::Int32 begin
    FiniteSamples = DAQmx_Val_FiniteSamps
    ContinuousSamples = DAQmx_Val_ContSamps
    HardwareTimedSinglePoint = DAQmx_Val_HWTimedSinglePoint
end

"Sample timing type."
@enum SampleTimingType::Int32 begin
    SampleClock = DAQmx_Val_SampClk
    BurstHandshake = DAQmx_Val_BurstHandshake
    Handshake = DAQmx_Val_Handshake
    Implicit = DAQmx_Val_Implicit
    OnDemand = DAQmx_Val_OnDemand
    ChangeDetection = DAQmx_Val_ChangeDetection
    PipelinedSampleClock = DAQmx_Val_PipelinedSampClk
end

"""
Layout of a multi-channel array read or written: `GroupByChannel` holds each channel's samples together
(non-interleaved), `GroupByScanNumber` holds each sample's channels together (interleaved).
"""
@enum FillMode::Int32 begin
    GroupByChannel = DAQmx_Val_GroupByChannel
    GroupByScanNumber = DAQmx_Val_GroupByScanNumber
end

"Whether a digital channel is made per line or one for all the lines given."
@enum LineGrouping::Int32 begin
    ChannelPerLine = DAQmx_Val_ChanPerLine
    ChannelForAllLines = DAQmx_Val_ChanForAllLines
end

"Counting direction of an edge-counting channel."
@enum CountDirection::Int32 begin
    CountUp = DAQmx_Val_CountUp
    CountDown = DAQmx_Val_CountDown
    ExternallyControlled = DAQmx_Val_ExtControlled
end

"Logic level."
@enum Level::Int32 begin
    Low = DAQmx_Val_Low
    High = DAQmx_Val_High
end

"Input coupling."
@enum Coupling::Int32 begin
    CouplingAC = DAQmx_Val_AC
    CouplingDC = DAQmx_Val_DC
    CouplingGND = DAQmx_Val_GND
end

"Encoder decoding."
@enum EncoderType::Int32 begin
    EncoderX1 = DAQmx_Val_X1
    EncoderX2 = DAQmx_Val_X2
    EncoderX4 = DAQmx_Val_X4
    TwoPulseCounting = DAQmx_Val_TwoPulseCounting
end

"Encoder Z-index phase."
@enum ZIndexPhase::Int32 begin
    AHighBHigh = DAQmx_Val_AHighBHigh
    AHighBLow = DAQmx_Val_AHighBLow
    ALowBHigh = DAQmx_Val_ALowBHigh
    ALowBLow = DAQmx_Val_ALowBLow
end

"Excitation source of a sensor channel."
@enum ExcitationSource::Int32 begin
    ExcitationInternal = DAQmx_Val_Internal
    ExcitationExternal = DAQmx_Val_External
    ExcitationDefault = DAQmx_Val_Default
end

"Resistance measurement wiring."
@enum ResistanceConfig::Int32 begin
    TwoWire = DAQmx_Val_2Wire
    ThreeWire = DAQmx_Val_3Wire
    FourWire = DAQmx_Val_4Wire
end

"Trigger type."
@enum TriggerType::Int32 begin
    TriggerNone = DAQmx_Val_None
    TriggerDigitalEdge = DAQmx_Val_DigEdge
    TriggerDigitalPattern = DAQmx_Val_DigPattern
    TriggerAnalogEdge = DAQmx_Val_AnlgEdge
    TriggerAnalogWindow = DAQmx_Val_AnlgWin
end

"Slope of an analog trigger."
@enum Slope::Int32 begin
    RisingSlope = DAQmx_Val_RisingSlope
    FallingSlope = DAQmx_Val_FallingSlope
end

# ============================================================================
# Utilities
# ============================================================================

"""
    task_handle(task::DAQTask) -> TaskHandle

NI's handle for the task. A raw wrapper also takes the task itself, which keeps it alive for the call (see
[`DAQTask`](@ref)); with the bare handle, the caller keeps the task alive.
"""
task_handle(task::DAQTask) = task.handle

"""
    is_valid(task::DAQTask) -> Bool

Whether the task has not been cleared.
"""
is_valid(task::DAQTask) = task.handle != C_NULL

"""
    task_kind(task::DAQTask) -> Type{<:TaskKind}

The task's kind parameter.
"""
task_kind(::DAQTask{K}) where {K} = K

# NI's bool32 from a Julia Bool, and an enum's NI value as the C int32 its parameter takes.
_bool32(x::Bool) = x ? UInt32(1) : UInt32(0)
_val(x::Enum) = Int32(Integer(x))
# An optional C string: NULL when empty, so NI applies its default.
_optstr(s::AbstractString) = isempty(s) ? C_NULL : String(s)
