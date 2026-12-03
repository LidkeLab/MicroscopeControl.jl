# First session with Andor's SDK3 library and a Zyla under the AndorSDK3Camera driver, on the instrument's Linux
# computer. Not a test: it needs the real library and camera, and a person at the instrument.
#
# Settles what the test stand-in cannot (pull request 100, "Owed at the instrument", and the open library facts):
# the first load of libatcore.so from Julia; listing; re-initializing the library in one process;
# a second AT_Open of an index the process holds; a second AT_Close; AcquisitionStop on an idle camera and after a
# fixed cycle that ended by itself, and whether a second AcquisitionStart needs that stop; how many buffers the input
# queue takes; SoftwareTrigger and feature-name spelling; ExposureTime under External Exposure; ImageSizeBytes
# against AOIStride times AOIHeight; and the driver end to end (initialize, exposure, region, capture, shutdown).
#
# Run it as the account that runs the cameras (SDK3 writes fixed-name files in /tmp and crashes inside AT_Open when
# another account owns them), with nothing else holding the cameras, from an environment with MicroscopeControl at
# main 2eb4ae1 or later:
#
#     julia --project=<that environment> session1_checks.jl <Zyla serial> [log file]
#
# `using MicroscopeControl` loads GLMakie; on a computer with no display run it under `xvfb-run -a`. The log names the
# cameras' serial numbers: leave those lines out of anything published.
#
# Each step writes one line to the log, flushed, before it runs, so if the library takes the process down the log's
# last line names the step. The Zyla is commanded only to take 10 ms frames under its internal trigger; the script
# sets the trigger back to Internal and the full sensor before it closes. Cooling is left off.

using MicroscopeControl
const A = MicroscopeControl.HardwareImplementations.AndorSDK3

code_text(code) = "$(Int(code)) ($(A.error_name(code)))"

mutable struct Session
    sdk::A.SDK3Binding
    log::IO
end

function note(s::Session, label, value = "")
    line = isempty(string(value)) ? "$label" : "$label: $value"
    println(line)
    println(s.log, line)
    flush(s.log)
    return nothing
end

# Run one step; record a thrown error and carry on.
function step(f, s::Session, label)
    note(s, "-- $label")
    try
        f()
    catch e
        note(s, "   THREW", sprint(showerror, e))
    end
    return nothing
end

raw_open(s::Session, index) = (h = Ref{Cint}(A.AT_HANDLE_UNINITIALISED); c = A.AT_Open(s.sdk, index, h); (c, h[]))
implemented(s::Session, h, name) = (o = Ref{Cint}(0); c = A.AT_IsImplemented(s.sdk, h, name, o); c == 0 ? o[] != 0 : code_text(c))
writable(s::Session, h, name) = (o = Ref{Cint}(0); c = A.AT_IsWritable(s.sdk, h, name, o); c == 0 ? o[] != 0 : code_text(c))
raw_int(s::Session, h, name) = (o = Ref{Int64}(0); c = A.AT_GetInt(s.sdk, h, name, o); c == 0 ? o[] : code_text(c))
raw_float(s::Session, h, name) = (o = Ref{Float64}(0); c = A.AT_GetFloat(s.sdk, h, name, o); c == 0 ? o[] : code_text(c))
raw_bool(s::Session, h, name) = (o = Ref{Cint}(0); c = A.AT_GetBool(s.sdk, h, name, o); c == 0 ? o[] != 0 : code_text(c))
enum_now(s::Session, h, name) = try A.get_enum_string(s.sdk, h, name) catch e; sprint(showerror, e) end

function layout(s::Session, h)
    names = ("AOIWidth", "AOIHeight", "AOIStride", "ImageSizeBytes")
    vals = Dict(n => raw_int(s, h, n) for n in names)
    product = all(v -> v isa Integer, (vals["AOIStride"], vals["AOIHeight"])) ? vals["AOIStride"] * vals["AOIHeight"] : "n/a"
    return "width $(vals["AOIWidth"]), height $(vals["AOIHeight"]), stride $(vals["AOIStride"]), ImageSizeBytes " *
           "$(vals["ImageSizeBytes"]), stride*height $product, encoding $(enum_now(s, h, "PixelEncoding"))"
end

