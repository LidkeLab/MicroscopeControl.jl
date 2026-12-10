# Counter channels.
#
# A counter-input measurement reads its signal from a terminal NI picks by default for the counter (its "source" or
# "gate" PFI line, which differs between device families). Each counter-input function takes the terminal to use
# (`terminal = "/Dev1/PFI8"`; for two-edge separation and encoders, one per input) and sets it with NI's matching
# `DAQmxSetCI...Term` after the channel is made. Empty, the default, leaves NI's choice. If the terminal is refused,
# the channel stays in the task and the error is thrown.

const _SECONDS_UNITS = (:Seconds => DAQmx_Val_Seconds, :Ticks => DAQmx_Val_Ticks,
                        :FromCustomScale => DAQmx_Val_FromCustomScale)
const _MEAS_METHODS = (:LowFreq1Ctr => DAQmx_Val_LowFreq1Ctr, :HighFreq2Ctr => DAQmx_Val_HighFreq2Ctr,
                       :LargeRng2Ctr => DAQmx_Val_LargeRng2Ctr)

# The channel name a property setter takes for a channel just made: the name assigned to it, else its physical name.
_virtual(counter::AbstractString, name::AbstractString) = String(isempty(name) ? counter : name)

# Route `terminal` to the channel with `setter` (a raw DAQmxSet...Term wrapper), unless it is empty.
function _set_terminal(setter, task::DAQTask, channel::AbstractString, terminal::AbstractString)
    isempty(terminal) || @check setter(task, String(channel), String(terminal))
    return nothing
end

"""
    add_ci_count_edges!(task::CITask, counter; edge = Rising, initial_count = 0, count_direction = CountUp,
                        terminal = "", name = "")

Add an edge-counting channel (`DAQmxCreateCICountEdgesChan`). `terminal` is the input whose edges are counted
(`DAQmxSetCICountEdgesTerm`); empty leaves NI's default.
"""
function add_ci_count_edges!(task::CITask, counter::AbstractString;
                             edge::Edge = Rising, initial_count::Integer = 0,
                             count_direction::CountDirection = CountUp,
                             terminal::AbstractString = "", name::AbstractString = "")
    @check DAQmxCreateCICountEdgesChan(task, String(counter), String(name), _val(edge),
                                       UInt32(initial_count), _val(count_direction))
    _set_terminal(DAQmxSetCICountEdgesTerm, task, _virtual(counter, name), terminal)
    return task
end

"""
    add_ci_freq!(task::CITask, counter; min_val = 1.0, max_val = 1e6, units = :Hz, edge = Rising,
                 meas_method = :LowFreq1Ctr, meas_time = 0.001, divisor = 4, terminal = "", name = "",
                 custom_scale = "")

Add a frequency channel (`DAQmxCreateCIFreqChan`). `meas_method`: `:LowFreq1Ctr`, `:HighFreq2Ctr`, `:LargeRng2Ctr`.
`terminal` is the measured input (`DAQmxSetCIFreqTerm`).
"""
function add_ci_freq!(task::CITask, counter::AbstractString;
                      min_val::Real = 1.0, max_val::Real = 1000000.0,
                      units::Symbol = :Hz, edge::Edge = Rising,
                      meas_method::Symbol = :LowFreq1Ctr, meas_time::Real = 0.001,
                      divisor::Integer = 4, terminal::AbstractString = "",
                      name::AbstractString = "", custom_scale::AbstractString = "")
    units_code = _code("units", units, (:Hz => DAQmx_Val_Hz, :Ticks => DAQmx_Val_Ticks,
                                        :FromCustomScale => DAQmx_Val_FromCustomScale))
    method_code = _code("meas_method", meas_method, _MEAS_METHODS)
    @check DAQmxCreateCIFreqChan(task, String(counter), String(name), Float64(min_val), Float64(max_val),
                                 units_code, _val(edge), method_code, Float64(meas_time), UInt32(divisor),
                                 _optstr(custom_scale))
    _set_terminal(DAQmxSetCIFreqTerm, task, _virtual(counter, name), terminal)
    return task
end

