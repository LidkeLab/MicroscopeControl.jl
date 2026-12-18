---
name: mc-testing
description: Validate a composed MicroscopeControl.jl instrument's behavior and failure handling without hardware -- what a system test must establish, which simulator or fake serves each claim, matching dimensionality and adapting where semantics differ, running headless under xvfb, and stating what hardware acceptance must still establish; activates for "test", "simulate", "no hardware", "headless", "CI", "acceptance", or "does it work on the instrument".
---

# mc-testing

The simulators are a means, not the subject. A system test establishes
something about *your instrument*: that it comes up and goes down in the right
order, refuses unsafe requests, records what it did, and fails visibly. Choose
the simulator or fake that lets you assert that, then write down what the test
did **not** prove, because that is the hardware acceptance list. Labels as in
`mc-system-design`: a guarantee names the version it was checked at, or the suite
group that checks it; a limitation is a shortfall as of the version it names; a
policy is a recommendation. What is marked with a suite group is asserted by that group
of `test/skill_examples.jl`, which `test/skills.jl` runs in its own Julia process,
under `xvfb-run -a` with the package's other tests; this file's marked examples are
the `testing` group.

## What to establish, with what, and what remains

| Claim about the system | Establish it with | Still unproven afterwards |
|---|---|---|
| every device the system holds has its **own** `initialize`/`shutdown`/`export_state` method, so no lifecycle call lands on the throwing `AbstractInstrument` stub | the dispatch check below, on the *hardware* types too (it needs no hardware) | that the method works: dispatch establishes method selection only. A concrete method can throw on the hardware path (`initialize(::Triggerscope4)` opens the serial port with `LibSerialPort.open`, which throws on a missing port; traced), log and return (`initialize(::PIStage)` `@error`s and leaves `connectionstatus == false`), or do nothing useful (`stopmotion(::MCLStage)` logs `STOP MOTION NOT IMPLEMENTED` and returns `nothing`; executed). The check does catch the fourth case, a missing method: `ThorCamCSCCamera` has no `initialize`, so dispatch reaches the throwing stub |
| `initialize` rolls back what it opened when a later device fails, including devices claimed at construction | Sim devices plus a bare `struct Broken <: LightSource end` whose stubs throw, and a fake that is "open" from its constructor (`mc-system-design`, worked example) | that a real SDK's failure surfaces as an exception rather than an `@error` and a normal return, which most drivers do (`mc-extend`, section 1) |
| the camera is used single-owner and single-acquisition: one blocking acquisition at a time, `set_state` refused in flight, and a camera whose `camera_ok` does not say it stopped, whose stop threw, or whose acquisition threw, is unavailable until rebuilt | `SimCamera`, and a fake camera whose read or cleanup fails and whose `abort` works, throws, returns with the capture still running, returns with an error recorded, or throws after clearing its flag (`mc-system-design`'s `FailingCam`) | frame timing, trigger behavior, buffer lifetime; how a real Hamamatsu camera and `dcamapi.dll` answer (the `DCAM4Camera` methods of `read_sequence`, `stop_camera!`, `camera_ok` and `live_started` run against the fake DCAM SDK, not a camera), and the cameras not covered at all (DCx, CSC, and Andor SDK3, whose `capture`, `sequence`, `getdata`, `live` and `getlastframe` the fake `atcore` runs but which has no `read_sequence`, `stop_camera!`, `camera_ok` or `live_started` method) (`mc-acquire`, "Finite ordered sequence"); and nothing about stopping early, because the drivers' own tasks are not all returned (`mc-system-design`, Decision 3) |
| the saved record names what is missing | a child whose `export_state` throws, through `save_h5`, read back | that hardware attributes are readbacks rather than cached requests |
| array shapes and the `(H, W, N)` convention survive to the file | `SimCamera` with a non-square `roi` (`CameraROI(1, 1, 64, 32)` gives `(32, 64)`) | that the vendor buffer was converted correctly: test `CameraInterface.rowmajor_to_yx` on a non-square array whose values encode row and column, with and without a stride wider than the width (`mc-acquire`); `SimCamera` returns random pixels, so its shape is all it can show |
| ordering and units of a z-stack | `SimStage3d` (`move` writes `targ_*`, `getposition` copies to `real_*`) | motion time, settling, range limits, direction sign |
| the shared panels open for every device | `gui(dev)` under `xvfb-run -a` for cameras, lights and stages, the Sim stages included (see below) | that a button's command does on hardware what the panel shows |

## What bites first: the load needs a display

`using MicroscopeControl` pulls in GLMakie, and every panel (`gui(dev)`) opens a window.
**[limitation, 0.2.7-DEV]** Observed with GLMakie 0.13.17 and GLFW 4.0.1, on a headless Linux box
(executed with `DISPLAY` and `WAYLAND_DISPLAY` unset) the load succeeds with a warning that GLFW fell back to its
NULL platform, and the first window fails:

```
Warning: GLFW found no usable windowing platform and fell back to its NULL platform. ...
GLMakie cannot show a window without a display server. Use `visible = false`, `colorbuffer`, or `save` for headless rendering.
```

With an older GLFW the load itself failed, during GLFW initialization (`X11: The DISPLAY environment variable is
missing`; seen at 0.2.0), and upstream CI still starts a virtual display for the whole job because, as its workflow
says, GLMakie needs an X display even to precompile. Run every Julia process that loads the package and opens a
panel under `xvfb-run -a` (`-a` picks a free display, so parallel jobs do not collide); upstream's suite does
exactly this.
Serial-port and vendor-SDK drivers are loaded, not opened, at `using` time, so a
machine with no hardware or DLLs loads the package fine.

## The simulated devices, and what they do not simulate

| Type | Constructor | Key fields and defaults |
|---|---|---|
| `SimCamera` | keyword, all defaulted | `exposure_time=0.1` (s), `roi=CameraROI(1, 1, 1024, 1024)`, `sequence_length=10`, `capture_mode=LIVE`, `is_running=false` |
| `SimStage3d` / `SimStage2d` / `SimStage1d` | `Base.@kwdef` | `dimensions=3/2/1`, `range_*=(0, 100)`, `real_*=0.0`, `targ_*=0.0`, `connectionstatus=false`, `label` |
| `SimLight` | keyword | `properties=LightSourceProperties("mW", 0.0, false, 0.0, 100.0)` |
| `SimDiodeLaser{M}` (since 0.2.5) | keyword: `TCubeLaser`'s mode, loop and closed-loop keywords with the same requirements, none of its hardware keywords, and model keywords of its own (below); its default `properties` are labeled `"mA"`: `mode` defaults to `ConstantCurrent()`; in `ConstantPhotocurrent` also `wa_calibration`, `tia_range`, `tec_stabilised`, `properties` and `max_current` are required, and the ramp and lock keywords are stored but not simulated | `threshold_current` and `max_current` (mA, open loop) as its docstring gives them, `min_current=0.0`, `efficiency=1.2` (mW/mA above threshold), `responsivity=1/wa_calibration` (calibration starts true); fault fields `pd_blocked`, `responsivity_drift`, `tia_range_A` (the simulated DIP switch), `tia_over_fault`, `tia_under_fault`, `key`, `interlock`; `log` |

All implement `initialize`, `shutdown`, `export_state` **[guarantee, 0.2.7-DEV]**. There is no
simulated DAQ, attenuator, Triggerscope or SLM; for those, write a fake behind
the driver's transport (the `FakePort` pattern in `mc-extend`'s
`references/driver-scaffold.md`) or a system-level stand-in.

