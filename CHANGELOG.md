# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project follows Julia's pre-1.0 versioning convention, described in
the README's Installation section: in `0.x.y`, `x` is the breaking component
and `y` is the non-breaking one (releases are tagged; between them `main` carries
the next version with `-DEV`).

## [Unreleased]

**Breaking: the NI-DAQmx API moved into this package (0.3.0-DEV).** `MicroscopeControl.NIDAQmx` carries all of NI's
NI-DAQmx C API and the Julia layer that was DAQmx.jl's, and the `NIdaq` driver runs on it; DAQmx.jl is no longer a
dependency. The suite checks it against a recording stand-in for NI's library. On NI's own driver its reads have run
on Linux with the package's check script (`test/hardware/nidaqmx.jl`): the library and its version, the device,
channel and line lists, analog and single-line digital reads, a finite acquisition and counter reads. No write has
run on a device through this layer, and nothing has run on Windows. What an instrument changes when it repins:

- Remove `DAQmx` from its own `Project.toml`: `[deps]`, `[sources]` and `[compat]`.
- Raise its MicroscopeControl pin (the tag in `[sources]` or in its install line) and its `[compat]` bound for
  MicroscopeControl together, to `0.3`, then `Pkg.resolve()`.
- Write `MicroscopeControl.NIDAQmx.x` where it wrote `DAQmx.x`, or `import MicroscopeControl.NIDAQmx as DAQmx` and
  leave the code as it is; `NIDAQcard.DAQmx` is now `NIDAQcard.NIDAQmx`. Raw calls made with
  `ccall((:DAQmx..., DAQmx.libnidaq), ...)` can call `NIDAQmx.DAQmx...(...)` instead (`NIDAQmx.libnidaq` remains).
- `DAQmx.Task` is `NIDAQmx.DAQTask`; `AITask` ... `COTask` keep their names. An `import Base: Task` (or
  qualifying `Base.Task`) to get past DAQmx.jl's exported `Task` is no longer needed. `AbstractChannel` is
  `DAQChannel`.
- Names DAQmx.jl had that NIDAQmx does not, and what to write instead: `cached_library_version()` is
  `library_version()`, which asks the driver each time and throws if it cannot (DAQmx.jl's answered from a value
  read at load, or `nothing`); `Bool32` is `NIDAQmx.bool32` (`UInt32`); `DAQmx_TRUE` and `DAQmx_FALSE` are
  `UInt32(1)` and `UInt32(0)` (a raw wrapper also takes `true` and `false` for a `bool32`); `dType` is `Cchar`.
  `TriggerType`, which nothing used, is gone.
- Errors are `NIDAQmx.DAQmxError` (was `DAQmx.DAQmxError`), with the same `code` and `message` fields.
- `showdevices`, `showchannels` and the layer's device, channel and line lists throw NI's error when NI refuses
  the query; DAQmx.jl's answered an empty list. Code that took an empty list to mean "no card" catches `DAQmxError`.

DAQ light failure reporting, voltage metadata and off-state level writes changed (#94). None of the DAQ light
changes has run on hardware: they ran against a recording fake DAQ, and a real failed write was read from DAQmx.jl's
source, not observed. The checks owed on a device are the steps of `test/hardware/daq_lights.jl`.

**Callers**

- DAQ `light_off`, `setpower` and `initialize` now throw on command failures; use
  `lights_off(lights)` in teardown to attempt every light and report all failures.
- Default DAQ light properties use V and the voltage range, replacing mW and
  0–100. Saved `power`, `min_power` and `max_power` are volts.
- On CrystaLaser and DaqTrLight, `setpower(2.5); light_on` previously ended at
  1.0 V and now ends at 2.5 V. `setpower` without an enable previously moved
  the line and now only stages a request.

### Added

- **The helpers one module takes from another are declared `public`, in the module that owns them (50 names).**
  A driver author may rely on them; none is exported. Each has a docstring that says what it promises. Call them
  qualified, as `HardwareInterfaces.LightSourceInterface.status_snapshot` or `MicroscopeControl.gui_initialize`.
  - `LightSourceInterface` (18): `effective_max_current`, `STATUS_BITS`, `TIA_RANGE_BITS`, `tia_range_from_word`,
    `status_snapshot`, `diode_loop_from_keywords`, `check_diode_config` (the diode-laser constructors' shared rules and
    status word); `holds_output`, `holds_resources`, `zero_modulator!`, `propagate_interrupt`, `apply_level!` (the
    modulator claim and switch-off helpers); `open_modulator!`, `close_modulator!`, `output_id`, `RecordingModulator`,
    `modulation_violations` (the modulator lifecycle, public in `MicroscopeControl` already); `power_settings` (what
    the shared light panel shows).
  - `BeamSteeringInterface` (12): `voltage_to_angle`, `angle_to_voltage`, `angle_setpoint_voltage`, `checklimits`,
    `resolve_limits`, `gridpoints`, `write_voltages!`, `openbackend!`, `closebackend!`, `backend_claimed`,
    `backend_limits`, `panel_readout`. `BeamSteeringBackends`: `rangelimits`, `min_voltage_step`. `EODControl`:
    `crystal_limits`, `amplifier_factor`, `tocrystal`, `todaq`. (All but `panel_readout` were public in
    `MicroscopeControl` already.)
  - `StageInterface`: `panel_step`, `export_position`. `CameraInterface`: `rowmajor_to_yx`, `rowmajor_to_yx!`.
  - `TrigInterface`: `setoutputvalue`, `setoutputrange`, `getoutputvalue`, `getinputvalue`.
  - `NIDAQcard`: `write_line`, `digital_line` (the TTL shutter and the NI-line lights share them).
  - `DAQInterface`: `UnreleasedTask`. `Triggerscope`: `volttooutput`. `Libraries`: `isavailable`. `MicroscopeControl`:
    `gui_initialize`.

  `gui_initialize` is public in `MicroscopeControl`, so the manual lists it under "Instruments and systems".
  `StageInterface._export_position` and `LightSourceInterface._power_settings` lost their leading underscore
  (`export_position`, `power_settings`), since a public name does not start with one; the old names stay as aliases, so
  a driver outside the package that uses them still works. A new testset, "Package doors" (`test/package_doors.jl`),
  fails when a package module takes a name from another package module that the owning module neither exports nor
  declares `public`. It reads the code of every method of the package (comprehension closures included), the types in
  signatures, the supertypes and fields of the package's types, and every name a module imports or aliases. It needs
  Julia 1.12 or later and is skipped on 1.11.
- **`IDSPeakCamera`**: a driver for IDS USB3 Vision cameras through the IDS peak comfortC library
  (`ids_peak_comfort_c.dll`, IDS peak 26.06.2, library 1.16.0), opened by serial number, written by Ali Kazemi against
  a U3-3040CP-M-GL. `capture`, `live`, `sequence`, `abort`, `getlastframe`, `getdata`, `export_state` and the shared
  control panel; exposure, frame rate, region (`CameraROI`, counted from 1), internal, software and external trigger
  (line and edge), pixel formats Mono8, Mono10, Mono12 and the packed Mono10p/Mono12p, analog and digital gain, and
  any further GenICam feature by name through `features =` at construction and the module functions
  `IDSPeak.getfeature`/`IDSPeak.setfeature!` (not exported), with `IDSPeak.list_cameras` and `IDSPeak.temperature`.
  The library's path comes from `MICROSCOPECONTROL_LIBIDSPEAK`, else the installer's `IDS_PEAK_COMFORT_SDK_PATH`.
  Vendor facts the driver relies on are in `src/hardware_implementations/ids_camera/BINDING.md`. Tested against a
  recording fake of the library (`test/ids_peak_fake.jl`), which nothing replaces globally: the camera holds it as a
  value. Hardware verification is recorded by the downstream repo that pins the tag.

- **Hardware checks as scripts (`test/hardware/`).** The checks that merged changes to five drivers left owed on a
  device, until now lists in pull request descriptions, are scripts that a person runs at the instrument's computer
  from a checkout of `main`, one per driver: `dcam4.jl` (Hamamatsu cameras), `pi_stage.jl` (PI C-867), `mcl_stage.jl` (Mad
  City Labs Nano-Drive), `tcube_modin.jl` (a TLD001 on its modulation input) and `daq_lights.jl` (`CrystaLaser`,
  `VortranLaser`, `DaqTrLight`). The NI-DAQmx check moved there from `dev/nidaqmx/instrument_check.jl` as
  `nidaqmx.jl`, unchanged. A script takes `key=value` arguments and prints one line per step: `PASSED` with what it
  measured, `FAILED` with what was expected and seen, or `NOT RUN` with the reason; it exits with status 1 if a step
  failed. When it ends with a light or the laser that the driver has not recorded off, or a PI stage that has not
  reported stopped, a failed step says that it may still be on, or moving. Its header says what it commands. A step that moves a stage or lights a source runs only when its argument
  is given, and `pi_stage.jl`, `tcube_modin.jl` and `daq_lights.jl`, which cannot start without doing so, have
  required arguments. The last block a script prints is the record of the run, for the instrument archive's
  `BINDING.md`. `test/hardware/README.md` lists the scripts and their steps. `test/hardware_scripts.jl` runs every
  script's check on the driver's stand-in in the suite, with a passing run and failing runs. None of the five new
  scripts has run on a device. Owed checks that are not yet scripts: the DCAM4 trace runs, the ThorCam CSC offset
  region, the Meadowlark `Create_SDK` binding and `ShutterTTL`. `test/test_groups.toml` declares the folder as the
  `Hardware` group.

- **`DaqTrLight(; do_channel)`: a transmitted light with a separate TTL enable line.** For a lamp or lamp driver that
  is not fully dark with 0 V on its analog input, so the analog line alone cannot switch it off: `channel` holds the
  level (AO, volts) and `do_channel` the emission (DO), one digital line (`.../portN/lineK`; a port, a range or a
  list throws `ArgumentError`). With `do_channel`, an AO channel that discovery does not find throws `ArgumentError`
  at construction instead of leaving `channel` empty. It behaves as `VortranLaser` does, sharing its
  implementation, now in `daq_lights/voltage_lights.jl` (`_enable_line_*`): `setpower` writes the level whether on
  or off, `light_on`/`light_off` drive the line, `initialize` drives it low, `shutdown` attempts the line low and
  0 V and reports every failure, and a failed write to the line records possible emission. `export_state` adds
  `do_channel`. Without the keyword (`nothing`, the default) nothing changes: one AO line, as before. The field is
  appended to the struct. Tested against the recording DAQ; not yet run on a device (`test/hardware/daq_lights.jl`
  with `light=daqtr` and `do=` checks it).
- **`VortranLaser(; do_channel)` checks its named line.** A named `do_channel` that is a port, a range, a list or `""`
  throws `ArgumentError` at construction; before, a port name was accepted and a write to it was a whole port word,
  driving lines the laser does not own. A script that named a port and worked because the laser was the only thing on
  line 0 of that port now names the line (`.../port0/line0`). A line found by discovery is not checked.
- **`CoherentSapphire`**: a `LightSource` driver for the Coherent Sapphire 561 nm laser over its serial port
  (`initialize` opens it, 19200 baud). It does not trust an acknowledgement: `light_on`/`light_off` read `?L` back
  before recording `is_on`, `setpower` reads `?SP` back, and a query's reply must be one complete line that parses
  as a number, so a silent or refusing laser throws, naming the command. `initialize` reads `?STA`, `?L` and `?SP`,
  throws if any is missing, and closes a port it opened. A `light_on` whose read-back fails tries to switch the laser off
  again and throws, and `is_on` is then `false` only if the laser reported off after that. A command to a laser that never
  stops sending throws after about `timeout`, so `lights_off` reaches the next light. Each command and its reply hold a lock. `query`, `status`
  and `getpower` are not exported; call them through `CoherentSapphireControl` (in `HardwareImplementations`).
  `min_power` and `max_power` default to `nothing`: `setpower` checks no bound the caller did not pass, and a
  setpoint the laser refuses throws when `?SP` does not read it back.
- **`MicroscopeControl.NIDAQmx`**: all of National Instruments' NI-DAQmx C API. A public submodule, not exported:
  `using MicroscopeControl.NIDAQmx`, or `import MicroscopeControl.NIDAQmx as DAQmx`; `using MicroscopeControl` adds
  none of its names.
  - Raw wrappers generated by Clang.jl from NI's `NIDAQmx.h` for NI-DAQmx 26.8 (a superset of 23.5's): one function
    per C function (3438, the 41 variadic `...Attribute` functions included) under NI's name, and every macro
    constant (`DAQmx_Val_*`, attribute ids, `DAQmxError*`, `DAQmxWarning*`). Public, not exported. Arguments are
    untyped, so `ccall` converts and keeps alive the `String`, `Vector` or `Ref` passed. The generator and its own
    environment are in `gen/nidaqmx/`; NI's header is not in the repository.
  - The Julia layer moved in from DAQmx.jl: tasks (`DAQTask{K}`, `AITask` ... `COTask`), analog, digital and counter
    channels, timing and triggers, reads and writes, device queries, a property table, `DAQmxError`.
  - Counter-input channels take the input terminal they measure: `terminal` on `add_ci_count_edges!`,
    `add_ci_pulse_width!`, `add_ci_period!` and `add_ci_freq!`, `first_terminal`/`second_terminal` on
    `add_ci_two_edge_sep!`, `a_terminal`/`b_terminal`/`z_terminal` on the encoders; counter-output channels take
    their output `terminal`. Each is set with NI's `DAQmxSetCI...Term`/`DAQmxSetCOPulseTerm` after the channel is
    made; empty keeps NI's default.
  - Loading makes no NI call. The library (`nicaiu.dll` on Windows, `libnidaqmx.so` on Linux) is opened by the first
    NI call, so the package loads on a computer without NI-DAQmx, and a function newer than the installed driver
    fails only when it is called. `library_version()` asks the driver when a caller wants it.
- **`ShutterTTL`**: a TTL-triggered shutter driven by one digital output line of an NI card, through `NIdaq`: high
  opens it, low closes it. `ShutterTTL(channel; unique_id, daq)` takes one line (`"Dev1/port0/line3"`; a port, a range
  or a list is an `ArgumentError`) and writes nothing; `initialize` closes it, and `open_shutter`, `close_shutter` and
  `shutdown` command the line. The shutter has no readback: `is_open_requested` is what the last command asked for, set
  once the write returned and its task cleared, under a lock so two tasks cannot record out of order. It is `nothing`, not
  known, before the first command and after one that threw, since the line may have taken its level. `unique_id` defaults to a name that includes the
  channel. `gui(shutter)` opens a panel with Open and Close buttons and the requested state, whether the panel or a
  program made the request. It belongs to no
  interface yet, so `test/contract.jl` checks it from a short explicit list of such devices.
- **`ProScanStage` and `NanoScanZStage`**: two `Stage` drivers on the `PriorScientific` link, for Prior Scientific's
  ProScan II x-y stage controller (an H107 stage; two axes, um) and NanoScanZ NZ100 piezo focus controller (one axis,
  `x`, um). Constructors are pure and take keywords (`ProScanStage(; range_x, range_y, ...)`, `NanoScanZStage(;
  range_x = nothing, ...)`); the controller is found and opened by `initialize`. The package enforces no safety: no
  limits, no lowered speed, no refusals beyond a wrong argument.
  - `move(stage, x, y; wait = true)` (ProScan; targets rounded to whole um, sent as `G,x,y`) and `move(stage, z; wait =
    true)` (NanoScanZ; `V,z` to three decimals) require the controller's `R`, set `targ_*`, then wait until the moving
    status reads zero, polling the position every 20 ms, and throw if any axis ended more than `tolerance` um from the
    move's own target (if another move was accepted meanwhile, `targ_*` changed, it throws naming both targets; the
    message gives target, position and, for the ProScan, the `LMT` answer, so a move refused or ended by a limit says
    so) or if the move had not ended after `move_timeout_s`. This is because the ProScan answers `R` when a move is
    accepted, accepts and silently skips a move toward an active limit, ends a move at a limit by itself, short of its
    target and without an error line, and once ended a move far from its target at full speed. The ProScan's position
    is the controller's step count, not a measurement (no encoders). A position answer that is not a finite number is
    an error and is never stored. `wait = false` returns after `R`; the unexported
    `PriorScientific.wait_idle(stage)` does the waiting and checking later. The link's lock is held per exchange, so
    `stopmotion` from another task runs between polls and the waiting move then throws. A move that a later one replaced
    throws at its next poll and asks the controller no more.
  - `ProScanStage.initialize` reads `DATE`, `VERSION`, `?` and `STAGE` into `info`, reads `COMP` and records the value
    found, sends `COMP,0` (standard mode) and `ERROR,0` (numeric errors) and reads `COMP` back, reads `SMS`, `SAS` and
    `BLSH`, and sends `SMS,<speed>` and `SAS,<acceleration>` only when the stage was given `speed` or `acceleration`
    (1 to 100, else `ArgumentError` before anything is sent), after all three are read. It logs each setting it changes
    and `shutdown` restores nothing; `shutdown` closes the link only when that stage opened it. Targets are rounded to
    the nearest whole number, ties to even; a value that does not round to an `Int` is an `ArgumentError`. The new
    unexported `StageInterface.panel_step(stage)` (default 0.1) sets the step the shared panels start with and show in
    their step boxes; the ProScan's is 1.0, so its panel's first arrow click moves the stage. Never sent: `SS`, `RES`,
    `BAUD`, `K`, `M`, `Z`, `SIS`, `RIS`, `GR`, `P,x,y,z`, `PS,x,y`, `BLSH,...`, `SERIAL`. `stopmotion` sends `I` and
    requires `R`. `home`, `servo` and `driftcorrection` throw.
  - `NanoScanZStage.initialize` reads `DATE`, `?`, `FOCUS`, `VER` and `PIEZORANGE` (which must be a positive number; it
    is `range_x` unless one was given) and `PZ`. **`PZ` is the position the controller was told, not a measurement**, so
    `getposition` and `real_x` report the commanded position and the move check catches a number the controller took
    differently, not a piezo that did not arrive. `V` is absolute and `PZ` is on that scale only while the controller is
    in its power-up absolute mode: a `PZ,n` or `Z` sent by another program switches `PZ` to a relative reading until
    the power is cycled, and every move check then fails (the error says so). A target of `abs(z) >= 1e6` is an
    `ArgumentError`, because it would be sent in exponent form. Never sent: `PZ,n`, `Z`, `PIEZORANGE,n`, `BAUD`,
    `SERIAL`, `M`, `VALUEDIS`. The controller has no stop command, so `stopmotion` throws `ArgumentError` saying so.
  - Both run against a recording fake of the operating system with a stateful model of each controller
    (`test/prior_fake.jl`). Both drivers have since run on the real controllers, with the stage and the piezo insert
    on a bench. ProScan: moves ended within tolerance of their targets, and a stop sent during a move ended it (the
    waiting move threw, as designed). NanoScanZ: the commanded position read back as sent, and a target beyond the
    range was refused with the commanded position unchanged; whether the insert moved was not measured. On each, a
    second `initialize` after `shutdown` worked.
