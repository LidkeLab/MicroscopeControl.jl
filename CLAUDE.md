# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build and Test Commands

```bash
# Run all tests
julia --project -e 'using Pkg; Pkg.test()'

# Run tests with coverage
julia --project -e 'using Pkg; Pkg.test(coverage=true)'

# Run specific test interactively (useful for debugging)
julia --project -e 'using MicroscopeControl, Test; @testset "Simulated Camera" begin cam=SimCamera(); @test initialize(cam)===nothing end'

# Load package in REPL for development
julia --project -e 'using Pkg; Pkg.instantiate(); using MicroscopeControl'

# Install as development package
julia -e 'using Pkg; Pkg.develop(url="https://github.com/LidkeLab/MicroscopeControl.jl.git")'
```

### Testing policy: local first, CI as confirmation

**Run the full local suite before every push.** CI is confirmation, never the
first signal that a change works. Actions minutes are a shared, finite
resource, and a workflow re-run is not a cheap way to find out whether code
compiles.

```bash
# the gate, before any push
xvfb-run -a julia --project -e 'using Pkg; Pkg.test()'

# before a release, or when touching anything version-sensitive, also run the
# OLDEST supported version, which CI no longer runs on pull requests
xvfb-run -a ~/.julia/juliaup/julia-1.11*/bin/julia --project -e 'using Pkg; Pkg.test()'
```

What CI actually runs, deliberately thin (`.github/workflows/CI.yml`):
- **pull request**: one Julia version, the version-bump check, no docs build,
  and nothing at all when the change touches only `docs/`, `README.md`,
  `CHANGELOG.md`, `CLAUDE.md` or `LICENSE`.
- **push to `main` / tags**: the full version matrix, coverage upload, and the
  docs build — once, where the tag is actually cut.
- Full signal on a branch without opening a pull request:
  `gh workflow run CI.yml --ref <branch>`.

Batch fixups into one push rather than pushing each review round separately;
every push to an open pull request starts a fresh run.

Tests use simulated devices only (`SimCamera`, `SimStage3d`/`SimStage2d`/`SimStage1d`, `SimLight`, `SimDiodeLaser`) plus a fake Kinesis SDK (`test/tcube_fake_sdk.jl`) that the real `TCubeLaser` driver runs against, and a recording NI-DAQmx stand-in (`test/nidaqmx_fake.jl`) that `MicroscopeControl.NIDAQmx` and the `NIdaq` driver run against - no hardware required. A new driver's tests go in their own file under `test/` (for example `test/tcube_laser.jl`, `test/coherent_sapphire.jl`), included from `test/runtests.jl` with one `include` line; a few older sets are still inline there. GLMakie needs a display: run under `xvfb-run -a` on a headless Linux box (CI does this). The scripts in `test/hardware/` do command a device and are not part of the suite: nothing includes them except `test/hardware_scripts.jl`, which builds every device on a stand-in.

### Hardware checks, and when a driver change is done

The lab's instrument repositories, one per microscope, load this package. Each pins a tag or a commit of its own
choosing, so a merge into `main` reaches an instrument only when that repository moves its pin. This repository
cannot see those pins: ask the instrument's session.

A driver change merges on the simulated suite. It is done when its check has run on the device. The checks are the
scripts in `test/hardware/`, one per driver, run at the instrument's computer from a checkout of `main` (the
instrument's own pin does not move): `julia --project=<checkout> test/hardware/<driver>.jl key=value ...`.
`test/hardware/README.md` lists them. A pull request that changes a driver adds or changes the step that checks it,
in that driver's script, instead of a list of checks owed in its description. `test/hardware_scripts.jl` runs every
script's check on the driver's stand-in, with a passing run and failing runs that each inject one fault, so a script
is tested before it reaches an instrument; that test shows a check can fail and can pass, not that the driver works.

The record of a run is the block a script prints last, pasted into the instrument archive's `BINDING.md` for that
model (`manuals/`, below). The changelog and a pull request say only whether a change has run on a device and on what
kind of device, never the date, the computer, a serial number or a measured number.

