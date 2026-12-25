# No Thorlabs TCube on any build machine, so nothing here touches the
# Kinesis DLL. Two things are still testable. The part of the driver that
# decides whether a current ever reaches the diode is factored out of the
# SDK path (`check_current`, `effective_max_current`, `setpoint_code`,
# `record_controller_limit!`) and exercised directly. The lifecycle
# functions themselves -- `initialize`, `setpower`, `shutdown` -- are run
# unmodified against the recorder installed by `tcube_fake_sdk.jl`, which
# is what makes their *own* control flow (not a helper's) a thing the suite
# can fail on. What no test here can tell you is how a real controller
# answers: see CHANGELOG 0.2.3 and 0.2.5, hardware verification NOT DONE.
@testset "TCube Laser (no hardware)" begin
    TCube = MicroscopeControl.HardwareImplementations.TCubeLaserControl
    # Open-loop and closed-loop lasers as an instrument would build them. The
    # closed-loop calibration is made up, of the order of a real one.
    cc(; kw...) = TCubeLaser("00000000"; mode=ConstantCurrent(), kw...)
    cp_props() = LightSourceProperties("mW", 0.0, false, 1.0, 70.0)
    cp(; kw...) = TCubeLaser("00000000"; mode=ConstantPhotocurrent(), wa_calibration=TEST_WA_CALIBRATION,
                             tia_range=1e-3, tec_stabilised=missing, properties=cp_props(), max_current=160.0,
                             lock_check_s=0.1, ramp_step_s=0.0, kw...) # the shortest allowed (LOCK_CHECK_MIN_S)

    @testset "Constructor defaults" begin
        # Closed loop has no default clamp: it is the only real protection.
        cperr = try
            TCubeLaser("00000000"; mode=ConstantPhotocurrent(), wa_calibration=TEST_WA_CALIBRATION,
                       tia_range=1e-3, tec_stabilised=missing, properties=cp_props())
            nothing
        catch e
            e
        end
        @test cperr isa ArgumentError
        @test occursin("max_current", cperr.msg)

        # `mode` defaults to ConstantCurrent(), the 0.2.x behaviour, so no
        # existing construction line changes meaning.
        @test TCubeLaser("00000000") isa TCubeLaser{ConstantCurrent}

        laser = cc()
        @test laser isa TCubeLaser{ConstantCurrent}
        @test laser isa DiodeLaser
        @test regulation_mode(laser) === ConstantCurrent()
        # 60.0 mA used to be the default floor: not a floor at all, since
        # it is a *lower* bound, so it only rejected safe small currents.
        @test laser.min_current == 0.0
        @test laser.max_current == 160.0
        # `initialize` records the controller's limit here, not over the
        # caller's `max_current`; NaN means "not read yet".
        @test isnan(laser.controller_max_current)
        # `setcurrent!` records what it accepted here; NaN = nothing yet.
        @test isnan(laser.drive_current)
        @test isnan(laser.threshold_current)
        @test laser.pd === nothing
        # The default properties are 0.2.4's, labels only in open loop.
        @test laser.properties.power_unit == "mW"
        @test laser.properties.min_power == 0.0 && laser.properties.max_power == 100.0
        @test laser.daq_device === nothing
        @test laser.ao_channel === nothing
    end

    @testset "Positional construction, old arity and new" begin
        # The fields added since 0.2.2 sit at the end of the struct so that
        # the ten- and fourteen-argument positional calls a pre-0.2.5
        # caller wrote still construct -- as open-loop lasers, since only
        # the keyword form can supply a photodiode calibration.
        props = LightSourceProperties("mW", 0.0, false, 0.0, 100.0)
        old = TCubeLaser("TCubeLaser", props, "red", 0.0, 160.0,
            220.0, 32767.0, "00000000", 0, NIdaq())
        @test old isa TCubeLaser{ConstantCurrent}
        @test old.serialNo == "00000000"
        @test old.max_current == 160.0
        @test old.max_setcurrent == 220.0 # slot 6, as in 0.2.2
        @test old.max_setpoint == 32767.0 # slot 7
        @test isnan(old.controller_max_current)
        @test old.daq_device === nothing
        @test old.ao_channel === nothing
        @test isnan(old.drive_current)
        @test isnan(old.threshold_current)
        @test old.pd === nothing

        full = TCubeLaser("TCubeLaser", props, "red", 0.0, 160.0,
            220.0, 32767.0, "00000000", 0, NIdaq(),
            150.0, "Dev2", "Dev2/ao1", 40.0)
        @test full isa TCubeLaser{ConstantCurrent}
        @test full.controller_max_current == 150.0
        @test full.daq_device == "Dev2"
        @test full.ao_channel == "Dev2/ao1"
        @test full.drive_current == 40.0

        # A caller-supplied `properties` is kept as given.
        @test cc(; properties=LightSourceProperties("mA", 0.0, false, 0.0, 220.0)).properties.max_power == 220.0
    end

    @testset "Power-mode construction refuses what it cannot run" begin
        laser = cp()
        @test laser isa TCubeLaser{ConstantPhotocurrent}
        @test regulation_mode(laser) === ConstantPhotocurrent()
        @test laser.pd isa PhotodiodeLoop
        @test laser.pd.wa_calibration == TEST_WA_CALIBRATION
        @test laser.pd.tia_range == 1e-3
        @test laser.pd.tec_stabilised === missing
        # Nothing has been programmed or commanded yet.
        @test isnan(laser.pd.max_current_clamp)
        @test isnan(laser.pd.output_power_requested)
        @test isnan(laser.pd.photocurrent_requested)
        @test isnan(laser.drive_current) # the loop owns the current

        msg(f) = try
            f()
            ""
        catch e
            e isa ArgumentError || rethrow()
            e.msg
        end
        # Every calibration keyword is required, and the message names the absent ones.
        m = msg(() -> TCubeLaser("00000000"; mode=ConstantPhotocurrent(), wa_calibration=TEST_WA_CALIBRATION))
        @test occursin("tia_range", m) && occursin("tec_stabilised", m) && occursin("properties", m)
        @test !occursin("wa_calibration,", m)
        # A photodiode calibration on an open-loop laser is a contradiction.
        @test occursin("ConstantPhotocurrent", msg(() -> cc(; wa_calibration=TEST_WA_CALIBRATION)))
        # Only the TLD001's four amplifier ranges exist.
        @test occursin("DIP", msg(() -> cp(; tia_range=2e-3)))
        # A power range the amplifier cannot reach is refused up front:
        # 213.7 W/A x 1 mA is 213.7 mW of full scale, so 300 mW is not reachable.
        @test occursin("full scale", msg(() -> cp(; properties=LightSourceProperties("mW", 0.0, false, 1.0, 300.0))))
        @test occursin("min_power", msg(() -> cp(; properties=LightSourceProperties("mW", 0.0, false, 5.0, 5.0))))
        # The potentiometer's floor is the controller's readback, which
        # `initialize` checks; construction no longer refuses on the header's 17.25 mA.
        @test msg(() -> cp(; max_current=10.0)) == ""
        # A requested drive current would be a fiction in closed loop.
        @test occursin("drive_current", msg(() -> cp(; drive_current=40.0)))
        @test_throws ArgumentError PhotodiodeLoop(; wa_calibration=-1.0, tia_range=1e-3, tec_stabilised=true)
    end

    @testset "Current validation" begin
        laser = cc()

        @test TCube.check_current(laser, 100.0) == 100.0
        @test TCube.check_current(laser, 0.0) == 0.0
        @test_throws ArgumentError TCube.check_current(laser, 500.0)
        @test_throws ArgumentError TCube.check_current(laser, -1.0)
        # The message must name the request and both bounds: the old code
        # logged exactly this information and then proceeded anyway, so an
        # informative message is not evidence of an enforced limit --
        # hence the throw assertions above and the ordering test below.
        err = try
            TCube.check_current(laser, 500.0)
        catch e
            e
        end
        @test occursin("500.0", err.msg)
        @test occursin("160.0", err.msg)
        @test occursin("0.0", err.msg)

        # A caller floor is honoured.
        floored = cc(; min_current=20.0)
        @test_throws ArgumentError TCube.check_current(floored, 10.0)

        # Above the setpoint DAC's full scale is rejected as out of range
        # rather than dying in `UInt16(...)` with an InexactError.
        wide = cc(; max_current=400.0)
        @test TCube.effective_max_current(wide) == wide.max_setcurrent
        @test_throws ArgumentError TCube.check_current(wide, 300.0)
    end

    @testset "Caller ceiling survives the controller's limit" begin
        # The 1b-bis regression: `initialize` used to assign the
        # controller's limit straight over `max_current`, so a caller that
        # asked for 80 mA on a weak diode silently got the controller's
        # 160-220 mA. `record_controller_limit!` is the field-writing half
        # of `initialize` with the SDK read removed.
        laser = cc(; max_current=80.0)
        raw = UInt16(round(160.0 / laser.max_setcurrent * laser.max_setpoint))
        TCube.record_controller_limit!(laser, raw)

        @test laser.max_current == 80.0 # untouched
        # rtol, not the default: the raw reading is a UInt16 setpoint, so
        # 160.0 mA round-trips as 160.003 mA.
        @test laser.controller_max_current ≈ 160.0 rtol = 1e-3 # recorded separately
        @test TCube.effective_max_current(laser) == 80.0
        @test_throws ArgumentError TCube.check_current(laser, 100.0)

        # ... and the controller wins when it is the stricter of the two.
        strict = cc(; max_current=200.0)
        TCube.record_controller_limit!(strict, UInt16(round(120.0 / strict.max_setcurrent * strict.max_setpoint)))
        @test TCube.effective_max_current(strict) ≈ 120.0 rtol = 1e-3
        @test_throws ArgumentError TCube.check_current(strict, 150.0)
    end

    @testset "setcurrent! rejects before touching the SDK" begin
        # Ordering, not just rejection. The range check is the first
        # statement, so an out-of-range request fails with the check's own
        # `ArgumentError` and reaches nothing. 200.0 mA is the case that
        # matters: over the 160 mA ceiling but under `max_setcurrent`, so
        # it converts to a valid setpoint -- before v0.2.3 it was sent.
        FakeKinesis.reset!()
        laser = cc()
        @test_throws ArgumentError setcurrent!(laser, 200.0)
        @test_throws ArgumentError setcurrent!(laser, 500.0)
        @test_throws ArgumentError setcurrent!(laser, -5.0)
        @test isnan(laser.drive_current) # nothing was commanded
        @test isempty(FakeKinesis.setpoints)
        @test isempty(FakeKinesis.calls)
    end

    @testset "setpower forwards in open loop (deprecated), throws in closed loop" begin
        # `setpower` took mA. On a ConstantCurrent laser the mode is a type
        # parameter, so forwarding to setcurrent! can never change unit;
        # on a ConstantPhotocurrent laser it would, so it throws.
        FakeKinesis.reset!()
        c = cc()
        initialize(c)
        @test_deprecated setpower(c, 80.0)
        @test c.drive_current == 80.0
        FakeKinesis.reset!()
        laser = cp()
        err = try
            setpower(laser, 80.0)
            nothing
        catch e
            e
        end
        @test err isa ErrorException
        @test occursin("setoutputpower!", err.msg) && occursin("setlevel!", err.msg)
        @test occursin("ConstantPhotocurrent", err.msg)
        @test isempty(FakeKinesis.calls)
        # ... and each unit-true setter exists only in its own mode.
        @test_throws "not implemented" setoutputpower!(cc(), 10.0)
        @test_throws "not implemented" setcurrent!(cp(), 80.0)
        @test_throws "not implemented" indicated_output_power(cc())
        @test isempty(FakeKinesis.calls)
    end

    @testset "initialize keeps the caller's ceiling (fake SDK)" begin
        # The regression this driver was fixed for lives inside
        # `initialize`, so this runs the real `initialize` against the fake
        # Kinesis SDK. Restoring the old `light.max_current = ...`
        # assignment must fail this testset.
        # The controller reports a 160 mA limit and the pot follows the controller's
        # scale, so initialize lowers it under the 80 mA ceiling.
        FakeKinesis.reset!()
        FakeKinesis.limit_follows_pot[] = true
        laser = cc(; max_current=80.0)
        initialize(laser)

        # The output is zeroed and disabled BEFORE the mode command.
        @test FakeKinesis.calls[1:7] == ["TLI_BuildDeviceList", "TLI_GetDeviceListSize",
            "LD_Open", "LD_StartPolling", "LD_SetLaserSetPoint", "LD_DisableOutput", "LD_SetOpenLoopMode"]
        @test FakeKinesis.calls[8:10] == ["LD_RequestStatusBits", "LD_RequestStatusBits", "LD_GetStatusBits"] # open loop confirmed by a fresh status read
        @test FakeKinesis.calls[11:13] == ["LD_RequestLaserDiodeMaxCurrentLimit", "LD_RequestLaserDiodeMaxCurrentLimit", "LD_GetLaserDiodeMaxCurrentLimit"]
        @test laser.max_current == 80.0 # survived initialize
        @test laser.controller_max_current <= 80.0 # lowered, never above the caller's ceiling
        @test TCube.effective_max_current(laser) == laser.controller_max_current # the lowered limit is now the tighter one

        # A post-initialize request between the caller's ceiling and the
        # controller's is refused, and nothing reaches the SDK.
        empty!(FakeKinesis.setpoints)
        @test_throws ArgumentError setcurrent!(laser, 100.0)
        @test isempty(FakeKinesis.setpoints)
        # ... while one under the caller's ceiling is accepted. With the
        # output OFF it is only recorded: the controller would ignore it.
        # 40 mA is floor(40/220*32767) = 5957, which decodes to 39.9957 mA.
        empty!(FakeKinesis.calls)
        setcurrent!(laser, 40.0)
        @test isempty(FakeKinesis.setpoints)
        @test FakeKinesis.calls == ["LD_RequestStatusBits", "LD_RequestStatusBits", "LD_GetStatusBits"] # a fresh read: the output was recorded off
        @test laser.drive_current == 40.0 # the accepted current, in mA
        # light_on enables, THEN sends it, and confirms it.
        empty!(FakeKinesis.calls)
        light_on(laser)
        # A fresh read of the stored current limit first (Codex C1): the enable is refused above max_current.
        @test FakeKinesis.calls == ["LD_RequestLaserDiodeMaxCurrentLimit", "LD_RequestLaserDiodeMaxCurrentLimit", "LD_GetLaserDiodeMaxCurrentLimit",
                                    "LD_EnableOutput", "LD_SetLaserSetPoint", "LD_GetLaserSetPoint"]
        @test FakeKinesis.setpoints == [UInt16(5957)]
        @test FakeKinesis.setpoint_held[] == 5957
        @test Float64(5957) / laser.max_setpoint * laser.max_setcurrent <= 40.0
        # With the output on, a new current is sent and confirmed at once.
        empty!(FakeKinesis.calls)
        setcurrent!(laser, 30.0)
        # The driver recorded the output on, so it does not read the status word first.
        @test FakeKinesis.calls == ["LD_SetLaserSetPoint", "LD_GetLaserSetPoint"]
        @test FakeKinesis.setpoint_held[] == TCube.setpoint_code(laser, 30.0)

        # A setpoint the controller does not confirm is an error, and is
        # not recorded as the laser's state.
        FakeKinesis.setpoint_readback[] = UInt16(1)
        @test_throws ErrorException setcurrent!(laser, 20.0)
        @test laser.drive_current == 30.0
        FakeKinesis.setpoint_readback[] = nothing
        # ... but one code of difference is the controller's own rounding
        # (a read-back one code below the code sent) and is accepted.
        FakeKinesis.setpoint_readback[] = TCube.setpoint_code(laser, 25.0) - UInt16(1)
        setcurrent!(laser, 25.0)
        @test laser.drive_current == 25.0
        FakeKinesis.setpoint_readback[] = nothing
        light_off(laser)

        # A second initialize, with a different controller reading. The
        # limit is *below* the caller's ceiling, so the `min` in
        # `effective_max_current` is exercised in the other direction too.
        FakeKinesis.reset!(limit_raw=8936) # 8936/32767*220 = 59.997 mA
        weak = cc(; max_current=80.0)
        initialize(weak)
        @test weak.controller_max_current ≈ 60.0 rtol = 1e-3
        @test weak.max_current == 80.0 # still the caller's
        @test TCube.effective_max_current(weak) == weak.controller_max_current
        @test_throws ArgumentError setcurrent!(weak, 70.0) # between the two ceilings
        @test FakeKinesis.setpoints == [UInt16(0)] # initialize's own zero, nothing from the refused request

        # Polling is a success FLAG, not a status code: `false` fails.
        FakeKinesis.reset!()
        FakeKinesis.polling_ok[] = false
        @test_throws "LD_StartPolling" initialize(cc())
        @test FakeKinesis.calls[end] == "LD_Close" # and the handle is released
    end

    @testset "initialize leaves the output off; the open-loop clamp only lowers (fake SDK)" begin
        # (a) Output left on by other software: zeroed and disabled BEFORE the mode command.
        FakeKinesis.reset!()
        FakeKinesis.bits[] |= FakeKinesis.ENABLED
        FakeKinesis.setpoint_held[] = UInt16(32767)
        laser = cc()
        laser.properties.is_on = true
        initialize(laser)
        @test FakeKinesis.bits[] & FakeKinesis.ENABLED == 0
        @test FakeKinesis.setpoint_held[] == 0
        @test laser.properties.is_on == false
        @test findfirst(==("LD_DisableOutput"), FakeKinesis.calls) <
              findfirst(==("LD_SetOpenLoopMode"), FakeKinesis.calls)

        # (b) The controller's limit is above the ceiling: the pot is lowered.
        FakeKinesis.reset!()
        FakeKinesis.limit_follows_pot[] = true
        low = cc(; max_current=100.0)
        initialize(low)
        @test low.controller_max_current <= 100.0
        @test FakeKinesis.digpot[] < 204
        @test !isempty(FakeKinesis.digpot_sets)
        @test all(<(204), FakeKinesis.digpot_sets)

        # (c) The limit is at or below the ceiling: the pot is never raised.
        FakeKinesis.reset!()
        FakeKinesis.limit_follows_pot[] = true
        high = cc(; max_current=200.0)
        initialize(high)
        @test isempty(FakeKinesis.digpot_sets)
        @test FakeKinesis.digpot[] == 204
        @test high.controller_max_current ≈ 160.74 atol = 0.05
    end

    @testset "a failed initialize closes the connection (fake SDK)" begin
        # A controller left open refuses the next LD_Open, so a failure
        # after the open must not leak the handle -- and the error the
        # caller sees must be the one that stopped initialization.
        FakeKinesis.reset!()
        FakeKinesis.fail!("LD_SetOpenLoopMode", 3)
        laser = cc()
        err = try
            initialize(laser)
            nothing
        catch e
            e
        end
        @test err isa ErrorException
        @test occursin("LD_SetOpenLoopMode", err.msg)
        @test occursin("3", err.msg) # the Thorlabs code, not a cleanup error
        @test FakeKinesis.calls == ["TLI_BuildDeviceList", "TLI_GetDeviceListSize",
            "LD_Open", "LD_StartPolling", "LD_SetLaserSetPoint", "LD_DisableOutput",
            "LD_SetOpenLoopMode", "LD_StopPolling", "LD_Close"]
        @test isnan(laser.controller_max_current) # nothing recorded

        # A failure at the open itself has no handle to close.
        FakeKinesis.reset!()
        FakeKinesis.fail!("LD_Open", 2)
        @test_throws ErrorException initialize(cc())
        @test "LD_Close" ∉ FakeKinesis.calls

        # A close that *throws* must not displace the error that stopped
        # initialization: the binding returns void, so raising is the only
        # failure `LD_Close` can express.
        FakeKinesis.reset!()
        FakeKinesis.fail!("LD_SetOpenLoopMode", 3)
        FakeKinesis.throw!("LD_Close", "fake close explosion")
        both = cc()
        bothErr = @test_logs (:error,) match_mode = :any try
            initialize(both)
            nothing
        catch e
            e
        end
        @test bothErr isa ErrorException
        @test occursin("LD_SetOpenLoopMode", bothErr.msg) # the original failure ...
        @test occursin("3", bothErr.msg)
        @test !occursin("fake close explosion", bothErr.msg) # ... not the cleanup's
        @test FakeKinesis.calls == ["TLI_BuildDeviceList", "TLI_GetDeviceListSize",
            "LD_Open", "LD_StartPolling", "LD_SetLaserSetPoint", "LD_DisableOutput",
            "LD_SetOpenLoopMode", "LD_StopPolling", "LD_Close"]
        @test isnan(both.controller_max_current)
    end

    @testset "closed-loop initialize: the protected sequence (fake SDK)" begin
        FakeKinesis.reset!()
        FakeKinesis.limit_follows_pot[] = true      # the controller's pot scale
        FakeKinesis.setpoint_held[] = UInt16(11915) # an open-loop 80 mA left on the controller
        FakeKinesis.setbits!(FakeKinesis.ENABLED)   # ... and its output left on
        laser = cp(; max_current=160.0)
        laser.properties.is_on = true
        initialize(laser)

        clamp_read = "LD_RequestMaxCurrentDigPot", "LD_RequestMaxCurrentDigPot", "LD_GetMaxCurrentDigPot"
        limit_read = "LD_RequestLaserDiodeMaxCurrentLimit", "LD_RequestLaserDiodeMaxCurrentLimit", "LD_GetLaserDiodeMaxCurrentLimit"
        status_read = "LD_RequestStatusBits", "LD_RequestStatusBits", "LD_GetStatusBits"
        pot_set = ("LD_EnableMaxCurrentAdjust", "LD_SetMaxCurrentDigPot", clamp_read..., "LD_EnableMaxCurrentAdjust", limit_read...)
        @test FakeKinesis.calls == ["TLI_BuildDeviceList", "TLI_GetDeviceListSize", "LD_Open",
            # polling first: the setpoint read-back only refreshes through it
            "LD_StartPolling",
            # the output left on is zeroed, then disabled, before any mode command
            "LD_SetLaserSetPoint", "LD_DisableOutput",
            # 1-2: key, interlock and the amplifier range, from a fresh read
            status_read...,
            # 3: the clamp. At position 204 the controller reports 160.74 mA,
            # over the 160 mA ceiling, so it steps to 203 (159.91 mA) and stops.
            clamp_read..., limit_read...,
            pot_set...,
            # 4: closed loop, confirmed from the status word
            "LD_SetClosedLoopMode", status_read...,
            # 5: the display calibration, confirmed
            "LD_SetWACalibFactor", "LD_RequestWACalibFactor", "LD_RequestWACalibFactor", "LD_GetWACalibFactor",
            # shared tail: the controller's limit
            limit_read...]
        @test "LD_EnableOutput" ∉ FakeKinesis.calls  # initialize never emits
        @test FakeKinesis.bits[] & FakeKinesis.ENABLED == 0
        @test laser.properties.is_on == false
        # The stale setpoint the output was left on is zeroed before the disable.
        @test FakeKinesis.setpoints == [UInt16(0)]
        @test FakeKinesis.setpoint_held[] == 0
        # The diode flag is never raised: passed as false both times.
        @test FakeKinesis.adjust_calls == [(true, false), (false, false)]
        @test FakeKinesis.digpot_sets == [203]
        # The clamp is the controller's own reported limit, under the ceiling.
        reported = TCube.setpoint_current(laser, floor(Int, FakeKinesis.limit_mA_for(203) / 220 * 32767))
        @test laser.pd.max_current_clamp == reported
        @test laser.pd.max_current_clamp <= 160.0
        @test laser.controller_max_current == reported
        @test FakeKinesis.bits[] & FakeKinesis.CLOSED != 0
        @test FakeKinesis.wa[] == Float32(TEST_WA_CALIBRATION)
        @test Float64(Float32(TEST_WA_CALIBRATION)) != TEST_WA_CALIBRATION   # the Cfloat round trip is exercised
        @test laser.max_current == 160.0
    end

    @testset "the clamp search, against the controller's pot scale (fake SDK)" begin
        # Highest position whose REPORTED limit is <= max_current, from any
        # starting position, never trusting the header's position scale.
        best(ceiling) = maximum(p for p in 20:255 if FakeKinesis.limit_mA_for(p) <= ceiling)
        for (ceiling, start) in ((160.0, 204), (160.0, 185), (160.0, 20), (160.0, 255), (100.0, 204), (150.0, 120))
            FakeKinesis.reset!()
            FakeKinesis.limit_follows_pot[] = true
            FakeKinesis.digpot[] = start
            laser = cp(; max_current=ceiling,
                       properties=LightSourceProperties("mW", 0.0, false, 1.0, 20.0))
            initialize(laser)
            @test FakeKinesis.digpot[] == best(ceiling)
            @test laser.pd.max_current_clamp <= ceiling
            @test ceiling - laser.pd.max_current_clamp < 0.831 + 0.01
            @test length(FakeKinesis.digpot_sets) <= 6
            @test all(==((false, false)), FakeKinesis.adjust_calls[2:2:end]) # adjust mode always left
            @test all(t -> t[2] == false, FakeKinesis.adjust_calls)          # diode flag never raised
        end
        # Already under the ceiling, and within one step of it: nothing is written.
        FakeKinesis.reset!() # fixed 160.0 mA limit
        initialize(cp(; max_current=160.0))
        @test isempty(FakeKinesis.digpot_sets)
        @test "LD_EnableMaxCurrentAdjust" ∉ FakeKinesis.calls
    end

    @testset "closed-loop initialize refuses, and closes, on each precondition (fake SDK)" begin
        function refusal(setup!; laser=cp())
            FakeKinesis.reset!()
            setup!()
            err = try
                initialize(laser)
                nothing
            catch e
                e
            end
            return err, laser
        end
        closed_loop_attempted() = "LD_SetClosedLoopMode" in FakeKinesis.calls

        err, _ = refusal(() -> FakeKinesis.setbits!(FakeKinesis.KEY; on=false))
        @test occursin("key switch", err.msg)
        @test !closed_loop_attempted() && FakeKinesis.calls[end] == "LD_Close"

        err, _ = refusal(() -> FakeKinesis.setbits!(FakeKinesis.INTERLOCK; on=false))
        @test occursin("interlock", err.msg)
        @test !closed_loop_attempted()

        # A DIP switch moved since the calibration: a silent factor of ten.
        err, _ = refusal(() -> (FakeKinesis.setbits!(FakeKinesis.TIA_1mA; on=false);
                                FakeKinesis.setbits!(FakeKinesis.TIA_10mA)))
        @test occursin("DIP", err.msg) && occursin("0.01", err.msg)
        @test !closed_loop_attempted()
        err, _ = refusal(() -> FakeKinesis.setbits!(FakeKinesis.TIA_1mA; on=false))
        @test occursin("no single photodiode range", err.msg)

        # A clamp that does not take, and reads back above the ceiling.
        err, laser = refusal(() -> (FakeKinesis.limit_follows_pot[] = true; FakeKinesis.digpot_takes[] = false))
        @test occursin("potentiometer", err.msg) && occursin("reads back", err.msg)
        @test !closed_loop_attempted()
        @test isnan(laser.pd.max_current_clamp) # never recorded from a failed read-back
        @test FakeKinesis.adjust_calls[end] == (false, false) # adjust mode was left
        @test FakeKinesis.calls[end] == "LD_Close"

        # A controller whose limit stays over the ceiling even at the lowest position.
        err, laser = refusal(() -> FakeKinesis.diode_limit_raw[] = 32767) # 220 mA, whatever the position
        @test occursin("lowest potentiometer position", err.msg)
        @test isnan(laser.pd.max_current_clamp)
        @test !closed_loop_attempted() && FakeKinesis.calls[end] == "LD_Close"

        # A mode change the status word does not confirm.
        err, _ = refusal(() -> FakeKinesis.closed_loop_takes[] = false)
        @test occursin("0x4", err.msg)

        # A calibration factor that does not read back.
        err, _ = refusal(() -> FakeKinesis.wa_readback[] = 100f0)
        @test occursin("W/A", err.msg)

        @test "LD_EnableOutput" ∉ FakeKinesis.calls
    end

    @testset "power mode re-checks the controller before emitting (fake SDK)" begin
        ready(mA=100.0) = (FakeKinesis.reset!(); FakeKinesis.limit_follows_pot[] = true;
                   l = cp(; max_current=mA); initialize(l); empty!(FakeKinesis.calls); l)
        # (a) A power cycle restored the pot: the limit is back above the clamp.
        laser = ready()
        FakeKinesis.digpot[] = 204
        @test_throws "clamp" light_on(laser)
        @test "LD_EnableOutput" ∉ FakeKinesis.calls
        @test_throws "clamp" setoutputpower!(laser, 10.0)
        # ... and one pot step at a 160 mA ceiling: the clamp is 159.91 mA at
        # position 203, and 204 reads 160.74 mA, above max_current.
        laser = ready(160.0)
        FakeKinesis.digpot[] = 204
        @test_throws "clamp" light_on(laser)
        @test "LD_EnableOutput" ∉ FakeKinesis.calls
        # (b) The closed-loop bit is gone.
        laser = ready()
        FakeKinesis.setbits!(FakeKinesis.CLOSED; on=false)
        @test_throws "closed loop" setoutputpower!(laser, 10.0)
        @test_throws "closed loop" light_on(laser)
        @test "LD_EnableOutput" ∉ FakeKinesis.calls
        # (c) A re-initialize that fails in enter_mode! leaves no stale clamp.
        # The key switch refusal is the first step that can fail, before the
        # clamp is programmed again.
        laser = ready()
        @test !isnan(laser.pd.max_current_clamp)
        FakeKinesis.setbits!(FakeKinesis.KEY; on=false)
        @test_throws "key switch" initialize(laser)
        @test isnan(laser.pd.max_current_clamp)
        # ... and one that fails after programming the pot, entering closed loop.
        laser = ready()
        FakeKinesis.fail!("LD_SetClosedLoopMode")
        @test_throws "LD_SetClosedLoopMode" initialize(laser)
        @test isnan(laser.pd.max_current_clamp)
    end

    @testset "the ramp starts from what the driver knows; lock detection (fake SDK)" begin
        ready(; kw...) = (FakeKinesis.reset!(); FakeKinesis.limit_follows_pot[] = true;
                          l = cp(; kw...); initialize(l); l)
        code_for(l, mW) = Int(TCube.photocurrent_code(l, mW / 1000 / TEST_WA_CALIBRATION))
        enabled() = FakeKinesis.bits[] & FakeKinesis.ENABLED != 0
        # (a) Measured 2x the request, output on: refused, and the output is turned off.
        laser = ready()
        setoutputpower!(laser, 10.0); light_on(laser)
        FakeKinesis.photocurrent_raw[] = 2 * code_for(laser, 30.0)
        @test_throws r"loop lock" setoutputpower!(laser, 30.0)
        @test !enabled()
        @test laser.properties.is_on == false
        @test laser.pd.output_power_requested == 10.0   # the refused request is not recorded
        # (b) The same through light_on.
        laser = ready()
        setoutputpower!(laser, 30.0)
        FakeKinesis.photocurrent_raw[] = 2 * code_for(laser, 30.0)
        @test_throws r"loop lock" light_on(laser)
        @test !enabled()
        @test laser.properties.is_on == false
        # (d) 1.2x the request does not trip.
        laser = ready()
        setoutputpower!(laser, 30.0)
        FakeKinesis.photocurrent_raw[] = round(Int, 1.2 * code_for(laser, 30.0))
        light_on(laser)
        @test enabled() && laser.properties.is_on
        # (c) With a finite ramp and the output on, a step up walks from the
        # PREVIOUS request's code: neither 0 nor the stale 65530.
        laser = ready(; ramp_step_mW=3.0)
        setoutputpower!(laser, 10.0); light_on(laser)
        prev = code_for(laser, 10.0)
        step = round(Int, 3.0 / 1000 / TEST_WA_CALIBRATION / 1e-3 * 32767)
        empty!(FakeKinesis.setpoints)
        setoutputpower!(laser, 50.0)
        @test prev < Int(first(FakeKinesis.setpoints)) <= prev + step
        @test Int(last(FakeKinesis.setpoints)) == code_for(laser, 50.0)
        # The ramp keywords are for closed loop only.
        @test_throws ArgumentError cc(; ramp_step_mW=3.0)
        @test_throws ArgumentError cc(; lock_ratio=2.0)
        @test cp().pd.lock_ratio == 1.5 && cp().pd.ramp_step_mW == Inf
    end

    @testset "fresh reads request twice: the fake answers one request behind (fake SDK)" begin
        FK = FakeKinesis
        LSI = MicroscopeControl.HardwareInterfaces.LightSourceInterface
        ready_cp(; kw...) = (FK.reset!(); FK.limit_follows_pot[] = true; l = cp(; kw...); initialize(l); l)
        enabled() = FK.bits[] & FK.ENABLED != 0
        # N1: the fake models fact 2, and readings are signed.
        FK.reset!()
        TCube.LD_RequestStatusBits("0")
        FK.setbits!(FK.ENABLED)
        TCube.LD_RequestStatusBits("0")
        @test TCube.LD_GetStatusBits("0") & FK.ENABLED == 0   # one behind
        TCube.LD_RequestStatusBits("0")
        @test TCube.LD_GetStatusBits("0") & FK.ENABLED != 0
        FK.reset!()
        @test TCube.read_photocurrent_word(cc()) == FK.PD_DARK_RAW   # -4: dark, signed
        # N2 (open loop): a pot raised between two `light_on`s makes the second refuse.
        FK.reset!(limit_raw = floor(Int, 90 / 220 * 32767))
        l = cc(; max_current=100.0)
        initialize(l)
        setcurrent!(l, 10.0); light_on(l); light_off(l)
        FK.diode_limit_raw[] = 23830   # the pot raised to 160 mA at the front panel
        n = count(==("LD_EnableOutput"), FK.calls)
        m = length(FK.calls)
        @test_throws r"current limit stored in the controller" light_on(l)
        @test count(==("LD_EnableOutput"), FK.calls) == n && !enabled() && !l.properties.is_on
        @test "LD_DisableOutput" ∉ FK.calls[m+1:end]   # M1: a refusal with the output off makes no disable
        # M1: clamp drift while lit, open loop: the refusal also turns the diode off.
        FK.reset!(limit_raw = floor(Int, 90 / 220 * 32767))
        l = cc(; max_current=100.0)
        initialize(l)
        setcurrent!(l, 50.0); light_on(l)
        @test enabled() && l.properties.is_on
        FK.diode_limit_raw[] = 23830
        @test_throws r"current limit stored in the controller" light_on(l)
        @test !enabled() && !l.properties.is_on
        # N3: the same in power mode.
        l = ready_cp()
        setoutputpower!(l, 10.0); light_on(l); light_off(l)
        FK.digpot[] = 204
        n = count(==("LD_EnableOutput"), FK.calls)
        @test_throws "clamp" light_on(l)
        @test count(==("LD_EnableOutput"), FK.calls) == n
        # N4: `initialize` records a limit that changed just before it.
        FK.reset!()
        l = cc()
        TCube.LD_RequestLaserDiodeMaxCurrentLimit("0")   # the cache now holds 160 mA
        FK.diode_limit_raw[] = floor(Int, 90 / 220 * 32767)
        initialize(l)
        @test l.controller_max_current ≈ 90.0 atol = 0.01
    end

    @testset "check_lock is two-sided and makes its own reads (fake SDK)" begin
        FK = FakeKinesis
        LSI = MicroscopeControl.HardwareInterfaces.LightSourceInterface
        ready_cp(; kw...) = (FK.reset!(); FK.limit_follows_pot[] = true; l = cp(; kw...); initialize(l); l)
        enabled() = FK.bits[] & FK.ENABLED != 0
        code50(l) = Int(TCube.photocurrent_code(l, 50.0 / 1000 / TEST_WA_CALIBRATION))
        # N5: a photodiode scale drop between two `light_on`s trips `check_lock`.
        l = ready_cp(); setoutputpower!(l, 50.0); light_on(l)
        FK.pd_scale[] = 0.2
        @test_throws r"0x400" light_on(l)
        @test !enabled() && !l.properties.is_on
        i = findlast(==("LD_DisableOutput"), FK.calls)
        @test FK.calls[i-1] == "LD_SetLaserSetPoint" && FK.setpoints[end] == 0
        # N6: the limit reached alone (0x400, photocurrent above 1/lock_ratio of the request).
        l = ready_cp(); setoutputpower!(l, 50.0)
        FK.pd_scale[] = 0.5
        @test_throws r"0x400" light_on(l)
        @test !enabled()
        # N7: the low side alone, by ratio.
        l = ready_cp(); setoutputpower!(l, 50.0)
        FK.photocurrent_raw[] = code50(l) ÷ 2
        @test_throws r"below 1/" light_on(l)
        @test !enabled()
        # N8: the low side for a dark photodiode.
        l = ready_cp(); setoutputpower!(l, 50.0)
        FK.photocurrent_raw[] = FK.PD_DARK_RAW
        @test_throws r"below 1/" light_on(l)
        @test !enabled()
        # N9: 1.2x and 1/1.2x of the request pass.
        l = ready_cp(); setoutputpower!(l, 50.0)
        c = code50(l)
        for w in (round(Int, 1.2c), round(Int, c / 1.2))
            FK.photocurrent_raw[] = w
            light_on(l)
            @test enabled() && l.properties.is_on
            light_off(l)
        end
        # N10: at code 0 `check_lock` reads no photocurrent.
        l = ready_cp(); empty!(FK.calls)
        @test_logs (:warn, r"no calibration reference") (:warn, r"before any setpoint") match_mode = :any light_on(l)
        @test "LD_RequestReadings" ∉ FK.calls[findfirst(==("LD_EnableOutput"), FK.calls):end]
        # N11: the floor.
        @test_throws ArgumentError PhotodiodeLoop(; wa_calibration=TEST_WA_CALIBRATION, tia_range=1e-3, tec_stabilised=missing, lock_check_s=0.0)
        @test_throws ArgumentError PhotodiodeLoop(; wa_calibration=TEST_WA_CALIBRATION, tia_range=1e-3, tec_stabilised=missing, lock_check_s=0.099)
        @test PhotodiodeLoop(; wa_calibration=TEST_WA_CALIBRATION, tia_range=1e-3, tec_stabilised=missing, lock_check_s=0.1).lock_check_s == 0.1
        @test_throws ArgumentError cp(; lock_check_s=0.0)
        FK.reset!()
    end

    @testset "the calibration reference (fake SDK)" begin
        FK = FakeKinesis
        LSI = MicroscopeControl.HardwareInterfaces.LightSourceInterface
        ready_cp(; kw...) = (FK.reset!(); FK.limit_follows_pot[] = true; l = cp(; kw...); initialize(l); l)
        enabled() = FK.bits[] & FK.ENABLED != 0
        FK.reset!()
        ref90A = FK.pd_word_at(90.0) / 32767 * 1e-3   # the fake's photocurrent at 90 mA, decoded with tia_range = 1 mA
        cpr(; kw...) = cp(; ref_current_mA=90.0, ref_photocurrent_A=ref90A, kw...)
        readyr(; kw...) = (FK.reset!(); FK.limit_follows_pot[] = true; l = cpr(; kw...); initialize(l);
                           setoutputpower!(l, 10.0); empty!(FK.calls); empty!(FK.setpoints); empty!(FK.enable_log); l)
        guard = ["LD_RequestStatusBits", "LD_RequestStatusBits", "LD_GetStatusBits",
                 "LD_RequestLaserDiodeMaxCurrentLimit", "LD_RequestLaserDiodeMaxCurrentLimit", "LD_GetLaserDiodeMaxCurrentLimit"]
        lock_tail = ["LD_RequestReadings", "LD_RequestReadings", "LD_GetPhotoCurrentReading", "LD_RequestStatusBits", "LD_RequestStatusBits", "LD_GetStatusBits"]
        loopkw = (; wa_calibration=TEST_WA_CALIBRATION, tia_range=1e-3, tec_stabilised=missing)
        # N12: construction.
        @test_throws ArgumentError cp(; ref_current_mA=90.0)
        @test_throws ArgumentError cp(; ref_photocurrent_A=ref90A)
        @test_throws ArgumentError PhotodiodeLoop(; loopkw..., ref_current_mA=90.0)
        @test_throws ArgumentError PhotodiodeLoop(; loopkw..., ref_photocurrent_A=ref90A)
        @test_throws ArgumentError cc(; ref_current_mA=90.0, ref_photocurrent_A=ref90A)
        @test_throws r"max_current" cpr(; max_current=80.0)
        for bad in (0.0, -1e-6, 2e-3, NaN)
            @test_throws ArgumentError cpr(; ref_photocurrent_A=bad)
        end
        @test_throws ArgumentError cpr(; ref_ratio=1.0)
        @test_throws r"max_power" cpr(; ref_photocurrent_A=0.5e-3)   # about 107 mW > 70
        @test cpr().pd.ref_ratio == 1.5 && !cpr().pd.scale_checked
        @test isnan(cp().pd.ref_current_mA)
        @test SimDiodeLaser(; mode=ConstantPhotocurrent(), max_current=160.0, wa_calibration=TEST_WA_CALIBRATION, tia_range=1e-3, tec_stabilised=missing,
                            properties=LightSourceProperties("mW", 0.0, false, 1.0, 70.0),
                            ref_current_mA=90.0, ref_photocurrent_A=ref90A).pd.ref_photocurrent_A == ref90A
        # N13: a matching reference: the exact sequence, then closed-loop emission.
        l = readyr(); light_on(l)
        @test FK.calls == [guard..., "LD_SetLaserSetPoint", "LD_DisableOutput", "LD_SetOpenLoopMode", "LD_RequestStatusBits", "LD_RequestStatusBits", "LD_GetStatusBits",
                           "LD_EnableOutput", "LD_SetLaserSetPoint", "LD_GetLaserSetPoint",
                           "LD_RequestReadings", "LD_RequestReadings", "LD_GetPhotoCurrentReading", "LD_SetLaserSetPoint", "LD_DisableOutput",
                           "LD_SetClosedLoopMode", "LD_RequestStatusBits", "LD_RequestStatusBits", "LD_GetStatusBits",
                           "LD_EnableOutput", "LD_SetLaserSetPoint", "LD_GetLaserSetPoint", lock_tail...]
        @test FK.setpoints == UInt16[0, TCube.setpoint_code(l, 90.0), 0, TCube.photocurrent_code(l, 10.0 / 1000 / TEST_WA_CALIBRATION)]
        @test length(FK.enable_log) == 2 && last(FK.enable_log) == 0
        @test enabled() && FK.bits[] & FK.CLOSED != 0 && l.properties.is_on && l.pd.scale_checked
        # N14: once per initialize.
        light_off(l); empty!(FK.calls); light_on(l)
        @test "LD_SetOpenLoopMode" ∉ FK.calls
        initialize(l); empty!(FK.calls); light_on(l)
        @test "LD_SetOpenLoopMode" ∈ FK.calls
        # N15: a mismatch low refuses, off and in closed loop, and latches until `initialize`.
        l = readyr(); FK.pd_scale[] = 0.5
        @test_throws r"calibration reference" light_on(l)
        @test !enabled() && FK.bits[] & FK.CLOSED != 0 && !l.properties.is_on && !l.pd.scale_checked && l.pd.scale_refused
        n = count(==("LD_SetOpenLoopMode"), FK.calls)
        @test_throws r"not lit again" light_on(l)
        @test count(==("LD_SetOpenLoopMode"), FK.calls) == n
        FK.pd_scale[] = 1.0; initialize(l); light_on(l)
        @test enabled() && l.pd.scale_checked
        # N16: a mismatch high refuses too.
        l = readyr(); FK.pd_scale[] = 2.0
        @test_throws r"calibration reference" light_on(l)
        @test !enabled()
        # N17: a command failure during the re-check is cleaned up, and the laser needs `initialize`.
        l = readyr(); FK.setpoint_readback[] = UInt16(3)
        @test_logs (:error, r"calibration-reference re-check") match_mode = :any @test_throws ErrorException light_on(l)
        @test !enabled() && !l.properties.is_on && !l.pd.scale_checked && FK.bits[] & FK.CLOSED == 0
        FK.setpoint_readback[] = nothing
        @test_throws "closed loop" light_on(l)
        # N18: a reference above the programmed clamp refuses before anything is sent.
        l = readyr(; ref_current_mA=159.95)
        @test_throws ArgumentError light_on(l)
        @test "LD_SetOpenLoopMode" ∉ FK.calls && "LD_EnableOutput" ∉ FK.calls
        # N1: refused there with the output possibly lit, it is switched off first.
        l = readyr(; ref_current_mA=159.95); l.properties.is_on = true; empty!(FK.calls)
        @test_logs (:error, r"output disabled") match_mode = :any @test_throws ArgumentError light_on(l)
        @test "LD_DisableOutput" ∈ FK.calls && !l.properties.is_on
        # N19: no reference: one warning per initialize, and no extra commands.
        l = ready_cp(); setoutputpower!(l, 10.0)
        @test_logs (:warn, r"no calibration reference") match_mode = :any light_on(l)
        @test "LD_SetOpenLoopMode" ∉ FK.calls
        light_off(l)
        @test_logs light_on(l)
        initialize(l)
        @test_logs (:warn, r"no calibration reference") match_mode = :any light_on(l)
        # Fact 6: a relabelled tia_range fails the re-check.
        FK.reset!(); FK.limit_follows_pot[] = true
        FK.bits[] = (FK.bits[] & ~FK.TIA_1mA) | FK.TIA_10mA   # the amplifier reports the 10 mA range; its words are unchanged
        l = cpr(; tia_range=1e-2)   # the reference was recorded on 1 mA; the config now states 10 mA
        initialize(l); setoutputpower!(l, 10.0)
        @test_throws r"calibration reference" light_on(l)
        @test !enabled() && !l.pd.scale_checked
        # L7: a range change the words follow passes.
        FK.reset!(); FK.limit_follows_pot[] = true
        FK.bits[] = (FK.bits[] & ~FK.TIA_1mA) | FK.TIA_10mA
        FK.pd_scale[] = 0.1   # ten times the range, a tenth of the words: the photocurrent in amps is the reference's
        l = cp(; tia_range=1e-2, ref_current_mA=90.0, ref_photocurrent_A=ref90A)
        initialize(l); setoutputpower!(l, 10.0)
        light_on(l)
        @test enabled() && l.pd.scale_checked && !l.pd.scale_refused
        setoutputpower!(l, 10.0)
        # L1: the re-check confirms open loop before it enables.
        l = readyr(); FK.open_loop_ignored[] = true
        @test_throws r"still reports closed loop" light_on(l)
        @test "LD_EnableOutput" ∉ FK.calls && !l.properties.is_on && !l.pd.scale_checked && !enabled()
        # L2: every initialize starts from a cleared clamp and re-check state, failed or not.
        l = readyr(); light_on(l)
        @test l.pd.scale_checked
        FK.fail!("LD_Open")
        @test_throws Exception initialize(l)
        @test !l.pd.scale_checked && !l.pd.scale_refused && isnan(l.pd.max_current_clamp)
        # L10: a mismatch latches until `initialize`, and the diode is not lit again to re-check it.
        l = readyr(); FK.pd_scale[] = 0.2
        @test_throws r"calibration reference" light_on(l)
        @test l.pd.scale_refused
        empty!(FK.calls)
        @test_throws r"not lit again" light_on(l)
        @test "LD_EnableOutput" ∉ FK.calls && "LD_SetOpenLoopMode" ∉ FK.calls
        FK.pd_scale[] = 1.0; initialize(l); light_on(l)
        @test l.pd.scale_checked && !l.pd.scale_refused
        # M5: a refusal from set_open_loop! inside the re-check latches too.
        l = readyr(); FK.open_loop_ignored[] = true
        @test_throws r"still reports closed loop" light_on(l)
        @test l.pd.scale_refused
        empty!(FK.calls)
        @test_throws r"not lit again" light_on(l)
        @test "LD_SetOpenLoopMode" ∉ FK.calls && "LD_EnableOutput" ∉ FK.calls
        # B1: a failed zero sets a flag; the next power-mode light_on warns once; a good zero or initialize clears it.
        l = readyr(); light_on(l)
        @test !l.pd.zero_failed
        FK.fail!("LD_SetLaserSetPoint")
        @test_logs (:error, r"zeroing the setpoint") match_mode = :any light_off(l)
        @test l.pd.zero_failed
        FK.status["LD_SetLaserSetPoint"] = 0
        @test_logs (:warn, r"stored setpoint may be stale") match_mode = :any light_on(l)
        light_off(l)
        @test !l.pd.zero_failed
        @test_logs light_on(l)
        FK.fail!("LD_SetLaserSetPoint"); light_off(l); FK.status["LD_SetLaserSetPoint"] = 0
        @test l.pd.zero_failed
        # X2: a zero sent with the output off is ignored by the controller, so it leaves the flag set.
        light_off(l)
        @test l.pd.zero_failed
        @test_logs (:error, r"test failed; output disabled") TCube.disable_after_failure(l, "test")
        @test l.pd.zero_failed
        initialize(l)
        @test !l.pd.zero_failed
        # B2: setoutputpower! with the output on and the scale unchecked or refused warns; checked, or output off, stays quiet.
        l = readyr(); light_on(l)
        @test_logs setoutputpower!(l, 10.0)
        l.pd.scale_checked = false   # a front-panel switch-on never ran the re-check
        @test_logs (:warn, r"photodiode scale is unchecked.*call light_on") match_mode = :any setoutputpower!(l, 10.0)
        l.pd.scale_checked = true; l.pd.scale_refused = true
        # N5: light_on refuses until initialize, so the advice is to re-initialize, not to call light_on.
        @test_logs (:warn, r"photodiode scale is unchecked.*re-initialize after fixing the setup or recalibrating") match_mode = :any setoutputpower!(l, 10.0)
        l = readyr()
        @test_logs setoutputpower!(l, 12.0)
        # B3: the latched refusal first tries a switch-off when the output may be lit, and still throws.
        # N1: the refusal claims no switch-off; the log says whether one was made and whether it worked.
        l = readyr(); FK.pd_scale[] = 0.5
        @test_throws r"calibration reference" light_on(l)
        empty!(FK.calls)
        refusal = try light_on(l); nothing catch e; e end
        @test occursin("not lit again", refusal.msg) && !occursin("switch-off", refusal.msg) && !occursin("still be lit", refusal.msg)
        @test "LD_DisableOutput" ∉ FK.calls   # output off: no switch-off attempt
        l.properties.is_on = true
        empty!(FK.calls)
        @test_logs (:error, r"output disabled") match_mode = :any @test_throws r"not lit again" light_on(l)
        @test "LD_DisableOutput" ∈ FK.calls && !l.properties.is_on
        l.properties.is_on = true; FK.fail!("LD_DisableOutput")
        @test_logs (:error, r"may still be ON") match_mode = :any @test_throws r"not lit again" light_on(l)
        @test l.properties.is_on
        FK.status["LD_DisableOutput"] = 0
        FK.pd_scale[] = 1.0
        # M2: open-loop initialize confirms open loop.
        FK.reset!(); FK.bits[] |= FK.CLOSED; FK.open_loop_ignored[] = true
        l = cc()
        @test_throws r"still reports closed loop" initialize(l)
        @test "LD_EnableOutput" ∉ FK.calls && "LD_SetOpenLoopMode" ∈ FK.calls
        @test last(FK.calls, 2) == ["LD_StopPolling", "LD_Close"]
        # L3: `light_on` checks the photodiode range against the fresh status word.
        l = ready_cp(); setoutputpower!(l, 10.0)
        FK.bits[] = (FK.bits[] & ~FK.TIA_1mA) | FK.TIA_10mA; empty!(FK.calls)
        @test_throws r"photodiode range" light_on(l)
        @test "LD_EnableOutput" ∉ FK.calls
        # M1: DIP relabel while lit: the refusal zeroes and disables the output.
        l = ready_cp(); setoutputpower!(l, 10.0); light_on(l); setoutputpower!(l, 10.0)
        @test enabled() && l.properties.is_on
        FK.bits[] = (FK.bits[] & ~FK.TIA_1mA) | FK.TIA_10mA; empty!(FK.calls); empty!(FK.setpoints)
        @test_throws r"photodiode range" setoutputpower!(l, 10.0)
        @test !enabled() && !l.properties.is_on
        iD = findlast(==("LD_DisableOutput"), FK.calls)
        @test iD !== nothing && findlast(==("LD_SetLaserSetPoint"), FK.calls[1:iD]) !== nothing && last(FK.setpoints) == 0
        # L6: `setoutputpower!` decides on fresh reads: the polled word is healthy, the fresh one says over range.
        l = ready_cp(); setoutputpower!(l, 10.0)
        @test_logs (:warn, r"no calibration reference") match_mode = :any light_on(l)
        FK.poll!(); FK.stale_bits[] = FK.bits[]; FK.setbits!(FK.TIA_OVER)
        @test_throws r"OVER range" setoutputpower!(l, 20.0)
        # L4: at code 0 `check_lock` still tests the current limit.
        l = ready_cp(; properties=LightSourceProperties("mW", 0.0, false, 0.0, 70.0)); setoutputpower!(l, 10.0)
        @test_logs (:warn, r"no calibration reference") match_mode = :any light_on(l)
        setoutputpower!(l, 0.0)
        setoutputpower!(l, 10.0)
        FK.force_limit_bit[] = true
        @test_throws r"0x400" setoutputpower!(l, 0.0)
        # L5: a high-side trip makes no status request after its last photocurrent read.
        l = readyr(); light_on(l)
        FK.photocurrent_raw[] = 30000; empty!(FK.calls)
        @test_throws r"loop lock" setoutputpower!(l, 20.0)
        @test "LD_RequestStatusBits" ∉ FK.calls[findlast(==("LD_GetPhotoCurrentReading"), FK.calls):end]
        FK.reset!()
    end

    @testset "setoutputpower! (fake SDK)" begin
        # Refused before initialize: the clamp is not programmed, and it is
        # the only real protection in closed loop.
        guard = ["LD_RequestStatusBits", "LD_RequestStatusBits", "LD_GetStatusBits",
                 "LD_RequestLaserDiodeMaxCurrentLimit", "LD_RequestLaserDiodeMaxCurrentLimit", "LD_GetLaserDiodeMaxCurrentLimit"]
        lock_tail = ["LD_RequestReadings", "LD_RequestReadings", "LD_GetPhotoCurrentReading", "LD_RequestStatusBits", "LD_RequestStatusBits", "LD_GetStatusBits"]  # check_lock's own reads
        FakeKinesis.reset!()
        laser = cp()
        @test_throws "clamp" setoutputpower!(laser, 10.0)
        @test_throws "clamp" light_on(laser)
        @test "LD_EnableOutput" ∉ FakeKinesis.calls && "LD_SetLaserSetPoint" ∉ FakeKinesis.calls # only the may-be-on status read

        initialize(laser)
        # Out of the declared [1, 70] mW is refused before anything is sent.
        empty!(FakeKinesis.calls); empty!(FakeKinesis.setpoints)
        @test_throws ArgumentError setoutputpower!(laser, 80.0)
        @test_throws ArgumentError setoutputpower!(laser, 0.5)
        @test_throws ArgumentError setoutputpower!(laser, NaN)
        # (`require_clamp`'s fresh reads come first; nothing is sent.)
        @test all(c -> c in guard, FakeKinesis.calls)
        @test isempty(FakeKinesis.setpoints)
        @test isnan(laser.pd.output_power_requested)

        # 50 mW -> 50/1000/TEST_WA_CALIBRATION A of photocurrent -> a word of 1 mA full scale.
        # With the output off it is recorded only; light_on sends it after enabling.
        empty!(FakeKinesis.calls)
        setoutputpower!(laser, 50.0)
        i_pd = 50.0 / 1000 / TEST_WA_CALIBRATION
        # ... after the two fresh reads `require_clamp` makes before emitting.
        @test FakeKinesis.calls == [guard...]
        @test isempty(FakeKinesis.setpoints)
        @test laser.pd.output_power_requested == 50.0
        empty!(FakeKinesis.calls)
        light_on(laser)
        # The ramp is off by default (jumps were reliable on hardware when last
        # tested): enable, read the held setpoint, one write, confirmed.
        @test isinf(laser.pd.ramp_step_mW)
        @test FakeKinesis.calls == [guard..., "LD_EnableOutput", "LD_SetLaserSetPoint", "LD_GetLaserSetPoint",
                                    lock_tail...] # then check_lock's own reads
        code = FakeKinesis.setpoints[end]
        @test code == UInt16(floor(i_pd / 1e-3 * 32767))
        @test FakeKinesis.setpoint_held[] == code
        # With the ramp enabled (the safeguard verified on hardware), the same
        # 0 -> 50 mW is walked in ~3 mW steps: ~16 intermediate sends, then
        # the final one, confirmed. It starts from 0, not from a read-back.
        light_off(laser)
        laser.pd.ramp_step_mW = 3.0
        try
            empty!(FakeKinesis.calls); empty!(FakeKinesis.setpoints)
            light_on(laser)
            g, t = length(guard), length(lock_tail)
            @test FakeKinesis.calls[1:g+1] == [guard..., "LD_EnableOutput"]
            @test FakeKinesis.calls[end-t+1:end] == lock_tail
            @test FakeKinesis.calls[end-t] == "LD_GetLaserSetPoint"
            @test all(==("LD_SetLaserSetPoint"), FakeKinesis.calls[g+2:end-t-1])
            @test FakeKinesis.setpoints[end] == code
            step = round(Int, 3.0 / 1000 / TEST_WA_CALIBRATION / 1e-3 * 32767)
            @test 15 <= length(FakeKinesis.setpoints) <= 18
            @test issorted(FakeKinesis.setpoints)
            @test all(d -> 0 < d <= step, diff(Int.(FakeKinesis.setpoints)))
        finally
            laser.pd.ramp_step_mW = Inf
        end
        # With the output on, a new power is sent and confirmed at once (after
        # checking the photodiode is not reading 0x8000, over range).
        empty!(FakeKinesis.calls)
        setoutputpower!(laser, 50.0)
        @test FakeKinesis.calls == [guard..., "LD_RequestReadings", "LD_RequestReadings", "LD_GetPhotoCurrentReading", "LD_SetLaserSetPoint", "LD_GetLaserSetPoint",
                                    lock_tail...]
        # Downward steps are sent directly, no ramp.
        empty!(FakeKinesis.calls); empty!(FakeKinesis.setpoints)
        setoutputpower!(laser, 10.0)
        @test length(FakeKinesis.setpoints) == 1
        setoutputpower!(laser, 50.0)
        # 0x8000 is the controller's over-range reading: refuse, and report it.
        FakeKinesis.photocurrent_raw[] = -32768
        @test_throws "OVER" setoutputpower!(laser, 20.0)
        @test measured_photocurrent(laser) == Inf
        @test loop_status(laser).tia_over
        FakeKinesis.photocurrent_raw[] = nothing
        light_off(laser)
        # The DECODED setpoint: never above the request, within one code of it.
        @test laser.pd.photocurrent_requested == Float64(code) / 32767 * 1e-3
        @test laser.pd.photocurrent_requested <= i_pd
        @test i_pd - laser.pd.photocurrent_requested < 1e-3 / 32767
        @test isnan(laser.drive_current) # the loop owns the current

        # The helper's guarantee holds across the range.
        for p in range(1.0, 70.0; length=200)
            c = TCube.photocurrent_code(laser, p / 1000 / TEST_WA_CALIBRATION)
            @test TCube.photocurrent_from_code(laser, c, 1e-3) <= p / 1000 / TEST_WA_CALIBRATION
        end
        @test_throws "DIP" TCube.photocurrent_code(laser, 2e-3)

        # The status word can refuse: over range always ...
        FakeKinesis.setbits!(FakeKinesis.TIA_OVER)
        @test_throws "OVER" setoutputpower!(laser, 20.0)
        FakeKinesis.setbits!(FakeKinesis.TIA_OVER; on=false)
        # ... under range only while the output is on.
        FakeKinesis.setbits!(FakeKinesis.TIA_UNDER)
        setoutputpower!(laser, 20.0)
        @test laser.pd.output_power_requested == 20.0
        light_on(laser)
        # UNDER range (small signal for the range) warns but is not a refusal:
        # a controller regulated correctly with it set at 1 mW.
        @test_logs (:warn,) match_mode = :any setoutputpower!(laser, 30.0)
        @test laser.pd.output_power_requested == 30.0
        FakeKinesis.setbits!(FakeKinesis.TIA_UNDER; on=false)
        # ... and a controller that left closed loop behind the driver's back.
        FakeKinesis.setbits!(FakeKinesis.CLOSED; on=false)
        @test_throws "closed loop" setoutputpower!(laser, 30.0)
        @test !laser.properties.is_on && !FakeKinesis.enabled() # M1: the refusal turned the lit output off
        FakeKinesis.setbits!(FakeKinesis.CLOSED)
        light_on(laser)                                          # lit again for the readback test below
        # A setpoint the controller does not confirm is not recorded.
        FakeKinesis.setpoint_readback[] = UInt16(3)
        @test_throws ErrorException setoutputpower!(laser, 30.0)
        @test laser.pd.output_power_requested == 30.0 # the last confirmed request
    end

    @testset "light_on / light_off around the setpoint (fake SDK)" begin
        # The TLD001 ignores setpoints while its output is off. So
        # light_on must send the recorded request right AFTER enabling, and
        # light_off must zero the setpoint BEFORE disabling.
        FakeKinesis.reset!()
        FakeKinesis.setpoint_held[] = FakeKinesis.STALE_SETPOINT # a controller left near full scale
        laser = cc()
        initialize(laser)
        empty!(FakeKinesis.setpoints) # initialize zeroed the output it found
        # Nothing requested yet: light_on replaces the stale word with 0.
        light_on(laser)
        @test FakeKinesis.setpoints == [UInt16(0)]
        @test laser.properties.is_on
        setcurrent!(laser, 80.0)
        empty!(FakeKinesis.calls); empty!(FakeKinesis.setpoints)
        light_off(laser)
        # One write of 0, no status read and no read-back wait, then the disable.
        @test FakeKinesis.calls == ["LD_SetLaserSetPoint", "LD_DisableOutput"]
        @test FakeKinesis.setpoints == [UInt16(0)]
        @test FakeKinesis.setpoint_held[] == 0
        @test laser.drive_current == 80.0 # the request survives the off
        # ... and light_on returns to it.
        light_on(laser)
        @test FakeKinesis.setpoint_held[] == TCube.setpoint_code(laser, 80.0)
        light_off(laser)

        # If light_on cannot confirm the setpoint, the output goes back off.
        FakeKinesis.setpoint_readback[] = UInt16(3)
        @test_throws ErrorException light_on(laser)
        @test FakeKinesis.bits[] & FakeKinesis.ENABLED == 0
        @test laser.properties.is_on == false
        FakeKinesis.setpoint_readback[] = nothing

        # A zero that fails never prevents light_off's disable.
        light_on(laser)
        FakeKinesis.fail!("LD_SetLaserSetPoint")
        @test_logs (:error, r"zeroing the setpoint") match_mode = :any light_off(laser)
        @test FakeKinesis.bits[] & FakeKinesis.ENABLED == 0
        @test laser.properties.is_on == false
        FakeKinesis.setpoint_readback[] = nothing

        # ... and if the disable fails too, the output may still be on, so
        # is_on stays true and the error says so.
        FakeKinesis.reset!()
        pl = cp()
        initialize(pl)
        setoutputpower!(pl, 20.0)
        FakeKinesis.setpoint_readback[] = UInt16(3)
        FakeKinesis.fail!("LD_DisableOutput")
        @test_logs (:error, r"may still be ON") match_mode = :any @test_throws ErrorException light_on(pl)
        @test pl.properties.is_on == true
        FakeKinesis.reset!()
    end

    @testset "cleanup after a failure while the output may be lit (fake SDK)" begin
        FK = FakeKinesis
        enabled() = FK.bits[] & FK.ENABLED != 0
        ready_cc() = (FK.reset!(); l = cc(); initialize(l); setcurrent!(l, 10.0); l)
        ready_cp() = (FK.reset!(); FK.limit_follows_pot[] = true; l = cp(); initialize(l);
                      setoutputpower!(l, 10.0); light_on(l); l)
        # light_on: the setpoint after the enable is not confirmed. It is zeroed before the disable.
        laser = ready_cc()
        FK.setpoint_readback[] = UInt16(3)
        @test_logs (:error, r"output disabled") match_mode = :any @test_throws ErrorException light_on(laser)
        last_off = findlast(==("LD_DisableOutput"), FK.calls)
        @test FK.calls[last_off-1] == "LD_SetLaserSetPoint"
        @test FK.setpoints[end] == 0 && FK.setpoints[end-1] != 0
        @test laser.properties.is_on == false && !enabled()
        FK.reset!()
        # setoutputpower! with the output on and the setpoint not confirmed.
        laser = ready_cp()
        FK.setpoint_readback[] = UInt16(3)
        @test_throws ErrorException setoutputpower!(laser, 20.0)
        @test !FK.output_on[] && !enabled()
        last_off = findlast(==("LD_DisableOutput"), FK.calls)
        @test FK.calls[last_off-1] == "LD_SetLaserSetPoint" && FK.setpoints[end] == 0
        @test laser.properties.is_on == false
        @test laser.pd.output_power_requested == 10.0
        FK.reset!()
        # ... and when the disable fails too, the output may still be on.
        laser = ready_cp()
        FK.setpoint_readback[] = UInt16(3)
        FK.fail!("LD_DisableOutput")
        @test_logs (:error, r"may still be ON") match_mode = :any @test_throws ErrorException setoutputpower!(laser, 20.0)
        @test laser.properties.is_on == true
        @test laser.pd.output_power_requested == 10.0
        FK.reset!()
        # initialize: a disable that fails throws, records the output as possibly on, and closes.
        laser = cc()
        FK.fail!("LD_DisableOutput")
        @test_logs (:error, r"may still be ON") match_mode = :any @test_throws ErrorException initialize(laser)
        @test laser.properties.is_on == true
        @test FK.calls[end] == "LD_Close"
        FK.reset!()
    end

    @testset "an initialize that fails before its switch-off still switches off a controller found emitting" begin
        FK = FakeKinesis
        for make in (cc, cp), disable_fails in (false, true)
            FK.reset!(; stored = 15000)
            FK.setbits!(FK.ENABLED)                    # another program left the output on
            FK.polling_ok[] = false
            disable_fails && FK.fail!("LD_DisableOutput")
            laser = make()
            @test_logs (:error, disable_fails ? r"may still be ON" : r"initialize failed; output disabled") match_mode = :any (
                @test_throws r"LD_StartPolling" initialize(laser))
            @test "LD_DisableOutput" in FK.calls && FK.calls[end] == "LD_Close"
            @test FK.enabled() == disable_fails == laser.properties.is_on == export_state(laser)[1]["is_on"]
        end
        FK.reset!()
    end

    @testset "a light_off, initialize or shutdown during a light_on wins: nothing is enabled after it" begin
        FK = FakeKinesis
        off_by(l, how) = how === :light_off ? light_off(l) : how === :shutdown ? shutdown(l) : initialize(l)
        # `f()` runs inside the next call to `op`, as another task's would while light_on waits there
        during(f, op) = FK.hook!(op, get(FK.op_counts, op, 0) + 1, f)
        function ready(make)
            FK.reset!()
            FK.limit_follows_pot[] = true
            FK.strict_handle[] = true                  # a call after `shutdown` closed the handle throws
            l = make()
            initialize(l)
            make === cc ? setcurrent!(l, 100.0) : setoutputpower!(l, 25.0)
            return l
        end
        for make in (cc, cp), how in (:light_off, :shutdown, :initialize)
            # in the checks before the enable
            l = ready(make)
            n = count(==("LD_EnableOutput"), FK.calls)
            during(() -> off_by(l, how), "LD_RequestLaserDiodeMaxCurrentLimit")
            @test_logs min_level = Base.CoreLogging.Error (@test_throws r"superseded" light_on(l))   # and no false alarm
            @test count(==("LD_EnableOutput"), FK.calls) == n && !FK.enabled() && !l.properties.is_on
            # after the enable, while the setpoint is confirmed
            l = ready(make)
            during(() -> off_by(l, how), "LD_GetLaserSetPoint")
            @test_logs min_level = Base.CoreLogging.Error (@test_throws r"superseded" light_on(l))
            @test !FK.enabled() && !l.properties.is_on
            how === :shutdown && initialize(l)
            light_on(l)                                # the next light_on is not held back
            @test FK.enabled() && l.properties.is_on
        end
        # during the first light_on's calibration-reference check, or before it: no verdict, and the next light_on checks again
        ref_mA = 90.0
        ref_A = 145.0 * (ref_mA - 67.6) / 32767 * 1e-3    # the fake's photodiode at the reference current
        cpr() = cp(; ref_current_mA = ref_mA, ref_photocurrent_A = ref_A)
        for op in ("LD_RequestLaserDiodeMaxCurrentLimit", "LD_DisableOutput", "LD_SetOpenLoopMode", "LD_GetLaserSetPoint", "LD_RequestReadings")
            l = ready(cpr)
            n = count(==("LD_SetOpenLoopMode"), FK.calls)
            during(() -> light_off(l), op)
            @test_throws r"superseded" light_on(l)
            op == "LD_DisableOutput" && @test count(==("LD_SetOpenLoopMode"), FK.calls) == n && !l.pd.left_in_open_loop
            @test !FK.enabled() && !l.properties.is_on && !l.pd.scale_checked && !l.pd.scale_refused
            light_on(l)
            @test FK.enabled() && l.properties.is_on && l.pd.scale_checked
        end
        # a shutdown there: the check ends without a command that fails on the closed handle and is reported as "may be on"
        l = ready(cpr)
        during(() -> shutdown(l), "LD_GetLaserSetPoint")
        @test_logs min_level = Base.CoreLogging.Error (@test_throws r"superseded" light_on(l))
        @test !FK.enabled() && !l.properties.is_on && !l.pd.scale_refused
        # a ramp stops: no step after the switch-off
        l = ready(() -> cp(; ramp_step_mW = 3.0))
        FK.hook!("LD_SetLaserSetPoint", FK.op_counts["LD_SetLaserSetPoint"] + 2, () -> light_off(l))
        @test_throws r"superseded" light_on(l)
        @test FK.setpoints[end] == 0 && !FK.enabled() && !l.properties.is_on
        # on, off, on: the third call fails in its checks, and does not let the first one enable
        l = ready(cc)
        n = count(==("LD_EnableOutput"), FK.calls)
        during("LD_RequestLaserDiodeMaxCurrentLimit") do
            light_off(l)
            FK.fail!("LD_RequestLaserDiodeMaxCurrentLimit")
            @test_throws r"LD_RequestLaserDiodeMaxCurrentLimit failed" light_on(l)
            delete!(FK.status, "LD_RequestLaserDiodeMaxCurrentLimit")
        end
        @test_throws r"superseded" light_on(l)
        @test count(==("LD_EnableOutput"), FK.calls) == n && !FK.enabled() && !l.properties.is_on
        # a refusal that reads whether the output is on, and a shutdown in that reading: no command after it, no false alarm
        l = ready(cc)
        FK.limit_follows_pot[] = false
        FK.diode_limit_raw[] = 32767                   # above max_current: light_on refuses
        during(() -> shutdown(l), "LD_RequestStatusBits")
        @test_logs min_level = Base.CoreLogging.Error (@test_throws r"superseded" light_on(l))
        @test !l.properties.is_on && FK.calls[end] == "LD_Close"
        # a light_off from another task while the enable command is on its way waits for it, and then switches off
        l = ready(cc)
        off = Ref{Task}()
        during("LD_EnableOutput") do
            off[] = @async light_off(l)
            sleep(0.05)                                # it has run up to its disable
        end
        @test_throws r"superseded" light_on(l)
        wait(off[])
        @test !FK.enabled() && !l.properties.is_on
        FK.reset!()

        # an enable that does not return: light_off waits a limited time, sends its disable and says that the light may be on, so
        # `lights_off` reaches the next light. The enable that goes through after all does not leave the laser on.
        limit = TCube.ENABLE_WAIT_S[]
        @test limit == 0.5
        TCube.ENABLE_WAIT_S[] = 0.05
        try
            for make in (cc, cp), how in (:lights_off, :shutdown, :initialize)
                l = ready(make)
                lamp = SimLight()
                light_on(lamp)
                go = Base.Event()
                during(() -> wait(go), "LD_EnableOutput")
                on = @async try light_on(l) catch e; e end
                @test timedwait(() -> l.properties.is_on, 5.0; pollint = 0.001) === :ok      # the enable is sent
                n = count(==("LD_DisableOutput"), FK.calls)
                sw = @async try how === :lights_off ? lights_off(l, lamp) : off_by(l, how) catch e; e end
                in_time = timedwait(() -> istaskdone(sw), 5.0; pollint = 0.001)
                @test in_time === :ok
                in_time === :ok || notify(go)
                @test occursin("has not returned", sprint(showerror, fetch(sw)))
                @test count(==("LD_DisableOutput"), FK.calls) == n + 1 && l.properties.is_on   # sent; possibly on
                how === :lights_off && @test !lamp.properties.is_on
                @test FK.opened[]                      # for the disable that follows the enable
                notify(go)
                @test occursin("superseded", sprint(showerror, fetch(on)))
                @test !FK.enabled() && !l.properties.is_on && !l.disable_pending
                if how === :shutdown
                    shutdown(l)
                    @test !FK.opened[]
                end
                how === :lights_off || initialize(l)
                light_on(l)                            # and the next light_on works
                @test FK.enabled() && l.properties.is_on
            end
            # a call that really holds its thread, as a call of the library does. Here it is Julia's first one, which serves
            # the timers: the limit does not count on them. Needs a second thread, as Julia has by default since 1.12.
            if Threads.threadpool() !== :default || Threads.nthreads(:default) >= 2
                @static if VERSION < v"1.12"
                    hold(s) = Libc.systemsleep(s)
                elseif Sys.iswindows()
                    hold(s) = @ccall gc_safe = true Sleep(round(UInt32, 1e3 * s)::UInt32)::Cvoid
                else
                    hold(s) = @ccall gc_safe = true usleep(round(Cuint, 1e6 * s)::Cuint)::Cint
                end
                l = ready(cc)
                back = Ref(Inf)
                t0 = time()
                during("LD_EnableOutput") do
                    t0 = time()
                    off[] = Threads.@spawn :default (r = try light_off(l) catch e; e end; back[] = time() - t0; r)
                    hold(1.5)
                end
                @test_throws r"superseded" light_on(l)
                @test occursin("has not returned", sprint(showerror, fetch(off[]))) && back[] < 1.0
                @test !FK.enabled() && !l.properties.is_on
            end
        finally
            TCube.ENABLE_WAIT_S[] = limit
        end

        # a light_off whose first command is still on its way when the re-check notices it: the controller is left in open loop,
        # and the next light_on, or power setting, puts closed loop back
        for op in ("LD_SetOpenLoopMode", "LD_GetLaserSetPoint", "LD_RequestReadings"), next in (light_on, l -> setoutputpower!(l, 20.0))
            l = ready(cpr)
            go = Base.Event()
            off = Ref{Task}()
            during(op) do
                FK.hook!("LD_SetLaserSetPoint", get(FK.op_counts, "LD_SetLaserSetPoint", 0) + 1, () -> wait(go))
                off[] = @async light_off(l)
                yield()                                # it is in its setpoint 0
            end
            @test_throws r"superseded" light_on(l)
            notify(go)
            wait(off[])
            @test !FK.enabled() && !l.properties.is_on && !l.pd.scale_refused
            next(l)
            @test FK.bits[] & FK.CLOSED != 0 && !l.pd.left_in_open_loop
            light_on(l)
            @test FK.enabled() && l.properties.is_on && l.pd.scale_checked
        end
        # open loop that this driver did not leave is refused, as before: also after a re-check that was ended once, by a
        # light_off or by an initialize
        for how in (:light_off, :initialize)
            l = ready(cpr)
            during(() -> off_by(l, how), "LD_RequestReadings")
            @test_throws r"superseded" light_on(l)
            light_on(l)
            FK.setbits!(FK.CLOSED; on = false)
            @test_throws r"not in closed loop" setoutputpower!(l, 20.0)
        end

        # shutdown is final: a light_on that comes while it closes the connection is refused, until the next initialize
        for make in (cc, cp), op in ("LD_StopPolling", "LD_Close")
            l = ready(make)
            seen = Ref{Any}(nothing)
            during(() -> (seen[] = try light_on(l) catch e; e end), op)
            shutdown(l)
            @test occursin("a shutdown has begun", sprint(showerror, seen[]))
            @test !FK.enabled() && !l.properties.is_on
            initialize(l)
            light_on(l)
            @test FK.enabled() && l.properties.is_on
        end
        # the same while an initialize that failed closes it
        l = ready(cc)
        seen = Ref{Any}(nothing)
        FK.polling_ok[] = false
        during(() -> (seen[] = try light_on(l) catch e; e end), "LD_Close")
        @test_throws r"LD_StartPolling" initialize(l)
        @test occursin("the connection is closed", sprint(showerror, seen[])) && !FK.enabled() && !l.properties.is_on
        # a shutdown that comes before an initialize has opened the controller does not hold back what that initialize opens
        l = ready(cc)
        during(() -> shutdown(l), "TLI_BuildDeviceList")
        initialize(l)
        light_on(l)
        @test FK.enabled() && l.properties.is_on
        FK.reset!()
    end

    @testset "open loop never newly fails and never raises the pot (fake SDK)" begin
        FK = FakeKinesis
        # A ceiling no position reaches (the fake's limit is 160 mA at every position): the
        # search walks the pot down, fails, and warns; the pot is only ever lowered.
        FK.reset!()
        laser = cc(; max_current=15.0)
        @test_logs (:warn, r"lowering the potentiometer.*software only") match_mode = :any initialize(laser)
        @test FK.digpot[] == TCube.DIGPOT_MIN_POS && all(<=(204), FK.digpot_sets)
        @test laser.controller_max_current > 15.0
        # The search's first read differs from initialize's: it reads a limit under the ceiling
        # and would raise the pot to 215 if raising were allowed; it may not.
        FK.reset!()
        laser = cc(; max_current=100.0)
        append!(FK.limit_raw_queue, [23830, 23830, floor(Int, 90 / 220 * 32767), floor(Int, 90 / 220 * 32767)])  # each read is two requests and answers the first: every value twice
        initialize(laser)
        @test all(<=(204), FK.digpot_sets) && FK.digpot[] == 204
        @test isempty(FK.limit_raw_queue)
        # Even the lowest position reads above the ceiling (220 mA at every position): the
        # search walks the pot down and fails; initialize warns and goes on, the pot lowered.
        FK.reset!()
        FK.diode_limit_raw[] = 32767
        laser = cc(; max_current=100.0)
        @test_logs (:warn, r"lowering the potentiometer.*software only") match_mode = :any initialize(laser)
        @test FK.digpot[] == TCube.DIGPOT_MIN_POS && all(<=(204), FK.digpot_sets)
        @test laser.controller_max_current ≈ 220.0 rtol = 1e-3
        @test TCube.effective_max_current(laser) == 100.0
        @test !laser.properties.is_on && !FK.output_on[]
        @test_throws ArgumentError setcurrent!(laser, 150.0)   # the ceiling holds in software
        # Adjust mode refused: nothing moves, initialize warns and goes on.
        FK.reset!()
        FK.fail!("LD_EnableMaxCurrentAdjust")
        laser = cc(; max_current=100.0)
        @test_logs (:warn, r"lowering the potentiometer.*software only") match_mode = :any initialize(laser)
        @test FK.digpot[] == 204 && isempty(FK.digpot_sets)
        @test TCube.effective_max_current(laser) == 100.0
        # A ceiling the removed 17.25 mA gate refused: on the fake's pot it settles at position 31 (~16.98 mA).
        FK.reset!(); FK.limit_follows_pot[] = true
        l = cc(; max_current=17.0); initialize(l)
        @test l.controller_max_current <= 17.0
        setcurrent!(l, 10.0); light_on(l)
        @test l.properties.is_on
        FK.reset!()
    end

    @testset "Codex C1-C3: light_on's stored limit, failed enable, is_on (fake SDK)" begin
        FK = FakeKinesis
        # C1+C4: a stored current limit above max_current refuses the enable, fresh at every light_on.
        FK.reset!()
        laser = cc(; max_current=100.0)
        initialize(laser)                                    # the fake's limit stays 160 mA: N1 warns
        setcurrent!(laser, 10.0)
        n = count(==("LD_EnableOutput"), FK.calls)
        err = try; light_on(laser); nothing; catch e; e; end
        @test err isa ErrorException && occursin("current limit stored in the controller", err.msg)
        @test count(==("LD_EnableOutput"), FK.calls) == n && !laser.properties.is_on
        FK.diode_limit_raw[] = floor(Int, 90 / 220 * 32767)  # lowered to 90 mA: allowed
        light_on(laser)
        @test laser.properties.is_on
        # C2: an enable that reports failure is rolled back: a zero, then the disable.
        FK.reset!()
        laser = cc(); initialize(laser); setcurrent!(laser, 10.0)
        FK.fail!("LD_EnableOutput")
        @test_logs (:error, r"output disabled") match_mode = :any @test_throws ErrorException light_on(laser)
        e = findfirst(==("LD_EnableOutput"), FK.calls)
        off = findnext(==("LD_DisableOutput"), FK.calls, e)
        @test off !== nothing && FK.calls[off-1] == "LD_SetLaserSetPoint" && FK.setpoints[end] == 0
        @test !laser.properties.is_on
        # C3: on (or unknown) from the moment the enable is sent: an enable that throws while
        # the disable fails too leaves is_on true.
        FK.reset!()
        laser = cc(); initialize(laser); setcurrent!(laser, 10.0)
        FK.throw!("LD_EnableOutput"); FK.fail!("LD_DisableOutput")
        @test_logs (:error, r"may still be ON") match_mode = :any @test_throws Exception light_on(laser)
        @test laser.properties.is_on
        FK.reset!()
    end

    @testset "a stale status bit cannot drop a setcurrent! (fake SDK)" begin
        FK = FakeKinesis
        FK.reset!()
        laser = cc()
        initialize(laser)
        setcurrent!(laser, 10.0)
        light_on(laser)
        # The output is on, but the polled status word does not say so yet.
        FK.stale_bits[] = FK.bits[] & ~FK.ENABLED
        n = length(FK.setpoints)
        setcurrent!(laser, 20.0)                  # sent and confirmed, not dropped
        @test length(FK.setpoints) == n + 1
        @test FK.setpoints[end] == TCube.setpoint_code(laser, 20.0) == FK.setpoint_held[]
        @test laser.drive_current == 20.0
        # The reverse, just after light_off: the output is off, but the polled word still
        # says on. A fresh read decides, so nothing is sent and nothing waits or throws.
        light_off(laser)
        FK.stale_bits[] = FK.bits[] | FK.ENABLED
        n, k = length(FK.setpoints), length(FK.calls)
        setcurrent!(laser, 30.0)
        @test length(FK.setpoints) == n
        @test "LD_RequestStatusBits" in FK.calls[k+1:end]
        @test laser.drive_current == 30.0
        light_on(laser)                           # applied after the enable
        @test FK.setpoint_held[] == TCube.setpoint_code(laser, 30.0)
        FK.reset!()
    end

    @testset "readbacks (fake SDK)" begin
        FakeKinesis.reset!()
        laser = cc(; threshold_current=65.0)
        # The diode current reading is signed: -5957 is -40 mA, not ~440.
        FakeKinesis.current_raw[] = -5957
        @test measured_current(laser) ≈ -40.0 rtol = 1e-3
        FakeKinesis.current_raw[] = -32768
        @test measured_current(laser) == TCube.setpoint_current(laser, -32768)
        FakeKinesis.current_raw[] = 5957
        @test measured_current(laser) == TCube.setpoint_current(laser, 5957)

        # Photocurrent is scaled over the range: in open loop the range the
        # status word reports, which is how a W/A calibration is measured.
        FakeKinesis.photocurrent_raw[] = 16383
        @test measured_photocurrent(laser) ≈ 0.5e-3 rtol = 1e-4
        FakeKinesis.photocurrent_raw[] = 40000
        @test_throws "protocol" measured_photocurrent(laser)
        FakeKinesis.photocurrent_raw[] = 16383

        # loop_status: one snapshot. Output off -> not "below threshold".
        s = loop_status(laser)
        @test s.word == FakeKinesis.bits[]
        @test s.key && s.interlock && s.psu_ok && !s.output_enabled && !s.closed_loop
        @test s.tia_range_A == 1e-3
        @test s.current_mA == TCube.setpoint_current(laser, 5957)
        @test s.below_threshold === false
        # On, commanded, and the current under the declared threshold: not lasing.
        FakeKinesis.setbits!(FakeKinesis.ENABLED)
        laser.drive_current = 40.0
        @test loop_status(laser).below_threshold === true
        # An unknown threshold is reported as unchecked, never as passed.
        @test loop_status(cc()).below_threshold === missing
        FakeKinesis.setbits!(0x00000400)
        @test loop_status(laser).saturated

        # Power mode: scaled over the stated range, and converted at the output.
        FakeKinesis.reset!()
        pl = cp()
        FakeKinesis.photocurrent_raw[] = 7666
        @test measured_photocurrent(pl) == 7666 / 32767 * 1e-3
        @test indicated_output_power(pl) ≈ 7666 / 32767 * 1e-3 * TEST_WA_CALIBRATION * 1000
        @test indicated_output_power(pl) ≈ 50.0 rtol = 1e-3
        @test loop_status(pl).photocurrent_A == measured_photocurrent(pl)
        # Every readback is a cache read: no request, no command.
        @test all(c -> startswith(c, "LD_Get"), FakeKinesis.calls)

        # `tcube_get_current` still issues its own request.
        FakeKinesis.reset!(limit_raw=5957)
        @test TCube.tcube_get_current(cc()) == TCube.setpoint_current(cc(), 5957)
        @test "LD_RequestReadings" in FakeKinesis.calls
    end

    @testset "setlevel! maps onto each mode's declared range (fake SDK)" begin
        FakeKinesis.reset!(limit_raw=22341) # 149.99 mA: under the 150 ceiling, so the pot is left alone
        laser = cc(; min_current=70.0, max_current=150.0)
        initialize(laser)
        setlevel!(laser, 0.0)
        @test laser.drive_current == 70.0 # the floor, which still emits: not off
        setlevel!(laser, 1.0)
        @test laser.drive_current ≈ 150.0 atol = 0.02
        setlevel!(laser, 0.25)
        @test laser.drive_current ≈ 90.0 atol = 0.02
        @test_throws ArgumentError setlevel!(laser, 1.5)
        @test_throws ArgumentError setlevel!(laser, -0.1)

        FakeKinesis.reset!()
        pl = cp()
        initialize(pl)
        setlevel!(pl, 0.0)
        @test pl.pd.output_power_requested == 1.0
        setlevel!(pl, 1.0)
        @test pl.pd.output_power_requested == 70.0
        setlevel!(pl, 0.5)
        @test pl.pd.output_power_requested ≈ 35.5
    end

    @testset "shutdown closes the connection either way (fake SDK)" begin
        FakeKinesis.reset!()
        laser = cc()
        laser.properties.is_on = true
        shutdown(laser)
        # The zero is one write, with no status read and no read-back wait (a
        # setpoint sent with the output off is ignored), then the disable.
        @test FakeKinesis.calls == ["LD_SetLaserSetPoint", "LD_DisableOutput", "LD_StopPolling", "LD_Close"]
        @test laser.properties.is_on == false

        # A failed disable throws -- and the handle is closed anyway,
        # because leaving it open would block the reconnection a caller
        # needs in order to retry that disable.
        FakeKinesis.reset!()
        FakeKinesis.fail!("LD_DisableOutput", 5)
        stuck = cc()
        stuck.properties.is_on = true
        err = try
            shutdown(stuck)
            nothing
        catch e
            e
        end
        @test err isa ErrorException
        @test occursin("LD_DisableOutput", err.msg)
        @test FakeKinesis.calls == ["LD_SetLaserSetPoint", "LD_DisableOutput", "LD_StopPolling", "LD_Close"] # closed regardless
        # The disable failed, so the output is not recorded as off.
        @test stuck.properties.is_on == true

        # With the output on, the setpoint is zeroed BEFORE the disable, so
        # the controller is left holding 0: the next enable, by this driver or
        # any other software, starts dark instead of on a stale word.
        FakeKinesis.reset!()
        pl = cp()
        initialize(pl)
        setoutputpower!(pl, 50.0)
        light_on(pl)
        @test FakeKinesis.setpoint_held[] != 0
        empty!(FakeKinesis.calls)
        shutdown(pl)
        @test FakeKinesis.calls == ["LD_SetLaserSetPoint", "LD_DisableOutput", "LD_StopPolling", "LD_Close"]
        @test FakeKinesis.setpoint_held[] == 0
        @test pl.pd.output_power_requested == 50.0 # the request is kept
    end

    @testset "Setpoint encoding" begin
        # The ceiling has to hold at the wire, not just in the check.
        # Rounding put the 160 mA ceiling at code 23831 = 160.00305 mA on
        # the driver's own scale, so the one request sitting exactly on the
        # enforced limit was the one to exceed it.
        FakeKinesis.reset!()
        laser = cc()
        FakeKinesis.setbits!(FakeKinesis.ENABLED) # output on: setpoints are sent at once
        setcurrent!(laser, 160.0)
        @test FakeKinesis.setpoints == [UInt16(23830)]
        encoded(l, code) = Float64(code) / l.max_setpoint * l.max_setcurrent
        @test encoded(laser, FakeKinesis.setpoints[end]) <= 160.0

        # The guarantee is stated in terms of the driver's own decode, so
        # check that this testset's `encoded` is that same arithmetic.
        @test encoded(laser, 12345) == TCube.setpoint_current(laser, 12345)

        for request in (0.0, 0.5, 1.0, 37.3, 99.9, 159.999, 160.0)
            @test encoded(laser, TCube.setpoint_code(laser, request)) <= request
        end
        @test TCube.setpoint_code(laser, 0.0) == 0x0000

        # Truncation alone did NOT deliver that: the scaling can round a
        # request one ulp below a code boundary up onto the boundary.
        just_under_9 = prevfloat(9.0 / 32767.0 * 220.0) # 0.06042664876247444
        @test floor(just_under_9 / laser.max_setcurrent * laser.max_setpoint) == 9.0
        @test encoded(laser, UInt16(9)) > just_under_9
        @test TCube.setpoint_code(laser, just_under_9) == UInt16(8)

        # Not one special case: sweep the predecessor of every code
        # boundary below the default 160 mA ceiling.
        boundary_neighbours = [prevfloat(Float64(k) / laser.max_setpoint * laser.max_setcurrent) for k in 1:23830]
        @test all(r -> encoded(laser, TCube.setpoint_code(laser, r)) <= r, boundary_neighbours)
        @test all(k -> TCube.setpoint_code(laser, boundary_neighbours[k]) == UInt16(k - 1), 1:23830)
        @test all(k -> TCube.setpoint_code(laser, Float64(k) / laser.max_setpoint * laser.max_setcurrent) == UInt16(k),
            (1, 9, 5957, 23830))

        # The bottom of the range commands nothing, and says so.
        one_code = laser.max_setcurrent / laser.max_setpoint
        @test TCube.setpoint_code(laser, prevfloat(one_code)) == 0x0000
        @test TCube.setpoint_code(laser, 0.001) == 0x0000
        FakeKinesis.reset!()
        FakeKinesis.setbits!(FakeKinesis.ENABLED)
        setcurrent!(laser, 0.001)
        @test FakeKinesis.setpoints == [UInt16(0)] # a ZERO SETPOINT is sent --
        @test laser.properties.is_on == false      # not an "off": is_on is untouched
        @test laser.drive_current == 0.001         # and the field keeps the request
        @test export_state(laser)[1]["drive_current"] == 0.001

        # Conversion parameters are validated before converting.
        FakeKinesis.reset!()
        @test_throws ArgumentError setcurrent!(cc(; max_setcurrent=0.0), 0.0)
        @test_throws ArgumentError setcurrent!(cc(; max_setcurrent=NaN), 80.0)
        @test_throws ArgumentError setcurrent!(cc(; max_setpoint=100000.0), 160.0)
        @test_throws ArgumentError setcurrent!(cc(; min_current=-10.0), -5.0)
        @test isempty(FakeKinesis.setpoints) # none of them reached the SDK

        offender(l, c) = try
            setcurrent!(l, c)
            ""
        catch e
            e.msg
        end
        @test occursin("max_setcurrent", offender(cc(; max_setcurrent=NaN), 80.0))
        outside = cc()
        outside.max_setpoint = 100000.0                # the field can still be written
        @test occursin("max_setpoint", offender(outside, 160.0))
        @test occursin("non-negative", offender(cc(; min_current=-10.0), -5.0))
    end

    @testset "a wrong full-scale word cannot double the power or the clamp" begin
        # With 65534 for 32767 the word of every power was twice what the controller takes for it, and the current limit read
        # half of what it was, so `initialize` set the clamp at up to twice max_current. The driver's own read-backs agreed.
        for make in (cc, cp), bad in (65534.0, 32768.0, 0.0, -1.0, NaN, Inf)
            @test_throws r"max_setpoint" make(; max_setpoint = bad)
        end
        FK = FakeKinesis
        FK.reset!()
        FK.limit_follows_pot[] = true
        # The word of a power does not depend on the current scale.
        laser, other = cp(), cp(; max_setpoint = 16000.0)
        @test TCube.photocurrent_code(laser, 0.25e-3) == TCube.photocurrent_code(other, 0.25e-3) == floor(0.25 * 32767)
        @test TCube.photocurrent_code(other, 0.75e-3) == floor(0.75 * 32767)   # above `other`'s own full-scale word
        @test TCube.photocurrent_from_code(other, 32767, 1e-3) == 1e-3
        # nor does the step of a ramp: in 3 mW steps, 10 mW are four writes
        ramped = map((32767.0, 16000.0)) do full
            FK.reset!()
            FK.limit_follows_pot[] = true
            l = cp(; ramp_step_mW = 3.0)
            initialize(l)
            light_on(l)
            l.max_setpoint = full
            empty!(FK.setpoints)
            TCube.send_setpoint_ramped(l, TCube.photocurrent_code(l, 10.0 / 1000 / TEST_WA_CALIBRATION), 0)
            copy(FK.setpoints)
        end
        @test ramped[1] == ramped[2] && length(ramped[1]) == 4
        FK.reset!()
        FK.limit_follows_pot[] = true
        initialize(laser)
        setoutputpower!(laser, 25.0)
        light_on(laser)
        @test FK.setpoints[end] == floor(25.0 / 1000 / TEST_WA_CALIBRATION / 1e-3 * 32767)
        @test FK.limit_mA_live() <= laser.max_current   # what the controller limits to, not what the driver reads
        FK.reset!()
    end

    @testset "tcube_refresh explains itself instead of firing" begin
        FakeKinesis.reset!()
        laser = cc()
        err = try
            tcube_refresh(laser)
            nothing
        catch e
            e
        end
        @test err isa ErrorException
        @test occursin("90 mA", err.msg)       # says what it used to do ...
        @test occursin("setcurrent!", err.msg) # ... and what to call instead
        @test isempty(FakeKinesis.calls)       # and reaches no hardware
        @test :tcube_refresh in names(MicroscopeControl)
    end

    @testset "export_state" begin
        laser = cc(; daq_device="Dev2", ao_channel="Dev2/ao1", threshold_current=65.0)
        attrs, data, children = export_state(laser)
        @test attrs isa Dict{String,Any}
        @test attrs["regulation_mode"] == "ConstantCurrent"
        @test attrs["setpoint_unit"] == "mA"
        @test attrs["min_current_mA"] == 0.0
        @test attrs["max_current_mA"] == 160.0
        @test attrs["threshold_current_mA"] == 65.0
        @test isnan(attrs["controller_max_current"])
        @test isnan(attrs["drive_current"]) # nothing commanded yet
        @test attrs["daq_device"] == "Dev2"
        @test attrs["ao_channel"] == "Dev2/ao1"
        # 0.2.4's keys are kept next to the new ones.
        for k in ("min_current", "max_current", "power_unit", "power", "min_power", "max_power")
            @test haskey(attrs, k)
        end
        @test attrs["min_current"] == 0.0 && attrs["max_current"] == 160.0
        @test attrs["power_unit"] == "mW"
        @test attrs["max_power"] == 100.0
        # setcurrent! writes 0.2.4's deprecated figure to properties.power.
        FakeKinesis.reset!()
        lp = cc()
        initialize(lp)
        setcurrent!(lp, 80.0)
        @test lp.properties.power == TCube.legacy_power(lp, 80.0)
        @test export_state(lp)[1]["power"] == lp.properties.power
        @test !haskey(attrs, "wa_calibration_W_per_A") # open loop has no calibration
        @test data === nothing
        @test haskey(children, "daq")
        @test export_state(cc())[1]["daq_device"] == ""
        # The deprecated 2-argument forwarder still works.
        @test export_state(laser, nothing)[1]["serialNo"] == "00000000"

        FakeKinesis.reset!()
        pl = cp(; threshold_current=65.0)
        initialize(pl)
        setoutputpower!(pl, 50.0)
        a = export_state(pl)[1]
        @test a["regulation_mode"] == "ConstantPhotocurrent"
        @test a["setpoint_unit"] == "mW"
        @test a["power_reference"] == "laser output"
        @test a["min_output_power_mW"] == 1.0 && a["max_output_power_mW"] == 70.0
        @test a["wa_calibration_W_per_A"] == TEST_WA_CALIBRATION
        @test a["tia_range_A"] == 1e-3
        @test a["tec_stabilised"] == "unknown" # `missing` is not HDF5-safe
        @test a["max_current_clamp_mA"] == pl.pd.max_current_clamp
        @test a["output_power_requested_mW"] == 50.0
        @test a["photocurrent_requested_A"] == pl.pd.photocurrent_requested
        @test export_state(cp(; tec_stabilised=true))[1]["tec_stabilised"] == "true"
        # And it round-trips through HDF5.
        mktempdir() do dir
            path = joinpath(dir, "cp.h5")
            wait(save_h5(path, export_state(pl)))
            HDF5.h5open(path, "r") do f
                @test HDF5.read_attribute(f["Main"], "regulation_mode") == "ConstantPhotocurrent"
                @test HDF5.read_attribute(f["Main"], "tec_stabilised") == "unknown"
            end
        end
    end
end
