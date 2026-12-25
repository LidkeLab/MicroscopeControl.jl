"""
    check_err(err, operation::AbstractString, serialNo::AbstractString)

Throw unless a Kinesis call reported success. The TCube LaserDiode calls used
here return a `Cshort` status where `0` is success and anything else is a
Thorlabs error code; every call site below used to assign that status to an
`err` local and never read it, so a failed open, a failed mode change and a
failed setpoint were all indistinguishable from success.

Never point this at a boolean return ([`KBOOL_RET`](@ref)): those are success
FLAGS where `false` means failure, the opposite sense. See [`check_flag`](@ref).

Not hardware-verified (no TCube on the build machine): the `0 == success`
convention is the documented Kinesis one, not something this repo has observed.
"""
function check_err(err, operation::AbstractString, serialNo::AbstractString)
    err == 0 || error("TCubeLaser $serialNo: $operation failed with Thorlabs error code $err")
    return nothing
end

"""
    check_flag(ok, operation::AbstractString, serialNo::AbstractString)

Throw unless a Kinesis call that returns a C++ `bool` success flag returned
`true`. The counterpart of [`check_err`](@ref) for the opposite convention.
"""
function check_flag(ok, operation::AbstractString, serialNo::AbstractString)
    ok === true || error("TCubeLaser $serialNo: $operation reported failure (returned $(repr(ok)))")
    return nothing
end

"""
    REQUEST_WAIT_S

Seconds to wait between each `LD_Request*` call and the next request or the
`LD_Get*` that reads its answer. The Kinesis getters return a value cached by the DLL, and the request
refreshes it asynchronously; 0.1 s is what this driver has always waited.
A `Ref` so the test suite can set it to zero. Not hardware-verified.
"""
const REQUEST_WAIT_S = Ref(0.1)

"""
    request_twice(request, name, serialNo)

Send `request` (an `LD_Request*` wrapper) twice, waiting `REQUEST_WAIT_S` after each, so the
`LD_Get*` that follows returns the controller's state at the first request. The TLD001
this was seen on answers one request behind: the first request after a change returned the state
before it, even 0.5 s later, and the next one was current. Every fresh read in this
driver goes through here.

`[limitation]` whether this driver's polling already hides the lag for the limit and the status
word after a change is not measured; the second request is kept either way, at
`REQUEST_WAIT_S` per read.
"""
function request_twice(request, name::AbstractString, serialNo::AbstractString)
    for _ in 1:2
        check_err(request(serialNo), name, serialNo)
        sleep(REQUEST_WAIT_S[])
    end
    return nothing
end

"""
    POLL_INTERVAL_MS

The Kinesis background polling period `initialize` starts, in ms (20 Hz), so
that [`measured_current`](@ref), [`measured_photocurrent`](@ref) and
[`loop_status`](@ref) are single cache reads, at most this old. A documented
constant rather than a keyword: 20 Hz covers the 1-10 Hz a rig logs at.

`[limitation]` that `LD_StartPolling` refreshes the reading caches at this
period is read from the Kinesis header, not observed on hardware. If it does
not, those getters return stale values; `tcube_get_current` issues its own
request and is the fallback. `check_lock` does not depend on it: it makes its own
requests (0.2.6). Whether polling refreshes the readings has not been checked on a device.
"""
const POLL_INTERVAL_MS = 50

"""
    legacy_power(light::TCubeLaser, current::Float64)

The value `properties.power` has held since before v0.2.3: the requested
current scaled linearly onto `properties.max_power`. **Deprecated, and
scheduled for removal at the next breaking release** -- read `light.drive_current` instead.

It is a guess, not a measurement. The controller reports no optical power in
the open-loop mode this driver uses, and a diode's real curve, dark below
threshold, is not this line. It is reproduced
here only so that a rig reading `properties.power` across an upgrade reads the
same number it read before.

Reproducing it exactly needs one step the old expression did not: it divided by
`light.max_current`, and `initialize` used to overwrite that field with the
controller's limit. `max_current` is now the caller's and stays so, so the
divisor is `controller_max_current` once `initialize` has read it and
`max_current` before that -- which is the same quantity the old field held at
each of those two moments.

**One case where this deliberately does not reproduce 0.2.2.** If a caller
assigns `max_current` *after* `initialize`, 0.2.2 divided by the newly assigned
value; this divides by the controller's limit still. With `max_current = 80.0`
and a 40 mA request after a controller limit of 23830, 0.2.2 gave `50.0` and
this gives `25.000572235150496`. Reproducing it would mean intercepting writes
to the field, which is not worth doing for a number the driver invents and
which the next breaking release removes. Read `drive_current` instead; it is exact and has no
lifecycle. """
function legacy_power(light::TCubeLaser, current::Float64)
    divisor = isnan(light.controller_max_current) ? light.max_current : light.controller_max_current
    return current * light.properties.max_power / divisor
end

"""
    effective_max_current(light::TCubeLaser)

The ceiling `setcurrent!` enforces, in mA: the smallest of the caller's
`max_current`, the controller's `controller_max_current` (skipped while it is
`NaN`, i.e. before `initialize`) and `max_setcurrent`, the full-scale current
of the setpoint DAC.

`max_setcurrent` is in the list because a current above full scale has no legal
setpoint: see [`SETPOINT_PROTOCOL_MAX`](@ref) for why the bound is the
controller's 0-32767 protocol range and not `UInt16` storage. Without it,
`setcurrent!` would carry a request the range check had already passed into a
conversion that cannot express it.
"""
function LightSourceInterface.effective_max_current(light::TCubeLaser)
    limits = filter(!isnan, (light.max_current, light.controller_max_current, light.max_setcurrent))
    isempty(limits) && error("TCubeLaser $(light.serialNo): no usable current ceiling; max_current, controller_max_current and max_setcurrent are all NaN")
    return minimum(limits)
end

"""
    SETPOINT_PROTOCOL_MAX

Largest setpoint the controller accepts. `LD_SetLaserSetPoint` takes a 0-32767
value: it is transported as a `UInt16`, but only that range is a legal
setpoint, so the protocol admits half of what the storage type can hold.

That distinction is the reason `max_setcurrent` has to be one of the ceilings
[`effective_max_current`](@ref) enforces. `UInt16` storage would not have
forced it: at the default 220 mA full scale, 300 mA encodes to 44682 and 400 mA
to 59576, both of which fit a `UInt16` and neither of which is a setpoint this
controller can be given.
"""
const SETPOINT_PROTOCOL_MAX = 32767

"""
    setpoint_current(light::TCubeLaser, code)

Decode a controller setpoint back to a current in mA, the inverse of
[`setpoint_code`](@ref)'s scaling.

One definition, used by every place in this driver that turns a raw controller
word into mA -- the setpoint check in `setpoint_code`, the limit read in
[`record_controller_limit!`](@ref) and the readings in
[`measured_current`](@ref) and [`tcube_get_current`](@ref). `setpoint_code`'s
guarantee is stated *in terms of this function*, so it has to be the same
arithmetic in every one of them and not several copies of the same expression.
"""
setpoint_current(light::TCubeLaser, code) = Float64(code) / light.max_setpoint * light.max_setcurrent

"""
    setpoint_code(light::TCubeLaser, current::Float64)

Encode a drive current in mA as the controller's integer setpoint.

Validates the conversion itself, which the range check cannot:
[`check_current`](@ref) compares a request against ceilings and says nothing
about whether the scale factors that encode it are usable. Requests that passed
the check used to die here in `UInt16(...)` with an `InexactError` --
`max_setcurrent` of `0.0` or `NaN`, a `max_setpoint` outside the protocol
range, a negative `min_current` admitting a negative current. Each now throws
an `ArgumentError` naming the field at fault, still before anything is sent.

# The guarantee

`setpoint_current(light, setpoint_code(light, c)) <= c` for every `c` this
function accepts. That is the whole of it, and it is worth reading narrowly:
the *decoded* current is bounded by the request, by this driver's own
arithmetic. What the controller does with the code -- its DAC, its own rounding,
its calibration -- is not something this repo has observed, so no claim is made
about the current at the diode.

Truncation alone does not deliver that. Rounding was the first thing it ruled
out: at the default scale the 160 mA ceiling rounds to code 23831, which
decodes to 160.00305 mA, so the one request sitting exactly on the enforced
limit would be the one to breach it at the wire. But `floor` is applied to
`current / max_setcurrent * max_setpoint`, and that division and multiplication
can each round *up*: a request one ulp below a code boundary can be carried to
the boundary itself, leaving `floor` nothing to cut. A scan of the predecessor
of every code boundary in the default 0-160 mA range found 1794 such requests,
the first at `prevfloat(9 / 32767 * 220) = 0.06042664876247444`, which encodes
to code 9 and decodes back to 0.060426648762474444 -- above the request. The
excesses are single ulps, not overcurrent; the guarantee was still false.

So the candidate code is corrected *downward* while it decodes above the
request. The comparison is `>` against [`setpoint_current`](@ref) -- the same
decode the guarantee is stated in, not an equivalent-looking expression -- and
the loop terminates because code 0 decodes to 0.0 and `current` is validated
non-negative. In practice it runs at most once.

The cost of the whole rule is an undershoot of approximately one code, about
0.0067 mA at the default scale -- "approximately" because the downward
correction can take a boundary predecessor a hair past one code width. At the
bottom of the range that undershoot is the entire request: see
[`setcurrent!`](@ref).
"""
function setpoint_code(light::TCubeLaser, current::Float64)
    (isfinite(light.max_setcurrent) && light.max_setcurrent > 0) || throw(ArgumentError(
        "TCubeLaser $(light.serialNo): max_setcurrent is the setpoint DAC's full-scale current in mA and must be finite and positive, got $(light.max_setcurrent)"))
    (isfinite(light.max_setpoint) && 0 < light.max_setpoint <= SETPOINT_PROTOCOL_MAX) || throw(ArgumentError(
        "TCubeLaser $(light.serialNo): max_setpoint must be finite and within (0, $(SETPOINT_PROTOCOL_MAX)], the controller's setpoint range, got $(light.max_setpoint)"))
    (isfinite(current) && current >= 0) || throw(ArgumentError(
        "TCubeLaser $(light.serialNo): requested current must be finite and non-negative, got $(current) mA (min_current=$(light.min_current))"))
    code = floor(current / light.max_setcurrent * light.max_setpoint)
    code <= light.max_setpoint || throw(ArgumentError(
        "TCubeLaser $(light.serialNo): $(current) mA encodes to setpoint $(code), above the full scale $(light.max_setpoint); it exceeds max_setcurrent=$(light.max_setcurrent) mA and should have been refused by check_current"))
    # Truncation is not enough: the scaling above can round a request up onto a
    # code boundary before `floor` sees it. Correct downward until the decoded
    # current is at or below the request. See the docstring.
    while code > 0 && setpoint_current(light, code) > current
        code -= 1.0
    end
    return UInt16(code)
end

"""
    check_current(light::TCubeLaser, current::Float64)

Validate a requested drive current in mA, throwing an `ArgumentError` naming
the request and both bounds if it is out of range. Returns `current`.

This is the whole of `setcurrent!`'s safety check, kept as its own function so
it can be exercised without a controller attached. It runs *before* any
setpoint is computed or sent: the code before v0.2.3 logged `@error` and then
carried on to call `LD_SetLaserSetPoint` anyway. What that cost depended on the
request. 500 mA on a 160 mA diode never reached the controller -- it logged,
continued, and then died in the conversion, `UInt16(round(...))` with an
`InexactError`. 200 mA did: over the same 160 mA ceiling, but inside the
setpoint DAC's range, so it converted cleanly and was sent. A log line was the
only thing separating the two.
"""
function check_current(light::TCubeLaser, current::Float64)
    lo = light.min_current
    hi = effective_max_current(light)
    if !(lo <= current <= hi)
        throw(ArgumentError(
            "TCubeLaser $(light.serialNo): requested current $(current) mA is outside the allowed range " *
            "[$(lo), $(hi)] mA (min_current=$(light.min_current), max_current=$(light.max_current), " *
            "controller_max_current=$(light.controller_max_current), max_setcurrent=$(light.max_setcurrent))"))
    end
    return current
