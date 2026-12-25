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

A TTL shutter has no readback. `is_open_requested` is what the last command asked for, once it completed (its write and
the clearing of its task both returned). It is `nothing`, not known, before the first command, during one and after one that
threw, whose level may be on the line. It is not evidence of the shutter's position.
A lock serializes the write and the record, so two tasks cannot record out of order.

# Fields
- `unique_id`: identifier for state export.
- `daq`: the DAQ card that owns the line.
- `channel`: the digital output line, e.g. "Dev1/port0/line3".
- `is_open_requested`: what the last command asked for; `nothing` before the first, during one and after one that threw.
- `lock`: held around each command's write and record.
"""
mutable struct ShutterTTL <: AbstractInstrument
    unique_id::String
    daq::DAQ
    channel::String
    is_open_requested::Union{Nothing,Bool}
    lock::ReentrantLock

    function ShutterTTL(unique_id::String, daq::DAQ, channel::String)
        return new(unique_id, daq, NIDAQcard.digital_line(channel, "ShutterTTL"), nothing, ReentrantLock())
    end
end

function ShutterTTL(channel::String;
                    unique_id::String = "ShutterTTL_" * replace(channel, '/' => '_'),
                    daq::DAQ = NIdaq())
    return ShutterTTL(unique_id, daq, channel)
end
