"""
    ShutterTTLControl

A module for controlling a TTL-triggered shutter through a NIDAQ card.
"""
module ShutterTTLControl

using GLMakie

using ...MicroscopeControl.HardwareInterfaces.DAQInterface: DAQ
using ...MicroscopeControl.HardwareImplementations.NIDAQcard
using ...MicroscopeControl: AbstractInstrument, gui_on

import ...MicroscopeControl: export_state, gui, initialize, shutdown

export ShutterTTL, open_shutter, close_shutter

include("types.jl")
include("interface_methods.jl")
include("gui.jl")

end
