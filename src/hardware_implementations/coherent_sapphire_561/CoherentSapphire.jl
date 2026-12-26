"""
    CoherentSapphireControl

Coherent Sapphire 561 nm laser over its serial port.

This is the serial half only. A laser of this kind may also sit behind a TTL shutter on a NI-DAQ line and an ND
filter wheel on a servo. Those are separate devices composed in the system script, not part of this driver.

Protocol, from the lab's MATLAB class for this laser: 19200 baud, CR/LF terminated ASCII.

    >=0      prompt off
    E=0      echo off
    L=1/0    emission on/off
    P=<mW>   power setpoint
    ?P       read power
    ?SP      read power setpoint
    ?STA     read status
    ?L       read emission state

The laser's reply to a set command is not parsed. Each set is checked by reading the state back (`?L` after
`L=1`/`L=0`, `?SP` after `P=`), and the reply to a query must be one complete line that parses as the number
expected, so a silent, refusing or unplugged laser throws and no state is recorded that the laser did not take.
Each command and its reply hold a lock, so two tasks cannot take each other's replies.

Unlike the MATLAB class, `initialize` does not enable emission. Emission is only changed by `light_on` and
`light_off`.

The port is opened in `initialize`, not in the constructor, matching the PI, MCL and TCube drivers. The `io` field
is any bidirectional `IO` with `bytesavailable`, `read(io, n)` and `write`; `test/coherent_sapphire.jl` supplies one
that models the laser. An `IOBuffer` does not work: every command discards unread input before it writes.

`query`, `status` and `getpower` are not exported: call them as `CoherentSapphireControl.query` and so on.
"""
module CoherentSapphireControl

using ...MicroscopeControl.HardwareInterfaces.LightSourceInterface
using LibSerialPort

import ...MicroscopeControl: export_state, initialize, shutdown

export CoherentSapphire

const TERM = "\r\n"
const QUIET = 0.08      # silence after a complete line that ends a reply
const SETTLE = 0.25     # how long a set's reply, which is not relied on, is waited for

# The range the control panel's slider shows when the caller passed no bounds; `setpower` does not enforce it.
const PANEL_MIN_POWER = 10.0
const PANEL_MAX_POWER = 110.0

# Opens the serial port; a test replaces it with a fake port.
const open_port = Ref{Any}(LibSerialPort.open)

"""
    CoherentSapphire

Coherent Sapphire laser on a serial port.

# Fields
- `unique_id::String`: identifier for this light source.
- `properties::LightSourceProperties`: power unit, setpoint, on/off, and the range the control panel shows.
  `power` is the setpoint the laser last reported, at `initialize` or in a `setpower` read-back, whether or not
  that read-back matched the request: after a refused `setpower` it is what the laser holds, not what was asked
  for. It reads 0.0 until `initialize`. Its `min_power` and `max_power` are the
  bounds passed to the constructor, or, where none was passed, `$PANEL_MIN_POWER` and `$PANEL_MAX_POWER` mW for
  the panel's slider; those two are not enforced.
- `min_power::Union{Float64, Nothing}`, `max_power::Union{Float64, Nothing}`: the bounds `setpower` enforces,
  `nothing` where the caller passed none.
- `laser_color::String`: wavelength label, "561".
- `portname::String`: serial port, e.g. "/dev/ttyUSB0" or "COM4".
- `baudrate::Int`: serial baud rate, 19200 for this laser.
- `timeout::Float64`: seconds to wait for a reply to one command. A commanded state (`?L` after `L=`, `?SP`
  after `P=`) is polled for three times this long before the command is reported as not taken.
- `io::Union{IO, Nothing}`: open port, or `nothing` before `initialize` and after `shutdown`.
- `connectionstatus::Bool`: true once `initialize` has read the laser's status, emission state and setpoint;
  false again after `shutdown` or a failed `initialize`.
- `lock::ReentrantLock`: held from each command's write to the end of its reply.
"""
mutable struct CoherentSapphire <: LightSource
    unique_id::String
    properties::LightSourceProperties
    laser_color::String
    portname::String
    baudrate::Int
    timeout::Float64
    min_power::Union{Float64, Nothing}
    max_power::Union{Float64, Nothing}
    io::Union{IO, Nothing}
    connectionstatus::Bool
    lock::ReentrantLock
