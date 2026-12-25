"""
    PriorScientific

Prior Scientific controllers: the ProScan II x-y stage controller ([`ProScanStage`](@ref), `proscan.jl`) and the
NanoScanZ piezo focus controller ([`NanoScanZStage`](@ref), `nanoscanz.jl`), both [`Stage`](@ref)s. Both speak a text
protocol (commands and answers end in a carriage return) and, on their USB connector, present a generic HID device
(USB ID 10db:1234) instead of a serial port. The link (`link.jl`) holds the framing of text into HID reports, the
exchange [`ask`](@ref), the search that tells the two controllers apart ([`open!`](@ref)), and the seam
([`HidSys`](@ref)) through which a test replaces the operating system. The two stage types are exported; the link's
names are reached as `MicroscopeControl.PriorScientific.<name>`.
"""
module PriorScientific

using ...MicroscopeControl.HardwareInterfaces.StageInterface

import ...MicroscopeControl: export_state, initialize, shutdown

include("link.jl")
include("proscan.jl")
include("nanoscanz.jl")

# Compiled with the package: the first stop of a session is not to wait for the compiler.
precompile(StageInterface.stopmotion, (ProScanStage,))

export ProScanStage, NanoScanZStage

end
