"""
    channelfunctions

A dictionary defines functions of corresponding channel types.
`channeltype`: "AI","AO","DI","DO","CI","CO"
"""
channelfunctions = Dict{String,Function}(
    "AI" => NIDAQmx.ai_channels,
    "AO" => NIDAQmx.ao_channels,
    "DI" => NIDAQmx.di_lines,
    "DO" => NIDAQmx.do_lines,
    "CI" => NIDAQmx.ci_channels,
    "CO" => NIDAQmx.co_channels,
)

"""
    showdevices(daq::NIdaq)

List available devices.

# Arguments
- `daq::NIdaq`: A NIdaq type.
"""
function DAQInterface.showdevices(daq::NIdaq)
    NIDAQmx.device_names()
end

"""
    showchannels(daq::NIdaq,channeltype::String,device::String)

List available channels of a given channel type and device.

# Arguments
- `daq::NIdaq`: A NIdaq type.
- `channeltype::String`: A channel type. Options are "AI","AO","DI","DO","CI","CO".
- `device::String`: A device name, obtained from `showdevices`.
"""
function DAQInterface.showchannels(daq::NIdaq,channeltype::String,device::String)
    channelfunctions[channeltype](device)
end

# The vendor (NI-DAQmx) boundary of `createtask` for analog tasks: allocate a task, add a voltage channel with a range,
# clear a task. Plain functions so a test can replace them (same seam practice as the Kinesis wrappers) and run the
# production `createtask` body, its failed-setup cleanup included, without NI-DAQmx.
ai_alloc() = NIDAQmx.AITask()
ao_alloc() = NIDAQmx.AOTask()
ai_add!(task, channel, lo, hi) = NIDAQmx.add_ai_voltage!(task, channel; min_val=lo, max_val=hi)
ao_add!(task, channel, lo, hi) = NIDAQmx.add_ao_voltage!(task, channel; min_val=lo, max_val=hi)
task_clear!(task) = NIDAQmx.clear!(task)
# One scalar analogue write with an explicit NI-DAQmx timeout (seconds); `setvoltage` keeps NI-DAQmx's 10 s default.
ao_write!(task, v, timeout) = NIDAQmx.write_scalar(task, v; auto_start=true, timeout=timeout)

# Allocate a task with `alloc` and add its channel with `add!(task)`. A refused channel clears the task it was to go
# in before the error is rethrown; a task that cannot be cleared either is handed back in `UnreleasedTask`. Every
# `createtask` path goes through here.
function setup_task(alloc, add!)
    task = alloc()
    try
        add!(task)
    catch e
        try
            task_clear!(task)   # the task exists even when the channel was refused
        catch
            throw(DAQInterface.UnreleasedTask(task, e))   # still allocated: the caller keeps the handle
        end
        rethrow()
    end
    return task
end

# An analog task with one voltage channel with the range [lo, hi].
ranged_task(alloc, add!, channel::String, lo::Float64, hi::Float64) =
    setup_task(alloc, task -> add!(task, channel, lo, hi))

"""
    single_line(channel::AbstractString) -> Union{Int,Nothing}

`K` when the physical channel name `channel` is exactly one digital line, `.../portN/lineK` with no `,` and no `:`
anywhere in it; `nothing` for anything else (a whole port, a range such as `.../line0:3`, a list). NI's channel names
are case-insensitive, and so is this. A name ending `/lineK` with no port before it (`Dev1/line5`) counts as line `K`,
as the driver has always read it. The one test of "one line" that `do_port_word` and `di_level` share; the line
grouping `createtask` and `addchannel!` choose follows the same case-insensitive reading of `/line`.
"""
function single_line(channel::AbstractString)
    (occursin(',', channel) || occursin(':', channel)) && return nothing
    m = match(r"/(?:port\d+/)?line(\d+)$"i, channel)
    return m === nothing ? nothing : tryparse(Int, m.captures[1])
end