A package module may take a name from another package module only when the owning module exports it or declares it `public`
there (a `public` in an enclosing module does not count): `test/package_doors.jl`'s "Package doors" testset reads the code
of every method the package defines (the world age `runtests.jl` records right after `using MicroscopeControl`), the types in
signatures, the supertypes and fields of the package's types, and every name a module imports or aliases, and fails on any
other reach. The helpers a driver author may rely on (for example `LightSourceInterface.status_snapshot`,
`CameraInterface.rowmajor_to_yx`, `StageInterface.export_position`) are `public` in the module that owns them, not exported,
with a docstring that says what they promise; a new cross-module helper gets a `public` line and a docstring. The NI-line
lights' calls of 12 `NIDAQcard` helpers are listed in the testset, by light, until the three lights become one module. The
walk needs Julia 1.12 or later (it is skipped on 1.11); the test's header comment says what it cannot see.

## Architecture

MicroscopeControl.jl uses a **three-layer architecture** leveraging Julia's multiple dispatch:

```
┌─────────────────────────────────────────────────────────────┐
│  MicroscopeControl.jl (main module)                         │
│  Re-exports all types and functions for user convenience    │
├─────────────────────────────────────────────────────────────┤
│  hardware_interfaces/          │  hardware_implementations/ │
│  Abstract types + contracts    │  Concrete device drivers   │
│  - CameraInterface             │  - SimulatedCamera, DCAM4  │
│  - StageInterface              │  - SimulatedStage, PI, MCL │
│  - LightSourceInterface        │  - SimulatedLight, TCube,  │
│    (+ DiodeLaser)              │    SimDiodeLaser           │
│  - DAQInterface                │  - NIDAQcard (on NIDAQmx)  │
│  - SLMInterface                │  - OK_XEM (FPGA)           │
│  - AttenuatorInterface         │  - LCC1620                 │
├─────────────────────────────────────────────────────────────┤
│  NIDAQmx (public submodule, names not re-exported)          │
│  All of NI's NI-DAQmx C API, generated, + a Julia layer     │
└─────────────────────────────────────────────────────────────┘
```

`MicroscopeControl.NIDAQmx` (`src/hardware_implementations/nidaq/nidaqmx/`) is NI's whole NI-DAQmx C API: raw
wrappers generated by Clang.jl from NI's header (`libnidaqmx.jl`, generated, never hand-edited; regenerate with
`gen/nidaqmx/generator.jl`, which has its own environment, and never commit NI's header), and the Julia layer moved
in from DAQmx.jl (tasks `DAQTask{K}`/`AITask`..`COTask`, channels, timing, reads and writes, `DAQmxError`). Raw names
are public, not exported; the layer's names are exported from `NIDAQmx` but not re-exported by MicroscopeControl.
Loading makes no NI call. Its tests run against `test/nidaqmx_fake.jl`, which replaces the raw wrappers.

### Core Pattern

All hardware inherits from `AbstractInstrument` (defined in `instrument.jl`):
- `initialize(device)` - setup hardware connection
- `shutdown(device)` - close hardware connection
- `export_state(device)` - returns `(attributes::Dict, data, children::Dict)` for HDF5 serialization
- `gui(device)` - open a GUI control panel for the device