# A fixed cycle of one frame, then a second start with no stop between, then the stop.
function fixed_cycle(s::Session, h)
    sdk = s.sdk
    note(s, "   CycleMode Fixed", code_text(A.AT_SetEnumString(sdk, h, "CycleMode", "Fixed")))
    note(s, "   FrameCount 1", code_text(A.AT_SetInt(sdk, h, "FrameCount", 1)))
    note(s, "   TriggerMode Internal", code_text(A.AT_SetEnumString(sdk, h, "TriggerMode", "Internal")))
    note(s, "   ExposureTime 0.01", code_text(A.AT_SetFloat(sdk, h, "ExposureTime", 0.01)))
    size = raw_int(s, h, "ImageSizeBytes")
    size isa Integer || return note(s, "   ImageSizeBytes unreadable", size)
    buffers = [Vector{UInt8}(undef, size) for _ in 1:2]
    GC.@preserve buffers begin
        wait_one() = (p = Ref{Ptr{UInt8}}(C_NULL); n = Ref{Cint}(0);
                      c = A.AT_WaitBuffer(sdk, h, p, n, 5000); "$(code_text(c)), $(n[]) bytes")
        note(s, "   queue buffer 1", code_text(A.AT_QueueBuffer(sdk, h, pointer(buffers[1]), size)))
        note(s, "   AcquisitionStart", code_text(A.AT_Command(sdk, h, "AcquisitionStart")))
        note(s, "   wait (5 s)", wait_one())
        note(s, "   CameraAcquiring after the frame", raw_bool(s, h, "CameraAcquiring"))
        note(s, "   queue buffer 2", code_text(A.AT_QueueBuffer(sdk, h, pointer(buffers[2]), size)))
        second = A.AT_Command(sdk, h, "AcquisitionStart")
        note(s, "   SECOND AcquisitionStart with no stop between", code_text(second))
        second == 0 && note(s, "   wait (5 s)", wait_one())
        note(s, "   AcquisitionStop after the cycle ended", code_text(A.AT_Command(sdk, h, "AcquisitionStop")))
        note(s, "   AT_Flush", code_text(A.AT_Flush(sdk, h)))
        if second != 0
            note(s, "   queue buffer 2 again", code_text(A.AT_QueueBuffer(sdk, h, pointer(buffers[2]), size)))
            note(s, "   AcquisitionStart after the stop", code_text(A.AT_Command(sdk, h, "AcquisitionStart")))
            note(s, "   wait (5 s)", wait_one())
            note(s, "   AcquisitionStop", code_text(A.AT_Command(sdk, h, "AcquisitionStop")))
            note(s, "   AT_Flush", code_text(A.AT_Flush(sdk, h)))
        end
    end
    return nothing
end

# Raw checks on one open index; closes it, then closes it a second time.
function raw_checks(s::Session, index, label; zyla::Bool)
    sdk = s.sdk
    c, h = raw_open(s, index)
    note(s, "   AT_Open index $index ($label)", "$(code_text(c)), handle $h")
    c == 0 || return nothing
    try
        step(s, "$label: identity and spelling") do
            note(s, "   SerialNumber", A.get_string(sdk, h, "SerialNumber"))
            note(s, "   CameraModel", A.get_string(sdk, h, "CameraModel"))
            for name in ("Serial Number", "SoftwareTrigger", "AOIStride", "InterfaceType")
                note(s, "   implemented \"$name\"", implemented(s, h, name))
            end
        end
        step(s, "$label: AcquisitionStop on an idle camera") do
            note(s, "   CameraAcquiring", raw_bool(s, h, "CameraAcquiring"))
            note(s, "   AcquisitionStop", code_text(A.AT_Command(sdk, h, "AcquisitionStop")))
        end
        step(s, "$label: a second AT_Open of the index this process holds") do
            c2, h2 = raw_open(s, index)
            note(s, "   second AT_Open", "$(code_text(c2)), handle $h2 (first handle $h)")
            c2 == 0 && h2 != h && note(s, "   AT_Close of the second handle", code_text(A.AT_Close(sdk, h2)))
        end
        if zyla
            step(s, "$label: ImageSizeBytes against AOIStride*AOIHeight") do
                note(s, "   full sensor", layout(s, h))
                for (w, ht) in ((64, 64), (100, 50))
                    for (n, v) in (("AOIWidth", w), ("AOILeft", 1), ("AOIHeight", ht), ("AOITop", 1))
                        c3 = A.AT_SetInt(sdk, h, n, v)
                        c3 == 0 || note(s, "   set $n $v", code_text(c3))
                    end
                    note(s, "   $(w)x$(ht)", layout(s, h))
                end
            end
            step(s, "$label: ExposureTime under External Exposure") do
                note(s, "   TriggerMode External Exposure", code_text(A.AT_SetEnumString(sdk, h, "TriggerMode", "External Exposure")))
                note(s, "   ExposureTime writable", writable(s, h, "ExposureTime"))
                note(s, "   set ExposureTime 0.02", code_text(A.AT_SetFloat(sdk, h, "ExposureTime", 0.02)))
                note(s, "   ExposureTime reads", raw_float(s, h, "ExposureTime"))
                note(s, "   TriggerMode back to Internal", code_text(A.AT_SetEnumString(sdk, h, "TriggerMode", "Internal")))
            end
        else
            step(s, "$label: how many buffers the input queue takes (up to 64)") do
                size = raw_int(s, h, "ImageSizeBytes")
                note(s, "   ImageSizeBytes", size)
                bufs = Vector{UInt8}[]
                GC.@preserve bufs begin
                    refused = 0
                    for k in 1:64
                        b = Vector{UInt8}(undef, size)
                        push!(bufs, b)
                        c4 = A.AT_QueueBuffer(sdk, h, pointer(b), size)
                        c4 == 0 || (note(s, "   buffer $k refused", code_text(c4)); refused = k; break)
                    end
                    refused == 0 && note(s, "   all 64 accepted")
                    note(s, "   AT_Flush", code_text(A.AT_Flush(sdk, h)))
                end
            end
        end
        step(() -> fixed_cycle(s, h), s, "$label: a fixed cycle of one frame, a second start, the stop")
        if zyla
            step(s, "$label: back to the full sensor") do
                for n in ("AOIWidth", "AOIHeight")
                    m = Ref{Int64}(0)
                    A.AT_GetIntMax(sdk, h, n, m)
                    note(s, "   $n $(m[])", code_text(A.AT_SetInt(sdk, h, n, m[])))
                end
            end
        end
    finally
        note(s, "   AT_Close", code_text(A.AT_Close(sdk, h)))
        note(s, "   SECOND AT_Close of the same handle", code_text(A.AT_Close(sdk, h)))
    end
    return nothing
