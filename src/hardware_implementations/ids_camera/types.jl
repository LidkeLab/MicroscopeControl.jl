# The IDSPeakCamera type: what the caller asked for, what the camera reported, and the driver's state.

@enum CaptureMode LIVE SINGLE_FRAME SEQUENCE
@enum TriggerMode INTERNAL EXTERNAL EXTERNAL_EXPOSURE

# The pixel formats the driver decodes (H: `peak_pixel_format`, the PFNC codes). The unpacked ones are one byte a
# pixel (`Mono8`) or a little-endian 16-bit word with the value in its low bits (`Mono10`, `Mono12`); the packed ones
# (`p`) are the pixels' bits end to end, lowest bit first, with no padding between pixels or between rows. All five
# were read off a U3-3040CP-M's test pattern (`BINDING.md`).
struct PixelFormat
    name::String
    code::Cint
    bits::Int
    packed::Bool
end
const PIXEL_FORMATS = (PixelFormat("Mono8", 0x01080001, 8, false), PixelFormat("Mono10", 0x01100003, 10, false),
                       PixelFormat("Mono12", 0x01100005, 12, false), PixelFormat("Mono10p", 0x010A0046, 10, true),
                       PixelFormat("Mono12p", 0x010C0047, 12, true))
const PIXEL_FORMAT_NAMES = map(f -> f.name, PIXEL_FORMATS)
pixel_format_named(name::AbstractString) = PIXEL_FORMATS[findfirst(f -> f.name == name, PIXEL_FORMATS)]
pixel_format_name(code::Integer) =
    (at = findfirst(f -> f.code == code, PIXEL_FORMATS); at === nothing ? "0x$(string(code, base = 16))" : PIXEL_FORMATS[at].name)

# The camera's GenICam features the driver sets itself, through the library's own calls. A caller's `features` entry
# or `setfeature!` for one is refused (`require_settable_feature`), because the driver would overwrite it or its frames
# would no longer match what it reports. GenICam names are case-sensitive, and so is the comparison.
const OWNED_FEATURES = Set(("Width", "Height", "OffsetX", "OffsetY", "PixelFormat", "ExposureTime", "ExposureMode",
                            "ExposureAuto", "AcquisitionFrameRate", "AcquisitionFrameRateTarget", "AcquisitionMode",
                            "AcquisitionFrameCount", "AcquisitionStart", "AcquisitionStop", "TriggerMode",
                            "TriggerSource", "TriggerSelector", "TriggerActivation", "TriggerSoftware", "Gain",
                            "GainSelector", "GainAuto", "BinningHorizontal", "BinningVertical", "BinningSelector",
                            "DecimationHorizontal", "DecimationVertical", "ReverseX", "ReverseY", "UserSetLoad",
                            "UserSetSelector", "SequencerMode", "TLParamsLocked", "PayloadSize"))

# The geometry of the frame the camera will deliver, read from it at each start: the region (offsets counted from 0,
# as the camera counts them), the pixel format, and the bytes of the buffer a frame needs (the rows, rounded up).
struct FrameLayout
    width::Int
    height::Int
    x_offset::Int
    y_offset::Int
    format::String
    buffer_bytes::Int
end

# A frame `getlastframe` read from the library during a sequence and `getdata` has not delivered, with the binding's
# clock reading taken right after the wait that returned it: a `getdata` that is waiting accepts it only if it was
# read by that frame's deadline.
struct HeldFrame
    frame::Matrix{UInt16}
    read_at::UInt64
end

