# One AO line: the single-line lights' write-and-record operations (shared with CrystaLaser).
# An AO level with a DO enable line: the enable-line operations (shared with VortranLaser).
# Both implementations are in voltage_lights.jl.
initialize(light::DaqTrLight) = has_enable_line(light) ?
    _enable_line_initialize!(light) : _single_line_off!(light; clear_stage=true)
shutdown(light::DaqTrLight) = has_enable_line(light) ?
    _enable_line_shutdown!(light, :channel) : _single_line_off!(light; clear_stage=true)
LightSourceInterface.setpower(light::DaqTrLight, voltage::Float64) = has_enable_line(light) ?
    _enable_line_setpower!(light, voltage, :channel) : _single_line_setpower!(light, voltage)
LightSourceInterface.light_on(light::DaqTrLight) = has_enable_line(light) ?
    _enable_line_on!(light) : _single_line_on!(light)
LightSourceInterface.light_off(light::DaqTrLight) = has_enable_line(light) ?
    _enable_line_off!(light, :channel) : _single_line_off!(light)
LightSourceInterface.power_settings(light::DaqTrLight) = _voltage_panel_settings(light)
function export_state(light::DaqTrLight)
    attributes, data, children = _voltage_light_state(light)
    has_enable_line(light) && (attributes["do_channel"] = light.do_channel)
    return attributes, data, children
end
