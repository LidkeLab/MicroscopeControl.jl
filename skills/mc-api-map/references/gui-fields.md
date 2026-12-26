# Fields the shared GUI panels read (MicroscopeControl.jl, checked at 0.2.7-DEV)

The generated `api-map.md` beside this file lists methods only. The interface
`gui` panels are real shared implementations that also read **fields by name**,
so a device can satisfy every method and still throw a missing-field error when
its panel opens (a `FieldError` on Julia 1.12 and later, an `ErrorException` on
1.11). Enumerated from `stage_interface/gui.jl` and `camera_interface/gui.jl`,
then checked with `hasfield` against every device type and by opening the
panels under `xvfb-run -a` (the field and panel statements are asserted by the
suite's `testing` group where they say so). Labels as in `mc-system-design`.

## `gui(::Stage)`

Dispatches on `stage.dimensions` (1, 2 or 3; anything else throws) to
`gui1d`/`gui2d`/`gui3d`.

| Field | Read by | Required |
|---|---|---|
| `dimensions::Int` | the dispatch | always |
| `connectionstatus::Bool` | connect/disconnect toggle and status text | always |
| `stagelabel::String` | the window title: each panel ends with `GLMakie.activate!(title=StageInterface.panel_title(stage))`, and `panel_title` returns `stagelabel` unless the type has its own method | always, or a `panel_title` method in its place **[guarantee, suite: testing]** |
| `targ_x`, `real_x`, `range_x` | 1d, 2d, 3d panels | always |
| `targ_y`, `real_y`, `range_y` | 2d, 3d panels | `dimensions >= 2` |
| `targ_z`, `real_z`, `range_z` | 3d panel | `dimensions == 3` |
| `servostatus` | servo toggle | optional, guarded by `hasfield(typeof(stage), :servostatus)` |
| `driftcorrectionstatus` | drift toggle | optional, guarded by `hasfield` |

Methods called (arity follows `dimensions`): `initialize`, `shutdown`,
`move(stage, targ_x[, targ_y[, targ_z]])`, `getposition`, `home`, `stopmotion`,
`servo(stage, b[, b[, b]])`, `driftcorrection(stage, b[, b[, b]])`. Field types
follow `StageFormat` in `stage_interface/interface_types.jl`: positions
`Float64`, ranges `Tuple{Float64,Float64}`.

`ProScanStage` and `NanoScanZStage` carry every field the panel reads (`stagelabel`, `dimensions`, `connectionstatus`,
`targ_*`, `real_*`, `range_*`) and none of the optional ones. **[guarantee, 0.3.0-DEV]** Both drivers' `move` waits for the
move to end by default (`wait = true`), and the panel stays usable meanwhile, since a click's command runs in a task of its
own (`MicroscopeControl.gui_on`). The panel's Home button fails on both (`home` is not implemented): the
panel logs `Stage move refused`. The shared panels' steps start at
`StageInterface.panel_step(stage)`: 0.1 for every stage except `ProScanStage`, whose controller moves in whole um, so it
starts at 1.0 (the step boxes show it as their placeholder). The Stop button logs an error on `NanoScanZStage`, whose controller has no stop command.

**[guarantee, 0.2.7-DEV]** (since 0.2.7) Step boxes accept only finite, positive numbers. The panels
catch and log refused moves and restore the previous target and its display (before 0.3.0-DEV only the 2D panel did).
After "Stop Motion" an arrow steps from `real_*`, which it has `getposition` refresh, and not from the target that the stop
kept the stage from reaching (since 0.3.0-DEV).

| Device | Missing GUI fields | Panel opens (no hardware)? |
|---|---|---|
| `SimStage1d/2d/3d` | `stagelabel` (they have `label`, which their `panel_title` method returns) | yes **[guarantee, suite: testing]** |
| `PIStage` (2d) | `driftcorrectionstatus` (guarded); z fields unused | yes |
| `MCLStage` | `servostatus`, `driftcorrectionstatus` (both guarded) | yes |
| `MCS2Stage` | `driftcorrectionstatus` (guarded) | yes |
| `N472` | `targ_*`, `real_*`, `range_*`, `driftcorrectionstatus` | has its own `gui(::N472)` override |
| `ProScanStage` (2d) | `servostatus`, `driftcorrectionstatus` (both guarded) | yes |
| `NanoScanZStage` (1d) | `servostatus`, `driftcorrectionstatus` (both guarded) | yes |

## `gui(::Camera)`

| Field | Read by | Notes |
|---|---|---|
| `unique_id` | the "Unique ID" label and the window title | a `String`, or a `Vector{UInt8}` (as `ThorCamCSCCamera` keeps it), shown as text up to the first NUL (the title: **[guarantee, suite: testing]**) |
| `exposure_time` | textbox, `parse(Float64, text)` assigned back | `Float64` on Sim, DCAM4, DCX, Andor SDK3; `Clonglong` on `ThorCamCSCCamera`, where assigning a non-integer parsed value is an `InexactError` |
| `roi::CameraROI` | textbox reads and assigns `roi.x_start, roi.y_start, roi.width, roi.height`; display sized from `roi.height`, `roi.width` | MC's `CameraROI`, or a type with those four `Int` fields |
| `capture_mode` | dropdown built from `instances(typeof(camera.capture_mode))` | must be an `Enum` |
| `trigger_mode` | same | must be an `Enum` |
| `sequence_length` | textbox, `parse(Int, text)` | |
| `is_running` | live loop `while camera.is_running == 1` | `Bool` or `Int` |

Methods called: `capture` (**its return value is used as the frame**),
`getlastframe` (live loop), `abort`, `live`/`sequence` via
`start_live`/`start_sequence`. `DCAM4Camera`, `SimCamera`, `ThorCamCSCCamera`,
`ThorcamDCXCamera`, `AndorSDK3Camera` all carry every field (suite: testing), but **presence is
necessary, not sufficient**: `hasfield` says nothing about a field's type (for example `exposure_time` is a `Clonglong`
on `ThorCamCSCCamera`, above). Check types, not just names. **[guarantee, 0.2.7-DEV]**
(since 0.2.7) the capture dropdown changes `capture_mode` and the trigger dropdown changes
`trigger_mode`; each callback receives the camera and updates only its selected field.
**[limitation, 0.2.7-DEV]** because `capture(::SimCamera)` returns an enum, "Start Capture"
only works for cameras whose `capture` returns the frame.

