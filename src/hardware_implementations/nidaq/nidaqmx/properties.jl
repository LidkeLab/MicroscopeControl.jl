# A small table of channel and task properties by name. Every property NI defines is reachable through its raw
# DAQmxGet... and DAQmxSet... wrappers; this table names a few for convenience.

"""
    PropertyDef(getter, setter, value_type, description)

A property in [`CHANNEL_PROPERTIES`](@ref) or [`TASK_PROPERTIES`](@ref): the raw getter's and setter's names (`setter`
`nothing` for a read-only property), the value's Julia type, and a description.
"""
struct PropertyDef
    getter::Symbol
    setter::Union{Symbol,Nothing}
    value_type::Type
    description::String
end

PropertyDef(getter::Symbol, setter::Union{Symbol,Nothing}, value_type::Type) = PropertyDef(getter, setter, value_type, "")

is_settable(p::PropertyDef) = p.setter !== nothing

"""
    CHANNEL_PROPERTIES

Channel properties by name (`:ai_max`, `:ai_terminal_config`, ...) for [`get_channel_property`](@ref) and
[`set_channel_property!`](@ref).
"""
const CHANNEL_PROPERTIES = Dict{Symbol,PropertyDef}(
    :ai_max => PropertyDef(:DAQmxGetAIMax, :DAQmxSetAIMax, Float64, "Maximum value to measure"),
    :ai_min => PropertyDef(:DAQmxGetAIMin, :DAQmxSetAIMin, Float64, "Minimum value to measure"),
    :ai_terminal_config => PropertyDef(:DAQmxGetAITermCfg, :DAQmxSetAITermCfg, Int32, "Terminal configuration"),
    :ai_resolution => PropertyDef(:DAQmxGetAIResolution, nothing, Float64, "Resolution in bits"),
    :ai_gain => PropertyDef(:DAQmxGetAIGain, :DAQmxSetAIGain, Float64, "Gain"),
    :ai_meas_type => PropertyDef(:DAQmxGetAIMeasType, nothing, Int32, "Measurement type"),
    :ao_max => PropertyDef(:DAQmxGetAOMax, :DAQmxSetAOMax, Float64, "Maximum output value"),
    :ao_min => PropertyDef(:DAQmxGetAOMin, :DAQmxSetAOMin, Float64, "Minimum output value"),
    :ao_output_type => PropertyDef(:DAQmxGetAOOutputType, nothing, Int32, "Output type"),
    :ci_meas_type => PropertyDef(:DAQmxGetCIMeasType, nothing, Int32, "Measurement type"),
    :co_output_type => PropertyDef(:DAQmxGetCOOutputType, nothing, Int32, "Output type"),
)

"""
    TASK_PROPERTIES

Task properties by name for [`get_task_property`](@ref) and [`set_task_property!`](@ref).
"""
const TASK_PROPERTIES = Dict{Symbol,PropertyDef}(
    :num_channels => PropertyDef(:DAQmxGetTaskNumChans, nothing, UInt32, "Number of channels"),
    :sample_rate => PropertyDef(:DAQmxGetSampClkRate, :DAQmxSetSampClkRate, Float64, "Sample clock rate"),
    :samples_per_channel => PropertyDef(:DAQmxGetSampQuantSampPerChan, :DAQmxSetSampQuantSampPerChan, UInt64,
                                        "Samples per channel"),
)

_raw(name::Symbol) = getfield(@__MODULE__, name)

"""
    channel_type(task::DAQTask, channel) -> Symbol

The channel's type: `:AI`, `:AO`, `:DI`, `:DO`, `:CI`, `:CO`, or `:Unknown`.
"""
function channel_type(task::DAQTask, channel::AbstractString)
    val = Ref{int32}(0)
    @check DAQmxGetChanType(task.handle, String(channel), val)
    for (code, sym) in ((DAQmx_Val_AI, :AI), (DAQmx_Val_AO, :AO), (DAQmx_Val_DI, :DI), (DAQmx_Val_DO, :DO),
                        (DAQmx_Val_CI, :CI), (DAQmx_Val_CO, :CO))
        val[] == code && return sym
    end
    return :Unknown
end

