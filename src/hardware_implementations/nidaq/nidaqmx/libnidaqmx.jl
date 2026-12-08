# NI-DAQmx C API: one wrapper per function and every macro constant in NI's NIDAQmx.h.
#
# GENERATED FILE, do not edit. Regenerate with gen/nidaqmx/generator.jl (see that file).
#   header:   NIDAQmx.h, NI-DAQmx 26.8.0.49592-linux
#   sha256:   61b4bcb502c95ffb460acf9b6620178423ceecd5b826a7eff7489e3824dfbabd
#   Clang.jl: v0.19.3
#
# The raw names are NI's C names and are not exported from NIDAQmx. `libnidaq` is defined by the including
# module. NI's header is copyrighted and is not part of this repository.

to_c_type(t::Type) = t
to_c_type_pairs(va_list) = map(enumerate(to_c_type.(va_list))) do (ind, type)
    :(va_list[$ind]::$type)
end

# C's default argument promotions for arguments passed through `...` (the variadic wrappers below): an integer
# narrower than `int` goes as a 32-bit integer, a float as a double, a Julia Bool as a 32-bit 0 or 1 (NI's `bool32`),
# and a String as a NUL-terminated C string that `ccall` keeps alive for the call.
to_c_type(::Type{Bool}) = UInt32
to_c_type(::Type{Int8}) = Int32
to_c_type(::Type{Int16}) = Int32
to_c_type(::Type{UInt8}) = UInt32
to_c_type(::Type{UInt16}) = UInt32
to_c_type(::Type{Float32}) = Float64
to_c_type(::Type{String}) = Cstring


const int8 = Int8

const uInt8 = Cuchar

const int16 = Cshort

const uInt16 = Cushort

const int32 = Cint

const uInt32 = Cuint

const float32 = Cfloat

const float64 = Cdouble

const int64 = Clonglong

const uInt64 = Culonglong

struct CVITime
    data::NTuple{16, UInt8}
end

function Base.getproperty(x::Ptr{CVITime}, f::Symbol)
    f === :lsb && return Ptr{uInt64}(x + 0)
    f === :msb && return Ptr{int64}(x + 8)
    return getfield(x, f)
end

function Base.getproperty(x::CVITime, f::Symbol)
    r = Ref{CVITime}(x)
    ptr = Base.unsafe_convert(Ptr{CVITime}, r)
    fptr = getproperty(ptr, f)
    GC.@preserve r unsafe_load(fptr)
end

function Base.setproperty!(x::Ptr{CVITime}, f::Symbol, v)
    unsafe_store!(getproperty(x, f), v)
end

function Base.propertynames(x::CVITime, private::Bool = false)
    (:lsb, :msb, if private
            fieldnames(typeof(x))
        else
            ()
        end...)
end

struct CVIAbsoluteTime
    data::NTuple{16, UInt8}
end

function Base.getproperty(x::Ptr{CVIAbsoluteTime}, f::Symbol)
    f === :cviTime && return Ptr{CVITime}(x + 0)
    f === :u32Data && return Ptr{NTuple{4, uInt32}}(x + 0)
    return getfield(x, f)
end

function Base.getproperty(x::CVIAbsoluteTime, f::Symbol)
    r = Ref{CVIAbsoluteTime}(x)
    ptr = Base.unsafe_convert(Ptr{CVIAbsoluteTime}, r)
    fptr = getproperty(ptr, f)
    GC.@preserve r unsafe_load(fptr)
end

function Base.setproperty!(x::Ptr{CVIAbsoluteTime}, f::Symbol, v)
    unsafe_store!(getproperty(x, f), v)
end

function Base.propertynames(x::CVIAbsoluteTime, private::Bool = false)
    (:cviTime, :u32Data, if private
            fieldnames(typeof(x))
        else
            ()
        end...)
end

const bool32 = uInt32

const TaskHandle = Ptr{Cvoid}

const CalHandle = uInt32

function DAQmxLoadTask(taskName, taskHandle)
    @ccall libnidaq.DAQmxLoadTask(taskName::Ptr{Cchar}, taskHandle::Ptr{TaskHandle})::int32
end

function DAQmxCreateTask(taskName, taskHandle)
    @ccall libnidaq.DAQmxCreateTask(taskName::Ptr{Cchar}, taskHandle::Ptr{TaskHandle})::int32
end

function DAQmxAddGlobalChansToTask(taskHandle, channelNames)
    @ccall libnidaq.DAQmxAddGlobalChansToTask(taskHandle::TaskHandle, channelNames::Ptr{Cchar})::int32
end

function DAQmxStartTask(taskHandle)
    @ccall libnidaq.DAQmxStartTask(taskHandle::TaskHandle)::int32
end

function DAQmxStopTask(taskHandle)
    @ccall libnidaq.DAQmxStopTask(taskHandle::TaskHandle)::int32
end

function DAQmxClearTask(taskHandle)
    @ccall libnidaq.DAQmxClearTask(taskHandle::TaskHandle)::int32
end

function DAQmxWaitUntilTaskDone(taskHandle, timeToWait)
    @ccall libnidaq.DAQmxWaitUntilTaskDone(taskHandle::TaskHandle, timeToWait::float64)::int32
end

function DAQmxWaitForValidTimestamp(taskHandle, timestampEvent, timeout, timestamp)
    @ccall libnidaq.DAQmxWaitForValidTimestamp(taskHandle::TaskHandle, timestampEvent::int32, timeout::float64, timestamp::Ptr{CVIAbsoluteTime})::int32
end

function DAQmxIsTaskDone(taskHandle, isTaskDone)
    @ccall libnidaq.DAQmxIsTaskDone(taskHandle::TaskHandle, isTaskDone::Ptr{bool32})::int32
end

function DAQmxTaskControl(taskHandle, action)
    @ccall libnidaq.DAQmxTaskControl(taskHandle::TaskHandle, action::int32)::int32
end

function DAQmxGetNthTaskChannel(taskHandle, index, buffer, bufferSize)
    @ccall libnidaq.DAQmxGetNthTaskChannel(taskHandle::TaskHandle, index::uInt32, buffer::Ptr{Cchar}, bufferSize::int32)::int32
end

function DAQmxGetNthTaskDevice(taskHandle, index, buffer, bufferSize)
    @ccall libnidaq.DAQmxGetNthTaskDevice(taskHandle::TaskHandle, index::uInt32, buffer::Ptr{Cchar}, bufferSize::int32)::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetTaskAttribute(taskHandle, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetTaskAttribute(taskHandle::TaskHandle, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# typedef int32 ( CVICALLBACK * DAQmxEveryNSamplesEventCallbackPtr ) ( TaskHandle taskHandle , int32 everyNsamplesEventType , uInt32 nSamples , void * callbackData )
const DAQmxEveryNSamplesEventCallbackPtr = Ptr{Cvoid}

# typedef int32 ( CVICALLBACK * DAQmxDoneEventCallbackPtr ) ( TaskHandle taskHandle , int32 status , void * callbackData )
const DAQmxDoneEventCallbackPtr = Ptr{Cvoid}

# typedef int32 ( CVICALLBACK * DAQmxSignalEventCallbackPtr ) ( TaskHandle taskHandle , int32 signalID , void * callbackData )
const DAQmxSignalEventCallbackPtr = Ptr{Cvoid}

function DAQmxRegisterEveryNSamplesEvent(task, everyNsamplesEventType, nSamples, options, callbackFunction, callbackData)
    @ccall libnidaq.DAQmxRegisterEveryNSamplesEvent(task::TaskHandle, everyNsamplesEventType::int32, nSamples::uInt32, options::uInt32, callbackFunction::DAQmxEveryNSamplesEventCallbackPtr, callbackData::Ptr{Cvoid})::int32
end

function DAQmxRegisterDoneEvent(task, options, callbackFunction, callbackData)
    @ccall libnidaq.DAQmxRegisterDoneEvent(task::TaskHandle, options::uInt32, callbackFunction::DAQmxDoneEventCallbackPtr, callbackData::Ptr{Cvoid})::int32
end

function DAQmxRegisterSignalEvent(task, signalID, options, callbackFunction, callbackData)
    @ccall libnidaq.DAQmxRegisterSignalEvent(task::TaskHandle, signalID::int32, options::uInt32, callbackFunction::DAQmxSignalEventCallbackPtr, callbackData::Ptr{Cvoid})::int32
end

function DAQmxCreateAIVoltageChan(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, minVal, maxVal, units, customScaleName)
    @ccall libnidaq.DAQmxCreateAIVoltageChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, minVal::float64, maxVal::float64, units::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAICurrentChan(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, minVal, maxVal, units, shuntResistorLoc, extShuntResistorVal, customScaleName)
    @ccall libnidaq.DAQmxCreateAICurrentChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, minVal::float64, maxVal::float64, units::int32, shuntResistorLoc::int32, extShuntResistorVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIVoltageRMSChan(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, minVal, maxVal, units, customScaleName)
    @ccall libnidaq.DAQmxCreateAIVoltageRMSChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, minVal::float64, maxVal::float64, units::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAICurrentRMSChan(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, minVal, maxVal, units, shuntResistorLoc, extShuntResistorVal, customScaleName)
    @ccall libnidaq.DAQmxCreateAICurrentRMSChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, minVal::float64, maxVal::float64, units::int32, shuntResistorLoc::int32, extShuntResistorVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIThrmcplChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, thermocoupleType, cjcSource, cjcVal, cjcChannel)
    @ccall libnidaq.DAQmxCreateAIThrmcplChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, thermocoupleType::int32, cjcSource::int32, cjcVal::float64, cjcChannel::Ptr{Cchar})::int32
end

function DAQmxCreateAIRTDChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, rtdType, resistanceConfig, currentExcitSource, currentExcitVal, r0)
    @ccall libnidaq.DAQmxCreateAIRTDChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, rtdType::int32, resistanceConfig::int32, currentExcitSource::int32, currentExcitVal::float64, r0::float64)::int32
end

function DAQmxCreateAIThrmstrChanIex(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, resistanceConfig, currentExcitSource, currentExcitVal, a, b, c)
    @ccall libnidaq.DAQmxCreateAIThrmstrChanIex(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, resistanceConfig::int32, currentExcitSource::int32, currentExcitVal::float64, a::float64, b::float64, c::float64)::int32
end

function DAQmxCreateAIThrmstrChanVex(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, resistanceConfig, voltageExcitSource, voltageExcitVal, a, b, c, r1)
    @ccall libnidaq.DAQmxCreateAIThrmstrChanVex(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, resistanceConfig::int32, voltageExcitSource::int32, voltageExcitVal::float64, a::float64, b::float64, c::float64, r1::float64)::int32
end

function DAQmxCreateAIFreqVoltageChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, thresholdLevel, hysteresis, customScaleName)
    @ccall libnidaq.DAQmxCreateAIFreqVoltageChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, thresholdLevel::float64, hysteresis::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIResistanceChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, resistanceConfig, currentExcitSource, currentExcitVal, customScaleName)
    @ccall libnidaq.DAQmxCreateAIResistanceChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, resistanceConfig::int32, currentExcitSource::int32, currentExcitVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIStrainGageChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, strainConfig, voltageExcitSource, voltageExcitVal, gageFactor, initialBridgeVoltage, nominalGageResistance, poissonRatio, leadWireResistance, customScaleName)
    @ccall libnidaq.DAQmxCreateAIStrainGageChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, strainConfig::int32, voltageExcitSource::int32, voltageExcitVal::float64, gageFactor::float64, initialBridgeVoltage::float64, nominalGageResistance::float64, poissonRatio::float64, leadWireResistance::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIRosetteStrainGageChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, rosetteType, gageOrientation, rosetteMeasTypes, numRosetteMeasTypes, strainConfig, voltageExcitSource, voltageExcitVal, gageFactor, nominalGageResistance, poissonRatio, leadWireResistance)
    @ccall libnidaq.DAQmxCreateAIRosetteStrainGageChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, rosetteType::int32, gageOrientation::float64, rosetteMeasTypes::Ptr{int32}, numRosetteMeasTypes::uInt32, strainConfig::int32, voltageExcitSource::int32, voltageExcitVal::float64, gageFactor::float64, nominalGageResistance::float64, poissonRatio::float64, leadWireResistance::float64)::int32
end

function DAQmxCreateAIForceBridgeTwoPointLinChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, bridgeConfig, voltageExcitSource, voltageExcitVal, nominalBridgeResistance, firstElectricalVal, secondElectricalVal, electricalUnits, firstPhysicalVal, secondPhysicalVal, physicalUnits, customScaleName)
    @ccall libnidaq.DAQmxCreateAIForceBridgeTwoPointLinChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, bridgeConfig::int32, voltageExcitSource::int32, voltageExcitVal::float64, nominalBridgeResistance::float64, firstElectricalVal::float64, secondElectricalVal::float64, electricalUnits::int32, firstPhysicalVal::float64, secondPhysicalVal::float64, physicalUnits::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIForceBridgeTableChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, bridgeConfig, voltageExcitSource, voltageExcitVal, nominalBridgeResistance, electricalVals, numElectricalVals, electricalUnits, physicalVals, numPhysicalVals, physicalUnits, customScaleName)
    @ccall libnidaq.DAQmxCreateAIForceBridgeTableChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, bridgeConfig::int32, voltageExcitSource::int32, voltageExcitVal::float64, nominalBridgeResistance::float64, electricalVals::Ptr{float64}, numElectricalVals::uInt32, electricalUnits::int32, physicalVals::Ptr{float64}, numPhysicalVals::uInt32, physicalUnits::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIForceBridgePolynomialChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, bridgeConfig, voltageExcitSource, voltageExcitVal, nominalBridgeResistance, forwardCoeffs, numForwardCoeffs, reverseCoeffs, numReverseCoeffs, electricalUnits, physicalUnits, customScaleName)
    @ccall libnidaq.DAQmxCreateAIForceBridgePolynomialChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, bridgeConfig::int32, voltageExcitSource::int32, voltageExcitVal::float64, nominalBridgeResistance::float64, forwardCoeffs::Ptr{float64}, numForwardCoeffs::uInt32, reverseCoeffs::Ptr{float64}, numReverseCoeffs::uInt32, electricalUnits::int32, physicalUnits::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIPressureBridgeTwoPointLinChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, bridgeConfig, voltageExcitSource, voltageExcitVal, nominalBridgeResistance, firstElectricalVal, secondElectricalVal, electricalUnits, firstPhysicalVal, secondPhysicalVal, physicalUnits, customScaleName)
    @ccall libnidaq.DAQmxCreateAIPressureBridgeTwoPointLinChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, bridgeConfig::int32, voltageExcitSource::int32, voltageExcitVal::float64, nominalBridgeResistance::float64, firstElectricalVal::float64, secondElectricalVal::float64, electricalUnits::int32, firstPhysicalVal::float64, secondPhysicalVal::float64, physicalUnits::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIPressureBridgeTableChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, bridgeConfig, voltageExcitSource, voltageExcitVal, nominalBridgeResistance, electricalVals, numElectricalVals, electricalUnits, physicalVals, numPhysicalVals, physicalUnits, customScaleName)
    @ccall libnidaq.DAQmxCreateAIPressureBridgeTableChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, bridgeConfig::int32, voltageExcitSource::int32, voltageExcitVal::float64, nominalBridgeResistance::float64, electricalVals::Ptr{float64}, numElectricalVals::uInt32, electricalUnits::int32, physicalVals::Ptr{float64}, numPhysicalVals::uInt32, physicalUnits::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIPressureBridgePolynomialChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, bridgeConfig, voltageExcitSource, voltageExcitVal, nominalBridgeResistance, forwardCoeffs, numForwardCoeffs, reverseCoeffs, numReverseCoeffs, electricalUnits, physicalUnits, customScaleName)
    @ccall libnidaq.DAQmxCreateAIPressureBridgePolynomialChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, bridgeConfig::int32, voltageExcitSource::int32, voltageExcitVal::float64, nominalBridgeResistance::float64, forwardCoeffs::Ptr{float64}, numForwardCoeffs::uInt32, reverseCoeffs::Ptr{float64}, numReverseCoeffs::uInt32, electricalUnits::int32, physicalUnits::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAITorqueBridgeTwoPointLinChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, bridgeConfig, voltageExcitSource, voltageExcitVal, nominalBridgeResistance, firstElectricalVal, secondElectricalVal, electricalUnits, firstPhysicalVal, secondPhysicalVal, physicalUnits, customScaleName)
    @ccall libnidaq.DAQmxCreateAITorqueBridgeTwoPointLinChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, bridgeConfig::int32, voltageExcitSource::int32, voltageExcitVal::float64, nominalBridgeResistance::float64, firstElectricalVal::float64, secondElectricalVal::float64, electricalUnits::int32, firstPhysicalVal::float64, secondPhysicalVal::float64, physicalUnits::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAITorqueBridgeTableChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, bridgeConfig, voltageExcitSource, voltageExcitVal, nominalBridgeResistance, electricalVals, numElectricalVals, electricalUnits, physicalVals, numPhysicalVals, physicalUnits, customScaleName)
    @ccall libnidaq.DAQmxCreateAITorqueBridgeTableChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, bridgeConfig::int32, voltageExcitSource::int32, voltageExcitVal::float64, nominalBridgeResistance::float64, electricalVals::Ptr{float64}, numElectricalVals::uInt32, electricalUnits::int32, physicalVals::Ptr{float64}, numPhysicalVals::uInt32, physicalUnits::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAITorqueBridgePolynomialChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, bridgeConfig, voltageExcitSource, voltageExcitVal, nominalBridgeResistance, forwardCoeffs, numForwardCoeffs, reverseCoeffs, numReverseCoeffs, electricalUnits, physicalUnits, customScaleName)
    @ccall libnidaq.DAQmxCreateAITorqueBridgePolynomialChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, bridgeConfig::int32, voltageExcitSource::int32, voltageExcitVal::float64, nominalBridgeResistance::float64, forwardCoeffs::Ptr{float64}, numForwardCoeffs::uInt32, reverseCoeffs::Ptr{float64}, numReverseCoeffs::uInt32, electricalUnits::int32, physicalUnits::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIBridgeChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, bridgeConfig, voltageExcitSource, voltageExcitVal, nominalBridgeResistance, customScaleName)
    @ccall libnidaq.DAQmxCreateAIBridgeChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, bridgeConfig::int32, voltageExcitSource::int32, voltageExcitVal::float64, nominalBridgeResistance::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIVoltageChanWithExcit(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, minVal, maxVal, units, bridgeConfig, voltageExcitSource, voltageExcitVal, useExcitForScaling, customScaleName)
    @ccall libnidaq.DAQmxCreateAIVoltageChanWithExcit(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, minVal::float64, maxVal::float64, units::int32, bridgeConfig::int32, voltageExcitSource::int32, voltageExcitVal::float64, useExcitForScaling::bool32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAITempBuiltInSensorChan(taskHandle, physicalChannel, nameToAssignToChannel, units)
    @ccall libnidaq.DAQmxCreateAITempBuiltInSensorChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, units::int32)::int32
