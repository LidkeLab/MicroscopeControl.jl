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

# A fake whose camera delivers at the first poll, on a stand-in clock that stands still: the poll is checked against the
# deadline (every poll is), and no deadline passes however long the machine takes to get there. A test that wants a
# deadline to pass moves the clock itself. Every other fake reads the stand-in clock that steps 1 ms a reading
# (`stepping_clock`), and none reads the real clock, so no test can fail on a slow machine; a clock that stands still
# jumps an hour after some thousands of readings (`still_clock`), so a regression fails at a deadline, never hangs.
function first_poll(cameras...)
    fake = FakeAtCore(cameras...; polls_before_frame = 0)
    fake.clock = still_clock()
    return fake
end

# `is_running` is true exactly in :acquiring, after every operation.
running_invariant(camera) = camera.is_running == (camera.phase === :acquiring)

expected_frame(top, left, height, width; mask = 0xffff) =
    UInt16[pixel_value(top + i - 1, left + j - 1) & mask for i in 1:height, j in 1:width]

# The calls a clean operation makes, as a count: how many injection points it has. Also the calls before it.
function trace_length(f; kwargs...)
    camera, fake = opened(; kwargs...)
    before = length(calls(fake))
    f(camera)
    return length(calls(fake)) - before, before
end

# Runs, when set, just after `use_library!` returns for a fake: the point between the library's initialization and the
# open that a lock released there would leave open to another task.
const AFTER_USE_LIBRARY = Ref{Union{Nothing,Function}}(nothing)
function AS.use_library!(sdk::FakeAtCore)
    invoke(AS.use_library!, Tuple{AS.SDK3Binding}, sdk)
    AFTER_USE_LIBRARY[] === nothing || AFTER_USE_LIBRARY[]()
    return nothing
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
        # the names, matched by prefix: what the libraries build, whatever the sensor or the run
        @test AS.ANDOR_SCRATCH_PREFIXES == ("atdebug", "atdev", "patternout", "andor_pat_temp_")
        mktempdir() do dir
            names = ["atdebug.log", "atdebug-1.log", "atdevregcam.log", "atdevchameleon_GenICam.xml", "patternout.txt",
                     "patternout_text.txt", "andor_pat_temp_ANY_SENSOR_5.xml"]
            for name in [names; "unrelated.log"; "notandor_pat_temp_"]
                write(joinpath(dir, name), "x")
            end
            # a prefix match with the owner as the process's own account finds nothing; a different account, every name
            # but the two that are not the library's
            if Sys.isunix()
                mine = Int(lstat(joinpath(dir, names[1])).uid)
                @test AS.foreign_scratch_files(dir, mine) == Pair{String,Int}[]
                foreign = AS.foreign_scratch_files(dir, mine + 1)
                @test sort([basename(first(p)) for p in foreign]) == sort(names)
                @test all(last(p) == mine for p in foreign)
            end
            # a missing folder is fine
            @test AS.foreign_scratch_files(joinpath(dir, "absent"), 0) == Pair{String,Int}[]
        end

        # the call site: every operation that may open an index refuses, with no library call, whether or not the
        # library is up; the binding supplies the folder and the account, so a temporary folder stands in for /tmp
        if Sys.isunix()
            mktempdir() do dir
                uid = Int(stat(dir).uid)
                fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
                fake.scratch = dir
                fake.uid = uid + 1                    # the files below are "another account's"
                file = joinpath(dir, "andor_pat_temp_SENSOR.xml")
                write(file, "x")
                camera = AndorSDK3Camera(serial = "TEST-A", sdk = fake)
                err = try initialize(camera) catch e e end
                @test err isa ErrorException && occursin(file, err.msg) && occursin("owned by", err.msg)
                @test occursin("uid $uid", err.msg) && occursin("Remove them, or run the cameras from", err.msg)
                @test isempty(calls(fake)) && camera.phase === :closed
                err = try AS.list_cameras(fake) catch e e end
                @test err isa ErrorException && occursin(file, err.msg)
                @test isempty(calls(fake))
                # the files are the process's own: it opens, and a second camera is checked again
                fake.uid = uid
                initialize(camera)
                @test camera.phase === :idle && fake.initialised
                fake.uid = uid + 1                    # one appeared (or changed hands) while the library is up
                other = AndorSDK3Camera(serial = "TEST-B", sdk = fake)
                n = length(calls(fake))
                err = try initialize(other) catch e e end
                @test err isa ErrorException && occursin(file, err.msg)
                @test length(calls(fake)) == n
                @test_throws ErrorException AS.list_cameras(fake)
                @test length(calls(fake)) == n
                fake.uid = uid
                shutdown(camera)
                @test violations(fake) == String[]
            end
        end

        # a 32-bit Julia is refused before any call; the fakes themselves stay portable
        @test_throws ErrorException AS.require_64bit(32)
        @test AS.require_64bit(64) === nothing
        fake = FakeAtCore(zyla_camera())
        fake.bits = 32
        err = try initialize(AndorSDK3Camera(serial = "TEST-0001", sdk = fake)) catch e e end
        @test err isa ErrorException && occursin("32-bit", err.msg)
        @test isempty(calls(fake))
        @test_throws ErrorException AS.list_cameras(fake)
        @test AS.word_size(AS.AtCore()) == Sys.WORD_SIZE && AS.word_size(FakeAtCore()) == 64
        # the real binding looks in /tmp on Linux, and nowhere else
        @test AS.scratch_dir(AS.AtCore()) == (Sys.islinux() ? "/tmp" : nothing)
        # a fake binding with no folder never reaches the check, whatever /tmp holds on this machine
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
        # `getdata` has a second method, the streaming read of `n` frames, on the type as well
        @test which(CI.getdata, Tuple{T,Int}).sig.parameters[2] === T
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
            @test camera.info["firmware_version"] == "1.2.3.4"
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
            @test fake.initialised                 # the library stays up, finalized once at exit
        end

        @testset "a missing serial throws, listing what was found, and gives everything back" begin
            fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
            camera = AndorSDK3Camera(serial = "NOPE", sdk = fake)
            err = try initialize(camera) catch e e end
            @test err isa ErrorException
            @test occursin("no camera with serial NOPE", err.msg)
            @test occursin("TEST-A", err.msg) && occursin("TEST-B", err.msg)
            @test !occursin("libusb", err.msg)          # real cameras opened: this is not the Linux open failure
            @test all(!c.open for c in fake.cameras)
            @test fake.initialised
            @test camera.phase === :closed && camera.handle == -1
            @test violations(fake) == String[]
        end

        @testset "no camera listed at all names the two Linux causes" begin
            fake = FakeAtCore()
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
            err = try initialize(camera) catch e e end
            @test err isa ErrorException
            @test occursin("libusb-1.0-0-dev", err.msg) == Sys.islinux()
            @test occursin("usbfs_memory_mb", err.msg) == Sys.islinux()
            @test fake.initialised
            # only Andor's simulated camera opened: the setup a real camera needs is still unproven
            fake = FakeAtCore(simcam_camera())
            err = try initialize(AndorSDK3Camera(serial = "TEST-0001", sdk = fake)) catch e e end
            @test occursin("SIM-0001", err.msg)
            @test occursin("libusb-1.0-0-dev", err.msg) == Sys.islinux()
            # a camera another program holds does not open either, and is listed with its code; that is the cause, so
            # the setup hint is not offered
            busy = zyla_camera(serial = "TEST-0001")
            busy.open_code = 38
            fake = FakeAtCore(busy, zyla_camera(serial = "TEST-B"))
            err = try initialize(AndorSDK3Camera(serial = "TEST-0001", sdk = fake)) catch e e end
            @test occursin("index 0: AT_Open(\"index 0\") failed: AT_ERR_DEVICEINUSE (38)", err.msg)
            @test occursin("TEST-B", err.msg)
            @test !occursin("libusb", err.msg)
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
            @test other.phase === :closed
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
            @test sets[11] == (:AT_SetEnumString, "TriggerMode")      # first: in External Exposure no exposure is sent
            @test sets[12] == (:AT_SetFloat, "ExposureTime")
            @test [s[2] for s in sets[13:16]] == ["AOIWidth", "AOILeft", "AOIHeight", "AOITop"]
            cam = fake.cameras[1]
            @test cam.features["MultitrackCount"].value == 3
            @test cam.features["ExternalTriggerDelay"].value == 0.5
            @test cam.features["SensorCooling"].value === false     # the caller's feature came after the default
            @test cam.features["PixelReadoutRate"].value == "100 MHz"
            @test camera.feature_values == Dict{String,Pair{String,Any}}(
                "multitrackcount" => ("MultitrackCount" => 3), "externaltriggerdelay" => ("ExternalTriggerDelay" => 0.5),
                "sensorcooling" => ("SensorCooling" => false), "pixelreadoutrate" => ("PixelReadoutRate" => "100 MHz"))
            @test violations(fake) == String[]
        end

        @testset "a feature the camera does not have, and a read-back that differs, throw and roll back" begin
            fake = FakeAtCore(zyla_camera())
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, features = ["NoSuchFeature" => 1])
            err = try initialize(camera) catch e e end
            @test err isa ErrorException && occursin("NoSuchFeature is not implemented", err.msg)
            @test camera.phase === :closed && fake.initialised && !fake.cameras[1].open

            fake = FakeAtCore(zyla_camera())
            cam = fake.cameras[1]
            fake.hook = c -> (c.name === :AT_GetInt && c.feature == "MultitrackCount" && (cam.features["MultitrackCount"].value = 99))
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, features = ["MultitrackCount" => 3])
            err = try initialize(camera) catch e e end
            @test err isa ErrorException && occursin("MultitrackCount", err.msg) && occursin("99", err.msg)
            @test camera.phase === :closed && fake.initialised && !cam.open
            @test violations(fake) == String[]
        end

        @testset "rolls back on a failure at every call, and can be initialized again" begin
            n = let fake = FakeAtCore(zyla_camera())
                initialize(AndorSDK3Camera(serial = "TEST-0001", sdk = fake))
                length(calls(fake))                  # the calls of a clean initialize
            end
            @test n > 20
            for k in 1:n
                fake = FakeAtCore(zyla_camera())
                inject!(fake; nth = k, code = 10)
                camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
                @test_throws Exception initialize(camera)
                @test camera.phase === :closed
                @test camera.handle == -1
                @test running_invariant(camera)
                @test !fake.cameras[1].open
                @test fake.initialised == (k > 1)       # the first call is AT_InitialiseLibrary, which failed
                @test violations(fake) == String[]
                clear_injections!(fake)
                initialize(camera)
                @test camera.phase === :idle
                shutdown(camera)
                @test violations(fake) == String[]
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
        end

        @testset "an image larger than its rows (end padding, metadata on) decodes from the rows" begin
            camera, fake = opened()
            fake.cameras[1].features["MetadataEnable"].value = true      # the camera was changed behind the driver's back
            @test Main.AndorSDK3Fake.image_size(fake.cameras[1]) > Main.AndorSDK3Fake.row_stride(fake.cameras[1]) * 40
            @test capture(camera) == expected_frame(1, 1, 40, 60)
            @test camera.layout.image_size_bytes > camera.layout.stride_bytes * camera.layout.height
            @test camera.phase === :idle && queued_count(fake.cameras[1]) == 0
            @test violations(fake) == String[]
            # an odd number of trailing bytes: only the rows are decoded
            camera, fake = opened()
            fake.cameras[1].size_override = Main.AndorSDK3Fake.row_stride(fake.cameras[1]) * 40 + 1
            @test capture(camera) == expected_frame(1, 1, 40, 60)
            @test violations(fake) == String[]
            # rows that do not fit in the image are refused before anything is queued
            camera, fake = opened()
            fake.cameras[1].size_override = 100 * 40       # fewer bytes than the 40 rows need
            n = length(calls(fake))
            err = try capture(camera) catch e e end
            @test err isa ErrorException && occursin("is more than ImageSizeBytes", err.msg)
            @test !any(c -> c.name in (:AT_QueueBuffer, :AT_Command), calls(fake)[n+1:end])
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
            # end padding on a camera that does not report its row length: the rows are packed, not stretched to fill
            camera.roi = CameraROI(1, 1, 48, 36)
            fake.cameras[1].size_override = 96 * 36 + 72
            @test capture(camera) == expected_frame(1, 1, 36, 48)
            @test camera.layout.stride_bytes == 96
            fake.cameras[1].size_override = 0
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
            @test at((:AT_SetEnumString, "TriggerMode")) < at((:AT_SetFloat, "ExposureTime")) <
                  at((:AT_SetInt, "AOIWidth")) < at((:AT_SetEnumString, "CycleMode")) < at((:AT_SetInt, "FrameCount")) <
                  at((:AT_GetInt, "ImageSizeBytes")) < at((:AT_Flush, "")) < at((:AT_QueueBuffer, "")) <
                  at((:AT_Command, "AcquisitionStart")) < at((:AT_WaitBuffer, ""))
            @test count(==((:AT_Command, "AcquisitionStart")), names) == 1
            polls = [c for c in seq if c.name === :AT_WaitBuffer]
            @test length(polls) == 2                          # one poll found no frame, the next did
            @test all(c -> c.value == 0, polls)               # never a blocking wait
            # Andor's own sequence, even though the fixed cycle ended by itself: stop, then flush
            @test names[end-1:end] == [(:AT_Command, "AcquisitionStop"), (:AT_Flush, "")]
            @test count(==((:AT_Command, "AcquisitionStop")), names) == 1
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
            @test @lock(camera.lock, AS.frame_deadline_s(camera, camera.frame_timeout_s)) == 5.0
            camera.trigger_mode = AS.INTERNAL
            camera.frame_timeout_s = nothing
            # the camera's cycle time (1 / FrameRate = 0.02 s) is longer than exposure plus readout here
            @test @lock(camera.lock, AS.frame_deadline_s(camera, camera.frame_timeout_s)) ≈ 2 * 0.02 + 1
            @test violations(fake) == String[]
        end

        @testset "a deadline stops the camera and throws; the camera is startable again" begin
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
            camera.frame_timeout_s = 60.0                           # a path expected to succeed gets a generous deadline
            @test capture(camera) == expected_frame(1, 1, 40, 60)
            @test violations(fake) == String[]
        end

        @testset "a buffer the library returns that was never queued stops and throws" begin
            camera, fake = opened()
            fake.cameras[1].bogus_address = true
            err = try capture(camera) catch e e end
            @test err isa ErrorException && occursin("has not queued", err.msg)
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
        # the camera delivers at the second poll and the clock advances 1 ms per read, so the deadline (over a second)
        # is never reached by the two polls and the injection by call number lands on the same call in every run,
        # however slow the machine. `longest_wait` is the longest run of polls with nothing between them: a driver that
        # swallowed an injected failure and waits for a frame that was never queued exceeds two and fails, where it
        # would otherwise poll until the deadline.
        longest_wait = Ref(0)
        function still_fake()
            fake = FakeAtCore(zyla_camera())
            ticks = Ref(UInt64(0))
            fake.clock = () -> (ticks[] += UInt64(1_000_000))
            run = Ref(0)
            fake.hook = c -> begin
                run[] = c.name === :AT_WaitBuffer ? run[] + 1 : 0
                longest_wait[] = max(longest_wait[], run[])
            end
            return fake
        end
        n, before = trace_length(capture; fake = still_fake())
        @test n > 25
        camera, fake = opened(fake = still_fake())
        capture(camera)
        names = [(c.name, c.feature) for c in calls(fake)[before+1:end]]
        arrived = findlast(c -> c[1] === :AT_WaitBuffer, names)          # the poll that returned the frame
        @test names[arrived+1:end] == [(:AT_Command, "AcquisitionStop"), (:AT_Flush, "")] && arrived + 2 == n
        @test longest_wait[] == 2
        for k in 1:n
            camera, fake = opened(fake = still_fake())
            inject!(fake; nth = before + k, code = 10)
            longest_wait[] = 0
            err = try capture(camera) catch e e end
            @test err isa Exception
            @test longest_wait[] <= 2
            if k > arrived
                # the frame was read and only its stop failed: that failure is thrown, and the frame is not returned
                @test err isa AS.AndorSDK3Error && err.name == "AT_ERR_CONNECTION"
            end
            if k == arrived + 1
                # the AcquisitionStop failed: the flush still followed, and once it succeeded the buffer was let go
                @test calls(fake)[end].name === :AT_Flush && isempty(camera.buffers)
            end
            @test camera.phase === :idle && running_invariant(camera)
            @test violations(fake) == String[]
            @test queued_count(fake.cameras[1]) == 0 && !fake.cameras[1].acquiring
            # a stop that failed leaves a Zyla refusing the next start until it is stopped: the caller's `abort` does it
            k > arrived && abort(camera)
            @test capture(camera) == expected_frame(1, 1, 40, 60)       # startable again
            @test isempty(camera.buffers)
            @test violations(fake) == String[]
        end
    end

    @testset "Failure: the operation fails and the stop fails too" begin
        camera, fake = opened(frame_timeout_s = 0.05)
        cam = fake.cameras[1]
        cam.never_deliver = true
        inject!(fake; call = :AT_Command, feature = "AcquisitionStop", code = 10, times = -1)
        err = try capture(camera) catch e e end
        @test err isa ErrorException && occursin("no frame within", err.msg)     # the first error is the one thrown
        # the stop did not take; the caller was told
        @test camera.phase === :idle && cam.acquiring
        err = try abort(camera) catch e e end
        @test err isa AS.AndorSDK3Error && err.feature == "AcquisitionStop"
        @test calls(fake)[end].name === :AT_Flush                                # the flush was still made
        clear_injections!(fake)
        abort(camera)
        @test camera.phase === :idle && !cam.acquiring && queued_count(cam) == 0
        @test violations(fake) == String[]
        cam.never_deliver = false
        camera.frame_timeout_s = 60.0
        @test capture(camera) == expected_frame(1, 1, 40, 60)
    end

    @testset "abort" begin
        @testset "on an idle Zyla the stop answers 5 and CameraAcquiring reads false: stopped, and flushed" begin
            camera, fake = opened()
            n = length(calls(fake))
            abort(camera)
            @test [(c.name, c.feature) for c in calls(fake)[n+1:end]] ==
                  [(:AT_Command, "AcquisitionStop"), (:AT_GetBool, "CameraAcquiring"), (:AT_Flush, "")]
            @test camera.phase === :idle && running_invariant(camera)
            @test violations(fake) == String[]
            # on a fresh camera, after a capture, and twice: an idle Zyla never makes abort throw
            capture(camera)
            abort(camera)
            abort(camera)
            @test camera.phase === :idle && violations(fake) == String[]
            # a camera that accepts a stop when idle (the simulated camera) is stopped and flushed with no read
            camera, fake = opened(fake = FakeAtCore(simcam_camera()), serial = "SIM-0001")
            n = length(calls(fake))
            abort(camera)
            @test [(c.name, c.feature) for c in calls(fake)[n+1:end]] ==
                  [(:AT_Command, "AcquisitionStop"), (:AT_Flush, "")]
            @test violations(fake) == String[]
        end

        @testset "a stop answering 5 while CameraAcquiring reads true, or cannot be read, throws the stop's error" begin
            for unreadable in (false, true)
                camera, fake = opened()
                fake.cameras[1].acquiring = true
                inject!(fake; call = :AT_Command, feature = "AcquisitionStop", code = 5)
                unreadable && inject!(fake; call = :AT_GetBool, feature = "CameraAcquiring", code = 10)
                err = try abort(camera) catch e e end
                @test err isa AS.AndorSDK3Error && err.feature == "AcquisitionStop" && err.code == 5
                @test calls(fake)[end].name === :AT_Flush                       # the flush is still made
                @test fake.cameras[1].acquiring && camera.phase === :idle
                abort(camera)
                @test !fake.cameras[1].acquiring && violations(fake) == String[]
            end
        end

        @testset "an acquisition nobody told the driver about is stopped" begin
            camera, fake = opened()
            fake.cameras[1].acquiring = true
            n = length(calls(fake))
            abort(camera)
            @test !fake.cameras[1].acquiring && camera.phase === :idle
            @test [(c.name, c.feature) for c in calls(fake)[n+1:end]] ==
                  [(:AT_Command, "AcquisitionStop"), (:AT_Flush, "")]
            @test violations(fake) == String[]
        end

        @testset "during a capture whose one-frame cycle has ended by itself, the stop is still sent" begin
            fake = FakeAtCore(zyla_camera(); polls_before_frame = 100)
            fake.cameras[1].needs_stop = true          # a library that refuses the next start until the stop
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, frame_timeout_s = 60.0)
            initialize(camera)
            task = Ref{Any}(nothing)
            polled = Ref(0)
            fake.hook = c -> begin
                if c.name === :AT_WaitBuffer
                    polled[] += 1
                    # between two polls: the cycle ends by itself, then the abort runs before the driver polls again
                    polled[] == 3 && (task[] = @async (fake.cameras[1].acquiring = false; abort(camera)))
                end
            end
            err = try capture(camera) catch e e end
            @test err isa ErrorException && occursin("stopped by abort", err.msg)
            wait(task[])
            fake.hook = nothing
            fake.polls_before_frame = 1
            @test capture(camera) == expected_frame(1, 1, 40, 60)
            @test violations(fake) == String[]
        end

        @testset "a stop that fails: the first failure is thrown, and the flush is still made" begin
            camera, fake = opened()
            fake.cameras[1].acquiring = true
            inject!(fake; call = :AT_Command, feature = "AcquisitionStop", code = 10)
            inject!(fake; call = :AT_Flush, code = 5)
            err = try abort(camera) catch e e end
            @test err isa AS.AndorSDK3Error && err.call == "AT_Command" && err.code == 10
            @test calls(fake)[end].name === :AT_Flush
            @test camera.phase === :idle && running_invariant(camera)
            clear_injections!(fake)
            abort(camera)
            @test !fake.cameras[1].acquiring && violations(fake) == String[]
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
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, frame_timeout_s = 60.0)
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
            # the abort's stop is the only one: the start's flush, then the abort's stop and flush; the waiting
            # capture's cleanup finds its acquisition replaced and makes no call
            @test count(==((:AT_Command, "AcquisitionStop")), fresh) == 1
            @test count(==((:AT_Flush, "")), fresh) == 2
            @test fresh[end-1:end] == [(:AT_Command, "AcquisitionStop"), (:AT_Flush, "")]
            @test !fake.cameras[1].acquiring && queued_count(fake.cameras[1]) == 0
            @test violations(fake) == String[]
        end
    end

    @testset "shutdown" begin
        @testset "stops and closes, in order, leaving the library up; again at once; then initialize again" begin
            camera, fake = opened(fake = first_poll(zyla_camera()))
            capture(camera)
            n = length(calls(fake))
            shutdown(camera)
            @test [c.name for c in calls(fake)[n+1:end]] == [:AT_Close]
            @test camera.phase === :closed && camera.handle == -1 && !camera.is_running
            @test fake.initialised
            n = length(calls(fake))
            shutdown(camera)
            @test length(calls(fake)) == n
            initialize(camera)
            @test camera.phase === :idle
            @test capture(camera) == expected_frame(1, 1, 40, 60)
            shutdown(camera)
            @test violations(fake) == String[]
        end

        @testset "an acquiring camera is stopped before it is closed" begin
            camera, fake = opened()
            fake.cameras[1].acquiring = true
            AS.set_phase!(camera, :acquiring)
            n = length(calls(fake))
            shutdown(camera)
            names = [(c.name, c.feature) for c in calls(fake)[n+1:end]]
            @test names == [(:AT_Command, "AcquisitionStop"), (:AT_Flush, ""), (:AT_Close, "")]
            @test camera.phase === :closed && !fake.cameras[1].open && fake.initialised
            @test violations(fake) == String[]
        end

        @testset "each step failing alone and together: the close follows a failed stop, the first failure is \
                  thrown" begin
            # the close fails: the camera stays open with its handle, and a second shutdown retries the close
            camera, fake = opened()
            inject!(fake; call = :AT_Close, code = 10)
            err = try shutdown(camera) catch e e end
            @test err isa AS.AndorSDK3Error && err.call == "AT_Close"
            @test camera.phase === :idle && camera.handle != -1 && fake.initialised
            @test length(AS.open_handles(fake)) == 1 && fake.cameras[1].open
            shutdown(camera)
            @test camera.phase === :closed && camera.handle == -1 && fake.initialised
            @test isempty(AS.open_handles(fake)) && !fake.cameras[1].open
            @test violations(fake) == String[]

            # the stop and the close fail together; the close is not given up on, and the stop's failure is the one thrown
            camera, fake = opened()
            fake.cameras[1].acquiring = true
            AS.set_phase!(camera, :acquiring)
            inject!(fake; call = :AT_Command, feature = "AcquisitionStop", code = 10, times = -1)
            inject!(fake; call = :AT_Close, code = 5, times = -1)
            err = try shutdown(camera) catch e e end
            @test err isa AS.AndorSDK3Error && err.call == "AT_Command" && err.code == 10
            @test any(c -> c.name === :AT_Close, calls(fake))
            @test !any(c -> c.name === :AT_FinaliseLibrary, calls(fake))
            @test camera.phase === :idle && camera.handle != -1       # the close failed too
        end

    end

    @testset "The library is initialized once per process and never finalized while it runs" begin
        # on the real library an AT_InitialiseLibrary after an AT_FinaliseLibrary never returned
        fake = first_poll(zyla_camera())
        @test length(AS.list_cameras(fake)) == 1
        camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
        initialize(camera)
        @test capture(camera) == expected_frame(1, 1, 40, 60)
        shutdown(camera)
        initialize(camera)
        shutdown(camera)
        @test count(c -> c.name === :AT_InitialiseLibrary, calls(fake)) == 1
        @test count(c -> c.name === :AT_FinaliseLibrary, calls(fake)) == 0
        @test fake.initialised && AS.library_state(fake) === :up
        @test violations(fake) == String[]
    end

    @testset "The exit hook finalizes only with no camera open; after it the library is finished for the process" begin
        finalized(fake) = count(c -> c.name === :AT_FinaliseLibrary, calls(fake))
        fake = first_poll(zyla_camera())
        AS.finalise_at_exit(fake)                               # never initialized: nothing to finalize
        @test isempty(calls(fake)) && AS.library_state(fake) === :down

        # a camera still open at exit, never shut down or with a close that failed: the library is left up, and a later
        # exit hook's shutdown still reaches it
        camera, fake = opened(fake = first_poll(zyla_camera()))
        AS.finalise_at_exit(fake)
        @test finalized(fake) == 0 && fake.initialised && AS.library_state(fake) === :up
        inject!(fake; call = :AT_Close, code = 10)
        @test_throws AS.AndorSDK3Error shutdown(camera)
        AS.finalise_at_exit(fake)
        @test finalized(fake) == 0 && fake.initialised
        shutdown(camera)
        @test camera.phase === :closed && calls(fake)[end].name === :AT_Close
        @test violations(fake) == String[]

        # no camera open: one finalize, the last library call; every later use throws, with no library call
        camera, fake = opened(fake = first_poll(zyla_camera()))
        @test capture(camera) == expected_frame(1, 1, 40, 60)
        shutdown(camera)
        AS.finalise_at_exit(fake)
        @test finalized(fake) == 1 && calls(fake)[end].name === :AT_FinaliseLibrary && !fake.initialised
        @test AS.library_state(fake) === :finalized
        n = length(calls(fake))
        for use in (() -> AS.list_cameras(fake), () -> initialize(camera), () -> AS.use_library!(fake))
            err = try use() catch e e end
            @test err isa ErrorException && occursin("finalized at exit", err.msg) &&
                  occursin("cannot be initialized again in this process", err.msg)
        end
        @test camera.phase === :closed && camera.handle == -1
        AS.finalise_at_exit(fake)                               # again: nothing
        @test length(calls(fake)) == n
        @test violations(fake) == String[]

        # a finalize the library refuses is thrown and not retried, and the library is finished all the same
        fake = first_poll(zyla_camera())
        AS.list_cameras(fake)
        inject!(fake; call = :AT_FinaliseLibrary, code = 10)
        err = try AS.finalise_at_exit(fake) catch e e end
        @test err isa AS.AndorSDK3Error && err.call == "AT_FinaliseLibrary"
        AS.finalise_at_exit(fake)
        @test finalized(fake) == 1
        n = length(calls(fake))
        err = try AS.list_cameras(fake) catch e e end
        @test err isa ErrorException && occursin("finalized at exit", err.msg)
        @test length(calls(fake)) == n
    end

    @testset "The exit hook is registered once, for the real library, at its first successful initialization" begin
        # the hooks the driver has registered in this process: closures of its module
        driver_hooks() = [h for h in Base.atexit_hooks if parentmodule(h) === AS]
        @test AS.registers_exit_hook(AS.AtCore())
        before = driver_hooks()
        # a fake registers none, whatever it does
        fake = first_poll(zyla_camera())
        @test !AS.registers_exit_hook(fake)
        AS.list_cameras(fake)
        camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
        initialize(camera); capture(camera); shutdown(camera); initialize(camera); shutdown(camera)
        @test driver_hooks() == before
        # a fake that stands for the real library: none after a failed first initialization, one at the retry, and no
        # more
        fake = first_poll(zyla_camera())
        fake.exit_hook = true
        inject!(fake; call = :AT_InitialiseLibrary, code = 10)
        @test_throws AS.AndorSDK3Error AS.list_cameras(fake)
        @test driver_hooks() == before && AS.library_state(fake) === :down
        camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
        initialize(camera)
        added = [h for h in driver_hooks() if !any(b -> b === h, before)]
        @test length(added) == 1
        capture(camera); shutdown(camera); AS.list_cameras(fake); initialize(camera); shutdown(camera)
        @test length(driver_hooks()) == length(before) + 1
        @test count(c -> c.name === :AT_InitialiseLibrary, calls(fake)) == 2      # the refused one and the retry
        # what was registered is this library's exit hook: run, it finalizes it (and at this process's exit, run again,
        # it does nothing)
        foreach(h -> h(), added)
        @test calls(fake)[end].name === :AT_FinaliseLibrary && AS.library_state(fake) === :finalized
        @test violations(fake) == String[]
    end

    @testset "At exit the driver's hook runs before an application's earlier one, which finds the library \
              finished" begin
        # a separate process, so Julia's own exit runs the hooks, in its own order (newest first)
        script = """
            using MicroscopeControl
            include($(repr(joinpath(@__DIR__, "andor_sdk3_fake.jl"))))
            using .AndorSDK3Fake
            const AS = MicroscopeControl.HardwareImplementations.AndorSDK3
            closed = FakeAtCore(zyla_camera(); polls_before_frame = 0)      # no camera open at exit
            kept = FakeAtCore(zyla_camera(); polls_before_frame = 0)        # a camera left open
            closed.exit_hook = kept.exit_hook = true                        # both stand for the real library
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = kept)
            # the application's own exit hook, registered before the library's first use
            atexit() do
                listed = try AS.list_cameras(closed); "listed" catch e sprint(showerror, e) end
                shut = try shutdown(camera); "closed" catch e sprint(showerror, e) end
                println("listing at exit: ", listed)
                println("shutdown at exit: ", shut)
                for (name, f) in ("closed" => closed, "kept" => kept)
                    println(name, " calls: ", join(callnames(f), " "))
                    println(name, " violations: ", length(violations(f)))
                end
                flush(stdout)
            end
            AS.list_cameras(closed)
            initialize(camera)
            capture(camera)
            """
        mktempdir() do dir
            outfile, errfile = joinpath(dir, "stdout.txt"), joinpath(dir, "stderr.txt")
            cmd = `$(Base.julia_cmd()) --startup-file=no --project=$(Base.active_project()) -e $script`
            process = run(pipeline(ignorestatus(cmd); stdout = outfile, stderr = errfile))
            success(process) || @info "the child process failed" stderr = read(errfile, String)
            @test success(process)
            lines = Dict(String(k) => String(v) for (k, v) in
                         (split(l, ": "; limit = 2) for l in readlines(outfile) if occursin(": ", l)))
            @test occursin("finalized at exit", get(lines, "listing at exit", "")) &&
                  occursin("cannot be initialized again in this process", get(lines, "listing at exit", ""))
            @test get(lines, "shutdown at exit", "") == "closed"
            closed = split(get(lines, "closed calls", ""))
            kept = split(get(lines, "kept calls", ""))
            # with no camera open the library was finalized, as the last call, before the application's hook ran
            @test count(==("AT_InitialiseLibrary"), closed) == 1 && count(==("AT_FinaliseLibrary"), closed) == 1
            @test !isempty(closed) && last(closed) == "AT_FinaliseLibrary"
            # with the camera open it was left up, so the application's shutdown closed the camera
            @test count(==("AT_InitialiseLibrary"), kept) == 1 && !("AT_FinaliseLibrary" in kept)
            @test !isempty(kept) && last(kept) == "AT_Close"
            @test get(lines, "closed violations", "") == "0" && get(lines, "kept violations", "") == "0"
        end
    end

    @testset "Two cameras and list_cameras share the one initialization of the library" begin
        fake = first_poll(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"),
                          zyla_camera(serial = "TEST-C"))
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
        shutdown(a)
        @test capture(b) == expected_frame(1, 1, 40, 60)
        shutdown(b)
        # nothing finalizes the library while the process runs
        @test fake.initialised && count(c -> c.name === :AT_FinaliseLibrary, calls(fake)) == 0
        @test count(c -> c.name === :AT_InitialiseLibrary, calls(fake)) == 1
        @test violations(fake) == String[]

        # listing alone initializes the library and leaves it up; a camera another program holds is listed with its code
        fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
        fake.cameras[2].open_code = 38
        listing = AS.list_cameras(fake)
        @test listing[1].serial == "TEST-A"
        @test listing[2].serial == "" && occursin("AT_ERR_DEVICEINUSE (38)", listing[2].model)
        @test fake.initialised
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
        @test isnan(attrs["frame_timeout_s"])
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

    @testset "The stop: AcquisitionStop, then the flush" begin

        @testset "each finished cycle is stopped, and an abort on the idle camera after them does not throw" begin
            camera, fake = opened(fake = first_poll(zyla_camera()))
            for _ in 1:3                                       # each cycle ends by itself, and the stop follows
                @test capture(camera) == expected_frame(1, 1, 40, 60)
                @test camera.phase === :idle
            end
            abort(camera)
            @test camera.phase === :idle && violations(fake) == String[]
        end

        @testset "a library that wants a finished acquisition stopped before the next start" begin
            camera, fake = opened()
            fake.cameras[1].needs_stop = true
            n = length(calls(fake))
            for _ in 1:3
                @test capture(camera) == expected_frame(1, 1, 40, 60)
            end
            @test count(c -> c.name === :AT_Command && c.feature == "AcquisitionStop", calls(fake)[n+1:end]) == 3
            @test violations(fake) == String[]
        end

        @testset "buffers are kept, not freed, while the library may still hold them" begin
            # the stop's flush fails after a deadline; the start's flush (the first) worked
            camera, fake = opened(frame_timeout_s = 0.05)
            cam = fake.cameras[1]
            cam.never_deliver = true
            inject!(fake; call = :AT_Flush, code = 10, times = -1, skip = 1)
            err = try capture(camera) catch e e end
            @test err isa ErrorException && occursin("no frame within", err.msg)
            @test length(camera.buffers) == 1 && length(camera.queued) == 1
            @test length(cam.input) == 1                                      # the library still holds the address ...
            @test pointer(camera.buffers[1]) == first(cam.input)[1]           # ... and the camera still holds the buffer
            clear_injections!(fake)
            abort(camera)                                                     # a flush that succeeds lets the buffer go
            @test isempty(camera.buffers) && isempty(camera.queued) && queued_count(cam) == 0
            @test violations(fake) == String[]
        end

        @testset "a start lets the buffers go only after its own flush succeeded" begin
            # the stop's flush fails after a deadline (each clock reading is 0.1 s after the last), and so does every
            # flush after it: the next start's flush too. The buffer the library still holds stays rooted throughout.
            camera, fake = opened(frame_timeout_s = 0.05)
            cam = fake.cameras[1]
            cam.never_deliver = true
            now = Ref(UInt64(0))
            fake.clock = () -> (now[] += UInt64(100_000_000))
            inject!(fake; call = :AT_Flush, code = 10, times = -1, skip = 1)
            err = try capture(camera) catch e e end
            @test err isa ErrorException && occursin("no frame within", err.msg)
            held = Set(first.(cam.input))
            @test length(held) == 1 && Set(pointer.(AS.rooted_buffers(fake, camera.handle))) == held
            err = try capture(camera) catch e e end
            @test err isa AS.AndorSDK3Error && err.call == "AT_Flush"
            @test camera.phase === :idle && Set(first.(cam.input)) == held   # the library still holds the address ...
            @test Set(pointer.(AS.rooted_buffers(fake, camera.handle))) == held      # ... and the root the buffer
            clear_injections!(fake)
            abort(camera)                                                     # a flush that succeeds lets it go
            @test isempty(AS.rooted_buffers(fake, camera.handle)) && queued_count(cam) == 0
            @test violations(fake) == String[]
        end

        @testset "a stop whose flush succeeds drops the buffers, from the process root too, the handle still open" begin
            camera, fake = opened(fake = first_poll(zyla_camera()))
            capture(camera)
            @test isempty(camera.buffers) && isempty(camera.queued)
            camera.sequence_length = 1
            for _ in 1:6
                sequence(camera)
                @test getdata(camera) == reshape(expected_frame(1, 1, 40, 60), 40, 60, 1)
            end
            @test camera.phase === :idle && fake.cameras[1].open
            @test isempty(AS.rooted_buffers(fake, camera.handle)) && isempty(AS.kept_for_process(fake))
            @test violations(fake) == String[]
        end

        @testset "a frame shorter than what was queued, and rows that do not fit, are refused" begin
            camera, fake = opened()
            fake.cameras[1].short_return = 8
            err = try capture(camera) catch e e end
            @test err isa ErrorException && occursin("bytes for a frame of", err.msg)
            @test camera.phase === :idle && violations(fake) == String[]
            for (stride, text) in ((100, "too short"), (121, "odd row length"))
                camera, fake = opened()
                fake.cameras[1].stride_override = stride
                n = length(calls(fake))
                err = try capture(camera) catch e e end
                @test err isa ErrorException && occursin(text, err.msg)
                @test !any(c -> c.name in (:AT_QueueBuffer, :AT_Command), calls(fake)[n+1:end])
                @test camera.phase === :idle
            end
        end

        @testset "stop_if_current leaves another acquisition alone" begin
            camera, fake = opened()
            fake.cameras[1].never_deliver = true
            camera.frame_timeout_s = 60.0
            polled = Ref(0)
            task = Ref{Any}(nothing)
            fake.hook = c -> (c.name === :AT_WaitBuffer && (polled[] += 1; polled[] == 2 && (task[] = @async abort(camera))))
            @test_throws ErrorException capture(camera)                       # replaced by the abort
            wait(task[])
            n = length(calls(fake))
            @test AS.stop_if_current!(camera, camera.acquisition_id - 1) === nothing     # a stale identity: no call
            @test length(calls(fake)) == n
            AS.stop_if_current!(camera, camera.acquisition_id)                          # the current one: the stop
            @test [c.name for c in calls(fake)[n+1:end]] == [:AT_Command, :AT_GetBool, :AT_Flush]   # an idle Zyla: 5
            # a closed camera is not touched by a stop, whatever asks for it
            shutdown(camera)
            n = length(calls(fake))
            @test @lock(camera.lock, AS.stop!(camera)) === nothing
            @test length(calls(fake)) == n && camera.phase === :closed && !camera.is_running
            @test violations(fake) == String[]
        end
    end

    @testset "External Exposure: the pulse sets the exposure, so none is sent" begin
        # found with a USB 3 Zyla, SDK3 3.15.30175: ExposureTime is not writable in this mode (AT_SetFloat answers 5)
        sent_exposure(fake, n = 0) =
            count(c -> c.name === :AT_SetFloat && c.feature == "ExposureTime", calls(fake)[n+1:end])
        camera, fake = opened(fake = first_poll(zyla_camera()), trigger_mode = AS.EXTERNAL_EXPOSURE,
                              frame_timeout_s = 5.0)
        cam = fake.cameras[1]
        @test cam.features["TriggerMode"].value == "External Exposure"
        n = length(calls(fake))
        # what the camera reports is read again at every start: here it changes between the two
        for reported in (0.0098304, 0.0123)
            cam.features["ExposureTime"].value = reported
            @test capture(camera) == expected_frame(1, 1, 40, 60)
            @test camera.phase === :idle
            @test camera.exposure_time_actual == reported
        end
        @test sent_exposure(fake, n) == 0
        @test violations(fake) == String[]
        # the trigger mode goes first, so a camera that is already in the mode leaves it before an exposure is sent
        for mode in (AS.INTERNAL, AS.EXTERNAL_EXPOSURE)
            fake = first_poll(zyla_camera())
            fake.cameras[1].features["TriggerMode"].value = "External Exposure"
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, trigger_mode = mode, frame_timeout_s = 5.0)
            initialize(camera)
            @test fake.cameras[1].features["TriggerMode"].value == AS.TRIGGER_MODE_STRINGS[mode]
            @test sent_exposure(fake) == (mode === AS.INTERNAL ? 1 : 0)
            @test capture(camera) == expected_frame(1, 1, 40, 60)
            @test violations(fake) == String[]
        end
        # setexposuretime! says why it cannot, with no library call
        camera, fake = opened(fake = first_poll(zyla_camera()), trigger_mode = AS.EXTERNAL_EXPOSURE)
        n = length(calls(fake))
        err = try setexposuretime!(camera) catch e e end
        @test err isa ErrorException && occursin("comes from the trigger pulse", err.msg)
        @test length(calls(fake)) == n && violations(fake) == String[]
        # leaving the mode, the exposure is sent again
        camera.trigger_mode = AS.INTERNAL
        settriggermode!(camera)
        camera.exposure_time = 0.02
        setexposuretime!(camera)
        @test camera.exposure_time_actual == 0.02 && violations(fake) == String[]
    end

    @testset "setexposuretime! goes by the mode the camera is in, not only the field" begin
        in_mode(msg) = occursin("the camera is in trigger mode \"External Exposure\"", msg) &&
                       occursin("settriggermode!", msg) && occursin("next start", msg)
        no_exposure_set(fake, n) =
            !any(c -> c.name === :AT_SetFloat && c.feature == "ExposureTime", calls(fake)[n+1:end])
        # the field set back by hand: the camera is still in External Exposure
        camera, fake = opened(fake = first_poll(zyla_camera()), trigger_mode = AS.EXTERNAL_EXPOSURE)
        camera.trigger_mode = AS.INTERNAL
        camera.exposure_time = 0.02
        n = length(calls(fake))
        err = try setexposuretime!(camera) catch e e end
        @test err isa ErrorException && in_mode(err.msg)
        @test no_exposure_set(fake, n) && violations(fake) == String[]
        @test camera.trigger_mode === AS.INTERNAL && camera.exposure_time == 0.02         # the request is kept
        # the next start sends the trigger mode first, then the exposure
        @test capture(camera) == expected_frame(1, 1, 40, 60)
        @test fake.cameras[1].features["ExposureTime"].value == 0.02 && violations(fake) == String[]
        # a settriggermode! the camera refused: the camera is still in External Exposure
        camera, fake = opened(fake = first_poll(zyla_camera()), trigger_mode = AS.EXTERNAL_EXPOSURE)
        camera.trigger_mode = AS.INTERNAL
        inject!(fake; call = :AT_SetEnumString, feature = "TriggerMode", code = 5)
        @test_throws ErrorException settriggermode!(camera)
        n = length(calls(fake))
        err = try setexposuretime!(camera) catch e e end
        @test err isa ErrorException && in_mode(err.msg)
        @test no_exposure_set(fake, n) && violations(fake) == String[]
        # and once the mode is sent, the exposure is
        settriggermode!(camera)
        camera.exposure_time = 0.03
        setexposuretime!(camera)
        @test camera.exposure_time_actual == 0.03 && violations(fake) == String[]
    end

    @testset "initialize reads the requested trigger mode once, for the trigger and the exposure" begin
        # the field changes while the trigger mode is read back (the panel edits it from another task)
        for (asked, edited) in ((AS.EXTERNAL_EXPOSURE, AS.INTERNAL), (AS.INTERNAL, AS.EXTERNAL_EXPOSURE))
            fake = first_poll(zyla_camera())
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, trigger_mode = asked, exposure_time = 0.025,
                                     frame_timeout_s = 5.0)
            edits = Ref(0)
            fake.hook = c -> (c.name === :AT_GetEnumIndex && c.feature == "TriggerMode" && edits[] == 0 &&
                              (edits[] += 1; camera.trigger_mode = edited))
            err = try initialize(camera); nothing catch e e end
            fake.hook = nothing
            @test err === nothing && edits[] == 1
            cam = fake.cameras[1]
            @test cam.features["TriggerMode"].value == AS.TRIGGER_MODE_STRINGS[asked]
            # External Exposure asked: no exposure sent; Internal asked: the exposure asked for was sent
            @test cam.features["ExposureTime"].value == (asked === AS.INTERNAL ? 0.025 : 0.01)
            @test camera.phase === :idle && violations(fake) == String[]
        end
    end

    @testset "The Zyla profile answers as the real camera did; the simulated profile keeps the old answers" begin
        # found with a USB 3 Zyla, SDK3 3.15.30175
        camera, fake = opened(fake = first_poll(zyla_camera()))
        h = camera.handle
        cam = fake.cameras[1]
        @test AS.AT_Command(fake, h, "AcquisitionStop") == 5                 # idle: refused
        cam.features["TriggerMode"].value = "External Exposure"
        @test AS.AT_SetFloat(fake, h, "ExposureTime", 0.02) == 5             # not writable in External Exposure
        @test length(violations(fake)) == 1
        cam.features["TriggerMode"].value = "Internal"
        empty!(fake.violations)
        capture(camera)
        @test AS.AT_Command(fake, h, "AcquisitionStart") == 0
        out = Ref(Cint(0))
        cam.acquiring = false                                                # a fixed cycle ends by itself ...
        @test AS.AT_GetBool(fake, h, "CameraAcquiring", out) == 0 && out[] == 1     # ... and still reads acquiring
        empty!(fake.violations)
        @test AS.AT_Command(fake, h, "AcquisitionStart") == 5                # refused until the stop
        @test AS.AT_Command(fake, h, "AcquisitionStop") == 0
        @test AS.AT_GetBool(fake, h, "CameraAcquiring", out) == 0 && out[] == 0
        # the simulated camera: stop on idle succeeds, nothing stays acquiring, a second start succeeds
        fake = first_poll(simcam_camera())
        camera = AndorSDK3Camera(serial = "SIM-0001", sdk = fake)
        initialize(camera)
        h = camera.handle
        cam = fake.cameras[1]
        @test AS.AT_Command(fake, h, "AcquisitionStop") == 0
        @test AS.AT_SetEnumString(fake, h, "TriggerMode", "External Exposure") == 0
        @test AS.AT_SetFloat(fake, h, "ExposureTime", 0.02) == 0
        @test AS.AT_SetEnumString(fake, h, "TriggerMode", "Internal") == 0
        # by the raw calls: a start, its one frame delivered, and a second start with no stop between
        size = AS.get_int(fake, h, "ImageSizeBytes")
        buffer = Vector{UInt8}(undef, size)
        GC.@preserve buffer begin
            @test AS.AT_QueueBuffer(fake, h, pointer(buffer), size) == 0
            @test AS.AT_Command(fake, h, "AcquisitionStart") == 0
            deliver!(cam)
            @test !cam.acquiring && length(cam.output) == 1
            @test AS.AT_GetBool(fake, h, "CameraAcquiring", out) == 0 && out[] == 0
            @test AS.AT_Command(fake, h, "AcquisitionStart") == 0
            @test AS.AT_Command(fake, h, "AcquisitionStop") == 0 && AS.AT_Flush(fake, h) == 0
        end
        @test capture(camera) isa Matrix{UInt16}
        @test capture(camera) isa Matrix{UInt16}
        @test violations(fake) == String[]
    end

    @testset "a trigger mode that did not take" begin
        camera, fake = opened()
        cam = fake.cameras[1]
        fake.hook = c -> (c.name === :AT_GetEnumIndex && c.feature == "TriggerMode" && (cam.features["TriggerMode"].value = "Software"))
        err = try settriggermode!(camera) catch e e end
        @test err isa ErrorException && occursin("TriggerMode set to \"Internal\" but the camera reports \"Software\"", err.msg)
    end

    @testset "shutdown while capture waits, from another task" begin
        fake = FakeAtCore(zyla_camera(); polls_before_frame = 1000)
        camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, frame_timeout_s = 60.0)
        initialize(camera)
        task = Ref{Any}(nothing)
        polled = Ref(0)
        fake.hook = c -> (c.name === :AT_WaitBuffer && (polled[] += 1;
                          polled[] == 3 && (task[] = @async(try shutdown(camera) catch e e end))))
        err = try capture(camera) catch e e end
        @test err isa ErrorException && occursin("stopped by abort or shutdown", err.msg)
        @test fetch(task[]) === nothing                                   # shutdown itself succeeded
        @test camera.phase === :closed && camera.handle == -1 && !camera.is_running
        @test fake.initialised && !fake.cameras[1].open
        # the waiter made no call on the closed camera: the shutdown's close is the last call
        @test calls(fake)[end].name === :AT_Close
        @test violations(fake) == String[]
        # and the object can be initialized and used again
        fake.hook = nothing
        fake.polls_before_frame = 1
        initialize(camera)
        @test capture(camera) == expected_frame(1, 1, 40, 60)
        shutdown(camera)
        @test violations(fake) == String[]

        # the same, with the shutdown's flush failing: the close still follows
        fake = FakeAtCore(zyla_camera(); polls_before_frame = 1000)
        camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, frame_timeout_s = 60.0)
        initialize(camera)
        cam = fake.cameras[1]
        polled = Ref(0)
        inject!(fake; call = :AT_Flush, code = 10, times = -1, skip = 1)
        fake.hook = c -> begin
            if c.name === :AT_WaitBuffer
                polled[] += 1
                polled[] == 3 && (task[] = @async(try shutdown(camera) catch e e end))
            end
        end
        outcome = Ref{Any}(nothing)
        outcome[] = (try capture(camera) catch e e end)
        outcome[] = (outcome[], fetch(task[]))
        err, result = outcome[]
        @test err isa ErrorException && occursin("stopped by abort or shutdown", err.msg)
        @test result isa AS.AndorSDK3Error && result.call == "AT_Flush"      # the shutdown's first failure
        @test camera.phase === :closed && isempty(camera.buffers)             # the close that followed let the buffer go
        # the fake notes that the close came with a buffer still queued: the flush that would have emptied it failed
        @test violations(fake) == ["AT_Close called with 1 buffer(s) still queued"]
    end

    @testset "Ownership of the library and of handles follows the library, through failures" begin
        @testset "a failed close is thrown; the camera keeps its handle and its record, and discovery never reopens the index" begin
            fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
            a = AndorSDK3Camera(serial = "TEST-A", sdk = fake, unique_id = "a")
            b = AndorSDK3Camera(serial = "TEST-B", sdk = fake, unique_id = "b")
            initialize(a)
            initialize(b)
            inject!(fake; call = :AT_Close, code = 10)
            err = try shutdown(a) catch e e end
            @test err isa AS.AndorSDK3Error && err.call == "AT_Close"
            @test a.phase === :idle && a.handle != -1
            @test [h.index for h in AS.open_handles(fake)] == [0, 1] && fake.cameras[1].open
            n = length(calls(fake))
            @test [r.serial for r in AS.list_cameras(fake)] == ["TEST-A", "TEST-B"]       # from the records
            err = try initialize(AndorSDK3Camera(serial = "TEST-A", sdk = fake, unique_id = "a2")) catch e e end
            @test err isa ErrorException && occursin("already open in this process", err.msg)
            @test !any(c -> c.name === :AT_Open, calls(fake)[n+1:end])
            shutdown(a)                                                                      # the retry closes it
            @test a.phase === :closed && a.handle == -1 && !fake.cameras[1].open
            @test [h.index for h in AS.open_handles(fake)] == [1]
            initialize(a)
            shutdown(a)
            shutdown(b)
            @test fake.initialised && violations(fake) == String[]
        end

        @testset "a buffer the library may write into stays alive after the camera is dropped, until a flush \
                  succeeds" begin
            # one helper per case, so nothing in this frame holds the camera or a buffer
            function running(fake)
                camera = AndorSDK3Camera(serial = "TEST-A", sdk = fake, sequence_length = 200)
                initialize(camera)
                sequence(camera)
                getdata(camera, 3)                                    # buffers come back and are queued again
                deliver!(fake.cameras[1], 5)                          # frames written and not yet read
                return [WeakRef(b) for b in camera.buffers], camera.handle
            end
            fake = FakeAtCore(zyla_camera(serial = "TEST-A"))
            fake.polls_before_frame = 0
            refs, handle = running(fake)
            GC.gc(true); GC.gc(true)
            held = Set(first.(vcat(fake.cameras[1].input, fake.cameras[1].output)))
            @test length(held) == length(refs) == 50                  # the ring, every buffer queued again
            # every address the library holds is a buffer that is still alive, and still in the root
            alive = [r.value for r in refs if r.value !== nothing]
            @test Set(pointer.(alive)) == held
            @test Set(pointer.(AS.rooted_buffers(fake, handle))) == held
            @test violations(fake) == String[]

            # a stop whose flush fails keeps them, and so does a close, failed or not: only a flush that succeeds lets a
            # queued buffer go (M3 p.31 names `AT_WaitBuffer` and `AT_Flush`, not `AT_Close`). After a close that
            # succeeded they are kept for the life of the process, apart from the handle's number, which the next open
            # may be given
            function strand(fail_close::Bool)
                fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
                other = AndorSDK3Camera(serial = "TEST-B", sdk = fake, unique_id = "b")
                initialize(other)                                     # keeps the library up
                camera = AndorSDK3Camera(serial = "TEST-A", sdk = fake, frame_timeout_s = 0.05)
                initialize(camera)
                fake.cameras[1].never_deliver = true
                inject!(fake; call = :AT_Flush, code = 10, times = -1, skip = 1)       # the stop's flush fails
                try capture(camera) catch end
                ref = WeakRef(camera.buffers[1])
                handle = camera.handle
                fail_close && inject!(fake; call = :AT_Close, code = 10)
                try shutdown(camera) catch end
                clear_injections!(fake)
                return ref, handle, fake, other
            end
            for fail_close in (false, true)
                ref, handle, fake, other = strand(fail_close)
                GC.gc(true); GC.gc(true)
                @test fake.cameras[1].open == fail_close
                @test ref.value !== nothing
                if fail_close
                    @test length(AS.rooted_buffers(fake, handle)) == 1 && isempty(AS.kept_for_process(fake))
                else
                    @test isempty(AS.rooted_buffers(fake, handle))
                    @test length(AS.kept_for_process(fake)) == 1 && only(AS.kept_for_process(fake)) === ref.value
                    # the next open is given the same number, and its flushes let none of them go
                    fake.reuse_handles = true
                    fake.cameras[1].never_deliver = false
                    fake.clock = still_clock()
                    again = AndorSDK3Camera(serial = "TEST-A", sdk = fake, unique_id = "again")
                    initialize(again)
                    @test again.handle == handle
                    @test capture(again) == expected_frame(1, 1, 40, 60)
                    shutdown(again)
                    GC.gc(true)
                    @test ref.value !== nothing && only(AS.kept_for_process(fake)) === ref.value
                end
            end
        end

        @testset "a probe that cannot be closed is thrown, and the library stays up" begin
            two() = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
            fake = two()
            inject!(fake; call = :AT_Close, code = 10)                        # index 0, opened only to look at it
            camera = AndorSDK3Camera(serial = "TEST-B", sdk = fake)
            err = try initialize(camera) catch e e end
            @test err isa AS.AndorSDK3Error && err.call == "AT_Close"
            @test camera.phase === :closed && camera.handle == -1
            @test isempty(AS.open_handles(fake)) && fake.initialised
            fake = two()
            inject!(fake; call = :AT_Close, code = 10)
            err = try AS.list_cameras(fake) catch e e end
            @test err isa AS.AndorSDK3Error && err.call == "AT_Close"
            @test isempty(AS.open_handles(fake)) && fake.initialised
        end

        @testset "a close that fails while initialize is undone: the cause is what is thrown" begin
            fake = FakeAtCore(zyla_camera())
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, features = ["NoSuchFeature" => 1])
            inject!(fake; call = :AT_Close, code = 10, times = -1)
            err = try initialize(camera) catch e e end
            @test err isa ErrorException && occursin("NoSuchFeature", err.msg)
            # the close failed: the camera is open as far as the library is concerned, and `shutdown` retries it
            @test camera.phase === :idle && camera.handle != -1
            @test length(AS.open_handles(fake)) == 1 && fake.initialised
            clear_injections!(fake)
            shutdown(camera)
            @test camera.phase === :closed && camera.handle == -1
            @test isempty(AS.open_handles(fake)) && fake.initialised && violations(fake) == String[]
        end

        @testset "list_cameras and initialize: a code at every call, then the next use works" begin
            two() = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
            # a close that fails leaves the handle open in the library (tested above); the other calls leave nothing behind
            keepers(trace) = [k for (k, name) in enumerate(trace) if name !== :AT_Close]
            listed = let fake = two()
                AS.list_cameras(fake)
                callnames(fake)
            end
            started = let fake = two()
                initialize(AndorSDK3Camera(serial = "TEST-B", sdk = fake))
                callnames(fake)
            end
            for k in keepers(listed)
                fake = two()
                inject!(fake; nth = k, code = 10)
                try AS.list_cameras(fake) catch end
                @test violations(fake) == String[]
                @test fake.initialised == (k > 1)           # the first call is AT_InitialiseLibrary, which failed
                @test all(!c.open for c in fake.cameras) && isempty(AS.open_handles(fake))
                clear_injections!(fake)
                @test [r.index for r in AS.list_cameras(fake)] == [0, 1]
                @test fake.initialised && violations(fake) == String[]
            end
            for k in keepers(started)
                fake = two()
                inject!(fake; nth = k, code = 10)
                camera = AndorSDK3Camera(serial = "TEST-B", sdk = fake)
                try initialize(camera) catch end
                @test camera.phase in (:closed, :idle) && running_invariant(camera)
                @test violations(fake) == String[]
                clear_injections!(fake)
                camera.phase === :closed && initialize(camera)
                shutdown(camera)
                @test camera.phase === :closed
                @test [r.index for r in AS.list_cameras(fake)] == [0, 1]
                @test fake.initialised && all(!c.open for c in fake.cameras) && isempty(AS.open_handles(fake))
                @test violations(fake) == String[]
            end
        end

        @testset "two initializes, and a listing beside an initialize, never open one index twice" begin
            fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
            fake.hook = c -> yield()                                           # a task switch at every library call
            a1 = AndorSDK3Camera(serial = "TEST-A", sdk = fake, unique_id = "a1")
            a2 = AndorSDK3Camera(serial = "TEST-A", sdk = fake, unique_id = "a2")
            b = AndorSDK3Camera(serial = "TEST-B", sdk = fake, unique_id = "b")
            tasks = [@async(try initialize(a1); :ok catch e e end), @async(try initialize(a2); :ok catch e e end),
                     @async(AS.list_cameras(fake)), @async(try initialize(b); :ok catch e e end)]
            results = fetch.(tasks)
            @test count(==(:ok), results[[1, 2]]) == 1
            loser = results[1] === :ok ? results[2] : results[1]
            @test loser isa ErrorException && occursin("already open in this process", loser.msg)
            @test results[4] === :ok
            @test results[3] isa Vector && [r.index for r in results[3]] == [0, 1]
            @test violations(fake) == String[]
            fake.hook = nothing
            foreach(shutdown, (a1, a2, b))
            @test fake.initialised && violations(fake) == String[]
        end
    end

    @testset "The frame's deadline is checked and fixed before the start" begin
        camera, fake = opened()
        for bad in (NaN, Inf, -1.0, 0.0)
            camera.frame_timeout_s = bad
            n = length(calls(fake))
            @test_throws ArgumentError capture(camera)
            @test length(calls(fake)) == n && camera.phase === :idle
        end
        camera.frame_timeout_s = nothing
        cam = fake.cameras[1]
        cam.features["FrameRate"].value = 1.0                                  # one frame a second: the cycle is long
        # the deadline uses the rate the start read (`refresh_actuals!`, after its last write), with no read of its own
        n = length(calls(fake))
        @test !(@lock(camera.lock, AS.frame_deadline_s(camera, camera.frame_timeout_s)) ≈ 2 * 1.0 + 1)
        @test length(calls(fake)) == n
        @lock camera.lock AS.refresh_actuals!(camera)
        @test @lock(camera.lock, AS.frame_deadline_s(camera, camera.frame_timeout_s)) ≈ 2 * 1.0 + 1
        cam.features["FrameRate"].value = 100.0
        camera.exposure_time = 0.5
        setexposuretime!(camera)
        @test @lock(camera.lock, AS.frame_deadline_s(camera, camera.frame_timeout_s)) ≈ 2 * (camera.exposure_time_actual + camera.readout_time_s) + 1
        @test violations(fake) == String[]
    end

    @testset "Features the driver owns are refused everywhere, and exports follow what was set" begin
        camera, fake = opened(features = ["MultitrackCount" => 3])
        n = length(calls(fake))
        for name in AS.OWNED_FEATURES
            @test_throws ArgumentError AS.setfeature!(camera, name, 1)
        end
        @test_throws ArgumentError AS.setfeature!(camera, "VerticallyCentreAOI", true)
        @test length(calls(fake)) == n                                         # refused with no library call
        @test_throws ArgumentError AndorSDK3Camera(serial = "x", features = Dict("MultitrackCount" => 3))
        # a name pushed into the vector after construction is refused when the camera is initialized
        fake2 = FakeAtCore(zyla_camera())
        late = AndorSDK3Camera(serial = "TEST-0001", sdk = fake2)
        push!(late.features, "AOIHBin" => 2)
        @test_throws ArgumentError initialize(late)
        @test late.phase === :closed && fake2.initialised && violations(fake2) == String[]
        # what the camera was told afterwards is what is exported
        @test AS.setfeature!(camera, "MultitrackCount", 4) == 4
        @test AS.setfeature!(camera, "ExternalTriggerDelay", 0.25) == 0.25
        attrs, _, _ = export_state(camera)
        @test attrs["feature.MultitrackCount"] == 4 && attrs["feature.ExternalTriggerDelay"] == 0.25
        @test violations(fake) == String[]
    end

    @testset "The fixed cycle is read back; an explicit region is refused as the setter refuses it" begin
        camera, fake = opened()
        cam = fake.cameras[1]
        fake.hook = c -> (c.name === :AT_GetInt && c.feature == "FrameCount" && (cam.features["FrameCount"].value = 2))
        err = try capture(camera) catch e e end
        @test err isa ErrorException && occursin("FrameCount", err.msg) && occursin("2", err.msg)
        @test camera.phase === :idle && !any(c -> c.feature == "AcquisitionStart", calls(fake))
        fake.hook = c -> (c.name === :AT_GetEnumIndex && c.feature == "CycleMode" && (cam.features["CycleMode"].value = "Continuous"))
        err = try capture(camera) catch e e end
        @test err isa ErrorException && occursin("CycleMode", err.msg) && occursin("Continuous", err.msg)
        @test camera.phase === :idle && !any(c -> c.feature == "AcquisitionStart", calls(fake))
        @test violations(fake) == String[]

        for bad in (CameraROI(3, 4, -1, 10), CameraROI(1, 1, 0, 10), CameraROI(1, 1, 10, 0), CameraROI(55, 1, 10, 10))
            fake = FakeAtCore(zyla_camera())
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, roi = bad)
            @test_throws ArgumentError initialize(camera)
            @test camera.phase === :closed && fake.initialised && camera.roi.width == bad.width
            @test violations(fake) == String[]
        end
        fake = FakeAtCore(zyla_camera())                                       # the documented unset region is the sensor
        camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, roi = CameraROI(1, 1, 0, 0))
        initialize(camera)
        @test (camera.roi.width, camera.roi.height) == (60, 40)
    end

    @testset "What the camera reports is read after the last setting" begin
        fake = FakeAtCore(zyla_camera())
        cam = fake.cameras[1]
        # the exposure the camera will use changes when the region is sent, the last setting (the sensor's timing is
        # coupled)
        fake.hook = c -> (c.name === :AT_SetInt && c.feature == "AOITop" &&
                          (cam.features["ExposureTime"].value = 0.0123))
        camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
        initialize(camera)
        @test camera.exposure_time == 0.01 && camera.exposure_time_actual == 0.0123
        cam.features["ExposureTime"].value = 0.02
        capture(camera)
        @test camera.exposure_time_actual == 0.0123
        fake.hook = nothing

    end

    @testset "The registry lock is held across every open, close, initialise and finalise" begin
        lifecycle = (:AT_InitialiseLibrary, :AT_FinaliseLibrary, :AT_Open, :AT_Close)
        recorded = (lifecycle..., :AT_GetInt)
        held = Pair{Symbol,Bool}[]
        fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
        # `DeviceCount` is read between the library's initialization and the opens, which is no lifecycle call but the
        # lock must be held there as well
        fake.hook = c -> (c.name in lifecycle || (c.name === :AT_GetInt && c.feature == "DeviceCount")) &&
                         push!(held, c.name => islocked(AS.REGISTRY_LOCK))
        b = AndorSDK3Camera(serial = "TEST-B", sdk = fake)
        initialize(b)                                        # a probe opened and closed, then the camera opened
        AS.list_cameras(fake)                                # B is held, A is probed
        shutdown(b)                                          # the camera's own close
        bad = AndorSDK3Camera(serial = "TEST-A", sdk = fake, features = ["NoSuchFeature" => 1])
        @test_throws ErrorException initialize(bad)          # the close that undoes an initialize
        a = AndorSDK3Camera(serial = "TEST-A", sdk = fake)
        initialize(a)
        AS.close_held!(a)                                    # called on its own
        AS.finalise_at_exit(fake)                            # the exit hook's finalize
        @test Set(first.(held)) == Set(recorded) && count(==(:AT_Close), first.(held)) >= 4
        @test count(==(:AT_GetInt), first.(held)) >= 4
        @test all(last, held)
        @test violations(fake) == String[]
    end

    @testset "initialize and list_cameras hold the registry lock from the library's initialization through the \
              open" begin
        # what the exit hook of another thread does is take the lock and finalize. `AFTER_USE_LIBRARY` runs it as
        # `use_library!` returns: where the lock would be free if the library were initialized before the entry point
        # took it (its own lock around `find_camera!` alone would not cover that point). The probe only tries the lock,
        # so it cannot block; `ran` shows it fired.
        for entry in (initialize, AS.list_cameras)
            fake = first_poll(zyla_camera())
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
            took = Ref(false)
            ran = Ref(0)
            AFTER_USE_LIBRARY[] = () -> begin
                ran[] += 1
                fetch(Threads.@spawn begin
                    if trylock(AS.REGISTRY_LOCK)
                        try
                            took[] = true
                            AS.finalise_at_exit(fake)
                        finally
                            unlock(AS.REGISTRY_LOCK)
                        end
                    end
                end)
            end
            err = try
                entry === initialize ? initialize(camera) : AS.list_cameras(fake)
                nothing
            catch e
                e
            finally
                AFTER_USE_LIBRARY[] = nothing
            end
            @test ran[] == 1                                 # the probe ran, once, through the fake's own seam
            @test !took[]
            @test err === nothing
            @test !any(c -> c.name === :AT_FinaliseLibrary, calls(fake))
            if entry === initialize
                @test camera.phase === :idle && AS.library_state(fake) === :up && fake.initialised
                @test capture(camera) == expected_frame(1, 1, 40, 60)
                shutdown(camera)
            end
            @test violations(fake) == String[]
        end
    end

    @testset "A closed handle's number, reused by another open, is not erased from the record" begin
        fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
        fake.reuse_handles = true                            # the library hands the number it just freed to the next open
        a = AndorSDK3Camera(serial = "TEST-A", sdk = fake, unique_id = "a")
        b = AndorSDK3Camera(serial = "TEST-B", sdk = fake, unique_id = "b")
        initialize(a)
        opener = Ref{Any}(nothing)
        # the close has happened in the library and is not yet recorded: a second camera's initialize starts here
        fake.after_hook = name -> if name === :AT_Close && opener[] === nothing
            opener[] = @async(try initialize(b); :ok catch e e end)
            for _ in 1:5
                yield()
            end
        end
        shutdown(a)
        fake.after_hook = nothing
        @test fetch(opener[]) === :ok
        @test b.phase === :idle && fake.cameras[2].open
        @test [h.handle for h in AS.open_handles(fake)] == [b.handle]      # not erased with a's
        @test fake.cameras[1].open == false
        # nothing about b is stale: it shuts down on its own handle
        shutdown(b)
        @test isempty(AS.open_handles(fake)) && fake.initialised
        @test violations(fake) == String[]

        # the same while a failed initialize is undone: the close that rolls it back is the one the other open meets
        fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
        fake.reuse_handles = true
        a = AndorSDK3Camera(serial = "TEST-A", sdk = fake, unique_id = "a", features = ["NoSuchFeature" => 1])
        b = AndorSDK3Camera(serial = "TEST-B", sdk = fake, unique_id = "b")
        opener = Ref{Any}(nothing)
        fake.after_hook = name -> if name === :AT_Close && opener[] === nothing
            opener[] = @async(try initialize(b); :ok catch e e end)
            for _ in 1:5
                yield()
            end
        end
        @test_throws ErrorException initialize(a)
        fake.after_hook = nothing
        @test fetch(opener[]) === :ok
        @test a.phase === :closed && b.phase === :idle && fake.cameras[2].open && !fake.cameras[1].open
        @test [h.handle for h in AS.open_handles(fake)] == [b.handle]
        shutdown(b)
        @test isempty(AS.open_handles(fake)) && fake.initialised
        @test violations(fake) == String[]
    end

    @testset "Names the driver owns are refused as the library reads them: spaces and case ignored" begin
        # the literal spellings, not derived from OWNED_FEATURES: Andor's own example writes "AOI Width"
        spellings = ["AOI Width", "AOI Left", "AOI Height", "AOI Top", "AOI HBin", "AOI VBin", "AOI Binning", "aoihbin",
                     "AOIHBIN", "aoi hbin", " AOIHBin ", "Exposure Time", "exposuretime", "Frame Rate", "Frame Count",
                     "Cycle Mode", "Trigger Mode", "Accumulate Count", "Metadata Enable", "Vertically Centre AOI",
                     "verticallycentreaoi"]
        camera, fake = opened()
        n = length(calls(fake))
        for name in spellings
            @test_throws ArgumentError AndorSDK3Camera(serial = "x", features = [name => 1])
            @test_throws ArgumentError AS.setfeature!(camera, name, 1)
            other = FakeAtCore(zyla_camera())
            late = AndorSDK3Camera(serial = "TEST-0001", sdk = other)
            push!(late.features, name => 1)
            @test_throws ArgumentError initialize(late)
            @test !any(c -> c.feature == name, calls(other))               # the name never reached the library
            @test late.phase === :closed && other.initialised
        end
        @test length(calls(fake)) == n
        # a name that is not an owned one under that reading is not refused as owned: the camera answers instead (and
        # reads "Multitrack Count" as it reads "MultitrackCount")
        @test AS.setfeature!(camera, "Multitrack Count", 2) == 2
        err = try AS.setfeature!(camera, "Multitrack Counts", 2) catch e e end
        @test err isa ErrorException && occursin("not implemented", err.msg)
        @test violations(fake) == String[]
    end

    @testset "The scratch check skips an entry that is not there, and follows a link as the library does" begin
        if !Sys.isunix()
            @test_skip false
        else
            mktempdir() do root
                mine = Int(stat(root).uid)
                links = joinpath(root, "links")
                mkdir(links)
                symlink(joinpath(root, "nothing-here"), joinpath(links, "atdev-dangling"))     # a link to nothing: no file
                own = joinpath(root, "own-file")
                write(own, "x")
                symlink(own, joinpath(links, "atdebug-own"))
                @test AS.foreign_scratch_files(links, mine) == Pair{String,Int}[]
                # to an account other than the file's owner, the file behind the link is another account's
                @test AS.foreign_scratch_files(links, mine + 1) == [joinpath(links, "atdebug-own") => mine]
                @test AS.foreign_scratch_files(joinpath(root, "absent"), mine) == Pair{String,Int}[]
            end
        end
    end

    @testset "The checks run before the library is loaded" begin
        fake = FakeAtCore(zyla_camera())
        fake.bits = 32
        @test_throws ErrorException initialize(AndorSDK3Camera(serial = "TEST-0001", sdk = fake))
        @test isempty(fake.events)
        if Sys.isunix()
            mktempdir() do dir
                uid = Int(stat(dir).uid)
                write(joinpath(dir, "atdebug.log"), "x")
                fake = FakeAtCore(zyla_camera(), zyla_camera(serial = "TEST-B"))
                fake.scratch, fake.uid = dir, uid + 1                           # another account's file
                @test_throws ErrorException initialize(AndorSDK3Camera(serial = "TEST-0001", sdk = fake))
                @test isempty(fake.events)
                fake.uid = uid
                camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
                initialize(camera)
                @test fake.events == [:load]                                    # loaded once the checks passed
                other = AndorSDK3Camera(serial = "TEST-B", sdk = fake)
                initialize(other)
                @test fake.events == [:load]                                    # the library is up: not loaded again
                shutdown(camera)
                shutdown(other)
            end
        end
    end

    @testset "A deadline that comes out infinite is refused before the start" begin
        camera, fake = opened()
        fake.cameras[1].features["FrameRate"].value = 1e-308           # a period of 1e308 s: twice that overflows
        n = length(calls(fake))
        err = try capture(camera) catch e e end
        @test err isa ErrorException && occursin("no usable deadline", err.msg) && occursin("frame_timeout_s", err.msg)
        @test !any(c -> c.name === :AT_QueueBuffer || c.feature == "AcquisitionStart", calls(fake)[n+1:end])
        @test camera.phase === :idle && running_invariant(camera) && violations(fake) == String[]
        @test_throws ErrorException @lock(camera.lock, AS.frame_deadline_s(camera, camera.frame_timeout_s))
        camera.frame_timeout_s = 60.0                                  # the caller's own deadline still works
        @test capture(camera) == expected_frame(1, 1, 40, 60)
    end

    @testset "The wait uses the deadline fixed before the start, on the binding's monotonic clock" begin
        # the caller changes frame_timeout_s while the camera starts: this capture keeps the deadline it was given
        camera, fake = opened(frame_timeout_s = 60.0)
        fake.hook = c -> (c.name === :AT_Command && c.feature == "AcquisitionStart" && (camera.frame_timeout_s = 1e-9))
        @test capture(camera) == expected_frame(1, 1, 40, 60)
        fake.hook = nothing
        # the wait reads the clock the binding gives it: forty seconds a look, and a 60 s deadline is over at the
        # second look, however little real time has passed
        camera, fake = opened(frame_timeout_s = 60.0)
        fake.cameras[1].never_deliver = true
        now = Ref(UInt64(0))
        fake.clock = () -> (now[] += UInt64(40_000_000_000))
        t = time()
        err = try capture(camera) catch e e end
        @test err isa ErrorException && occursin("no frame within 60.0 s", err.msg)
        @test time() - t < 30 && count(c -> c.name === :AT_WaitBuffer, calls(fake)) <= 3
        @test camera.phase === :idle && violations(fake) == String[]
    end

    @testset "The libusb hint is not offered when the only real camera is held by another program" begin
        busy = zyla_camera(serial = "TEST-0001")
        busy.open_code = 38
        for cameras in ((busy,), (simcam_camera(), busy))
            fake = FakeAtCore(cameras...)
            err = try initialize(AndorSDK3Camera(serial = "TEST-0001", sdk = fake)) catch e e end
            @test err isa ErrorException && occursin("AT_ERR_DEVICEINUSE (38)", err.msg)
            @test !occursin("libusb", err.msg)
            @test violations(fake) == String[]
        end
    end

    @testset "Elapsed time is the difference of unsigned readings; the shipped clock is monotonic" begin
        @test abs(Int128(AS.clock_ns(AS.AtCore())) - Int128(time_ns())) < 10^9     # not the wall clock, which is 1.8e18 ns
        @test AS.elapsed_ns(UInt64(5), typemax(UInt64) - UInt64(4)) === UInt64(10)
        camera, fake = opened(frame_timeout_s = 1.0)
        # the clock wraps between the start and the first look, two seconds later
        reading = Ref(typemax(UInt64) - UInt64(1_000_000_000))
        fake.clock = () -> (now = reading[]; reading[] += UInt64(2_000_000_000); now)
        err = try capture(camera) catch e e end
        @test err isa ErrorException && occursin("no frame within 1.0 s", err.msg)
        @test camera.phase === :idle && violations(fake) == String[]
    end

    @testset "A deadline is whole nanoseconds: a frame seen at exactly the deadline is in time" begin
        # 0.9375 s is exactly 937_500_000 ns, and in seconds 937_500_000 * 1e-9 is 0.9375000000000001: a frame seen at
        # the deadline is accepted, one a nanosecond after it is not, and no frame by the deadline ends the wait there
        for (at, frame, ok) in ((937_500_000, true, true), (937_500_001, true, false), (937_500_000, false, false))
            camera, fake = opened(frame_timeout_s = 0.9375, fake = FakeAtCore(zyla_camera(); polls_before_frame = 10^9))
            now = Ref(UInt64(0))
            fake.clock = still_clock(now)
            fake.hook = c -> c.name === :AT_WaitBuffer && (now[] = UInt64(at); frame && deliver!(fake.cameras[1], 1))
            if ok
                @test capture(camera) == expected_frame(1, 1, 40, 60)
            else
                err = try capture(camera) catch e e end
                @test err isa ErrorException && occursin("no frame within 0.9375 s", err.msg)
                @test count(c -> c.name === :AT_WaitBuffer, calls(fake)) == 1
            end
            @test camera.phase === :idle && violations(fake) == String[]
        end
        # a sleep between polls is the poll interval, clipped to the time left, and none once it is up
        camera, fake = opened()
        now = Ref(UInt64(0))
        fake.clock = still_clock(now)
        deadline = AS.FrameDeadline(camera, 0.9375)
        @test AS.nap_s(camera, deadline) == AS.POLL_INTERVAL_S
        now[] = UInt64(937_250_000)
        @test AS.nap_s(camera, deadline) ≈ 0.00025
        now[] = UInt64(937_500_000)
        @test AS.nap_s(camera, deadline) == 0.0
        # an infinite timeout is never reached
        forever = AS.FrameDeadline(camera, Inf)
        @test forever.timeout_ns == typemax(UInt64) && AS.in_time(forever, forever.started + UInt64(10)^18)
    end

    @testset "A feature has one record, under its last spelling" begin
        camera, fake = opened(features = ["PixelReadoutRate" => "100 MHz"])
        @test AS.setfeature!(camera, "pixel readout rate", "280 MHz") == "280 MHz"
        attributes = export_state(camera)[1]
        @test attributes["feature.pixel readout rate"] == "280 MHz"
        @test !haskey(attributes, "feature.PixelReadoutRate")              # no stale value beside the current one
        @test count(k -> startswith(k, "feature."), keys(attributes)) == 1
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

    @testset "Round 6: one snapshot of the request, the Neo binning, discovery's failures, fresh reports" begin
        @testset "capture checks and sends the one set of values it read at its start" begin
            camera, fake = opened()
            cam = fake.cameras[1]
            edited = Ref(false)
            fake.hook = c -> if c.name === :AT_GetFloatMin && c.feature == "ExposureTime" && !edited[]
                edited[] = true                       # the panel's menu and the caller edit the fields mid-start
                camera.trigger_mode = AS.EXTERNAL
                camera.exposure_time = 0.02
                camera.roi = CameraROI(5, 6, 10, 12)
            end
            @test capture(camera) == expected_frame(1, 1, 40, 60)       # sent: the full sensor, as asked at the start
            @test cam.features["TriggerMode"].value == "Internal"
            @test cam.features["ExposureTime"].value == 0.01
            @test (cam.features["AOIWidth"].value, cam.features["AOIHeight"].value) == (60, 40)
            @test camera.trigger_mode === AS.EXTERNAL && camera.exposure_time == 0.02    # the request is never overwritten
            @test violations(fake) == String[]
        end

        @testset "a model with AOIBinning and not AOIHBin/AOIVBin is set to 1x1 and read back" begin
            neo = zyla_camera()
            delete!(neo.features, "AOIHBin")
            delete!(neo.features, "AOIVBin")
            neo.features["AOIBinning"] = Main.AndorSDK3Fake.feature_enum(["1x1", "2x2", "4x4"], "2x2"; locked = true)
            camera, fake = opened(fake = FakeAtCore(neo))
            @test neo.features["AOIBinning"].value == "1x1"
            @test_throws ArgumentError AS.setfeature!(camera, "AOIBinning", "2x2")
            @test_throws ArgumentError AS.setfeature!(camera, "AOI Binning", "2x2")
            @test violations(fake) == String[]
        end

        @testset "discovery names the call that failed, and a failed close does not replace the first failure" begin
            fake = FakeAtCore(zyla_camera())
            inject!(fake; call = :AT_GetString, feature = "SerialNumber", code = 17, times = -1)
            listing = AS.list_cameras(fake)
            @test occursin("AT_GetString(\"SerialNumber\") failed: AT_ERR_COMM (17)", listing[1].model)
            @test !occursin("could not open", listing[1].model)
            err = try initialize(AndorSDK3Camera(serial = "TEST-0001", sdk = fake)) catch e e end
            @test err isa ErrorException && occursin("AT_GetString(\"SerialNumber\") failed: AT_ERR_COMM (17)", err.msg)
            @test fake.initialised && violations(fake) == String[]

            fake = FakeAtCore(zyla_camera())
            inject!(fake; call = :AT_GetInt, feature = "DeviceCount", code = 17)
            err = try AS.list_cameras(fake) catch e e end
            @test err isa AS.AndorSDK3Error && err.call == "AT_GetInt" && err.code == 17
            @test fake.initialised

            # an index's read failure, then a failed close of that probe: the read failure is thrown
            fake = FakeAtCore(zyla_camera())
            inject!(fake; call = :AT_GetString, feature = "SerialNumber", code = 17)
            inject!(fake; call = :AT_Close, code = 10)
            err = try AS.list_cameras(fake) catch e e end
            @test err isa AS.AndorSDK3Error && err.feature == "SerialNumber" && err.code == 17
            @test fake.initialised
            # index 0's read failure, then a failed close of index 1's probe: index 0's failure is thrown
            fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
            inject!(fake; call = :AT_GetString, feature = "SerialNumber", code = 17)
            inject!(fake; call = :AT_Close, code = 10, skip = 1)           # index 0's close succeeds, index 1's fails
            err = try AS.list_cameras(fake) catch e e end
            @test err isa AS.AndorSDK3Error && err.feature == "SerialNumber" && err.code == 17
            @test fake.initialised
        end

        @testset "setfeature! and capture refresh what the camera reports after their last write" begin
            camera, fake = opened()
            cam = fake.cameras[1]
            fake.hook = c -> begin
                c.name === :AT_SetEnumString && c.feature == "PixelReadoutRate" && (cam.features["ReadoutTime"].value = 0.1)
                c.name === :AT_SetEnumString && c.feature == "SimplePreAmpGainControl" &&
                    (cam.features["PixelEncoding"].value = "Mono12")
            end
            AS.setfeature!(camera, "PixelReadoutRate", "100 MHz")
            AS.setfeature!(camera, "SimplePreAmpGainControl", "11-bit (low noise) or 12-bit (low noise)")
            attrs, _, _ = export_state(camera)
            @test attrs["readout_time_s"] == 0.1 && attrs["pixel_encoding"] == "Mono12"
            fake.hook = c -> c.name === :AT_SetInt && c.feature == "FrameCount" && (cam.features["ReadoutTime"].value = 0.2)
            capture(camera)
            @test camera.readout_time_s == 0.2
            @test violations(fake) == String[]
        end

        @testset "the capture docstring promises nothing about an interrupt" begin
            text = string(Base.Docs.doc(Base.Docs.Binding(CI, :capture), Tuple{AndorSDK3Camera}))
            @test occursin("stops the acquisition too", text) && !occursin("interrupt", text)
        end
    end
