#these are Julia implementations of the direct control functions on the Triggerscope
#Each function should generate an ASCII String of the format of the command

"""
    acknowledgetest(scope::Triggerscope4) -> String

Send the acknowledgement command `*` and return the device's response line, which `initialize`
logs as the Triggerscope version. Needs an open port.
"""
function acknowledgetest(scope::Triggerscope4)
    commandstring = "*\n"
    return lock(scope.lock) do   # the write and its reply together: several devices and tasks may share one scope
        writecommand(scope, commandstring)
        readresponse(scope)
    end
end

"""
    setdac(scope::Triggerscope4, dacnum::Int, voltvalue::Float64) -> String

Set DAC channel `dacnum` to `voltvalue` volts and return the response line. The voltage is converted to a
16-bit code (0 to 65535) with the range held in `scope.dacranges[dacnum]` and sent as `DAC<n>,<code>`.
The conversion uses the range stored in the object, not one read from the device. A voltage that is not finite,
or whose code falls outside 0 to 65535 on that range, throws an `ArgumentError` before anything is sent (see
[`volttooutput`](@ref)); it is not clamped.
"""
function setdac(scope::Triggerscope4, dacnum::Int, voltvalue::Float64)
    # the range lookup, the encoding, the write and its reply in one transaction: a range change by another task
    # cannot land between the encoding and the write (a 0-5 V code sent after RANGE..,0-10 V doubles the voltage)
    return lock(scope.lock) do
        #convert the voltage value to a 16 bit integer value depending on range
        dacoutput = volttooutput(scope, dacnum, voltvalue)

        #create the command string
        commandstring = "DAC" * string(dacnum) * "," * string(dacoutput) * "\n"

        command!(scope, commandstring)
    end
end

"""
    focus(scope::Triggerscope4, focusval::Int) -> String

Send `FOCUS,<focusval>` and return the response line. The value is passed to the device unchanged; the
code gives no unit or range (the source comment says it sets the DAC assigned to focus).
"""
function focus(scope::Triggerscope4, focusval::Int)
    #create the command string
    #Sets "dac assigned" to focus
    commandstring = "FOCUS," * string(focusval) * "\n"
    return command!(scope, commandstring)
end

"""
    setttl(scope::Triggerscope4, channel::Int, ttlval::Bool) -> String

Set TTL output `channel` high (`true`) or low (`false`) by sending `TTL<channel>,<0 or 1>`, and return the
response line. `scope.ttlvalues` is not updated.
"""
function setttl(scope::Triggerscope4, channel::Int, ttlval::Bool)
    #create the command string
    #Sets ttl output to 0 or 1 "True or false"
    commandstring = "TTL" *string(channel) * "," * string(Int(ttlval)) * "\n"
    return command!(scope, commandstring)
end

"""
    setrange(scope::Triggerscope4, dacchannel::Int, range::Range) -> String

Set the output range of DAC channel `dacchannel` by sending `RANGE<channel>,<code>` (the integer value of
`range`) and return the response line. `scope.dacranges[dacchannel]` is updated only once the board has taken the
command. Later voltage conversions use the new range. After a call that threw the board may be on either range (its
echo may have been late): set the range again before a voltage.
"""
function setrange(scope::Triggerscope4, dacchannel::Int, range::Range)
    # the range-cache update, the write and its reply in one transaction, so no DAC code is encoded against a
    # range the board does not have
    return lock(scope.lock) do
        #create the command string
        commandstring = "RANGE" * string(dacchannel) * "," * string(Int(range)) * "\n"

        reply = command!(scope, commandstring)
        scope.dacranges[dacchannel] = range  # the board has the new range only once it took the command
        reply
    end
end

"""
    getstatus(scope::Triggerscope4) -> String

Send `STAT?` and return the response line, unparsed.
"""
function getstatus(scope::Triggerscope4)
    #create the command string
    commandstring = "STAT?\n"
    return lock(scope.lock) do   # the write and its reply together: several devices and tasks may share one scope
        writecommand(scope, commandstring)
        readresponse(scope)
    end
end

"""
    runtest(scope::Triggerscope4) -> String

Send `TEST?` and return the response line, unparsed. What the device does during the test is defined by
the vendor, not by this code.
"""
function runtest(scope::Triggerscope4)
    #create the command string
    commandstring = "TEST?\n"
    return lock(scope.lock) do   # the write and its reply together: several devices and tasks may share one scope
        writecommand(scope, commandstring)
        readresponse(scope)
    end
end

"""
    reset(scope::Triggerscope4) -> String

Send `RESET` and return the response line. The board loads the ranges on its card, so `scope.dacranges` goes back to
`scope.savedranges`. Extends `Base.reset`; it is not exported from the Triggerscope module for that reason.
`[limitation]` The vendor's specification names no reply line, and says that the serial connection closes: without a
line this throws after `rwtimeout`, though the board may have been reset.
"""
function Base.reset(scope::Triggerscope4)
    #create the command string
    commandstring = "RESET\n"
    return lock(scope.lock) do   # the write and its reply together: several devices and tasks may share one scope
        writecommand(scope, commandstring)
        copyto!(scope.dacranges, scope.savedranges)
        readresponse(scope)
    end
end

"""
    savesettings(scope::Triggerscope4) -> String

Send `SAVESETTINGS` and return the response line. The board writes its DAC ranges and trigger mode to its card, and
loads them each time its port is opened; `scope.savedranges` takes the ranges of `scope.dacranges`.
`[limitation]` The vendor's specification names no reply line: without one this throws after `rwtimeout`, though the
board may have saved them.
"""
function savesettings(scope::Triggerscope4)
    #create the command string
    commandstring = "SAVESETTINGS\n"
    return lock(scope.lock) do   # the write and its reply together: several devices and tasks may share one scope
        writecommand(scope, commandstring)
        copyto!(scope.savedranges, scope.dacranges)
        readresponse(scope)
    end
end
