# The level (AO) and the emission enable (DO) are separate lines; the shared
# implementation is in NIDAQcard's voltage_lights.jl, as for a DaqTrLight with a `do_channel`.
initialize(light::VortranLaser) = NIDAQcard._enable_line_initialize!(light)
LightSourceInterface.setpower(light::VortranLaser, voltage::Float64) = NIDAQcard._enable_line_setpower!(light, voltage, :ao_channel)
LightSourceInterface.light_on(light::VortranLaser) = NIDAQcard._enable_line_on!(light)
LightSourceInterface.light_off(light::VortranLaser) = NIDAQcard._enable_line_off!(light, :ao_channel)
shutdown(light::VortranLaser) = NIDAQcard._enable_line_shutdown!(light, :ao_channel)

LightSourceInterface._power_settings(light::VortranLaser) = NIDAQcard._voltage_panel_settings(light)
export_state(light::VortranLaser) = NIDAQcard._voltage_light_state(light; separate_enable=true)
