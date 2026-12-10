# Write the level that `open` names to the line, then record it as the requested state and clear the task. The state
# is recorded once the write has returned, so a failed clear leaves it true to what the line was told, and the clear's
# error reaches the caller. When the write fails, the task is still cleared, and the write's error is the one thrown.
function _command_line!(sh::ShutterTTL, open::Bool)
    t = NIDAQcard.createtask(sh.daq, "DO", sh.channel)
    try
        NIDAQcard.setvoltage(sh.daq, t, open ? 1.0 : 0.0)
    catch
        try
            NIDAQcard.deletetask(sh.daq, t)
        catch
        end
        rethrow()
    end
    sh.is_open_requested = open
    NIDAQcard.deletetask(sh.daq, t)
    return nothing
end

"""
    initialize(sh::ShutterTTL)

Close the shutter: command the line low. Tasks are created per operation, so
there is no persistent connection to open.
"""
function initialize(sh::ShutterTTL)
    close_shutter(sh)
    return nothing
end

"""
    open_shutter(sh::ShutterTTL)

Open the shutter: drive the line high. `sh.is_open_requested` becomes `true` once
the write has returned, even if clearing the task then throws.
"""
function open_shutter(sh::ShutterTTL)
    _command_line!(sh, true)
    return nothing
end

"""
    close_shutter(sh::ShutterTTL)

Close the shutter: drive the line low. `sh.is_open_requested` becomes `false`
once the write has returned, even if clearing the task then throws.
"""
function close_shutter(sh::ShutterTTL)
    _command_line!(sh, false)
    return nothing
end

"""
    shutdown(sh::ShutterTTL)

Command the line low, as [`close_shutter`](@ref) does. The driver has no
readback of the shutter's position, so it cannot confirm that the shutter closed.
"""
function shutdown(sh::ShutterTTL)
    close_shutter(sh)
    return nothing
end

"""
    export_state(sh::ShutterTTL)

`(attributes, nothing, children)` with `unique_id`, `channel` and, once a
command has been written, `is_open_requested` (the last commanded state; the
driver has no readback). Before the first command there is no such attribute.
"""
function export_state(sh::ShutterTTL)
    attributes = Dict{String,Any}(
        "unique_id" => sh.unique_id,
        "channel"   => sh.channel,
    )
    sh.is_open_requested === nothing || (attributes["is_open_requested"] = sh.is_open_requested)
    return attributes, nothing, Dict{String,Any}()
end
