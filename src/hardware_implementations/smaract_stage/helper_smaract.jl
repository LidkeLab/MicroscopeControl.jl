
function _check!(errcode::SA_CTL_Result_t; msg::String = "Operation failed")
    if errcode != SA_CTL_ERROR_NONE
        sdk_msg = unsafe_string(SA_CTL_GetResultInfo(errcode))
        error("$msg  [SDK: $sdk_msg  (0x$(string(errcode, base=16)))]")
    end
end

# Property read/write convenience wrappers
function _get_i32(stage::MCS2Stage, ch::Int32, pkey)
    val = Ref{Int32}()
    _check!(SA_CTL_GetProperty_i32(stage.dHandle[], ch, pkey, val, Ref{Csize_t}(1)),
            msg = "GetProperty_i32 ch=$ch pkey=0x$(string(pkey,base=16))")
    return val[]
end

function _get_i64(stage::MCS2Stage, ch::Int32, pkey)
    val = Ref{Int64}()
    _check!(SA_CTL_GetProperty_i64(stage.dHandle[], ch, pkey, val, Ref{Csize_t}(1)),
            msg = "GetProperty_i64 ch=$ch pkey=0x$(string(pkey,base=16))")
    return val[]
end

function _set_i32(stage::MCS2Stage, ch::Int32, pkey, value::Int32)
    _check!(SA_CTL_SetProperty_i32(stage.dHandle[], ch, pkey, value),
            msg = "SetProperty_i32 ch=$ch pkey=0x$(string(pkey,base=16))")
end

function _set_i64(stage::MCS2Stage, ch::Int32, pkey, value::Int64)
    _check!(SA_CTL_SetProperty_i64(stage.dHandle[], ch, pkey, value),
            msg = "SetProperty_i64 ch=$ch pkey=0x$(string(pkey,base=16))")
end

# Query current position from hardware and update stage struct

"""
    query_positions!(stage::MCS2Stage) -> nothing

Read the current position of every connected channel from the controller (property `POSITION`, picometers)
into `stage.pos_pm` and log them in micrometers. Channels with `stage.connected[i] == false` are skipped.
Throws an `ErrorException` carrying the SDK message if a read fails.
"""
function query_positions!(stage::MCS2Stage)
    for (i, ch) in enumerate(stage.channel_ids)
        stage.connected[i] || continue   # skip channels with no positioner
        stage.pos_pm[i] = _get_i64(stage, ch, SA_CTL_PKEY_POSITION)
    end
    @info "Positions (µm): $(round.(stage.pos_pm ./ 1e6, digits=3))"
end

# Query and cache channel state flags

function query_channel_states!(stage::MCS2Stage)
    for (i, ch) in enumerate(stage.channel_ids)
        stage.connected[i] || continue   # skip channels with no positioner
        state = _get_i32(stage, ch, SA_CTL_PKEY_CHANNEL_STATE)
        stage.is_calibrated[i] = (state & SA_CTL_CH_STATE_BIT_IS_CALIBRATED) != 0
        stage.is_referenced[i] = (state & SA_CTL_CH_STATE_BIT_IS_REFERENCED)  != 0
    end
end

# Set velocity and acceleration

"""
    set_velocity!(stage::MCS2Stage, vel_pm_s::Int64) -> nothing

Set the move velocity of every connected channel to `vel_pm_s` picometers per second (1 mm/s is
`1_000_000_000`) and record it in `stage.velocity_pm_s`. One value is applied to all channels; it is not
range-checked here. Throws an `ErrorException` carrying the SDK message if the controller rejects it.
"""
function set_velocity!(stage::MCS2Stage, vel_pm_s::Int64)
    for (i, ch) in enumerate(stage.channel_ids)
        stage.connected[i] || continue   # skip channels with no positioner
        _set_i64(stage, ch, SA_CTL_PKEY_MOVE_VELOCITY, vel_pm_s)
        stage.velocity_pm_s[i] = vel_pm_s
    end
    @info "Velocity set to $(vel_pm_s / 1e9) mm/s"
end

