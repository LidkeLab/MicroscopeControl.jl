# The NanoScanZ NZ100 piezo focus controller as a `Stage`: `NanoScanZStage`, over the link of `link.jl`.
#
# Written to the NanoScanZ manual (section 6.2) and what the controller did with its insert connected
# (`manuals/Prior/NZ100/BINDING.md`): `V,n` moves to absolute um and answers `R`; `PZ` then reads `n`. `PZ` is the
# position the controller was told, not a sensor reading, so the check after a move confirms only that the controller
# took the target. `$` reads 4 while moving (per the manual, never seen) and 0 otherwise. There is no stop command.
#
# Sent, and only these: `DATE`, `?`, `FOCUS`, `VER`, `PIEZORANGE`, `PZ`, `$` and `V,n`. Never sent: `PZ,n` and `Z` (set
# the counter and switch the display to relative mode), `PIEZORANGE,n`, `BAUD`, `SERIAL`, `M`, and `VALUEDIS`, which
# streams lines and leaves the next answer empty.

"""
    NanoScanZStage(; range_x = nothing, stagelabel = "NanoScanZ", link = HidLink(), tolerance = 0.1,
                   move_timeout_s = 5.0)

The piezo focus insert of a Prior NanoScanZ NZ100 controller, a one-axis [`Stage`](@ref): the axis is `x`, because the
shared one-axis panel reads `targ_x`, `real_x` and `range_x`. Positions are in um, absolute on the insert's own
scale (the controller's `V` command). `range_x = nothing` takes `(0.0, PIEZORANGE)` from the controller when
`initialize` runs (until then it is `(0.0, 0.0)`); a pair overrides it. Nothing is refused for being outside the range:
the controller answers `E,8` and the move throws.

**`PZ` is the position the controller was told, not a measurement.** `getposition` and `real_x` report the controller's
`PZ`, which, with the insert connected, read back the last `V` as sent; the true position is only on the controller's analog
sensor output. So the check at the end of a move (the position within `tolerance` um of the target) confirms only that
the controller took the target, not that the piezo arrived.

`link` is the [`HidLink`](@ref) to the controller, which `initialize` finds. `move` waits for the controller's moving
status to read zero, at most `move_timeout_s` seconds. Fields: `targ_x`, the target of the last accepted move (to three
decimals); `real_x`, the last `PZ`; `info`, text the controller gave, filled by `initialize`.

`home`, `servo` and `driftcorrection` are not implemented and throw, and so does `stopmotion`: the controller has no
stop command, and a move takes about 10 ms.
"""
mutable struct NanoScanZStage <: Stage
    link::PriorLink
    stagelabel::String
    units::String
    dimensions::Int
    connectionstatus::Bool
    range_x::Tuple{Float64,Float64}
    range_given::Bool                  # the caller gave `range_x`; else `initialize` reads `PIEZORANGE`
    targ_x::Float64
    real_x::Float64
    tolerance::Float64
    move_timeout_s::Float64
    info::Dict{String,String}
end

function NanoScanZStage(; range_x = nothing, stagelabel::AbstractString = "NanoScanZ", link::PriorLink = HidLink(),
                        tolerance::Real = 0.1, move_timeout_s::Real = 5.0)
    range = range_x === nothing ? (0.0, 0.0) : check_range("range_x", range_x)
    return NanoScanZStage(link, String(stagelabel), "um", 1, false, range, range_x !== nothing, 0.0, 0.0,
                          check_positive("tolerance", tolerance), check_positive("move_timeout_s", move_timeout_s),
                          Dict{String,String}())
end

"""
    initialize(stage::NanoScanZStage)

Open the controller's link and read what it is: `DATE`, `?`, `FOCUS` (through its `END`), `VER` and `PIEZORANGE` go into
`stage.info`; `PIEZORANGE` must be a number, else it throws, and it sets `range_x` unless the stage was given one.
`PZ` goes into `real_x` and `targ_x`. Nothing is ever sent that sets anything: not `PZ,n`, `Z`, `PIEZORANGE,n`,
`BAUD`, `M`, nor `VALUEDIS`, which streams lines. A failed `initialize` closes the link and throws.
"""
function initialize(s::NanoScanZStage)
    s.connectionstatus && error("NanoScanZStage is already initialized; shutdown it first")
    link = s.link
    open!(link, :nanoscanz)
    try
        info = s.info
        empty!(info)
        info["date"] = join(ask(link, "DATE"; lines = 2)::Vector{String}, "; ")
        info["controller"] = join(ask(link, "?"; lines = :end)::Vector{String}, "\n")
        info["focus"] = join(ask(link, "FOCUS"; lines = :end)::Vector{String}, "\n")
        info["version"] = ask(link, "VER")::String
        text = ask(link, "PIEZORANGE")::String
        info["piezorange"] = text
        travel = tryparse(Float64, strip(text))
        travel !== nothing && isfinite(travel) && travel > 0 ||
            error("the controller answered $(repr(text)) to \"PIEZORANGE\"; expected the travel in um as a number")
        s.range_given || (s.range_x = (0.0, travel))
        z = read_position(s)
        s.targ_x = z
        s.connectionstatus = true
    catch
        s.connectionstatus = false
        try
            close!(link)
        catch
        end
        rethrow()
    end
    return nothing
