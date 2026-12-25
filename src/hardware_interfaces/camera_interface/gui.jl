function create_menu(figure, row, column, options, default, camera, field::Symbol)
    menu = Menu(figure[row, column], options=options, default=default, width=350, height=30)
    on(menu.selection) do mode
        setfield!(camera, field, mode)
    end
    return menu
end

function create_label_textbox(figure, row, placeholder, callback)
    label = Label(figure[row, 1], placeholder)
    textbox = Textbox(figure[row, 2], placeholder=placeholder)
    on(textbox.stored_string) do text
        callback(text)
    end
    return (label, textbox)
end


function create_button(figure, row, column, label, action, camera)
    button = Button(figure[row, column], label=label)
    on(button.clicks) do _
        # A camera command can throw (a capture or sequence whose frame wait timed out, a camera that is shut down);
        # the panel logs it and stays usable instead of passing the error into the window's event loop.
        try
            action(camera)
        catch e
            @error "Camera panel: $label failed" exception = (e, catch_backtrace())
        end
    end
    return button
end


"""
    run_live_loop(show_frame, camera; fps = 60, stop = Threads.Atomic{Bool}(false)) -> (reader, display_task, stop)

Read frames from `camera` while `camera.is_running == 1` and pass each to `show_frame`. The blocking
`getlastframe` runs on its own thread (`Threads.@spawn`), so a frame wait of up to the camera's timeout does not stall
the thread that renders; a task on the calling thread (`@async`) alone calls `show_frame`, which updates the
Observables (GLMakie Observables are not thread-safe). The two hand frames over through a one-slot channel, so the
reader runs at most one frame ahead of the display. A `nothing` frame (a timeout, a failed read, or a stopped
capture) is skipped and does not end the loop. A frame that `show_frame` throws on is logged and skipped. With one
Julia thread the reader shares it with the display task and the wait blocks both, as before. Setting `stop[]` ends
the reader (at its next frame or timeout); the display task ends when the reader has. `fetch(reader)` is `true` when
the reader ended on an error.
"""
function run_live_loop(show_frame, camera; fps = 60, stop = Threads.Atomic{Bool}(false))
    frames = Channel{Any}(1)
    reader = Threads.@spawn begin
        failed = false
        try
            while camera.is_running == 1 && !stop[]
                framedata = getlastframe(camera)  # Returns (H, W), or nothing
                framedata === nothing || put!(frames, framedata)
                sleep(1 / fps)
            end
        catch e
            failed = true
            @error "Camera display: the frame reader stopped on an error" exception = (e, catch_backtrace())
        finally
            close(frames)
        end
        failed
    end
    display_task = @async for framedata in frames
        try
            show_frame(framedata)
        catch e
            @error "Camera display: could not show a frame" exception = (e, catch_backtrace())
        end
    end
    return reader, display_task, stop
end

# Tell the instrument that the camera has stopped. An error is logged, not thrown into the window's event loop.
function _tell_stopped(on_stop)
    on_stop === nothing && return nothing
    try
        on_stop()
    catch e
        @error "Camera display: on_stop failed; what it switches off may still be on" exception = (e, catch_backtrace())
    end
    return nothing
end

# After a single frame, or a start that threw. A camera that still runs has refused it because of a run that goes on,
# whose light is not to go off.
_tell_unless_running(camera, on_stop) =
    on_stop === nothing || camera.is_running == 1 ? nothing : _tell_stopped(on_stop)

# Starts that are under way. A driver may stop the old run, and clear `is_running`, on its way to the new one (DCAM4 does),
# and other tasks run in between: that is not a stop.
const _STARTS = Threads.Atomic{Int}(0)

function create_display(camera, display_function; on_close=nothing, on_stop=nothing)
    try
        return _create_display(camera, display_function; on_close, on_stop)
    catch   # also when the window could not be made
        _tell_unless_running(camera, on_stop)
        rethrow()
    end
end

