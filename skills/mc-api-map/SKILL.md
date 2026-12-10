---
name: mc-api-map
description: Points at the generated per-version list of which methods each MicroscopeControl.jl device type actually implements, which it inherits, and which resolve but throw; activates for "what methods does X have", "does this device support", "what can I call on this stage/camera", or "api map".
---

# mc-api-map

The file `references/api-map.md`, in this skill's directory, is a **dispatch
inventory**: for every device type under the eight inventoried interfaces
(`Stage`, `Camera`, `LightSource`, `DAQ`, `Attenuator`, `SLM`, `TRIG`, `BeamSteerer`; `XEM`
and `XEM_dac` sit outside them and are absent) at the installed version it lists which
exported generics have a method on that type, which land on a shared interface
implementation, and which land on an interface fallback. It is not hand-written.
`install_skills` generates it by introspecting the MicroscopeControl.jl version
installed in the downstream environment, so it matches the pinned tag, not `main`
and not this skill's prose; on method *existence* the map wins over any prose.
Read it before calling anything on a device you have not used in this session.
Labels as in `mc-system-design`: a guarantee names the version it was checked at, or
the suite group that checks it; a limitation is a shortfall as of the version it
names; a policy is a recommendation. The statements about what the generated map
contains are asserted against a map the suite generates, so they follow the package
(suite: statements).

## What the map can and cannot tell you

| The map tells you | The map cannot tell you |
|---|---|
| that a method for this exact type exists (device-specific), so the call will not hit a stub | that the method **does** anything: `stopmotion(::MCLStage)` is device-specific in the map, and its whole body is `@error "STOP MOTION NOT IMPLEMENTED"` (executed: logs the error, returns `nothing`) |
| that dispatch lands on a shared interface implementation (the panels) | that the shared implementation works for this device: `gui(::Stage)` reads `stage.stagelabel`, which the Sim stages lack, so `gui(SimStage3d())` throws (a `FieldError` on Julia 1.12 and later, an `ErrorException` on 1.11) although the map files it as inherited |
| that a name resolves only to an interface fallback, so the call will throw or return silently | what the method returns, in what units, with what side effects: `capture` returns an enum on `SimCamera` and a frame on `DCAM4Camera`, both device-specific |
| the signatures that exist for a name on this type | which **fields** the device has; the map has no field information at all. `references/gui-fields.md` beside this file catalogs the fields the shared panels read |

Behavior comes from the skill text (`mc-acquire`, `mc-system-design`'s
`references/driver-caveats.md`, `mc-extend`) or from the source, never from the
map. The map answers "will this dispatch to code written for this type?"; it
does not answer "will this work?".

## What bites first

**[guarantee, 0.2.7-DEV]** Every generic in the package resolves for every device of its interface. A stage
always has a `move` method, a camera always has a `getdata`, every device under `AbstractInstrument` has
`initialize`, `shutdown`, `export_state` and `gui`. (`MLSLM` and `Triggerscope4`, which sit outside it, do not:
see "What the map does and does not show about lifecycle methods".) **Resolving is not
implementing**, and implementing is not working (the `MCLStage` row above). The
interface files define fallback stubs that `error("... not implemented for
<Type>")`, so `hasmethod` says true and the call raises at runtime. The map exists
so you find out before the call, not on the instrument.

## The three groups

Each device section (`### SimCamera`, `### DCAM4Camera`, ...) under its interface
heading (`## Camera`, `## Stage`, `## LightSource`, `## DAQ`, `## Attenuator`,
`## SLM`, `## TRIG`, `## BeamSteerer`) lists exported generics in up to three groups:

