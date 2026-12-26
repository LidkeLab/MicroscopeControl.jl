# The ProScan II x-y stage controller as a `Stage`: `ProScanStage`, over the link of `link.jl`.
#
# Written to what the controller did (`manuals/Prior/H30/BINDING.md`): in standard mode (`COMP,0`) `G,x,y` answers `R`
# when the move is accepted and not when it ends, `$,S` reads nonzero until it ends and `PS` can be read meanwhile; a
# move toward an active limit is accepted and not done; and one move, the first after a stage was attached, ended far
# from its target at full speed. So `move` waits for the end by default and checks where the move ended.
#
# The exchanges go through `ask`, which holds the link's lock for one exchange at a time; the wait below never holds it
# across a poll, so `stopmotion` from another task runs between two polls.

const POLL_S = 0.02                               # between two status polls while a move runs

# --- helpers shared with nanoscanz.jl ----------------------------------------------------------------------------------
function check_positive(name::AbstractString, value::Real)
    isfinite(value) && value > 0 || throw(ArgumentError("$name must be positive and finite, got $value"))
    return Float64(value)
end

function check_range(name::AbstractString, range)
    (range isa Union{Tuple,AbstractVector} && length(range) == 2 && all(x -> x isa Real && isfinite(x), range) &&
     range[1] < range[2]) ||
        throw(ArgumentError("$name must be a pair (low, high) of finite numbers with low < high, got $(repr(range))"))
    return (Float64(range[1]), Float64(range[2]))
end

# `speed` and `acceleration`: `nothing`, or a whole number from 1 to 100 (percent of the controller's maximum).
function check_percent(name::AbstractString, value)
    value === nothing && return nothing
    value isa Real && isinteger(value) && 1 <= value <= 100 ||
        throw(ArgumentError("$name must be a whole number from 1 to 100, or nothing, got $(repr(value))"))
    return Int(value)
end

# The answer `text` to `command` as `n` finite numbers, or an error that quotes it (`NaN` and `Inf` parse, and are not
# positions).
function parse_numbers(command::AbstractString, text::AbstractString, n::Int)
    parts = split(strip(text), ',')
    values = length(parts) == n ? tryparse.(Float64, parts) : nothing
    (values === nothing || any(isnothing, values) || !all(isfinite, values)) &&
        error("the controller answered $(repr(text)) to $(repr(command)); expected $n comma-separated finite number(s)")
    return Float64[values...]
end

# Send `command` and require exactly `want` as its answer.
function expect(link::PriorLink, command::AbstractString, want::AbstractString)
    answer = ask(link, command)::String
    answer == want || error("the controller answered $(repr(answer)) to $(repr(command)); expected $(repr(want))")
    return nothing
end

# Whether the status answer `text` to `command` (`\$,S` or `\$`) says a move is running: any nonzero number.
function is_moving_answer(command::AbstractString, text::AbstractString)
    n = tryparse(Int, strip(text))
    n === nothing && error("the controller answered $(repr(text)) to $(repr(command)); expected a number")
    return n != 0
end

# Poll until the status says the move ended: read the position, then the status, every `POLL_S`. False if
# `timeout_s` passes first, on the link's clock.
function poll_move(read_position, read_moving, link::PriorLink, timeout_s::Float64)
    deadline = link_clock_ns(link) + round(Int64, timeout_s * 1e9)
    while true
        read_position()
        read_moving() || return true
        link_clock_ns(link) >= deadline && return false
        link_pause(link, POLL_S)
    end
end