function _create_display(camera, display_function; on_close, on_stop)
    # Setup display
    # Camera data is (H, W) where data[row, col] = data[y, x]
    # Makie image() maps first dim → x, second dim → y
    # So we need permutedims to get (W, H) and yreversed for top-left origin
    im_height = camera.roi.height
    im_width = camera.roi.width
    println("Creating display with dimensions: $im_width x $im_height")

    # Create observable with (W, H) layout for Makie
    img = Observable(rand(Gray{N0f8}, im_width, im_height))

    imgplot = image(img,
        axis=(aspect=DataAspect(), yreversed=true),
        figure=(figure_padding=0, size=(im_width, im_height)), interpolate=false)
    # Create an Observable for the text
    text_data = Observable("Initial Text")
    neon_green = RGB(0.2, 1, 0.2)

    # Add the Observable text to the plot (position in data coords, adjusted for yreversed)
    text!(imgplot.axis, text_data, position=(im_width / 10, im_height / 10), color=neon_green, fontsize=50)

    hidedecorations!(imgplot.axis)

    # Display the plot and store the Scene
    scene = display(GLMakie.Screen(), imgplot)

    # When the display window is closed, stop the frame reader, call on_close, abort the camera and call on_stop. on_close
    # comes before the abort, which can throw and can also not return: the light on the sample is not to stay on because
    # the camera did not answer. An error of either is logged at once, as the panel does with its buttons, and not thrown
    # into the window's event loop: a person hears of a light that did not go off also when the camera then hangs.
    stop = Threads.Atomic{Bool}(false)
    on(events(imgplot).window_open) do open
        # once: a click on the window's close button reports the close twice
        if !open && !Threads.atomic_xchg!(stop, true)   # the reader ends at its next frame; abort does not wait for it, and is safe during its wait
            try
                on_close === nothing || on_close()
            catch e
                @error "Camera display: on_close failed; what it switches off may still be on" exception = (e, catch_backtrace())
            end
            try
                abort(camera)
            catch e
                @error "Camera display: the abort failed when the window was closed; the camera may still be running" exception = (e, catch_backtrace())
            end
            _tell_stopped(on_stop)
        end
    end

    # Start live imaging or sequence based on display_function
    fps = 60
    Threads.atomic_add!(_STARTS, 1)
    try
        display_function(camera)
    finally
        Threads.atomic_sub!(_STARTS, 1)
    end

    reader, display_task, _ = run_live_loop(camera, fps = fps, stop = stop) do framedata
        max_val = maximum(framedata)
        min_val = minimum(framedata)
        # Permute from (H, W) to (W, H) for Makie display; an all-zero frame scales by 1, not by Inf
        img[] = Gray{N0f8}.(permutedims(framedata) .* (1 / max(max_val, one(max_val))))
        text_data[] = "[$min_val $max_val]"
    end
    # The camera stopped with the window open: the sequence is over, the camera failed, or something else stopped it. It
    # looks at the camera and not only for the reader's end, since a reader can wait seconds for a frame that will not
    # come. A camera that runs again when the reader has ended without an error is in another run, whose light is not to go off.
    on_stop === nothing || @async begin
        while _STARTS[] > 0 || (camera.is_running == 1 && !stop[] && !istaskdone(reader))
            sleep(0.05)
        end
        stop[] || !(camera.is_running != 1 || fetch(reader)) || _tell_stopped(on_stop)
    end
    return display_task
end

# A camera's `unique_id` as the panel shows it: text as it is, and an SDK's NUL-terminated bytes up to the first NUL.
_idtext(id::AbstractString) = id
_idtext(id::AbstractVector{UInt8}) = String(first(split(String(copy(id)), '\0')))

