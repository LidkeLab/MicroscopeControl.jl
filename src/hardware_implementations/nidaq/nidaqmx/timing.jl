# Timing, triggers and buffers.

"""
    configure_timing!(task::DAQTask; source = "", rate = 1000.0, active_edge = Rising, sample_mode = FiniteSamples,
                      samples_per_channel = 1000)

Time the task by a sample clock (`DAQmxCfgSampClkTiming`): `rate` in samples per second, from `source` (a terminal
such as `"/Dev1/PFI0"`, or empty for the device's own clock). For a finite task `samples_per_channel` is how many
samples; for a continuous one it sizes the buffer.
"""
function configure_timing!(task::DAQTask; source::AbstractString = "", rate::Real = 1000.0,
                           active_edge::Edge = Rising, sample_mode::SampleMode = FiniteSamples,
                           samples_per_channel::Integer = 1000)
    @check DAQmxCfgSampClkTiming(task.handle, _optstr(source), Float64(rate), _val(active_edge), _val(sample_mode),
                                 UInt64(samples_per_channel))
    return task
end

"""
    configure_implicit_timing!(task::DAQTask; sample_mode = FiniteSamples, samples_per_channel = 1000)

Time the task by its own signal (`DAQmxCfgImplicitTiming`), as counter output pulse trains and some counter
measurements are: `samples_per_channel` pulses for a finite train.
"""
function configure_implicit_timing!(task::DAQTask; sample_mode::SampleMode = FiniteSamples,
                                    samples_per_channel::Integer = 1000)
    @check DAQmxCfgImplicitTiming(task.handle, _val(sample_mode), UInt64(samples_per_channel))
    return task
end

"""
    configure_change_detection_timing!(task::DITask; rising_edge_channels = "", falling_edge_channels = "",
                                       sample_mode = FiniteSamples, samples_per_channel = 1000)

Take a digital sample whenever a named line changes (`DAQmxCfgChangeDetectionTiming`).
"""
function configure_change_detection_timing!(task::DITask; rising_edge_channels::AbstractString = "",
                                            falling_edge_channels::AbstractString = "",
                                            sample_mode::SampleMode = FiniteSamples,
                                            samples_per_channel::Integer = 1000)
    @check DAQmxCfgChangeDetectionTiming(task.handle, _optstr(rising_edge_channels), _optstr(falling_edge_channels),
                                         _val(sample_mode), UInt64(samples_per_channel))
    return task
end

"""
    configure_handshaking_timing!(task::DAQTask; sample_mode = FiniteSamples, samples_per_channel = 1000)

Time the task by handshaking (`DAQmxCfgHandshakingTiming`).
"""
function configure_handshaking_timing!(task::DAQTask; sample_mode::SampleMode = FiniteSamples,
                                       samples_per_channel::Integer = 1000)
    @check DAQmxCfgHandshakingTiming(task.handle, _val(sample_mode), UInt64(samples_per_channel))
    return task
end

# ============================================================================
# Triggers
# ============================================================================

"""
    configure_digital_start_trigger!(task::DAQTask, source; edge = Rising)

Start the task on an edge at `source` (`"/Dev1/PFI0"`, or another task's signal such as `"/Dev1/ai/StartTrigger"`)
(`DAQmxCfgDigEdgeStartTrig`). [`start!`](@ref) then arms it.
"""
function configure_digital_start_trigger!(task::DAQTask, source::AbstractString; edge::Edge = Rising)
    @check DAQmxCfgDigEdgeStartTrig(task.handle, String(source), _val(edge))
    return task
end

"""
    configure_analog_start_trigger!(task::DAQTask, source; slope = RisingSlope, level = 0.0)

Start the task when the analog signal at `source` crosses `level` (`DAQmxCfgAnlgEdgeStartTrig`).
"""
function configure_analog_start_trigger!(task::DAQTask, source::AbstractString; slope::Slope = RisingSlope,
                                         level::Real = 0.0)
    @check DAQmxCfgAnlgEdgeStartTrig(task.handle, String(source), _val(slope), Float64(level))
    return task
end

"""
    configure_analog_window_start_trigger!(task::DAQTask, source; when = :EnteringWindow, window_top = 1.0,
                                           window_bottom = -1.0)

Start the task when the signal at `source` enters or leaves a window (`DAQmxCfgAnlgWindowStartTrig`). `when`:
`:EnteringWindow` or `:LeavingWindow`.
"""
function configure_analog_window_start_trigger!(task::DAQTask, source::AbstractString;
                                                when::Symbol = :EnteringWindow, window_top::Real = 1.0,
                                                window_bottom::Real = -1.0)
    when_code = _code("when", when, (:EnteringWindow => DAQmx_Val_EnteringWin, :LeavingWindow => DAQmx_Val_LeavingWin))
    @check DAQmxCfgAnlgWindowStartTrig(task.handle, String(source), when_code, Float64(window_top),
                                       Float64(window_bottom))
    return task
end

"""
    disable_start_trigger!(task::DAQTask)

Start the task when it is started, with no trigger (`DAQmxDisableStartTrig`).
"""
function disable_start_trigger!(task::DAQTask)
    @check DAQmxDisableStartTrig(task.handle)
    return task
end

