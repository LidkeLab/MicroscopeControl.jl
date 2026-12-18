#=
This is the stage implementation for the Mad City Labs NanoDrive XYZ stage.

types and interface methods will be interacted with by the gui function in the Stage Interface

handle_management.jl, standard_device_movement.jl and device_information.jl hold the C language calls to the MCL DLL, one private one-line function per call
=#
"""
The driver for Mad City Labs Nano-Drive piezo stages: [`MCLStage`](@ref), its `Stage` interface methods, and
bindings to the Madlib library.
"""
module MadCityLabs
    using ...MicroscopeControl.HardwareInterfaces.StageInterface

    import ...MicroscopeControl: export_state, initialize, shutdown

    using ...Libraries: libmadlib

    include("types.jl")
    include("interface_methods.jl")
    include("handle_management.jl")
    include("device_information.jl")
    include("standard_device_movement.jl")

    export MCLStage                                                                 #This is the type definition for the MCLStage
    export move, getposition, stopmotion, gui, getrange #, initialize, shutdown     #These are Interface Specific
    export inithandle, releasehandle, releaseallhandles                             #Handle handle_management
    export isdeviceattached, printdeviceinfo, getserialnumber, getcommandedposition, getcalibration #Device Information
    export singleread, singlewrite, singlereadZ, singlewriteZ, monitorZ             #Standard Device Movement
    export move_to_z, get_z_position
end