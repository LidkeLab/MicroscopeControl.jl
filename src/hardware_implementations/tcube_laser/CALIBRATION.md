# Calibrating a TCube laser for closed loop (power mode)

A `TCubeLaser{ConstantPhotocurrent}` is commanded in **mW at the laser output**
with `setoutputpower!`. The controller cannot measure optical power: in closed
loop it holds the **monitor photodiode current** constant, and the driver turns
your mW into a photocurrent setpoint through two numbers you must supply:

| Number | Keyword | What it is | Where it comes from |
|---|---|---|---|
| W/A factor | `wa_calibration` | optical power at the laser output per amp of monitor photocurrent | measured with a power meter (this document) |
| Calibration reference | `ref_current_mA`, `ref_photocurrent_A` | an open-loop current and the photocurrent in A read at it, re-checked at the first `light_on` after every `initialize` | measured with the W/A factor (step 3b) |
| TIA range | `tia_range` | full scale of the photodiode amplifier, in A: `10e-6`, `100e-6`, `1e-3` or `10e-3` | the rear-panel DIP switch on the TLD001; `initialize` refuses to start if the controller reports a different one |

The conversion both ways is

    photocurrent_A = power_mW / 1000 / wa_calibration
    setpoint_word  = photocurrent_A / tia_range * 32767        (rounded down)
    power_mW       = reading_word / 32767 * tia_range * wa_calibration * 1000

Two more numbers are declared at construction and come from the same bench
session: `threshold_current` (mA, where the diode starts lasing) and
`properties.min_power` / `max_power` (mW, the range `setoutputpower!` accepts
and the endpoints of `setlevel!` and the panel slider).

## Where a calibration is kept

A calibration belongs to one controller, diode, photodiode range and measurement plane, so its numbers stay with the
instrument: in its own configuration and its log, never in this repository. Record together:

- the controller's model and serial number, and the photodiode range (`tia_range`);
- the W/A factor, the threshold current and the calibration reference (steps 2, 3 and 3b below);
- the measurement plane: read the power meter **before the fiber**, because the coupling into a fiber drifts;
- the verification table of step 5, commanded against measured power;
- the date, who measured it, and the power meter.

Constructing the laser with it (the numbers here are made up; use yours):

```julia
using MicroscopeControl

laser = TCubeLaser("00000000";
    mode              = ConstantPhotocurrent(),
    wa_calibration    = 150.0,     # W/A, step 3
    tia_range         = 1e-3,      # A, the rear-panel DIP switch
    tec_stabilised    = missing,   # true / false once known; `missing` is honest until then
    threshold_current = 60.0,      # mA, step 2
    # ref_current_mA = 90.0, ref_photocurrent_A = <measured>,  # step 3b; without it light_on warns
    max_current       = 120.0,     # mA, your diode's rating: programmed into the controller as the loop's clamp
    properties        = LightSourceProperties("mW", 0.0, false, 1.0, 50.0))  # [1 mW, 50 mW]: the 50 is max_power, your diode's rating

initialize(laser)            # checks key, interlock and the DIP switch; programs the clamp; never emits
setoutputpower!(laser, 20.0) # mW at the laser output
light_on(laser)
loop_status(laser)           # photocurrent, drive current, saturated / TIA flags
light_off(laser); shutdown(laser)
```

## Controller facts (TLD001)

What was seen on the controllers this driver has run on, where the vendor's documents are silent or say otherwise. Most
of it was seen on one controller only, so check it on yours. Facts the driver's docstrings also state are marked with
where.