Honestly, per device (executed):

- **SimCamera.** Every frame is `rand(UInt16, roi.height, roi.width)`: no image
  content, no exposure scaling, no trigger behavior, no `camera_format`
  coupling (the ROI may exceed the sensor). `getlastframe` sleeps
  `exposure_time`; `getdata` has no `sleep` in its body. What `sequence`,
  `getdata` and `abort` do in a sequence is in `mc-acquire`'s per-driver
  table ("Finite ordered sequence"). **`capture` returns the enum it
  set (`SINGLE_FRAME`), not a frame.** `setexposuretime!`/`setroi!`/
  `settriggermode!` throw. The live-view buffer race in `mc-acquire` cannot
  happen here.
- **SimStage3d/2d/1d.** `move` writes `targ_*`; `getposition` copies `targ_*`
  into `real_*` and **returns the last assignment, a scalar** (`3.0` after
  `move(s, 1.0, 2.0, 3.0)`), not the documented tuple; read `real_*`. No motion
  time, no range enforcement (`move(stage, 1e6, 0.0, 0.0)` succeeds), servo and
  drift flags are stored only. `home` zeroes `real_*` but not `targ_*`. Every
  call logs a status line at `@debug` level, so nothing reaches stdout. `move` is `Float64`-only.
- **SimLight.** (`modulator = nothing` by default, and it takes a modulator like the diode twin.) `setpower` writes `properties.power` with no clamp;
  `light_on`/`light_off` toggle `is_on`; `initialize` turns it **on**,
  `shutdown` off. 2-arg `light_on(light, power)` is a `MethodError` from 0.2.5
  (up to v0.2.x it hit a throwing interface stub). `SimLight` is a plain
  `LightSource`, so it is **not** the simulator for a `TCubeLaser`.
