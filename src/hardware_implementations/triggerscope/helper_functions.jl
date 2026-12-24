"""
    dac_range_volts(range::Range) -> (v_min, v_max)

The output voltage span of a Triggerscope DAC range.
"""
function dac_range_volts(range::Range)
    range == ZEROTOFIVE && return (0.0, 5.0)
    range == ZEROTOTEN && return (0.0, 10.0)
    range == PLUSMINUS5 && return (-5.0, 5.0)
    range == PLUSMINUS10 && return (-10.0, 10.0)
    range == PLUSMINUS2_5 && return (-2.5, 2.5)
    throw(ArgumentError("unknown Triggerscope range $range"))
end

"""
    volttooutput(scope, dacchannel, voltage) -> Int

The 16-bit DAC code for `voltage` in the range the driver last set on `dacchannel`
(`scope.dacranges`). Throws `ArgumentError` when `voltage` is not finite or its rounded code
falls outside 0-65535; such a code used to be sent anyway, and the device wrapped or clipped it.
Every voltage that gave a valid code before still gives the same one, including a value a hair
past an end that rounds to the end code (`nextfloat(5.0)` on 0-5 V gives 65535).

Call it with `scope.lock` held, in the same transaction as the command that sends the code: the
range it reads must still be the board's range when the code arrives. Public, not exported.
"""
function volttooutput(scope::Triggerscope4,  dacchannel::Int,voltage::Float64)
    range = scope.dacranges[dacchannel]
    lo, hi = dac_range_volts(range)
    code = isfinite(voltage) ? round((voltage - lo) * 65535 / (hi - lo)) : NaN
    0 <= code <= 65535 || throw(ArgumentError(
        "Triggerscope DAC $dacchannel: $voltage V gives a code outside 0-65535 on its range [$lo, $hi] V ($range)"))
    return Int(code)
end

# LibSerialPort timeouts are a CUMULATIVE budget: every read call uses at least 1 ms of it, and once it is spent the
# next read throws `Timeout` (and the budget then reads 0 = wait forever). Set once at `openport`, the 10 s budget ran
# out after a few thousand commands, so a command at that point failed and reset the port, and a DAC write was lost.
# It is re-armed here for every command, so the limit is that of ONE command, over all the lines read for it.
#
# The serial calls go through the six short wrappers below, so the tests can replace them with a recorder
# (`test/triggerscope.jl`) and run everything else unmodified, without touching the host's serial layer.
_new_port(portname) = LibSerialPort.SerialPort(portname)   # the constructor's port object, not yet opened
_open!(scope) = (scope.sp = open(scope.portname, scope.baudrate); LibSerialPort.sp_set_dtr(scope.sp.ref, SP_DTR_ON); nothing)
function _arm_timeouts!(sp, seconds)
    limit = max(1, round(Int, 1000 * seconds)) // 1000   # whole ms: LibSerialPort throws for a fraction of one
    set_write_timeout(sp, limit)
    set_read_timeout(sp, limit)
    return nothing
end
_flush_port!(sp) = (sp_flush(sp, SP_BUF_BOTH); nothing)
_send!(sp, commandstring) = (write(sp, commandstring); nothing)
_receive!(sp) = readline(sp)

# A serial call threw `e`: open the port anew, and say so. A Ctrl-C goes on as it came, and the port stays as it is.
function reset_port(scope::Triggerscope4, e)
    e isa InterruptException && throw(e)
    closeport(scope)
    openport(scope)
    error("Triggerscope $(scope.portname): serial command failed ($(sprint(showerror, e))): port reset")
end

function writecommand(scope::Triggerscope4, commandstring::String; limit = scope.rwtimeout)
    try
        _arm_timeouts!(scope.sp, limit)   # the reply read that follows gets the full limit too
        _flush_port!(scope.sp)
        _send!(scope.sp, commandstring)
    catch e
        reset_port(scope, e)
    end
    sleep(scope.compause)
    return nothing
end

