# Beam steering

```@meta
CurrentModule = MicroscopeControl
```

A `BeamSteerer` is a two-axis device that deflects a beam with one voltage per axis: a galvanometer mirror pair
(`Galvo`) or an electro-optic deflector behind high-voltage amplifiers (`EOD`). The device is steered in volts
(`setvoltage`) or milliradians (`setangle`, through an `AngleCalibration`), and scanned with `gridscan`. A
`SteeringBackend` emits the two voltages: a pair of Triggerscope DAC channels (`TriggerscopeBackend`) or a pair of
NI analog outputs (`DAQmxBackend`), so moving a device from one to the other changes one constructor call. The
package sets no operating limit of its own: limits the caller passes are enforced, and every command is checked
against the voltage range the backend can produce.

The calibration arithmetic, the limit helpers and the backend contract are public, not exported:
`MicroscopeControl.<name>`.

## Beam-steering interface

```@autodocs
Modules = [HardwareInterfaces.BeamSteeringInterface]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Galvanometer mirrors

```@autodocs
Modules = [HardwareImplementations.GalvoControl]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Electro-optic deflector

```@autodocs
Modules = [HardwareImplementations.EODControl]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Backends

```@autodocs
Modules = [HardwareImplementations.BeamSteeringBackends]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Beam-steering internals

`BeamSteeringInterface.panel_readout`, which a device with more to say (`EOD`) extends, is public, not exported.

```@autodocs
Modules = [HardwareInterfaces.BeamSteeringInterface, HardwareImplementations.GalvoControl,
           HardwareImplementations.EODControl, HardwareImplementations.BeamSteeringBackends]
Filter = t -> Main.mc_internal(t)
```
