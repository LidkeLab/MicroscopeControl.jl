function initialize(stage::MCLStage)
    @info "Initializing stage"
    stage.id == 0 || return stage.id    # a live handle is kept, not asked for again
    handle = inithandle(stage)

    if handle > 0
        # Madlib keeps a handle until it is released, so one taken here is released if the reads below fail.
        try
            # Set stage range
            StageInterface.getrange(stage)
            # Start the targets at where the stage is: the panel's step buttons move to (targ_x, targ_y, targ_z),
            # so a target left at 0.0 would drive the other two axes there on the first step.
            stage.targ_x, stage.targ_y, stage.targ_z = StageInterface.getposition(stage)
        catch
            releasehandle(stage)
            rethrow()
        end
    else
        @error "Stage failed to initialize"
    end

    return handle
end

function shutdown(stage::MCLStage)
    @info "Shutting down stage"
    releasehandle(stage)
    return nothing
end

function StageInterface.move(stage::MCLStage, x::Float64, y::Float64, z::Float64)
    @info "Stage moving to position: " * string(x) * ", " * string(y) * ", " * string(z)

    errcodex = singlewrite(stage, 1, x)
    errcodey = singlewrite(stage, 2, y)
    errcodez = singlewrite(stage, 3, z)

    return (errcodex, errcodey, errcodez)
end

"""
    move_to_z(stage::MCLStage, z::Float64) -> String

Write axis 3 (Z) to `z` (micrometers) with `singlewrite`, leaving X and Y alone, and return the status string
`"MCL_SUCCESS"`. The Z target `stage.targ_z` is recorded only on success; a write the library refuses throws
an `ErrorException` naming the Madlib error.
"""
function move_to_z(stage::MCLStage, z::Float64)
    @info "Z stage moving to position: " * string(z)

    return singlewrite(stage, 3, z)
end

"""
    get_z_position(stage::MCLStage) -> Float64

Read axis 3 (Z) with `singleread`, store it in `stage.real_z`, and return it (micrometers). A failed read
throws an `ErrorException` naming the Madlib error.
"""
function get_z_position(stage::MCLStage)
    @info "Getting Z stage position"

    return singleread(stage, 3)
end

function StageInterface.home(stage::MCLStage)
    @info "Homing stage"

    return StageInterface.move(stage, 0.0, 0.0, 0.0)
end

function StageInterface.stopmotion(stage::MCLStage)
    @error "STOP MOTION NOT IMPLEMENTED"
end

function StageInterface.getposition(stage::MCLStage)
    @info "Getting stage position"

    x = singleread(stage, 1)
    y = singleread(stage, 2)
    z = singleread(stage, 3)

    return (x, y, z)
end

function StageInterface.getrange(stage::MCLStage)
    @info "Getting stage range"

    getcalibration(stage, 1)
    getcalibration(stage, 2)
    getcalibration(stage, 3)

    return (stage.range_x, stage.range_y, stage.range_z)
end

"""
    export_state(stage::MCLStage)

Read the connected stage's position through `getposition`, without moving it. `position_fresh::Bool` is true
only when this read succeeds. If disconnected or the read throws, warn once with the error and export the
last-read position; an acquisition save is not interrupted.
"""
function export_state(stage::MCLStage)
    position, position_fresh = StageInterface._export_position(stage, (stage.real_x, stage.real_y, stage.real_z)) do
        StageInterface.getposition(stage)
        (stage.real_x, stage.real_y, stage.real_z)
    end
    attributes = Dict{String, Any}(
        "stage_label" => stage.stagelabel,
        "units" => stage.units,
        "id" => stage.id,
        "dimensions" => stage.dimensions,
        "position_fresh" => position_fresh,
        "connected" => stage.connectionstatus,
        "position_x" => position[1],
        "position_y" => position[2],
        "position_z" => position[3],
        "target_x" => stage.targ_x,
        "target_y" => stage.targ_y,
        "target_z" => stage.targ_z,
        "range_x" => collect(stage.range_x),
        "range_y" => collect(stage.range_y),
        "range_z" => collect(stage.range_z)
    )
    
    data = nothing
    children = Dict{String, Any}()

    return attributes, data, children
end