end

function DAQmxCreateAIAccelChan(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, minVal, maxVal, units, sensitivity, sensitivityUnits, currentExcitSource, currentExcitVal, customScaleName)
    @ccall libnidaq.DAQmxCreateAIAccelChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, minVal::float64, maxVal::float64, units::int32, sensitivity::float64, sensitivityUnits::int32, currentExcitSource::int32, currentExcitVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIVelocityIEPEChan(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, minVal, maxVal, units, sensitivity, sensitivityUnits, currentExcitSource, currentExcitVal, customScaleName)
    @ccall libnidaq.DAQmxCreateAIVelocityIEPEChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, minVal::float64, maxVal::float64, units::int32, sensitivity::float64, sensitivityUnits::int32, currentExcitSource::int32, currentExcitVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIForceIEPEChan(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, minVal, maxVal, units, sensitivity, sensitivityUnits, currentExcitSource, currentExcitVal, customScaleName)
    @ccall libnidaq.DAQmxCreateAIForceIEPEChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, minVal::float64, maxVal::float64, units::int32, sensitivity::float64, sensitivityUnits::int32, currentExcitSource::int32, currentExcitVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIMicrophoneChan(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, units, micSensitivity, maxSndPressLevel, currentExcitSource, currentExcitVal, customScaleName)
    @ccall libnidaq.DAQmxCreateAIMicrophoneChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, units::int32, micSensitivity::float64, maxSndPressLevel::float64, currentExcitSource::int32, currentExcitVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIChargeChan(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, minVal, maxVal, units, customScaleName)
    @ccall libnidaq.DAQmxCreateAIChargeChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, minVal::float64, maxVal::float64, units::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIAccelChargeChan(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, minVal, maxVal, units, sensitivity, sensitivityUnits, customScaleName)
    @ccall libnidaq.DAQmxCreateAIAccelChargeChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, minVal::float64, maxVal::float64, units::int32, sensitivity::float64, sensitivityUnits::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIAccel4WireDCVoltageChan(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, minVal, maxVal, units, sensitivity, sensitivityUnits, voltageExcitSource, voltageExcitVal, useExcitForScaling, customScaleName)
    @ccall libnidaq.DAQmxCreateAIAccel4WireDCVoltageChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, minVal::float64, maxVal::float64, units::int32, sensitivity::float64, sensitivityUnits::int32, voltageExcitSource::int32, voltageExcitVal::float64, useExcitForScaling::bool32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIPosLVDTChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, sensitivity, sensitivityUnits, voltageExcitSource, voltageExcitVal, voltageExcitFreq, ACExcitWireMode, customScaleName)
    @ccall libnidaq.DAQmxCreateAIPosLVDTChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, sensitivity::float64, sensitivityUnits::int32, voltageExcitSource::int32, voltageExcitVal::float64, voltageExcitFreq::float64, ACExcitWireMode::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIPosRVDTChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, sensitivity, sensitivityUnits, voltageExcitSource, voltageExcitVal, voltageExcitFreq, ACExcitWireMode, customScaleName)
    @ccall libnidaq.DAQmxCreateAIPosRVDTChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, sensitivity::float64, sensitivityUnits::int32, voltageExcitSource::int32, voltageExcitVal::float64, voltageExcitFreq::float64, ACExcitWireMode::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIPosEddyCurrProxProbeChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, sensitivity, sensitivityUnits, customScaleName)
    @ccall libnidaq.DAQmxCreateAIPosEddyCurrProxProbeChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, sensitivity::float64, sensitivityUnits::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAIDeviceTempChan(taskHandle, physicalChannel, nameToAssignToChannel, units)
    @ccall libnidaq.DAQmxCreateAIDeviceTempChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, units::int32)::int32
end

function DAQmxCreateTEDSAIVoltageChan(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, minVal, maxVal, units, customScaleName)
    @ccall libnidaq.DAQmxCreateTEDSAIVoltageChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, minVal::float64, maxVal::float64, units::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateTEDSAICurrentChan(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, minVal, maxVal, units, shuntResistorLoc, extShuntResistorVal, customScaleName)
    @ccall libnidaq.DAQmxCreateTEDSAICurrentChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, minVal::float64, maxVal::float64, units::int32, shuntResistorLoc::int32, extShuntResistorVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateTEDSAIThrmcplChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, cjcSource, cjcVal, cjcChannel)
    @ccall libnidaq.DAQmxCreateTEDSAIThrmcplChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, cjcSource::int32, cjcVal::float64, cjcChannel::Ptr{Cchar})::int32
end

function DAQmxCreateTEDSAIRTDChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, resistanceConfig, currentExcitSource, currentExcitVal)
    @ccall libnidaq.DAQmxCreateTEDSAIRTDChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, resistanceConfig::int32, currentExcitSource::int32, currentExcitVal::float64)::int32
end

function DAQmxCreateTEDSAIThrmstrChanIex(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, resistanceConfig, currentExcitSource, currentExcitVal)
    @ccall libnidaq.DAQmxCreateTEDSAIThrmstrChanIex(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, resistanceConfig::int32, currentExcitSource::int32, currentExcitVal::float64)::int32
end

function DAQmxCreateTEDSAIThrmstrChanVex(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, resistanceConfig, voltageExcitSource, voltageExcitVal, r1)
    @ccall libnidaq.DAQmxCreateTEDSAIThrmstrChanVex(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, resistanceConfig::int32, voltageExcitSource::int32, voltageExcitVal::float64, r1::float64)::int32
end

function DAQmxCreateTEDSAIResistanceChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, resistanceConfig, currentExcitSource, currentExcitVal, customScaleName)
    @ccall libnidaq.DAQmxCreateTEDSAIResistanceChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, resistanceConfig::int32, currentExcitSource::int32, currentExcitVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateTEDSAIStrainGageChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, voltageExcitSource, voltageExcitVal, initialBridgeVoltage, leadWireResistance, customScaleName)
    @ccall libnidaq.DAQmxCreateTEDSAIStrainGageChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, voltageExcitSource::int32, voltageExcitVal::float64, initialBridgeVoltage::float64, leadWireResistance::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateTEDSAIForceBridgeChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, voltageExcitSource, voltageExcitVal, customScaleName)
    @ccall libnidaq.DAQmxCreateTEDSAIForceBridgeChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, voltageExcitSource::int32, voltageExcitVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateTEDSAIPressureBridgeChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, voltageExcitSource, voltageExcitVal, customScaleName)
    @ccall libnidaq.DAQmxCreateTEDSAIPressureBridgeChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, voltageExcitSource::int32, voltageExcitVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateTEDSAITorqueBridgeChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, voltageExcitSource, voltageExcitVal, customScaleName)
    @ccall libnidaq.DAQmxCreateTEDSAITorqueBridgeChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, voltageExcitSource::int32, voltageExcitVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateTEDSAIBridgeChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, voltageExcitSource, voltageExcitVal, customScaleName)
    @ccall libnidaq.DAQmxCreateTEDSAIBridgeChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, voltageExcitSource::int32, voltageExcitVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateTEDSAIVoltageChanWithExcit(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, minVal, maxVal, units, voltageExcitSource, voltageExcitVal, customScaleName)
    @ccall libnidaq.DAQmxCreateTEDSAIVoltageChanWithExcit(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, minVal::float64, maxVal::float64, units::int32, voltageExcitSource::int32, voltageExcitVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateTEDSAIAccelChan(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, minVal, maxVal, units, currentExcitSource, currentExcitVal, customScaleName)
    @ccall libnidaq.DAQmxCreateTEDSAIAccelChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, minVal::float64, maxVal::float64, units::int32, currentExcitSource::int32, currentExcitVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateTEDSAIForceIEPEChan(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, minVal, maxVal, units, currentExcitSource, currentExcitVal, customScaleName)
    @ccall libnidaq.DAQmxCreateTEDSAIForceIEPEChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, minVal::float64, maxVal::float64, units::int32, currentExcitSource::int32, currentExcitVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateTEDSAIMicrophoneChan(taskHandle, physicalChannel, nameToAssignToChannel, terminalConfig, units, maxSndPressLevel, currentExcitSource, currentExcitVal, customScaleName)
    @ccall libnidaq.DAQmxCreateTEDSAIMicrophoneChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, units::int32, maxSndPressLevel::float64, currentExcitSource::int32, currentExcitVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateTEDSAIPosLVDTChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, voltageExcitSource, voltageExcitVal, voltageExcitFreq, ACExcitWireMode, customScaleName)
    @ccall libnidaq.DAQmxCreateTEDSAIPosLVDTChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, voltageExcitSource::int32, voltageExcitVal::float64, voltageExcitFreq::float64, ACExcitWireMode::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateTEDSAIPosRVDTChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, voltageExcitSource, voltageExcitVal, voltageExcitFreq, ACExcitWireMode, customScaleName)
    @ccall libnidaq.DAQmxCreateTEDSAIPosRVDTChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, voltageExcitSource::int32, voltageExcitVal::float64, voltageExcitFreq::float64, ACExcitWireMode::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAOVoltageChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, customScaleName)
    @ccall libnidaq.DAQmxCreateAOVoltageChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAOCurrentChan(taskHandle, physicalChannel, nameToAssignToChannel, minVal, maxVal, units, customScaleName)
    @ccall libnidaq.DAQmxCreateAOCurrentChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateAOFuncGenChan(taskHandle, physicalChannel, nameToAssignToChannel, type, freq, amplitude, offset)
    @ccall libnidaq.DAQmxCreateAOFuncGenChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, type::int32, freq::float64, amplitude::float64, offset::float64)::int32
end

function DAQmxCreateDIChan(taskHandle, lines, nameToAssignToLines, lineGrouping)
    @ccall libnidaq.DAQmxCreateDIChan(taskHandle::TaskHandle, lines::Ptr{Cchar}, nameToAssignToLines::Ptr{Cchar}, lineGrouping::int32)::int32
end

function DAQmxCreateDOChan(taskHandle, lines, nameToAssignToLines, lineGrouping)
    @ccall libnidaq.DAQmxCreateDOChan(taskHandle::TaskHandle, lines::Ptr{Cchar}, nameToAssignToLines::Ptr{Cchar}, lineGrouping::int32)::int32
end

