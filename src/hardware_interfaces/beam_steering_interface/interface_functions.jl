# The backend contract: what a SteeringBackend implements. The three required methods
# throw here; the one optional method, `backend_limits`, has a default. The BeamSteerer behaviour every device
# inherits is in shared_methods.jl.

"""
    write_voltages!(backend::SteeringBackend, vx::Float64, vy::Float64)

Put `vx` volts on the X axis and `vy` volts on the Y axis. Called by `setvoltage` after
the limit check, so a backend does not need to range-check again.
"""
function write_voltages!(backend::SteeringBackend, vx::Float64, vy::Float64)
    error("write_voltages! not implemented for $(typeof(backend))")
end

"""
    openbackend!(backend::SteeringBackend)

Claim the hardware and park both axes at 0 V. Called by `initialize`. The NI backend refuses a
backend that is already open (a Triggerscope backend that does not own its board can be opened
by two devices). It releases whatever it claimed when it fails partway. A failure of
that release is thrown after the failure of the open, which stays on `current_exceptions()`.
"""
function openbackend!(backend::SteeringBackend)
    error("openbackend! not implemented for $(typeof(backend))")
end

"""
    closebackend!(backend::SteeringBackend)

Park both axes at 0 V and release the hardware. Called by `shutdown`. Every step is attempted
even when an earlier one throws: the hardware is released whether or not the park worked. Each
failure reaches the caller, the last as the thrown error and the earlier ones on
`current_exceptions()`. A backend holds nothing once this returns or throws.
"""
function closebackend!(backend::SteeringBackend)
    error("closebackend! not implemented for $(typeof(backend))")
end

"""
    backend_limits(backend::SteeringBackend)

The voltage range the backend hardware can produce, as `((xmin, xmax), (ymin, ymax))`,
or `nothing` when the backend cannot report it. Device constructors use this as the
default for `xlimits`/`ylimits`, and refuse an explicit limit outside it.
"""
backend_limits(backend::SteeringBackend) = nothing