"""
    NIDAQcard.write_line(daq::DAQ, kind::String, channel::String, value::Float64) -> Nothing

One short-lived task per command: `createtask(daq, kind, channel)`, `setvoltage(daq, task, value)`, then `deletetask`.
`kind` and `channel` are `createtask`'s; for a digital line `value` is `0.0` or `1.0`. A failed write throws its own error
(the task is still cleared, and a clear that fails too is logged); a failed clear after a good write throws, so a caller
that records the command after this returns never records one whose task was not released. Public, not exported.
"""
function write_line(daq::DAQ, kind::String, channel::String, value::Float64)
    task = createtask(daq, kind, channel)
    try
        setvoltage(daq, task, value)
    catch
        try
            deletetask(daq, task)
        catch clear_error
            @error "write_line: clearing the $kind task on $channel failed after the write failed; the task may not have been released" exception=clear_error
        end
        rethrow()
    end
    deletetask(daq, task)
    return nothing
end

"""
    NIDAQcard.digital_line(channel::AbstractString, who) -> String

`String(channel)` when `channel` names exactly one digital line (`.../portN/lineK`, see [`single_line`](@ref)); otherwise
an `ArgumentError` whose message starts with `who` and a colon. A level written to a port, a range or a list is a whole port word
(`do_port_word`), driving lines the device does not own, so a driver that takes a line name checks it with this at
construction. Public, not exported.
"""
function digital_line(channel::AbstractString, who)
    single_line(channel) === nothing && throw(ArgumentError(
        "$who: $(repr(channel)) must name exactly one digital line (.../portN/lineK), not a port, a range or a list"))
    return String(channel)
end

# How digital lines are grouped, by `createtask` and `addchannel!` alike: a channel string naming lines (`/line`, in any
# case: `.../port0/line1`, `.../Port0/Line0:7`, a list of lines) gets a channel per line; one naming whole ports
# (`.../port0`) one channel for all the port's lines, which is what NI requires for a port.
line_grouping(channel::AbstractString) =
    occursin(r"/line"i, channel) ? NIDAQmx.ChannelPerLine : NIDAQmx.ChannelForAllLines

"""
    createtask(daq::NIdaq,tasktype::String,channel::String; min_val=nothing, max_val=nothing)

Create a task of a given task type and channel.

# Arguments
- `daq::NIdaq`: A NIdaq type.
- `tasktype::String`: A task type. Options are "AI","AO","DI","DO".
- `channel::String`: A channel name, obtained from `showchannels`.
- `min_val`, `max_val`: for "AI" and "AO", the voltage range to create the channel with, both or neither
  (`ArgumentError` otherwise, and for "DI"/"DO"). They go to NI-DAQmx as given, so NI-DAQmx refuses a range the
  device lacks (error -200077 for 0-10 V on a USB-6008, recorded in the archive's
  `NationalInstruments/SDK/nidaqmx/BINDING.md`) rather than the driver choosing another. With neither,
  the driver queries the device: the last range it lists for "AI", the first for "AO".

A "DI" or "DO" channel naming lines (`Dev1/port0/line1`, `Dev1/port0/line0:3`, in any case) is made with a channel per
line; one naming a whole port (`Dev1/port0`) with one channel for all its lines, as NI requires for a port.

# Returns
- `t::NIDAQmx.DAQTask`: the task, an `NIDAQmx.AITask`, `AOTask`, `DITask` or `DOTask`.

NI-DAQmx failures throw `NIDAQmx.DAQmxError`, with NI's code and message. A channel NI-DAQmx refuses leaves no task
behind: the task made for it is cleared before the error is rethrown, and if NI refuses that too, the error is a
`DAQInterface.UnreleasedTask` holding the task, which `deletetask` can clear later.
"""
function DAQInterface.createtask(daq::NIdaq, tasktype::String, channel::String; min_val=nothing, max_val=nothing)
    (min_val === nothing) == (max_val === nothing) || throw(ArgumentError(
        "createtask: give min_val and max_val together or neither, got min_val = $(repr(min_val)), max_val = $(repr(max_val))"))
    ranged = min_val !== nothing
    ranged && !(tasktype in ("AI", "AO")) && throw(ArgumentError(
        "createtask: min_val and max_val are a voltage range and apply to \"AI\" and \"AO\" tasks, not \"$tasktype\""))
    # Extract device name from channel (e.g., "Dev1/ao0" -> "Dev1")
    device = String(split(channel, "/")[1])

    if tasktype == "AI"
        if !ranged
            # Query the device's AI voltage ranges and use the last row; a device that lists none gets NI's default.
            ranges = NIDAQmx.ai_voltage_ranges(device)
            isempty(ranges) && return setup_task(ai_alloc, task -> NIDAQmx.add_ai_voltage!(task, channel))
            min_val, max_val = ranges[end, :]
        end
        return ranged_task(ai_alloc, ai_add!, channel, Float64(min_val), Float64(max_val))
    elseif tasktype == "AO"
        if !ranged
            # Query the device's AO voltage ranges and use the first (typically only) one.
            ranges = NIDAQmx.ao_voltage_ranges(device)
            isempty(ranges) && return setup_task(ao_alloc, task -> NIDAQmx.add_ao_voltage!(task, channel))
            min_val, max_val = ranges[1, :]
        end
        return ranged_task(ao_alloc, ao_add!, channel, Float64(min_val), Float64(max_val))
    elseif tasktype == "DI"
        return setup_task(NIDAQmx.DITask,
                          task -> NIDAQmx.add_di_chan!(task, channel; line_grouping=line_grouping(channel)))
    elseif tasktype == "DO"
        return setup_task(NIDAQmx.DOTask,
                          task -> NIDAQmx.add_do_chan!(task, channel; line_grouping=line_grouping(channel)))
    else
        error("Unknown task type: $tasktype")
    end
