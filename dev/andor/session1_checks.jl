# First session with Andor's SDK3 library and a Zyla, on the instrument's Linux computer. Not a test: it needs the
# real library and camera, and a person at the instrument.
#
# Settles what the test stand-in cannot (pull request 100, "Owed at the instrument", and the open library facts),
# by raw library calls through the driver's binding: listing; AcquisitionStop on an idle camera and after a fixed
# cycle that ended by itself, and whether a second AcquisitionStart needs that stop; how many buffers the input
# queue takes; SoftwareTrigger and feature-name spelling; ExposureTime under External Exposure; ImageSizeBytes
# against AOIStride times AOIHeight; a second AT_Open of an index the process holds; and a second AT_Close.
#
# It initializes the library once and finalizes it once, at the end. With a USB 3 Zyla (SDK3 3.15.30175), a second
# AT_InitialiseLibrary after an AT_FinaliseLibrary in one process never returns, so the script never does that, and
# it leaves the driver's own calls (which still finalize and initialize again) for a later script. The two calls most
# likely to fail or hang, the second AT_Open and the second AT_Close, run last.
#
# Run it as the account that runs the cameras (SDK3 writes fixed-name files in /tmp and crashes inside AT_Open when
# another account owns them), with nothing else holding the cameras, from an environment with MicroscopeControl at
# main 2eb4ae1 or later:
#
#     julia --project=<that environment> session1_checks.jl [log file]
#
# The Zyla is the one listed camera that is not simulated; with more than one, name it with the environment variable
# ANDOR_ZYLA_SERIAL. No serial number is written to the log. `using MicroscopeControl` loads GLMakie; on a computer
# with no display it falls back to a null platform, or run it under `xvfb-run -a`.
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
implemented(s::Session, h, name) =
    (o = Ref{Cint}(0); c = A.AT_IsImplemented(s.sdk, h, name, o); c == 0 ? o[] != 0 : code_text(c))
writable(s::Session, h, name) =
    (o = Ref{Cint}(0); c = A.AT_IsWritable(s.sdk, h, name, o); c == 0 ? o[] != 0 : code_text(c))
raw_int(s::Session, h, name) = (o = Ref{Int64}(0); c = A.AT_GetInt(s.sdk, h, name, o); c == 0 ? o[] : code_text(c))
raw_float(s::Session, h, name) =
    (o = Ref{Float64}(0); c = A.AT_GetFloat(s.sdk, h, name, o); c == 0 ? o[] : code_text(c))
raw_bool(s::Session, h, name) = (o = Ref{Cint}(0); c = A.AT_GetBool(s.sdk, h, name, o); c == 0 ? o[] != 0 : code_text(c))
enum_now(s::Session, h, name) = try A.get_enum_string(s.sdk, h, name) catch e; sprint(showerror, e) end
string_or_error(s::Session, h, name) = try A.get_string(s.sdk, h, name) catch e; sprint(showerror, e) end

function layout(s::Session, h)
    v = Dict(n => raw_int(s, h, n) for n in ("AOIWidth", "AOIHeight", "AOIStride", "ImageSizeBytes"))
    product = v["AOIStride"] isa Integer && v["AOIHeight"] isa Integer ? v["AOIStride"] * v["AOIHeight"] : "n/a"
    return "width $(v["AOIWidth"]), height $(v["AOIHeight"]), stride $(v["AOIStride"]), ImageSizeBytes " *
           "$(v["ImageSizeBytes"]), stride*height $product, encoding $(enum_now(s, h, "PixelEncoding"))"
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

# The checks that leave handles alone, on one index: open it, check, close it once.
function camera_checks(s::Session, index, label; zyla::Bool)
    sdk = s.sdk
    c, h = raw_open(s, index)
    note(s, "   AT_Open index $index ($label)", "$(code_text(c)), handle $h")
    c == 0 || return nothing
    try
        step(s, "$label: identity and spelling") do
            serial = string_or_error(s, h, "SerialNumber")
            note(s, "   SerialNumber read", "$(length(serial)) characters (left out)")
            note(s, "   CameraModel", string_or_error(s, h, "CameraModel"))
            for name in ("Serial Number", "SoftwareTrigger", "AOIStride", "InterfaceType")
                note(s, "   implemented \"$name\"", implemented(s, h, name))
            end
        end
        step(s, "$label: AcquisitionStop on an idle camera") do
            note(s, "   CameraAcquiring", raw_bool(s, h, "CameraAcquiring"))
            note(s, "   AcquisitionStop", code_text(A.AT_Command(sdk, h, "AcquisitionStop")))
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
                note(s, "   TriggerMode External Exposure",
                     code_text(A.AT_SetEnumString(sdk, h, "TriggerMode", "External Exposure")))
                note(s, "   ExposureTime writable", writable(s, h, "ExposureTime"))
                note(s, "   set ExposureTime 0.02", code_text(A.AT_SetFloat(sdk, h, "ExposureTime", 0.02)))
                note(s, "   ExposureTime reads", raw_float(s, h, "ExposureTime"))
                note(s, "   TriggerMode back to Internal",
                     code_text(A.AT_SetEnumString(sdk, h, "TriggerMode", "Internal")))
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
    end
    return nothing
