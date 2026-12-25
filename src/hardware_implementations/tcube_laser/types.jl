
"""
    TCubeLaser{M<:RegulationMode} <: DiodeLaser

A laser diode on a Thorlabs TLD001 T-Cube controller, in one of two regulation
modes fixed at construction:

- `TCubeLaser{ConstantCurrent}`: open loop. The controller holds the drive
  current; command it with [`setcurrent!`](@ref), in mA.
- `TCubeLaser{ConstantPhotocurrent}`: closed loop. The controller holds the
  monitor photodiode current; command it with [`setoutputpower!`](@ref), in mW
  at the laser output, converted through `pd.wa_calibration`. See
  `CALIBRATION.md` beside this file for how that number is measured.

`setpower(laser, mA)` still works on a `ConstantCurrent` laser: it forwards to
`setcurrent!` and is deprecated. On a `ConstantPhotocurrent` laser it throws,
so that an 80 mA call can never become an 80 mW one.

# Fields
- `unique_id::String`: A unique identifier for the light source.
- `properties::LightSourceProperties`: `is_on` is the requested output state. In
  `ConstantPhotocurrent` mode `min_power`/`max_power` are the ENFORCED bounds of
  `setoutputpower!`, in mW at the laser output, and the endpoints of
  `setlevel!`. In `ConstantCurrent` mode `properties` is labels only: nothing
  checks or enforces `min_power`/`max_power`. The default is 0.2.4's
  `LightSourceProperties("mW", 0.0, false, 0.0, 100.0)`, kept for compatibility
  although this driver's values are mA, so pass `LightSourceProperties("mA", ...)`
  to label them truthfully. `power` is deprecated: an open-loop `setcurrent!`
  writes it as 0.2.4's figure
  `drive_current * properties.max_power / <controller limit>`, an uncalibrated
  guess that is NOT in `power_unit`'s unit, and with the default `properties` it
  is the same figure 0.2.4 gave; `drive_current` is the number to read. A
  `ConstantPhotocurrent` laser never writes `power`.
- `laser_color::String`: The color of the laser.
- `min_current::Float64`: The lowest drive current this rig will command, in
  mA: `setcurrent!`'s floor and `setlevel!`'s zero. Defaults to `0.0`. It is a
  *lower* bound, so it protects nothing on its own -- the ceiling does.
- `max_current::Float64`: The caller's current ceiling in mA, i.e. the rig's
  own limit for this diode. Never overwritten by `initialize`. In
  `ConstantPhotocurrent` mode it is also the clamp `initialize` programs into
  the controller's max-current potentiometer, because there the loop raises the
  current by itself.
- `max_setcurrent::Float64`: Full-scale current of the setpoint DAC, in mA.
- `max_setpoint::Float64`: Full-scale value of the setpoint DAC, the word that stands for `max_setcurrent`: 32767, the
  default, on a TLD001. A value outside `(0, 32767]` throws an `ArgumentError` at construction. It scales currents and the
  current limit only; the word of a photodiode current is always `32767` at `pd.tia_range`.
- `serialNo::String`: Thorlabs Kinesis serial number of the controller.
- `task_mod`: The NI-DAQmx task driving the analogue modulation input, or `0`
  before `setupIO` runs.
- `daq::NIdaq`: The DAQ carrying that modulation channel.
- `controller_max_current::Float64`: The controller's own diode current limit
  in mA, read from `LD_GetLaserDiodeMaxCurrentLimit` by `initialize`. `NaN`
  until `initialize` runs.
- `daq_device::Union{Nothing,String}`: DAQ device name `setupIO` should use.
  `nothing` keeps the historical discovery behaviour (see `setupIO`).
- `ao_channel::Union{Nothing,String}`: AO channel name `setupIO` should use.
  `nothing` keeps the historical discovery behaviour (see `setupIO`).
- `drive_current::Float64`: The drive current in mA that `setcurrent!` last
  accepted: the last accepted *request*, not what reached the wire (a request
  below one setpoint code encodes to zero). `NaN` before the first. It stays
  `NaN` for the life of a `ConstantPhotocurrent` laser: the loop owns the
  current there, and a requested value would be a fiction. Read
  [`measured_current`](@ref) for what the controller reports.
- `threshold_current::Float64`: The diode's lasing threshold in mA, declared by
  the rig from a bench sweep (the controller cannot report it). `NaN` when
  unknown. Used by the panel marker and by `loop_status`'s `below_threshold`
  check; never as a bound.
- `pd::Union{Nothing,PhotodiodeLoop}`: The photodiode loop's calibration and
  state; a [`PhotodiodeLoop`](@ref) exactly when `M === ConstantPhotocurrent`,
  `nothing` otherwise.
- `modulator::Union{Nothing,AbstractModulationControl}`: What puts the level on the
  controller's rear MOD IN, or `nothing` (the default: the level is the USB setpoint). Fixed at construction, because its claim, its output and the control
  source it needs belong to one modulator for life. See "With a modulator" below.
- `source_before::Union{Nothing,Int}`: State. The control source `initialize` found,
  to restore at `shutdown`; `nothing` outside an open/close cycle of a modulator.
- `connected::Bool`: State. Whether `initialize` has opened the Kinesis handle and `shutdown` has not closed it.
  With a modulator, a `shutdown` retried after the handle closed touches no closed-handle call.
- `generation::Threads.Atomic{Int}`: State. Counts what ends a `light_on` in progress: `light_off`, `initialize`,
  `shutdown` (with a modulator also another `light_on`). `usb_lock::ReentrantLock`: held for one enable or disable
  command. See "Locking" below.
- `lock::ReentrantLock`, `arming::Bool`: State of a light with a modulator, see
  "Locking" below; `closing::Bool`: a `shutdown` has begun, or the connection was closed (no activation may arm or enable),
  until the next `initialize`. `enable_overtaken::Threads.Atomic{Bool}`: a disable was sent while the enable under way had not returned.
- `disable_pending::Bool`: State. The output is not known to be off: `initialize` has begun and has not disabled it yet, or
  a `LD_DisableOutput` failed and has not been retried. With a modulator, a `shutdown`
  retried after the handle closed reopens it to retry the disable.

The first fourteen fields are in the order they have always been in, and the
two added in 0.2.5 and the two added since are at the end, so the pre-0.2.5
positional forms still construct: they build a `TCubeLaser{ConstantCurrent}` with
all of them defaulted.

# Locking

`[guarantee]` Without a modulator: `light_on` checks `generation` and enables under `usb_lock`, and `light_off`,
`initialize` and `shutdown` change `generation` and then disable under `usb_lock`. So a `light_on` that another task's
`light_off` overtook, while it waited for fresh readings, enables nothing, sends no further setpoint and throws.
`shutdown` also sets `closing`: a `light_on` called after it throws until the next `initialize`. Nothing
else is locked: setpoints sent from two tasks at once are not ordered.

A disable waits for an enable under way, at most `ENABLE_WAIT_S` (0.5 s): an enable that takes longer has hung. The
disable is then sent all the same and `light_off` throws, with `is_on` still `true`; `lights_off` goes on to the next
light. If the enable returns after all, the output is disabled again and recorded off. A `shutdown` or `initialize` in that
time throws as well and leaves the connection open for that disable: call it again.
`[limitation]` The switch-off has to run on another thread than the call that hangs. When that is Julia's first thread, a
light that prints to the terminal holds up the ones after it in `lights_off`. On Julia 1.11 a garbage collection waits for
the hung call, and stops every thread. Whether the vendor's library takes a command while another one to the same controller
hangs has not been tried on a device.

`[guarantee]` With a modulator, two locks. `lock` serializes the writes and state changes of `initialize`, a second `light_on`, the level
setters and the MOD IN writes. `usb_lock` serializes only the Kinesis enable and disable commands, each a single call.
`light_on` arms under `lock` (a generation bump, 0 V, the preflight, then the enable under `usb_lock` after a
generation check, then USB 0), releases `lock` to sleep `MOD_SETTLE_S`, applies the CURRENT request under it, and polls
the read-back and the lock check WITHOUT it, re-checking the generation before each write. A `light_off` or `shutdown`
bumps `generation`, then disables under `usb_lock` right away, with no wait for `lock` and so none for a MOD IN write
that is blocked on its transport; the MOD IN zero follows. No enable can follow a disable that superseded it. An activation
that finds `generation` moved throws "superseded" and writes nothing more. `[guarantee]` `shutdown` is final: it sets
`closing` before it disables, an activation that reaches the lock or the enable gate afterwards is refused, and `shutdown`
disables again as its last hardware step before it closes; `initialize` clears `closing`. `light_off` is not final: a
`light_on` that is called after it turns the light on again. One that was called before it, and was still waiting for `lock`,
throws "superseded".
`[limitation]` With ONE Julia thread, a vendor call that blocks (a DAQmx scalar write stalled on its transport) blocks the
thread that would run `light_off` too, up to the write's timeout ([`NIDAQModulator`](@ref): 0.5 s by default). Issue
`light_off` from another thread (`julia -t 2`, `Threads.@spawn`) to be independent of it. While arming, level setters record only
(the activation applies the latest request); while on, they write MOD IN under `lock`. A USB setpoint is written only
when the MOD IN zero succeeded in the same critical section, and never when the modulator is not open: then it is
skipped and the output disabled.

# With a modulator

`TCubeLaser(serialNo; modulator = NIDAQModulator(...))` drives the setpoint through MOD IN instead of
USB: a level change is one analogue write, not a USB setpoint and a lock check.
With one:

- `initialize` is as always (never enables; zeroes and disables first), then, with the
  output off, opens the modulator (0 V), records the control source (once per
  open/close cycle, so a second `initialize` keeps the first) and sets source 3
  (software + external). Never 5 or 7: the front knob adds an offset. `shutdown`
  restores the recorded source.
- `light_on` writes 0 V, enables, sends USB setpoint 0 and reads it back, waits
  [`MOD_SETTLE_S`](@ref) (1.3 s), puts the request on MOD IN, then CONFIRMS that the
  controller's setpoint register shows the request within `max(30 words, 3 %)`. It
  refuses (output off, 0 V) otherwise: that catches a wrong `per_volt`, a dead
  cable, an unarmed control source and a MOD IN change the controller lost.
  `[limitation]` It costs 1.3 s more per `light_on`, plus a read-back.
- `setcurrent!`, `setoutputpower!` (so `setlevel!` and the panels' sliders) check and
  record as always, and, while the output is on, write the level to MOD IN: one write,
  no USB call, no fresh read, no lock check, no ramp. While off they write nothing.
  An `ArgumentError` from the modulator changes nothing; any other throw darkens the
  light and is rethrown. `[limitation]` Between `light_on`s nothing watches the level;
  poll [`loop_status`](@ref).
- `light_off`, `shutdown` and every failure path DISABLE FIRST (at once, without waiting for
  a MOD IN write) and then write 0 V (a failure is logged). No USB zero is sent after a
  modulated off: the controller ignores one with the output off, and the next `light_on`
  writes USB 0 at 0 V after its enable. (`initialize` and the calibration-reference check
  still zero the USB setpoint before they disable, when the MOD IN level is known to be 0.)
- `[limitation]` The controller has ONE setpoint register: a USB write sets it outright
  (taking the MOD IN voltage then as reference) and MOD IN changes add their difference.
  So no USB setpoint is sent while the modulator holds a level: only 0, and the
  calibration reference, each at 0 V. A setpoint from other software (Kinesis) absorbs
  the voltage until the next `light_on`.

# The setpoint only takes while the output is on

The Thorlabs TLD001 ignores `LD_SetLaserSetPoint` while its output is disabled
and, on the next `LD_EnableOutput`, runs on whatever setpoint it had stored
(seen on a device). So a requested
setpoint (`setcurrent!`, `setoutputpower!`) reaches the diode only because
`light_on` sends it right after enabling, and `light_off` and `shutdown` zero
the setpoint before disabling, so the next enable starts dark. (With a modulator they
disable first and send no USB zero; see "With a modulator". The stored setpoint then
stays at the 0 the last `light_on` wrote, and the register's MOD IN part is back at
0 V before the next enable.)

`[limitation]` Between the enable and the setpoint that follows it (one USB
round trip) the controller runs on its stored setpoint: 0 after this driver's
`light_off` or `shutdown` (with a modulator: 0 because every `light_on` wrote USB 0, after a
failed disable-first cleanup possibly not), but anything up to the controller's current limit if
other software left it there. In that window the current-limit potentiometer
is the only hardware bound; set it at or below the diode's rating.
"""
mutable struct TCubeLaser{M<:RegulationMode} <: DiodeLaser
    unique_id::String
    properties::LightSourceProperties
    laser_color::String
    min_current::Float64
    max_current::Float64
    max_setcurrent::Float64
    max_setpoint::Float64
    serialNo::String
    task_mod
    daq::NIdaq
    controller_max_current::Float64
    daq_device::Union{Nothing,String}
    ao_channel::Union{Nothing,String}
    drive_current::Float64
    threshold_current::Float64
    pd::Union{Nothing,PhotodiodeLoop}
    const modulator::Union{Nothing,AbstractModulationControl}
    source_before::Union{Nothing,Int}
    connected::Bool
    const generation::Threads.Atomic{Int}
    const lock::ReentrantLock
    arming::Bool
    disable_pending::Bool
    const usb_lock::ReentrantLock
    closing::Bool
    const enable_overtaken::Threads.Atomic{Bool}

    function TCubeLaser{M}(unique_id, properties, laser_color, min_current, max_current,
        max_setcurrent, max_setpoint, serialNo, task_mod, daq,
        controller_max_current, daq_device, ao_channel, drive_current,
        threshold_current, pd, modulator=nothing) where {M<:RegulationMode}
        M in supported_modes(TCubeLaser) || throw(ArgumentError(
            "TCubeLaser $serialNo: mode $(M) is not one of $(supported_modes(TCubeLaser))"))
        name = "TCubeLaser $serialNo"
        # Every current goes through this scale, and so does the current limit that `initialize` reads and sets the clamp by:
        # at twice the word the controller has, the limit reads half of what it is.
        0 < max_setpoint <= SETPOINT_PROTOCOL_MAX || throw(ArgumentError(
            "$name: max_setpoint must be within (0, $SETPOINT_PROTOCOL_MAX], the controller's setpoint range, got $max_setpoint"))
        LightSourceInterface.check_diode_config(M, pd, properties, Float64(max_current), name)
        if M === ConstantPhotocurrent
            isnan(drive_current) || throw(ArgumentError(
                "$name: drive_current must be NaN on a ConstantPhotocurrent laser, where the loop owns the current; got $(drive_current)"))
            any(r -> isapprox(pd.tia_range, r; rtol=1e-9), TLD001_TIA_RANGES) || throw(ArgumentError(
                "$name: tia_range = $(pd.tia_range) A is not a TLD001 photodiode range; it must be one of $(TLD001_TIA_RANGES) A, as set on the rear-panel DIP switch"))
            if !isnan(pd.ref_current_mA)
                ref_mW = pd.ref_photocurrent_A * pd.wa_calibration * 1000
                ref_mW <= properties.max_power || throw(ArgumentError(
                    "$name: the calibration reference indicates $(ref_mW) mW (ref_photocurrent_A $(pd.ref_photocurrent_A) A at $(pd.wa_calibration) W/A), " *
                    "above properties.max_power = $(properties.max_power) mW; the re-check at the first light_on would emit it. Choose a lower reference current."))
            end
        end
        new{M}(unique_id, properties, laser_color, min_current, max_current,
            max_setcurrent, max_setpoint, serialNo, task_mod, daq,
            controller_max_current, daq_device, ao_channel, drive_current,
            threshold_current, pd, modulator, nothing, false, Threads.Atomic{Int}(0), ReentrantLock(), false, false, ReentrantLock(), false,
            Threads.Atomic{Bool}(false))
    end
