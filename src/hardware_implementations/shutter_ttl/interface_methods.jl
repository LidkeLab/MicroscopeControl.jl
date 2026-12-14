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
the write and the clearing of its task have both returned; if either throws, it keeps its previous value.
"""
function open_shutter(sh::ShutterTTL)
    lock(sh.lock) do
        NIDAQcard.write_line(sh.daq, "DO", sh.channel, 1.0)
        sh.is_open_requested = true
    end
    return nothing
end

"""
    close_shutter(sh::ShutterTTL)

Close the shutter: drive the line low. `sh.is_open_requested` becomes `false`
once the write and the clearing of its task have both returned; if either throws, it keeps its previous value.
"""
function close_shutter(sh::ShutterTTL)
    lock(sh.lock) do
        NIDAQcard.write_line(sh.daq, "DO", sh.channel, 0.0)
        sh.is_open_requested = false
    end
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
command has completed, `is_open_requested` (the state of the last completed command, its write and the clearing of
its task both returned; the driver has no readback). Before the first there is no such attribute.
"""
function export_state(sh::ShutterTTL)
    attributes = Dict{String,Any}(
        "unique_id" => sh.unique_id,
        "channel"   => sh.channel,
    )
    sh.is_open_requested === nothing || (attributes["is_open_requested"] = sh.is_open_requested)
    return attributes, nothing, Dict{String,Any}()
end
