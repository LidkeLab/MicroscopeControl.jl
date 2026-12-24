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

Arguments are `key=value` pairs, and every one is read before a device is opened. Four scripts need arguments to start
at all, because they move a stage, light a source or set an output in every run: `pi_stage.jl` (`reference=yes`), `tcube_modin.jl`
(`serial=`, `channel=`, `vmax=` and one loop), `daq_lights.jl` (`light=`, `channel=`, `level=`) and `triggerscope.jl`
(`port=`, `dac=`). Two open their
device with defaults and need none: `dcam4.jl` (camera 0) and `mcl_stage.jl` (the first Nano-Drive). A script run
with a wrong argument, or without one it needs, prints what it needs and exits with status 1, with no stack trace; on
a computer with no device and no vendor library, every script ends with status 1.
Where a step needs a second thread, add `-t 2` before the script's name; the script says so in the line of the step
that did not run.

Each step prints one line:

- the step's result, with the numbers and units it measured, marked `PASSED`;
- `FAILED`, with what was expected and what was seen, or `FAILED ERROR` with the error on one line (no stack trace);
- `NOT RUN`, with the reason (an argument was not given, one thread, a scene with too little structure, no answer
  from the person). A step that did not run does not fail the script.

The driver's own `println` lines ("Starting sequence", "red_laser is on") can appear between step lines; the
driver's warnings and errors go to standard error. Later steps run after a failed one where they can, and the device
is shut down at the end whatever happened, each device in its own `try`: a shutdown, light-off or stage close that
throws is a failed step with its own line, and the script exits with status 1. Ctrl-C arrives as an interrupt of the
running step, the same closing actions run (a cable that is still unplugged is asked about first), and the script
exits with status 1 and no stack trace; no signal is masked. A Ctrl-C that lands in the closing actions may have
stopped a switch-off before its write, so they run again from the first, up to five times in all. After them, a
failed step `closing actions` says so when a light or the laser may still be on, or the PI stage may still be
moving, by the driver's own record, and what to do about it; it is also printed when a Ctrl-C stopped all five
tries. `[limitation]` The real Ctrl-C test is skipped on Windows, so the switch-off on Ctrl-C is untested there. The
interrupt is delivered when the vendor call that is running returns (a camera wait of several seconds, a stage move
that has begun), not before. The script exits with status 1 if any step failed, and 0 otherwise.

The top of each script says exactly what it commands: which stage moves how far, which light turns on at what level
and for how long, and what the person must have in place. A step that moves a stage or lights a source runs only when
its argument is given, and a script that cannot start without moving a stage or lighting a source has a required
argument that says so. A tolerance or a time limit is an argument with a default, named in the script's header with its
reason; the printed line carries the measured number and the limit. A step that needs a person (reading a power
meter, pressing a panel button, unplugging a cable) asks one question and reads one line; where an input wired to an
output can answer instead, an optional argument uses the wire. A yes or no question that gets anything else (a bare
Enter) is asked again, up to three times; a step whose question stays unanswered is `NOT RUN` with that reason.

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
| `dcam4.jl` | a Hamamatsu camera, `DCAM4Camera` | opens camera `camera`; takes frames at the full sensor and at regions; sets the exposure to 12.5, 100 and 250 ms; switches the trigger source to external and back; nothing else moves or lights | the first captures of a session; a forced timeout and the readout it names (against `readout=`); `capture` after the timeout; `capture` and `getdata` during `live`; a 100-frame `sequence`; a reader thread across `abort`, `live`, `sequence` and `capture`; the time per frame, full sensor and region, at three exposures (not below the exposure; the numbers are for a hand comparison); rows padded by the camera; two cameras in one process (`second=`); a long exposure under garbage collection (`long_exposure=`, `-t 2`, Julia 1.12 or later); no readout-time warning | 75, 85, 87 |
| `pi_stage.jl` | a PI C-867 stage, `PIStage` | **moves the stage in every run** (it needs `reference=yes`): `initialize` references both axes (the stage drives to its reference); with `move=<mm>` it moves X by that amount and back and sends one target beyond the travel | `initialize` and how long it took; `getposition` equals the position `initialize` read, and the targets equal it; the travel range; with `move=`: the move and back, and the refusal of a target past the travel; `shutdown` leaves the object disconnected; a second `initialize` | 89, 94 |
| `mcl_stage.jl` | a Mad City Labs Nano-Drive, `MCLStage` | `initialize` reads; with `step=<um>` it opens the three-axis panel and the person presses the X step once | `initialize`; the position of each axis as read (a reading slightly below zero is printed as it is); the range; with `step=`: X moves by the step and Y and Z stay; `shutdown`; a second `initialize` takes a handle | 85, 112, 120 |
| `tcube_modin.jl` | a Thorlabs TLD001, `TCubeLaser` on its MOD IN input from an `NIDAQModulator` | **turns the laser on**, per loop (`open_max_current=`, or `wa=` `tia=` `closed_max_current=` `max_power=`); sweeps the NI output from 0 V to `vmax` | the output is armed by a control source set while it was off; dark at 0 V; a straight line from zero over the sweep, with the table, slope, intercept and largest deviation; the readings settle after a step (limit 0.5 s); the setpoint register shows the step (limit 1 s) | 90 |
| `daq_lights.jl` | `CrystaLaser`, `VortranLaser` or `DaqTrLight` on NI lines | **turns the light on**; writes 0 V, the level you give and the enable line; asks the person to unplug and replug the NI device; starts a second Julia process | `setpower` while off gives no light; `setpower` then `light_on` puts the level on the line; `light_off` with the device unplugged throws and the record still says on; `light_off` after the replug; a light left lit goes dark at `initialize` in a new process; with `light2=`, `lights_off` with one device unplugged still darkens the other | 94 |
| `triggerscope.jl` | a Triggerscope 4, `Triggerscope4`, and an `LCC1620` on it | **every DAC output of the board may move, to its lowest voltage: nothing that a voltage could harm on any of them, nothing at all on output `dac`, every laser off**. It sends range commands, which by the source of one version of the firmware set the other outputs to their lowest voltage, and it sends output `dac` commands the board should refuse. Sets output `dac` to the 0-5 V range and to 0 to 1 V, and TTL output `ttl` low; opens the port, at which the board applies the ranges saved on its card to its outputs; with `program=yes` clears the program on the board and leaves one loop and a rising trigger; with `arm=yes` arms it for about 1 s, and **a trigger then could change every output: unplug TRIG 1** | the firmware line and how long the board needs after its port is opened; every accepted command is echoed with `!`, each line printed word for word with its time; how long a reply takes, against the driver's limit; what a refused command is answered; with `watch=`, whether a range command to one output moves another (a person reads a voltmeter twice); no line that nothing asked for; with `arm=yes`, whether a voltage is taken while the board is armed; the driver returns from an accepted command and throws for a refused one; the attenuator's `initialize`, a voltage, `shutdown`, and a voltage with the port closed | the check of the board's replies |
| `nidaqmx.jl` | NI-DAQmx through `MicroscopeControl.NIDAQmx` | reads only, unless `ao=` and `write=` are both given | the library and its version, the devices, the channels of one device, analog and digital reads, counter reads, one analog write | NI-DAQmx layer |

