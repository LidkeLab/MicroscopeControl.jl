# Devices, their channels and ranges.

"""
    Device(name)

An NI-DAQmx device, by its name in NI MAX (`"Dev1"`). Every query below also takes the name as a string.
"""
struct Device
    name::String
end

Base.show(io::IO, d::Device) = print(io, "Device(\"", d.name, "\")")

"""
    devices() -> Vector{Device}

The devices NI-DAQmx knows (`DAQmxGetSysDevNames`).
"""
devices() = Device.(_split_list(_get_string((buf, n) -> DAQmxGetSysDevNames(buf, n))))

"""
    device_names() -> Vector{String}

The names of [`devices`](@ref).
"""
device_names() = [d.name for d in devices()]

"""
    product_type(device) -> String

The device's product type (`"USB-6008"`).
"""
product_type(device::Device) = product_type(device.name)
product_type(device::AbstractString) =
    _get_string((buf, n) -> DAQmxGetDevProductType(String(device), buf, n))

"""
    product_number(device) -> UInt32

The device's product number.
"""
product_number(device::Device) = product_number(device.name)
function product_number(device::AbstractString)
    num = Ref{uInt32}(0)
    @check DAQmxGetDevProductNum(String(device), num)
    return num[]
end

"""
    serial_number(device) -> UInt32

The device's serial number.
"""
serial_number(device::Device) = serial_number(device.name)
function serial_number(device::AbstractString)
    num = Ref{uInt32}(0)
    @check DAQmxGetDevSerialNum(String(device), num)
    return num[]
end

"""
    is_simulated(device) -> Bool

Whether the device is one NI MAX simulates.
"""
is_simulated(device::Device) = is_simulated(device.name)
function is_simulated(device::AbstractString)
    sim = Ref{bool32}(0)
    @check DAQmxGetDevIsSimulated(String(device), sim)
    return sim[] != 0
end

# A comma-separated list property of a device; an NI error throws.
_device_list(get, device::AbstractString) = _split_list(_get_string((buf, n) -> get(String(device), buf, n)))

"""
    ai_channels(device) -> Vector{String}

The device's analog input physical channels (`["Dev1/ai0", ...]`).
"""
ai_channels(device::Device) = ai_channels(device.name)
ai_channels(device::AbstractString) = _device_list(DAQmxGetDevAIPhysicalChans, device)

"""
    ao_channels(device) -> Vector{String}

The device's analog output physical channels.
"""
ao_channels(device::Device) = ao_channels(device.name)
ao_channels(device::AbstractString) = _device_list(DAQmxGetDevAOPhysicalChans, device)

"""
    di_lines(device) -> Vector{String}

The device's digital input lines (`["Dev1/port0/line0", ...]`).
"""
di_lines(device::Device) = di_lines(device.name)
di_lines(device::AbstractString) = _device_list(DAQmxGetDevDILines, device)

"""
    do_lines(device) -> Vector{String}

The device's digital output lines.
"""
do_lines(device::Device) = do_lines(device.name)
do_lines(device::AbstractString) = _device_list(DAQmxGetDevDOLines, device)

"""
    di_ports(device) -> Vector{String}

The device's digital input ports.
"""
di_ports(device::Device) = di_ports(device.name)
di_ports(device::AbstractString) = _device_list(DAQmxGetDevDIPorts, device)

"""
    do_ports(device) -> Vector{String}

The device's digital output ports.
"""
do_ports(device::Device) = do_ports(device.name)
do_ports(device::AbstractString) = _device_list(DAQmxGetDevDOPorts, device)

"""
    ci_channels(device) -> Vector{String}

The device's counter input channels (`["Dev1/ctr0", ...]`).
"""
ci_channels(device::Device) = ci_channels(device.name)
ci_channels(device::AbstractString) = _device_list(DAQmxGetDevCIPhysicalChans, device)

"""
    co_channels(device) -> Vector{String}

The device's counter output channels.
"""
co_channels(device::Device) = co_channels(device.name)
co_channels(device::AbstractString) = _device_list(DAQmxGetDevCOPhysicalChans, device)

"""
    terminals(device) -> Vector{String}

The device's terminals (`["/Dev1/PFI0", ...]`), for triggers, clocks and counter inputs.
"""
terminals(device::Device) = terminals(device.name)
terminals(device::AbstractString) = _device_list(DAQmxGetDevTerminals, device)

# A float64-array range property: NI answers NULL/0 with the number of elements, which come as min, max pairs.
function _get_ranges(get, device::AbstractString)
    name = String(device)
    n = get(name, C_NULL, UInt32(0))
    n < 0 && check_error(n)
    n == 0 && return Matrix{Float64}(undef, 0, 2)
    data = zeros(Float64, n)
    check_error(get(name, data, UInt32(n)))
    return collect(transpose(reshape(data, 2, n ÷ 2)))
end

"""
    ai_voltage_ranges(device) -> Matrix{Float64}

The device's analog input voltage ranges, one `[min max]` row each.
"""
ai_voltage_ranges(device::Device) = ai_voltage_ranges(device.name)
ai_voltage_ranges(device::AbstractString) = _get_ranges(DAQmxGetDevAIVoltageRngs, device)

"""
    ao_voltage_ranges(device) -> Matrix{Float64}

The device's analog output voltage ranges, one `[min max]` row each.
"""
ao_voltage_ranges(device::Device) = ao_voltage_ranges(device.name)
ao_voltage_ranges(device::AbstractString) = _get_ranges(DAQmxGetDevAOVoltageRngs, device)

"""
    ai_current_ranges(device) -> Matrix{Float64}

The device's analog input current ranges, one `[min max]` row each.
"""
ai_current_ranges(device::Device) = ai_current_ranges(device.name)
ai_current_ranges(device::AbstractString) = _get_ranges(DAQmxGetDevAICurrentRngs, device)

"""
    ao_current_ranges(device) -> Matrix{Float64}

The device's analog output current ranges, one `[min max]` row each.
"""
ao_current_ranges(device::Device) = ao_current_ranges(device.name)
ao_current_ranges(device::AbstractString) = _get_ranges(DAQmxGetDevAOCurrentRngs, device)

"""
    self_calibrate!(device)

Self-calibrate the device (`DAQmxSelfCal`).
"""
self_calibrate!(device::Device) = self_calibrate!(device.name)
function self_calibrate!(device::AbstractString)
    @check DAQmxSelfCal(String(device))
    return nothing
end

"""
    reset!(device)

Reset the device (`DAQmxResetDevice`): every task on it is aborted and its outputs return to their power-on state.
"""
reset!(device::Device) = reset!(device.name)
function reset!(device::AbstractString)
    @check DAQmxResetDevice(String(device))
    return nothing
end
