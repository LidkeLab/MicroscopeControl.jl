"""
    LightSourceInterface.power_settings(light::LightSource) -> NamedTuple

What the shared light panel shows and commands, as `(lo, hi, requested, unit)`: the lowest and highest level, the level
the panel starts its slider at, and the unit label. The fallback reads `properties.min_power`, `max_power`, `power` and
`power_unit`, so `requested` is whatever the driver last stored in `properties.power`: usually the level passed to
`setpower`, but a driver may store a reading instead (the Coherent Sapphire driver stores the setpoint the laser reports,
rounded to the laser's resolution, and `initialize` stores the laser's existing setpoint). A driver whose panel level is
not `properties.power` defines a method for its type: the DAQ lights show their requested voltage and voltage bounds,
independent of a caller's edits to `properties.power`. Public, not exported.
"""
power_settings(light::LightSource) = (lo=light.properties.min_power, hi=light.properties.max_power,
    requested=light.properties.power, unit=light.properties.power_unit)

# The name before `power_settings` was public, kept so a light outside the package that adds a method to it, or calls
# it, still works.
const _power_settings = power_settings

"""
    gui(light::LightSource)

Open a panel in the light's own unit and range, without issuing a command,
and return its `GLMakie.Screen`. Text submissions issue one command even
when the slider position does not change; invalid entries are
refused at the box. Command failures are shown in the panel and the toggle
follows the driver's state. Closing the panel does not switch off the light.
"""
gui(light::LightSource) = _show_panel(_light_panel(light), light)

# Build without displaying so tests can reach the figure and its controls.
function _light_panel(light::LightSource)
    settings = power_settings(light)
    lo, hi, unit = settings.lo, settings.hi, settings.unit
    fig = Figure(size=(760, 260))
    Label(fig[1, 1:3], "$(light.unique_id): requested level [$lo $unit - $hi $unit]";
        halign=:left, tellwidth=false)
    describe() = "requested: $(power_settings(light).requested) $unit"
    # Include both endpoints, even when the range is not a multiple of 0.1.
    values = range(lo, hi; length=max(2, ceil(Int, (hi - lo) / 0.1) + 1))
    queue = MicroscopeControl.GuiQueue("Light panel")
    message = _attach_setpoint!(fig, light, values, settings.requested, x -> setpower(light, x), describe; queue)
    _attach_output_toggle!(fig, 5, light, message; queue)
    return fig
end