| Group | Meaning | Example (SimCamera, 0.2.7-DEV) |
|---|---|---|
| **Device-specific** | A method whose first argument is this concrete type. Real driver code. Each signature is listed, so `sequence(DCAM4Camera, Real)` and `sequence(DCAM4Camera)` both appear. | `getdata(SimCamera)`, `initialize(SimCamera)` |
| **Inherited (shared implementation)** | Dispatch lands on a method written against the interface type that does real work for every device. Today that is the interface `gui`, the camera GUI helpers, and nearly all of a `BeamSteerer`'s API (`setvoltage`, `setangle`, `gridscan`, the lifecycle), written once against `BeamSteerer`. | `gui(Camera)`, `start_live(Camera)` |
| **Interface fallback (not a device implementation)** | **[guarantee, 0.2.7-DEV]** Dispatch lands on the package's own interface-level fallback, not on code written for this device. The map's own note says it: most such fallbacks raise an error naming the type, a few return silently. The label promises "not this device's code", not "throws". | `setexposuretime!(Camera)`, `setroi!(Camera)` |

The third group is the reason the map exists: `setroi!(cam)` on a `SimCamera`
compiles, dispatches and reaches the fallback (which in this case throws). On a
`DCAM4Camera` the same name is device-specific and pushes the ROI to the hardware.
Same call, different group, different outcome. Which fallbacks throw and which
return silently is a property of the fallback's source file, so when it matters,
check with `which` (below) and read the method it names.

The quoted headings, entries and the note under the third heading are copied from the map
that `install_skills(mktempdir())` generates at 0.2.7-DEV, and the suite checks that
the headings and entries named here are in a map it generates (suite: statements). If your installed map
prints these differently, the map is right and this prose is stale.

## What the map does and does not show about lifecycle methods

The lifecycle generics `initialize`, `shutdown` and `gui` have their fallbacks on
`AbstractInstrument`; `export_state` additionally has a `Camera`-level stub. The map
lists whichever fallback dispatch actually reaches, under the interface-fallback
heading, **named by the declaring type**. Read from the file generated by
`install_skills(mktempdir())` at 0.2.7-DEV, `ThorCamCSCCamera`'s
fallback group is:

```
- `initialize(AbstractInstrument)`
- `setroi!(Camera)`
- `settriggermode!(Camera)`
```

**[guarantee, suite: statements]** From 0.2.7, `export_state(::ThorCamCSCCamera)` is concrete: it is device-specific in the map and the fallback group has no `export_state(Camera)` entry. (On 0.2.6 and older the group had that entry as well.)

So a name under the fallback heading means the device does not implement it, and the
type in parentheses tells you which stub you will hit (for these two, both throw).
`SimCamera`'s fallback group in the same file is `setexposuretime!(Camera)`,
`setroi!(Camera)`, `settriggermode!(Camera)`; its lifecycle methods are all
device-specific.

**[limitation, 0.2.7-DEV]** The remaining blind spot is **arity**. A device is filed as device-specific for a
name as soon as *any* method of that name takes the concrete type, and the other
arities are then not examined, so an entry names a signature the generator found and
not necessarily the one you are about to call. The case that exposed this was
`TCubeLaser`: up to v0.2.2 its only `export_state` was `export_state(::TCubeLaser,
sth)`, the map listed that and nothing else, and the 1-arg `export_state(laser)` every
lifecycle loop calls fell through to the throwing `AbstractInstrument` stub.
**[limitation, fixed in v0.2.3]** — `export_state(::TCubeLaser)` exists and
`which(export_state, Tuple{TCubeLaser})` lands on it. v0.2.3 kept the 2-arg method
as a deprecated forwarder; **[guarantee, 0.2.7-DEV]** 0.2.5 keeps it (deprecated, removed
at the next breaking release), so `hasmethod(export_state, Tuple{TCubeLaser,Any})`
is still true and an installed map lists both signatures. The blind spot is a property of the generator
rather than of that driver, and an installed map generated against an older pinned
tag still shows the old signature. A current example: the generator's inherited
check asks about the 1-arg tuple only, so a 2-arg generic whose only method is on an
abstract intermediate (`setpower(::DiodeLaser, ::Float64)`, the deprecated forwarder in open loop and refusal in closed loop, and
`setlevel!(::DiodeLaser, ::Float64)`, the shared implementation) does not appear in a
`TCubeLaser` or `SimDiodeLaser` section at all. When the listed signature is not the
one you are calling, check the exact tuple with `hasmethod`/`which`.

