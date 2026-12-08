# Analog channels. Each `add_...!` adds one virtual channel (or a range, "Dev1/ai0:3") to a task and returns the task.

# NI's constant for an option given as a Symbol; another symbol throws an ArgumentError naming the options.
function _code(what::AbstractString, value::Symbol, table)
    for (k, v) in table
        k === value && return Int32(v)
    end
    throw(ArgumentError("Unknown $what: $value. Expected one of: $(join(string.(':', first.(table)), ", "))"))
end

const _TEMPERATURE_UNITS = (:DegC => DAQmx_Val_DegC, :DegF => DAQmx_Val_DegF, :Kelvins => DAQmx_Val_Kelvins,
                            :DegR => DAQmx_Val_DegR)

"""
    add_ai_voltage!(task::AITask, channel; terminal_config = Differential, min_val = -10.0, max_val = 10.0,
                    units = :Volts, name = "", custom_scale = "")

Add an analog input voltage channel (`DAQmxCreateAIVoltageChan`). `units` is `:Volts` or `:FromCustomScale`
(naming `custom_scale`).
"""
function add_ai_voltage!(task::AITask, channel::AbstractString;
                         terminal_config::TerminalConfig = Differential,
                         min_val::Real = -10.0, max_val::Real = 10.0,
                         units::Symbol = :Volts, name::AbstractString = "",
                         custom_scale::AbstractString = "")
    units_code = _code("units", units, (:Volts => DAQmx_Val_Volts, :FromCustomScale => DAQmx_Val_FromCustomScale))
    @check DAQmxCreateAIVoltageChan(task.handle, String(channel), String(name), _val(terminal_config),
                                    Float64(min_val), Float64(max_val), units_code, _optstr(custom_scale))
    return task
end

"""
    add_ai_current!(task::AITask, channel; terminal_config = Differential, min_val = -0.01, max_val = 0.01,
                    units = :Amps, shunt_resistor_loc = :Default, ext_shunt_resistor_val = 249.0, name = "",
                    custom_scale = "")

Add an analog input current channel (`DAQmxCreateAICurrentChan`). `shunt_resistor_loc` is `:Default`, `:Internal`
or `:External`.
"""
function add_ai_current!(task::AITask, channel::AbstractString;
                         terminal_config::TerminalConfig = Differential,
                         min_val::Real = -0.01, max_val::Real = 0.01,
                         units::Symbol = :Amps, shunt_resistor_loc::Symbol = :Default,
                         ext_shunt_resistor_val::Real = 249.0, name::AbstractString = "",
                         custom_scale::AbstractString = "")
    units_code = _code("units", units, (:Amps => DAQmx_Val_Amps, :FromCustomScale => DAQmx_Val_FromCustomScale))
    shunt_code = _code("shunt_resistor_loc", shunt_resistor_loc,
                       (:Default => DAQmx_Val_Default, :Internal => DAQmx_Val_Internal, :External => DAQmx_Val_External))
    @check DAQmxCreateAICurrentChan(task.handle, String(channel), String(name), _val(terminal_config),
                                    Float64(min_val), Float64(max_val), units_code, shunt_code,
                                    Float64(ext_shunt_resistor_val), _optstr(custom_scale))
    return task
end

"""
    add_ai_thermocouple!(task::AITask, channel; min_val = 0.0, max_val = 100.0, units = :DegC,
                         thermocouple_type = :K_Type, cjc_source = :BuiltIn, cjc_val = 25.0, cjc_channel = "",
                         name = "")

Add a thermocouple channel (`DAQmxCreateAIThrmcplChan`). `units`: `:DegC`, `:DegF`, `:Kelvins`, `:DegR`.
`thermocouple_type`: `:J_Type`, `:K_Type`, `:N_Type`, `:R_Type`, `:S_Type`, `:T_Type`, `:B_Type`, `:E_Type`.
`cjc_source`: `:BuiltIn`, `:ConstVal` (uses `cjc_val`) or `:Chan` (uses `cjc_channel`).
"""
function add_ai_thermocouple!(task::AITask, channel::AbstractString;
                              min_val::Real = 0.0, max_val::Real = 100.0,
                              units::Symbol = :DegC, thermocouple_type::Symbol = :K_Type,
                              cjc_source::Symbol = :BuiltIn, cjc_val::Real = 25.0,
                              cjc_channel::AbstractString = "", name::AbstractString = "")
    units_code = _code("units", units, _TEMPERATURE_UNITS)
    tc_code = _code("thermocouple_type", thermocouple_type,
                    (:J_Type => DAQmx_Val_J_Type_TC, :K_Type => DAQmx_Val_K_Type_TC, :N_Type => DAQmx_Val_N_Type_TC,
                     :R_Type => DAQmx_Val_R_Type_TC, :S_Type => DAQmx_Val_S_Type_TC, :T_Type => DAQmx_Val_T_Type_TC,
                     :B_Type => DAQmx_Val_B_Type_TC, :E_Type => DAQmx_Val_E_Type_TC))
    cjc_code = _code("cjc_source", cjc_source,
                     (:BuiltIn => DAQmx_Val_BuiltIn, :ConstVal => DAQmx_Val_ConstVal, :Chan => DAQmx_Val_Chan))
    @check DAQmxCreateAIThrmcplChan(task.handle, String(channel), String(name), Float64(min_val), Float64(max_val),
                                    units_code, tc_code, cjc_code, Float64(cjc_val), _optstr(cjc_channel))
    return task