"""
    set_acceleration!(stage::MCS2Stage, accel_pm_s2::Int64) -> nothing

Set the move acceleration of every connected channel to `accel_pm_s2` picometers per second squared
(1 mm/s^2 is `1_000_000_000`) and record it in `stage.accel_pm_s2`. One value is applied to all channels; it
is not range-checked here. Throws an `ErrorException` carrying the SDK message if the controller rejects it.
"""
function set_acceleration!(stage::MCS2Stage, accel_pm_s2::Int64)
    for (i, ch) in enumerate(stage.channel_ids)
        stage.connected[i] || continue   # skip channels with no positioner
        _set_i64(stage, ch, SA_CTL_PKEY_MOVE_ACCELERATION, accel_pm_s2)
        stage.accel_pm_s2[i] = accel_pm_s2
    end
    @info "Acceleration set to $(accel_pm_s2 / 1e9) mm/s²"
end

# Referencing

"""
    find_reference!(stage::MCS2Stage, ch_index::Int; timeout_s::Float64=60.0) -> nothing

Run the controller's referencing (homing) move on channel `ch_index` (1-based index into
`stage.channel_ids`) with default referencing options (`0`), then poll the channel state every 0.1 s until
it is no longer referencing. A channel with no positioner attached logs a warning and returns. Sets
`stage.is_referenced[ch_index] = true` when the poll ends without reading the referenced bit back.
Throws an `ErrorException` if the start command fails or if `timeout_s` seconds (default 60) pass; on
timeout the referencing move is not stopped.
"""
function find_reference!(stage::MCS2Stage, ch_index::Int; timeout_s::Float64 = 60.0)
    ch = stage.channel_ids[ch_index]

    if !stage.connected[ch_index]
        @warn "Channel $ch has no positioner attached — skipping referencing."
        return
    end

    @info "Referencing channel $ch ..."

    # Default referencing options (0 = forward, no special flags)
    _set_i32(stage, ch, SA_CTL_PKEY_REFERENCING_OPTIONS, Int32(0))

    _check!(SA_CTL_Reference(stage.dHandle[], ch, Int32(0)),
            msg = "Failed to start referencing on channel $ch")
    stage.move_counts[ch_index] += 1

    t0 = time()
    while true
        state        = _get_i32(stage, ch, SA_CTL_PKEY_CHANNEL_STATE)
        referencing  = (state & SA_CTL_CH_STATE_BIT_REFERENCING) != 0
        referencing  || break
        time() - t0 > timeout_s && error("Referencing timeout on channel $ch after $(timeout_s)s")
        sleep(0.1)
    end

    stage.is_referenced[ch_index] = true
    @info "Channel $ch referenced."
end

# Command an absolute move of one channel; the only place that does. Returns the number of the move on that channel: once
# `stage.move_counts` says another, a later move has the channel, and the time limit of this one is not to stop it. A move
# that the controller refuses has no number: the one before it goes on.
function _start_move!(stage::MCS2Stage, ch_index::Int, target_pm::Int64)
    ch = stage.channel_ids[ch_index]
    # Always set MOVE_MODE before moving. Without this the device uses whatever mode was
    # last active, which could be relative or step mode — leading to completely wrong positions.
    _set_i32(stage, ch, SA_CTL_PKEY_MOVE_MODE, Int32(SA_CTL_MOVE_MODE_CL_ABSOLUTE))
    _check!(SA_CTL_Move(stage.dHandle[], ch, target_pm, Int32(0)),
            msg = "Move command failed on channel $ch")
    return stage.move_counts[ch_index] += 1
end

# Whether channel `ch_index` still moves in its move `number`.
_in_move(stage::MCS2Stage, ch_index::Int, number::Int) = stage.move_counts[ch_index] == number &&
    (_get_i32(stage, stage.channel_ids[ch_index], SA_CTL_PKEY_CHANNEL_STATE) & SA_CTL_CH_STATE_BIT_ACTIVELY_MOVING) != 0

