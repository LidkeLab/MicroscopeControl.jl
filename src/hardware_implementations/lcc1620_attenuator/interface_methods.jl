"""
    initialize(attenuator::LCC1620)

Open the Triggerscope serial port (if not already open — the scope may be
shared with another attenuator), set the DAC channel range to 0-5 V, and
drive to `min_voltage`. Throws when any of these fails.

`[limitation]` By the source of some versions of the Triggerscope's firmware, a range command
sets the board's other outputs to their lowest voltage, which opens every other attenuator on
it while its record stays as it was. Not checked on a board. Initialize every attenuator with
the light source off, before any of them is used.
"""
function initialize(attenuator::LCC1620)
    isopen(attenuator.scope.sp) || initialize(attenuator.scope)
    attenuator.properties.drive_voltage = attenuator.properties.transmission = NaN     # not known until it is sent
    setrange(attenuator.scope, attenuator.dac_channel, ZEROTOFIVE)
    setdrivevoltage(attenuator, attenuator.properties.min_voltage)
    return nothing
end

# A command that is not sent throws: a caller that goes on believes the light is at the power it asked for. The port is
# looked at under the scope's lock, so a command waits while another attenuator's failed command resets the port.
function AttenuatorInterface.setdrivevoltage(attenuator::LCC1620, voltage::Float64)
    lo, hi = attenuator.properties.min_voltage, attenuator.properties.max_voltage
    lo <= voltage <= hi || throw(ArgumentError(
        "LCC1620 \"$(attenuator.unique_id)\": $voltage V was not sent, the drive voltage goes from $lo to $hi V"))
    return lock(attenuator.scope.lock) do
        isopen(attenuator.scope.sp) || error("LCC1620 \"$(attenuator.unique_id)\": $voltage V was not sent, the " *
            "Triggerscope's serial port $(attenuator.scope.portname) is not open; call initialize first")
        _send!(attenuator, voltage)
    end
end

# Send a voltage and record it; the only place that does either. It goes out in the code of the range that the scope has on
# record for the channel. When that is not the 0-5 V of `initialize` (this attenuator was not initialized, or someone
# changed the range on the scope), the board may be on another one, so the voltage is recorded as not known. It is not
# refused: the command may be the one that takes the light away, and `initialize` opens the attenuator. Nor is the range
# sent first: that may open the other attenuators (see `initialize`). Called with the scope's lock held, which keeps the
# range, the voltage and the record together.
function _send!(attenuator::LCC1620, voltage::Float64)
    scope, channel, properties = attenuator.scope, attenuator.dac_channel, attenuator.properties
    try
        setdac(scope, channel, voltage)
    catch   # the command may have gone out (a lost reply, a Ctrl-C): which voltage is on the line is not known
        properties.drive_voltage = NaN
        properties.transmission = NaN
        rethrow()
    end
    properties.drive_voltage = scope.dacranges[channel] == ZEROTOFIVE ? voltage : NaN
    properties.transmission = voltage_to_transmission(attenuator, properties.drive_voltage)
    return nothing
end

function AttenuatorInterface.getdrivevoltage(attenuator::LCC1620)
    return attenuator.properties.drive_voltage
end

function AttenuatorInterface.settransmission(attenuator::LCC1620, transmission::Float64)
    isempty(attenuator.properties.cal_voltages) && error("LCC1620 \"$(attenuator.unique_id)\": a transmission of " *
        "$transmission was not sent, no calibration is set; call set_calibration! first")
    0.0 <= transmission <= 1.0 || throw(ArgumentError(
        "LCC1620 \"$(attenuator.unique_id)\": a transmission of $transmission was not sent, it goes from 0 to 1"))
    voltage = interp1(attenuator.properties.cal_transmissions,
        attenuator.properties.cal_voltages, transmission)
    setdrivevoltage(attenuator, voltage)
    return nothing
end

function AttenuatorInterface.gettransmission(attenuator::LCC1620)
    return attenuator.properties.transmission
end