end

"""
    record_controller_limit!(light::TCubeLaser, raw)

Scale the controller's raw diode current limit reading to mA and store it in
`light.controller_max_current`, returning the scaled value.

Split out of `initialize` so the property that matters here -- that reading the
controller's limit leaves the caller's `max_current` alone -- is testable
without a controller attached.
"""
function record_controller_limit!(light::TCubeLaser, raw)
    light.controller_max_current = setpoint_current(light, raw)
    return light.controller_max_current
end

"""
    lower_open_loop_clamp!(light::TCubeLaser)

Open loop only, run by `initialize` after the controller's limit is recorded: if
`light.controller_max_current > light.max_current`, lower the potentiometer with
[`program_clamp!`](@ref) and store the limit it returns in
`light.controller_max_current`. If the controller's limit is at or below
`max_current` the potentiometer is not touched: a rig that lowered it by hand
keeps it. Closed loop programs its clamp in `enter_mode!` and this does nothing.

If no potentiometer position gives a limit at or below `max_current`, the
search fails and it warns as below; `light_on` then refuses while the current
limit stored in the controller is above `max_current`
(see [`light_on`](@ref)). The search runs with `raise = false`, so no position above
the starting one is ever set.

If the search fails -- adjust mode refused, a position that does not read back,
or even the lowest position reading above `max_current` -- it warns the same
way and records the limit the controller then reports, and `initialize` goes
on: the search has only ever lowered the potentiometer, so the controller is no
less safe than before it ran, and no configuration that initialized in 0.2.4
fails here. If that re-read fails too, the limit read before the search is
kept, which is an upper bound for the same reason.
"""
function lower_open_loop_clamp!(light::TCubeLaser{ConstantCurrent})
    light.controller_max_current > light.max_current || return nothing
    try
        light.controller_max_current = program_clamp!(light; raise = false)
    catch err
        err isa InterruptException && rethrow()
        limit = try
            read_limit_mA(light)
        catch
            light.controller_max_current   # the pot was only lowered: the earlier reading is an upper bound
        end
        light.controller_max_current = limit
        @warn "TCubeLaser $(light.serialNo): lowering the potentiometer to max_current = $(light.max_current) mA failed; the controller's limit now reads $(limit) mA and max_current is enforced in software only (setcurrent! refuses above it), light_on will refuse until the current limit stored in the controller is at or below max_current." exception = err
    end
    return nothing
end
lower_open_loop_clamp!(light::TCubeLaser{ConstantPhotocurrent}) = nothing

# ---------------------------------------------------------------------------
# Closed-loop (ConstantPhotocurrent) arithmetic
# ---------------------------------------------------------------------------

"""
    TLD001_TIA_RANGES

The TLD001's photodiode amplifier ranges, full scale in A: 10 µA, 100 µA, 1 mA
and 10 mA. Selected only by the rear-panel DIP switches; software can read the
range (status bits `0x10`-`0x80`) but not set it. From the TLD001 manual and
the Kinesis header; not hardware-verified.
"""
const TLD001_TIA_RANGES = (10e-6, 100e-6, 1e-3, 10e-3)

"""
    DIGPOT_MIN_POS, DIGPOT_MAX_POS, DIGPOT_STEP_ESTIMATE_mA

The TLD001's max-current potentiometer: positions 20..255. The header gives a step of
about 0.863 mA per position (220/255), used only to choose the next
position. The header's scale, `position * 220 / 255` mA, is **not** the limit: the
controller does not follow it. The TLD001 this was checked on reported limits well
below the header's figure, and about 0.83 mA per position. So no clamp value is ever
computed from a position. The estimate is at least the measured step, so estimated
moves fall short and the search approaches `max_current` from below. Since 0.863 mA
is slightly more than the measured ~0.83 mA/step, an upward search can stop one
position short of the highest position under `max_current`, which errs safe (a lower ceiling). The manual's ~0.7 mA per position (p.28,
p.38) would overshoot upward, so it is not used. [`program_clamp!`](@ref) reads the
controller's own limit after each setting, and that readback decides every position.
"""
const DIGPOT_MIN_POS = 20
const DIGPOT_MAX_POS = 255
const DIGPOT_STEP_ESTIMATE_mA = 220.0 / 255

"""
    CLAMP_WAIT_S

Seconds to wait around each step of a potentiometer change. A `Ref` so the test
suite can set it to zero. On a TLD001, leaving adjust mode immediately
after `LD_SetMaxCurrentDigPot` left the limit unchanged; with 0.5 s between the
steps it latched.
"""
const CLAMP_WAIT_S = Ref(0.5)

"Fresh read of the controller's diode current limit, in mA."
function read_limit_mA(light::TCubeLaser)
    serialNo = light.serialNo
    request_twice(LD_RequestLaserDiodeMaxCurrentLimit, "LD_RequestLaserDiodeMaxCurrentLimit", serialNo)
    return setpoint_current(light, LD_GetLaserDiodeMaxCurrentLimit(serialNo))
end

"Fresh read of the potentiometer position."
function read_digpot(serialNo::AbstractString)
    request_twice(LD_RequestMaxCurrentDigPot, "LD_RequestMaxCurrentDigPot", serialNo)
    return Int(LD_GetMaxCurrentDigPot(serialNo))
end

"""
    set_digpot!(light::TCubeLaser, position)

Set the potentiometer and return the controller's resulting limit in mA:
`LD_EnableMaxCurrentAdjust(true, false)`, wait, `LD_SetMaxCurrentDigPot`, wait,
confirm the position reads back, `LD_EnableMaxCurrentAdjust(false, false)`,
wait, read the limit. Adjust mode is always left, even on failure. The diode
flag is always `false`. The output must already be off: entering adjust mode
drops the limit to its minimum until the position is set.
"""
function set_digpot!(light::TCubeLaser, position::Int)
    serialNo = light.serialNo
    check_err(LD_EnableMaxCurrentAdjust(serialNo, true, false), "LD_EnableMaxCurrentAdjust", serialNo)
    try
        sleep(CLAMP_WAIT_S[])
        check_err(LD_SetMaxCurrentDigPot(serialNo, UInt16(position)), "LD_SetMaxCurrentDigPot", serialNo)
        sleep(CLAMP_WAIT_S[])
        readback = read_digpot(serialNo)
        readback == position || error(
            "TCubeLaser $serialNo: set the max-current potentiometer to $(position) but it reads back as $(readback)")
    finally
        check_err(LD_EnableMaxCurrentAdjust(serialNo, false, false), "LD_EnableMaxCurrentAdjust", serialNo)
    end
    sleep(CLAMP_WAIT_S[])
    return read_limit_mA(light)
end

"""
    program_clamp!(light::TCubeLaser; raise::Bool=true)

Leave the controller's diode current limit at the highest potentiometer position
(or one position below it: see `DIGPOT_STEP_ESTIMATE_mA`)
whose limit, **as the controller reports it**, does not exceed
`light.max_current`, and return that limit in mA.

The search starts from the current position. It moves by the header's step
estimate (`DIGPOT_STEP_ESTIMATE_mA`), which is larger than the step
measured on a controller, so moves fall short and approach the ceiling from one
side. It reads the controller's limit after each setting and keeps the best
position under the ceiling and the lowest over it, so it settles in a few
settings, and none if the present position already qualifies. Throws if even the lowest position is above the ceiling, or if
it cannot settle. Output must be off (it is, in `initialize`).

In `ConstantPhotocurrent` mode `initialize` calls it to program the clamp. In
`ConstantCurrent` mode `initialize` calls it through
[`lower_open_loop_clamp!`](@ref) only when the controller's limit is above
`max_current`, and with `raise = false`: the upper bound of the search is the
starting position, so no position above it is ever set, whatever the reads
return. It never raises the potentiometer in that mode. The default,
`raise = true`, is closed loop's search, which may move up toward the ceiling.

`[limitation]` lowering the potentiometer has run on a device in closed loop only,
not yet in open loop.

`[limitation]` that the controller clamps to the limit it reports (manual p.41, p.50;
header :711), and not to the header's position scale, is inferred, not measured.
"""
function program_clamp!(light::TCubeLaser; raise::Bool=true)
    ceiling = light.max_current
    pos = read_digpot(light.serialNo)
    upper = raise ? DIGPOT_MAX_POS : pos
    limit = read_limit_mA(light)
    below = nothing     # (position, limit) of the best setting found at or under the ceiling
    above = nothing     # lowest position found over the ceiling
    # Settle on the best position found under the ceiling, re-setting it if the
    # search last left the potentiometer somewhere else.
    function settle()
        bpos, blimit = below
        if bpos != pos
            blimit = set_digpot!(light, bpos)
            blimit <= ceiling || error(
                "TCubeLaser $(light.serialNo): the max-current limit read $(blimit) mA on re-setting position $(bpos), above max_current = $(ceiling) mA")
        end
        return blimit
    end
    for _ in 1:16
        if limit <= ceiling
            below = (pos, limit)
            # Up only by whole estimated steps; none fits -> this is it.
            steps = floor(Int, (ceiling - limit) / DIGPOT_STEP_ESTIMATE_mA)
            next = min(pos + steps, upper)
            above !== nothing && (next = min(next, above - 1))
            next <= pos && return settle()
        else
            above = above === nothing ? pos : min(above, pos)
            pos == DIGPOT_MIN_POS && error(
                "TCubeLaser $(light.serialNo): even the lowest potentiometer position gives a limit of $(limit) mA, above max_current = $(ceiling) mA")
            next = max(pos - max(1, ceil(Int, (limit - ceiling) / DIGPOT_STEP_ESTIMATE_mA)), DIGPOT_MIN_POS)
            below !== nothing && next <= below[1] && return settle()
        end
        pos = next
        limit = set_digpot!(light, pos)
    end
    error("TCubeLaser $(light.serialNo): the max-current clamp did not settle under max_current = $(ceiling) mA")
end

"""
    photocurrent_from_code(light::TCubeLaser{ConstantPhotocurrent}, code)

Decode a closed-loop setpoint or photocurrent reading to amps: `0..32767` ([`SETPOINT_PROTOCOL_MAX`](@ref))
spans `0..pd.tia_range`. The one definition [`setoutputpower!`](@ref),
[`measured_photocurrent`](@ref) and [`photocurrent_code`](@ref) share.
"""
photocurrent_from_code(light::TCubeLaser, code, tia_range::Float64) =
    Float64(code) / SETPOINT_PROTOCOL_MAX * tia_range

"""
    photocurrent_code(light::TCubeLaser{ConstantPhotocurrent}, photocurrent_A)

Encode a photocurrent in A as the closed-loop setpoint, with the same guarantee
as [`setpoint_code`](@ref): the decoded photocurrent never exceeds the request.
Throws, naming the DIP switch, if the request is above the amplifier's full
scale: no software setting can reach it.
"""
function photocurrent_code(light::TCubeLaser{ConstantPhotocurrent}, photocurrent_A::Float64)
    range = light.pd.tia_range
    (isfinite(photocurrent_A) && photocurrent_A >= 0) || throw(ArgumentError(
        "TCubeLaser $(light.serialNo): photocurrent must be finite and non-negative, got $(photocurrent_A) A"))
    code = floor(photocurrent_A / range * SETPOINT_PROTOCOL_MAX)
    code <= SETPOINT_PROTOCOL_MAX || throw(ArgumentError(
        "TCubeLaser $(light.serialNo): $(photocurrent_A) A of photocurrent is above the amplifier's full scale of $(range) A. " *
        "No software setting can reach it: select a less sensitive range on the rear-panel DIP switch and state it in tia_range."))
    while code > 0 && photocurrent_from_code(light, code, range) > photocurrent_A
        code -= 1.0
    end
    return UInt16(code)
