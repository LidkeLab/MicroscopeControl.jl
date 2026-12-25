# Reads and writes.
#
# Arrays go to NI as Julia arrays (ccall passes their memory and keeps them alive for the call); out-parameters are
# Refs. A multi-channel array is samples x channels in Julia, column j channel j, whichever layout NI is asked for.

# The raw reader for each sample type.
_ai_reader(::Type{Float64}) = DAQmxReadAnalogF64
_ai_reader(::Type{Int16}) = DAQmxReadBinaryI16
_ai_reader(::Type{UInt16}) = DAQmxReadBinaryU16
_ai_reader(::Type{Int32}) = DAQmxReadBinaryI32
_ai_reader(::Type{UInt32}) = DAQmxReadBinaryU32
_di_reader(::Type{UInt8}) = DAQmxReadDigitalU8
_di_reader(::Type{UInt16}) = DAQmxReadDigitalU16
_di_reader(::Type{UInt32}) = DAQmxReadDigitalU32
_do_writer(::Type{UInt8}) = DAQmxWriteDigitalU8
_do_writer(::Type{UInt16}) = DAQmxWriteDigitalU16
_do_writer(::Type{UInt32}) = DAQmxWriteDigitalU32

# How many samples per channel a read asks NI for. A count is taken as given. `-1` (NI's `DAQmx_Val_Auto`) is resolved
# here to an explicit count, as NI's Python API resolves it, so the array is exactly what NI is asked for: an on-demand
# (untimed) task, or a hardware-timed single-point one, reads 1; a finite task its samples per channel
# (`DAQmx_SampQuant_SampPerChan`), unless its `DAQmx_Read_ReadAllAvailSamp` is set, when it reads what is waiting now,
# as a continuous task always does (`DAQmx_Read_AvailSampPerChan`).
function _read_count(task::DAQTask, count::Integer)
    count == -1 || return Int(count)
    timing = Ref{int32}(0)
    @check DAQmxGetSampTimingType(task, timing)
    timing[] == DAQmx_Val_OnDemand && return 1
    mode = Ref{int32}(0)
    @check DAQmxGetSampQuantSampMode(task, mode)
    mode[] == DAQmx_Val_HWTimedSinglePoint && return 1
    if mode[] == DAQmx_Val_FiniteSamps
        all_available = Ref{bool32}(0)
        @check DAQmxGetReadReadAllAvailSamp(task, all_available)
        all_available[] == 0 && return samples_per_channel(task)
    end
    return available_samples(task)
end

# The number of channels a read covers (`DAQmx_Read_NumChans`): the task's, or those `DAQmx_Read_ChannelsToRead`
# selects.
function _read_channels(task::DAQTask)
    n = Ref{uInt32}(0)
    @check DAQmxGetReadNumChans(task, n)
    return Int(n[])
end

# A read's or a write's status, acted on as `check_error` does. When NI reports an error together with samples it had
# already read or written, the error says how many; read samples are not returned.
function _check_progress(status::Integer, did::AbstractString, count::Integer)
    try
        check_error(status)
    catch e
        (e isa DAQmxError && count > 0) || rethrow()
        throw(DAQmxError(e.code, string(e.message, " (NI-DAQmx had ", did, " ", count,
                                        count == 1 ? " sample" : " samples", " per channel before this error)")))
    end
    return nothing
end

# NI's buffer holding `n` samples per channel of `nchan` channels, as a vector (one channel) or a samples x channels
# matrix. NI packs the first `n * nchan` elements: scan by scan (`GroupByScanNumber`), or channel by channel with each
# channel's `n` samples together (`GroupByChannel`), spaced by the count read, not by the array's size. (NI's fill
# modes and their codes: the archive's `NationalInstruments/SDK/nidaqmx/BINDING.md`, "Calls and answers".)
function _shape(data::Vector, n::Integer, nchan::Integer, fill_mode::FillMode)
    nchan == 1 && return data[1:n]
    block = data[1:(n * nchan)]
    fill_mode == GroupByScanNumber && return permutedims(reshape(block, nchan, n))
    return reshape(block, n, nchan)
