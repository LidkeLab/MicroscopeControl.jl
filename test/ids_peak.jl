# `IDSPeakCamera` against a recording fake of the IDS peak comfortC library (`test/ids_peak_fake.jl`, included from
# `runtests.jl`). The fake is a value the camera holds (`sdk = fake`), so nothing is replaced globally and no test
# loads an IDS library or touches a camera. Every test asserts the fake's `violations` are empty: no call outside the
# library's lifetime, on a closed handle, without the camera's lock, or while generic write access is on.
module IDSPeakTests

using MicroscopeControl, Test
using Main.FakePeakSDK

const IP = MicroscopeControl.HardwareImplementations.IDSPeak
const CI = MicroscopeControl.HardwareInterfaces.CameraInterface

# A fake with one camera (serial TEST-0001) and an `IDSPeakCamera` initialized on it. The fake's clock steps 1 ms a
# reading, so no test depends on the machine's speed, and the fake checks that every call holds the camera's lock.
function opened(; fake = FakePeak(FakeCamera("TEST-0001")), serial = "TEST-0001", kwargs...)
    fake.clock = stepping_clock(1_000_000)
    camera = IDSPeakCamera(; serial, sdk = fake, kwargs...)
    fake.watch_lock = camera.lock
    initialize(camera)
    return camera, fake, fake.cameras[findfirst(c -> c.serial == serial, fake.cameras)]
end

running_invariant(camera) = camera.is_running == (camera.phase === :acquiring)
message(f) = try
    f()
    "no error"
catch e
    sprint(showerror, e)
end
count_calls(fake, name) = count(==(name), call_names(fake))