- **SimDiodeLaser** (since 0.2.5). The simulator for any `DiodeLaser` system: the
  same abstract type as `TCubeLaser`, so a field typed `::DiodeLaser` takes either.
  **[guarantee, 0.2.7-DEV]** (checked once against the fake Kinesis SDK) it is not a
  drop-in twin. It shares `TCubeLaser`'s mode, loop and closed-loop keywords, the
  validation the two share (`check_diode_config`; the TCube's own checks are below),
  and `loop_status`'s field names, but `below_threshold` is
  `missing` while `threshold_current` is `NaN` (`TCubeLaser`'s default) and a `Bool`
  once it is set (the Sim's default is a number). It takes none of the hardware
  keywords (`daq`, `daq_device`, `ao_channel`, `laser_color`,
  `controller_max_current`, `max_setcurrent`, `max_setpoint`, `drive_current`,
  `task_mod`), so a `TCubeLaser` construction line with its serial removed can
  throw a `MethodError`. Its `export_state` attribute names are a subset of
  `TCubeLaser`'s: the TCube adds `serialNo`, `laser_color`, `daq_device`,
  `ao_channel`, `controller_max_current`, `max_setcurrent`, `max_setpoint` and
  0.2.4's `min_current`, `max_current`, `power`, `power_unit`, `min_power` and
  `max_power`, so a record check written against the Sim misses them.
  **[guarantee, suite: testing]** In power mode the TCube's constructor also refuses
  a `tia_range` that is not one of the TLD001's DIP-switch ranges, and a calibration
  reference whose indicated power is above `properties.max_power`; the Sim's makes
  neither check, so a configuration the Sim accepts can still throw an
  `ArgumentError` on the instrument. Build the `TCubeLaser` from the same keywords
  in the system test too: its constructor touches no hardware.
  **[guarantee, 0.2.7-DEV]** every command and read throws before `initialize` and
  after `shutdown` (traced; the suite checks a command and a read before, and
  `light_on` after); power-mode `initialize` refuses on a missing key or interlock
  or a `tia_range_A` that differs from `tia_range`, and sets the clamp to
  `max_current` (traced). **[guarantee, suite: testing]** The rest of this item, to
  "Not modeled", is asserted. The model is three lines: `P = efficiency *
  max(0, I - threshold_current)`; photocurrent `= responsivity * (1 +
  responsivity_drift) * P / 1000`; in power mode the loop settles instantly at
  the setpoint or at the clamp (`saturated`). `pd_blocked = true` drives the
  current to the clamp; a nonzero `responsivity_drift` moves the true power while
  `indicated_output_power` stays put. The setpoint uses the TLD001's round-down
  encoding, so `pd.photocurrent_requested` differs from the request as on hardware.
  `sim.log` records every call as a `(verb, value)` tuple, **reads as well as
  commands** (`(:read, :loop_status)`), so a test can assert that something issued
  neither: e.g. `empty!(sim.log); gui(sim); @test isempty(sim.log)`.
  `MicroscopeControl.HardwareImplementations.SimulatedDiodeLaser.true_output_power(sim)`
  is the model's true mW at the laser output: a **test oracle only**, not
  exported and not an interface generic; compare it with
  `indicated_output_power` to test what your system does when the calibration
  is wrong. Not modeled: settling dynamics (only an optional real `sleep` via
  `settle_s`), Kinesis polling, thermal behavior, and the controller's MOD IN register, settle window and confirm
  (a `modulator = ...` is accepted, and `initialize`, `light_on`, `light_off` and the level setters follow the modulator
  convention against it; see `mc-extend`).

Good for: dispatch, composition, lifecycle order, state round trips,
`export_state`/`save_h5` tree shape, array shapes, refusal logic. Not good for:
timing, SDK error paths, buffer lifetimes, hardware limits, units.

## One constructor, two backends: match dimensionality, adapt semantics

**[policy]** Type the struct fields by interface and decide the backend in one
place. **[limitation, 0.2.7-DEV]** the swap is not free: interface subtypes share dispatch,
not behavior (`mc-system-design`, Principle 6). Two rules make it honest:

1. **Match dimensionality.** `PIStage` is two-axis (`dimensions = 2`,
   `move(stage, x, y)`), so its simulator is `SimStage2d`, not `SimStage3d`. A
   3-axis Sim would let `move(stage, x, y, z)` pass in tests and hit the throwing
   `Stage` fallback on the instrument.
2. **Adapt where semantics differ, in one tested place.** `capture` returns an
   enum on `SimCamera` and the frame on `DCAM4Camera`/`ThorcamDCXCamera`
   (traced, `mc-acquire`). Code that does `frame = capture(cam)` works on one
   and not the other, so the system owns a `snap` that hides it.

Executed:

<!-- mc-test: testing -->
```julia
using MicroscopeControl
const MC = MicroscopeControl

mutable struct Rig <: AbstractSystem
    cam::Camera
    stage::Stage           # two-axis on this instrument; the Sim MUST be two-axis too
    laser::LightSource
end

function Rig(; simulate::Bool = get(ENV, "RIG_SIMULATE", "false") == "true")
    if simulate
        Rig(SimCamera(exposure_time=0.01, roi=CameraROI(1, 1, 64, 32)), SimStage2d(), SimLight())
    else
        Rig(DCAM4Camera(), PIStage(), CrystaLaser())   # placeholder for your constructors; not executed here
    end
end

# The adapter, one place that knows capture's return value differs per driver: `mc-acquire`'s `snap` (the capture
# contract), defined once there and used as is, so it refuses a camera marked unknown here too.
```

The hardware branch is not side-effect free the way the Sim branch is:
`DCAM4Camera()` opens the camera and `CrystaLaser()` runs NI-DAQ discovery at
construction (`mc-system-design`, `references/driver-caveats.md`). Set
`RIG_SIMULATE=true` in the test environment and the whole
`initialize`/acquire/`export_state`/`shutdown` path runs with no hardware.

## Tests, executed against `Rig(simulate=true)`

The tests below call the system's own verbs, which `AbstractSystem` does not supply (its fallbacks log an error and
return `nothing`), so the system defines them first. This is the whole of what the rest of this section assumes:

<!-- mc-test: testing -->
```julia
MC.initialize(r::Rig) = (initialize(r.cam); initialize(r.stage); initialize(r.laser); r)
MC.shutdown(r::Rig)   = (shutdown(r.laser); shutdown(r.stage); shutdown(r.cam); nothing)
MC.export_state(r::Rig) = (Dict{String,Any}("system" => "Rig"), nothing,
    Dict{String,Any}("cam" => export_state(r.cam), "stage" => export_state(r.stage), "laser" => export_state(r.laser)))
```

The dispatch check is upstream's own (`test/contract.jl`): ask where dispatch
lands and fail if it is the throwing stub. It works on hardware types without
hardware, so run it against **both** branches:

<!-- mc-test: testing -->
```julia
using Test
has_specific(f, T, args...) =
    hasmethod(f, Tuple{T, args...}) && which(f, Tuple{T, args...}).sig.parameters[2] === T

@testset "devices satisfy the lifecycle contract" begin
    for T in (SimCamera, SimStage2d, SimLight,          # Sim branch
              DCAM4Camera, PIStage, CrystaLaser)         # hardware branch: types only, nothing constructed
        @test has_specific(initialize, T)
        @test has_specific(shutdown, T)
        @test has_specific(export_state, T)
        @test which(gui, Tuple{T}).sig.parameters[2] !== AbstractInstrument
    end
end
```

All 24 assertions pass for these six types (**[guarantee, suite: testing]**). Substitute your instrument's
types; today the same loop fails for `ThorCamCSCCamera` (`initialize`;
**[guarantee, 0.2.7-DEV]** since 0.2.7 its `export_state` returns cached settings), naming the device that would throw during `shutdown` before it
does. `TCubeLaser` failed the `export_state` assertion too until **v0.2.3**, whose
`export_state(::TCubeLaser)` is the 1-argument method that was missing; the old
`export_state(::TCubeLaser, sth)` stays as a deprecated forwarder in
0.2.5 (removed at the next breaking release). An
installed copy of this skill older than v0.2.3 still lists `TCubeLaser` as
failing.

For a parametric `DiodeLaser` (`TCubeLaser`, `SimDiodeLaser`), pass the **bare**
type for the lifecycle and other mode-shared methods, and the instantiation for
a mode-specific one: `has_specific(setcurrent!, TCubeLaser{ConstantCurrent},
Float64)`. **[guarantee, 0.2.7-DEV]** from 0.2.5 upstream's own check unwraps `UnionAll`
signatures (`Base.unwrap_unionall(m.sig).parameters[2]`); the plain
`.sig.parameters[2]` above throws on a `where`-method, so use the unwrapped form
if your loop can reach one. **[limitation, 0.2.7-DEV]** if you build the type list with
`subtypes(LightSource)`, it contains `DiodeLaser`, not `TCubeLaser` or
`SimDiodeLaser`; walk to the non-abstract leaves instead.

Behavioral tests on top, executed:

<!-- mc-test: testing -->
```julia
@testset "acquisition through the adapter" begin
    rig = Rig(simulate=true); initialize(rig)
    @test size(snap(rig.cam)) == (32, 64)                 # (H, W): roi height 32, width 64
    @test size(read_sequence(rig.cam, 5)) == (32, 64, 5)   # mc-acquire's per-driver reader, through with_camera
    shutdown(rig)                                          # MC.shutdown(::Rig), defined above
end

@testset "two-axis stage stays two-axis" begin
    rig = Rig(simulate=true)
    move(rig.stage, 1.0, 2.0)
    @test (rig.stage.targ_x, rig.stage.targ_y) == (1.0, 2.0)
    # Julia dispatches on the RUNTIME type, SimStage2d. No 3-arg `move` exists for it, but the
    # interface fallback `move(::Stage, ::Float64, ::Float64, ::Float64)` does match, so the call
    # lands there and throws ErrorException("move not implemented for SimStage2d"), not a MethodError.
    @test_throws ErrorException move(rig.stage, 1.0, 2.0, 3.0)
end

@testset "state file tree names its children" begin
    rig = Rig(simulate=true); initialize(rig)
    attributes, data, children = export_state(rig)         # MC.export_state(::Rig), defined above
    fn = joinpath(mktempdir(), "state.h5")
    wait(save_h5(fn, (attributes, data, children)))         # save_h5 is @async; wait before reading
    MC.HDF5.h5open(fn, "r") do h
        @test Set(keys(h["Main"])) == Set(["cam", "stage", "laser"])
    end
    shutdown(rig)
    @test rig.laser.properties.is_on == false
end
```

For rollback, refused `set_state` during acquisition, a recorded missing child
and an observable shutdown failure, run the `Bench` example in
`mc-system-design` as a testset; it executed there with the outcomes tabulated.
The Sim stages write nothing to stdout; their status lines go through `@debug`, shown only
when debug logging is enabled for `MicroscopeControl` (`JULIA_DEBUG=MicroscopeControl`).

## GUI smoke tests: possible for the Sim cameras, lights and stages

**[guarantee, suite: testing]**: `gui(SimStage1d())`, `gui(SimStage2d())` and `gui(SimStage3d())` open a window
titled with the stage's `label` (the shared stage panel takes its title from `StageInterface.panel_title(stage)`, which
returns `stagelabel` unless the type has its own method, as the Sim stages do), and `gui` of a `ThorCamCSCCamera`
opens titled with its byte-vector `unique_id` as text up to the first NUL. Build that camera positionally for such a
test: its keyword constructor opens the Thorlabs SDK and a camera.
Each `gui` call returns a `GLMakie.Screen`, whose `config.title` is the window title. So an "every panel
opens" smoke test can be written against the simulated stages, `gui(SimCamera())` and `gui(SimLight())`, as well as
`gui(PIStage())`, `gui(MCLStage())` and `gui(MCS2Stage())` with no hardware attached, because those
constructors are pure. **Fixed in 0.2.1:** `gui(::LightSource)` used to call
`setpower(light, 0.5)` on open (executed against a fake-transport light,
before the fix); opening **the shared light panel** is now observably
read-only. That is the scope of the fix: it says nothing about the other
panels, and `gui(::DAQ)` in particular still queries `showdevices` and
`showchannels` at construction. (`test/gui.jl` is the upstream regression
test: it snapshots `export_state(dev)` before and after `gui(dev)` for every
Sim device, and additionally opens the light panel on a recording light whose
`setpower`/`light_on`/`light_off` log every call, asserting the log is empty.
The state snapshot alone cannot catch the defect, because the widgets now
initialize from the device's own values.) From 0.2.5 `test/gui.jl` does the same
for the `DiodeLaser` panels with `SimDiodeLaser` in both modes: `empty!(sim.log)`,
open the panel, assert the log is still empty. **[guarantee, 0.2.7-DEV]** opening
`current_panel`/`power_panel` issues no command and **no read** (the readout
waits for Read or Poll); a system test can use the same `log` check on its own
panels and menus. One remaining fact for a GUI test: the camera panel
uses `capture`'s return value as the frame, so "Start Capture" misbehaves on
`SimCamera`. Test the panels you can; list the rest under hardware
acceptance.

## CI recipe

Upstream's `.github/workflows/CI.yml` (Ubuntu):

```yaml
- uses: julia-actions/setup-julia@v3
  with:
    version: ${{ matrix.version }}
- name: Start virtual X display
  run: |
    sudo apt-get update
    sudo apt-get install -y xvfb
    Xvfb :99 -screen 0 1280x1024x24 &
    echo "DISPLAY=:99" >> "$GITHUB_ENV"
- uses: julia-actions/julia-buildpkg@v1
- uses: julia-actions/julia-runtest@v1
  with:
    prefix: xvfb-run -a
```

Both halves matter: the background `Xvfb :99` plus `DISPLAY` covers
precompilation in `julia-buildpkg`, the `xvfb-run -a` prefix covers the test
process. Add `RIG_SIMULATE: "true"` to the job `env`. Pin MicroscopeControl.jl
as `mc-system-design`'s "Before anything" says (a release's tag, named by the
`Installed from` line; for a `-DEV` install, the commit the instrument was tested
with, from its Manifest or its checkout) and rerun `install_skills()` after moving
the pin, so the API map matches what CI tests against.

## What hardware acceptance must still establish

**[policy]** Write this list into the instrument repo and tick it on the instrument,
because nothing above touches it:

- each device's `initialize` leaves it *usable*, not just returned
  (`connectionstatus`, a position readback, a real frame, non-empty channel
  lists on the DAQ-backed lights);
- units, direction signs and range limits on every axis; ROI origin convention
  and exposure unit on the camera (`mc-acquire`, per-driver table);
- timing: settling after `move`, `sequence` completion, live-view stop order
  (`mc-acquire`), and that a failed acquisition's `abort` leaves the SDK in a
  state the next acquisition can use (the Sim cannot show this). (Opening a
  light panel no longer commands power as of 0.2.1, so that is no longer a
  hardware-acceptance item — see the GUI smoke test section above.)
- SDK failure paths: **[guarantee, 0.2.7-DEV]** (since 0.2.7) DCAM4 exposure/ROI read-backs throw; other DCAM4 acquisition errors
  can return `nothing`. DCx failures can return `nothing`;
  **[guarantee, 0.2.7-DEV]** (since 0.2.7) CSC capture and sequence reads throw on timeout, while `getlastframe` returns `nothing`;
- **[guarantee, 0.2.7-DEV]** (since 0.2.7) stage exports attempt a position read without motion; check `position_fresh` rather than
  assuming every saved position was freshly measured. Disconnected stages/channels and failed reads warn and retain cached values;
- shared-connection ownership: two attenuators on one `Triggerscope4`, and that
  `shutdown(att)` means 0 V, full transmission, on an LCC1620;
- that saved attributes are readbacks where you assumed they were.

Record device, firmware, pinned tag and the date beside each tick; upstream
does not track hardware verification.