end

function _read_array(reader, task::DAQTask, ::Type{T}, samples_per_channel::Integer, timeout::Real,
                     fill_mode::FillMode) where {T}
    count = _read_count(task, samples_per_channel)
    nchan = _read_channels(task)
    data = Vector{T}(undef, count * nchan)
    nread = Ref{int32}(0)
    status = reader(task, Int32(count), Float64(timeout), _val(fill_mode), data, UInt32(length(data)), nread, C_NULL)
    _check_progress(status, "read", nread[])
    return _shape(data, Int(nread[]), nchan, fill_mode)
end

"""
    read(task::AITask[, T]; samples_per_channel = -1, timeout = 10.0, fill_mode = GroupByScanNumber)

Read analog input samples: `Float64` in the channels' units by default (`DAQmxReadAnalogF64`), or raw ADC codes as
`T` = `Int16`, `UInt16`, `Int32` or `UInt32` (`DAQmxReadBinary...`). Returns a vector for one channel, else a
samples x channels matrix, over the channels the read covers (all the task's, or those NI's
`DAQmx_Read_ChannelsToRead` selects). `timeout` in seconds. `fill_mode` is the layout NI writes the buffer in; the
result has the same shape either way.

`samples_per_channel = -1` (NI's `DAQmx_Val_Auto`) is resolved before NI is called: 1 for an untimed (on-demand) task;
the task's samples per channel for a finite task, which is its whole acquisition (after part of it has been read,
pass the count that remains), or the samples waiting now when the task reads all available samples
(`DAQmxSetReadReadAllAvailSamp(task, true)`); the samples waiting now for a continuous task.

NI's error is thrown as a [`DAQmxError`](@ref); if NI had read samples before it, the message says how many, and
they are not returned.
"""
Base.read(task::AITask; kwargs...) = read(task, Float64; kwargs...)
function Base.read(task::AITask, ::Type{T}; samples_per_channel::Integer = -1, timeout::Real = 10.0,
                   fill_mode::FillMode = GroupByScanNumber) where {T<:Union{Float64,Int16,UInt16,Int32,UInt32}}
    return _read_array(_ai_reader(T), task, T, samples_per_channel, timeout, fill_mode)
end

"""
    read(task::DITask[, T]; samples_per_channel = -1, timeout = 10.0, fill_mode = GroupByScanNumber)

Read digital samples, `UInt32` by default, or `UInt8`/`UInt16` (`DAQmxReadDigitalU...`). Each sample is in port
format: bit `n` is line `n` of the port. Shapes and keywords as for analog input.
"""
Base.read(task::DITask; kwargs...) = read(task, UInt32; kwargs...)
function Base.read(task::DITask, ::Type{T}; samples_per_channel::Integer = -1, timeout::Real = 10.0,
                   fill_mode::FillMode = GroupByScanNumber) where {T<:Union{UInt8,UInt16,UInt32}}
    return _read_array(_di_reader(T), task, T, samples_per_channel, timeout, fill_mode)
end

"""
    read(task::CITask[, Float64]; samples_per_channel = -1, timeout = 10.0) -> Vector

Read a counter input task's samples: counts as `UInt32` (`DAQmxReadCounterU32`), or the measurement in its units as
`Float64` (`DAQmxReadCounterF64`). `samples_per_channel = -1` is resolved as for analog input; NI's error is thrown as
for analog input.

This reads a task with one counter channel, which is what most devices allow. Where a device takes several counters in
one task (some C Series counter modules require it), NI's `DAQmxReadCounterU32` and `DAQmxReadCounterF64` refuse
an array this sized; read such a task with the raw `NIDAQmx.DAQmxReadCounterU32Ex` or `DAQmxReadCounterF64Ex`, which
take a fill mode and an array of samples times channels, as `read` on an analog task does.
"""
Base.read(task::CITask; kwargs...) = read(task, UInt32; kwargs...)
function Base.read(task::CITask, ::Type{T}; samples_per_channel::Integer = -1,
                   timeout::Real = 10.0) where {T<:Union{UInt32,Float64}}
    reader = T === UInt32 ? DAQmxReadCounterU32 : DAQmxReadCounterF64
    count = _read_count(task, samples_per_channel)
    data = Vector{T}(undef, count)
    nread = Ref{int32}(0)
    status = reader(task, Int32(count), Float64(timeout), data, UInt32(length(data)), nread, C_NULL)
    _check_progress(status, "read", nread[])
    return data[1:nread[]]
