# The AndorSDK3Camera type: what the caller asked for, what the camera reported, and the driver's state.

@enum CaptureMode LIVE SINGLE_FRAME SEQUENCE
@enum TriggerMode INTERNAL EXTERNAL EXTERNAL_START EXTERNAL_EXPOSURE

# The strings the camera's `TriggerMode` feature takes for each mode (ZF p.5).
const TRIGGER_MODE_STRINGS = Dict(INTERNAL => "Internal", EXTERNAL => "External",
                                  EXTERNAL_START => "External Start", EXTERNAL_EXPOSURE => "External Exposure")

# Features the driver sets itself, at initialize or at every start. A caller's `features` entry or `setfeature!` for one
# is refused (`require_settable_feature`), because the driver would overwrite it or its frames would no longer match
# what it reports. The library looks a name up with its spaces removed and its case ignored, so the check compares names
# so normalized.
const OWNED_FEATURES = ("AOIWidth", "AOILeft", "AOIHeight", "AOITop", "AOIHBin", "AOIVBin", "AOIBinning",
                        "ExposureTime", "FrameRate", "FrameCount", "CycleMode", "TriggerMode", "AccumulateCount",
                        "MetadataEnable", "VerticallyCentreAOI")
normalize_feature_name(name::AbstractString) = lowercase(replace(String(name), ' ' => ""))
const OWNED_NORMALIZED = Set(normalize_feature_name.(OWNED_FEATURES))

# The geometry of the frame the camera will deliver, read from it at each start (M3 p.33-34, p.37).
struct FrameLayout
    width::Int
    height::Int
    stride_bytes::Int
    image_size_bytes::Int
    encoding::String
end

