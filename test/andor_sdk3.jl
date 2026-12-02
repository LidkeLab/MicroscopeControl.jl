using GLMakie

# `AndorSDK3Camera` against a recording fake of Andor's `atcore` library (`test/andor_sdk3_fake.jl`, included from
# `runtests.jl`). The fake is a value the camera holds (`sdk = fake`), so nothing is replaced globally and no test
# loads an Andor library or touches a camera. Every test asserts the fake's `violations` are what it expects.
module AndorSDK3Tests

using MicroscopeControl, Test, GLMakie
using Main.AndorSDK3Fake

const AS = MicroscopeControl.HardwareImplementations.AndorSDK3
const CI = MicroscopeControl.HardwareInterfaces.CameraInterface
const HDF5 = MicroscopeControl.HDF5

# A fake with one Zyla (serial TEST-0001) and a camera initialized on it.
function opened(; fake = FakeAtCore(zyla_camera()), serial = "TEST-0001", kwargs...)
    camera = AndorSDK3Camera(; serial, sdk = fake, kwargs...)
    initialize(camera)
    return camera, fake
end

# `is_running` is true exactly in :acquiring and :unknown, after every operation.
running_invariant(camera) = camera.is_running == (camera.phase in (:acquiring, :unknown))

expected_frame(top, left, height, width; mask = 0xffff) =
    UInt16[pixel_value(top + i - 1, left + j - 1) & mask for i in 1:height, j in 1:width]

# The calls a clean operation makes, as a count: how many injection points it has. Also the calls before it.
function trace_length(f; kwargs...)
    camera, fake = opened(; kwargs...)
    before = length(calls(fake))
    f(camera)
    return length(calls(fake)) - before, before
end

sdk_method(f, T) = which(f, Tuple{T}).sig.parameters[2] === T

