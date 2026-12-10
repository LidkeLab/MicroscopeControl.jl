using InteractiveUtils

# Dummy Stage with no methods of its own, used to check that the interface
# fallbacks throw instead of silently returning `nothing`. Must live at file
# top level: `include` evaluates each form here at module scope regardless of
# the `@testset` block it is textually nested in, but `struct` still requires
# that top-level scope (not the local scope a testset body runs in).
# `dimensions` defaults to 1 so the no-arg form still exercises the plain
# `getposition` stub; passing 4 explicitly exercises `gui`'s own
# dimension-dispatch fallback (see "Stub throws" below).
struct _ContractDummyStage <: MicroscopeControl.Stage
    dimensions::Int
end
_ContractDummyStage() = _ContractDummyStage(1)

# Dummy AbstractInstrument with no methods of its own, used to check the
# generic `gui` fallback in isolation. `_ContractDummyStage` can't be used for
# this: `gui(::Stage)` has a real dimension-dispatch body that fails on
# `stage.dimensions` before ever reaching the `AbstractInstrument` stub.
struct _ContractDummyInstrument <: MicroscopeControl.AbstractInstrument end

# Dummy modulator with no methods, for the interface stubs of `AbstractModulationControl`.
struct _ContractDummyModulator <: MicroscopeControl.AbstractModulationControl end

# Fixture demonstrating the bug the binding-identity guard below must catch:
# a *bare* `using` (as opposed to `import ...: gui` or a fully-qualified
# `function StageInterface.gui(...)`) brings `gui` into scope by name only.
# An unqualified `function gui(...)` here does not add a method to
# `StageInterface.gui` -- it creates a brand-new generic function local to
# this module, silently shadowing the real one. Must live at file top level
# (same reason as the dummy structs above: `module` cannot be declared inside
# a `@testset`'s local scope).
module _ShadowFixture
    using ..MicroscopeControl.HardwareInterfaces.StageInterface
    struct S <: Stage end
    gui(::S) = :shadow
end

# A system with no methods of its own, for the agent layer's contract stubs (MicroscopeControl.Agent).
struct _ContractDummySystem <: MicroscopeControl.AbstractSystem end

# A module that loads both MicroscopeControl and MicroscopeControl.Agent, as an instrument package does: an exported
# name of either that the other also exports, as another object, would be ambiguous (undefined) here.
module _AgentUsingBoth
    using MicroscopeControl
    using MicroscopeControl.Agent
end

# true iff the most specific method for these argument types is defined on T itself
function has_specific_method(f, T, argtypes...)
    sig = Tuple{T, argtypes...}
    hasmethod(f, sig) || return false
    m = which(f, sig)
    # A `where`-method has a `UnionAll` signature, whose `.parameters` throws;
    # unwrap it so the gate fails rather than errors on one.
    p = m.sig isa UnionAll ? Base.unwrap_unionall(m.sig).parameters[2] : m.sig.parameters[2]
    return p === T
end

# Devices are the non-abstract leaves. `subtypes` is one level deep, so an
# abstract intermediate (`DiodeLaser`) hides every driver beneath it from any
# loop over `subtypes(iface)`: `TCubeLaser` would silently stop being tested the
# moment it moved under one. `isabstracttype`, not `isconcretetype`: a
# parametric driver such as `TCubeLaser` is a `UnionAll`, not concrete, and
# must be kept.
function device_types(T)
    out = Any[]
    for S in subtypes(T)
        isabstracttype(S) ? append!(out, device_types(S)) : push!(out, S)
    end
    return out
end