"""
    gui(camera::Camera; on_stop=nothing)

Open the camera's control panel and return its `GLMakie.Screen`. The window title and the "Unique ID" label show
`camera.unique_id`, which is a `String` or the SDK's NUL-terminated bytes (shown as text up to the first NUL).

`on_stop` is a function without arguments that the instrument gives to be told that the camera has stopped, for example
`() -> lights_off(my_lights)`: the panel knows no light. It is called after "Abort" and after a window that the panel
opened was closed, once the camera's abort has returned or thrown, after a single frame, after a start or a single frame that threw, and when a live view or a sequence
ends with its window open: at its last frame, on an error, or stopped by other code. It is called also when the abort
itself throws, so a call does not say that the camera has stopped. A button that the camera refuses because it is running
does not call it, nor does a start that ends one run to begin another. It can be called twice for one stop, also at the
same time, so it must be safe to repeat, and it runs in the window's event loop, so it must be quick. An error in it is logged and shown in the panel, in red, until a later call succeeds: what it
switches off may still be on. Closing the control panel itself does not stop the camera and does not call it; an error in
a call after that is only logged.

A call can come a moment after other code stopped the camera. Code that stops the panel's live view and then switches a
light on for a run of its own closes the window first, or makes `on_stop` do nothing until its run has started. While the
old window stays open, the end of such a run may not be reported.

`[limitation]` The end of a run is read from `camera.is_running`, so it is not seen where the driver leaves that set:
at the end of a sequence on `ThorcamDCXCamera` and `ThorCamCSCCamera`, and after the single frames taken on them while it
is still set; after a start that failed with only a logged error on `ThorCamCSCCamera`; and on these two and `DCAM4Camera`
when a live view stops delivering frames without an error. The light then stays on until "Abort" or until the window is
closed.
"""
function gui(camera::Camera; on_stop=nothing)
    println(typeof(camera))

    # Create the figure for the control window, wide enough for the two menus side by side
    control_fig = Figure(size = (760, 450))

    # Dropdown menus for enums
    modes = ["capture", "trigger"]
    for (index, mode) in enumerate(modes)
        options = [(string(m), m) for m in instances(typeof(getfield(camera, Symbol(mode * "_mode"))))]
        create_menu(control_fig, 2, index, options, string(getfield(camera, Symbol(mode * "_mode"))), camera, Symbol(mode * "_mode"))
    end

    # label, textbox, and callback for each property
    properties = [
        ("Exposure time", string(camera.exposure_time), (text -> camera.exposure_time = parse(Float64, text))),
        ("ROI", string([camera.roi.x_start, camera.roi.y_start, camera.roi.width, camera.roi.height]), (text -> begin
            camera.roi.x_start, camera.roi.y_start, camera.roi.width, camera.roi.height = parse.(Int, split(text, ","))
        end)),
        ("Number of images", string(camera.sequence_length), (text -> camera.sequence_length = parse(Int, text)))
    ]

    for (index, (label, placeholder, callback)) in enumerate(properties)
        create_label_textbox(control_fig, index + 2, placeholder, callback)
    end


    # beside the buttons, where the panel is empty, so that its layout does not change
    warning = Label(control_fig[6:9, 2], "", color = :firebrick, tellwidth = false, tellheight = false, word_wrap = true)
    function told()   # on_stop, with its error shown here; `_tell_stopped` logs it
        try
            on_stop()
            warning.text[] = ""
        catch e
            warning.text[] = "The instrument's on_stop failed. A light may still be on: " * first(sprint(showerror, e), 300)
            rethrow()
        end
    end

    # Buttons and actions. Without on_stop they are called as they always were, which a camera's own method may rely on.
    keyword = on_stop === nothing ? (;) : (; on_stop = told)
    start(f) = cam -> f(cam; keyword...)
    abort_and_tell(cam) = try
        abort(cam)
    finally
        on_stop === nothing || _tell_stopped(told)
    end
    labels = ["Start Live", "Start Capture", "Start Sequence", "Abort"]
    actions = [start(start_live), start(start_capture), start(start_sequence), abort_and_tell]
    for (index, (label, action)) in enumerate(zip(labels, actions))
        create_button(control_fig, index + 5, 1, label, action, camera)
    end

    id = _idtext(camera.unique_id)

    # Display the unique_id string in the window
    id_label = Label(control_fig[1, 1], "Unique ID: " * id)

    # Display the control figure in a new window
    GLMakie.activate!(title=id)
    display(GLMakie.Screen(), control_fig)
end

