#These are the hardware specific functions that are used to interact with the Triggerscope4 DAQ device via the GUI
#Since the Triggerscope4 has a unique number of outputs and inputs specific to the device, ie. a general implementation is not necessary, we will implement the functions here to respond with "fixed values" 


#Start and Stop the Device
function TrigInterface.initialize(scope::Triggerscope4)
    @info "Connecting to serial port '$(scope.portname)'..."
    
    # Create connection using openport function
    openport(scope)
    
    # Julia assumes connection was successful after opening
    @info "Triggerscope connected successfully"
    
    # Acknowledgement test to verify connection
    try
        response = acknowledgetest(scope)
        # A board that has just been powered starts when its port is opened, and prints this line before its version.
        # The command after `*` would be lost if it were sent before the version has come.
        strip(response) == "done." && (response = readresponse(scope))
        @info "Triggerscope version: $response"
        # A board takes only its own firmware's words, and of the devices on it only a galvo or an EOD reads the replies.
        if occursin("-MM", response) && scope.protocol != MM_PROTOCOL
            @warn "This Triggerscope runs the firmware for Micro-Manager and will not take the voltages and ranges " *
                "sent to it. Build its scope with protocol = MM_PROTOCOL."
        elseif occursin("TRIGGERSCOPE", response) && !occursin("-MM", response) && scope.protocol == MM_PROTOCOL
            @warn "This Triggerscope does not run the firmware for Micro-Manager and will not take the voltages and " *
                "ranges sent to it. Build its scope without protocol = MM_PROTOCOL."
        end
    catch e
        @warn "Could not get version information: $e"
    end
end

function TrigInterface.shutdown(scope::Triggerscope4)
    @info "Shutting down Triggerscope4"
    closeport(scope)
end

#Functions to set and read values from the DAQ device
function TrigInterface.setoutputvalue(scope::Triggerscope4, output::Output, channel::Int, value::Any)
    if typeof(value) != output.datatype
        @error "Value is not of the correct datatype"
    end

    if output.label == "DAC"
        lock(scope.lock) do   # encode against the range setdac sends with (the lock is reentrant)
            scope.dacvalues[channel] = volttooutput(scope, channel, value)
            scope.outputs[1].values[channel] = value

            setdac(scope, channel, value)
        end
    elseif output.label == "TTL"
        check_firmware_has(scope, "TTL$channel")   # before the record: a refused value is not on the board
        scope.ttlvalues[channel] = value
        scope.outputs[2].values[channel] = value

        setttl(scope, channel, value)  
    end

    @info "Setting " * output.label * " channel " * string(channel) * " to " * string(value)

end

function TrigInterface.setoutputrange(scope::Triggerscope4, output::Output, channel::Int, range::Any)
    if typeof(range) != typeof(output.ranges[1])
        @error "Range is not of the correct datatype"
    end

    @info "Setting " * output.label * " channel " * string(channel) * " to " * string(range)

    if output.label == "DAC"
        lock(scope.lock) do   # the range caches change in the same transaction as the RANGE command
            setrange(scope, channel, Range(range))   # sets `dacranges` once the board has taken the range
            scope.outputs[1].ranges[channel] = Range(range)
        end
    end
end

function TrigInterface.getoutputvalue(scope::Triggerscope4, output::Output, channel::Int)
    @info "Getting " * output.label * " channel " * string(channel) * " value"
    return output.values[channel]
end

function TrigInterface.getinputvalue(scope::Triggerscope4, input::Input, channel::Int)
    @error "THIS IS NOT CORRECTLY IMPLEMENTED FOR THE TRIGGERSCOPE4 DEVICE AS THE INPUTS ARE USED FOR TRIGGERING"
    return input.values[channel]
end