end


# --- sequence, streaming and live ---------------------------------------------------------------------------------
# Frame `k` of an acquisition (counted from 0 since its start) is the sensor's pixels plus `k`, so the order of frames
# shows in their content.
stamped(k, top, left, height, width; mask = 0xffff) =
    UInt16[(pixel_value(top + i - 1, left + j - 1) + UInt16(k)) & mask for i in 1:height, j in 1:width]
stack_of(ks, top, left, height, width; mask = 0xffff) =
    cat((stamped(k, top, left, height, width; mask) for k in ks)...; dims = 3)
full_stack(ks; kwargs...) = stack_of(ks, 1, 1, 40, 60; kwargs...)

# What a call list says, after the first `n` calls.
since(fake, n) = [(c.name, c.feature) for c in calls(fake)[n+1:end]]

# A byte vector that checks every index, under `@inbounds` too: a decode that reached past its end throws `BoundsError`
# instead of reading memory it does not own.
struct CheckedBytes <: AbstractVector{UInt8}
    data::Vector{UInt8}
end
Base.size(b::CheckedBytes) = size(b.data)
Base.getindex(b::CheckedBytes, i::Int) = (checkbounds(b.data, i); b.data[i])

# A camera for sequences: `polls` is how many polls of the output queue pass before the fake camera delivers a frame
# (0: a frame at every poll; a huge number: only `deliver!` delivers).
function streaming(; frames = 20, polls = 0, rate = nothing, cam = zyla_camera(), kwargs...)
    fake = FakeAtCore(cam; polls_before_frame = polls)
    camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, sequence_length = frames, frame_rate = rate; kwargs...)
    initialize(camera)
    return camera, fake