end

"""
    addchannel!(daq::NIdaq, t::NIDAQmx.DAQTask, tasktype::String, channel::String)

Add a channel to an existing task.

# Arguments
- `daq::NIdaq`: A NIdaq type.
- `t::NIDAQmx.DAQTask`: An NIDAQmx task.
- `tasktype::String`: A task type. Options are "AI","AO","DI","DO".
- `channel::String`: A channel name, obtained from `showchannels`. Digital lines are grouped as in `createtask`.
"""
function DAQInterface.addchannel!(daq::NIdaq, t::NIDAQmx.DAQTask, tasktype::String, channel::String)
    if tasktype == "AI"
        NIDAQmx.add_ai_voltage!(t, channel)
    elseif tasktype == "AO"
        NIDAQmx.add_ao_voltage!(t, channel)
    elseif tasktype == "DI"
        NIDAQmx.add_di_chan!(t, channel; line_grouping=line_grouping(channel))
    elseif tasktype == "DO"
        NIDAQmx.add_do_chan!(t, channel; line_grouping=line_grouping(channel))
    else
        error("Unknown task type: $tasktype")
    end
    return nothing
end


"""
    setvoltage(daq::NIdaq,t::NIDAQmx.AOTask,voltage::Float64)

Set the voltage of an analog output task.

# Arguments
- `daq::NIdaq`: A NIdaq type.
- `t::NIDAQmx.AOTask`: An `NIDAQmx.AOTask`.
- `voltage::Float64`: The voltage to set the task to, unit: volt.

# Returns
- `ret::Int`: The number of samples written to the task.
"""
function DAQInterface.setvoltage(daq::NIdaq, t::NIDAQmx.AOTask, voltage::Float64)
    NIDAQmx.write_scalar(t, voltage; auto_start=true)
    return 1
end

