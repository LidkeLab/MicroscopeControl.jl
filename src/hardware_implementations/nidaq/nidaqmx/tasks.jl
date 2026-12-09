# Task lifecycle and task queries.

"""
    start!(task::DAQTask)

Start the task (`DAQmxStartTask`).
"""
function start!(task::DAQTask)
    @check DAQmxStartTask(task)
    return nothing
end

"""
    stop!(task::DAQTask)

Stop the task (`DAQmxStopTask`); it keeps its configuration and can be started again.
"""
function stop!(task::DAQTask)
    @check DAQmxStopTask(task)
    return nothing
end

"""
    clear!(task::DAQTask)

Release the task in NI-DAQmx (`DAQmxClearTask`) and set its handle to `C_NULL`. Clearing a cleared task does
nothing. If NI refuses, the handle is kept, so a later `clear!` or the finalizer can try again.
"""
function clear!(task::DAQTask)
    if task.handle != C_NULL
        @check DAQmxClearTask(task)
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
    @check DAQmxWaitUntilTaskDone(task, Float64(timeout))
    return nothing
end

"""
    is_done(task::DAQTask) -> Bool

Whether the task has finished (`DAQmxIsTaskDone`).
"""
function is_done(task::DAQTask)
    done = Ref{bool32}(0)
    @check DAQmxIsTaskDone(task, done)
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
    @check DAQmxTaskControl(task, _TASK_ACTIONS[action])
    return nothing
end

"""
    num_channels(task::DAQTask) -> Int

How many virtual channels the task holds.
"""
function num_channels(task::DAQTask)
    n = Ref{uInt32}(0)
    @check DAQmxGetTaskNumChans(task, n)
    return Int(n[])
end

"""
    task_name(task::DAQTask) -> String

The task's name as NI-DAQmx holds it.
"""
task_name(task::DAQTask) = _get_string((buf, n) -> DAQmxGetTaskName(task, buf, n))

"""
    TaskNotCleared <: Exception

Thrown by a convenience constructor (`AITask(channel)`, `DOTask(lines)`, `CITask(counter)`, ...) when NI refused the
channel and then refused to clear the task made for it. `task` is still allocated in NI-DAQmx: clear it later with
[`clear!`](@ref) (its finalizer also tries). `cause` is the channel's error, `clear_error` the clear's.
"""
struct TaskNotCleared <: Exception
    task::DAQTask
    cause::Any
    clear_error::Any
end

function Base.showerror(io::IO, e::TaskNotCleared)
    print(io, "TaskNotCleared: the channel was refused (", sprint(showerror, e.cause),
          "), and the task made for it could not be cleared (", sprint(showerror, e.clear_error),
          "); the task is still allocated and is in the error's `task` field")
end

# Add a channel to a new task; on failure clear the task, then rethrow the channel's error. A clear that fails too
# throws TaskNotCleared with the task, so the caller can clear it later.
function _with_channel(task::DAQTask, add!)
    try
        add!(task)
    catch e
        try
            clear!(task)
        catch clear_error
            throw(TaskNotCleared(task, e, clear_error))
        end
        rethrow()
    end
    return task
end

_split_list(s::AbstractString) = String[strip(x) for x in split(s, ",") if !isempty(strip(x))]

"""
    channel_names(task::DAQTask) -> Vector{String}

The task's virtual channel names, one entry per virtual channel: each the name assigned when the channel was made,
or its physical name if none was. NI may answer consecutive names compressed into a range (`gate0:1` for `gate0` and
`gate1`); the range is expanded as the device lists are, as nidaqmx-python expands this same property.
"""
channel_names(task::DAQTask) =
    _expand_channels(_split_list(_get_string((buf, n) -> DAQmxGetTaskChannels(task, buf, n))))

"""
    physical_channel_names(task::DAQTask) -> Vector{String}

The physical channel behind each of the task's virtual channels, in the order of [`channel_names`](@ref)
(`DAQmxGetPhysicalChanName`): `"Dev1/port0/line1"` for a line channel named `"shutter"`.
"""
physical_channel_names(task::DAQTask) =
    [_get_string((buf, n) -> DAQmxGetPhysicalChanName(task, String(ch), buf, n)) for ch in channel_names(task)]

"""
    device_names(task::DAQTask) -> Vector{String}

The devices the task uses.
"""
device_names(task::DAQTask) = _split_list(_get_string((buf, n) -> DAQmxGetTaskDevices(task, buf, n)))