"""
    AndorSDK3Camera(; serial, unique_id = "AndorSDK3Camera", exposure_time = 0.01, roi = nothing,
                    trigger_mode = AndorSDK3.INTERNAL, sequence_length = 1, frame_timeout_s = nothing,
                    cooling = true, features = Pair{String,Any}[], sdk = AndorSDK3.AtCore())

An Andor camera driven through the SDK3 library (`atcore`; the Zyla family, Neo, Sona), found by serial number.
The library is named by `Libraries.libatcore`; set `MICROSCOPECONTROL_LIBATCORE` to override it. On Linux the
default is the unversioned `libatcore.so`, found through the loader's path (Andor's `install_andor` puts it in
`/usr/local/lib` and registers that folder).

**The constructor is pure**: it makes no library call and loads no library, on any system. The camera opens in
`initialize`, which opens the camera whose `SerialNumber` equals `serial` (never
the one at an index, which can be one of Andor's simulated cameras) and throws, listing every camera it found, when
none does. `initialize` on an open camera throws. `shutdown` stops any acquisition and
closes the camera. The library is initialized once per process, at the first `initialize` or
`AndorSDK3.list_cameras`, and is not finalized while the process runs (on the real library an initialization after a
finalize never returned), so several cameras and `AndorSDK3.list_cameras` can share one process and a camera can be
initialized again. An exit hook finalizes it when the process ends, if no camera is open then; after that, `initialize`
and `AndorSDK3.list_cameras` throw in that process, with no library call.

# What a caller sets
- `exposure_time::Float64`: seconds; `roi::CameraROI`: sensor pixels with origin 1 (`x_start`, `y_start`, `width`,
  `height`; a zero-size `roi`, the default, means the full sensor and `initialize` replaces it); `trigger_mode`;
  `frame_timeout_s`, required with any external trigger because the driver cannot know the period.
  `setexposuretime!`, `setroi!` and `settriggermode!` send them, and so does every start: there is no cached
  "already set up". The trigger mode is sent first, and in `EXTERNAL_EXPOSURE` no exposure is sent: the trigger pulse
  sets it and the camera does not write `ExposureTime` then, so `setexposuretime!` throws while `trigger_mode` asks for
  that mode or the camera is still in it. The driver never overwrites a field the caller set; what the camera reported
  is in `exposure_time_actual`, `readout_time_s`, `pixel_encoding` and `layout`. In External Exposure
  `exposure_time_actual` is the value the camera reports for `ExposureTime`, not the width of the trigger pulse.
- `features`: an ordered list of `"FeatureName" => value` pairs sent at `initialize` after the driver's own defaults
  and read back. A `Bool` goes to `AT_SetBool`, an `Integer` to `AT_SetInt`, an `AbstractFloat` to `AT_SetFloat`
  and a `String` to `AT_SetEnumString`. Order matters: changing the gain control changes `PixelEncoding`. The
  driver owns the area-of-interest and binning features, `VerticallyCentreAOI`, `ExposureTime`, `FrameRate`,
  `FrameCount`, `CycleMode`, `TriggerMode`, `AccumulateCount` and `MetadataEnable`, and refuses them here and in
  `AndorSDK3.setfeature!`. `features` must be an ordered collection of pairs, not a `Dict`.
- `cooling`: switch `SensorCooling` on at `initialize`. The driver does not wait for the temperature; read it with
  `AndorSDK3.sensor_temperature`.

# What the driver does
Pixels are decoded here, not through `atutility`: `Mono16` and `Mono12` frames (16-bit, little endian) come back as
`Matrix{UInt16}` `(height, width)`, `[y, x]`, converted once with `rowmajor_to_yx` with the camera's row padding
dropped. Other encodings throw, naming the encoding. Metadata is off and binning is 1 x 1.

The driver starts no task, and its waits do not sit in the library: a wait calls `AT_WaitBuffer` with a timeout of zero,
which returns at once, and `sleep`s, releasing the camera's lock between polls, so an `abort` from another task runs
while a `capture` waits. Every wait has a deadline. `AT_Command` (the start and the stop) does block until the camera
has done the action (the SDK3 manual, 2.3.7). A camera is in one phase, `:closed`, `:idle` or `:acquiring`, and
`is_running` is true exactly in `:acquiring`. A start is allowed only from `:idle`.

The driver checks every library return code and throws an error naming the call and its code, and cleans up after a
failure with an ordinary `try`/`finally`; the error thrown is the first one. It does not make a camera safe against an
interrupt: a Ctrl-C may leave the camera in any state, and stopping it (`abort`, `shutdown`) is the caller's.

`[limitation]` This version has `capture`, `abort` and the three setters. `live`, `sequence`, `getdata` and
`getlastframe` throw, making no library call.
"""
mutable struct AndorSDK3Camera <: Camera
    # which camera, and what the caller asked for
    const serial::String
    const unique_id::String
    const sdk::SDK3Binding
    const cooling::Bool
    const features::Vector{Pair{String,Any}}
    exposure_time::Float64                  # seconds
    roi::CameraROI
    trigger_mode::TriggerMode
    sequence_length::Int
    frame_timeout_s::Union{Nothing,Float64}
    capture_mode::CaptureMode               # written by the driver at each start
    # what the camera reported
    camera_format::CameraFormat
    info::Dict{String,String}               # model, firmware, interface, SDK version
    feature_values::Dict{String,Pair{String,Any}}   # normalized name => (last spelling => value as read back)
    exposure_time_actual::Float64
    readout_time_s::Float64
    pixel_encoding::String
    layout::FrameLayout
    # driver state
    handle::Cint                            # AT_H; AT_HANDLE_UNINITIALISED (-1) when closed
    phase::Symbol                           # :closed, :idle or :acquiring
    is_running::Bool                        # true exactly in :acquiring (`set_phase!`)
    acquisition_id::Int                     # a waiting call notices that a stop or a new start replaced its acquisition
    buffers::Vector{Vector{UInt8}}          # the library holds pointers into these until a flush or a close succeeds
    queued::Set{Ptr{UInt8}}                 # the addresses queued and not yet returned
    lock::ReentrantLock                     # every library call on this camera is made under it

    function AndorSDK3Camera(; serial::AbstractString,
                             unique_id::AbstractString = "AndorSDK3Camera",
                             exposure_time::Real = 0.01,
                             roi::Union{Nothing,CameraROI} = nothing,
                             trigger_mode::TriggerMode = INTERNAL,
                             sequence_length::Integer = 1,
                             frame_timeout_s::Union{Nothing,Real} = nothing,
                             cooling::Bool = true,
                             features = Pair{String,Any}[],
                             sdk::SDK3Binding = AtCore())
        isempty(serial) && throw(ArgumentError("AndorSDK3Camera needs a serial number"))
        (isfinite(exposure_time) && exposure_time > 0) ||
            throw(ArgumentError("exposure_time must be a positive number of seconds, got $exposure_time"))
        sequence_length >= 1 || throw(ArgumentError("sequence_length must be at least 1, got $sequence_length"))
        frame_timeout_s === nothing || (isfinite(frame_timeout_s) && frame_timeout_s > 0) ||
            throw(ArgumentError("frame_timeout_s must be a positive number of seconds, got $frame_timeout_s"))
        features isa AbstractDict &&
            throw(ArgumentError("`features` is applied in order, which a Dict does not keep: give a vector of pairs"))
        list = Pair{String,Any}[]
        for (name, value) in features
            require_settable_feature(name)
            require_feature_value(name, value)
            push!(list, String(name) => (value isa AbstractString ? String(value) : value))
        end
        start = roi === nothing ? CameraROI(1, 1, 0, 0) : CameraROI(roi.x_start, roi.y_start, roi.width, roi.height)
        return new(String(serial), String(unique_id), sdk, cooling, list,
                   Float64(exposure_time), start, trigger_mode, Int(sequence_length),
                   frame_timeout_s === nothing ? nothing : Float64(frame_timeout_s),
                   SINGLE_FRAME,
                   CameraFormat(0, 0, 0.0, NaN, "SCMOS"), Dict{String,String}(), Dict{String,Pair{String,Any}}(),
                   NaN, NaN, "", FrameLayout(0, 0, 0, 0, ""),
                   AT_HANDLE_UNINITIALISED, :closed, false, 0, Vector{UInt8}[], Set{Ptr{UInt8}}(),
                   ReentrantLock())
    end
end