"""
    do_port_word(channels::Vector{String}, value::Float64) -> UInt32

The `UInt32` to hand NI for a digital output task whose channels are on the physical lines or ports `channels`
(`NIDAQmx.physical_channel_names`, so a line named "shutter" is its line), given a requested `value`.

Digital writes are **port format**: bit `n` is line `n` of the port, even when the task holds a single line. So a
task on `Dev1/port0/line1` written with `1` drives nothing: bit 0 is line 0, which is not in the task. Only line 0
ever worked. Confirmed on hardware (NI-DAQmx 23.5, USB-6008): a TTL shutter on `port0/line1` did not respond to `1`,
and did respond to `2`. The archive's `NationalInstruments/SDK/nidaqmx/BINDING.md` (section "Digital lines") records
the fact and its source.

So the word depends on what the task's one channel covers (see [`single_line`](@ref)):
- exactly one **line** (`.../portN/lineK`): the value is a level, and the word is `UInt32(value != 0) << K`. Any
  value other than `0` or `1` is rejected: it is almost certainly a caller pre-shifting to work around this very
  defect, and shifting it again would drive a *different* line.
- anything else (a whole port `.../portN`, or several lines grouped into one channel, as a range `.../line0:3` or a
  list `.../line0,.../line3`): NI's data for such a channel is port format, so the value **is** the port word and is
  passed through. A value that is not a word (negative, fractional, above 32 bits) throws `InexactError`.

More than one channel is rejected: one value across several channels has no single word. Write a matrix, one column
per channel, with the array `setvoltage`.

This is split out from `setvoltage` so it can be tested without a DAQ.
"""
function do_port_word(channels::Vector{String}, value::Float64)
    length(channels) == 1 || error(
        "setvoltage(::NIdaq, ::DOTask, value): the task holds $(length(channels)) channels " *
        "($(join(channels, ", "))). A single scalar across several digital channels is ambiguous; " *
        "write a matrix with one column per channel, or use one task per line, or a port-wide task with the port word.")
    channel = channels[1]
    line = single_line(channel)
    line === nothing && return UInt32(value)   # a port, or lines grouped into one channel: the value IS the port word
    (value == 0 || value == 1) || error(
        "setvoltage(::NIdaq, ::DOTask, value): $(channel) is a single line, so value must be " *
        "0 or 1, got $(value). If you are pre-shifting a port word to work around digital " *
        "writes not reaching lines above line 0, stop: that is fixed, and shifting again would " *
        "drive a different line.")
    return UInt32(value != 0) << line
end

"""
    setvoltage(daq::NIdaq,t::NIDAQmx.DOTask,voltage::Float64)

Set the state of a digital output task. For a single-line task `voltage` is a
level, `0` or `1`; for a port-wide task, or several lines grouped into one channel,
it is the port word. See [`do_port_word`](@ref), which explains why those differ.

# Arguments
- `daq::NIdaq`: A NIdaq type.
- `t::NIDAQmx.DOTask`: An `NIDAQmx.DOTask`.
- `voltage::Float64`: `0` or `1` for a line task; the port word for a port task or grouped lines.

# Returns
- `ret::Int`: The number of samples written to the task.
"""
function DAQInterface.setvoltage(daq::NIdaq, t::NIDAQmx.DOTask, voltage::Float64)
    NIDAQmx.write_scalar(t, do_port_word(NIDAQmx.physical_channel_names(t), voltage); auto_start=true)
    return 1
end

"""
    setvoltage(daq::NIdaq,t::NIDAQmx.AOTask,voltage::Array{Float64})

Set the voltage of an analog output task with an array of values.

# Arguments
- `daq::NIdaq`: A NIdaq type.
- `t::NIDAQmx.AOTask`: An `NIDAQmx.AOTask`.
- `voltage::Array{Float64}`: The voltages to set, unit: volt.

# Returns
- `ret::Int`: The number of samples written to the task.
"""
function DAQInterface.setvoltage(daq::NIdaq, t::NIDAQmx.AOTask, voltage::Array{Float64})
    write(t, voltage; auto_start=true)
end

"""
    setvoltage(daq::NIdaq,t::NIDAQmx.DOTask,voltage::Array{Float64})

Write a sequence of states to a digital output task. Each value is turned into a port-format word as the scalar
`setvoltage` turns it (see [`do_port_word`](@ref)): for a single-line channel a level, `0` or `1`, which lands in that
line's bit; for a port-wide channel, or several lines grouped into one channel, the port word. A matrix (samples x
channels) gives each column to the task's channel in that place, by the same rule. The words go to NI as `UInt32`,
wide enough for any line.

# Arguments
- `daq::NIdaq`: A NIdaq type.
- `t::NIDAQmx.DOTask`: An `NIDAQmx.DOTask`.
- `voltage::Array{Float64}`: `0` or `1` per sample for a line; the port word per sample for a port or grouped lines.

# Returns
- `ret::Int`: The number of samples written to the task.
"""
function DAQInterface.setvoltage(daq::NIdaq, t::NIDAQmx.DOTask, voltage::Array{Float64})
    channels = NIDAQmx.physical_channel_names(t)
    words = if ndims(voltage) == 1
        UInt32[do_port_word(channels, v) for v in voltage]
    else
        ndims(voltage) == 2 && size(voltage, 2) == length(channels) || throw(ArgumentError(
            "setvoltage(::NIdaq, ::DOTask, values): a matrix of values is samples x channels; the task has " *
            "$(length(channels)) channels, the matrix is $(join(size(voltage), " x "))"))
        UInt32[do_port_word([channels[c]], voltage[i, c]) for i in axes(voltage, 1), c in axes(voltage, 2)]
    end
    write(t, words; auto_start=true)
