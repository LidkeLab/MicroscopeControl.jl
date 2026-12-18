"""
This builds a generic interface for cameras
"""
module CameraInterface

using GLMakie
using Images
using ...MicroscopeControl

# import ...MicroscopeControl: AbstractInstrument, initialize, shutdown
import ...MicroscopeControl: gui, export_state


export Camera, CameraFormat, CameraROI
export gui, start_sequence, start_live
export abort, capture, getdata, getlastframe, live, sequence #, shutdown
export setexposuretime!, setroi!, settriggermode!
# The conversion at an SDK's row-major boundary, public and not exported (see image_layout.jl).
public rowmajor_to_yx, rowmajor_to_yx!

include("interface_types.jl")
include("image_layout.jl")
include("interface_functions.jl")
include("gui.jl")

end