end

"""
    shutdown(stage::NanoScanZStage)

Close the controller's link. The piezo stays where it was commanded; use `move` to command it before shutting down
(the manual asks for 0 before the insert is unplugged).
"""
function shutdown(s::NanoScanZStage)
    s.connectionstatus = false
    close!(s.link)
    return nothing
end

# One read of `PZ`: sets `real_x` and returns it.
function read_position(s::NanoScanZStage)
    z = only(parse_numbers("PZ", ask(s.link, "PZ")::String, 1))
    s.real_x = z
    return z
end

"""
    move(stage::NanoScanZStage, z::Real; wait = true)

Move to `z` um, rounded to three decimals. Sends `V,<z>`, requires the answer `R` and sets `targ_x` to the value sent;
a refused command (`E,8` outside the travel, `E,n`) leaves it and throws.

With `wait = true` it then waits (see [`wait_idle`](@ref)): it polls the moving status `\$` and `PZ` every 20 ms until the
status reads zero, reads `PZ` once more and throws unless it is within `tolerance` um of the target. `PZ` is the commanded
position, so that check confirms only that the controller took the target. Past `move_timeout_s` seconds it throws.
With `wait = false` it returns as soon as the move is accepted. Throws `ArgumentError` for a non-finite `z`.
"""
function StageInterface.move(s::NanoScanZStage, z::Real; wait::Bool = true)
    isfinite(z) || throw(ArgumentError("z must be finite, got $z"))
    text = string(round(Float64(z); digits = 3) + 0.0)       # three decimals, and no negative zero
    expect(s.link, "V,$text", "R")
    s.targ_x = parse(Float64, text)
    wait && wait_idle(s)
    return nothing
end

"""
    PriorScientific.wait_idle(stage::NanoScanZStage)

Wait for the move to end and check it: every 20 ms read `PZ` (updating `real_x`) and the moving status `\$` until the status
is zero, read `PZ` once more, and throw unless it is within `tolerance` um of `targ_x`. If the status still reads moving
after `move_timeout_s` seconds (of the link's clock) it throws. Not exported.
"""
function wait_idle(s::NanoScanZStage)
    ended = poll_move(() -> read_position(s), () -> is_moving_answer("\$", ask(s.link, "\$")::String), s.link,
                      s.move_timeout_s)
    z = read_position(s)
    ended || error("NanoScanZStage: the move had not ended after $(s.move_timeout_s) s, PZ $z um, target $(s.targ_x) um")
    abs(z - s.targ_x) > s.tolerance &&
        error("NanoScanZStage: PZ reads $z um after the move, more than the tolerance of $(s.tolerance) um from " *
              "the target $(s.targ_x) um")
    return nothing
end

"""
    getposition(stage::NanoScanZStage) -> (z,)

Read `PZ`, set `real_x` and return `(z,)` in um. `PZ` is the position the controller was told, not a measurement.
"""
function StageInterface.getposition(s::NanoScanZStage)
    z = read_position(s)
    return (z,)
end

"""
    getrange(stage::NanoScanZStage) -> range_x

The travel in um: the pair the stage was given, else `(0.0, PIEZORANGE)` as read by `initialize`.
"""
StageInterface.getrange(s::NanoScanZStage) = s.range_x

"""
    stopmotion(stage::NanoScanZStage)

Throws `ArgumentError`: the NanoScanZ controller has no stop command, and a move takes about 10 ms.
"""
StageInterface.stopmotion(::NanoScanZStage) =
    throw(ArgumentError("the NanoScanZ controller has no stop command, and a move takes about 10 ms"))

"""
    export_state(stage::NanoScanZStage)

The stage's attributes: label, units, the position read now (`position_x`, the controller's `PZ`; the last-read position
and `position_fresh = false` when the read fails, so a save is never interrupted), the target, range, tolerance, the move
timeout, and the controller facts `initialize` read (`info_*`: the date, the `?` and `FOCUS` texts, the version and
`PIEZORANGE`). `position_x` is the position the controller was told, not a measurement.
"""
function export_state(s::NanoScanZStage)
    position, fresh = StageInterface._export_position(() -> StageInterface.getposition(s), s, (s.real_x,))
    attributes = Dict{String,Any}(
        "stage_label" => s.stagelabel,
        "units" => s.units,
        "dimensions" => s.dimensions,
        "connected" => s.connectionstatus,
        "position_x" => position[1],
        "position_fresh" => fresh,
        "target_x" => s.targ_x,
        "range_x" => collect(s.range_x),
        "tolerance" => s.tolerance,
        "move_timeout_s" => s.move_timeout_s)
    for (key, value) in s.info
        attributes["info_" * key] = value
    end
    return attributes, nothing, Dict{String,Any}()
end