**[guarantee, 0.3.0-DEV]** (suite: testing) `gui(cam; on_stop = f)` calls `f()` when a person has stopped the camera or it
failed, so that an instrument can switch its lights off: after "Abort" and after a window the panel opened was closed during
its run (also when the abort throws), after a start or a single frame that failed, and when the window's reading of frames
ends on an error. In ordinary use it is not called: not after a single frame, at the end of a sequence, when other code stops
the camera or starts a run of its own, or for a button that the camera refuses because it is running. Closing the window of a
run that is over leaves a camera that is in another run, and its light, alone. `f` must be quick and safe to call twice, for
example `() -> lights_off(lights)`. An error in it is logged and shown in the panel. **[limitation, 0.3.0-DEV]** A live view
that stops delivering frames without an error, on `DCAM4Camera`, `ThorcamDCXCamera` and `ThorCamCSCCamera`, is not seen as a
failure: the light stays on until "Abort" or until the window is closed. Without `on_stop` the panel stops the camera and
tells nobody.

## `gui(::LightSource)` and `gui(::Attenuator)`

**[guarantee, 0.2.7-DEV]** (since 0.2.7) The light panel reads `unique_id` and
`properties.is_on`; plain lights use `properties.min_power`, `max_power`,
`power` and `power_unit`. `CrystaLaser`, `VortranLaser` and `DaqTrLight` use
`min_voltage`, `max_voltage`, `level_requested` and unit `V`, independent of
`properties.power`. The attenuator panel continues to read `unique_id` and
`AttenuatorProperties`.

