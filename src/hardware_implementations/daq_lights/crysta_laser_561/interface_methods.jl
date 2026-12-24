# The two single-line lights share every write-and-record operation.
initialize(light::CrystaLaser) = _single_line_off!(light; clear_stage=true)
shutdown(light::CrystaLaser) = _single_line_off!(light; clear_stage=true)
LightSourceInterface.setpower(light::CrystaLaser, voltage::Float64) = _single_line_setpower!(light, voltage)
LightSourceInterface.light_on(light::CrystaLaser) = _single_line_on!(light)
LightSourceInterface.light_off(light::CrystaLaser) = _single_line_off!(light)
LightSourceInterface.power_settings(light::CrystaLaser) = _voltage_panel_settings(light)
export_state(light::CrystaLaser) = _voltage_light_state(light)
