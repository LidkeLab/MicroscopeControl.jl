# The library calls that take and give back handles, one line each; a test replaces them.
_mcl_init() = @ccall libmadlib.MCL_InitHandle()::Cint
_mcl_release(id::Int) = @ccall libmadlib.MCL_ReleaseHandle(id::Cint)::Cvoid
_mcl_release_all() = @ccall libmadlib.MCL_ReleaseAllHandles()::Cvoid

# `inithandle` and `releasehandle` are the only functions that write `stage.id`, which is nonzero exactly while the
# stage holds a handle. They also set `stage.connectionstatus`, which `isdeviceattached` refreshes with the device's
# answer while the handle is held.

"""
    inithandle(stage::MCLStage)

Initializes the handle for the given stage. This function is specific to stages of type `MCLStage`.

# Arguments
- `stage::MCLStage`: The stage whose handle is to be initialized.

# Returns
- The handle for the stage as an integer. If the stage is not found, the handle is 0 and an error is logged.

# Description
This function is responsible for initializing the handle for the stage. The handle is used to identify the stage in subsequent operations. If the stage is not found, the function logs an error and leaves the connection status of the stage false. A stage that already holds a handle keeps it: the library is not asked again and the handle is returned.

"""
function inithandle(stage::MCLStage)
    stage.id == 0 || return stage.id
    handle = _mcl_init()
    if handle > 0
        stage.id = handle
        stage.connectionstatus = true
    else
        @error "Stage Not Found"
    end
    return handle
end

"""
releasehandle(stage::MCLStage)

Closes the connection to a given stage

# Arguments
- `stage::MCLStage`: The stage whose handle is to be released.

# Description
This function is responsible for releasing the handle for the stage. It clears `stage.id` and sets the connection status of the stage to false. A stage that holds no handle releases nothing.

"""
function releasehandle(stage::MCLStage)
    stage.id == 0 || _mcl_release(stage.id)
    stage.id = 0
    stage.connectionstatus = false
    return nothing
end 


"""
    releaseallhandles(stage::MCLStage) -> nothing

Release every Nano-Drive handle this process holds (`MCL_ReleaseAllHandles`) and clear `stage.id` and
`stage.connectionstatus`. The library call is not limited to `stage`: other `MCLStage` objects lose their handles too but
keep their own `connectionstatus` and `id`. [`releasehandle`](@ref) releases only `stage.id`.
"""
function releaseallhandles(stage::MCLStage)
    releasehandle(stage)
    _mcl_release_all()
    return nothing
end