"""
    add_ci_period!(task::CITask, counter; min_val = 1e-6, max_val = 1.0, units = :Seconds, edge = Rising,
                   meas_method = :LowFreq1Ctr, meas_time = 0.001, divisor = 4, terminal = "", name = "",
                   custom_scale = "")

Add a period channel (`DAQmxCreateCIPeriodChan`). `terminal` is the measured input (`DAQmxSetCIPeriodTerm`).
"""
function add_ci_period!(task::CITask, counter::AbstractString;
                        min_val::Real = 0.000001, max_val::Real = 1.0,
                        units::Symbol = :Seconds, edge::Edge = Rising,
                        meas_method::Symbol = :LowFreq1Ctr, meas_time::Real = 0.001,
                        divisor::Integer = 4, terminal::AbstractString = "",
                        name::AbstractString = "", custom_scale::AbstractString = "")
    units_code = _code("units", units, _SECONDS_UNITS)
    method_code = _code("meas_method", meas_method, _MEAS_METHODS)
    @check DAQmxCreateCIPeriodChan(task, String(counter), String(name), Float64(min_val), Float64(max_val),
                                   units_code, _val(edge), method_code, Float64(meas_time), UInt32(divisor),
                                   _optstr(custom_scale))
    _set_terminal(DAQmxSetCIPeriodTerm, task, _virtual(counter, name), terminal)
    return task
end

"""
    add_ci_pulse_width!(task::CITask, counter; min_val = 1e-6, max_val = 1.0, units = :Seconds,
                        starting_edge = Rising, terminal = "", name = "", custom_scale = "")

Add a pulse-width channel (`DAQmxCreateCIPulseWidthChan`). `terminal` is the measured input
(`DAQmxSetCIPulseWidthTerm`).
"""
function add_ci_pulse_width!(task::CITask, counter::AbstractString;
                             min_val::Real = 0.000001, max_val::Real = 1.0,
                             units::Symbol = :Seconds, starting_edge::Edge = Rising,
                             terminal::AbstractString = "", name::AbstractString = "",
                             custom_scale::AbstractString = "")
    units_code = _code("units", units, _SECONDS_UNITS)
    @check DAQmxCreateCIPulseWidthChan(task, String(counter), String(name), Float64(min_val),
                                       Float64(max_val), units_code, _val(starting_edge), _optstr(custom_scale))
    _set_terminal(DAQmxSetCIPulseWidthTerm, task, _virtual(counter, name), terminal)
    return task
end

"""
    add_ci_two_edge_sep!(task::CITask, counter; min_val = 1e-6, max_val = 1.0, units = :Seconds,
                         first_edge = Rising, second_edge = Falling, first_terminal = "", second_terminal = "",
                         name = "", custom_scale = "")

Add a two-edge-separation channel (`DAQmxCreateCITwoEdgeSepChan`). `first_terminal` and `second_terminal` are the two
inputs (`DAQmxSetCITwoEdgeSepFirstTerm`, `...SecondTerm`).
"""
function add_ci_two_edge_sep!(task::CITask, counter::AbstractString;
                              min_val::Real = 0.000001, max_val::Real = 1.0,
                              units::Symbol = :Seconds, first_edge::Edge = Rising,
                              second_edge::Edge = Falling, first_terminal::AbstractString = "",
                              second_terminal::AbstractString = "", name::AbstractString = "",
                              custom_scale::AbstractString = "")
    units_code = _code("units", units, _SECONDS_UNITS)
    @check DAQmxCreateCITwoEdgeSepChan(task, String(counter), String(name), Float64(min_val),
                                       Float64(max_val), units_code, _val(first_edge), _val(second_edge),
                                       _optstr(custom_scale))
    chan = _virtual(counter, name)
    _set_terminal(DAQmxSetCITwoEdgeSepFirstTerm, task, chan, first_terminal)
    _set_terminal(DAQmxSetCITwoEdgeSepSecondTerm, task, chan, second_terminal)
    return task
end

# The A, B and Z input terminals of an encoder channel.
function _set_encoder_terminals(task, chan, a, b, z)
    _set_terminal(DAQmxSetCIEncoderAInputTerm, task, chan, a)
    _set_terminal(DAQmxSetCIEncoderBInputTerm, task, chan, b)
    _set_terminal(DAQmxSetCIEncoderZInputTerm, task, chan, z)
end

