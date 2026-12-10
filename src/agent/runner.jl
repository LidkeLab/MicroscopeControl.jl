# The one job slot: a job is a function run in its own task on the body thread, one at a time.

"""
    CommandRunner()

One job slot on the body thread. `busy` is an `Observable{Bool}`, true while a job runs (a surface can listen to
it); `name`, `t0` and `task` describe the last job started, `gen` counts the jobs started, and once `closed` is set
no job starts. Jobs start through [`start_job!`](@ref).
"""
mutable struct CommandRunner
    busy::Observable{Bool}
    name::Symbol
    t0::Float64
    task::Union{Nothing,Task}
    gen::Int
    closed::Bool
end
CommandRunner() = CommandRunner(Observable(false), :none, 0.0, nothing, 0, false)

"""
    start_job!(runner, name::Symbol, job::Function) -> Union{Task,Symbol}

Run `job()` in a new task on the body thread, one job at a time: returns `:closed` once the runner is closed,
`:busy` while a job runs, and otherwise the `Task` it created for this job, after yielding once so the job has
started. A job that throws is logged with `@error`, never rethrown; `runner.busy` turns false when it ends either
way. A `busy` listener that throws as the job starts rolls the start back (`busy` false again, nothing started, the
listener's error rethrown); one that throws as it ends is logged and cannot keep the slot busy. Body thread only
([`OffThread`](@ref) elsewhere).
"""
function start_job!(r::CommandRunner, name::Symbol, job::Function)::Union{Task,Symbol}
    _on_thread1("start_job!")
    r.closed && return :closed
    r.busy[] && return :busy
    before = (r.name, r.t0)
    r.name, r.t0 = name, time()
    try
        r.busy[] = true                           # its listeners run here
    catch
        r.name, r.t0 = before
        _set_busy!(r, false)
        rethrow()
    end
    r.gen += 1
    t = @async try
        job()
    catch e
        @error "job failed" command = name exception = (e, catch_backtrace())
    finally
        _set_busy!(r, false)
    end
    r.task = t
    yield()
    return t                                      # this job's task, whatever a listener started meanwhile
end

# Set `busy` and notify its listeners. `busy` holds the value even when a listener throws; the throw is logged.
function _set_busy!(r::CommandRunner, v::Bool)::Nothing
    try
        r.busy[] = v
    catch e
        @error "a busy listener failed" exception = (e, catch_backtrace())
    end
    return nothing
end

"""
    JobRecord(; id, name, args=Dict{Symbol,Any}(), t0=time(), t1=NaN, state=:running, message="")

One job's record, for status replies: its `id`, the command `name` and `args`, its start and end times `t0` and
`t1` (`NaN` while it runs), its `state` (`:running`, then `:done`, `:aborted` or `:failed`) and a `message` saying
why it failed or was aborted.
"""
mutable struct JobRecord
    id::Int
    name::Symbol
    args::Dict{Symbol,Any}
    t0::Float64
    t1::Float64
    state::Symbol
    message::String
end
JobRecord(; id::Integer, name::Symbol, args::AbstractDict=Dict{Symbol,Any}(), t0::Real=time(), t1::Real=NaN,
        state::Symbol=:running, message::AbstractString="") =
    JobRecord(Int(id), name, Dict{Symbol,Any}(args), Float64(t0), Float64(t1), state, String(message))