# Start a task that polls the channels of `moves` (index => the number of its move) until none is in its move any more, and
# stops those that still are after `timeout_s` seconds.
function _watch_moves(stage::MCS2Stage, moves::Vector{Pair{Int,Int}}, timeout_s::Float64)
    t0 = time()
    @async while true
        filter!(((i, number),) -> _in_move(stage, i, number), moves)
        isempty(moves) && break
        if time() - t0 > timeout_s
            for (i, number) in moves     # asked again for each: a stop writes to the log, and meanwhile a later move can start
                stage.move_counts[i] == number && stop_channel!(stage, i)
            end
            # This runs inside the @async task: a thrown error would only
            # surface as a failed Task, so log it instead.
            @error "Move-all timeout after $(timeout_s)s — stop sent to the channels that were still in this move"
            break
        end
        sleep(0.05)
    end
end

# Absolute move for a single channel

function move_abs!(stage::MCS2Stage, ch_index::Int, target_pm::Int64;
                   timeout_s::Float64 = 30.0)
    ch = stage.channel_ids[ch_index]

    if !stage.connected[ch_index]
        @warn "Channel $ch has no positioner attached — move ignored."
        return
    end

    @info "Moving channel $ch to $(target_pm / 1e6) µm ..."
    number = _start_move!(stage, ch_index, target_pm)

    # Poll until not moving
    t0 = time()
    while true
        state  = _get_i32(stage, ch, SA_CTL_PKEY_CHANNEL_STATE)
        moving = (state & SA_CTL_CH_STATE_BIT_ACTIVELY_MOVING) != 0
        moving || break
        if time() - t0 > timeout_s
            stage.move_counts[ch_index] == number || error("Move timeout on channel $ch: a later move has it")
            stop_channel!(stage, ch_index)
            error("Move timeout on channel $ch — stop sent")
        end
        sleep(0.05)
    end

    # Refresh position
    stage.pos_pm[ch_index] = _get_i64(stage, ch, SA_CTL_PKEY_POSITION)
    @info "Channel $ch at $(stage.pos_pm[ch_index] / 1e6) µm"
end


"""
    move_all!(stage, targets_pm; timeout_s = 30.0)

Send an absolute move command to each CONNECTED channel that `targets_pm` has an entry for, read
the positions and return: the channels are still moving, and `stage.pos_pm` holds where they were
just after the commands. A task polls them until they stand, and stops those that still move
after `timeout_s` seconds: a channel that a later move has taken over is left to that one.
`targets_pm` is a vector of Int64 positions for the first channels of `stage.channel_ids`,
in their order: with two entries a third channel is sent nothing. Entries for disconnected channels
(e.g. channel 2 on an XY-only stage) are ignored.
"""
function move_all!(stage::MCS2Stage, targets_pm::Vector{Int64}; timeout_s::Float64 = 30.0)
    length(targets_pm) <= stage.n_channels ||
        error("targets_pm length $(length(targets_pm)) > n_channels $(stage.n_channels)")

    # Fire moves only for connected channels: index => the number of its move
    moves = Pair{Int,Int}[]
    try
        for i in eachindex(targets_pm)       # a channel without a target may be on its way somewhere
            stage.connected[i] || continue   # skip channels with no positioner
            push!(moves, i => _start_move!(stage, i, targets_pm[i]))
        end
    finally      # also when a channel refuses: those before it move
        _watch_moves(stage, moves, timeout_s)
    end

    # Refresh all positions
    query_positions!(stage)
end

# Stop a single channel
"""
    stop_channel!(stage, ch_index)

Immediately stops motion on one channel (1-based index). No-op if the
channel has no positioner attached.
"""
function stop_channel!(stage::MCS2Stage, ch_index::Int)
    stage.connected[ch_index] || return
    ch = stage.channel_ids[ch_index]
    SA_CTL_Stop(stage.dHandle[], ch, Int32(0))
    StageInterface.note_stopped!(stage, ch_index)
    @info "Stop sent to channel $ch"
end

