"""
    ShutterTTL(channel; unique_id, daq)

A shutter whose controller is switched by one digital output line on an NI card
(a solenoid shutter controller in trigger mode, for example): high opens the
shutter, low closes it.

Ported from `MIC_ShutterTTL` in LidkeLab/matlab-instrument-control.

`channel` is one digital line, `"Dev1/port0/line3"`; a whole port, a range or a
list of lines is an `ArgumentError`, because the driver writes a level to the
line, not a word to a port. `unique_id` defaults to a name that includes the
channel, so two shutters on one card differ.

Building a `ShutterTTL` writes nothing to the card: a second object for a line
already in use does not move that shutter. [`initialize`](@ref) closes the
shutter.

A TTL shutter has no readback. `is_open_requested` is what was last commanded,
set after the write to the line returned, and is `nothing` until a command has
been written; it is not evidence of the shutter's position.

# Fields
- `unique_id`: identifier for state export.
- `daq`: the DAQ card that owns the line.
- `channel`: the digital output line, e.g. "Dev1/port0/line3".
- `is_open_requested`: last commanded state, `nothing` before the first command.
"""
mutable struct ShutterTTL <: AbstractInstrument
    unique_id::String
    daq::DAQ
    channel::String
    is_open_requested::Union{Nothing,Bool}

    function ShutterTTL(unique_id::String, daq::DAQ, channel::String)
        NIDAQcard.single_line(channel) === nothing && throw(ArgumentError(
            "ShutterTTL: channel must be one digital line such as \"Dev1/port0/line3\", got $(repr(channel))"))
        return new(unique_id, daq, channel, nothing)
    end
end

function ShutterTTL(channel::String;
                    unique_id::String = "ShutterTTL_" * replace(channel, '/' => '_'),
                    daq::DAQ = NIdaq())
    return ShutterTTL(unique_id, daq, channel)
end