end

"""
    CoherentSapphire(portname::String; unique_id, min_power, max_power, baudrate, timeout)

Construct a `CoherentSapphire` on `portname`. Pure: nothing is opened until
`initialize`.

# Arguments
- `portname::String`: serial port, e.g. "/dev/ttyUSB0" on Linux or "COM4" on Windows.
- `unique_id::String`: identifier, default "CoherentSapphire561".
- `min_power`, `max_power`: setpoint bounds in mW that `setpower` enforces, default `nothing`: no bound on that
  side, so the laser's own range applies and a setpoint it refuses throws when `?SP` does not read back. Pass a
  number to bound the setpoint yourself.
- `baudrate::Int`: default 19200.
- `timeout::Real`: seconds to wait for a reply, default 1.0.
"""
function CoherentSapphire(portname::String;
    unique_id::String = "CoherentSapphire561",
    min_power::Union{Real, Nothing} = nothing,
    max_power::Union{Real, Nothing} = nothing,
    baudrate::Int = 19200,
    timeout::Real = 1.0)
    lo = min_power === nothing ? nothing : Float64(min_power)
    hi = max_power === nothing ? nothing : Float64(max_power)
    properties = LightSourceProperties("mW", 0.0, false, something(lo, PANEL_MIN_POWER), something(hi, PANEL_MAX_POWER))
    return CoherentSapphire(unique_id, properties, "561", portname, baudrate, Float64(timeout), lo, hi, nothing, false,
        ReentrantLock())
end

function _port(light::CoherentSapphire)
    io = light.io
    io === nothing && error("$(light.unique_id): port not open, call initialize first")
    return io
end

# The first complete non-empty line in `buf` (ended by a line feed), stripped, or `nothing`.
function _first_line(buf::Vector{UInt8})
    pieces = split(String(copy(buf)), '\n'; keepempty = true)
    for raw in pieces[1:end-1]
        line = strip(replace(raw, r"[\r>]+" => " "))
        isempty(line) || return String(line)
    end
    return nothing
end

# The one exchange with the laser: discard unread input, write `cmd`, and collect what comes back until the reply is
# complete and `quiet` seconds of silence have followed it, or until `deadline` seconds have passed. The discard
# keeps a late reply to an earlier command from being read as this one's. A query (`hard`) is complete at a non-empty
# line, and its deadline ends the wait at once, as a query's timeout does. A set's acknowledgement is not relied on:
# it is complete at any line end, an empty line included, and past the deadline the wait goes on while bytes arrived
# within the last `quiet` seconds, so an acknowledgement that is still coming is read whole, not left to be taken as
# the next reply. A line that has not fallen silent a further `light.timeout` later throws: what it sends could be taken
# for the answer to the next query, and `lights_off` has other lights waiting. The caller holds the lock.
function _exchange(light::CoherentSapphire, cmd::AbstractString, deadline::Real; quiet::Real = QUIET,
    hard::Bool = false)
    io = _port(light)
    bytesavailable(io) > 0 && read(io, bytesavailable(io))
    write(io, cmd * TERM)
    buf = UInt8[]
    t0 = tlast = time()
    limit = deadline + light.timeout
    while time() - t0 < deadline || (!hard && time() - tlast <= quiet && time() - t0 < limit)
        n = bytesavailable(io)
        if n > 0
            append!(buf, read(io, n))
            tlast = time()
        elseif (hard ? _first_line(buf) !== nothing : UInt8('\n') in buf) && time() - tlast > quiet
            break
        else
            sleep(0.005)
        end
    end
    !hard && time() - t0 >= limit && time() - tlast <= quiet &&
        error("$(light.unique_id): still sending $(round(limit; digits = 2)) s after $cmd on $(light.portname)")
    return buf
end

