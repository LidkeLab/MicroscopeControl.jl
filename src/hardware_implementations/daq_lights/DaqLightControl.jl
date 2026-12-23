"""
    DaqLightControl

The lights driven through an NI-DAQ card: `CrystaLaser` (one analog line), `VortranLaser` (an analog level and a
digital enable line) and `DaqTrLight` (transmitted light, wired either way), with the write-and-record operations they
share. `CrystaLaserControl`, `VortranLaserControl` and `TransmissionDaqControl` are other names for this module.
Citation: Ali Kazemi Nasaban Shotorban & Sheng Liu, Lidke Lab, UNM
"""
module DaqLightControl

using ...MicroscopeControl.HardwareInterfaces.DAQInterface: DAQ

using ...MicroscopeControl.HardwareInterfaces.LightSourceInterface
using ...MicroscopeControl.HardwareImplementations.NIDAQcard
using ...MicroscopeControl.HardwareImplementations.NIDAQcard: digital_line, write_line

import ...MicroscopeControl: export_state, initialize, shutdown
import ...MicroscopeControl.HardwareInterfaces.LightSourceInterface: gui as laser_561_gui
import ...MicroscopeControl.HardwareInterfaces.LightSourceInterface: gui as laser_488_gui
import ...MicroscopeControl.HardwareInterfaces.LightSourceInterface: gui as tr_light_gui
import ...MicroscopeControl.HardwareImplementations.NIDAQcard: gui as nidaq_gui

export CrystaLaser, VortranLaser, DaqTrLight
export laser_561_gui, laser_488_gui, tr_light_gui, nidaq_gui
export light_on, light_off, setpower

# Each light had a module of its own. The old names are bound and exported here, not in the enclosing module, so that
# `using MicroscopeControl.CrystaLaserControl` still brings the name `CrystaLaserControl` into scope.
const CrystaLaserControl = @__MODULE__
const VortranLaserControl = @__MODULE__
const TransmissionDaqControl = @__MODULE__
export CrystaLaserControl, VortranLaserControl, TransmissionDaqControl

"""
    laser_561_gui(light::LightSource) -> GLMakie.Screen

The same function as `gui`, under the name this module exports for its light. For a `CrystaLaser` it opens
a panel in the light's own power unit and range and returns its `GLMakie.Screen`; opening the panel issues no
command. Closing the panel does not switch the light off. Needs a display (GLMakie).
"""
laser_561_gui

"""
    laser_488_gui(light::LightSource) -> GLMakie.Screen

The same function as `gui`, under the name this module exports for its light. For a `VortranLaser` it opens
a panel in the light's own power unit and range and returns its `GLMakie.Screen`; opening the panel issues no
command. Closing the panel does not switch the light off. Needs a display (GLMakie).
"""
laser_488_gui

"""
    tr_light_gui(light::LightSource) -> GLMakie.Screen

The same function as `gui`, under the name this module exports for its light. For a `DaqTrLight` it opens
a panel in the light's own power unit and range and returns its `GLMakie.Screen`; opening the panel issues no
command. Closing the panel does not switch the light off. Needs a display (GLMakie).
"""
tr_light_gui

"""
    nidaq_gui(device)

Another name for `gui`, the one function every device's control panel is a method of.
This module exports it next to its light types, so `nidaq_gui(card)` on an `NIdaq` opens the DAQ card's panel and
`nidaq_gui(light)` opens the light's. Needs a display (GLMakie).
"""
nidaq_gui

include("voltage_lights.jl")
include("crysta_laser_561/types.jl")
include("crysta_laser_561/interface_methods.jl")
include("vortran_laser_488/types.jl")
include("vortran_laser_488/interface_methods.jl")
include("daq_transmission_light/types.jl")
include("daq_transmission_light/interface_methods.jl")

end