end

"""
    read_scalar(task::AITask; timeout = 10.0) -> Float64

Read one sample from a one-channel analog input task (`DAQmxReadAnalogScalarF64`).
"""
function read_scalar(task::AITask; timeout::Real = 10.0)
    value = Ref{float64}(0.0)
    @check DAQmxReadAnalogScalarF64(task, Float64(timeout), value, C_NULL)
    return value[]
end

"""
    read_scalar(task::DITask; timeout = 10.0) -> UInt32

Read one sample from a one-channel digital input task (`DAQmxReadDigitalScalarU32`), in port format: bit `n` is
line `n` of the port, even when the channel holds one line (NI's documentation; confirmed on a device
under Linux and not yet checked on Windows, as the archive's `NationalInstruments/SDK/nidaqmx/BINDING.md`,
"Digital lines", records).
"""
function read_scalar(task::DITask; timeout::Real = 10.0)
    value = Ref{uInt32}(0)
    @check DAQmxReadDigitalScalarU32(task, Float64(timeout), value, C_NULL)
    return value[]
end

"""
    read_scalar(task::CITask; timeout = 10.0) -> UInt32

Read one count from a counter input task (`DAQmxReadCounterScalarU32`).
"""
function read_scalar(task::CITask; timeout::Real = 10.0)
    value = Ref{uInt32}(0)
    @check DAQmxReadCounterScalarU32(task, Float64(timeout), value, C_NULL)
    return value[]
end

# ============================================================================
# Writes
# ============================================================================

# Samples per channel and the buffer for NI: a vector is one channel's samples (the task must hold one channel);
# a matrix is samples x channels, laid out channel by channel or scan by scan as `layout` says.
function _write_buffer(task::DAQTask, data::AbstractVector, ::Type{T}, layout::FillMode) where {T}
    nchan = num_channels(task)
    nchan == 1 || throw(ArgumentError(
        "write: a vector is one channel's samples, and this task holds $nchan channels; pass a samples x channels matrix"))
    return length(data), Vector{T}(data)
end
function _write_buffer(task::DAQTask, data::AbstractMatrix, ::Type{T}, layout::FillMode) where {T}
    nchan = num_channels(task)
    size(data, 2) == nchan || throw(ArgumentError(
        "write: the matrix has $(size(data, 2)) columns and the task holds $nchan channels; pass samples x channels"))
    buf = layout == GroupByScanNumber ? vec(permutedims(data)) : vec(data)
    return size(data, 1), Vector{T}(buf)
end

function _write_array(writer, task::DAQTask, data::AbstractArray, ::Type{T}, auto_start::Bool, timeout::Real,
                      data_layout::FillMode) where {T}
    n, buf = _write_buffer(task, data, T, data_layout)
    written = Ref{int32}(0)
    status = writer(task, Int32(n), _bool32(auto_start), Float64(timeout), _val(data_layout), buf, written, C_NULL)
    _check_progress(status, "written", written[])
    return Int(written[])
end