"""
    query(light::CoherentSapphire, cmd::AbstractString; timeout = light.timeout, quiet = 0.08)

Send `cmd` and return the laser's reply: the first non-empty line, stripped of line ends and prompt characters.
Throws, naming `cmd`, if nothing arrives within `timeout` seconds or the reply is not a complete line. After the
line, `quiet` seconds of silence end the read, so a reply spread over several lines (a blank line before the value,
say) is read whole. The command and its reply hold `light.lock`.
"""
function query(light::CoherentSapphire, cmd::AbstractString; timeout::Real = light.timeout, quiet::Float64 = QUIET)
    lock(light.lock) do
        buf = _exchange(light, cmd, timeout; quiet, hard = true)
        line = _first_line(buf)
        if line === nothing
            what = isempty(strip(String(copy(buf)))) ? "no reply" : "an incomplete reply ($(repr(String(copy(buf)))))"
            error("$(light.unique_id): $what to $cmd within $(timeout) s on $(light.portname)")
        end
        return line
    end
end

# The reply to `cmd` as a finite number of type `T` (`Int` or `Float64`); the whole reply must be the number.
function _query_value(light::CoherentSapphire, cmd::AbstractString, ::Type{T}) where {T <: Union{Int, Float64}}
    reply = query(light, cmd)
    x = tryparse(T, reply)
    (x === nothing || !isfinite(x)) &&
        error("$(light.unique_id): reply to $cmd is not $(T === Int ? "an integer" : "a number"): $(repr(reply))")
    return x
end

# `?L` as 0 or 1.
function _query_emission(light::CoherentSapphire)
    seen = _query_value(light, "?L", Int)
    seen in (0, 1) || error("$(light.unique_id): reply to ?L is $seen, not 0 or 1")
    return seen
end

"""
    status(light::CoherentSapphire)

Return the laser's status word from `?STA` as an `Int`. Throws if the laser does not answer with one.
"""
status(light::CoherentSapphire) = _query_value(light, "?STA", Int)

# The one confirmed set: send `cmd` without relying on its acknowledgement, then read the laser back with `ask`, a
# query command paired with the function that reads it, until `taken(seen)`, for about three reply timeouts (a
# read-back that starts just before the limit can run past it). `record!(seen)` stores every value read, since it is
# a measurement; a command the laser did not take throws, naming `what` and the query.
function _set!(light::CoherentSapphire, cmd::AbstractString, what::AbstractString, ask::Pair, record!, taken)
    lock(light.lock) do
        _exchange(light, cmd, SETTLE)
        t0 = time()
        while true
            seen = last(ask)(light)
            record!(seen)
            taken(seen) && return nothing
            time() - t0 > 3 * light.timeout &&
                error("$(light.unique_id): $what did not take, $cmd sent, $(first(ask)) reads $seen")
            sleep(0.1)
        end
    end
end

_set_emission!(light::CoherentSapphire, on::Bool) = _set!(light, on ? "L=1" : "L=0", "emission", "?L" => _query_emission,
    seen -> light.properties.is_on = seen == 1, ==(on ? 1 : 0))

"""
    initialize(light::CoherentSapphire)

Open the serial port, turn off the command prompt and echo, and read the laser's status, emission state and
power setpoint. Does not change emission. Throws if the laser does not answer, or answers `?STA`, `?L` or `?SP`
with something that is not a number (`?L` must be 0 or 1); a port it opened is then closed, so `initialize` can be
called again. `is_on` keeps what `?L` answered, if it did.
"""
function initialize(light::CoherentSapphire)
    lock(light.lock) do
        opened = false
        if light.io === nothing
            light.io = open_port[](light.portname, light.baudrate)
            opened = true
        end
        try
            _exchange(light, ">=0", SETTLE)
            _exchange(light, "E=0", SETTLE)
            sta = status(light)
            light.properties.is_on = _query_emission(light) == 1    # kept also when the next query fails
            setpoint = _query_value(light, "?SP", Float64)
            light.properties.power = setpoint
            light.connectionstatus = true
            @info "$(light.unique_id) connected" port = light.portname status = sta
        catch
            light.connectionstatus = false
            if opened
                io = light.io
                light.io = nothing
                try
                    close(io)
                catch
                end
            end
            rethrow()
        end
    end
    return nothing
end