end

"""
    check_power(light::TCubeLaser{ConstantPhotocurrent}, power_mW::Float64)

Validate a requested output power against `properties.min_power..max_power`,
throwing an `ArgumentError` naming the request and both bounds. Returns
`power_mW`. The power-mode counterpart of [`check_current`](@ref).
"""
function check_power(light::TCubeLaser{ConstantPhotocurrent}, power_mW::Float64)
    lo, hi = light.properties.min_power, light.properties.max_power
    (isfinite(power_mW) && lo <= power_mW <= hi) || throw(ArgumentError(
        "TCubeLaser $(light.serialNo): requested output power $(power_mW) mW is outside the allowed range " *
        "[$(lo), $(hi)] mW at the laser output (properties.min_power, properties.max_power)"))
    return power_mW
end

# ---------------------------------------------------------------------------
# Verified reads, for the one-off checks in `initialize` and the setters
# ---------------------------------------------------------------------------

"Request twice, wait, then read the status word: a fresh read, not the polled cache."
function read_status_fresh(serialNo::AbstractString)
    request_twice(LD_RequestStatusBits, "LD_RequestStatusBits", serialNo)
    return UInt32(LD_GetStatusBits(serialNo))
end

"Fresh read of the raw photocurrent word, signed: two `LD_RequestReadings`, then the reading."
function read_photocurrent_word(light::TCubeLaser)
    serialNo = light.serialNo
    request_twice(LD_RequestReadings, "LD_RequestReadings", serialNo)
    return Int(LD_GetPhotoCurrentReading(serialNo))
end

"""
    SETPOINT_CONFIRM_TIMEOUT_S, SETPOINT_READBACK_TOLERANCE

How long [`send_setpoint`](@ref) waits for the polled setpoint to show the code
it sent, in seconds (a `Ref` so the test suite can shorten it), and how many
codes the read-back may differ by: a TLD001 can read back one code low.
"""
const SETPOINT_CONFIRM_TIMEOUT_S = Ref(1.0)
const SETPOINT_READBACK_TOLERANCE = 2

"""
    send_setpoint(light::TCubeLaser, code::UInt16, gen=nothing)

Send a setpoint **with the output on** and wait for the controller to report it
back within `SETPOINT_READBACK_TOLERANCE` codes, throwing if it does not.
Only call it with the output enabled. Nothing is recorded by this function.
A `light_on` passes the `gen` it began at, and nothing is sent once it is [`superseded`](@ref).

# The setpoint only takes while the output is ON

Verified on a device, and the single most important fact about this controller:

- `LD_SetLaserSetPoint` sent while the output is **disabled** is **ignored**.
  On the next `LD_EnableOutput` the controller runs on whatever setpoint it had
  stored. That can be a word above full scale: the diode then goes straight to
  its current limit, whatever had been "set".
- Sent while the output is **enabled**, it takes within about one poll.
- `LD_GetLaserSetPoint` reports the controller's setpoint only while the output
  is enabled (it can read back one code low). With the output
  off it returns a stale word unrelated to anything sent.

So this driver never sends a setpoint with the output off. `setcurrent!` and
`setoutputpower!` record the request and, if the output is on, send and confirm
it; if it is off, the request is applied by `light_on` immediately after it
enables the output. `light_off` zeroes the setpoint BEFORE disabling, so the
controller's stored setpoint is 0 and the next enable starts dark rather than
at a stale value.

`[limitation]` between `LD_EnableOutput` and the setpoint that follows it
(a few ms, one USB round trip) the controller runs on its stored setpoint. After
a `light_off` from this driver that is 0; on a controller last left by other
software it may be anything up to full scale, bounded only by the current limit
(the max-current clamp in power mode).
"""
function send_setpoint(light::TCubeLaser, code::UInt16, gen::Union{Nothing,Int}=nothing)
    serialNo = light.serialNo
    superseded(light, gen) && throw(superseded_error(light))
    check_err(LD_SetLaserSetPoint(serialNo, code), "LD_SetLaserSetPoint", serialNo)
    close_enough(r) = abs(Int(r) - Int(code)) <= SETPOINT_READBACK_TOLERANCE
    deadline = time() + SETPOINT_CONFIRM_TIMEOUT_S[]
    readback = LD_GetLaserSetPoint(serialNo)
    while !close_enough(readback) && time() < deadline
        sleep(0.02)
        superseded(light, gen) && throw(superseded_error(light))
        readback = LD_GetLaserSetPoint(serialNo)
    end
    close_enough(readback) || error(
        "TCubeLaser $serialNo: sent setpoint $(code) but the controller reports $(readback) after $(SETPOINT_CONFIRM_TIMEOUT_S[]) s")
    return nothing
end

"""
    send_setpoint_ramped(light::TCubeLaser, code::UInt16, from::Integer, gen=nothing)

Send a setpoint with the output on. In `ConstantPhotocurrent` mode, if
`pd.ramp_step_mW` is finite (see [`PhotodiodeLoop`](@ref), which also records
why the ramp exists) an upward step of more than that many mW is walked up from
`from`, one step every `pd.ramp_step_s`; the final code is confirmed by
[`send_setpoint`](@ref). `from` is what the DRIVER knows the controller holds
(`light_on` passes 0; `setoutputpower!` passes the code of its previous request),
never `LD_GetLaserSetPoint`, which returns a stale word right after an
enable. Downward steps, `ramp_step_mW = Inf` and open loop are one
write, and open loop ignores `from`. `gen` is [`send_setpoint`](@ref)'s, and stops the ramp too.
"""
send_setpoint_ramped(light::TCubeLaser{ConstantCurrent}, code::UInt16, from::Integer, gen::Union{Nothing,Int}=nothing) =
    send_setpoint(light, code, gen)
function send_setpoint_ramped(light::TCubeLaser{ConstantPhotocurrent}, code::UInt16, from::Integer,
    gen::Union{Nothing,Int}=nothing)
    serialNo, pd = light.serialNo, light.pd
    isfinite(pd.ramp_step_mW) || return send_setpoint(light, code, gen)   # ramp off: one write
    step = max(1, round(Int, pd.ramp_step_mW / 1000 / pd.wa_calibration / pd.tia_range * SETPOINT_PROTOCOL_MAX))
    if 0 <= from && Int(code) - from > step
        for c in (from + step):step:(Int(code) - 1)
            superseded(light, gen) && throw(superseded_error(light))
            check_err(LD_SetLaserSetPoint(serialNo, UInt16(c)), "LD_SetLaserSetPoint", serialNo)
            sleep(pd.ramp_step_s)
        end
    end
    send_setpoint(light, code, gen)
end

"""
    check_lock(light::TCubeLaser{ConstantPhotocurrent}, code)

After a setpoint, wait `pd.lock_check_s`, then make its own fresh reads: the photocurrent
word ([`read_photocurrent_word`](@ref)), then the status word ([`read_status_fresh`](@ref)),
and compare them with what `code` requests. It throws on the first of these that holds, in
this order:

1. the measured photocurrent exceeds `pd.lock_ratio` times the request: the loop has
   probably locked at a high current whatever is requested (the failure the ramp works
   around; see [`PhotodiodeLoop`](@ref)). This is tested before the status read, so a lock
   trips about 2 x `REQUEST_WAIT_S` sooner;
2. the status reports the current limit reached (`0x400`): the loop is at the clamp and the
   power is not being held;
3. the measured photocurrent is below the request divided by `pd.lock_ratio`: the loop is
   not holding its setpoint.

The test is two-sided because a loop driven to the clamp, by a request the clamp cannot
reach or by a photodiode giving fewer counts per mW than at calibration, reads low. `code`
is the final code its caller confirmed (after any ramp); intermediate ramp steps are not
checked. At `code == 0` it waits `lock_check_s` and runs only the `0x400` test (no
photocurrent read): a zero request has no lock and no deficit, but a controller at its
current limit is still a fault. Its own reads cost about `lock_check_s + 4 x
REQUEST_WAIT_S` (`+ 2 x` at `code == 0`). It never disables the output by itself; its callers do. A no-op in open
loop.

`[limitation]` the thresholds and the wait are unvalidated on hardware (the one lock measured
read about 2.2 times the photocurrent requested). A false trip refuses, which is the safe direction.

`[limitation]` that `0x400` sets when the *closed* loop saturates is read from the Kinesis
header, not observed.

`[limitation]` a loop slower than `lock_check_s` to reach 2/3 of an upward step false-trips,
which refuses (the safe direction).
"""
check_lock(light::TCubeLaser{ConstantCurrent}, code) = nothing
function check_lock(light::TCubeLaser{ConstantPhotocurrent}, code)
    pd, serialNo = light.pd, light.serialNo
    sleep(pd.lock_check_s)
    requested = photocurrent_from_code(light, code, pd.tia_range)
    measured = NaN
    if code > 0
        measured = photocurrent_from_raw(light, read_photocurrent_word(light), pd.tia_range)
        measured > pd.lock_ratio * requested && error(
            "TCubeLaser $(light.serialNo): loop lock suspected: the photodiode reads $(measured) A for a request of $(requested) A " *
            "(ratio $(measured / requested), limit $(pd.lock_ratio)). The output should be treated as running away from its setpoint. " *
            "Construct the laser with the ramp (ramp_step_mW = 3.0) and try again.")
    end
    bits = read_status_fresh(serialNo)
    bits & STATUS_BITS.saturated != 0 && error(
        "TCubeLaser $serialNo: the controller reports its current limit reached (status 0x400) holding a request of $(requested) A" *
        "$(code > 0 ? "; the photodiode reads $(measured) A" : " (a zero request)"). The loop is at the clamp and the power is not being held: the request needs more " *
        "current than the clamp allows, or the photodiode gives fewer counts per mW than at calibration (a moved DIP switch or " *
        "a changed TIA gain; see CALIBRATION.md).")
    code > 0 && measured < requested / pd.lock_ratio && error(
        "TCubeLaser $serialNo: the photodiode reads $(measured) A for a request of $(requested) A, below 1/$(pd.lock_ratio) " *
        "of it after $(pd.lock_check_s) s: the loop is not holding its setpoint. Check the photodiode and the calibration (CALIBRATION.md).")
    return nothing
end

"""
    REFERENCE_DWELL_S

How long the calibration-reference re-check holds the diode at `ref_current_mA` before it reads the photodiode.
Fixed and short, so the reference emission does not grow with `lock_check_s`. The diode current settles far faster.

`[limitation]` unvalidated on hardware.
"""
const REFERENCE_DWELL_S = 0.1

