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

# How many samples per channel to make room for. A count is taken as given. `-1` asks NI for every sample it has (a
# finite task: all that remain of the acquisition; a continuous one: all in the buffer now), and no read can return
# more than the task's input buffer holds per channel, so the buffer size is the room needed (at least one sample: an
# untimed task reads one).
function _read_room(task::DAQTask, samples_per_channel::Integer)
    samples_per_channel == -1 || return Int(samples_per_channel)
    return max(input_buffer_size(task), 1)
end

# NI's buffer, `n` samples per channel read, as a vector (one channel) or a samples x channels matrix. Interleaved
# data is packed scan by scan; channel-grouped data is taken as one block of `room` samples per channel.
function _shape(data::Vector, n::Integer, nchan::Integer, room::Integer, fill_mode::FillMode)
    nchan == 1 && return data[1:n]
    if fill_mode == GroupByScanNumber
        return permutedims(reshape(data[1:(n * nchan)], nchan, n))
    end
    return reduce(hcat, [data[((c - 1) * room + 1):((c - 1) * room + n)] for c in 1:nchan])
end

function _read_array(reader, task::DAQTask, ::Type{T}, samples_per_channel::Integer, timeout::Real,
                     fill_mode::FillMode) where {T}
    nchan = num_channels(task)
    room = _read_room(task, samples_per_channel)
    data = Vector{T}(undef, room * nchan)
    nread = Ref{int32}(0)
    @check reader(task.handle, Int32(samples_per_channel), Float64(timeout), _val(fill_mode), data,
                  UInt32(length(data)), nread, C_NULL)
    return _shape(data, Int(nread[]), nchan, room, fill_mode)
end

"""
    read(task::AITask[, T]; samples_per_channel = -1, timeout = 10.0, fill_mode = GroupByScanNumber)

Read analog input samples: `Float64` in the channels' units by default (`DAQmxReadAnalogF64`), or raw ADC codes as
`T` = `Int16`, `UInt16`, `Int32` or `UInt32` (`DAQmxReadBinary...`). Returns a vector for one channel, else a
samples x channels matrix. `samples_per_channel = -1` reads every sample NI has (see NI's `DAQmx_Val_Auto`);
`timeout` in seconds. `fill_mode` is the layout NI writes the buffer in; the result has the same shape either way.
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
`Float64` (`DAQmxReadCounterF64`). One channel per counter task.
"""
Base.read(task::CITask; kwargs...) = read(task, UInt32; kwargs...)
function Base.read(task::CITask, ::Type{T}; samples_per_channel::Integer = -1,
                   timeout::Real = 10.0) where {T<:Union{UInt32,Float64}}
    reader = T === UInt32 ? DAQmxReadCounterU32 : DAQmxReadCounterF64
    room = _read_room(task, samples_per_channel)
    data = Vector{T}(undef, room)
    nread = Ref{int32}(0)
    @check reader(task.handle, Int32(samples_per_channel), Float64(timeout), data, UInt32(length(data)), nread,
                  C_NULL)
    return data[1:nread[]]
end

"""
    read_scalar(task::AITask; timeout = 10.0) -> Float64

Read one sample from a one-channel analog input task (`DAQmxReadAnalogScalarF64`).
"""
function read_scalar(task::AITask; timeout::Real = 10.0)
    value = Ref{float64}(0.0)
    @check DAQmxReadAnalogScalarF64(task.handle, Float64(timeout), value, C_NULL)
    return value[]
end

"""
    read_scalar(task::DITask; timeout = 10.0) -> UInt32

Read one sample from a one-channel digital input task (`DAQmxReadDigitalScalarU32`), in port format: bit `n` is
line `n` of the port, even when the channel holds one line.
"""
function read_scalar(task::DITask; timeout::Real = 10.0)
    value = Ref{uInt32}(0)
    @check DAQmxReadDigitalScalarU32(task.handle, Float64(timeout), value, C_NULL)
    return value[]
end

"""
    read_scalar(task::CITask; timeout = 10.0) -> UInt32

Read one count from a counter input task (`DAQmxReadCounterScalarU32`).
"""
function read_scalar(task::CITask; timeout::Real = 10.0)
    value = Ref{uInt32}(0)
    @check DAQmxReadCounterScalarU32(task.handle, Float64(timeout), value, C_NULL)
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
    @check writer(task.handle, Int32(n), _bool32(auto_start), Float64(timeout), _val(data_layout), buf, written,
                  C_NULL)
    return Int(written[])
end

"""
    write(task::AOTask, data::AbstractVecOrMat{<:Real}; auto_start = true, timeout = 10.0,
          data_layout = GroupByChannel) -> Int

Write analog output samples (`DAQmxWriteAnalogF64`): a vector to a one-channel task, or a samples x channels
matrix. `auto_start` starts the task if it is not running. Returns the samples per channel written.
`data_layout` is the layout NI is handed the buffer in; the matrix is samples x channels either way.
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
    @check DAQmxWriteAnalogScalarF64(task.handle, _bool32(auto_start), Float64(timeout), Float64(value), C_NULL)
    return nothing
end

"""
    write_scalar(task::DOTask, value::Integer; auto_start = true, timeout = 10.0)

Write one sample to a one-channel digital output task (`DAQmxWriteDigitalScalarU32`), in port format: bit `n`
drives line `n` of the port, even when the channel holds one line.
"""
function write_scalar(task::DOTask, value::Integer; auto_start::Bool = true, timeout::Real = 10.0)
    @check DAQmxWriteDigitalScalarU32(task.handle, _bool32(auto_start), Float64(timeout), UInt32(value), C_NULL)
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
    @check DAQmxGetReadAvailSampPerChan(task.handle, n)
    return Int(n[])
end

"""
    space_available(task::DAQTask) -> Int

Free space in the output buffer, in samples per channel (`DAQmxGetWriteSpaceAvail`).
"""
function space_available(task::DAQTask)
    n = Ref{uInt32}(0)
    @check DAQmxGetWriteSpaceAvail(task.handle, n)
    return Int(n[])
end

"""
    total_samples_acquired(task::DAQTask) -> Int

Samples per channel acquired since the task started (`DAQmxGetReadTotalSampPerChanAcquired`).
"""
function total_samples_acquired(task::DAQTask)
    n = Ref{uInt64}(0)
    @check DAQmxGetReadTotalSampPerChanAcquired(task.handle, n)
    return Int(n[])
end

"""
    total_samples_generated(task::DAQTask) -> Int

Samples per channel generated since the task started (`DAQmxGetWriteTotalSampPerChanGenerated`).
"""
function total_samples_generated(task::DAQTask)
    n = Ref{uInt64}(0)
    @check DAQmxGetWriteTotalSampPerChanGenerated(task.handle, n)
    return Int(n[])
end