- A plain `LD_SetMaxCurrentDigPot` is ignored: adjust mode (`LD_EnableMaxCurrentAdjust`) and a pause before leaving it are needed (driver: `set_digpot!`, `CLAMP_WAIT_S`).
- The header's potentiometer scale (`position * 220 / 255` mA) does not give the limit: the controller reports a limit well below it, in steps of about 0.83 mA, and the manual's figure of about 0.7 mA per step (p.28, p.38) does not match either. The limit readback is stable across fresh reads and is what the driver trusts; `DIGPOT_STEP_ESTIMATE_mA` keeps the header's 220/255 mA, the larger step, only to choose the next position, so moves approach `max_current` from below.
- The potentiometer position does not survive a controller power cycle; in closed loop `initialize` re-programs it every time and `light_on` re-checks it, and in open loop `initialize` lowers it when it is above `max_current`.
- The controller ignores a setpoint sent while its output is off and then runs on a stale stored setpoint, which can put the diode at its current limit; the setpoint read-back is stale with the output off (driver: `send_setpoint`).
- The photodiode UNDER-range flag can be set at low power while the loop regulates correctly; the driver warns and does not refuse.
- The photocurrent reading is signed, a few counts below zero with no light, and `0x8000` means over range (driver: `measured_photocurrent`).
- The controller answers one request behind: the first `LD_RequestStatusBits` after an enable returns the pre-enable bits, even 0.5 s later; readings behave the same (driver: `request_twice`).
- A setpoint jumped up from 0 over USB can lock the loop at one fixed power whatever is requested. For a low request that is well above it, about twice in the one case measured, and only the current clamp bounds it. It is intermittent, stepped setpoints have not locked, and the cause is not known (driver: `PhotodiodeLoop`'s `ramp_step_mW` field, `check_lock`).
- One USB write takes about 15 ms, so ramp pauses below about 10 ms do not go faster.
- The controller must be power-cycled when switching between the Kinesis application and this driver, in either direction (`LD_Open` error 2, or "load device failed" in Kinesis, until then).
- With a modulator on the rear MOD IN:
  - The controller keeps **one setpoint register**. A USB `LD_SetLaserSetPoint` sets it outright and takes the MOD IN voltage at that moment as the reference; a MOD IN change after it adds only its difference, and `LD_GetLaserSetPoint` reads the sum. So a USB 0 written at 0 V leaves the register at `V x scale`: absolute, with the DAQ's 0 V offset cancelled. A USB write while MOD IN holds a voltage absorbs that voltage. The driver therefore sends no USB setpoint but 0 (and the calibration reference) while the modulator holds a level.
  - A MOD IN change made within about a second of a USB setpoint write is **lost**, entirely or in part. Status and photocurrent reads do not cause it, and MOD IN changes alone were applied at every rate tried, up to 2 kHz. The driver waits `MOD_SETTLE_S` = 1.3 s between its USB zero and the first level, and confirms the register after.
  - The control source must include the external input (flag 2). A controller can come up at 5 (software + front potentiometer), where MOD IN is ignored; the knob adds its own offset, so the driver sets 3 (software + external), never 5 or 7. A source of 2 or 3 reads back as 1 although the input works, so the read-back cannot confirm the external flag, and a controller found at 3 is restored to 1. A source of 2 (external only) would skip the 1.3 s wait if the register were absolute, USB setpoints were ignored and a change right after the enable were applied; that is not established, so it is not used.
  - The scale is per laser, range and loop: 10 V is the photodiode's full scale in closed loop and about the controller's current limit in open loop. In closed loop it can be a third of the manual's `tia_range x wa_calibration` figure. W/A is not in the path; hence "MOD IN scale" below.
  - Check what your output can reach from base 0. In open loop 5 V is about half of the controller's current limit, which may be no more than the diode's threshold; a 0-10 V output reaches the limit. Not every DAQ has a 0-10 V analog-output range (a USB-6008 has none: DAQmx error -200077). From base 0 in closed loop small steps can be slow or dark.
  - The controller's own photocurrent and current readings lag the light by a few hundred ms after a MOD IN step: time the light on a detector, not on them.
- How the Kinesis application reaches a power setpoint was not determined (the C API has only `LD_SetLaserSetPoint`); a USB trace (Wireshark + USBPcap while it sets a power) would show whether a single write can work.


## The photodiode range (DIP switch) and the TIA gain

The photodiode signal goes through a transimpedance amplifier (TIA) whose range
-- 10 µA, 100 µA, 1 mA or 10 mA full scale -- is selected **only by the
rear-panel DIP switches**; software can read it (status bits `0x10`-`0x80`,
`loop_status(laser).tia_range_A`) but not set it. A separate TIA **gain**
calibration (`LD_FindTIAGain` in the Kinesis API) trims the amplifier on the
selected range.

The procedure, from the TLD001 Kinesis user manual (section "Photodiode Current
(IPD) Range", the front-panel set-up pages, and the software "Photodiode Tab";
ManualsLib manual 1891386, pages 18, 27, 28 and 46):

1. **Start on the 10 mA range**: "Initially always set the PD RANGE switches to
   the 10 mA range (all switches must be in the upwards, ON position)."
2. **The laser must be on** -- "otherwise the photocurrent will be zero". Run it
   at the highest current you intend to use, so the range covers your top power.
3. **Step the switches down, one range at a time**, "from a higher range towards
   the lower ranges, i.e. in the 10 mA -> 1 mA -> 100 uA -> 10 uA order", and
   watch the indication:
   - front panel, Photodiode Range parameter (reached with DISPLAY from the Max
     Laser Current parameter): **`Pdr H`** = over range, **`Pdr -`** = range OK,
     **`Pdr L`** = under range;
   - or in the Kinesis software, Settings > **Photodiode** tab, with "Enable
     Photodiode TIA Range Adjustment" ticked: adjust until the green **In Range**
     LED is lit.
   Stop on the most sensitive range that still shows OK.
4. **Then optimise the photodiode (TIA) gain** -- "an automated process performed
   internally by the unit", only after the range is set: front panel, next
   parameter after the range (DISPLAY), press **MODE** (the display shows `Pd oP`
   with a flashing dot, then the photocurrent); or **Optimize Amplifier Gain** on
   the Kinesis Photodiode tab. "Persist Settings to Hardware" saves it. This
   driver does not do either (the API call is `LD_FindTIAGain`).
5. **Re-measure the W/A factor on that range** (steps 3 and 5 of the procedure
   below). A W/A factor belongs to one range and one gain setting; do not carry
   an old one over.
6. Construct the laser with `tia_range` set to the range you chose;
   `initialize` refuses if the controller reports a different one.

Why the gain step matters here (Kinesis user guide 17874-D03, §3.3.8): in
closed loop the setpoint comes from a DAC, and "to enable the full range of the
DAC to be used, the photodiode current readings must be 'normalized', so that
the full range (i.e. maximum photocurrent) corresponds to the DAC full range.
The 'optimize current gain' button carries out this normalization." And from
the PC tutorial: "The photodiode range adjustment should be performed at maximum
laser drive current." So the reading's full scale is set by the gain
optimization, done with the diode at its current limit. A reading that clips far
below full scale points to a gain that no longer matches the range and diode,
for example one optimized on another range or at another current limit.
A photocurrent that stays at one value while the request changes can also be the
setpoint-jump lock ("Controller facts" above) and not the gain: check that first.
**Re-optimizing the gain changes the counts per mW, so the W/A factor must be
measured again afterwards**: a factor belongs to the gain it was measured with.

## When to recalibrate

The numbers belong to **this photodiode, this TIA range and this measurement
plane**. Recalibrate when any of these changes:

- the DIP switch is moved (`initialize` will refuse until `tia_range` matches;
  measure the W/A factor again on the new range rather than assuming it carries over);
- the diode, its mount or the photodiode is replaced or realigned;
- the plane you want to quote power at changes;
- the verification (step 5) drifts by more than you can accept;
- record a new calibration reference whenever the W/A factor is re-measured.

It is also worth re-running step 5 every few months: it takes minutes and tells
you whether the old factor still holds.

## Procedure

**Safety first.** Every step below emits. Follow the rig's laser rules, keep the
beam off the sample (park the SLM or close the shutters), and put the power
meter head **before the fibre coupler**, at the plane you will quote power at.
Let the laser warm up for about 15 minutes at a mid current before measuring:
the photodiode's responsivity changes with temperature.

All of steps 1–3 run in **open loop** (`ConstantCurrent`), where you command
the current and read the photocurrent, so nothing depends on a calibration you
do not have yet.

```julia
using MicroscopeControl
laser = TCubeLaser("00000000"; mode = ConstantCurrent(), min_current = 0.0, max_current = 120.0)   # your controller, your diode's rating
initialize(laser)
```

### 1. Choose the TIA range

The range must put the photocurrent well inside full scale at the highest power
you will use: not over range, and not so low that it is a few counts.

1. Set the DIP switch to the least sensitive range (10 mA) and power-cycle the
   controller if the manual asks for it.
2. Run the laser at the top of its operating range and read
   `s = loop_status(laser)`. Look at `s.tia_range_A`, `s.photocurrent_A`,
   `s.tia_over` and `s.tia_under`.
3. Step to the next more sensitive range (10 mA → 1 mA → 100 µA → 10 µA) until
   the reading is between roughly 30 % and 90 % of full scale with neither flag
   set. Use that range.

```julia
setcurrent!(laser, 110.0); light_on(laser); sleep(1.0)   # a few mA below max_current: see step 3
s = loop_status(laser)
(s.tia_range_A, s.photocurrent_A / s.tia_range_A, s.tia_over, s.tia_under)
light_off(laser)
```

### 2. Measure the threshold current

Sweep the drive current across and above the threshold, read the power meter at
each point, and fit a straight line to the points clearly above threshold. The
threshold is where that line crosses zero power. Choose `min_current` (open
loop) and `min_power` (closed loop) a little **above** threshold: at exactly the
threshold the diode is at the knee and emits almost nothing, and a `min_power`
the diode cannot reach makes the loop drive the current to the clamp.

### 3. Measure the W/A factor

At several currents above threshold, record the power meter and the photocurrent
together. W/A is the slope of power (W) against photocurrent (A); fit it through
the origin, since zero light should give zero photocurrent.

```julia
using Statistics
rows = NamedTuple[]
light_on(laser)
for I in 70.0:10.0:110.0                         # from above threshold to a few mA below max_current: the limit the
                                                 # controller ends up with is a little lower, and more is refused
    setcurrent!(laser, I)
    sleep(1.0)                                   # settle; the readings are polled every 50 ms
    s = loop_status(laser)
    (s.tia_over || s.tia_under) && @warn "TIA flag set at $I mA: change the range (step 1)"
    print("I = $I mA, photocurrent = $(round(s.photocurrent_A * 1e6; digits=2)) µA.  Power meter (mW): ")
    P = parse(Float64, readline())
    push!(rows, (I_mA = I, I_pd_A = s.photocurrent_A, P_mW = P))
end
# the laser stays on: record the calibration reference (3b) before light_off and shutdown

x = [r.I_pd_A for r in rows]
y = [r.P_mW / 1000 for r in rows]                # W
wa_calibration = sum(x .* y) / sum(x .^ 2)       # least squares through the origin, W/A

# threshold from the same data: power vs drive current, points above threshold
Is = [r.I_mA for r in rows]; Ps = [r.P_mW for r in rows]
slope = sum((Is .- mean(Is)) .* (Ps .- mean(Ps))) / sum((Is .- mean(Is)) .^ 2)
threshold_current = mean(Is) - mean(Ps) / slope
```

Check the residuals: if power against photocurrent is not a straight line, the
range is wrong (step 1) or the photodiode is saturating.

Step 3b belongs to this step and runs now, with the laser still on. Only then switch it
off, with `light_off(laser)` and `shutdown(laser)`.

### 3b. Record the calibration reference

Do this inside step 3, with the laser still on, on the same range and gain as the W/A
factor; the block below ends step 3 with `light_off(laser)` and `shutdown(laser)`. Pick one
current from the sweep at least 20 mA above threshold and at most the power-mode
`max_current`, whose indicated power is at most `max_power` (the constructor refuses
otherwise). The example uses 90 mA.

```julia
TCube = MicroscopeControl.HardwareImplementations.TCubeLaserControl
setcurrent!(laser, 90.0); sleep(1.0)
ref_photocurrent_A = TCube.photocurrent_from_raw(laser, TCube.read_photocurrent_word(laser), 1e-3)  # decode with the tia_range the power-mode config will state
light_off(laser); shutdown(laser)                # the end of step 3: the laser is off
```

Then pass `ref_current_mA = 90.0, ref_photocurrent_A = ref_photocurrent_A` when you build
the power-mode laser (step 4). The first `light_on` after every `initialize` then drives the
diode in open loop at `ref_current_mA`, reads the photodiode, and refuses unless the reading
is within a factor `ref_ratio` (default 1.5) of `ref_photocurrent_A`, in either direction; the
output is off after the check. A range the reading does not follow, or a `tia_range`
relabelled with W/A kept, fails that check. Re-measure W/A and the reference whenever the
switch moves.

A reference and a W/A factor do not belong together when the gain was optimized or the range changed between them:
record the two in one session.

### 4. Build the laser in closed loop

Construct `TCubeLaser(...; mode = ConstantPhotocurrent(), ...)` with the three
numbers, as in the example above, choosing `properties.min_power` above the
power at threshold and `max_power` at or below the highest power you verified.
`initialize` checks that the controller reports the `tia_range` you stated.

### 5. Verify

In closed loop, command a set of powers across `[min_power, max_power]` with
`setoutputpower!`, and read the power meter at each. Keep the table with the
instrument ("Where a calibration is kept"). Agreement within a few percent means the factor
holds; a constant offset is expected, a slope error means the factor is wrong.

Watch `loop_status` while you do it: `saturated` means the loop hit the current
clamp (blocked or misaligned photodiode, or a power the diode cannot make), and
a drive current creeping up at a fixed setpoint means the photodiode or the
diode is changing.

### 6. Optional: how much does the light drift?

Closed loop holds the **photocurrent**, not the light. Without a
temperature-stabilised mount the photodiode's responsivity drifts with
temperature, so the delivered power can drift while every number the driver
reports stays flat. To measure how much, log the power meter (or a camera signal
from a fixed reflection) for 20 minutes from a cold start in closed loop.
Set `tec_stabilised` from what you find.

## MOD IN scale

A `TCubeLaser` built with `modulator = ...` (see its docstring) puts its level on the rear MOD IN input; the modulator
converts the level to a voltage with its `per_volt` (mW/V in closed loop, mA/V in open loop). `per_volt` is measured, per
laser, range and loop, never taken from the manual: in closed loop the manual's figure was right on one controller and
about three times too high on another. The driver checks the figure at every `light_on` (the register must show the request within
`max(30 words, 3 %)`, or the light refuses and stays off at 0 V), but it can not tell you the value.

Measure it with the output on and the control source at 3 (what `initialize` sets). The bench modulator's `per_volt` is
1, so a level of `v` is `v` volts:

```julia
bench = NIDAQModulator(; channel = "<device>/ao<n>", v_range = (0.0, 5.0), per_volt = 1.0)   # level = volts
laser = TCubeLaser("00000000"; modulator = bench, <your mode and limits>)
initialize(laser)            # opens the output at 0 V, sets source 3
light_on(laser)              # no level requested: 0 V and USB 0, so it confirms. The diode can light before that: for
                             # one USB round trip on the setpoint the controller had stored, and at the calibration
                             # reference if you gave one. Block the beam or put it on the power meter first
for v in volts               # at least 5, starting at 0 V and ending below the voltage that predicts max_power
    setpower(laser.modulator, v)
    sleep(dwell)             # the readings lag the light by a few hundred ms
    push!(readings, regulation_mode(laser) isa ConstantPhotocurrent ?
          indicated_output_power(laser) : measured_current(laser))
end
setpower(laser.modulator, 0.0); light_off(laser); shutdown(laser)
```

1. Choose `volts` from the manual's figure (closed loop `tia_range x wa_calibration x 1000 / 10` mW/V, open loop the
   controller's current limit in mA / 10) so that the largest voltage predicts no more than `properties.max_power`
   (`max_current` in open loop). The clamp is the only hardware backstop. Never write a USB setpoint between
   voltages (`setpoint*!`, `light_on`): the controller keeps one setpoint register and it would absorb the voltage.
2. A power meter before the fibre may replace `indicated_output_power` (which is the photocurrent through the same
   `wa_calibration`); in open loop `measured_current` is the drive current the controller reports.
3. Fit a line to the readings (reading against volts); its slope is `per_volt`, in mW/V or mA/V. The intercept should be 30 words or less (about
   0.15 mW on a 1 mA range at 150 W/A). If the line does not pass through zero, or its slope differs by more than 2 % from the
   last measurement of this cube and loop, the model (one register,
   absolute from a USB 0 at 0 V) does not hold for this cube: stop and report it.
4. Construct the laser with the real modulator and that `per_volt`, and `light_on` once with a request: the confirm
   passes only if the figure is right.

Re-measure after any move of the DIP switch, `LD_FindTIAGain`, a new `wa_calibration`, or a new laser, photodiode or cube.

`[limitation]` Premises of this procedure not yet checked on a device: that readings settle within 0.5 s of a MOD IN
step; that the slope through zero holds within 2 % with the intercept at most 30 words in both loops; that setting
source 3 while the output is off arms MOD IN (otherwise `light_on` must set it after its enable); that the setpoint
read-back shows the MOD IN part within 1 s. `test/hardware/tcube_modin.jl` checks them for the loops you give it, the
straight line to 3 % of each reading; it does not compare the slope with an earlier one.

## What the controller's own W/A setting does

`initialize` writes `wa_calibration` to the controller with
`LD_SetWACalibFactor`, so the front-panel display agrees with the driver. That
setting scales the **display** only; the loop regulates photocurrent regardless,
and this driver does its own conversion.