"""
    check_scale!(light::TCubeLaser{ConstantPhotocurrent}, gen)

The calibration-reference re-check: runs at most once per `initialize`
(`pd.scale_checked` and `pd.scale_refused`, both cleared by every `initialize`, successful
or failed), from
[`light_on`](@ref) right after `require_clamp`. A no-op in open loop.

With no reference (`pd.ref_current_mA` is `NaN`) it logs one `@warn`, sets
`scale_checked` and makes no SDK calls. With one, it checks `ref_current_mA` against
the current ceiling (nothing is sent if that throws), zeroes and disables the output,
enters open loop ([`set_open_loop!`](@ref), which confirms it from a fresh status read
before the enable), enables, sends the setpoint for `ref_current_mA` (after the enable: a
setpoint sent with the output off is ignored), waits [`REFERENCE_DWELL_S`](@ref), reads the
photocurrent, zeroes and disables again, and restores closed loop
([`set_closed_loop!`](@ref)). It then compares the reading, decoded with `pd.tia_range`,
with `pd.ref_photocurrent_A`: it passes iff the reading is within a factor
`pd.ref_ratio` of it, either way. The output is off afterwards, and `light_on` continues
with its own enable.

Any failure inside the re-check (a `set_open_loop!` refusal, a command error, or a mismatch)
latches the refusal until the next `initialize`: `scale_refused` is set before the check
starts and cleared only on a pass, so every later `light_on` refuses at once, without
lighting the diode again. A `light_off` during the re-check ([`superseded`](@ref)) ends it without a verdict: nothing is
latched, the diode is not lit again, and the next `light_on` puts closed loop back if the re-check ended in open loop
(`pd.left_in_open_loop`) and makes the re-check. A command failure is also cleaned up
([`disable_after_failure`](@ref)) and rethrown; a mismatch leaves the output off and
closed loop restored. Whatever it throws (that latched refusal, a reference above the
ceiling, a failure or a mismatch), `light_on` first switches the output off
([`disable_after_failure`](@ref)) when it may be on, as for a `require_clamp` refusal, then
rethrows; the log says whether that switch-off worked.

The reference is in amps, decoded with `tia_range`. A range the reading does not follow,
or a `tia_range` relabelled with W/A kept, fails the re-check. A
correct range change, where the words do follow, passes.

`[limitation]` the reference emission (open loop at `ref_current_mA` for about
`REFERENCE_DWELL_S + 2 x REQUEST_WAIT_S` plus the setpoint confirm, no longer tied to
`lock_check_s`) happens before the user's request at the first `light_on`.

`[limitation]` unvalidated on hardware.
"""
check_scale!(light::TCubeLaser{ConstantCurrent}, gen::Int) = nothing
function check_scale!(light::TCubeLaser{ConstantPhotocurrent}, gen::Int)
    pd, serialNo = light.pd, light.serialNo
    pd.scale_refused && error(
        "TCubeLaser $serialNo: light_on refused: the calibration-reference re-check failed since the last initialize (a mismatch, or a command or mode failure during it), " *
        "and the diode is not lit again to re-check it. " *
        "Fix the setup or recalibrate (CALIBRATION.md), then call initialize.")
    pd.scale_checked && return nothing
    if isnan(pd.ref_current_mA)
        @warn "TCubeLaser $serialNo: no calibration reference (ref_current_mA, ref_photocurrent_A), so the photodiode scale re-check is skipped for this initialize; check_lock's two-sided test is the only guard against a scale change since calibration. See CALIBRATION.md."
        pd.scale_checked = true
        return nothing
    end
    superseded(light, gen) && throw(superseded_error(light))
    pd.scale_refused = true                      # any failure from here to the pass latches until initialize
    check_current(light, pd.ref_current_mA)      # within the programmed clamp; nothing is sent if not
    open_loop = false
    word = try
        zero_then_disable(light)                  # the mode command is never sent while the diode is lit
        superseded(light, gen) && throw(superseded_error(light))
        open_loop = true
        set_open_loop!(light)                     # LD_SetOpenLoopMode, output off, open loop confirmed before the enable
        enable_output!(light, gen)
        send_setpoint(light, setpoint_code(light, pd.ref_current_mA), gen)   # after the enable: a setpoint sent with the output off is ignored
        sleep(REFERENCE_DWELL_S)
        w = read_photocurrent_word(light)
        superseded(light, gen) && throw(superseded_error(light))   # the output went off under the reading
        zero_then_disable(light)                  # off, and stored setpoint 0, before the mode command
        set_closed_loop!(light)
        w
    catch
        if superseded(light, gen)
            pd.scale_refused = false              # no verdict
            open_loop && (pd.left_in_open_loop = true)    # perhaps: the next safety check looks, and puts closed loop back
            throw(superseded_error(light))
        end
        disable_after_failure(light, "the calibration-reference re-check")
        rethrow()
    end
    measured = photocurrent_from_raw(light, word, pd.tia_range)
    ref = pd.ref_photocurrent_A
    if !(ref / pd.ref_ratio <= measured <= ref * pd.ref_ratio)
        error(
            "TCubeLaser $serialNo: light_on refused: at the calibration reference, $(pd.ref_current_mA) mA in open loop, the photodiode reads $(measured) A " *
            "where $(ref) A was recorded (allowed: within a factor of $(pd.ref_ratio)). The photodiode's counts per mW are not those of the calibration: " *
            "a moved DIP switch, a changed TIA gain, a tia_range that no longer matches the amplifier, or a changed diode or photodiode. " *
            "Recalibrate and record a new reference (CALIBRATION.md). The output is off.")
    end
    pd.scale_refused = false
    pd.scale_checked = true
    return nothing
end

"""
    intended_code(light::TCubeLaser)

The setpoint the driver's recorded request asks for: `setpoint_code(drive_current)`
in `ConstantCurrent` mode, `photocurrent_code(output_power_requested)` in
`ConstantPhotocurrent` mode, and 0 when nothing has been requested. What
`light_on` sends right after enabling the output.
"""
function intended_code(light::TCubeLaser{ConstantCurrent})
    isnan(light.drive_current) && return UInt16(0)
    check_current(light, light.drive_current) # the ceiling may have dropped since setcurrent!
    return setpoint_code(light, light.drive_current)
end
intended_code(light::TCubeLaser{ConstantPhotocurrent}) =
    isnan(light.pd.output_power_requested) ? UInt16(0) :
    photocurrent_code(light, light.pd.output_power_requested / 1000 / light.pd.wa_calibration)

"Whether a setpoint has been requested since construction: what `light_on` sends if not is 0."
has_request(light::TCubeLaser{ConstantCurrent}) = !isnan(light.drive_current)
has_request(light::TCubeLaser{ConstantPhotocurrent}) = !isnan(light.pd.output_power_requested)

# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

"""
    initialize(light::TCubeLaser)

Open the controller, start background polling ([`POLL_INTERVAL_MS`](@ref)),
put it in the laser's [`RegulationMode`](@ref), and record the controller's own
diode current limit in `light.controller_max_current`. It never enables the
output, and it leaves it OFF: in both modes, right after polling starts and
before the mode command is sent, it zeroes the setpoint and disables the output
([`zero_then_disable`](@ref)), so the mode command is never sent while the diode
is lit and `properties.is_on` is false afterwards. Polling starts first because the setpoint read-back that every verified
write depends on only refreshes through it (see
[`SETPOINT_CONFIRM_TIMEOUT_S`](@ref)).

`ConstantCurrent`: `LD_SetOpenLoopMode`, then a fresh status read that confirms open loop
(it throws if the controller still reports closed loop), then the limit read. If the controller's
limit is above `max_current`, the potentiometer is then lowered until it is not
([`lower_open_loop_clamp!`](@ref)) and `controller_max_current` is the limit
that results; if it is at or below `max_current` the potentiometer is never
touched, so a limit a rig set lower by hand stays. If lowering fails, it warns the same way and goes on, so
`initialize` never fails here where 0.2.4 did not; `light_on` then refuses while
the current limit stored in the controller is above `max_current`. `[limitation]` lowering the
potentiometer has run on a device in closed loop only, not yet in open loop.

`ConstantPhotocurrent` -- the closed-loop entry sequence. Every step is a
refusal that cannot be retrofitted after a diode is damaged, so none may be
simplified away:

1. Read the status bits. Require the key switch (`0x2`) and the interlock
   (`0x8`); throw naming which is missing.
2. Decode the photodiode amplifier range from `0x10`-`0x80`: exactly one bit, or
   throw; and throw if it disagrees with `pd.tia_range`, naming both and the
   rear-panel switch. A range moved between sessions is a silent factor-of-ten
   error in every commanded power. `[limitation]` the check reads the status bits;
   on one controller the photodiode words did not follow a DIP switch move that the
   bits did. The calibration reference is the check that
   does not depend on the bits.
3. Program the clamp, **the only real protection in power mode**, because the
   loop raises current by itself to hold its setpoint (and a blocked photodiode
   drives it straight to the clamp): [`program_clamp!`](@ref) leaves the
   max-current potentiometer at the highest position whose limit, as the
   controller itself reports it after leaving adjust mode, is `<= max_current`.
   `pd.max_current_clamp` records that reported limit, never a request or a
   value computed from a position (the header's position scale does not give
   the limit; see `DIGPOT_STEP_ESTIMATE_mA`).
4. `LD_SetClosedLoopMode`, then re-read the bits and require `0x4`.
5. `LD_SetWACalibFactor(pd.wa_calibration)` and read it back within `Cfloat`
   tolerance, so the front panel and this driver display the same number. The
   factor scales the controller's display only; the driver does its own
   conversion.

The calibration-reference re-check is **not** run here: `initialize` never emits.
It runs at the first power-mode [`light_on`](@ref) after each `initialize`.

If any step after `LD_Open` fails, the handle is closed before the error
propagates -- a half-open controller refuses the next `LD_Open` and so blocks
the retry -- and the original error is the one raised. A failure before the initial
disable (polling that does not start) disables first, so a controller found
emitting is not left so. If the cleanup's disable fails,
`properties.is_on` is `true`, since the diode may still be lit. A power-mode failure
leaves the output off. It sets `pd.max_current_clamp` to `NaN` first, so a failed
re-initialize cannot leave a stale clamp.

It deliberately does **not** touch `light.max_current`: that field is the
caller's ceiling for this diode, and overwriting it with the controller's
(typically 160-220 mA) limit silently widened the range `setcurrent!` validates
against, so a rig that asked for an 80 mA ceiling got the controller's instead.

With a `modulator` the sequence ends, the output still off, with
[`begin_modulation!`](@ref): the modulator is opened (its output claimed, 0 V), the control
source is recorded (once per open/close cycle: a second `initialize` keeps the first) and set
to 3, software + external (never 5 or 7: the front knob adds an offset). A failure there
releases the modulator, closes the handle as for any other failed step and is the error
raised.

Verified on a device with the output off: polling refreshes the setpoint cache; a plain potentiometer set is ignored
and adjust mode is required, with a pause before leaving it; the limit the
controller reports is the truth, not the header's scale; entering closed loop
sets status bit `0x4`; the W/A factor reads back. `[limitation]` the second flag
of `LD_EnableMaxCurrentAdjust` (always passed `false`) is not verified.
"""
function initialize(light::TCubeLaser)
    if light.modulator === nothing
        bump_generation!(light)      # a `light_on` still in its checks enables nothing any more
        return _initialize(light)    # clears `closing` once the controller is open
    end
    # Under the light's lock, after superseding any activation in flight (which then throws and touches nothing).
    lock(light.lock) do
        light.closing = false
        bump_generation!(light)
        light.arming = false
        _initialize(light)
    end
end

