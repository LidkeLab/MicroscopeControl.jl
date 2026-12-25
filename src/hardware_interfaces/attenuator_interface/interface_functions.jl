
"""
    setdrivevoltage(attenuator::Attenuator, voltage::Float64)

Set the raw drive voltage of the attenuator. When it returns, the command was sent. A
command that was not sent throws (a device whose connection is not open, or a voltage it does not
take), and `getdrivevoltage` then gives what it gave before. A command that failed on the way
throws too; the voltage is then unknown, and `getdrivevoltage` gives `NaN` until the next one.
It also gives `NaN` after a command to a device that was not initialized.

# Arguments
- `attenuator::Attenuator`: An Attenuator type.
- `voltage::Float64`: The drive voltage to set, unit: volt.
"""
function setdrivevoltage(attenuator::Attenuator, voltage::Float64)
    # set the drive voltage of the attenuator
    error("setdrivevoltage not implemented for $(typeof(attenuator))")
end

"""
    getdrivevoltage(attenuator::Attenuator)

Get the last drive voltage sent to the attenuator, `NaN` if it is unknown because a command
failed on the way or the attenuator was not initialized. The attenuator is not read.

# Arguments
- `attenuator::Attenuator`: An Attenuator type.

# Returns
- `voltage::Float64`: The last drive voltage sent, unit: volt.
"""
function getdrivevoltage(attenuator::Attenuator)
    # get the drive voltage of the attenuator
    error("getdrivevoltage not implemented for $(typeof(attenuator))")
end

"""
    settransmission(attenuator::Attenuator, transmission::Float64)

Set the transmission of the attenuator (0 to 1) using the stored
voltage-to-transmission calibration (see `set_calibration!`). Like `setdrivevoltage`, it
throws when nothing was sent, and also when no calibration is set.

# Arguments
- `attenuator::Attenuator`: An Attenuator type.
- `transmission::Float64`: The transmission to set, between 0 and 1.
"""
function settransmission(attenuator::Attenuator, transmission::Float64)
    # set the transmission of the attenuator
    error("settransmission not implemented for $(typeof(attenuator))")
end

"""
    gettransmission(attenuator::Attenuator)

Get the current transmission of the attenuator (0 to 1), `NaN` if no
calibration has been set or the drive voltage is unknown.

# Arguments
- `attenuator::Attenuator`: An Attenuator type.

# Returns
- `transmission::Float64`: The current transmission, between 0 and 1.
"""
function gettransmission(attenuator::Attenuator)
    # get the transmission of the attenuator
    error("gettransmission not implemented for $(typeof(attenuator))")
end

"""
    set_calibration!(attenuator::Attenuator, voltages::Vector{Float64}, transmissions::Vector{Float64})

Store a voltage-to-transmission calibration lookup table, measured externally
(e.g. with a photodiode in a characterization script). The table is used by
`settransmission` and `gettransmission` via linear interpolation. A table that cannot be
used throws, and the one stored before stays.

# Arguments
- `attenuator::Attenuator`: An Attenuator type.
- `voltages::Vector{Float64}`: Drive voltages, unit: volt.
- `transmissions::Vector{Float64}`: Measured transmissions (0 to 1), same length as `voltages`.
"""
function set_calibration!(attenuator::Attenuator, voltages::Vector{Float64}, transmissions::Vector{Float64})
    # store the calibration lookup table
    error("set_calibration! not implemented for $(typeof(attenuator))")
end
