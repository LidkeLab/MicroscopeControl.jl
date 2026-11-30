function initialize(stage::SimStage1d)
    #function to initialize stage
    @debug "Initializing stage..."
    stage.connectionstatus = true
end

function shutdown(stage::SimStage1d)
    #function to shutdown stage
    @debug "Shutting down stage..."
    stage.connectionstatus = false
end

function StageInterface.move(stage::SimStage1d, x::Float64)
    #function to move stage to a position
    @debug "Moving stage to position ($x)..."
    stage.targ_x = x
end

function StageInterface.getposition(stage::SimStage1d)
    #function to get stage position
    @debug "Getting stage position..."
    stage.real_x = stage.targ_x
end

function StageInterface.getrange(stage::SimStage1d)
    #function to get stage range
    @debug "Getting stage range..."
    return stage.range_x
end

function StageInterface.stopmotion(stage::SimStage1d)
    #function to stop stage motion
    @debug "Stopping stage motion..."
    # Implementation depends on the specific stage API
end

function StageInterface.home(stage::SimStage1d)
    #function to move stage to home position
    @debug "Moving stage to home position..."
    stage.real_x = 0.0
end

function StageInterface.servo(stage::SimStage1d, xtoggle::Bool)
    #function to set stage servo state
    @debug "Setting stage servo state..."
    stage.servostatus = xtoggle
end

function StageInterface.driftcorrection(stage::SimStage1d, xtoggle::Bool)
    #function to set stage drift correction state
    @debug "Setting stage drift correction state..."
    stage.driftcorrectionstatus = xtoggle
end

"""
    export_state(stage::SimStage1d)

Refresh the simulated position through `getposition` and export it. `position_fresh::Bool` is always true,
including when the simulated stage is disconnected; no hardware is involved.
"""
function export_state(stage::SimStage1d)
    StageInterface.getposition(stage)
    attributes = Dict{String, Any}(
        "label" => stage.label,
        "id" => stage.id,
        "dimensions" => stage.dimensions,
        "position_fresh" => true,
        "position_x" => stage.real_x,
        "target_x" => stage.targ_x,
        "range_x" => isa(stage.range_x, Tuple) ? collect(stage.range_x) : stage.range_x,
        "connected" => stage.connectionstatus,
        "servo_status" => stage.servostatus,
        "drift_correction_status" => stage.driftcorrectionstatus
    )
    data = nothing
    children = Dict{String, Any}()

    return attributes, data, children
end