- **`PriorScientific` link** (not exported; reached as `MicroscopeControl.PriorScientific.<name>`): the first part
  of support for Prior Scientific's ProScan II x-y stage controller and NanoScanZ piezo focus controller. It frames the
  text protocol into the controllers' 32-byte HID reports over Linux `hidraw` (`HidLink`, `ask`), finds each controller
  by the first line of its answer to `?` (`open!`, `close!`; both controllers share USB ID 10db:1234 and have no
  serial-number string), reports `E,n` answers as `PriorError` and an answer that did not complete as
  `IncompleteAnswer`, and lists what is attached (`list_controllers`). The operating system is a value the link holds
  (`HidSys`, including the lock, pause and clock the link uses; `LinuxHidraw` is the only code that calls libc), so
  tests use a recording fake. What `ask` does about the wire:
  - A controller streams idle reports about every millisecond and sends text in bursts, reports of up to 30 bytes about
    every 2 ms, the first about 4 ms after the command is written. Linux keeps 64 reports per open file, drops new ones
    while 63 wait, and so loses answer text when the reader falls behind. Before it sends, `ask` settles the wire: it
    reads what is waiting until a read finds nothing that started at least 5 ms after the last text the previous
    exchange read (no two text reports of one answer were seen more than 2.1 ms apart, so the rest of an answer read
    short shows within a few milliseconds). That is a minimum: an exchange that follows another at once took 10 ms on
    both controllers, against 5.3 ms with 20 ms between exchanges, and nothing is added when the caller has already
    waited that long. Then it reads every waiting report back to back and pauses only when a read finds nothing. A
    report can be dropped only while 63 wait unread, so if the answer is still incomplete after 63 reads with no empty
    read between, the queue may have been full and `ask` throws `IncompleteAnswer` (`:overflow`) instead of returning
    damaged text. A reader away less than about 60 ms in the middle of an answer loses nothing and is not an error; a
    longer absence throws even when nothing was dropped. The deadline counts from the send and nothing that arrives
    after it is accepted.
  - An answer is a serial line, so a command sent while an earlier answer is still on its way is answered after it.
    After an exchange that did not end cleanly, at the first exchange after `open!`, and from the moment the settle
    reads text it did not expect, `ask` waits until the controller has sent no text for 50 ms, and always ends the
    settle on a read that found nothing, judged by when the read started. That wait needs the reader back within about
    60 ms of each read; when it cannot finish because the reader keeps falling a full queue behind, the error says so
    and how often. What remains, as stated limitations: an answer that arrives after the next command has gone out is
    taken as that command's answer, a late answer or the next line of a command not on the known multi-line list read
    short, when that line starts more than 5 ms after the last text read and the next command follows within that
    gap. The link is back in step at the next settle that reads text, which happens when the following answer starts
    within 5 ms of the one before it ends; otherwise every later answer stays one command late until an exchange fails
    or the caller waits out the gap.
  - A node is locked exclusively (`flock`) by any link of this module while it holds it, so another link, or a second
    `list_controllers` in another process of this module, skips it and writes nothing to it; the lock goes when the
    descriptor closes. The lock is advisory: a program that does not take it still interleaves. One search runs at a
    time in a process, from the first node it opens until every descriptor it opened is closed or handed over.
  - `ask` refuses any command whose word is `SERIAL` or `VALUEDIS`. The word is the text before the first comma,
    space, tab, `=`, `;` or `:`, after any leading separators. `VALUEDIS` answers with lines that do not end, and the
    controller was seen to give no answer to the command sent right after it, with the commanded position unchanged,
    until one throwaway query put it back in step. A command starting with `<` (forwarding to a daisy-chained
    controller, whose `<`-prefixed replies are not parsed) is refused, and so is one starting with a comma, `;` or `:`
    (a controller takes a leading separator as some other command: the NanoScanZ answered `,VER` with `R`) and one
    holding a control character other than a tab.
  - The commands known to answer several lines (`?`, `STAGE`, `FOCUS`, `FILTER,w`, `SHUTTER,s` through `END`; `DATE`,
    two lines), found by the command word, asked for any other count are refused before they are sent: read short,
    their other lines would arrive after the next command and every later answer would be one command late.
  - `open!` asks `?` with at least 2 s whatever the link's `timeout_s`, and keeps a node that gave the requested first
    line however the rest of its answer failed, so a complete match beside it is an ambiguity.

  The link has run on both real controllers with a stage attached, including moves. The link as merged, with the
  settle before each command and its tail wait, has run on both without motion: listing, opening, single-line and
  multi-line answers, and 20 back-to-back exchanges. The overflow rule has not fired on a controller.
