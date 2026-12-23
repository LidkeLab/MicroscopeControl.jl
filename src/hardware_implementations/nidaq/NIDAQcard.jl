"""
    Module for the NI USB DAQs. The driver runs on [`MicroscopeControl.NIDAQmx`](@ref), bound here as
    `NIDAQcard.NIDAQmx`.
"""
module NIDAQcard

import ...MicroscopeControl: NIDAQmx
using ...MicroscopeControl.HardwareInterfaces.DAQInterface

import ...MicroscopeControl: export_state, initialize, shutdown
import ...MicroscopeControl.HardwareInterfaces.LightSourceInterface: AbstractModulationControl, setpower, output_id, holds_resources

export NIdaq, gui, showdevices, showchannels, createtask, setvoltage, readvoltage, deletetask #, export_state
export NIDAQModulator
# Helpers the TTL shutter and the NI-line lights share, public and not exported: one NI line write, and the check that a
# channel names one digital line.
public digital_line, write_line


include("types.jl")
include("interface_methods.jl")
include("../daq_lights/voltage_lights.jl")
include("modulator.jl")

end
