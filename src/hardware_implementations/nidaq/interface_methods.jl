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
    taskfunctions

A dictionary defines types of corresponding task types.
`tasktype`: "AI","AO","DI","DO"
"""
taskfunctions = Dict{String,Type}(
    "AI" => NIDAQmx.AITask,
    "AO" => NIDAQmx.AOTask,
    "DI" => NIDAQmx.DITask,
    "DO" => NIDAQmx.DOTask,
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

# Allocate an analog task and add one voltage channel with the range [lo, hi]. A refused channel clears the task it was
# to go in before the error is rethrown; a task that cannot be cleared either is handed back in `UnreleasedTask`.
function ranged_task(alloc, add!, channel::String, lo::Float64, hi::Float64)
    task = alloc()
    try
        add!(task, channel, lo, hi)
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

"""
    createtask(daq::NIdaq,tasktype::String,channel::String; min_val=nothing, max_val=nothing)

Create a task of a given task type and channel.

# Arguments
- `daq::NIdaq`: A NIdaq type.
- `tasktype::String`: A task type. Options are "AI","AO","DI","DO".
- `channel::String`: A channel name, obtained from `showchannels`.
- `min_val`, `max_val`: for "AI" and "AO", the voltage range to create the channel with, both or neither
  (`ArgumentError` otherwise, and for "DI"/"DO"). They go to NI-DAQmx as given, so NI-DAQmx refuses a range the
  device lacks (error -200077 for 0-10 V on a USB-6008) rather than the driver choosing another. With neither,
  the driver queries the device: the last range it lists for "AI", the first for "AO".

# Returns
- `t::NIDAQmx.DAQTask`: the task, an `NIDAQmx.AITask`, `AOTask`, `DITask` or `DOTask`.

NI-DAQmx failures throw `NIDAQmx.DAQmxError`, with NI's code and message. A channel NI-DAQmx refuses leaves no task
behind.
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
            isempty(ranges) && return NIDAQmx.AITask(channel)
            min_val, max_val = ranges[end, :]
        end
        return ranged_task(ai_alloc, ai_add!, channel, Float64(min_val), Float64(max_val))
    elseif tasktype == "AO"
        if !ranged
            # Query the device's AO voltage ranges and use the first (typically only) one.
            ranges = NIDAQmx.ao_voltage_ranges(device)
            isempty(ranges) && return NIDAQmx.AOTask(channel)
            min_val, max_val = ranges[1, :]
        end
        return ranged_task(ao_alloc, ao_add!, channel, Float64(min_val), Float64(max_val))
    elseif tasktype == "DI"
        return NIDAQmx.DITask(channel)
    elseif tasktype == "DO"
        return NIDAQmx.DOTask(channel)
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
- `channel::String`: A channel name, obtained from `showchannels`.
"""
function DAQInterface.addchannel!(daq::NIdaq, t::NIDAQmx.DAQTask, tasktype::String, channel::String)
    if tasktype == "AI"
        NIDAQmx.add_ai_voltage!(t, channel)
    elseif tasktype == "AO"
        NIDAQmx.add_ao_voltage!(t, channel)
    elseif tasktype == "DI"
        NIDAQmx.add_di_chan!(t, channel)
    elseif tasktype == "DO"
        NIDAQmx.add_do_chan!(t, channel)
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

The `UInt32` to hand `DAQmxWriteDigitalScalarU32` for a digital output task
holding `channels`, given a requested `value`.

Digital scalar writes are **port format**: bit `n` is line `n` of the port,
even when the task holds a single line. So a task on `Dev1/port0/line1`
written with `1` drives nothing — bit 0 is line 0, which is not in the task.
Only line 0 ever worked. Confirmed on hardware (NI-DAQmx 23.5, USB-6008): a
TTL shutter on `port0/line1` did not respond to `1`, and did respond to `2`.

So the word depends on what the task actually holds:
- one **line** channel (`.../portN/lineK`) — the value is a level, and the
  word is `UInt32(value != 0) << K`. Any value other than `0` or `1` is
  rejected: it is almost certainly a caller pre-shifting to work around this
  very defect, and shifting it again would drive a *different* line.
- one **port** channel (`.../portN`) — the value is already a port word and is
  passed through. The old behaviour was correct for this case.
- more than one channel — rejected. A single scalar across several lines is
  ambiguous, and guessing is what produced the defect.

This is split out from `setvoltage` so it can be tested without a DAQ.
"""
function do_port_word(channels::Vector{String}, value::Float64)
    length(channels) == 1 || error(
        "setvoltage(::NIdaq, ::DOTask, value): the task holds $(length(channels)) channels " *
        "($(join(channels, ", "))). A single scalar across several digital lines is ambiguous; " *
        "use one task per line, or write the port word to a port-wide task.")
    channel = channels[1]
    line = match(r"/line(\d+)$", channel)
    port = match(r"/port\d+$", channel)
    if line === nothing && port === nothing
        # NOT a fallback to port semantics. `NIDAQmx.channel_names` returns
        # VIRTUAL names, which NI-DAQmx lets you assign independently of the
        # physical line, and this driver does not look the physical line up
        # (NI's DAQmxGetPhysicalChanName would). So a
        # task on line 1 named "shutter" is indistinguishable here from a
        # port-wide task -- and guessing "port" would silently reproduce the
        # very defect this function exists to fix. A line range
        # (`.../line0:3`) lands here too, and one scalar across a range needs a
        # grouping policy this driver does not have. Refuse instead.
        error("setvoltage(::NIdaq, ::DOTask, value): cannot tell what \"$(channel)\" addresses. " *
              "Digital scalar writes are port format (bit n = line n), so the value to send " *
              "depends on whether the task holds one line or a whole port, and this name is " *
              "neither `.../portN/lineK` nor `.../portN`. It is probably a custom virtual " *
              "channel name or a line range; this driver reads the task's channel names, not " *
              "their physical lines. Create the task with the physical channel string, one " *
              "line per task. `createtask(daq, \"DO\", channel)` does that.")
    end
    if port !== nothing
        # A port-wide task: the caller's value IS the port word.
        return UInt32(value)
    end
    m = line
    (value == 0 || value == 1) || error(
        "setvoltage(::NIdaq, ::DOTask, value): $(channel) is a single line, so value must be " *
        "0 or 1, got $(value). If you are pre-shifting a port word to work around digital " *
        "writes not reaching lines above line 0, stop: that is fixed, and shifting again would " *
        "drive a different line.")
    return UInt32(value != 0) << parse(Int, m.captures[1])