- **`IDSPeakCamera`**: a driver for IDS USB3 Vision cameras through the IDS peak comfortC library
  (`src/hardware_implementations/ids_camera/`, module `IDSPeak`), written on a U3-3040CP-M-GL Rev.2.2. The camera is
  opened by serial number in `initialize` (the constructor is pure) and reset to its defaults there. It has `capture`,
  `sequence` with `getdata(camera)` / `getdata(camera, n)`, `live` with `getlastframe`, `abort`, `setexposuretime!`,
  `setroi!`, `settriggermode!`, `export_state`, and the module functions `IDSPeak.list_cameras`, `IDSPeak.temperature`,
  `IDSPeak.getfeature` and `IDSPeak.setfeature!` (not exported). Frames are `Matrix{UInt16}`, `(height, width)`, in
  `Mono8`, `Mono10`, `Mono12`, `Mono10p` or `Mono12p` (`pixel_format`); `roi` counts sensor pixels from 1.
  `trigger_mode` is `IDSPeak.INTERNAL`, `EXTERNAL` (one frame per edge on input line `trigger_line`, `trigger_edge`) or
  `EXTERNAL_EXPOSURE` (the line's level sets the exposure); an external trigger requires `frame_timeout_s`. Other
  camera settings (an output line's source, the black level) are an ordered `features` list or `setfeature!`. The
  driver owns the frame buffers and checks the camera's own frame count, so a lost frame stops the sequence with an
  error that says how many were lost and why. The library is found through `IDS_PEAK_COMFORT_SDK_PATH`, which the IDS
  installer sets, or `MICROSCOPECONTROL_LIBIDSPEAK`. The vendor facts the driver relies on are in the folder's
  `BINDING.md`. Ran on the real camera: every pixel format against the camera's ramp test pattern, regions,
  sequences read in bundles and late, lost-frame detection, live view, features, `abort` from another task, the
  trigger configuration read back on each line, and full-frame sequences at up to 252 Hz. Not run on hardware: an
  actual trigger pulse (no source was wired), the control panel, and Linux. The suite runs the driver against a
  recording fake of the library (`test/ids_peak_fake.jl`).
- **`AndorSDK3Camera`**: a driver for Andor cameras through the SDK3 library (the Zyla 4.2 PLUS and its family), opened
  by serial number in `initialize` (the constructor is pure), with `capture`, `abort`, `setexposuretime!`, `setroi!`,
  `settriggermode!`, `export_state`, the shared control panel, and the module functions `AndorSDK3.list_cameras`,
  `AndorSDK3.sensor_temperature`, `AndorSDK3.getfeature` and `AndorSDK3.setfeature!` (not exported). Camera settings
  beyond these are an ordered list of `features` (`"Name" => value`) sent at `initialize` and read back; the features
  the driver sets itself (the area of interest and binning, exposure, trigger and cycle settings) are refused there and
  in `setfeature!`. Every `capture` sends again the trigger mode first, then the exposure, the region of interest and a
  fixed cycle of one frame (`features` are sent only at `initialize`), except that in `EXTERNAL_EXPOSURE` no exposure is
  sent: the trigger pulse sets it and the camera does not write `ExposureTime` then, so `setexposuretime!` throws while
  `trigger_mode` asks for that mode or the camera is still in it. The request (`exposure_time`) and the report
  (`exposure_time_actual`, read after the last setting, with `readout_time_s` and `pixel_encoding`, also after each
  `setfeature!`) are separate fields; in External Exposure the report is the value the camera gives, not the width of
  the pulse. `initialize` and `capture` each read the trigger mode once and send the exposure, or not, by it. `capture`
  reads the exposure, region, trigger mode and frame timeout once at its start and checks them. The first three are
  sent as above; the timeout only bounds the driver's own polling and is not sent to the camera. A model that has
  `AOIBinning` and not `AOIHBin`/`AOIVBin` (Neo) is set to `1x1` at `initialize`. A frame is `(height, width)`, indexed
  `[y, x]`, converted once (`rowmajor_to_yx!` for the 16-bit encodings, the driver's own decode for `Mono12Packed`),
  the camera's row padding dropped (an image larger than its rows, padded at the end, decodes from the rows; a geometry
  whose byte span does not fit in an `Int` throws `OverflowError` instead of wrapping around); `Mono16`, `Mono12` and
  `Mono12Packed` are decoded, any other encoding throws. The driver starts no task and polls for a frame with a
  timeout of zero and `sleep`, releasing the camera's lock between polls (so `abort` from another task runs while
  `capture` waits), with a deadline fixed before the start and compared in whole nanoseconds on a monotonic clock (a
  fraction of a nanosecond in the timeout rounds up), a frame seen at the deadline itself being in time (`AT_Command`,
  the start and the stop, still blocks until the camera has done it). Without `frame_timeout_s` the deadline is
  `2 * period + 1` seconds, the period being the longer of the cycle time, from the `FrameRate` the start already read
  into `frame_rate_actual`, and exposure plus readout, which alone set it where `FrameRate` is not readable. After the
  frame is read, and after any failure or the deadline, the acquisition is stopped (`AcquisitionStop`, then
  `AT_Flush`, as Andor's own examples do); a failure of that stop is thrown, except that after another failure it does
  not replace the first error. The
  library is initialized once per process, at the first `initialize` or `list_cameras` (`AT_InitialiseLibrary`; a
  first one that failed is tried again at the next use), and is not finalized while the process runs: on the real
  library an initialization after a finalize never returned. An `atexit` hook finalizes it (`AT_FinaliseLibrary`) if no
  camera is open at exit; with one open the library is left up, so a later exit hook that shuts the camera down still
  works. After that finalize, `initialize` and `list_cameras` throw, with no library call. The indexes this process has
  open are recorded under one lock, so a listing or a serial search never opens an index that a camera in the process
  holds. `shutdown` attempts the close even when the stop failed, throws the first failure, and leaves the camera
  `:closed` when the close succeeded; when the close failed the camera keeps its handle and its record of the open
  index and stays open, so a second `shutdown` retries the close. `abort` sends `AcquisitionStop` and then `AT_Flush`,
  on an idle camera too. Every stop follows one rule: a stop the camera answers with `AT_ERR_NOTWRITABLE` (5), after
  which `CameraAcquiring` reads false, counts as stopped (an idle Zyla answers so); any other failure throws. Every
  buffer queued to the library is held by one process-wide root from its queuing until an `AT_Flush` of its handle
  succeeds, so the library cannot write into freed memory even when the camera is dropped; the manual names
  `AT_WaitBuffer` and `AT_Flush` as what gives a queued buffer back and says nothing of `AT_Close`: a failed flush
  followed by one that succeeds lets the buffers go, and a buffer still rooted when its handle is closed is kept for
  the life of the process, even after a close that succeeded. `shutdown` from
  another task while `capture` waits makes `capture` throw without touching the closed camera. The driver checks every
  library return code and cleans up with ordinary `try`/`finally`; it enforces no safety of its own: a Ctrl-C may leave
  the camera in any state, and stopping it is left to the system around the package. The library is
  `Libraries.libatcore`, overridden by `MICROSCOPECONTROL_LIBATCORE` (default: `libatcore.so` on Linux,
  `C:\Program Files\Andor SDK3\atcore.dll` on Windows); a 32-bit Julia is refused. On Linux every operation that may
  open an index first checks Andor's scratch files in `/tmp` (names beginning `atdebug`, `atdev`, `patternout` or
  `andor_pat_temp_`): SDK3 3.15.30175 crashes the process inside `AT_Open` when one belongs to another account
  (`fs.protected_regular=2`), so the driver throws, naming each file and its owner, instead. Tested against a
  recording fake of `atcore` (`test/andor_sdk3_fake.jl`); the library is initialized once because a real Zyla hung on
  an initialization after a finalize, no exposure is sent in External Exposure because it refused one, and the rule to
  finalize at exit only with no camera open was set in review, not by the camera. The driver has since run on a USB 3
  Zyla under Linux (single frames here; sequences in the next entry).
- **`AndorSDK3Camera` sequences, streaming and live view**: `sequence`, `getdata(camera)`, `getdata(camera, n)`, `live`
  and `getlastframe` replace the four methods that threw. `sequence` sets a fixed cycle of `sequence_length` frames and,
  with the internal trigger and a camera that says `FrameRate` is writable, the new `frame_rate` keyword (default
  `nothing`: the fastest rate the camera reports; a request outside its range throws `ArgumentError` before the rate is
  sent, the settings before it having been sent); the rate the camera reports is read into `frame_rate_actual` at every
  start and setting, and `export_state` gains `frame_rate_requested` (`NaN` when not set) and `frame_rate_actual`. The
  driver queues a ring of `min(N, max(8, ceil(frame_rate_actual / 2)))` buffers and queues each again as it is read,
  so a sequence of any length arrives in order from a ring of fixed size, every frame once. `getdata(camera, n)` is a
  second method of the existing `getdata`, with no new interface function: it returns the next `n` frames and leaves
  the sequence running, which is how a scan reads a long sequence in bundles; `getdata(camera)` returns every frame not
  yet delivered. When the driver takes the sequence's last frame from the
  library, by whichever call, it stops the acquisition and `is_running` becomes false; the frames not yet delivered stay
  readable with `getdata` until the next start, `abort` or `shutdown`, and a stop that fails there throws from the call
  that read the last frame, without its frames. A `getdata` that fails drops them too, as its failure on a running
  sequence does by stopping it, so a retry throws that there is nothing to read rather than return a stack that starts
  after a frame the failed call took. A start checks its arguments first (a refusal keeps the frames), then drops them
  before its first library call, so a start that then fails leaves none of them readable; it flushes the library's
  queues and queues the ring for the new layout, and writes the new layout and acquisition state (`layout`,
  `capture_mode`, the frame counts) together only just before `AcquisitionStart`, so a failure before that, at the
  flush or the queuing included, leaves them as they were, and what was queued is given back (`AcquisitionStop`,
  `AT_Flush`). A frame held from before is never delivered in another shape (`DimensionMismatch`). Each frame is given
  its deadline from the last frame, not from the start; a wait's last sleep is clipped to the time left, and a frame
  that arrives after the deadline is not accepted. Each frame `getlastframe` sets aside for `getdata` carries the
  clock reading taken right after the poll that returned it, the one its deadline was decided on (not one after the
  decode, the requeue or the stop at a sequence's last frame), and a waiting `getdata` accepts it only if it was read
  by that frame's deadline (frames held before the wait began are delivered at once). If frames
  are not read or not transferred fast enough the camera's own memory fills. A camera that reports it
  (`AT_ERR_HARDWARE_OVERFLOW`, as the manual and the header describe) makes the driver stop the acquisition and throw,
  saying how many frames it had read. A USB 3 Zyla (SDK3 3.15.30175) reports nothing: it keeps exposing (its FIRE
  output keeps pulsing), delivers the frames its memory holds, then sends no more, even into buffers queued again, and
  `AT_WaitBuffer` only times out. While the camera's cycle runs, a `getdata` waiting for a frame then misses its
  deadline and throws, saying how many of the sequence's frames had come from the camera and that the others were most
  likely lost there, and `getlastframe` notices nothing; once the cycle has ended, either read finds that the library
  has no more data (`AT_ERR_NODATA`) and throws the same way. A frame that comes after its deadline throws saying so,
  and a single frame or a live view that misses its
  deadline says only that. The stop after such a loss is answered 5 (`AT_ERR_NOTWRITABLE`) and the camera then reads
  as stopped, which counts as stopped. The default rate, the fastest the camera reports, can exceed what its USB link
  carries (`MaxInterfaceTransferRate`); a long full-frame sequence at it loses frames however fast it is read. Every
  stop, `abort` or internal, ends the
  acquisition for every read waiting on it, which then makes no further library call. `live` sets `TriggerMode`
  `"Software"` (sent first) and `CycleMode` `"Continuous"`, and numbers its software triggers: a `getlastframe` that
  finds no trigger outstanding queues the buffer and sends the next one, and one that finds another reader's trigger
  outstanding waits for that frame and returns `nothing` if the other reader takes it, so a stalled reader cannot
  overflow the camera, every frame is new and no trigger is sent twice; a deadline or library error there throws. A
  live reader decides its deadline, and makes the stop it leads to, in one hold of the camera's lock after checking that
  its trigger's frame is still its own: one whose frame another reader took returns `nothing`, past its deadline too,
  and stops nothing.
  `live` takes no frame count, and throws before any library call on a camera with no `SoftwareTrigger` command
  (Andor's simulated camera). During a sequence `getlastframe` reads at most one ring's worth of finished frames per
  call and returns a copy of the newest that `getdata` has not yet delivered, or `nothing`, and takes nothing from
  `getdata`; it returns `nothing` with no library call when the camera is not acquiring and when `abort` ends its
  acquisition while it reads, which is how the shared window's close stops its reader. A deadline, a library error, an
  overflow or a buffer the driver has not queued stops the acquisition and throws, as in `capture`; so does a stack too
  large to allocate. Each frame is decoded once, straight into the stack or the returned matrix
  (`CameraInterface.rowmajor_to_yx!`, the in-place form of `rowmajor_to_yx`, added for it, which copies the buffer
  first when it may share memory with the destination (`Base.unalias`), so every pair gives the right frame on every
  Julia version; the driver's own buffer shares none and is not copied). `Mono12Packed` frames (two pixels in three
  bytes) are decoded to `(height, width)`; they need the camera's `AOIStride`, and a start in that
  encoding on a camera without it throws before the acquisition starts. Ran against the recording fake of `atcore` only
  (`test/andor_sdk3_fake.jl`, which now delivers frames per software trigger, packs `Mono12Packed`, and models the
  camera's own memory: frames exposed with no buffer queued wait there, and when it is full the Zyla profile loses
  frames without a word, as a USB 3 Zyla did, and the Simcam profile reports an overflow); no Andor library or camera
  was used for the tests. Sequences and the silent loss were then checked on a USB 3 Zyla; live view and
  `getlastframe` are not yet checked on a camera.
- **Instrument-agent layer, part 1: the command machinery**, in the new submodule `MicroscopeControl.Agent`, public
  and not exported (`using MicroscopeControl` gains no name; `using MicroscopeControl.Agent` brings in its exports).
  An instrument declares its commands in a `CommandTable` it owns with `register_command!`, each an immutable
  `Command` with a pure `plan` (a `CommandPlan`: what it would move, and whether light leaves the instrument) and an
  `execute`; the layer's own `:abort` and `:agent_may_act` come only from `register_abort_command!` and
  `register_grant_command!`. `CommandPlan` is built by keyword: no positional constructor is part of its interface.
  Arguments are values of a closed set of types (`Bool`, `Int`, `Float64`, `String`, `Symbol`, a concrete `Tuple` or
  `Vector` of these, or `Union{Nothing,T}` of one), which registration enforces; `convert_arg` converts by a closed
  rule in which a `Bool` is never a number, at any level, a `Float64` is finite, and a vector is read by iteration
  whatever its indices. `run_command` is the one path every command runs through: every system holds a `CommandCore`
  and implements `command_core` and `make_safe!`, and changes what happens around its commands through hooks with
  defaults, `after_execute` and `is_aborted`. The layer treats what a mind sends as untrusted and the instrument's own
  code as trusted but fallible. It dry-runs a command to its plan (the command's name, its arguments in an immutable
  form and their declared types set by the layer), refuses a confirm-class command without a person's `Confirmation`,
  binds every confirmation (of free commands too) to the requested command, its arguments by type and value, their
  declared types, its moves and its emits flag as they are now, and runs one serialized command at a time, logging one
  terminal event per admitted execution to an `EventLog`. STOP is checked before any confirmation is asked for; a
  serialized command claims its slot and only then reads the STOP latch, on sequentially consistent atomics; while
  STOP is latched only the layer's `:abort`, its grant turning off and reads run, and an unserialized command whose
  plan emits is always refused. An abort is part of the slot: `request_abort!` and the layer's `:abort` return the
  command they reached, the command's end takes the abort in one atomic step, and none is ever left for a later
  command; the `:abort`'s `on_abort` runs only for a command it reached, which keeps its slot while the `:abort` is
  counted (the API page gives the span), and meanwhile the checks run in order (STOP, then confirmation, then the
  count), so `AbortInFlight` refuses an unserialized movement that passed the earlier checks (a serialized command
  is refused `CommandBusy`, since the slot is held), while a latched STOP refuses it `Stopped` first and unserialized
  reads pass the count; one already moving when an `on_abort` of the instrument's is counted is
  treated as reached by it (recorded `:command_aborted`, or `:command_failed` with the overlap noted when its
  `execute` throws), since the abort's action may have stopped it (a movement's `execute` returns only when its motion
  has ended), and its admission and end run with interrupts deferred so its record is kept, as the `:abort`'s
  admission does. `run_command` refuses, before anything else, a call from inside the layer's own deferred steps
  (`make_safe!`, or a report of the event log made there) (`ReentryRefused`). A serialized command that ends
  abnormally (any exception, interrupts included, an aborted result, a classifier that throws, an abort or STOP that
  reached it) has, before its slot is released, been made safe or had STOP latched (a `make_safe!` that fails, or
  returns anything but `nothing`, latches STOP), and an aborted result is what `run_command` returns. Interrupts are
  deferred during the layer's own steps of a command's end, so one cannot land between a failure and its cleanup. The
  release step runs once the end has settled its cleanup, whatever the event log's reporting does, and frees the slot
  unless the layer's `:abort` for the command is still counted; nothing after that decision (a failing report, a late
  interrupt) makes a new cleanup. A forced interrupt (a repeated Ctrl-C) fails closed, as the API page's "Forced
  interrupts" section states. An `on_abort` that throws or returns anything but `nothing` latches STOP. `run_command`
  (dry runs too), `log_event!` and `start_job!` run only on thread 1 in a sticky task (`OffThread` elsewhere). The
  event log is a record, not an interlock: a failure to write it never stops a command. The body that holds the
  operator's grant and STOP, and the call surface, follow in later changes; until then `:agent_may_act` throws. Tested
  on simulated devices. New dependency: Observables (already loaded through Makie).
- Stage exports include `position_fresh::Bool`: true when this export read every exported axis successfully
  (always true for simulated stages); false when falling back to the last-read position.
- `lights_off(lights)` and `lights_off(l1, l2, ...)` attempt every light even
  after an exception or interruption. Failures throw `MicroscopeControl.LightsOffError`
  (public, not exported), retaining every light name and caught exception in
  `failures`; its display prints one line per failed light.
- DAQ voltage lights accept `daq::DAQ=NIdaq()` and named outputs: `channel`
  for `CrystaLaser`/`DaqTrLight`, `ao_channel`/`do_channel` for `VortranLaser`.
  Named outputs skip discovery; no-argument construction retains legacy enumeration.
- **Beam steering**: a `BeamSteerer` interface for two-axis devices that deflect a beam with one voltage per axis, with
  `Galvo` and `EOD` devices over a `TriggerscopeBackend` (a DAC pair) or a `DAQmxBackend` (an NI analog-output pair).
  Exported: those types, `SteeringBackend`, `AngleCalibration` (a 2×2 mrad/V map and a zero-angle offset), `setvoltage`,
  `getvoltage`, `setangle`, `getangle`, `zeroaxes`, `gridscan`, and an `EOD`'s `setcrystalvoltage` and
  `getcrystalvoltage`; a `gui` panel. Every command is range-checked before any write; `initialize` and `shutdown`
  park both axes at 0 V whatever the limits. An explicit limit outside the backend's range throws, and one inside it is
  stored as given (a DAC backend's nearest code can lie up to half a step past it). `gridscan` checks its whole grid,
  and its return to the voltages it started from, before moving. An `EOD` has no crystal ceiling of its own; a caller
  who wants one passes explicit DAQ-volt limits. A
  new device reports `NaN` voltages until its first successful write; a write or park that fails partway leaves them
  `NaN` too. `initialize` and `shutdown` mark them `NaN` before the backend acts and record 0 V only once it
  returns. A release is one chain of steps that are all attempted: both axes are parked on their own, each NI task
  is stopped and then cleared, and the Triggerscope is shut down, whichever of them failed. Every failure reaches the
  caller: the last is thrown and the earlier ones are on `current_exceptions()`, printed as "caused by". An NI
  failure is NI's own `DAQmxError`, not wrapped, except a task creation whose cleanup also failed, which arrives as
  `NIDAQmx.TaskNotCleared`. A device whose `shutdown` threw is closed, and a second `shutdown` does nothing: a task
  NI refused to clear gets one more try, without a stop, from its finalizer when it is garbage collected, and
  nothing is reported if NI refuses again (`GC.gc()` forces that try before a re-initialize). The pair stays `NaN`
  until the next successful `setvoltage`, `initialize` or `shutdown`. An NI backend takes a lock over its open and
  its close, so two devices handed one backend cannot both open it, and a failed open releases only its own tasks;
  a Triggerscope backend that does not own its board can be opened by two devices. A Triggerscope backend parks
  each axis on its own, and releases its serial port when the open fails at any point after the port is claimed.
  `getangle` and `export_state` read the voltages, and `getangle` the calibration, under the device lock, as
  `getvoltage` does. One lock covers both axis writes
  and the update of the recorded voltages, and a panel slider sends the commanded value for the other axis. The
  Triggerscope backend checks the board's reply to every `RANGE` and `DAC` command (`!` and the command echoed, per the
  interface specification) and throws on anything else. The NI backend refuses to open a second device on the
  tasks it holds, and releases the tasks it created when an open fails. `export_state` of a
  steerer saves with `save_h5`. The Triggerscope backend sends no `CLEAR_ALL`, so a shared board keeps other devices'
  sequences. Public, not exported (`MicroscopeControl.<name>`): the calibration arithmetic, `checklimits`,
  `resolve_limits`, `gridpoints`, the backend contract (`write_voltages!`, `openbackend!`, `closebackend!`,
  `backend_limits`), `rangelimits`, `min_voltage_step`, and the EOD amplifier conversions.

- **Light-source modulators**: a light can put its level on an analogue input through an `AbstractModulationControl`,
  which holds the scale. `TCubeLaser`, `SimDiodeLaser` and `SimLight` take `modulator::Union{Nothing,AbstractModulationControl}`
  (keyword `modulator = nothing`; with `nothing` the light sets its level itself, as before). A modulator defines
  `setpower(mc, p)` (`p` in the light's unit, 0 is 0 V; `ArgumentError` before any write when out of reach),
  `initialize(mc)`, `shutdown(mc)` and `output_id(mc)`. New exported types: `AbstractModulationControl`,
  `NIDAQModulator(; channel, v_range, per_volt, daq)` (one analogue-output task for life, created with the range, so
  DAQmx refuses a range the card lacks); a Triggerscope DAC modulator follows in a later release. Public, not exported
  (`MicroscopeControl.<name>`): `output_id`, `open_modulator!` and `close_modulator!` (one light object per output, a
  failed `shutdown(mc)` keeps the claim for a retry), `RecordingModulator` and `modulation_violations(light; set!, expect)`,
  a check of the convention for lights and their downstream fakes. The convention is in the `LightSource` docstring and
  the `mc-extend` and `mc-acquire` skills: a light writes level 0 before it enables, writes the level only while on,
  writes 0 first when it switches off, and darkens on a throw other than `ArgumentError`.
  - `TCubeLaser` with a modulator drives the rear MOD IN: `initialize` sets control source 3 (software + external; the
    source found is restored at `shutdown`); `light_on` writes 0 V, enables, sends USB setpoint 0, waits `MOD_SETTLE_S`
    (1.3 s), puts the request on MOD IN and confirms that the setpoint register shows it within `max(30 words, 3 %)`,
    refusing with the light off at 0 V otherwise (a wrong `per_volt`, a dead cable, an unarmed source); level changes are
    one analogue write while on and nothing while off. **Costs 1.3 s more per `light_on`.** [guarantee] A
    `TCubeLaser` with a modulator keeps two locks: a per-light lock for the writes and state changes of `initialize`, a
    second `light_on`, the level setters and the MOD IN writes, held for short critical sections and never across a wait,
    and a short `usb_lock` for the Kinesis enable and disable commands alone. `light_on` arms under the lock (0 V,
    preflight, the enable after a generation check, USB 0), sleeps unlocked, applies the current request under the lock,
    and polls the read-back and the lock check unlocked. While it waits a level setter only records (the activation
    applies the latest request). `light_off` and `shutdown` bump a generation and disable right away, without waiting for
    the lock or for a stalled MOD IN write (measured in the tests: under 0.03 s, bound 0.1 s); `initialize` and another
    `light_on` also supersede an activation, which then throws and writes nothing more. A USB setpoint is written only
    when the MOD IN zero succeeded in the same critical section, never while the modulator is not yet open; otherwise it
    is skipped and the output disabled. A disable that fails stays pending: the control source is not restored and the
    output not released until a `shutdown` (which reopens the handle for it) disables the output. A modulated light's
    `light_off` no longer sends a USB zero (the controller ignores one with the output off). A Triggerscope DAC modulator
    follows in a later release. `shutdown` is final: an activation queued behind it is refused and the output is disabled
    again as its last hardware step; `initialize` re-enables activation. A `light_on` linearized after a `light_off` may
    legitimately turn the light on again. `NIDAQModulator` writes with a 0.5 s DAQmx timeout (`write_timeout`) instead of
    10 s. **[limitation]** With one Julia thread a stalled DAQmx write blocks the thread, so `light_off` waits up to that
    timeout; issue `light_off` from another thread (`julia -t 2`, `Threads.@spawn`). The controller keeps one
    setpoint register, so no USB setpoint but 0 (and the calibration reference) is sent while a level is held. The scale
    is measured per laser, range and loop (`CALIBRATION.md`, "MOD IN scale"); the controller facts behind the design are
    recorded there. `control_source` and `set_control_source!` (flag sums such as 3 and 5, which the
    `LD_InputSourceFlags` enum cannot hold) are unexported.
  - `createtask(daq, "AO", channel; min_val, max_val)`: new keywords for the voltage range of an analogue input or output
    task (both or neither); `NIdaq` hands them to DAQmx as given.
  - `SimLight(id, properties)` keeps converting its arguments.
  - `TCubeLaser.setupIO` and `set_modvoltage` warn that they are deprecated and name `modulator = NIDAQModulator(...)`.
    Nothing else about them changed.
- Opt-in per-call trace of the DCAM library calls, turned on only by `DCAM4.dcam_trace!(path)` (a local-disk
  path): a flushed BEGIN line before each call and an END or THROW line after it, with a per-call id, the arguments,
  the elapsed time, the return value or the error, and the GC pause and time-to-safepoint counters. While tracing is
  on a once-a-second heartbeat line is written, and the file is marked `trace on` and `trace off`. A failed write
  turns tracing off with one warning. Off by default; one `Ref{Bool}` check per call.
- The lab image layout (decision 0040), stated where readers look: a new docs page, `docs/src/conventions.md`; the
  docstrings of the functions that take or return an image (`getlastframe`, `getdata`, `capture`, `sequence`, `live`,
  `save_h5`, `save_attributes_and_data`, camera `export_state`); `CLAUDE.md`; and the skills that describe images.
  An image is `[y, x]`, a stack `(ny, nx, nframes)`, `[1, 1]` at the top left; the only transposes are at a device
  boundary.
- `CameraInterface.rowmajor_to_yx(buf, width, height; stride = width)`, one documented conversion of an SDK's
  row-major buffer to a `(height, width)` `[y, x]` array, dropping row padding. Not exported. `DCAM4Camera`,
  `ThorcamDCXCamera` and `ThorCamCSCCamera` all call it. Tested on non-square images with known content, with and
  without padding, and through the DCAM4 fake SDK, replaced ThorCam DCx and CSC SDK calls, and `SimCamera`.

- The camera panel tells the instrument that a person has stopped the camera or that it failed: `gui(camera; on_stop = f)`
  calls `f()`, for example `() -> lights_off(lights)`, after "Abort", after its live or sequence window was closed during the
  run (also when the abort throws), after a start or a single frame that failed, and when the window's reading of frames ends
  on an error. In ordinary use it does not call it: not after a single frame, at the end of a sequence, when other code stops
  the camera or starts a run, or for a button that the camera refuses because it is running. An error in `f` is shown in the
  panel. The panel stopped the camera and told nobody, so a light that the instrument had switched on stayed on. `start_live`
  and `start_sequence` take `on_stop` too. Without `on_stop` nothing changes, except that an abort that throws when a window
  is closed is logged and no longer thrown, and that `start_live`'s `on_close` is then called too. The panel's window is wide
  enough for its two menus, whose ends were cut off. Not run on a device.

### Fixed

- Every panel: a click acts also when the mouse moved during the click before it. A command that a click started ran inside
  Makie's handling of the mouse, and while it waited (a camera's stop, a light's switch, a reply on a serial line) the loop
  of another window handled the movement, which then counted as a drag. The next click on that button or switch did nothing:
  "Abort", "Stop Motion" and a light's switch-off too. In the same way a slider that was clicked while its command waited
  stayed held and followed the mouse, with a command for each step, so a light's power changed with no button pressed. What a
  click starts now runs in a task of its own, right after the event (`MicroscopeControl.gui_on`, with `at_press = true` for a
  button that stops something, `gui_act_at_press`, `gui_count_moved_clicks`, `gui_action` and `GuiQueue`, public and not exported, are there for a
  panel outside this package). With it:
  - "Stop Motion" acts during a move that waits for its end (`ProScanStage`), also when the panel is the only window open.
    An arrow clicked meanwhile sends the next move. The move that was replaced or stopped is logged as information and is no
    error; one that failed for its own reason is.
  - A light's levels and its switch-on are sent in the order in which they were asked for, one at a time; a slider sends the
    level it has when its turn comes, not each one it passed. A light comes on at the last level that was asked for before the
    switch-on. The panel holds a switch-off back for nothing; a driver that locks its link still finishes the command before it.
  - A double click on a light's switch counts once, as before. A click within half a second after one that switched the light
    off does not switch it on again.
  - "Initialize" and "Shutdown" of a stage panel run one after the other, so an "Initialize" that is clicked twice finds the
    second time that the stage is initialized. "Stop Motion" waits for neither.
  - A light's switch stays as it was clicked until the command has ended. It went back by itself during a switch-on that took
    longer than half a second, so a click to switch off was a second switch-on. After a switch-off that failed at once it
    stayed drawn as off.
  - What stops something acts when the mouse button goes down on it: "Abort", "Stop Motion", "Stop Device", a shutter's
    "Close", and a light's switch when the click switches it off. It does so also when the click comes from another window
    and brings the panel to the front. The first such click did nothing, because Makie does not read the mouse while another
    window has the keyboard.
  - Every other button, and a light's switch when it is switched on, counts a click also when the hand moves while it holds
    the mouse button down, if it lets go on the control. Makie takes a movement of 2 pixels for a drag, and no click was
    counted, on any button or switch. As before, the first click from another window only brings the panel to the front.
  - A click counts for the control that it was made on. Makie reads the place of the mouse once a frame, so when the hand left
    a button and clicked elsewhere within one frame, that button acted: "Abort" too.
  - An error that a button's command throws is logged with the button's name.
  A program that sets `button.clicks[]` or `toggle.active[]` of a panel itself gets the result when the task has run, and no
  longer before the next line. Tested with real mouse events on simulated devices; not run on a device.
- `TCubeLaser`: a `light_off`, `initialize` or `shutdown` is not undone by a `light_on` that another task had begun before
  it. `light_on` waits for fresh readings before it enables the output (about 0.2 s in constant current, 0.4 s in constant
  power, longer with a calibration reference); a switch-off in that time returned, and the laser then came on. That
  `light_on` now enables nothing, sends no further setpoint and throws "superseded".
- `TCubeLaser`: an `initialize` that fails before it has switched the output off (polling that does not start) switches it
  off before it closes the connection, so a controller that another program left on does not stay on with `is_on` false.
  `is_on` is `true` if that fails too.
- `TrigInterface.setoutputrange` on a `Triggerscope4` accepts a `Range` (`ZEROTOFIVE`, say); it threw a `MethodError`.
  The integer code the shared panel passes still works.
- `MCLStage` keeps one table of the stages that hold a Madlib handle, because the library's handles belong to the
  process. Only taking and releasing a handle write `id`. `releasehandle` and `shutdown` release the handle `id`
  names, as before, so one the caller took with its own library call and put in `id` is still released.
  `shutdown` clears `id` as well as `connectionstatus` and releases nothing the second time; an `initialize` whose
  reads fail releases the handle it holds before it throws, so a retry can take it; a second `initialize` on a
  stage that holds a handle does not ask the library again, and reads the range and position again. When no stage is
  found, `initialize` and `inithandle` set `id` to 0 and `connectionstatus` to false, as before. `releaseallhandles`
  calls the library's release-all once and clears `id` and `connectionstatus` on every `MCLStage` that held a
  handle, not only the one passed. `inithandle` returns `Cint` on every path.
- `MCLStage.monitorZ` throws on a Madlib error code, as the other reads do, and no longer stores the code as a
  position. The unexported `monitor`, which threw `UndefVarError` on axes 2 and 3, is removed.
- The stage panels: after "Stop Motion" an arrow steps from the position that the driver then reports: `getposition` writes it
  into `real_x`, `real_y` and `real_z`, which its docstring now asks of a stage used with these panels. It stepped from the
  target that the stop had kept the stage from reaching, on every axis, so one small step in x sent the stage on to the old
  target, z included. Arrows pressed during a move add up as before. On the one- and three-axis panels a command that the
  stage refuses is now logged and leaves the target as it was, as on the two-axis panel. The Home button of the one-axis panel no longer throws after homing.
- Two NI-DAQmx tests that read source files as text failed on a Windows checkout with `core.autocrlf`: a regex
  capture ended in `"\r"`. They now normalize line endings before matching.
- Closing the window of a live view or sequence that is over leaves the camera alone when it is in another run. It stopped
  that run.
- NI-DAQmx, in the layer moved in from DAQmx.jl (checked against a recording stand-in for NI's library):
  - No Julia memory reaches NI's library through an unrooted pointer. DAQmx.jl passed strings and buffers as
    `pointer(...)` with nothing keeping the object alive for the call; strings, buffers and out-parameters now go to
    `ccall` as `String`, `Vector` and `Ref`.
  - No exported name collides with `Base`: DAQmx.jl exported `Task` and `AbstractChannel`, so after `using DAQmx`
    neither name could be used unqualified.
  - `add_ci_pulse_width!` (and the other counter, counter-output and window-trigger functions given a units or
    similar constant) no longer throws a `MethodError`: an `Int64` constant reached a wrapper typed `int32`.
  - A counter input can be told which terminal to count (the `terminal` keywords above); before, nothing set it.
  - A failed size query of a channel, line or range list throws NI's error instead of answering an empty list.
  - A device's channel, line and terminal lists expand NI's range syntax (`Dev1/ai0:3`, `Dev1/port0/line7:0`), so
    each entry is one channel, as NI's own bindings return them. So does a task's `channel_names` (`gate0:1` is
    `gate0` and `gate1`), so `physical_channel_names` looks up each virtual channel on its own.
  - A string or range query whose value grows between NI's answer of its size and the read (NI's "buffer too small"
    error, or its warning that the string was truncated) is asked once more; if it grew again, it throws instead of
    returning part of a name.
  - Array reads. `samples_per_channel = -1` is resolved to a count before NI is called, as NI's Python API does: 1 for
    an untimed task, the task's samples per channel for a finite one (the samples waiting now if its
    `DAQmx_Read_ReadAllAvailSamp` is set), the samples waiting now for a continuous one.
    DAQmx.jl passed -1 with room for 1024 samples. A read is sized and shaped by the channels it covers
    (`DAQmx_Read_NumChans`, which counts only the channels `DAQmx_Read_ChannelsToRead` selects), not by the task's
    channel count. Multi-channel reads are samples x channels whichever fill mode NI is asked for: an interleaved
    read was reshaped as if grouped by channel, and a channel-grouped read shorter than the array is now taken with
    each channel's samples together, as NI packs them.
  - An error NI reports after part of a read or write says in its message how many samples per channel had moved.
    The read samples are not returned.
  - Writes take samples x channels in either layout. A vector written to a multi-channel task is refused instead of
    letting NI read past its end.
  - `add_ai_thermocouple!` sends NI's values for `cjc_source = :ConstVal` and `:Chan`.
  - The convenience constructors (`AITask(channel)`, ...) clear the task they made when NI refuses the channel. When
    NI refuses the clear too, they throw `TaskNotCleared`, which carries the task and both errors, instead of losing
    the task.
- `NIdaq`: `readvoltage` on a single-line digital input task returns the line's level, 0 or 1, as documented.
  Digital scalar reads are port format, like writes, so a high line 3 read as 8. Port-wide tasks still return the port
  word. The port format of a read was then confirmed on a device under Linux; not yet checked on Windows.
- `NIdaq`: an array written with `setvoltage` to a single-line digital output task puts each level in that line's bit,
  as the scalar write does, in `UInt32` words; DAQmx.jl's driver wrote 0 and 1 as bytes, which drove line 0 whatever
  the task's line, and a byte has no bit for line 8 and up. Port-wide tasks still take port words. A matrix gives each
  column to its channel the same way.
- `NIdaq`: a digital task on a line given a name of its own reads and writes that line: the driver asks NI for the
  physical channel (`physical_channel_names`) instead of refusing the name.
- `NIdaq`: a digital channel on several lines grouped into one channel (a range `.../line0:3` or a list) reads and
  writes the port word, scalar, array or matrix column alike, since NI's data for such a channel is port format. Only
  a channel on exactly one line takes a level, 0 or 1; the list `.../line0,.../line3` was read as its last line, so a
  written 1 became 8. Line names match in any case, as NI's do: `Dev1/Port0/Line0:1` gets a channel per line, as
  `Dev1/port0/line0:1` does.
- `NIdaq`: `createtask` and `addchannel!` on a whole digital port (`Dev1/port0`) make one channel for all its lines, as
  NI requires for a port; DAQmx.jl's driver asked for a channel per line, which NI expands into several channels.
- `NIdaq`: every `createtask` path clears the task it made when NI refuses the channel, the unranged and digital ones
  included, and throws `DAQInterface.UnreleasedTask` with the task when NI refuses the clear too.
- `NIdaq`: `readvoltage` stops the task when the read throws, and keeps the read's error if the stop fails too.
- `DCAM4Camera` checks exposure and ROI read-back failures and throws before accepting failed-read zeros.
- CSC `getlastframe` returns `nothing` on timeout; capture/sequences throw. Default timeouts follow exposure;
  explicit timeouts are kept, and refused timeout writes preserve the cache.
- `save_h5` snapshots state and writes in place. Failures log and rethrow, removing new targets (keeping symlinks)
  or truncating existing files to zero bytes; cleanup failures log separately without hiding the original error.
- `MCLStage` rejects Madlib error codes (negative whole numbers) from position reads and any negative calibration
  without replacing cached values; a position read slightly below zero is a position;
  failed writes throw before changing the accepted target.
- Stage exports read the current position without moving. Disconnected stages and failed reads warn once
  and export the last-read position, so a save during acquisition can continue.
- Camera panel menus update their selected field.
- Camera panel buttons log a command that throws (for example a `ThorCamCSCCamera` capture or sequence whose frame
  wait timed out, which now throws) instead of passing the error into the window's event loop.
- CSC and MLSLM export cached settings without SDK calls; MLSLM saves attributes only.
  CSC `unique_id` is a name string.
- DCAM4 and CSC exports identify their respective 0-based and 1-based ROI origins.
- PI moves throw on a refused `PI_MOV` and preserve the previous target. The 2D
  stage panel catches and logs those refusals from the target box, arrows
  and Home, restoring its previous target display.
  All stage step boxes accept only finite, positive numbers.
- `CrystaLaser`, `VortranLaser` and `DaqTrLight` write before recording state,
  throw on missing channels or failed commands, and always attempt task cleanup
  after a write (when the write and its cleanup both fail, the write's error is the one thrown and the cleanup's is
  logged; `shutdown` still attempts every line and reports every failure). A per-light lock serializes each write and state update.
  Crysta and DaqTrLight stage `setpower` while off without writing; the next
  successful `light_on` applies that request and clears `level_staged`.
  Without a staged request, each enable writes and records 1.0 V clamped to
  the voltage range, preserving the existing `light_on; setpower` call order.
  Live level changes do not stage the next enable. `light_off` preserves a
  pending stage; `initialize` and `shutdown` cancel it. All preserve the saved
  requested level. Each off attempt writes 0 V before recording off. All three
  lights start with an unknown (`NaN`) requested level. Vortran still writes AO
  in `setpower` and enables through DO.
- The three DAQ lights keep accepted volts in `level_requested`; commands never
  read `properties.power` (MicroscopeAdapt writes a percentage there).
  Accepted commands update `properties.power` only when its unit is V.
  Default constructor properties use V and voltage bounds; a caller-supplied
  properties object is kept unchanged, with no warning. Exports keep existing keys and add `power_requested` and selected
  channels; `power`/`power_requested` and range metadata come from voltage state.
  NaN and out-of-range requests throw before writing or changing state.
- Any failed DAQ off, initialize or shutdown records `is_on = true`: emission
  cannot be ruled out. Single-line lights separately track `line_enabled`, set
  only by a successful enable and cleared by every off attempt, failed enable
  or failed live write. `setpower` stages unless that flag permits a line write.
  Failed enable/live level commands attempt to darken; `is_on` is false only
  if that succeeds. A failed Vortran DO off also attempts AO 0, which lowers
  output but does not extinguish it. Vortran shutdown attempts both outputs
  independently and reports both failures in one error.
- The generic light panel reuses the diode panel's bounded textbox, slider and
  output toggle. It uses each light's own unit/range, guards invalid starting
  values, sends exactly one guarded command per textbox submission (including
  repeats and retries), follows slider changes in the textbox, shows command
  errors, and corrects its toggle to the driver's state. The requested line
  refreshes after toggle commands. Output status and toggle poll the driver
  twice a second without commanding; polling stops on window close. Generic `gui` keeps returning the displayed
  `GLMakie.Screen`; diode panels keep returning their figure. Opening issues
  no command; closing a panel leaves the light as it was.
- DAQ light exports snapshot attributes and the DAQ reference under the light
  lock, then export the child after releasing it, so a waiting child exporter
  cannot block switch-off.

- `DCAM4Camera` frames from a camera that pads its rows (`rowbytes` larger than `width` pixels) are read by the row
  stride and the padding dropped; the buffer was allocated for `rowbytes` but reshaped to `(width, height)`, which
  threw on a length mismatch.
- `ThorCamCSCCamera` sizes its read buffer from the sensor (`camera_format`) instead of a hard-coded 1440 x 1080,
  converts the full frame, and crops it to `roi` (`x_start`, `y_start`, 1-based) in software; frames and the
  `getdata` sequence array follow the cropped size. The driver does not send `roi` to the camera, so there is no
  readout speedup, and an `roi` outside the sensor throws an `ArgumentError` before anything is copied. `getdata` in
  `SEQUENCE` mode looped to an undefined `sequence_frames`; it now loops to `sequence_length`.
- Dev scripts that showed a frame without `permutedims` on a `yreversed` axis (`dcam4_camera/capture_single_frame.jl`,
  `thorcam_csc/capture_single_frame.jl`, `dev/laser_tracking.jl`) follow the display rule; the DCAM4 one also took
  `dcambuf_getlastframe`'s frame as an `(err, data)` pair.

Answers to the camera and laser items in 0.2.6's "Known issues" are marked "Answers". The camera entries are for
`DCAM4Camera`.

- `getlastframe` is safe to run in a thread while another task calls `abort`, `live`, `sequence`, `capture` or
  `shutdown`. Each frame wait is registered with the camera; a stop, a start or `shutdown` first aborts the waits in
  progress and waits for them to end, and only then stops the capture, releases the buffer or closes the device, so
  no wait is inside the library, and no wait handle is open, when they go. A `getlastframe` whose capture was stopped
  or replaced returns `nothing`, reads no frame and leaves `last_error` as it was (one warning per session). Starts
  stay whole: a start drains first and then holds the camera's lock to its end, so two starts on different tasks
  cannot leave the camera's mode and the SDK's disagreeing. (Answers: "Stop any threaded `getlastframe` loop before calling `abort`, `live`,
  `sequence` or `capture` from another task".)
- `capture` no longer stops a live view or sequence that another task started while it waited for its frame: it reads
  its frame and cleans up only while its capture is still the current one, and otherwise returns `nothing` after one
  warning, as `getdata` does. A stale cleanup (a `getdata` or `capture` whose capture was replaced) aborts nobody's
  wait and stops nothing. `getdata` in LIVE mode likewise reads only while its capture is current, and a `getdata`
  poll resolves its readout and records its timeout only while its capture is current, so it never calls the camera
  after `shutdown` or overwrites a newer capture's `last_error`. A loop of `capture` calls cannot keep a stop from
  finishing: `capture` waits for a stop in progress before it starts.
- A stop that failed (`stop_and_release!`, and so `abort`) no longer moves the capture on to a new owner: the capture
  may still be running, and the `sequence` task or `getdata` that owned it keeps owning it, so a sequence that ends later
  still clears `is_running`. A stop that worked, or that found nothing running, does as before. The waits in progress
  are aborted either way. A `capture` whose wait that stop aborted does not own the capture: if the stop failed,
  `last_error` says so and the capture stays as a leftover that the next `capture`, start or `abort` stops and
  releases, as after any failed capture.
- Two `DCAM4Camera`s in one process: shutting one down no longer uninitializes the DCAM API under the other. The API
  is initialized by the first camera and uninitialized by the last `shutdown`, and never before the device close has
  returned; a constructor that fails gives back only its own hold; `showdevicelist` borrows a hold rather than
  initializing and uninitializing around a camera that is open, and returns what it did before (the `dcamapi_uninit` code, or `DCAMERR_SUCCESS` while
  another camera holds the API). A camera built positionally (not public) adopts a hold without initializing, so its
  `shutdown` uninitializes when it is the last, as before.
- `DCAM4Camera` `shutdown` is one coordinated step: it aborts and joins any frame wait (no `abort` first is needed,
  which answers 0.2.6's "stop any threaded `getlastframe` loop" advice for `shutdown`), stops and releases any capture,
  makes any `sequence` task and `getdata` in progress stale, closes the device, and then gives back the camera's hold on
  the API. A second `shutdown`, at once or later, waits for the first and touches nothing; one interrupted before it
  finishes is resumed by the next `shutdown`, or by the concurrent one that was waiting for it: a step that never
  began runs, a finished step is skipped, and the device close or `dcamapi_uninit`, if interrupted mid-call, is logged
  once as of unknown outcome and not repeated, so neither runs twice (an interrupt before the call was entered, in the
  trace wrapper's lock, therefore leaves the device open or the API initialized, with that error logged). After it, `getlastframe` and
  `getdata` return `nothing`, `capture` throws, `live` and `sequence` log an error and return, and none makes a DCAM
  call. It returns what it did before: the code of `dcamapi_uninit` when it uninitialized the API, and `DCAMERR_SUCCESS`
  when another camera keeps the API up.
- The camera's live display (`gui(camera)`, `start_live`) no longer waits for a frame on the thread that draws. The
  blocking `getlastframe` runs on its own thread (`Threads.@spawn`) and hands frames to a task that alone updates the
  display; a `nothing` frame (a timeout) no longer ends the display with an error, and an all-zero frame no longer
  fails to scale. With one Julia thread it behaves as before. Closing the window stops the reader, then the camera.
- The DCAM frame wait lets Julia's garbage collector run on Julia 1.12 and later (`gc_safe`). Before, a collection on
  any other thread stalled for the rest of the wait, seconds at long exposures, which froze whatever else the
  process was doing. Julia 1.11 is unchanged.
- `MCLStage.initialize` reads the stage's position into `targ_x`, `targ_y` and `targ_z`. They stayed at 0.0, so the
  3D stage panel's first X step drove Y and Z to 0, a focus jump on the Z piezo.
- `DCAM4Camera`: one internal lock per camera serializes the starts (`live`, `sequence`, `capture`) with
  `stop_and_release!` and `abort`, and covers `getdata`'s check that its capture is still current, its frame reads
  and its final stop and release, and the `sequence` task's stop. No frame wait and no sleep runs under it. So a
  `getdata` whose capture a newer one replaced, from another task, never reads the newer capture's frames or
  releases its buffer, including a live view started during `getdata`'s cleanup; it logs one warning and returns
  `nothing`, with `last_error` unchanged. (Answers: "A frame read waiting in `getdata` can stop and release a newer
  live view's buffer".)
- `DCAM4Camera` `stop_and_release!` checks the stop and release return codes; on failure it records `last_error`
  and leaves `is_running` as it was, since the capture may still be running. (Answers: "A failed stop or buffer
  release is not recorded".)
- `DCAM4Camera` `sequence` and `live` free their buffer (`stop_and_release!`) when the capture fails to start,
  instead of leaving it until the next start. (Answers: "A sequence or live view that fails to start leaves its
  buffer allocated".)
- `DCAM4Camera` `getdata` in SEQUENCE mode: a failed `dcamcap_transferinfo` sets `last_error` and returns
  `nothing`, instead of reading frames with a success code. (Answers: "If the frame-count query fails, a sequence
  can return frames without checking that all arrived".)
- The two `TCubeLaser` known issues in 0.2.6 (a zero sent after a failed enable counting as landed, and the
  `CALIBRATION.md` example's `light_off` not running) were already fixed in the 0.2.6 code, as its Fixed list
  says; the "Known issues" list was not updated.
- `PIStage.initialize` reads the position after the reference move, the travel range and the velocity, and starts
  `real_x`/`real_y` and the targets `targ_x`/`targ_y` there, so the stage panel's first X step no longer moves Y to
  the 12.5 default. A failed position read fails `initialize` like the other checked steps (the connection is closed
  and it throws). (`MCLStage` had the same gap, fixed above; `MCS2Stage` reads its position at `initialize`.)
- `DCAM4Camera` property setters and getters (`setvalue`, `settriggermode!`, `setexposuretime!`, `setroi!`,
  `readout_time`, `showproperties`, `extract_properties`, `gui_param`) make no library call after `shutdown`, where they
  passed the nulled handle. Each runs its check and its library calls (`gui_param`: its reads, not building the panel) under the camera's acquisition lock, so a
  concurrent `shutdown` waits for it. They log an error and set `last_error` to `DCAMERR_INVALIDHANDLE`, as `live` and `sequence` do; the setters return
  `(DCAMERR_INVALIDHANDLE, value)` (`setroi!`, `showproperties` and `gui_param` return `nothing`),
  `extract_properties` returns an empty `Dict`, and `readout_time` returns `READOUT_FALLBACK_S` without caching it.
- `Meadowlark.initializesdk` passes `Create_SDK`'s last argument, `char* static_regional_lut_file`, as a NULL
  `Ptr{Cchar}`. It passed `0::Cuint`, a 4-byte integer where the header declares a pointer: on Windows x64 that
  argument goes on the stack, the SDK read 8 bytes, took 4 bytes of garbage as part of the pointer and the process
  died with no Julia traceback. `constructed_ok` and the four `int` flags now use `Cint`, as the header declares.
  `initializesdk` takes the vendor parameters as keywords (defaults unchanged; `regional_lut` = a file path or
  `nothing`), still prints the board count and the constructor's flag, and now also returns them as
  `(; n_boards_found, constructed_ok)`. Checked without the DLL against the binding's lowered `foreigncall`.
- `Triggerscope4`: the serial read and write timeouts are set before every command. LibSerialPort's timeout is a
  budget that every read spends, and set once at `openport`, the 10 s budget ran out after a few thousand commands:
  then a command failed, the port was reset, and a DAC write was lost. `rwtimeout` is now the limit of one command.
- `Triggerscope4` has a per-scope lock (`scope.lock`, a `ReentrantLock`), held by every command function across its
  write and its reply read, so tasks sharing one scope (two attenuators on different DACs, say) can no longer take
  each other's replies. `setdac`, `progdac`, `progwave`, `setrange` and the DAC output and range setters also read
  or update the cached range and encode the voltage inside that transaction: a range change by another task can no
  longer land between a code's encoding and its write (5 V encoded on 0-5 V, then `RANGE` to 0-10 V, put out 10 V).
  `setrange` and the panel's range setter record the new range only after the `RANGE` command succeeds, so a failed
  command leaves the stored range, and the encoding of later voltages, matching the board. The positional constructor
  without the lock still works.
- `volttooutput` (and so `setdac`, `progdac`, `progwave` and the DAC output setter) throws an `ArgumentError` for a
  voltage that is not finite or whose rounded code falls outside 0-65535, before anything is sent; such a code used
  to be sent. Every voltage that gave a valid code before gives the same code (a value a hair past an end still
  rounds to the end code). New exported `dac_range_volts(range)` gives a range's span. A failed serial command's
  error names the port and the cause.
- `progttl` no longer throws a `MethodError` after sending its command: it wrote the value into `ttloutputs` (the TTL
  channel count); it now stores it in `ttlvalues`, after the reply.
- `PIStage`'s `initialize` passed the whole enumeration buffer, a `Vector{UInt8}`, to `PI_ConnectUSB`, so with more than one
  controller enumerated the library received all their descriptions as one string. With one controller it now passes
  that description as a `String`, without a line break that may have followed it in the buffer. With more than one it
  throws, naming the controllers found, and connects to none: `initialize` runs a reference move, and a `PIStage` has
  no way to say which controller is its own. Not tried on a controller.
- `gui` of `SimStage1d`, `SimStage2d` and `SimStage3d` no longer throws: the stage panel read a `stagelabel` field
  they do not have. It now titles its window with `StageInterface.panel_title(stage)`, a new public function that
  returns `stagelabel` unless the stage type has its own method; the simulated stages' method returns `label`.
- `gui` of a `ThorCamCSCCamera` no longer throws on its `Vector{UInt8}` `unique_id`: the panel shows it as text up to
  the first NUL, as `export_state` reports it.
- `ThorCamCSCCamera`: `shutdown`, and so `abort`, clears `is_running` before it closes the camera. It stayed 1, so
  after Abort on the panel a live window went on asking the closed camera for frames.
- `genblazed!` with its default `blaze_end = -1` no longer throws `UndefVarError`: a negative `blaze_end`, or one
  past the axis length (which threw the same way), covers the whole axis to its end.
- `SimCamera`: the timer of an aborted sequence, or of one replaced by `live` or a later `sequence`, no longer clears
  `is_running` of the later acquisition, for calls made from one thread (`SimCamera` takes no lock). `SimCamera` has
  a new field, `capture_generation` (the name `DCAM4Camera` uses for the same count), set by the constructor; the
  12-argument positional constructor still works.
- `TCubeLaser(; max_setpoint)` throws for a value outside `(0, 32767]`, the controller's range. In power mode a larger one
  was taken: with 65534 the controller was asked for twice the power, and `initialize` set the current clamp at up to twice
  `max_current`, while the driver's read-backs agreed with the request (seen on the simulated controller). The word for a power no longer depends on
  `max_setpoint`, which scales currents. With the default nothing changes.
- `MCS2Stage`: `move(stage, x, y)` on a three-axis stage sends nothing to z. It sent z back to where it had been read last,
  which undid a z move that was still under way.
- `ThorcamDCXCamera`: `getdata` names the frames that the SDK did not copy, in an error line of the log and in the new field
  `missing_frames`. They are black in the stack, as before, where nothing said so. When no frame was copied it throws. The
  buffers are freed either way.

### Changed

- **Breaking:** the `LCC1620` attenuator throws when it does not send a command. `setdrivevoltage` and
  `settransmission` logged a message and returned, so a caller went on as if the light were at the power it had asked
  for. With the Triggerscope's port closed, or for `settransmission` with no calibration set, they now throw an
  `ErrorException`; for a voltage or a transmission outside its range (`NaN` included) an `ArgumentError`. Nothing is
  sent, and `getdrivevoltage` gives what it gave before. Code that sets a voltage or a transmission with the port closed,
  or a transmission before `set_calibration!`, now stops there: call `initialize` or `set_calibration!` first.
  Clean-up code has to allow for the throw. Switch the light source off first, then darken the attenuators: a clean-up
  that darkens first and stops there leaves the source on. Darken each attenuator in its own `try`: with several in one,
  the first that throws leaves the others as they are.
- **Breaking:** after a command that failed on the way (a serial error, a lost reply, a Ctrl-C), `getdrivevoltage` and
  `gettransmission` of an `LCC1620` give `NaN` until the next command. They gave the voltage before it, though the new one
  may have reached the board.
- A voltage sent to an `LCC1620` that was not initialized goes out as before, in the code of the range that the
  Triggerscope object has on record, but is recorded as `NaN`: the board may be on another range, and the record gave the
  voltage that was asked for. `shutdown` does the same. A command to go dark is not refused while the port is open.
  `[limitation]` By the source of some versions of the Triggerscope's firmware, the range command that `initialize` sends
  sets the board's other outputs to their lowest voltage, which opens the other attenuators while their records stay as
  they were. Not checked on a board, and not new: initialize every attenuator with the light source off, before any of them
  is used.
- **Breaking:** `set_calibration!` of an `LCC1620` throws an `ArgumentError` (`DimensionMismatch` for vectors of two
  lengths) for a table it cannot use, which it logged while keeping the old one. A table with a `NaN` is now one of them:
  some were taken, and every transmission then sent the same voltage. So is a table whose transmissions are all equal (a
  photodiode that read nothing): it was taken, and a request for a transmission of 0 could open the attenuator fully.
  `LCC1620(; dac_channel)` throws for a channel the
  Triggerscope does not have.
- The attenuator panel shows the reason a voltage was not sent and says when the voltage is not known, sends a voltage
  typed again after a failure, and takes only a number within the range (it sent the nearest end, and 0 V for `NaN`). A
  double click on its slider stays where it was made; it went back to the voltage the panel was opened at, so one on the
  dark end could open the attenuator fully. `shutdown` of an `LCC1620` with the port
  already closed still returns without sending. All of this was tested on a fake serial port; none has run on a device.
- The three lights on NI-DAQ lines (`CrystaLaser`, `VortranLaser`, `DaqTrLight`) are one module, `DaqLightControl`
  (`src/hardware_implementations/daq_lights/`), with the operations they share, which were internal to `NIDAQcard`
  and are no longer reachable there. No call of a light behaves differently. `CrystaLaserControl`,
  `VortranLaserControl` and `TransmissionDaqControl` are now other names for it, so `using` them and calls qualified
  with them still find their light. Two things differ. `using` any one of the three names now brings in all three lights
  and their panel names, so code that also brings in, say, another module's `VortranLaser` gets `UndefVarError` for that
  name; import the one name wanted instead (`using MicroscopeControl: CrystaLaser`). And the names of the whole package
  that could be reached through the old `VortranLaserControl`, such as `VortranLaserControl.SimLight`, are gone from it;
  take them from `MicroscopeControl`. `parentmodule(CrystaLaser)`, and the module in a type's printed name where Julia
  prints one, is `DaqLightControl`.
- `MCLStage`: `singleread`, `singlewrite` and `getcalibration` throw `ArgumentError` for an axis outside 1 to 3.
  They logged an error and returned `false`.
- **Breaking:** `createtask(::NIdaq, ...)` returns an `NIDAQmx.DAQTask` (`NIDAQmx.AITask`, `AOTask`, `DITask` or
  `DOTask`) instead of a `DAQmx.Task`, and `NIdaq`'s methods dispatch on those types.
- **Breaking:** `NIdaq` failures throw `NIDAQmx.DAQmxError` instead of `DAQmx.DAQmxError`; its message is NI's
  extended error information for the call.
- **Breaking:** the NI-DAQmx names an instrument used from DAQmx.jl are `MicroscopeControl.NIDAQmx`'s; the task type is
  `DAQTask`, not `Task`, and the channel descriptors' supertype is `DAQChannel`, not `AbstractChannel`. See the top
  of this section for the repin.
- **Breaking:** `NIdaq` `readvoltage` on a single-line digital input task returns 0 or 1, not the port word (see Fixed).
- The simulated stages (`SimStage1d`, `SimStage2d`, `SimStage3d`) log their per-call status lines through `@debug` instead of
  printing them to stdout, so by default calling a simulated stage writes nothing to stdout or stderr. Debug logging
  shows them (through the logger, on stderr), for example with `JULIA_DEBUG=MicroscopeControl`. Other output is
  unchanged: `save_h5` still prints a line on success, and the camera control panel prints the camera type. Checked on
  simulated devices.
- Compat entries for the dependencies that had none: `TOML = "1"` (#86; TOML is 1.0.3 on Julia 1.13), `LibSerialPort = "0.5"` (#82) and
  `SHA = "0.7, 1"` (#77; SHA is a standard library, 0.7.0 on Julia 1.11 and 1.0.0 on 1.13, so a
  bound of `"0.7"` alone was ignored with a warning on 1.13).
- CI: `actions/checkout` v7 (#79) and `codecov/codecov-action` v7 (#78). Not shipped; no effect on
  the package.
- `DCAM4Camera` `getlastframe` returns `nothing` at once, with one warning per session, while a stop is under way or
  after `shutdown`, where it used to wait out its timeout. With no live view running it still waits and reads, as before.
- `save_h5` and `save_attributes_and_data` write `dimension_order = "y,x"` (two dimensions) or `"y,x,frame"` (more) on
  a dataset, where they wrote `"HW"` and `"HWN"` from 2026-01-29, and add
  `dimension_order_convention = "column-major (Julia/MATLAB); C-order tools list it reversed"`. `dimension_labels` and
  `memory_layout` are kept and the array is written unpermuted, as before, so only the attribute value changes. This
  package has no reader of `dimension_order`; a reader elsewhere should keep accepting `"HW"` and `"HWN"` as the same
  layout.
- Claude Code skills (`install_skills()`): every statement is rechecked against this version and corrected where it
  had gone stale since v0.2.0. Each `[guarantee]` and `[limitation]` names the version it was checked at, or
  `suite: GROUP` for a group of `test/skill_examples.jl`, which runs the skills' marked examples on the simulated
  devices and asserts the results the skills state; `test/skills.jl` runs it in its own Julia process and checks every
  label. Among the corrections:
  - `mc-acquire`: `getdata` on a `DCAM4Camera` in live mode returns the newest frame and leaves the live view running
    (since 0.2.6); it no longer ends the live view. No one way reads a finished sequence on every driver: one table
    says, per camera driver, what `sequence` returns, what `getdata` waits for and what `abort` does, and per-driver
    `read_sequence`, `stop_camera!` and `camera_ok` functions cover the simulated and Hamamatsu cameras; the DCx
    and CSC cameras have none, for reasons stated there. Every function in the examples that calls a camera does so
    through `with_camera`, which refuses a camera marked unknown and marks it after any throw or a failed
    postcondition, and has no switch to turn the refusal off; the suite checks that rule on the examples' code, with
    two exceptions confined by name: `with_stop`, which lets a stop through on a marked camera, accepted only in
    `stop_camera!`, and the `getlastframe` in `read_frames!`, the reader loop `start_reader!` launches; and only the
    functions that own them refer to the failure mark and the live view's reservation. A live view reserves its
    camera, in a set apart from the failure mark, before `live`, and ends the reservation only on its own confirmed
    stop, so a Ctrl-C at any instant leaves the camera unstarted, reserved, marked or confirmed stopped; a failure
    marks the camera unknown, which nothing removes, so it outlasts the live view, and what marks a camera and what
    does not (a reader's interrupt, a DCAM4 frame read reported failed) is listed once, beside the two sets; each set
    is defined once, so evaluating the examples again keeps every mark and reservation; and a stop whose wait for the
    reader is interrupted while the reader still runs leaves the reader and the camera alone, reserved. A throw from
    a light's level setter, `light_on` or `light_off` does not mean the light is off.
  - `mc-system-design`: the install recipe pins `DAQmx.jl` to a commit (it has no tags) and MicroscopeControl to the
    tag in the skills' `Installed from` line (for a `-DEV` install, the commit the instrument was tested with,
    from its Manifest or its checkout). The example system moves a device whose `initialize` or `shutdown` threw to
    a `stuck` list, retries it at the next shutdown, and refuses `initialize` until it has shut down, or while a
    device claimed at construction has been closed; it acquires through `with_camera`, so a failed acquisition or a
    camera not known stopped afterwards takes the camera out of service; its settings type is built by keyword.

### Removed

- `DAQmx` (DAQmx.jl) is no longer a dependency, so MicroscopeControl has no unregistered dependency and installs
  with a single `Pkg.add`. The README's and the `mc-system-design` skill's recipe for adding it by hand are gone.
- `ImageView` is no longer a dependency. No source file loaded it, and its `__init__` needs a display, so a
  downstream package's checks that load every dependency needed `xvfb` for it.

### Documentation

- An NI-DAQmx page documents `MicroscopeControl.NIDAQmx`'s Julia layer and how to call its raw wrappers; the module
  docstring lists what the suite tests and what it does not.
- The documentation site has one API page per device class (cameras, stages, light sources, DAQ and FPGA boards,
  attenuators, spatial light modulators, Triggerscope), each with the interface, the simulated device and every
  driver, then the driver internals. Every docstring in the package is on a page: after building, `docs/make.jl`
  compares the docstrings the built pages contain with every docstring of every submodule and fails before
  deploying if one is missing, since Documenter's own check (now an error, not a warning) can miss one whose name
  is documented in several modules. A
  quick-start page runs on the simulated devices at every docs build.
- Docstrings for every public name that had none: every device type (`SimCamera`, `DCAM4Camera`,
  `ThorCamCSCCamera`, `ThorcamDCXCamera`, `MCLStage`, `SimStage1d`/`2d`/`3d`, `Triggerscope4`, `MLSLM`, `XEM`,
  `XEM_dac`), the driver modules, the SLM and Triggerscope interfaces, `start_live`, `start_sequence`, and the
  exported driver functions. Each device type's docstring states where the device is opened (constructor,
  `initialize`, or the driver's own SDK call), the units of its fields where the code gives them, and its
  limitations.
- The TCube laser's `CALIBRATION.md` keeps the calibration procedure and the controller behavior the driver relies on;
  one laser's calibration figures and dated readings are out of it, and of the docstrings and comments. A calibration
  is kept with its instrument, and the numbers in the examples are made up. No code that is loaded changes.
- README: pins `v0.2.6`, lists every supported device, and has a short example. `CLAUDE.md`: `setpower` on a
  `DiodeLaser` is deprecated: in `ConstantCurrent` mode it forwards to `setcurrent!` after a deprecation warning
  (and throws under `--depwarn=error`); it throws in `ConstantPhotocurrent` mode.

### Known issues

- Camera (`DCAM4Camera`):
  - One hang inside a camera library call, on several cores after GPU code had loaded (0.2.6's summary), and the
    NOTREADY, TIMEOUT and NOTSTABLE errors the rig logs during GUI use, are not fixed here. `DCAM4.dcam_trace!` records
    the library calls to find them.
- `DCAM4Camera`: a property call (`setvalue`, `setexposuretime!`, `setroi!`, `readout_time`, `showproperties`,
  `extract_properties`, and the read in `gui_param`) holds the acquisition lock, so a slow or hung camera property call
  delays a frame read, a stop and `shutdown` until it returns. The guard fixes the handle's lifetime, not stop latency.
- `ThorCamCSCCamera` copies `camera_format.x_pixels * camera_format.y_pixels` pixels from the SDK's buffer on every
  frame, and does not check that against the SDK. `camera_format` must state the sensor the camera delivers (the default,
  1440 x 1080, is the full sensor); a larger value reads past the SDK's buffer, and a smaller one returns a sheared
  image. The fix is to ask the SDK for the image size (`tl_camera_get_image_width` and `_height`), which needs the
  Thorlabs camera SDK header; none is archived yet.
- Found while documenting, not fixed (each docstring says so):
  - `SimCamera`'s `capture` returns no frame, where every hardware driver returns one.
  - `SimStage3d`'s and `SimStage2d`'s `getposition` return only the last axis, not the tuple the `Stage` interface
    describes.
  - The SLM interface's `displayimage`, `displayzernike` and `displayblaze` do not work on any SLM: one assigns to
    the abstract type, two call functions that are not defined, and `MLSLM`'s own methods are in a file the package
    does not include.
  - `ThorCamCSCCamera` has no `initialize` method, so the generic one throws; its `abort` calls `shutdown`, so an
    aborted camera (including one whose live window was closed) must be constructed again; and after a failed open
    `camera_handle` is not reliably `C_NULL`.
  - `ThorcamDCXCamera`'s `getdata` does not wait for a sequence, so a stack read too early has frames that were never
    exposed.
  - Triggerscope sequence programming: `progarray` cannot complete.

## [0.2.6] - 2026-10-01

A non-breaking release in three parts. Only the DCAM4 part has run on hardware so
far (below); the rig checks still owed are listed in #73 (the C-867 startup check),
#74 and #75.

- **PI stage (#73).** `PIStage.initialize` checks the travel-range, velocity and
  motion-stop returns, bounds its wait for motion to stop, and reclaims its own
  earlier connection. The stage, Triggerscope and objective-positioner panels log a
  failed `initialize` instead of throwing.
- **TCube laser safety (#74).** Fixes from the 642 nm rig's controller facts. Fresh
  reads send their request twice, because the TLD001 answers one request behind.
  `check_lock` refuses in both directions. A refusal found while the diode is lit
  zeroes and disables it first. Power mode gains an optional calibration reference,
  which every power-mode rig should record. Several calls take longer (see Changed).
- **DCAM4 capture (#75).** Every frame wait is bounded and armed before the capture
  starts, and every exit cleans up. On the quickbeam rig, full-frame captures that had
  always hung passed 26 of 26 (12.5, 100 and 250 ms) on a v0.2.4-based trial with this
  camera code. One hang remains: after the rig's GPU code had loaded, a full-frame
  capture hung inside a camera library call, on several cores, until the process was
  ended. It is not fixed here and is tracked for 0.2.7. The NOTREADY, TIMEOUT and
  NOTSTABLE errors the rig logs during GUI use are not fixed here either. The
  forced-timeout and sequence checks are still owed. `capture` now refuses while a
  live view or sequence runs.

### Fixed

- `PIStage`: `shutdown` could close another object's connection. `id` defaulted to `0`, a valid GCS id, and was never reset; it now defaults to `-1` and `shutdown` resets it.
- `PIStage.initialize` reported the stage connected before it was: `connectionstatus` was set before the connect, and a failed close after a failed reference left it `true`, so a retry answered "already initialized". It is now set only after the whole sequence succeeds, and every step after the connect is inside the cleanup.
- `PIStage.initialize` ignored a FALSE from reading the travel range (`PI_qTMN`/`PI_qTMX`) or setting the velocity, and came up connected with an unset range. Each is now checked; a failure closes the connection and throws. A failed range query no longer writes an uninitialized buffer into `range_x`/`range_y`.
- `PIStage.initialize`'s wait for motion to stop after the reference move had no deadline and ignored `PI_IsMoving`'s return, so a failed query could spin forever. It now polls every 0.1 s, throws on a failed query, and gives up after `REFERENCE_TIMEOUT_S`.
- A `PIStage.initialize` retried after a failed close reported the controller held by another process. The stage now closes its own earlier connection first, and does not reconnect if that close fails too.
- The stage, Triggerscope and objective-positioner panels log a failed `initialize` instead of throwing out of the callback, through one helper, and a stage panel reads no position after an `initialize` that did not connect.
- `TCubeLaser`: every fresh read of the controller (the status word, the current limit, the
  potentiometer position, the W/A read-back, `initialize`'s limit read and `tcube_get_current`)
  now sends its request twice before reading. The 642 nm rig's TLD001 answers one request behind
  (2026-09-29), so a single request could let `light_on`'s current-limit gate pass a
  potentiometer raised since the previous read, and the enable then ran above `max_current`
  until the setpoint landed.
- `TCubeLaser` power mode: `check_lock` makes its own readings and status requests and refuses
  in both directions. Besides a photocurrent above `lock_ratio` times the request, it refuses when
  the controller reports its current limit reached (status bit `0x400`) or the photocurrent is
  below the request divided by `lock_ratio`; the output is then zeroed and disabled, as for a
  suspected lock. It used to read the polled cache and test only the high side, so a loop driven
  to the clamp -- by a request the clamp cannot reach, or by a photodiode giving fewer counts per
  mW than at calibration -- went unnoticed.
- `PhotodiodeLoop` refuses a `lock_check_s` below 0.1 s (`LOCK_CHECK_MIN_S`): 0 was accepted and
  disabled the lock check. A construction passing a smaller value now throws.
- `TCubeLaser`: `measured_current` (and so `loop_status`) accepts the raw reading -32768, which
  the Kinesis header defines as -220 mA, instead of throwing.
- `TCubeLaser`: any failure during the calibration-reference re-check (a mismatch, a mode refusal or a
  command error) latches until the next `initialize`, and the diode is not re-lit on every retried `light_on`.
- `TCubeLaser`: a safety check that refuses while the output may be on (the stored-limit
  check, and in power mode also a mode, TIA-range or clamp change, or an over-range photodiode) now zeroes and disables
  the output before it throws, instead of leaving the diode lit in the fault.
- `TCubeLaser` open-loop `initialize` confirms open loop with a fresh status read after
  `LD_SetOpenLoopMode`, and refuses if the controller stays in closed loop.
- `TCubeLaser` power mode: `check_lock` also runs the current-limit test (`0x400`) at a zero request.
- `TCubeLaser` power mode: `setoutputpower!` decides on fresh status and photocurrent reads, and
  `light_on` and `setoutputpower!` refuse a photodiode range that no longer matches `tia_range`.
- `TCubeLaser`: the header's potentiometer floor, 17.25 mA, no longer gates anything. Open-loop
  `initialize` lowers the potentiometer for any `max_current` below the controller's limit, and
  power-mode construction no longer refuses a `max_current` under 17.25 mA; the limit the
  controller reports decides (the 642 nm rig's unit reads 16.74 mA at the lowest position).
- `DCAM4Camera` `capture` could hang, or leave the camera unusable after a missed frame. One hang inside a camera
  library call remains (see the summary). Its frame wait is now bounded by 2 x (exposure + readout) + 1 s, with the
  readout read from the camera (`DCAM_IDPROP_TIMING_READOUTTIME`); the wait is armed before the capture starts; the
  wait's parameter struct carries its size (it was sent as 0); and every exit stops the capture, releases the
  buffer and closes the wait. A timeout or failed wait logs, sets `last_error` and throws a clear error (it threw a
  MethodError before). Reported from the quickbeam rig: full frame at 12.5 ms and at 100 ms, including the first
  capture in a fresh session.
- `DCAM4Camera` `getlastframe`: a timeout or failed wait no longer throws a MethodError. It logs, sets `last_error`
  and returns `nothing`, as the code intended. Its wait is bounded the same way, with the readout time read once per
  `live`, `sequence` or `capture` and cached. A frame that cannot be copied, here or in `capture`, sets `last_error`.
- `DCAM4Camera` `getdata` in SEQUENCE mode polls the capture status against a deadline of
  2 x N x (exposure + readout) + 1 s instead of waiting for the end-of-cycle event. A sequence that has already
  ended cannot be missed, a full-frame sequence of short exposures no longer times out, and an interrupt can land
  while it waits. A frame that cannot be read returns `nothing` with `last_error` set (it threw a MethodError).
  Every exit stops the capture and releases the buffer. A sequence that transferred fewer frames than requested (or
  never ran) returns `nothing` with `last_error` set to `DCAMERR_LOSTFRAME`. In LIVE mode `getdata` returns the
  newest frame at once and leaves the live view running; it used to clear `is_running` while the view ran on.
- `DCAM4Camera` `sequence`: the task that marks the sequence finished gives up at the same deadline and stops a
  capture stuck running, so `is_running` can no longer stay true forever. It acts only while its sequence is
  current, so it never stops or marks finished a newer live view or sequence, and a failed status read is retried
  until the deadline.
- `DCAM4Camera`: clearing a leftover capture handles every state (a capture in the ERROR state was neither stopped
  nor released), and `abort` now does exactly that.
- `TCubeLaser` power mode: a failed setpoint zero (in `light_off`, or in a failure cleanup) is no longer only
  logged. It is flagged in the laser's state (`PhotodiodeLoop.zero_failed`, cleared only by a zero that lands,
  one sent while the output is recorded on, since the controller ignores a zero sent with the output off, and by
  `initialize`), and the next `light_on` warns that the controller's stored setpoint may be stale and
  that the first moments after the enable may run toward it, bounded by the programmed clamp.
- `TCubeLaser` power mode: `setoutputpower!` with the output on warns when the photodiode scale is unchecked (the
  calibration re-check was refused or has not run, as after a front-panel switch-on): the delivered power may
  differ from the request, by twice at half the photodiode gain. Recalibrate or call `light_on`; after a refused
  re-check, which `light_on` keeps refusing until `initialize`, it says to re-initialize after fixing the setup or
  recalibrating.
- `TCubeLaser` power mode: whatever the calibration-reference re-check throws in `light_on` (the latched refusal,
  a reference above the current ceiling, a command failure or a mismatch), the output is switched off first when
  it may be lit, as for a `require_clamp` refusal, and the error is rethrown. The log says whether the switch-off
  worked; the refusal message no longer claims a switch-off that was not made.
- `CALIBRATION.md`: the calibration reference (step 3b) is recorded inside step 3, with the laser still on, and
  its code block ends with `light_off(laser); shutdown(laser)`, so running the blocks in order leaves the diode off.

### Changed

- `PIStage.initialize` waits for `PI_IsControllerReady` after the reference move, before polling `PI_qFRF`, as PI's samples do. Not yet run on hardware; needs a rig check on the C-867.
- `TCubeLaser` timings, against 0.2.5, at the default `lock_check_s` (0.2 s) and `REQUEST_WAIT_S`
  (0.1 s; a fresh read now sends its request twice, 0.2 s, where it was 0.1 s):
  - a power-mode `light_on` takes about 0.6 s longer (`require_clamp` two fresh reads, +0.2 s; `check_lock`
    adds its photocurrent and status reads, +0.4 s);
  - a power-mode `setoutputpower!` with the output on takes about 0.8 s longer for a request above zero
    and about 0.6 s for a zero request (`require_clamp` +0.2 s, the fresh photocurrent read +0.2 s,
    `check_lock` +0.4 s, or +0.2 s at zero); with the output off, about 0.2 s longer;
  - an open-loop `light_on` takes about 0.1 s longer (one fresh limit read), and a `setcurrent!` with
    the output off about 0.1 s longer (one fresh status read);
  - `initialize` takes about 0.8 s longer in power mode (eight fresh reads: status 2, potentiometer 2, limit 3,
    W/A 1, for one potentiometer setting; each further setting adds 0.2 s) and about 0.3 s in open loop
    (one limit read, more if the potentiometer is lowered, plus 0.2 s for the open-loop confirm);
  - the first power-mode `light_on` after `initialize` also runs the calibration-reference re-check:
    `REFERENCE_DWELL_S` (0.1 s), three fresh reads (0.6 s) and the setpoint confirm, about 0.7 s plus the confirm.
- `DCAM4Camera` `capture` refuses (throws "Stop the live view or sequence first") while a live view or sequence is
  running (`is_running`), instead of failing at the buffer allocation and returning `nothing`. It never releases a
  buffer another task may be waiting on. A leftover from an earlier call (a failed capture, or a sequence that
  ended and was never read) is stopped and released first.

### Added

- Fake-GCS2 tests for `PIStage` (`test/pi_stage_fake_sdk.jl`, `test/pi_stage.jl`): `initialize`'s ordering and cleanup and `shutdown`'s id handling, the range, velocity and motion-stop checks, the reclaim after a failed close, and the GUI guard, with no hardware.
- A calibration reference for power mode: `ref_current_mA`, `ref_photocurrent_A` and `ref_ratio`
  (default 1.5) on `PhotodiodeLoop`, `TCubeLaser` and `SimDiodeLaser` (which stores them and does
  not check). With a reference, the first power-mode `light_on` after each `initialize` runs the
  diode in open loop at `ref_current_mA` for `REFERENCE_DWELL_S` (0.1 s) before reading the photodiode,
  and refuses unless the photocurrent is within a factor `ref_ratio` of `ref_photocurrent_A`; the
  output is off after the check either way, and a mismatch refuses every later `light_on` until the
  next `initialize`. Without one, that `light_on` warns once that the check is skipped. See `CALIBRATION.md`.
  **Every rig that uses power mode should record one** (`ref_current_mA`, `ref_photocurrent_A`),
  with its next W/A measurement; `CALIBRATION.md` step 3b says how.

### Known issues

- Camera (`DCAM4Camera`), planned for 0.2.7:
  - A frame read waiting in `getdata` can stop and release a newer live view's buffer if another task starts one.
  - A failed stop or buffer release is not recorded, and the camera is marked stopped; it recovers at the next start.
  - A sequence or live view that fails to start leaves its buffer allocated until the next start.
  - If the frame-count query fails, a sequence can return frames without checking that all arrived.
  - Stop any threaded `getlastframe` loop before calling `abort`, `live`, `sequence` or `capture` from another task: a
    buffer released during its frame wait can crash the process.
- Laser (`TCubeLaser`):
  - In power mode, a zero sent right after a failed enable counts as landed, so the next `light_on` may not warn
    about a stale stored setpoint. The first moments after that enable are still bounded by the programmed clamp.
  - In `CALIBRATION.md`, if reading the reference throws, the example's `light_off` and `shutdown` do not run:
    switch the laser off by hand after any error there.

## [0.2.5] - 2026-09-29

A non-breaking release. It brings the TCube laser's closed-loop (power) mode and
the `DiodeLaser` interface (#66), the PI N-472 and PI stage fixes (#67, #64), and
the Kinesis boolean binding split (#70). Every 0.2.4 line keeps its meaning,
with one deliberate exception. An open-loop rig whose stored current limit is
above `max_current` is now refused at `light_on`: that includes a `max_current`
below about 17.25 mA, and a limit that could not be lowered (see below). An
open-loop TCube rig also sees new controller calls, listed under Changed, and
none of them has yet run on hardware.

**UPGRADE WARNING, as for 0.2.4.** Before repinning a rig to 0.2.5:
- check every `setpower`/`setcurrent!` value that precedes a `light_on`;
- set `max_current` to the diode's rating;
- set the current limit stored in the controller (with its front-panel encoder
  or by software) at or below that rating;
- run a hardware check of the new sequence.

**Deliberate safety change a rig may notice: `light_on` on an open-loop
`TCubeLaser` now REFUSES while the current limit stored in the controller (set
with its front-panel encoder or by software) is above `max_current`.** It reads
that limit fresh before every enable (Codex C1 and C4, from the post-merge review
of 0.2.4). Between an enable and the setpoint that follows it, the diode runs on
the controller's stored setpoint. The controller ignores setpoints while its
output is off, so software cannot clear that setpoint in advance, and the stored
limit is the only bound on that interval. `initialize` lowers the stored limit to
`max_current` when it can. When it cannot (a `max_current` below about 17.25 mA,
or a failed lowering), it warns, and `light_on` then refuses until the limit is
lowered. Closed loop already refused above its programmed clamp. Also from that
review:
- a failed enable is rolled back like a failed setpoint, with a zero and then
  the disable (C2);
- `properties.is_on` is recorded as true from the moment the enable is sent, so
  a failure during the setpoint never reports a lit diode as off (C3).
Not yet run on hardware.

**Hardware verification.** Closed loop was run on the 642 nm rig on #66's
original head. The review changes on top of it, the open-loop changes and the PI
changes are exercised only against fake controllers.

### Fixed
- **TCube laser: Kinesis boolean arguments are passed as four bytes.** Every
  Kinesis boolean was bound as a one-byte `Bool`. That is right for return
  values, but the headers declare arguments as a four-byte type, so the
  controller could read three bytes of whatever the register held. Arguments
  (`LD_EnableMaxCurrentAdjust`, `LD_EnableTIAGainAdjust`,
  `LD_EnableLastMsgTimer`) are now a zero-extended `Cuint` (`KBOOL_ARG`), and
  returns stay one byte (`KBOOL_RET`); the vendor facts are in
  `manuals/Thorlabs/TLD001/BINDING.md` (see CLAUDE.md, "Instrument
  documentation archive"). In this release `LD_EnableMaxCurrentAdjust` is
  called by the current-limit programming (#66); the other two are not called.
- **Diode laser panel: the output toggle's label follows the driver, not the
  click.** After a `light_on`/`light_off` that failed, the label and the toggle
  showed the requested state while the diode was in the other; both now show
  `properties.is_on`, and the toggle is put back without re-firing a command.
  Not yet run on hardware (#66).
- **PI stage: `initialize` no longer finishes on an unreferenced stage.** It
  ignored the return of the reference move (`PI_FRF`), so when the controller
  rejected it (GCS error 5, e.g. one axis's servo off) the later move to the
  centre was rejected too and the driver believed the stage was centred while
  the controller read about 0. It now checks `PI_FRF`, then polls `PI_qFRF`
  for up to 60 s until both axes report referenced; either failure throws
  with the `PI_GetError` code and closes the connection first, so a retried
  `initialize` starts clean. `referencemove`'s signature and return are
  unchanged. Reported by the MicroscopeAdapt rig; not yet run on hardware
  (#64).

PI N-472 actuator driver (`PI_N472`): initialize, shutdown and stop. The
lifecycle is covered by fake-GCS2 tests that run on every machine
(`test/pi_n472_fake_sdk.jl`). Hardware: not verified in this repository. The
author reports exercising initialize, `stopmotion` with no motion in
progress, shutdown, re-initialize and a refused second object on a C-885
(SN 124014300), with no motion commanded; stop during motion and the
connect-failure branch were not exercised on hardware.

- **A failed connect was silent and poisoned the object.** `connectionstatus`
  was set before `PI_ConnectUSB` was called and its `-1` return never checked,
  so every later GCS call failed quietly, "Stage initialized" was still logged,
  and a retry was refused as "already initialized". The flag is now set only
  after a successful connect; a failure logs the description and
  `PI_GetInitError()` and leaves the object retryable. The intermittent
  initialize seen on the rig is more likely another process holding the
  controller, made sticky by this bug, than anything in the connect string;
  that is not established, so do not treat it as fixed until the rig says so.
- **`shutdown` never cleared `connectionstatus`**, so re-initializing the same
  object in one session was always refused. It now clears the flag.
- **`shutdown` could close another object's connection.** `id` defaulted to
  `0`, a valid GCS ID, and `shutdown` never reset it, so a second `shutdown` on
  a closed object, or a `shutdown` on one never initialized, closed whichever
  controller then held ID 0. `id` now defaults to `-1` and `shutdown` resets it.
- **`stopmotion` could not reach the controller.** It passed `stage.axes`, a
  `Vector{String}`, where the DLL wants one space-separated `Ptr{Cchar}`
  string; the pointer handed over pointed at string references, not
  characters. It now joins the axes like every other call in the driver.
- **The connect string relied on an implementation detail.** `initialize`
  filtered every `0x00` out of the enumeration buffer and passed the bare
  `Vector{UInt8}`. On current Julia that happens to leave a zero just past the
  shrunk vector, so the DLL did see a terminated string, but by accident of
  `filter`'s implementation, and carrying the enumeration's trailing newline
  (and every further description when several controllers are attached). It
  now passes the first description, whitespace-stripped, as a `String`, which
  Julia always NUL-terminates at a `Ptr{Cchar}` boundary. The buffer grew from
  128 to 1024 bytes to match the C-867 driver.

### Changed (PI N-472)

Behaviour a rig pinned to an earlier tag will see from the PI N-472 driver,
each on its own:

- **`initialize(::N472)` now throws when a setup step fails.** After the
  connect, every step (reference mode, `PI_POS`, servos, travel range,
  velocity) is checked; a failure closes the connection, clears
  `connectionstatus` and `id`, and throws with the step and its GCS error
  code. Before, failures were ignored and "Stage initialized" was logged on a
  half-initialized stage. Enumeration and connect failures still log `@error`
  and return, as `initialize(::PIStage)` does. Not a break under this
  package's versioning rule: it changes behaviour only on a path that was
  already broken.
- **Re-initializing after `shutdown` now re-zeroes the frame.** A second
  `initialize` on the same object was refused and did nothing; it now runs the
  full sequence: reference mode off, `PI_POS` redefining the current position
  as `homepos`, servos on. A script that used shutdown-then-initialize as a
  reconnect now resets its coordinates to wherever the actuator sits.
- **With several C-885s attached, `initialize` connects to the first
  enumerated one.** There is no selection by serial number.
- **`N472()` defaults `id` to `-1`**, not `0`.
- **`setvel(::N472)` returns `FALSE` when `PI_VEL` fails.** It used to return
  only the status of the `PI_qVEL` read-back.

### Changed (release process)
- **`main` is the development branch**, carrying the next version with
  `-DEV`; every pull request goes into it. The `0.3rc1` release-candidate
  branch, which never released, is folded into `main` and retired, and CI's
  version check runs on every pull request again. A release branch is cut only
  for a safety backport (CLAUDE.md "Versioning").

### Laser diodes in two regulation modes (#66)

Laser diodes in two regulation modes, and closed loop (photodiode feedback,
"constant power") for the TCube. Implements the design plan
`dev/output/plan-laser-modes.md` (revision 3, on branch `fix/revert-cppbool`).

**Hardware verification: PARTIAL**, on the 642 nm rig's TLD001 (64849775),
2026-09-28, with a power meter before the fibre; the tables are in
`src/hardware_implementations/tcube_laser/CALIBRATION.md`.

- **Open loop: verified.** 70 / 90 / 110 mA gave 70.0 / 90.0 / 110.0 mA on the
  front display and 1.69 / 20.67 / 39.42 mW.
- **Closed loop: verified from 1 to 70 mW** (2026-09-28/29): 1, 2, 3, 5, 10,
  20, 40 and 70 mW gave 0.56, 1.55, 2.54, 4.52, 9.30, 19.04, 38.74 and
  68.59 mW, so the 224.2 W/A calibration holds. One controller behaviour had
  to be guarded against: **a setpoint jumped from 0 locked the loop** at
  ~21 mW / 90 mA whatever the request, 3 of 3 attempts at 10 mW, while the same
  target reached in steps regulated exactly, as the Kinesis application does.
  Later the same night the jump worked at 10 mW (4 of 4), 40 and 70 mW, so
  the lock is intermittent and its cause unknown. The single write is the
  default (fastest, ~10 ms); an optional ramp of upward closed-loop steps is
  kept in the driver as the verified fallback (`ramp_step_mW = 3.0`,
  `ramp_step_s = 0.01`, keywords of `TCubeLaser`: 40 mW in ~0.2 s, 70 mW in ~0.4 s; ramped runs never
  failed, 10 of 10). The photodiode's UNDER-range flag now warns instead of
  refusing (it was set at 1 mW while the loop regulated correctly).
- **Found on the rig and fixed before release**, none of which the fake SDK
  could have shown: the TLD001 **ignores setpoints sent while its output is
  off** (so the driver sends them right after enabling, and zeroes the setpoint
  before disabling); the setpoint read-back only refreshes while polling runs
  (so polling starts first); the photocurrent reading is signed, with `0x8000`
  meaning over range; a plain potentiometer write is ignored (adjust mode and a
  pause are needed); and the header's potentiometer-to-mA scale is wrong for this
  unit (so the clamp is the controller's own reported limit).

Per decision 0035 this is a **non-breaking** change: `mode` defaults to
`ConstantCurrent()`, so every existing construction line and `setpower` call
keeps meaning what it meant in 0.2.4, and closed loop is additive and opt-in
(`mode = ConstantPhotocurrent()`); the default will not change.
Not verified: the meaning of `LD_EnableMaxCurrentAdjust`'s second flag (always
passed `false`); and how the Kinesis application itself brings the loop up
(the C API offers only `LD_SetLaserSetPoint`; the protocol document could not
be fetched and the application was not traced), so whether a single write
could be made to work is unknown. The ramp's ~0.2 s to 40 mW is almost all
USB round trips (~15 ms per write), so the most a single write could save is
that 0.2 s. Also observed: the controller must be power-cycled when switching
between the Kinesis application and this driver, in either direction, or the
next open fails (error code 2 / "load device failed").

### Deprecated
Each of these still works and keeps its 0.2.4 meaning; each is removed at the
next breaking release.
- `setpower(laser, mA)` on a `ConstantCurrent` `DiodeLaser` forwards to
  `setcurrent!` and warns. The mode is fixed at construction, so a forwarded
  call can never change unit. On a `ConstantPhotocurrent` laser it throws.
- `properties.power` on a `TCubeLaser`: the uncalibrated `legacy_power` figure,
  written by an open-loop `setcurrent!` as 0.2.4's `setpower` wrote it, and
  still exported. Read `drive_current` instead.
- The 2-argument `export_state(::TCubeLaser, x)`, which forwards to the 1-argument
  method.

Recommended new forms (the `mode = ConstantCurrent()` line is optional, it is the
default):

```julia
# 0.2.4 line, still works
laser = TCubeLaser("00000000"; max_current = 150.0)   # your diode's rating
setpower(laser, 80.0)                     # mA, deprecated

# open loop, with the unit in the name
laser = TCubeLaser("00000000"; mode = ConstantCurrent(), max_current = 150.0)   # mode optional; max_current: your diode's rating
setcurrent!(laser, 80.0)                  # mA

# closed loop (calibration: src/hardware_implementations/tcube_laser/CALIBRATION.md)
laser = TCubeLaser("00000000"; mode = ConstantPhotocurrent(),
    wa_calibration = 224.2, tia_range = 1e-3, tec_stabilised = missing,
    threshold_current = 65.0,
    max_current = 150.0,                                                  # mA, your diode's rating
    properties = LightSourceProperties("mW", 0.0, false, 1.0, 70.0))     # 70.0 mW: your diode's rating
setoutputpower!(laser, 20.0)              # mW at the laser output

# either mode, when the unit does not matter: a fraction of the declared range
setlevel!(laser, 0.4)
```

### Added
- **`TCubeLaser` closed-loop loop-lock check and per-laser ramp keywords**
  (#66): `ramp_step_mW` (default `Inf`, one write), `ramp_step_s` (`0.01`),
  `lock_check_s` (`0.2`) and `lock_ratio` (`1.5`) are keywords of the
  `ConstantPhotocurrent` `TCubeLaser` constructor and fields of
  `PhotodiodeLoop`; they replace the `RAMP_STEP_mW` and `RAMP_STEP_S` globals,
  which were never released. After a setpoint the driver now compares the
  measured photocurrent with the request and, above `lock_ratio` times it,
  disables the output and throws "loop lock suspected". The ramp starts from
  what the driver knows the controller holds (0 in `light_on`, the previous
  request in `setoutputpower!`), not from the stale `LD_GetLaserSetPoint`.
  The threshold and wait are not yet run on hardware.
- **`DiodeLaser <: LightSource`**, for lasers on a controller that regulates
  something, and the mode types **`ConstantCurrent`** (the loop holds drive
  current) and **`ConstantPhotocurrent`** (the loop holds the monitor photodiode
  current). There is deliberately no `ConstantPower`: the loop does not hold
  optical power, and without a temperature-stabilised mount the delivered power
  drifts while the photocurrent is held. `regulation_mode(laser)` and
  `supported_modes(T)` report the mode. The voltage-modulated lights
  (`CrystaLaser`, `VortranLaser`, `DaqTrLight`) and `SimLight` are unchanged.
- **`TCubeLaser{M}`**: the driver is parametric in its mode, fixed at
  construction. **Closed loop** (`ConstantPhotocurrent`) takes the photodiode
  calibration as required keywords -- `wa_calibration` (W/A at the laser
  output), `tia_range` (the rear-panel DIP switch, A), `tec_stabilised` (`true`,
  `false` or `missing`) -- held in a new **`PhotodiodeLoop`**, and
  `properties.min_power`/`max_power` become the enforced mW bounds. A range the
  amplifier cannot reach, a TIA range the TLD001 does not have, or a ceiling
  below the potentiometer's lowest clamp is refused at construction.
  `max_current` has no default in closed loop: it is the clamp `initialize`
  programs and the only real protection there, so omitting it throws an
  `ArgumentError`. In open loop it still defaults to `160.0`.
- **Closed-loop `initialize`**, a protected sequence: require the key switch and
  interlock; require the controller's TIA range to match `tia_range` (a moved
  DIP switch is a silent factor-of-ten error otherwise); disable the output (the
  setpoint cannot be zeroed with the output off, so `light_on` sends the real one
  right after enabling); leave the max-current potentiometer at the highest
  position whose controller-reported limit is `<= max_current` -- the only real
  protection in closed loop, since a blocked photodiode drives the current
  straight to it; enter closed loop and verify the status bit; write the W/A
  factor to the controller's display and read it back. It never enables the
  output. `light_on` and `setoutputpower!` refuse until the clamp is verified.
- **`setcurrent!(laser, mA)`** (open loop) and **`setoutputpower!(laser, mW)`**
  (closed loop, mW at the laser output -- not at the sample; the driver holds no
  field describing the optics downstream). Both read their setpoint back and
  record the request only after the controller confirmed it.
  `pd.photocurrent_requested` holds the decoded setpoint the loop was actually
  given. `setoutputpower!` refuses when the amplifier is over range, or under
  range with the output on, or when the controller has left closed loop.
- **`setlevel!(laser, frac)`**: unit-free, `frac` in 0..1 of the declared range,
  linear in the regulated quantity; the same call works in both modes, so code
  written against it survives a mode switch. `frac = 0` is the bottom of the
  range, not off.
- **Readbacks**: `measured_current` (mA), `measured_photocurrent` (A),
  `indicated_output_power` (mW, closed loop; a conversion, not a measurement)
  and `loop_status`, one snapshot of the status word, both readings and the
  decoded flags, including `saturated` (at the current clamp) and
  `below_threshold` (`missing` when the threshold is unknown, never a silent
  pass). `initialize` starts Kinesis polling at 50 ms so these are cache reads.
  New field `threshold_current` (mA, declared by the rig).
- **Panels**: `gui(::DiodeLaser)` opens a current panel (slider in mA over the
  enforced range) or a power panel (slider in mW at the laser output, the range
  and the calibration basis shown). Opening issues no command and no read; the
  readout fills on Read or a Poll toggle that starts off. The textbox accepts
  only in-range values and turns red otherwise; an entry issues one command,
  not two; the display changes only after a command succeeded, and a refusal
  is shown in the panel instead of being thrown inside the event handler.
- **`SimDiodeLaser{M}`**, a simulated twin on the same abstract type, with a
  diode, photodiode and loop model, faults (blocked photodiode, responsivity
  drift, TIA flags, key/interlock) and a log of every command and read. It
  takes the same keywords with the same requirements as `TCubeLaser`, minus the
  serial (`mode` default and closed-loop required keywords included), and its
  default `properties` are labelled `"mA"`, so one construction line serves a rig
  and its twin.
- **`CALIBRATION.md`** in the TCube driver folder: how to choose the TIA range,
  measure the threshold and the W/A factor, build the laser in closed loop and
  verify it, and the 642 nm rig's current calibration (224.2 W/A on the 1 mA
  range, measured before the fibre, with its closed-loop verification table).

### Changed (TCube laser)
- **`TCubeLaser.initialize` starts background polling** (`LD_StartPolling`,
  every `POLL_INTERVAL_MS`); `shutdown` and a failed `initialize` stop it
  (`LD_StopPolling`). Not yet run on hardware; needs the 642 nm rig check.
- **`TCubeLaser.initialize` now zeroes and disables the output** in both modes,
  before the mode command, so it never sends a mode command with the diode lit
  and `properties.is_on` is false afterwards. Not yet run on hardware; needs the
  642 nm rig check.
- **Open loop: `initialize` may lower the controller's max-current
  potentiometer** when its limit is above `max_current`, and never raises it, by
  construction (the search's upper bound is the starting position). Not yet run
  on hardware; needs the 642 nm rig check.
- **Open loop: a `max_current` below the potentiometer's floor** (about
  17.25 mA) warns that the ceiling is enforced in software only and leaves the
  potentiometer alone, as in 0.2.4. If lowering the potentiometer fails (adjust
  mode refused, or even the lowest position above `max_current`), `initialize`
  warns the same way, records the limit the controller then reports, and goes
  on: no configuration that initialized in 0.2.4 fails here. Not yet run on
  hardware; needs the 642 nm rig check.
- **`light_on` and `setcurrent!` wait for the controller's setpoint read-back**
  (up to `SETPOINT_CONFIRM_TIMEOUT_S`, 1 s) and throw if it does not confirm;
  `light_on` then zeroes and disables the output. Not yet run on hardware; needs
  the 642 nm rig check.
- **`setcurrent!` with the output off sends nothing** (0.2.4 sent a setpoint the
  controller ignored); `light_on` applies it after the enable. When the driver
  recorded the output off, "off" is a fresh status read (one request/read round
  trip), since the polled word can lag a `light_off`. Not yet run on
  hardware; needs the 642 nm rig check.
- **`gui(laser)` on an open-loop `TCubeLaser` opens the diode-laser current
  panel** (mA). Not yet run on hardware; needs the 642 nm rig check.
- **Power mode re-checks the controller before emitting**: closed-loop
  `light_on` and `setoutputpower!` read the status word and the current limit
  afresh and refuse if the loop bit is gone or the limit is above `max_current`
  or more than half a pot step above the programmed clamp (a controller power
  cycle can restore the pot). The clamp is recorded only after the whole
  closed-loop `initialize` succeeded. Two more
  request/read round trips per call. Not yet run on hardware.
- `setpower(laser, mA)` on a `DiodeLaser`: on a `ConstantCurrent` laser it
  forwards to `setcurrent!` with a deprecation warning; on a
  `ConstantPhotocurrent` laser it throws, naming `setoutputpower!` and
  `setlevel!`, so that an mA call can never become an mW one.
- `export_state(::TCubeLaser)` ADDS the keys `regulation_mode`, `setpoint_unit`,
  `min_current_mA`, `max_current_mA`, `threshold_current_mA`; closed loop adds
  `power_reference`, `min_output_power_mW`, `max_output_power_mW`,
  `wa_calibration_W_per_A`, `tia_range_A`, `tec_stabilised`,
  `max_current_clamp_mA`, `output_power_requested_mW`,
  `photocurrent_requested_A`. The 0.2.4 keys (`min_current`, `max_current`,
  `power_unit`, `power`, `min_power`, `max_power`) are kept, in both modes.
- `LD_GetLaserDiodeCurrentReading` is bound as signed (`Cshort`): a negative
  reading used to decode to about 440 mA. Kinesis booleans are split by role:
  arguments as zero-extended `Cuint` (`KBOOL_ARG`), returns as one byte
  (`KBOOL_RET`), from `fix/revert-cppbool`.
- The contract test and the API-map generator walk the type hierarchy to its
  leaves: `subtypes` is one level deep and would have dropped `TCubeLaser` the
  moment it moved under `DiodeLaser`. **Downstream code calling
  `subtypes(MicroscopeControl.LightSource)` now sees `DiodeLaser` in place of
  `TCubeLaser` and `SimDiodeLaser`.**

### Removed
- The 2-argument interface stub `light_on(::LightSource, ipower::Float64)`,
  which no driver implemented and which only ever threw; the stub is now
  `light_on(::LightSource)`.

### Deferred
- Renaming `properties.is_on` to `is_on_requested` across all lights: deferred
  to a breaking release. It touches every light driver, which the same plan
  otherwise leaves untouched, and is independent of the laser modes.

## [0.2.4] - 2026-09-29

Safety patch for the TCube laser driver. **v0.2.3 and every earlier tag are
affected.**

**UPGRADE WARNING: this release applies `setpower` values that were never
applied before.** On v0.2.3 and earlier, `setpower(l, x); light_on(l)` never
delivered `x`: the diode ran on the controller's stored setpoint. From 0.2.4
it delivers `x`, so a rig whose `setpower` values were never really used (the
usual order, for example MicroscopeSeqSR's 405 nm laser) will run currents it
has never run, checked only against its ceiling, and `max_current` defaults to
160 mA. `light_on` while the output is already on also re-sends
`drive_current`, undoing a lower value set from Kinesis or the front panel.
Before repinning a rig to 0.2.4:
- check every `setpower` value that precedes a `light_on`;
- set `max_current` to the diode's rating;
- set the controller's current-limit potentiometer at or below that rating;
- run a hardware check of the new sequence.

**Hardware verification: NOT DONE in this repository.** The controller
behaviour below was found on the 642 nm rig (recorded in PR #66); the fix is
exercised against a fake controller that models it
(`test/tcube_output_order.jl`), and those tests fail on v0.2.3.

### Fixed
- **`light_on(::TCubeLaser)` ran the diode at the controller's stored
  setpoint, not the requested current.** The Thorlabs TLD001 ignores
  `LD_SetLaserSetPoint` while its output is disabled and, on the next
  `LD_EnableOutput`, runs on whatever setpoint it had stored. `setpower` sent
  the setpoint whenever it was called and `light_on` only enabled the output,
  so the ordinary `setpower(l, x); light_on(l)` ran at the stale value.
  Observed on the 642 nm rig's TLD001 (serial 64849775) on 2026-09-28; on
  2026-09-29 a script in that order drove the diode for about 13 s at the
  controller's ~160 mA limit, above the diode's absolute maximum. Now
  `light_on` re-checks the requested current against the ceiling, enables,
  and sends the setpoint immediately; if that setpoint fails it disables the
  output again and throws. `light_off` and `shutdown` zero the setpoint
  before disabling, so the controller's stored value is 0 and the next enable
  starts dark.
  - **Rigs pinned to v0.2.3 or earlier:** call `light_on` before `setpower`,
    and `setpower(l, 0.0)` before `light_off`, or move to v0.2.4.
  - `[limitation]` Between the enable and the setpoint that follows it (one
    USB round trip) the controller runs on its stored setpoint: 0 after this
    driver's `light_off` or `shutdown`, but anything up to the controller's
    current limit if other software (the Kinesis GUI, a session that died)
    left it there. In that window the current-limit potentiometer is the only
    hardware bound: 160 mA on the 642 nm rig, above that diode's absolute
    maximum.

### Changed
- **`light_on(::TCubeLaser)` sends `drive_current` every time**, including
  when the output is already on (see the upgrade warning).
- **`light_on(::TCubeLaser)` before any `setpower` enables the output at
  setpoint 0 and warns.** It used to run at whatever the controller had
  stored, which is the hazard above.
- **A failed zeroing in `light_off(::TCubeLaser)` logs `@error` instead of
  throwing**, because the output is disabled regardless; a failed disable
  still throws, as before.
- `setpower(::TCubeLaser, ...)` says when the output is off that the current
  will be applied by `light_on`.

### Changed (release process)
- **Lab decision 0033: `main` carries the next version with `-DEV`.**
  `TagOnMerge` skips a `-DEV` version quietly, and CI's version check accepts
  `X.Y.Z-DEV` (rules and their selftest in `.github/scripts/versions.py`).
- **`TagOnMerge` tags only a commit whose tree is identical to that of a
  commit with a passing `lab/tests` record** (decision 0009's amendment), the
  merged commit or its pull request's head; otherwise it fails and says why.
- `test/test_groups.toml` (the whole suite as group Core), `test/lab_summary.jl`
  and an ignored `dev/output/`, so admiral's `record_tests.jl` can record this
  package. `DAQmx`'s `[sources]` entry is committed in the form `Pkg.test()`
  rewrites it to (`rev = "main"`), so a test run leaves the tree clean;
  `[sources]` is read only in the root project, so no dependent sees it.

### Fixed (documentation)
- **Depending on this package needs more than pinning the tag, and the docs did
  not say so.** MicroscopeControl depends on the unregistered `DAQmx.jl` and
  declares it in its own `[sources]`, but `Pkg` honours `[sources]` only in the
  **root** project, never in a dependency's — so a downstream must repeat the
  entry or a clean `Pkg.instantiate` fails with `DAQmx has no known versions`.
  It bites only on a machine that has never resolved `DAQmx`, which is why it
  surfaced first on an instrument PC rather than on a development box.
  Documented in the README's Installation Notes and in `mc-system-design`.
  Registering `DAQmx.jl`, or publishing a lab registry, would remove the
  requirement. The README's install example also still named `v0.1.0`.

## [0.2.3] - 2026-09-23

TCube laser driver: safety, then correctness, then saying what was actually
commanded. Reported independently by two downstream rig repositories.

**Hardware verification: NOT DONE.** There is no Thorlabs TCube laser diode
controller on any build machine, so no change below has been exercised against
one. Every claim here is traced from the source. That is also why the changes
are ordered as they are: a change that can only *reduce* what reaches a laser
diode is worth taking unverified, while a change to what a working rig sees is
not, and the ones in the latter class are called out individually.

**Non-breaking.** Every fix below arrives without a line of calling code
changing. The safety fixes never needed an API change; the four places where
this work did originally break one are deprecations instead, listed under
Deprecated. The maintained consumers of this package are internal rig
repositories that pin exact tags, so what a breaking release actually costs is
a hardware re-verification session rather than a version digit — and those are
worth batching. What is queued for that batch is listed under Deferred at the
end of this entry.

**Behaviour changes a working rig can see.** No calling code has to change for
the API's sake, but these six are observable, and the first is the point of the
release. Numbers 3 and 6 were found by a downstream rig repository after five
adversarial review rounds had missed them, which is worth recording: the
reviews checked what the package promises, and these are about what consumers
had built on top of what it happened to do:

1. `setpower(::TCubeLaser, current)` with a current above the rig's own
   configured ceiling now throws an `ArgumentError` instead of logging one and
   sending the setpoint anyway. A rig relying on that log line was driving more
   current than it had declared safe. This breaks toward less light, which is
   why it is not deferred.
2. `initialize` no longer overwrites `max_current`, so a ceiling the caller
   passed now survives and keeps constraining `setpower`. **`max_current` is
   also a range endpoint and a persisted `export_state` attribute, so this
   changes more than validation, and it can move a mapped request in EITHER
   direction.** Where the controller's limit was higher than the caller's
   ceiling, a percentage mapped across `[min_current, max_current]` now asks
   for less. Where it was *lower*, the mapped request now asks for **more**:
   with `min_current = 60`, `max_current = 220` and a controller limit near
   160 mA, a 40 % request rose from about 100 mA to 124 mA, and high
   percentages can now throw because the mapping endpoint exceeds the enforced
   ceiling. Three quantities that 0.2.2 blurred into one field are now
   distinct: the caller's ceiling (`max_current`), the controller's limit
   (`controller_max_current`) and the enforced ceiling (the smaller of those
   and the DAC full scale). A reader of the exported `"max_current"` attribute
   gets the first of those where it used to get the second.
3. `min_current` defaults to `0.0` rather than `60.0`. As a *validation* bound
   this only widens what is accepted — the old default was a lower bound, so it
   rejected safe small currents while protecting against nothing. **But
   `min_current` is also read as a range endpoint, and there the change is
   silent and severe.** A consumer mapping a percentage linearly across
   `[min_current, max_current]` gets a different current for the same
   percentage: on the 642 nm rig that reported it, 40 % fell from about 94 mA
   to about 53 mA, below the lasing threshold, so the laser went dark at every
   setting under about 41 % **with no error**. Their mapping is
   `current = min_current + (p - 10)/90 * (max_current - min_current)` for
   `p` in 10..100, so the arithmetic is checkable: at 40 %, `[60, 160.9]` gives
   93.6 mA and `[0, 160]` gives 53.3 mA. Almost all of that is this change —
   moving the lower endpoint to 0 accounts for 40.0 mA of the 40.3 mA drop —
   and item 2 contributes the remaining 0.3 mA, because their controller's
   limit (160.9 mA) and the `max_current` default (160.0) happen to be nearly
   equal on this rig. On a rig where those two differ, item 2 dominates
   instead, in whichever direction. Nothing throws, because every
   value in the new range is legal. If you map across this range, pass
   `min_current` explicitly. The default is still `0.0`: a 60 mA floor is
   actively dangerous on a low-power diode — the 405 nm consumer caps its diode
   at 32.25 mA, so the old default put the floor above the ceiling and made the
   whole range empty.
4. The setpoint conversion truncates where it used to round, so a commanded
   current can be up to one code (~0.0067 mA at the default scale) below the
   request rather than up to half a code above it. This is what makes the
   ceiling hold at the wire.
5. `tcube_refresh` now throws. It is an **intentional removal, not a compatible
   deprecation**: a rig on which it worked will stop, and that is deliberate,
   because what it did was open the device and drive a hardcoded 90 mA under a
   name that warned nobody. The exported name is kept so the caller gets an
   explanation naming the replacement instead of a `MethodError`.

6. **Adding the 1-argument `export_state(::TCubeLaser)` can break a downstream
   that defined it first.** Because 0.2.1 shipped only the 2-argument form,
   `export_state(laser)` fell through to the throwing stub, and at least one
   consumer defined the 1-argument method itself to work around that. Julia
   fails precompilation on the method overwrite; whether that stops the package
   loading depends on the environment, since the loader can fall back to source
   in some configurations — in the one that reported it, the package did not
   load. The fix downstream is to guard the shim so it stands aside
   when ours exists. This is the type-piracy hazard `mc-extend` warns about,
   arriving from the other direction: the risk of defining a method on someone
   else's generic for someone else's type is not only that you might shadow
   them, but that they might later define it too.

One further divergence, confined to a field that is already deprecated: if a
caller assigns `max_current` *after* `initialize`, the derived
`properties.power` no longer follows that assignment, because the divisor is
now the controller limit recorded separately. 0.2.2 gave `50.0` where this
gives `25.000572235150496` for a 40 mA request with `max_current = 80.0`.
Reproducing it would mean intercepting writes to the field to reconstruct a
number the driver invents; `drive_current` is exact and has no lifecycle.

### Fixed
- **A wrong camera ROI went through with only a warning, and the argument
  order invites exactly that mistake.** `setroi!(::DCAM4Camera, hpos, hsize,
  vpos, vsize)` takes `(x, WIDTH, y, HEIGHT)`, while `CameraROI`'s field order
  is `(x_start, y_start, width, height)`. Passing a `CameraROI`'s fields
  positionally in their own order therefore swaps `y_start` with `width`, and
  the resulting readback mismatch was four `@warn`s — so the next frame was
  silently not the region asked for. Reported from a rig running an ORCA
  C11440-22CU. A mismatch now **throws**, naming each field that differs and
  what the camera took instead, and `camera.roi` is updated first so it tells
  the truth about the accepted region even on the throwing path. A new
  `setroi!(camera, ::CameraROI)` method takes the struct directly and is the
  preferred call; the four-argument form is kept, and its order documented
  loudly. Also documented: subarray positions are **0-based**, and the ORCA
  wants positions and sizes in multiples of 4.
- **Every digital output write to a line above line 0 was silently a no-op,
  and MC's own Vortran laser could not be switched on.** `setvoltage` on a
  digital task called `DAQmxWriteDigitalScalarU32`, which is **port format**:
  bit `n` is line `n` of the port, even when the task holds a single line. So
  a task on `Dev1/port0/line1` written with `1` set bit 0, which is not in the
  task, and nothing happened — no error, no warning. Only line 0 ever worked.
  Confirmed on hardware by a rig repository (NI-DAQmx 23.5, USB-6008): a TTL
  shutter on `port0/line1` ignored `1` and responded to `2`.
  `VortranLaser.light_on` wrote `8.0`, as though this were a voltage, setting
  bit 3 of the port word. `channelsDO[12]` is an enumeration index rather than
  a line number, so that addressed the intended line only on a rig where the
  twelfth discovered channel happens to be line 3; anywhere else `light_on`
  drove the intended line LOW and the laser did not come on. It now writes
  `1.0`. Not hardware-verified — no Vortran here.
  `setvoltage` now computes the port word from what the task actually holds
  (`do_port_word`): a single line channel shifts the level to that line's bit;
  a port-wide channel passes the word through unchanged, which is what the old
  code was right about; and a task holding several channels is refused,
  because one scalar across several lines is ambiguous. A channel name that is
  neither form — a custom virtual name, or a line range like `.../line0:3` —
  is refused too, rather than assumed to be a port: `channel_names` returns
  VIRTUAL names, which DAQmx lets you assign independently of the physical
  line, so guessing "port" would silently reproduce this very defect on a
  renamed single-line task. A single-line task
  also refuses any value other than `0` or `1`, since such a value is almost
  certainly a caller pre-shifting around this very defect — and shifting it
  again would drive a *different* line.
- **`setpower(::TCubeLaser, current)` sent out-of-range currents to the diode.**
  The range check logged `@error` and then execution continued: the setpoint was
  computed and `LD_SetLaserSetPoint` called anyway. What that cost depended on
  the request. 500 mA on a 160 mA diode never reached the controller — it
  logged, carried on, and died in the conversion with an `InexactError` — but
  200 mA, over the same ceiling and still inside the setpoint DAC's range,
  converted cleanly and was sent. A log line was the only thing separating the
  two. `setpower` now throws an `ArgumentError` naming the request and both
  bounds, before any setpoint is computed.
- **The enforced ceiling now holds at the wire.** The setpoint conversion
  rounded, so the 160 mA ceiling encoded to code 23831 = 160.00305 mA on the
  driver's own scale: the one request sitting exactly on the enforced limit was
  the one to exceed it. The conversion truncates now, and then corrects the
  code *downward* while it still decodes above the request — truncation alone
  was not sufficient, because `current / max_setcurrent * max_setpoint` can
  round a request one ulp below a code boundary up onto the boundary, leaving
  `floor` nothing to cut. 1794 requests below the default 160 mA ceiling did
  exactly that, the first being `prevfloat(9/32767*220) = 0.06042664876247444`,
  which encoded to code 9 and decoded back to 0.060426648762474444. The
  excesses were single ulps rather than overcurrent, but the guarantee was
  false as stated.

  The guarantee now, precisely: **the current the code decodes to, by this
  driver's own arithmetic (`setpoint_current`), never exceeds the current
  requested.** It is a claim about this driver's conversion, not about the
  controller's DAC or the current at the diode — neither of which this repo has
  observed. The cost is an undershoot of under one code (0.0067 mA at the
  default scale).
- **The bottom of the range commands nothing, and now says so.** Because the
  encoding only rounds down, a positive request smaller than one code — below
  `220/32767 ≈ 0.006714` mA at the default scale — encodes to code `0` and the
  diode is commanded off. That is deliberate; rounding such a request up would
  command more current than was asked for. But `properties.power` records the
  **requested** current, not the zero that was commanded, and `export_state`
  writes that requested value into the HDF5 attributes. No field here reports
  what actually reached the wire. This behaviour is unchanged, previously
  implicit, and now stated in `setpower`'s docstring.
- **The conversion parameters are validated before converting.** Four
  configurations passed the range check and then died in `UInt16(...)` with an
  `InexactError`: `max_setcurrent=0.0` (0 mA), `max_setcurrent=NaN` (80 mA),
  `max_setpoint=100000.0` (160 mA), and `min_current=-10.0` admitting −5 mA.
  Each now throws an `ArgumentError` naming the field at fault, still before
  anything is sent.
- **A failed `initialize` no longer leaks the connection.** After a successful
  `LD_Open`, a failure at the mode change or later threw without closing, and a
  controller left open refuses the next `LD_Open` — so the leak blocked the
  retry. The handle is closed on the way out; a failure of that close is logged,
  never raised, so the error the caller sees is the one that stopped
  initialization.
- **`initialize(::TCubeLaser)` destroyed the caller's current ceiling.** It
  overwrote `light.max_current` with the controller's own limit from
  `LD_GetLaserDiodeMaxCurrentLimit` (typically 160-220 mA), so a rig that
  passed `max_current=80.0` for a weak diode had it replaced, and `setpower`'s
  range check — which reads that same field — then validated against the
  controller instead of the diode. The controller's limit now goes to a new
  `controller_max_current` field (`NaN` until `initialize` runs);
  `max_current` stays the caller's, and `setpower` enforces the smallest of
  `max_current`, `controller_max_current` and `max_setcurrent`, ignoring
  whichever is `NaN`. `max_setcurrent` joins the list because a current above
  the setpoint DAC's full scale has no legal setpoint, and the bound that makes
  that true is the controller's **0–32767 protocol range**, not `UInt16`
  storage: 300 mA encodes to 44682 and 400 mA to 59576, both of which fit a
  `UInt16` and neither of which the controller will accept. That is precisely
  why the bound was needed: such a request passed the range check, converted
  cleanly — `UInt16` had room for it — and was *sent*, as an illegal setpoint,
  rather than failing anywhere the caller could see.
- **Every Kinesis return code is now checked.** `initialize`, `light_on`,
  `setpower`, `light_off`, `shutdown` and `tcube_get_current` each assigned the
  status of every call to an `err` local and never read it, so a failed open, a
  failed mode change and a failed setpoint were indistinguishable from success.
  Each now throws naming the operation and the code. `LD_Close` returns `void`
  and has nothing to check; `shutdown` closes the connection even when the
  preceding disable throws, because leaving the handle open would also block
  the reconnection needed to retry.
- **`light_on`/`light_off` recorded the request, not the outcome.** Both set
  `properties.is_on` *before* the call that was supposed to make it true, so a
  failed enable left the field claiming the laser was on. The field is written
  after the call succeeds. (`LightSourceProperties.is_on` is a requested-state
  field across this whole package, not just here; that is a separate interface
  question, not addressed in this release.)
- **`setupIO(::TCubeLaser)` hardcoded the DAQ device and channel.** It indexed
  `devs[2]` and `channelsAO[2]`, raising a bare `BoundsError` on a
  single-device rig. `TCubeLaser` gains `daq_device=` and `ao_channel=`
  keywords; when they are given they are validated against what discovery
  found and used. When they are `nothing` the **default selection is
  deliberately unchanged** — still the second device and the second AO channel
  — so a rig that works today keeps driving the same analogue output; what
  changed is that a failed lookup now names what was found and what to pass.
- `min_current` defaults to `0.0` instead of `60.0` mA. It is a *lower* bound,
  so the old default protected nothing and merely rejected safe small currents.
  A diode-specific floor is the caller's to set.

### Deprecated
Each of these was a genuine API break in an earlier draft of this release and
is now a deprecation, so nothing has to be migrated to receive the fixes
above. All four are scheduled for removal in a future 0.3.0.

- **`properties.power` and `properties.power_unit` on `TCubeLaser`.**
  `power_unit` still defaults to `"mW"` and `power` still holds
  `current * max_power / <controller limit>`, the same number 0.2.2 produced
  — reproducing that exactly took one extra step, because the old expression
  divided by `light.max_current` and 0.2.2's `initialize` overwrote that field
  with the controller's limit. `max_current` is the caller's now and stays so,
  so the divisor is `controller_max_current` once `initialize` has read it and
  `max_current` before that: the same quantity the old field held at each of
  those two moments. The figure is an uncalibrated linear guess the driver has
  no way to measure, contradicted by the bench data in the (now deleted)
  `helpers.jl` and preserved as a comment in `TCubeLaserControl.jl`, and the
  controller reports no optical power in the open-loop mode this driver uses.
  Read the new `drive_current` field instead (see Added).
- **`export_state(::TCubeLaser, sth)`.** The bug was the *absence* of the
  1-argument method — `export_state(laser)` matched nothing on this type and
  fell through to the throwing instrument-level stub — so adding that method
  is the whole fix and is purely additive. The 2-argument form stays as a
  forwarder that warns once per session, ignores its (never-read) argument and
  delegates.
- **`tcube_refresh`.** Its behaviour is gone; the exported name is not. See
  Removed.
- **`min_current`'s `60.0` default** is now `0.0`; see Fixed. Reading
  `laser.min_current` and expecting `60.0` is the only way to notice.

### Removed
- **`tcube_get_power`** — it was uncallable four ways over: it referenced an
  undefined `out`, overwrote its `serialNo` local with the hardcoded literal
  `"64849775"` immediately before use, discarded the reading it had just
  fetched, and called `LD_GetPowerReading`, which is not among the bindings in
  `functions_Tlaser.jl` at all. A scaling *is* derivable from the deleted
  `helpers.jl` — `power_mW = raw / 32767 * TIA_range_mA * calibration_W_per_A`,
  preserved with its assumptions as a comment in `TCubeLaserControl.jl` — but
  both factors there were assumptions from one bench setup that the driver
  cannot read back, and the controller reports no optical power in the
  open-loop mode this driver uses. So the getter was deleted rather than
  repaired around a guess.
- **`tcube_refresh`'s behaviour** — it opened the device, enabled the output,
  drove a hardcoded **90 mA**, slept a second, then disabled and closed. A
  bench procedure whose name warned no one, and the only function here that
  could raise the current on a diode without being handed a number. The
  **name and its export are kept**, with a body that throws and says what it
  used to do and that `setpower(light, current)` is the replacement: deleting
  an exported name would turn a caller's line into an `UndefVarError` that
  explains nothing, which is a break that buys nothing. Speak up if a rig
  depended on it.
- **`src/hardware_implementations/tcube_laser/helpers.jl`** — a top-level
  script that built a device list, opened the hardcoded serial `64849775`, set
  open-loop mode, enabled the output and drove 80 mA, all at `include` time.
  `TCubeLaserControl.jl` never included it, so it did not run; it was the only
  worked example of the closed-loop bindings, which is exactly why someone
  would have included it to crib from. Its measured expected-versus-actual
  power table and a pointer to the closed-loop call sequence are preserved as
  a comment in `TCubeLaserControl.jl`.

### Added
- **`TCubeLaser.drive_current`** — the drive current in mA that `setpower` last
  accepted, `NaN` before the first successful call, and the only field here
  that reports what the driver acted on. It is also written to
  `export_state`'s attributes. `properties.power` remains beside it, unchanged
  and deprecated, so a consumer can move across at its own pace rather than at
  this release's.
- Tests that do not need a controller, covering the parts of the driver that
  decide whether a current reaches the diode: constructor defaults,
  `check_current`'s bounds and message, that a caller's `max_current` survives
  the controller's limit being recorded, that `setpower` refuses an
  out-of-range request with its own `ArgumentError` rather than reaching the
  Kinesis `ccall`, and `export_state`'s arity and contents.
- `test/tcube_fake_sdk.jl`, a recorder that replaces the Kinesis wrappers — they
  are plain untyped functions in `TCubeLaserControl`, so a same-signature method
  defined into that module takes their place and no production code changes for
  the test's sake. It puts `initialize`, `setpower` and `shutdown` themselves
  under test: that the caller's `max_current` survives the *real* `initialize`
  (testing `record_controller_limit!` alone did not catch the assignment being
  restored), that the setpoint actually sent stays at or under the ceiling, that
  a refused request reaches no `LD_SetLaserSetPoint`, and that a failure after
  `LD_Open` is followed by `LD_Close`. What no test here can tell you is how a
  real controller answers.
- `test/contract.jl` no longer excludes `TCubeLaser` from `no_export_state`,
  and asserts directly that the 1-argument form dispatches to this type and
  that the deprecated 2-argument form is a method on this type rather than the
  throwing stub it used to shadow.
- The five Claude Code skills' TCube rows are updated, each naming the version
  that fixed the item (v0.2.3), since a downstream may hold an older installed
  copy.
  `mc-system-design` also gains an unrelated `[limitation]` note: `using
  MicroscopeControl` plus a blanket `using GLMakie` makes `Camera` ambiguous
  (it is the only name both packages export), so a field typed `::Camera`
  fails with `UndefVarError`.

### Deferred to a batched 0.3.0
Not in this release. Each is a real break, and a breaking release costs a rig
re-verification session, so they are queued to be spent once rather than four
times. Listed here so the queue is visible in one place rather than spread
across issues.

- Remove `properties.power` and `properties.power_unit` from this driver in
  favour of `drive_current`. The pair is a linear guess under a milliwatt
  label; the field that reports what was commanded already exists.
- Remove the deprecated 2-argument `export_state(::TCubeLaser, sth)` and the
  `tcube_refresh` throwing stub, both of which exist only to keep an old call
  site resolving.
- Rename `LightSourceProperties.is_on` to `is_on_requested` and add an
  optional measured counterpart. The field is a *requested* state across the
  whole package, not just in this driver, and nothing reads it back from
  hardware; a name that says so is a package-wide interface change. (From the
  Shutter interface ruling.)
- Fix `getposition`'s return shape across all stage drivers, which is
  inconsistent between them today.

## [0.2.2] - 2026-09-22

No functional change; CI configuration and contributor guidance only.

### Changed
- CI is trimmed to the minimum useful signal, because Actions minutes are a
  shared resource and a workflow re-run is not a cheap way to find out
  whether code compiles. A pull request now runs **one** Julia version
  instead of two, skips the docs build entirely, and does not run at all for
  a change confined to `docs/`, `dev/`, `.claude/`, `README.md`,
  `CHANGELOG.md`, `CLAUDE.md` or `LICENSE`. The full version matrix,
  coverage upload and docs build run once on `main` and on tags, where a
  version actually ships. Superseded runs are now cancelled on every ref
  rather than only on pull requests, so a branch pushed several times in a
  row builds once. `CompatHelper` drops from daily to weekly: this package
  is unregistered and its consumers pin exact tags, so a one-day-old compat
  bound buys nothing.
  `paths-ignore` deliberately does **not** include a blanket `**.md`:
  `test/skills.jl` reads each shipped `SKILL.md` and asserts on its
  frontmatter and version stamp, so a change under `skills/` must still be
  tested.
- `CLAUDE.md` gains a "Testing policy" section stating what was already
  true in practice: the **local** suite is the gate, run before every push,
  and CI is confirmation rather than the first signal. It records the
  command for the oldest supported Julia version, which pull requests no
  longer run, and how to get full signal on a branch without opening a pull
  request (`gh workflow run CI.yml --ref <branch>`).

## [0.2.1] - 2026-09-22

Hardware verification: NOT DONE for the DCAM4 change (touches a driver
runtime path and no Hamamatsu camera is available here). The `gui.jl`
change was exercised on simulated devices only.

### Fixed
- `gui(::LightSource)` no longer commands hardware when the panel is
  constructed. The power slider and on/off toggle used `lift`, which
  evaluates immediately on creation, so opening a light source panel used
  to call `setpower(light, 0.5)` and then `light_off(light)`/`light_on(light)`
  the instant the window appeared. Both are now wired with `on`, which
  only fires on a later change to the widget. The slider and toggle are
  also now initialised from the device's current `properties.power` and
  `properties.is_on` instead of a hardcoded default, so opening a panel is
  observably read-only. Caveat: what `properties.power` holds after a
  `setpower` differs by driver. `SimLight` stores the argument it was given;
  `TCubeLaser` stores a calculated power while its `setpower` takes current
  in milliamps, so the displayed and wire units differ; `CrystaLaser`,
  `VortranLaser` and `DaqTrLight` never write the field, so the slider can
  display a stale cached value on those three. This is not a new
  opening-time write, only what the widget displays. The other enabled GUI panels (`stage_interface`,
  `camera_interface`, `attenuator_interface`, `daq_interface`,
  `triggerscope_interface`, `pi_n472`) were audited for the same
  construction-time `lift` pattern; none had it. This does not mean every
  hardware call is behind a callback: `gui(::DAQ)` queries `showdevices`
  and `showchannels` directly at construction, outside any `on`/`lift`, to
  populate its dropdown menus, so it is not observably read-only. The
  disabled `objective_positioner_interface/gui.jl` (not included in the
  build) calls `initialize(positioner)` immediately and was excluded from
  this audit for that reason.
- `DCAM4Camera()` now throws instead of returning a non-camera value on
  either SDK failure path, matching the "returns a camera or throws"
  contract downstream callers (`check_hardware`, `initialize_all`) rely
  on. Previously, a `dcamapi_init` failure returned a `DCAMERR` value
  where a camera was expected, and a `dcamdev_open` failure logged an
  `@error` and returned `nothing` while leaving the DCAM SDK initialised,
  which is the state a second constructor call was landing in when it
  crashed downstream. Both failure paths now call `dcamapi_uninit()`
  before throwing an `ErrorException` naming the device id and the
  `DCAMERR` code, noting that the camera or controller may already be
  held by another process. This covers only the two checked SDK return
  paths: an exception raised after a successful open has no cleanup
  guard, and `dcamapi_uninit()`'s own return is not checked.

## [0.2.0] - 2026-09-20

Hardware verification: not required (no driver runtime paths changed).

### Added
- `install_skills`/`uninstall_skills`/`list_skills`, a Claude Code skill
  installer for downstream repos that compose MicroscopeControl.jl devices.
  `install_skills(target)` copies the package's `skills/` sources into
  `target/.claude/skills/`, stamps each installed `SKILL.md` with the
  package version, and writes a manifest (`.microscopecontrol-skills.toml`)
  tracking installed files by SHA-256 so a locally edited file is never
  silently overwritten (pass `force=true` to override). `uninstall_skills`
  reverses this using the same manifest, leaving unrelated skills alone.
- Five skill sources under `skills/`: `mc-system-design` (the entry point:
  responsibility split, upstream/downstream boundary test, design principles,
  worked composition example), `mc-extend` (diagnose a driver, report and work
  around without type piracy, implement an existing interface, define a new
  interface), `mc-acquire`, `mc-testing` (validate a composed system with
  simulators and fakes, then hardware acceptance) and `mc-api-map`. Earlier
  pre-release names on this branch (`mc-wire-device`, `mc-sim-testing`,
  `mc-driver-issue`, `mc-add-driver`, `mc-add-interface`) were consolidated
  into these before 0.2.0 shipped. `mc-api-map` also gets a
  generated `references/api-map.md`, built by introspecting the installed
  module rather than hand-maintained, listing each device type's
  device-specific and interface-inherited methods.
- New `[deps]`: `SHA`, `TOML`, `InteractiveUtils` (all stdlib; `Dates` was
  already a dependency), needed by the installer.

## [0.1.1] - 2026-09-20

Hardware verification: NOT DONE. This changes PI C-867 driver runtime paths
and was tested only against the simulated devices in CI. The downstream rig
repository that pins this tag should verify on the instrument before relying
on it.

### Fixed
- `PI_SVO` now receives `Cint` (32-bit `BOOL`) flags, one per axis, instead of
  a `UInt8` array. The DLL read axis 2's flag from whatever byte followed the
  array, so the Y servo was silently left off and every `PI_MOV` was refused
  with GCS error 5. The old packing happened to work on Julia 1.10 and failed
  on 1.13.
- `servox`/`servoy` assign a new `servostatus` tuple instead of mutating one
  element of an immutable tuple.
- `PI_EnumerateUSB`'s buffer-size argument is passed as `Cint`, matching the
  DLL signature.

### Changed
- `initialize` on a PI stage now fails loudly when the controller is present
  but held by another process (a second Julia session with an initialized
  stage, PIMikroMove, or an open COM port), and when `PI_ConnectUSB` returns
  a negative id, instead of continuing with a bad handle.
- `shutdown` clears `connectionstatus` on an already-disconnected stage.

## [0.1.0] - 2026-09-19

Hardware verification: not required (dispatch, exports and tests only; no
driver runtime paths changed).

### Changed
- Unified every `gui(device)` method onto a single generic in
  `AbstractInstrument`/`MicroscopeControl` so `gui` dispatches correctly
  instead of colliding across interface and driver modules.
- Resolved 20 other top-level names that two or more submodules exported as
  distinct, colliding bindings (`Dimensions`, `getdatatypes`,
  `getnumchannels`, `getranges`, `getvalue`, `isxmoving`, `isymoving`,
  `movexy`, `reference`, `reset`, `servoxy`, `set_exposuretime`, `set_roi`,
  `set_triggermode`, `setexposuretime`, `setexposuretime!`, `setroi!`,
  `settriggermode`, `setupIO`, `setvalue`) by lifting camera setters
  (`setexposuretime!`, `setroi!`, `settriggermode!`) into `CameraInterface`,
  extending `Base.reset` for `TRIG` devices instead of re-exporting a
  colliding `reset`, dropping dead exports that were never implemented, and
  unexporting device-specific helpers that only ever needed qualified
  access.
- Removed the SmarAct stage's bang-named duplicates
  (`initialize!, shutdown!, move!, move_um!, getposition!, home!,
  stopmotion!`) from its public exports; the StageInterface bridge in
  `stageinterface_bridge_smaract.jl` is the public API.
- Interface fallback stubs in `src/hardware_interfaces/*/interface_functions.jl`
  (and the stage GUI's dimension-dispatch fallback) now `error(...)` instead
  of `@error`-and-return-`nothing`, so an unimplemented method fails loudly.
  A device that has no concrete `initialize`/`shutdown`/`export_state` of its
  own therefore now throws when that method is called, where it previously
  logged and returned `nothing`. Still affected after this PR: `ThorCamCSCCamera`
  (`initialize`, `export_state`); `TCubeLaser` (its own `export_state` takes
  an extra, unused positional argument, so the 1-arg contract call never
  reaches it and falls through to the throwing stub); `MLSLM` (outside the
  `AbstractInstrument` hierarchy and with no lifecycle methods at all) and
  `Triggerscope4` (also outside the hierarchy; it implements `initialize` and
  `shutdown` but has no `export_state`). A downstream loop that calls
  `shutdown` on every device in turn should wrap each call in `try`/`catch`
  until these are fixed, or one throwing device aborts the rest of the loop.
- `NIdaq` gained concrete no-op `initialize`/`shutdown` (DAQmx tasks are
  created and deleted per operation via `createtask`/`deletetask`, so there
  was never a persistent connection to open or close); it no longer throws
  and is no longer one of the devices listed above.

### Removed
- SmarAct MCS2 stage's bang-named low-level methods are no longer exported
  from `MicroscopeControl` (see "Changed" above); qualified access remains,
  and the interface-level replacement differs in units and return value:
  - `initialize!`, `shutdown!`, `home!`, `stopmotion!` -> the interface's
    `initialize`, `shutdown`, `home`, `stopmotion`, or qualified as
    `MicroscopeControl.HardwareImplementations.MCS2Stage_mod.initialize!` etc.
  - `move!(stage, targets_pm::Vector{Int64})` (picometres) -> qualified as
    `MicroscopeControl.HardwareImplementations.MCS2Stage_mod.move!`, or the
    interface's `move(stage, x, y[, z])` in micrometres (`Float64`).
  - `move_um!(stage, targets_um::Vector{Float64})` (micrometres) -> qualified
    the same way, or the interface `move(stage, x, y[, z])`.
  - `getposition!(stage) -> Vector{Int64}` (picometres) -> qualified the same
    way, or the interface `getposition(stage)`, which updates
    `stage.real_x`/`real_y`/`real_z` in place and returns no vector.
- TCube laser's `setupIO` is no longer exported (it collided with OK_XEM's
  unrelated `setupIO`); use
  `MicroscopeControl.HardwareImplementations.TCubeLaserControl.setupIO`.

### Fixed
- `test/contract.jl` (new "Interface Contract" testset) guards against a
  regression of any of the above: no ambiguous top-level exports, every
  concrete device has the core `AbstractInstrument` methods it should, and
  the interface fallbacks actually throw.
- Added a binding-identity guard ("No shadowed generics in submodules") that
  catches a driver defining `gui`/`initialize`/etc. via a bare `using` of its
  interface (rather than an explicit `import` or a fully-qualified method
  definition): the definition silently creates a new, disconnected function
  local to that module instead of extending the real generic, so calls
  through `MicroscopeControl` fall through to an unrelated fallback instead
  of erroring. The guard found and fixed one real case:
  `CameraInterface`'s own `export_state` fallback was such a shadow (now
  imported explicitly in `CameraInterface.jl`). It also found that `pi_stage`
  (PI) intentionally shadows `move`/`getposition`/`getrange`/`stopmotion`/`servo`
  as private ccall helpers behind correctly-qualified public wrappers in
  `interface_methods.jl`; `getrange` was missing its wrapper (a real gap, now
  added) while the other four were already wired correctly, so the guard
  excludes PI's own binding for all five by name rather than "fixing" a
  pattern that isn't broken.
