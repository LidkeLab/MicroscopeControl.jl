# Triggerscope

```@meta
CurrentModule = MicroscopeControl
```

`Triggerscope4` drives an Advanced Research Consulting Triggerscope 4 over a serial port: analog DAC outputs, each
with a selectable voltage range, and TTL outputs (16 of each by default), set directly (`setdac`, `setttl`) or
programmed as a triggered sequence (the `prog*` functions, then `arm`). `[limitation]` Part of sequence
programming does not work today: `progarray` cannot complete; its docstring says why. Its abstract type, `TRIG`, describes channel groups for
the shared control panel and is not an `AbstractInstrument`. An `LCC1620` attenuator takes its drive voltage from
one of its DAC channels.

A command that the board does not echo, as its specification says it does, throws; the docstring of `Triggerscope4` lists
the commands this holds for. Opening the port puts the board on the ranges saved on its card, so set the ranges again
after `initialize`. `[limitation]` Neither has been run on a board (`test/hardware/triggerscope.jl` checks the first).

## Trigger controller interface

```@autodocs
Modules = [HardwareInterfaces.TrigInterface]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Triggerscope 4

```@autodocs
Modules = [HardwareImplementations.Triggerscope]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Triggerscope internals

The channel functions the control panel calls (public in `TrigInterface`, not exported: `setoutputvalue`,
`setoutputrange`, `getoutputvalue`, `getinputvalue`), the serial helpers of the driver, `volttooutput` (public in
`Triggerscope`, not exported), and `reset`, a user command that
lands here because it extends `Base.reset` rather than a MicroscopeControl name.

```@autodocs
Modules = [HardwareInterfaces.TrigInterface, HardwareImplementations.Triggerscope]
Filter = t -> Main.mc_internal(t)
```
