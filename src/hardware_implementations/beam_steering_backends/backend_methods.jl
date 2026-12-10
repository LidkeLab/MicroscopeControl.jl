# The backend contract from BeamSteeringInterface, implemented for the Triggerscope4 DAC
# pair and for an NI-DAQmx analog-output pair.

# A park that did not reach the hardware is reported after the hardware is released, so a
# failed write cannot also leak the serial port or the NI tasks.
park_failed(what::AbstractString, e) = ErrorException(
    "Could not park $what at 0 V before releasing it; the outputs may still hold their last " *
    "voltage. Cause: $(sprint(showerror, e))")

# ── Triggerscope ─────────────────────────────────────────────────────────────

# The two driver calls this backend makes, each in one place. The Triggerscope driver returns the board's reply
# line without reading it (types.jl of the driver: "The response text is never parsed or checked"), so the check
# is this backend's.
triggerscope_setrange(scope::Triggerscope4, channel::Int, range::Range) = setrange(scope, channel, range)
triggerscope_setdac(scope::Triggerscope4, channel::Int, volts::Float64) = setdac(scope, channel, volts)

# A command the board accepted is answered with `!` and the command as it was received (Triggerscope interface
# specification, "Direct Control Commands"). Anything else, an empty line included, means the board did not take it.
function check_reply(reply, command::AbstractString)
    expected = "!" * command
    reply isa AbstractString && filter(!isspace, reply) == expected || throw(ErrorException(
        "the Triggerscope did not accept $command: expected the reply \"$expected\", got " *
        (reply isa AbstractString ? repr(String(reply)) : repr(reply))))
    return nothing
end

function set_range!(backend::TriggerscopeBackend, channel::Int)
    reply = triggerscope_setrange(backend.scope, channel, backend.range)
    check_reply(reply, "RANGE$channel,$(Int(backend.range))")
    return nothing
end

function set_dac!(backend::TriggerscopeBackend, channel::Int, volts::Float64)
    # The code the driver is about to send; the board echoes it back.
    code = Triggerscope.volttooutput(backend.scope, channel, volts)
    reply = triggerscope_setdac(backend.scope, channel, volts)
    check_reply(reply, "DAC$channel,$code")
    return nothing
end

"""
    rangelimits(range::Range)

The `(min, max)` output voltage of a Triggerscope DAC range.
"""
rangelimits(range::Range) = RANGE_LIMITS[range]

const RANGE_LIMITS = Dict{Range,Tuple{Float64,Float64}}(
    ZEROTOFIVE => (0.0, 5.0),
    ZEROTOTEN => (0.0, 10.0),
    PLUSMINUS5 => (-5.0, 5.0),
    PLUSMINUS10 => (-10.0, 10.0),
    PLUSMINUS2_5 => (-2.5, 2.5),
)

"""
    min_voltage_step(backend::TriggerscopeBackend)

The smallest voltage change the 16-bit Triggerscope DAC can actually address at the
backend's configured range — about 305 µV on ±10 V, about 76 µV on ±2.5 V.

Useful as the default step for a fine scan: a smaller step commands a voltage the DAC
rounds back to the one you were already at.
"""
function min_voltage_step(backend::TriggerscopeBackend)
    vmin, vmax = rangelimits(backend.range)
    return (vmax - vmin) / (2^backend.scope.dacresolution - 1)
end

function BeamSteeringInterface.backend_limits(backend::TriggerscopeBackend)
    lims = rangelimits(backend.range)
    return (lims, lims)
end

# The DAC sends round((v - vmin) / step) as its code. Moving each end of the limit inward
# to a whole code makes every voltage inside the limit round to a code inside it.
function BeamSteeringInterface.snap_limits(backend::TriggerscopeBackend, lims::Tuple{Float64,Float64})
    vmin, _ = rangelimits(backend.range)
    step = min_voltage_step(backend)
    # The tolerance keeps a limit already on the grid, up to float error, where it is.
    lo = ceil((lims[1] - vmin) / step - 1e-9)
    hi = floor((lims[2] - vmin) / step + 1e-9)
    return (vmin + lo * step, vmin + hi * step)
end

# No CLEAR_ALL here: it erases the board's sequence tables, which another device on a
# shared Triggerscope may have programmed, and this backend uses no sequences.
function BeamSteeringInterface.openbackend!(backend::TriggerscopeBackend)
    if backend.owns_device
        initialize(backend.scope)
        # The board resets when the serial port opens and ignores commands until it boots.
        sleep(backend.boot_delay)
    end
    try
        set_range!(backend, backend.x_channel)
        set_range!(backend, backend.y_channel)
        write_voltages!(backend, 0.0, 0.0)
    catch
        backend.owns_device && shutdown(backend.scope)
        rethrow()
    end
    return nothing
end