"""
    IDSPeakCamera(; serial, unique_id = "IDSPeakCamera", exposure_time = 0.01, frame_rate = nothing, roi = nothing,
                  trigger_mode = IDSPeak.INTERNAL, trigger_line = 0, trigger_edge = :rising,
                  pixel_format = "Mono12", analog_gain = 1.0, digital_gain = 1.0, sequence_length = 1,
                  frame_timeout_s = nothing, buffer_count = nothing, features = Pair{String,Any}[],
                  sdk = IDSPeak.PeakComfort())

An IDS camera driven through the IDS peak comfortC library (`ids_peak_comfort_c`; uEye+ USB3 Vision and GigE Vision
cameras), found by serial number. Written against, and run on, a monochrome U3-3040CP-M-GL Rev.2.2 (1456 x 1088,
3.45 um pixels, global shutter). The library is named by `Libraries.libidspeak`; set `MICROSCOPECONTROL_LIBIDSPEAK` to
override it.

**The constructor is pure**: it makes no library call and loads no library, on any system. The camera opens in
`initialize`, which finds the camera whose serial number is `serial` in the library's list and throws, listing every
camera found, when none is. `initialize` on an open camera throws. `shutdown` stops any acquisition and closes the
camera. The library is initialized once per process, at the first `initialize` or `IDSPeak.list_cameras`; an exit
hook closes it when the process ends, if no camera is open then.

# What a caller sets
- `exposure_time::Float64`: seconds. `roi::CameraROI`: sensor pixels with origin 1 (`x_start`, `y_start`, `width`,
  `height`; a zero-size `roi`, the default, means the full sensor and `initialize` replaces it). The camera takes a
  region only on its own grid (on the U3-3040CP an even width of at least 256 at an even column offset); a region off
  the grid throws `ArgumentError` naming the grid. `trigger_mode`, with `trigger_line` and `trigger_edge`:
  - `INTERNAL`: the camera times its own frames, at `frame_rate`.
  - `EXTERNAL`: one frame per edge (`trigger_edge`: `:rising`, `:falling` or `:any`) on the camera's input line
    `trigger_line` (`0` is `Line0`); the exposure is `exposure_time`.
  - `EXTERNAL_EXPOSURE`: the level on `trigger_line` sets the exposure (it lasts while the line is high);
    `exposure_time` is not sent and `trigger_edge` is not used.
  With either external mode `frame_timeout_s` is required, because the driver cannot know the period.
  `setexposuretime!`, `setroi!` and `settriggermode!` send them, and so does every start: there is no cached
  "already set up". The driver never overwrites a field the caller set; what the camera reported is in
  `exposure_time_actual` (`NaN` in `EXTERNAL_EXPOSURE`, where the camera does not report one), `frame_rate_actual`,
  `analog_gain_actual`, `digital_gain_actual` and `layout`.
- `pixel_format`: `"Mono8"`, `"Mono10"`, `"Mono12"`, `"Mono10p"` or `"Mono12p"` (the packed forms send fewer bytes,
  which raises the fastest frame rate the link carries); `analog_gain` and `digital_gain`: factors, 1.0 for none. All
  three are sent at `initialize` and at every start.
- `sequence_length::Int`: the frames of a `sequence`; `frame_rate::Union{Nothing,Float64}`: the rate in Hz with the
  internal trigger, where `nothing` (the default) means the fastest rate the camera reports for the exposure and
  region. With a trigger enabled the camera's frame rate is read-only and none is sent.
- `buffer_count`: how many frames the driver gives the library room for. `nothing` (the default) is as many as the
  sequence has, up to 512 MiB of them and never fewer than 8, so a sequence that fits is never lost however late it
  is read; a longer one must be read while it runs (`getdata(camera, n)`).
- `features`: an ordered list of `"FeatureName" => value` pairs, the camera's GenICam features by name (the lines'
  modes and sources, the black level, ...), sent at `initialize` after the reset and before the driver's own settings,
  and read back. A `Bool` is a boolean feature, an `Integer` an integer one, an `AbstractFloat` a float and a `String`
  an enumeration's entry. Order matters: a selector comes before what it selects. The driver owns the region, the
  pixel format, the exposure, the frame rate, the gain, the trigger, binning, decimation and mirroring, and refuses
  those names here and in `IDSPeak.setfeature!`. `features` must be an ordered collection of pairs, not a `Dict`.

# What the driver does
`initialize` resets the camera to its default settings (`peak_Camera_ResetToDefaultSettings`), so nothing another
program left in it carries over, then sends its own. Frames come back as `Matrix{UInt16}` `(height, width)`, `[y, x]`,
`[1, 1]` at the top left, whatever the pixel format (an 8-bit frame is widened); a stack is `(height, width, frames)`.
Each frame is decoded once, straight into what is returned. The driver gives the library its own buffers and checks
every frame it gets back: that it is complete, that it is the next frame by the camera's own count (a gap means frames
were lost, and throws, saying how many), and that its region and pixel format are the ones the start read.

The driver starts no task. A wait asks the library for a frame for at most 10 ms at a time, on a thread of its own so
the session's other tasks keep running, and releases the camera's lock between asks, so an `abort` from another task
runs while a `capture` or a `getdata` waits. Every wait has a deadline, which in a sequence applies to each next frame
and not to the whole. The driver's own state is one phase, `:closed`, `:idle` or `:acquiring`, with `is_running` true
exactly in `:acquiring`. A start (`capture`, `live`, `sequence`) is allowed only from `:idle`.

# Acquisition
- `capture`: one frame, then the stop.
- `sequence`: `sequence_length` frames; read them with `getdata(camera)` (every frame not yet delivered) or in
  bundles with `getdata(camera, n)`. When the driver takes the last frame it stops the acquisition and `is_running`
  becomes false; the frames not yet delivered stay readable until the next start or `abort`. `getlastframe` during a
  sequence returns a copy of the newest frame and takes nothing from `getdata`.
- `live`: continuous view by software trigger: each `getlastframe` (or `getdata(camera)`) sends one trigger and waits
  for its frame, so every frame is new and a reader that stalls loses nothing. The `trigger_mode` field is not used
  and not changed.

The driver checks every library status and throws an `IDSPeak.IDSPeakError` naming the call, its status and the
library's own message; cleanup after a failure is an ordinary `try`/`finally`, and the error thrown is the first one.
It does not make a camera safe against an interrupt: stopping it after a Ctrl-C (`abort`, `shutdown`) is the caller's.
"""
mutable struct IDSPeakCamera <: Camera
    # which camera, and what the caller asked for
    const serial::String
    const unique_id::String
    const sdk::PeakBinding
    const features::Vector{Pair{String,Any}}
    exposure_time::Float64                  # seconds
    frame_rate::Union{Nothing,Float64}      # Hz, internal trigger; nothing = the fastest the camera reports
    roi::CameraROI
    trigger_mode::TriggerMode
    trigger_line::Int                       # the camera's input line an external trigger comes in on (0 = Line0)
    trigger_edge::Symbol                    # :rising, :falling or :any (EXTERNAL only)
    pixel_format::String
    analog_gain::Float64
    digital_gain::Float64
    sequence_length::Int
    frame_timeout_s::Union{Nothing,Float64}
    buffer_count::Union{Nothing,Int}
    capture_mode::CaptureMode               # written by the driver at each start
    # what the camera reported
    camera_format::CameraFormat
    info::Dict{String,String}               # model, firmware, SDK version
    feature_values::Dict{String,Any}        # feature name => value as last read back
    exposure_time_actual::Float64           # seconds
    frame_rate_actual::Float64              # Hz; NaN where the camera does not let it be read
    analog_gain_actual::Float64
    digital_gain_actual::Float64
    layout::FrameLayout
    # driver state
    handle::PeakHandle                      # C_NULL when closed
    phase::Symbol                           # :closed, :idle or :acquiring
    is_running::Bool                        # true exactly in :acquiring (`set_phase!`)
    acquisition_id::Int                     # changed by every start and stop: a waiting read notices its end
    buffers::Vector{Vector{UInt8}}          # announced to the library; also rooted process-wide while announced
    acquiring_mode::CaptureMode             # what the running acquisition is: `capture_mode` is the panel's to edit
    sequence_frames::Int                    # frames the running sequence will deliver (0 in a live view)
    frames_read::Int                        # frames taken from the library in the running acquisition
    frames_delivered::Int                   # frames `getdata` has returned in the running sequence
    pending::Vector{HeldFrame}              # frames read (by `getlastframe`) and not yet delivered, oldest first
    completed_id::Int                       # the sequence that ended at its last frame with frames to deliver; 0: none
    triggers_sent::Int                      # software triggers of the running live view (frame k answers trigger k)
    frame_deadline_s::Float64               # seconds each next frame is given, fixed at the start
    lock::ReentrantLock                     # every library call on this camera is made under it

    function IDSPeakCamera(; serial::AbstractString,
                           unique_id::AbstractString = "IDSPeakCamera",
                           exposure_time::Real = 0.01,
                           frame_rate::Union{Nothing,Real} = nothing,
                           roi::Union{Nothing,CameraROI} = nothing,
                           trigger_mode::TriggerMode = INTERNAL,
                           trigger_line::Integer = 0,
                           trigger_edge::Symbol = :rising,
                           pixel_format::AbstractString = "Mono12",
                           analog_gain::Real = 1.0,
                           digital_gain::Real = 1.0,
                           sequence_length::Integer = 1,
                           frame_timeout_s::Union{Nothing,Real} = nothing,
                           buffer_count::Union{Nothing,Integer} = nothing,
                           features = Pair{String,Any}[],
                           sdk::PeakBinding = PeakComfort())
        isempty(serial) && throw(ArgumentError("IDSPeakCamera needs a serial number"))
        (isfinite(exposure_time) && exposure_time > 0) ||
            throw(ArgumentError("exposure_time must be a positive number of seconds, got $exposure_time"))
        frame_rate === nothing || (isfinite(frame_rate) && frame_rate > 0) ||
            throw(ArgumentError("frame_rate must be a positive number of hertz or nothing, got $frame_rate"))
        require_trigger_input(trigger_line, trigger_edge)
        require_pixel_format(pixel_format)
        for (what, gain) in (("analog_gain", analog_gain), ("digital_gain", digital_gain))
            (isfinite(gain) && gain > 0) || throw(ArgumentError("$what must be a positive factor, got $gain"))
        end
        sequence_length >= 1 || throw(ArgumentError("sequence_length must be at least 1, got $sequence_length"))
        frame_timeout_s === nothing || (isfinite(frame_timeout_s) && frame_timeout_s > 0) ||
            throw(ArgumentError("frame_timeout_s must be a positive number of seconds, got $frame_timeout_s"))
        buffer_count === nothing || buffer_count >= 1 ||
            throw(ArgumentError("buffer_count must be at least 1 or nothing, got $buffer_count"))
        features isa AbstractDict &&
            throw(ArgumentError("`features` is applied in order, which a Dict does not keep: give a vector of pairs"))
        list = Pair{String,Any}[]
        for (name, value) in features
            require_settable_feature(name)
            require_feature_value(name, value)
            push!(list, String(name) => (value isa AbstractString ? String(value) : value))
        end
        start = roi === nothing ? CameraROI(1, 1, 0, 0) : CameraROI(roi.x_start, roi.y_start, roi.width, roi.height)
        return new(String(serial), String(unique_id), sdk, list,
                   Float64(exposure_time), frame_rate === nothing ? nothing : Float64(frame_rate), start,
                   trigger_mode, Int(trigger_line), trigger_edge, String(pixel_format),
                   Float64(analog_gain), Float64(digital_gain), Int(sequence_length),
                   frame_timeout_s === nothing ? nothing : Float64(frame_timeout_s),
                   buffer_count === nothing ? nothing : Int(buffer_count),
                   SINGLE_FRAME,
                   CameraFormat(0, 0, 0.0, NaN, "CMOS"), Dict{String,String}(), Dict{String,Any}(),
                   NaN, NaN, NaN, NaN, FrameLayout(0, 0, 0, 0, "", 0),
                   C_NULL, :closed, false, 0, Vector{UInt8}[],
                   SINGLE_FRAME, 0, 0, 0, HeldFrame[], 0, 0, 0.0,
                   ReentrantLock())
    end