# The next line from the board, or `nothing` when the limit of the command is spent. The port is not reset then: the
# next command flushes it, and opening it makes the board load its saved ranges (see `openport`).
function next_line(scope::Triggerscope4)
    try
        return String(_receive!(scope.sp))
    catch e
        e isa LibSerialPort.Timeout && return nothing
        reset_port(scope, e)
    end
end

function readresponse(scope::Triggerscope4)
    line = next_line(scope)
    sleep(scope.compause)
    line === nothing && error("Triggerscope $(scope.portname): no reply within $(scope.rwtimeout) s")
    return line
end

"""
    is_echo(line::AbstractString, commandstring::AbstractString) -> Bool

Whether `line` says that the board took `commandstring`. The vendor's interface specification: a command with valid
values is answered with `!` and the command as received. Spaces do not count, and `=` counts as `,` (the specification
of earlier boards answers `!DAC1=65535` to `DAC1,65535`).
"""
function is_echo(line::AbstractString, commandstring::AbstractString)
    plain(s) = replace(filter(!isspace, s), '=' => ',')
    return plain(line) == "!" * plain(commandstring)
end

"""
    command!(scope::Triggerscope4, commandstring::String) -> String

Send a command that the board answers with its echo, and return that line (`is_echo`). Any other line is read past
until `scope.replytimeout` seconds of waiting are spent: the board also sends lines of its own (`!SAFE` when an armed
program ends), and a reply to an earlier command may come late. Without the echo it throws, with the lines that came.
What a refused command is answered is not in the specification, so a refusal takes the whole limit too. The write and
the reads are one transaction under `scope.lock`.

A throw does not say that the board did not take the command: its echo may have been late.
Commands without an echo in the specification (`*`, `STAT?`, `TEST?`, `RESET`, `SAVESETTINGS`) do not come here.
"""
function command!(scope::Triggerscope4, commandstring::String)
    return lock(scope.lock) do   # several devices and tasks may share one scope
        limit = min(scope.replytimeout, scope.rwtimeout)
        writecommand(scope, commandstring; limit)
        others = String[]
        while true
            line = next_line(scope)
            line === nothing && error("Triggerscope $(scope.portname): $(chomp(commandstring)) was not accepted within " *
                "$limit s: " * (isempty(others) ? "no reply" : "the board answered " * join(repr.(others), ", ")))
            if is_echo(line, commandstring)
                sleep(scope.compause)
                return line
            end
            push!(others, line)
        end
    end
end

"""
    openport(scope::Triggerscope4) -> nothing

Open the serial port `scope.portname` at `scope.baudrate`, store it in `scope.sp`, assert DTR, set the read
and write timeouts to `scope.rwtimeout` seconds, flush both buffers and sleep `scope.compause` seconds.
Called by `initialize`; it does not check that a Triggerscope answers. A port that cannot be
opened throws the `LibSerialPort` error.

The board loads the ranges on its card each time its port is opened (the vendor's specification, `SAVESETTINGS`), so
`scope.dacranges` goes back to `scope.savedranges`: a range set before has to be set again.
"""
function openport(scope::Triggerscope4)
    _open!(scope)
    copyto!(scope.dacranges, scope.savedranges)
    _arm_timeouts!(scope.sp, scope.rwtimeout)
    _flush_port!(scope.sp)
    sleep(scope.compause)   # wait for the device to stabilize
    return nothing
end

"""
    closeport(scope::Triggerscope4) -> nothing

Close the serial port `scope.sp`. Called by `shutdown`.
"""
function closeport(scope::Triggerscope4)
    close(scope.sp)
end

# selects the best range given the min and max values of a channel
function selectVoltRange(valueMin, valueMax)
    if valueMin >= 0.0
        if valueMax <= 5.0
            return ZEROTOFIVE
        else 
            return ZEROTOTEN
        end
    elseif valueMin >= -2.5
        if valueMax <= 2.5
            return PLUSMINUS2_5
        elseif valueMax <= 5.0
            return PLUSMINUS5
        else 
            return PLUSMINUS10
        end
    elseif valueMin >= -5.0
        if valueMax <= 5.0
            return PLUSMINUS5
        else 
            return PLUSMINUS10
        end
    else 
        return PLUSMINUS10
    end
end
