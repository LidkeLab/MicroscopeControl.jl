# """
#     initialize(stage::Stage)

# Initializes the given stage. This function is expected to be implemented for each specific stage type.

# # Arguments
# - `stage::Stage`: The stage to be initialized.

# # Description
# This function is responsible for setting up the stage for operation. This may include tasks such as establishing a connection to the stage, setting initial parameters, or moving the stage to a default position. The specific actions taken during initialization may vary depending on the specific type of stage.

# """

# function initialize(stage::Stage)
#     #function to initialize stage
#     @error "initialize not implemented"
# end

# """
#     shutdown(stage::Stage)

# Shuts down the given stage. This function is expected to be implemented for each specific stage type.

# # Arguments
# - `stage::Stage`: The stage to be shut down.

# # Description
# This function is responsible for safely shutting down the stage. This may include tasks such as stopping any ongoing motion, disconnecting from the stage, or resetting the stage to a safe state. The specific actions taken during shutdown may vary depending on the specific type of stage.

# """
# function shutdown(stage::Stage)
#     #function to shutdown stage
#     @error "shutdown not implemented"
# end

"""
    move(stage::Stage, x::Float64, y::Float64, z::Float64)

Moves the given stage to the specified position. This function is expected to be implemented for each specific stage type. 2D stages should ignore the z-coordinate. 1D stages should ignore the y- and z-coordinates.

# Arguments
- `stage::Stage`: The stage to be moved.
- `x::Float64`: The target x-coordinate for the stage.
- `y::Float64`: The target y-coordinate for the stage.
- `z::Float64`: The target z-coordinate for the stage.

# Description
This function is responsible for moving the stage to a specified position. The specific actions taken during the move operation may vary depending on the specific type of stage.

"""
function move(stage::Stage, x::Float64, y::Float64, z::Float64)
    #function to move stage to a position
    error("move not implemented for $(typeof(stage))")
end

"""
    getposition(stage::Stage)

Gets the current position of the given stage. This function is expected to be implemented for each specific stage type.

# Arguments
- `stage::Stage`: The stage whose position is to be retrieved.

# Returns
- A tuple `(x::Float64, y::Float64, z::Float64)` representing the current position of the stage. 2D stages will return a tuple with (x,y), and 1D stages will return a tuple with (x).

# Description
This function is responsible for retrieving the current position of the stage. The specific method of retrieving the position may vary depending on the specific type of stage.

A stage that is used with the shared panels also writes what it read into its fields `real_x`, `real_y` and `real_z`, in the
unit of the targets, and throws when it cannot read: the panels show those fields, and after a stop an arrow steps
from them (see [`note_stopped!`](@ref)).

"""
function getposition(stage::Stage)
    #function to get stage position
    error("getposition not implemented for $(typeof(stage))")
end

"""
    getrange(stage::Stage)

Gets the range of motion of the given stage. This function is expected to be implemented for each specific stage type.

# Arguments
- `stage::Stage`: The stage whose range of motion is to be retrieved.

# Returns
- A tuple `(x_range::Tuple{Float64, Float64}, y_range::Tuple{Float64, Float64}, z_range::Tuple{Float64, Float64})` representing the range of motion of the stage in each dimension. For 2D stages, the z_range should be `(0.0, 0.0)` or unspecified. For 1D stages, both the y_range and z_range should be `(0.0, 0.0)` or unspecified.

# Description
This function is responsible for retrieving the range of motion of the stage. The specific method of retrieving the range may vary depending on the specific type of stage.

"""
function getrange(stage::Stage)
    #function to get stage range
    error("getrange not implemented for $(typeof(stage))")
end

"""
    stopmotion(stage::Stage)

Stops any ongoing motion of the given stage. This function is expected to be implemented for each specific stage type.

# Arguments
- `stage::Stage`: The stage whose motion is to be stopped.

# Description
This function is responsible for stopping any ongoing motion of the stage. The specific method of stopping the motion may vary depending on the specific type of stage.

"""
function stopmotion(stage::Stage)
    #function to stop stage motion
    error("stopmotion not implemented for $(typeof(stage))")