end

"""
    add_ai_rtd!(task::AITask, channel; min_val = 0.0, max_val = 100.0, units = :DegC, rtd_type = :Pt3851,
                resistance_config = FourWire, current_excit_source = ExcitationInternal, current_excit_val = 0.001,
                r0 = 100.0, name = "")

Add an RTD channel (`DAQmxCreateAIRTDChan`). `rtd_type`: `:Pt3750`, `:Pt3851`, `:Pt3911`, `:Pt3916`, `:Pt3920`,
`:Pt3928`, `:Custom`.
"""
function add_ai_rtd!(task::AITask, channel::AbstractString;
                     min_val::Real = 0.0, max_val::Real = 100.0,
                     units::Symbol = :DegC, rtd_type::Symbol = :Pt3851,
                     resistance_config::ResistanceConfig = FourWire,
                     current_excit_source::ExcitationSource = ExcitationInternal,
                     current_excit_val::Real = 0.001, r0::Real = 100.0,
                     name::AbstractString = "")
    units_code = _code("units", units, _TEMPERATURE_UNITS)
    rtd_code = _code("rtd_type", rtd_type,
                     (:Pt3750 => DAQmx_Val_Pt3750, :Pt3851 => DAQmx_Val_Pt3851, :Pt3911 => DAQmx_Val_Pt3911,
                      :Pt3916 => DAQmx_Val_Pt3916, :Pt3920 => DAQmx_Val_Pt3920, :Pt3928 => DAQmx_Val_Pt3928,
                      :Custom => DAQmx_Val_Custom))
    @check DAQmxCreateAIRTDChan(task.handle, String(channel), String(name), Float64(min_val), Float64(max_val),
                                units_code, rtd_code, _val(resistance_config), _val(current_excit_source),
                                Float64(current_excit_val), Float64(r0))
    return task
end

"""
    add_ai_resistance!(task::AITask, channel; min_val = 0.0, max_val = 1000.0, units = :Ohms,
                       resistance_config = TwoWire, current_excit_source = ExcitationInternal,
                       current_excit_val = 0.001, name = "", custom_scale = "")

Add a resistance channel (`DAQmxCreateAIResistanceChan`).
"""
function add_ai_resistance!(task::AITask, channel::AbstractString;
                            min_val::Real = 0.0, max_val::Real = 1000.0,
                            units::Symbol = :Ohms, resistance_config::ResistanceConfig = TwoWire,
                            current_excit_source::ExcitationSource = ExcitationInternal,
                            current_excit_val::Real = 0.001, name::AbstractString = "",
                            custom_scale::AbstractString = "")
    units_code = _code("units", units, (:Ohms => DAQmx_Val_Ohms, :FromCustomScale => DAQmx_Val_FromCustomScale))
    @check DAQmxCreateAIResistanceChan(task.handle, String(channel), String(name), Float64(min_val),
                                       Float64(max_val), units_code, _val(resistance_config),
                                       _val(current_excit_source), Float64(current_excit_val),
                                       _optstr(custom_scale))
    return task
end

"""
    add_ai_accel!(task::AITask, channel; terminal_config = Differential, min_val = -5.0, max_val = 5.0, units = :g,
                  sensitivity = 100.0, sensitivity_units = :mVoltsPerG, current_excit_source = ExcitationInternal,
                  current_excit_val = 0.002, name = "", custom_scale = "")

Add an accelerometer channel (`DAQmxCreateAIAccelChan`). `units`: `:g`, `:MetersPerSecondSquared`,
`:FromCustomScale`; `sensitivity_units`: `:mVoltsPerG`, `:VoltsPerG`.
"""
function add_ai_accel!(task::AITask, channel::AbstractString;
                       terminal_config::TerminalConfig = Differential,
                       min_val::Real = -5.0, max_val::Real = 5.0,
                       units::Symbol = :g, sensitivity::Real = 100.0,
                       sensitivity_units::Symbol = :mVoltsPerG,
                       current_excit_source::ExcitationSource = ExcitationInternal,
                       current_excit_val::Real = 0.002, name::AbstractString = "",
                       custom_scale::AbstractString = "")
    units_code = _code("units", units, (:g => DAQmx_Val_g, :MetersPerSecondSquared => DAQmx_Val_MetersPerSecondSquared,
                                        :FromCustomScale => DAQmx_Val_FromCustomScale))
    sens_code = _code("sensitivity_units", sensitivity_units,
                      (:mVoltsPerG => DAQmx_Val_mVoltsPerG, :VoltsPerG => DAQmx_Val_VoltsPerG))
    @check DAQmxCreateAIAccelChan(task.handle, String(channel), String(name), _val(terminal_config),
                                  Float64(min_val), Float64(max_val), units_code, Float64(sensitivity), sens_code,
                                  _val(current_excit_source), Float64(current_excit_val), _optstr(custom_scale))
    return task