**[guarantee, 0.2.7-DEV]** Opening the light panel issues no command (since 0.2.1). Since 0.2.7 the slider spans
the full native range; a NaN or out-of-range start falls back to the bottom.
The textbox accepts only numbers within those bounds. Each submission issues
one guarded command, including repeats of the displayed value and retries after
failure; slider synchronization does not issue a second command. The textbox
follows slider changes. A refusal or transport failure appears in the panel,
with the output toggle corrected to the driver's state after level and output
commands and polls `properties.is_on` twice a second without issuing commands;
window close stops the poll. The requested line refreshes after toggle
commands, including when an unstaged single-line light enables at the
clamped 1.0 V default.
**[guarantee, 0.2.7-DEV]** Generic `gui(::LightSource)` returns the displayed
`GLMakie.Screen`; the diode panels return their figure. **[limitation, 0.2.7-DEV]** closing a panel leaves its light as it was;
teardown is `lights_off` (`mc-system-design`'s `references/driver-caveats.md`, "DAQ voltage-light state").

**[guarantee, 0.2.7-DEV]** This panel serves the lights that are not a `DiodeLaser`
(`CrystaLaser`, `VortranLaser`, `DaqTrLight`, `SimLight`); a `DiodeLaser` has its
own panel below. `gui(::DAQ)` still queries `showdevices`/`showchannels` at
construction **[limitation, 0.2.7-DEV]**.

## `gui(::DiodeLaser)` (0.2.5)

Dispatches on `regulation_mode(laser)` to `current_panel` (`ConstantCurrent`:
slider in mA over `min_current .. effective_max_current(laser)`, calling
`setcurrent!`) or `power_panel` (`ConstantPhotocurrent`: slider in mW **at the
laser output** over `properties.min_power .. max_power`, calling
`setoutputpower!`, with a basis line naming `wa_calibration`, the TIA range and
the TEC state; the range is printed as `[lo mW - hi mW]`). Enumerated from
`lightsource_interface/diode_laser_gui.jl`; `TCubeLaser` and `SimDiodeLaser`
carry every field.

| Field | Read by | Notes |
|---|---|---|
| `unique_id::String` | header label and window title | both panels |
| `properties.is_on` | initial state of the on/off toggle | both panels; the toggle, not the slider's bottom, is "off" |
| `properties.min_power`, `max_power` | slider range and textbox bounds | `power_panel` only; mW at the laser output |
| `min_current` | slider floor | `current_panel` only |
| `effective_max_current(laser)` (a method) | slider ceiling | `current_panel` only; falls back to `max_current`, `TCubeLaser` takes the smallest of `max_current`, `controller_max_current`, `max_setcurrent` |
| `threshold_current` | header text (`"unknown"` when `NaN`) | `current_panel`; also `loop_status`'s `below_threshold` |
| `drive_current` | slider start and "commanded" line | `current_panel` only |
| `pd.wa_calibration`, `pd.tia_range`, `pd.tec_stabilised` | basis line; `wa_calibration` also for the readout's indicated power | `power_panel` only |
| `pd.output_power_requested`, `pd.photocurrent_requested` | slider start and "commanded" line | `power_panel` only |

`properties.power` is **not** read by either panel.

Methods called, each only on a user action: `setcurrent!`/`setoutputpower!` (slider
or textbox), `light_on`/`light_off` (toggle), `loop_status` (the Read button, or
the Poll toggle at 2 Hz, which stops when turned off or the window closes).

**[guarantee, 0.2.7-DEV]** Opening either panel issues **no command and no read**: the readout
shows "not read yet" until Read is pressed or Poll (off at construction) is
turned on. On a `SimDiodeLaser` this is checkable: `laser.log` gains nothing when
the panel opens. **[guarantee, 0.2.7-DEV]** The textbox accepts only a number within the
slider's range, the same bounds the driver enforces; anything else is not
applied and the border turns red. Each submission issues exactly one guarded
command, including when the slider position stays the same; the textbox follows
slider changes. The "commanded" line is refreshed from the device's fields only after
the command returns, and a refusal is shown in the panel as `refused: <message>`,
not thrown out of the callback.

## `gui(::BeamSteerer)`

One slider per axis in volts over the device's limits, a Zero button, and a
readout line. Enumerated from `beam_steering_interface/gui.jl`; `Galvo` and
`EOD` carry every field, which the "BeamSteerer contract" testset checks.

| Field | Read by | Notes |
|---|---|---|
| `unique_id::String` | header label and window title | |
| `xlimits`, `ylimits` | slider ranges (1001 steps each) | DAQ volts on an `EOD` |
| `voltages` | slider start values, the other axis's value on a drag, and the readout | `NaN` (unknown before the first write and after a failed write or park) starts the slider at 0 V, clamped into range |
| `calibration` | the readout's angle, through `getangle` | |
| `isopen` | the readout says "not initialized" | |

An `EOD`'s readout also shows the crystal volts (`panel_readout(::EOD)`).

Methods called, each only on a user action: `setvoltage` with the dragged
slider's value and the device's commanded value for the other axis (either
slider; a `NaN` commanded value takes that axis's slider value), `zeroaxes`
(Zero). **[guarantee, 0.3.0-DEV]** Opening the panel
issues no write: the sliders are wired with `on`, and the "Beam steering panel"
testset checks the backend's write log. Zero writes 0 V once and moves the
sliders back without writing their grid-rounded values. A refused command is
shown in the readout, not thrown out of the callback.

`gui(::TRIG)` exists for `Triggerscope4`; `MLSLM` has no `gui` at all.