end

@testset "Andor SDK3: sequence, streaming and live (fake atcore)" begin

    @testset "The ring has half a second of frames, at least 8, never more than the sequence" begin
        @test AS.ring_size(100, 50.0) == 25
        @test AS.ring_size(100, 4.0) == 8
        @test AS.ring_size(100, 1000.0) == 100
        @test AS.ring_size(3, 50.0) == 3
        @test AS.ring_size(1, NaN) == 1
        @test AS.ring_size(100, NaN) == 8
        @test AS.ring_size(100, 17.0) == 9
    end

    @testset "frame_rate is a keyword with a default, checked at construction" begin
        @test AndorSDK3Camera(serial = "TEST-0001").frame_rate === nothing
        @test AndorSDK3Camera(serial = "TEST-0001", frame_rate = 25).frame_rate === 25.0
        for bad in (0, -1, NaN, Inf)
            @test_throws ArgumentError AndorSDK3Camera(serial = "TEST-0001", frame_rate = bad)
        end
        camera = AndorSDK3Camera(serial = "TEST-0001")
        @test isnan(camera.frame_rate_actual) && isempty(camera.pending)
        @test camera.frames_read == 0 && camera.frames_delivered == 0
    end

    @testset "sequence" begin
        @testset "the call order, the ring, and getdata(camera): every frame once, in order, then the stop" begin
            camera, fake = streaming(frames = 20, rate = 10.0)       # a ring of 8 for 20 frames
            n = length(calls(fake))
            @test sequence(camera) === nothing
            names = since(fake, n)
            at(x) = findfirst(==(x), names)
            @test at((:AT_SetEnumString, "TriggerMode")) < at((:AT_SetFloat, "ExposureTime")) <
                  at((:AT_SetInt, "AOIWidth")) < at((:AT_SetEnumString, "CycleMode")) < at((:AT_SetInt, "FrameCount")) <
                  at((:AT_SetFloat, "FrameRate")) < at((:AT_GetInt, "ImageSizeBytes")) < at((:AT_Flush, "")) <
                  at((:AT_QueueBuffer, "")) < at((:AT_Command, "AcquisitionStart"))
            @test count(==((:AT_QueueBuffer, "")), names) == 8
            @test names[end] == (:AT_Command, "AcquisitionStart")
            @test !any(c -> c[1] === :AT_WaitBuffer, names)
            cam = fake.cameras[1]
            @test cam.features["CycleMode"].value == "Fixed" && cam.features["FrameCount"].value == 20
            @test cam.features["FrameRate"].value == 10.0 && camera.frame_rate_actual == 10.0
            @test camera.frame_rate === 10.0                                      # the request is not overwritten
            @test camera.phase === :acquiring && camera.is_running && running_invariant(camera)
            @test camera.capture_mode === AS.SEQUENCE
            @test length(camera.buffers) == 8 && length(camera.queued) == 8
            @test all(b -> UInt(pointer(b)) % 8 == 0, camera.buffers)
            m = length(calls(fake))
            stack = getdata(camera)
            @test stack isa Array{UInt16,3} && size(stack) == (40, 60, 20)
            @test stack == full_stack(0:19)
            @test camera.frames_read == 20 && camera.frames_delivered == 20 && isempty(camera.pending)
            got = since(fake, m)
            polls = [c for c in calls(fake)[m+1:end] if c.name === :AT_WaitBuffer]
            @test all(c -> c.value == 0, polls)                                   # never a blocking wait
            @test count(==((:AT_QueueBuffer, "")), got) == 12                     # 20 frames, 8 queued before the start
            @test got[end-1:end] == [(:AT_Command, "AcquisitionStop"), (:AT_Flush, "")]
            @test count(==((:AT_Command, "AcquisitionStop")), got) == 1
            @test !any(==((:AT_Command, "AcquisitionStart")), got)
            @test camera.phase === :idle && running_invariant(camera) &&
                  isempty(camera.buffers) && isempty(camera.queued)
            @test queued_count(cam) == 0 && !cam.acquiring
            @test violations(fake) == String[]
        end

        @testset "a sequence that fits the ring is queued whole, before the start, and never queued again" begin
            # the default rate is the maximum, 100 Hz
            camera, fake = streaming(frames = 6)
            n = length(calls(fake))
            sequence(camera)
            @test camera.frame_rate_actual == 100.0 && fake.cameras[1].features["FrameRate"].value == 100.0
            @test count(==((:AT_QueueBuffer, "")), since(fake, n)) == 6
            stack = getdata(camera)
            @test stack == full_stack(0:5)
            @test count(==((:AT_QueueBuffer, "")), since(fake, n)) == 6
            @test violations(fake) == String[]
        end

        @testset "half a second of frames: the ring follows the rate the camera settled on" begin
            camera, fake = streaming(frames = 100)                                 # 100 Hz: 50 buffers
            n = length(calls(fake))
            sequence(camera)
            @test count(==((:AT_QueueBuffer, "")), since(fake, n)) == 50
            @test getdata(camera) == stack_of(0:99, 1, 1, 40, 60)
            @test violations(fake) == String[]
        end

        @testset "a region, odd width and padded rows, in a sequence" begin
            camera, fake = streaming(frames = 11, rate = 10.0)
            camera.roi = CameraROI(11, 5, 37, 20)
            sequence(camera)
            @test camera.layout.stride_bytes == 80 && camera.layout.width == 37
            stack = getdata(camera)
            @test size(stack) == (20, 37, 11) && stack == stack_of(0:10, 5, 11, 20, 37)
            @test violations(fake) == String[]
        end

        @testset "Mono12 and Mono12Packed sequences" begin
            for (encoding, mask) in (("Mono12", 0x0fff), ("Mono12Packed", 0x0fff))
                camera, fake = streaming(frames = 10, rate = 10.0, features = ["PixelEncoding" => encoding])
                # an odd width ends a packed row on a lone pixel
                camera.roi = CameraROI(3, 2, 37, 9)
                sequence(camera)
                @test camera.layout.encoding == encoding
                @test getdata(camera) == stack_of(0:9, 2, 3, 9, 37; mask)
                @test violations(fake) == String[]
            end
        end

        @testset "every start sends every setting: nothing is cached" begin
            camera, fake = streaming(frames = 4)
            sequence(camera); abort(camera)
            camera.exposure_time = 0.02
            camera.roi = CameraROI(5, 6, 20, 10)
            camera.sequence_length = 3
            camera.frame_rate = 20.0
            sequence(camera)
            cam = fake.cameras[1]
            @test cam.features["ExposureTime"].value == 0.02 && cam.features["AOIWidth"].value == 20
            @test cam.features["FrameCount"].value == 3 && cam.features["FrameRate"].value == 20.0
            @test camera.frame_rate_actual == 20.0
            @test getdata(camera) == stack_of(0:2, 6, 5, 10, 20)
            @test violations(fake) == String[]
        end

        @testset "the edited capture_mode field does not change what is running" begin
            camera, fake = streaming(frames = 5)
            sequence(camera)
            camera.capture_mode = AS.LIVE                         # the shared panel's menu writes this field
            camera.sequence_length = 99
            @test getdata(camera) == full_stack(0:4)
            @test violations(fake) == String[]
        end

        @testset "refusals before any library call: a start outside :idle, no frames, an external trigger with no \
                  timeout" begin
            camera, fake = streaming(frames = 4)
            n = length(calls(fake))
            camera.sequence_length = 0
            @test_throws ArgumentError sequence(camera)
            camera.sequence_length = 4
            camera.trigger_mode = AS.EXTERNAL
            err = try sequence(camera) catch e e end
            @test err isa ArgumentError && occursin("frame_timeout_s", err.msg)
            @test length(calls(fake)) == n && camera.phase === :idle
            camera.trigger_mode = AS.INTERNAL
            sequence(camera)
            for start in (sequence, live, capture)
                err = try start(camera) catch e e end
                @test err isa ErrorException && occursin("call `abort` first", err.msg)
            end
            abort(camera)
            shutdown(camera)
            err = try sequence(camera) catch e e end
            @test err isa ErrorException && occursin("not initialized", err.msg)
            @test violations(fake) == String[]
        end

        @testset "an encoding that is not decoded is refused before anything is queued" begin
            camera, fake = streaming(frames = 4, features = ["PixelEncoding" => "Mono32"])
            n = length(calls(fake))
            err = try sequence(camera) catch e e end
            @test err isa ErrorException && occursin("Mono32", err.msg)
            @test !any(c -> c.name in (:AT_QueueBuffer, :AT_Command), calls(fake)[n+1:end])
            @test camera.phase === :idle && violations(fake) == String[]
        end

        @testset "a row too short for the width is refused before the start" begin
            camera, fake = streaming(frames = 4)
            fake.cameras[1].stride_override = 10                  # a row of 10 bytes cannot hold 60 pixels
            err = try sequence(camera) catch e e end
            @test err isa ErrorException && occursin("too short", err.msg)
            @test camera.phase === :idle
        end
    end

    @testset "frame_rate" begin
        @testset "nothing asks for the maximum, a request is checked against the range, a bad one is not sent" begin
            camera, fake = streaming(frames = 4)
            n = length(calls(fake))
            sequence(camera); abort(camera)
            @test camera.frame_rate_actual == 100.0
            names = since(fake, n)
            @test (:AT_GetFloatMax, "FrameRate") in names
            camera.frame_rate = 200.0
            n = length(calls(fake))
            err = try sequence(camera) catch e e end
            @test err isa ArgumentError && occursin("frame_rate 200.0 Hz is outside", err.msg)
            @test !any(==((:AT_SetFloat, "FrameRate")), since(fake, n)) && camera.phase === :idle
            camera.frame_rate = 0.5
            @test_throws ArgumentError sequence(camera)
            camera.frame_rate = 40.0
            sequence(camera)
            @test camera.frame_rate_actual == 40.0
            abort(camera)
            @test violations(fake) == String[]
        end

        @testset "a camera that does not take the rate is read, not written; an external trigger sets nothing" begin
            camera, fake = streaming(frames = 4, rate = 10.0)
            fake.cameras[1].features["FrameRate"].readonly = true
            n = length(calls(fake))
            sequence(camera)
            @test !any(==((:AT_SetFloat, "FrameRate")), since(fake, n)) && camera.frame_rate_actual == 50.0
            @test getdata(camera) == full_stack(0:3)
            camera, fake = streaming(frames = 4, rate = 10.0, trigger_mode = AS.EXTERNAL, frame_timeout_s = 5.0)
            n = length(calls(fake))
            sequence(camera)
            names = since(fake, n)
            @test !any(c -> c == (:AT_SetFloat, "FrameRate") || c == (:AT_IsWritable, "FrameRate"), names)
            @test camera.frame_rate_actual == 50.0 && camera.frame_rate === 10.0
            @test getdata(camera) == full_stack(0:3)
            @test violations(fake) == String[]
        end

        @testset "frame_rate_actual is what the camera reports at every start: capture and live too" begin
            camera, fake = streaming(frames = 4)
            cam = fake.cameras[1]
            sequence(camera); abort(camera)
            @test camera.frame_rate_actual == 100.0
            for start in (capture, live)
                # the camera's rate moves with the settings a start sends: the start reads it after the last of them
                fake.hook = c -> c.name === :AT_SetEnumString && c.feature == "CycleMode" &&
                                 (cam.features["FrameRate"].value = 33.0)
                start(camera)
                fake.hook = nothing
                @test camera.frame_rate_actual == 33.0 && camera.frame_rate === nothing
                start === live && abort(camera)
                cam.features["FrameRate"].value = 50.0
            end
            @test violations(fake) == String[]
        end

        @testset "a camera with no FrameRate: NaN, and a ring of 8" begin
            cam = zyla_camera()
            delete!(cam.features, "FrameRate")
            camera, fake = streaming(cam = cam, frames = 30)
            n = length(calls(fake))
            sequence(camera)
            @test isnan(camera.frame_rate_actual)
            @test count(==((:AT_QueueBuffer, "")), since(fake, n)) == 8
            @test getdata(camera) == full_stack(0:29)
            @test violations(fake) == String[]
        end

        @testset "FrameRate implemented and not readable: NaN, a deadline from exposure and readout, and every start \
                  delivers" begin
            cam = zyla_camera()
            push!(cam.unreadable, "FrameRate")
            camera, fake = streaming(cam = cam, frames = 3)
            fake.clock = still_clock()
            @test capture(camera) == stamped(0, 1, 1, 40, 60)
            @test isnan(camera.frame_rate_actual)
            @test camera.frame_deadline_s == 2 * (camera.exposure_time_actual + camera.readout_time_s) + 1
            sequence(camera)
            @test isnan(camera.frame_rate_actual)
            @test getdata(camera) == full_stack(0:2)
            live(camera)
            @test getlastframe(camera) == stamped(0, 1, 1, 40, 60)
            abort(camera)
            @test !any(c -> c.name === :AT_GetFloat && c.feature == "FrameRate", calls(fake))
            @test violations(fake) == String[]
        end

        @testset "export_state reports the request and the rate the camera settled on" begin
            camera, fake = streaming(frames = 4)
            attrs, _, _ = export_state(camera)
            @test isnan(attrs["frame_rate_requested"]) && attrs["frame_rate_actual"] == 50.0       # read at initialize
            camera.frame_rate = 25.0
            sequence(camera)
            attrs, _, _ = export_state(camera)
            @test attrs["frame_rate_requested"] == 25.0 && attrs["frame_rate_actual"] == 25.0
            @test attrs["capture_mode"] == "SEQUENCE" && attrs["phase"] == "acquiring" && attrs["is_running"] === true
            mktempdir() do dir
                path = joinpath(dir, "andor.h5")
                save_attributes_and_data(path, "Main", attrs, nothing, Dict{String,Any}())
                HDF5.h5open(path, "r") do file
                    @test HDF5.attrs(file["Main"])["frame_rate_actual"] == 25.0
                end
            end
            abort(camera)
        end
    end

    @testset "getdata(camera, n): bundles while the sequence runs" begin
        @testset "the next n frames, every frame once, the sequence still running" begin
            camera, fake = streaming(frames = 12, rate = 10.0)
            sequence(camera)
            first = getdata(camera, 5)
            @test first isa Array{UInt16,3} && first == full_stack(0:4)
            @test camera.phase === :acquiring && camera.is_running && camera.frames_delivered == 5
            second = getdata(camera, 5)
            @test second == full_stack(5:9)
            n = length(calls(fake))
            err = try getdata(camera, 3) catch e e end                       # two remain
            @test err isa ErrorException && occursin("asked for 3 frames and 2", err.msg)
            @test length(calls(fake)) == n && camera.phase === :acquiring     # refused with no call and no stop
            m = length(calls(fake))
            third = getdata(camera, 2)
            @test third == full_stack(10:11)
            # the last frame was read: the driver stopped the acquisition there, once
            @test camera.phase === :idle && !camera.is_running && camera.frames_delivered == 12
            @test since(fake, m)[end-1:end] == [(:AT_Command, "AcquisitionStop"), (:AT_Flush, "")]
            @test !fake.cameras[1].acquiring && queued_count(fake.cameras[1]) == 0 && isempty(camera.buffers)
            m = length(calls(fake))
            # every frame delivered: an empty stack
            for _ in 1:2
                rest = getdata(camera)
                @test size(rest) == (40, 60, 0) && rest isa Array{UInt16,3}
            end
            @test length(calls(fake)) == m && camera.frames_read == 12
            abort(camera)                                                         # drops the finished sequence
            err = try getdata(camera) catch e e end
            @test err isa ErrorException && occursin("the camera is idle", err.msg)
            @test violations(fake) == String[]
        end

        @testset "frames not delivered at the last frame stay readable until the next start or abort" begin
            camera, fake = streaming(frames = 10, rate = 10.0, polls = 10^9)
            cam = fake.cameras[1]
            sequence(camera)
            # 8 in the ring, 2 in the camera's memory
            deliver!(cam, 10)
            @test getlastframe(camera) == stamped(7, 1, 1, 40, 60)                # one ring's worth
            @test getlastframe(camera) == stamped(9, 1, 1, 40, 60)                # the last frame: the driver stops
            @test camera.phase === :idle && !camera.is_running && !cam.acquiring && queued_count(cam) == 0
            @test length(camera.pending) == 10
            m = length(calls(fake))
            @test getdata(camera, 4) == full_stack(0:3)                           # no library call: they are held
            @test getdata(camera) == full_stack(4:9)
            @test size(getdata(camera)) == (40, 60, 0) && length(calls(fake)) == m
            # the next start drops what was not delivered
            sequence(camera)
            deliver!(cam, 3)
            @test getlastframe(camera) == stamped(2, 1, 1, 40, 60)
            abort(camera)
            @test isempty(camera.pending) && camera.completed_id == 0
            err = try getdata(camera, 1) catch e e end
            @test err isa ErrorException && occursin("the camera is idle", err.msg)
            # shutdown drops them too
            camera, fake = streaming(frames = 2, rate = 10.0)
            sequence(camera)
            @test getdata(camera, 1) == full_stack(0:0)
            @test getlastframe(camera) == stamped(1, 1, 1, 40, 60)
            @test camera.phase === :idle && length(camera.pending) == 1
            shutdown(camera)
            @test isempty(camera.pending) && camera.completed_id == 0
            @test violations(fake) == String[]
        end

        @testset "the next start drops a finished sequence's undelivered frames before its first library call" begin
            camera, fake = streaming(frames = 6, rate = 10.0, polls = 10^9)
            fake.clock = still_clock()
            cam = fake.cameras[1]
            sequence(camera)
            deliver!(cam, 6)
            @test getlastframe(camera) == stamped(5, 1, 1, 40, 60)                # the last frame: the driver stops
            @test getdata(camera, 2) == full_stack(0:1)
            @test camera.phase === :idle && length(camera.pending) == 4           # frames 2 to 5, not delivered
            # the next sequence's frames are its own, by their stamps: 0, 1, 2, not the last sequence's 2, 3, 4
            sequence(camera)
            @test isempty(camera.pending) && camera.completed_id == 0
            deliver!(cam, 6)
            @test getdata(camera, 3) == full_stack(0:2)
            @test getdata(camera) == full_stack(3:5)
            @test violations(fake) == String[]
        end

        @testset "a start refused for its arguments keeps a finished sequence's frames" begin
            # no frame count, an external trigger with no frame_timeout_s, a frame_timeout_s that is not a positive
            # number: each is refused before the drop and before any library call, and the frames stay readable
            camera, fake = streaming(frames = 4, rate = 10.0, polls = 10^9)
            cam = fake.cameras[1]
            sequence(camera)
            deliver!(cam, 4)
            @test getlastframe(camera) == stamped(3, 1, 1, 40, 60)                # the last frame: the driver stops
            @test getdata(camera, 1) == full_stack(0:0)
            n = length(calls(fake))
            camera.sequence_length = 0
            @test_throws ArgumentError sequence(camera)
            camera.sequence_length = 4
            camera.trigger_mode = AS.EXTERNAL
            @test_throws ArgumentError sequence(camera)
            camera.trigger_mode = AS.INTERNAL
            camera.frame_timeout_s = -1.0
            @test_throws ArgumentError capture(camera)
            camera.frame_timeout_s = nothing
            @test length(calls(fake)) == n && camera.phase === :idle && length(camera.pending) == 3
            @test getdata(camera) == full_stack(1:3)
            @test violations(fake) == String[]
            # live on a camera with no SoftwareTrigger (the simulated profile)
            fake = FakeAtCore(simcam_camera(); polls_before_frame = 10^9)
            camera = AndorSDK3Camera(serial = "SIM-0001", sdk = fake, sequence_length = 2)
            initialize(camera)
            sequence(camera)
            deliver!(fake.cameras[1], 2)
            @test size(getlastframe(camera)) == (36, 48) && camera.phase === :idle
            n = length(calls(fake))
            err = try live(camera) catch e e end
            @test err isa ErrorException && occursin("SoftwareTrigger", err.msg) && length(calls(fake)) == n
            @test size(getdata(camera)) == (36, 48, 2)
            @test violations(fake) == String[]
        end

        @testset "a start that fails leaves no earlier frame readable, and nothing in another shape" begin
            # A 40 x 60 sequence ends with frames held; the next start asks for 20 x 30 and fails: at the layout read,
            # at the deadline (a reported rate that gives none, after the layout is read), at the flush or at the third
            # queuing of the ring (the last steps before the commit), or at the start command (after the commit). No
            # earlier frame is readable afterwards; until the commit the driver's state is the last start's, no
            # AcquisitionStart is sent and what was queued is given back; and the next start delivers its own frames
            # in its own shape.
            for step in (:layout, :deadline, :flush, :queue, :start)
                camera, fake = streaming(frames = 6, rate = 10.0, polls = 10^9)
                fake.clock = still_clock()
                cam = fake.cameras[1]
                sequence(camera)
                deliver!(cam, 6)
                @test getlastframe(camera) == stamped(5, 1, 1, 40, 60)
                @test camera.phase === :idle && length(camera.pending) == 6
                layout, id, mode = camera.layout, camera.acquisition_id, camera.capture_mode
                was_read = camera.frames_read
                camera.roi = CameraROI(5, 3, 30, 20)
                step === :layout && inject!(fake; call = :AT_GetInt, feature = "ImageSizeBytes", code = 2)
                step === :deadline && (cam.features["FrameRate"].value = 1e-308)
                step === :flush && inject!(fake; call = :AT_Flush, code = 10)
                step === :queue && inject!(fake; call = :AT_QueueBuffer, code = 10, skip = 2)
                step === :start && inject!(fake; call = :AT_Command, feature = "AcquisitionStart", code = 2)
                n = length(calls(fake))
                err = try (step in (:flush, :queue) ? sequence : live)(camera) catch e e end
                @test err isa Exception
                step === :deadline && @test occursin("no usable deadline", err.msg)
                step in (:flush, :queue) && @test err isa AS.AndorSDK3Error && err.code == 10
                @test camera.phase === :idle && isempty(camera.pending) && camera.completed_id == 0
                if step === :start
                    @test camera.layout.width == 30 && camera.layout.height == 20
                else
                    @test camera.layout == layout && camera.acquisition_id == id && camera.capture_mode === mode
                    @test camera.frames_read == was_read && export_state(camera)[1]["capture_mode"] == string(mode)
                    @test !any(c -> c.name === :AT_Command && c.feature == "AcquisitionStart", calls(fake)[n+1:end])
                end
                @test queued_count(cam) == 0 && isempty(AS.rooted_buffers(fake, camera.handle))
                n = length(calls(fake))
                @test getlastframe(camera) === nothing
                err = try getdata(camera) catch e e end
                @test err isa ErrorException && occursin("the camera is idle", err.msg)
                @test length(calls(fake)) == n
                clear_injections!(fake)
                sequence(camera)
                deliver!(cam, 6)
                stack = getdata(camera)
                @test size(stack) == (20, 30, 6) && stack == stack_of(0:5, 3, 5, 20, 30)
                @test violations(fake) == String[]
            end
        end

        @testset "a held frame of another shape is never copied into a stack or returned" begin
            # cannot happen through the driver's own calls (a start drops held frames first); a frame of another
            # layout put in by hand stands for a driver that broke that, and is refused, not copied
            for read in (c -> getdata(c, 1), getlastframe)
                camera, fake = streaming(frames = 6, rate = 10.0, polls = 10^9)
                fake.clock = still_clock()
                sequence(camera)
                push!(camera.pending, AS.HeldFrame(fill(0x0007, 20, 30), UInt64(0)))
                err = try read(camera) catch e e end
                @test err isa DimensionMismatch
                @test camera.phase === :idle && !fake.cameras[1].acquiring      # the read's failure stopped it
                @test violations(fake) == String[]
            end
        end

        @testset "getdata(camera) after some bundles returns what is left, then stops" begin
            camera, fake = streaming(frames = 30, rate = 10.0)
            sequence(camera)
            @test getdata(camera, 7) == full_stack(0:6)
            @test getdata(camera) == full_stack(7:29)
            @test camera.phase === :idle && isempty(camera.buffers)
            @test violations(fake) == String[]
        end

        @testset "a bundle of every size over a ring of 8: frame order across the ring's wraps" begin
            camera, fake = streaming(frames = 41, rate = 10.0)
            sequence(camera)
            at = 0
            for count in (1, 8, 9, 3, 7, 13)
                @test getdata(camera, count) == full_stack(at:at+count-1)
                at += count
            end
            @test at == 41 && camera.frames_delivered == 41
            abort(camera)
            @test camera.phase === :idle && violations(fake) == String[]
        end

        @testset "the camera is ahead of the reader: finished frames wait in the camera's queue, in order" begin
            camera, fake = streaming(frames = 20, rate = 10.0, polls = 10^9)
            sequence(camera)
            deliver!(fake.cameras[1], 8)                                       # the whole ring is full
            @test getdata(camera, 3) == full_stack(0:2)
            deliver!(fake.cameras[1], 3)                                       # the three requeued buffers fill
            @test getdata(camera, 8) == full_stack(3:10)
            deliver!(fake.cameras[1], 8)
            @test getdata(camera, 8) == full_stack(11:18)
            # the buffer of the last frame was queued last
            deliver!(fake.cameras[1], 1)
            @test getdata(camera, 1) == full_stack(19:19)
            abort(camera)
            @test violations(fake) == String[]
        end

        @testset "n must be at least 1; a camera that is not acquiring refuses a read, with no library call" begin
            camera, fake = streaming(frames = 4)
            n = length(calls(fake))
            @test_throws ArgumentError getdata(camera, 0)
            for read in (c -> getdata(c, 1), getdata)
                err = try read(camera) catch e e end
                @test err isa ErrorException && occursin("the camera is idle", err.msg)
            end
            @test getlastframe(camera) === nothing
            @test length(calls(fake)) == n
            shutdown(camera)
            n = length(calls(fake))
            err = try getdata(camera) catch e e end
            @test err isa ErrorException && occursin("not initialized", err.msg)
            @test getlastframe(camera) === nothing && length(calls(fake)) == n
            @test violations(fake) == String[]
        end

        @testset "a capture in progress is not a sequence to read" begin
            camera, fake = streaming(frames = 4, polls = 3)
            refused = Ref{Any}(nothing)
            fake.hook = c -> if c.name === :AT_WaitBuffer && refused[] === nothing
                refused[] = (try getdata(camera) catch e e end, try getdata(camera, 1) catch e e end,
                             getlastframe(camera))
            end
            capture(camera)
            @test all(e -> e isa ErrorException && occursin("a capture is in progress", e.msg), refused[][1:2])
            @test refused[][3] === nothing
            @test violations(fake) == String[]
        end

        @testset "a deadline for each next frame, not for the whole sequence, on the binding's clock" begin
            # each poll is 0.1 s; a frame at every second poll is within 0.25 s. At every third poll it comes at 0.3 s,
            # after the deadline: the poll that finds it is the one that throws, and the frame is not accepted
            for (period, ok) in ((2, true), (3, false), (4, false))
                now = Ref(UInt64(0))
                polls = Ref(0)
                camera, fake = streaming(frames = 5, rate = 10.0, polls = 10^9, frame_timeout_s = 0.25)
                fake.clock = still_clock(now)
                fake.hook = c -> if c.name === :AT_WaitBuffer
                    polls[] += 1
                    now[] += 100_000_000                                        # each poll is 0.1 s on the clock
                    polls[] % period == 0 && deliver!(fake.cameras[1], 1)
                end
                sequence(camera)
                if ok
                    # 5 frames take 1 s, each is within 0.25 s
                    @test getdata(camera) == full_stack(0:4)
                    @test camera.phase === :idle
                else
                    err = try getdata(camera) catch e e end
                    @test err isa ErrorException && occursin("no frame within 0.25 s", err.msg)
                    # a frame that came late says so; none at all says how many of the sequence's frames had come
                    @test period == 3 ? endswith(err.msg, "the frame came after its deadline") :
                          occursin("after 0 of the sequence's 5 frames had come from the camera", err.msg)
                    @test camera.phase === :idle && !fake.cameras[1].acquiring && queued_count(fake.cameras[1]) == 0
                    @test polls[] == 3 && camera.frames_read == 0          # the poll at 0.3 s throws, a frame or not
                end
                @test violations(fake) == String[]
            end
        end

        @testset "a frame getlastframe reads during a getdata wait counts only if it was read by that frame's \
                  deadline" begin
            # getdata waits 0.25 s for the next frame. While it sleeps between polls, a preview's getlastframe reads the
            # frame from the library at 0.2 s or at 0.3 s: the first is delivered, the second throws as a late frame
            # from the library does, and the acquisition stops
            for (at, ok) in ((200_000_000, true), (300_000_000, false))
                camera, fake = streaming(frames = 3, rate = 10.0, polls = 10^9, frame_timeout_s = 0.25)
                cam = fake.cameras[1]
                now = Ref(UInt64(0))
                fake.clock = still_clock(now)
                preview = Ref{Any}(nothing)
                fake.hook = c -> if c.name === :AT_WaitBuffer && preview[] === nothing
                    preview[] = @async (now[] = UInt64(at); deliver!(cam, 1); getlastframe(camera))
                end
                sequence(camera)
                # The preview reads the frame from the library before it first yields, so getdata always finds it held
                # with the preview's clock reading. What the preview returns depends on whether getdata's real-time nap
                # ends while the preview yields between frames: the frame, or `nothing` once getdata has taken it.
                previewed(r) = r === nothing || r == stamped(0, 1, 1, 40, 60)
                if ok
                    @test getdata(camera, 1) == full_stack(0:0)
                    @test previewed(fetch(preview[])) && camera.phase === :acquiring
                    abort(camera)
                else
                    err = try getdata(camera, 1) catch e e end
                    @test err isa ErrorException && occursin("no frame within 0.25 s", err.msg) &&
                          endswith(err.msg, "the frame came after its deadline")
                    @test previewed(fetch(preview[]))
                    @test camera.frames_delivered == 0
                    @test camera.phase === :idle && !cam.acquiring && queued_count(cam) == 0
                end
                @test violations(fake) == String[]
            end
            # frames getlastframe read before a getdata began come back at once, however long ago: no poll, no deadline
            camera, fake = streaming(frames = 4, rate = 10.0, polls = 10^9, frame_timeout_s = 0.25)
            cam = fake.cameras[1]
            now = Ref(UInt64(0))
            fake.clock = still_clock(now)
            sequence(camera)
            deliver!(cam, 2)
            @test getlastframe(camera) == stamped(1, 1, 1, 40, 60)
            now[] = UInt64(10_000_000_000)                                       # ten seconds later
            n = length(calls(fake))
            @test getdata(camera, 2) == full_stack(0:1)
            @test length(calls(fake)) == n && camera.phase === :acquiring
            abort(camera)
            @test violations(fake) == String[]
        end

        @testset "a held frame is judged on the clock reading right after its poll, not after the requeue or the \
                  stop" begin
            # getdata waits 0.25 s for the next frame. A preview's getlastframe takes the frame from the library at
            # 0.2 s, and the clock passes the deadline while the preview queues its buffer again (frame 0 of 10, a ring
            # of 8) or while it stops the sequence at its last frame (a sequence of one). getdata accepts the frame, and
            # the running sequence is not stopped.
            for (frames, after) in ((10, c -> c.name === :AT_QueueBuffer),
                                    (1, c -> c.name === :AT_Command && c.feature == "AcquisitionStop"))
                camera, fake = streaming(frames = frames, rate = 10.0, polls = 10^9, frame_timeout_s = 0.25)
                cam = fake.cameras[1]
                now = Ref(UInt64(0))
                fake.clock = still_clock(now)
                preview = Ref{Any}(nothing)
                fake.hook = c -> if c.name === :AT_WaitBuffer && preview[] === nothing
                    preview[] = @async (now[] = UInt64(200_000_000); deliver!(cam, 1); getlastframe(camera))
                elseif preview[] !== nothing && after(c)
                    now[] = UInt64(300_000_000)                                 # past the deadline
                end
                sequence(camera)
                @test getdata(camera, 1) == full_stack(0:0)
                wait(preview[])
                @test now[] == 300_000_000 && camera.frames_delivered == 1
                if frames == 10
                    @test camera.phase === :acquiring && cam.acquiring
                    abort(camera)
                else
                    @test camera.phase === :idle && camera.frames_read == 1
                end
                @test violations(fake) == String[]
            end
        end

        @testset "a getdata that fails on a sequence that has already ended drops its frames: a retry has nothing" begin
            # a two-frame sequence, 0.25 s a frame. The preview reads frame 0 at 0.1 s, in time for the wait that began
            # at 0, and frame 1, the last (it stops the sequence), at 0.4 s, after the deadline of the wait that began
            # at 0.1 s. getdata(camera, 2) throws; the frame it counted is not returned, and nothing of the sequence is
            # left for a retry to return
            camera, fake = streaming(frames = 2, rate = 10.0, polls = 10^9, frame_timeout_s = 0.25)
            cam = fake.cameras[1]
            now = Ref(UInt64(0))
            fake.clock = still_clock(now)
            main = current_task()
            polls = Ref(0)
            previews = Task[]
            fake.hook = c -> if c.name === :AT_WaitBuffer && current_task() === main
                polls[] += 1
                at = polls[] == 1 ? UInt64(100_000_000) : polls[] == 2 ? UInt64(400_000_000) : nothing
                at === nothing || push!(previews, @async (now[] = at; deliver!(cam, 1); getlastframe(camera)))
            end
            sequence(camera)
            err = try getdata(camera, 2) catch e e end
            foreach(wait, previews)
            @test err isa ErrorException && occursin("no frame within 0.25 s", err.msg) &&
                  endswith(err.msg, "the frame came after its deadline") && !occursin("lost", err.msg)
            @test camera.phase === :idle && camera.frames_read == 2 && camera.frames_delivered == 1
            @test isempty(camera.pending) && camera.completed_id == 0
            fake.hook = nothing
            n = length(calls(fake))
            err = try getdata(camera) catch e e end
            @test err isa ErrorException && occursin("the camera is idle", err.msg) && length(calls(fake)) == n
            @test violations(fake) == String[]
        end
    end

    @testset "getlastframe during a sequence takes nothing from getdata" begin
        camera, fake = streaming(frames = 6, polls = 10^9)
        cam = fake.cameras[1]
        sequence(camera)
        n = length(calls(fake))
        @test getlastframe(camera) === nothing                                 # nothing finished yet
        deliver!(cam, 4)
        last = getlastframe(camera)
        @test last isa Matrix{UInt16} && last == stamped(3, 1, 1, 40, 60)       # the newest frame
        @test camera.frames_read == 4 && length(camera.pending) == 4 && camera.frames_delivered == 0
        again = getlastframe(camera)
        @test again == last && again !== last                                  # a copy, and the same frame
        again .= 0
        @test getlastframe(camera) == stamped(3, 1, 1, 40, 60)                  # a caller's edit changes nothing
        @test camera.phase === :acquiring
        # getdata takes what getlastframe read first, then the rest, each frame once and in order
        @test getdata(camera, 2) == full_stack(0:1)
        deliver!(cam, 2)
        @test getdata(camera, 3) == full_stack(2:4)
        @test getlastframe(camera) == stamped(5, 1, 1, 40, 60)                  # the last frame, read by this call
        @test camera.frames_read == 6 && length(camera.pending) == 1 && camera.frames_delivered == 5
        # the last frame was read: the acquisition was stopped, and nothing more is asked of the library
        @test camera.phase === :idle && !camera.is_running && !cam.acquiring
        m = length(calls(fake))
        @test getlastframe(camera) === nothing && length(calls(fake)) == m
        stack = getdata(camera)
        @test stack == full_stack(5:5) && camera.frames_delivered == 6 && length(calls(fake)) == m
        @test isempty(camera.pending) && violations(fake) == String[]
        # across a ring that recycles its buffers
        camera, fake = streaming(frames = 20, rate = 10.0, polls = 10^9)
        cam = fake.cameras[1]
        sequence(camera)
        seen = Matrix{UInt16}[]
        for round in 1:4
            deliver!(cam, 5)
            push!(seen, getlastframe(camera))
        end
        @test seen == [stamped(k, 1, 1, 40, 60) for k in (4, 9, 14, 19)]
        @test getdata(camera) == full_stack(0:19)
        @test violations(fake) == String[]
    end

    @testset "getlastframe reads one ring's worth per call; later calls reach the newest frame" begin
        camera, fake = streaming(frames = 40, rate = 10.0, polls = 10^9)            # a ring of 8
        cam = fake.cameras[1]
        sequence(camera)
        # 8 in the ring, 13 in the camera's memory
        deliver!(cam, 21)
        @test length(cam.memory) == 13
        @test getlastframe(camera) == stamped(7, 1, 1, 40, 60) && camera.frames_read == 8
        @test getlastframe(camera) == stamped(15, 1, 1, 40, 60) && camera.frames_read == 16
        @test getlastframe(camera) == stamped(20, 1, 1, 40, 60) && camera.frames_read == 21
        @test getlastframe(camera) == stamped(20, 1, 1, 40, 60)                 # nothing newer has come
        @test getdata(camera, 21) == full_stack(0:20)
        abort(camera)
        @test violations(fake) == String[]
    end

    @testset "a new acquisition started while getlastframe reads a sequence is not read (M7)" begin
        camera, fake = streaming(frames = 20, rate = 10.0, polls = 10^9)
        cam = fake.cameras[1]
        sequence(camera)
        deliver!(cam, 6)
        task = Ref{Any}(nothing)
        polled = Ref(0)
        fake.hook = c -> if c.name === :AT_WaitBuffer
            polled[] += 1
            # while the first getlastframe reads: an abort, a new sequence with frames finished, both between two of its
            # reads
            polled[] == 2 && (task[] = @async (abort(camera); sequence(camera); deliver!(cam, 3)))
        end
        @test getlastframe(camera) === nothing
        wait(task[])
        fake.hook = nothing
        # the new one, untouched
        @test camera.phase === :acquiring && camera.frames_read == 0 && isempty(camera.pending)
        @test queued_count(cam) == 8 && length(cam.output) == 3
        @test getdata(camera, 3) == full_stack(0:2)
        abort(camera)
        @test violations(fake) == String[]
    end

    @testset "getlastframe and a read from the shared panel's reader, which ends at the last frame" begin
        # a sequence read only through getlastframe, as the panel's window does: the reader ends by itself when the
        # driver stops the sequence at its last frame, and the last frame it shows is the sequence's last
        camera, fake = streaming(frames = 30, rate = 10.0)
        sequence(camera)
        shown = Matrix{UInt16}[]
        reader, display_task, stop = CI.run_live_loop(camera; fps = 500) do frame
            push!(shown, frame)
        end
        @test timedwait(() -> istaskdone(reader) && istaskdone(display_task), 10.0; pollint = 0.005) === :ok
        @test !stop[] && camera.phase === :idle && !camera.is_running
        @test all(f -> size(f) == (40, 60), shown) && shown[end] == stamped(29, 1, 1, 40, 60)
        @test allunique(shown)                                                  # no frame copied again after the last
        @test getdata(camera) == full_stack(0:29)                               # nothing was taken from getdata
        @test violations(fake) == String[]
    end

    @testset "live" begin
        @testset "a software trigger for each frame: queue, trigger, wait" begin
            camera, fake = streaming(frames = 4, polls = 1)
            n = length(calls(fake))
            @test live(camera) === nothing
            names = since(fake, n)
            @test (:AT_SetEnumString, "TriggerMode") in names && (:AT_SetEnumString, "CycleMode") in names
            @test !any(c -> c[1] === :AT_QueueBuffer || c == (:AT_SetInt, "FrameCount") ||
                            c == (:AT_SetFloat, "FrameRate"), names)
            @test names[end] == (:AT_Command, "AcquisitionStart")
            cam = fake.cameras[1]
            @test cam.features["TriggerMode"].value == "Software" && cam.features["CycleMode"].value == "Continuous"
            @test camera.trigger_mode === AS.INTERNAL                           # the request is not changed
            @test camera.capture_mode === AS.LIVE && camera.phase === :acquiring && camera.is_running
            for k in 0:2
                m = length(calls(fake))
                frame = getlastframe(camera)
                @test frame isa Matrix{UInt16} && frame == stamped(k, 1, 1, 40, 60)
                got = since(fake, m)
                @test count(==((:AT_QueueBuffer, "")), got) == 1
                @test count(==((:AT_Command, "SoftwareTrigger")), got) == 1
                @test findfirst(==((:AT_QueueBuffer, "")), got) < findfirst(==((:AT_Command, "SoftwareTrigger")), got) <
                      findfirst(==((:AT_WaitBuffer, "")), got)
                @test all(c -> c.value == 0, [c for c in calls(fake)[m+1:end] if c.name === :AT_WaitBuffer])
            end
            @test camera.phase === :acquiring
            # a reader that stalls costs the camera nothing: no call, no frame, no overflow
            m = length(calls(fake))
            sleep(0.05)
            @test length(calls(fake)) == m && queued_count(cam) == 0
            abort(camera)
            @test camera.phase === :idle && !cam.acquiring && queued_count(cam) == 0
            @test violations(fake) == String[]
        end

        @testset "a live read infers as a frame or nothing, never anything else" begin
            # The inferred types themselves: `@inferred` with an allowed type checks only the type of the value
            # returned, so it would pass with a `Bool` in the inferred union.
            T = AS.AndorSDK3Camera
            @test only(Base.return_types(getlastframe, (T,))) <: Union{Nothing, Matrix{UInt16}}
            @test only(Base.return_types(getdata, (T,))) <: Union{Array{UInt16, 3}, Matrix{UInt16}}
            @test only(Base.return_types(getdata, (T, Int))) <: Union{Array{UInt16, 3}, Matrix{UInt16}}
        end

        @testset "getdata(camera) during a live view is the next frame; a bundle is refused" begin
            camera, fake = streaming(frames = 4, polls = 0)
            live(camera)
            @test getdata(camera) == stamped(0, 1, 1, 40, 60)
            @test camera.phase === :acquiring
            n = length(calls(fake))
            err = try getdata(camera, 2) catch e e end
            @test err isa ErrorException && occursin("no sequence is running", err.msg) && length(calls(fake)) == n
            @test getlastframe(camera) == stamped(1, 1, 1, 40, 60)
            abort(camera)
            @test violations(fake) == String[]
        end

        @testset "the simulated camera has no software trigger: live refuses before any library call" begin
            fake = FakeAtCore(simcam_camera(serial = "SIM-0001"))
            camera = AndorSDK3Camera(serial = "SIM-0001", sdk = fake)
            initialize(camera)
            n = length(calls(fake))
            err = try live(camera) catch e e end
            @test err isa ErrorException && occursin("SoftwareTrigger", err.msg)
            @test length(calls(fake)) == n && camera.phase === :idle
            # its sequences and captures work
            camera.sequence_length = 5
            sequence(camera)
            @test size(getdata(camera)) == (36, 48, 5)
            @test violations(fake) == String[]
        end

        @testset "a frame that does not come: the deadline stops the camera and throws; it starts again" begin
            # on the stand-in clock, which moves 0.1 s at each poll while the frame does not come and stands still after
            camera, fake = streaming(frames = 4, frame_timeout_s = 0.05)
            cam = fake.cameras[1]
            now = Ref(UInt64(0))
            fake.clock = still_clock(now)
            fake.hook = c -> c.name === :AT_WaitBuffer && cam.never_deliver && (now[] += UInt64(100_000_000))
            live(camera)
            cam.never_deliver = true
            err = try getlastframe(camera) catch e e end
            @test err isa ErrorException && endswith(err.msg, "no frame within 0.05 s")   # no sequence's count
            @test camera.phase === :idle && running_invariant(camera) && !cam.acquiring && queued_count(cam) == 0
            @test getlastframe(camera) === nothing
            cam.never_deliver = false
            live(camera)
            @test getlastframe(camera) == stamped(0, 1, 1, 40, 60)
            abort(camera)
            @test violations(fake) == String[]
        end

        @testset "live takes no frame count" begin
            camera, fake = streaming(frames = 4, polls = 0)
            camera.sequence_length = 0                                          # the panel's box accepts 0
            live(camera)
            @test getlastframe(camera) == stamped(0, 1, 1, 40, 60)
            abort(camera)
            @test_throws ArgumentError sequence(camera)
            @test violations(fake) == String[]
        end

        @testset "a frame that comes after the deadline is not accepted, in a live read too" begin
            # each poll is 0.1 s on the clock; the frame of the trigger comes at the second poll (0.2 s) or the third
            for (polls, ok) in ((1, true), (2, false))
                camera, fake = streaming(frames = 4, polls = polls, frame_timeout_s = 0.25)
                now = Ref(UInt64(0))
                fake.clock = still_clock(now)
                fake.hook = c -> c.name === :AT_WaitBuffer && (now[] += 100_000_000)
                live(camera)
                if ok
                    @test getlastframe(camera) == stamped(0, 1, 1, 40, 60)
                    abort(camera)
                else
                    err = try getlastframe(camera) catch e e end
                    @test err isa ErrorException && occursin("no frame within 0.25 s", err.msg)
                    @test camera.frames_read == 0 && camera.phase === :idle && !fake.cameras[1].acquiring
                end
                @test violations(fake) == String[]
            end
        end

        @testset "two readers: one trigger per frame, every frame once, none sent twice (M9)" begin
            camera, fake = streaming(frames = 4, polls = 2, frame_timeout_s = 60.0)
            live(camera)
            got = Dict(:a => Any[], :b => Any[])
            readers = [@async(for _ in 1:20; push!(got[who], getlastframe(camera)); end) for who in (:a, :b)]
            foreach(wait, readers)
            frames = [f for who in (:a, :b) for f in got[who] if f !== nothing]
            triggers = count(c -> c.name === :AT_Command && c.feature == "SoftwareTrigger", calls(fake))
            @test triggers == camera.triggers_sent == camera.frames_read == length(frames) >= 20
            @test allunique(frames)
            for who in (:a, :b)                                                 # each reader's frames are in order
                own = [f for f in got[who] if f !== nothing]
                @test issorted([f[1, 1] - pixel_value(1, 1) for f in own])
            end
            @test count(c -> c.name === :AT_QueueBuffer, calls(fake)) == triggers
            abort(camera)
            @test violations(fake) == String[]
        end

        @testset "an old reader neither takes a newer trigger's frame, at the same address, nor stops it at its \
                  deadline" begin
            # A sends trigger 1 and waits; B finds it outstanding and waits for it too, and takes its frame; C sends
            # trigger 2, queueing the same buffer, and the clock passes A's deadline. A returns nothing at its next
            # look, with no poll: its frame was taken. The frame of trigger 2 comes at C's third poll, or at a second
            # poll by A.
            camera, fake = streaming(frames = 4, polls = 10^9, frame_timeout_s = 0.5)
            cam = fake.cameras[1]
            now = Ref(UInt64(0))
            fake.clock = still_clock(now)
            live(camera)
            who = Dict{Task,Symbol}(current_task() => :A)
            polls = Dict(:A => 0, :B => 0, :C => 0)
            result = Dict{Symbol,Any}()
            reader(name) = @async (who[current_task()] = name; result[name] = getlastframe(camera))
            fake.hook = c -> begin
                if c.name === :AT_Command && c.feature == "SoftwareTrigger" &&
                   count(x -> x.name === :AT_Command && x.feature == "SoftwareTrigger", calls(fake)) == 2
                    now[] += 1_000_000_000                                      # past A's deadline, before C's begins
                end
                c.name === :AT_WaitBuffer || return
                name = who[current_task()]
                polls[name] += 1
                name === :A && polls[:A] == 1 && reader(:B)
                name === :B && polls[:B] == 1 && (deliver!(cam, 1); reader(:C))
                name === :C && polls[:C] == 3 && deliver!(cam, 1)
                name === :A && polls[:A] == 2 && deliver!(cam, 1)
            end
            @test getlastframe(camera) === nothing                              # A
            @test timedwait(() -> haskey(result, :C), 10.0; pollint = 0.005) === :ok
            @test result[:B] == stamped(0, 1, 1, 40, 60) && result[:C] == stamped(1, 1, 1, 40, 60)
            @test polls[:A] == 1 && polls[:C] == 3
            @test camera.phase === :acquiring && cam.acquiring                  # A's deadline stopped nothing
            @test count(c -> c.name === :AT_Command && c.feature == "SoftwareTrigger", calls(fake)) == 2
            fake.hook = nothing
            abort(camera)
            @test violations(fake) == String[]
        end

        @testset "a reader whose frame another took returns nothing after its deadline, and stops nobody's \
                  trigger" begin
            # A sends trigger 1, polls once, and is paused right after that poll released the lock (at its clock reading
            # there). Meanwhile B takes trigger 1's frame and C sends trigger 2, which moves the clock a second on, past
            # A's deadline and before C's begins. A resumes past its deadline: its frame was taken, so it returns
            # nothing, with no poll and no stop, and C gets the frame of trigger 2 at its third poll.
            camera, fake = streaming(frames = 4, polls = 10^9, frame_timeout_s = 0.5)
            cam = fake.cameras[1]
            now = Ref(UInt64(0))
            live(camera)
            started = length(calls(fake))
            who = Dict{Task,Symbol}(current_task() => :A)
            polls = Dict(:A => 0, :B => 0, :C => 0)
            result = Dict{Symbol,Any}()
            reader(name) = @async (who[current_task()] = name; result[name] = getlastframe(camera))
            parked = Ref(false)
            fake.clock = still_clock(() -> begin
                if get(who, current_task(), nothing) === :A && polls[:A] == 1 && !parked[] && !islocked(camera.lock)
                    parked[] = true                                             # A, after its poll, outside the lock
                    reader(:B)
                    timedwait(() -> haskey(result, :B) && polls[:C] >= 1, 10.0; pollint = 0.001)
                end
                now[]
            end)
            fake.hook = c -> begin
                if c.name === :AT_Command && c.feature == "SoftwareTrigger" &&
                   count(x -> x.name === :AT_Command && x.feature == "SoftwareTrigger", calls(fake)) == 2
                    now[] += 1_000_000_000                                      # past A's deadline, before C's begins
                end
                c.name === :AT_WaitBuffer || return
                name = who[current_task()]
                polls[name] += 1
                name === :B && polls[:B] == 1 && (deliver!(cam, 1); reader(:C))
                name === :C && polls[:C] == 3 && deliver!(cam, 1)
            end
            @test getlastframe(camera) === nothing                              # A
            @test parked[]
            @test timedwait(() -> haskey(result, :C), 10.0; pollint = 0.005) === :ok
            @test result[:B] == stamped(0, 1, 1, 40, 60) && result[:C] == stamped(1, 1, 1, 40, 60)
            @test polls[:A] == 1 && polls[:C] == 3
            @test camera.phase === :acquiring && cam.acquiring                  # A's deadline stopped nothing
            @test count(c -> c.name === :AT_Command && c.feature == "SoftwareTrigger", calls(fake)) == 2
            @test !any(c -> c.name === :AT_Command && c.feature == "AcquisitionStop", calls(fake)[started+1:end])
            fake.hook = nothing
            abort(camera)
            @test violations(fake) == String[]
        end

        @testset "getdata(camera), the public call, reads the live view it was called on across an abort and a new \
                  start" begin
            # at the first clock reading of getdata(camera)'s read, the earliest point after its plan that a test can
            # reach (planning makes no library call and reads no clock), the live view is aborted and a sequence whose
            # frames are ready is started. getdata throws, and takes nothing of the sequence.
            camera, fake = streaming(frames = 4, polls = 10^9)
            cam = fake.cameras[1]
            live(camera)
            armed = Ref(false)
            fake.clock = still_clock(() -> begin
                armed[] && (armed[] = false; abort(camera); sequence(camera); deliver!(cam, 4))
                UInt64(0)
            end)
            armed[] = true
            err = try getdata(camera) catch e e end
            @test err isa ErrorException && occursin("found the live view stopped", err.msg)
            @test !armed[] && camera.phase === :acquiring && camera.acquiring_mode === AS.SEQUENCE
            @test camera.frames_read == 0 && isempty(camera.pending)
            @test getdata(camera) == full_stack(0:3)
            @test violations(fake) == String[]
        end

        @testset "getdata(camera) reads the live view it was called on, not one started after (N4)" begin
            camera, fake = streaming(frames = 4, polls = 0)
            live(camera)
            # what getdata(camera) fixed at its start
            plan = AS.plan_read(camera, nothing)
            abort(camera)
            sequence(camera)                                                    # a frame is ready at its first poll
            n = length(calls(fake))
            err = try AS.run_read(camera, plan, "getdata") catch e e end
            @test err isa ErrorException && occursin("found the live view stopped", err.msg)
            @test length(calls(fake)) == n && camera.phase === :acquiring && camera.frames_read == 0
            @test getdata(camera) == full_stack(0:3)
            @test violations(fake) == String[]
        end

        @testset "after an External Exposure acquisition, live, sequence and capture each start: the trigger mode \
                  first" begin
            for start in (live, sequence, capture)
                camera, fake = streaming(frames = 3, polls = 0, trigger_mode = AS.EXTERNAL_EXPOSURE,
                                         frame_timeout_s = 5.0)
                cam = fake.cameras[1]
                @test size(capture(camera)) == (40, 60)
                @test cam.features["TriggerMode"].value == "External Exposure"
                start === live || (camera.trigger_mode = AS.INTERNAL)           # live does not use the field
                n = length(calls(fake))
                start(camera)
                names = since(fake, n)
                @test findfirst(==((:AT_SetEnumString, "TriggerMode")), names) <
                      findfirst(==((:AT_SetFloat, "ExposureTime")), names)
                start === live && @test getlastframe(camera) == stamped(0, 1, 1, 40, 60)
                start === sequence && @test getdata(camera) == full_stack(0:2)
                abort(camera)
                @test violations(fake) == String[]
            end
        end

        @testset "a sequence that stays in External Exposure sends no exposure, and delivers" begin
            camera, fake = streaming(frames = 3, polls = 0, trigger_mode = AS.EXTERNAL_EXPOSURE, frame_timeout_s = 5.0)
            fake.clock = still_clock()
            cam = fake.cameras[1]
            @test size(capture(camera)) == (40, 60)
            @test cam.features["TriggerMode"].value == "External Exposure"
            n = length(calls(fake))
            sequence(camera)
            @test !any(c -> c.name === :AT_SetFloat && c.feature == "ExposureTime", calls(fake)[n+1:end])
            @test cam.features["TriggerMode"].value == "External Exposure"
            @test getdata(camera) == full_stack(0:2)
            @test violations(fake) == String[]
        end

        @testset "a library error stops the live view and throws" begin
            camera, fake = streaming(frames = 4)
            live(camera)
            inject!(fake; call = :AT_Command, feature = "SoftwareTrigger", code = 5)
            err = try getlastframe(camera) catch e e end
            @test err isa AS.AndorSDK3Error && err.feature == "SoftwareTrigger"
            @test camera.phase === :idle && queued_count(fake.cameras[1]) == 0 && !fake.cameras[1].acquiring
            @test violations(fake) == String[]
        end
    end

    @testset "A full camera memory on the USB 3 Zyla is silent: the read misses its deadline and says how many \
              frames had come" begin
        # The ring is 8 and the camera's memory 4 frames: of 15 frames exposed with nothing read, 12 are kept and 3
        # lost, and nothing reports it; the camera exposes on, and no later frame reaches a buffer.
        function lost(exposed)
            camera, fake = streaming(frames = 20, rate = 10.0, polls = 10^9, frame_timeout_s = 0.05)
            cam = fake.cameras[1]
            cam.memory_frames = 4
            sequence(camera)
            deliver!(cam, exposed)
            return camera, fake, cam
        end
        camera, fake, cam = lost(15)
        @test cam.dropped == 3 && cam.acquiring && !cam.overflowed && length(cam.output) == 8 && length(cam.memory) == 4
        @test getdata(camera, 5) == full_stack(0:4)
        deliver!(cam, 2)                                       # buffers are queued again: the frames are lost all the same
        @test cam.dropped == 5 && length(cam.output) == 7 && length(cam.input) == 1   # 4 took the kept frames; 1 empty
        camera.sequence_length = 99                             # the field, edited meanwhile, is not the running count
        n = length(calls(fake))
        err = try getdata(camera) catch e e end
        @test err isa ErrorException && occursin("no frame within 0.05 s", err.msg) &&
              occursin("after 12 of the sequence's 20 frames had come from the camera", err.msg) &&
              occursin("not read or not transferred fast enough", err.msg) && occursin("most likely lost", err.msg)
        @test !occursin("AT_ERR_HARDWARE_OVERFLOW", err.msg) && !cam.overflowed
        # the stop answers 5 and the camera then reads as stopped, which the driver counts as stopped
        @test since(fake, n)[end-2:end] ==
              [(:AT_Command, "AcquisitionStop"), (:AT_GetBool, "CameraAcquiring"), (:AT_Flush, "")]
        @test camera.phase === :idle && running_invariant(camera) && queued_count(cam) == 0 && !cam.armed
        @test isempty(camera.buffers) && isempty(camera.pending) && violations(fake) == String[]
        fake.polls_before_frame = 0                                             # the camera can be started again
        camera.sequence_length = 20
        sequence(camera)
        @test getdata(camera) == full_stack(0:19)
        # while the cycle runs getlastframe notices nothing: it reads the kept frames, then keeps returning the newest
        camera, fake, cam = lost(15)
        @test getlastframe(camera) == stamped(7, 1, 1, 40, 60)
        @test getlastframe(camera) == stamped(11, 1, 1, 40, 60)
        @test getlastframe(camera) == stamped(11, 1, 1, 40, 60) && camera.is_running && cam.acquiring
        # abort after the loss: the stop answers 5, the camera then reads as stopped, and abort returns
        n = length(calls(fake))
        abort(camera)
        @test since(fake, n)[end-2:end] ==
              [(:AT_Command, "AcquisitionStop"), (:AT_GetBool, "CameraAcquiring"), (:AT_Flush, "")]
        @test camera.phase === :idle && !camera.is_running && !cam.armed && violations(fake) == String[]
        # the loss runs through the end of the fixed cycle: once the kept frames are read the library has no more data
        # (the stand-in's answer; the real camera's is not measured), and the read says so, with the count
        camera, fake, cam = lost(20)
        @test cam.dropped == 8 && !cam.acquiring && cam.armed
        n = length(calls(fake))
        err = try getdata(camera) catch e e end
        @test err isa ErrorException &&
              occursin("the camera ended its cycle after 12 of the sequence's 20 frames had come", err.msg) &&
              occursin("not read or not transferred fast enough", err.msg) && occursin("AT_ERR_NODATA", err.msg)
        @test since(fake, n)[end-2:end] ==
              [(:AT_Command, "AcquisitionStop"), (:AT_GetBool, "CameraAcquiring"), (:AT_Flush, "")]
        @test camera.phase === :idle && !cam.armed && violations(fake) == String[]
        # so does getlastframe, once the cycle has ended: it reads one ring's worth, then meets the end with frames to come
        camera, fake, cam = lost(20)
        @test getlastframe(camera) == stamped(7, 1, 1, 40, 60)
        err = try getlastframe(camera) catch e e end
        @test err isa ErrorException &&
              occursin("the camera ended its cycle after 12 of the sequence's 20 frames had come", err.msg)
        @test camera.phase === :idle && !camera.is_running && !cam.armed && violations(fake) == String[]
        # a single frame that misses its deadline says only that
        camera, fake = opened(frame_timeout_s = 0.05)
        fake.cameras[1].never_deliver = true
        err = try capture(camera) catch e e end
        @test err isa ErrorException && endswith(err.msg, "no frame within 0.05 s")
    end

    @testset "An overflow of the camera's memory stops the acquisition and says how many frames were read" begin
        # The ring is 8 and the camera's memory 4 frames: the 13th frame exposed with no buffer queued overflows it, on
        # a camera that reports it, as the manual and the header describe (a USB 3 Zyla does not: the testset above).
        # What a reported overflow leaves behind is not known, so both are run: CameraAcquiring true and the stop
        # accepted, or CameraAcquiring false and the stop answering 5 (which then counts as stopped).
        function overflowed(armed; polls = 10^9)
            camera, fake = streaming(frames = 20, rate = 10.0, polls = polls)
            cam = fake.cameras[1]
            cam.memory_frames = 4
            cam.overflow_silent = false
            cam.overflow_leaves_armed = armed
            sequence(camera)
            deliver!(cam, 13)
            @test cam.overflowed && !cam.acquiring && isempty(cam.memory) && length(cam.output) == 8
            return camera, fake, cam
        end
        stopped_after(fake, n, armed) = since(fake, n)[end-(armed ? 1 : 2):end] == (armed ?
            [(:AT_Command, "AcquisitionStop"), (:AT_Flush, "")] :
            [(:AT_Command, "AcquisitionStop"), (:AT_GetBool, "CameraAcquiring"), (:AT_Flush, "")])
        for armed in (true, false)
            # the read that finds it: the frames written into buffers before it are returned, then the read throws
            camera, fake, cam = overflowed(armed)
            @test getdata(camera, 5) == full_stack(0:4)
            n = length(calls(fake))
            err = try getdata(camera) catch e e end
            @test err isa ErrorException && occursin("AT_ERR_HARDWARE_OVERFLOW", err.msg) &&
                  occursin("after 8 frames read", err.msg) &&
                  occursin("not read or not transferred fast enough", err.msg)
            @test stopped_after(fake, n, armed)
            @test camera.phase === :idle && running_invariant(camera) && queued_count(cam) == 0 && !cam.armed
            @test isempty(camera.buffers) && isempty(camera.pending)
            @test violations(fake) == String[]
            fake.polls_before_frame = 0                                         # the camera can be started again
            sequence(camera)
            @test getdata(camera) == full_stack(0:19)
            # getlastframe meets it too
            camera, fake, cam = overflowed(armed)
            @test getlastframe(camera) == stamped(7, 1, 1, 40, 60)              # the frames it finished are read
            n = length(calls(fake))
            err = try getlastframe(camera) catch e e end
            @test err isa ErrorException && occursin("after 8 frames read", err.msg)
            @test stopped_after(fake, n, armed) && camera.phase === :idle && violations(fake) == String[]
            # abort and shutdown after an overflow that no read has found yet
            camera, fake, cam = overflowed(armed)
            n = length(calls(fake))
            abort(camera)
            @test stopped_after(fake, n, armed) && camera.phase === :idle && !cam.armed && queued_count(cam) == 0
            camera, fake, cam = overflowed(armed)
            shutdown(camera)
            @test camera.phase === :closed && !cam.open && violations(fake) == String[]
        end
    end

    @testset "The stand-in's camera memory: frames wait there, and a requeued buffer takes the oldest at once \
              (M2)" begin
        # 8 frames fill the ring and 4 wait in the camera; each buffer queued again is filled at once with the oldest
        # waiting frame, so a driver that queued a buffer before decoding it would read a later frame
        camera, fake = streaming(frames = 20, rate = 10.0, polls = 10^9)
        cam = fake.cameras[1]
        sequence(camera)
        deliver!(cam, 12)
        @test length(cam.output) == 8 && cam.memory == [8, 9, 10, 11]
        @test getdata(camera, 12) == full_stack(0:11)
        @test isempty(cam.memory) && length(cam.input) == 8
        abort(camera)
        @test violations(fake) == String[]
    end

    @testset "Mono12Packed: two pixels in three bytes, against hand-computed values" begin
        # M3 p.35: A = b0 << 4 + (b1 & 0xF), B = b2 << 4 + (b1 >> 4)
        layout = AS.FrameLayout(4, 2, 8, 16, "Mono12Packed")                      # two rows of 6 bytes, padded to 8
        bytes = UInt8[0x12, 0x34, 0x56, 0xab, 0xcd, 0xef, 0xff, 0xff,
                      0x00, 0x0f, 0xf0, 0x80, 0x01, 0x07, 0xff, 0xff]
        @test AS.unpack_packed!(zeros(UInt16, 2, 4), layout, bytes) ==
              UInt16[0x124 0x563 0xabd 0xefc
                     0x00f 0xf00 0x801 0x070]
        frame = AS.decode_frame(layout, bytes, "x")
        @test size(frame) == (2, 4) && frame[1, :] == UInt16[0x124, 0x563, 0xabd, 0xefc] && frame[2, 3] == 0x801
        # an odd width ends a row on a pixel A alone, in two bytes: three pixels need five bytes, padded to six
        odd = AS.FrameLayout(3, 2, 6, 12, "Mono12Packed")
        bytes = UInt8[0x12, 0x34, 0x56, 0x9a, 0xbc, 0xff,
                      0x00, 0x1f, 0x20, 0x7f, 0x0d, 0xff]
        @test AS.unpack_packed!(zeros(UInt16, 2, 3), odd, bytes) == UInt16[0x124 0x563 0x9ac; 0x00f 0x201 0x7fd]
        @test AS.row_bytes("Mono12Packed", 60) == 90 && AS.row_bytes("Mono12Packed", 37) == 56 &&
              AS.row_bytes("Mono16", 37) == 74
        # a frame taller than one block of rows, against the formula pixel by pixel; and sizes that do not fit
        tall = AS.FrameLayout(5, 2AS.PACKED_BLOCK_ROWS + 3, 9, 9 * (2AS.PACKED_BLOCK_ROWS + 3), "Mono12Packed")
        bytes = rand(UInt8, tall.image_size_bytes)
        byte(r, i) = UInt16(bytes[r*9+i+1])
        expected = [isodd(x) ? (byte(r, 3(x ÷ 2)) << 4) | (byte(r, 3(x ÷ 2) + 1) & 0x0f) :
                               (byte(r, 3(x ÷ 2 - 1) + 2) << 4) | (byte(r, 3(x ÷ 2 - 1) + 1) >> 4)
                    for r in 0:tall.height-1, x in 1:5]
        @test AS.unpack_packed!(zeros(UInt16, tall.height, 5), tall, bytes) == expected
        @test_throws DimensionMismatch AS.unpack_packed!(zeros(UInt16, 5, tall.height), tall, bytes)
        @test_throws ArgumentError AS.unpack_packed!(zeros(UInt16, tall.height, 5), tall, bytes[1:end-1])
        @test_throws ArgumentError AS.unpack_packed!(zeros(UInt16, 2, 4), AS.FrameLayout(4, 2, 5, 16, "Mono12Packed"),
                                                     zeros(UInt8, 16))
        # capture: the same frame through the fake camera, rows padded
        camera, fake = opened(features = ["PixelEncoding" => "Mono12Packed"])
        @test capture(camera) == expected_frame(1, 1, 40, 60; mask = 0x0fff)
        @test camera.layout.stride_bytes == 96                                    # 90 bytes padded to a multiple of 16
        # the simulated camera has no AOIStride: a packed start is refused before anything is queued or started, and
        # the 16-bit encodings, whose rows are two bytes a pixel, still work
        fake = FakeAtCore(simcam_camera(serial = "SIM-0001"))
        camera = AndorSDK3Camera(serial = "SIM-0001", sdk = fake, features = ["PixelEncoding" => "Mono12Packed"],
                                 sequence_length = 3)
        initialize(camera)
        for start in (capture, sequence)
            n = length(calls(fake))
            err = try start(camera) catch e e end
            @test err isa ErrorException && occursin("Mono12Packed needs the camera's AOIStride", err.msg)
            @test !any(c -> c[1] === :AT_QueueBuffer || c == (:AT_Command, "AcquisitionStart"), since(fake, n))
            @test camera.phase === :idle
        end
        AS.setfeature!(camera, "PixelEncoding", "Mono16")
        @test capture(camera) == expected_frame(1, 1, 36, 48)
        @test camera.layout.stride_bytes == 96
        @test violations(fake) == String[]
    end

    @testset "A frame geometry whose span an Int cannot hold is refused, not wrapped around" begin
        # rows of 2^62 bytes times a height of 4 is 2^64 bytes, which wraps to 0 in unchecked arithmetic and passed the
        # check against a 16-byte image
        huge = (typemax(Int) >> 1) + 1
        camera, fake = streaming(frames = 1, roi = CameraROI(1, 1, 2, 4),
                                 features = ["PixelEncoding" => "Mono12Packed"])
        cam = fake.cameras[1]
        cam.stride_override = huge
        cam.size_override = 16
        @test_throws OverflowError AS.read_layout(fake, camera.handle, "test")
        n = length(calls(fake))
        @test_throws OverflowError sequence(camera)
        @test !any(c -> c[1] === :AT_QueueBuffer || c == (:AT_Command, "AcquisitionStart"), since(fake, n))
        @test camera.phase === :idle && violations(fake) == String[]
        # the decodes check the same spans before they index the buffer (one that checks every index, so a decode that
        # reached past it would throw BoundsError rather than read memory it does not own)
        packed = AS.FrameLayout(2, 4, huge, 16, "Mono12Packed")
        @test_throws OverflowError AS.unpack_packed!(zeros(UInt16, 4, 2), packed, CheckedBytes(zeros(UInt8, 16)))
        @test_throws OverflowError AS.decode_frame!(zeros(UInt16, 4, 2), AS.FrameLayout(2, 4, huge, 16, "Mono16"),
                                                    zeros(UInt8, 16), "test")
        @test_throws OverflowError AS.row_bytes("Mono12Packed", typemax(Int) ÷ 2)
        @test_throws OverflowError AS.row_bytes("Mono16", typemax(Int) ÷ 2 + 1)
        # a geometry that fits decodes as before through the same checks
        @test AS.unpack_packed!(zeros(UInt16, 1, 2), AS.FrameLayout(2, 1, 3, 3, "Mono12Packed"),
                                CheckedBytes(UInt8[0x12, 0x43, 0x65])) == UInt16[0x0123 0x0654]
    end

    @testset "Failure: a code at every call of sequence, getdata, live and getlastframe" begin
        zfresh(; kwargs...) = opened(fake = FakeAtCore(zyla_camera(); polls_before_frame = 0); kwargs...)
        function all_calls_fail(run, restart; kwargs...)
            camera, fake = zfresh(; kwargs...)
            before = length(calls(fake))
            run(camera)
            names = [(c.name, c.feature) for c in calls(fake)[before+1:end]]
            n = length(names)
            @test n > 20
            for k in 1:n
                camera, fake = zfresh(; kwargs...)
                inject!(fake; nth = before + k, code = 10)
                err = try run(camera) catch e e end
                @test err isa Exception
                @test camera.phase === :idle && running_invariant(camera)
                @test violations(fake) == String[]
                @test queued_count(fake.cameras[1]) == 0 && isempty(camera.pending)
                # a stop that failed leaves the camera running, and the caller was told; any other failure stopped it
                stop_failed = names[k] == (:AT_Command, "AcquisitionStop")
                stop_failed || @test !fake.cameras[1].acquiring
                stop_failed && abort(camera)
                restart(camera)                                                   # startable again, the injection spent
                @test isempty(camera.buffers) && violations(fake) == String[]
            end
            return n, before
        end
        restart_sequence(camera) = (sequence(camera); @test getdata(camera) == full_stack(0:camera.sequence_length-1))

        @testset "sequence" begin
            n, _ = all_calls_fail(sequence, restart_sequence; sequence_length = 10)
            @test n > 30
        end

        @testset "sequence and getdata(camera), the ring recycling its buffers" begin
            run(c) = (sequence(c); getdata(c))
            n, before = all_calls_fail(run, restart_sequence; sequence_length = 12, frame_rate = 10.0)
            camera, fake = zfresh(sequence_length = 12, frame_rate = 10.0)
            run(camera)
            names = [(c.name, c.feature) for c in calls(fake)[before+1:end]]
            arrived = findlast(c -> c[1] === :AT_WaitBuffer, names)
            @test names[arrived+1:end] == [(:AT_Command, "AcquisitionStop"), (:AT_Flush, "")] && arrived + 2 == n
            # the frames were read, only the stop failed
            for k in arrived+1:n
                camera, fake = zfresh(sequence_length = 12, frame_rate = 10.0)
                inject!(fake; nth = before + k, code = 10)
                err = try run(camera) catch e e end
                @test err isa AS.AndorSDK3Error && err.name == "AT_ERR_CONNECTION"      # thrown, and no stack returned
                @test camera.frames_read == 12 && camera.frames_delivered == 11       # the last frame's call threw
            end
        end

        @testset "sequence and a bundle" begin
            run(c) = (sequence(c); getdata(c, 4); getdata(c, 4))
            all_calls_fail(run, restart_sequence; sequence_length = 12, frame_rate = 10.0)
        end

        @testset "live, getlastframe and abort" begin
            run(c) = (live(c); getlastframe(c); getlastframe(c); abort(c))
            restart_live(c) = (live(c); @test getlastframe(c) == stamped(0, 1, 1, 40, 60); abort(c))
            all_calls_fail(run, restart_live)
        end

        @testset "sequence and getlastframe" begin
            run(c) = (sequence(c); getlastframe(c); getlastframe(c); abort(c))
            all_calls_fail(run, restart_sequence; sequence_length = 12, frame_rate = 10.0)
        end
    end

    @testset "Failure: the operation fails and the stop fails too" begin
        camera, fake = streaming(frames = 4, frame_timeout_s = 0.05, polls = 10^9)
        cam = fake.cameras[1]
        sequence(camera)
        inject!(fake; call = :AT_Command, feature = "AcquisitionStop", code = 10, times = -1)
        err = try getdata(camera) catch e e end
        @test err isa ErrorException && occursin("no frame within", err.msg)      # the first error is the one thrown
        # the stop did not take; the caller was told
        @test camera.phase === :idle && cam.acquiring
        clear_injections!(fake)
        abort(camera)
        @test !cam.acquiring && queued_count(cam) == 0 && violations(fake) == String[]
        # a stop that fails after every frame was read: thrown, no stack
        camera, fake = streaming(frames = 4)
        sequence(camera)
        inject!(fake; call = :AT_Command, feature = "AcquisitionStop", code = 10)
        err = try getdata(camera) catch e e end
        @test err isa AS.AndorSDK3Error && err.feature == "AcquisitionStop"
        @test camera.phase === :idle && calls(fake)[end].name === :AT_Flush && violations(fake) == String[]
    end

    @testset "Failure: a library that returns a buffer the driver never queued, or one of the wrong size" begin
        camera, fake = streaming(frames = 4)
        fake.cameras[1].bogus_address = true
        sequence(camera)
        err = try getdata(camera) catch e e end
        @test err isa ErrorException && occursin("has not queued", err.msg) && camera.phase === :idle
        camera, fake = streaming(frames = 4)
        fake.cameras[1].short_return = 16
        sequence(camera)
        err = try getdata(camera) catch e e end
        @test err isa ErrorException && occursin("bytes for a frame of", err.msg) && camera.phase === :idle
        @test violations(fake) == String[]
    end

    @testset "Failure: a known address the library returns again after it came back is refused (M1)" begin
        # a ring of 6: none is queued again
        camera, fake = streaming(frames = 6, rate = 10.0, polls = 10^9)
        cam = fake.cameras[1]
        cam.duplicate_after = 2                                                 # the third return is the second again
        sequence(camera)
        deliver!(cam, 6)
        err = try getdata(camera) catch e e end
        @test err isa ErrorException && occursin("has not queued", err.msg)
        @test camera.phase === :idle && camera.frames_read == 2 && queued_count(cam) == 0
        @test violations(fake) == String[]
    end

    @testset "Failure: a stack too large to allocate stops the acquisition and throws the allocation's error" begin
        camera, fake = streaming(frames = 4, rate = 10.0, polls = 10^9)
        cam = fake.cameras[1]
        cam.features["FrameCount"].hi = typemax(Int)
        camera.sequence_length = 2^40                                           # 2^40 frames of 40 x 60: petabytes
        sequence(camera)
        n = length(calls(fake))
        err = try getdata(camera) catch e e end
        @test err isa OutOfMemoryError
        @test since(fake, n) == [(:AT_Command, "AcquisitionStop"), (:AT_Flush, "")]
        @test camera.phase === :idle && !cam.acquiring && queued_count(cam) == 0
        @test violations(fake) == String[]
    end

    @testset "A frame is copied once: decoded straight into the stack, or into the matrix getlastframe returns" begin
        # The frames are written before each measurement, so what is counted is the driver's. The count is of the whole
        # process, and getlastframe lets other tasks run between frames, so the least of five is taken.
        camera, fake = streaming(cam = zyla_camera(width = 400, height = 300), frames = 1000, rate = 10.0, polls = 10^9)
        cam = fake.cameras[1]
        frame_bytes = 400 * 300 * 2
        sequence(camera)                                                        # a ring of 8
        deliver!(cam, 8); getdata(camera, 4); getlastframe(camera); getdata(camera, 4)   # compiled
        least(read, after) = minimum(1:5) do _
            deliver!(cam, 8)
            bytes = @allocated read()
            after()
            bytes
        end
        # the stack, and no frame more
        @test 8frame_bytes <= least(() -> getdata(camera, 8), () -> nothing) < 9frame_bytes
        # the 8 read, and the copy returned (then delivered, so the next round reads anew)
        @test 9frame_bytes <= least(() -> getlastframe(camera), () -> getdata(camera, 8)) < 10frame_bytes
        abort(camera)
        @test violations(fake) == String[]
    end

    @testset "A getdata planned before its sequence ended and a new one began reads nothing of the new one (M10)" begin
        camera, fake = streaming(frames = 4, rate = 10.0)
        sequence(camera)
        @test getlastframe(camera) == stamped(3, 1, 1, 40, 60)                  # the last frame: the sequence stopped
        @test camera.phase === :idle && length(camera.pending) == 4
        # what getdata(camera) fixed at its start
        plan = AS.plan_read(camera, nothing)
        @test plan.frames == 4
        abort(camera)
        sequence(camera)
        n = length(calls(fake))
        err = try AS.run_read(camera, plan, "getdata") catch e e end
        @test err isa ErrorException && occursin("stopped by abort", err.msg)
        @test length(calls(fake)) == n && camera.phase === :acquiring
        @test camera.frames_read == 0 && camera.frames_delivered == 0 && isempty(camera.pending)
        @test getdata(camera) == full_stack(0:3)
        @test violations(fake) == String[]
    end

    @testset "A read waiting between polls makes no further library call once another read's failure stopped the \
              camera" begin
        camera, fake = streaming(frames = 20, rate = 10.0, polls = 10^9, frame_timeout_s = 2.0)
        sequence(camera)
        polled() = count(c -> c.name === :AT_WaitBuffer, calls(fake))
        bundle = @async getdata(camera, 5)
        @test timedwait(() -> polled() >= 1, 10.0; pollint = 0.001) === :ok    # the bundle reader waits between polls
        inject!(fake; call = :AT_WaitBuffer, code = 10)                         # the preview's poll fails
        err = try getlastframe(camera) catch e e end
        @test err isa AS.AndorSDK3Error && err.code == 10
        @test camera.phase === :idle && !fake.cameras[1].acquiring
        n = polled()
        err = try fetch(bundle) catch e e end
        @test err isa TaskFailedException && err.task.exception isa ErrorException &&
              occursin("stopped by abort or shutdown, or by another read's failure", err.task.exception.msg)
        @test polled() == n                                                    # it made no further poll
        @test violations(fake) == String[]
    end

    @testset "abort from a second task" begin
        @testset "during getdata's wait: getdata throws, and the stop is not repeated" begin
            camera, fake = streaming(frames = 8, frame_timeout_s = 60.0, polls = 10^9)
            task = Ref{Any}(nothing)
            polled = Ref(0)
            fake.hook = c -> if c.name === :AT_WaitBuffer
                polled[] += 1
                polled[] == 3 && (task[] = @async abort(camera))
            end
            sequence(camera)
            n = length(calls(fake))
            err = try getdata(camera, 4) catch e e end
            @test err isa ErrorException && occursin("getdata stopped by abort", err.msg)
            wait(task[])
            @test camera.phase === :idle && running_invariant(camera)
            fresh = since(fake, n)
            @test count(==((:AT_Command, "AcquisitionStop")), fresh) == 1
            @test fresh[end-1:end] == [(:AT_Command, "AcquisitionStop"), (:AT_Flush, "")]
            @test !fake.cameras[1].acquiring && queued_count(fake.cameras[1]) == 0 && isempty(camera.pending)
            @test violations(fake) == String[]
        end

        @testset "during getdata(camera) after a bundle: nothing is returned, nothing is counted for a new \
                  acquisition" begin
            camera, fake = streaming(frames = 8, frame_timeout_s = 60.0, polls = 10^9)
            sequence(camera)
            deliver!(fake.cameras[1], 2)
            @test getdata(camera, 2) == full_stack(0:1)
            task = Ref{Any}(nothing)
            polled = Ref(0)
            fake.hook = c -> if c.name === :AT_WaitBuffer
                polled[] += 1
                polled[] == 2 && (task[] = @async (abort(camera); sequence(camera)))   # replaced by a new sequence
            end
            err = try getdata(camera) catch e e end
            @test err isa ErrorException && occursin("stopped by abort", err.msg)
            wait(task[])
            # the new one is left alone
            @test camera.phase === :acquiring && camera.frames_delivered == 0 && fake.cameras[1].acquiring
            abort(camera)
            @test violations(fake) == String[]
        end

        @testset "during getlastframe's wait in a live view: nothing, with no error, and the stop is the abort's" begin
            camera, fake = streaming(frames = 4, frame_timeout_s = 60.0, polls = 10^9)
            live(camera)
            task = Ref{Any}(nothing)
            polled = Ref(0)
            fake.hook = c -> if c.name === :AT_WaitBuffer
                polled[] += 1
                polled[] == 3 && (task[] = @async abort(camera))
            end
            n = length(calls(fake))
            @test getlastframe(camera) === nothing
            wait(task[])
            @test camera.phase === :idle && running_invariant(camera)
            fresh = since(fake, n)
            @test count(==((:AT_Command, "AcquisitionStop")), fresh) == 1
            @test fresh[end-1:end] == [(:AT_Command, "AcquisitionStop"), (:AT_Flush, "")]
            @test !fake.cameras[1].acquiring && queued_count(fake.cameras[1]) == 0
            @test violations(fake) == String[]
        end

        @testset "shutdown during getdata's wait" begin
            camera, fake = streaming(frames = 8, frame_timeout_s = 60.0, polls = 10^9)
            task = Ref{Any}(nothing)
            polled = Ref(0)
            fake.hook = c -> if c.name === :AT_WaitBuffer
                polled[] += 1
                polled[] == 3 && (task[] = @async shutdown(camera))
            end
            sequence(camera)
            err = try getdata(camera, 4) catch e e end
            @test err isa ErrorException && occursin("stopped by abort or shutdown", err.msg)
            wait(task[])
            @test camera.phase === :closed && violations(fake) == String[]
        end
    end

    @testset "Every library call is made with the camera's lock held" begin
        held = Bool[]
        fake = FakeAtCore(zyla_camera(); polls_before_frame = 0)
        camera = Ref{Any}(nothing)
        fake.hook = c -> push!(held, camera[] !== nothing && islocked(camera[].lock))
        camera[] = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, sequence_length = 12, frame_rate = 10.0)
        initialize(camera[])
        sequence(camera[]); getdata(camera[], 5); getlastframe(camera[]); getdata(camera[]); sequence(camera[])
        abort(camera[]); live(camera[]); getlastframe(camera[]); getdata(camera[]); abort(camera[])
        @test !isempty(held) && all(held)
        @test violations(fake) == String[]
    end

    @testset "The shared panel's window runs a live view and a sequence" begin
        quiet(f) = Base.CoreLogging.with_logger(f, Base.CoreLogging.NullLogger())
        ended(tasks...) = timedwait(() -> all(istaskdone, tasks), 10.0; pollint = 0.005) === :ok

        # the frame loop on a live view: frames of the right shape, new each time, and abort ends it
        camera, fake = streaming(frames = 4, polls = 0)
        live(camera)
        shown = Matrix{UInt16}[]
        reader, display_task, _ = CI.run_live_loop(camera; fps = 500) do frame
            push!(shown, frame)
        end
        @test timedwait(() -> length(shown) >= 3, 10.0; pollint = 0.005) === :ok
        abort(camera)
        @test ended(reader, display_task)
        @test all(f -> size(f) == (40, 60), shown)
        @test allunique(shown)
        @test camera.phase === :idle && violations(fake) == String[]

        # the whole window: it shows a frame (its corner text turns from the placeholder into the frame's
        # "[min max]"), and closing it stops the loop and the camera
        # The text is the Text plot's positional argument, and the test keeps a reference to the observable that holds
        # it. On Makie 0.21 (the oldest the GLMakie 0.10 bound allows) that is `plot[1]`, the panel's own observable,
        # and there is no `:arg1`; on Makie 0.24 `plot[1]` is the converted positions and the argument is
        # `plot[:arg1]`, which follows the panel's observable. The one whose value is a string is taken.
        function shown_text()
            plot = only(p for p in GLMakie.current_figure().content[1].scene.plots if p isa GLMakie.Makie.Text)
            return plot[1][] isa AbstractString ? plot[1] : plot[:arg1]
        end
        for (start, label) in ((CI.start_live, "live"), (CI.start_sequence, "sequence"))
            camera, fake = streaming(frames = 1000, rate = 100.0)
            task = quiet(() -> start(camera))
            @test camera.is_running
            shown = shown_text()
            @test shown[] == "Initial Text" || startswith(shown[], "[")
            @test timedwait(() -> startswith(shown[], "["), 30.0; pollint = 0.01) === :ok
            @test occursin(r"^\[\d+ \d+\]$", shown[])
            GLMakie.closeall()
            @test timedwait(() -> !camera.is_running && camera.phase === :idle, 10.0; pollint = 0.01) === :ok
            task isa Task && @test ended(task)
            @test queued_count(fake.cameras[1]) == 0 && !fake.cameras[1].acquiring
            @test violations(fake) == String[]
        end
    end

    @testset "The docstrings say what the driver does now" begin
        text = string(Base.Docs.doc(Base.Docs.Binding(AS, :AndorSDK3Camera)))
        @test !occursin("[limitation]", text) && !occursin("throw, making no library call", text)
        @test occursin("Mono12Packed", text) && occursin("frame_rate", text)
        for (name, sig) in ((:live, Tuple{AndorSDK3Camera}), (:sequence, Tuple{AndorSDK3Camera}),
                            (:getlastframe, Tuple{AndorSDK3Camera}), (:getdata, Tuple{AndorSDK3Camera}),
                            (:getdata, Tuple{AndorSDK3Camera,Integer}))
            doc = string(Base.Docs.doc(Base.Docs.Binding(CI, name), sig))
            @test occursin("AndorSDK3Camera", doc) && !occursin("not available in this version", doc)
        end
    end
end

end # module AndorSDK3Tests