# --- the type ----------------------------------------------------------------------------------------------------------
"""
    ProScanStage(; range_x, range_y, stagelabel = "ProScan II", link = HidLink(), speed = nothing,
                 acceleration = nothing, tolerance = 1.0, move_timeout_s = 600.0)

The x-y stage of a Prior ProScan II controller (an H30 with its H107 stage), a two-axis [`Stage`](@ref). Positions
are in um, as whole numbers: the controller counts 1 unit per um and keeps a count that starts wherever it was set,
so `range_x` and `range_y` (um, required) are the bounds the panel works within, not read from the controller. The
package enforces no limits and no speed: nothing is refused beyond a wrong argument, and the controller's own speed
and acceleration stay as found unless `speed` or `acceleration` (whole numbers from 1 to 100, percent of the
maximum) is given.

`link` is the [`HidLink`](@ref) to the controller, which `initialize` finds. A move is checked: `move` waits for the
move to end and throws if the controller's position count is not within `tolerance` um of the target on both axes; past
`move_timeout_s` seconds of waiting it throws. The position is the controller's step count, not a measurement: this
stage has no encoders, so a motor that lost steps reads as arrived. Fields: `targ_x`, `targ_y`, the target of the last
accepted move (the whole um sent); `real_x`, `real_y`, the position count at the last read; `info`, text the controller
gave and the settings found, filled by `initialize`.

`home`, `servo` and `driftcorrection` are not implemented and throw. The shared panel (`gui(stage)`) stays usable while a
move runs: its Stop stops the move, and an arrow sends the next one. The panel's
arrows and step boxes start at 1 um on this stage (`panel_step`), the smallest move it makes.
"""
mutable struct ProScanStage <: Stage
    link::PriorLink
    stagelabel::String
    units::String
    dimensions::Int
    connectionstatus::Bool
    range_x::Tuple{Float64,Float64}
    range_y::Tuple{Float64,Float64}
    targ_x::Float64
    targ_y::Float64
    real_x::Float64
    real_y::Float64
    speed::Union{Nothing,Int}
    acceleration::Union{Nothing,Int}
    tolerance::Float64
    move_timeout_s::Float64
    info::Dict{String,String}
    moves::Int                         # moves the controller has accepted, for one that waits to see that a later one came
end

function ProScanStage(; range_x, range_y, stagelabel::AbstractString = "ProScan II", link::PriorLink = HidLink(),
                      speed = nothing, acceleration = nothing, tolerance::Real = 1.0, move_timeout_s::Real = 600.0)
    return ProScanStage(link, String(stagelabel), "um", 2, false, check_range("range_x", range_x),
                        check_range("range_y", range_y), 0.0, 0.0, 0.0, 0.0, check_percent("speed", speed),
                        check_percent("acceleration", acceleration), check_positive("tolerance", tolerance),
                        check_positive("move_timeout_s", move_timeout_s), Dict{String,String}(), 0)
end

# --- lifecycle ---------------------------------------------------------------------------------------------------------
"""
    initialize(stage::ProScanStage)

Open the controller's link and read what it is: `DATE`, `VERSION`, `?` and `STAGE` go into `stage.info`. Then the
controller is put in standard mode with numeric errors: `COMP` is read first and the value found recorded
(`info["comp_found"]`), `COMP,0` and `ERROR,0` are sent, and `COMP` is read back and must be `0`. `SMS` (speed),
`SAS` (acceleration) and `BLSH` (backlash) are read and recorded (`info["sms_found"]`, ...); `SMS,<speed>` and
`SAS,<acceleration>` are sent only when the stage was given `speed` or `acceleration`, and read back. Each setting
changed is logged with the value found. The position (`PS`) goes into `real_x`, `real_y`, `targ_x` and `targ_y`. Nothing
else is sent: in particular no `RES`, `SS`, `SIS` or `PS,x,y`. `shutdown` restores nothing.

Throws if the stage is already initialized, if `speed` or `acceleration` is not `nothing` or a whole number from 1 to
100 (before anything is sent), or if the link or an answer fails; a failed `initialize` closes the link.
"""
function initialize(s::ProScanStage)
    s.connectionstatus && error("ProScanStage is already initialized; shutdown it first")
    check_percent("speed", s.speed)
    check_percent("acceleration", s.acceleration)
    link = s.link
    open!(link, :proscan)
    try
        info = s.info
        empty!(info)
        info["date"] = join(ask(link, "DATE"; lines = 2)::Vector{String}, "; ")
        info["version"] = ask(link, "VERSION")::String
        info["controller"] = join(ask(link, "?"; lines = :end)::Vector{String}, "\n")
        info["stage"] = join(ask(link, "STAGE"; lines = :end)::Vector{String}, "\n")

        found = ask(link, "COMP")::String
        info["comp_found"] = found
        found == "0" || @info "ProScanStage: COMP was $found (compatibility mode); setting COMP,0 (standard mode)"
        expect(link, "COMP,0", "0")
        expect(link, "ERROR,0", "0")
        back = ask(link, "COMP")::String
        back == "0" || error("the controller answered $(repr(back)) to COMP after COMP,0; expected \"0\"")
        info["comp"] = back
        @info "ProScanStage: sent ERROR,0 (numeric error codes)"

        for name in ("SMS", "SAS", "BLSH")                     # every setting is read before any is changed
            found = ask(link, name)::String
            info[lowercase(name) * "_found"] = found
            info[lowercase(name)] = found
        end
        for (name, want) in (("SMS", s.speed), ("SAS", s.acceleration))
            want === nothing && continue
            ask(link, "$name,$want")        # the read-back below is the check, whatever the acknowledgment is
            back = ask(link, name)::String
            back == string(want) ||
                error("the controller answered $(repr(back)) to $name after $name,$want; expected \"$want\"")
            info[lowercase(name)] = back
            @info "ProScanStage: $name was $(info[lowercase(name) * "_found"]), set to $back"
        end

        x, y = read_position(s)
        s.targ_x, s.targ_y = x, y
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
    shutdown(stage::ProScanStage)