end

"""
    setvoltage(daq::NIdaq,t::NIDAQmx.DOTask,voltage::Float64)

Set the state of a digital output task. For a single-line task `voltage` is a
level, `0` or `1`; for a port-wide task it is the port word. See
[`do_port_word`](@ref), which explains why those differ.

# Arguments
- `daq::NIdaq`: A NIdaq type.
- `t::NIDAQmx.DOTask`: An `NIDAQmx.DOTask`.
- `voltage::Float64`: `0` or `1` for a line task; the port word for a port task.

# Returns
- `ret::Int`: The number of samples written to the task.
"""
function DAQInterface.setvoltage(daq::NIdaq, t::NIDAQmx.DOTask, voltage::Float64)
    NIDAQmx.write_scalar(t, do_port_word(NIDAQmx.channel_names(t), voltage); auto_start=true)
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

Set the voltage of a digital output task with an array of values.

# Arguments
- `daq::NIdaq`: A NIdaq type.
- `t::NIDAQmx.DOTask`: An `NIDAQmx.DOTask`.
- `voltage::Array{Float64}`: The voltages to set (0 or 1).

# Returns
- `ret::Int`: The number of samples written to the task.
"""
function DAQInterface.setvoltage(daq::NIdaq, t::NIDAQmx.DOTask, voltage::Array{Float64})
    write(t, UInt8.(voltage); auto_start=true)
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
    NIDAQmx.start!(t)
    voltage = NIDAQmx.read_scalar(t)
    NIDAQmx.stop!(t)
    return voltage
end

"""
    di_level(channels::Vector{String}, word::Integer) -> Float64

What `readvoltage` returns for a digital input task holding `channels`, given the word `DAQmxReadDigitalScalarU32`
read. Digital scalar reads are port format, as writes are (see [`do_port_word`](@ref)): bit `n` is line `n` of the
port, even when the task holds a single line, so a high `.../port0/line3` reads as `8`. For one line channel
(`.../portN/lineK`) the level is bit `K`, `0.0` or `1.0`. Anything else (a port-wide task, a custom virtual name, more
than one channel) gets the word as read, as before.
"""
function di_level(channels::Vector{String}, word::Integer)
    if length(channels) == 1
        m = match(r"/line(\d+)$", channels[1])
        m === nothing || return Float64((word >> parse(Int, m.captures[1])) & 1)
    end
    return Float64(word)
end

"""
    readvoltage(daq::NIdaq,t::NIDAQmx.DITask)

Read the state of a digital input task: for a single-line task the line's level, `0` or `1`; for a port-wide task the
port word. See [`di_level`](@ref).

# Arguments
- `daq::NIdaq`: A NIdaq type.
- `t::NIDAQmx.DITask`: An `NIDAQmx.DITask`.

# Returns
- `voltage::Float64`: `0` or `1` for a line task; the port word for a port task.
"""
function DAQInterface.readvoltage(daq::NIdaq, t::NIDAQmx.DITask)
    NIDAQmx.start!(t)
    word = NIDAQmx.read_scalar(t)
    NIDAQmx.stop!(t)
    return di_level(NIDAQmx.channel_names(t), word)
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