The column "Merged change" lists the pull requests whose owed checks the script's steps turn into commands; each step's
line names nothing but what it did and saw.

`nidaqmx.jl` is the check that existed before the others and was only moved here. It keeps its own output (one line per
step, `ERROR` and the error for a failed one), has no closing block to paste, and has no stand-in run: nothing in the
test suite loads it. The other six share `helpers/report.jl`.

## Owed checks that are not scripts

Four owed checks have no script: the DCAM4 per-call trace runs (`dcam_trace!`), which are for finding a hang, not for
passing; the ThorCam CSC offset region (a region at an offset that is not square, compared with the same region of a full
frame); the Meadowlark `Create_SDK` binding on its own library; and `ShutterTTL` on a shutter. They stay on the
checklist of the pull requests that left them owed.

## What the stand-in test covers

`test/hardware_scripts.jl`, included from `runtests.jl`, loads each script without running it, builds its device on
the stand-in the driver's own tests use (the fake DCAM, GCS2, Madlib and Kinesis libraries, the fake Triggerscope
port, and a DAQ stand-in written for it), and runs the script's check. For each script it asserts a passing run, in which every step prints
one line and the check returns true, and failing runs, each with one fault put into the stand-in so that the step
meant to catch it prints `FAILED` and the check returns false. It also asserts the `NOT RUN` cases, the argument
errors, the closing actions and a real Ctrl-C to a small script that uses the same entry. It does not run a second
Julia process for the restart step (the test stands in with a second light object), a cable that is really unplugged,
a person pressing a button, or the real timing of a camera, a stage or a laser, and says nothing about a vendor library
or the device. A step that passes there has shown that the check can fail and can pass; only a run at the instrument
shows that the driver works.

Steps with no failing run in that test (their failure line is read in the code, not shown):

- `dcam4.jl`: "trigger source back to internal", "sequence of 100 frames" (its frame count and size), "two cameras in one
  process".
- `pi_stage.jl`: "position after initialize", "second initialize" (its failure line).
- `mcl_stage.jl`: "range", "second initialize" (its failure line).
- `tcube_modin.jl`: "light_on at 0 V", "P7 sweep".
- `daq_lights.jl`: "initialize, then setpower while off" (a light that shines when it should not), "light_off after
  replug".

The stall injection of `dcam4.jl`'s long-exposure step runs only in a process with one thread, as `Pkg.test` starts
one; with more threads the test reports it skipped, because the ticker would run on another thread. The long-exposure
and reader-thread steps are run with the thread count passed as an argument, on whatever threads the test has.

## The test group

`test/test_groups.toml` declares the folder as the lab layout's `Hardware` group, which requires `TEST_HARDWARE=1`.
`record_tests.jl` never runs it (it posts the `lab/tests` status without the `Hardware` group), and this package does
not use the lab's `runtests.jl`, so a script in this folder is picked up by nothing but `hardware_scripts.jl`.