Close the controller's link, if this stage opened it (`connectionstatus` is true): a stage whose `initialize` failed, or
that never ran, leaves a link another stage holds alone. The settings `initialize` changed are not restored, and a move still running is not
stopped (use `stopmotion` first).
"""
function shutdown(s::ProScanStage)
    s.connectionstatus || return nothing           # this stage did not open the link: it does not close it
    s.connectionstatus = false
    close!(s.link)
    return nothing
end

# --- motion ------------------------------------------------------------------------------------------------------------
# A target in um as the whole number the controller is sent.
function whole_um(name::AbstractString, v::Real)
    isfinite(v) || throw(ArgumentError("$name target must be finite, got $v"))
    try
        return round(Int, v)
    catch e
        e isa InexactError || rethrow()
        throw(ArgumentError("$name target $v does not round to a whole number of um the controller can be sent"))
    end
end

"""
    move(stage::ProScanStage, x::Real, y::Real; wait = true)

Move to `(x, y)` um, each rounded to the nearest whole number (ties to even). Sends `G,<x>,<y>`, requires the answer `R` (the controller
accepted the move) and sets `targ_x`, `targ_y` to the whole numbers sent; a refused command (`E,n`) leaves them.

With `wait = true` it then waits for the move to end (see [`wait_idle`](@ref)), and throws unless the position count
ended within `tolerance` um of this move's own target on both axes; if another move was accepted meanwhile (the stage's
`targ_*` changed) it throws, naming both targets. With `wait = false` it returns as soon as the move is accepted;
`wait_idle(stage)` does the waiting and the check later. Nothing is refused for being outside `range_x`, `range_y` or
toward a limit: a move toward an active limit is accepted by the controller and not done, which the check reports.
Throws `ArgumentError` for a non-finite `x` or `y`, or one that does not round to an `Int`; a command too long for one
report is refused by the link, as any command is.

The link's lock is held for one exchange at a time, so `stopmotion` from another task runs between two polls; the
waiting move then throws, because the stage stopped short.
"""
function StageInterface.move(s::ProScanStage, x::Real, y::Real; wait::Bool = true)
    tx = whole_um("x", x)
    ty = whole_um("y", y)
    expect(s.link, "G,$tx,$ty", "R")
    s.targ_x = tx
    s.targ_y = ty
    s.moves += 1
    wait && wait_for_move(s, Float64(tx), Float64(ty))
    return nothing
end

# One read of `PS`: sets `real_x`, `real_y` and returns them.
function read_position(s::ProScanStage)
    x, y = parse_numbers("PS", ask(s.link, "PS")::String, 2)
    s.real_x = x
    s.real_y = y
    return x, y
end

"""
    PriorScientific.wait_idle(stage::ProScanStage)

