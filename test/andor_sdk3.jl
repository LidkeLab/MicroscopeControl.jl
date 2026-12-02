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

# What the scratch check reads of an entry through its file-system seam: the owner, and whether it is a link.
struct Looked
    uid::Int
    link::Bool
end
Base.islink(s::Looked) = s.link
Base.ispath(::Looked) = true

# What `f` throws and the exceptions Julia holds for it (oldest first, the thrown one last): the failures that came with
# an error travel there. `(nothing, [])` when `f` returns.
function thrown(f)
    try
        f()
        return (nothing, Any[])
    catch e
        return (e, Any[x.exception for x in current_exceptions()])
    end
end

# Whether the running task holds `l`: `trylock` takes a reentrant hold for the holder and refuses anyone else.
owns(l::ReentrantLock) = islocked(l) && trylock(l) && (unlock(l); true)

# Ctrl-C arriving while the running task waits for `l`: a second task takes `l`, lets the running task go on to its wait,
# throws an InterruptException into it and lets go. Call it inside the library call after which the wait comes; the
# tasks hand over only where they yield, and the running task yields nowhere before it waits for `l`, so the second
# task runs again exactly when the first is queued behind it, and it is deterministic.
function interrupt_at_next_wait(l::ReentrantLock)
    victim = current_task()
    @async @lock l begin
        yield()
        istaskdone(victim) || schedule(victim, InterruptException(); error = true)
    end
    yield()
    return nothing
