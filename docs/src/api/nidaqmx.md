# NI-DAQmx

```@meta
CurrentModule = MicroscopeControl.NIDAQmx
```

`MicroscopeControl.NIDAQmx` is National Instruments' NI-DAQmx C API, all of it, with a Julia layer over it. The `NIdaq`
driver ([DAQ and FPGA boards](daq.md)) runs on it; an instrument that needs more than that driver's voltage
reads and writes (counters, clocked outputs, triggers) uses it directly. `using MicroscopeControl` adds none of its
names:

```julia
using MicroscopeControl.NIDAQmx            # the Julia layer's names
import MicroscopeControl.NIDAQmx as DAQmx  # or qualified, as code written for DAQmx.jl reads

ci = CITask()
add_ci_count_edges!(ci, "Dev1/ctr0"; terminal = "/Dev1/PFI8")
configure_timing!(ci; source = "/Dev1/PFI12", sample_mode = ContinuousSamples, samples_per_channel = 2000)
start!(ci)
counts = read(ci; samples_per_channel = 100)
clear!(ci)
```

The raw layer is one function per C function in NI's header, under NI's name, public but not exported: write
`NIDAQmx.DAQmxSetCIPeriodTerm(task, "Dev1/ctr0", "/Dev1/PFI10")` and pass the status it returns to
[`check_error`](@ref). Each returns what NI's function returns: nearly always a status, but a string or array getter
called with a NULL buffer and size 0 returns the size it needs, and `DAQmxIsReadOrWriteLate(code)` returns a
`bool32`. Its arguments are untyped: a `String` for a string, a `Vector` for an array, a `Ref` for an
out-parameter, and the task itself where NI takes a task handle, so that `ccall` keeps the task alive for the call.
Code that passes `task.handle` must keep the task alive itself (`GC.@preserve task ...`). The constants
(`DAQmx_Val_*`, `DAQmx_*` attribute ids, `DAQmxError*` and `DAQmxWarning*` codes) are public too. The raw functions
are not documented one by one here; NI's C reference documents them under the same names.

The layer's counter reader, `read` on a `CITask`, reads one counter channel. Several counters in one task
are read through the raw layer, `DAQmxReadCounterU32Ex` or `DAQmxReadCounterF64Ex`, which take a fill mode like the
analog reads.

On Windows the module needs 64-bit Julia, and on Linux NI's developer package for the bare library name; the module
docstring below says why and what to do on a computer that lacks it.

## Module

```@docs
NIDAQmx
```

## The Julia layer

```@autodocs
Modules = [NIDAQmx]
Order = [:type, :function, :constant, :macro]
Filter = t -> Main.nidaqmx_public(t)
```

## Internals

```@autodocs
Modules = [NIDAQmx]
Order = [:type, :function, :constant, :macro]
Filter = t -> !Main.nidaqmx_public(t)
```