function AttenuatorInterface.set_calibration!(attenuator::LCC1620,
    voltages::Vector{Float64}, transmissions::Vector{Float64})
    # a table that is refused throws too: a caller that goes on would have its transmissions read in the old one
    length(voltages) == length(transmissions) || throw(DimensionMismatch(
        "$(length(voltages)) voltages and $(length(transmissions)) transmissions; they must have the same length"))
    length(voltages) >= 2 || throw(ArgumentError("the calibration table needs at least 2 points"))
    # by differences, which are false for NaN: `issorted` takes NaN as the largest number
    all(>=(0), diff(voltages)) || throw(ArgumentError("voltages must be numbers sorted in increasing order"))
    steps = diff(transmissions)
    all(>=(0), steps) || all(<=(0), steps) || throw(ArgumentError(
        "transmissions must be numbers that only rise or only fall, so settransmission can invert the table"))
    # a photodiode that read nothing: every transmission would send the first voltage, which opens an LCC1620
    first(transmissions) == last(transmissions) && throw(ArgumentError(
        "transmissions are all $(first(transmissions)), so settransmission cannot find a voltage in the table"))
    attenuator.properties.cal_voltages = copy(voltages)
    attenuator.properties.cal_transmissions = copy(transmissions)
    attenuator.properties.transmission =
        voltage_to_transmission(attenuator, attenuator.properties.drive_voltage)
    return nothing
end

"""
    voltage_to_transmission(attenuator::LCC1620, voltage::Float64)

Look up the transmission for a given drive voltage from the calibration table.
Returns `NaN` if no calibration is set, or for the `NaN` of an unknown voltage.
"""
function voltage_to_transmission(attenuator::LCC1620, voltage::Float64)
    if isempty(attenuator.properties.cal_voltages) || isnan(voltage)
        return NaN
    end
    return interp1(attenuator.properties.cal_voltages,
        attenuator.properties.cal_transmissions, voltage)
end

"""
    interp1(x::Vector{Float64}, y::Vector{Float64}, xq::Float64)

Linear interpolation of `y` over monotonic `x` at query point `xq`,
clamped to the table endpoints. `x` may be increasing or decreasing.
"""
function interp1(x::Vector{Float64}, y::Vector{Float64}, xq::Float64)
    if x[end] < x[1]
        x = reverse(x)
        y = reverse(y)
    end
    if xq <= x[1]
        return y[1]
    elseif xq >= x[end]
        return y[end]
    end
    i = searchsortedlast(x, xq)
    frac = (xq - x[i]) / (x[i+1] - x[i])
    return y[i] + frac * (y[i+1] - y[i])
end

"""
    shutdown(attenuator::LCC1620)

Drive the DAC channel to `min_voltage` (0 V = full transmission on the
LCC1620). The Triggerscope serial port is left open — it may be shared with
another attenuator; shut the scope down separately when done with all
channels. With the port already closed it sends nothing and returns: the
channel, and the recorded drive voltage, stay as they are.
"""
function shutdown(attenuator::LCC1620)
    lock(attenuator.scope.lock) do
        isopen(attenuator.scope.sp) && _send!(attenuator, attenuator.properties.min_voltage)
    end
    return nothing
end

"""
    export_state(attenuator::LCC1620)
"""
function export_state(attenuator::LCC1620)
    attributes = Dict{String, Any}(
        "unique_id" => attenuator.unique_id,
        # Attenuator properties
        "drive_voltage" => attenuator.properties.drive_voltage,
        "transmission" => attenuator.properties.transmission,
        "min_voltage" => attenuator.properties.min_voltage,
        "max_voltage" => attenuator.properties.max_voltage,
        # Calibration lookup table
        "cal_voltages" => copy(attenuator.properties.cal_voltages),
        "cal_transmissions" => copy(attenuator.properties.cal_transmissions),
        # Triggerscope channel
        "dac_channel" => attenuator.dac_channel,
        "scope_devicename" => attenuator.scope.devicename,
        "scope_portname" => attenuator.scope.portname
    )

    data = nothing

    children = Dict{String, Any}()

    return attributes, data, children
end
