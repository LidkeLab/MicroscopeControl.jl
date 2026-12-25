# The backend contract from BeamSteeringInterface, implemented for the Triggerscope4 DAC
# pair and for an NI-DAQmx analog-output pair.

# `release!(backend)` gives back what the backend holds, once and whole: one method per backend, called by its own
# `openbackend!` when the open fails and by its `closebackend!` as the last step of the park. It is internal.

# ── Triggerscope ─────────────────────────────────────────────────────────────

# The driver calls this backend makes, each in one place. The Triggerscope driver returns the board's reply
# line without reading it (types.jl of the driver: "The response text is never parsed or checked"), so the check
# is this backend's.
triggerscope_setrange(scope::Triggerscope4, channel::Int, range::Range) = setrange(scope, channel, range)
triggerscope_setdac(scope::Triggerscope4, channel::Int, volts::Float64) = setdac(scope, channel, volts)
triggerscope_open(scope::Triggerscope4) = initialize(scope)
triggerscope_close(scope::Triggerscope4) = shutdown(scope)

# A command the board accepted is answered with `!` and the command as it was received (Triggerscope interface
# specification, "Direct Control Commands"; the source of the firmware for Micro-Manager does the same). Anything else,
# an empty line included, means the board did not take it.
function check_reply(reply, command::AbstractString)
    expected = "!" * command
    reply isa AbstractString && filter(!isspace, reply) == expected || throw(ErrorException(
        "the Triggerscope did not accept $command: expected the reply \"$expected\", got " *
        (reply isa AbstractString ? repr(String(reply)) : repr(reply))))
    return nothing
end

function set_range!(backend::TriggerscopeBackend, channel::Int)
    reply = triggerscope_setrange(backend.scope, channel, backend.range)
    check_reply(reply, Triggerscope.range_command(backend.scope, channel, backend.range))
    return nothing
end

function set_dac!(backend::TriggerscopeBackend, channel::Int, volts::Float64)
    # The code the driver is about to send; the board echoes it back.
    code = Triggerscope.volttooutput(backend.scope, channel, volts)
    reply = triggerscope_setdac(backend.scope, channel, volts)
    check_reply(reply, Triggerscope.dac_command(backend.scope, channel, code))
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

# No CLEAR_ALL here: it erases the board's sequence tables, which another device on a
# shared Triggerscope may have programmed, and this backend uses no sequences.
function BeamSteeringInterface.openbackend!(backend::TriggerscopeBackend)
    backend.owns_device && triggerscope_open(backend.scope)
    try
        # The board resets when the serial port opens and ignores commands until it boots.
        backend.owns_device && sleep(backend.boot_delay)
        set_range!(backend, backend.x_channel)
        set_range!(backend, backend.y_channel)
        write_voltages!(backend, 0.0, 0.0)
    catch
        release!(backend)
        rethrow()
    end
    return nothing
end

release!(backend::TriggerscopeBackend) = (backend.owns_device && triggerscope_close(backend.scope); nothing)

# Each axis is parked on its own, so a refused X park does not leave Y unparked.
function BeamSteeringInterface.closebackend!(backend::TriggerscopeBackend)
    try
        set_dac!(backend, backend.x_channel, 0.0)
    finally
        try
            set_dac!(backend, backend.y_channel, 0.0)
        finally
            release!(backend)
        end
    end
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

# One open at a time, under the backend's lock, so the check and the claim cannot interleave with another device's
# open of the same backend, and a failed open releases only what this call created.
function BeamSteeringInterface.openbackend!(backend::DAQmxBackend)
    lock(backend.lock) do
        backend.x_task === nothing || throw(ArgumentError(
            "the NI analog-output tasks on $(backend.x_channel) and $(backend.y_channel) are already open; " *
            "shut the device down first"))
        # Tasks are created and started once and held for the life of the device, so each
        # move costs one write_scalar rather than a task setup and teardown.
        try
            backend.x_task = AOTask(backend.x_channel, min_val=backend.vmin, max_val=backend.vmax)
            backend.y_task = AOTask(backend.y_channel, min_val=backend.vmin, max_val=backend.vmax)
            start!(backend.x_task)
            start!(backend.y_task)
            write_voltages!(backend, 0.0, 0.0)
        catch
            release!(backend)
            rethrow()
        end
    end
    return nothing
end

# The backend lets go of both tasks first, so it holds nothing whatever happens next; a task NI refuses to clear gets
# one more try, without a stop, from its own finalizer when it is collected. Each task is stopped and then cleared: the stop is there because
# whether clearing a running task stops it first has not been tried at an instrument. A stop that throws does not keep
# its task from being cleared, nor the other task from being released.
function release!(backend::DAQmxBackend)
    x, y = backend.x_task, backend.y_task
    backend.x_task = backend.y_task = nothing
    try
        x === nothing || try stop!(x) finally clear!(x) end
    finally
        y === nothing || try stop!(y) finally clear!(y) end
    end
    return nothing
end

# Each axis the backend holds is parked on its own, so a failed X write does not leave Y unparked.
function BeamSteeringInterface.closebackend!(backend::DAQmxBackend)
    lock(backend.lock) do
        try
            backend.x_task === nothing || write_scalar(backend.x_task, 0.0)
        finally
            try
                backend.y_task === nothing || write_scalar(backend.y_task, 0.0)
            finally
                release!(backend)
            end
        end
    end
    return nothing
end

function BeamSteeringInterface.write_voltages!(backend::DAQmxBackend, vx::Float64, vy::Float64)
    (backend.x_task === nothing || backend.y_task === nothing) &&
        throw(ArgumentError("NI analog-output tasks are not open; call initialize on the device first"))
    write_scalar(backend.x_task, vx)
    write_scalar(backend.y_task, vy)
    return nothing
end
