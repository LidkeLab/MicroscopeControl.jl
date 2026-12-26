"""
The driver for the PI N-472 linear stage: [`N472`](@ref), its `Stage` interface methods, and bindings to the PI
GCS2 library.
"""
module PI_N472
    using ...MicroscopeControl.HardwareInterfaces.StageInterface
    using GLMakie

    using ...MicroscopeControl: gui_on
    import ...MicroscopeControl: export_state, initialize, shutdown, gui

    const PI_GCS2 = "C:\\Program Files (x86)\\Physik Instrumente (PI)\\Software Suite\\Development\\C++\\API\\PI_GCS2_DLL_x64.dll"


    include("constants_GCS2.jl")
    include("functions_GCS2.jl")
    include("types.jl")
    include("helper.jl")
    include("interface_methods.jl")
    include("gui.jl")

    export N472
    # `reference` was exported but never implemented (only `reference_ref` is
    # defined, unexported, in helper.jl); dropped.
    export setvel
    export gui
end