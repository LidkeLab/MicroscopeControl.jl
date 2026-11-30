function initialize(stage::SimStage2d)
    #function to initialize stage
    @debug "Initializing stage..."
    stage.connectionstatus = true
end

function shutdown(stage::SimStage2d)
    #function to shutdown stage
    @debug "Shutting down stage..."
    stage.connectionstatus = false
end

function StageInterface.move(stage::SimStage2d, x::Float64, y::Float64)
    #function to move stage to a position
    @debug "Moving stage to position ($x, $y)..."
    stage.targ_x = x
    stage.targ_y = y
end

function StageInterface.getposition(stage::SimStage2d)
    #function to get stage position
    @debug "Getting stage position..."
    stage.real_x = stage.targ_x
    stage.real_y = stage.targ_y
end

function StageInterface.getrange(stage::SimStage2d)
    #function to get stage range
    @debug "Getting stage range..."
    return (stage.range_x, stage.range_y)
end

function StageInterface.stopmotion(stage::SimStage2d)
    #function to stop stage motion
    @debug "Stopping stage motion..."
    # Implementation depends on the specific stage API
end

function StageInterface.home(stage::SimStage2d)
    #function to move stage to home position
    @debug "Moving stage to home position..."
    stage.real_x = 0.0
    stage.real_y = 0.0
end

function StageInterface.servo(stage::SimStage2d, xtoggle::Bool, ytoggle::Bool)
    #function to set stage servo state
    @debug "Setting stage servo state..."
    stage.servostatus = (xtoggle, ytoggle)
end

function StageInterface.driftcorrection(stage::SimStage2d, xtoggle::Bool, ytoggle::Bool)
    #function to set stage drift correction state
    @debug "Setting stage drift correction state..."
    stage.driftcorrectionstatus = (xtoggle, ytoggle)
end

"""
    export_state(stage::SimStage2d)

Refresh the simulated position through `getposition` and export it. `position_fresh::Bool` is always true,
including when the simulated stage is disconnected; no hardware is involved.
"""
function export_state(stage::SimStage2d)
    StageInterface.getposition(stage)
    attributes = Dict{String, Any}(
        "label" => stage.label,
        "id" => stage.id,
        "dimensions" => stage.dimensions,
        "position_fresh" => true,
        "position_x" => stage.real_x,
        "position_y" => stage.real_y,
        "target_x" => stage.targ_x,
        "target_y" => stage.targ_y,
        "range_x" => isa(stage.range_x, Tuple) ? collect(stage.range_x) : stage.range_x,
        "range_y" => isa(stage.range_y, Tuple) ? collect(stage.range_y) : stage.range_y,
        "connected" => stage.connectionstatus,
        "servo_status_x" => stage.servostatus[1],
        "servo_status_y" => stage.servostatus[2],
        "drift_correction_status_x" => stage.driftcorrectionstatus[1],
        "drift_correction_status_y" => stage.driftcorrectionstatus[2]
    )
    data = nothing
    children = Dict{String, Any}()

    return attributes, data, children
end