function _initialize(light::TCubeLaser)
    reset_loop_state!(light)
    serialNo = light.serialNo
    check_err(TLI_BuildDeviceList(), "TLI_BuildDeviceList", serialNo)
    numdev = TLI_GetDeviceListSize()

    check_err(LD_Open(serialNo), "LD_Open", serialNo)
    light.connected = true
    light.modulator === nothing && (light.closing = false)     # with one, `initialize` cleared it under the light's lock
    # The output is unconfirmed-off until a disable succeeds: whatever the controller was left in, an early failure below
    # must still disable it, and with a modulator a later shutdown retry must know.
    light.disable_pending = true
    try
        # A success FLAG, not a status code: `false` is the failure.
        check_flag(LD_StartPolling(serialNo, POLL_INTERVAL_MS), "LD_StartPolling", serialNo)
        sleep(REQUEST_WAIT_S[])
        # (A modulator still open from an earlier initialize may hold a level: `zero_then_disable` writes its 0 V first.)
        # Whatever else left the output on, it is off before the mode command
        # is sent, and `is_on` is false afterwards.
        try
            zero_then_disable(light)
        catch
            light.properties.is_on = true
            @error "TCubeLaser $serialNo: initialize could not disable the output; it may still be ON at the controller's stored setpoint"
            rethrow()
        end
        enter_mode!(regulation_mode(light), light)
        # The diode current limit has its OWN request in the Kinesis API, and
        # a generic readings request does not stand in for it. Reading the limit
        # without it can hand back a stale or never-populated cache -- and this
        # value feeds `effective_max_current`, so a stale one widens or narrows
        # the ceiling `setcurrent!` enforces. Read from the Kinesis header; not
        # checked on a device.
        request_twice(LD_RequestLaserDiodeMaxCurrentLimit, "LD_RequestLaserDiodeMaxCurrentLimit", serialNo)
        out = LD_GetLaserDiodeMaxCurrentLimit(serialNo)
        record_controller_limit!(light, out)
        lower_open_loop_clamp!(light)
        # With the output off: open the modulator (0 V), record the control source, set source 3.
        begin_modulation!(light)
    catch err
        err isa CommandNotReturned && rethrow()   # the connection stays open for the disable that follows a late enable
        # The open succeeded, so this handle is ours to close; a controller
        # left open refuses the next `LD_Open` and so blocks the retry. The
        # close is reported but never rethrown: the failure that stopped
        # initialization is the one the caller needs.
        light.disable_pending && disable_after_failure(light, "initialize")
        end_modulation!(light)   # a modulator opened by this or an earlier initialize: restore the source, release the output (once the output is off)
        try
            close_connection!(light)
        catch closeerr
            @error "TCubeLaser $serialNo: LD_Close failed while cleaning up a failed initialize" exception = closeerr
        end
        rethrow()
    end

    @info "Laser initialized" serialNo devices = numdev mode = nameof(typeof(regulation_mode(light))) controller_max_current = "$(light.controller_max_current) mA" enforced_max_current = "$(effective_max_current(light)) mA"
    return nothing
end

"""
    close_connection!(light::TCubeLaser)

Stop polling and close the Kinesis handle. No `light_on` enables from here on, until an `initialize` has opened it again.
"""
function close_connection!(light::TCubeLaser)
    serialNo = light.serialNo
    light.closing = true
    try
        LD_StopPolling(serialNo) # returns Cvoid: no status to check
    catch stoperr
        @error "TCubeLaser $serialNo: LD_StopPolling failed" exception = stoperr
    end
    LD_Close(serialNo) # returns Cvoid: no status to check
    light.connected = false
    return nothing
end

# Every initialize, successful or not, starts from no programmed clamp and an un-run reference re-check.
reset_loop_state!(::TCubeLaser{ConstantCurrent}) = nothing
function reset_loop_state!(light::TCubeLaser{ConstantPhotocurrent})
    pd = light.pd
    pd.max_current_clamp = NaN
    pd.scale_checked = false
    pd.scale_refused = false
    pd.zero_failed = false
    pd.left_in_open_loop = false
    return nothing
end

enter_mode!(::ConstantCurrent, light::TCubeLaser) = set_open_loop!(light)

"`LD_SetClosedLoopMode`, then a fresh status read must report closed loop (`0x4`)."
function set_closed_loop!(light::TCubeLaser)
    serialNo = light.serialNo
    check_err(LD_SetClosedLoopMode(serialNo), "LD_SetClosedLoopMode", serialNo)
    read_status_fresh(serialNo) & STATUS_BITS.closed_loop != 0 || error(
        "TCubeLaser $serialNo: LD_SetClosedLoopMode returned success but the status word does not report closed loop (0x4)")
    return nothing
end

"""
    set_open_loop!(light::TCubeLaser)

`LD_SetOpenLoopMode`, then a fresh status read must report open loop (`0x4` clear).
Used by open-loop `initialize` and by the reference re-check.
"""
function set_open_loop!(light::TCubeLaser)
    serialNo = light.serialNo
    check_err(LD_SetOpenLoopMode(serialNo), "LD_SetOpenLoopMode", serialNo)
    bits = read_status_fresh(serialNo)
    bits & STATUS_BITS.closed_loop == 0 || error(
        "TCubeLaser $serialNo: LD_SetOpenLoopMode returned success but the status word still reports closed loop (status 0x$(string(bits; base=16))); the diode is not enabled")
    return nothing
end

function enter_mode!(::ConstantPhotocurrent, light::TCubeLaser)
    serialNo, pd = light.serialNo, light.pd
    name = "TCubeLaser $serialNo"

    # 1. key switch and interlock
    bits = read_status_fresh(serialNo)
    missing_bits = [label for (label, bit) in (("key switch (0x2)", STATUS_BITS.key), ("interlock (0x8)", STATUS_BITS.interlock))
                    if bits & bit == 0]
    isempty(missing_bits) || error("$name: refusing closed loop: $(join(missing_bits, " and ")) not set (status 0x$(string(bits; base=16)))")

    # 2. the amplifier range the controller reports must be the one stated
    reported = LightSourceInterface.tia_range_from_word(bits)
    isnan(reported) && error("$name: refusing closed loop: the status word reports no single photodiode range (status 0x$(string(bits; base=16)))")
    isapprox(reported, pd.tia_range; rtol=1e-9) || error(
        "$name: refusing closed loop: the controller's photodiode range is $(reported) A but tia_range states $(pd.tia_range) A. " *
        "Check the rear-panel DIP switch; the calibration is only valid on the range it was measured on.")

    # 3. the clamp, as the controller itself reports it (the output is off:
    # `initialize` zeroed and disabled it before this). Recorded only once the
    # whole sequence has succeeded, so a failure below leaves it NaN.
    clamp = program_clamp!(light)

    # 4. closed loop, verified
    set_closed_loop!(light)

    # 5. the display calibration, verified
    check_err(LD_SetWACalibFactor(serialNo, Cfloat(pd.wa_calibration)), "LD_SetWACalibFactor", serialNo)
    request_twice(LD_RequestWACalibFactor, "LD_RequestWACalibFactor", serialNo)
    wa = Float64(LD_GetWACalibFactor(serialNo))
    isapprox(wa, pd.wa_calibration; rtol=1e-6) || error(
        "$name: set the W/A calibration factor to $(pd.wa_calibration) but the controller reports $(wa)")
    pd.max_current_clamp = clamp
    return nothing
end

"""
    light_on(light::TCubeLaser)

Enable the controller's output, then immediately send the setpoint the driver's
recorded request asks for ([`intended_code`](@ref)) and confirm it, then record
`properties.is_on`. The setpoint has to follow the enable: the controller
ignores setpoints while its output is off ([`send_setpoint`](@ref)).
Called while the output is already on, this re-sends the recorded request,
replacing any lower value set from Kinesis or the front panel. If nothing has
been requested yet, setpoint 0 is sent, with a warning. In `ConstantCurrent`
mode `drive_current` is checked against the current ceiling before the enable,
so nothing is sent if that throws.

If the setpoint cannot be sent or confirmed after the enable, the setpoint is
zeroed, the output is disabled again and the original error rethrown
([`disable_after_failure`](@ref)). `properties.is_on` is then what
the cleanup left: `false` if the disable succeeded, `true` if it failed too
(both failures are logged), so a failed `light_on` never records a lit diode as
off. In `ConstantPhotocurrent` mode the setpoint is ramped from 0 when the laser
was built with a finite `ramp_step_mW`, and [`check_lock`](@ref) then runs; a
suspected loop lock is a failure after the enable like any other, so the output
is disabled and the error rethrown. `check_lock` is two-sided: it also refuses when the
controller reports its current limit reached (`0x400`) or the photocurrent is below
1/`lock_ratio` of the request.

The first power-mode `light_on` after each `initialize` also runs the calibration-reference
re-check ([`check_scale!`](@ref)): with a reference it drives the diode in open loop at
`ref_current_mA` for about `REFERENCE_DWELL_S + 2 x REQUEST_WAIT_S` plus the setpoint
confirm (not tied to `lock_check_s`), reads the photodiode and refuses on a mismatch,
leaving the output off; a mismatch latches until the next `initialize`, and later
`light_on` calls refuse without lighting the diode again. Without a reference it warns
once and carries on.

A safety check that refuses while the output may be on zeroes and disables it first.

A `light_off`, `initialize` or `shutdown` from another task while this call is in its checks, which wait for
fresh readings, wins: nothing is enabled after it, and this call throws "superseded".

`[limitation]` Between the enable and the setpoint the controller runs on its
stored setpoint, bounded in hardware only by its current-limit potentiometer;
see [`TCubeLaser`](@ref).

`[limitation]` Called while the output is already on with a finite
`ramp_step_mW`, the ramp starts from 0 again, so the output dips to one step
and ramps back up. That is deliberate: the ramp starts only from what the driver
knows the controller holds, and a value set from the front panel would make any
other starting point a jump.

A `ConstantPhotocurrent` laser refuses until `initialize` has programmed and
verified its clamp (`pd.max_current_clamp` is not `NaN`), and re-checks the
controller before it emits: a fresh status read must report closed loop and the photodiode range `tia_range` states, and a
fresh read of the controller's limit must not exceed `max_current`, or the
programmed clamp by more than 0.5 mA, about half a potentiometer step (a
controller power cycle can restore the pot).

`[limitation]` those checks add two fresh reads (about 4 x `REQUEST_WAIT_S`), and
`check_lock` adds `lock_check_s` plus about 4 x `REQUEST_WAIT_S`, to every closed-loop
`light_on` and `setoutputpower!`; unvalidated on hardware.

# With a modulator

Under the light's lock: write level 0 to the modulator (a throw enables nothing); `require_clamp`
and `check_scale!` as above; enable (after a generation check); send USB setpoint 0 and read it back; arm.
Unlocked: wait [`MOD_SETTLE_S`](@ref) (1.3 s). Under the lock again: if `light_off`, `initialize`,
`shutdown` or another `light_on` took over meanwhile, throw and write nothing; else put the CURRENT request
on the modulator. Then, unlocked, confirm that the setpoint register shows it
([`confirm_modulated_setpoint`](@ref)) and run `check_lock` in closed loop, re-checking the generation. A
throw disables first and then writes 0, sending no USB zero, and rethrows. `[limitation]` One `light_on` costs 1.3 s more and a read-back;
a second `light_on` while on reruns all of it, dark meanwhile. See [`light_on_modulated`](@ref).
"""
function LightSourceInterface.light_on(light::TCubeLaser)
    light.modulator === nothing || return light_on_modulated(light)
    serialNo = light.serialNo
    # A light_off, initialize or shutdown from here on changes `generation`. It has switched the output off, or thrown to its
    # own caller, and what the controller does afterwards is not this call's: this call then sends nothing more, cleans nothing up and throws.
    gen = light.generation[]
    light.closing && error("TCubeLaser $serialNo: light_on refused: the connection is closed or a shutdown has begun (initialize clears it)")
    try
        _require_clamp(regulation_mode(light), light, "light_on")
        check_scale!(light, gen)
    catch
        # A refusal while the output may be on (an earlier switch-off failed, or the reference is above the clamp)
        # zeroes and disables it first. Finding out waits for a reading, and a shutdown can come in meanwhile.
        may_be_on = !superseded(light, gen) && output_may_be_on(light)
        superseded(light, gen) && throw(superseded_error(light))
        may_be_on && disable_after_failure(light, "light_on (a safety check refused while the output may be on)")
        rethrow()
    end
    light.pd isa PhotodiodeLoop && light.pd.zero_failed && @warn "TCubeLaser $serialNo: the last setpoint zero failed, so the controller's stored setpoint may be stale (after a failed re-check, the calibration-reference word read as a power target); the first moments after this enable may run toward it, bounded by the programmed clamp"
    has_request(light) || @warn "TCubeLaser $(serialNo): light_on before any setpoint was requested; sending setpoint 0, since the controller's stored setpoint cannot be trusted"
    code = intended_code(light)
    # `enable_output!` records the light on (or unknown) from the moment the
    # enable is sent (Codex C3); a failed enable is rolled back like a failed
    # setpoint, since the SDK may report a failure for an enable that took (C2).
    try
        enable_output!(light, gen)
        send_setpoint_ramped(light, code, 0, gen)   # the ramp starts from 0: every disable in this driver zeroes first
        check_lock(light, code)
    catch
        superseded(light, gen) && throw(superseded_error(light))
        disable_after_failure(light, "enable or setpoint after enable")
        rethrow()
    end
    superseded(light, gen) && throw(superseded_error(light))
    println("$(light.laser_color)" * "_laser is on")
    return nothing
