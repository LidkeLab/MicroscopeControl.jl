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

# A fake whose camera delivers at the first poll: `capture` then returns before it compares the clock with its deadline,
# so a test about the lifecycle or the trigger cannot fail on a slow machine.
first_poll(cameras...) = FakeAtCore(cameras...; polls_before_frame = 0)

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

        # the call site: every operation that may open an index refuses, with no library call, whether or not the library
        # is up; the binding supplies the folder and the account, so a temporary folder stands in for /tmp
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
            camera, fake = opened(features = ["PixelEncoding" => "Mono12Packed"])
            err = try capture(camera) catch e e end
            @test err isa ErrorException && occursin("Mono12Packed", err.msg)
            @test camera.phase === :idle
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
            @test at((:AT_SetEnumString, "TriggerMode")) < at((:AT_SetFloat, "ExposureTime")) < at((:AT_SetInt, "AOIWidth")) <
                  at((:AT_SetEnumString, "CycleMode")) < at((:AT_SetInt, "FrameCount")) <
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
        # the camera delivers at the second poll and the clock advances 1 ms per read, so the deadline (over a second) is
        # never reached by the two polls and the injection by call number lands on the same call in every run, however
        # slow the machine. `longest_wait` is the longest run of polls with nothing between them: a driver that swallowed
        # an injected failure and waits for a frame that was never queued exceeds two and fails, where it would otherwise
        # poll until the deadline.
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
        @test camera.phase === :idle && cam.acquiring                            # the stop did not take; the caller was told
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
        @testset "on an idle camera it reads CameraAcquiring, sends no stop, and flushes" begin
            camera, fake = opened()
            n = length(calls(fake))
            abort(camera)
            @test [(c.name, c.feature) for c in calls(fake)[n+1:end]] ==
                  [(:AT_GetBool, "CameraAcquiring"), (:AT_Flush, "")]
            @test camera.phase === :idle && running_invariant(camera)
            @test violations(fake) == String[]
            # a library that refuses a stop when nothing runs: abort on a fresh camera and after a capture do not throw
            camera, fake = opened()
            fake.cameras[1].idle_stop_code = 5
            abort(camera)
            fake.cameras[1].idle_stop_code = 0
            capture(camera)
            fake.cameras[1].idle_stop_code = 5
            abort(camera)
            @test camera.phase === :idle && violations(fake) == String[]
        end

        @testset "an acquisition nobody told the driver about is stopped" begin
            camera, fake = opened()
            fake.cameras[1].acquiring = true
            n = length(calls(fake))
            abort(camera)
            @test !fake.cameras[1].acquiring && camera.phase === :idle
            @test [(c.name, c.feature) for c in calls(fake)[n+1:end]] ==
                  [(:AT_GetBool, "CameraAcquiring"), (:AT_Command, "AcquisitionStop"), (:AT_Flush, "")]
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

        @testset "each step failing alone and together: the close follows a failed stop, the first failure is thrown" begin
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
        # a fake that stands for the real library: none after a failed first initialization, one at the retry, and no more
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

    @testset "At exit the driver's hook runs before an application's earlier one, which finds the library finished" begin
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
        fake = first_poll(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"), zyla_camera(serial = "TEST-C"))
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

        @testset "each finished cycle is stopped, and an abort on the idle camera after them sends no stop" begin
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

        @testset "a stop whose flush succeeds drops the buffers" begin
            camera, fake = opened()
            capture(camera)
            @test isempty(camera.buffers) && isempty(camera.queued)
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
            fake.cameras[1].idle_stop_code = 0                                          # (a Zyla refuses a stop when idle)
            AS.stop_if_current!(camera, camera.acquisition_id)                          # the current one: the stop
            @test [c.name for c in calls(fake)[n+1:end]] == [:AT_Command, :AT_Flush]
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
        sent_exposure(fake, n = 0) = count(c -> c.name === :AT_SetFloat && c.feature == "ExposureTime", calls(fake)[n+1:end])
        camera, fake = opened(fake = first_poll(zyla_camera()), trigger_mode = AS.EXTERNAL_EXPOSURE, frame_timeout_s = 5.0)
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
        no_exposure_set(fake, n) = !any(c -> c.name === :AT_SetFloat && c.feature == "ExposureTime", calls(fake)[n+1:end])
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

        @testset "a buffer whose flush or close failed stays referenced after the camera is dropped" begin
            # one helper per case, so nothing in this frame holds the camera or the buffer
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
                fail_close && inject!(fake; call = :AT_Close, code = 10)
                try shutdown(camera) catch end
                clear_injections!(fake)
                return ref, fake, other
            end
            for fail_close in (false, true)
                ref, fake, other = strand(fail_close)
                GC.gc(); GC.gc()
                @test ref.value !== nothing
                @test fake.cameras[1].open == fail_close
            end
            # a failed close alone, with no failed flush before it to keep the buffer already
            function strand_close()
                fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
                other = AndorSDK3Camera(serial = "TEST-B", sdk = fake, unique_id = "b")
                initialize(other)
                camera = AndorSDK3Camera(serial = "TEST-A", sdk = fake)
                initialize(camera)
                push!(camera.buffers, zeros(UInt8, 64))               # as if the library still held it
                ref = WeakRef(camera.buffers[1])
                inject!(fake; call = :AT_Close, code = 10)
                try shutdown(camera) catch end
                clear_injections!(fake)
                return ref, fake, other
            end
            ref, fake, other = strand_close()
            GC.gc(); GC.gc()
            @test ref.value !== nothing
            @test fake.cameras[1].open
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
        # the exposure the camera will use changes when the region is sent, the last setting (the sensor's timing is coupled)
        fake.hook = c -> (c.name === :AT_SetInt && c.feature == "AOITop" && (cam.features["ExposureTime"].value = 0.0123))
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

    @testset "initialize and list_cameras hold the registry lock from the library's initialization through the open" begin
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
        @test AS.elapsed_s(UInt64(5), typemax(UInt64) - UInt64(4)) ≈ 10e-9
        camera, fake = opened(frame_timeout_s = 1.0)
        # the clock wraps between the start and the first look, two seconds later
        reading = Ref(typemax(UInt64) - UInt64(1_000_000_000))
        fake.clock = () -> (now = reading[]; reading[] += UInt64(2_000_000_000); now)
        err = try capture(camera) catch e e end
        @test err isa ErrorException && occursin("no frame within 1.0 s", err.msg)
        @test camera.phase === :idle && violations(fake) == String[]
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

end # module AndorSDK3Tests