end

function run_session(sdk::A.SDK3Binding, serial::AbstractString, log::IO)
    s = Session(sdk, log)
    note(s, "Session 1, $(Libc.strftime("%Y-%m-%d %H:%M:%S", time())), Julia $VERSION, $(Sys.KERNEL) $(Sys.MACHINE), user $(get(ENV, "USER", "?"))")
    note(s, "MicroscopeControl $(pkgversion(MicroscopeControl)) at $(pkgdir(MicroscopeControl))")
    note(s, "libatcore", MicroscopeControl.Libraries.libatcore)

    rows = Any[]
    step(s, "first load of the library and listing (list_cameras)") do
        append!(rows, A.list_cameras(sdk))
        foreach(r -> note(s, "   index $(r.index)", "model $(r.model), serial $(r.serial)"), rows)
    end
    step(s, "a second listing (the library initialized and finalized again in one process)") do
        note(s, "   cameras", length(A.list_cameras(sdk)))
    end

    zyla = findfirst(r -> r.serial == serial, rows)
    sim = findfirst(r -> r.model isa AbstractString && A.is_simulated(r.model), rows)
    zyla === nothing && note(s, "NO CAMERA WITH SERIAL $serial; the Zyla's checks are skipped")
    sim === nothing && note(s, "no simulated camera listed; its checks are skipped")

    step(s, "raw library checks") do
        note(s, "   AT_InitialiseLibrary", code_text(A.AT_InitialiseLibrary(sdk)))
        try
            note(s, "   SoftwareVersion", A.get_string(sdk, A.AT_HANDLE_SYSTEM, "SoftwareVersion"))
            sim === nothing || raw_checks(s, rows[sim].index, "simulated camera"; zyla = false)
            zyla === nothing || raw_checks(s, rows[zyla].index, "Zyla"; zyla = true)
        finally
            note(s, "   AT_FinaliseLibrary", code_text(A.AT_FinaliseLibrary(sdk)))
        end
        note(s, "   AT_InitialiseLibrary again", code_text(A.AT_InitialiseLibrary(sdk)))
        note(s, "   AT_FinaliseLibrary again", code_text(A.AT_FinaliseLibrary(sdk)))
    end

    zyla === nothing && return nothing
    step(s, "the driver end to end on the Zyla (listing, then initialize, in one process)") do
        note(s, "   cameras listed", length(A.list_cameras(sdk)))
        cam = AndorSDK3Camera(serial = serial, cooling = false, sdk = sdk)
        initialize(cam)
        try
            note(s, "   after initialize", "exposure_time_actual $(cam.exposure_time_actual), readout_time_s $(cam.readout_time_s), encoding $(cam.pixel_encoding), roi $(cam.roi)")
            cam.exposure_time = 0.01
            setexposuretime!(cam)
            frame = capture(cam)
            note(s, "   full-sensor capture", "$(size(frame)) $(eltype(frame)), extrema $(extrema(frame)), layout $(cam.layout)")
            cam.roi = CameraROI(101, 51, 100, 50)
            setroi!(cam)
            for k in 1:2
                frame = capture(cam)
                note(s, "   capture $k at 100x50", "$(size(frame)), extrema $(extrema(frame)), layout $(cam.layout)")
            end
            abort(cam)
            note(s, "   abort on the idle camera", "returned")
        finally
            shutdown(cam)
            note(s, "   shutdown", "returned")
        end
    end
    return nothing
end

if abspath(PROGRAM_FILE) == @__FILE__
    isempty(ARGS) && error("usage: julia --project=<env> session1_checks.jl <Zyla serial> [log file]")
    path = length(ARGS) >= 2 ? ARGS[2] : "session1-$(Libc.strftime("%Y%m%d-%H%M%S", time())).log"
    open(io -> run_session(A.AtCore(), ARGS[1], io), path, "w")
    println("log: ", abspath(path))
end