@testset "Andor SDK3: lifecycle and capture (fake atcore)" begin

    @testset "Construction is pure" begin
        fake = FakeAtCore(zyla_camera())
        camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
        @test isempty(calls(fake))
        @test camera.phase === :closed
        @test camera.is_running === false
        @test camera.handle == -1
        @test camera isa MicroscopeControl.Camera
        # no Andor library on the machine is needed to construct one with the real binding
        @test AndorSDK3Camera(serial = "TEST-0001").sdk isa AS.AtCore

        @test_throws ArgumentError AndorSDK3Camera(serial = "")
        @test_throws ArgumentError AndorSDK3Camera(serial = "x", exposure_time = 0.0)
        @test_throws ArgumentError AndorSDK3Camera(serial = "x", exposure_time = -1)
        @test_throws ArgumentError AndorSDK3Camera(serial = "x", sequence_length = 0)
        @test_throws ArgumentError AndorSDK3Camera(serial = "x", frame_timeout_s = 0)
        @test_throws ArgumentError AndorSDK3Camera(serial = "x", features = ["Foo" => :symbol])
        @test_throws ArgumentError AndorSDK3Camera(serial = "x", features = [1 => 2])
        @test_throws ArgumentError AndorSDK3Camera(serial = "x", features = ["" => 2])
        for owned in AS.OWNED_FEATURES
            @test_throws ArgumentError AndorSDK3Camera(serial = "x", features = [owned => 1])
        end
        @test_throws UndefKeywordError AndorSDK3Camera()      # a serial is required, by keyword only

        # what the shared panel reads, with the types it needs
        @test camera.unique_id isa String
        @test camera.exposure_time isa Float64
        @test camera.roi isa CameraROI
        @test camera.capture_mode isa Enum
        @test camera.trigger_mode isa Enum
        @test camera.sequence_length isa Int
        @test camera.is_running isa Bool
        # a roi given to the constructor is copied, so the panel's in-place edits never alias the caller's
        given = CameraROI(2, 3, 4, 5)
        c2 = AndorSDK3Camera(serial = "x", roi = given)
        c2.roi.width = 9
        @test given.width == 4
    end

    @testset "The binding is the one the fake implements" begin
        dir = joinpath(pkgdir(MicroscopeControl), "src", "hardware_implementations", "andor_sdk3")
        raw = [m.captures[1] for m in eachmatch(r"^(AT_\w+)\(::AtCore"m, read(joinpath(dir, "atcore.jl"), String))]
        @test length(raw) == 27
        for name in raw
            f = getfield(AS, Symbol(name))
            @test any(m -> m.sig.parameters[2] === FakeAtCore, methods(f))
        end
        # a raw function is named only in atcore.jl (the binding) and checked.jl (its checked layer): a discarded
        # return code cannot be written
        for file in ("types.jl", "helpers.jl", "interface_methods.jl", "AndorSDK3.jl")
            code = join(filter(l -> !startswith(strip(l), "#"), readlines(joinpath(dir, file))), "\n")
            @test isempty([m.match for m in eachmatch(r"\bAT_[A-Z]\w*\(", code)])
        end
        checked = read(joinpath(dir, "checked.jl"), String)
        for name in raw
            @test occursin("$name(", checked)
        end
        # the library name is an override away
        withenv("MICROSCOPECONTROL_LIBATCORE" => "/x/y/libatcore.so") do
            @test MicroscopeControl.Libraries._pick("libatcore", "w", "l") == "/x/y/libatcore.so"
        end
        @test MicroscopeControl.Libraries.libatcore isa String
    end

    @testset "Another account's scratch files are refused before the library is used" begin
        mktempdir() do dir
            mine = joinpath(dir, "atdebug.log")
            theirs = joinpath(dir, "atdevcore.log")
            missing_file = joinpath(dir, "patternout.txt")
            write(mine, "x")
            write(theirs, "x")
            uid = AS.current_uid()
            @test uid == Int(stat(mine).uid)
            paths = [mine, theirs, missing_file]
            # a file the current account owns, and a missing one, are fine
            @test AS.foreign_scratch_files(paths, uid) == Pair{String,Int}[]
            @test AS.require_own_scratch_files(paths, uid) === nothing
            # the same files seen from another account: the existing ones are foreign, the missing one still is not
            other = uid + 1
            @test AS.foreign_scratch_files(paths, other) == [mine => uid, theirs => uid]
            err = try AS.require_own_scratch_files(paths, other) catch e e end
            @test err isa ErrorException
            @test occursin(mine, err.msg) && occursin(theirs, err.msg) && !occursin(missing_file, err.msg)
            @test occursin("owned by", err.msg) && occursin("uid $uid", err.msg)
            @test occursin("Remove them, or run the cameras from the account that owns them", err.msg)
        end
        # the files the library is known to create, and nothing else
        @test length(AS.ANDOR_SCRATCH_FILES) == 7 && all(startswith("/tmp/"), AS.ANDOR_SCRATCH_FILES)
        # a fake binding never reaches the check, whatever /tmp holds on this machine
        camera, fake = opened()
        @test camera.phase === :idle
        shutdown(camera)
    end

    @testset "Interface methods are defined on the type itself" begin
        T = AndorSDK3Camera
        for f in (MicroscopeControl.initialize, MicroscopeControl.shutdown, MicroscopeControl.export_state,
                  CI.capture, CI.abort, CI.setexposuretime!, CI.setroi!, CI.settriggermode!,
                  CI.live, CI.sequence, CI.getdata, CI.getlastframe)
            @test sdk_method(f, T)
        end
        # the rest is a later pull request: it refuses, and makes no library call
        camera, fake = opened()
        n = length(calls(fake))
        for f in (CI.live, CI.sequence, CI.getdata, CI.getlastframe)
            @test_throws ErrorException f(camera)
        end
        @test length(calls(fake)) == n
        @test violations(fake) == String[]
    end

    @testset "initialize" begin
        @testset "finds the camera by serial among three and closes the ones it opened to look" begin
            cams = [zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B", width = 64, height = 48),
                    zyla_camera(serial = "TEST-C")]
            fake = FakeAtCore(cams...)
            camera = AndorSDK3Camera(serial = "TEST-B", sdk = fake, unique_id = "zyla-test")
            initialize(camera)
            @test camera.phase === :idle
            @test running_invariant(camera)
            @test camera.handle == cams[2].handle
            @test cams[2].open
            @test !cams[1].open && !cams[3].open        # A was opened to look and closed; C was never opened
            @test count(c -> c.name === :AT_Open, calls(fake)) == 2
            @test camera.info["model"] == "ZYLA-4.2P-USB3"
            @test camera.info["serial"] == "TEST-B"
            @test camera.info["firmware_version"] == "15.8.12.0"
            @test camera.info["interface_type"] == "USB3"
            @test camera.info["sdk_version"] == "3.15.fake"
            @test camera.camera_format.x_pixels == 64 && camera.camera_format.y_pixels == 48
            @test camera.camera_format.pixelsize == 6.5
            @test isnan(camera.camera_format.gain)
            @test (camera.roi.x_start, camera.roi.y_start, camera.roi.width, camera.roi.height) == (1, 1, 64, 48)
            @test camera.exposure_time == 0.01 && camera.exposure_time_actual == 0.01
            @test cams[2].features["SensorCooling"].value === true
            @test violations(fake) == String[]
            shutdown(camera)
            @test violations(fake) == String[]
            @test !fake.initialised
        end

        @testset "a missing serial throws, listing what was found, and gives everything back" begin
            fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
            camera = AndorSDK3Camera(serial = "NOPE", sdk = fake)
            err = try initialize(camera) catch e e end
            @test err isa ErrorException
            @test occursin("no camera with serial NOPE", err.msg)
            @test occursin("TEST-A", err.msg) && occursin("TEST-B", err.msg)
            @test !occursin("libusb", err.msg)          # cameras opened: this is not the Linux open failure
            @test all(!c.open for c in fake.cameras)
            @test !fake.initialised
            @test camera.phase === :closed && camera.handle == -1 && !camera.library_held
            @test violations(fake) == String[]
        end

        @testset "no camera listed at all names the two Linux causes" begin
            fake = FakeAtCore()
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
            err = try initialize(camera) catch e e end
            @test err isa ErrorException
            @test occursin("libusb-1.0-0-dev", err.msg)
            @test occursin("usbfs_memory_mb", err.msg)
            @test !fake.initialised
            # a camera another program holds does not open either, and is listed with its code
            busy = zyla_camera(serial = "TEST-0001")
            busy.open_code = 38
            fake = FakeAtCore(busy, zyla_camera(serial = "TEST-B"))
            err = try initialize(AndorSDK3Camera(serial = "TEST-0001", sdk = fake)) catch e e end
            @test occursin("index 0: could not be opened: AT_ERR_DEVICEINUSE (38)", err.msg)
            @test occursin("TEST-B", err.msg)
            @test violations(fake) == String[]
        end

        @testset "twice, and a camera this process already holds" begin
            camera, fake = opened()
            err = try initialize(camera) catch e e end
            @test err isa ErrorException && occursin("already open", err.msg)
            @test camera.phase === :idle
            n = count(c -> c.name === :AT_Open, calls(fake))
            other = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, unique_id = "second")
            err = try initialize(other) catch e e end
            @test err isa ErrorException && occursin("already open in this process", err.msg)
            @test count(c -> c.name === :AT_Open, calls(fake)) == n      # it never opened the held index again
            @test other.phase === :closed && !other.library_held
            shutdown(camera)
            @test violations(fake) == String[]
        end

        @testset "the driver's defaults, then the features in order, then the settings" begin
            features = ["MultitrackCount" => 3, "ExternalTriggerDelay" => 0.5, "SensorCooling" => false,
                        "PixelReadoutRate" => "100 MHz"]
            camera, fake = opened(features = features)
            sets = [(c.name, c.feature) for c in calls(fake) if c.name in (:AT_SetInt, :AT_SetFloat, :AT_SetBool, :AT_SetEnumString)]
            @test sets[1:6] == [(:AT_SetInt, "AOIHBin"), (:AT_SetInt, "AOIVBin"), (:AT_SetInt, "AccumulateCount"),
                                (:AT_SetBool, "MetadataEnable"), (:AT_SetBool, "VerticallyCentreAOI"),
                                (:AT_SetBool, "SensorCooling")]
            given = sets[7:10]
            @test given == [(:AT_SetInt, "MultitrackCount"), (:AT_SetFloat, "ExternalTriggerDelay"),
                            (:AT_SetBool, "SensorCooling"), (:AT_SetEnumString, "PixelReadoutRate")]
            @test sets[11] == (:AT_SetFloat, "ExposureTime")
            @test [s[2] for s in sets[12:15]] == ["AOIWidth", "AOILeft", "AOIHeight", "AOITop"]
            @test sets[16] == (:AT_SetEnumString, "TriggerMode")
            cam = fake.cameras[1]
            @test cam.features["MultitrackCount"].value == 3
            @test cam.features["ExternalTriggerDelay"].value == 0.5
            @test cam.features["SensorCooling"].value === false     # the caller's feature came after the default
            @test cam.features["PixelReadoutRate"].value == "100 MHz"
            @test camera.feature_values == Dict{String,Any}("MultitrackCount" => 3, "ExternalTriggerDelay" => 0.5,
                                                            "SensorCooling" => false, "PixelReadoutRate" => "100 MHz")
            @test violations(fake) == String[]
        end

        @testset "a feature the camera does not have, and a read-back that differs, throw and roll back" begin
            fake = FakeAtCore(zyla_camera())
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, features = ["NoSuchFeature" => 1])
            err = try initialize(camera) catch e e end
            @test err isa ErrorException && occursin("NoSuchFeature is not implemented", err.msg)
            @test camera.phase === :closed && !fake.initialised && !fake.cameras[1].open

            fake = FakeAtCore(zyla_camera())
            cam = fake.cameras[1]
            fake.hook = c -> (c.name === :AT_GetInt && c.feature == "MultitrackCount" && (cam.features["MultitrackCount"].value = 99))
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, features = ["MultitrackCount" => 3])
            err = try initialize(camera) catch e e end
            @test err isa ErrorException && occursin("MultitrackCount", err.msg) && occursin("99", err.msg)
            @test camera.phase === :closed && !fake.initialised && !cam.open
            @test violations(fake) == String[]
        end

        @testset "rolls back on a failure or an interrupt at every call, and can be initialized again" begin
            n = let fake = FakeAtCore(zyla_camera())
                initialize(AndorSDK3Camera(serial = "TEST-0001", sdk = fake))
                length(calls(fake))                  # the calls of a clean initialize
            end
            @test n > 20
            for (label, make) in (("code", () -> (; code = 10)), ("interrupt", () -> (; exception = InterruptException())))
                for k in 1:n
                    fake = FakeAtCore(zyla_camera())
                    inject!(fake; nth = k, make()...)
                    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
                    if label == "interrupt"
                        @test_throws InterruptException initialize(camera)
                    else
                        @test_throws Exception initialize(camera)
                    end
                    @test camera.phase === :closed
                    @test camera.handle == -1
                    @test !camera.library_held
                    @test running_invariant(camera)
                    @test !fake.cameras[1].open
                    @test !fake.initialised
                    @test violations(fake) == String[]
                    clear_injections!(fake)
                    initialize(camera)
                    @test camera.phase === :idle
                    shutdown(camera)
                    @test violations(fake) == String[]
                end
            end
        end
    end

    @testset "Features" begin
        camera, fake = opened()
        @test AS.getfeature(camera, "SensorWidth", Int) == 60
        @test AS.getfeature(camera, "ExposureTime", Float64) == 0.01
        @test AS.getfeature(camera, "TriggerMode", String) == "Internal"
        @test AS.getfeature(camera, "SensorCooling", Bool) === true
        @test_throws ArgumentError AS.getfeature(camera, "SensorWidth", UInt8)
        @test_throws ErrorException AS.getfeature(camera, "NoSuchFeature", Int)
        @test AS.setfeature!(camera, "ExternalTriggerDelay", 0.25) == 0.25
        @test AS.setfeature!(camera, "MultitrackCount", 2) == 2
        @test AS.setfeature!(camera, "PixelReadoutRate", "100 MHz") == "100 MHz"
        @test AS.setfeature!(camera, "SensorCooling", false) === false
        @test_throws ErrorException AS.setfeature!(camera, "SensorWidth", 1)         # read-only
        @test_throws ErrorException AS.setfeature!(camera, "NoSuchFeature", 1)
        @test_throws ArgumentError AS.setfeature!(camera, "MultitrackCount", :x)
        shutdown(camera)
        @test_throws ErrorException AS.getfeature(camera, "SensorWidth", Int)        # not initialized
        @test_throws ErrorException AS.setfeature!(camera, "MultitrackCount", 2)
        @test violations(fake) == String[]
    end

    @testset "Setters" begin
        @testset "exposure: range, read-back, and the request is never overwritten" begin
            camera, fake = opened()
            cam = fake.cameras[1]
            camera.exposure_time = 0.0123
            fake.hook = c -> (c.name === :AT_GetFloat && c.feature == "ExposureTime" && (cam.features["ExposureTime"].value = 0.0125))
            setexposuretime!(camera)
            fake.hook = nothing
            @test camera.exposure_time == 0.0123
            @test camera.exposure_time_actual == 0.0125
            n = length(calls(fake))
            camera.exposure_time = 100.0
            err = try setexposuretime!(camera) catch e e end
            @test err isa ArgumentError && occursin("1.0e-5", err.msg) && occursin("30.0", err.msg)
            @test camera.exposure_time == 100.0
            @test !any(c -> c.name === :AT_SetFloat, calls(fake)[n+1:end])      # refused with no set
            shutdown(camera)
            camera.exposure_time = 0.01
            @test_throws ErrorException setexposuretime!(camera)                # closed
            @test violations(fake) == String[]
        end

        @testset "roi: Andor's order, read back, refused outside the sensor, unchanged on a failure" begin
            camera, fake = opened()
            cam = fake.cameras[1]
            camera.roi = CameraROI(11, 5, 37, 20)
            n = length(calls(fake))
            setroi!(camera)
            order = [c.feature for c in calls(fake)[n+1:end] if c.name === :AT_SetInt]
            @test order == ["AOIWidth", "AOILeft", "AOIHeight", "AOITop"]
            @test [cam.features[k].value for k in ("AOIWidth", "AOILeft", "AOIHeight", "AOITop")] == [37, 11, 20, 5]
            for bad in (CameraROI(1, 1, 61, 40), CameraROI(0, 1, 10, 10), CameraROI(1, 1, 0, 10), CameraROI(55, 1, 10, 10),
                        CameraROI(1, 35, 10, 10))
                camera.roi = bad
                n = length(calls(fake))
                @test_throws ArgumentError setroi!(camera)
                @test !any(c -> c.name === :AT_SetInt, calls(fake)[n+1:end])
                @test camera.roi.width == bad.width
            end
            camera.roi = CameraROI(2, 2, 10, 10)
            fake.hook = c -> (c.name === :AT_GetInt && c.feature == "AOILeft" && (cam.features["AOILeft"].value = 7))
            err = try setroi!(camera) catch e e end
            fake.hook = nothing
            @test err isa ErrorException && occursin("AOILeft", err.msg)
            @test (camera.roi.x_start, camera.roi.y_start, camera.roi.width, camera.roi.height) == (2, 2, 10, 10)
            @test violations(fake) == String[]
        end

        @testset "trigger mode: the four strings, read back, and a refusal that lists the options" begin
            camera, fake = opened()
            cam = fake.cameras[1]
            for (mode, text) in ((AS.EXTERNAL, "External"), (AS.EXTERNAL_START, "External Start"),
                                 (AS.EXTERNAL_EXPOSURE, "External Exposure"), (AS.INTERNAL, "Internal"))
                camera.trigger_mode = mode
                settriggermode!(camera)
                @test cam.features["TriggerMode"].value == text
            end
            cam.features["TriggerMode"].options = ["Internal", "Software"]
            camera.trigger_mode = AS.EXTERNAL
            err = try settriggermode!(camera) catch e e end
            @test err isa ErrorException
            @test occursin("its options are: Internal, Software", err.msg)
            @test occursin("AT_ERR_INDEXNOTAVAILABLE", err.msg)
            @test violations(fake) == String[]
        end
    end

    @testset "Frames come back (height, width), [y, x], padding dropped" begin
        @testset "the Zyla profile: a non-square frame with known content and padded rows" begin
            camera, fake = opened()
            cam = fake.cameras[1]
            @test cam.stride_granularity == 16
            frame = capture(camera)
            @test frame isa Matrix{UInt16}
            @test size(frame) == (40, 60)
            @test frame == expected_frame(1, 1, 40, 60)
            @test camera.layout.stride_bytes == 128 && camera.layout.width == 60
            @test camera.layout.encoding == "Mono16"
            # a region of interest whose row is not a multiple of the padding: 37 pixels are 74 bytes in an 80 byte row
            camera.roi = CameraROI(11, 5, 37, 20)
            frame = capture(camera)
            @test size(frame) == (20, 37)
            @test frame == expected_frame(5, 11, 20, 37)
            @test camera.layout.stride_bytes == 80
            @test camera.camera_format.x_pixels == 60            # the sensor, not the region
            @test violations(fake) == String[]
        end

        @testset "Mono12 is decoded as 16-bit words" begin
            camera, fake = opened(features = ["PixelEncoding" => "Mono12"])
            frame = capture(camera)
            @test camera.layout.encoding == "Mono12"
            @test frame == expected_frame(1, 1, 40, 60; mask = 0x0fff)
            @test maximum(frame) <= 0x0fff
            @test violations(fake) == String[]
        end

        @testset "an encoding the driver does not decode is refused before anything is queued" begin
            camera, fake = opened(features = ["PixelEncoding" => "Mono32"])
            n = length(calls(fake))
            err = try capture(camera) catch e e end
            @test err isa ErrorException && occursin("Mono32", err.msg)
            fresh = calls(fake)[n+1:end]
            @test !any(c -> c.name in (:AT_QueueBuffer, :AT_Command), fresh)
            @test camera.phase === :idle && running_invariant(camera)
            camera, fake = opened(features = ["PixelEncoding" => "Mono12Packed"])
            err = try capture(camera) catch e e end
            @test err isa ErrorException && occursin("Mono12Packed", err.msg)
            @test camera.phase === :idle
        end

        @testset "metadata on makes the image larger than its rows; the start refuses" begin
            camera, fake = opened()
            AS.setfeature!(camera, "MetadataEnable", true)
            err = try capture(camera) catch e e end
            @test err isa ErrorException && occursin("metadata", err.msg)
            @test camera.phase === :idle
            @test queued_count(fake.cameras[1]) == 0
            @test violations(fake) == String[]
        end

        @testset "the simulated camera profile works without AOIStride and the other Zyla features" begin
            fake = FakeAtCore(simcam_camera())
            camera = AndorSDK3Camera(serial = "SIM-0001", sdk = fake)
            initialize(camera)
            @test camera.camera_format.x_pixels == 48 && camera.camera_format.y_pixels == 36
            @test camera.info["firmware_version"] == "" && camera.info["interface_type"] == ""
            # the driver's defaults the camera lacks were skipped, not sent
            @test !any(c -> c.feature in ("MetadataEnable", "VerticallyCentreAOI", "AccumulateCount") && c.name !== :AT_IsImplemented,
                       calls(fake))
            @test camera.layout.stride_bytes == 0           # not read until a start
            frame = capture(camera)
            @test size(frame) == (36, 48)
            @test frame == expected_frame(1, 1, 36, 48)
            @test camera.layout.stride_bytes == 96
            @test isnan(camera.readout_time_s)
            camera.roi = CameraROI(3, 4, 21, 10)
            @test capture(camera) == expected_frame(4, 3, 10, 21)
            temp, status = AS.sensor_temperature(camera)
            @test temp == 20.0 && status == ""
            shutdown(camera)
            @test violations(fake) == String[]
        end
    end

    @testset "capture" begin
        @testset "the call order, the polling, and the clean stop" begin
            camera, fake = opened()
            n = length(calls(fake))
            frame = capture(camera)
            @test frame == expected_frame(1, 1, 40, 60)
            seq = calls(fake)[n+1:end]
            names = [(c.name, c.feature) for c in seq]
            at(x) = findfirst(==(x), names)
            @test at((:AT_SetFloat, "ExposureTime")) < at((:AT_SetInt, "AOIWidth")) < at((:AT_SetEnumString, "TriggerMode")) <
                  at((:AT_SetEnumString, "CycleMode")) < at((:AT_SetInt, "FrameCount")) <
                  at((:AT_GetInt, "ImageSizeBytes")) < at((:AT_Flush, "")) < at((:AT_QueueBuffer, "")) <
                  at((:AT_Command, "AcquisitionStart")) < at((:AT_WaitBuffer, ""))
            @test count(==((:AT_Command, "AcquisitionStart")), names) == 1
            polls = [c for c in seq if c.name === :AT_WaitBuffer]
            @test length(polls) == 2                          # one poll found no frame, the next did
            @test all(c -> c.value == 0, polls)               # never a blocking wait
            # the fixed cycle ended by itself, so the stop reads CameraAcquiring, flushes, and reads it again
            @test names[end-2:end] == [(:AT_GetBool, "CameraAcquiring"), (:AT_Flush, ""), (:AT_GetBool, "CameraAcquiring")]
            @test !any(==((:AT_Command, "AcquisitionStop")), names)
            @test camera.phase === :idle && running_invariant(camera)
            @test camera.capture_mode === AS.SINGLE_FRAME
            @test camera.readout_time_s == 0.0095
            @test isempty(camera.buffers) && isempty(camera.queued)
            @test queued_count(fake.cameras[1]) == 0 && !fake.cameras[1].acquiring
            @test violations(fake) == String[]
        end

        @testset "every start sends every setting: nothing is cached" begin
            camera, fake = opened()
            cam = fake.cameras[1]
            capture(camera)
            cam.features["AOIWidth"].value = 10                 # someone else changed the camera
            cam.features["ExposureTime"].value = 5.0
            cam.features["TriggerMode"].value = "Software"
            camera.exposure_time = 0.02
            frame = capture(camera)
            @test size(frame) == (40, 60)
            @test cam.features["ExposureTime"].value == 0.02
            @test cam.features["TriggerMode"].value == "Internal"
            @test camera.exposure_time == 0.02
            @test violations(fake) == String[]
        end

        @testset "an external trigger needs frame_timeout_s, before any library call" begin
            camera, fake = opened(trigger_mode = AS.EXTERNAL)
            n = length(calls(fake))
            @test_throws ArgumentError capture(camera)
            @test length(calls(fake)) == n
            camera.frame_timeout_s = 5.0
            frame = capture(camera)
            @test frame == expected_frame(1, 1, 40, 60)
            @test fake.cameras[1].features["TriggerMode"].value == "External"
            @test AS.frame_deadline_s(camera) == 5.0
            camera.trigger_mode = AS.INTERNAL
            camera.frame_timeout_s = nothing
            @test AS.frame_deadline_s(camera) ≈ 2 * (0.01 + 0.0095) + 1
            @test violations(fake) == String[]
        end

        @testset "a deadline stops the camera, confirmed, and throws; the camera is startable again" begin
            camera, fake = opened(frame_timeout_s = 0.05)
            cam = fake.cameras[1]
            cam.never_deliver = true
            n = length(calls(fake))
            err = try capture(camera) catch e e end
            @test err isa ErrorException && occursin("no frame within 0.05 s", err.msg)
            @test camera.phase === :idle && running_invariant(camera)
            fresh = [(c.name, c.feature) for c in calls(fake)[n+1:end]]
            @test (:AT_Command, "AcquisitionStop") in fresh         # the camera was acquiring, so it was stopped
            @test !cam.acquiring && queued_count(cam) == 0
            cam.never_deliver = false
            @test capture(camera) == expected_frame(1, 1, 40, 60)
            @test violations(fake) == String[]
        end

        @testset "a buffer the library returns that was never queued stops and throws" begin
            camera, fake = opened()
            fake.cameras[1].bogus_address = true
            err = try capture(camera) catch e e end
            @test err isa ErrorException && occursin("never queued", err.msg)
            @test camera.phase === :idle
            @test violations(fake) == String[]
        end

        @testset "a start outside :idle is refused, with a message that says to call abort" begin
            camera, fake = opened()
            camera.phase = :closed
            @test_throws ErrorException capture(camera)
            camera.phase = :acquiring
            err = try capture(camera) catch e e end
            @test occursin("abort", err.msg)
            camera.phase = :idle
        end

        @testset "every library call is made with the camera's lock held" begin
            held = Bool[]
            camera = Ref{Any}(nothing)
            fake = FakeAtCore(zyla_camera())
            fake.hook = c -> push!(held, camera[] !== nothing && islocked(camera[].lock))
            camera[] = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
            initialize(camera[])
            capture(camera[])
            abort(camera[])
            export_state(camera[])
            shutdown(camera[])
            @test !isempty(held) && all(held)
            @test violations(fake) == String[]
        end
    end

    @testset "Failure: a code at every call of capture" begin
        n, before = trace_length(capture)
        @test n > 25
        camera, fake = opened()
        capture(camera)
        names = [(c.name, c.feature) for c in calls(fake)[before+1:end]]
        arrived = findlast(c -> c[1] === :AT_WaitBuffer, names)          # the poll that returned the frame
        @test arrived < n
        for k in 1:n
            camera, fake = opened()
            inject!(fake; nth = before + k, code = 10)
            if k <= arrived
                @test_throws Exception capture(camera)
                @test camera.phase === :idle
            elseif k == arrived + 1
                # the stop's first read failed, which the stop absorbs: it sends the stop anyway and confirms by the
                # second read
                @test capture(camera) == expected_frame(1, 1, 40, 60)
                @test camera.phase === :idle
            else
                # the frame was read; only its stop failed: the frame is returned and the camera refuses to start
                frame = @test_logs (:error, r"the frame was read but the stop failed") match_mode = :any capture(camera)
                @test frame == expected_frame(1, 1, 40, 60)
                @test camera.phase === :unknown
                @test camera.last_error !== nothing
                err = try capture(camera) catch e e end
                @test err isa ErrorException && occursin("abort", err.msg)
                abort(camera)
                @test camera.phase === :idle
            end
            @test running_invariant(camera)
            @test violations(fake) == String[]
            @test queued_count(fake.cameras[1]) == 0 && !fake.cameras[1].acquiring
            @test isempty(camera.buffers)
            @test capture(camera) == expected_frame(1, 1, 40, 60)       # startable again
            @test violations(fake) == String[]
        end
    end

    @testset "Failure: the operation fails and the stop fails too" begin
        camera, fake = opened(frame_timeout_s = 0.02)
        cam = fake.cameras[1]
        cam.never_deliver = true
        inject!(fake; call = :AT_Command, feature = "AcquisitionStop", code = 10, times = -1)
        err = nothing
        @test_logs (:error, r"the stop after a failed operation failed too") match_mode = :any begin
            err = try capture(camera) catch e e end
        end
        @test err isa ErrorException && occursin("no frame within", err.msg)     # the operation's error is the one thrown
        @test camera.phase === :unknown && camera.is_running
        @test camera.last_error isa AS.AndorSDK3Error && camera.last_error.feature == "AcquisitionStop"
        @test_throws ErrorException capture(camera)                              # refuses until a stop is confirmed
        @test_throws AS.AndorSDK3Error abort(camera)
        @test camera.phase === :unknown
        clear_injections!(fake)
        abort(camera)
        @test camera.phase === :idle && !cam.acquiring && queued_count(cam) == 0
        @test violations(fake) == String[]
        cam.never_deliver = false
        @test capture(camera) == expected_frame(1, 1, 40, 60)
    end

    @testset "Interrupt: an InterruptException at every call of capture is what the caller receives" begin
        n, before = trace_length(capture)
        camera, fake = opened()
        capture(camera)
        names = [(c.name, c.feature) for c in calls(fake)[before+1:end]]
        arrived = findlast(c -> c[1] === :AT_WaitBuffer, names)
        for k in 1:n
            camera, fake = opened()
            inject!(fake; nth = before + k, exception = InterruptException())
            @test_throws InterruptException capture(camera)
            # an interrupt in the operation runs the confirmed stop: idle; one inside the stop leaves it unconfirmed
            @test camera.phase === (k <= arrived ? :idle : :unknown)
            @test running_invariant(camera)
            if camera.phase === :unknown
                @test camera.last_error isa InterruptException
                @test_throws ErrorException capture(camera)
            end
            abort(camera)
            @test camera.phase === :idle
            @test violations(fake) == String[]
            @test queued_count(fake.cameras[1]) == 0 && !fake.cameras[1].acquiring
            @test capture(camera) == expected_frame(1, 1, 40, 60)
        end
    end

    @testset "abort" begin
        @testset "on an idle camera it only reads CameraAcquiring" begin
            camera, fake = opened()
            n = length(calls(fake))
            abort(camera)
            @test [(c.name, c.feature) for c in calls(fake)[n+1:end]] == [(:AT_GetBool, "CameraAcquiring")]
            @test camera.phase === :idle
        end

        @testset "an acquisition nobody told the driver about is stopped" begin
            camera, fake = opened()
            fake.cameras[1].acquiring = true
            abort(camera)
            @test !fake.cameras[1].acquiring && camera.phase === :idle
            @test violations(fake) == String[]
        end

        @testset "on a closed camera it throws" begin
            fake = FakeAtCore(zyla_camera())
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
            err = try abort(camera) catch e e end
            @test err isa ErrorException && occursin("not initialized", err.msg)
            @test isempty(calls(fake))
        end

        @testset "from a second task during capture's wait: capture throws, and the stop is not repeated" begin
            fake = FakeAtCore(zyla_camera(); polls_before_frame = 100)
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
            initialize(camera)
            task = Ref{Any}(nothing)
            polled = Ref(0)
            fake.hook = c -> begin
                if c.name === :AT_WaitBuffer
                    polled[] += 1
                    polled[] == 3 && (task[] = @async abort(camera))
                end
            end
            n = length(calls(fake))
            err = try capture(camera) catch e e end
            @test err isa ErrorException && occursin("stopped by abort", err.msg)
            wait(task[])
            @test camera.phase === :idle && running_invariant(camera)
            fresh = [(c.name, c.feature) for c in calls(fake)[n+1:end]]
            @test count(==((:AT_Command, "AcquisitionStop")), fresh) == 1
            @test !fake.cameras[1].acquiring && queued_count(fake.cameras[1]) == 0
            @test violations(fake) == String[]
        end
    end

    @testset "shutdown" begin
        @testset "stops, closes and finalizes, in order; again at once; then initialize again" begin
            camera, fake = opened()
            capture(camera)
            n = length(calls(fake))
            shutdown(camera)
            @test [c.name for c in calls(fake)[n+1:end]] == [:AT_Close, :AT_FinaliseLibrary]
            @test camera.phase === :closed && camera.handle == -1 && !camera.is_running && !camera.library_held
            @test !fake.initialised
            n = length(calls(fake))
            shutdown(camera)
            @test length(calls(fake)) == n
            initialize(camera)
            @test camera.phase === :idle
            @test capture(camera) == expected_frame(1, 1, 40, 60)
            shutdown(camera)
            @test violations(fake) == String[]
        end

        @testset "an acquisition whose stop was never confirmed is stopped first" begin
            camera, fake = opened(frame_timeout_s = 0.02)
            fake.cameras[1].never_deliver = true
            inject!(fake; call = :AT_Command, feature = "AcquisitionStop", code = 10, times = -1)
            @test_throws ErrorException capture(camera)
            @test camera.phase === :unknown && fake.cameras[1].acquiring
            clear_injections!(fake)
            n = length(calls(fake))
            shutdown(camera)
            names = [(c.name, c.feature) for c in calls(fake)[n+1:end]]
            @test findfirst(==((:AT_Command, "AcquisitionStop")), names) < findfirst(c -> c[1] === :AT_Close, names)
            @test camera.phase === :closed && !fake.cameras[1].open && !fake.initialised
            @test violations(fake) == String[]
        end

        @testset "each step failing alone and together" begin
            # the close fails: the camera stays :unknown with its handle and the library, and a second shutdown retries
            camera, fake = opened()
            inject!(fake; call = :AT_Close, code = 10)
            err = try shutdown(camera) catch e e end
            @test err isa AS.AndorSDK3ShutdownError
            @test [s for (s, _) in err.failures] == ["close"]
            @test camera.phase === :unknown && camera.handle != -1 && camera.library_held
            @test fake.initialised
            shutdown(camera)
            @test camera.phase === :closed && !fake.initialised
            @test violations(fake) == String[]

            # the library release fails: the camera is closed
            camera, fake = opened()
            inject!(fake; call = :AT_FinaliseLibrary, code = 10)
            err = try shutdown(camera) catch e e end
            @test err isa AS.AndorSDK3ShutdownError
            @test [s for (s, _) in err.failures] == ["release the library"]
            @test camera.phase === :closed && !camera.library_held
            @test sprint(showerror, err) isa String && occursin("release the library failed", sprint(showerror, err))
            @test violations(fake) == String[]

            # the stop and the close fail together; the stop is not given up on the way to the close
            camera, fake = opened(frame_timeout_s = 0.02)
            fake.cameras[1].never_deliver = true
            inject!(fake; call = :AT_Command, feature = "AcquisitionStop", code = 10, times = -1)
            @test_throws ErrorException capture(camera)
            @test camera.phase === :unknown
            inject!(fake; call = :AT_Close, code = 10, times = -1)
            err = try shutdown(camera) catch e e end
            @test err isa AS.AndorSDK3ShutdownError
            @test [s for (s, _) in err.failures] == ["stop", "close"]
            @test camera.phase === :unknown
            clear_injections!(fake)
            shutdown(camera)
            @test camera.phase === :closed && !fake.initialised
            @test violations(fake) == String[]
        end

        @testset "an interrupt at each call is rethrown as the interrupt, and a second shutdown completes" begin
            for k in 1:2
                camera, fake = opened()
                n = length(calls(fake))
                inject!(fake; nth = n + k, exception = InterruptException())
                @test_throws InterruptException shutdown(camera)
                @test running_invariant(camera)
                if k == 1
                    @test camera.phase === :unknown           # the close did not happen
                else
                    @test camera.phase === :closed            # the camera closed; only the finalize was cut short
                end
                shutdown(camera)
                @test camera.phase === :closed
                @test !fake.cameras[1].open
                @test violations(fake) == String[]
                k == 1 && @test !fake.initialised
            end
        end
    end

    @testset "Two cameras and list_cameras share the library count" begin
        fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"), zyla_camera(serial = "TEST-C"))
        a = AndorSDK3Camera(serial = "TEST-A", sdk = fake, unique_id = "a")
        b = AndorSDK3Camera(serial = "TEST-C", sdk = fake, unique_id = "c")
        initialize(a)
        initialize(b)
        @test count(c -> c.name === :AT_InitialiseLibrary, calls(fake)) == 1
        @test capture(a) == expected_frame(1, 1, 40, 60)
        # listing while two cameras are open reads the third and leaves the two alone
        handles = [fake.cameras[1].handle, fake.cameras[3].handle]
        n = length(calls(fake))
        listing = AS.list_cameras(fake)
        @test [c.feature for c in calls(fake)[n+1:end] if c.name === :AT_Open] == ["index 1"]    # only the one nobody holds
        @test [(r.index, r.serial) for r in listing] == [(0, "TEST-A"), (1, "TEST-B"), (2, "TEST-C")]
        @test all(r.model == "ZYLA-4.2P-USB3" for r in listing)
        @test [fake.cameras[1].handle, fake.cameras[3].handle] == handles
        @test fake.cameras[1].open && fake.cameras[3].open && !fake.cameras[2].open
        @test count(c -> c.name === :AT_FinaliseLibrary, calls(fake)) == 0
        shutdown(a)
        @test fake.initialised && count(c -> c.name === :AT_FinaliseLibrary, calls(fake)) == 0
        @test capture(b) == expected_frame(1, 1, 40, 60)
        shutdown(b)
        @test count(c -> c.name === :AT_FinaliseLibrary, calls(fake)) == 1 && !fake.initialised
        @test violations(fake) == String[]

        # listing alone takes a count and gives it back; a camera another program holds is listed with its code
        fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
        fake.cameras[2].open_code = 38
        listing = AS.list_cameras(fake)
        @test listing[1].serial == "TEST-A"
        @test listing[2].serial == "" && occursin("AT_ERR_DEVICEINUSE (38)", listing[2].model)
        @test !fake.initialised
        @test all(!c.open for c in fake.cameras)
        @test violations(fake) == String[]
    end

    @testset "export_state" begin
        camera, fake = opened(features = ["MultitrackCount" => 3])
        attrs, data, children = export_state(camera)
        @test attrs isa Dict{String,Any} && data === nothing && children == Dict{String,Any}()
        @test attrs["serial"] == "TEST-0001" && attrs["model"] == "ZYLA-4.2P-USB3"
        @test attrs["unique_id"] == "AndorSDK3Camera"
        @test attrs["roi_origin"] == 1
        @test (attrs["roi_x"], attrs["roi_y"], attrs["roi_width"], attrs["roi_height"]) == (1, 1, 60, 40)
        @test attrs["sensor_temperature_c"] == -5.0 && attrs["temperature_status"] == "Cooling"
        @test attrs["temperature_fresh"] === true
        @test attrs["phase"] == "idle" && attrs["is_running"] === false
        @test attrs["feature.MultitrackCount"] == 3
        @test attrs["cooling_requested"] === true
        @test isnan(attrs["frame_timeout_s"]) && attrs["last_error"] == ""
        @test AS.sensor_temperature(camera) == (-5.0, "Cooling")

        capture(camera)
        attrs, _, _ = export_state(camera)
        @test attrs["pixel_encoding"] == "Mono16" && attrs["readout_time_s"] == 0.0095
        @test attrs["capture_mode"] == "SINGLE_FRAME" && attrs["trigger_mode"] == "INTERNAL"

        # a temperature that cannot be read is NaN and not fresh; the export does not throw
        inject!(fake; call = :AT_GetFloat, feature = "SensorTemperature", code = 10, times = -1)
        attrs, _, _ = export_state(camera)
        @test isnan(attrs["sensor_temperature_c"]) && attrs["temperature_fresh"] === false
        @test_throws AS.AndorSDK3Error AS.sensor_temperature(camera)
        clear_injections!(fake)

        # it survives save_attributes_and_data and a read back
        mktempdir() do dir
            path = joinpath(dir, "andor.h5")
            attrs, data, children = export_state(camera)
            save_attributes_and_data(path, "Main", attrs, data, children)
            HDF5.h5open(path, "r") do file
                saved = HDF5.attrs(file["Main"])
                @test Set(keys(saved)) == Set(keys(attrs))
                @test saved["serial"] == "TEST-0001"
                @test saved["roi_width"] == 60
                @test saved["sensor_temperature_c"] == -5.0
            end
        end

        # a closed camera exports without a library call
        shutdown(camera)
        n = length(calls(fake))
        attrs, _, _ = export_state(camera)
        @test length(calls(fake)) == n
        @test attrs["phase"] == "closed" && attrs["temperature_fresh"] === false
        @test violations(fake) == String[]
    end

    @testset "The shared panel opens on an initialized camera and makes no library call" begin
        camera, fake = opened()
        n = length(calls(fake))
        figure = gui(camera)
        @test figure !== nothing
        @test length(calls(fake)) == n
        GLMakie.closeall()
        # its menus select the camera's own enum fields
        fig = Figure()
        for (i, field) in enumerate((:capture_mode, :trigger_mode))
            options = [(string(m), m) for m in instances(typeof(getfield(camera, field)))]
            menu = CI.create_menu(fig, 1, i, options, string(getfield(camera, field)), camera, field)
            menu.selection[] = last(options)[2]
            @test getfield(camera, field) == last(options)[2]
        end
        GLMakie.closeall()
        @test violations(fake) == String[]
    end
end

end # module AndorSDK3Tests