end

# ============================================================================
# Analog output
# ============================================================================

"""
    add_ao_voltage!(task::AOTask, channel; min_val = -10.0, max_val = 10.0, units = :Volts, name = "",
                    custom_scale = "")

Add an analog output voltage channel (`DAQmxCreateAOVoltageChan`). NI refuses a range the device cannot output.
"""
function add_ao_voltage!(task::AOTask, channel::AbstractString;
                         min_val::Real = -10.0, max_val::Real = 10.0,
                         units::Symbol = :Volts, name::AbstractString = "",
                         custom_scale::AbstractString = "")
    units_code = _code("units", units, (:Volts => DAQmx_Val_Volts, :FromCustomScale => DAQmx_Val_FromCustomScale))
    @check DAQmxCreateAOVoltageChan(task.handle, String(channel), String(name), Float64(min_val), Float64(max_val),
                                    units_code, _optstr(custom_scale))
    return task
end

"""
    add_ao_current!(task::AOTask, channel; min_val = 0.0, max_val = 0.02, units = :Amps, name = "",
                    custom_scale = "")

Add an analog output current channel (`DAQmxCreateAOCurrentChan`).
"""
function add_ao_current!(task::AOTask, channel::AbstractString;
                         min_val::Real = 0.0, max_val::Real = 0.02,
                         units::Symbol = :Amps, name::AbstractString = "",
                         custom_scale::AbstractString = "")
    units_code = _code("units", units, (:Amps => DAQmx_Val_Amps, :FromCustomScale => DAQmx_Val_FromCustomScale))
    @check DAQmxCreateAOCurrentChan(task.handle, String(channel), String(name), Float64(min_val), Float64(max_val),
                                    units_code, _optstr(custom_scale))
    return task
end

"""
    add_ao_funcgen!(task::AOTask, channel; type = :Sine, freq = 1000.0, amplitude = 1.0, offset = 0.0, name = "")

Add a function-generator channel (`DAQmxCreateAOFuncGenChan`), on devices that have one. `type`: `:Sine`,
`:Triangle`, `:Square`, `:Sawtooth`.
"""
function add_ao_funcgen!(task::AOTask, channel::AbstractString;
                         type::Symbol = :Sine, freq::Real = 1000.0,
                         amplitude::Real = 1.0, offset::Real = 0.0,
                         name::AbstractString = "")
    type_code = _code("type", type, (:Sine => DAQmx_Val_Sine, :Triangle => DAQmx_Val_Triangle,
                                     :Square => DAQmx_Val_Square, :Sawtooth => DAQmx_Val_Sawtooth))
    @check DAQmxCreateAOFuncGenChan(task.handle, String(channel), String(name), type_code, Float64(freq),
                                    Float64(amplitude), Float64(offset))
    return task
end

# ============================================================================
# Convenience constructors
# ============================================================================

"""
    AITask(channel; kwargs...) -> AITask

A new analog input task with one voltage channel; `kwargs` go to [`add_ai_voltage!`](@ref). If the channel is
refused, the task is cleared before the error is rethrown.
"""
AITask(channel::AbstractString; kwargs...) = _with_channel(AITask(), t -> add_ai_voltage!(t, channel; kwargs...))

"""
    AOTask(channel; kwargs...) -> AOTask

A new analog output task with one voltage channel; `kwargs` go to [`add_ao_voltage!`](@ref). If the channel is
refused, the task is cleared before the error is rethrown.
"""
AOTask(channel::AbstractString; kwargs...) = _with_channel(AOTask(), t -> add_ao_voltage!(t, channel; kwargs...))

# Add a channel to a new task; on failure clear the task, then rethrow the channel's error. A clear that also fails
# leaves the handle for the finalizer and does not replace the first error.
function _with_channel(task::DAQTask, add!)
    try
        add!(task)
    catch
        try
            clear!(task)
        catch
        end
        rethrow()
    end
    return task
end