function BeamSteeringInterface.closebackend!(backend::TriggerscopeBackend)
    park_error = try
        write_voltages!(backend, 0.0, 0.0)
        nothing
    catch e
        e
    end
    backend.owns_device && shutdown(backend.scope)
    park_error === nothing || throw(park_failed("the Triggerscope DACs", park_error))
    return nothing
end

function BeamSteeringInterface.write_voltages!(backend::TriggerscopeBackend, vx::Float64, vy::Float64)
    set_dac!(backend, backend.x_channel, vx)
    set_dac!(backend, backend.y_channel, vy)
    return nothing
end

# ── NI-DAQmx ─────────────────────────────────────────────────────────────────

function BeamSteeringInterface.backend_limits(backend::DAQmxBackend)
    lims = (backend.vmin, backend.vmax)
    return (lims, lims)
end

# Stop and clear one task. Returns the error that kept it from being cleared, or `nothing`. A failed stop does not
# stop the clear (clearing a task stops it); it is reported only when the clear fails as well, since a cleared task
# holds nothing. A task that was not cleared still has its handle, so it is kept for a later attempt.
function release_task(task, channel)
    stop_error = try
        stop!(task)
        nothing
    catch e
        e
    end
    try
        clear!(task)
    catch e
        return ErrorException("could not clear the NI analog-output task on $channel: " *
            sprint(showerror, e) *
            (stop_error === nothing ? "" : " (stopping it had failed too: $(sprint(showerror, stop_error)))"))
    end
    return nothing
end

# Release the tasks of both axes, attempting both. Each task that is cleared is dropped from the backend; one that
# is not stays, so the next call can release it. Returns the failures, one message per task.
function release_tasks!(backend::DAQmxBackend)
    failures = String[]
    if backend.x_task !== nothing
        err = release_task(backend.x_task, backend.x_channel)
        err === nothing ? (backend.x_task = nothing) : push!(failures, err.msg)
    end
    if backend.y_task !== nothing
        err = release_task(backend.y_task, backend.y_channel)
        err === nothing ? (backend.y_task = nothing) : push!(failures, err.msg)
    end
    return failures
end

release_failed(failures, park_errors) = ErrorException(
    "Could not release the NI analog outputs; the tasks that were not cleared are kept, so shutting " *
    "the device down again retries. " * join(failures, "; ") *
    (isempty(park_errors) ? "" : ". Parking at 0 V failed as well: " * join(park_errors, "; ")))

BeamSteeringInterface.backend_claimed(backend::DAQmxBackend) =
    backend.x_task !== nothing || backend.y_task !== nothing

function BeamSteeringInterface.openbackend!(backend::DAQmxBackend)
    (backend.x_task === nothing && backend.y_task === nothing) || throw(ArgumentError(
        "the NI analog-output tasks on $(backend.x_channel) and $(backend.y_channel) are already open; " *
        "shut the device down first"))
    # Tasks are created and started once and held for the life of the device, so each
    # move costs one write_scalar rather than a task setup and teardown.
    x_task = AOTask(backend.x_channel, min_val=backend.vmin, max_val=backend.vmax)
    y_task = nothing
    try
        y_task = AOTask(backend.y_channel, min_val=backend.vmin, max_val=backend.vmax)
        start!(x_task)
        start!(y_task)
        backend.x_task = x_task
        backend.y_task = y_task
        write_voltages!(backend, 0.0, 0.0)
    catch e
        backend.x_task = x_task
        backend.y_task = y_task
        failures = release_tasks!(backend)
        isempty(failures) && rethrow()
        # The open failed and so did the release: both are reported, and the tasks that remain are kept.
        throw(ErrorException("$(sprint(showerror, e)). Releasing what had been claimed failed as well: " *
            join(failures, "; ")))
    end
    return nothing
end

# Park each axis on its own, so a failed X write does not leave Y unparked.
function park_tasks!(backend::DAQmxBackend)
    errors = String[]
    for (task, channel) in ((backend.x_task, backend.x_channel), (backend.y_task, backend.y_channel))
        task === nothing && continue
        try
            write_scalar(task, 0.0)
        catch e
            push!(errors, "$channel: $(sprint(showerror, e))")
        end
    end
    return errors
end

function BeamSteeringInterface.closebackend!(backend::DAQmxBackend)
    park_errors = park_tasks!(backend)
    failures = release_tasks!(backend)
    isempty(failures) || throw(release_failed(failures, park_errors))
    isempty(park_errors) || throw(park_failed("the NI analog outputs", ErrorException(join(park_errors, "; "))))
    return nothing
end

function BeamSteeringInterface.write_voltages!(backend::DAQmxBackend, vx::Float64, vy::Float64)
    (backend.x_task === nothing || backend.y_task === nothing) &&
        throw(ArgumentError("NI analog-output tasks are not open; call initialize on the device first"))
    write_scalar(backend.x_task, vx)
    write_scalar(backend.y_task, vy)
    return nothing
end