end

# Open loop (Codex C1 and C4): between the enable and the setpoint that follows
# it the diode runs on the controller's stored setpoint, which this driver cannot
# clear with the output off. The only bound on that interval is the current
# limit stored in the controller, so it is read fresh before every enable and
# the enable is refused if it is above max_current.
function _require_clamp(::ConstantCurrent, light::TCubeLaser, op)
    limit = read_limit_mA(light)
    limit > light.max_current && error(
        "TCubeLaser $(light.serialNo): $op refused: the current limit stored in the controller reads $(limit) mA, above max_current = $(light.max_current) mA. " *
        "Between the enable and the setpoint the diode runs on the controller's stored setpoint, bounded only by that limit. " *
        "Lower the controller's current limit (front-panel encoder or software) to max_current or below, or call initialize to lower it.")
    return nothing
end
function _require_clamp(::ConstantPhotocurrent, light::TCubeLaser, op)
    isnan(light.pd.max_current_clamp) && error(
        "TCubeLaser $(light.serialNo): $op refused: the max-current clamp has not been programmed and verified. " *
        "Call initialize first; it is the only real protection in closed loop.")
    # Fresh reads, not the polled cache: the mode or the pot may have changed
    # since initialize (front panel, or a controller power cycle).
    bits = read_status_fresh(light.serialNo)
    if light.pd.left_in_open_loop && bits & STATUS_BITS.closed_loop == 0
        # This driver's own doing: a `light_off` came between the two mode commands of the calibration-reference re-check.
        # (A `light_on` that is overtaken at this point sends these commands too: off and closed loop, as they should be.)
        zero_then_disable(light)                  # the mode command is never sent while the diode is lit
        set_closed_loop!(light)
        bits = read_status_fresh(light.serialNo)
    end
    light.pd.left_in_open_loop = false            # a later open loop is not this driver's
    bits & STATUS_BITS.closed_loop != 0 || error(
        "TCubeLaser $(light.serialNo): $op refused: the controller is not in closed loop (status 0x$(string(bits; base=16))); " *
        "was the mode changed on the front panel? Call initialize again.")
    reported = LightSourceInterface.tia_range_from_word(bits)
    isnan(reported) && error(
        "TCubeLaser $(light.serialNo): $op refused: the status word reports no single photodiode range (status 0x$(string(bits; base=16))). Call initialize again.")
    isapprox(reported, light.pd.tia_range; rtol=1e-9) || error(
        "TCubeLaser $(light.serialNo): $op refused: the controller's photodiode range is $(reported) A but tia_range states $(light.pd.tia_range) A. " *
        "Check the rear-panel DIP switch; the calibration is only valid on the range it was measured on.")
    # The clamp is the highest pot position whose limit is <= max_current, so
    # one step up already exceeds max_current; half a step (~0.4 mA) of slack
    # above the recorded clamp catches that drift too.
    limit = read_limit_mA(light)
    (limit > light.max_current || limit > light.pd.max_current_clamp + 0.5) && error(
        "TCubeLaser $(light.serialNo): $op refused: the controller's max-current clamp reads $(limit) mA, above the $(light.pd.max_current_clamp) mA " *
        "that initialize programmed. The clamp may have been reset by a controller power cycle: call initialize again.")
    return bits
end

# Whether the output may be on: the driver's record, else a fresh status read. A failed read counts as on.
function output_may_be_on(light::TCubeLaser)
    light.properties.is_on && return true
    try
        return read_status_fresh(light.serialNo) & STATUS_BITS.output_enabled != 0
    catch
        return true
    end
end

"""
    require_clamp(mode::RegulationMode, light::TCubeLaser, op)

The pre-enable safety check of `mode` (`_require_clamp`). A safety check that refuses
while the output may be on zeroes and disables it first, then rethrows (#74 review M1).
"""
function require_clamp(mode::RegulationMode, light::TCubeLaser, op)
    try
        return _require_clamp(mode, light, op)
    catch
        output_may_be_on(light) && disable_after_failure(light, "$op (a safety check refused while the output may be on)")
        rethrow()
    end
end

"""
    setcurrent!(light::TCubeLaser{ConstantCurrent}, current::Float64)

Set the diode drive current, in **mA**.

Validates through [`check_current`](@ref), so an out-of-range request throws
before anything reaches the controller, and encodes through
[`setpoint_code`](@ref), whose guarantee is that the *decoded* current never
exceeds the requested one. With the output **on** -- the driver recorded it on, or a fresh status read
reports it (not the polled word, which can lag a `light_off` by one poll) -- the setpoint is sent and confirmed from the controller's
read-back. A stale status bit can no longer drop a request silently: the send is
attempted and confirmed, or it throws. With the output **off**, it is
recorded and `light_on` applies it right after enabling -- the controller would
ignore it now ([`send_setpoint`](@ref)).

# The bottom of the range commands nothing

Because the encoding only ever rounds down, a positive request smaller than one
code encodes to code `0`: at the default scale that is any request below
`220 / 32767 ≈ 0.006714` mA, so a **zero current setpoint** is sent. That is not
the same as turning the laser off: this path does not disable the output and
does not touch `properties.is_on`. Use [`light_off`](@ref) to stop emission.
Rounding such a request up would command more current than was asked for, which
is the rule this driver will not break -- but `drive_current` records the
**requested** current, not the zero that was commanded.

On success, `light.drive_current` holds the accepted current, in mA, and the
deprecated `properties.power` holds [`legacy_power`](@ref)'s figure, as it did
in 0.2.4.

`[limitation]` With the output on, a setpoint the controller does not confirm
throws and leaves the output on, at a setpoint that may be the new or the old
one. There is no cleanup: 0.2.4's `setpower` never disabled on a failed write.

With a `modulator`, the same checks run, and then, with the output on (the driver's
record), the level is written to the modulator: one write, no USB call, no read-back, no
wait. With the output off nothing is written. An `ArgumentError` from the modulator changes
nothing (the old level stays recorded); any other throw writes 0 (tried), disables the
output and rethrows.
"""
function LightSourceInterface.setcurrent!(light::TCubeLaser{ConstantCurrent}, current::Float64)
    check_current(light, current)
    code = setpoint_code(light, current)
    if light.modulator !== nothing
        return lock(light.lock) do   # one critical section: the write, the record and the state it depends on
            written = set_level_modulated!(light, current)   # on: one modulator write, no USB call; off or arming: nothing
            light.drive_current = current
            light.properties.power = legacy_power(light, current)
            println("Laser current set to $current mA", written ? "" : " (output off: applied at light_on)")
            nothing
        end
    end
    # Fresh when the driver recorded the output off: the polled word can still
    # say on just after a light_off, and a send then would wait out its confirm.
    on = light.properties.is_on || read_status_fresh(light.serialNo) & STATUS_BITS.output_enabled != 0
    on && send_setpoint(light, code)
    light.drive_current = current
    light.properties.power = legacy_power(light, current) # deprecated; see legacy_power
    println("Laser current set to $current mA", on ? "" : " (output off: applied at light_on)")
    return nothing
end