end

# The calls most likely to fail or hang, last: a second AT_Open of an index this process holds, then a second
# AT_Close of a handle already closed.
function handle_checks(s::Session, index, label)
    sdk = s.sdk
    c, h = raw_open(s, index)
    note(s, "   AT_Open index $index ($label)", "$(code_text(c)), handle $h")
    c == 0 || return nothing
    step(s, "$label: a second AT_Open of the index this process holds") do
        c2, h2 = raw_open(s, index)
        note(s, "   second AT_Open", "$(code_text(c2)), handle $h2 (first handle $h)")
        c2 == 0 && h2 != h && note(s, "   AT_Close of the second handle", code_text(A.AT_Close(sdk, h2)))
    end
    note(s, "   AT_Close", code_text(A.AT_Close(sdk, h)))
    step(s, "$label: a second AT_Close of the same handle") do
        note(s, "   second AT_Close", code_text(A.AT_Close(sdk, h)))
    end
    return nothing
end

function run_session(sdk::A.SDK3Binding, log::IO; serial = nothing)
    s = Session(sdk, log)
    note(s, "Session 1 (second script), $(Libc.strftime("%Y-%m-%d %H:%M:%S", time())), Julia $VERSION, " *
            "$(Sys.KERNEL) $(Sys.MACHINE), user $(get(ENV, "USER", "?"))")
    note(s, "MicroscopeControl $(pkgversion(MicroscopeControl)) at $(pkgdir(MicroscopeControl))")
    note(s, "libatcore", MicroscopeControl.Libraries.libatcore)

    note(s, "-- AT_InitialiseLibrary, once for the whole session")
    c = A.AT_InitialiseLibrary(sdk)
    note(s, "   AT_InitialiseLibrary", code_text(c))
    c == 0 || return nothing
    try
        rows = NamedTuple{(:index, :model, :serial),Tuple{Int,String,String}}[]
        step(s, "listing by raw calls") do
            note(s, "   SoftwareVersion", string_or_error(s, A.AT_HANDLE_SYSTEM, "SoftwareVersion"))
            n = raw_int(s, A.AT_HANDLE_SYSTEM, "DeviceCount")
            note(s, "   DeviceCount", n)
            n isa Integer || return
            for index in 0:n-1
                co, h = raw_open(s, index)
                co == 0 || (note(s, "   index $index", "AT_Open $(code_text(co))"); continue)
                model = string_or_error(s, h, "CameraModel")
                push!(rows, (index = index, model = model, serial = string_or_error(s, h, "SerialNumber")))
                note(s, "   index $index", "model $model, AT_Close $(code_text(A.AT_Close(sdk, h)))")
            end
        end
        sim = findfirst(r -> A.is_simulated(r.model), rows)
        real = findall(r -> !A.is_simulated(r.model), rows)
        zyla = serial === nothing ? (length(real) == 1 ? only(real) : nothing) : findfirst(r -> r.serial == serial, rows)
        sim === nothing && note(s, "no simulated camera listed; its checks are skipped")
        zyla === nothing && note(s, "no Zyla chosen ($(length(real)) cameras that are not simulated, " *
                                    "ANDOR_ZYLA_SERIAL $(serial === nothing ? "unset" : "matches none")); its checks are skipped")

        sim === nothing || camera_checks(s, rows[sim].index, "simulated camera"; zyla = false)
        zyla === nothing || camera_checks(s, rows[zyla].index, "Zyla"; zyla = true)
        sim === nothing || handle_checks(s, rows[sim].index, "simulated camera")
        zyla === nothing || handle_checks(s, rows[zyla].index, "Zyla")
    finally
        note(s, "-- AT_FinaliseLibrary, once, at the end")
        note(s, "   AT_FinaliseLibrary", code_text(A.AT_FinaliseLibrary(sdk)))
    end
    note(s, "done")
    return nothing
end

if abspath(PROGRAM_FILE) == @__FILE__
    path = isempty(ARGS) ? "session1-$(Libc.strftime("%Y%m%d-%H%M%S", time())).log" : ARGS[1]
    open(io -> run_session(A.AtCore(), io; serial = get(ENV, "ANDOR_ZYLA_SERIAL", nothing)), path, "w")
    println("log: ", abspath(path))
end
