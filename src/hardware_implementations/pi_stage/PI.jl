"""
The driver for Physik Instrumente stages on a C-867 controller: [`PIStage`](@ref), its `Stage` interface
methods, and bindings to the PI GCS2 library.
"""
module PI
    using ...MicroscopeControl.HardwareInterfaces.StageInterface

    import ...MicroscopeControl: export_state, initialize, shutdown

    global const gcs2path = "C:\\Program Files (x86)\\Physik Instrumente (PI)\\Software Suite\\Development\\C++\\API\\PI_GCS2_DLL_x64.dll"

    include("gcs2.jl")
    include("types.jl")
    include("move_methods.jl")
    include("query_methods.jl")
    include("config_methods.jl")
    include("interface_methods.jl")

    # Compiled with the package: the first stop of a session is not to wait for the compiler.
    precompile(StageInterface.stopmotion, (PIStage,))

    export PIStage
    # export initialize, shutdown
    # `servo`, `stopmotion` and `getposition` are PI-local implementations wrapped
    # by the StageInterface methods in interface_methods.jl; exporting them here
    # would shadow the generic interface functions at the top level.
    # `servoxy`, `movexy`, `isxmoving`, `isymoving` were exported but never
    # implemented (dead exports left MicroscopeControl.<name> undefined); dropped.
    export servox, servoy, driftcorrection
    export immediatestop, referencemove
    export movex, movey, getxposition, getyposition, ismoving, moveandwait
    export gui
end