@testset "Interface Contract" begin
    MC = MicroscopeControl

    @testset "No ambiguous top-level exports" begin
        ambiguous = [n for n in names(MC) if !isdefined(MC, n)]
        if !isempty(ambiguous)
            @info "Ambiguous/undefined exported names" ambiguous
        end
        @test isempty(ambiguous)
    end

    # `gui` is architecturally different from initialize/shutdown/export_state:
    # every interface (Stage, Camera, LightSource, DAQ, Attenuator, TRIG) has its
    # own real, functional `gui(::<Interface>)` in its `gui.jl` (e.g.
    # stage_interface/gui.jl dispatches by `stage.dimensions` to genuine
    # GLMakie-building code for every stage; camera_interface/gui.jl similarly
    # builds a real control figure) -- it is the *intended*, shared
    # implementation, not a vacuous stand-in for a missing device-specific one.
    # So "T implements gui" means "dispatch does not land on the universal
    # AbstractInstrument stub", not "gui is defined on T's own leaf type".
    # SLM has no interface-level `gui.jl` at all, so this still correctly
    # excludes a device with no gui support whatsoever.
    function has_working_gui(T)
        sig = Tuple{T}
        hasmethod(MC.gui, sig) || return false
        m = which(MC.gui, sig)
        return m.sig.parameters[2] !== MC.AbstractInstrument
    end

    # Devices that do not yet implement the full AbstractInstrument contract.
    # SLM and TRIG are declared as their own abstract hierarchies
    # (`abstract type SLM end`, `abstract type TRIG end` in
    # slm_interface/interface_types.jl and triggerscope_interface/interface_types.jl)
    # rather than `<: AbstractInstrument`, so their devices never get the shared
    # fallbacks by construction -- any method they do have had to be written
    # directly against the concrete device. Hierarchy fix (making SLM/TRIG
    # `<: AbstractInstrument`) is a follow-up, not addressed here.
    # MLSLM has no initialize/shutdown/gui methods of its own.
    # Triggerscope4 defines initialize/shutdown itself, gets gui from the shared
    # `gui(::TRIG)`, but has no export_state.
    # ThorCamCSCCamera lacks a lifecycle method (pre-existing, not touched by
    # this naming/dispatch-only PR). All are pre-existing gaps, listed here
    # rather than papered over. NIdaq now has concrete no-op
    # initialize/shutdown (nidaq/interface_methods.jl), so it is no longer
    # excluded. TCubeLaser used to be excluded from `no_export_state` too --
    # its `export_state` took an extra unused positional argument, so the
    # 1-arg contract call never reached it and fell through to the
    # (throwing) instrument-level stub. As of 0.2.3 the 1-arg method exists
    # and the exclusion is gone with it, which is what makes the generic
    # assertion below cover this type. The 2-arg form was a deprecated
    # forwarder, kept until the next breaking release.
    # Export is checked before lifecycle/GUI exclusions, including MLSLM.
    no_core_methods = Set([:MLSLM])
    no_initialize = Set([:ThorCamCSCCamera])
    no_shutdown = Set{Symbol}()
    no_export_state = Set([:Triggerscope4])

    interfaces = (MC.Stage, MC.Camera, MC.LightSource, MC.DAQ, MC.Attenuator, MC.SLM, MC.TRIG, MC.BeamSteerer)

    # A BeamSteerer's lifecycle is written once, against `BeamSteerer`, from the fields
    # every device carries (shared_methods.jl); `Galvo` defines none of its own. For those
    # devices the method may land on the interface type, never on the AbstractInstrument
    # stub. Every other interface still needs the method on the device itself.
    shared_lifecycle = (MC.BeamSteerer,)
    function has_lifecycle_method(f, T, iface)
        has_specific_method(f, T) && return true
        iface in shared_lifecycle || return false
        return which(f, Tuple{T}).sig.parameters[2] === iface
    end

    # Devices that belong to no interface (they subtype `AbstractInstrument` directly), so the walk over `interfaces`
    # never reaches them: named here, and held to the same contract below. A device joins this list or an interface;
    # there is no third place where it goes unchecked. `ShutterTTL` waits for the Shutter interface design.
    standalone_devices = (MC.ShutterTTL,)

    @testset "Core AbstractInstrument contract" begin
        for iface in interfaces
            for T in device_types(iface)
                nameof(T) === :StageFormat && continue # not a device, a config format
                nameof(T) === :_ContractDummyStage && continue # test fixture, not a device
                T === _ShadowFixture.S && continue # shadow-guard fixture, not a device
                nameof(T) in no_export_state || @test has_lifecycle_method(MC.export_state, T, iface)
                nameof(T) in no_core_methods && continue
                nameof(T) in no_initialize || @test has_lifecycle_method(MC.initialize, T, iface)
                nameof(T) in no_shutdown || @test has_lifecycle_method(MC.shutdown, T, iface)
                @test has_working_gui(T)
            end
        end
        for T in standalone_devices
            @test has_specific_method(MC.export_state, T)
            @test has_specific_method(MC.initialize, T)
            @test has_specific_method(MC.shutdown, T)
            @test has_working_gui(T)
            @test has_specific_method(MC.gui, T)   # its own panel: no interface supplies one
        end
    end

    # Interfaces legitimately provide inherited `gui(::Stage)`/`gui(::Camera)`/
    # etc.; a driver only needs its own method when the shared dispatch isn't
    # enough. But a driver that defines `gui(::MyDevice)` via a *bare* `using`
    # of its interface (rather than importing the generic, or fully
    # qualifying the definition) creates a shadow binding: `MC.gui(dev)`
    # doesn't error, it silently falls through to the inherited interface
    # `gui`, so `has_working_gui` above passes even though the driver's own
    # method is dead code, invisible from outside the driver module. This
    # walks every submodule of HardwareInterfaces and HardwareImplementations
    # and checks that each generic it defines is *the same function object*
    # as MicroscopeControl's, for every generic any driver might shadow (not
    # just gui).
    @testset "No shadowed generics in submodules" begin
        generics = (:gui, :initialize, :shutdown, :export_state, :move, :getposition, :getrange, :stopmotion, :home, :servo,
                    :capture, :getdata, :getlastframe, :abort, :live, :sequence, :setexposuretime!, :setroi!, :settriggermode!,
                    :setpower, :light_on, :light_off, :setcurrent!, :setoutputpower!, :setlevel!,
                    :measured_current, :measured_photocurrent, :indicated_output_power, :loop_status,
                    :regulation_mode, :supported_modes, :output_id, :setdrivevoltage, :getdrivevoltage, :settransmission, :gettransmission,
                    :setvoltage, :getvoltage, :setangle, :getangle, :zeroaxes, :gridscan, :setcrystalvoltage, :getcrystalvoltage)

        # PI (pi_stage) deliberately names its low-level ccall wrappers
        # `move`, `getposition`, `getrange`, `stopmotion` and `servo` -- the
        # same names as the generics they back -- and PI.jl's own comment
        # explains why: these are PI-private implementations that the
        # correctly-qualified `StageInterface.<generic>(::PIStage, ...)`
        # methods in interface_methods.jl call *unqualified*, on purpose, to
        # reach the private one rather than recursing into themselves.
        # Importing these names into PI (the DCAM4/ThorCamDCx-style fix)
        # would make that unqualified call resolve to the SAME function the
        # qualified method is defining, turning every one of those wrappers
        # into infinite self-recursion -- so PI's own binding for these five
        # names is a correct, intentional shadow, not the accidental kind
        # this guard looks for. `getrange` had no qualified wrapper before
        # this PR (a real gap, now fixed alongside this guard by adding
        # `StageInterface.getrange(::PIStage)` in interface_methods.jl).
        # Public dispatch through MC.<generic> for PIStage already works
        # (checked in "Stage contract" below); only PI's own binding is
        # excluded here.
        pi_private_helpers = Set([:move, :getposition, :getrange, :stopmotion, :servo])

        for parent in (MC.HardwareInterfaces, MC.HardwareImplementations)
            for modname in names(parent, all=true)
                isdefined(parent, modname) || continue
                m = getfield(parent, modname)
                (m isa Module && m !== parent) || continue
                for g in generics
                    m === MC.HardwareImplementations.PI && g in pi_private_helpers && continue
                    isdefined(m, g) || continue
                    obj = getfield(m, g)
                    obj isa Function || continue
                    @test obj === getfield(MC, g)  # fails as "$(modname).$(g) shadows MicroscopeControl.$(g)"
                end
            end
        end

        # N472 must dispatch its own gui method, not just avoid shadowing.
        @test which(MC.gui, Tuple{MC.N472}).sig.parameters[2] === MC.N472

        # The PI private helpers excluded above are only acceptable because
        # every one of them has a qualified public wrapper; assert each
        # top-level generic actually dispatches to a PIStage-specific method.
        @test which(MC.move, Tuple{MC.PIStage,Float64,Float64}).sig.parameters[2] === MC.PIStage
        @test which(MC.getposition, Tuple{MC.PIStage}).sig.parameters[2] === MC.PIStage
        @test which(MC.getrange, Tuple{MC.PIStage}).sig.parameters[2] === MC.PIStage
        @test which(MC.stopmotion, Tuple{MC.PIStage}).sig.parameters[2] === MC.PIStage
        @test which(MC.servo, Tuple{MC.PIStage,Bool,Bool}).sig.parameters[2] === MC.PIStage

        # Negative control: the fixture above IS a shadow, so the guard must
        # flag it as such (demonstrates the guard actually detects shadows,
        # not just that it passes on a clean codebase).
        @test _ShadowFixture.gui !== MC.gui
    end

    @testset "Stage contract" begin
        for T in subtypes(MC.Stage)
            (nameof(T) === :StageFormat || nameof(T) === :_ContractDummyStage) && continue
            T === _ShadowFixture.S && continue # shadow-guard fixture, not a device
            @test has_specific_method(MC.getposition, T)
            # Arity varies by dimensionality (1D stages take just `x`, 2D take
            # `x,y`, only 3D matches the fallback's `x,y,z`), so check dispatch
            # across all `move` methods rather than a single fixed signature.
            @test any(m -> m.sig.parameters[2] === T, methods(MC.move))
        end
    end

    @testset "BeamSteerer contract" begin
        steerers = device_types(MC.BeamSteerer)
        @test :Galvo in nameof.(steerers)
        @test :EOD in nameof.(steerers)
        # The shared methods read these fields, so a device without one fails at run time.
        fields = (:unique_id, :backend, :calibration, :xlimits, :ylimits, :voltages, :isopen, :lock)
        for T in steerers, f in fields
            @test hasfield(T, f)
        end
        # Every backend implements the three required methods on its own type. The test
        # fixture with none of them is the exception, and is what "stubs throw" uses.
        backends = device_types(MC.SteeringBackend)
        @test :TriggerscopeBackend in nameof.(backends)
        @test :DAQmxBackend in nameof.(backends)
        for B in backends
            nameof(B) === :_BareBackend && continue
            @test has_specific_method(MC.write_voltages!, B, Float64, Float64)
            @test has_specific_method(MC.openbackend!, B)
            @test has_specific_method(MC.closebackend!, B)
        end
        # A backend is held by a device, not used on its own: no panel, no shared stubs.
        @test !(MC.SteeringBackend <: MC.AbstractInstrument)
    end

    @testset "Camera contract" begin
        for T in subtypes(MC.Camera)
            for f in (MC.capture, MC.getdata, MC.getlastframe, MC.abort, MC.live, MC.sequence)
                @test has_specific_method(f, T)
            end
        end
    end

    @testset "LightSource contract" begin
        lights = device_types(MC.LightSource)
        # The regression the hierarchy made possible: `subtypes(LightSource)`
        # lists `DiodeLaser`, not the drivers beneath it. If the walk ever
        # loses them again, this fails instead of coverage quietly vanishing.
        @test :TCubeLaser in nameof.(lights)
        @test :SimDiodeLaser in nameof.(lights)
        @test :DiodeLaser ∉ nameof.(lights)

        for T in lights
            # Mode-shared methods are written against the bare (UnionAll) type.
            # The 2-arg `light_on(light, ipower)` stub was removed in 0.2.5:
            # "on at a power" has no definable unit across lights.
            @test has_specific_method(MC.light_on, T)
            @test has_specific_method(MC.light_off, T)
            @test !hasmethod(MC.light_on, Tuple{T,Float64})
            if T <: MC.DiodeLaser
                modes = MC.supported_modes(T)
                @test !isempty(modes)
                for M in modes
                    TM = T{M}
                    # Asserted by value: `regulation_mode` is a `where` method.
                    @test MC.regulation_mode(TM) isa M
                    # Mode-specific methods are written against the instantiation.
                    if M === MC.ConstantCurrent
                        @test has_specific_method(MC.setcurrent!, TM, Float64)
                        @test !has_specific_method(MC.setoutputpower!, TM, Float64)
                    else
                        @test has_specific_method(MC.setoutputpower!, TM, Float64)
                        @test has_specific_method(MC.indicated_output_power, TM)
                        @test !has_specific_method(MC.setcurrent!, TM, Float64)
                    end
                    # `setlevel!` is the shared DiodeLaser method, never the
                    # LightSource stub; `setpower` is the DiodeLaser method
                    # (a deprecated forwarder in open loop, a refusal in closed),
                    # never a driver method.
                    @test which(MC.setlevel!, Tuple{TM,Float64}).sig.parameters[2] === MC.DiodeLaser
                    @test which(MC.setpower, Tuple{TM,Float64}).sig.parameters[2] === MC.DiodeLaser
                end
                for f in (MC.measured_current, MC.measured_photocurrent, MC.loop_status)
                    @test has_specific_method(f, T)
                end
            else
                @test has_specific_method(MC.setpower, T, Float64)
            end
        end
        @test has_specific_method(MC.export_state, MC.TCubeLaser)
        # The 2-arg deprecated forwarder is kept until the next breaking release.
        @test hasmethod(MC.export_state, Tuple{MC.TCubeLaser,Any})
    end

    # A light that takes a modulator carries `modulator::Union{Nothing,AbstractModulationControl}`, keyword default
    # `nothing` (non-breaking, decision 0035). `CrystaLaser`, `VortranLaser` and `DaqTrLight` take none: their native
    # level path is already a DAQ voltage.
    @testset "Modulator field" begin
        for T in (MC.TCubeLaser{MC.ConstantCurrent}, MC.TCubeLaser{MC.ConstantPhotocurrent}, MC.SimDiodeLaser{MC.ConstantCurrent},
                  MC.SimDiodeLaser{MC.ConstantPhotocurrent}, MC.SimLight)
            @test :modulator in fieldnames(T)
            @test Nothing <: fieldtype(T, :modulator)
            @test fieldtype(T, :modulator) <: Union{Nothing,MC.AbstractModulationControl}
        end
        @test MC.SimLight().modulator === nothing
        @test MC.SimDiodeLaser().modulator === nothing
        @test MC.TCubeLaser("00000000").modulator === nothing
        rec = MC.RecordingModulator()
        @test MC.SimLight(modulator=rec).modulator === rec
        @test MC.SimDiodeLaser(modulator=rec).modulator === rec
        @test MC.TCubeLaser("00000000"; modulator=rec).modulator === rec
        for T in (MC.CrystaLaser, MC.VortranLaser, MC.DaqTrLight)
            @test :modulator ∉ fieldnames(T)
        end
    end

    # Every modulator defines the four methods, on its own type. `subtypes` is one level deep: walk to the leaves.
    @testset "Modulator contract" begin
        mods = device_types(MC.AbstractModulationControl)
        @test :NIDAQModulator in nameof.(mods)
        @test :RecordingModulator in nameof.(mods)
        for T in mods
            nameof(T) === :_ContractDummyModulator && continue # test fixture, not a modulator
            @test has_specific_method(MC.setpower, T, Float64)
            @test has_specific_method(MC.initialize, T)
            @test has_specific_method(MC.shutdown, T)
            @test has_specific_method(MC.output_id, T)
        end
        # Not an instrument: no panel, no shared lifecycle stubs.
        @test !(MC.AbstractModulationControl <: MC.AbstractInstrument)
    end

    # The instrument-agent layer is a public submodule, not exported: `using MicroscopeControl` gains no name from
    # it, its exports resolve beside MicroscopeControl's, the system contract's required functions throw, its hooks
    # have defaults, and run_command is one path: the layer's one method, which no instrument extends.
    @testset "Agent layer" begin
        AG = MC.Agent
        @test Base.ispublic(MC, :Agent) && !Base.isexported(MC, :Agent)
        @test all(n -> isdefined(AG, n), names(AG))                      # every public name is defined
        exported(m) = [n for n in names(m) if Base.isexported(m, n) && n !== nameof(m)]
        @test isempty(intersect(exported(AG), exported(MC)))
        @test isempty([n for n in union(exported(AG), exported(MC)) if !isdefined(_AgentUsingBoth, n)])
        @test isempty(Test.detect_ambiguities(AG))
        sys = _ContractDummySystem()
        @test_throws "not implemented" AG.command_core(sys)
        @test_throws "not implemented" AG.make_safe!(sys)
        @test_throws "not implemented" AG.run_command(sys, :x)     # every system holds a CommandCore
        @test AG.system_status(sys) == Dict{String,Any}() && isempty(AG.heartbeat_fields(sys))
        @test AG.heartbeat_tick!(sys) === nothing
        @test AG.is_aborted(sys, AG.Aborted()) && !AG.is_aborted(sys, :done)
        c = AG.Command(; name=:x, doc="", confirm=false, plan=(s, a) -> AG.CommandPlan(; command=:x), execute=(s, a) -> 1)
        @test AG.after_execute(sys, c, Dict{Symbol,Any}(), :result) === :result
        # MC's own methods only: this process loads no instrument. An instrument defines no method of run_command, and
        # the instrument's body, a later part of the layer, checks that per system when it attaches one.
        @test length(methods(AG.run_command)) == 1
        @test !any(n -> Base.ispublic(AG, n), (:_check_stopped, :StopLatch, :_Flag, :_Run, :_End, :_arm_abort!))   # internal
    end

    @testset "Stub throws" begin
        @test_throws "not implemented" MC.getposition(_ContractDummyStage())
        @test_throws "not implemented" MC.gui(_ContractDummyInstrument())
        @test_throws "not implemented" MC.gui(_ContractDummyStage(4))
        @test_throws "not implemented" MC.setpower(_ContractDummyModulator(), 1.0)
        @test_throws "not implemented" MC.initialize(_ContractDummyModulator())
        @test_throws "not implemented" MC.shutdown(_ContractDummyModulator())
        @test_throws "not implemented" MC.output_id(_ContractDummyModulator())
    end
end
