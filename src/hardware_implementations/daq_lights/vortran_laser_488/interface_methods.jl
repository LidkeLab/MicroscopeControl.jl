# The level (AO) and the emission enable (DO) are separate lines; the shared
# implementation is in voltage_lights.jl, as for a DaqTrLight with a `do_channel`.
initialize(light::VortranLaser) = _enable_line_initialize!(light)
LightSourceInterface.setpower(light::VortranLaser, voltage::Float64) = _enable_line_setpower!(light, voltage, :ao_channel)
LightSourceInterface.light_on(light::VortranLaser) = _enable_line_on!(light)
LightSourceInterface.light_off(light::VortranLaser) = _enable_line_off!(light, :ao_channel)
shutdown(light::VortranLaser) = _enable_line_shutdown!(light, :ao_channel)

LightSourceInterface.power_settings(light::VortranLaser) = _voltage_panel_settings(light)
export_state(light::VortranLaser) = _voltage_light_state(light; separate_enable=true)
