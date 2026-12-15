# DAQ and FPGA boards

```@meta
CurrentModule = MicroscopeControl
```

A DAQ card is a subtype of `DAQ`. Its interface creates a task on a named channel (`createtask`), writes or reads a
voltage through that task (`setvoltage`, `readvoltage`) and deletes it (`deletetask`); `showdevices` and
`showchannels` list what the driver finds. `NIdaq` is the National Instruments driver; it runs on
[`MicroscopeControl.NIDAQmx`](@ref), the whole NI-DAQmx C API (see [NI-DAQmx](nidaqmx.md)), whose task types
`createtask` returns and whose `DAQmxError` it throws. `NIDAQModulator` drives a light's analog input from one of its
outputs.

The Opal Kelly XEM boards are not `DAQ`s and have no abstract type: `XEM` controls an FPGA board whose exposure
timing is selected through NI DAQ outputs, and `XEM_dac` uses one as a four-channel DAC.

## DAQ interface

```@autodocs
Modules = [HardwareInterfaces.DAQInterface]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## National Instruments DAQ

```@autodocs
Modules = [HardwareImplementations.NIDAQcard]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## TTL shutter on an NI line

`ShutterTTL` is a shutter switched by one digital output line of an NI card, high to open and low to close. It
belongs to no interface; it has no readback, so what it reports is the state of the last completed command (`is_open_requested`).

```@autodocs
Modules = [HardwareImplementations.ShutterTTLControl]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Opal Kelly XEM FPGA

```@autodocs
Modules = [HardwareImplementations.OK_XEM]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Opal Kelly XEM as a DAC

```@autodocs
Modules = [HardwareImplementations.XEM_DAC]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## DAQ internals

`UnreleasedTask`, the exception a `createtask` throws when it cannot release a task it allocated, is public in
`DAQInterface`, not exported. `NIDAQcard.write_line` and `NIDAQcard.digital_line`, which the TTL shutter and the NI-line
lights share, are public in `NIDAQcard`, not exported. The other helpers the NI-line lights take from `NIDAQcard` are
internal.

```@autodocs
Modules = [HardwareInterfaces.DAQInterface, HardwareImplementations.NIDAQcard, HardwareImplementations.ShutterTTLControl,
           HardwareImplementations.OK_XEM, HardwareImplementations.XEM_DAC]
Filter = t -> Main.mc_internal(t)
```
