# Hardware checks

One script per driver, each turning the checks that a merged pull request left owed on the device into one command
that a person, or a session, runs at the instrument's computer. The scripts run from a checkout of this repository
(`main`), so the instrument's own repository keeps the version of MicroscopeControl it pins. None of them is part of
`Pkg.test`, and nothing under `test/hardware/` commands a device from the test suite.

## Running a script

On the computer the instrument is attached to, in a checkout of `main`:

```
julia --project=<the checkout> -e 'using Pkg; Pkg.instantiate()'     # once per checkout
julia --project=<the checkout> test/hardware/<script>.jl key=value ...
```

Arguments are `key=value` pairs. A script run with no arguments, or with a wrong one, prints what it needs and exits
with status 1, with no stack trace; on a computer with no device and no vendor library, every script ends that way.
Where a step needs a second thread, add `-t 2` before the script's name; the script says so in the line of the step
that did not run.

Each step prints one line:

- the step's result, with the numbers and units it measured, marked `PASSED`;
- `FAILED`, with what was expected and what was seen, or `FAILED ERROR` with the error on one line (no stack trace);
- `NOT RUN`, with the reason (an argument was not given, one thread, a scene with too little structure, no answer
  from the person). A step that did not run does not fail the script.

The driver's own `println` lines ("Starting sequence", "red_laser is on") can appear between step lines; the driver's
warnings and errors go to standard error. Later steps run after a failed one where they can, and the device is shut down at the end whatever happened. The script
exits with status 1 if any step failed, and 0 otherwise.

The top of each script says exactly what it commands: which stage moves how far, which light turns on at what level
and for how long, and what the person must have in place. A step that moves a stage or lights a source runs only when
its argument is given, and a script that cannot start without moving a stage or lighting a source has a required
argument that says so. A tolerance or a time limit is an argument with a default, named in the script's header with its
reason; the printed line carries the measured number and the limit. A step that needs a person (reading a power
meter, pressing a panel button, unplugging a cable) asks one question and reads one line; where an input wired to an
output can answer instead, an optional argument uses the wire.

## Where a run is recorded

The last block a script prints (between the two `-----` lines) holds the UTC date and time, the Julia version and
operating system, the MicroscopeControl version and commit, the vendor library's version and the device's model and
serial as the driver reports them, and every step's line again. The person pastes it into the instrument archive's
`BINDING.md` for that model, under `manuals/<Manufacturer>/<model>/` (see "Instrument documentation archive" in
`CLAUDE.md`). It is never committed to this repository: the serial number, the instrument and the measured numbers
belong in the archive.

## The scripts

| Script | Checks | Commands | Steps | Merged change |
|---|---|---|---|---|
| `dcam4.jl` | a Hamamatsu camera, `DCAM4Camera` | opens camera `camera`; takes frames at the full sensor and at regions; sets the exposure to 12.5, 100 and 250 ms; switches the trigger source to external and back; nothing else moves or lights | the first captures of a session; a forced timeout and the readout it names; `capture` after the timeout; `capture` and `getdata` during `live`; a 100-frame `sequence`; a reader thread across `abort`, `live`, `sequence` and `capture`; the time per frame, full sensor and region, at three exposures; rows padded by the camera; two cameras in one process (`second=`); a long exposure under garbage collection (`long_exposure=`, `-t 2`, Julia 1.12 or later); no readout-time warning | 75, 85, 87 |
| `pi_stage.jl` | a PI C-867 stage, `PIStage` | **moves the stage in every run** (it needs `reference=yes`): `initialize` references both axes (the stage drives to its reference); with `move=<mm>` it moves X by that amount and back and sends one target beyond the travel | `initialize` and how long it took; `getposition` equals the position `initialize` read, and the targets equal it; the travel range; with `move=`: the move and back, and the refusal of a target past the travel; `shutdown` leaves the object disconnected; a second `initialize` | 89, 94 |
| `mcl_stage.jl` | a Mad City Labs Nano-Drive, `MCLStage` | `initialize` reads; with `step=<um>` it opens the three-axis panel and the person presses the X step once | `initialize`; the position of each axis as read (a reading slightly below zero is printed as it is); the range; with `step=`: X moves by the step and Y and Z stay; `shutdown`; a second `initialize` takes a handle | 85, 112, 120 |
| `tcube_modin.jl` | a Thorlabs TLD001, `TCubeLaser` on its MOD IN input from an `NIDAQModulator` | **turns the laser on**, per loop (`open_max_current=`, or `wa=` `tia=` `closed_max_current=` `max_power=`); sweeps the NI output from 0 V to `vmax` | the output is armed by a control source set while it was off; dark at 0 V; a straight line from zero over the sweep, with the table, slope, intercept and largest deviation; the readings settle after a step (limit 0.5 s); the setpoint register shows the step (limit 1 s) | 90 |
| `daq_lights.jl` | `CrystaLaser`, `VortranLaser` or `DaqTrLight` on NI lines | **turns the light on**; writes 0 V, the level you give and the enable line; asks the person to unplug and replug the NI device; starts a second Julia process | `setpower` while off gives no light; `setpower` then `light_on` puts the level on the line; `light_off` with the device unplugged throws and the record still says on; `light_off` after the replug; a light left lit goes dark at `initialize` in a new process; with `light2=`, `lights_off` with one device unplugged still darkens the other | 94 |
| `nidaqmx.jl` | NI-DAQmx through `MicroscopeControl.NIDAQmx` | reads only, unless `ao=` and `write=` are both given | the library and its version, the devices, the channels of one device, analog and digital reads, counter reads, one analog write | NI-DAQmx layer |

The column "Merged change" lists the pull requests whose owed checks the script's steps turn into commands; each step's
line names nothing but what it did and saw.

## What the stand-in test covers

`test/hardware_scripts.jl`, included from `runtests.jl`, loads each script without running it, builds its device on
the stand-in the driver's own tests use (the fake DCAM, GCS2, Madlib and Kinesis libraries, and a DAQ stand-in
written for it), and runs the script's check. For each script it asserts a passing run, in which every step prints
one line and the check returns true, and failing runs, each with one fault put into the stand-in so that the step
meant to catch it prints `FAILED` and the check returns false. It also asserts the `NOT RUN` cases. It does not run a
second Julia process, a cable that is really unplugged, a person pressing a button, or the real timing of a camera, a
stage or a laser, and says nothing about a vendor library or the device. A step that passes there has shown that the
check can fail and can pass; only a run at the instrument shows that the driver works.

## The test group

`test/test_groups.toml` declares the folder as the lab layout's `Hardware` group, which requires `TEST_HARDWARE=1`.
`record_tests.jl` never runs it (it posts the `lab/tests` status without the `Hardware` group), and this package does
not use the lab's `runtests.jl`, so a script in this folder is picked up by nothing but `hardware_scripts.jl`.
