"""
    gui(attenuator::Attenuator)

Create a GUI for the attenuator. A drive voltage that could not be sent, or that is not known (the last command
failed, or the attenuator was not initialized), is reported in the window, in red.

# Arguments
- `attenuator::Attenuator`: An Attenuator type.
"""
function gui(attenuator::Attenuator)
    println(typeof(attenuator))
    control_fig = _attenuator_panel(attenuator)
    GLMakie.activate!(title = attenuator.unique_id)
    display(GLMakie.Screen(), control_fig)
end

"The figure of `gui(attenuator)`, not shown."
function _attenuator_panel(attenuator::Attenuator)
    # Create the figure for the control window
    control_fig = Figure(size = (700, 200), title = attenuator.unique_id)

    voltage = attenuator.properties.drive_voltage
    unknown = "The drive voltage is not known: the last command failed, or the attenuator was not initialized."

    # create a slider for the drive voltage; a voltage that is not known leaves it at the lowest
    Label(control_fig[1, 1], "Drive voltage (V)", halign = :left)
    slider = Slider(control_fig[1, 2], color_active = :gray, halign = :right,
        range = attenuator.properties.min_voltage:0.01:attenuator.properties.max_voltage,
        startvalue = isnan(voltage) ? attenuator.properties.min_voltage : voltage, width = 400, linewidth = 30)

    # create a textbox for the drive voltage, which takes only a number within the range
    lo, hi = attenuator.properties.min_voltage, attenuator.properties.max_voltage
    in_range(s) = (x = tryparse(Float64, s); x !== nothing && lo <= x <= hi)
    textbox = Textbox(control_fig[1, 3],
        placeholder = isnan(voltage) ? "unknown" : string(voltage), validator = in_range)

    message = Label(control_fig[2, 1:3], isnan(voltage) ? unknown : "", halign = :left, color = :firebrick, tellwidth = false, word_wrap = true)

    queue = MicroscopeControl.GuiQueue("Attenuator panel")
    send(x, key = nothing) = queue(key) do
        try   # shown in the window, not only logged
            setdrivevoltage(attenuator, Float64(x))
            message.text = isnan(attenuator.properties.drive_voltage) ? unknown : ""
        catch e
            message.text = sprint(showerror, e) * (isnan(attenuator.properties.drive_voltage) ? "\n" * unknown : "")
        end
    end

    # call back for changing textbox and slider value
    on(textbox.stored_string) do s
        before = slider.value[]
        set_close_to!(slider, parse(Float64, s))
        slider.value[] == before && send(before)   # the slider did not move, so it sent nothing: a retry after a failure
    end

    on(slider.value) do x
        slider.startvalue[] = x     # a double click goes back to this value: stay, or one on the dark end opens the light
        textbox.displayed_string = string(x)
        send(x, :slider)
    end
    return control_fig
end
