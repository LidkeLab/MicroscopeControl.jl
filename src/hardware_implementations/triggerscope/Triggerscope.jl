#=

TRIGGERSCOPE 4 HARDWARE SPECIFICATIONS
MCU @ 600 Mhz
1024K MCU RAM
16GB SD Card
RTC included
TTL 1-4 are 500mA sources
TTL 5-12 are 200mA sources

DAC Outputs are 16 bits
RANGES:
1: 0-5V
2: 0-10V
3: +/-5V
4: +/-10V
5: +/-2.5V

DAC Update Rate can be overclocked

OPTIONS FOR CONTROL ARE DIRECT CONTROL OR SEQUENCE CONTROL
=#
"""
The driver for the Advanced Research Consulting Triggerscope 4: [`Triggerscope4`](@ref), its direct-control and
sequence commands, and the serial helpers.
"""
module Triggerscope
    using ...MicroscopeControl
    using ...MicroscopeControl.HardwareInterfaces.TrigInterface
    
    using LibSerialPort

    import ...MicroscopeControl: export_state, initialize, shutdown

    export Triggerscope4

    # `reset` extends Base.reset (see TrigInterface's interface_functions.jl)
    # and is not exported here to avoid re-colliding with the Base binding.
    export setdac, setttl, acknowledgetest, focus, setrange, getstatus, runtest, savesettings
    export arm, clearall, progfocus, progttl, progdac, progarray, cleartable, progdelay, progwave, timecycles, trigmode
    export TriggerMode, RISING, FALLING, CHANGE
    export Range, ZEROTOFIVE, ZEROTOTEN, PLUSMINUS5, PLUSMINUS10, PLUSMINUS2_5
    export FirmwareProtocol, GENERIC_PROTOCOL, MM_PROTOCOL
    export openport, closeport
    export dac_range_volts
    export SignalArray, CommandType
    export gui
    # The DAC code for a voltage in the range last set on a channel, and the words of the two commands a beam-steering
    # backend looks for in the board's reply. Public, not exported.
    public volttooutput, dac_command, range_command

    include("types.jl")
    include("interface_methods.jl")
    include("direct_control.jl")
    include("sequence_control.jl")
    include("helper_functions.jl")
end