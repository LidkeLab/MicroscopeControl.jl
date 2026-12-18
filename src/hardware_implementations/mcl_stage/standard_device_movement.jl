#=
For reference, when choosing axis
1 = X
2 = Y
3 = Z
=#

# The vendor calls, one line each; a test replaces them. The Z-only calls are Madlib's own names for axis 3: the
# manual does not say they act as the N calls do, so they keep their own calls.
_mcl_read(axis::Int, id::Int) = @ccall libmadlib.MCL_SingleReadN(axis::Cint, id::Cint)::Cdouble
_mcl_read_z(id::Int) = @ccall libmadlib.MCL_SingleReadZ(id::Cint)::Cdouble
_mcl_write(position::Float64, axis::Int, id::Int) =
    @ccall libmadlib.MCL_SingleWriteN(position::Cdouble, axis::Cint, id::Cint)::Cint
_mcl_write_z(position::Float64, id::Int) =
    @ccall libmadlib.MCL_SingleWriteZ(position::Cdouble, id::Cint)::Cint
_mcl_monitor_z(position::Float64, id::Int) =
    @ccall libmadlib.MCL_MonitorZ(position::Cdouble, id::Cint)::Cint

# Madlib fails in two ways, and each is met here once. A call that answers a value answers a negative whole number
# for an error (a position can still be slightly negative near zero, so a fraction is a value). A call that answers
# a status answers 0 or a nonzero code.
function _madlib_value(value, operation)
    isfinite(value) || error("MCLStage $operation failed: invalid value ($value)")
    value < 0 && isinteger(value) &&
        error("MCLStage $operation failed: $(get(HardwareReturn, Int(value), "unknown error")) ($value)")
    return value
end

function _madlib_status(code, operation)
    code == 0 || error("MCLStage $operation failed: $(get(HardwareReturn, Int(code), "unknown error")) ($code)")
    return HardwareReturn[0]
end

# The `prefix_x`, `prefix_y` or `prefix_z` field of axis 1, 2 or 3.
function _axis_field(prefix, axis::Int)
    axis in 1:3 || throw(ArgumentError("MCLStage axis must be 1, 2 or 3, got $axis"))
    return Symbol(prefix, "_", "xyz"[axis])
end

"""
singleread(stage::MCLStage, axis::Int)

Reads the location of specific axis
# Arguments
- `stage::MCLStage`: The stage to read.
- `axis::Int`: The axis to read from (1, 2 or 3); any other axis throws an `ArgumentError`.
# Description
Updates the axis position only after a finite SDK result; a negative whole number is a Madlib error code and throws, while a small negative fraction near zero is a position.
"""
function singleread(stage::MCLStage, axis::Int)
    field = _axis_field("real", axis)
    position = _madlib_value(_mcl_read(axis, stage.id), "read axis $axis")
    setfield!(stage, field, position)
    return position
end

"""
singlereadZ(stage::MCLStage)

Reads the location of the Z axis with Madlib's Z-only call
# Arguments
- `stage::MCLStage`: The stage to read.
# Description
Updates the Z position only after a finite SDK result; a negative whole number is a Madlib error code and throws, while a small negative fraction near zero is a position.
"""
function singlereadZ(stage::MCLStage)
    position = _madlib_value(_mcl_read_z(stage.id), "read Z")
    stage.real_z = position
    return position
end

"""
singlewrite(stage::MCLStage, axis::Int, position::Float64)

Moves the stage to a given location on a specific axis

# Arguments
- `stage::MCLStage`: The stage to move.
- `axis::Int`: The axis to move (1, 2 or 3); any other axis throws an `ArgumentError`.
- `position::Float64`: The position to move to.

# Description
This function moves the stage to the given position on the specified axis. It records the accepted target only on `MCL_SUCCESS` and returns that status string. A refused write throws before changing the target.

"""
function singlewrite(stage::MCLStage, axis::Int, position::Float64)
    field = _axis_field("targ", axis)
    result = _madlib_status(_mcl_write(position, axis, stage.id), "write axis $axis")
    setfield!(stage, field, position)
    return result
end

"""
singlewriteZ(stage::MCLStage, position::Float64)

Sets the position of the Z axis with Madlib's Z-only call
# Arguments
- `stage::MCLStage`: The stage to move.
- `position::Float64`: The position to move to.
# Description
Records the Z target only on `MCL_SUCCESS`; a refused write throws and preserves the previous target.
"""
function singlewriteZ(stage::MCLStage, position::Float64)
    result = _madlib_status(_mcl_write_z(position, stage.id), "write Z")
    stage.targ_z = position
    return result
end

"""
monitorZ(stage::MCLStage, position::Float64)

Sets the position of the Z axis
# Arguments
- `stage::MCLStage`: The stage to move.
- `position::Float64`: The position to move to.
# Description
Commands the Nano-Drive to move the Z axis to a position and then reads the current position of the axis
(`MCL_MonitorZ`). Records the target and the position only when the result is not a Madlib error; a negative whole
number throws.
"""
function monitorZ(stage::MCLStage, position::Float64)
    location = _madlib_value(_mcl_monitor_z(position, stage.id), "monitor Z")
    stage.targ_z = position
    stage.real_z = location
    return location
end
