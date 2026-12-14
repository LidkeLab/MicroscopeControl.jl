# The library calls that take and give back handles, one line each; a test replaces them.
_mcl_init() = @ccall libmadlib.MCL_InitHandle()::Cint
_mcl_release(id::Int) = @ccall libmadlib.MCL_ReleaseHandle(id::Cint)::Cvoid
_mcl_release_all() = @ccall libmadlib.MCL_ReleaseAllHandles()::Cvoid

# Madlib's handles belong to the process, not to one stage, so the stages that hold one are kept in one table: a stage
# holds a handle exactly when it is in `_holders`. `inithandle` is the only function that puts a stage in it, and
# `_forget_handle` is the only one that takes a stage out. These two alone write `stage.id`, which is nonzero exactly
# while the stage holds a handle, and set `stage.connectionstatus`, which `isdeviceattached` refreshes with the
# device's answer while the handle is held.
const _holders = WeakKeyDict{MCLStage,Nothing}()

function _forget_handle(stage::MCLStage)
    delete!(_holders, stage)
    stage.id = 0
    stage.connectionstatus = false
    return nothing
end

"""
    inithandle(stage::MCLStage)

Initializes the handle for the given stage. This function is specific to stages of type `MCLStage`.

# Arguments
- `stage::MCLStage`: The stage whose handle is to be initialized.

# Returns
- The handle for the stage as an integer. If the stage is not found, the handle is 0 and an error is logged.

# Description
This function is responsible for initializing the handle for the stage. The handle is used to identify the stage in subsequent operations. If the stage is not found, the function logs an error and sets `id` to 0 and the connection status of the stage to false. A stage that already holds a handle keeps it: the library is not asked again, the connection status is set true and the handle is returned. The return is the library's `Cint` on every path.

"""
function inithandle(stage::MCLStage)
    if haskey(_holders, stage)
        stage.connectionstatus = true
        return Cint(stage.id)
    end
    handle = _mcl_init()
    if handle > 0
        stage.id = handle
        _holders[stage] = nothing
        stage.connectionstatus = true
    else
        @error "Stage Not Found"
        stage.id = 0
        stage.connectionstatus = false
    end
    return handle
end

"""
releasehandle(stage::MCLStage)

Closes the connection to a given stage

# Arguments
- `stage::MCLStage`: The stage whose handle is to be released.

# Description
This function is responsible for releasing the handle for the stage. It clears `stage.id` and sets the connection status of the stage to false. A stage that holds no handle releases nothing, so releasing twice releases once.

"""
function releasehandle(stage::MCLStage)
    haskey(_holders, stage) && _mcl_release(stage.id)
    _forget_handle(stage)
end


"""
    releaseallhandles(stage::MCLStage) -> nothing

Release every Nano-Drive handle this process holds (`MCL_ReleaseAllHandles`) and clear `id` and `connectionstatus`
of `stage` and of every other `MCLStage` that held a handle, since the library no longer knows any of them.
[`releasehandle`](@ref) releases only `stage.id`.
"""
function releaseallhandles(stage::MCLStage)
    _mcl_release_all()
    foreach(_forget_handle, collect(keys(_holders)))
    _forget_handle(stage)
end
