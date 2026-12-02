"""
    AndorSDK3

The driver for Andor cameras through the SDK3 library (`atcore`; the Zyla family, Neo, Sona):
[`AndorSDK3Camera`](@ref), its `Camera` interface methods, and the binding it calls. The raw binding (`atcore.jl`) and
its checked layer (`checked.jl`) are the only files that name a library function; the binding takes a
`SDK3Binding` as its first argument, so a test substitutes a recorder for the library.
"""
module AndorSDK3

using ...Libraries: libatcore
import ...Libraries

using ...MicroscopeControl.HardwareInterfaces.CameraInterface

import ...MicroscopeControl.HardwareInterfaces.CameraInterface: Camera, setexposuretime!, setroi!, settriggermode!
import ...MicroscopeControl: export_state, initialize, shutdown

export AndorSDK3Camera

include("atcore.jl")
include("checked.jl")
include("types.jl")
include("helpers.jl")
include("interface_methods.jl")

end
