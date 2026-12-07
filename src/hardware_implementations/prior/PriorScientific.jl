"""
    PriorScientific

The link to Prior Scientific controllers: the ProScan II x-y stage controller and the NanoScanZ piezo focus
controller. Both speak a text protocol (commands and answers end in a carriage return) and, on their USB connector,
present a generic HID device (USB ID 10db:1234) instead of a serial port. This module holds only that link
(`link.jl`): the framing of text into HID reports, the exchange [`ask`](@ref), the search that tells the two
controllers apart ([`open!`](@ref)), and the seam ([`HidSys`](@ref)) through which a test replaces the operating
system. The stage types are not here yet, and nothing is exported; the names are reached as
`MicroscopeControl.PriorScientific.<name>`.
"""
module PriorScientific

include("link.jl")

end