@testset "IDS peak camera (fake comfortC library)" begin

    @testset "Construction is pure and validates" begin
        fake = FakePeak(FakeCamera("TEST-0001"))
        camera = IDSPeakCamera(serial = "TEST-0001", sdk = fake)
        @test isempty(fake.calls)
        @test camera isa MicroscopeControl.Camera
        @test camera.phase === :closed && !camera.is_running
        @test camera.trigger_mode === IP.INTERNAL
        @test_throws ArgumentError IDSPeakCamera(serial = "X", sdk = fake, pixel_format = "RGB8")
        @test_throws ArgumentError IDSPeakCamera(serial = "X", sdk = fake, trigger_edge = :sideways)
        @test_throws ArgumentError IDSPeakCamera(serial = "X", sdk = fake, features = Dict("TestPattern" => "Off"))
        @test_throws ArgumentError IDSPeakCamera(serial = "X", sdk = fake, features = ["Width" => 100])
        @test occursin("not initialized", message(() -> capture(camera)))
        @test getlastframe(camera) === nothing
        @test shutdown(camera) === nothing
        @test isempty(fake.calls)
    end

    @testset "initialize reads the camera and sends every setting" begin
        camera, fake, fc = opened(exposure_time = 0.002, analog_gain = 2.5, pixel_format = "Mono10")
        @test fc.resets == 1
        @test camera.phase === :idle && running_invariant(camera)
        @test camera.camera_format.x_pixels == 1456 && camera.camera_format.y_pixels == 1088
        @test camera.camera_format.pixelsize == 3.45
        @test (camera.roi.x_start, camera.roi.y_start, camera.roi.width, camera.roi.height) == (1, 1, 1456, 1088)        # the full sensor, not the camera's default region
        @test fc.offset == (0, 0) && fc.size == (1456, 1088)
        @test fc.format == 0x01100003
        @test fc.analog_gain == Float64(Float32(2.5)) && camera.analog_gain_actual == fc.analog_gain
        @test camera.analog_gain == 2.5                        # the request is never overwritten
        @test camera.exposure_time == 0.002 && camera.exposure_time_actual == fc.exposure_us * 1e-6
        @test camera.exposure_time_actual != 0.002             # the camera's own grid
        @test !fc.trigger_enabled
        @test camera.frame_rate_actual ≈ 1e6 / fc.exposure_us  # no request: the fastest
        @test camera.info["model"] == "U3-304xCP-M" && camera.info["product"] == "U3-3040CP-M-GL Rev.2.2"
        @test camera.info["firmware_version"] == "3.90.27889" && camera.info["sdk_version"] == "1.16.0"
        @test occursin("already open", message(() -> initialize(camera)))
        @test IP.temperature(camera) == 38.5
        shutdown(camera)
        @test camera.phase === :closed && camera.handle == C_NULL && fc.handle == C_NULL
        initialize(camera)                                     # a closed camera can be initialized again
        @test camera.phase === :idle && fake.inits == 1
        shutdown(camera)
        @test isempty(violations(fake))
    end

    @testset "Finding the camera" begin
        fake = FakePeak(FakeCamera("TEST-0001"), FakeCamera("TEST-0002"; id = 2))
        @test IP.list_cameras(fake) == [(model = "U3-304xCP-M", serial = "TEST-0001", available = true),
                                        (model = "U3-304xCP-M", serial = "TEST-0002", available = true)]
        camera, _, fc = opened(; fake, serial = "TEST-0002")
        @test fc.id == 2 && fake.cameras[1].handle == C_NULL
        fake.watch_lock = nothing
        @test [c.available for c in IP.list_cameras(fake)] == [true, false]
        text = message(() -> initialize(IDSPeakCamera(serial = "NOPE", sdk = fake)))
        @test occursin("no camera with serial NOPE", text) && occursin("TEST-0001", text) && occursin("TEST-0002", text)
        twin = IDSPeakCamera(serial = "TEST-0002", sdk = fake)
        @test occursin("already open in this process", message(() -> initialize(twin)))
        @test twin.phase === :closed && twin.handle == C_NULL
        fake.cameras[1].held_elsewhere = true
        other = IDSPeakCamera(serial = "TEST-0001", sdk = fake)
        @test occursin("another program has it open", message(() -> initialize(other)))
        @test other.phase === :closed && !("TEST-0001" in IP.open_serials(fake))
        fake.cameras[1].held_elsewhere = false
        initialize(other)
        @test other.phase === :idle
        # the library is initialized once, and exited only when no camera is open
        @test fake.inits == 1
        IP.exit_at_exit(fake)
        @test fake.inits == 1
        shutdown(camera); shutdown(other)
        IP.exit_at_exit(fake)
        @test fake.inits == 0 && fake.exited
        @test isempty(violations(fake))
    end

    @testset "capture: layout, orientation and every pixel format" begin
        camera, fake, fc = opened()
        camera.roi = CameraROI(11, 7, 322, 101)                # non-square, off the origin
        for format in ("Mono8", "Mono10", "Mono12", "Mono10p", "Mono12p")
            camera.pixel_format = format
            frame = capture(camera)
            @test frame isa Matrix{UInt16}
            @test size(frame) == (101, 322)                    # (height, width)
            @test frame == expected_frame(fc, 0; offset = (10, 6), size = (322, 101))
            @test frame[1, 2] == frame[1, 1] + 1               # x runs along the second index
            @test frame[2, 1] == (frame[1, 1] + 37) & (format == "Mono8" ? 0xff : 0xffff)              # y along the first
            @test camera.layout.format == format && camera.layout.width == 322 && camera.layout.height == 101
            @test camera.phase === :idle && running_invariant(camera)
            @test !fc.acquiring && isempty(fc.announced) && isempty(fc.unreleased) && isempty(camera.buffers)
        end
        @test camera.capture_mode === IP.SINGLE_FRAME
        @test fc.offset == (10, 6) && fc.size == (322, 101)
        shutdown(camera)
        @test isempty(violations(fake))
    end

    @testset "The setters check before they send" begin
        camera, fake, fc = opened()
        reset_calls!(fake)
        for roi in (CameraROI(1, 1, 321, 100), CameraROI(2, 1, 322, 100), CameraROI(1, 1, 254, 100),
                    CameraROI(1401, 1, 322, 100), CameraROI(0, 1, 322, 100), CameraROI(1, 1000, 322, 100))
            camera.roi = roi
            @test_throws ArgumentError CI.setroi!(camera)
        end
        @test count_calls(fake, :peak_ROI_Set) == 0
        camera.roi = CameraROI(3, 2, 300, 50)
        @test CI.setroi!(camera) === nothing
        @test fc.offset == (2, 1) && fc.size == (300, 50)
        for exposure in (1e-6, 5.0, NaN, -1.0)
            camera.exposure_time = exposure
            @test_throws ArgumentError CI.setexposuretime!(camera)
        end
        @test count_calls(fake, :peak_ExposureTime_Set) == 0
        camera.exposure_time = 0.05
        CI.setexposuretime!(camera)
        @test camera.exposure_time_actual == fc.exposure_us * 1e-6 && camera.exposure_time == 0.05
        @test camera.frame_rate_actual <= 20.0                 # the camera lowered its rate with the exposure
        camera.analog_gain = 100.0
        @test_throws ArgumentError capture(camera)
        camera.analog_gain = 1.0; camera.digital_gain = 0.5
        @test_throws ArgumentError capture(camera)
        camera.digital_gain = 1.0; camera.frame_rate = 5000.0
        @test_throws ArgumentError capture(camera)
        @test camera.phase === :idle && !fc.acquiring && isempty(fc.announced)
        camera.frame_rate = 10.0
        capture(camera)
        @test fc.frame_rate == 10.0 && camera.frame_rate_actual == 10.0
        shutdown(camera)
        @test isempty(violations(fake))
    end

    @testset "Trigger modes" begin
        camera, fake, fc = opened()
        camera.trigger_mode = IP.EXTERNAL
        reset_calls!(fake)
        @test_throws ArgumentError capture(camera)             # no frame_timeout_s
        @test_throws ArgumentError sequence(camera)
        @test isempty(fake.calls)
        camera.frame_timeout_s = 0.05
        for line in (1, 5)
            camera.trigger_line = line
            @test_throws ArgumentError CI.settriggermode!(camera)
        end
        @test count_calls(fake, :peak_Trigger_Mode_Set) == 0
        camera.trigger_line = 2; camera.trigger_edge = :falling
        CI.settriggermode!(camera)
        @test fc.trigger_enabled && fc.trigger_target == 0x1001 && fc.trigger_channel == 0x8002 && fc.trigger_edge == 2
        @test isnan(camera.frame_rate_actual) || camera.frame_rate_actual > 0
        # no pulse: the deadline, then the camera is idle again
        text = message(() -> capture(camera))
        @test occursin("no frame within 0.05 s", text)
        @test camera.phase === :idle && !fc.acquiring && isempty(fc.announced)
        # pulses: a sequence of three, each frame as the camera numbered it
        camera.sequence_length = 3; camera.frame_timeout_s = 10.0
        camera.roi = CameraROI(1, 1, 256, 4)
        sequence(camera)
        @test camera.is_running && fc.acquiring
        foreach(_ -> expose!(fake), 1:3)
        stack = getdata(camera)
        @test size(stack) == (4, 256, 3)
        @test all(stack[:, :, k] == expected_frame(fc, k - 1) for k in 1:3)
        @test camera.phase === :idle
        # the exposure controlled by the line's level: no exposure time is sent or read
        camera.trigger_mode = IP.EXTERNAL_EXPOSURE
        reset_calls!(fake)
        CI.settriggermode!(camera)
        @test fc.trigger_enabled && fc.trigger_target == 0x2001 && fc.trigger_channel == 0x8002
        @test isnan(camera.exposure_time_actual)
        @test occursin("EXTERNAL_EXPOSURE", message(() -> CI.setexposuretime!(camera)))
        camera.trigger_mode = IP.INTERNAL                      # the field changed, the camera not yet
        @test occursin("not writable now", message(() -> CI.setexposuretime!(camera)))
        camera.trigger_mode = IP.EXTERNAL_EXPOSURE
        sequence(camera)
        foreach(_ -> expose!(fake), 1:3)
        @test size(getdata(camera, 3)) == (4, 256, 3)
        @test count_calls(fake, :peak_ExposureTime_Set) == 0 && count_calls(fake, :peak_ExposureTime_Get) == 0
        # and back out of it: the trigger goes before the exposure
        camera.trigger_mode = IP.INTERNAL; camera.frame_timeout_s = nothing
        @test capture(camera) == expected_frame(fc, 0)
        @test !fc.trigger_enabled && isfinite(camera.exposure_time_actual)
        shutdown(camera)
        @test isempty(violations(fake))
    end

    @testset "sequence and getdata" begin
        camera, fake, fc = opened(sequence_length = 7)
        camera.roi = CameraROI(1, 1, 256, 6)
        @test occursin("the camera is idle", message(() -> getdata(camera)))
        sequence(camera)
        @test camera.capture_mode === IP.SEQUENCE && camera.is_running
        @test length(camera.buffers) == 7
        @test count_calls(fake, :peak_Acquisition_Start) == 1 && fake.calls[findlast(c -> c[1] === :peak_Acquisition_Start, fake.calls)][2] == 7
        @test_throws ArgumentError getdata(camera, 0)
        first_two = getdata(camera, 2)
        @test size(first_two) == (6, 256, 2)
        newest = getlastframe(camera)                          # reads what is finished, takes nothing from getdata
        @test newest == expected_frame(fc, 6)
        @test camera.phase === :idle && !camera.is_running     # the last frame was read: the acquisition stopped
        @test occursin("5 of the sequence's 7 remain", message(() -> getdata(camera, 6)))
        rest = getdata(camera)
        @test size(rest) == (6, 256, 5)
        stack = cat(first_two, rest; dims = 3)
        @test all(stack[:, :, k] == expected_frame(fc, k - 1) for k in 1:7)
        @test size(getdata(camera)) == (6, 256, 0)             # all delivered
        @test getlastframe(camera) === nothing
        @test isempty(fc.announced) && isempty(fc.unreleased)
        # a start refused for its arguments keeps a finished sequence's frames; a good start drops them
        sequence(camera); getlastframe(camera)
        @test camera.phase === :idle && length(camera.pending) == 7
        camera.sequence_length = 0
        @test_throws ArgumentError sequence(camera)
        @test length(camera.pending) == 7
        camera.sequence_length = 2
        sequence(camera)
        @test isempty(camera.pending)
        @test size(getdata(camera)) == (6, 256, 2)
        shutdown(camera)
        @test isempty(violations(fake))
    end

    @testset "Lost frames are noticed" begin
        camera, fake, fc = opened(trigger_mode = IP.EXTERNAL, frame_timeout_s = 10.0, buffer_count = 3,
                                  sequence_length = 10)
        camera.roi = CameraROI(1, 1, 256, 2)
        sequence(camera)
        @test length(camera.buffers) == 3
        foreach(_ -> expose!(fake), 1:6)                       # three find a buffer, three do not
        @test size(getdata(camera, 3)) == (2, 256, 3)
        expose!(fake)                                          # the camera's frame 6, where frame 3 is due
        text = message(() -> getdata(camera, 1))
        @test occursin("frame 6 came where frame 3 was due", text) && occursin("3 frame(s) were lost", text)
        @test occursin("raise buffer_count", text)
        @test camera.phase === :idle && !fc.acquiring && isempty(fc.unreleased) && isempty(fc.announced)
        @test occursin("the camera is idle", message(() -> getdata(camera)))
        shutdown(camera)
        @test isempty(violations(fake))
    end

    @testset "live view" begin
        camera, fake, fc = opened()
        camera.roi = CameraROI(1, 1, 256, 4)
        live(camera)
        @test camera.capture_mode === IP.LIVE && camera.is_running
        @test fc.trigger_enabled && fc.trigger_channel == 0x1101
        @test fake.calls[findlast(c -> c[1] === :peak_Acquisition_Start, fake.calls)][2] == 0xffffffff
        @test getlastframe(camera) == expected_frame(fc, 0)
        @test getlastframe(camera) == expected_frame(fc, 1)
        @test getdata(camera) == expected_frame(fc, 2)
        @test count_calls(fake, :peak_Trigger_Execute) == 3    # one trigger a frame, none twice
        @test occursin("getdata(camera, n) refused", message(() -> getdata(camera, 2)))
        @test occursin("call `abort` first", message(() -> capture(camera)))
        @test camera.trigger_mode === IP.INTERNAL
        abort(camera)
        @test camera.phase === :idle && getlastframe(camera) === nothing
        @test capture(camera) == expected_frame(fc, 0) && !fc.trigger_enabled
        shutdown(camera)
        @test isempty(violations(fake))
    end

    @testset "abort from another task ends a waiting capture" begin
        camera, fake, fc = opened(trigger_mode = IP.EXTERNAL, frame_timeout_s = 1e6)
        fake.clock = time_ns
        waiting = @async message(() -> capture(camera))
        while !camera.is_running
            yield()
        end
        abort(camera)
        @test occursin("stopped by abort", fetch(waiting))
        @test camera.phase === :idle && !fc.acquiring
        shutdown(camera)
        @test isempty(violations(fake))
    end

    @testset "Features" begin
        camera, fake, fc = opened(features = ["TestPattern" => "GreyHorizontalRamp", "BlackLevel" => 1.0])
        @test fc.features["TestPattern"] == "GreyHorizontalRamp" && fc.features["BlackLevel"] == 1.0
        @test camera.feature_values == Dict{String,Any}("TestPattern" => "GreyHorizontalRamp", "BlackLevel" => 1.0)
        @test !fc.gfa_write
        @test IP.setfeature!(camera, "LineSource", "ExposureActive") == "ExposureActive"
        @test IP.setfeature!(camera, "ChunkModeActive", true) === true
        @test IP.setfeature!(camera, "UserOutputValueAll", 3) == 3
        @test !fc.gfa_write
        @test IP.getfeature(camera, "LineSource", String) == "ExposureActive"
        @test IP.getfeature(camera, "DeviceModelName", String) == "U3-304xCP-M"
        @test IP.getfeature(camera, "WidthMax", Int) == 1456
        @test IP.getfeature(camera, "BlackLevel", Float64) == 1.0
        @test IP.getfeature(camera, "ChunkModeActive", Bool) === true
        @test_throws ArgumentError IP.getfeature(camera, "WidthMax", UInt8)
        @test_throws ArgumentError IP.setfeature!(camera, "Width", 100)
        @test_throws ArgumentError IP.setfeature!(camera, "ExposureTime", 1.0)
        @test occursin("not implemented", message(() -> IP.setfeature!(camera, "NoSuch", 1)))
        @test occursin("not implemented", message(() -> IP.getfeature(camera, "NoSuch", Int)))
        @test_throws IP.IDSPeakError IP.setfeature!(camera, "TestPattern", "Nope")
        @test !fc.gfa_write                                    # write access is given back after a failure too
        fail!(fake, :peak_GFA_Float_Set, 0x8003)
        @test_throws IP.IDSPeakError IP.setfeature!(camera, "BlackLevel", 2.0)
        @test !fc.gfa_write
        @test capture(camera) isa Matrix{UInt16}               # the ordinary calls work again
        attributes, data, children = export_state(camera)
        @test attributes["feature.LineSource"] == "ExposureActive" && attributes["feature.UserOutputValueAll"] == 3
        shutdown(camera)
        @test isempty(violations(fake))
    end

    @testset "export_state" begin
        camera, fake, fc = opened(unique_id = "ids-side", frame_timeout_s = 2.0)
        attributes, data, children = export_state(camera)
        @test data === nothing && isempty(children)
        @test attributes["unique_id"] == "ids-side" && attributes["serial"] == "TEST-0001"
        @test attributes["roi_origin"] == 1 && attributes["roi_width"] == 1456 && attributes["roi_height"] == 1088
        @test attributes["trigger_mode"] == "INTERNAL" && attributes["pixel_format"] == "Mono12"
        @test attributes["temperature_c"] == 38.5 && attributes["temperature_fresh"]
        @test attributes["frame_timeout_s"] == 2.0 && isnan(attributes["frame_rate_requested"])
        @test attributes["phase"] == "idle" && attributes["is_running"] == false
        @test all(v -> v isa Union{String,Bool,Int,Float64}, values(attributes))
        fail!(fake, :peak_GFA_Float_Get, 0x8003)               # a temperature that cannot be read never throws
        attributes, _, _ = export_state(camera)
        @test isnan(attributes["temperature_c"]) && !attributes["temperature_fresh"]
        path = joinpath(mktempdir(), "ids.h5")
        wait(save_h5(path, export_state(camera)))
        @test isfile(path)
        shutdown(camera)
        attributes, _, _ = export_state(camera)                # a closed camera exports without a library call
        @test attributes["phase"] == "closed" && !attributes["temperature_fresh"]
        @test isempty(violations(fake))
    end

    @testset "Failures leave a camera that can go on" begin
        # initialize rolls back: the camera is closed again and can be initialized
        fake = FakePeak(FakeCamera("TEST-0001"))
        fail!(fake, :peak_ROI_Set, 0x8003)
        camera = IDSPeakCamera(serial = "TEST-0001", sdk = fake)
        @test_throws IP.IDSPeakError initialize(camera)
        @test camera.phase === :closed && camera.handle == C_NULL && fake.cameras[1].handle == C_NULL
        @test isempty(IP.open_serials(fake))
        initialize(camera)
        @test camera.phase === :idle
        shutdown(camera)
        # a close that fails leaves the camera open, and shutdown retries it
        camera, fake, fc = opened()
        fail!(fake, :peak_Camera_Close, 0x8000)
        @test_throws IP.IDSPeakError shutdown(camera)
        @test camera.phase === :idle && camera.handle != C_NULL
        shutdown(camera)
        @test camera.phase === :closed && fc.handle == C_NULL
        @test isempty(violations(fake))
        # the error names the call and carries the library's text
        camera, fake, fc = opened()
        fail!(fake, :peak_Acquisition_Start, 0x8003)
        text = message(() -> capture(camera))
        @test occursin("peak_Acquisition_Start", text) && occursin("PEAK_STATUS_ACCESS_DENIED", text)
        @test camera.phase === :idle && isempty(fc.announced)
        shutdown(camera)
        # every call of a capture, a sequence read and a live read, failed once in turn: the operation throws or
        # succeeds, the driver's state stays consistent, `abort` clears it and the next capture works
        camera, fake, fc = opened(sequence_length = 3)
        camera.roi = CameraROI(1, 1, 256, 2)
        operations = (capture, c -> (sequence(c); getdata(c)), c -> (live(c); getlastframe(c); abort(c)))
        for operation in operations
            reset_calls!(fake)
            operation(camera)
            names = unique(call_names(fake))
            for name in names
                name in (:peak_Library_GetLastError, :peak_Frame_Release) && continue
                for skip in (0, 1)
                    heal!(fake)
                    fail!(fake, name, 0x8000; skip)
                    try
                        operation(camera)
                    catch e
                        e isa Union{IP.IDSPeakError,ErrorException} || rethrow()
                    end
                    @test running_invariant(camera)
                    heal!(fake)
                    abort(camera)
                    @test camera.phase === :idle && !fc.acquiring && isempty(fc.unreleased) && isempty(fc.announced)
                    @test !fc.gfa_write
                    @test capture(camera) == expected_frame(fc, 0)
                end
            end
        end
        shutdown(camera)
        @test isempty(violations(fake))
    end

    @testset "Frame decoding" begin
        # packed formats run bits end to end across rows, least significant first
        for (bits, width, height) in ((10, 6, 3), (12, 6, 3), (12, 2, 5))
            image = UInt16[(37 * y + 11 * x + 5) & ((1 << bits) - 1) for y in 1:height, x in 1:width]
            buffer = zeros(UInt8, cld(width * height * bits, 8))
            for y in 0:height-1, x in 0:width-1, b in 0:bits-1
                bit = (y * width + x) * bits + b
                (image[y+1, x+1] >> b) & 1 == 1 && (buffer[bit>>3+1] |= 0x01 << (bit & 7))
            end
            @test IP.unpack_bits!(Matrix{UInt16}(undef, height, width), buffer, width, height, bits) == image
        end
        @test IP.ring_size(100, 1000, nothing, 3) == 100
        @test IP.ring_size(2, 1000, nothing, 3) == 3
        @test IP.ring_size(10^6, 512 * 1024^2, nothing, 3) == 8
        @test IP.ring_size(100, 1000, 5, 3) == 5 && IP.ring_size(100, 1000, 1, 3) == 3
    end
end

end # module