"""
    add_ci_ang_encoder!(task::CITask, counter; decoding_type = EncoderX4, z_idx_enable = true, z_idx_val = 0.0,
                        z_idx_phase = AHighBHigh, units = :Degrees, pulses_per_rev = 1024, initial_angle = 0.0,
                        a_terminal = "", b_terminal = "", z_terminal = "", name = "", custom_scale = "")

Add an angular encoder channel (`DAQmxCreateCIAngEncoderChan`). `units`: `:Degrees`, `:Radians`, `:Ticks`,
`:FromCustomScale`. `a_terminal`, `b_terminal`, `z_terminal` are the encoder inputs (`DAQmxSetCIEncoder?InputTerm`).
"""
function add_ci_ang_encoder!(task::CITask, counter::AbstractString;
                             decoding_type::EncoderType = EncoderX4, z_idx_enable::Bool = true,
                             z_idx_val::Real = 0.0, z_idx_phase::ZIndexPhase = AHighBHigh,
                             units::Symbol = :Degrees, pulses_per_rev::Integer = 1024,
                             initial_angle::Real = 0.0, a_terminal::AbstractString = "",
                             b_terminal::AbstractString = "", z_terminal::AbstractString = "",
                             name::AbstractString = "", custom_scale::AbstractString = "")
    units_code = _code("units", units, (:Degrees => DAQmx_Val_Degrees, :Radians => DAQmx_Val_Radians,
                                        :Ticks => DAQmx_Val_Ticks, :FromCustomScale => DAQmx_Val_FromCustomScale))
    @check DAQmxCreateCIAngEncoderChan(task, String(counter), String(name), _val(decoding_type),
                                       _bool32(z_idx_enable), Float64(z_idx_val), _val(z_idx_phase), units_code,
                                       UInt32(pulses_per_rev), Float64(initial_angle), _optstr(custom_scale))
    _set_encoder_terminals(task, _virtual(counter, name), a_terminal, b_terminal, z_terminal)
    return task
end

"""
    add_ci_lin_encoder!(task::CITask, counter; decoding_type = EncoderX4, z_idx_enable = false, z_idx_val = 0.0,
                        z_idx_phase = AHighBHigh, units = :Meters, dist_per_pulse = 0.001, initial_pos = 0.0,
                        a_terminal = "", b_terminal = "", z_terminal = "", name = "", custom_scale = "")

Add a linear encoder channel (`DAQmxCreateCILinEncoderChan`). `units`: `:Meters`, `:Inches`, `:Ticks`,
`:FromCustomScale`.
"""
function add_ci_lin_encoder!(task::CITask, counter::AbstractString;
                             decoding_type::EncoderType = EncoderX4, z_idx_enable::Bool = false,
                             z_idx_val::Real = 0.0, z_idx_phase::ZIndexPhase = AHighBHigh,
                             units::Symbol = :Meters, dist_per_pulse::Real = 0.001,
                             initial_pos::Real = 0.0, a_terminal::AbstractString = "",
                             b_terminal::AbstractString = "", z_terminal::AbstractString = "",
                             name::AbstractString = "", custom_scale::AbstractString = "")
    units_code = _code("units", units, (:Meters => DAQmx_Val_Meters, :Inches => DAQmx_Val_Inches,
                                        :Ticks => DAQmx_Val_Ticks, :FromCustomScale => DAQmx_Val_FromCustomScale))
    @check DAQmxCreateCILinEncoderChan(task, String(counter), String(name), _val(decoding_type),
                                       _bool32(z_idx_enable), Float64(z_idx_val), _val(z_idx_phase), units_code,
                                       Float64(dist_per_pulse), Float64(initial_pos), _optstr(custom_scale))
    _set_encoder_terminals(task, _virtual(counter, name), a_terminal, b_terminal, z_terminal)
    return task
end

# ============================================================================
# Counter output
# ============================================================================

"""
    add_co_pulse_freq!(task::COTask, counter; units = :Hz, idle_state = Low, initial_delay = 0.0, freq = 1000.0,
                       duty_cycle = 0.5, terminal = "", name = "")

Add a pulse output given by frequency and duty cycle (`DAQmxCreateCOPulseChanFreq`). `terminal` routes the pulses
to an output (`DAQmxSetCOPulseTerm`); empty leaves the counter's default output.
"""
function add_co_pulse_freq!(task::COTask, counter::AbstractString;
                            units::Symbol = :Hz, idle_state::Level = Low,
                            initial_delay::Real = 0.0, freq::Real = 1000.0,
                            duty_cycle::Real = 0.5, terminal::AbstractString = "",
                            name::AbstractString = "")
    units_code = _code("units", units, (:Hz => DAQmx_Val_Hz,))
    @check DAQmxCreateCOPulseChanFreq(task, String(counter), String(name), units_code, _val(idle_state),
                                      Float64(initial_delay), Float64(freq), Float64(duty_cycle))
    _set_terminal(DAQmxSetCOPulseTerm, task, _virtual(counter, name), terminal)
    return task