"""
    measurement_type(task::DAQTask, channel) -> Int32

The channel's measurement or output type, as NI's constant (`DAQmx_Val_Voltage`, ...); `0` for a digital channel.
"""
function measurement_type(task::DAQTask, channel::AbstractString)
    getter = get((AI = DAQmxGetAIMeasType, AO = DAQmxGetAOOutputType, CI = DAQmxGetCIMeasType,
                  CO = DAQmxGetCOOutputType), channel_type(task, channel), nothing)
    getter === nothing && return Int32(0)
    val = Ref{int32}(0)
    @check getter(task.handle, String(channel), val)
    return val[]
end

function _property(table, kind, property::Symbol)
    haskey(table, property) || throw(ArgumentError("Unknown $kind property: $property"))
    return table[property]
end

"""
    get_channel_property(task::DAQTask, channel, property::Symbol)

A channel property from [`CHANNEL_PROPERTIES`](@ref).
"""
function get_channel_property(task::DAQTask, channel::AbstractString, property::Symbol)
    p = _property(CHANNEL_PROPERTIES, "channel", property)
    val = Ref{p.value_type}(zero(p.value_type))
    @check _raw(p.getter)(task.handle, String(channel), val)
    return val[]
end

"""
    set_channel_property!(task::DAQTask, channel, property::Symbol, value)

Set a channel property from [`CHANNEL_PROPERTIES`](@ref); a read-only one throws an `ArgumentError`.
"""
function set_channel_property!(task::DAQTask, channel::AbstractString, property::Symbol, value)
    p = _property(CHANNEL_PROPERTIES, "channel", property)
    is_settable(p) || throw(ArgumentError("Property $property is read-only"))
    @check _raw(p.setter)(task.handle, String(channel), convert(p.value_type, value))
    return nothing
end

"""
    get_task_property(task::DAQTask, property::Symbol)

A task property from [`TASK_PROPERTIES`](@ref).
"""
function get_task_property(task::DAQTask, property::Symbol)
    p = _property(TASK_PROPERTIES, "task", property)
    val = Ref{p.value_type}(zero(p.value_type))
    @check _raw(p.getter)(task.handle, val)
    return val[]
end

"""
    set_task_property!(task::DAQTask, property::Symbol, value)

Set a task property from [`TASK_PROPERTIES`](@ref); a read-only one throws an `ArgumentError`.
"""
function set_task_property!(task::DAQTask, property::Symbol, value)
    p = _property(TASK_PROPERTIES, "task", property)
    is_settable(p) || throw(ArgumentError("Property $property is read-only"))
    @check _raw(p.setter)(task.handle, convert(p.value_type, value))
    return nothing
end

"""
    list_channel_properties() -> Vector{Symbol}

The names in [`CHANNEL_PROPERTIES`](@ref).
"""
list_channel_properties() = collect(keys(CHANNEL_PROPERTIES))

"""
    list_task_properties() -> Vector{Symbol}

The names in [`TASK_PROPERTIES`](@ref).
"""
list_task_properties() = collect(keys(TASK_PROPERTIES))

"""
    property_info(property::Symbol) -> PropertyDef

The table entry for a channel or task property.
"""
function property_info(property::Symbol)
    haskey(CHANNEL_PROPERTIES, property) && return CHANNEL_PROPERTIES[property]
    haskey(TASK_PROPERTIES, property) && return TASK_PROPERTIES[property]
    throw(ArgumentError("Unknown property: $property"))
end

"""
    get_all_channel_properties(task::DAQTask, channel) -> Dict{Symbol,Any}

Every property in [`CHANNEL_PROPERTIES`](@ref) for the channel's type. A property NI will not give for this channel
is left out, and the error NI gave for it is not reported.
"""
function get_all_channel_properties(task::DAQTask, channel::AbstractString)
    prefix = get((AI = "ai_", AO = "ao_", CI = "ci_", CO = "co_"), channel_type(task, channel), nothing)
    properties = Dict{Symbol,Any}()
    prefix === nothing && return properties
    for name in keys(CHANNEL_PROPERTIES)
        startswith(string(name), prefix) || continue
        try
            properties[name] = get_channel_property(task, channel, name)
        catch e
            e isa DAQmxError || rethrow()
        end
    end
    return properties
end
