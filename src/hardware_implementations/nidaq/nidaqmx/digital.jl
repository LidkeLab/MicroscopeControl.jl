# Digital channels.

"""
    add_di_chan!(task::DITask, lines; line_grouping = ChannelPerLine, name = "")

Add digital input lines (`"Dev1/port0/line0:7"` or a port, `"Dev1/port0"`) to the task (`DAQmxCreateDIChan`).
`ChannelPerLine` makes a channel per line, `ChannelForAllLines` one channel for them all.
"""
function add_di_chan!(task::DITask, lines::AbstractString;
                      line_grouping::LineGrouping = ChannelPerLine, name::AbstractString = "")
    @check DAQmxCreateDIChan(task, String(lines), String(name), _val(line_grouping))
    return task
end

"""
    add_do_chan!(task::DOTask, lines; line_grouping = ChannelPerLine, name = "")

Add digital output lines to the task (`DAQmxCreateDOChan`); see [`add_di_chan!`](@ref).
"""
function add_do_chan!(task::DOTask, lines::AbstractString;
                      line_grouping::LineGrouping = ChannelPerLine, name::AbstractString = "")
    @check DAQmxCreateDOChan(task, String(lines), String(name), _val(line_grouping))
    return task
end

"""
    DITask(lines; kwargs...) -> DITask

A new digital input task on `lines`; `kwargs` go to [`add_di_chan!`](@ref). If the lines are refused, the task is
cleared before the error is rethrown; if the clear is refused too, a [`TaskNotCleared`](@ref) carries the task.
"""
DITask(lines::AbstractString; kwargs...) = _with_channel(DITask(), t -> add_di_chan!(t, lines; kwargs...))

"""
    DOTask(lines; kwargs...) -> DOTask

A new digital output task on `lines`; `kwargs` go to [`add_do_chan!`](@ref). If the lines are refused, the task is
cleared before the error is rethrown; if the clear is refused too, a [`TaskNotCleared`](@ref) carries the task.
"""
DOTask(lines::AbstractString; kwargs...) = _with_channel(DOTask(), t -> add_do_chan!(t, lines; kwargs...))