end

"""
    add_co_pulse_time!(task::COTask, counter; units = :Seconds, idle_state = Low, initial_delay = 0.0,
                       low_time = 0.001, high_time = 0.001, terminal = "", name = "")

Add a pulse output given by its low and high times in seconds (`DAQmxCreateCOPulseChanTime`); `terminal` as in
[`add_co_pulse_freq!`](@ref).
"""
function add_co_pulse_time!(task::COTask, counter::AbstractString;
                            units::Symbol = :Seconds, idle_state::Level = Low,
                            initial_delay::Real = 0.0, low_time::Real = 0.001,
                            high_time::Real = 0.001, terminal::AbstractString = "",
                            name::AbstractString = "")
    units_code = _code("units", units, (:Seconds => DAQmx_Val_Seconds,))
    @check DAQmxCreateCOPulseChanTime(task, String(counter), String(name), units_code, _val(idle_state),
                                      Float64(initial_delay), Float64(low_time), Float64(high_time))
    _set_terminal(DAQmxSetCOPulseTerm, task, _virtual(counter, name), terminal)
    return task
end

"""
    add_co_pulse_ticks!(task::COTask, counter; source_terminal = "", idle_state = Low, initial_delay = 0,
                        low_ticks = 100, high_ticks = 100, terminal = "", name = "")

Add a pulse output given in ticks of `source_terminal`'s timebase (`DAQmxCreateCOPulseChanTicks`); `terminal` as
in [`add_co_pulse_freq!`](@ref).
"""
function add_co_pulse_ticks!(task::COTask, counter::AbstractString;
                             source_terminal::AbstractString = "", idle_state::Level = Low,
                             initial_delay::Integer = 0, low_ticks::Integer = 100,
                             high_ticks::Integer = 100, terminal::AbstractString = "",
                             name::AbstractString = "")
    @check DAQmxCreateCOPulseChanTicks(task, String(counter), String(name), _optstr(source_terminal),
                                       _val(idle_state), Int32(initial_delay), Int32(low_ticks), Int32(high_ticks))
    _set_terminal(DAQmxSetCOPulseTerm, task, _virtual(counter, name), terminal)
    return task
end

# ============================================================================
# Convenience constructors
# ============================================================================

const _CI_METHODS = (:count_edges => add_ci_count_edges!, :freq => add_ci_freq!, :period => add_ci_period!,
                     :pulse_width => add_ci_pulse_width!, :two_edge_sep => add_ci_two_edge_sep!,
                     :ang_encoder => add_ci_ang_encoder!, :lin_encoder => add_ci_lin_encoder!)
const _CO_METHODS = (:pulse_freq => add_co_pulse_freq!, :pulse_time => add_co_pulse_time!,
                     :pulse_ticks => add_co_pulse_ticks!)

function _method(table, method::Symbol)
    for (k, f) in table
        k === method && return f
    end
    throw(ArgumentError("Unknown method: $method. Expected one of: $(join(string.(':', first.(table)), ", "))"))
end

"""
    CITask(counter; method = :count_edges, kwargs...) -> CITask

A new counter input task with one channel: `method` is `:count_edges`, `:freq`, `:period`, `:pulse_width`,
`:two_edge_sep`, `:ang_encoder` or `:lin_encoder`, and `kwargs` go to its `add_ci_...!` function. If the channel is
refused, the task is cleared before the error is rethrown; if the clear is refused too, a [`TaskNotCleared`](@ref)
carries the task.
"""
function CITask(counter::AbstractString; method::Symbol = :count_edges, kwargs...)
    add! = _method(_CI_METHODS, method)
    return _with_channel(CITask(), t -> add!(t, counter; kwargs...))
end

"""
    COTask(counter; method = :pulse_freq, kwargs...) -> COTask

A new counter output task with one channel: `method` is `:pulse_freq`, `:pulse_time` or `:pulse_ticks`, and
`kwargs` go to its `add_co_...!` function. If the channel is refused, the task is cleared before the error is
rethrown; if the clear is refused too, a [`TaskNotCleared`](@ref) carries the task.
"""
function COTask(counter::AbstractString; method::Symbol = :pulse_freq, kwargs...)
    add! = _method(_CO_METHODS, method)
    return _with_channel(COTask(), t -> add!(t, counter; kwargs...))
end
