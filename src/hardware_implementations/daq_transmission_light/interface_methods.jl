# One AO line: the single-line lights' write-and-record operations (shared with CrystaLaser).
# An AO level with a DO enable line: the enable-line operations (shared with VortranLaser).
# Both implementations are in NIDAQcard's voltage_lights.jl.
initialize(light::DaqTrLight) = has_enable_line(light) ?
    NIDAQcard._enable_line_initialize!(light) : NIDAQcard._single_line_off!(light; clear_stage=true)
shutdown(light::DaqTrLight) = has_enable_line(light) ?
    NIDAQcard._enable_line_shutdown!(light, :channel) : NIDAQcard._single_line_off!(light; clear_stage=true)
LightSourceInterface.setpower(light::DaqTrLight, voltage::Float64) = has_enable_line(light) ?
    NIDAQcard._enable_line_setpower!(light, voltage, :channel) : NIDAQcard._single_line_setpower!(light, voltage)
LightSourceInterface.light_on(light::DaqTrLight) = has_enable_line(light) ?
    NIDAQcard._enable_line_on!(light) : NIDAQcard._single_line_on!(light)
LightSourceInterface.light_off(light::DaqTrLight) = has_enable_line(light) ?
    NIDAQcard._enable_line_off!(light, :channel) : NIDAQcard._single_line_off!(light)
LightSourceInterface._power_settings(light::DaqTrLight) = NIDAQcard._voltage_panel_settings(light)
function export_state(light::DaqTrLight)
    attributes, data, children = NIDAQcard._voltage_light_state(light)
    has_enable_line(light) && (attributes["do_channel"] = light.do_channel)
    return attributes, data, children
end