Wait for the move to end and check where it ended. Every 20 ms it reads the position (`PS`, updating `real_x` and
`real_y`) and the moving status (`\$,S`) until the status is zero, reads the position once more, and throws unless the
position count is within `tolerance` um of `targ_x`, `targ_y` on both axes (the controller's count, not a measurement); the message gives the target, the position and
the `LMT` answer (so a move refused by an active limit says so). If the move has not ended after `move_timeout_s` seconds
(of the link's clock) it throws, and the controller is not told to stop. A limit ends a move by itself, short of its
target and without an error line, so the check names the `LMT` answer. Not exported.
"""
wait_idle(s::ProScanStage) = wait_for_move(s, s.targ_x, s.targ_y)

# `wait_idle` against the target `(tx, ty)` a `move` sent, so that a move accepted meanwhile is not mistaken for this one.
# It then asks no more: several moves that each waited for the end of the last one would keep the link busy, and a
# `stopmotion` would not get its turn.
function wait_for_move(s::ProScanStage, tx::Float64, ty::Float64)
    mine = s.moves
    replaced() = s.moves != mine && (s.targ_x, s.targ_y) != (tx, ty)
    ended = poll_move(() -> read_position(s), () -> !replaced() && is_moving_answer("\$,S", ask(s.link, "\$,S")::String),
                      s.link, s.move_timeout_s)
    x, y = read_position(s)
    where_text = "at ($x, $y) um, target ($tx, $ty) um"
    ended || error("ProScanStage: the move had not ended after $(s.move_timeout_s) s, $where_text; the controller " *
                   "was not told to stop")
    replaced() &&
        error("ProScanStage: another move was accepted while this one waited (this move's target ($tx, $ty) um, the " *
              "stage's target now ($(s.targ_x), $(s.targ_y)) um); the stage is $where_text")
    if abs(x - tx) > s.tolerance || abs(y - ty) > s.tolerance
        limits = try
            ask(s.link, "LMT")::String
        catch e
            e isa InterruptException && rethrow()
            "unread ($(error_text(e)))"
        end
        error("ProScanStage: the move ended $where_text, more than the tolerance of $(s.tolerance) um away " *
              "(stopped, refused or ended by a limit, or lost); LMT answered $limits")
    end
    return nothing
end

StageInterface.panel_step(::ProScanStage) = 1.0

"""
    getposition(stage::ProScanStage) -> (x, y)

Read the position (`PS`), set `real_x` and `real_y`, and return `(x, y)` in um.
"""
function StageInterface.getposition(s::ProScanStage)
    x, y = read_position(s)
    return (x, y)
end

"""
    getrange(stage::ProScanStage) -> (range_x, range_y)

The ranges the stage was declared with (um); the controller is not asked.
"""
StageInterface.getrange(s::ProScanStage) = (s.range_x, s.range_y)

"""
    stopmotion(stage::ProScanStage)

Stop a running move: sends `I` and requires the answer `R`. The controller answers `R` when nothing moves too.
"""
function StageInterface.stopmotion(s::ProScanStage)
    expect(s.link, "I", "R")
    return nothing
end

"""
    export_state(stage::ProScanStage)

The stage's attributes: label, units, the position read now (`position_x`, `position_y`; the last-read position and
`position_fresh = false` when the read fails, so a save is never interrupted), the target, ranges, tolerance, the move
timeout, the speed and acceleration requested, and the controller facts `initialize` found (`info_*`: the date and
version, the `?` and `STAGE` texts, the `COMP`, `SMS`, `SAS` and `BLSH` values found and the `COMP`, `SMS` and `SAS`
values after).
"""
function export_state(s::ProScanStage)
    position, fresh = StageInterface.export_position(() -> StageInterface.getposition(s), s, (s.real_x, s.real_y))
    attributes = Dict{String,Any}(
        "stage_label" => s.stagelabel,
        "units" => s.units,
        "dimensions" => s.dimensions,
        "connected" => s.connectionstatus,
        "position_x" => position[1],
        "position_y" => position[2],
        "position_fresh" => fresh,
        "target_x" => s.targ_x,
        "target_y" => s.targ_y,
        "range_x" => collect(s.range_x),
        "range_y" => collect(s.range_y),
        "tolerance" => s.tolerance,
        "move_timeout_s" => s.move_timeout_s)
    s.speed === nothing || (attributes["speed_requested"] = s.speed)
    s.acceleration === nothing || (attributes["acceleration_requested"] = s.acceleration)
    for (key, value) in s.info
        attributes["info_" * key] = value
    end
    return attributes, nothing, Dict{String,Any}()
end
