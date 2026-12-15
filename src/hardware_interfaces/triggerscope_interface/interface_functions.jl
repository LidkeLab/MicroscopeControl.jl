#These are functions that are used to interact with DAQ devices, these must be implemented for each device and are general

# #Start and Stop the Device
# function initialize(trig::TRIG)
#     @error "initialize not implemented"
# end

# function shutdown(trig::TRIG)
#     @error "shutdown not implemented"
# end

"""
    Base.reset(trig::TRIG)

Reset the trigger/DAQ device to its default state.

Extends `Base.reset` (rather than a locally-exported generic) because
`reset` is already an exported Base binding; a same-named export here would
just recreate the top-level ambiguity this generic is meant to resolve.

# Arguments
- `trig::TRIG`: A TRIG type.
"""
function Base.reset(trig::TRIG)
    error("reset not implemented for $(typeof(trig))")
end

#Functions to set and read values from the DAQ device
"""
    TrigInterface.setoutputvalue(trig::TRIG, output::Output, channel::Int, value)

Command `channel` of the output group `output` to `value` (volts for an analog group, `Bool` for a digital one)
and record it in `output.values`. Public, not exported.
"""
function setoutputvalue(trig::TRIG, output::Output, channel::Int, value::Any)
    error("setoutputvalue not implemented for $(typeof(trig))")
end

"""
    TrigInterface.setoutputrange(trig::TRIG, output::Output, channel::Int, range)

Set the output range of `channel` in `output`, for groups whose range can change (`output.israngevariable`). `range` is
one of `output.ranges`' element type, which is `Triggerscope.Range` for `Triggerscope4`'s DAC group; `Triggerscope4`
also takes the range's integer code, which the shared panel passes, but logs an `@error` that the datatype is not a
`Range` first. Public, not exported.
"""
function setoutputrange(trig::TRIG, output::Output, channel::Int, range::Any)
    error("setoutputrange not implemented for $(typeof(trig))")
end

"""
    TrigInterface.getoutputvalue(trig::TRIG, output::Output, channel::Int)

The value `output.values` holds for `channel`: the last value the panel or a `setoutputvalue` call asked for, which a
driver may record before it sends it. For `Triggerscope4` it is set before the command goes out, so after a failed write
it holds the value that was refused, and a `setdac` made directly on the driver does not change it; it can differ from
what the board is outputting. Public, not exported.
"""
function getoutputvalue(trig::TRIG, output::Output, channel::Int)
    error("getoutputvalue not implemented for $(typeof(trig))")
end

"""
    TrigInterface.getinputvalue(trig::TRIG, input::Input, channel::Int)

The value of `channel` of the input group `input`. Public, not exported. `[limitation]` `Triggerscope4` cannot read its
inputs this way: its method logs an error and returns the stored `input.values[channel]`.
"""
function getinputvalue(trig::TRIG, input::Input, channel::Int)
    error("getinputvalue not implemented for $(typeof(trig))")
end