**[guarantee, 0.2.7-DEV]** Parametric devices are listed once, under the bare name
(`### TCubeLaser`), and a method written against one instantiation is printed with
it: `setcurrent!(TCubeLaser{ConstantCurrent}, Float64)`,
`setoutputpower!(TCubeLaser{ConstantPhotocurrent}, Float64)`. A method written
against the bare type (`light_on(TCubeLaser)`) serves both modes. The generator
walks the type tree to its non-abstract leaves, so drivers beneath the abstract
intermediate `DiodeLaser` are listed under `## LightSource`.
**[limitation, 0.2.7-DEV]** `InteractiveUtils.subtypes` is one level deep: downstream code that
enumerates lights with `subtypes(LightSource)` gets `DiodeLaser` in place of
`TCubeLaser` and `SimDiodeLaser`, silently. Walk to the leaves
(`isabstracttype(S) ? recurse : keep`), as the map generator and `test/contract.jl` do.

**[limitation, 0.2.7-DEV]** `MLSLM` and `Triggerscope4` sit outside the `AbstractInstrument` hierarchy (`SLM`
and `TRIG` are `abstract type ... end` with no supertype). A lifecycle name missing
from their sections is a plain `MethodError`, not a fallback: `MLSLM` has no
`initialize`, `shutdown` or `gui`; **[guarantee, 0.2.7-DEV]** its `export_state` returns cached configuration attributes only. **[limitation, 0.2.7-DEV]** `Triggerscope4` has `initialize`
and `shutdown` but no `export_state`.

One entry where the fallback neither throws nor implements anything, both
signatures run on `MLSLM()` (**[guarantee, suite: statements]**, executed):

| Call | Behavior | Where the map puts it |
|---|---|---|
| `displayimage(slm)` | empty body, returns `nothing`; no error, no effect | `displayimage(SLM)` under the interface-fallback heading; this is one of the "return silently" cases the heading's note warns about |
| `displayimage(slm, phase::Matrix{Float64})` | throws `setfield! fields of Types should not be changed`: the body assigns to the abstract type `SLM.phase` instead of the instance | not listed separately; a bug in the interface file, not a contract stub |

Do not write code that expects a `not implemented` error from either form.

## Checking at the REPL

The map is a snapshot. To check a specific call against the loaded package, ask
where dispatch lands and whether that is the concrete type:

**[guarantee, suite: apimap]** The suite runs both fences below and asserts every `# -> ` value.

<!-- mc-test: apimap -->
```julia
using MicroscopeControl

# false from 0.2.5: the 2-arg light_on stub was removed (up to v0.2.x it was true
# for every LightSource and landed on a throwing stub)
hasmethod(light_on, Tuple{TCubeLaser,Float64})
# -> false

# resolves, but lands on the DiodeLaser-level method: on ConstantCurrent a deprecated
# forwarder to setcurrent!, on ConstantPhotocurrent a refusal naming setoutputpower! / setlevel!
which(setpower, Tuple{TCubeLaser{ConstantCurrent},Float64}).sig
# -> Tuple{typeof(setpower), DiodeLaser, Float64}

# mode-specific: a driver method exists only on the instantiation for that mode. hasmethod is
# true on the other mode too, because it finds the throwing DiodeLaser stub; which(...).sig shows it
hasmethod(setcurrent!, Tuple{TCubeLaser{ConstantPhotocurrent},Float64})
# -> true
which(setcurrent!, Tuple{TCubeLaser{ConstantPhotocurrent},Float64}).sig
# -> Tuple{typeof(setcurrent!), DiodeLaser, Float64}
which(setcurrent!, Tuple{TCubeLaser{ConstantCurrent},Float64}).sig
# -> Tuple{typeof(setcurrent!), TCubeLaser{ConstantCurrent}, Float64}

# real driver code from v0.2.3 (up to v0.2.2, the throwing stub); Tuple{TCubeLaser,Any}
# is the deprecated forwarder, kept in 0.2.5
which(export_state, Tuple{TCubeLaser}).sig
# -> Tuple{typeof(export_state), TCubeLaser}

which(getdata, Tuple{SimCamera}).sig            # real driver code
# -> Tuple{typeof(getdata), SimCamera}

which(gui, Tuple{SimCamera}).sig                # shared implementation
# -> Tuple{typeof(gui), Camera}
```

