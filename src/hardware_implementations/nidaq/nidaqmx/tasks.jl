# Task lifecycle and task queries.

"""
    start!(task::DAQTask)

Start the task (`DAQmxStartTask`).
"""
function start!(task::DAQTask)
    @check DAQmxStartTask(task.handle)
    return nothing
end

"""
    stop!(task::DAQTask)

Stop the task (`DAQmxStopTask`); it keeps its configuration and can be started again.
"""
function stop!(task::DAQTask)
    @check DAQmxStopTask(task.handle)
    return nothing
end

"""
    clear!(task::DAQTask)

Release the task in NI-DAQmx (`DAQmxClearTask`) and set its handle to `C_NULL`. Clearing a cleared task does
nothing. If NI refuses, the handle is kept, so a later `clear!` or the finalizer can try again.
"""
function clear!(task::DAQTask)
    if task.handle != C_NULL
        @check DAQmxClearTask(task.handle)
        task.handle = C_NULL
    end
    return nothing
end

"""
    wait_until_done(task::DAQTask; timeout = -1.0)

Wait until the task has acquired or generated all its samples (`DAQmxWaitUntilTaskDone`). `timeout` in seconds;
`-1` waits without limit.
"""
function wait_until_done(task::DAQTask; timeout::Real = -1.0)
    @check DAQmxWaitUntilTaskDone(task.handle, Float64(timeout))
    return nothing
end

"""
    is_done(task::DAQTask) -> Bool

Whether the task has finished (`DAQmxIsTaskDone`).
"""
function is_done(task::DAQTask)
    done = Ref{bool32}(0)
    @check DAQmxIsTaskDone(task.handle, done)
    return done[] != 0
end

const _TASK_ACTIONS = Dict(
    :start => DAQmx_Val_Task_Start, :stop => DAQmx_Val_Task_Stop, :verify => DAQmx_Val_Task_Verify,
    :commit => DAQmx_Val_Task_Commit, :reserve => DAQmx_Val_Task_Reserve,
    :unreserve => DAQmx_Val_Task_Unreserve, :abort => DAQmx_Val_Task_Abort,
)

"""
    control!(task::DAQTask, action::Symbol)

Move the task through NI's state model (`DAQmxTaskControl`): `:start`, `:stop`, `:verify`, `:commit`, `:reserve`,
`:unreserve` or `:abort`. Another symbol throws an `ArgumentError`.
"""
function control!(task::DAQTask, action::Symbol)
    haskey(_TASK_ACTIONS, action) || throw(ArgumentError(
        "Unknown action: $action. Expected one of: $(join(sort!(collect(keys(_TASK_ACTIONS))), ", "))"))
    @check DAQmxTaskControl(task.handle, _TASK_ACTIONS[action])
    return nothing
end

"""
    num_channels(task::DAQTask) -> Int

How many virtual channels the task holds.
"""
function num_channels(task::DAQTask)
    n = Ref{uInt32}(0)
    @check DAQmxGetTaskNumChans(task.handle, n)
    return Int(n[])
end

"""
    task_name(task::DAQTask) -> String

The task's name as NI-DAQmx holds it.
"""
task_name(task::DAQTask) = _get_string((buf, n) -> DAQmxGetTaskName(task.handle, buf, n))

_split_list(s::AbstractString) = String[strip(x) for x in split(s, ",") if !isempty(strip(x))]

"""
    channel_names(task::DAQTask) -> Vector{String}

The task's virtual channel names: each the name assigned when the channel was made, or its physical name if none
was.
"""
channel_names(task::DAQTask) = _split_list(_get_string((buf, n) -> DAQmxGetTaskChannels(task.handle, buf, n)))

"""
    device_names(task::DAQTask) -> Vector{String}

The devices the task uses.
"""
device_names(task::DAQTask) = _split_list(_get_string((buf, n) -> DAQmxGetTaskDevices(task.handle, buf, n)))