"""
    write(task::AOTask, data::AbstractVecOrMat{<:Real}; auto_start = true, timeout = 10.0,
          data_layout = GroupByChannel) -> Int

Write analog output samples (`DAQmxWriteAnalogF64`): a vector to a one-channel task, or a samples x channels
matrix. `auto_start` starts the task if it is not running. Returns the samples per channel written.
`data_layout` is the layout NI is handed the buffer in; the matrix is samples x channels either way. NI's error is
thrown as a [`DAQmxError`](@ref); if NI had written samples before it, the message says how many.
"""
function Base.write(task::AOTask, data::AbstractVecOrMat{<:Real}; auto_start::Bool = true, timeout::Real = 10.0,
                    data_layout::FillMode = GroupByChannel)
    return _write_array(DAQmxWriteAnalogF64, task, data, Float64, auto_start, timeout, data_layout)
end

"""
    write(task::DOTask, data::AbstractVecOrMat{T}; auto_start = true, timeout = 10.0,
          data_layout = GroupByChannel) where {T<:Union{UInt8,UInt16,UInt32}} -> Int

Write digital samples (`DAQmxWriteDigitalU8`, `U16` or `U32`, by `T`), in port format: bit `n` is line `n` of the
port, even for a channel that holds one line. Shapes and keywords as for analog output.
"""
function Base.write(task::DOTask, data::AbstractVecOrMat{T}; auto_start::Bool = true, timeout::Real = 10.0,
                    data_layout::FillMode = GroupByChannel) where {T<:Union{UInt8,UInt16,UInt32}}
    return _write_array(_do_writer(T), task, data, T, auto_start, timeout, data_layout)
end

"""
    write_scalar(task::AOTask, value::Real; auto_start = true, timeout = 10.0)

Write one sample to a one-channel analog output task (`DAQmxWriteAnalogScalarF64`).
"""
function write_scalar(task::AOTask, value::Real; auto_start::Bool = true, timeout::Real = 10.0)
    @check DAQmxWriteAnalogScalarF64(task, _bool32(auto_start), Float64(timeout), Float64(value), C_NULL)
    return nothing
end

"""
    write_scalar(task::DOTask, value::Integer; auto_start = true, timeout = 10.0)

Write one sample to a one-channel digital output task (`DAQmxWriteDigitalScalarU32`), in port format: bit `n`
drives line `n` of the port, even when the channel holds one line.
"""
function write_scalar(task::DOTask, value::Integer; auto_start::Bool = true, timeout::Real = 10.0)
    @check DAQmxWriteDigitalScalarU32(task, _bool32(auto_start), Float64(timeout), UInt32(value), C_NULL)
    return nothing
end

# ============================================================================
# Buffer state
# ============================================================================

"""
    available_samples(task::DAQTask) -> Int

Samples per channel waiting in the input buffer (`DAQmxGetReadAvailSampPerChan`).
"""
function available_samples(task::DAQTask)
    n = Ref{uInt32}(0)
    @check DAQmxGetReadAvailSampPerChan(task, n)
    return Int(n[])
end

"""
    space_available(task::DAQTask) -> Int

Free space in the output buffer, in samples per channel (`DAQmxGetWriteSpaceAvail`).
"""
function space_available(task::DAQTask)
    n = Ref{uInt32}(0)
    @check DAQmxGetWriteSpaceAvail(task, n)
    return Int(n[])
end

"""
    total_samples_acquired(task::DAQTask) -> Int

Samples per channel acquired since the task started (`DAQmxGetReadTotalSampPerChanAcquired`).
"""
function total_samples_acquired(task::DAQTask)
    n = Ref{uInt64}(0)
    @check DAQmxGetReadTotalSampPerChanAcquired(task, n)
    return Int(n[])
end

"""
    total_samples_generated(task::DAQTask) -> Int

Samples per channel generated since the task started (`DAQmxGetWriteTotalSampPerChanGenerated`).
"""
function total_samples_generated(task::DAQTask)
    n = Ref{uInt64}(0)
    @check DAQmxGetWriteTotalSampPerChanGenerated(task, n)
    return Int(n[])
end