"""
    start_live(camera::Camera; on_close=nothing, on_stop=nothing) -> Task

Open a GLMakie window that shows the camera's live view. Calls `live(camera)`, then reads frames with
`getlastframe` while `camera.is_running == 1` and shows each one scaled to its maximum, with `[min max]` in the
corner (a `nothing` frame is skipped). Closing the window stops the reader and calls `on_close()`, then
`abort(camera)`, then `on_stop()`, the two functions if they are given; an error in one of the three is logged and the next
still runs. `on_close` is the place to switch a light off: it runs before the camera is asked to stop, so also when that
fails or does not return. The camera waits for it, so it must be quick. `on_stop` runs after the abort, also after one that
failed, so neither may count on a camera that stands. `on_stop()` is also called when
`live` throws and when the live view ends with the window open; its rules are in [`gui`](@ref gui(::Camera)), and an error
in it is logged. Returns the task that updates the display; it can end before the camera has been asked to stop, so waiting
for it does not make the camera free for another acquisition. Needs a display (under `xvfb-run` on a headless machine).
"""
function start_live(camera::Camera; on_close=nothing, on_stop=nothing)
    create_display(camera, live; on_close=on_close, on_stop=on_stop)
end

function start_capture(camera::Camera; on_stop=nothing)
    # Start a capture
    println(typeof(camera))
    framedata = try
        capture(camera)  # Returns (H, W)
    finally   # before the image is drawn, so the light does not wait for the window
        _tell_unless_running(camera, on_stop)
    end

    max_val = maximum(framedata)
    min_val = minimum(framedata)
    # Permute from (H, W) to (W, H) for Makie display
    img = Gray{N0f8}.(permutedims(framedata) .* (1 / max_val))

    im_height = camera.roi.height
    im_width = camera.roi.width

    imgplot = image(img,
        axis=(aspect=DataAspect(), yreversed=true),
        figure=(figure_padding=0, size=(im_width, im_height)))

    # Add [min max] text to image (position adjusted for yreversed)
    text_data = "[$min_val $max_val]"
    neon_green = RGB(0.2, 1, 0.2)
    text!(imgplot.axis, text_data, position=(im_width / 10, im_height / 10), color=neon_green, fontsize=50)

    hidedecorations!(imgplot.axis)
    display(GLMakie.Screen(), imgplot)
end

"""
    start_sequence(camera::Camera; on_stop=nothing) -> nothing

Open a GLMakie window, start `sequence(camera)`, and show frames read with `getlastframe` while
`camera.is_running == 1`, as [`start_live`](@ref) does. The window is for watching a sequence, not for keeping
it: it does not collect the stack, and closing it calls `abort(camera)`, which on `DCAM4Camera` and
`ThorcamDCXCamera` releases the sequence buffers and on `ThorCamCSCCamera` shuts the camera down. `[limitation]` Do
not read the stack with `getdata` around this window: on `ThorcamDCXCamera` `getdata` frees the same buffers the
window's `abort` frees again, and on `ThorCamCSCCamera` the window and `getdata` take frames from the same queue. To
keep a stack, call `sequence` and `getdata` without the window; on `ThorcamDCXCamera`, a `sequence` that starts
returns the `Task` that polls the frame count, so `wait` it before `getdata` (see that type's docstring). `[limitation]` On `ThorcamDCXCamera`, closing the
window frees the buffers while the window's reader may still be copying from one. `SimCamera`'s `getdata` returns
new random frames of the right shape at any time; it keeps nothing. On `AndorSDK3Camera` the window's reader takes
nothing from `getdata`, so the stack may be read while the window is open; the reader ends at the sequence's last
frame, where the driver stops the acquisition, unless another acquisition starts on the camera while the reader waits
between frames, which it then reads. The cost: the frames the reader reads and `getdata` has not delivered
are kept until the window closes (its `abort` drops them), the same memory as the stack `getdata` returns.
`on_stop()`, if given, is called when the sequence has ended, when `sequence` throws and when the window was closed; its
rules, and the cameras whose sequence end is not seen, are in [`gui`](@ref gui(::Camera)).
"""
function start_sequence(camera::Camera; on_stop=nothing)
    create_display(camera, sequence; on_stop=on_stop)

    # Need something here to wait until sequence is done
    #Threads.@spawn begin
      
      #println("Sequence done")
    # println("get data")
    # data = getdata(camera)
    # #end

    # print(Int.(data[1:10,1:10,10]))


    return nothing
end