end

# --- Checks on what a caller asks for, shared by the constructor and the methods ---------------------------------
# The fields are mutable (the shared panel and a caller edit them), so every start checks them again.
function require_trigger_input(line, edge)
    (line isa Integer && 0 <= line <= 7) ||
        throw(ArgumentError("trigger_line must be the number of a camera line, 0 to 7, got $(repr(line))"))
    haskey(TRIGGER_EDGES, edge) ||
        throw(ArgumentError("trigger_edge must be :rising, :falling or :any, got $(repr(edge))"))
    return nothing
end

function require_pixel_format(name)
    name in PIXEL_FORMAT_NAMES ||
        throw(ArgumentError("pixel_format must be one of $(join(PIXEL_FORMAT_NAMES, ", ")), got $(repr(name))"))
    return nothing
end

function require_settable_feature(name)
    name isa AbstractString || throw(ArgumentError("a feature name must be a string, got $(repr(name))"))
    isempty(name) && throw(ArgumentError("a feature name is empty"))
    name in OWNED_FEATURES &&
        throw(ArgumentError("feature $name is set by the driver itself and cannot be set by a caller"))
    return nothing
end

function require_feature_value(name, value)
    (value isa Bool || value isa Integer || value isa AbstractFloat || value isa AbstractString) ||
        throw(ArgumentError("feature $name: a value must be a Bool, Integer, AbstractFloat or String, got $(typeof(value))"))
    return nothing
end
