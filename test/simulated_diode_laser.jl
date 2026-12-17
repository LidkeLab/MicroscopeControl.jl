# The simulated twin carries the physics the fake SDK cannot: a diode whose
# light follows current above threshold, a photodiode whose responsivity
# can drift, and a loop that raises current until the photocurrent matches
# its setpoint or the clamp stops it. `true_output_power` is the oracle a
# driver can never report.
@testset "Simulated Diode Laser" begin
    SimDL = MicroscopeControl.HardwareImplementations.SimulatedDiodeLaser
    sim_cc(; kw...) = SimDiodeLaser(; mode=ConstantCurrent(), kw...)
    sim_cp(; kw...) = SimDiodeLaser(; mode=ConstantPhotocurrent(), max_current=160.0, wa_calibration=TEST_WA_CALIBRATION, tia_range=1e-3,
                                    tec_stabilised=missing,
                                    properties=LightSourceProperties("mW", 0.0, false, 1.0, 70.0), kw...)

    @test sim_cc() isa DiodeLaser
    @test SimDiodeLaser() isa SimDiodeLaser{ConstantCurrent}   # the default, as on TCubeLaser
    @test_throws ArgumentError SimDiodeLaser(; mode=ConstantPhotocurrent())
    @test_throws "max_current" SimDiodeLaser(; mode=ConstantPhotocurrent(), wa_calibration=TEST_WA_CALIBRATION, tia_range=1e-3,
        tec_stabilised=missing, properties=LightSourceProperties("mW", 0.0, false, 1.0, 70.0))

    @testset "1. the loop converges on the requested power" begin
        sim = sim_cp()
        initialize(sim)
        setoutputpower!(sim, 40.0)
        light_on(sim)
        @test indicated_output_power(sim) ≈ 40.0 rtol = 1e-3
        @test SimDL.true_output_power(sim) ≈ 40.0 rtol = 1e-3 # the calibration starts true
        @test measured_current(sim) > sim.threshold_current
        s = loop_status(sim)
        @test s.closed_loop && s.output_enabled && !s.saturated
        @test s.below_threshold === false
    end

    @testset "2. a blocked photodiode drives the current to the clamp" begin
        sim = sim_cp(; pd_blocked=true)
        initialize(sim)
        setoutputpower!(sim, 40.0)
        light_on(sim)
        @test measured_current(sim) == sim.pd.max_current_clamp
        @test loop_status(sim).saturated
        @test indicated_output_power(sim) ≈ 0.0 atol = 1e-9
    end

    @testset "3. responsivity drift: the number stays flat, the light does not" begin
        sim = sim_cp()
        initialize(sim)
        setoutputpower!(sim, 40.0)
        light_on(sim)
        before = SimDL.true_output_power(sim)
        sim.responsivity_drift = 0.15 # the photodiode warms up
        @test indicated_output_power(sim) ≈ 40.0 rtol = 1e-3 # what the driver reports
        @test abs(SimDL.true_output_power(sim) - before) / before > 0.1 # what the sample gets
    end

    @testset "4. each unit-true setter exists only in its own mode" begin
        c, p = sim_cc(), sim_cp()
        initialize(c); initialize(p)
        @test_throws "not implemented" setcurrent!(p, 80.0)
        @test_throws "not implemented" setoutputpower!(c, 10.0)
        @test_throws "setoutputpower!" setpower(p, 80.0)
        @test_deprecated setpower(c, 80.0)
        @test c.drive_current == 80.0
    end

    @testset "5. commands before initialize and after shutdown throw, state unchanged" begin
        for sim in (sim_cc(), sim_cp())
            @test_throws "not initialized" light_on(sim)
            @test_throws "not initialized" loop_status(sim)
            @test_throws "not initialized" setlevel!(sim, 0.5)
            @test isnan(sim.drive_current)
            initialize(sim)
            setlevel!(sim, 0.5)
            shutdown(sim)
            requested = sim.pd === nothing ? sim.drive_current : sim.pd.output_power_requested
            @test_throws "not initialized" setlevel!(sim, 0.9)
            @test_throws "not initialized" measured_current(sim)
            @test requested == (sim.pd === nothing ? sim.drive_current : sim.pd.output_power_requested)
        end
    end

    @testset "6. amplifier over/under range make setoutputpower! refuse" begin
        sim = sim_cp()
        initialize(sim)
        sim.tia_over_fault = true
        @test_throws "OVER" setoutputpower!(sim, 20.0)
        sim.tia_over_fault = false
        sim.tia_under_fault = true
        setoutputpower!(sim, 20.0) # under range with the output off is expected
        light_on(sim)
        @test_throws "UNDER" setoutputpower!(sim, 30.0)
        @test sim.pd.output_power_requested == 20.0
        # A moved DIP switch is refused at initialize.
        @test_throws "range" initialize(sim_cp(; tia_range_A=10e-3))
        @test_throws "interlock" initialize(sim_cp(; interlock=false))
    end

    # 7 (opening a panel issues nothing) is in test/gui.jl.

    @testset "8. setlevel! endpoints, linear in the regulated quantity" begin
        c = sim_cc(; min_current=70.0, max_current=150.0, threshold_current=65.0)
        initialize(c)
        setlevel!(c, 0.0)
        @test c.drive_current == 70.0
        light_on(c)
        @test SimDL.true_output_power(c) > 0 # the floor is above threshold, so 0 emits
        setlevel!(c, 1.0)
        @test c.drive_current == 150.0
        setlevel!(c, 0.5)
        @test c.drive_current ≈ 110.0

        p = sim_cp()
        initialize(p)
        setlevel!(p, 0.0)
        @test p.pd.output_power_requested == 1.0
        setlevel!(p, 1.0)
        @test p.pd.output_power_requested == 70.0
        setlevel!(p, 0.5)
        @test p.pd.output_power_requested ≈ 35.5
        light_on(p)
        @test indicated_output_power(p) ≈ 35.5 rtol = 1e-3
    end

    @testset "9. the same setlevel! sequence runs against both modes" begin
        # The property the one-line mode switch depends on: code written
        # against setlevel!, light_on, loop_status and export_state needs
        # no edit when the construction line changes mode.
        function sequence!(laser)
            initialize(laser)
            for f in (0.0, 0.3, 1.0, 0.6)
                setlevel!(laser, f)
            end
            light_on(laser)
            s = loop_status(laser)
            attrs = export_state(laser)[1]
            light_off(laser)
            shutdown(laser)
            return s, attrs
        end
        for laser in (sim_cc(; min_current=70.0, max_current=150.0), sim_cp())
            s, attrs = sequence!(laser)
            @test s.output_enabled
            @test !s.saturated
            @test attrs["regulation_mode"] == string(nameof(typeof(regulation_mode(laser))))
        end
    end

    @testset "export_state matches the hardware driver's attribute names" begin
        hw = Set(keys(export_state(TCubeLaser("00000000"; mode=ConstantPhotocurrent(), wa_calibration=TEST_WA_CALIBRATION,
            tia_range=1e-3, tec_stabilised=missing, properties=LightSourceProperties("mW", 0.0, false, 1.0, 70.0), max_current=160.0))[1]))
        simk = Set(keys(export_state(sim_cp())[1]))
        @test issubset(simk, hw)
        @test "power_reference" in simk && "wa_calibration_W_per_A" in simk
    end

    include("tcube_output_order.jl")
end
