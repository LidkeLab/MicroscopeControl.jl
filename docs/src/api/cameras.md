# Cameras

```@meta
CurrentModule = MicroscopeControl
```

A camera is a subtype of `Camera`. Exposure time and region of interest live in the camera's `exposure_time` and
`roi::CameraROI` fields. Where a driver defines them, the setters (`setexposuretime!`, `setroi!`,
`settriggermode!`) push those fields to the hardware, and the generic setter throws elsewhere. `DCAM4Camera`, `AndorSDK3Camera` and `IDSPeakCamera` have all
three; `ThorcamDCXCamera` has `setexposuretime!` and `setroi!`; `ThorCamCSCCamera` has only
`setexposuretime!(camera, value)`, which takes the value (it crops its ROI in Julia); `SimCamera` has none. Every frame is a
`(height, width)` array indexed `[y, x]`, and a sequence is `(height, width, frames)` (see [Image layout](@ref)).

The acquisition calls are `capture` (one frame), `live` (a continuous view read with `getlastframe`), `sequence`
(a fixed number of frames read with `getdata`) and `abort`. Their blocking behavior, timeouts and return values
differ between drivers. Each driver's type docstring below says how its own differ, including what its methods do
not check.

## Camera interface

```@autodocs
Modules = [HardwareInterfaces.CameraInterface]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Simulated camera

```@autodocs
Modules = [HardwareImplementations.SimulatedCamera]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Hamamatsu cameras (DCAM-API)

```@autodocs
Modules = [HardwareImplementations.DCAM4]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Andor cameras (SDK3)

```@autodocs
Modules = [HardwareImplementations.AndorSDK3]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## IDS cameras (IDS peak)

```@autodocs
Modules = [HardwareImplementations.IDSPeak]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Thorlabs scientific cameras (CS series)

```@autodocs
Modules = [HardwareImplementations.ThorCamCSC]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Thorlabs DCx cameras (uc480)

```@autodocs
Modules = [HardwareImplementations.ThorCamDCx]
Order = [:module, :type, :function, :constant, :macro]
Filter = t -> Main.mc_public(t)
```

## Camera internals

Helpers the interface and the drivers define but do not export: the shared GUI loop, the row-major conversion
the drivers call (public in `CameraInterface`, not exported), and each driver's SDK bindings.

```@autodocs
Modules = [HardwareInterfaces.CameraInterface, HardwareImplementations.SimulatedCamera,
           HardwareImplementations.DCAM4, HardwareImplementations.AndorSDK3, HardwareImplementations.IDSPeak,
           HardwareImplementations.ThorCamCSC, HardwareImplementations.ThorCamDCx]
Filter = t -> Main.mc_internal(t) && t !== HardwareInterfaces.CameraInterface.rowmajor_to_yx &&
             t !== HardwareInterfaces.CameraInterface.rowmajor_to_yx!
```

`CameraInterface.rowmajor_to_yx`, the conversion a hardware camera driver calls, and its in-place form
`rowmajor_to_yx!` are documented on the [Image layout](@ref) page: a driver converts each frame with one or the other
(`AndorSDK3Camera` with `rowmajor_to_yx!`), except `AndorSDK3Camera`'s `Mono12Packed` decode, which writes `[y, x]`
itself.