end

"""
    readvoltage(daq::NIdaq,t::NIDAQmx.AITask)

Read the voltage of an analog input task.

# Arguments
- `daq::NIdaq`: A NIdaq type.
- `t::NIDAQmx.AITask`: An `NIDAQmx.AITask`.

# Returns
- `voltage::Float64`: The voltage read from the task, unit: volt.
"""
function DAQInterface.readvoltage(daq::NIdaq, t::NIDAQmx.AITask)
    return started_read(t)
end

# Start the task, read one sample, stop it. A read that throws still stops the task, and keeps its own error if the
# stop is refused too.
function started_read(t::NIDAQmx.DAQTask)
    NIDAQmx.start!(t)
    value = try
        NIDAQmx.read_scalar(t)
    catch
        try
            NIDAQmx.stop!(t)
        catch
        end
        rethrow()
    end
    NIDAQmx.stop!(t)
    return value
end

"""
    di_level(channels::Vector{String}, word::Integer) -> Float64

What `readvoltage` returns for a digital input task whose channels are on the physical lines or ports `channels`
(`NIDAQmx.physical_channel_names`), given the word `DAQmxReadDigitalScalarU32` read. Digital scalar reads are port
format, as writes are (see [`do_port_word`](@ref)): bit `n` is line `n` of the port, even when the task holds a single
line, so a high `.../port0/line3` reads as `8`. For one channel on exactly one line (`.../portN/lineK`, see
[`single_line`](@ref)) the level is bit `K`, `0.0` or `1.0`. Anything else (a port-wide task, several lines grouped
into one channel, more than one channel) gets the word as read. The read-side port format is NI's documentation,
confirmed on hardware under Linux and not yet checked on Windows; the archive's
`NationalInstruments/SDK/nidaqmx/BINDING.md`, "Digital lines", records what was seen.
"""
function di_level(channels::Vector{String}, word::Integer)
    if length(channels) == 1
        line = single_line(channels[1])
        line === nothing || return Float64((word >> line) & 1)
    end
    return Float64(word)
end

"""
    readvoltage(daq::NIdaq,t::NIDAQmx.DITask)

Read the state of a digital input task: for a single-line task the line's level, `0` or `1`; for a port-wide task, or
several lines grouped into one channel, the port word. See [`di_level`](@ref).

# Arguments
- `daq::NIdaq`: A NIdaq type.
- `t::NIDAQmx.DITask`: An `NIDAQmx.DITask`.

# Returns
- `voltage::Float64`: `0` or `1` for a line task; the port word for a port task or grouped lines.
"""
function DAQInterface.readvoltage(daq::NIdaq, t::NIDAQmx.DITask)
    word = started_read(t)
    return di_level(NIDAQmx.physical_channel_names(t), word)
end

"""
    deletetask(daq::NIdaq,t::NIDAQmx.DAQTask)

Delete a task.

# Arguments
- `daq::NIdaq`: A NIdaq type.
- `t::NIDAQmx.DAQTask`: An NIDAQmx task.
"""
function DAQInterface.deletetask(daq::NIdaq, t::NIDAQmx.DAQTask)
    NIDAQmx.clear!(t)
end

"""
    export_state(daq::NIdaq)
"""
function export_state(daq::NIdaq)
    attributes = Dict("unique_id" => daq.unique_id)
    data = nothing
    children = Dict()
    return attributes, data, children
end

"""
    initialize(daq::NIdaq)

No-op. NI-DAQmx tasks are created and deleted per operation via `createtask`
and `deletetask`, so `NIdaq` has no persistent hardware connection to open.
"""
function initialize(daq::NIdaq)
    return nothing
end

"""
    shutdown(daq::NIdaq)

No-op. NI-DAQmx tasks are created and deleted per operation via `createtask`
and `deletetask`, so `NIdaq` has no persistent hardware connection to close.
"""
function shutdown(daq::NIdaq)
    return nothing
end
