"""
    DaqTrLight(; daq=NIdaq(), channel=nothing, do_channel=nothing, properties, ...)

A transmitted-light source on an NI DAQ, wired one of two ways:

- **one AO line** (`do_channel = nothing`, the default): the AO line controls both level and
  emission. `setpower` takes volts and stages the request unless `line_enabled` permits a write.
  The next successful `light_on` applies a staged request and clears `level_staged`. With no staged
  request, `light_on` writes 1.0 V clamped to the voltage range and records that default.
  `initialize`, `light_off` and `shutdown` write 0 V before recording off. All preserve the requested
  level (initially `NaN`); only `light_off` preserves a pending stage. A failed off records possible
  emission (`is_on = true`) but revokes permission to write levels (`line_enabled = false`).
- **an AO level and a DO enable** (`do_channel` names a digital line, e.g. `"Dev1/port0/line12"`):
  for a lamp or lamp driver that is not fully dark with 0 V on its analog input, so a level of 0
  cannot switch it off. `do_channel` must name exactly one line (`.../portN/lineK`; a port, a range
  or a list throws `ArgumentError`), and with it `channel` must resolve: an AO channel that
  discovery does not find throws `ArgumentError` at construction. The AO line (`channel`) holds the
  level and the DO line the emission, as on [`VortranLaser`](@ref), whose implementation it shares:
  `setpower` writes the level whether on or off, `light_on` drives the line high, `light_off` drives
  it low (and only if that fails writes 0 V, keeping the possible-emission report), `initialize`
  drives the line low, `shutdown` attempts both the line low and 0 V and reports every failure. A
  failed write to the line records possible emission.

A named `channel` skips discovery. Otherwise the legacy device/channel selection applies
(`device_index`, the first AO channel). Default properties use volts and the voltage bounds. A
supplied `properties` object is kept unchanged; accepted commands update its `power` only when its
unit is "V".
"""
mutable struct DaqTrLight <: LightSource
    unique_id::String
    properties::LightSourceProperties
    daq::DAQ
    min_voltage::Float64
    max_voltage::Float64
    channelsAO::Array{String}
    channelsDO::Array{String}
    channel::String
    level_requested::Float64
    level_staged::Bool
    line_enabled::Bool
    lock::ReentrantLock
    do_channel::String          # "" = one AO line; otherwise the DO line that enables emission
end

function DaqTrLight(;
    unique_id::String="DaqTrLight",
    min_voltage=0.0, max_voltage=5.0,
    properties::LightSourceProperties=LightSourceProperties("V", 0.0, false, min_voltage, max_voltage),
    device_index::Int=2,
    daq::DAQ=NIdaq(), channel::Union{Nothing,String}=nothing,
    do_channel::Union{Nothing,String}=nothing)
    if do_channel !== nothing
        NIDAQcard.single_line(do_channel) === nothing && throw(ArgumentError(
            "DaqTrLight $unique_id: do_channel must name exactly one digital line (.../portN/lineK), got \"$do_channel\"; " *
            "pass nothing for a one-line light"))
    end
    if channel === nothing
        channelsAO, channelsDO = NIDAQcard._light_channels(daq, unique_id, device_index)
        channel = NIDAQcard._discovered_channel(channelsAO, 1)
        # An enable line with no level channel would switch the lamp on at an unknown level.
        do_channel !== nothing && isempty(channel) && throw(ArgumentError(
            "DaqTrLight $unique_id: no AO channel found on NI-DAQ device $device_index; pass channel with do_channel"))
    else
        channelsAO, channelsDO = [channel], String[]
    end
    do_channel === nothing || (channelsDO = [do_channel])
    return DaqTrLight(unique_id, properties, daq, min_voltage, max_voltage,
        channelsAO, channelsDO, channel, NaN, false, false, ReentrantLock(), something(do_channel, ""))
end

"Whether the light has a separate DO enable line (`do_channel`)."
has_enable_line(light::DaqTrLight) = !isempty(light.do_channel)
