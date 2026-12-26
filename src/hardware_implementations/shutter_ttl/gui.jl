# The panel's text for a requested state; `nothing` is before the first command and after one that threw.
_requested_text(sh::ShutterTTL) = (requested = sh.is_open_requested; requested === nothing ? "requested: not known" :
                                  requested ? "requested: open" : "requested: closed")

# Build without displaying so a test can reach the figure and its controls. A refused command is shown in the
# panel, not thrown into the event loop; the state text always follows the driver's field, not the click, and is read
# again every 0.5 s until the window closes, since a program can command the same shutter.
function _shutter_panel(sh::ShutterTTL)
    fig = Figure(size=(420, 170))
    Label(fig[1, 1:2], "$(sh.unique_id): $(sh.channel)"; halign=:left, tellwidth=false)
    status = Observable(_requested_text(sh))
    Label(fig[2, 1:2], status; halign=:left, tellwidth=false)
    message = Label(fig[3, 1:2], ""; halign=:left, tellwidth=false)
    open_button = Button(fig[4, 1]; label="Open")
    close_button = Button(fig[4, 2]; label="Close")
    for (button, command) in ((open_button, open_shutter), (close_button, close_shutter))
        gui_on(button; at_press = command === close_shutter) do _
            try
                command(sh)
                message.text = ""
            catch e
                message.text = "refused: " * sprint(showerror, e)
            end
            status[] = _requested_text(sh)
        end
    end
    polling = Ref(true)
    @async while polling[]
        sleep(0.5)
        polling[] && status[] != _requested_text(sh) && (status[] = _requested_text(sh))
    end
    on(fig.scene.events.window_open) do open
        open || (polling[] = false)
    end
    return fig
end

"""
    gui(sh::ShutterTTL)

Open a panel with an Open and a Close button and the requested state, and
return its `GLMakie.Screen`. Opening the panel issues no command. The state it
shows is what the last command asked for, from the panel or from a program (read every 0.5 s), or "not known" after one
that failed. It is not the shutter's position, which the driver
cannot read. A refused command is shown in the panel. Needs a display (GLMakie).
"""
function gui(sh::ShutterTTL)
    fig = _shutter_panel(sh)
    try
        GLMakie.activate!(title=sh.unique_id)
        return display(GLMakie.Screen(), fig)
    catch
        fig.scene.events.window_open[] = false    # no window: end the reading
        rethrow()
    end
end
