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


include("types.jl")
include("interface_methods.jl")
include("voltage_lights.jl")
include("modulator.jl")

end