"""
    configure_digital_ref_trigger!(task::DAQTask, source; edge = Rising, pretrigger_samples = 100)

A digital reference trigger (`DAQmxCfgDigEdgeRefTrig`): keep `pretrigger_samples` from before the edge.
"""
function configure_digital_ref_trigger!(task::DAQTask, source::AbstractString; edge::Edge = Rising,
                                        pretrigger_samples::Integer = 100)
    @check DAQmxCfgDigEdgeRefTrig(task.handle, String(source), _val(edge), UInt32(pretrigger_samples))
    return task
end

"""
    configure_analog_ref_trigger!(task::DAQTask, source; slope = RisingSlope, level = 0.0, pretrigger_samples = 100)

An analog reference trigger (`DAQmxCfgAnlgEdgeRefTrig`).
"""
function configure_analog_ref_trigger!(task::DAQTask, source::AbstractString; slope::Slope = RisingSlope,
                                       level::Real = 0.0, pretrigger_samples::Integer = 100)
    @check DAQmxCfgAnlgEdgeRefTrig(task.handle, String(source), _val(slope), Float64(level),
                                   UInt32(pretrigger_samples))
    return task
end

"""
    disable_ref_trigger!(task::DAQTask)

Remove the reference trigger (`DAQmxDisableRefTrig`).
"""
function disable_ref_trigger!(task::DAQTask)
    @check DAQmxDisableRefTrig(task.handle)
    return task
end

# ============================================================================
# Timing properties
# ============================================================================

"""
    sample_rate(task::DAQTask) -> Float64

The sample clock rate NI is using, in samples per second (it may differ from the rate asked for).
"""
function sample_rate(task::DAQTask)
    rate = Ref{float64}(0.0)
    @check DAQmxGetSampClkRate(task.handle, rate)
    return rate[]
end

"""
    set_sample_rate!(task::DAQTask, rate::Real)

Set the sample clock rate.
"""
function set_sample_rate!(task::DAQTask, rate::Real)
    @check DAQmxSetSampClkRate(task.handle, Float64(rate))
    return task
end

"""
    sample_clock_source(task::DAQTask) -> String

The sample clock's source terminal.
"""
sample_clock_source(task::DAQTask) = _get_string((buf, n) -> DAQmxGetSampClkSrc(task.handle, buf, n))

"""
    set_sample_clock_source!(task::DAQTask, source::AbstractString)

Set the sample clock's source terminal.
"""
function set_sample_clock_source!(task::DAQTask, source::AbstractString)
    @check DAQmxSetSampClkSrc(task.handle, String(source))
    return task
end

"""
    samples_per_channel(task::DAQTask) -> Int

The task's samples per channel (`DAQmx_SampQuant_SampPerChan`).
"""
function samples_per_channel(task::DAQTask)
    n = Ref{uInt64}(0)
    @check DAQmxGetSampQuantSampPerChan(task.handle, n)
    return Int(n[])
end

"""
    set_samples_per_channel!(task::DAQTask, count::Integer)

Set the task's samples per channel.
"""
function set_samples_per_channel!(task::DAQTask, count::Integer)
    @check DAQmxSetSampQuantSampPerChan(task.handle, UInt64(count))
    return task
end

# ============================================================================
# Buffers
# ============================================================================

"""
    configure_input_buffer!(task::DAQTask, samples_per_channel::Integer)

Set the input buffer's size in samples per channel (`DAQmxCfgInputBuffer`).
"""
function configure_input_buffer!(task::DAQTask, samples_per_channel::Integer)
    @check DAQmxCfgInputBuffer(task.handle, UInt32(samples_per_channel))
    return task
end

"""
    configure_output_buffer!(task::DAQTask, samples_per_channel::Integer)

Set the output buffer's size in samples per channel (`DAQmxCfgOutputBuffer`).
"""
function configure_output_buffer!(task::DAQTask, samples_per_channel::Integer)
    @check DAQmxCfgOutputBuffer(task.handle, UInt32(samples_per_channel))
    return task
end

"""
    input_buffer_size(task::DAQTask) -> Int

The input buffer's size in samples per channel (`DAQmxGetBufInputBufSize`).
"""
function input_buffer_size(task::DAQTask)
    n = Ref{uInt32}(0)
    @check DAQmxGetBufInputBufSize(task.handle, n)
    return Int(n[])
end

"""
    set_input_buffer_size!(task::DAQTask, size::Integer)

Set the input buffer's size in samples per channel.
"""
function set_input_buffer_size!(task::DAQTask, size::Integer)
    @check DAQmxSetBufInputBufSize(task.handle, UInt32(size))
    return task
end

"""
    output_buffer_size(task::DAQTask) -> Int

The output buffer's size in samples per channel (`DAQmxGetBufOutputBufSize`).
"""
function output_buffer_size(task::DAQTask)
    n = Ref{uInt32}(0)
    @check DAQmxGetBufOutputBufSize(task.handle, n)
    return Int(n[])
end

"""
    set_output_buffer_size!(task::DAQTask, size::Integer)

Set the output buffer's size in samples per channel.
"""
function set_output_buffer_size!(task::DAQTask, size::Integer)
    @check DAQmxSetBufOutputBufSize(task.handle, UInt32(size))
    return task
end