"""
    setoutputpower!(light::TCubeLaser{ConstantPhotocurrent}, power_mW::Float64)

Command the optical power at the laser output, in mW -- the plane where
`pd.wa_calibration` was measured. Not the power at the sample.

1. Refuse unless `initialize` programmed the clamp, and re-check the controller:
   a fresh status read must report closed loop and the photodiode range `tia_range` states, and a fresh limit read must not
   exceed `max_current`, or the programmed clamp by more than 0.5 mA, about half
   a potentiometer step. `[limitation]` this adds two fresh
   reads (about 4 x `REQUEST_WAIT_S`), and `check_lock` (step 6) adds `lock_check_s`
   plus about 4 x `REQUEST_WAIT_S`, to every call; unvalidated on hardware.
2. [`check_power`](@ref) against `properties.min_power..max_power`.
3. Decide on the fresh status word step 1 returned: refuse unless it reports closed
   loop, or if the photodiode amplifier is over range (the status flag, or, with the
   output on, a fresh photocurrent word of -32768). An under-range flag with the output on
   only warns (the resolution is reduced; the loop still regulates, as seen on
   a device); with the output off it is expected and ignored.
4. Convert: photocurrent `= power_mW / 1000 / wa_calibration` A, encoded by
   [`photocurrent_code`](@ref), rounding DOWN; above full scale it throws
   naming the DIP switch.
5. With the output on (the driver recorded it on, or the fresh status word
   reports it; a stale status bit cannot drop the send silently, it is attempted
   and confirmed or it throws), send and confirm the setpoint
   ([`send_setpoint_ramped`](@ref), ramping from the code of the previous
   request, `0` if none); with it off, leave it for `light_on`
   ([`send_setpoint`](@ref)).
6. With the output on, [`check_lock`](@ref) after sending. A send or confirm
   failure, a suspected lock, a current limit reached (`0x400`) or a photocurrent
   below 1/`lock_ratio` of the request zeroes and disables the output, logs, and
   rethrows ([`disable_after_failure`](@ref)); `properties.is_on` is `true`
   afterwards only if the disable failed. The request is not recorded.
7. Record `pd.output_power_requested` and the DECODED `pd.photocurrent_requested`.

A safety check that refuses while the output may be on zeroes and disables it first.

`[limitation]` the lock check's threshold and wait are unvalidated on hardware
(see [`check_lock`](@ref)).

It never touches `drive_current`: the loop owns the current. Whether the light
at the output matches is a question for a power meter; see
[`indicated_output_power`](@ref) and [`loop_status`](@ref).

# With a modulator

Steps 2 and 4 run (the clamp must have been programmed; the request is checked against
`properties` and the amplifier's full scale), and then, with the output on (the driver's
record), the level is written to the modulator: one write, with no USB call, no fresh
read, no `check_lock` and no ramp (a MOD IN jump from 0 V never locked the loop, 15 of 15).
With the output off nothing is written. An `ArgumentError` from the modulator changes
nothing; any other throw writes 0 (tried), disables the output and rethrows.
`[limitation]` Between `light_on`s nothing watches the level; poll [`loop_status`](@ref).
"""
function LightSourceInterface.setoutputpower!(light::TCubeLaser{ConstantPhotocurrent}, power_mW::Float64)
    if light.modulator !== nothing
        isnan(light.pd.max_current_clamp) && error(
            "TCubeLaser $(light.serialNo): setoutputpower! refused: the max-current clamp has not been programmed and verified. " *
            "Call initialize first; it is the only real protection in closed loop.")
        check_power(light, power_mW)
        code = photocurrent_code(light, power_mW / 1000 / light.pd.wa_calibration)   # refuses above full scale; nothing is sent
        return lock(light.lock) do   # one critical section: the write, the record and the state it depends on
            written = set_level_modulated!(light, power_mW)   # on: one modulator write, no USB call; off or arming: nothing
            light.pd.output_power_requested = power_mW
            light.pd.photocurrent_requested = photocurrent_from_code(light, code, light.pd.tia_range)
            println("Laser output power set to $power_mW mW (photocurrent setpoint $(light.pd.photocurrent_requested) A)",
                    written ? "" : " (output off: applied at light_on)")
            nothing
        end
    end
    bits = require_clamp(ConstantPhotocurrent(), light, "setoutputpower!")
    check_power(light, power_mW)
    pd, serialNo = light.pd, light.serialNo
    on = light.properties.is_on || bits & STATUS_BITS.output_enabled != 0
    on && (pd.scale_refused || !pd.scale_checked) && @warn "TCubeLaser $serialNo: the photodiode scale is unchecked (the calibration re-check was refused or has not run), so the delivered power may differ from the request (twice it at half the photodiode gain); " *
        (pd.scale_refused ? "re-initialize after fixing the setup or recalibrating (light_on refuses until then)" : "recalibrate or call light_on")
    overrange = try
        bits & STATUS_BITS.tia_over != 0 || (on && read_photocurrent_word(light) == PHOTOCURRENT_OVER_RANGE)
    catch
        on && disable_after_failure(light, "setoutputpower! (photocurrent read)")
        rethrow()
    end
    if overrange
        on && disable_after_failure(light, "setoutputpower! (photodiode amplifier over range)")
        error(
            "TCubeLaser $serialNo: setoutputpower! refused: the photodiode amplifier reports OVER range, so the loop's feedback is invalid")
    end
    # UNDER range means the photocurrent is small for the selected range, not
    # that it is invalid: a controller set the flag at low power while the loop
    # regulated correctly. Warn only.
    (bits & STATUS_BITS.tia_under != 0 && on) && @warn(
        "TCubeLaser $serialNo: the photodiode amplifier reports UNDER range with the output on; the photocurrent is small for the selected range and its resolution is reduced")
    code = photocurrent_code(light, power_mW / 1000 / pd.wa_calibration)
    if on
        # What the controller holds is the previous request (read BEFORE `pd` is updated).
        from = isnan(pd.photocurrent_requested) ? 0 : Int(photocurrent_code(light, pd.photocurrent_requested))
        try
            send_setpoint_ramped(light, code, from)
            check_lock(light, code)
        catch
            disable_after_failure(light, "setoutputpower! (setpoint or lock check)")
            rethrow()
        end
    end
    pd.output_power_requested = power_mW
    pd.photocurrent_requested = photocurrent_from_code(light, code, pd.tia_range)
    println("Laser output power set to $power_mW mW (photocurrent setpoint $(pd.photocurrent_requested) A)",
            on ? "" : " (output off: applied at light_on)")
    return nothing
end

"""
    zero_then_disable(light::TCubeLaser)

Send setpoint 0, then disable the output, then record `properties.is_on =
false`. The controller keeps its setpoint across a disable and ignores
setpoints while its output is off, so the zero has to come first: the next
enable then starts dark rather than on a stale value. The zero is one write
([`zero_setpoint`](@ref)) with no status read and no read-back wait: commands
to the controller are handled in order, so it lands before the disable. A
failed zero is logged, before the disable, and never prevents it; a failed
disable throws and leaves `properties.is_on` unchanged. The driver's recorded
request is kept, and `light_on` re-applies it.
"""
function zero_then_disable(light::TCubeLaser)
    serialNo = light.serialNo
    # With a modulator that is open, its level is zeroed first, and the USB zero is sent ONLY if that succeeded: a USB
    # write at a MOD IN level would absorb the level. If it failed, the USB write is skipped and the output disabled.
    zerr = mod_zero!(light)
    if zerr === nothing
        zeroed = zero_setpoint(light)
        isnothing(zeroed) || @error "TCubeLaser $serialNo: zeroing the setpoint before disable failed ($zeroed); the controller's stored setpoint was not cleared"
    else
        zeroed = "skipped, the MOD IN level is unknown ($zerr)"
        @warn "TCubeLaser $serialNo: not zeroing the setpoint before the disable: $zeroed. A USB write at a MOD IN level would absorb the level; the controller's stored setpoint is not cleared."
    end
    note_zero!(light, zeroed)
    disable_now!(light)
    propagate_interrupt(zerr)   # an interrupted 0 V write passes on only after the disable
    return nothing
end

"""
    disable_after_failure(light::TCubeLaser, what)

Cleanup after `what` failed while the output may be lit: zero the setpoint, then
disable the output, never throwing. `properties.is_on` becomes `false` if the
disable succeeded and `true` if it failed, since the diode may still be lit. One
`@error` names `what` and every cleanup failure. The caller rethrows its own
error. The zero comes first for the reason [`zero_then_disable`](@ref) gives:
the next enable must start dark, not on a stale setpoint.
"""
function disable_after_failure(light::TCubeLaser, what::AbstractString)
    serialNo = light.serialNo
    light.modulator === nothing || return disable_after_failure_modulated(light, what)
    zeroed = zero_setpoint(light)
    note_zero!(light, zeroed)
    disabled, offerr = false, nothing
    try
        disable_now!(light)
        disabled = true
    catch err
        offerr = err
    end
    disabled || (light.properties.is_on = true)    # possibly on; `disable_now!` records off
    zeronote = isnothing(zeroed) ? "" : "; zeroing the setpoint failed ($zeroed)"
    if disabled
        @error "TCubeLaser $serialNo: $what failed; output disabled$zeronote"
    else
        @error "TCubeLaser $serialNo: $what failed and the disable failed ($offerr)$zeronote; the output may still be ON at the controller's stored setpoint"
    end
    return disabled
end

# Record a setpoint zero's outcome in `pd.zero_failed` (power mode), before the disable. A failed zero sets it. A
# zero sent with the output off is ignored by the controller, so only one sent while the output is recorded on
# (`properties.is_on`) clears it; `initialize` clears it too.
function note_zero!(light::TCubeLaser, zeroed)
    light.pd isa PhotodiodeLoop || return nothing
    if !isnothing(zeroed)
        light.pd.zero_failed = true
    elseif light.properties.is_on
        light.pd.zero_failed = false
    end
    return nothing
end

"""
    zero_setpoint(light::TCubeLaser)

Send setpoint 0 while the output is still on, so the controller does not keep
the last current for its next enable. Never throws: returns `nothing` on
success, otherwise the failure (a status code or an exception) for the caller
to report.
"""
function zero_setpoint(light::TCubeLaser)
    try
        status = LD_SetLaserSetPoint(light.serialNo, UInt16(0))
        return status == 0 ? nothing : "status $status"
    catch err
        return err
    end
end

"""
    light_off(light::TCubeLaser)

Zero the setpoint while the output is still on, then disable the output, then
record it ([`zero_then_disable`](@ref)). A failed zero is logged and does not
throw, since the output is still turned off; a failed disable throws and leaves
`properties.is_on` unchanged. The recorded request (`drive_current`, or
`pd.output_power_requested`) is kept, so `light_on` returns to it. A `light_on` still running in
another task enables nothing after this returns. When that `light_on` hangs in the enable command, this, called on another
thread, sends the disable after [`ENABLE_WAIT_S`](@ref) (0.5 s) and throws, with `is_on` still `true`; see "Locking" on
[`TCubeLaser`](@ref) for what that needs. With a `modulator`
the output is disabled first, at once, without waiting for the light's lock or a MOD IN write, and level 0 is written
after (a failure is logged and does not stop the switch-off); no USB zero is sent.
"""
function LightSourceInterface.light_off(light::TCubeLaser)
    if light.modulator === nothing
        bump_generation!(light)
        zero_then_disable(light)
    else
        light_off_modulated(light)    # disables at once, then writes level 0 (a failure is logged, never prevents the switch-off)
    end
    println("$(light.laser_color)" * "_laser is off")
    return nothing
end

"""
    shutdown(light::TCubeLaser)

Zero the setpoint and disable the output ([`zero_then_disable`](@ref)), stop
polling and close the connection. A failed zero is logged; a failed disable
throws, but the connection is closed either way: leaving the Kinesis handle open
would also block the reconnection a caller needs in order to retry the disable. (Only while an enable hangs does it stay
open, for the disable that follows a late enable: call `shutdown` again.) It is final: until the next `initialize`, `light_on`
throws.

With a `modulator`: the output is disabled first, at once; then level 0 is written and, only if the
disable succeeded, the control source recorded by `initialize` is restored and the modulator closed
(0 V, then its output is released). A failure there is thrown after the connection is closed, and
the output stays claimed until the next `shutdown` retries it. A disable that failed stays pending:
the source and the claim are kept, and the next `shutdown` reopens the handle to retry it.
"""
function shutdown(light::TCubeLaser)
    light.modulator === nothing || return shutdown_modulated(light)
    light.closing = true            # final: no `light_on` enables from here on (initialize clears it)
    bump_generation!(light)
    return _shutdown(light)
end

function _shutdown(light::TCubeLaser)
    try
        zero_then_disable(light)
    catch e
        e isa CommandNotReturned || close_connection!(light)
        rethrow()
    end
    close_connection!(light)
    println("$(light.laser_color)" * "_laser is shutdown")
    return nothing
end

# ---------------------------------------------------------------------------
# Readbacks
# ---------------------------------------------------------------------------

"""
    measured_current(light::TCubeLaser)

The diode drive current the controller reports, in mA: a polled cache read (see
[`POLL_INTERVAL_MS`](@ref)), decoded by [`setpoint_current`](@ref). The reading
is signed; -32768..32767 represents -220..+220 mA (Kinesis header).
"""
function LightSourceInterface.measured_current(light::TCubeLaser)
    raw = Int(LD_GetLaserDiodeCurrentReading(light.serialNo))
    return setpoint_current(light, raw)
end

"""
    measured_photocurrent(light::TCubeLaser)

The monitor photodiode current the controller reports, in A: a polled cache
read, scaled over the amplifier range -- `pd.tia_range` in `ConstantPhotocurrent`
mode, and in `ConstantCurrent` mode the range the status word reports (`NaN`
if it reports none). The reading is signed (a small negative offset at idle); a
raw value outside ±32767 is a protocol error and throws.

Available in both modes. In open loop it is what a W/A calibration is measured
against; see `CALIBRATION.md`.
"""
function LightSourceInterface.measured_photocurrent(light::TCubeLaser)
    raw = Int(LD_GetPhotoCurrentReading(light.serialNo))
    return photocurrent_from_raw(light, raw, photocurrent_range(light))
end

"""
    PHOTOCURRENT_OVER_RANGE

The raw photocurrent word the controller reports when the photodiode channel is
over range: `0x8000`, i.e. -32768 read signed. Seen on a device, where the
reading jumped straight to this value as the current rose. Decoded as `Inf`, and
reported by `loop_status` as `tia_over`.
"""
const PHOTOCURRENT_OVER_RANGE = -32768

