"""
    IDSPeak

The driver for IDS cameras through the IDS peak comfortC library (`ids_peak_comfort_c`; the uEye+ USB3 Vision and GigE
Vision cameras, written against a U3-3040CP-M-GL Rev.2.2): [`IDSPeakCamera`](@ref), its `Camera` interface methods,
and the binding it calls. The raw binding (`peak.jl`) and its checked layer (`checked.jl`) are the only files that name
a library function; the binding takes a `PeakBinding` as its first argument, so a test substitutes a recorder for the
library. The vendor facts the binding turns on are in `BINDING.md`, beside this file.
"""
module IDSPeak

using ...Libraries: libidspeak
import ...Libraries

using ...MicroscopeControl.HardwareInterfaces.CameraInterface

import ...MicroscopeControl.HardwareInterfaces.CameraInterface: Camera, setexposuretime!, setroi!, settriggermode!
import ...MicroscopeControl: export_state, initialize, shutdown

export IDSPeakCamera

include("peak.jl")
include("checked.jl")
include("types.jl")
include("helpers.jl")
include("interface_methods.jl")

end
