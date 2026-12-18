_mcl_device_attached(wait_ms::Int, id::Int) = @ccall libmadlib.MCL_DeviceAttached(wait_ms::Cint, id::Cint)::Cint
_mcl_print_device_info(id::Int) = @ccall libmadlib.MCL_PrintDeviceInfo(id::Cint)::Cvoid
_mcl_serial_number(id::Int) = @ccall libmadlib.MCL_GetSerialNumber(id::Cint)::Cint
_mcl_commanded_position(x::Ref{Cdouble}, y::Ref{Cdouble}, z::Ref{Cdouble}, id::Int) =
    @ccall libmadlib.MCL_GetCommandedPosition(x::Ptr{Cdouble}, y::Ptr{Cdouble}, z::Ptr{Cdouble}, id::Cint)::Cvoid
_mcl_calibration(axis::Int, id::Int) = @ccall libmadlib.MCL_GetCalibration(axis::Cint, id::Cint)::Cdouble

"""
    isdeviceattached(stage::MCLStage) -> Bool

Ask the Madlib library whether the Nano-Drive with handle `stage.id` is attached (`MCL_DeviceAttached`, waiting
up to 500 ms), set `stage.connectionstatus` to the answer, log it, and return it. It does not throw when the
device is absent, and it does not take or release the handle: `stage.id` is unchanged. It uses the handle already in
`stage.id`, so call it after `initialize`.
"""
function isdeviceattached(stage::MCLStage)
    #Waits max 500 miliseconds
    stage.connectionstatus = _mcl_device_attached(500, stage.id) == 1
    stage.connectionstatus ? (@info "Device Attached") : (@error "Device Not Attached")
    return stage.connectionstatus
end

"""
    printdeviceinfo(stage::MCLStage) -> nothing

Have the Madlib library print the device information of handle `stage.id` (`MCL_PrintDeviceInfo`). The text
is written by the library, not returned to Julia, so it may not appear in a Julia session's output.
"""
function printdeviceinfo(stage::MCLStage)
    _mcl_print_device_info(stage.id)
    return nothing
end

"""
    getserialnumber(stage::MCLStage) -> Int32

Return the serial number of the Nano-Drive with handle `stage.id` (`MCL_GetSerialNumber`) as the library
reports it. The value is not checked, so a library error code comes back as a number, not a throw.
"""
getserialnumber(stage::MCLStage) = _mcl_serial_number(stage.id)

"""
    getcommandedposition(stage::MCLStage) -> (x, y, z)

Return the position last commanded to the controller (`MCL_GetCommandedPosition`) as three `Float64`s, in
the stage's units (micrometers per [`MCLStage`](@ref)). Unlike `getposition`, it asks for the commanded
position rather than a measured one, and it does not update `real_x`, `real_y`, `real_z` or the targets.
The call's status is not checked.
"""
function getcommandedposition(stage::MCLStage)
    x, y, z = Ref{Cdouble}(0.0), Ref{Cdouble}(0.0), Ref{Cdouble}(0.0)
    _mcl_commanded_position(x, y, z, stage.id)
    return x[], y[], z[]
end

"""
    getcalibration(stage::MCLStage, axis::Int) -> Tuple{Float64,Float64}

Read the calibration (maximum travel) of axis `axis` (1 = X, 2 = Y, 3 = Z) with `MCL_GetCalibration`, store
`(0.0, calibration)` in `stage.range_x`, `range_y` or `range_z`, and return that tuple. An axis outside 1 to 3
throws an `ArgumentError`. Any negative library result throws an `ErrorException` naming the
Madlib error when it is a known code ("unknown error" for other whole numbers); a non-finite result throws one saying the
value is invalid.
"""
function getcalibration(stage::MCLStage, axis::Int) # Maximum value of each axis
    field = _axis_field("range", axis)
    calibration = _madlib_value(_mcl_calibration(axis, stage.id), "calibration axis $axis")
    calibration < 0 && error("MCLStage calibration axis $axis failed: negative value ($calibration)")
    return setfield!(stage, field, (0.0, calibration))
end