end

"""
    home(stage::Stage)

Moves the given stage to its home position. This function is expected to be implemented for each specific stage type.

# Arguments
- `stage::Stage`: The stage to be moved to its home position.

# Description
This function is responsible for moving the stage to its home position. The home position is typically a predefined position that is used as a reference point for other movements. The specific method of moving to the home position may vary depending on the specific type of stage.

"""
function home(stage::Stage)
    #function to move stage to home position
    error("home not implemented for $(typeof(stage))")
end

"""
    servo(stage::Stage, xtoggle::Bool, ytoggle::Bool, ztoggle::Bool)

Sets the servo state of the given stage. This function is expected to be implemented for each specific stage type.

# Arguments
- `stage::Stage`: The stage whose servo state is to be set.
- `xtoggle::Bool`: The desired servo state for the x-axis.
- `ytoggle::Bool`: The desired servo state for the y-axis.
- `ztoggle::Bool`: The desired servo state for the z-axis.

# Description
This function is responsible for setting the servo state of the stage. The specific method of setting the servo state may vary depending on the specific type of stage.

"""
function servo(stage::Stage, xtoggle::Bool, ytoggle::Bool, ztoggle::Bool)
    #function to set stage servo state
    error("servo not implemented for $(typeof(stage))")
end

"""
    driftcorrection(stage::Stage, xtoggle::Bool, ytoggle::Bool, ztoggle::Bool)

Sets the drift correction state of the given stage. This function is expected to be implemented for each specific stage type.

# Arguments
- `stage::Stage`: The stage whose drift correction state is to be set.
- `xtoggle::Bool`: The desired drift correction state for the x-axis.
- `ytoggle::Bool`: The desired drift correction state for the y-axis.
- `ztoggle::Bool`: The desired drift correction state for the z-axis.

# Description
This function is responsible for setting the drift correction state of the stage. The drift correction state controls whether the stage automatically corrects for any drift in its position over time. The specific method of setting the drift correction state may vary depending on the specific type of stage.

"""
function driftcorrection(stage::Stage, xtoggle::Bool, ytoggle::Bool, ztoggle::Bool)
    #function to set stage drift correction state
    error("driftcorrection not implemented for $(typeof(stage))")
end


"""
    StageInterface.export_position(read_position, stage::Stage, cached) -> (position, fresh::Bool)

The position a driver's `export_state` records. `read_position` is a function of no arguments that reads the device and
returns the position (the `do` block form works); `cached` is a snapshot of the position the driver last read, taken
before the call, so a read that updated only some axes cannot leave a mixed value. Returns `(read_position(), true)`.
When the stage is not connected (`stage.connectionstatus` is `false`) or the read throws, it logs a warning and returns
`(cached, false)`, so a save survives a disconnected stage. Public, not exported.
"""
function export_position(read_position, stage::Stage, cached)
    try
        stage.connectionstatus || error("Stage is not connected")
        return read_position(), true
    catch err
        @warn "Could not refresh stage position for export; using last-read position" stage = typeof(stage) exception = (err, catch_backtrace())
        return cached, false
    end
end

# The name before `export_position` was public, kept so a driver outside the package that calls it still works.
const _export_position = export_position


"""
    StageInterface.panel_step(stage::Stage) -> Float64

The step the shared control panels start every axis with, and show as the step boxes' placeholder: 0.1 in the stage's
units. A driver whose smallest move is larger defines a method for its type (`ProScanStage` uses 1.0, because it moves
in whole um). Public, not exported.
"""
panel_step(stage::Stage) = 0.1

"""
    StageInterface.panel_title(stage::Stage) -> String

The title of the stage's control panel window: `stage.stagelabel`. A stage type that keeps its name in another field
defines a method for its type (the simulated stages return `label`). Public, not exported.
"""
panel_title(stage::Stage) = stage.stagelabel