"""
    stop_all!(stage)

Stops all CONNECTED channels.
"""
function stop_all!(stage::MCS2Stage)
    for (i, ch) in enumerate(stage.channel_ids)
        stage.connected[i] || continue   # skip channels with no positioner
        SA_CTL_Stop(stage.dHandle[], ch, Int32(0))
    end
    StageInterface.note_stopped!(stage)
    @info "Stop sent to all connected channels"
end
 
# Find physical travel range via end-stop detection
"""
    find_travel_range!(stage, ch_index; overshoot_pm=70_000_000_000, timeout_s=60.0)
 
Discovers the PHYSICAL travel range of one channel by driving it to each
mechanical end stop and recording where it actually stops.
 
This is different from `stage.min_pm` / `stage.max_pm`, which are SOFTWARE
limits (see SA_CTL_PKEY_RANGE_LIMIT_MIN/MAX in the manual). By default those
are 0/0 — "no software limit configured" — NOT "zero physical range". The
MCS2 has no limit-switch property to query directly; instead the controller
detects a mechanical end stop *while moving* and sets the
END_STOP_REACHED state bit.

 
"""
function find_travel_range!(stage::MCS2Stage, ch_index::Int;
                            overshoot_pm::Int64 = 70_000_000_000,
                            timeout_s::Float64 = 60.0)
    ch = stage.channel_ids[ch_index]
 
    if !stage.connected[ch_index]
        @warn "Channel $ch has no positioner attached — cannot find travel range."
        return (Int64(0), Int64(0))
    end
    if !stage.is_referenced[ch_index]
        error("Channel $ch is not referenced. Call find_reference!(stage, $ch_index) first.")
    end
 
    # --- Drive to negative end stop ----------------------------------------
    @info "Channel $ch: driving to negative end stop ..."
    _drive_to_endstop!(stage, ch_index, -overshoot_pm, timeout_s)
    min_pm = _get_i64(stage, ch, SA_CTL_PKEY_POSITION)
    @info "Channel $ch: negative end stop at $(min_pm / 1e6) µm"
 
    # --- Drive to positive end stop ----------------------------------------
    @info "Channel $ch: driving to positive end stop ..."
    _drive_to_endstop!(stage, ch_index, overshoot_pm, timeout_s)
    max_pm = _get_i64(stage, ch, SA_CTL_PKEY_POSITION)
    @info "Channel $ch: positive end stop at $(max_pm / 1e6) µm"
 
    range_mm = (max_pm - min_pm) / 1e9
    @info "Channel $ch: physical travel range ≈ $(range_mm) mm"
 
    # Update the stage struct with the discovered physical limits.
    stage.min_pm[ch_index] = min_pm
    stage.max_pm[ch_index] = max_pm
 
    return (min_pm, max_pm)
end
 
"""
    _drive_to_endstop!(stage, ch_index, target_pm, timeout_s)
 
Internal helper for `find_travel_range!`. Sends an absolute move to
`target_pm` (deliberately beyond the real travel range) and waits until
the channel stops — either because it arrived (won't happen here) or
because END_STOP_REACHED / MOVEMENT_FAILED was set.
 
Unlike `move_abs!`, this does NOT treat a stopped/failed move as an error —
hitting the end stop is the expected and desired outcome.
"""
function _drive_to_endstop!(stage::MCS2Stage, ch_index::Int, target_pm::Int64, timeout_s::Float64)
    ch = stage.channel_ids[ch_index]
    number = _start_move!(stage, ch_index, target_pm)
 
    t0 = time()
    while true
        stage.move_counts[ch_index] == number || error("Channel $ch: a later move ended the search for its end stop")
        state  = _get_i32(stage, ch, SA_CTL_PKEY_CHANNEL_STATE)
        moving = (state & SA_CTL_CH_STATE_BIT_ACTIVELY_MOVING) != 0
        moving || break
        if time() - t0 > timeout_s
            SA_CTL_Stop(stage.dHandle[], ch, Int32(0))
            error("Channel $ch: timed out finding end stop after $(timeout_s)s")
        end
        sleep(0.05)
    end
 
    SA_CTL_Stop(stage.dHandle[], ch, Int32(0))
end