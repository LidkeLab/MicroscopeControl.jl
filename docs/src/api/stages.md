# Stages

```@meta
CurrentModule = MicroscopeControl
```

A stage is a subtype of `Stage`. `move` commands a position, `getposition` reads it, `getrange` reports the travel
of each axis, and `stopmotion` halts a move where the driver implements it (`MCLStage`'s only logs an error). The
number of axes, the position units and whether `move` waits for the stage to arrive differ between drivers; each
driver's docstrings below state its own. A stage's `export_state` records `position_fresh::Bool`: on a hardware
stage, true when the export read every axis from the hardware; on a simulated stage, always true.

## Stage interface

```@autodocs
Modules = [HardwareInterfaces.StageInterface]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Simulated stages

```@autodocs
Modules = [HardwareImplementations.SimulatedStage]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Mad City Labs Nano-Drive

```@autodocs
Modules = [HardwareImplementations.MadCityLabs]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## PI C-867 (GCS2)

```@autodocs
Modules = [HardwareImplementations.PI]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## PI N-472

```@autodocs
Modules = [HardwareImplementations.PI_N472]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## SmarAct MCS2

```@autodocs
Modules = [HardwareImplementations.MCS2Stage_mod]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Prior Scientific controllers

`ProScanStage` is the x-y stage of a ProScan II controller (an H107 stage), and `NanoScanZStage` the piezo focus of a
NanoScanZ NZ100 controller. Both reach their controller over its USB connector, which presents a generic HID device,
through Linux `hidraw`; each is found by what the controller says about itself, so both can be attached at once. `move`
waits for the move to end by default and throws if the stage did not end within a tolerance of its target
(`wait = false` returns when the controller accepts the move). The NanoScanZ's position reading is the position the
controller was told, not a measurement. The package sets no limits and no speed: nothing is refused beyond a wrong
argument. The control panel (`gui(stage)`) stays usable while a move runs: its Stop stops the ProScan's move (the NanoScanZ
has no stop command), and an arrow sends the next move.

```@autodocs
Modules = [HardwareImplementations.PriorScientific]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Stage internals

Helpers the interface and the drivers define but do not export, including each driver's SDK bindings. The public
ones in `StageInterface`, such as `panel_step` and `export_position`, are for a driver to use. The last module
below, `PriorScientific`, holds the link to Prior Scientific's ProScan II and NanoScanZ controllers over USB (the
framing of text into HID reports, the exchange `ask`, the search that finds each controller, and the seam a test
replaces the operating system through), `wait_idle`, which waits for a move and checks where it ended, and the two
stage types' helpers; only the two stage types are exported. Before each command the link settles the wire: it reads
what is waiting until a read finds nothing that started at least 5 ms after the last text (on both controllers an
exchange that follows another at once took 10 ms, against 5.3 ms with 20 ms between exchanges), and waits for a quiet
controller after an exchange that did not end cleanly. An answer still incomplete after 63 reads with no empty read
between is an overflow: Linux's input queue holds 63 reports and drops new ones while it is full, so the queue may have
been full (a reader away less than about 60 ms in the middle of an answer loses nothing and is not an error). See
`ask`, `link_settle!` and `QUEUE_REPORTS` below.

```@autodocs
Modules = [HardwareInterfaces.StageInterface, HardwareImplementations.SimulatedStage,
           HardwareImplementations.MadCityLabs, HardwareImplementations.PI, HardwareImplementations.PI_N472,
           HardwareImplementations.MCS2Stage_mod, HardwareImplementations.PriorScientific]
Filter = t -> Main.mc_internal(t)
```