function DAQmxCreateCIFreqChan(taskHandle, counter, nameToAssignToChannel, minVal, maxVal, units, edge, measMethod, measTime, divisor, customScaleName)
    @ccall libnidaq.DAQmxCreateCIFreqChan(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, edge::int32, measMethod::int32, measTime::float64, divisor::uInt32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateCIPeriodChan(taskHandle, counter, nameToAssignToChannel, minVal, maxVal, units, edge, measMethod, measTime, divisor, customScaleName)
    @ccall libnidaq.DAQmxCreateCIPeriodChan(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, edge::int32, measMethod::int32, measTime::float64, divisor::uInt32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateCICountEdgesChan(taskHandle, counter, nameToAssignToChannel, edge, initialCount, countDirection)
    @ccall libnidaq.DAQmxCreateCICountEdgesChan(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, edge::int32, initialCount::uInt32, countDirection::int32)::int32
end

function DAQmxCreateCIDutyCycleChan(taskHandle, counter, nameToAssignToChannel, minFreq, maxFreq, edge, customScaleName)
    @ccall libnidaq.DAQmxCreateCIDutyCycleChan(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minFreq::float64, maxFreq::float64, edge::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateCIPulseWidthChan(taskHandle, counter, nameToAssignToChannel, minVal, maxVal, units, startingEdge, customScaleName)
    @ccall libnidaq.DAQmxCreateCIPulseWidthChan(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, startingEdge::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateCISemiPeriodChan(taskHandle, counter, nameToAssignToChannel, minVal, maxVal, units, customScaleName)
    @ccall libnidaq.DAQmxCreateCISemiPeriodChan(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateCITwoEdgeSepChan(taskHandle, counter, nameToAssignToChannel, minVal, maxVal, units, firstEdge, secondEdge, customScaleName)
    @ccall libnidaq.DAQmxCreateCITwoEdgeSepChan(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32, firstEdge::int32, secondEdge::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateCIPulseChanFreq(taskHandle, counter, nameToAssignToChannel, minVal, maxVal, units)
    @ccall libnidaq.DAQmxCreateCIPulseChanFreq(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32)::int32
end

function DAQmxCreateCIPulseChanTime(taskHandle, counter, nameToAssignToChannel, minVal, maxVal, units)
    @ccall libnidaq.DAQmxCreateCIPulseChanTime(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, units::int32)::int32
end

function DAQmxCreateCIPulseChanTicks(taskHandle, counter, nameToAssignToChannel, sourceTerminal, minVal, maxVal)
    @ccall libnidaq.DAQmxCreateCIPulseChanTicks(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, sourceTerminal::Ptr{Cchar}, minVal::float64, maxVal::float64)::int32
end

function DAQmxCreateCILinEncoderChan(taskHandle, counter, nameToAssignToChannel, decodingType, ZidxEnable, ZidxVal, ZidxPhase, units, distPerPulse, initialPos, customScaleName)
    @ccall libnidaq.DAQmxCreateCILinEncoderChan(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, decodingType::int32, ZidxEnable::bool32, ZidxVal::float64, ZidxPhase::int32, units::int32, distPerPulse::float64, initialPos::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateCIAngEncoderChan(taskHandle, counter, nameToAssignToChannel, decodingType, ZidxEnable, ZidxVal, ZidxPhase, units, pulsesPerRev, initialAngle, customScaleName)
    @ccall libnidaq.DAQmxCreateCIAngEncoderChan(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, decodingType::int32, ZidxEnable::bool32, ZidxVal::float64, ZidxPhase::int32, units::int32, pulsesPerRev::uInt32, initialAngle::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateCILinVelocityChan(taskHandle, counter, nameToAssignToChannel, minVal, maxVal, decodingType, units, distPerPulse, customScaleName)
    @ccall libnidaq.DAQmxCreateCILinVelocityChan(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, decodingType::int32, units::int32, distPerPulse::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateCIAngVelocityChan(taskHandle, counter, nameToAssignToChannel, minVal, maxVal, decodingType, units, pulsesPerRev, customScaleName)
    @ccall libnidaq.DAQmxCreateCIAngVelocityChan(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, minVal::float64, maxVal::float64, decodingType::int32, units::int32, pulsesPerRev::uInt32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateCIGPSTimestampChan(taskHandle, counter, nameToAssignToChannel, units, syncMethod, customScaleName)
    @ccall libnidaq.DAQmxCreateCIGPSTimestampChan(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, units::int32, syncMethod::int32, customScaleName::Ptr{Cchar})::int32
end

function DAQmxCreateCOPulseChanFreq(taskHandle, counter, nameToAssignToChannel, units, idleState, initialDelay, freq, dutyCycle)
    @ccall libnidaq.DAQmxCreateCOPulseChanFreq(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, units::int32, idleState::int32, initialDelay::float64, freq::float64, dutyCycle::float64)::int32
end

function DAQmxCreateCOPulseChanTime(taskHandle, counter, nameToAssignToChannel, units, idleState, initialDelay, lowTime, highTime)
    @ccall libnidaq.DAQmxCreateCOPulseChanTime(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, units::int32, idleState::int32, initialDelay::float64, lowTime::float64, highTime::float64)::int32
end

function DAQmxCreateCOPulseChanTicks(taskHandle, counter, nameToAssignToChannel, sourceTerminal, idleState, initialDelay, lowTicks, highTicks)
    @ccall libnidaq.DAQmxCreateCOPulseChanTicks(taskHandle::TaskHandle, counter::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, sourceTerminal::Ptr{Cchar}, idleState::int32, initialDelay::int32, lowTicks::int32, highTicks::int32)::int32
end

function DAQmxCreateAIPowerChan(taskHandle, physicalChannel, nameToAssignToChannel, voltageSetpoint, currentSetpoint, outputEnable)
    @ccall libnidaq.DAQmxCreateAIPowerChan(taskHandle::TaskHandle, physicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, voltageSetpoint::float64, currentSetpoint::float64, outputEnable::bool32)::int32
end

function DAQmxCreateAICalculatedPowerChan(taskHandle, voltagePhysicalChannel, currentPhysicalChannel, nameToAssignToChannel, terminalConfig, voltageMinVal, voltageMaxVal, currentMinVal, currentMaxVal, units, shuntResistorLoc, extShuntResistorVal, customScaleName)
    @ccall libnidaq.DAQmxCreateAICalculatedPowerChan(taskHandle::TaskHandle, voltagePhysicalChannel::Ptr{Cchar}, currentPhysicalChannel::Ptr{Cchar}, nameToAssignToChannel::Ptr{Cchar}, terminalConfig::int32, voltageMinVal::float64, voltageMaxVal::float64, currentMinVal::float64, currentMaxVal::float64, units::int32, shuntResistorLoc::int32, extShuntResistorVal::float64, customScaleName::Ptr{Cchar})::int32
end

function DAQmxGetAIChanCalCalDate(taskHandle, channelName, year, month, day, hour, minute)
    @ccall libnidaq.DAQmxGetAIChanCalCalDate(taskHandle::TaskHandle, channelName::Ptr{Cchar}, year::Ptr{uInt32}, month::Ptr{uInt32}, day::Ptr{uInt32}, hour::Ptr{uInt32}, minute::Ptr{uInt32})::int32
end

function DAQmxSetAIChanCalCalDate(taskHandle, channelName, year, month, day, hour, minute)
    @ccall libnidaq.DAQmxSetAIChanCalCalDate(taskHandle::TaskHandle, channelName::Ptr{Cchar}, year::uInt32, month::uInt32, day::uInt32, hour::uInt32, minute::uInt32)::int32
end

function DAQmxGetAIChanCalExpDate(taskHandle, channelName, year, month, day, hour, minute)
    @ccall libnidaq.DAQmxGetAIChanCalExpDate(taskHandle::TaskHandle, channelName::Ptr{Cchar}, year::Ptr{uInt32}, month::Ptr{uInt32}, day::Ptr{uInt32}, hour::Ptr{uInt32}, minute::Ptr{uInt32})::int32
end

function DAQmxSetAIChanCalExpDate(taskHandle, channelName, year, month, day, hour, minute)
    @ccall libnidaq.DAQmxSetAIChanCalExpDate(taskHandle::TaskHandle, channelName::Ptr{Cchar}, year::uInt32, month::uInt32, day::uInt32, hour::uInt32, minute::uInt32)::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetChanAttribute(taskHandle, channel, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetChanAttribute(taskHandle::TaskHandle, channel::Ptr{Cchar}, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetChanAttribute(taskHandle, channel, attribute, va_list...)
        :(@ccall(libnidaq.DAQmxSetChanAttribute(taskHandle::TaskHandle, channel::Ptr{Cchar}, attribute::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxResetChanAttribute(taskHandle, channel, attribute)
    @ccall libnidaq.DAQmxResetChanAttribute(taskHandle::TaskHandle, channel::Ptr{Cchar}, attribute::int32)::int32
end

function DAQmxCfgSampClkTiming(taskHandle, source, rate, activeEdge, sampleMode, sampsPerChan)
    @ccall libnidaq.DAQmxCfgSampClkTiming(taskHandle::TaskHandle, source::Ptr{Cchar}, rate::float64, activeEdge::int32, sampleMode::int32, sampsPerChan::uInt64)::int32
end

function DAQmxCfgHandshakingTiming(taskHandle, sampleMode, sampsPerChan)
    @ccall libnidaq.DAQmxCfgHandshakingTiming(taskHandle::TaskHandle, sampleMode::int32, sampsPerChan::uInt64)::int32
end

function DAQmxCfgBurstHandshakingTimingImportClock(taskHandle, sampleMode, sampsPerChan, sampleClkRate, sampleClkSrc, sampleClkActiveEdge, pauseWhen, readyEventActiveLevel)
    @ccall libnidaq.DAQmxCfgBurstHandshakingTimingImportClock(taskHandle::TaskHandle, sampleMode::int32, sampsPerChan::uInt64, sampleClkRate::float64, sampleClkSrc::Ptr{Cchar}, sampleClkActiveEdge::int32, pauseWhen::int32, readyEventActiveLevel::int32)::int32
end

function DAQmxCfgBurstHandshakingTimingExportClock(taskHandle, sampleMode, sampsPerChan, sampleClkRate, sampleClkOutpTerm, sampleClkPulsePolarity, pauseWhen, readyEventActiveLevel)
    @ccall libnidaq.DAQmxCfgBurstHandshakingTimingExportClock(taskHandle::TaskHandle, sampleMode::int32, sampsPerChan::uInt64, sampleClkRate::float64, sampleClkOutpTerm::Ptr{Cchar}, sampleClkPulsePolarity::int32, pauseWhen::int32, readyEventActiveLevel::int32)::int32
end

function DAQmxCfgChangeDetectionTiming(taskHandle, risingEdgeChan, fallingEdgeChan, sampleMode, sampsPerChan)
    @ccall libnidaq.DAQmxCfgChangeDetectionTiming(taskHandle::TaskHandle, risingEdgeChan::Ptr{Cchar}, fallingEdgeChan::Ptr{Cchar}, sampleMode::int32, sampsPerChan::uInt64)::int32
end

function DAQmxCfgImplicitTiming(taskHandle, sampleMode, sampsPerChan)
    @ccall libnidaq.DAQmxCfgImplicitTiming(taskHandle::TaskHandle, sampleMode::int32, sampsPerChan::uInt64)::int32
end

function DAQmxCfgPipelinedSampClkTiming(taskHandle, source, rate, activeEdge, sampleMode, sampsPerChan)
    @ccall libnidaq.DAQmxCfgPipelinedSampClkTiming(taskHandle::TaskHandle, source::Ptr{Cchar}, rate::float64, activeEdge::int32, sampleMode::int32, sampsPerChan::uInt64)::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetTimingAttribute(taskHandle, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetTimingAttribute(taskHandle::TaskHandle, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetTimingAttribute(taskHandle, attribute, va_list...)
        :(@ccall(libnidaq.DAQmxSetTimingAttribute(taskHandle::TaskHandle, attribute::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxResetTimingAttribute(taskHandle, attribute)
    @ccall libnidaq.DAQmxResetTimingAttribute(taskHandle::TaskHandle, attribute::int32)::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetTimingAttributeEx(taskHandle, deviceNames, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetTimingAttributeEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetTimingAttributeEx(taskHandle, deviceNames, attribute, va_list...)
        :(@ccall(libnidaq.DAQmxSetTimingAttributeEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, attribute::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxResetTimingAttributeEx(taskHandle, deviceNames, attribute)
    @ccall libnidaq.DAQmxResetTimingAttributeEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, attribute::int32)::int32
end

function DAQmxDisableStartTrig(taskHandle)
    @ccall libnidaq.DAQmxDisableStartTrig(taskHandle::TaskHandle)::int32
end

function DAQmxCfgDigEdgeStartTrig(taskHandle, triggerSource, triggerEdge)
    @ccall libnidaq.DAQmxCfgDigEdgeStartTrig(taskHandle::TaskHandle, triggerSource::Ptr{Cchar}, triggerEdge::int32)::int32
end

function DAQmxCfgAnlgEdgeStartTrig(taskHandle, triggerSource, triggerSlope, triggerLevel)
    @ccall libnidaq.DAQmxCfgAnlgEdgeStartTrig(taskHandle::TaskHandle, triggerSource::Ptr{Cchar}, triggerSlope::int32, triggerLevel::float64)::int32
end

function DAQmxCfgAnlgMultiEdgeStartTrig(taskHandle, triggerSources, triggerSlopeArray, triggerLevelArray, arraySize)
    @ccall libnidaq.DAQmxCfgAnlgMultiEdgeStartTrig(taskHandle::TaskHandle, triggerSources::Ptr{Cchar}, triggerSlopeArray::Ptr{int32}, triggerLevelArray::Ptr{float64}, arraySize::uInt32)::int32
end

function DAQmxCfgAnlgWindowStartTrig(taskHandle, triggerSource, triggerWhen, windowTop, windowBottom)
    @ccall libnidaq.DAQmxCfgAnlgWindowStartTrig(taskHandle::TaskHandle, triggerSource::Ptr{Cchar}, triggerWhen::int32, windowTop::float64, windowBottom::float64)::int32
end

function DAQmxCfgTimeStartTrig(taskHandle, when, timescale)
    @ccall libnidaq.DAQmxCfgTimeStartTrig(taskHandle::TaskHandle, when::CVIAbsoluteTime, timescale::int32)::int32
end

function DAQmxCfgDigPatternStartTrig(taskHandle, triggerSource, triggerPattern, triggerWhen)
    @ccall libnidaq.DAQmxCfgDigPatternStartTrig(taskHandle::TaskHandle, triggerSource::Ptr{Cchar}, triggerPattern::Ptr{Cchar}, triggerWhen::int32)::int32
end

function DAQmxDisableRefTrig(taskHandle)
    @ccall libnidaq.DAQmxDisableRefTrig(taskHandle::TaskHandle)::int32
end

function DAQmxCfgDigEdgeRefTrig(taskHandle, triggerSource, triggerEdge, pretriggerSamples)
    @ccall libnidaq.DAQmxCfgDigEdgeRefTrig(taskHandle::TaskHandle, triggerSource::Ptr{Cchar}, triggerEdge::int32, pretriggerSamples::uInt32)::int32
end

function DAQmxCfgAnlgEdgeRefTrig(taskHandle, triggerSource, triggerSlope, triggerLevel, pretriggerSamples)
    @ccall libnidaq.DAQmxCfgAnlgEdgeRefTrig(taskHandle::TaskHandle, triggerSource::Ptr{Cchar}, triggerSlope::int32, triggerLevel::float64, pretriggerSamples::uInt32)::int32
end

function DAQmxCfgAnlgMultiEdgeRefTrig(taskHandle, triggerSources, triggerSlopeArray, triggerLevelArray, pretriggerSamples, arraySize)
    @ccall libnidaq.DAQmxCfgAnlgMultiEdgeRefTrig(taskHandle::TaskHandle, triggerSources::Ptr{Cchar}, triggerSlopeArray::Ptr{int32}, triggerLevelArray::Ptr{float64}, pretriggerSamples::uInt32, arraySize::uInt32)::int32
end

function DAQmxCfgAnlgMultiEdgeRefTrigEx(taskHandle, triggerSources, triggerSlopeArray, triggerLevelArray, arraySize, pretriggerSamples)
    @ccall libnidaq.DAQmxCfgAnlgMultiEdgeRefTrigEx(taskHandle::TaskHandle, triggerSources::Ptr{Cchar}, triggerSlopeArray::Ptr{int32}, triggerLevelArray::Ptr{float64}, arraySize::uInt32, pretriggerSamples::uInt32)::int32
end

function DAQmxCfgAnlgWindowRefTrig(taskHandle, triggerSource, triggerWhen, windowTop, windowBottom, pretriggerSamples)
    @ccall libnidaq.DAQmxCfgAnlgWindowRefTrig(taskHandle::TaskHandle, triggerSource::Ptr{Cchar}, triggerWhen::int32, windowTop::float64, windowBottom::float64, pretriggerSamples::uInt32)::int32
end

function DAQmxCfgDigPatternRefTrig(taskHandle, triggerSource, triggerPattern, triggerWhen, pretriggerSamples)
    @ccall libnidaq.DAQmxCfgDigPatternRefTrig(taskHandle::TaskHandle, triggerSource::Ptr{Cchar}, triggerPattern::Ptr{Cchar}, triggerWhen::int32, pretriggerSamples::uInt32)::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetTrigAttribute(taskHandle, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetTrigAttribute(taskHandle::TaskHandle, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetTrigAttribute(taskHandle, attribute, va_list...)
        :(@ccall(libnidaq.DAQmxSetTrigAttribute(taskHandle::TaskHandle, attribute::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxResetTrigAttribute(taskHandle, attribute)
    @ccall libnidaq.DAQmxResetTrigAttribute(taskHandle::TaskHandle, attribute::int32)::int32
end

function DAQmxReadAnalogF64(taskHandle, numSampsPerChan, timeout, fillMode, readArray, arraySizeInSamps, sampsPerChanRead, reserved)
    @ccall libnidaq.DAQmxReadAnalogF64(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, fillMode::bool32, readArray::Ptr{float64}, arraySizeInSamps::uInt32, sampsPerChanRead::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadAnalogScalarF64(taskHandle, timeout, value, reserved)
    @ccall libnidaq.DAQmxReadAnalogScalarF64(taskHandle::TaskHandle, timeout::float64, value::Ptr{float64}, reserved::Ptr{bool32})::int32
end

function DAQmxReadBinaryI16(taskHandle, numSampsPerChan, timeout, fillMode, readArray, arraySizeInSamps, sampsPerChanRead, reserved)
    @ccall libnidaq.DAQmxReadBinaryI16(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, fillMode::bool32, readArray::Ptr{int16}, arraySizeInSamps::uInt32, sampsPerChanRead::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadBinaryU16(taskHandle, numSampsPerChan, timeout, fillMode, readArray, arraySizeInSamps, sampsPerChanRead, reserved)
    @ccall libnidaq.DAQmxReadBinaryU16(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, fillMode::bool32, readArray::Ptr{uInt16}, arraySizeInSamps::uInt32, sampsPerChanRead::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadBinaryI32(taskHandle, numSampsPerChan, timeout, fillMode, readArray, arraySizeInSamps, sampsPerChanRead, reserved)
    @ccall libnidaq.DAQmxReadBinaryI32(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, fillMode::bool32, readArray::Ptr{int32}, arraySizeInSamps::uInt32, sampsPerChanRead::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadBinaryU32(taskHandle, numSampsPerChan, timeout, fillMode, readArray, arraySizeInSamps, sampsPerChanRead, reserved)
    @ccall libnidaq.DAQmxReadBinaryU32(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, fillMode::bool32, readArray::Ptr{uInt32}, arraySizeInSamps::uInt32, sampsPerChanRead::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadDigitalU8(taskHandle, numSampsPerChan, timeout, fillMode, readArray, arraySizeInSamps, sampsPerChanRead, reserved)
    @ccall libnidaq.DAQmxReadDigitalU8(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, fillMode::bool32, readArray::Ptr{uInt8}, arraySizeInSamps::uInt32, sampsPerChanRead::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadDigitalU16(taskHandle, numSampsPerChan, timeout, fillMode, readArray, arraySizeInSamps, sampsPerChanRead, reserved)
    @ccall libnidaq.DAQmxReadDigitalU16(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, fillMode::bool32, readArray::Ptr{uInt16}, arraySizeInSamps::uInt32, sampsPerChanRead::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadDigitalU32(taskHandle, numSampsPerChan, timeout, fillMode, readArray, arraySizeInSamps, sampsPerChanRead, reserved)
    @ccall libnidaq.DAQmxReadDigitalU32(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, fillMode::bool32, readArray::Ptr{uInt32}, arraySizeInSamps::uInt32, sampsPerChanRead::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadDigitalScalarU32(taskHandle, timeout, value, reserved)
    @ccall libnidaq.DAQmxReadDigitalScalarU32(taskHandle::TaskHandle, timeout::float64, value::Ptr{uInt32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadDigitalLines(taskHandle, numSampsPerChan, timeout, fillMode, readArray, arraySizeInBytes, sampsPerChanRead, numBytesPerSamp, reserved)
    @ccall libnidaq.DAQmxReadDigitalLines(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, fillMode::bool32, readArray::Ptr{uInt8}, arraySizeInBytes::uInt32, sampsPerChanRead::Ptr{int32}, numBytesPerSamp::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadCounterF64(taskHandle, numSampsPerChan, timeout, readArray, arraySizeInSamps, sampsPerChanRead, reserved)
    @ccall libnidaq.DAQmxReadCounterF64(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, readArray::Ptr{float64}, arraySizeInSamps::uInt32, sampsPerChanRead::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadCounterU32(taskHandle, numSampsPerChan, timeout, readArray, arraySizeInSamps, sampsPerChanRead, reserved)
    @ccall libnidaq.DAQmxReadCounterU32(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, readArray::Ptr{uInt32}, arraySizeInSamps::uInt32, sampsPerChanRead::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadCounterF64Ex(taskHandle, numSampsPerChan, timeout, fillMode, readArray, arraySizeInSamps, sampsPerChanRead, reserved)
    @ccall libnidaq.DAQmxReadCounterF64Ex(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, fillMode::bool32, readArray::Ptr{float64}, arraySizeInSamps::uInt32, sampsPerChanRead::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadCounterU32Ex(taskHandle, numSampsPerChan, timeout, fillMode, readArray, arraySizeInSamps, sampsPerChanRead, reserved)
    @ccall libnidaq.DAQmxReadCounterU32Ex(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, fillMode::bool32, readArray::Ptr{uInt32}, arraySizeInSamps::uInt32, sampsPerChanRead::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadCounterScalarF64(taskHandle, timeout, value, reserved)
    @ccall libnidaq.DAQmxReadCounterScalarF64(taskHandle::TaskHandle, timeout::float64, value::Ptr{float64}, reserved::Ptr{bool32})::int32
end

function DAQmxReadCounterScalarU32(taskHandle, timeout, value, reserved)
    @ccall libnidaq.DAQmxReadCounterScalarU32(taskHandle::TaskHandle, timeout::float64, value::Ptr{uInt32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadPowerF64(taskHandle, numSampsPerChan, timeout, fillMode, readArrayVoltage, readArrayCurrent, arraySizeInSamps, sampsPerChanRead, reserved)
    @ccall libnidaq.DAQmxReadPowerF64(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, fillMode::bool32, readArrayVoltage::Ptr{float64}, readArrayCurrent::Ptr{float64}, arraySizeInSamps::uInt32, sampsPerChanRead::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadPowerBinaryI16(taskHandle, numSampsPerChan, timeout, fillMode, readArrayVoltage, readArrayCurrent, arraySizeInSamps, sampsPerChanRead, reserved)
    @ccall libnidaq.DAQmxReadPowerBinaryI16(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, fillMode::bool32, readArrayVoltage::Ptr{int16}, readArrayCurrent::Ptr{int16}, arraySizeInSamps::uInt32, sampsPerChanRead::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadPowerScalarF64(taskHandle, timeout, voltage, current, reserved)
    @ccall libnidaq.DAQmxReadPowerScalarF64(taskHandle::TaskHandle, timeout::float64, voltage::Ptr{float64}, current::Ptr{float64}, reserved::Ptr{bool32})::int32
end

function DAQmxReadCtrFreq(taskHandle, numSampsPerChan, timeout, interleaved, readArrayFrequency, readArrayDutyCycle, arraySizeInSamps, sampsPerChanRead, reserved)
    @ccall libnidaq.DAQmxReadCtrFreq(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, interleaved::bool32, readArrayFrequency::Ptr{float64}, readArrayDutyCycle::Ptr{float64}, arraySizeInSamps::uInt32, sampsPerChanRead::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadCtrTime(taskHandle, numSampsPerChan, timeout, interleaved, readArrayHighTime, readArrayLowTime, arraySizeInSamps, sampsPerChanRead, reserved)
    @ccall libnidaq.DAQmxReadCtrTime(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, interleaved::bool32, readArrayHighTime::Ptr{float64}, readArrayLowTime::Ptr{float64}, arraySizeInSamps::uInt32, sampsPerChanRead::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadCtrTicks(taskHandle, numSampsPerChan, timeout, interleaved, readArrayHighTicks, readArrayLowTicks, arraySizeInSamps, sampsPerChanRead, reserved)
    @ccall libnidaq.DAQmxReadCtrTicks(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, interleaved::bool32, readArrayHighTicks::Ptr{uInt32}, readArrayLowTicks::Ptr{uInt32}, arraySizeInSamps::uInt32, sampsPerChanRead::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadCtrFreqScalar(taskHandle, timeout, frequency, dutyCycle, reserved)
    @ccall libnidaq.DAQmxReadCtrFreqScalar(taskHandle::TaskHandle, timeout::float64, frequency::Ptr{float64}, dutyCycle::Ptr{float64}, reserved::Ptr{bool32})::int32
end

function DAQmxReadCtrTimeScalar(taskHandle, timeout, highTime, lowTime, reserved)
    @ccall libnidaq.DAQmxReadCtrTimeScalar(taskHandle::TaskHandle, timeout::float64, highTime::Ptr{float64}, lowTime::Ptr{float64}, reserved::Ptr{bool32})::int32
end

function DAQmxReadCtrTicksScalar(taskHandle, timeout, highTicks, lowTicks, reserved)
    @ccall libnidaq.DAQmxReadCtrTicksScalar(taskHandle::TaskHandle, timeout::float64, highTicks::Ptr{uInt32}, lowTicks::Ptr{uInt32}, reserved::Ptr{bool32})::int32
end

function DAQmxReadRaw(taskHandle, numSampsPerChan, timeout, readArray, arraySizeInBytes, sampsRead, numBytesPerSamp, reserved)
    @ccall libnidaq.DAQmxReadRaw(taskHandle::TaskHandle, numSampsPerChan::int32, timeout::float64, readArray::Ptr{Cvoid}, arraySizeInBytes::uInt32, sampsRead::Ptr{int32}, numBytesPerSamp::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxGetNthTaskReadChannel(taskHandle, index, buffer, bufferSize)
    @ccall libnidaq.DAQmxGetNthTaskReadChannel(taskHandle::TaskHandle, index::uInt32, buffer::Ptr{Cchar}, bufferSize::int32)::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetReadAttribute(taskHandle, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetReadAttribute(taskHandle::TaskHandle, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetReadAttribute(taskHandle, attribute, va_list...)
        :(@ccall(libnidaq.DAQmxSetReadAttribute(taskHandle::TaskHandle, attribute::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxResetReadAttribute(taskHandle, attribute)
    @ccall libnidaq.DAQmxResetReadAttribute(taskHandle::TaskHandle, attribute::int32)::int32
end

function DAQmxConfigureLogging(taskHandle, filePath, loggingMode, groupName, operation)
    @ccall libnidaq.DAQmxConfigureLogging(taskHandle::TaskHandle, filePath::Ptr{Cchar}, loggingMode::int32, groupName::Ptr{Cchar}, operation::int32)::int32
end

function DAQmxStartNewFile(taskHandle, filePath)
    @ccall libnidaq.DAQmxStartNewFile(taskHandle::TaskHandle, filePath::Ptr{Cchar})::int32
end

function DAQmxWriteAnalogF64(taskHandle, numSampsPerChan, autoStart, timeout, dataLayout, writeArray, sampsPerChanWritten, reserved)
    @ccall libnidaq.DAQmxWriteAnalogF64(taskHandle::TaskHandle, numSampsPerChan::int32, autoStart::bool32, timeout::float64, dataLayout::bool32, writeArray::Ptr{float64}, sampsPerChanWritten::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxWriteAnalogScalarF64(taskHandle, autoStart, timeout, value, reserved)
    @ccall libnidaq.DAQmxWriteAnalogScalarF64(taskHandle::TaskHandle, autoStart::bool32, timeout::float64, value::float64, reserved::Ptr{bool32})::int32
end

function DAQmxWriteBinaryI16(taskHandle, numSampsPerChan, autoStart, timeout, dataLayout, writeArray, sampsPerChanWritten, reserved)
    @ccall libnidaq.DAQmxWriteBinaryI16(taskHandle::TaskHandle, numSampsPerChan::int32, autoStart::bool32, timeout::float64, dataLayout::bool32, writeArray::Ptr{int16}, sampsPerChanWritten::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxWriteBinaryU16(taskHandle, numSampsPerChan, autoStart, timeout, dataLayout, writeArray, sampsPerChanWritten, reserved)
    @ccall libnidaq.DAQmxWriteBinaryU16(taskHandle::TaskHandle, numSampsPerChan::int32, autoStart::bool32, timeout::float64, dataLayout::bool32, writeArray::Ptr{uInt16}, sampsPerChanWritten::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxWriteBinaryI32(taskHandle, numSampsPerChan, autoStart, timeout, dataLayout, writeArray, sampsPerChanWritten, reserved)
    @ccall libnidaq.DAQmxWriteBinaryI32(taskHandle::TaskHandle, numSampsPerChan::int32, autoStart::bool32, timeout::float64, dataLayout::bool32, writeArray::Ptr{int32}, sampsPerChanWritten::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxWriteBinaryU32(taskHandle, numSampsPerChan, autoStart, timeout, dataLayout, writeArray, sampsPerChanWritten, reserved)
    @ccall libnidaq.DAQmxWriteBinaryU32(taskHandle::TaskHandle, numSampsPerChan::int32, autoStart::bool32, timeout::float64, dataLayout::bool32, writeArray::Ptr{uInt32}, sampsPerChanWritten::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxWriteDigitalU8(taskHandle, numSampsPerChan, autoStart, timeout, dataLayout, writeArray, sampsPerChanWritten, reserved)
    @ccall libnidaq.DAQmxWriteDigitalU8(taskHandle::TaskHandle, numSampsPerChan::int32, autoStart::bool32, timeout::float64, dataLayout::bool32, writeArray::Ptr{uInt8}, sampsPerChanWritten::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxWriteDigitalU16(taskHandle, numSampsPerChan, autoStart, timeout, dataLayout, writeArray, sampsPerChanWritten, reserved)
    @ccall libnidaq.DAQmxWriteDigitalU16(taskHandle::TaskHandle, numSampsPerChan::int32, autoStart::bool32, timeout::float64, dataLayout::bool32, writeArray::Ptr{uInt16}, sampsPerChanWritten::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxWriteDigitalU32(taskHandle, numSampsPerChan, autoStart, timeout, dataLayout, writeArray, sampsPerChanWritten, reserved)
    @ccall libnidaq.DAQmxWriteDigitalU32(taskHandle::TaskHandle, numSampsPerChan::int32, autoStart::bool32, timeout::float64, dataLayout::bool32, writeArray::Ptr{uInt32}, sampsPerChanWritten::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxWriteDigitalScalarU32(taskHandle, autoStart, timeout, value, reserved)
    @ccall libnidaq.DAQmxWriteDigitalScalarU32(taskHandle::TaskHandle, autoStart::bool32, timeout::float64, value::uInt32, reserved::Ptr{bool32})::int32
end

function DAQmxWriteDigitalLines(taskHandle, numSampsPerChan, autoStart, timeout, dataLayout, writeArray, sampsPerChanWritten, reserved)
    @ccall libnidaq.DAQmxWriteDigitalLines(taskHandle::TaskHandle, numSampsPerChan::int32, autoStart::bool32, timeout::float64, dataLayout::bool32, writeArray::Ptr{uInt8}, sampsPerChanWritten::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxWriteCtrFreq(taskHandle, numSampsPerChan, autoStart, timeout, dataLayout, frequency, dutyCycle, numSampsPerChanWritten, reserved)
    @ccall libnidaq.DAQmxWriteCtrFreq(taskHandle::TaskHandle, numSampsPerChan::int32, autoStart::bool32, timeout::float64, dataLayout::bool32, frequency::Ptr{float64}, dutyCycle::Ptr{float64}, numSampsPerChanWritten::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxWriteCtrFreqScalar(taskHandle, autoStart, timeout, frequency, dutyCycle, reserved)
    @ccall libnidaq.DAQmxWriteCtrFreqScalar(taskHandle::TaskHandle, autoStart::bool32, timeout::float64, frequency::float64, dutyCycle::float64, reserved::Ptr{bool32})::int32
end

function DAQmxWriteCtrTime(taskHandle, numSampsPerChan, autoStart, timeout, dataLayout, highTime, lowTime, numSampsPerChanWritten, reserved)
    @ccall libnidaq.DAQmxWriteCtrTime(taskHandle::TaskHandle, numSampsPerChan::int32, autoStart::bool32, timeout::float64, dataLayout::bool32, highTime::Ptr{float64}, lowTime::Ptr{float64}, numSampsPerChanWritten::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxWriteCtrTimeScalar(taskHandle, autoStart, timeout, highTime, lowTime, reserved)
    @ccall libnidaq.DAQmxWriteCtrTimeScalar(taskHandle::TaskHandle, autoStart::bool32, timeout::float64, highTime::float64, lowTime::float64, reserved::Ptr{bool32})::int32
end

function DAQmxWriteCtrTicks(taskHandle, numSampsPerChan, autoStart, timeout, dataLayout, highTicks, lowTicks, numSampsPerChanWritten, reserved)
    @ccall libnidaq.DAQmxWriteCtrTicks(taskHandle::TaskHandle, numSampsPerChan::int32, autoStart::bool32, timeout::float64, dataLayout::bool32, highTicks::Ptr{uInt32}, lowTicks::Ptr{uInt32}, numSampsPerChanWritten::Ptr{int32}, reserved::Ptr{bool32})::int32
end

function DAQmxWriteCtrTicksScalar(taskHandle, autoStart, timeout, highTicks, lowTicks, reserved)
    @ccall libnidaq.DAQmxWriteCtrTicksScalar(taskHandle::TaskHandle, autoStart::bool32, timeout::float64, highTicks::uInt32, lowTicks::uInt32, reserved::Ptr{bool32})::int32
end

function DAQmxWriteRaw(taskHandle, numSamps, autoStart, timeout, writeArray, sampsPerChanWritten, reserved)
    @ccall libnidaq.DAQmxWriteRaw(taskHandle::TaskHandle, numSamps::int32, autoStart::bool32, timeout::float64, writeArray::Ptr{Cvoid}, sampsPerChanWritten::Ptr{int32}, reserved::Ptr{bool32})::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetWriteAttribute(taskHandle, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetWriteAttribute(taskHandle::TaskHandle, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetWriteAttribute(taskHandle, attribute, va_list...)
        :(@ccall(libnidaq.DAQmxSetWriteAttribute(taskHandle::TaskHandle, attribute::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxResetWriteAttribute(taskHandle, attribute)
    @ccall libnidaq.DAQmxResetWriteAttribute(taskHandle::TaskHandle, attribute::int32)::int32
end

function DAQmxExportSignal(taskHandle, signalID, outputTerminal)
    @ccall libnidaq.DAQmxExportSignal(taskHandle::TaskHandle, signalID::int32, outputTerminal::Ptr{Cchar})::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetExportedSignalAttribute(taskHandle, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetExportedSignalAttribute(taskHandle::TaskHandle, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetExportedSignalAttribute(taskHandle, attribute, va_list...)
        :(@ccall(libnidaq.DAQmxSetExportedSignalAttribute(taskHandle::TaskHandle, attribute::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxResetExportedSignalAttribute(taskHandle, attribute)
    @ccall libnidaq.DAQmxResetExportedSignalAttribute(taskHandle::TaskHandle, attribute::int32)::int32
end

function DAQmxCreateLinScale(name, slope, yIntercept, preScaledUnits, scaledUnits)
    @ccall libnidaq.DAQmxCreateLinScale(name::Ptr{Cchar}, slope::float64, yIntercept::float64, preScaledUnits::int32, scaledUnits::Ptr{Cchar})::int32
end

function DAQmxCreateMapScale(name, prescaledMin, prescaledMax, scaledMin, scaledMax, preScaledUnits, scaledUnits)
    @ccall libnidaq.DAQmxCreateMapScale(name::Ptr{Cchar}, prescaledMin::float64, prescaledMax::float64, scaledMin::float64, scaledMax::float64, preScaledUnits::int32, scaledUnits::Ptr{Cchar})::int32
end

function DAQmxCreatePolynomialScale(name, forwardCoeffs, numForwardCoeffsIn, reverseCoeffs, numReverseCoeffsIn, preScaledUnits, scaledUnits)
    @ccall libnidaq.DAQmxCreatePolynomialScale(name::Ptr{Cchar}, forwardCoeffs::Ptr{float64}, numForwardCoeffsIn::uInt32, reverseCoeffs::Ptr{float64}, numReverseCoeffsIn::uInt32, preScaledUnits::int32, scaledUnits::Ptr{Cchar})::int32
end

function DAQmxCreateTableScale(name, prescaledVals, numPrescaledValsIn, scaledVals, numScaledValsIn, preScaledUnits, scaledUnits)
    @ccall libnidaq.DAQmxCreateTableScale(name::Ptr{Cchar}, prescaledVals::Ptr{float64}, numPrescaledValsIn::uInt32, scaledVals::Ptr{float64}, numScaledValsIn::uInt32, preScaledUnits::int32, scaledUnits::Ptr{Cchar})::int32
end

function DAQmxCalculateReversePolyCoeff(forwardCoeffs, numForwardCoeffsIn, minValX, maxValX, numPointsToCompute, reversePolyOrder, reverseCoeffs)
    @ccall libnidaq.DAQmxCalculateReversePolyCoeff(forwardCoeffs::Ptr{float64}, numForwardCoeffsIn::uInt32, minValX::float64, maxValX::float64, numPointsToCompute::int32, reversePolyOrder::int32, reverseCoeffs::Ptr{float64})::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetScaleAttribute(scaleName, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetScaleAttribute(scaleName::Ptr{Cchar}, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetScaleAttribute(scaleName, attribute, va_list...)
        :(@ccall(libnidaq.DAQmxSetScaleAttribute(scaleName::Ptr{Cchar}, attribute::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxCfgInputBuffer(taskHandle, numSampsPerChan)
    @ccall libnidaq.DAQmxCfgInputBuffer(taskHandle::TaskHandle, numSampsPerChan::uInt32)::int32
end

function DAQmxCfgOutputBuffer(taskHandle, numSampsPerChan)
    @ccall libnidaq.DAQmxCfgOutputBuffer(taskHandle::TaskHandle, numSampsPerChan::uInt32)::int32
end

function DAQmxGetBufferAttribute(taskHandle, attribute, value)
    @ccall libnidaq.DAQmxGetBufferAttribute(taskHandle::TaskHandle, attribute::int32, value::Ptr{Cvoid})::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetBufferAttribute(taskHandle, attribute, va_list...)
        :(@ccall(libnidaq.DAQmxSetBufferAttribute(taskHandle::TaskHandle, attribute::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxResetBufferAttribute(taskHandle, attribute)
    @ccall libnidaq.DAQmxResetBufferAttribute(taskHandle::TaskHandle, attribute::int32)::int32
end

function DAQmxSwitchCreateScanList(scanList, taskHandle)
    @ccall libnidaq.DAQmxSwitchCreateScanList(scanList::Ptr{Cchar}, taskHandle::Ptr{TaskHandle})::int32
end

function DAQmxSwitchCreateScanListEx(taskName, scanList, taskHandle)
    @ccall libnidaq.DAQmxSwitchCreateScanListEx(taskName::Ptr{Cchar}, scanList::Ptr{Cchar}, taskHandle::Ptr{TaskHandle})::int32
end

function DAQmxSwitchConnect(switchChannel1, switchChannel2, waitForSettling)
    @ccall libnidaq.DAQmxSwitchConnect(switchChannel1::Ptr{Cchar}, switchChannel2::Ptr{Cchar}, waitForSettling::bool32)::int32
end

function DAQmxSwitchConnectMulti(connectionList, waitForSettling)
    @ccall libnidaq.DAQmxSwitchConnectMulti(connectionList::Ptr{Cchar}, waitForSettling::bool32)::int32
end

function DAQmxSwitchDisconnect(switchChannel1, switchChannel2, waitForSettling)
    @ccall libnidaq.DAQmxSwitchDisconnect(switchChannel1::Ptr{Cchar}, switchChannel2::Ptr{Cchar}, waitForSettling::bool32)::int32
end

function DAQmxSwitchDisconnectMulti(connectionList, waitForSettling)
    @ccall libnidaq.DAQmxSwitchDisconnectMulti(connectionList::Ptr{Cchar}, waitForSettling::bool32)::int32
end

function DAQmxSwitchDisconnectAll(deviceName, waitForSettling)
    @ccall libnidaq.DAQmxSwitchDisconnectAll(deviceName::Ptr{Cchar}, waitForSettling::bool32)::int32
end

function DAQmxSwitchSetTopologyAndReset(deviceName, newTopology)
    @ccall libnidaq.DAQmxSwitchSetTopologyAndReset(deviceName::Ptr{Cchar}, newTopology::Ptr{Cchar})::int32
end

function DAQmxSwitchFindPath(switchChannel1, switchChannel2, path, pathBufferSize, pathStatus)
    @ccall libnidaq.DAQmxSwitchFindPath(switchChannel1::Ptr{Cchar}, switchChannel2::Ptr{Cchar}, path::Ptr{Cchar}, pathBufferSize::uInt32, pathStatus::Ptr{int32})::int32
end

function DAQmxSwitchOpenRelays(relayList, waitForSettling)
    @ccall libnidaq.DAQmxSwitchOpenRelays(relayList::Ptr{Cchar}, waitForSettling::bool32)::int32
end

function DAQmxSwitchCloseRelays(relayList, waitForSettling)
    @ccall libnidaq.DAQmxSwitchCloseRelays(relayList::Ptr{Cchar}, waitForSettling::bool32)::int32
end

function DAQmxSwitchGetSingleRelayCount(relayName, count)
    @ccall libnidaq.DAQmxSwitchGetSingleRelayCount(relayName::Ptr{Cchar}, count::Ptr{uInt32})::int32
end

function DAQmxSwitchGetMultiRelayCount(relayList, count, countArraySize, numRelayCountsRead)
    @ccall libnidaq.DAQmxSwitchGetMultiRelayCount(relayList::Ptr{Cchar}, count::Ptr{uInt32}, countArraySize::uInt32, numRelayCountsRead::Ptr{uInt32})::int32
end

function DAQmxSwitchGetSingleRelayPos(relayName, relayPos)
    @ccall libnidaq.DAQmxSwitchGetSingleRelayPos(relayName::Ptr{Cchar}, relayPos::Ptr{uInt32})::int32
end

function DAQmxSwitchGetMultiRelayPos(relayList, relayPos, relayPosArraySize, numRelayPossRead)
    @ccall libnidaq.DAQmxSwitchGetMultiRelayPos(relayList::Ptr{Cchar}, relayPos::Ptr{uInt32}, relayPosArraySize::uInt32, numRelayPossRead::Ptr{uInt32})::int32
end

function DAQmxSwitchWaitForSettling(deviceName)
    @ccall libnidaq.DAQmxSwitchWaitForSettling(deviceName::Ptr{Cchar})::int32
end

function DAQmxGetSwitchChanAttribute(switchChannelName, attribute, value)
    @ccall libnidaq.DAQmxGetSwitchChanAttribute(switchChannelName::Ptr{Cchar}, attribute::int32, value::Ptr{Cvoid})::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetSwitchChanAttribute(switchChannelName, attribute, va_list...)
        :(@ccall(libnidaq.DAQmxSetSwitchChanAttribute(switchChannelName::Ptr{Cchar}, attribute::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetSwitchDeviceAttribute(deviceName, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetSwitchDeviceAttribute(deviceName::Ptr{Cchar}, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetSwitchDeviceAttribute(deviceName, attribute, va_list...)
        :(@ccall(libnidaq.DAQmxSetSwitchDeviceAttribute(deviceName::Ptr{Cchar}, attribute::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxGetSwitchScanAttribute(taskHandle, attribute, value)
    @ccall libnidaq.DAQmxGetSwitchScanAttribute(taskHandle::TaskHandle, attribute::int32, value::Ptr{Cvoid})::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetSwitchScanAttribute(taskHandle, attribute, va_list...)
        :(@ccall(libnidaq.DAQmxSetSwitchScanAttribute(taskHandle::TaskHandle, attribute::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxResetSwitchScanAttribute(taskHandle, attribute)
    @ccall libnidaq.DAQmxResetSwitchScanAttribute(taskHandle::TaskHandle, attribute::int32)::int32
end

function DAQmxDisableAdvTrig(taskHandle)
    @ccall libnidaq.DAQmxDisableAdvTrig(taskHandle::TaskHandle)::int32
end

function DAQmxCfgDigEdgeAdvTrig(taskHandle, triggerSource, triggerEdge)
    @ccall libnidaq.DAQmxCfgDigEdgeAdvTrig(taskHandle::TaskHandle, triggerSource::Ptr{Cchar}, triggerEdge::int32)::int32
end

function DAQmxSendSoftwareTrigger(taskHandle, triggerID)
    @ccall libnidaq.DAQmxSendSoftwareTrigger(taskHandle::TaskHandle, triggerID::int32)::int32
end

function DAQmxConnectTerms(sourceTerminal, destinationTerminal, signalModifiers)
    @ccall libnidaq.DAQmxConnectTerms(sourceTerminal::Ptr{Cchar}, destinationTerminal::Ptr{Cchar}, signalModifiers::int32)::int32
end

function DAQmxDisconnectTerms(sourceTerminal, destinationTerminal)
    @ccall libnidaq.DAQmxDisconnectTerms(sourceTerminal::Ptr{Cchar}, destinationTerminal::Ptr{Cchar})::int32
end

function DAQmxTristateOutputTerm(outputTerminal)
    @ccall libnidaq.DAQmxTristateOutputTerm(outputTerminal::Ptr{Cchar})::int32
end

function DAQmxResetDevice(deviceName)
    @ccall libnidaq.DAQmxResetDevice(deviceName::Ptr{Cchar})::int32
end

function DAQmxSelfTestDevice(deviceName)
    @ccall libnidaq.DAQmxSelfTestDevice(deviceName::Ptr{Cchar})::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetDeviceAttribute(deviceName, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetDeviceAttribute(deviceName::Ptr{Cchar}, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxCreateWatchdogTimerTask(deviceName, taskName, taskHandle, timeout, lines, expState, va_list...)
        :(@ccall(libnidaq.DAQmxCreateWatchdogTimerTask(deviceName::Ptr{Cchar}, taskName::Ptr{Cchar}, taskHandle::Ptr{TaskHandle}, timeout::float64, lines::Ptr{Cchar}, expState::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxCreateWatchdogTimerTaskEx(deviceName, taskName, taskHandle, timeout)
    @ccall libnidaq.DAQmxCreateWatchdogTimerTaskEx(deviceName::Ptr{Cchar}, taskName::Ptr{Cchar}, taskHandle::Ptr{TaskHandle}, timeout::float64)::int32
end

function DAQmxControlWatchdogTask(taskHandle, action)
    @ccall libnidaq.DAQmxControlWatchdogTask(taskHandle::TaskHandle, action::int32)::int32
end

function DAQmxCfgWatchdogAOExpirStates(taskHandle, channelNames, expirStateArray, outputTypeArray, arraySize)
    @ccall libnidaq.DAQmxCfgWatchdogAOExpirStates(taskHandle::TaskHandle, channelNames::Ptr{Cchar}, expirStateArray::Ptr{float64}, outputTypeArray::Ptr{int32}, arraySize::uInt32)::int32
end

function DAQmxCfgWatchdogCOExpirStates(taskHandle, channelNames, expirStateArray, arraySize)
    @ccall libnidaq.DAQmxCfgWatchdogCOExpirStates(taskHandle::TaskHandle, channelNames::Ptr{Cchar}, expirStateArray::Ptr{int32}, arraySize::uInt32)::int32
end

function DAQmxCfgWatchdogDOExpirStates(taskHandle, channelNames, expirStateArray, arraySize)
    @ccall libnidaq.DAQmxCfgWatchdogDOExpirStates(taskHandle::TaskHandle, channelNames::Ptr{Cchar}, expirStateArray::Ptr{int32}, arraySize::uInt32)::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetWatchdogAttribute(taskHandle, lines, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetWatchdogAttribute(taskHandle::TaskHandle, lines::Ptr{Cchar}, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetWatchdogAttribute(taskHandle, lines, attribute, va_list...)
        :(@ccall(libnidaq.DAQmxSetWatchdogAttribute(taskHandle::TaskHandle, lines::Ptr{Cchar}, attribute::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxResetWatchdogAttribute(taskHandle, lines, attribute)
    @ccall libnidaq.DAQmxResetWatchdogAttribute(taskHandle::TaskHandle, lines::Ptr{Cchar}, attribute::int32)::int32
end

function DAQmxSelfCal(deviceName)
    @ccall libnidaq.DAQmxSelfCal(deviceName::Ptr{Cchar})::int32
end

function DAQmxPerformBridgeOffsetNullingCal(taskHandle, channel)
    @ccall libnidaq.DAQmxPerformBridgeOffsetNullingCal(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxPerformBridgeOffsetNullingCalEx(taskHandle, channel, skipUnsupportedChannels)
    @ccall libnidaq.DAQmxPerformBridgeOffsetNullingCalEx(taskHandle::TaskHandle, channel::Ptr{Cchar}, skipUnsupportedChannels::bool32)::int32
end

function DAQmxPerformThrmcplLeadOffsetNullingCal(taskHandle, channel, skipUnsupportedChannels)
    @ccall libnidaq.DAQmxPerformThrmcplLeadOffsetNullingCal(taskHandle::TaskHandle, channel::Ptr{Cchar}, skipUnsupportedChannels::bool32)::int32
end

function DAQmxPerformStrainShuntCal(taskHandle, channel, shuntResistorValue, shuntResistorLocation, skipUnsupportedChannels)
    @ccall libnidaq.DAQmxPerformStrainShuntCal(taskHandle::TaskHandle, channel::Ptr{Cchar}, shuntResistorValue::float64, shuntResistorLocation::int32, skipUnsupportedChannels::bool32)::int32
end

function DAQmxPerformStrainShuntCalEx(taskHandle, channel, shuntResistorValue, shuntResistorLocation, shuntResistorSelect, shuntResistorSource, skipUnsupportedChannels)
    @ccall libnidaq.DAQmxPerformStrainShuntCalEx(taskHandle::TaskHandle, channel::Ptr{Cchar}, shuntResistorValue::float64, shuntResistorLocation::int32, shuntResistorSelect::int32, shuntResistorSource::int32, skipUnsupportedChannels::bool32)::int32
end

function DAQmxPerformBridgeShuntCal(taskHandle, channel, shuntResistorValue, shuntResistorLocation, bridgeResistance, skipUnsupportedChannels)
    @ccall libnidaq.DAQmxPerformBridgeShuntCal(taskHandle::TaskHandle, channel::Ptr{Cchar}, shuntResistorValue::float64, shuntResistorLocation::int32, bridgeResistance::float64, skipUnsupportedChannels::bool32)::int32
end

function DAQmxPerformBridgeShuntCalEx(taskHandle, channel, shuntResistorValue, shuntResistorLocation, shuntResistorSelect, shuntResistorSource, bridgeResistance, skipUnsupportedChannels)
    @ccall libnidaq.DAQmxPerformBridgeShuntCalEx(taskHandle::TaskHandle, channel::Ptr{Cchar}, shuntResistorValue::float64, shuntResistorLocation::int32, shuntResistorSelect::int32, shuntResistorSource::int32, bridgeResistance::float64, skipUnsupportedChannels::bool32)::int32
end

function DAQmxGetSelfCalLastDateAndTime(deviceName, year, month, day, hour, minute)
    @ccall libnidaq.DAQmxGetSelfCalLastDateAndTime(deviceName::Ptr{Cchar}, year::Ptr{uInt32}, month::Ptr{uInt32}, day::Ptr{uInt32}, hour::Ptr{uInt32}, minute::Ptr{uInt32})::int32
end

function DAQmxGetSelfCalLastDateAndTimeEx(deviceName, timestamp)
    @ccall libnidaq.DAQmxGetSelfCalLastDateAndTimeEx(deviceName::Ptr{Cchar}, timestamp::Ptr{CVIAbsoluteTime})::int32
end

function DAQmxGetExtCalLastDateAndTime(deviceName, year, month, day, hour, minute)
    @ccall libnidaq.DAQmxGetExtCalLastDateAndTime(deviceName::Ptr{Cchar}, year::Ptr{uInt32}, month::Ptr{uInt32}, day::Ptr{uInt32}, hour::Ptr{uInt32}, minute::Ptr{uInt32})::int32
end

function DAQmxGetExtCalLastDateAndTimeEx(deviceName, timestamp)
    @ccall libnidaq.DAQmxGetExtCalLastDateAndTimeEx(deviceName::Ptr{Cchar}, timestamp::Ptr{CVIAbsoluteTime})::int32
end

function DAQmxRestoreLastExtCalConst(deviceName)
    @ccall libnidaq.DAQmxRestoreLastExtCalConst(deviceName::Ptr{Cchar})::int32
end

function DAQmxESeriesCalAdjust(calHandle, referenceVoltage)
    @ccall libnidaq.DAQmxESeriesCalAdjust(calHandle::CalHandle, referenceVoltage::float64)::int32
end

function DAQmxMSeriesCalAdjust(calHandle, referenceVoltage)
    @ccall libnidaq.DAQmxMSeriesCalAdjust(calHandle::CalHandle, referenceVoltage::float64)::int32
end

function DAQmxSSeriesCalAdjust(calHandle, referenceVoltage)
    @ccall libnidaq.DAQmxSSeriesCalAdjust(calHandle::CalHandle, referenceVoltage::float64)::int32
end

function DAQmxSCBaseboardCalAdjust(calHandle, referenceVoltage)
    @ccall libnidaq.DAQmxSCBaseboardCalAdjust(calHandle::CalHandle, referenceVoltage::float64)::int32
end

function DAQmxAOSeriesCalAdjust(calHandle, referenceVoltage)
    @ccall libnidaq.DAQmxAOSeriesCalAdjust(calHandle::CalHandle, referenceVoltage::float64)::int32
end

function DAQmxXSeriesCalAdjust(calHandle, referenceVoltage)
    @ccall libnidaq.DAQmxXSeriesCalAdjust(calHandle::CalHandle, referenceVoltage::float64)::int32
end

function DAQmxAdjust64xxCal(calHandle, referenceVoltage)
    @ccall libnidaq.DAQmxAdjust64xxCal(calHandle::CalHandle, referenceVoltage::float64)::int32
end

function DAQmxDeviceSupportsCal(deviceName, calSupported)
    @ccall libnidaq.DAQmxDeviceSupportsCal(deviceName::Ptr{Cchar}, calSupported::Ptr{bool32})::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetCalInfoAttribute(deviceName, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetCalInfoAttribute(deviceName::Ptr{Cchar}, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetCalInfoAttribute(deviceName, attribute, va_list...)
        :(@ccall(libnidaq.DAQmxSetCalInfoAttribute(deviceName::Ptr{Cchar}, attribute::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxInitExtCal(deviceName, password, calHandle)
    @ccall libnidaq.DAQmxInitExtCal(deviceName::Ptr{Cchar}, password::Ptr{Cchar}, calHandle::Ptr{CalHandle})::int32
end

function DAQmxCloseExtCal(calHandle, action)
    @ccall libnidaq.DAQmxCloseExtCal(calHandle::CalHandle, action::int32)::int32
end

function DAQmxChangeExtCalPassword(deviceName, password, newPassword)
    @ccall libnidaq.DAQmxChangeExtCalPassword(deviceName::Ptr{Cchar}, password::Ptr{Cchar}, newPassword::Ptr{Cchar})::int32
end

function DAQmxDSASetCalTemp(calHandle, temperature)
    @ccall libnidaq.DAQmxDSASetCalTemp(calHandle::CalHandle, temperature::float64)::int32
end

function DAQmxAdjustDSAAICal(calHandle, referenceVoltage)
    @ccall libnidaq.DAQmxAdjustDSAAICal(calHandle::CalHandle, referenceVoltage::float64)::int32
end

function DAQmxAdjustDSAAICalEx(calHandle, referenceVoltage, inputsShorted)
    @ccall libnidaq.DAQmxAdjustDSAAICalEx(calHandle::CalHandle, referenceVoltage::float64, inputsShorted::bool32)::int32
end

function DAQmxAdjustDSAAICalWithGainAndCoupling(calHandle, coupling, gain, referenceVoltage)
    @ccall libnidaq.DAQmxAdjustDSAAICalWithGainAndCoupling(calHandle::CalHandle, coupling::int32, gain::float64, referenceVoltage::float64)::int32
end

function DAQmxAdjustDSAAOCal(calHandle, channel, requestedLowVoltage, actualLowVoltage, requestedHighVoltage, actualHighVoltage, gainSetting)
    @ccall libnidaq.DAQmxAdjustDSAAOCal(calHandle::CalHandle, channel::uInt32, requestedLowVoltage::float64, actualLowVoltage::float64, requestedHighVoltage::float64, actualHighVoltage::float64, gainSetting::float64)::int32
end

function DAQmxAdjust4610Cal(calHandle, channelName, gain, offset)
    @ccall libnidaq.DAQmxAdjust4610Cal(calHandle::CalHandle, channelName::Ptr{Cchar}, gain::float64, offset::float64)::int32
end

function DAQmxAdjustDSATimebaseCal(calHandle, referenceFrequency)
    @ccall libnidaq.DAQmxAdjustDSATimebaseCal(calHandle::CalHandle, referenceFrequency::float64)::int32
end

function DAQmxAdjustDSAAOTimebaseCal(calHandle, measuredFrequency, calComplete)
    @ccall libnidaq.DAQmxAdjustDSAAOTimebaseCal(calHandle::CalHandle, measuredFrequency::float64, calComplete::Ptr{bool32})::int32
end

function DAQmxSetupDSAAOTimebaseCal(calHandle, expectedFrequency)
    @ccall libnidaq.DAQmxSetupDSAAOTimebaseCal(calHandle::CalHandle, expectedFrequency::Ptr{float64})::int32
end

function DAQmxGet4463AdjustPoints(calHandle, terminalConfig, gain, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet4463AdjustPoints(calHandle::CalHandle, terminalConfig::int32, gain::float64, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust4463Cal(calHandle, channelNames, referenceVoltage)
    @ccall libnidaq.DAQmxAdjust4463Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, referenceVoltage::float64)::int32
end

function DAQmxSetup4463Cal(calHandle, channelNames, terminalConfig, gain, outputVoltage)
    @ccall libnidaq.DAQmxSetup4463Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, terminalConfig::int32, gain::float64, outputVoltage::float64)::int32
end

function DAQmxSetup4480Cal(calHandle, channelNames, calMode)
    @ccall libnidaq.DAQmxSetup4480Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, calMode::int32)::int32
end

function DAQmxAdjustTIOTimebaseCal(calHandle, referenceFrequency)
    @ccall libnidaq.DAQmxAdjustTIOTimebaseCal(calHandle::CalHandle, referenceFrequency::float64)::int32
end

function DAQmxAdjust4204Cal(calHandle, channelNames, lowPassFreq, trackHoldEnabled, inputVal)
    @ccall libnidaq.DAQmxAdjust4204Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, lowPassFreq::float64, trackHoldEnabled::bool32, inputVal::float64)::int32
end

function DAQmxAdjust4220Cal(calHandle, channelNames, gain, inputVal)
    @ccall libnidaq.DAQmxAdjust4220Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, gain::float64, inputVal::float64)::int32
end

function DAQmxAdjust4224Cal(calHandle, channelNames, gain, inputVal)
    @ccall libnidaq.DAQmxAdjust4224Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, gain::float64, inputVal::float64)::int32
end

function DAQmxAdjust4225Cal(calHandle, channelNames, gain, inputVal)
    @ccall libnidaq.DAQmxAdjust4225Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, gain::float64, inputVal::float64)::int32
end

function DAQmxSetup433xCal(calHandle, channelNames, excitationVoltage)
    @ccall libnidaq.DAQmxSetup433xCal(calHandle::CalHandle, channelNames::Ptr{Cchar}, excitationVoltage::float64)::int32
end

function DAQmxAdjust433xCal(calHandle, refVoltage, refExcitation, shuntLocation)
    @ccall libnidaq.DAQmxAdjust433xCal(calHandle::CalHandle, refVoltage::float64, refExcitation::float64, shuntLocation::int32)::int32
end

function DAQmxSetup4339Cal(calHandle, channelNames, calMode, rangeMax, rangeMin, excitationVoltage)
    @ccall libnidaq.DAQmxSetup4339Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, calMode::int32, rangeMax::float64, rangeMin::float64, excitationVoltage::float64)::int32
end

function DAQmxAdjust4339Cal(calHandle, refVoltage)
    @ccall libnidaq.DAQmxAdjust4339Cal(calHandle::CalHandle, refVoltage::float64)::int32
end

function DAQmxGet4339CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet4339CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust4300Cal(calHandle, refVoltage)
    @ccall libnidaq.DAQmxAdjust4300Cal(calHandle::CalHandle, refVoltage::float64)::int32
end

function DAQmxSetup4302Cal(calHandle, channelNames, rangeMin, rangeMax)
    @ccall libnidaq.DAQmxSetup4302Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, rangeMin::float64, rangeMax::float64)::int32
end

function DAQmxGet4302CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet4302CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust4302Cal(calHandle, refVoltage)
    @ccall libnidaq.DAQmxAdjust4302Cal(calHandle::CalHandle, refVoltage::float64)::int32
end

function DAQmxSetup4303Cal(calHandle, channelNames, rangeMin, rangeMax)
    @ccall libnidaq.DAQmxSetup4303Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, rangeMin::float64, rangeMax::float64)::int32
end

function DAQmxGet4303CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet4303CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust4303Cal(calHandle, refVoltage)
    @ccall libnidaq.DAQmxAdjust4303Cal(calHandle::CalHandle, refVoltage::float64)::int32
end

function DAQmxSetup4304Cal(calHandle, channelNames, rangeMin, rangeMax)
    @ccall libnidaq.DAQmxSetup4304Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, rangeMin::float64, rangeMax::float64)::int32
end

function DAQmxGet4304CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet4304CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust4304Cal(calHandle, refVoltage)
    @ccall libnidaq.DAQmxAdjust4304Cal(calHandle::CalHandle, refVoltage::float64)::int32
end

function DAQmxSetup4305Cal(calHandle, channelNames, rangeMin, rangeMax)
    @ccall libnidaq.DAQmxSetup4305Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, rangeMin::float64, rangeMax::float64)::int32
end

function DAQmxGet4305CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet4305CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust4305Cal(calHandle, refVoltage)
    @ccall libnidaq.DAQmxAdjust4305Cal(calHandle::CalHandle, refVoltage::float64)::int32
end

function DAQmxAdjust4309Cal(calHandle, refVoltage)
    @ccall libnidaq.DAQmxAdjust4309Cal(calHandle::CalHandle, refVoltage::float64)::int32
end

function DAQmxAdjust4310Cal(calHandle, refVoltage)
    @ccall libnidaq.DAQmxAdjust4310Cal(calHandle::CalHandle, refVoltage::float64)::int32
end

function DAQmxAdjust4311Cal(calHandle, rangeMax, rangeMin, refVoltage)
    @ccall libnidaq.DAQmxAdjust4311Cal(calHandle::CalHandle, rangeMax::float64, rangeMin::float64, refVoltage::float64)::int32
end

function DAQmxAdjust4353Cal(calHandle, channelNames, refVal)
    @ccall libnidaq.DAQmxAdjust4353Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, refVal::float64)::int32
end

function DAQmxAdjust4357Cal(calHandle, channelNames, refVals, numRefVals)
    @ccall libnidaq.DAQmxAdjust4357Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, refVals::Ptr{float64}, numRefVals::int32)::int32
end

function DAQmxSetup4322Cal(calHandle, channelNames, outputType, outputVal)
    @ccall libnidaq.DAQmxSetup4322Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, outputType::int32, outputVal::float64)::int32
end

function DAQmxAdjust4322Cal(calHandle, channelNames, refVal)
    @ccall libnidaq.DAQmxAdjust4322Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, refVal::float64)::int32
end

function DAQmxGet4322CalAdjustPoints(calHandle, outputType, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet4322CalAdjustPoints(calHandle::CalHandle, outputType::int32, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxConnectSCExpressCalAccChans(calHandle, channelNames, connection)
    @ccall libnidaq.DAQmxConnectSCExpressCalAccChans(calHandle::CalHandle, channelNames::Ptr{Cchar}, connection::Ptr{Cchar})::int32
end

function DAQmxDisconnectSCExpressCalAccChans(calHandle)
    @ccall libnidaq.DAQmxDisconnectSCExpressCalAccChans(calHandle::CalHandle)::int32
end

function DAQmxGetPossibleSCExpressCalAccConnections(deviceName, channelNames, connections, connectionsBufferSize)
    @ccall libnidaq.DAQmxGetPossibleSCExpressCalAccConnections(deviceName::Ptr{Cchar}, channelNames::Ptr{Cchar}, connections::Ptr{Cchar}, connectionsBufferSize::uInt32)::int32
end

function DAQmxSetSCExpressCalAccBridgeOutput(calHandle, voltsPerVolt)
    @ccall libnidaq.DAQmxSetSCExpressCalAccBridgeOutput(calHandle::CalHandle, voltsPerVolt::float64)::int32
end

function DAQmxFieldDAQSetCalTemp(calHandle, temperature)
    @ccall libnidaq.DAQmxFieldDAQSetCalTemp(calHandle::CalHandle, temperature::float64)::int32
end

function DAQmxGet11601CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet11601CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust11601Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust11601Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet11603CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet11603CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust11603Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust11603Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxSetup11605Cal(calHandle, rangeMin, rangeMax)
    @ccall libnidaq.DAQmxSetup11605Cal(calHandle::CalHandle, rangeMin::float64, rangeMax::float64)::int32
end

function DAQmxGet11605CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet11605CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust11605Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust11605Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet11613CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet11613CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust11613Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust11613Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet11614CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet11614CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust11614Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust11614Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxSetup11634Cal(calHandle, rangeMin, rangeMax)
    @ccall libnidaq.DAQmxSetup11634Cal(calHandle::CalHandle, rangeMin::float64, rangeMax::float64)::int32
end

function DAQmxGet11634CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet11634CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust11634Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust11634Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxSetup11637Cal(calHandle, channelNames, bridgeConfig, voltageExcitation)
    @ccall libnidaq.DAQmxSetup11637Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, bridgeConfig::int32, voltageExcitation::float64)::int32
end

function DAQmxAdjust11637Cal(calHandle, value, actualReading, asFoundGainError, asFoundOffsetError)
    @ccall libnidaq.DAQmxAdjust11637Cal(calHandle::CalHandle, value::float64, actualReading::Ptr{float64}, asFoundGainError::Ptr{float64}, asFoundOffsetError::Ptr{float64})::int32
end

function DAQmxGet9201CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9201CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxCSeriesSetCalTemp(calHandle, temperature)
    @ccall libnidaq.DAQmxCSeriesSetCalTemp(calHandle::CalHandle, temperature::float64)::int32
end

function DAQmxAdjust9201Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9201Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9202CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9202CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9202Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9202Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9203CalAdjustPoints(calHandle, rangeMin, rangeMax, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9203CalAdjustPoints(calHandle::CalHandle, rangeMin::float64, rangeMax::float64, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9203GainCal(calHandle, channelNames, rangeMin, rangeMax, value)
    @ccall libnidaq.DAQmxAdjust9203GainCal(calHandle::CalHandle, channelNames::Ptr{Cchar}, rangeMin::float64, rangeMax::float64, value::float64)::int32
end

function DAQmxAdjust9203OffsetCal(calHandle, channelNames, rangeMin, rangeMax)
    @ccall libnidaq.DAQmxAdjust9203OffsetCal(calHandle::CalHandle, channelNames::Ptr{Cchar}, rangeMin::float64, rangeMax::float64)::int32
end

function DAQmxAdjust9204Cal(calHandle, value)
    @ccall libnidaq.DAQmxAdjust9204Cal(calHandle::CalHandle, value::float64)::int32
end

function DAQmxAdjust9205Cal(calHandle, value)
    @ccall libnidaq.DAQmxAdjust9205Cal(calHandle::CalHandle, value::float64)::int32
end

function DAQmxAdjust9206Cal(calHandle, value)
    @ccall libnidaq.DAQmxAdjust9206Cal(calHandle::CalHandle, value::float64)::int32
end

function DAQmxGet9207CalAdjustPoints(calHandle, channelNames, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9207CalAdjustPoints(calHandle::CalHandle, channelNames::Ptr{Cchar}, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9207GainCal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9207GainCal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxAdjust9207OffsetCal(calHandle, channelNames)
    @ccall libnidaq.DAQmxAdjust9207OffsetCal(calHandle::CalHandle, channelNames::Ptr{Cchar})::int32
end

function DAQmxGet9208CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9208CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9208GainCal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9208GainCal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxAdjust9208OffsetCal(calHandle, channelNames)
    @ccall libnidaq.DAQmxAdjust9208OffsetCal(calHandle::CalHandle, channelNames::Ptr{Cchar})::int32
end

function DAQmxGet9209CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9209CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9209GainCal(calHandle, channelNames, terminalConfig, value)
    @ccall libnidaq.DAQmxAdjust9209GainCal(calHandle::CalHandle, channelNames::Ptr{Cchar}, terminalConfig::int32, value::float64)::int32
end

function DAQmxAdjust9209OffsetCal(calHandle, channelNames)
    @ccall libnidaq.DAQmxAdjust9209OffsetCal(calHandle::CalHandle, channelNames::Ptr{Cchar})::int32
end

function DAQmxAdjust9210Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9210Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxAdjust9211Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9211Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9212CalAdjustPoints(calHandle, channelNames, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9212CalAdjustPoints(calHandle::CalHandle, channelNames::Ptr{Cchar}, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9212Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9212Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9213CalAdjustPoints(calHandle, rangeMin, rangeMax, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9213CalAdjustPoints(calHandle::CalHandle, rangeMin::float64, rangeMax::float64, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9213Cal(calHandle, channelNames, rangeMin, rangeMax, value)
    @ccall libnidaq.DAQmxAdjust9213Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, rangeMin::float64, rangeMax::float64, value::float64)::int32
end

function DAQmxGet9214CalAdjustPoints(calHandle, channelNames, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9214CalAdjustPoints(calHandle::CalHandle, channelNames::Ptr{Cchar}, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9214Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9214Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9215CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9215CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9215Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9215Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9216CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9216CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9216Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9216Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9217CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9217CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9217Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9217Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxSetup9218Cal(calHandle, channelNames, rangeMin, rangeMax, measType)
    @ccall libnidaq.DAQmxSetup9218Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, rangeMin::float64, rangeMax::float64, measType::int32)::int32
end

function DAQmxGet9218CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9218CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9218Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9218Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxSetup9219Cal(calHandle, channelNames, rangeMin, rangeMax, measType, bridgeConfig)
    @ccall libnidaq.DAQmxSetup9219Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, rangeMin::float64, rangeMax::float64, measType::int32, bridgeConfig::int32)::int32
end

function DAQmxGet9219CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9219CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9219Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9219Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9220CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9220CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9220Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9220Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9221CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9221CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9221Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9221Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9222CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9222CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9222Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9222Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9223CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9223CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9223Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9223Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9224CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9224CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9224Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9224Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9225CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9225CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9225Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9225Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9226CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9226CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9226Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9226Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9227CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9227CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9227Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9227Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9228CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9228CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9228Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9228Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9229CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9229CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9229Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9229Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9230CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9230CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9230Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9230Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9231CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9231CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9231Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9231Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9232CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9232CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9232Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9232Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9234CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9234CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9234GainCal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9234GainCal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxAdjust9234OffsetCal(calHandle, channelNames)
    @ccall libnidaq.DAQmxAdjust9234OffsetCal(calHandle::CalHandle, channelNames::Ptr{Cchar})::int32
end

function DAQmxGet9238CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9238CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9238Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9238Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9239CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9239CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9239Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9239Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9242CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9242CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxSetup9242Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxSetup9242Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxAdjust9242Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9242Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9244CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9244CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxSetup9244Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxSetup9244Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxAdjust9244Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9244Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9246CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9246CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9246Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9246Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9247CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9247CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9247Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9247Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9250CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9250CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9250Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9250Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9251CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9251CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9251Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9251Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9252CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9252CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9252Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9252Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9253CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9253CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9253Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9253Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9260CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9260CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{int32}, bufferSize::uInt32)::int32
end

function DAQmxSetup9260Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxSetup9260Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::int32)::int32
end

function DAQmxAdjust9260Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9260Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9262CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9262CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{int32}, bufferSize::uInt32)::int32
end

function DAQmxSetup9262Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxSetup9262Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::int32)::int32
end

function DAQmxAdjust9262Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9262Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9263CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9263CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{int32}, bufferSize::uInt32)::int32
end

function DAQmxSetup9263Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxSetup9263Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::int32)::int32
end

function DAQmxAdjust9263Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9263Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9264CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9264CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{int32}, bufferSize::uInt32)::int32
end

function DAQmxSetup9264Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxSetup9264Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::int32)::int32
end

function DAQmxAdjust9264Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9264Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9265CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9265CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{int32}, bufferSize::uInt32)::int32
end

function DAQmxSetup9265Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxSetup9265Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::int32)::int32
end

function DAQmxAdjust9265Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9265Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9266CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9266CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{int32}, bufferSize::uInt32)::int32
end

function DAQmxSetup9266Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxSetup9266Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::int32)::int32
end

function DAQmxAdjust9266Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9266Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9269CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9269CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{int32}, bufferSize::uInt32)::int32
end

function DAQmxSetup9269Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxSetup9269Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::int32)::int32
end

function DAQmxAdjust9269Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9269Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9313CalAdjustPoints(calHandle, rangeMin, rangeMax, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9313CalAdjustPoints(calHandle::CalHandle, rangeMin::float64, rangeMax::float64, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9313Cal(calHandle, channelNames, rangeMin, rangeMax, value)
    @ccall libnidaq.DAQmxAdjust9313Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, rangeMin::float64, rangeMax::float64, value::float64)::int32
end

function DAQmxGet9320CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9320CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9320Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9320Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9628AICalAdjustPoints(calHandle, rangeMin, rangeMax, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9628AICalAdjustPoints(calHandle::CalHandle, rangeMin::float64, rangeMax::float64, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9628AICal(calHandle, channelNames, rangeMin, rangeMax, value)
    @ccall libnidaq.DAQmxAdjust9628AICal(calHandle::CalHandle, channelNames::Ptr{Cchar}, rangeMin::float64, rangeMax::float64, value::float64)::int32
end

function DAQmxGet9629AICalAdjustPoints(calHandle, rangeMin, rangeMax, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9629AICalAdjustPoints(calHandle::CalHandle, rangeMin::float64, rangeMax::float64, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9629AICal(calHandle, channelNames, rangeMin, rangeMax, value)
    @ccall libnidaq.DAQmxAdjust9629AICal(calHandle::CalHandle, channelNames::Ptr{Cchar}, rangeMin::float64, rangeMax::float64, value::float64)::int32
end

function DAQmxGet9638AICalAdjustPoints(calHandle, rangeMin, rangeMax, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9638AICalAdjustPoints(calHandle::CalHandle, rangeMin::float64, rangeMax::float64, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9638AICal(calHandle, channelNames, rangeMin, rangeMax, value)
    @ccall libnidaq.DAQmxAdjust9638AICal(calHandle::CalHandle, channelNames::Ptr{Cchar}, rangeMin::float64, rangeMax::float64, value::float64)::int32
end

function DAQmxGet9628AOCalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9628AOCalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{int32}, bufferSize::uInt32)::int32
end

function DAQmxSetup9628AOCal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxSetup9628AOCal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::int32)::int32
end

function DAQmxAdjust9628AOCal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9628AOCal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9629AOCalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9629AOCalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{int32}, bufferSize::uInt32)::int32
end

function DAQmxSetup9629AOCal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxSetup9629AOCal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::int32)::int32
end

function DAQmxAdjust9629AOCal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9629AOCal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9638AOCalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9638AOCalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{int32}, bufferSize::uInt32)::int32
end

function DAQmxSetup9638AOCal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxSetup9638AOCal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::int32)::int32
end

function DAQmxAdjust9638AOCal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust9638AOCal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxGet9775CalAdjustPoints(calHandle, coupling, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet9775CalAdjustPoints(calHandle::CalHandle, coupling::uInt32, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxAdjust9775Cal(calHandle, channelNames, value, coupling)
    @ccall libnidaq.DAQmxAdjust9775Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64, coupling::uInt32)::int32
end

function DAQmxGet15110CalAdjustPoints(calHandle, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet15110CalAdjustPoints(calHandle::CalHandle, adjustmentPoints::Ptr{int32}, bufferSize::uInt32)::int32
end

function DAQmxSetup15110Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxSetup15110Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::int32)::int32
end

function DAQmxAdjust15110Cal(calHandle, channelNames, value)
    @ccall libnidaq.DAQmxAdjust15110Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, value::float64)::int32
end

function DAQmxAdjust15100Cal(calHandle, value)
    @ccall libnidaq.DAQmxAdjust15100Cal(calHandle::CalHandle, value::float64)::int32
end

function DAQmxGet15200CalAdjustPoints(calHandle, powerCalibrationType, adjustmentPoints, bufferSize)
    @ccall libnidaq.DAQmxGet15200CalAdjustPoints(calHandle::CalHandle, powerCalibrationType::int32, adjustmentPoints::Ptr{float64}, bufferSize::uInt32)::int32
end

function DAQmxSetup15200Cal(calHandle, channelNames, adjustmentPoint, powerCalibrationType)
    @ccall libnidaq.DAQmxSetup15200Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, adjustmentPoint::float64, powerCalibrationType::int32)::int32
end

function DAQmxAdjust15200Cal(calHandle, channelNames, referenceValue, powerCalibrationType)
    @ccall libnidaq.DAQmxAdjust15200Cal(calHandle::CalHandle, channelNames::Ptr{Cchar}, referenceValue::float64, powerCalibrationType::int32)::int32
end

function DAQmxSetup1102Cal(calHandle, channelName, gain)
    @ccall libnidaq.DAQmxSetup1102Cal(calHandle::CalHandle, channelName::Ptr{Cchar}, gain::float64)::int32
end

function DAQmxAdjust1102Cal(calHandle, refVoltage, measOutput)
    @ccall libnidaq.DAQmxAdjust1102Cal(calHandle::CalHandle, refVoltage::float64, measOutput::float64)::int32
end

function DAQmxSetup1104Cal(calHandle, channelName)
    @ccall libnidaq.DAQmxSetup1104Cal(calHandle::CalHandle, channelName::Ptr{Cchar})::int32
end

function DAQmxAdjust1104Cal(calHandle, refVoltage, measOutput)
    @ccall libnidaq.DAQmxAdjust1104Cal(calHandle::CalHandle, refVoltage::float64, measOutput::float64)::int32
end

function DAQmxSetup1112Cal(calHandle, channelName)
    @ccall libnidaq.DAQmxSetup1112Cal(calHandle::CalHandle, channelName::Ptr{Cchar})::int32
end

function DAQmxAdjust1112Cal(calHandle, refVoltage, measOutput)
    @ccall libnidaq.DAQmxAdjust1112Cal(calHandle::CalHandle, refVoltage::float64, measOutput::float64)::int32
end

function DAQmxSetup1122Cal(calHandle, channelName, gain)
    @ccall libnidaq.DAQmxSetup1122Cal(calHandle::CalHandle, channelName::Ptr{Cchar}, gain::float64)::int32
end

function DAQmxAdjust1122Cal(calHandle, refVoltage, measOutput)
    @ccall libnidaq.DAQmxAdjust1122Cal(calHandle::CalHandle, refVoltage::float64, measOutput::float64)::int32
end

function DAQmxSetup1124Cal(calHandle, channelName, range, dacValue)
    @ccall libnidaq.DAQmxSetup1124Cal(calHandle::CalHandle, channelName::Ptr{Cchar}, range::int32, dacValue::uInt32)::int32
end

function DAQmxAdjust1124Cal(calHandle, measOutput)
    @ccall libnidaq.DAQmxAdjust1124Cal(calHandle::CalHandle, measOutput::float64)::int32
end

function DAQmxSetup1125Cal(calHandle, channelName, gain)
    @ccall libnidaq.DAQmxSetup1125Cal(calHandle::CalHandle, channelName::Ptr{Cchar}, gain::float64)::int32
end

function DAQmxAdjust1125Cal(calHandle, refVoltage, measOutput)
    @ccall libnidaq.DAQmxAdjust1125Cal(calHandle::CalHandle, refVoltage::float64, measOutput::float64)::int32
end

function DAQmxSetup1126Cal(calHandle, channelName, upperFreqLimit)
    @ccall libnidaq.DAQmxSetup1126Cal(calHandle::CalHandle, channelName::Ptr{Cchar}, upperFreqLimit::float64)::int32
end

function DAQmxAdjust1126Cal(calHandle, refFreq, measOutput)
    @ccall libnidaq.DAQmxAdjust1126Cal(calHandle::CalHandle, refFreq::float64, measOutput::float64)::int32
end

function DAQmxSetup1141Cal(calHandle, channelName, gain)
    @ccall libnidaq.DAQmxSetup1141Cal(calHandle::CalHandle, channelName::Ptr{Cchar}, gain::float64)::int32
end

function DAQmxAdjust1141Cal(calHandle, refVoltage, measOutput)
    @ccall libnidaq.DAQmxAdjust1141Cal(calHandle::CalHandle, refVoltage::float64, measOutput::float64)::int32
end

function DAQmxSetup1142Cal(calHandle, channelName, gain)
    @ccall libnidaq.DAQmxSetup1142Cal(calHandle::CalHandle, channelName::Ptr{Cchar}, gain::float64)::int32
end

function DAQmxAdjust1142Cal(calHandle, refVoltage, measOutput)
    @ccall libnidaq.DAQmxAdjust1142Cal(calHandle::CalHandle, refVoltage::float64, measOutput::float64)::int32
end

function DAQmxSetup1143Cal(calHandle, channelName, gain)
    @ccall libnidaq.DAQmxSetup1143Cal(calHandle::CalHandle, channelName::Ptr{Cchar}, gain::float64)::int32
end

function DAQmxAdjust1143Cal(calHandle, refVoltage, measOutput)
    @ccall libnidaq.DAQmxAdjust1143Cal(calHandle::CalHandle, refVoltage::float64, measOutput::float64)::int32
end

function DAQmxSetup1502Cal(calHandle, channelName, gain)
    @ccall libnidaq.DAQmxSetup1502Cal(calHandle::CalHandle, channelName::Ptr{Cchar}, gain::float64)::int32
end

function DAQmxAdjust1502Cal(calHandle, refVoltage, measOutput)
    @ccall libnidaq.DAQmxAdjust1502Cal(calHandle::CalHandle, refVoltage::float64, measOutput::float64)::int32
end

function DAQmxSetup1503Cal(calHandle, channelName, gain)
    @ccall libnidaq.DAQmxSetup1503Cal(calHandle::CalHandle, channelName::Ptr{Cchar}, gain::float64)::int32
end

function DAQmxAdjust1503Cal(calHandle, refVoltage, measOutput)
    @ccall libnidaq.DAQmxAdjust1503Cal(calHandle::CalHandle, refVoltage::float64, measOutput::float64)::int32
end

function DAQmxAdjust1503CurrentCal(calHandle, channelName, measCurrent)
    @ccall libnidaq.DAQmxAdjust1503CurrentCal(calHandle::CalHandle, channelName::Ptr{Cchar}, measCurrent::float64)::int32
end

function DAQmxSetup1520Cal(calHandle, channelName, gain)
    @ccall libnidaq.DAQmxSetup1520Cal(calHandle::CalHandle, channelName::Ptr{Cchar}, gain::float64)::int32
end

function DAQmxAdjust1520Cal(calHandle, refVoltage, measOutput)
    @ccall libnidaq.DAQmxAdjust1520Cal(calHandle::CalHandle, refVoltage::float64, measOutput::float64)::int32
end

function DAQmxSetup1521Cal(calHandle, channelName)
    @ccall libnidaq.DAQmxSetup1521Cal(calHandle::CalHandle, channelName::Ptr{Cchar})::int32
end

function DAQmxAdjust1521Cal(calHandle, refVoltage, measOutput)
    @ccall libnidaq.DAQmxAdjust1521Cal(calHandle::CalHandle, refVoltage::float64, measOutput::float64)::int32
end

function DAQmxSetup153xCal(calHandle, channelName, gain)
    @ccall libnidaq.DAQmxSetup153xCal(calHandle::CalHandle, channelName::Ptr{Cchar}, gain::float64)::int32
end

function DAQmxAdjust153xCal(calHandle, refVoltage, measOutput)
    @ccall libnidaq.DAQmxAdjust153xCal(calHandle::CalHandle, refVoltage::float64, measOutput::float64)::int32
end

function DAQmxSetup1540Cal(calHandle, channelName, excitationVoltage, excitationFreq)
    @ccall libnidaq.DAQmxSetup1540Cal(calHandle::CalHandle, channelName::Ptr{Cchar}, excitationVoltage::float64, excitationFreq::float64)::int32
end

function DAQmxAdjust1540Cal(calHandle, refVoltage, measOutput, inputCalSource)
    @ccall libnidaq.DAQmxAdjust1540Cal(calHandle::CalHandle, refVoltage::float64, measOutput::float64, inputCalSource::int32)::int32
end

function DAQmxConfigureTEDS(physicalChannel, filePath)
    @ccall libnidaq.DAQmxConfigureTEDS(physicalChannel::Ptr{Cchar}, filePath::Ptr{Cchar})::int32
end

function DAQmxClearTEDS(physicalChannel)
    @ccall libnidaq.DAQmxClearTEDS(physicalChannel::Ptr{Cchar})::int32
end

function DAQmxWriteToTEDSFromArray(physicalChannel, bitStream, arraySize, basicTEDSOptions)
    @ccall libnidaq.DAQmxWriteToTEDSFromArray(physicalChannel::Ptr{Cchar}, bitStream::Ptr{uInt8}, arraySize::uInt32, basicTEDSOptions::int32)::int32
end

function DAQmxWriteToTEDSFromFile(physicalChannel, filePath, basicTEDSOptions)
    @ccall libnidaq.DAQmxWriteToTEDSFromFile(physicalChannel::Ptr{Cchar}, filePath::Ptr{Cchar}, basicTEDSOptions::int32)::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetPhysicalChanAttribute(physicalChannel, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetPhysicalChanAttribute(physicalChannel::Ptr{Cchar}, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxWriteIDPinMemory(deviceName, idPinName, data, arraySize, formatCode)
    @ccall libnidaq.DAQmxWriteIDPinMemory(deviceName::Ptr{Cchar}, idPinName::Ptr{Cchar}, data::Ptr{uInt8}, arraySize::uInt32, formatCode::uInt32)::int32
end

function DAQmxReadIDPinMemory(deviceName, idPinName, data, arraySize, dataLengthRead, formatCode)
    @ccall libnidaq.DAQmxReadIDPinMemory(deviceName::Ptr{Cchar}, idPinName::Ptr{Cchar}, data::Ptr{uInt8}, arraySize::uInt32, dataLengthRead::Ptr{uInt32}, formatCode::Ptr{uInt32})::int32
end

function DAQmxWaitForNextSampleClock(taskHandle, timeout, isLate)
    @ccall libnidaq.DAQmxWaitForNextSampleClock(taskHandle::TaskHandle, timeout::float64, isLate::Ptr{bool32})::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetRealTimeAttribute(taskHandle, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetRealTimeAttribute(taskHandle::TaskHandle, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetRealTimeAttribute(taskHandle, attribute, va_list...)
        :(@ccall(libnidaq.DAQmxSetRealTimeAttribute(taskHandle::TaskHandle, attribute::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxResetRealTimeAttribute(taskHandle, attribute)
    @ccall libnidaq.DAQmxResetRealTimeAttribute(taskHandle::TaskHandle, attribute::int32)::int32
end

function DAQmxIsReadOrWriteLate(errorCode)
    @ccall libnidaq.DAQmxIsReadOrWriteLate(errorCode::int32)::bool32
end

function DAQmxSaveTask(taskHandle, saveAs, author, options)
    @ccall libnidaq.DAQmxSaveTask(taskHandle::TaskHandle, saveAs::Ptr{Cchar}, author::Ptr{Cchar}, options::uInt32)::int32
end

function DAQmxSaveGlobalChan(taskHandle, channelName, saveAs, author, options)
    @ccall libnidaq.DAQmxSaveGlobalChan(taskHandle::TaskHandle, channelName::Ptr{Cchar}, saveAs::Ptr{Cchar}, author::Ptr{Cchar}, options::uInt32)::int32
end

function DAQmxSaveScale(scaleName, saveAs, author, options)
    @ccall libnidaq.DAQmxSaveScale(scaleName::Ptr{Cchar}, saveAs::Ptr{Cchar}, author::Ptr{Cchar}, options::uInt32)::int32
end

function DAQmxDeleteSavedTask(taskName)
    @ccall libnidaq.DAQmxDeleteSavedTask(taskName::Ptr{Cchar})::int32
end

function DAQmxDeleteSavedGlobalChan(channelName)
    @ccall libnidaq.DAQmxDeleteSavedGlobalChan(channelName::Ptr{Cchar})::int32
end

function DAQmxDeleteSavedScale(scaleName)
    @ccall libnidaq.DAQmxDeleteSavedScale(scaleName::Ptr{Cchar})::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetPersistedTaskAttribute(taskName, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetPersistedTaskAttribute(taskName::Ptr{Cchar}, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetPersistedChanAttribute(channel, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetPersistedChanAttribute(channel::Ptr{Cchar}, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetPersistedScaleAttribute(scaleName, attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetPersistedScaleAttribute(scaleName::Ptr{Cchar}, attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetSystemInfoAttribute(attribute, value, va_list...)
        :(@ccall(libnidaq.DAQmxGetSystemInfoAttribute(attribute::int32, value::Ptr{Cvoid}; $(to_c_type_pairs(va_list)...))::int32))
    end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetDigitalPowerUpStates(deviceName, channelNames, state, va_list...)
        :(@ccall(libnidaq.DAQmxSetDigitalPowerUpStates(deviceName::Ptr{Cchar}, channelNames::Ptr{Cchar}, state::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxSetDigitalPowerUpStatesEx(channelNames, stateArray, arraySize)
    @ccall libnidaq.DAQmxSetDigitalPowerUpStatesEx(channelNames::Ptr{Cchar}, stateArray::Ptr{int32}, arraySize::uInt32)::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetDigitalPowerUpStates(deviceName, channelName, state, va_list...)
        :(@ccall(libnidaq.DAQmxGetDigitalPowerUpStates(deviceName::Ptr{Cchar}, channelName::Ptr{Cchar}, state::Ptr{int32}; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxGetDigitalPowerUpStatesEx(channelNames, stateArray, arraySizePtr)
    @ccall libnidaq.DAQmxGetDigitalPowerUpStatesEx(channelNames::Ptr{Cchar}, stateArray::Ptr{int32}, arraySizePtr::Ptr{uInt32})::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetDigitalPullUpPullDownStates(deviceName, channelName, state, va_list...)
        :(@ccall(libnidaq.DAQmxSetDigitalPullUpPullDownStates(deviceName::Ptr{Cchar}, channelName::Ptr{Cchar}, state::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxSetDigitalPullUpPullDownStatesEx(channelNames, stateArray, arraySize)
    @ccall libnidaq.DAQmxSetDigitalPullUpPullDownStatesEx(channelNames::Ptr{Cchar}, stateArray::Ptr{int32}, arraySize::uInt32)::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetDigitalPullUpPullDownStates(deviceName, channelName, state, va_list...)
        :(@ccall(libnidaq.DAQmxGetDigitalPullUpPullDownStates(deviceName::Ptr{Cchar}, channelName::Ptr{Cchar}, state::Ptr{int32}; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxGetDigitalPullUpPullDownStatesEx(channelNames, stateArray, arraySizePtr)
    @ccall libnidaq.DAQmxGetDigitalPullUpPullDownStatesEx(channelNames::Ptr{Cchar}, stateArray::Ptr{int32}, arraySizePtr::Ptr{uInt32})::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxSetAnalogPowerUpStates(deviceName, channelNames, state, channelType, va_list...)
        :(@ccall(libnidaq.DAQmxSetAnalogPowerUpStates(deviceName::Ptr{Cchar}, channelNames::Ptr{Cchar}, state::float64, channelType::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxSetAnalogPowerUpStatesWithOutputType(channelNames, stateArray, channelTypeArray, arraySize)
    @ccall libnidaq.DAQmxSetAnalogPowerUpStatesWithOutputType(channelNames::Ptr{Cchar}, stateArray::Ptr{float64}, channelTypeArray::Ptr{int32}, arraySize::uInt32)::int32
end

# automatic type deduction for variadic arguments may not be what you want, please use with caution
@generated function DAQmxGetAnalogPowerUpStates(deviceName, channelName, state, channelType, va_list...)
        :(@ccall(libnidaq.DAQmxGetAnalogPowerUpStates(deviceName::Ptr{Cchar}, channelName::Ptr{Cchar}, state::Ptr{float64}, channelType::int32; $(to_c_type_pairs(va_list)...))::int32))
    end

function DAQmxGetAnalogPowerUpStatesWithOutputType(channelNames, stateArray, channelTypeArray, arraySizePtr)
    @ccall libnidaq.DAQmxGetAnalogPowerUpStatesWithOutputType(channelNames::Ptr{Cchar}, stateArray::Ptr{float64}, channelTypeArray::Ptr{int32}, arraySizePtr::Ptr{uInt32})::int32
end

function DAQmxSetDigitalLogicFamilyPowerUpState(deviceName, logicFamily)
    @ccall libnidaq.DAQmxSetDigitalLogicFamilyPowerUpState(deviceName::Ptr{Cchar}, logicFamily::int32)::int32
end

function DAQmxGetDigitalLogicFamilyPowerUpState(deviceName, logicFamily)
    @ccall libnidaq.DAQmxGetDigitalLogicFamilyPowerUpState(deviceName::Ptr{Cchar}, logicFamily::Ptr{int32})::int32
end

function DAQmxAddNetworkDevice(IPAddress, deviceName, attemptReservation, timeout, deviceNameOut, deviceNameOutBufferSize)
    @ccall libnidaq.DAQmxAddNetworkDevice(IPAddress::Ptr{Cchar}, deviceName::Ptr{Cchar}, attemptReservation::bool32, timeout::float64, deviceNameOut::Ptr{Cchar}, deviceNameOutBufferSize::uInt32)::int32
end

function DAQmxDeleteNetworkDevice(deviceName)
    @ccall libnidaq.DAQmxDeleteNetworkDevice(deviceName::Ptr{Cchar})::int32
end

function DAQmxReserveNetworkDevice(deviceName, overrideReservation)
    @ccall libnidaq.DAQmxReserveNetworkDevice(deviceName::Ptr{Cchar}, overrideReservation::bool32)::int32
end

function DAQmxUnreserveNetworkDevice(deviceName)
    @ccall libnidaq.DAQmxUnreserveNetworkDevice(deviceName::Ptr{Cchar})::int32
end

function DAQmxAutoConfigureCDAQSyncConnections(chassisDevicesPorts, timeout)
    @ccall libnidaq.DAQmxAutoConfigureCDAQSyncConnections(chassisDevicesPorts::Ptr{Cchar}, timeout::float64)::int32
end

function DAQmxGetAutoConfiguredCDAQSyncConnections(portList, portListSize)
    @ccall libnidaq.DAQmxGetAutoConfiguredCDAQSyncConnections(portList::Ptr{Cchar}, portListSize::uInt32)::int32
end

function DAQmxAreConfiguredCDAQSyncPortsDisconnected(chassisDevicesPorts, timeout, disconnectedPortsExist)
    @ccall libnidaq.DAQmxAreConfiguredCDAQSyncPortsDisconnected(chassisDevicesPorts::Ptr{Cchar}, timeout::float64, disconnectedPortsExist::Ptr{bool32})::int32
end

function DAQmxGetDisconnectedCDAQSyncPorts(portList, portListSize)
    @ccall libnidaq.DAQmxGetDisconnectedCDAQSyncPorts(portList::Ptr{Cchar}, portListSize::uInt32)::int32
end

function DAQmxAddCDAQSyncConnection(portList)
    @ccall libnidaq.DAQmxAddCDAQSyncConnection(portList::Ptr{Cchar})::int32
end

function DAQmxRemoveCDAQSyncConnection(portList)
    @ccall libnidaq.DAQmxRemoveCDAQSyncConnection(portList::Ptr{Cchar})::int32
end

function DAQmxGetErrorString(errorCode, errorString, bufferSize)
    @ccall libnidaq.DAQmxGetErrorString(errorCode::int32, errorString::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetExtendedErrorInfo(errorString, bufferSize)
    @ccall libnidaq.DAQmxGetExtendedErrorInfo(errorString::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetBufInputBufSize(taskHandle, data)
    @ccall libnidaq.DAQmxGetBufInputBufSize(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxSetBufInputBufSize(taskHandle, data)
    @ccall libnidaq.DAQmxSetBufInputBufSize(taskHandle::TaskHandle, data::uInt32)::int32
end

function DAQmxResetBufInputBufSize(taskHandle)
    @ccall libnidaq.DAQmxResetBufInputBufSize(taskHandle::TaskHandle)::int32
end

function DAQmxGetBufInputOnbrdBufSize(taskHandle, data)
    @ccall libnidaq.DAQmxGetBufInputOnbrdBufSize(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxGetBufOutputBufSize(taskHandle, data)
    @ccall libnidaq.DAQmxGetBufOutputBufSize(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxSetBufOutputBufSize(taskHandle, data)
    @ccall libnidaq.DAQmxSetBufOutputBufSize(taskHandle::TaskHandle, data::uInt32)::int32
end

function DAQmxResetBufOutputBufSize(taskHandle)
    @ccall libnidaq.DAQmxResetBufOutputBufSize(taskHandle::TaskHandle)::int32
end

function DAQmxGetBufOutputOnbrdBufSize(taskHandle, data)
    @ccall libnidaq.DAQmxGetBufOutputOnbrdBufSize(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxSetBufOutputOnbrdBufSize(taskHandle, data)
    @ccall libnidaq.DAQmxSetBufOutputOnbrdBufSize(taskHandle::TaskHandle, data::uInt32)::int32
end

function DAQmxResetBufOutputOnbrdBufSize(taskHandle)
    @ccall libnidaq.DAQmxResetBufOutputOnbrdBufSize(taskHandle::TaskHandle)::int32
end

function DAQmxGetSelfCalSupported(deviceName, data)
    @ccall libnidaq.DAQmxGetSelfCalSupported(deviceName::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetSelfCalLastTemp(deviceName, data)
    @ccall libnidaq.DAQmxGetSelfCalLastTemp(deviceName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetExtCalRecommendedInterval(deviceName, data)
    @ccall libnidaq.DAQmxGetExtCalRecommendedInterval(deviceName::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetExtCalLastTemp(deviceName, data)
    @ccall libnidaq.DAQmxGetExtCalLastTemp(deviceName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetCalUserDefinedInfo(deviceName, data, bufferSize)
    @ccall libnidaq.DAQmxGetCalUserDefinedInfo(deviceName::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCalUserDefinedInfo(deviceName, data)
    @ccall libnidaq.DAQmxSetCalUserDefinedInfo(deviceName::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxGetCalUserDefinedInfoMaxSize(deviceName, data)
    @ccall libnidaq.DAQmxGetCalUserDefinedInfoMaxSize(deviceName::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetCalDevTemp(deviceName, data)
    @ccall libnidaq.DAQmxGetCalDevTemp(deviceName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetCalAccConnectionCount(deviceName, data)
    @ccall libnidaq.DAQmxGetCalAccConnectionCount(deviceName::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCalAccConnectionCount(deviceName, data)
    @ccall libnidaq.DAQmxSetCalAccConnectionCount(deviceName::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxGetCalRecommendedAccConnectionCountLimit(deviceName, data)
    @ccall libnidaq.DAQmxGetCalRecommendedAccConnectionCountLimit(deviceName::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetAIMax(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIMax(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIMax(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIMax(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIMax(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIMax(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIMin(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIMin(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIMin(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIMin(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIMin(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIMin(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAICustomScaleName(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetAICustomScaleName(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAICustomScaleName(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAICustomScaleName(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetAICustomScaleName(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAICustomScaleName(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIMeasType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIMeasType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetAIVoltageUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIVoltageUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIVoltageUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIVoltageUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIVoltageUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIVoltageUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIVoltagedBRef(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIVoltagedBRef(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIVoltagedBRef(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIVoltagedBRef(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIVoltagedBRef(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIVoltagedBRef(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIVoltageACRMSUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIVoltageACRMSUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIVoltageACRMSUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIVoltageACRMSUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIVoltageACRMSUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIVoltageACRMSUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAITempUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAITempUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAITempUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAITempUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAITempUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAITempUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIThrmcplType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIThrmcplType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIThrmcplType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIThrmcplType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIThrmcplType(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIThrmcplType(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIThrmcplScaleType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIThrmcplScaleType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIThrmcplScaleType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIThrmcplScaleType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIThrmcplScaleType(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIThrmcplScaleType(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIThrmcplCJCSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIThrmcplCJCSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetAIThrmcplCJCVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIThrmcplCJCVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIThrmcplCJCVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIThrmcplCJCVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIThrmcplCJCVal(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIThrmcplCJCVal(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIThrmcplCJCChan(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetAIThrmcplCJCChan(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetAIRTDType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRTDType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIRTDType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIRTDType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIRTDType(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIRTDType(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIRTDR0(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRTDR0(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIRTDR0(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIRTDR0(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIRTDR0(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIRTDR0(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIRTDA(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRTDA(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIRTDA(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIRTDA(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIRTDA(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIRTDA(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIRTDB(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRTDB(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIRTDB(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIRTDB(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIRTDB(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIRTDB(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIRTDC(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRTDC(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIRTDC(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIRTDC(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIRTDC(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIRTDC(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIThrmstrA(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIThrmstrA(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIThrmstrA(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIThrmstrA(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIThrmstrA(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIThrmstrA(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIThrmstrB(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIThrmstrB(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIThrmstrB(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIThrmstrB(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIThrmstrB(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIThrmstrB(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIThrmstrC(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIThrmstrC(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIThrmstrC(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIThrmstrC(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIThrmstrC(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIThrmstrC(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIThrmstrR1(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIThrmstrR1(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIThrmstrR1(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIThrmstrR1(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIThrmstrR1(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIThrmstrR1(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIForceReadFromChan(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIForceReadFromChan(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIForceReadFromChan(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIForceReadFromChan(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIForceReadFromChan(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIForceReadFromChan(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAICurrentUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAICurrentUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAICurrentUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAICurrentUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAICurrentUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAICurrentUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAICurrentACRMSUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAICurrentACRMSUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAICurrentACRMSUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAICurrentACRMSUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAICurrentACRMSUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAICurrentACRMSUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIStrainUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIStrainUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIStrainUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIStrainUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIStrainUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIStrainUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIStrainGageForceReadFromChan(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIStrainGageForceReadFromChan(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIStrainGageForceReadFromChan(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIStrainGageForceReadFromChan(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIStrainGageForceReadFromChan(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIStrainGageForceReadFromChan(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIStrainGageGageFactor(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIStrainGageGageFactor(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIStrainGageGageFactor(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIStrainGageGageFactor(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIStrainGageGageFactor(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIStrainGageGageFactor(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIStrainGagePoissonRatio(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIStrainGagePoissonRatio(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIStrainGagePoissonRatio(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIStrainGagePoissonRatio(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIStrainGagePoissonRatio(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIStrainGagePoissonRatio(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIStrainGageCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIStrainGageCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIStrainGageCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIStrainGageCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIStrainGageCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIStrainGageCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIRosetteStrainGageRosetteType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRosetteStrainGageRosetteType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetAIRosetteStrainGageOrientation(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRosetteStrainGageOrientation(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIRosetteStrainGageOrientation(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIRosetteStrainGageOrientation(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIRosetteStrainGageOrientation(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIRosetteStrainGageOrientation(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIRosetteStrainGageStrainChans(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetAIRosetteStrainGageStrainChans(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetAIRosetteStrainGageRosetteMeasType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRosetteStrainGageRosetteMeasType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIRosetteStrainGageRosetteMeasType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIRosetteStrainGageRosetteMeasType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIRosetteStrainGageRosetteMeasType(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIRosetteStrainGageRosetteMeasType(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIResistanceUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIResistanceUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIResistanceUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIResistanceUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIResistanceUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIResistanceUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIFreqUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIFreqUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIFreqUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIFreqUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIFreqUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIFreqUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIFreqThreshVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIFreqThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIFreqThreshVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIFreqThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIFreqThreshVoltage(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIFreqThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIFreqHyst(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIFreqHyst(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIFreqHyst(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIFreqHyst(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIFreqHyst(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIFreqHyst(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAILVDTUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAILVDTUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAILVDTUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAILVDTUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAILVDTUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAILVDTUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAILVDTSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAILVDTSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAILVDTSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAILVDTSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAILVDTSensitivity(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAILVDTSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAILVDTSensitivityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAILVDTSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAILVDTSensitivityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAILVDTSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAILVDTSensitivityUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAILVDTSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIRVDTUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRVDTUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIRVDTUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIRVDTUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIRVDTUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIRVDTUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIRVDTSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRVDTSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIRVDTSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIRVDTSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIRVDTSensitivity(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIRVDTSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIRVDTSensitivityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRVDTSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIRVDTSensitivityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIRVDTSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIRVDTSensitivityUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIRVDTSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIEddyCurrentProxProbeUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIEddyCurrentProxProbeUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIEddyCurrentProxProbeUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIEddyCurrentProxProbeUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIEddyCurrentProxProbeUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIEddyCurrentProxProbeUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIEddyCurrentProxProbeSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIEddyCurrentProxProbeSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIEddyCurrentProxProbeSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIEddyCurrentProxProbeSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIEddyCurrentProxProbeSensitivity(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIEddyCurrentProxProbeSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIEddyCurrentProxProbeSensitivityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIEddyCurrentProxProbeSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIEddyCurrentProxProbeSensitivityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIEddyCurrentProxProbeSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIEddyCurrentProxProbeSensitivityUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIEddyCurrentProxProbeSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIPowerUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIPowerUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIPowerUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIPowerUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIPowerUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIPowerUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAICalculatedPowerVoltageMax(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAICalculatedPowerVoltageMax(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAICalculatedPowerVoltageMax(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAICalculatedPowerVoltageMax(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAICalculatedPowerVoltageMax(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAICalculatedPowerVoltageMax(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAICalculatedPowerVoltageMin(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAICalculatedPowerVoltageMin(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAICalculatedPowerVoltageMin(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAICalculatedPowerVoltageMin(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAICalculatedPowerVoltageMin(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAICalculatedPowerVoltageMin(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAICalculatedPowerCurrentMax(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAICalculatedPowerCurrentMax(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAICalculatedPowerCurrentMax(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAICalculatedPowerCurrentMax(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAICalculatedPowerCurrentMax(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAICalculatedPowerCurrentMax(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAICalculatedPowerCurrentMin(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAICalculatedPowerCurrentMin(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAICalculatedPowerCurrentMin(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAICalculatedPowerCurrentMin(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAICalculatedPowerCurrentMin(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAICalculatedPowerCurrentMin(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAISoundPressureMaxSoundPressureLvl(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAISoundPressureMaxSoundPressureLvl(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAISoundPressureMaxSoundPressureLvl(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAISoundPressureMaxSoundPressureLvl(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAISoundPressureMaxSoundPressureLvl(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAISoundPressureMaxSoundPressureLvl(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAISoundPressureUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAISoundPressureUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAISoundPressureUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAISoundPressureUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAISoundPressureUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAISoundPressureUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAISoundPressuredBRef(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAISoundPressuredBRef(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAISoundPressuredBRef(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAISoundPressuredBRef(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAISoundPressuredBRef(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAISoundPressuredBRef(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIMicrophoneSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIMicrophoneSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIMicrophoneSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIMicrophoneSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIMicrophoneSensitivity(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIMicrophoneSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIAccelUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIAccelUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIAccelUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIAccelUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIAccelUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIAccelUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIAcceldBRef(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIAcceldBRef(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIAcceldBRef(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIAcceldBRef(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIAcceldBRef(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIAcceldBRef(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIAccel4WireDCVoltageSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIAccel4WireDCVoltageSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIAccel4WireDCVoltageSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIAccel4WireDCVoltageSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIAccel4WireDCVoltageSensitivity(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIAccel4WireDCVoltageSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIAccel4WireDCVoltageSensitivityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIAccel4WireDCVoltageSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIAccel4WireDCVoltageSensitivityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIAccel4WireDCVoltageSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIAccel4WireDCVoltageSensitivityUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIAccel4WireDCVoltageSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIAccelSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIAccelSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIAccelSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIAccelSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIAccelSensitivity(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIAccelSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIAccelSensitivityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIAccelSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIAccelSensitivityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIAccelSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIAccelSensitivityUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIAccelSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIAccelChargeSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIAccelChargeSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIAccelChargeSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIAccelChargeSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIAccelChargeSensitivity(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIAccelChargeSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIAccelChargeSensitivityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIAccelChargeSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIAccelChargeSensitivityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIAccelChargeSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIAccelChargeSensitivityUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIAccelChargeSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIVelocityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIVelocityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIVelocityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIVelocityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIVelocityUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIVelocityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIVelocityIEPESensordBRef(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIVelocityIEPESensordBRef(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIVelocityIEPESensordBRef(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIVelocityIEPESensordBRef(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIVelocityIEPESensordBRef(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIVelocityIEPESensordBRef(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIVelocityIEPESensorSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIVelocityIEPESensorSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIVelocityIEPESensorSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIVelocityIEPESensorSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIVelocityIEPESensorSensitivity(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIVelocityIEPESensorSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIVelocityIEPESensorSensitivityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIVelocityIEPESensorSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIVelocityIEPESensorSensitivityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIVelocityIEPESensorSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIVelocityIEPESensorSensitivityUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIVelocityIEPESensorSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIForceUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIForceUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIForceUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIForceUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIForceUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIForceUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIForceIEPESensorSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIForceIEPESensorSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIForceIEPESensorSensitivity(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIForceIEPESensorSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIForceIEPESensorSensitivity(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIForceIEPESensorSensitivity(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIForceIEPESensorSensitivityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIForceIEPESensorSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIForceIEPESensorSensitivityUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIForceIEPESensorSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIForceIEPESensorSensitivityUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIForceIEPESensorSensitivityUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIPressureUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIPressureUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIPressureUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIPressureUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIPressureUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIPressureUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAITorqueUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAITorqueUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAITorqueUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAITorqueUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAITorqueUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAITorqueUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIBridgeUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIBridgeUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeElectricalUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeElectricalUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIBridgeElectricalUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeElectricalUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIBridgeElectricalUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeElectricalUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgePhysicalUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgePhysicalUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIBridgePhysicalUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgePhysicalUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIBridgePhysicalUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgePhysicalUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeScaleType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeScaleType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIBridgeScaleType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeScaleType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIBridgeScaleType(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeScaleType(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeTwoPointLinFirstElectricalVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeTwoPointLinFirstElectricalVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIBridgeTwoPointLinFirstElectricalVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeTwoPointLinFirstElectricalVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIBridgeTwoPointLinFirstElectricalVal(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeTwoPointLinFirstElectricalVal(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeTwoPointLinFirstPhysicalVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeTwoPointLinFirstPhysicalVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIBridgeTwoPointLinFirstPhysicalVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeTwoPointLinFirstPhysicalVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIBridgeTwoPointLinFirstPhysicalVal(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeTwoPointLinFirstPhysicalVal(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeTwoPointLinSecondElectricalVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeTwoPointLinSecondElectricalVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIBridgeTwoPointLinSecondElectricalVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeTwoPointLinSecondElectricalVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIBridgeTwoPointLinSecondElectricalVal(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeTwoPointLinSecondElectricalVal(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeTwoPointLinSecondPhysicalVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeTwoPointLinSecondPhysicalVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIBridgeTwoPointLinSecondPhysicalVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeTwoPointLinSecondPhysicalVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIBridgeTwoPointLinSecondPhysicalVal(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeTwoPointLinSecondPhysicalVal(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeTableElectricalVals(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAIBridgeTableElectricalVals(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAIBridgeTableElectricalVals(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAIBridgeTableElectricalVals(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAIBridgeTableElectricalVals(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeTableElectricalVals(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeTablePhysicalVals(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAIBridgeTablePhysicalVals(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAIBridgeTablePhysicalVals(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAIBridgeTablePhysicalVals(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAIBridgeTablePhysicalVals(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeTablePhysicalVals(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgePolyForwardCoeff(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAIBridgePolyForwardCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAIBridgePolyForwardCoeff(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAIBridgePolyForwardCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAIBridgePolyForwardCoeff(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgePolyForwardCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgePolyReverseCoeff(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAIBridgePolyReverseCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAIBridgePolyReverseCoeff(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAIBridgePolyReverseCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAIBridgePolyReverseCoeff(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgePolyReverseCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIChargeUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIChargeUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIChargeUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIChargeUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIChargeUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIChargeUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIIsTEDS(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIIsTEDS(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetAITEDSUnits(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetAITEDSUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetAICoupling(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAICoupling(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAICoupling(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAICoupling(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAICoupling(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAICoupling(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIImpedance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIImpedance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