# Signed: the idle reading is a small negative offset (a few counts), so
# a negative value is a reading, not a protocol error.
function photocurrent_from_raw(light::TCubeLaser, raw::Int, range::Float64)
    raw == PHOTOCURRENT_OVER_RANGE && return Inf
    abs(raw) <= SETPOINT_PROTOCOL_MAX || error(
        "TCubeLaser $(light.serialNo): photocurrent reading $(raw) is outside the protocol's ±$(SETPOINT_PROTOCOL_MAX)")
    return photocurrent_from_code(light, raw, range)
end

photocurrent_range(light::TCubeLaser{ConstantPhotocurrent}) = light.pd.tia_range
photocurrent_range(light::TCubeLaser{ConstantCurrent}) =
    LightSourceInterface.tia_range_from_word(LD_GetStatusBits(light.serialNo))

"""
    indicated_output_power(light::TCubeLaser{ConstantPhotocurrent})

[`measured_photocurrent`](@ref) x `pd.wa_calibration`, in mW at the laser
output. A conversion through a one-time calibration, not a measurement.
"""
LightSourceInterface.indicated_output_power(light::TCubeLaser{ConstantPhotocurrent}) =
    measured_photocurrent(light) * light.pd.wa_calibration * 1000

"""
    loop_status(light::TCubeLaser)

One snapshot of the controller: the status word and both readings, all polled
cache reads. See the interface's [`loop_status`](@ref) for the fields.
"""
function LightSourceInterface.loop_status(light::TCubeLaser)
    word = UInt32(LD_GetStatusBits(light.serialNo))
    current = measured_current(light)
    range = regulation_mode(light) isa ConstantPhotocurrent ? light.pd.tia_range :
            LightSourceInterface.tia_range_from_word(word)
    photocurrent = photocurrent_from_raw(light, Int(LD_GetPhotoCurrentReading(light.serialNo)), range)
    commanded = regulation_mode(light) isa ConstantPhotocurrent ? !isnan(light.pd.output_power_requested) :
                !isnan(light.drive_current)
    return LightSourceInterface.status_snapshot(word, current, photocurrent;
        threshold_current=light.threshold_current, commanded=commanded)
end

"""
    tcube_get_current(light::TCubeLaser)

Read the diode current the controller reports, in mA, with an explicit
`LD_RequestReadings` and wait rather than the polled cache. Slower than
[`measured_current`](@ref), and independent of whether polling refreshes the
cache.
"""
function tcube_get_current(light::TCubeLaser)
    serialNo = light.serialNo
    request_twice(LD_RequestReadings, "LD_RequestReadings", serialNo)
    out = LD_GetLaserDiodeCurrentReading(serialNo)
    return setpoint_current(light, out)
end


"""
    setupIO(light::TCubeLaser)

Create the NI-DAQmx analogue-output task that drives this laser's modulation
input, and store it in `light.task_mod`.

Pass `daq_device=` and `ao_channel=` to the constructor to name the device and
channel explicitly. When they are `nothing` the historical behaviour is kept --
the **second** discovered device and its **second** AO channel -- because
changing which analogue output a working rig drives is not something a driver
should do quietly. What changed is that the discovery path now validates:
where it used to raise a bare `BoundsError` on a single-device rig, it says
what it found and what to pass instead.
"""
function setupIO(light::TCubeLaser)
    Base.depwarn("setupIO(light) is deprecated; construct the laser with modulator = NIDAQModulator(channel = \"<device>/ao<n>\", v_range = (0.0, 5.0), per_volt = ...) " *
                 "and the driver opens and closes the output, and sets the level through setoutputpower!/setcurrent!", :setupIO)
    devs = NIDAQcard.showdevices(light.daq)
    device = if light.daq_device === nothing
        length(devs) >= 2 || error("TCubeLaser $(light.serialNo): setupIO defaults to the 2nd DAQ device, but discovery found $(length(devs)): $(join(devs, ", ")). Pass `daq_device=` to TCubeLaser to name one.")
        devs[2]
    else
        light.daq_device in devs || error("TCubeLaser $(light.serialNo): daq_device \"$(light.daq_device)\" is not among the DAQ devices found: $(join(devs, ", ")).")
        light.daq_device
    end

    channelsAO = NIDAQcard.showchannels(light.daq, "AO", device)
    channel = if light.ao_channel === nothing
        length(channelsAO) >= 2 || error("TCubeLaser $(light.serialNo): setupIO defaults to the 2nd AO channel of \"$device\", but it has $(length(channelsAO)): $(join(channelsAO, ", ")). Pass `ao_channel=` to TCubeLaser to name one.")
        channelsAO[2]
    else
        light.ao_channel in channelsAO || error("TCubeLaser $(light.serialNo): ao_channel \"$(light.ao_channel)\" is not among the AO channels of \"$device\": $(join(channelsAO, ", ")).")
        light.ao_channel
    end

    light.task_mod = NIDAQcard.createtask(light.daq, "AO", channel)
    return nothing
end

function set_modvoltage(light::TCubeLaser, voltage::Float64)
    Base.depwarn("set_modvoltage(light, volts) is deprecated; construct the laser with modulator = NIDAQModulator(channel = \"<device>/ao<n>\", v_range = (0.0, 5.0), per_volt = ...) " *
                 "and set the level through setoutputpower!/setcurrent!. A raw voltage is absorbed by the next USB setpoint (the controller has one setpoint register).", :set_modvoltage)
    NIDAQcard.setvoltage(light.daq, light.task_mod, voltage)
    return nothing
end

"""
    export_state(light::TCubeLaser)

Snapshot for HDF5 serialization. Pure field reads: no transport call, so its
cost and failure modes do not depend on the controller. It records what was
COMMANDED and configured, not what was measured -- evidence that the loop held
its setpoint comes from [`loop_status`](@ref), which a rig logs with its own
timestamps.

Every laser: `regulation_mode` (`"ConstantCurrent"`/`"ConstantPhotocurrent"`),
`setpoint_unit` (`"mA"`/`"mW"`), `min_current_mA`, `max_current_mA`,
`controller_max_current`, `threshold_current_mA`, `drive_current`, `is_on` and
the identifiers and DAQ names.

`ConstantPhotocurrent` also: `power_reference` (`"laser output"`),
`min_output_power_mW`, `max_output_power_mW`, `wa_calibration_W_per_A`,
`tia_range_A`, `tec_stabilised` (`"true"`/`"false"`/`"unknown"`),
`max_current_clamp_mA`, `output_power_requested_mW`, `photocurrent_requested_A`.

0.2.4's keys are kept in both modes, with 0.2.4's values: `min_current`,
`max_current` (the fields, in mA), `power_unit`, `power`, `min_power` and
`max_power` (from `properties`). `power` is the deprecated uncalibrated linear
guess described in [`legacy_power`](@ref), written only by open-loop
`setcurrent!`; read `drive_current` instead.
"""
function export_state(light::TCubeLaser)
    mode = regulation_mode(light)
    attributes = Dict{String,Any}(
        "unique_id" => light.unique_id, "laser_color" => light.laser_color, "serialNo" => light.serialNo,
        "regulation_mode" => string(nameof(typeof(mode))),
        "setpoint_unit" => mode isa ConstantPhotocurrent ? "mW" : "mA",
        "min_current_mA" => light.min_current, "max_current_mA" => light.max_current,
        "controller_max_current" => light.controller_max_current,
        "threshold_current_mA" => light.threshold_current,
        "max_setcurrent" => light.max_setcurrent, "max_setpoint" => light.max_setpoint,
        # `nothing` is not an HDF5-writable attribute value; "" means "not set".
        "daq_device" => something(light.daq_device, ""), "ao_channel" => something(light.ao_channel, ""),
        "drive_current" => light.drive_current,
        "is_on" => light.properties.is_on,
        # 0.2.4's keys, kept next to the new ones.
        "min_current" => light.min_current, "max_current" => light.max_current,
        "power_unit" => light.properties.power_unit, "power" => light.properties.power,
        "min_power" => light.properties.min_power, "max_power" => light.properties.max_power,
    )
    if mode isa ConstantPhotocurrent
        pd = light.pd
        merge!(attributes, Dict{String,Any}(
            "power_reference" => "laser output",
            "min_output_power_mW" => light.properties.min_power,
            "max_output_power_mW" => light.properties.max_power,
            "wa_calibration_W_per_A" => pd.wa_calibration,
            "tia_range_A" => pd.tia_range,
            # `missing` is not an HDF5-writable attribute value.
            "tec_stabilised" => pd.tec_stabilised === missing ? "unknown" : string(pd.tec_stabilised),
            "max_current_clamp_mA" => pd.max_current_clamp,
            "output_power_requested_mW" => pd.output_power_requested,
            "photocurrent_requested_A" => pd.photocurrent_requested,
        ))
    end
    data = nothing
    children = Dict{String,Any}(
        "daq" => export_state(light.daq) # export_state function from NIDAQcard module
    )
    light.modulator === nothing || (children["modulator"] = export_state(light.modulator))

    return attributes, data, children
end

"""
    EXPORT_STATE_2ARG_WARNED

Whether the deprecated 2-argument `export_state` has already attempted
its warning in this session. Not `@warn`'s `maxlog=1`, so that the warning is
testable more than once per process; `Threads.Atomic` rather than a plain `Ref`
because a check followed by a store lets two concurrent callers both warn and
is a data race besides. Reset it with `[] = false` in a test.
"""
const EXPORT_STATE_2ARG_WARNED = Threads.Atomic{Bool}(false)

"""
    export_state(light::TCubeLaser, ignored)

Deprecated forwarder to [`export_state(::TCubeLaser)`](@ref). Warns once per
session and ignores its second argument, which was never read.

It is kept because removing it would be a break for no benefit. The bug was the
*absence* of the 1-argument method -- `export_state(laser)` matched nothing on
this type and fell through to the throwing instrument-level stub -- so adding
that method is the whole fix, and a caller that had to pass a second argument
to get anything at all keeps working. The forwarder is scheduled for removal at the
next breaking release.
"""
function export_state(light::TCubeLaser, ignored)
    # Test-and-set in one atomic step: a plain `Ref` check followed by a store
    # lets two concurrent callers both observe `false` and both warn, and is a
    # data race besides. Note this is "attempt to warn once", not "display
    # once": a first call under a logger that swallows warnings still spends
    # the allowance.
    if !Threads.atomic_cas!(EXPORT_STATE_2ARG_WARNED, false, true)
        @warn "export_state(::TCubeLaser, x): the second argument is ignored and this method is deprecated; " *
              "call export_state(laser). The 2-argument form is scheduled for removal at the next breaking release." ignored_argument = ignored
    end
    return export_state(light)
end

"""
    tcube_refresh(light::TCubeLaser)

Removed in v0.2.3. Always throws; reaches no hardware.

It used to open the device, enable the output, drive a hardcoded **90 mA**,
sleep a second, then disable and close -- a bench procedure whose name warned
nobody, and the one function here that could raise the current on a diode
without being asked for a number. It is kept as a throwing stub rather than
deleted so that `using MicroscopeControl; tcube_refresh(laser)` still resolves
and explains itself, instead of failing with an `UndefVarError` that says
nothing about what the call used to do.
"""
function tcube_refresh(light::TCubeLaser)
    error("TCubeLaser $(light.serialNo): tcube_refresh was removed in v0.2.3 and does nothing. " *
          "It opened the controller, enabled the output, drove a hardcoded 90 mA for one second, " *
          "then disabled and closed -- a bench procedure whose name warned nobody about the current it " *
          "commanded. Use `setcurrent!(light, current)` (ConstantCurrent) or `setoutputpower!(light, mW)` " *
          "(ConstantPhotocurrent) with the value you want, which is checked before anything is sent; " *
          "`light_on`/`light_off` control the output.")
end
