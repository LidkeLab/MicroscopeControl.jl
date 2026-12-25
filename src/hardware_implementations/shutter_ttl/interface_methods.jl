"""
    initialize(sh::ShutterTTL)

Close the shutter: command the line low. Tasks are created per operation, so
there is no persistent connection to open.
"""
function initialize(sh::ShutterTTL)
    close_shutter(sh)
    return nothing
end

# Both commands. One that throws may have put its level on the line (the write went through and the clearing of its task
# failed), and so may one that has not returned, so what the shutter was last told is not known until it has.
function _command!(sh::ShutterTTL, open::Bool)
    lock(sh.lock) do
        sh.is_open_requested = nothing
        NIDAQcard.write_line(sh.daq, "DO", sh.channel, open ? 1.0 : 0.0)
        sh.is_open_requested = open
    end
    return nothing
end

"""
    open_shutter(sh::ShutterTTL)

Open the shutter: drive the line high. `sh.is_open_requested` becomes `true` once
the write and the clearing of its task have both returned; until then, and if either throws, it is `nothing`, not known:
the line may be high.
"""
open_shutter(sh::ShutterTTL) = _command!(sh, true)

"""
    close_shutter(sh::ShutterTTL)

Close the shutter: drive the line low. `sh.is_open_requested` becomes `false`
once the write and the clearing of its task have both returned; until then, and if either throws, it is `nothing`, not known.
"""
close_shutter(sh::ShutterTTL) = _command!(sh, false)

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

`(attributes, nothing, children)` with `unique_id`, `channel` and, when the last
command completed, `is_open_requested` (its write and the clearing of
its task both returned; the driver has no readback). Before the first command, during one, and after one that threw, there is
no such attribute.
"""
function export_state(sh::ShutterTTL)
    attributes = Dict{String,Any}(
        "unique_id" => sh.unique_id,
        "channel"   => sh.channel,
    )
    requested = sh.is_open_requested           # read once: another task may be commanding the shutter
    requested === nothing || (attributes["is_open_requested"] = requested)
    return attributes, nothing, Dict{String,Any}()
end