Interfaces define method signatures with throwing `error("<name> not implemented for $(typeof(...)))")` stubs (see `test/contract.jl`'s "Interface Contract" testset). Implementations provide concrete methods that dispatch on the device type.

### Data Persistence

`h5_file_saving.jl` provides `save_h5(filename, state_tuple)`, where `state_tuple` is the `(attributes, data, children)` tuple returned by `export_state` (not the device itself). It runs on an `@async` task and returns that `Task`; `wait` it before reading the file. The synchronous form is `save_attributes_and_data(filename, group, attributes, data, children)`; `save_h5` calls it with `group = "Main"`. Children are further `(attributes, data, children)` tuples, written recursively as HDF5 groups.

### Adding New Hardware

1. Create directory under `hardware_implementations/your_device/`
2. Create `types.jl` with struct inheriting from interface type (e.g., `Camera`, `Stage`, `LightSource`)
3. Create `interface_methods.jl` implementing required interface functions
4. Add module to `HardwareImplementations.jl`
5. Re-export types/functions in main `MicroscopeControl.jl`

### Key Interface Methods

**Camera**: `capture`, `live`, `sequence`, `abort`, `getlastframe`, `getdata` (exposure and ROI are set through the `exposure_time` and `roi::CameraROI` fields)

**Stage**: `move`, `getposition`, `getrange`, `stopmotion`

**LightSource**: `setpower`, `light_on`, `light_off`

**DiodeLaser** (`<: LightSource`; `TCubeLaser{M}`, `SimDiodeLaser{M}` with `M` = `ConstantCurrent` or `ConstantPhotocurrent`, fixed at construction by `mode=`, default `ConstantCurrent()`): `setcurrent!` (mA, `ConstantCurrent` only), `setoutputpower!` (mW at the laser output, `ConstantPhotocurrent` only), `setlevel!` (0..1 of the declared range, both), `measured_current`, `measured_photocurrent`, `indicated_output_power`, `loop_status`, `regulation_mode`, `supported_modes`. `setpower` is deprecated on a `DiodeLaser`: on `ConstantCurrent` it forwards to `setcurrent!` (mA) after a `Base.depwarn` (silent unless `--depwarn=yes`; under `--depwarn=error` it throws before forwarding), on `ConstantPhotocurrent` it throws. Mode-shared methods are written against the bare `TCubeLaser`, mode-specific ones against `TCubeLaser{ConstantCurrent}` / `{ConstantPhotocurrent}`; never a `where M` method on a generic `test/contract.jl` checks. `subtypes` is one level deep, so the contract test and API map walk to the leaves (`device_types`). Closed-loop calibration and the 642 nm rig's measured facts: `src/hardware_implementations/tcube_laser/CALIBRATION.md`.

**DAQ**: `showdevices`, `showchannels`, `createtask`, `setvoltage`, `readvoltage`, `deletetask`

**Attenuator**: `setdrivevoltage`, `getdrivevoltage`, `settransmission`, `gettransmission`, `set_calibration!`

**BeamSteerer** (`Galvo`, `EOD`, each over a `SteeringBackend`: `TriggerscopeBackend` or `DAQmxBackend`): `setvoltage`, `getvoltage`, `setangle`, `getangle`, `zeroaxes`, `gridscan`; `EOD` adds `setcrystalvoltage`/`getcrystalvoltage` (no crystal ceiling: pass explicit DAQ-volt limits). The device API, lifecycle and `gui` are written once against `BeamSteerer` in `shared_methods.jl` (not `interface_functions.jl`, which holds only the backend contract's throwing stubs), so the contract test accepts lifecycle methods on the interface type for this interface only. A backend implements `write_voltages!`, `openbackend!`, `closebackend!`, and optionally `backend_limits`.

### GUI Components

Each interface has optional `gui.jl` with GLMakie-based control panels. Access via `gui(device)`.

### C Library Bindings

Hardware implementations use `ccall` for vendor SDKs:
- `dcam4_camera/dcamapi*.jl` - Hamamatsu DCAM4
- `ids_camera/peak.jl` - IDS peak comfortC (vendor facts in `ids_camera/BINDING.md`)
- `pi_n472/functions_GCS2.jl` - PI GCS2 protocol
- `tcube_laser/tcubeapi.jl` - Thorlabs TCube
- `ok_xem/functions_okFP.jl` - Opal Kelly FrontPanel
- `nidaq/nidaqmx/libnidaqmx.jl` - National Instruments NI-DAQmx (generated, untyped arguments: pass a `String`,
  `Vector` or `Ref` and let `ccall` root it, never `pointer(...)`), used through `MicroscopeControl.NIDAQmx`
- `mcl_stage/*.jl` - Mad City Labs NanoDrive
- Serial devices (CrystaLaser, Vortran, Triggerscope) use `LibSerialPort`

Rules at the `ccall` boundary, learned from the C-867 servo bug (v0.1.1), the
N-472 connect string that worked only by accident of `filter`, and the N-472
`stopmotion` that never worked:
- A `Ptr{Cchar}` argument (GCS2 axes lists, USB descriptions) gets a Julia
  `String`, which is always NUL-terminated. Never a `Vector{UInt8}` with the
  zeros filtered out, and never a `Vector{String}`; join axes with a space first.
- A GCS2 `BOOL*` argument is 32-bit (`Cuint`/`Cint`), one element per axis,
  never `UInt8`.
- Set a driver's `connectionstatus` only after the connect call's return value
  is checked, and clear it and the device id in `shutdown`, so a failed or
  closed object can be initialized again and a stale id cannot close another
  object's connection.

The test suite must never command attached hardware. Driver tests replace the
vendor wrappers with a recorder (`test/tcube_fake_sdk.jl`,
`test/pi_n472_fake_sdk.jl`, `test/nidaqmx_fake.jl`), so they run on every machine and never reach a DLL.

### Camera Image Data Convention

The lab's image layout (decision 0040: `conventions/image-layout.md` in the admiral repo; restated in
`docs/src/conventions.md`). **Convention:** an image is a column-major `[y, x]` array, a stack `(ny, nx, nframes)`
(`(H, W, N)`), a camera map `(ny, nx)`, with `[1, 1]` at the top left, so `data[row, col]` = `data[y, x]`. The only
transposes are at a device boundary: camera in (the driver), display out, devices out. Tests use non-square images.

**At DLL boundary (the driver):** C SDKs return row-major buffers, possibly with padded rows. Convert once, in the
driver, with the shared `CameraInterface.rowmajor_to_yx(buf, width, height; stride)`, where `stride` is the SDK's
row length in elements (`rowbytes` divided by the bytes per pixel):
```julia
# WRONG: reshape(buffer, (W, H)) - Julia reads column-first, data is transposed
# CORRECT: rowmajor_to_yx(buffer, W, H; stride) -> (H, W), padding dropped
```

**Display (Makie image/heatmap):** Both `image()` and `heatmap()` map dim1→x, dim2→y. For `(H, W)` data:
```julia
# Both work the same way:
image(permutedims(data); axis=(yreversed=true,))    # W→x, H→y, origin top-left
heatmap(permutedims(data); axis=(yreversed=true,))  # W→x, H→y, origin top-left
```

**Saving (HDF5):** No transform needed if getdata follows convention. Save `(H, W, N)` directly. `save_h5` stamps
every dataset of two or more dimensions with `dimension_order = "y,x"` / `"y,x,frame"` and
`dimension_order_convention = "column-major (Julia/MATLAB); C-order tools list it reversed"` (files from 2026-01-29 to
the change carry `"HW"` / `"HWN"`; readers elsewhere keep accepting both).

### Claude Code Skills

`skills/` holds the sources for Claude Code skills that `install_skills()`
copies into a downstream repo's `.claude/skills/` (see `src/skills.jl` and
the README's "Claude Code skills" section). `list_skills()` reads the
directory, so adding a skill is adding a directory with a `SKILL.md`; only
`test/skills.jl`'s expected-name list needs a matching edit. The five skills
are `mc-system-design` (entry point; design and composition), `mc-extend`
(diagnose, report/work around, implement an interface, define an interface),
`mc-acquire`, `mc-testing` and `mc-api-map` (whose `references/gui-fields.md`
is hand-written and tracked, unlike the generated map). Every architectural
statement in a skill is labelled as an
existing guarantee, a current limitation, or a recommended system policy;
keep that discipline when editing them. `mc-api-map`'s
`references/api-map.md` is generated at install time by introspecting the
loaded module and must never be committed; the repo-tracked `references/`
directory holds only the `.gitkeep` placeholder and the hand-written
`gui-fields.md`.

### Work in Progress

Some hardware modules are commented out in `MicroscopeControl.jl` while under development:
- `MCLMicroPositioner` - Mad City Labs microdrive positioner

### Versioning

This package is 0.x and not yet registered; install a pinned tag per the README's Installation Notes. Versions follow lab decision 0033.

**`main` is the development branch.** Its `Project.toml` carries the next
version with `-DEV`: after `vX.Y.Z` is tagged, the next pull request sets
`X.Y.(Z+1)-DEV`. Every pull request goes into `main` and leaves that version
alone, unless it breaks an interface, in which case it raises it to
`X.(Y+1).0-DEV`. A release is one pull request that drops `-DEV` and writes
the `CHANGELOG.md` section; `.github/workflows/TagOnMerge.yml` tags its merge
`vX.Y.Z` when a passing `lab/tests` record covers that commit's tree
(decision 0009), and otherwise fails and says why. It skips every `-DEV`
merge. CI's "Version bumped" check runs on every pull request
(`.github/scripts/versions.py`): against a `-DEV` base the version may stay
or rise but never fall, and against a released base it must rise.

A release branch exists only for a safety backport: when `main` has moved on
to a breaking version and a rig pinned to the previous series needs a fix,
cut `release-X.Y` from that series' last tag, merge the fix into it with a
pull request that raises `Z`, and merge the same fix into `main`.
`[limitation]` TagOnMerge watches `main` only, so a backport's tag is cut by
hand, after checking the same `lab/tests` coverage.

What the numbers mean (decision 0033): before 1.0, in `0.Y.Z` **raising `Z` is any non-breaking change, new features included, and raising `Y` is an interface break** -- `0.2.4 -> 0.3.0` declares a break and `0.2.4 -> 0.2.5` a compatible release, which is also how Julia's `^0.2` compat bound reads them. A break is anything that lets working downstream code behave differently: a signature, an export, or what a call returns or throws. A bug fix that changes behavior only on a path that was already broken is not a break. Config types are built by keyword (lab decision 0035): adding a field with a default is not a break, and a positional argument's meaning never changes (add a keyword and deprecate the old form instead). Runs on hardware are not recorded in this repo: `test/hardware/` holds the checks, and the record of a run is in the instrument archive (see "Hardware checks" above). The merge gate is the local suite (see "Testing policy" above) plus `test/contract.jl`'s "Interface Contract" testset, which guards the no-ambiguous-exports and core-method invariants described above; CI confirms it on a reduced matrix.

## Instrument documentation archive (`manuals/`)

`manuals/` is a **local-only symlink** to the lab-wide instrument archive on
the NAS — vendor manuals, SDK headers, API references and the driver-facing
notes that explain why a binding is the way it is. It is gitignored and must
**never** be committed: git stores a symlink as a mode-120000 blob, and on a
Windows rig without the symlink privilege that checks out as a text file
containing the path, which is worse than nothing. Each clone makes its own.

```bash
# Linux (any of the four hosts)
ln -sfn /mnt/nas/lidkelab/Projects/lab_instruments manuals
```
```bat
REM Windows rig, from the repo root. Needs an elevated prompt, OR Developer
REM Mode enabled once (Settings > Privacy & security > For developers).
mklink /D manuals \\192.168.1.21\lidke-lrs\Projects\lab_instruments
```

`[limitation]` The junction form, `mklink /J`, does **not** work here: junctions
resolve only to local volumes, so a UNC target fails. `/D` is required, and it
is the one step in this arrangement that needs a privilege — once per rig, not
once per clone. This has not been run on either rig yet; if `/D` is refused,
say so rather than reaching for a mapped drive letter, which differs between
user sessions and services.

Nothing else is required — no environment variable and no shell profile edit.
If `manuals/` is absent, make it with the line above.

Layout is manufacturer first, then model: `manuals/Thorlabs/TLD001/`,
`manuals/Hamamatsu/C11440-22CU/`, with shared vendor SDKs under
`manuals/<Manufacturer>/SDK/<sdk-id>/`. Start at `manuals/INDEX.md`; the rules
for adding anything are in `manuals/README.md`.

Within a model directory, `source/` is the vendor original, verbatim and never
renamed, and `docs/` is the working copy with a predictable name. A
`BINDING.md`, where one exists, is the distillate a driver author actually
needs — for example `manuals/Thorlabs/TLD001/BINDING.md` records that a Kinesis
C++ boolean must be *passed* as a 4-byte `Cuint` but *read back* as a 1-byte
`Bool`, which this package got wrong twice in opposite directions.

`[policy]` When a driver's behaviour turns on a vendor fact -- a struct layout,
an ABI width, a scaling constant, a status bit -- record it in that model's
`BINDING.md` and cite the document in `source/` it came from. Three of the four
defects in v0.2.3 were found by a rig holding hardware rather than by review,
because the vendor fact was not written down anywhere a reviewer could check.