A one-line predicate for "implemented on this type", the same one `test/contract.jl`
in the upstream repo uses:

<!-- mc-test: apimap -->
```julia
has_specific(f, T, args...) =
    hasmethod(f, Tuple{T, args...}) &&
    Base.unwrap_unionall(which(f, Tuple{T, args...}).sig).parameters[2] === T

has_specific(initialize, SimCamera)                               # -> true
has_specific(initialize, ThorCamCSCCamera)                        # -> false
has_specific(setpower, SimLight, Float64)                         # -> true
has_specific(setpower, TCubeLaser, Float64)                       # -> false   # lands on the DiodeLaser method
has_specific(light_on, TCubeLaser)                                # -> true    # mode-shared, on the bare type
has_specific(setcurrent!, TCubeLaser{ConstantCurrent}, Float64)   # -> true    # mode-specific
```

The `unwrap_unionall` matters from 0.2.5: a `where`-method has a `UnionAll`
signature whose `.parameters` throws. Pass the bare `TCubeLaser` for a mode-shared
method and the instantiation for a mode-specific one; `has_specific(setcurrent!,
TCubeLaser, Float64)` is false because no method is written on the bare type.

For `gui` the right question is "does dispatch avoid the `AbstractInstrument`
stub", since the interface-level `gui` is the intended shared implementation:
`which(gui, Tuple{T}).sig.parameters[2] !== AbstractInstrument`.

## The `gui` alias line

The map header states that `gui` is also exported as `attenuator_gui`,
`laser_488_gui`, `laser_561_gui`, `nidaq_gui`, `red_laser_gui` and `tr_light_gui`.
These are the same `Function` object, imported under a second name by individual
drivers so the name is exported alongside the driver. They add no methods. Call
`gui(dev)`; the aliases exist for backwards compatibility only and are not listed
per device.

## Arity traps the map makes visible

- **[guarantee, 0.2.7-DEV]** `light_on` takes the light only. Up to v0.2.4 the interface
  declared `light_on(::LightSource, ipower::Float64)`, which no driver implemented
  and which threw for every light; 0.2.5 replaced it with a 1-arg stub, so the 2-arg
  call is now a plain `MethodError`. What `light_on` writes on the DAQ voltage lights
  is in `mc-system-design`'s `references/driver-caveats.md`, "DAQ voltage-light state".
- **[guarantee, 0.2.7-DEV]** `setpower` on a `DiodeLaser` (`TCubeLaser`, `SimDiodeLaser`)
  resolves to the `DiodeLaser` method: on a `ConstantCurrent` laser it forwards to
  `setcurrent!` (mA) with a deprecation warning (`Base.depwarn`, shown only under
  `Pkg.test` or with `--depwarn=yes`); on a `ConstantPhotocurrent` laser it
  throws and names `setoutputpower!` (mW at the laser output) and `setlevel!`
  (unit-free `0..1`). It is unchanged on
  the other lights. None of this shows in the map (the 2-arg blind spot above).
- `move` takes `Float64` positions. `move(stage, 1, 2, 3)` with integers is a
  `MethodError`, not a stub error.
- The SmarAct `MCS2Stage` has `move(MCS2Stage, Float64, Float64[, Float64])` in
  micrometers in the map. Its `move!` (picometers, `Vector{Int64}`) is no longer
  exported and is reachable only as
  `MicroscopeControl.HardwareImplementations.MCS2Stage_mod.move!`.

## Refreshing

**[guarantee, 0.2.7-DEV]** The map is regenerated on every `install_skills()` call. After moving the pinned
tag in your `Project.toml`/`Manifest.toml`, run `install_skills()` again from the
downstream repo root. The manifest hash check will refuse to overwrite a locally
edited map; pass `install_skills(force=true)` if you edited it and want the
regenerated one. Do not hand-edit the map; edit the pin and reinstall.