end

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

    @testset "The driver's source has one deferral and writes no log message" begin
        dir = joinpath(pkgdir(MicroscopeControl), "src", "hardware_implementations", "andor_sdk3")
        code = Dict(f => join(filter(l -> !startswith(strip(l), "#"), readlines(joinpath(dir, f))), "\n")
                    for f in readdir(dir) if endswith(f, ".jl"))
        # Ctrl-C is deferred in one place, `deferred!`, which catches inside the region: a bare deferral whose body throws
        # with a signal pending skips the enclosing `finally`, and a `@lock` around it stays held
        @test sum(count("disable_sigint", c) for c in values(code)) == 1
        body = match(r"function deferred!\(.*?\n    end\n    return nothing\nend"s, code["helpers.jl"])
        @test body !== nothing && count("Base.disable_sigint", body.match) == 1
        # no log message, on any path: the failures travel in the exception or are recorded
        for (file, c) in code
            @test isempty([m.match for m in eachmatch(r"@(warn|error|info|debug|logmsg)\b", c)])
            @test !occursin("Logging", c) && !occursin("with_logger", c)
        end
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

        # the call site: every operation that may open an index refuses, with no library call, whatever the library's
        # count; the binding supplies the folder and the account, so a temporary folder stands in for /tmp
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
                @test isempty(calls(fake)) && camera.phase === :closed && !camera.library_held
                err = try AS.list_cameras(fake) catch e e end
                @test err isa ErrorException && occursin(file, err.msg)
                @test isempty(calls(fake))
                # the files are the process's own: it opens, and a second camera is checked again
                fake.uid = uid
                initialize(camera)
                @test camera.phase === :idle && fake.initialised
                fake.uid = uid + 1                    # one appeared (or changed hands) while the first camera holds the library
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
            @test !fake.initialised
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
            @test !fake.initialised
            @test camera.phase === :closed && camera.handle == -1 && !camera.library_held
            @test violations(fake) == String[]
        end

        @testset "no camera listed at all names the two Linux causes" begin
            fake = FakeAtCore()
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
            err = try initialize(camera) catch e e end
            @test err isa ErrorException
            @test occursin("libusb-1.0-0-dev", err.msg) == Sys.islinux()
            @test occursin("usbfs_memory_mb", err.msg) == Sys.islinux()
            @test !fake.initialised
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
            @test occursin("index 0: could not be opened: AT_ERR_DEVICEINUSE (38)", err.msg)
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
            fake.cameras[1].features["MetadataEnable"].value = true      # the camera was changed behind the driver's back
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
            # Andor's own sequence, even though the fixed cycle ended by itself: stop, flush, read CameraAcquiring
            @test names[end-2:end] == [(:AT_Command, "AcquisitionStop"), (:AT_Flush, ""), (:AT_GetBool, "CameraAcquiring")]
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
            @test @lock(camera.lock, AS.frame_deadline_s(camera)) == 5.0
            camera.trigger_mode = AS.INTERNAL
            camera.frame_timeout_s = nothing
            # the camera's cycle time (1 / FrameRate = 0.02 s) is longer than exposure plus readout here
            @test @lock(camera.lock, AS.frame_deadline_s(camera)) ≈ 2 * 0.02 + 1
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
                # AcquisitionStop itself failed, which the stop absorbs: it flushes and reads CameraAcquiring anyway,
                # and a camera found stopped is a confirmed stop
                @test names[k] == (:AT_Command, "AcquisitionStop")
                @test capture(camera) == expected_frame(1, 1, 40, 60)
                @test camera.phase === :idle && camera.last_error === nothing
                after = [(c.name, c.feature) for c in calls(fake)[before+k+1:end]]
                @test after == [(:AT_Flush, ""), (:AT_GetBool, "CameraAcquiring")]
            else
                # the frame was read; only its stop failed: the frame is returned and the camera refuses to start
                frame = capture(camera)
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
        camera, fake = opened(frame_timeout_s = 0.05)
        cam = fake.cameras[1]
        cam.never_deliver = true
        inject!(fake; call = :AT_Command, feature = "AcquisitionStop", code = 10, times = -1)
        err, stack = thrown(() -> capture(camera))
        @test err isa ErrorException && occursin("no frame within", err.msg)     # the operation's error is the one thrown
        # the stop's failure travels beneath it: the caller's exception stack lists the stop that failed too
        @test any(x -> x isa AS.AndorSDK3Error && x.feature == "AcquisitionStop", stack) && stack[end] === err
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
        camera.frame_timeout_s = 60.0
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
        @testset "on an idle camera it runs the same confirmed stop" begin
            camera, fake = opened()
            n = length(calls(fake))
            abort(camera)
            @test [(c.name, c.feature) for c in calls(fake)[n+1:end]] ==
                  [(:AT_Command, "AcquisitionStop"), (:AT_Flush, ""), (:AT_GetBool, "CameraAcquiring")]
            @test camera.phase === :idle && running_invariant(camera)
            @test violations(fake) == String[]
        end

        @testset "an acquisition nobody told the driver about is stopped" begin
            camera, fake = opened()
            fake.cameras[1].acquiring = true
            abort(camera)
            @test !fake.cameras[1].acquiring && camera.phase === :idle
            @test violations(fake) == String[]
        end

        @testset "an idle camera that cannot be read leaves :unknown, never :idle and startable" begin
            camera, fake = opened()
            fake.cameras[1].acquiring = true
            inject!(fake; call = :AT_GetBool, feature = "CameraAcquiring", code = 10, times = -1)
            err = try abort(camera) catch e e end
            @test err isa AS.AndorSDK3Error && err.call == "AT_GetBool"
            @test camera.phase === :unknown && camera.is_running && camera.last_error === err
            @test_throws ErrorException capture(camera)
            clear_injections!(fake)
            abort(camera)
            @test camera.phase === :idle && !fake.cameras[1].acquiring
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
            # the abort's stop is the only one: the start's flush, then the abort's stop, flush and read; the waiting
            # capture's cleanup finds its acquisition replaced and makes no call
            @test count(==((:AT_Command, "AcquisitionStop")), fresh) == 1
            @test count(==((:AT_Flush, "")), fresh) == 2
            @test fresh[end-2:end] == [(:AT_Command, "AcquisitionStop"), (:AT_Flush, ""), (:AT_GetBool, "CameraAcquiring")]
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
            camera, fake = opened(frame_timeout_s = 0.05)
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
            camera, fake = opened(frame_timeout_s = 0.05)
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

    # --- Round 1 of the review: the rules below each fail when the rule is removed ---------------------------------

    @testset "The stop is confirmed by the flush and a final CameraAcquiring of false" begin
        @testset "a camera still acquiring after a successful stop command ends :unknown: capture, abort, shutdown" begin
            camera, fake = opened(frame_timeout_s = 60.0)
            cam = fake.cameras[1]
            cam.stuck_acquiring = true
            frame = capture(camera)
            @test frame == expected_frame(1, 1, 40, 60)                      # the frame is whole and is returned
            @test camera.phase === :unknown && running_invariant(camera)
            @test camera.last_error isa ErrorException && occursin("still reports CameraAcquiring", camera.last_error.msg)
            err = try capture(camera) catch e e end
            @test err isa ErrorException && occursin("abort", err.msg)
            err = try abort(camera) catch e e end
            @test err isa ErrorException && occursin("still reports CameraAcquiring", err.msg)
            @test camera.phase === :unknown
            err = try shutdown(camera) catch e e end
            @test err isa AS.AndorSDK3ShutdownError && [s for (s, _) in err.failures] == ["stop"]
            @test camera.phase === :closed                                    # the close was still attempted, and worked
            # the same camera stuck at the deadline: the operation's error is what is thrown, the phase is :unknown
            camera, fake = opened(frame_timeout_s = 0.05)
            fake.cameras[1].never_deliver = true
            fake.cameras[1].stuck_acquiring = true
            err, stack = thrown(() -> capture(camera))
            @test err isa ErrorException && occursin("no frame within", err.msg)
            @test any(x -> x isa ErrorException && occursin("still reports CameraAcquiring", x.msg), stack) && stack[end] === err
            @test camera.phase === :unknown
            fake.cameras[1].stuck_acquiring = false
            abort(camera)
            @test camera.phase === :idle && camera.last_error === nothing
            @test violations(fake) == String[]
        end

        @testset "a stop on a camera that is not acquiring: the library may answer either way" begin
            for code in (0, 5)
                camera, fake = opened()
                fake.cameras[1].idle_stop_code = code
                for _ in 1:3                                   # each cycle ends by itself, and the stop follows
                    @test capture(camera) == expected_frame(1, 1, 40, 60)
                    @test camera.phase === :idle && camera.last_error === nothing
                end
                abort(camera)
                @test camera.phase === :idle && camera.last_error === nothing
                @test violations(fake) == String[]
            end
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
            before = length(AS.LEAKED_BUFFERS)
            @test AS.LEAK_LOCK isa Threads.SpinLock            # the buffers are kept without a wait a task interrupt can land in
            err, stack = thrown(() -> capture(camera))
            @test err isa ErrorException && occursin("no frame within", err.msg)
            @test any(x -> x isa AS.AndorSDK3Error && x.call == "AT_Flush", stack)
            @test camera.phase === :unknown && isempty(camera.buffers) && isempty(camera.queued)
            @test length(AS.LEAKED_BUFFERS) == before + 1
            @test length(cam.input) == 1                                      # the library still holds the address ...
            @test pointer(AS.LEAKED_BUFFERS[end]) == first(cam.input)[1]      # ... and the driver still holds the buffer
            clear_injections!(fake)
            abort(camera)
            @test camera.phase === :idle && queued_count(cam) == 0
            @test violations(fake) == String[]
        end

        @testset "a stop whose flush succeeds drops the buffers; no buffer is kept" begin
            camera, fake = opened()
            before = length(AS.LEAKED_BUFFERS)
            capture(camera)
            @test length(AS.LEAKED_BUFFERS) == before && isempty(camera.buffers)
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
            @test [c.name for c in calls(fake)[n+1:end]] == [:AT_Command, :AT_Flush, :AT_GetBool]
            # a closed camera is not touched by a stop, whatever asks for it
            shutdown(camera)
            n = length(calls(fake))
            @test @lock(camera.lock, AS.stop!(camera)) === nothing
            @test length(calls(fake)) == n && camera.phase === :closed && !camera.is_running
            @test violations(fake) == String[]
        end
    end

    @testset "capture's wait refuses a camera that is no longer acquiring, and a trigger mode that did not take" begin
        camera, fake = opened(frame_timeout_s = 60.0)
        fake.polls_before_frame = 1000
        polled = Ref(0)
        fake.hook = c -> (c.name === :AT_WaitBuffer && (polled[] += 1; polled[] == 3 && AS.set_phase!(camera, :unknown)))
        err = try capture(camera) catch e e end
        @test err isa ErrorException && occursin("the camera is unknown", err.msg)
        @test camera.phase === :idle && violations(fake) == String[]         # the failure ran the confirmed stop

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
        @test camera.phase === :closed && camera.handle == -1 && !camera.is_running && camera.last_error === nothing
        @test !fake.initialised && !fake.cameras[1].open
        # the waiter made no call on the closed camera, or after the library was finalized
        @test findlast(c -> c.name === :AT_FinaliseLibrary, calls(fake)) == length(calls(fake))
        @test violations(fake) == String[]
        # and the object can be initialized and used again
        fake.hook = nothing
        fake.polls_before_frame = 1
        initialize(camera)
        @test capture(camera) == expected_frame(1, 1, 40, 60)
        shutdown(camera)
        @test violations(fake) == String[]

        # the same, with the shutdown's flush failing: its buffers are kept, not freed, though the close then succeeds
        fake = FakeAtCore(zyla_camera(); polls_before_frame = 1000)
        camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, frame_timeout_s = 60.0)
        initialize(camera)
        cam = fake.cameras[1]
        polled = Ref(0)
        queued_pointer = Ref(Ptr{UInt8}(0))
        inject!(fake; call = :AT_Flush, code = 10, times = -1, skip = 1)
        fake.hook = c -> begin
            if c.name === :AT_WaitBuffer
                polled[] += 1
                polled[] == 3 && (queued_pointer[] = first(cam.input)[1]; task[] = @async(try shutdown(camera) catch e e end))
            end
        end
        outcome = Ref{Any}(nothing)
        outcome[] = (try capture(camera) catch e e end)
        outcome[] = (outcome[], fetch(task[]))
        err, result = outcome[]
        @test err isa ErrorException && occursin("stopped by abort or shutdown", err.msg)
        @test result isa AS.AndorSDK3ShutdownError && [s for (s, _) in result.failures] == ["stop"]
        @test camera.phase === :closed && isempty(camera.buffers)
        @test any(b -> pointer(b) == queued_pointer[], AS.LEAKED_BUFFERS)
        # the fake notes that the close came with a buffer still queued: the library kept it, because the flush failed
        @test violations(fake) == ["AT_Close called with 1 buffer(s) still queued"]
    end

    @testset "Ownership of the library and of handles follows the library, through failures" begin
        @testset "a failed close keeps the handle and the library, and the retry finishes" begin
            camera, fake = opened()
            inject!(fake; call = :AT_Close, code = 10)
            err = try shutdown(camera) catch e e end
            @test err isa AS.AndorSDK3ShutdownError && [s for (s, _) in err.failures] == ["close"]
            @test camera.phase === :unknown && camera.library_held && fake.cameras[1].open && fake.initialised
            @test length(AS.open_handles(fake)) == 1 && AS.LIBRARY[fake].count == 1
            @test !any(c -> c.name === :AT_FinaliseLibrary, calls(fake))
            shutdown(camera)
            @test camera.phase === :closed && isempty(AS.open_handles(fake)) && !fake.initialised
            @test violations(fake) == String[]
        end

        @testset "a probe that cannot be closed stays recorded: the library is not finalized under it, and the next use closes it" begin
            fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
            inject!(fake; call = :AT_Close, code = 10, times = 2)             # the probe of index 0, and its retry
            camera = AndorSDK3Camera(serial = "TEST-B", sdk = fake)
            initialize(camera)
            @test camera.phase === :idle && fake.cameras[1].open
            @test sort([h.index for h in AS.open_handles(fake)]) == [0, 1]
            @test [h.owner for h in AS.open_handles(fake) if h.index == 0] == [:probe]
            shutdown(camera)                                                   # B closes; A is still open
            @test fake.initialised && fake.cameras[1].open
            @test !any(c -> c.name === :AT_FinaliseLibrary, calls(fake))
            @test violations(fake) == String[]
            listing = AS.list_cameras(fake)                                    # takes the library, closes A, gives it back
            @test [(r.index, r.serial) for r in listing] == [(0, "TEST-A"), (1, "TEST-B")]
            @test !fake.initialised && all(!c.open for c in fake.cameras) && isempty(AS.open_handles(fake))
            @test violations(fake) == String[]
        end

        @testset "list_cameras never lists an index twice when a close fails" begin
            fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
            inject!(fake; call = :AT_Close, code = 10, times = -1)
            listing = AS.list_cameras(fake)
            @test [r.index for r in listing] == [0, 1] && [r.serial for r in listing] == ["TEST-A", "TEST-B"]
            @test all(r -> occursin("still open", r.model) && occursin("AT_Close returned 10 (AT_ERR_CONNECTION)", r.model), listing)
            @test fake.initialised && violations(fake) == String[]            # not finalized with handles open
            listing = AS.list_cameras(fake)                                    # still failing: each index once
            @test [r.index for r in listing] == [0, 1]
            clear_injections!(fake)
            listing = AS.list_cameras(fake)
            @test [r.index for r in listing] == [0, 1]
            @test !fake.initialised && all(!c.open for c in fake.cameras)
            @test violations(fake) == String[]
        end

        @testset "a close that fails while initialize is undone leaves :half_open with the handle, and the cause is thrown" begin
            fake = FakeAtCore(zyla_camera())
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, features = ["NoSuchFeature" => 1])
            inject!(fake; call = :AT_Close, code = 10, times = -1)
            err, stack = thrown(() -> initialize(camera))
            @test err isa ErrorException && occursin("NoSuchFeature", err.msg)
            @test any(x -> x isa AS.AndorSDK3Error && x.call == "AT_Close", stack)     # the failed undoing travels beneath it
            @test camera.phase === :half_open && camera.handle != -1 && camera.library_held
            @test fake.cameras[1].open && fake.initialised
            @test_throws ErrorException initialize(camera)                    # refused: it is open
            clear_injections!(fake)
            shutdown(camera)
            @test camera.phase === :closed && !fake.initialised && !fake.cameras[1].open
            @test violations(fake) == String[]
        end

        @testset "a failed finalize leaves the library up for the next shutdown, holder or last close" begin
            camera, fake = opened()
            inject!(fake; call = :AT_FinaliseLibrary, code = 10)
            err = try shutdown(camera) catch e e end
            @test err isa AS.AndorSDK3ShutdownError && [s for (s, _) in err.failures] == ["release the library"]
            @test camera.phase === :closed && fake.initialised
            @test AS.LIBRARY[fake].up && AS.LIBRARY[fake].count == 0
            shutdown(camera)                                                   # closed, but it retries the finalize
            @test !fake.initialised && !AS.LIBRARY[fake].up
            @test violations(fake) == String[]

            camera, fake = opened()
            inject!(fake; call = :AT_FinaliseLibrary, code = 10)
            try shutdown(camera) catch e e end
            second = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, unique_id = "second")
            initialize(second)                                                 # takes the library without initializing it again
            @test count(c -> c.name === :AT_InitialiseLibrary, calls(fake)) == 1
            shutdown(second)                                                   # the last close finalizes it
            @test !fake.initialised && violations(fake) == String[]

            # a failed finalize after list_cameras: the next list_cameras does it
            fake = FakeAtCore(zyla_camera())
            inject!(fake; call = :AT_FinaliseLibrary, code = 10)
            @test_throws AS.AndorSDK3Error AS.list_cameras(fake)
            @test fake.initialised
            AS.list_cameras(fake)
            @test !fake.initialised && violations(fake) == String[]
        end

        @testset "list_cameras and initialize: a failure or an interrupt at every call, then the next use recovers" begin
            two() = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
            n = let fake = two()
                AS.list_cameras(fake)
                length(calls(fake))
            end
            m = let fake = two()
                initialize(AndorSDK3Camera(serial = "TEST-B", sdk = fake))
                length(calls(fake))
            end
            for (label, make) in (("code", () -> (; code = 10)), ("interrupt", () -> (; exception = InterruptException())))
                for k in 1:n
                    fake = two()
                    inject!(fake; nth = k, make()...)
                    try AS.list_cameras(fake) catch end
                    @test violations(fake) == String[]
                    clear_injections!(fake)
                    @test [r.index for r in AS.list_cameras(fake)] == [0, 1]          # a stranded probe is closed on the way
                    @test !fake.initialised && all(!c.open for c in fake.cameras) && isempty(AS.open_handles(fake))
                    @test violations(fake) == String[]
                end
                for k in 1:m
                    fake = two()
                    inject!(fake; nth = k, make()...)
                    camera = AndorSDK3Camera(serial = "TEST-B", sdk = fake)
                    try initialize(camera) catch end
                    @test camera.phase in (:closed, :idle, :unknown, :half_open) && running_invariant(camera)
                    @test violations(fake) == String[]
                    clear_injections!(fake)
                    camera.phase === :closed ? initialize(camera) : nothing
                    shutdown(camera)
                    @test camera.phase === :closed && !camera.library_held
                    @test [r.index for r in AS.list_cameras(fake)] == [0, 1]
                    @test !fake.initialised && all(!c.open for c in fake.cameras) && isempty(AS.open_handles(fake))
                    @test violations(fake) == String[]
                end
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
            @test !fake.initialised && violations(fake) == String[]
        end
    end

    @testset "Interrupts are kept through cleanup" begin
        @testset "an interrupt in the close that undoes initialize wins, with the cause beneath it" begin
            fake = FakeAtCore(zyla_camera())
            camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, features = ["NoSuchFeature" => 1])
            inject!(fake; call = :AT_Close, exception = InterruptException())
            err, stack = thrown(() -> initialize(camera))
            @test err isa InterruptException && stack[end] === err
            @test any(x -> x isa ErrorException && occursin("NoSuchFeature", x.msg), stack)
            @test camera.phase === :half_open && running_invariant(camera)
            shutdown(camera)
            @test camera.phase === :closed && !fake.initialised && violations(fake) == String[]
        end

        @testset "an interrupt in the close of a probe is thrown, and the next use recovers" begin
            fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
            inject!(fake; call = :AT_Close, exception = InterruptException())
            camera = AndorSDK3Camera(serial = "TEST-B", sdk = fake)
            @test_throws InterruptException initialize(camera)
            @test camera.phase === :closed && !camera.library_held
            initialize(camera)                                                 # closes the stranded probe on the way
            @test camera.phase === :idle && !fake.cameras[1].open
            shutdown(camera)
            @test !fake.initialised && violations(fake) == String[]
        end

        @testset "an interrupt while the trigger options are listed wins, with the refusal beneath it" begin
            camera, fake = opened()
            fake.cameras[1].features["TriggerMode"].options = ["Internal", "Software"]
            camera.trigger_mode = AS.EXTERNAL
            inject!(fake; call = :AT_GetEnumCount, exception = InterruptException())
            err, stack = thrown(() -> settriggermode!(camera))
            @test err isa InterruptException
            @test any(x -> x isa AS.AndorSDK3Error && x.call == "AT_SetEnumString", stack)      # the refusal being handled
            @test camera.phase === :idle
        end

        @testset "an interrupt in list_cameras stays an interrupt when giving back the library fails too" begin
            fake = FakeAtCore(zyla_camera())
            inject!(fake; call = :AT_GetInt, feature = "DeviceCount", exception = InterruptException())
            inject!(fake; call = :AT_FinaliseLibrary, code = 10)
            err, stack = thrown(() -> AS.list_cameras(fake))
            @test err isa InterruptException
            @test any(x -> x isa AS.AndorSDK3Error && x.call == "AT_FinaliseLibrary", stack)    # the failed release went with it
            @test fake.initialised                                             # up, held by nobody: the next use finishes it
            AS.list_cameras(fake)
            @test !fake.initialised && violations(fake) == String[]
        end

        @testset "an operation fails, then an interrupt arrives in its stop: the interrupt is what the caller gets" begin
            camera, fake = opened(frame_timeout_s = 0.05)
            fake.cameras[1].never_deliver = true
            inject!(fake; call = :AT_Command, feature = "AcquisitionStop", exception = InterruptException())
            err, stack = thrown(() -> capture(camera))
            @test err isa InterruptException
            @test any(x -> x isa ErrorException && occursin("no frame within", x.msg), stack)      # the operation's failure
            @test camera.phase === :unknown && camera.last_error isa InterruptException
            abort(camera)
            @test camera.phase === :idle && violations(fake) == String[]
        end

        @testset "export_state does not swallow an interrupt in the temperature read" begin
            camera, fake = opened()
            inject!(fake; call = :AT_GetFloat, feature = "SensorTemperature", exception = InterruptException())
            @test_throws InterruptException export_state(camera)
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
        @test @lock(camera.lock, AS.frame_deadline_s(camera)) ≈ 2 * 1.0 + 1
        cam.features["FrameRate"].value = 100.0
        camera.exposure_time = 0.5
        setexposuretime!(camera)
        @test @lock(camera.lock, AS.frame_deadline_s(camera)) ≈ 2 * (camera.exposure_time_actual + camera.readout_time_s) + 1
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
        @test late.phase === :closed && !fake2.initialised && violations(fake2) == String[]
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
            @test camera.phase === :closed && !fake.initialised && camera.roi.width == bad.width
            @test violations(fake) == String[]
        end
        fake = FakeAtCore(zyla_camera())                                       # the documented unset region is the sensor
        camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, roi = CameraROI(1, 1, 0, 0))
        initialize(camera)
        @test (camera.roi.width, camera.roi.height) == (60, 40)
    end

    @testset "What the camera reports is read after the last setting; a healthy file carries no old error" begin
        fake = FakeAtCore(zyla_camera())
        cam = fake.cameras[1]
        # the exposure the camera will use changes when the trigger mode is sent (the sensor's timing is coupled)
        fake.hook = c -> (c.name === :AT_SetEnumString && c.feature == "TriggerMode" && (cam.features["ExposureTime"].value = 0.0123))
        camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
        initialize(camera)
        @test camera.exposure_time == 0.01 && camera.exposure_time_actual == 0.0123
        cam.features["ExposureTime"].value = 0.02
        capture(camera)
        @test camera.exposure_time_actual == 0.0123
        fake.hook = nothing

        camera, fake = opened(frame_timeout_s = 60.0)
        inject!(fake; call = :AT_Command, feature = "AcquisitionStop", code = 10, times = -1)
        fake.cameras[1].stuck_acquiring = true
        capture(camera)
        @test camera.last_error !== nothing && export_state(camera)[1]["last_error"] != ""
        clear_injections!(fake)
        fake.cameras[1].stuck_acquiring = false
        abort(camera)
        @test camera.last_error === nothing && export_state(camera)[1]["last_error"] == ""
        # a failure that is then followed by shutdown and a new initialize carries nothing over either
        inject!(fake; call = :AT_Command, feature = "AcquisitionStop", code = 10, times = -1)
        fake.cameras[1].stuck_acquiring = true
        capture(camera)
        clear_injections!(fake)
        fake.cameras[1].stuck_acquiring = false
        shutdown(camera)
        initialize(camera)
        @test camera.last_error === nothing
        capture(camera)
        @test export_state(camera)[1]["last_error"] == ""
    end

    # --- Round 2 of the review: the rules below each fail when the rule is removed ---------------------------------

    @testset "The registry lock is held across every open, close, initialise and finalise" begin
        lifecycle = (:AT_InitialiseLibrary, :AT_FinaliseLibrary, :AT_Open, :AT_Close)
        held = Pair{Symbol,Bool}[]
        fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
        fake.hook = c -> c.name in lifecycle && push!(held, c.name => islocked(AS.REGISTRY_LOCK))
        b = AndorSDK3Camera(serial = "TEST-B", sdk = fake)
        initialize(b)                                        # a probe opened and closed, then the camera opened
        AS.list_cameras(fake)                                # B is held, A is probed
        shutdown(b)                                          # the camera's own close, then the finalize
        bad = AndorSDK3Camera(serial = "TEST-A", sdk = fake, features = ["NoSuchFeature" => 1])
        @test_throws ErrorException initialize(bad)          # the close that undoes an initialize
        a = AndorSDK3Camera(serial = "TEST-A", sdk = fake)
        initialize(a)
        AS.close_held!(a)                                    # called on its own
        AS.release_library!(fake, a)
        @test Set(first.(held)) == Set(lifecycle) && count(==(:AT_Close), first.(held)) >= 4
        @test all(last, held)
        @test violations(fake) == String[]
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
        # nothing about b is stale: it shuts down on its own handle, and the library is finalized last
        shutdown(b)
        @test isempty(AS.open_handles(fake)) && !fake.initialised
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
        @test isempty(AS.open_handles(fake)) && !fake.initialised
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
            @test late.phase === :closed && !other.initialised
        end
        @test length(calls(fake)) == n
        # a name that is not an owned one under that reading is not refused as owned: the camera answers instead (and
        # reads "Multitrack Count" as it reads "MultitrackCount")
        @test AS.setfeature!(camera, "Multitrack Count", 2) == 2
        err = try AS.setfeature!(camera, "Multitrack Counts", 2) catch e e end
        @test err isa ErrorException && occursin("not implemented", err.msg)
        @test violations(fake) == String[]
    end

    @testset "A probe that could not be closed is in the record, the rows and the export, even when the search finds the camera" begin
        two() = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
        failed(code) = "AndorSDK3Error: AT_Close returned $code ($(AS.AT_ERROR_NAMES[code]))"
        fake = two()
        inject!(fake; call = :AT_Close, code = 10, times = 2)             # probe of index 0, and its retry at the next probe
        camera = AndorSDK3Camera(serial = "TEST-B", sdk = fake)
        initialize(camera)
        @test camera.phase === :idle
        probes = [h for h in AS.open_handles(fake) if h.owner === :probe]
        @test [h.index for h in probes] == [0] && probes[1].errors == [failed(10)]   # one entry, though its close was tried twice
        @test export_state(camera)[1]["probes_not_closed"] == "index 0: " * failed(10)
        shutdown(camera)
        @test fake.initialised                                             # not finalized under the probe
        @test violations(fake) == String[]
        @test [r.index for r in AS.list_cameras(fake)] == [0, 1]           # the next use closes it
        @test !fake.initialised && isempty(AS.open_handles(fake))
        @test export_state(camera)[1]["probes_not_closed"] == ""

        # a listing: each stranded index is a row of its own, marked, with its own error
        fake = two()
        inject!(fake; call = :AT_Close, code = 10, times = -1)
        rows = AS.list_cameras(fake)
        @test [r.index for r in rows] == [0, 1]
        @test all(r -> occursin("still open", r.model) && occursin(failed(10), r.model), rows)

        # every distinct error an index gave is kept, in the order given, and a repeated one once
        fake = two()
        inject!(fake; call = :AT_Close, code = 10, times = 1)             # index 0, at its look
        inject!(fake; call = :AT_Close, code = 5, times = 1)              # index 0 again, at the look of index 1
        inject!(fake; call = :AT_Close, code = 10, times = 1)             # index 1
        rows = AS.list_cameras(fake)
        @test [h.errors for h in AS.open_handles(fake)] == [[failed(10), failed(5)], [failed(10)]]
        @test occursin(failed(10) * " | " * failed(5), rows[1].model) && !occursin(failed(5), rows[2].model)
        other = AndorSDK3Camera(serial = "TEST-A", sdk = fake)
        @test export_state(other)[1]["probes_not_closed"] == "index 0: $(failed(10)) | $(failed(5)); index 1: $(failed(10))"
        inject!(fake; call = :AT_Close, code = 10, times = 2)             # both fail again, with an error each already gave
        AS.list_cameras(fake)                                              # at the retry the call starts with
        @test [h.errors for h in AS.open_handles(fake)] == [[failed(10), failed(5)], [failed(10)]]    # kept once each
        AS.list_cameras(fake)
        @test !fake.initialised && isempty(AS.open_handles(fake)) && violations(fake) == String[]

        # the rows are read off the final record: a probe whose close a later look of the same call did make is an ordinary
        # row, and one that could not be read and could not be closed is marked, not a "could not open"
        fake = two()
        inject!(fake; call = :AT_Close, code = 10, times = 1)
        rows = AS.list_cameras(fake)
        @test [r.model for r in rows] == ["ZYLA-4.2P-USB3", "ZYLA-4.2P-USB3"] && [r.serial for r in rows] == ["TEST-A", "TEST-B"]
        @test !fake.initialised && isempty(AS.open_handles(fake))
        fake = two()
        inject!(fake; call = :AT_GetString, feature = "SerialNumber", code = 10, times = 1)
        inject!(fake; call = :AT_Close, code = 10, times = -1)
        rows = AS.list_cameras(fake)
        @test occursin("could not be read", rows[1].model) && occursin("still open", rows[1].model)
        @test !occursin("could not open", rows[1].model)
        clear_injections!(fake)
        AS.list_cameras(fake)
        @test !fake.initialised && violations(fake) == String[]

        # a search that fails names every index it looked at, each once, with the ownership it has at the end
        fake = two()
        inject!(fake; call = :AT_Close, code = 10, times = 1)
        err = try initialize(AndorSDK3Camera(serial = "NOPE", sdk = fake)) catch e e end
        @test err isa ErrorException && occursin("no camera with serial NOPE", err.msg)
        @test occursin("the library lists 2 camera(s)", err.msg) && occursin("index 0: ZYLA-4.2P-USB3, serial TEST-A", err.msg)
        @test occursin("index 1: ZYLA-4.2P-USB3, serial TEST-B", err.msg) && !occursin("still open", err.msg)
        @test isempty(AS.open_handles(fake)) && !fake.initialised && violations(fake) == String[]
        fake = two()
        inject!(fake; call = :AT_Close, code = 10, times = -1)
        camera = AndorSDK3Camera(serial = "NOPE", sdk = fake)
        err = try initialize(camera) catch e e end
        @test err isa ErrorException && occursin("index 0: could not be closed again, still open in this process", err.msg)
        @test occursin("index 1: could not be closed again, still open in this process", err.msg)
        @test count("index 0: could not be closed again", err.msg) == 1 && occursin(failed(10), err.msg)
        err = try initialize(camera) catch e e end
        @test err isa ErrorException && count("could not be closed again, still open in this process", err.msg) == 2
        @test count("index 0: could not be closed again", err.msg) == 1 && count("index 1: could not be closed again", err.msg) == 1

        # a stranded probe that holds the requested serial is not "already open"
        camera = AndorSDK3Camera(serial = "TEST-A", sdk = fake)
        err = try initialize(camera) catch e e end
        @test err isa ErrorException && occursin("only to read its serial", err.msg) &&
              !occursin("already open in this process", err.msg) && occursin(failed(10), err.msg)
        @test camera.phase === :closed && !camera.library_held
        clear_injections!(fake)
        initialize(camera)                                                 # the probes are closed first
        @test camera.phase === :idle && [h.owner for h in AS.open_handles(fake)] == [:camera]
        shutdown(camera)
        @test !fake.initialised && violations(fake) == String[]
    end

    @testset "A scratch folder that cannot be checked stops the operation before the library is loaded" begin
        if !Sys.isunix()
            @test_skip false
        else
            mktempdir() do root
                mine = Int(stat(root).uid)
                refuses(fake) = begin
                    err = try initialize(AndorSDK3Camera(serial = "TEST-0001", sdk = fake)) catch e e end
                    @test isempty(calls(fake)) && isempty(fake.events)       # no library call, and the library not loaded
                    @test_throws ErrorException AS.list_cameras(fake)
                    @test isempty(calls(fake)) && isempty(fake.events)
                    err
                end
                # a folder that cannot be listed
                unreadable = joinpath(root, "unreadable")
                mkdir(unreadable)
                write(joinpath(unreadable, "atdebug.log"), "x")
                chmod(unreadable, 0o000)
                try
                    if (try readdir(unreadable); false catch; true end)      # not running as root
                        fake = FakeAtCore(zyla_camera())
                        fake.scratch, fake.uid = unreadable, mine
                        err = refuses(fake)
                        @test err isa ErrorException && occursin("cannot be listed", err.msg) && occursin(unreadable, err.msg)
                        @test_throws ErrorException AS.foreign_scratch_files(unreadable, mine)
                    else
                        @test_skip false
                    end
                finally
                    chmod(unreadable, 0o700)
                end
                # an entry that cannot be inspected: the folder lists, but cannot be searched
                unsearchable = joinpath(root, "unsearchable")
                mkdir(unsearchable)
                write(joinpath(unsearchable, "atdebug.log"), "x")
                chmod(unsearchable, 0o400)
                try
                    if (try lstat(joinpath(unsearchable, "atdebug.log")); false catch; true end)
                        fake = FakeAtCore(zyla_camera())
                        fake.scratch, fake.uid = unsearchable, mine
                        err = refuses(fake)
                        @test err isa ErrorException && occursin("cannot be inspected", err.msg)
                    else
                        @test_skip false
                    end
                finally
                    chmod(unsearchable, 0o700)
                end
                # only a missing folder, a file that is gone and a link to nothing mean "no file"
                @test AS.foreign_scratch_files(joinpath(root, "absent"), mine) == Pair{String,Int}[]
                links = joinpath(root, "links")
                mkdir(links)
                symlink(joinpath(root, "nothing-here"), joinpath(links, "atdev-dangling"))
                @test AS.foreign_scratch_files(links, mine) == Pair{String,Int}[]
                # a link this account owns, to a file it owns: fine; to a file another account owns: refused, and the
                # message says it is the target
                own = joinpath(root, "own-file")
                write(own, "x")
                symlink(own, joinpath(links, "atdebug-own"))
                @test AS.foreign_scratch_files(links, mine) == Pair{String,Int}[]
                target = "/etc/passwd"
                if isfile(target) && Int(stat(target).uid) != mine
                    symlink(target, joinpath(links, "atdebug-1.log"))
                    found = AS.foreign_scratch_files(links, mine)
                    @test found == [joinpath(links, "atdebug-1.log") * " -> " * target => Int(stat(target).uid)]
                    fake = FakeAtCore(zyla_camera())
                    fake.scratch, fake.uid = links, mine
                    err = refuses(fake)
                    @test err isa ErrorException && occursin("whose target is owned by", err.msg) && occursin(target, err.msg)
                else
                    @test_skip false
                end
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

    @testset "An interrupt keeps the failures that came with it" begin
        # discovery: the library refuses to read the camera, and an interrupt arrives in the close of its probe
        fake = FakeAtCore(zyla_camera())
        inject!(fake; call = :AT_GetString, feature = "CameraModel", code = 10)
        inject!(fake; call = :AT_Close, exception = InterruptException())
        err, stack = thrown(() -> AS.list_cameras(fake))
        @test err isa InterruptException && stack[end] === err
        @test any(x -> x isa AS.AndorSDK3Error && x.feature == "CameraModel", stack)
        clear_injections!(fake)
        @test [r.index for r in AS.list_cameras(fake)] == [0]
        @test !fake.initialised && violations(fake) == String[]

        # the same through initialize, which looks at the same camera
        fake = FakeAtCore(zyla_camera())
        inject!(fake; call = :AT_GetString, feature = "SerialNumber", code = 10)
        inject!(fake; call = :AT_Close, exception = InterruptException())
        camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake)
        err, stack = thrown(() -> initialize(camera))
        @test err isa InterruptException && stack[end] === err
        @test any(x -> x isa AS.AndorSDK3Error && x.feature == "SerialNumber", stack)
        clear_injections!(fake)
        initialize(camera)
        shutdown(camera)
        @test !fake.initialised && violations(fake) == String[]
        # (the interrupt that waits for the end of a deferral, in shutdown and in the undoing of an initialize, is
        # sent for real in the child process below)
    end

    @testset "A stop command's error that the confirmed stop absorbed is recorded nowhere" begin
        camera, fake = opened(frame_timeout_s = 60.0)
        fake.cameras[1].idle_stop_code = 5          # the fixed cycle has ended by itself: the stop answers an error
        @test thrown(() -> capture(camera)) == (nothing, Any[])
        @test camera.phase === :idle && running_invariant(camera) && camera.last_error === nothing
        @test !fake.cameras[1].acquiring && queued_count(fake.cameras[1]) == 0
        @test thrown(() -> abort(camera)) == (nothing, Any[])
        @test camera.phase === :idle && camera.last_error === nothing && export_state(camera)[1]["last_error"] == ""
        @test violations(fake) == String[]
    end

    @testset "A deadline that comes out infinite is refused before the start" begin
        camera, fake = opened()
        fake.cameras[1].features["FrameRate"].value = 1e-308           # a period of 1e308 s: twice that overflows
        n = length(calls(fake))
        err = try capture(camera) catch e e end
        @test err isa ErrorException && occursin("no usable deadline", err.msg) && occursin("frame_timeout_s", err.msg)
        @test !any(c -> c.name === :AT_QueueBuffer || c.feature == "AcquisitionStart", calls(fake)[n+1:end])
        @test camera.phase === :idle && running_invariant(camera) && violations(fake) == String[]
        @test_throws ErrorException @lock(camera.lock, AS.frame_deadline_s(camera))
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

    @testset "The frame is stopped in the hold that read it: a hand-over queued behind the poll runs after" begin
        fake = FakeAtCore(zyla_camera())
        camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, frame_timeout_s = 60.0)
        initialize(camera)
        task = Ref{Any}(nothing)
        polled = Ref(0)
        # the poll that returns the frame: an abort from another task queues on the camera's lock behind it
        issuing = Task[]                                               # who sent each stop
        fake.hook = c -> begin
            c.name === :AT_Command && c.feature == "AcquisitionStop" && push!(issuing, current_task())
            if c.name === :AT_WaitBuffer
                polled[] += 1
                polled[] == 2 && (task[] = @async(abort(camera)); yield())
            end
        end
        n = length(calls(fake))
        @test capture(camera) == expected_frame(1, 1, 40, 60)
        wait(task[])
        @test issuing == [current_task(), task[]]                      # the capture's stop first, then the abort's
        names = [(c.name, c.feature) for c in calls(fake)[n+1:end]]
        last_poll = findlast(c -> c[1] === :AT_WaitBuffer, names)
        stop = [(:AT_Command, "AcquisitionStop"), (:AT_Flush, ""), (:AT_GetBool, "CameraAcquiring")]
        @test names[last_poll+1:end] == [stop; stop]                   # the capture's whole stop, then the abort's
        @test camera.phase === :idle && violations(fake) == String[]
    end

    @testset "An initialize that failed and could not be closed accepts only shutdown" begin
        fake = FakeAtCore(zyla_camera())
        camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, roi = CameraROI(1, 1, 60, 40),
                                 features = ["PixelEncoding" => "Mono12", "PixelReadoutRate" => "100 MHz"])
        inject!(fake; call = :AT_GetEnumIndex, feature = "PixelEncoding", code = 10)      # a read-back fails ...
        inject!(fake; call = :AT_Close, code = 10)                                         # ... and so does the close
        err, stack = thrown(() -> initialize(camera))
        @test err isa AS.AndorSDK3Error && err.call == "AT_GetEnumIndex"
        @test any(x -> x isa AS.AndorSDK3Error && x.call == "AT_Close", stack)
        @test camera.phase === :half_open && !camera.is_running && running_invariant(camera)
        @test camera.handle != -1 && camera.library_held && fake.cameras[1].open
        n = length(calls(fake))
        for op in (capture, abort, setexposuretime!, setroi!, settriggermode!)
            e = try op(camera) catch e e end
            @test e isa ErrorException && occursin("shutdown", e.msg) && !occursin("call `abort`", e.msg)
        end
        @test_throws ErrorException initialize(camera)
        @test_throws ErrorException AS.getfeature(camera, "SensorWidth", Int)
        @test_throws ErrorException AS.setfeature!(camera, "MultitrackCount", 2)
        @test export_state(camera)[1]["phase"] == "half_open"
        @test length(calls(fake)) == n                                  # none of it reached the library
        @test camera.phase === :half_open                               # and `abort` did not turn it into an idle camera
        # a close that fails again leaves it half open; the one after it completes
        inject!(fake; call = :AT_Close, code = 10)
        err = try shutdown(camera) catch e e end
        @test err isa AS.AndorSDK3ShutdownError && [s for (s, _) in err.failures] == ["close"]
        @test camera.phase === :half_open && camera.library_held
        shutdown(camera)
        @test camera.phase === :closed && !fake.initialised && !fake.cameras[1].open && !camera.library_held
        @test !any(c -> c.name === :AT_Command, calls(fake))             # nothing was ever started or stopped on it
        @test violations(fake) == String[]
        initialize(camera)                                               # and it can be initialized again
        @test camera.phase === :idle
        shutdown(camera)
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

    @testset "A shutdown that completes every step clears last_error, on a closed camera too; initialize clears it" begin
        camera, fake = opened(frame_timeout_s = 60.0)
        fake.cameras[1].stuck_acquiring = true
        capture(camera)
        err = try shutdown(camera) catch e e end
        @test err isa AS.AndorSDK3ShutdownError && [s for (s, _) in err.failures] == ["stop"]
        @test camera.phase === :closed && camera.last_error !== nothing    # the stop failed, the close worked
        fake.cameras[1].stuck_acquiring = false
        shutdown(camera)                                                   # nothing left to do: every step completes
        @test camera.last_error === nothing && export_state(camera)[1]["last_error"] == ""
        # a shutdown that fails again keeps it
        camera, fake = opened(frame_timeout_s = 60.0)
        fake.cameras[1].stuck_acquiring = true
        capture(camera)
        inject!(fake; call = :AT_FinaliseLibrary, code = 10, times = -1)
        err = try shutdown(camera) catch e e end
        @test [s for (s, _) in err.failures] == ["stop", "release the library"] && camera.phase === :closed
        try shutdown(camera) catch e e end
        @test camera.last_error !== nothing                                # the retry did not complete
        clear_injections!(fake)
        # the next initialize starts clean, with no shutdown in between
        initialize(camera)
        @test camera.phase === :idle && camera.last_error === nothing && export_state(camera)[1]["last_error"] == ""
        shutdown(camera)
        @test violations(fake) == String[]
    end

    @testset "A finalize that answers \"not initialised\" counts as down; a miscount of holders throws" begin
        camera, fake = opened()
        inject!(fake; call = :AT_FinaliseLibrary, code = 10)
        try shutdown(camera) catch e e end
        @test AS.LIBRARY[fake].up && AS.LIBRARY[fake].count == 0
        # the library had finalized and only reported an error: every retry says it is not initialised
        fake.initialised = false
        inject!(fake; call = :AT_FinaliseLibrary, code = 1, times = -1)
        shutdown(camera)                                                   # no error: it is down
        @test !AS.LIBRARY[fake].up
        clear_injections!(fake)
        initialize(camera)                                                 # the library is started again
        @test count(c -> c.name === :AT_InitialiseLibrary, calls(fake)) == 2 && camera.phase === :idle
        shutdown(camera)
        @test !fake.initialised && violations(fake) == String[]

        fake = FakeAtCore(zyla_camera())
        AS.LIBRARY[fake] = AS.LibraryState(0, true)                       # a holder that was never counted
        use = AS.LibraryUse(true)
        err = try AS.release_library!(fake, use) catch e e end
        @test err isa ErrorException && occursin("inconsistent", err.msg) && use.library_held
        delete!(AS.LIBRARY, fake)

        # a camera whose shutdown closed it but could not give back its count is half open, and says so
        camera, fake = opened()
        AS.LIBRARY[fake].count = 0                                         # the records are wrong
        err = try shutdown(camera) catch e e end
        @test err isa AS.AndorSDK3ShutdownError && occursin("inconsistent", sprint(showerror, err))
        @test camera.phase === :half_open && camera.handle == -1 && camera.library_held
        e = try capture(camera) catch e e end
        @test e isa ErrorException && occursin("half open", e.msg) && occursin("could not give back", e.msg)
        AS.LIBRARY[fake].count = 1
        shutdown(camera)
        @test camera.phase === :closed && !camera.library_held && !fake.initialised && violations(fake) == String[]
    end

    # --- Round 3 of the review: the rules below each fail when the rule is removed ---------------------------------

    @testset "A Ctrl-C while the undoing of a failed initialize waits for the registry leaves a camera shutdown finishes" begin
        fake = FakeAtCore(zyla_camera())
        camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, features = ["NoSuchFeature" => 1])
        fake.hook = c -> if c.name === :AT_IsImplemented && c.feature == "NoSuchFeature"
            fake.hook = nothing
            interrupt_at_next_wait(AS.REGISTRY_LOCK)             # the undoing's wait for the registry is interrupted
        end
        err, stack = thrown(() -> initialize(camera))
        @test err isa InterruptException && stack[end] === err
        @test any(x -> x isa ErrorException && occursin("NoSuchFeature", x.msg), stack)       # the cause, beneath it
        # the undoing did not run, and the camera says so: it holds a handle and a count, and only shutdown is accepted
        @test camera.phase === :half_open && camera.handle != -1 && camera.library_held && fake.cameras[1].open
        @test running_invariant(camera) && export_state(camera)[1]["phase"] == "half_open"
        for op in (capture, abort, setexposuretime!)
            e = try op(camera) catch e e end
            @test e isa ErrorException && occursin("shutdown", e.msg)
        end
        @test_throws ErrorException initialize(camera)
        shutdown(camera)
        @test camera.phase === :closed && camera.handle == -1 && !camera.library_held
        @test !fake.cameras[1].open && !fake.initialised && isempty(AS.open_handles(fake)) && AS.LIBRARY[fake].count == 0
        @test violations(fake) == String[]
        empty!(camera.features)
        initialize(camera)                                       # and it works again, with nothing leaked
        @test camera.phase === :idle
        shutdown(camera)
        @test !fake.initialised && violations(fake) == String[]

        # shutdown closes the handle and gives back the count it holds, whatever the phase says
        camera, fake = opened()
        AS.set_phase!(camera, :closed)                           # what the interrupted undoing used to leave behind
        shutdown(camera)
        @test camera.phase === :closed && camera.handle == -1 && !camera.library_held
        @test !fake.cameras[1].open && !fake.initialised && violations(fake) == String[]
    end

    @testset "A Ctrl-C while shutdown waits for the registry stops it after the stop, with the stop's failure reported" begin
        camera, fake = opened()
        AS.set_phase!(camera, :unknown)                          # so that shutdown has a stop to make
        inject!(fake; call = :AT_Flush, code = 10)               # and the stop fails
        fake.hook = c -> if c.name === :AT_Flush
            fake.hook = nothing
            interrupt_at_next_wait(AS.REGISTRY_LOCK)
        end
        err, stack = thrown(() -> shutdown(camera))
        @test err isa InterruptException && stack[end] === err
        @test any(x -> x isa AS.AndorSDK3ShutdownError && [s for (s, _) in x.failures] == ["stop"], stack)   # the stop's failure
        @test camera.phase === :unknown && camera.handle != -1 && camera.library_held && fake.cameras[1].open
        @test camera.last_error isa AS.AndorSDK3Error                       # kept in the camera as well
        shutdown(camera)                                                   # the second one finishes it
        @test camera.phase === :closed && !fake.cameras[1].open && !fake.initialised && violations(fake) == String[]
    end

    @testset "The driver writes no log message, on any path" begin
        logger = Test.TestLogger(min_level = Base.CoreLogging.BelowMinLevel)
        logged(f) = Base.CoreLogging.with_logger(() -> try f() catch e e end, logger)
        two() = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
        made(; kwargs...) = AndorSDK3Camera(; kwargs...)
        # a probe that could not be closed, in a listing and in a search that finds its camera
        fake = two()
        inject!(fake; call = :AT_Close, code = 10, times = -1)
        logged(() -> AS.list_cameras(fake))
        fake = two()
        inject!(fake; call = :AT_Close, code = 10, times = 2)
        b = made(serial = "TEST-B", sdk = fake)
        logged(() -> initialize(b))
        logged(() -> shutdown(b))
        # the undoing of a failed initialize fails too
        fake = FakeAtCore(zyla_camera())
        c = made(serial = "TEST-0001", sdk = fake, features = ["NoSuchFeature" => 1])
        inject!(fake; call = :AT_Close, code = 10, times = -1)
        logged(() -> initialize(c))
        clear_injections!(fake)
        logged(() -> shutdown(c))
        # an interrupt in that close
        fake = FakeAtCore(zyla_camera())
        c = made(serial = "TEST-0001", sdk = fake, features = ["NoSuchFeature" => 1])
        inject!(fake; call = :AT_Close, exception = InterruptException())
        logged(() -> initialize(c))
        clear_injections!(fake)
        logged(() -> shutdown(c))
        # a listing interrupted while giving back the library fails too; a probe interrupted whose close fails too
        fake = FakeAtCore(zyla_camera())
        inject!(fake; call = :AT_GetInt, feature = "DeviceCount", exception = InterruptException())
        inject!(fake; call = :AT_FinaliseLibrary, code = 10)
        logged(() -> AS.list_cameras(fake))
        logged(() -> AS.list_cameras(fake))
        fake = FakeAtCore(zyla_camera())
        inject!(fake; call = :AT_GetString, feature = "CameraModel", exception = InterruptException())
        inject!(fake; call = :AT_Close, code = 10)
        logged(() -> AS.list_cameras(fake))
        logged(() -> AS.list_cameras(fake))
        # an interrupt while the trigger options are listed, in the setter and in capture
        for op in (settriggermode!, capture)
            c, fake = opened(frame_timeout_s = 60.0)
            fake.cameras[1].features["TriggerMode"].options = ["Internal", "Software"]
            c.trigger_mode = AS.EXTERNAL
            inject!(fake; call = :AT_GetEnumCount, exception = InterruptException())
            logged(() -> op(c))
        end
        # the stop answered an error and found the camera stopped, in capture and in abort
        c, fake = opened(frame_timeout_s = 60.0)
        fake.cameras[1].idle_stop_code = 5
        logged(() -> capture(c))
        logged(() -> abort(c))
        # an operation fails and its stop fails too; a frame is read and its stop fails; a shutdown that fails
        c, fake = opened(frame_timeout_s = 0.05)
        fake.cameras[1].never_deliver = true
        inject!(fake; call = :AT_Command, feature = "AcquisitionStop", code = 10, times = -1)
        logged(() -> capture(c))
        clear_injections!(fake)
        logged(() -> abort(c))
        fake.cameras[1].never_deliver = false
        c.frame_timeout_s = 60.0
        inject!(fake; call = :AT_Command, feature = "AcquisitionStop", code = 10, times = -1)
        fake.cameras[1].stuck_acquiring = true
        logged(() -> capture(c))
        logged(() -> shutdown(c))
        @test isempty(logger.logs)
    end

    @testset "A retry that fails and a later interrupt: the interrupt is thrown, over the failure" begin
        two() = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
        fake = two()
        inject!(fake; call = :AT_Close, code = 10, times = -1)
        AS.list_cameras(fake)                                              # leaves both probes open
        clear_injections!(fake)
        inject!(fake; call = :AT_Close, code = 5, times = 1)
        inject!(fake; call = :AT_Close, exception = InterruptException())
        camera = AndorSDK3Camera(serial = "TEST-B", sdk = fake)
        err, stack = thrown(() -> initialize(camera))
        @test err isa InterruptException && stack[end] === err
        @test any(x -> x isa AS.AndorSDK3Error && x.code == 5 && x.call == "AT_Close", stack)
        clear_injections!(fake)
        initialize(camera)
        shutdown(camera)
        @test !fake.initialised && violations(fake) == String[]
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


    @testset "The camera's lock is held from the poll that read the frame through its stop" begin
        # task hand-overs cannot show this: the lock is free and retaken with no yield between the poll's release and a
        # stop outside its hold. The depth of the hold is the observation (a private field of `ReentrantLock`, which the
        # tests would fail to find, not pass over, if it were renamed).
        fake = FakeAtCore(zyla_camera())
        camera = AndorSDK3Camera(serial = "TEST-0001", sdk = fake, frame_timeout_s = 60.0)
        initialize(camera)
        depth_at_poll = Int[]
        depth_at_stop = Int[]
        fake.hook = c -> begin
            c.name === :AT_WaitBuffer && push!(depth_at_poll, camera.lock.reentrancy_cnt)
            c.name === :AT_Command && c.feature == "AcquisitionStop" && push!(depth_at_stop, camera.lock.reentrancy_cnt)
        end
        @test capture(camera) == expected_frame(1, 1, 40, 60)
        # the poll's own hold, and the stop's take of the lock on top of it: the lock was not released between them
        @test length(depth_at_stop) == 1 && depth_at_stop[1] > depth_at_poll[end]
        @test violations(fake) == String[]
    end

    @testset "The stop runs under the camera's lock alone; the registry covers the close and the release" begin
        camera, fake = opened()
        AS.set_phase!(camera, :unknown)                        # so that shutdown has a stop to make
        seen = Pair{Symbol,NamedTuple}[]
        fake.hook = c -> c.name in (:AT_Command, :AT_Flush, :AT_Close, :AT_FinaliseLibrary) &&
                         push!(seen, c.name => (; camera = owns(camera.lock), registry = owns(AS.REGISTRY_LOCK)))
        shutdown(camera)
        @test [first(p) for p in seen] == [:AT_Command, :AT_Flush, :AT_Close, :AT_FinaliseLibrary]
        @test all(p -> last(p).camera, seen)                   # the camera's lock throughout
        @test [last(p).registry for p in seen] == [false, false, true, true]
        @test violations(fake) == String[]
    end

    @testset "A shutdown that met an interrupt keeps last_error; a feature has one record, under its last spelling" begin
        camera, fake = opened()
        camera.last_error = ErrorException("old")
        inject!(fake; call = :AT_FinaliseLibrary, exception = InterruptException())
        @test_throws InterruptException shutdown(camera)
        @test camera.phase === :closed && camera.last_error isa ErrorException      # not every step completed
        clear_injections!(fake)
        shutdown(camera)                                                   # now they do
        @test camera.last_error === nothing && violations(fake) == String[]

        camera, fake = opened(features = ["PixelReadoutRate" => "100 MHz"])
        @test AS.setfeature!(camera, "pixel readout rate", "280 MHz") == "280 MHz"
        attributes = export_state(camera)[1]
        @test attributes["feature.pixel readout rate"] == "280 MHz"
        @test !haskey(attributes, "feature.PixelReadoutRate")              # no stale value beside the current one
        @test count(k -> startswith(k, "feature."), keys(attributes)) == 1
        @test violations(fake) == String[]
    end

    @testset "The helpers that change the record take the registry themselves" begin
        lifecycle = (:AT_Open, :AT_Close)
        held = Pair{Symbol,Bool}[]
        fake = FakeAtCore(zyla_camera(serial = "TEST-A"), zyla_camera(serial = "TEST-B"))
        fake.hook = c -> c.name in lifecycle && push!(held, c.name => islocked(AS.REGISTRY_LOCK))
        use = AS.LibraryUse(false)
        AS.acquire_library!(fake, use)
        entry = AS.open_probe!(fake, 1)                       # called on its own
        @test entry.owner === :probe && entry.index == 1
        a = AS.Attempts()
        AS.close_probes!(fake, a)                             # called on its own
        @test isempty(a.failures) && a.interrupt === nothing && isempty(AS.open_handles(fake))
        AS.release_library!(fake, use)
        @test held == [:AT_Open => true, :AT_Close => true]
        # forget_handle! makes no library call: it waits while another task holds the registry
        push!(AS.open_handles(fake), AS.HeldHandle(0, 7, "", "", :probe))
        task = nothing
        @lock AS.REGISTRY_LOCK begin
            task = @async AS.forget_handle!(fake, 7)
            yield()
            @test !istaskdone(task)
        end
        wait(task)
        @test isempty(AS.open_handles(fake))
        @test violations(fake) == String[]
    end

    @testset "The scratch check names the folder at fault, and a link that cannot be read is refused alike" begin
        if !Sys.isunix()
            @test_skip false
        else
            mktempdir() do root
                mine = Int(stat(root).uid)
                locked = joinpath(root, "locked")
                mkdir(locked)
                write(joinpath(locked, "target"), "x")
                links = joinpath(root, "links")
                mkdir(links)
                symlink(joinpath(locked, "target"), joinpath(links, "atdebug-link"))
                chmod(locked, 0o000)
                try
                    if (try stat(joinpath(locked, "target")); false catch; true end)       # not running as root
                        err = try AS.foreign_scratch_files(links, mine) catch e e end
                        @test err isa ErrorException && occursin("the target of the scratch link", err.msg)
                        @test occursin("Make the folder $locked searchable", err.msg)
                        @test !occursin("Make the folder $links searchable", err.msg)    # not the scratch folder
                    else
                        @test_skip false
                    end
                finally
                    chmod(locked, 0o700)
                end
                own = joinpath(root, "own")
                write(own, "x")
                symlink(own, joinpath(links, "atdebug-own"))
                rm(joinpath(links, "atdebug-link"))
                broken = merge(AS.SCRATCH_FS, (; readlink = p -> throw(Base.IOError("readlink", Int32(Base.UV_EACCES)))))
                err = try AS.foreign_scratch_files(links, mine; fs = broken) catch e e end
                @test err isa ErrorException && occursin("the scratch link", err.msg) && occursin("cannot be inspected", err.msg)
                gone = merge(AS.SCRATCH_FS, (; readlink = p -> throw(Base.IOError("readlink", Int32(Base.UV_ENOENT)))))
                @test AS.foreign_scratch_files(links, mine; fs = gone) == Pair{String,Int}[]      # it went away: no file
            end
        end

        # an entry that changes between the listing and its inspection is judged as what it now is (the file system
        # is a seam: each answer is the next of a script, and the owner is the stat's `uid`)
        mine, other = 1000, 1001
        einval = () -> throw(Base.IOError("readlink", Int32(Base.UV_EINVAL)))
        enoent = (call) -> () -> throw(Base.IOError(call, Int32(Base.UV_ENOENT)))
        function scripted(; lstats, readlinks = Any[], stat = nothing)
            lstats, readlinks = collect(Any, lstats), collect(Any, readlinks)
            answer(x) = x isa Function ? x() : x
            return (readdir = dir -> ["atdebug-x", "unrelated"], lstat = p -> answer(popfirst!(lstats)),
                    readlink = p -> answer(popfirst!(readlinks)), stat = p -> answer(stat))
        end
        look(fs) = AS.foreign_scratch_files("/scratch", mine; fs)
        # a link that is a regular file of another account by the time it is read: found, as the file it is
        @test look(scripted(lstats = [Looked(mine, true), Looked(other, false)], readlinks = [einval])) ==
              ["/scratch/atdebug-x" => other]
        # ... of this account: nothing to refuse
        @test look(scripted(lstats = [Looked(mine, true), Looked(mine, false)], readlinks = [einval])) == Pair{String,Int}[]
        # ... a link again, whose target belongs to another account
        @test look(scripted(lstats = [Looked(mine, true), Looked(mine, true)], readlinks = [einval, "t"],
                            stat = Looked(other, false))) == ["/scratch/atdebug-x -> t" => other]
        # gone is the only way to count as no file: at the lstat, at the readlink, at the stat of the target
        @test look(scripted(lstats = [Looked(mine, true), enoent("lstat")], readlinks = [einval])) == Pair{String,Int}[]
        @test look(scripted(lstats = [Looked(mine, true)], readlinks = [enoent("readlink")])) == Pair{String,Int}[]
        @test look(scripted(lstats = [Looked(mine, true)], readlinks = ["t"], stat = enoent("stat"))) == Pair{String,Int}[]
        # an entry that keeps changing is refused, not guessed at
        err = try look(scripted(lstats = fill(Looked(mine, true), AS.SCRATCH_LOOKS), readlinks = fill(einval, AS.SCRATCH_LOOKS))) catch e e end
        @test err isa ErrorException && occursin("kept changing", err.msg) && occursin("/scratch/atdebug-x", err.msg)
    end

    @testset "One deferral keeps the body's error and an interrupt delivered at its end" begin
        a = AS.Attempts()
        AS.deferred!(() -> error("boom"), a, "step")
        @test [s for (s, _) in a.failures] == ["step"] && a.interrupt === nothing
        AS.deferred!(() -> nothing, a, "other")
        @test [s for (s, _) in a.failures] == ["step"] && a.interrupt === nothing
        @test_throws ErrorException AS.deferred(() -> error("boom"), "step")
        @test AS.deferred(() -> 42, "step") == 42
        @test_throws InterruptException AS.deferred(() -> throw(InterruptException()), "step")
    end


    @testset "A real interrupt (SIGINT) after the effect of each library call that transfers ownership, in a child process" begin
        if !Sys.isunix()
            @info "The real-SIGINT checks run only on Unix: Windows has no kill, and delivers Ctrl-C through its console."
            @test_skip false
        else
            # a child with this process's flags and project, so its signal setting and any late signal stay there; it is
            # killed, and the checks fail, if it runs too long
            script = joinpath(@__DIR__, "andor_sdk3_sigint_child.jl")
            # two threads, the main task on the interactive one, which both Julia 1.11 and later accept as `--threads=1,1`
            # (1.11 refuses an interactive count of 0, so a count is always given): a task on the other thread holds a lock
            # while the main task waits for it and the real signal comes
            cmd = `$(Base.julia_cmd()) --project=$(Base.active_project()) --threads=1,1 $script`
            out, err = tempname(), tempname()
            p = run(pipeline(ignorestatus(cmd); stdout = out, stderr = err); wait = false)
            timedout = timedwait(() -> !process_running(p), 600.0; pollint = 0.5) === :timed_out
            if timedout                           # SIGTERM, a bounded grace, then SIGKILL: the suite never hangs here
                kill(p)
                timedwait(() -> !process_running(p), 10.0; pollint = 0.5) === :timed_out && kill(p, Base.SIGKILL)
            end
            wait(p)
            lines = readlines(out)
            checks = [split(l, '\t') for l in lines if startswith(l, "CHECK\t")]
            @test !timedout && success(p) && "DONE" in lines && length(checks) == 74
            for c in checks
                @testset "$(c[2])" begin
                    @test c[3] == "true"
                end
            end
            if timedout || !success(p) || !("DONE" in lines) || any(c -> c[3] != "true", checks)
                println(join(lines, "\n"), "\n", read(err, String))   # the child's own account, for the failure
            end
            rm(out)
            rm(err)
        end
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