end

# The pre-0.2.5 positional arities, both building a ConstantCurrent laser: the
# fields added since sit at the end of the struct precisely so these can
# default them. Positional construction cannot build a power-mode laser; that
# needs the calibration keywords.
TCubeLaser(unique_id, properties, laser_color, min_current, max_current,
    max_setcurrent, max_setpoint, serialNo, task_mod, daq,
    controller_max_current, daq_device, ao_channel, drive_current) =
    TCubeLaser{ConstantCurrent}(unique_id, properties, laser_color, min_current, max_current,
        max_setcurrent, max_setpoint, serialNo, task_mod, daq,
        controller_max_current, daq_device, ao_channel, drive_current, NaN, nothing)

TCubeLaser(unique_id, properties, laser_color, min_current, max_current,
    max_setcurrent, max_setpoint, serialNo, task_mod, daq) =
    TCubeLaser(unique_id, properties, laser_color, min_current, max_current,
        max_setcurrent, max_setpoint, serialNo, task_mod, daq,
        NaN, nothing, nothing, NaN)

LightSourceInterface.supported_modes(::Type{<:TCubeLaser}) = (ConstantCurrent, ConstantPhotocurrent)
LightSourceInterface.regulation_mode(::Type{TCubeLaser{M}}) where {M} = M()