"""
    shutdown(light::CoherentSapphire)

Turn emission off and close the port. The port is closed and `connectionstatus` cleared even when switching off
fails, and the failure is then thrown; `is_on` holds what `?L` last read, or what it was if the laser did not
answer. Does nothing when the port is not open.
"""
function shutdown(light::CoherentSapphire)
    lock(light.lock) do
        light.io === nothing && return nothing
        try
            _set_emission!(light, false)
        finally
            io = light.io
            light.io = nothing
            light.connectionstatus = false
            close(io)
        end
    end
    return nothing
end

"""
    setpower(light::CoherentSapphire, power::Float64)

Set the power setpoint in mW, rounded to the laser's 0.1 mW resolution. Errors, before anything is sent, if
`power` is outside a `min_power` or `max_power` given to the constructor. With none given the laser's own range
applies: a setpoint it refuses throws when `?SP` does not read back the setpoint within about three reply
timeouts. `light.properties.power` records every setpoint `?SP` reads, so after a refused set it holds what the
laser holds, not what was asked for.
"""
function LightSourceInterface.setpower(light::CoherentSapphire, power::Float64)
    lo = light.min_power
    hi = light.max_power
    (lo === nothing || power >= lo) && (hi === nothing || power <= hi) ||
        error("$(light.unique_id): power $power mW is outside [$(something(lo, "-Inf")), $(something(hi, "Inf"))]")
    # The Sapphire stores setpoints in 0.1 mW steps, so ?SP reads back the
    # requested value rounded to one decimal (P=57.143 -> ?SP 57.1). Round to the
    # hardware's resolution first and verify against that, or the check below
    # fails on a setpoint the laser accepted correctly.
    target = round(power, digits = 1)
    # The controller accepts the setpoint immediately but ?SP lags by up to ~1 s.
    _set!(light, "P=" * string(target), "setpoint", "?SP" => l -> _query_value(l, "?SP", Float64),
        sp -> light.properties.power = sp, sp -> isapprox(sp, target; atol = 0.05))
    return nothing
end

"""
    getpower(light::CoherentSapphire)

Return the measured output power in mW from `?P`. Zero when emission is off. Throws if the laser does not answer
with a number.
"""
getpower(light::CoherentSapphire) = _query_value(light, "?P", Float64)

"""
    light_on(light::CoherentSapphire)

Enable emission at the current setpoint and read `?L` back. If the laser did not take the command, or its answer cannot
be read, switch emission off again and throw. `is_on` is then `false` only if the laser reported off; it is `true` if
the laser may be on.
"""
function LightSourceInterface.light_on(light::CoherentSapphire)
    lock(light.lock) do
        _port(light)                        # not open: nothing is sent and nothing changes
        light.properties.is_on = true       # on, or not known to be off, from the moment `L=1` is sent until `?L` answers
        try
            _set_emission!(light, true)
        catch
            light.properties.is_on = true   # also after a `?L` that read 0 before the laser had followed `L=1`
            try
                _set_emission!(light, false)
            catch e
                @error "$(light.unique_id): light_on failed, and so did switching off after it; is_on is $(light.properties.is_on)" exception = e
            end
            rethrow()
        end
    end
    return nothing
end


"""
    light_off(light::CoherentSapphire)

Disable emission. Reads `?L` back and throws if the laser did not take the command; `is_on` then holds what the
laser reported, so a laser still emitting is recorded as on.
"""
function LightSourceInterface.light_off(light::CoherentSapphire)
    _set_emission!(light, false)
    return nothing
end

"""
    export_state(light::CoherentSapphire)

Return the `(attributes, data, children)` triple used by the state exporter.
"""
function export_state(light::CoherentSapphire)
    attributes = Dict{String, Any}(
        "unique_id" => light.unique_id,
        "laser_color" => light.laser_color,
        "port" => light.portname,
        "power_unit" => light.properties.power_unit,
        "power" => light.properties.power,
        "is_on" => light.properties.is_on,
        "min_power" => something(light.min_power, NaN),
        "max_power" => something(light.max_power, NaN),
        "connected" => light.connectionstatus
    )

    data = nothing
    children = Dict{String, Any}()

    return attributes, data, children
end

end