"""
    TCubeLaser(serialNo::String; kwargs...)

Construct a `TCubeLaser` for the Kinesis device `serialNo`. Pure: it opens
nothing, so every keyword is a declaration that `initialize` and `setupIO` later
act on. The keywords match the field names documented on
[`TCubeLaser`](@ref).

`mode` defaults to `ConstantCurrent()`, which is exactly the 0.2.x behaviour, so
no existing construction line changes meaning. Closed loop is chosen explicitly
with `mode = ConstantPhotocurrent()`. The default will not change.

```julia
# Closed loop. The numbers are made up: measure yours as CALIBRATION.md beside this file says.
laser = TCubeLaser("00000000";
    mode              = ConstantPhotocurrent(),
    wa_calibration    = 150.0,     # W/A, measured with a power meter before the fiber
    tia_range         = 1e-3,      # A: the rear-panel DIP switch, as set
    tec_stabilised    = missing,   # honest until checked
    threshold_current = 60.0,      # mA, from a bench sweep
    max_current       = 120.0,     # mA, your diode's rating: programmed as the loop's clamp
    properties        = LightSourceProperties("mW", 0.0, false, 1.0, 50.0)) # max_power 50.0 mW: your diode's rating

# The same diode in open loop.
laser = TCubeLaser("00000000"; mode = ConstantCurrent(), # mode is optional here: the default
    min_current = 70.0, max_current = 120.0)             # max_current: your diode's rating
```

In `ConstantPhotocurrent` mode `wa_calibration`, `tia_range`, `tec_stabilised`,
`max_current` and `properties` (whose `min_power`/`max_power` become the enforced mW bounds)
are required: a rig cannot reach power mode without a measured calibration, a
stated amplifier range, an answer to the temperature question and an explicit
clamp. In
`ConstantCurrent` mode passing any of the first three throws, and `properties`
defaults to 0.2.4's `LightSourceProperties("mW", 0.0, false, 0.0, 100.0)`: labels
only in this mode, nothing enforces them (see the `properties` field).

- `max_current` is **your** ceiling for this diode and is never overwritten. In
  `ConstantCurrent` mode it defaults to `160.0`; in `ConstantPhotocurrent` mode
  it has no default, because it is the clamp `initialize` programs and the only
  real protection while the loop raises the current by itself;
  `initialize` records the controller's own limit separately in
  `controller_max_current`, and `setcurrent!` enforces the smaller of the two.
- `ramp_step_mW`, `ramp_step_s`, `lock_check_s`, `lock_ratio`, `ref_current_mA`,
  `ref_photocurrent_A` and `ref_ratio` (closed loop
  only; passing one in open loop throws; see [`PhotodiodeLoop`](@ref) and CALIBRATION.md) set the fields of the same names on
  [`PhotodiodeLoop`](@ref), which documents them: an optional ramp of upward
  setpoint steps and the loop-lock check.
- `min_current` defaults to `0.0`. A non-zero default would reject safe small
  currents without protecting against large ones.
- `modulator` defaults to `nothing`; see "With a modulator" on [`TCubeLaser`](@ref).
  `initialize` opens it and `shutdown` closes it.
"""
function TCubeLaser(serialNo::String;
    mode::RegulationMode=ConstantCurrent(),
    unique_id::String="TCubeLaser",
    properties::Union{Nothing,LightSourceProperties}=nothing,
    laser_color::String="red",
    min_current::Float64=0.0,
    max_current::Union{Nothing,Float64}=nothing, # ConstantCurrent: 160.0; 220.0 is the max of the TCube
    controller_max_current::Float64=NaN,
    max_setcurrent::Float64=220.0,
    max_setpoint::Float64=32767.0,
    task_mod=0,
    daq::NIdaq=NIdaq(),
    daq_device::Union{Nothing,String}=nothing,
    ao_channel::Union{Nothing,String}=nothing,
    drive_current::Float64=NaN,
    threshold_current::Float64=NaN,
    wa_calibration::Union{Nothing,Real}=nothing,
    tia_range::Union{Nothing,Real}=nothing,
    tec_stabilised::Union{Nothing,Bool,Missing}=nothing,
    ramp_step_mW::Union{Nothing,Real}=nothing,
    ramp_step_s::Union{Nothing,Real}=nothing,
    lock_check_s::Union{Nothing,Real}=nothing,
    lock_ratio::Union{Nothing,Real}=nothing,
    ref_current_mA::Union{Nothing,Real}=nothing,
    ref_photocurrent_A::Union{Nothing,Real}=nothing,
    ref_ratio::Union{Nothing,Real}=nothing,
    modulator::Union{Nothing,AbstractModulationControl}=nothing,
)
    name = "TCubeLaser $serialNo"
    pd = LightSourceInterface.diode_loop_from_keywords(mode, name; wa_calibration, tia_range,
        tec_stabilised, properties, max_current, ramp_step_mW, ramp_step_s, lock_check_s, lock_ratio,
        ref_current_mA, ref_photocurrent_A, ref_ratio)
    max_current = something(max_current, 160.0)
    props = something(properties, LightSourceProperties("mW", 0.0, false, 0.0, 100.0))
    TCubeLaser{typeof(mode)}(unique_id, props, laser_color, min_current, max_current,
        max_setcurrent, max_setpoint, serialNo, task_mod, daq,
        controller_max_current, daq_device, ao_channel, drive_current,
        threshold_current, pd, modulator)
end
