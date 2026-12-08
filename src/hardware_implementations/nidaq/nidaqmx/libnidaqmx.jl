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

function DAQmxSetAIImpedance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIImpedance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIImpedance(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIImpedance(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAITermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAITermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAITermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAITermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAITermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAITermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIInputSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetAIInputSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAIInputSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIInputSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetAIInputSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIInputSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIResistanceCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIResistanceCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIResistanceCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIResistanceCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIResistanceCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIResistanceCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAILeadWireResistance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAILeadWireResistance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAILeadWireResistance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAILeadWireResistance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAILeadWireResistance(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAILeadWireResistance(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIBridgeCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIBridgeCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeNomResistance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeNomResistance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIBridgeNomResistance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeNomResistance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIBridgeNomResistance(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeNomResistance(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeInitialVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeInitialVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIBridgeInitialVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeInitialVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIBridgeInitialVoltage(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeInitialVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeInitialRatio(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeInitialRatio(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIBridgeInitialRatio(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeInitialRatio(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIBridgeInitialRatio(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeInitialRatio(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeShuntCalEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeShuntCalEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIBridgeShuntCalEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeShuntCalEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIBridgeShuntCalEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeShuntCalEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeShuntCalSelect(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeShuntCalSelect(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIBridgeShuntCalSelect(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeShuntCalSelect(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIBridgeShuntCalSelect(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeShuntCalSelect(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeShuntCalShuntCalASrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeShuntCalShuntCalASrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIBridgeShuntCalShuntCalASrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeShuntCalShuntCalASrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIBridgeShuntCalShuntCalASrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeShuntCalShuntCalASrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeShuntCalGainAdjust(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeShuntCalGainAdjust(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIBridgeShuntCalGainAdjust(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeShuntCalGainAdjust(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIBridgeShuntCalGainAdjust(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeShuntCalGainAdjust(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeShuntCalShuntCalAResistance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeShuntCalShuntCalAResistance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIBridgeShuntCalShuntCalAResistance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeShuntCalShuntCalAResistance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIBridgeShuntCalShuntCalAResistance(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeShuntCalShuntCalAResistance(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeShuntCalShuntCalAActualResistance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeShuntCalShuntCalAActualResistance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIBridgeShuntCalShuntCalAActualResistance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeShuntCalShuntCalAActualResistance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIBridgeShuntCalShuntCalAActualResistance(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeShuntCalShuntCalAActualResistance(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeShuntCalShuntCalBResistance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeShuntCalShuntCalBResistance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIBridgeShuntCalShuntCalBResistance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeShuntCalShuntCalBResistance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIBridgeShuntCalShuntCalBResistance(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeShuntCalShuntCalBResistance(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeShuntCalShuntCalBActualResistance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeShuntCalShuntCalBActualResistance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIBridgeShuntCalShuntCalBActualResistance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeShuntCalShuntCalBActualResistance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIBridgeShuntCalShuntCalBActualResistance(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeShuntCalShuntCalBActualResistance(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeBalanceCoarsePot(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeBalanceCoarsePot(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIBridgeBalanceCoarsePot(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeBalanceCoarsePot(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIBridgeBalanceCoarsePot(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeBalanceCoarsePot(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIBridgeBalanceFinePot(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIBridgeBalanceFinePot(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIBridgeBalanceFinePot(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIBridgeBalanceFinePot(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIBridgeBalanceFinePot(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIBridgeBalanceFinePot(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAICurrentShuntLoc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAICurrentShuntLoc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAICurrentShuntLoc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAICurrentShuntLoc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAICurrentShuntLoc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAICurrentShuntLoc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAICurrentShuntResistance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAICurrentShuntResistance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAICurrentShuntResistance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAICurrentShuntResistance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAICurrentShuntResistance(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAICurrentShuntResistance(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIExcitSense(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIExcitSense(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIExcitSense(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIExcitSense(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIExcitSense(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIExcitSense(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIExcitSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIExcitSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIExcitSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIExcitSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIExcitSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIExcitSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIExcitVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIExcitVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIExcitVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIExcitVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIExcitVal(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIExcitVal(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIExcitUseForScaling(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIExcitUseForScaling(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIExcitUseForScaling(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIExcitUseForScaling(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIExcitUseForScaling(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIExcitUseForScaling(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIExcitUseMultiplexed(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIExcitUseMultiplexed(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIExcitUseMultiplexed(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIExcitUseMultiplexed(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIExcitUseMultiplexed(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIExcitUseMultiplexed(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIExcitActualVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIExcitActualVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIExcitActualVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIExcitActualVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIExcitActualVal(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIExcitActualVal(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIExcitDCorAC(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIExcitDCorAC(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIExcitDCorAC(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIExcitDCorAC(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIExcitDCorAC(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIExcitDCorAC(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIExcitVoltageOrCurrent(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIExcitVoltageOrCurrent(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIExcitVoltageOrCurrent(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIExcitVoltageOrCurrent(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIExcitVoltageOrCurrent(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIExcitVoltageOrCurrent(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIExcitIdleOutputBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIExcitIdleOutputBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIExcitIdleOutputBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIExcitIdleOutputBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIExcitIdleOutputBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIExcitIdleOutputBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIACExcitFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIACExcitFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIACExcitFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIACExcitFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIACExcitFreq(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIACExcitFreq(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIACExcitSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIACExcitSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIACExcitSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIACExcitSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIACExcitSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIACExcitSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIACExcitWireMode(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIACExcitWireMode(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIACExcitWireMode(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIACExcitWireMode(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIACExcitWireMode(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIACExcitWireMode(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAISensorPowerVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAISensorPowerVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAISensorPowerVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAISensorPowerVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAISensorPowerVoltage(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAISensorPowerVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAISensorPowerCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAISensorPowerCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAISensorPowerCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAISensorPowerCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAISensorPowerCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAISensorPowerCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAISensorPowerType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAISensorPowerType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAISensorPowerType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAISensorPowerType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAISensorPowerType(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAISensorPowerType(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIOpenThrmcplDetectEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIOpenThrmcplDetectEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIOpenThrmcplDetectEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIOpenThrmcplDetectEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIOpenThrmcplDetectEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIOpenThrmcplDetectEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIThrmcplLeadOffsetVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIThrmcplLeadOffsetVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIThrmcplLeadOffsetVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIThrmcplLeadOffsetVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIThrmcplLeadOffsetVoltage(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIThrmcplLeadOffsetVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIAtten(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIAtten(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIAtten(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIAtten(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIAtten(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIAtten(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIProbeAtten(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIProbeAtten(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIProbeAtten(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIProbeAtten(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIProbeAtten(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIProbeAtten(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAILowpassEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAILowpassEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAILowpassEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAILowpassEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAILowpassEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAILowpassEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAILowpassCutoffFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAILowpassCutoffFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAILowpassCutoffFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAILowpassCutoffFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAILowpassCutoffFreq(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAILowpassCutoffFreq(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAILowpassSwitchCapClkSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAILowpassSwitchCapClkSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAILowpassSwitchCapClkSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAILowpassSwitchCapClkSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAILowpassSwitchCapClkSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAILowpassSwitchCapClkSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAILowpassSwitchCapExtClkFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAILowpassSwitchCapExtClkFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAILowpassSwitchCapExtClkFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAILowpassSwitchCapExtClkFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAILowpassSwitchCapExtClkFreq(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAILowpassSwitchCapExtClkFreq(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAILowpassSwitchCapExtClkDiv(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAILowpassSwitchCapExtClkDiv(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetAILowpassSwitchCapExtClkDiv(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAILowpassSwitchCapExtClkDiv(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetAILowpassSwitchCapExtClkDiv(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAILowpassSwitchCapExtClkDiv(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAILowpassSwitchCapOutClkDiv(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAILowpassSwitchCapOutClkDiv(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetAILowpassSwitchCapOutClkDiv(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAILowpassSwitchCapOutClkDiv(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetAILowpassSwitchCapOutClkDiv(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAILowpassSwitchCapOutClkDiv(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDigFltrType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIDigFltrType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIDigFltrType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIDigFltrType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIDigFltrType(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIDigFltrType(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDigFltrResponse(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIDigFltrResponse(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIDigFltrResponse(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIDigFltrResponse(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIDigFltrResponse(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIDigFltrResponse(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDigFltrOrder(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIDigFltrOrder(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetAIDigFltrOrder(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIDigFltrOrder(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetAIDigFltrOrder(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIDigFltrOrder(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDigFltrLowpassCutoffFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIDigFltrLowpassCutoffFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIDigFltrLowpassCutoffFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIDigFltrLowpassCutoffFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIDigFltrLowpassCutoffFreq(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIDigFltrLowpassCutoffFreq(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDigFltrHighpassCutoffFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIDigFltrHighpassCutoffFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIDigFltrHighpassCutoffFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIDigFltrHighpassCutoffFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIDigFltrHighpassCutoffFreq(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIDigFltrHighpassCutoffFreq(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDigFltrBandpassCenterFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIDigFltrBandpassCenterFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIDigFltrBandpassCenterFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIDigFltrBandpassCenterFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIDigFltrBandpassCenterFreq(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIDigFltrBandpassCenterFreq(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDigFltrBandpassWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIDigFltrBandpassWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIDigFltrBandpassWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIDigFltrBandpassWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIDigFltrBandpassWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIDigFltrBandpassWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDigFltrNotchCenterFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIDigFltrNotchCenterFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIDigFltrNotchCenterFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIDigFltrNotchCenterFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIDigFltrNotchCenterFreq(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIDigFltrNotchCenterFreq(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDigFltrNotchWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIDigFltrNotchWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIDigFltrNotchWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIDigFltrNotchWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIDigFltrNotchWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIDigFltrNotchWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDigFltrCoeff(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAIDigFltrCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAIDigFltrCoeff(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAIDigFltrCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAIDigFltrCoeff(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIDigFltrCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIFilterEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIFilterEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIFilterEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIFilterEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIFilterEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIFilterEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIFilterFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIFilterFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIFilterFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIFilterFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIFilterFreq(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIFilterFreq(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIFilterResponse(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIFilterResponse(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIFilterResponse(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIFilterResponse(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIFilterResponse(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIFilterResponse(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIFilterOrder(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIFilterOrder(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetAIFilterOrder(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIFilterOrder(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetAIFilterOrder(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIFilterOrder(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIFilterDelay(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIFilterDelay(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetAIFilterDelayUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIFilterDelayUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIFilterDelayUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIFilterDelayUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIFilterDelayUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIFilterDelayUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIRemoveFilterDelay(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRemoveFilterDelay(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIRemoveFilterDelay(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIRemoveFilterDelay(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIRemoveFilterDelay(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIRemoveFilterDelay(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIFilterDelayAdjustment(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIFilterDelayAdjustment(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIFilterDelayAdjustment(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIFilterDelayAdjustment(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIFilterDelayAdjustment(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIFilterDelayAdjustment(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIAnalogPathDelay(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIAnalogPathDelay(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetAIAnalogPathDelayUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIAnalogPathDelayUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIAnalogPathDelayUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIAnalogPathDelayUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIAnalogPathDelayUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIAnalogPathDelayUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIRemoveAnalogPathDelay(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRemoveAnalogPathDelay(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIRemoveAnalogPathDelay(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIRemoveAnalogPathDelay(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIRemoveAnalogPathDelay(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIRemoveAnalogPathDelay(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIAveragingWinSize(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIAveragingWinSize(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetAIAveragingWinSize(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIAveragingWinSize(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetAIAveragingWinSize(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIAveragingWinSize(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIResolutionUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIResolutionUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetAIResolution(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIResolution(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetAIRawSampSize(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRawSampSize(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetAIRawSampJustification(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRawSampJustification(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetAIADCTimingMode(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIADCTimingMode(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIADCTimingMode(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIADCTimingMode(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIADCTimingMode(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIADCTimingMode(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIADCCustomTimingMode(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIADCCustomTimingMode(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetAIADCCustomTimingMode(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIADCCustomTimingMode(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetAIADCCustomTimingMode(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIADCCustomTimingMode(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDitherEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIDitherEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIDitherEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIDitherEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIDitherEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIDitherEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIChanCalHasValidCalInfo(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIChanCalHasValidCalInfo(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetAIChanCalEnableCal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIChanCalEnableCal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIChanCalEnableCal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIChanCalEnableCal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIChanCalEnableCal(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIChanCalEnableCal(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIChanCalApplyCalIfExp(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIChanCalApplyCalIfExp(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIChanCalApplyCalIfExp(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIChanCalApplyCalIfExp(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIChanCalApplyCalIfExp(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIChanCalApplyCalIfExp(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIChanCalScaleType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIChanCalScaleType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIChanCalScaleType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIChanCalScaleType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIChanCalScaleType(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIChanCalScaleType(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIChanCalTablePreScaledVals(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAIChanCalTablePreScaledVals(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAIChanCalTablePreScaledVals(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAIChanCalTablePreScaledVals(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAIChanCalTablePreScaledVals(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIChanCalTablePreScaledVals(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIChanCalTableScaledVals(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAIChanCalTableScaledVals(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAIChanCalTableScaledVals(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAIChanCalTableScaledVals(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAIChanCalTableScaledVals(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIChanCalTableScaledVals(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIChanCalPolyForwardCoeff(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAIChanCalPolyForwardCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAIChanCalPolyForwardCoeff(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAIChanCalPolyForwardCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAIChanCalPolyForwardCoeff(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIChanCalPolyForwardCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIChanCalPolyReverseCoeff(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAIChanCalPolyReverseCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAIChanCalPolyReverseCoeff(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAIChanCalPolyReverseCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAIChanCalPolyReverseCoeff(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIChanCalPolyReverseCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIChanCalOperatorName(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetAIChanCalOperatorName(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAIChanCalOperatorName(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIChanCalOperatorName(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetAIChanCalOperatorName(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIChanCalOperatorName(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIChanCalDesc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetAIChanCalDesc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAIChanCalDesc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIChanCalDesc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetAIChanCalDesc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIChanCalDesc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIChanCalVerifRefVals(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAIChanCalVerifRefVals(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAIChanCalVerifRefVals(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAIChanCalVerifRefVals(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAIChanCalVerifRefVals(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIChanCalVerifRefVals(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIChanCalVerifAcqVals(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAIChanCalVerifAcqVals(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAIChanCalVerifAcqVals(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAIChanCalVerifAcqVals(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAIChanCalVerifAcqVals(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIChanCalVerifAcqVals(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIRngHigh(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRngHigh(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIRngHigh(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIRngHigh(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIRngHigh(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIRngHigh(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIRngLow(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRngLow(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIRngLow(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIRngLow(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIRngLow(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIRngLow(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDCOffset(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIDCOffset(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIDCOffset(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIDCOffset(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIDCOffset(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIDCOffset(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIGain(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIGain(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIGain(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIGain(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIGain(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIGain(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAISampAndHoldEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAISampAndHoldEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAISampAndHoldEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAISampAndHoldEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAISampAndHoldEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAISampAndHoldEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIAutoZeroMode(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIAutoZeroMode(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIAutoZeroMode(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIAutoZeroMode(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIAutoZeroMode(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIAutoZeroMode(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIChopEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIChopEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIChopEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIChopEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIChopEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIChopEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDataXferMaxRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIDataXferMaxRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIDataXferMaxRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIDataXferMaxRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIDataXferMaxRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIDataXferMaxRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDataXferMech(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIDataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIDataXferMech(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIDataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIDataXferMech(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIDataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDataXferReqCond(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIDataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIDataXferReqCond(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIDataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIDataXferReqCond(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIDataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDataXferCustomThreshold(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIDataXferCustomThreshold(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetAIDataXferCustomThreshold(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIDataXferCustomThreshold(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetAIDataXferCustomThreshold(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIDataXferCustomThreshold(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIUsbXferReqSize(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetAIUsbXferReqSize(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetAIUsbXferReqSize(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIUsbXferReqCount(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetAIUsbXferReqCount(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetAIUsbXferReqCount(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIMemMapEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIMemMapEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIMemMapEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIRawDataCompressionType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIRawDataCompressionType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIRawDataCompressionType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIRawDataCompressionType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIRawDataCompressionType(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIRawDataCompressionType(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAILossyLSBRemovalCompressedSampSize(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAILossyLSBRemovalCompressedSampSize(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetAILossyLSBRemovalCompressedSampSize(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAILossyLSBRemovalCompressedSampSize(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetAILossyLSBRemovalCompressedSampSize(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAILossyLSBRemovalCompressedSampSize(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIDevScalingCoeff(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAIDevScalingCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetAIEnhancedAliasRejectionEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIEnhancedAliasRejectionEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIEnhancedAliasRejectionEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIEnhancedAliasRejectionEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIEnhancedAliasRejectionEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIEnhancedAliasRejectionEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIOpenChanDetectEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIOpenChanDetectEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIOpenChanDetectEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIOpenChanDetectEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIOpenChanDetectEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIOpenChanDetectEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIInputLimitsFaultDetectUpperLimit(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIInputLimitsFaultDetectUpperLimit(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIInputLimitsFaultDetectUpperLimit(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIInputLimitsFaultDetectUpperLimit(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIInputLimitsFaultDetectUpperLimit(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIInputLimitsFaultDetectUpperLimit(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIInputLimitsFaultDetectLowerLimit(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIInputLimitsFaultDetectLowerLimit(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIInputLimitsFaultDetectLowerLimit(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIInputLimitsFaultDetectLowerLimit(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIInputLimitsFaultDetectLowerLimit(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIInputLimitsFaultDetectLowerLimit(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIInputLimitsFaultDetectEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIInputLimitsFaultDetectEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIInputLimitsFaultDetectEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIInputLimitsFaultDetectEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIInputLimitsFaultDetectEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIInputLimitsFaultDetectEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIPowerSupplyFaultDetectEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIPowerSupplyFaultDetectEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIPowerSupplyFaultDetectEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIPowerSupplyFaultDetectEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIPowerSupplyFaultDetectEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIPowerSupplyFaultDetectEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAIOvercurrentDetectEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAIOvercurrentDetectEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIOvercurrentDetectEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAIOvercurrentDetectEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIOvercurrentDetectEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAIOvercurrentDetectEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOMax(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOMax(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAOMax(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOMax(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAOMax(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOMax(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOMin(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOMin(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAOMin(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOMin(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAOMin(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOMin(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOCustomScaleName(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetAOCustomScaleName(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAOCustomScaleName(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOCustomScaleName(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetAOCustomScaleName(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOCustomScaleName(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOOutputType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOOutputType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetAOVoltageUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOVoltageUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAOVoltageUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOVoltageUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAOVoltageUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOVoltageUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOVoltageCurrentLimit(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOVoltageCurrentLimit(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAOVoltageCurrentLimit(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOVoltageCurrentLimit(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAOVoltageCurrentLimit(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOVoltageCurrentLimit(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOCurrentUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOCurrentUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAOCurrentUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOCurrentUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAOCurrentUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOCurrentUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOFuncGenType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOFuncGenType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAOFuncGenType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOFuncGenType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAOFuncGenType(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOFuncGenType(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOFuncGenFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOFuncGenFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAOFuncGenFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOFuncGenFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAOFuncGenFreq(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOFuncGenFreq(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOFuncGenAmplitude(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOFuncGenAmplitude(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAOFuncGenAmplitude(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOFuncGenAmplitude(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAOFuncGenAmplitude(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOFuncGenAmplitude(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOFuncGenOffset(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOFuncGenOffset(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAOFuncGenOffset(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOFuncGenOffset(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAOFuncGenOffset(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOFuncGenOffset(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOFuncGenStartPhase(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOFuncGenStartPhase(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAOFuncGenStartPhase(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOFuncGenStartPhase(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAOFuncGenStartPhase(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOFuncGenStartPhase(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOFuncGenSquareDutyCycle(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOFuncGenSquareDutyCycle(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAOFuncGenSquareDutyCycle(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOFuncGenSquareDutyCycle(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAOFuncGenSquareDutyCycle(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOFuncGenSquareDutyCycle(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOFuncGenModulationType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOFuncGenModulationType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAOFuncGenModulationType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOFuncGenModulationType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAOFuncGenModulationType(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOFuncGenModulationType(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOFuncGenFMDeviation(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOFuncGenFMDeviation(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAOFuncGenFMDeviation(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOFuncGenFMDeviation(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAOFuncGenFMDeviation(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOFuncGenFMDeviation(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOOutputImpedance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOOutputImpedance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAOOutputImpedance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOOutputImpedance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAOOutputImpedance(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOOutputImpedance(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOLoadImpedance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOLoadImpedance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAOLoadImpedance(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOLoadImpedance(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAOLoadImpedance(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOLoadImpedance(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOIdleOutputBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOIdleOutputBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAOIdleOutputBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOIdleOutputBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAOIdleOutputBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOIdleOutputBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAOTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAOTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOCommonModeOffset(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOCommonModeOffset(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAOCommonModeOffset(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOCommonModeOffset(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAOCommonModeOffset(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOCommonModeOffset(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOResolutionUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOResolutionUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAOResolutionUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOResolutionUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAOResolutionUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOResolutionUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOResolution(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOResolution(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetAODACRngHigh(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAODACRngHigh(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAODACRngHigh(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAODACRngHigh(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAODACRngHigh(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAODACRngHigh(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAODACRngLow(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAODACRngLow(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAODACRngLow(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAODACRngLow(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAODACRngLow(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAODACRngLow(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAODACRefConnToGnd(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAODACRefConnToGnd(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAODACRefConnToGnd(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAODACRefConnToGnd(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAODACRefConnToGnd(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAODACRefConnToGnd(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAODACRefAllowConnToGnd(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAODACRefAllowConnToGnd(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAODACRefAllowConnToGnd(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAODACRefAllowConnToGnd(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAODACRefAllowConnToGnd(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAODACRefAllowConnToGnd(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAODACRefSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAODACRefSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAODACRefSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAODACRefSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAODACRefSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAODACRefSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAODACRefExtSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetAODACRefExtSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAODACRefExtSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAODACRefExtSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetAODACRefExtSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAODACRefExtSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAODACRefVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAODACRefVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAODACRefVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAODACRefVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAODACRefVal(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAODACRefVal(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAODACOffsetSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAODACOffsetSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAODACOffsetSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAODACOffsetSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAODACOffsetSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAODACOffsetSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAODACOffsetExtSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetAODACOffsetExtSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAODACOffsetExtSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAODACOffsetExtSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetAODACOffsetExtSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAODACOffsetExtSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAODACOffsetVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAODACOffsetVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAODACOffsetVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAODACOffsetVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAODACOffsetVal(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAODACOffsetVal(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOReglitchEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOReglitchEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAOReglitchEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOReglitchEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAOReglitchEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOReglitchEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOFilterDelay(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOFilterDelay(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAOFilterDelay(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOFilterDelay(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAOFilterDelay(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOFilterDelay(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOFilterDelayUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOFilterDelayUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAOFilterDelayUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOFilterDelayUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAOFilterDelayUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOFilterDelayUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOFilterDelayAdjustment(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOFilterDelayAdjustment(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAOFilterDelayAdjustment(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOFilterDelayAdjustment(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAOFilterDelayAdjustment(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOFilterDelayAdjustment(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOGain(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOGain(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAOGain(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOGain(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAOGain(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOGain(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOUseOnlyOnBrdMem(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOUseOnlyOnBrdMem(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAOUseOnlyOnBrdMem(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOUseOnlyOnBrdMem(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAOUseOnlyOnBrdMem(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOUseOnlyOnBrdMem(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAODataXferMech(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAODataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAODataXferMech(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAODataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAODataXferMech(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAODataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAODataXferReqCond(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAODataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAODataXferReqCond(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAODataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAODataXferReqCond(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAODataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOUsbXferReqSize(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetAOUsbXferReqSize(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetAOUsbXferReqSize(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOUsbXferReqCount(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetAOUsbXferReqCount(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetAOUsbXferReqCount(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAOMemMapEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAOMemMapEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAOMemMapEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetAODevScalingCoeff(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAODevScalingCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetAOEnhancedImageRejectionEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetAOEnhancedImageRejectionEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAOEnhancedImageRejectionEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetAOEnhancedImageRejectionEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAOEnhancedImageRejectionEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetAOEnhancedImageRejectionEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDIInvertLines(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDIInvertLines(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetDIInvertLines(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDIInvertLines(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetDIInvertLines(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDIInvertLines(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDINumLines(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDINumLines(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDIDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDIDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetDIDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDIDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetDIDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDIDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDIDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDIDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetDIDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDIDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetDIDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDIDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDIDigFltrEnableBusMode(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDIDigFltrEnableBusMode(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetDIDigFltrEnableBusMode(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDIDigFltrEnableBusMode(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetDIDigFltrEnableBusMode(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDIDigFltrEnableBusMode(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDIDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetDIDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetDIDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDIDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetDIDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDIDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDIDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDIDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetDIDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDIDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetDIDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDIDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDIDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDIDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetDIDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDIDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetDIDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDIDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDITristate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDITristate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetDITristate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDITristate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetDITristate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDITristate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDILogicFamily(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDILogicFamily(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetDILogicFamily(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDILogicFamily(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetDILogicFamily(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDILogicFamily(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDIDataXferMech(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDIDataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetDIDataXferMech(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDIDataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetDIDataXferMech(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDIDataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDIDataXferReqCond(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDIDataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetDIDataXferReqCond(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDIDataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetDIDataXferReqCond(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDIDataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDIUsbXferReqSize(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDIUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetDIUsbXferReqSize(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDIUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetDIUsbXferReqSize(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDIUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDIUsbXferReqCount(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDIUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetDIUsbXferReqCount(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDIUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetDIUsbXferReqCount(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDIUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDIMemMapEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDIMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetDIMemMapEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDIMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetDIMemMapEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDIMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDIAcquireOn(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDIAcquireOn(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetDIAcquireOn(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDIAcquireOn(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetDIAcquireOn(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDIAcquireOn(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDOOutputDriveType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDOOutputDriveType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetDOOutputDriveType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDOOutputDriveType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetDOOutputDriveType(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDOOutputDriveType(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDOInvertLines(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDOInvertLines(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetDOInvertLines(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDOInvertLines(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetDOInvertLines(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDOInvertLines(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDONumLines(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDONumLines(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDOTristate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDOTristate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetDOTristate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDOTristate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetDOTristate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDOTristate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDOLineStatesStartState(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDOLineStatesStartState(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetDOLineStatesStartState(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDOLineStatesStartState(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetDOLineStatesStartState(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDOLineStatesStartState(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDOLineStatesPausedState(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDOLineStatesPausedState(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetDOLineStatesPausedState(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDOLineStatesPausedState(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetDOLineStatesPausedState(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDOLineStatesPausedState(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDOLineStatesDoneState(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDOLineStatesDoneState(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetDOLineStatesDoneState(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDOLineStatesDoneState(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetDOLineStatesDoneState(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDOLineStatesDoneState(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDOLogicFamily(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDOLogicFamily(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetDOLogicFamily(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDOLogicFamily(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetDOLogicFamily(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDOLogicFamily(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDOOvercurrentLimit(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDOOvercurrentLimit(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetDOOvercurrentLimit(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDOOvercurrentLimit(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetDOOvercurrentLimit(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDOOvercurrentLimit(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDOOvercurrentAutoReenable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDOOvercurrentAutoReenable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetDOOvercurrentAutoReenable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDOOvercurrentAutoReenable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetDOOvercurrentAutoReenable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDOOvercurrentAutoReenable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDOOvercurrentReenablePeriod(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDOOvercurrentReenablePeriod(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetDOOvercurrentReenablePeriod(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDOOvercurrentReenablePeriod(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetDOOvercurrentReenablePeriod(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDOOvercurrentReenablePeriod(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDOUseOnlyOnBrdMem(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDOUseOnlyOnBrdMem(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetDOUseOnlyOnBrdMem(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDOUseOnlyOnBrdMem(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetDOUseOnlyOnBrdMem(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDOUseOnlyOnBrdMem(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDODataXferMech(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDODataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetDODataXferMech(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDODataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetDODataXferMech(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDODataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDODataXferReqCond(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDODataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetDODataXferReqCond(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDODataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetDODataXferReqCond(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDODataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDOUsbXferReqSize(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDOUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetDOUsbXferReqSize(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDOUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetDOUsbXferReqSize(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDOUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDOUsbXferReqCount(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDOUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetDOUsbXferReqCount(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDOUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetDOUsbXferReqCount(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDOUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDOMemMapEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDOMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetDOMemMapEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDOMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetDOMemMapEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDOMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDOGenerateOn(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetDOGenerateOn(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetDOGenerateOn(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetDOGenerateOn(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetDOGenerateOn(taskHandle, channel)
    @ccall libnidaq.DAQmxResetDOGenerateOn(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIMax(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIMax(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIMax(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIMax(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIMax(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIMax(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIMin(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIMin(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIMin(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIMin(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIMin(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIMin(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICustomScaleName(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCICustomScaleName(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCICustomScaleName(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICustomScaleName(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCICustomScaleName(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICustomScaleName(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIMeasType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIMeasType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetCIFreqUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFreqUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIFreqUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFreqUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIFreqUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFreqUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFreqTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIFreqTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIFreqTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFreqTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIFreqTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFreqTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFreqTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFreqTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIFreqTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFreqTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIFreqTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFreqTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFreqLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFreqLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIFreqLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFreqLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIFreqLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFreqLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFreqThreshVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFreqThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIFreqThreshVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFreqThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIFreqThreshVoltage(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFreqThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFreqHyst(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFreqHyst(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIFreqHyst(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFreqHyst(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIFreqHyst(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFreqHyst(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFreqDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFreqDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIFreqDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFreqDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIFreqDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFreqDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFreqDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFreqDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIFreqDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFreqDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIFreqDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFreqDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFreqDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIFreqDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIFreqDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFreqDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIFreqDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFreqDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFreqDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFreqDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIFreqDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFreqDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIFreqDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFreqDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFreqDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFreqDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIFreqDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFreqDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIFreqDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFreqDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFreqStartingEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFreqStartingEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIFreqStartingEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFreqStartingEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIFreqStartingEdge(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFreqStartingEdge(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFreqMeasMeth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFreqMeasMeth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIFreqMeasMeth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFreqMeasMeth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIFreqMeasMeth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFreqMeasMeth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFreqEnableAveraging(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFreqEnableAveraging(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIFreqEnableAveraging(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFreqEnableAveraging(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIFreqEnableAveraging(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFreqEnableAveraging(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFreqMeasTime(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFreqMeasTime(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIFreqMeasTime(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFreqMeasTime(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIFreqMeasTime(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFreqMeasTime(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFreqDiv(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFreqDiv(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCIFreqDiv(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFreqDiv(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCIFreqDiv(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFreqDiv(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPeriodUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPeriodUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPeriodUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPeriodUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPeriodUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPeriodUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPeriodTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIPeriodTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIPeriodTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPeriodTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIPeriodTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPeriodTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPeriodTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPeriodTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPeriodTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPeriodTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPeriodTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPeriodTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPeriodLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPeriodLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPeriodLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPeriodLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPeriodLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPeriodLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPeriodThreshVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPeriodThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIPeriodThreshVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPeriodThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIPeriodThreshVoltage(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPeriodThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPeriodHyst(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPeriodHyst(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIPeriodHyst(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPeriodHyst(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIPeriodHyst(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPeriodHyst(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPeriodDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPeriodDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIPeriodDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPeriodDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIPeriodDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPeriodDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPeriodDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPeriodDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIPeriodDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPeriodDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIPeriodDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPeriodDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPeriodDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIPeriodDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIPeriodDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPeriodDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIPeriodDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPeriodDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPeriodDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPeriodDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIPeriodDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPeriodDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIPeriodDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPeriodDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPeriodDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPeriodDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIPeriodDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPeriodDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIPeriodDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPeriodDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPeriodStartingEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPeriodStartingEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPeriodStartingEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPeriodStartingEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPeriodStartingEdge(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPeriodStartingEdge(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPeriodMeasMeth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPeriodMeasMeth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPeriodMeasMeth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPeriodMeasMeth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPeriodMeasMeth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPeriodMeasMeth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPeriodEnableAveraging(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPeriodEnableAveraging(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIPeriodEnableAveraging(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPeriodEnableAveraging(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIPeriodEnableAveraging(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPeriodEnableAveraging(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPeriodMeasTime(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPeriodMeasTime(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIPeriodMeasTime(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPeriodMeasTime(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIPeriodMeasTime(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPeriodMeasTime(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPeriodDiv(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPeriodDiv(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCIPeriodDiv(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPeriodDiv(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCIPeriodDiv(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPeriodDiv(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCICountEdgesTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCICountEdgesTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCICountEdgesTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCICountEdgesTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCICountEdgesTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCICountEdgesLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCICountEdgesLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesThreshVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICountEdgesThreshVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICountEdgesThreshVoltage(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesHyst(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesHyst(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICountEdgesHyst(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesHyst(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICountEdgesHyst(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesHyst(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCICountEdgesDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCICountEdgesDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICountEdgesDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICountEdgesDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCICountEdgesDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCICountEdgesDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCICountEdgesDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICountEdgesDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICountEdgesDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCICountEdgesDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCICountEdgesDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesDir(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesDir(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCICountEdgesDir(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesDir(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCICountEdgesDir(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesDir(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesDirTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCICountEdgesDirTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCICountEdgesDirTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesDirTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCICountEdgesDirTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesDirTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountDirTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountDirTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCICountEdgesCountDirTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountDirTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCICountEdgesCountDirTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountDirTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountDirLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountDirLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCICountEdgesCountDirLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountDirLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCICountEdgesCountDirLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountDirLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountDirThreshVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountDirThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICountEdgesCountDirThreshVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountDirThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICountEdgesCountDirThreshVoltage(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountDirThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountDirHyst(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountDirHyst(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICountEdgesCountDirHyst(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountDirHyst(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICountEdgesCountDirHyst(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountDirHyst(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountDirDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountDirDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCICountEdgesCountDirDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountDirDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCICountEdgesCountDirDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountDirDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountDirDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountDirDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICountEdgesCountDirDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountDirDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICountEdgesCountDirDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountDirDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountDirDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCICountEdgesCountDirDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCICountEdgesCountDirDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountDirDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCICountEdgesCountDirDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountDirDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountDirDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountDirDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICountEdgesCountDirDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountDirDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICountEdgesCountDirDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountDirDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountDirDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountDirDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCICountEdgesCountDirDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountDirDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCICountEdgesCountDirDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountDirDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesInitialCnt(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesInitialCnt(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCICountEdgesInitialCnt(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesInitialCnt(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCICountEdgesInitialCnt(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesInitialCnt(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesActiveEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesActiveEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCICountEdgesActiveEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesActiveEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCICountEdgesActiveEdge(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesActiveEdge(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountResetEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountResetEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCICountEdgesCountResetEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountResetEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCICountEdgesCountResetEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountResetEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountResetResetCount(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountResetResetCount(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCICountEdgesCountResetResetCount(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountResetResetCount(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCICountEdgesCountResetResetCount(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountResetResetCount(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountResetTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCICountEdgesCountResetTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCICountEdgesCountResetTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountResetTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCICountEdgesCountResetTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountResetTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountResetTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountResetTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCICountEdgesCountResetTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountResetTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCICountEdgesCountResetTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountResetTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountResetLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountResetLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCICountEdgesCountResetLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountResetLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCICountEdgesCountResetLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountResetLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountResetThreshVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountResetThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICountEdgesCountResetThreshVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountResetThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICountEdgesCountResetThreshVoltage(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountResetThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountResetHyst(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountResetHyst(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICountEdgesCountResetHyst(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountResetHyst(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICountEdgesCountResetHyst(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountResetHyst(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountResetDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountResetDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCICountEdgesCountResetDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountResetDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCICountEdgesCountResetDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountResetDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountResetDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountResetDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICountEdgesCountResetDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountResetDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICountEdgesCountResetDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountResetDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountResetDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCICountEdgesCountResetDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCICountEdgesCountResetDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountResetDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCICountEdgesCountResetDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountResetDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountResetDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountResetDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICountEdgesCountResetDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountResetDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICountEdgesCountResetDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountResetDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountResetDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountResetDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCICountEdgesCountResetDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountResetDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCICountEdgesCountResetDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountResetDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesCountResetActiveEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesCountResetActiveEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCICountEdgesCountResetActiveEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesCountResetActiveEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCICountEdgesCountResetActiveEdge(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesCountResetActiveEdge(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesGateEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesGateEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCICountEdgesGateEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesGateEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCICountEdgesGateEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesGateEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesGateTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCICountEdgesGateTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCICountEdgesGateTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesGateTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCICountEdgesGateTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesGateTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesGateTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesGateTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCICountEdgesGateTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesGateTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCICountEdgesGateTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesGateTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesGateLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesGateLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCICountEdgesGateLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesGateLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCICountEdgesGateLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesGateLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesGateThreshVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesGateThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICountEdgesGateThreshVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesGateThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICountEdgesGateThreshVoltage(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesGateThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesGateHyst(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesGateHyst(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICountEdgesGateHyst(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesGateHyst(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICountEdgesGateHyst(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesGateHyst(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesGateDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesGateDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCICountEdgesGateDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesGateDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCICountEdgesGateDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesGateDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesGateDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesGateDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICountEdgesGateDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesGateDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICountEdgesGateDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesGateDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesGateDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCICountEdgesGateDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCICountEdgesGateDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesGateDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCICountEdgesGateDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesGateDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesGateDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesGateDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICountEdgesGateDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesGateDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICountEdgesGateDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesGateDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICountEdgesGateWhen(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICountEdgesGateWhen(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCICountEdgesGateWhen(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICountEdgesGateWhen(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCICountEdgesGateWhen(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICountEdgesGateWhen(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIDutyCycleTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIDutyCycleTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIDutyCycleTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIDutyCycleTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIDutyCycleTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIDutyCycleTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIDutyCycleTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIDutyCycleTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIDutyCycleTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIDutyCycleTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIDutyCycleTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIDutyCycleTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIDutyCycleLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIDutyCycleLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIDutyCycleLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIDutyCycleLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIDutyCycleLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIDutyCycleLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIDutyCycleDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIDutyCycleDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIDutyCycleDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIDutyCycleDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIDutyCycleDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIDutyCycleDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIDutyCycleDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIDutyCycleDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIDutyCycleDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIDutyCycleDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIDutyCycleDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIDutyCycleDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIDutyCycleDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIDutyCycleDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIDutyCycleDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIDutyCycleDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIDutyCycleDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIDutyCycleDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIDutyCycleDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIDutyCycleDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIDutyCycleDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIDutyCycleDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIDutyCycleDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIDutyCycleDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIDutyCycleStartingEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIDutyCycleStartingEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIDutyCycleStartingEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIDutyCycleStartingEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIDutyCycleStartingEdge(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIDutyCycleStartingEdge(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIAngEncoderUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIAngEncoderUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIAngEncoderUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIAngEncoderUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIAngEncoderUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIAngEncoderUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIAngEncoderPulsesPerRev(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIAngEncoderPulsesPerRev(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCIAngEncoderPulsesPerRev(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIAngEncoderPulsesPerRev(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCIAngEncoderPulsesPerRev(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIAngEncoderPulsesPerRev(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIAngEncoderInitialAngle(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIAngEncoderInitialAngle(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIAngEncoderInitialAngle(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIAngEncoderInitialAngle(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIAngEncoderInitialAngle(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIAngEncoderInitialAngle(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCILinEncoderUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCILinEncoderUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCILinEncoderUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCILinEncoderUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCILinEncoderUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCILinEncoderUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCILinEncoderDistPerPulse(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCILinEncoderDistPerPulse(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCILinEncoderDistPerPulse(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCILinEncoderDistPerPulse(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCILinEncoderDistPerPulse(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCILinEncoderDistPerPulse(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCILinEncoderInitialPos(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCILinEncoderInitialPos(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCILinEncoderInitialPos(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCILinEncoderInitialPos(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCILinEncoderInitialPos(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCILinEncoderInitialPos(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderDecodingType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderDecodingType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIEncoderDecodingType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderDecodingType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIEncoderDecodingType(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderDecodingType(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderAInputTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIEncoderAInputTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIEncoderAInputTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderAInputTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIEncoderAInputTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderAInputTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderAInputTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderAInputTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIEncoderAInputTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderAInputTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIEncoderAInputTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderAInputTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderAInputLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderAInputLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIEncoderAInputLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderAInputLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIEncoderAInputLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderAInputLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderAInputDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderAInputDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIEncoderAInputDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderAInputDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIEncoderAInputDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderAInputDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderAInputDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderAInputDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIEncoderAInputDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderAInputDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIEncoderAInputDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderAInputDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderAInputDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIEncoderAInputDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIEncoderAInputDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderAInputDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIEncoderAInputDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderAInputDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderAInputDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderAInputDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIEncoderAInputDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderAInputDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIEncoderAInputDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderAInputDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderAInputDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderAInputDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIEncoderAInputDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderAInputDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIEncoderAInputDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderAInputDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderBInputTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIEncoderBInputTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIEncoderBInputTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderBInputTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIEncoderBInputTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderBInputTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderBInputTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderBInputTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIEncoderBInputTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderBInputTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIEncoderBInputTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderBInputTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderBInputLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderBInputLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIEncoderBInputLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderBInputLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIEncoderBInputLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderBInputLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderBInputDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderBInputDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIEncoderBInputDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderBInputDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIEncoderBInputDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderBInputDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderBInputDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderBInputDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIEncoderBInputDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderBInputDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIEncoderBInputDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderBInputDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderBInputDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIEncoderBInputDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIEncoderBInputDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderBInputDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIEncoderBInputDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderBInputDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderBInputDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderBInputDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIEncoderBInputDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderBInputDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIEncoderBInputDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderBInputDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderBInputDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderBInputDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIEncoderBInputDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderBInputDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIEncoderBInputDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderBInputDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderZInputTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIEncoderZInputTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIEncoderZInputTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderZInputTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIEncoderZInputTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderZInputTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderZInputTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderZInputTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIEncoderZInputTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderZInputTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIEncoderZInputTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderZInputTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderZInputLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderZInputLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIEncoderZInputLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderZInputLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIEncoderZInputLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderZInputLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderZInputDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderZInputDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIEncoderZInputDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderZInputDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIEncoderZInputDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderZInputDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderZInputDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderZInputDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIEncoderZInputDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderZInputDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIEncoderZInputDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderZInputDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderZInputDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIEncoderZInputDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIEncoderZInputDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderZInputDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIEncoderZInputDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderZInputDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderZInputDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderZInputDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIEncoderZInputDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderZInputDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIEncoderZInputDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderZInputDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderZInputDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderZInputDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIEncoderZInputDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderZInputDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIEncoderZInputDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderZInputDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderZIndexEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderZIndexEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIEncoderZIndexEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderZIndexEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIEncoderZIndexEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderZIndexEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderZIndexVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderZIndexVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIEncoderZIndexVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderZIndexVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIEncoderZIndexVal(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderZIndexVal(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIEncoderZIndexPhase(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIEncoderZIndexPhase(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIEncoderZIndexPhase(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIEncoderZIndexPhase(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIEncoderZIndexPhase(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIEncoderZIndexPhase(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseWidthUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseWidthUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPulseWidthUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseWidthUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPulseWidthUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseWidthUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseWidthTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIPulseWidthTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIPulseWidthTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseWidthTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIPulseWidthTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseWidthTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseWidthTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseWidthTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPulseWidthTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseWidthTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPulseWidthTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseWidthTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseWidthLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseWidthLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPulseWidthLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseWidthLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPulseWidthLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseWidthLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseWidthDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseWidthDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIPulseWidthDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseWidthDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIPulseWidthDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseWidthDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseWidthDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseWidthDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIPulseWidthDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseWidthDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIPulseWidthDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseWidthDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseWidthDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIPulseWidthDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIPulseWidthDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseWidthDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIPulseWidthDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseWidthDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseWidthDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseWidthDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIPulseWidthDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseWidthDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIPulseWidthDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseWidthDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseWidthDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseWidthDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIPulseWidthDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseWidthDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIPulseWidthDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseWidthDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseWidthStartingEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseWidthStartingEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPulseWidthStartingEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseWidthStartingEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPulseWidthStartingEdge(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseWidthStartingEdge(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITimestampUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITimestampUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCITimestampUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITimestampUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCITimestampUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITimestampUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITimestampInitialSeconds(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITimestampInitialSeconds(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCITimestampInitialSeconds(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITimestampInitialSeconds(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCITimestampInitialSeconds(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITimestampInitialSeconds(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIGPSSyncMethod(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIGPSSyncMethod(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIGPSSyncMethod(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIGPSSyncMethod(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIGPSSyncMethod(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIGPSSyncMethod(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIGPSSyncSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIGPSSyncSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIGPSSyncSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIGPSSyncSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIGPSSyncSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIGPSSyncSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityAngEncoderUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIVelocityAngEncoderUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIVelocityAngEncoderUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityAngEncoderUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIVelocityAngEncoderUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityAngEncoderUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityAngEncoderPulsesPerRev(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIVelocityAngEncoderPulsesPerRev(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCIVelocityAngEncoderPulsesPerRev(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityAngEncoderPulsesPerRev(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCIVelocityAngEncoderPulsesPerRev(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityAngEncoderPulsesPerRev(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityLinEncoderUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIVelocityLinEncoderUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIVelocityLinEncoderUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityLinEncoderUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIVelocityLinEncoderUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityLinEncoderUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityLinEncoderDistPerPulse(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIVelocityLinEncoderDistPerPulse(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIVelocityLinEncoderDistPerPulse(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityLinEncoderDistPerPulse(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIVelocityLinEncoderDistPerPulse(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityLinEncoderDistPerPulse(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityEncoderDecodingType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIVelocityEncoderDecodingType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIVelocityEncoderDecodingType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityEncoderDecodingType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIVelocityEncoderDecodingType(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityEncoderDecodingType(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityEncoderAInputTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIVelocityEncoderAInputTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIVelocityEncoderAInputTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityEncoderAInputTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIVelocityEncoderAInputTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityEncoderAInputTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityEncoderAInputTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIVelocityEncoderAInputTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIVelocityEncoderAInputTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityEncoderAInputTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIVelocityEncoderAInputTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityEncoderAInputTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityEncoderAInputLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIVelocityEncoderAInputLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIVelocityEncoderAInputLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityEncoderAInputLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIVelocityEncoderAInputLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityEncoderAInputLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityEncoderAInputDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIVelocityEncoderAInputDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIVelocityEncoderAInputDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityEncoderAInputDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIVelocityEncoderAInputDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityEncoderAInputDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityEncoderAInputDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIVelocityEncoderAInputDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIVelocityEncoderAInputDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityEncoderAInputDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIVelocityEncoderAInputDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityEncoderAInputDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityEncoderAInputDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIVelocityEncoderAInputDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIVelocityEncoderAInputDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityEncoderAInputDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIVelocityEncoderAInputDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityEncoderAInputDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityEncoderAInputDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIVelocityEncoderAInputDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIVelocityEncoderAInputDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityEncoderAInputDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIVelocityEncoderAInputDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityEncoderAInputDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityEncoderBInputTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIVelocityEncoderBInputTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIVelocityEncoderBInputTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityEncoderBInputTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIVelocityEncoderBInputTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityEncoderBInputTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityEncoderBInputTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIVelocityEncoderBInputTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIVelocityEncoderBInputTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityEncoderBInputTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIVelocityEncoderBInputTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityEncoderBInputTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityEncoderBInputLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIVelocityEncoderBInputLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIVelocityEncoderBInputLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityEncoderBInputLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIVelocityEncoderBInputLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityEncoderBInputLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityEncoderBInputDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIVelocityEncoderBInputDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIVelocityEncoderBInputDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityEncoderBInputDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIVelocityEncoderBInputDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityEncoderBInputDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityEncoderBInputDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIVelocityEncoderBInputDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIVelocityEncoderBInputDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityEncoderBInputDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIVelocityEncoderBInputDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityEncoderBInputDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityEncoderBInputDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIVelocityEncoderBInputDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIVelocityEncoderBInputDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityEncoderBInputDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIVelocityEncoderBInputDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityEncoderBInputDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityEncoderBInputDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIVelocityEncoderBInputDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIVelocityEncoderBInputDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityEncoderBInputDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIVelocityEncoderBInputDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityEncoderBInputDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityMeasTime(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIVelocityMeasTime(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIVelocityMeasTime(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityMeasTime(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIVelocityMeasTime(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityMeasTime(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIVelocityDiv(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIVelocityDiv(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCIVelocityDiv(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIVelocityDiv(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCIVelocityDiv(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIVelocityDiv(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCITwoEdgeSepUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCITwoEdgeSepUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepFirstTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepFirstTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCITwoEdgeSepFirstTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepFirstTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCITwoEdgeSepFirstTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepFirstTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepFirstTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepFirstTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCITwoEdgeSepFirstTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepFirstTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCITwoEdgeSepFirstTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepFirstTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepFirstLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepFirstLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCITwoEdgeSepFirstLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepFirstLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCITwoEdgeSepFirstLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepFirstLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepFirstDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepFirstDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCITwoEdgeSepFirstDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepFirstDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCITwoEdgeSepFirstDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepFirstDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepFirstDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepFirstDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCITwoEdgeSepFirstDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepFirstDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCITwoEdgeSepFirstDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepFirstDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepFirstDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepFirstDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCITwoEdgeSepFirstDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepFirstDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCITwoEdgeSepFirstDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepFirstDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepFirstDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepFirstDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCITwoEdgeSepFirstDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepFirstDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCITwoEdgeSepFirstDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepFirstDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepFirstDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepFirstDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCITwoEdgeSepFirstDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepFirstDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCITwoEdgeSepFirstDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepFirstDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepFirstEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepFirstEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCITwoEdgeSepFirstEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepFirstEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCITwoEdgeSepFirstEdge(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepFirstEdge(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepSecondTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepSecondTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCITwoEdgeSepSecondTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepSecondTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCITwoEdgeSepSecondTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepSecondTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepSecondTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepSecondTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCITwoEdgeSepSecondTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepSecondTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCITwoEdgeSepSecondTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepSecondTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepSecondLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepSecondLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCITwoEdgeSepSecondLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepSecondLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCITwoEdgeSepSecondLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepSecondLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepSecondDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepSecondDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCITwoEdgeSepSecondDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepSecondDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCITwoEdgeSepSecondDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepSecondDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepSecondDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepSecondDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCITwoEdgeSepSecondDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepSecondDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCITwoEdgeSepSecondDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepSecondDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepSecondDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepSecondDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCITwoEdgeSepSecondDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepSecondDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCITwoEdgeSepSecondDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepSecondDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepSecondDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepSecondDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCITwoEdgeSepSecondDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepSecondDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCITwoEdgeSepSecondDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepSecondDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepSecondDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepSecondDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCITwoEdgeSepSecondDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepSecondDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCITwoEdgeSepSecondDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepSecondDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCITwoEdgeSepSecondEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITwoEdgeSepSecondEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCITwoEdgeSepSecondEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCITwoEdgeSepSecondEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCITwoEdgeSepSecondEdge(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCITwoEdgeSepSecondEdge(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCISemiPeriodUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCISemiPeriodUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCISemiPeriodUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCISemiPeriodUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCISemiPeriodUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCISemiPeriodUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCISemiPeriodTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCISemiPeriodTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCISemiPeriodTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCISemiPeriodTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCISemiPeriodTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCISemiPeriodTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCISemiPeriodTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCISemiPeriodTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCISemiPeriodTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCISemiPeriodTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCISemiPeriodTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCISemiPeriodTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCISemiPeriodLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCISemiPeriodLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCISemiPeriodLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCISemiPeriodLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCISemiPeriodLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCISemiPeriodLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCISemiPeriodDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCISemiPeriodDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCISemiPeriodDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCISemiPeriodDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCISemiPeriodDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCISemiPeriodDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCISemiPeriodDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCISemiPeriodDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCISemiPeriodDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCISemiPeriodDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCISemiPeriodDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCISemiPeriodDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCISemiPeriodDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCISemiPeriodDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCISemiPeriodDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCISemiPeriodDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCISemiPeriodDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCISemiPeriodDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCISemiPeriodDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCISemiPeriodDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCISemiPeriodDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCISemiPeriodDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCISemiPeriodDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCISemiPeriodDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCISemiPeriodDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCISemiPeriodDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCISemiPeriodDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCISemiPeriodDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCISemiPeriodDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCISemiPeriodDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCISemiPeriodStartingEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCISemiPeriodStartingEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCISemiPeriodStartingEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCISemiPeriodStartingEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCISemiPeriodStartingEdge(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCISemiPeriodStartingEdge(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseFreqUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseFreqUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPulseFreqUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseFreqUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPulseFreqUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseFreqUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseFreqTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIPulseFreqTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIPulseFreqTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseFreqTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIPulseFreqTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseFreqTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseFreqTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseFreqTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPulseFreqTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseFreqTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPulseFreqTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseFreqTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseFreqLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseFreqLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPulseFreqLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseFreqLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPulseFreqLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseFreqLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseFreqDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseFreqDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIPulseFreqDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseFreqDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIPulseFreqDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseFreqDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseFreqDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseFreqDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIPulseFreqDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseFreqDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIPulseFreqDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseFreqDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseFreqDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIPulseFreqDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIPulseFreqDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseFreqDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIPulseFreqDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseFreqDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseFreqDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseFreqDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIPulseFreqDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseFreqDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIPulseFreqDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseFreqDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseFreqDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseFreqDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIPulseFreqDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseFreqDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIPulseFreqDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseFreqDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseFreqStartEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseFreqStartEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPulseFreqStartEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseFreqStartEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPulseFreqStartEdge(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseFreqStartEdge(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTimeUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseTimeUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPulseTimeUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTimeUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPulseTimeUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTimeUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTimeTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIPulseTimeTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIPulseTimeTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTimeTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIPulseTimeTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTimeTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTimeTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseTimeTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPulseTimeTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTimeTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPulseTimeTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTimeTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTimeLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseTimeLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPulseTimeLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTimeLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPulseTimeLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTimeLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTimeDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseTimeDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIPulseTimeDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTimeDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIPulseTimeDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTimeDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTimeDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseTimeDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIPulseTimeDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTimeDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIPulseTimeDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTimeDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTimeDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIPulseTimeDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIPulseTimeDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTimeDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIPulseTimeDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTimeDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTimeDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseTimeDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIPulseTimeDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTimeDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIPulseTimeDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTimeDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTimeDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseTimeDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIPulseTimeDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTimeDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIPulseTimeDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTimeDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTimeStartEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseTimeStartEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPulseTimeStartEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTimeStartEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPulseTimeStartEdge(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTimeStartEdge(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTicksTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIPulseTicksTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIPulseTicksTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTicksTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIPulseTicksTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTicksTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTicksTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseTicksTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPulseTicksTermCfg(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTicksTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPulseTicksTermCfg(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTicksTermCfg(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTicksLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseTicksLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPulseTicksLogicLvlBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTicksLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPulseTicksLogicLvlBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTicksLogicLvlBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTicksDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseTicksDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIPulseTicksDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTicksDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIPulseTicksDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTicksDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTicksDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseTicksDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIPulseTicksDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTicksDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIPulseTicksDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTicksDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTicksDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCIPulseTicksDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCIPulseTicksDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTicksDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCIPulseTicksDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTicksDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTicksDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseTicksDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIPulseTicksDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTicksDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIPulseTicksDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTicksDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTicksDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseTicksDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIPulseTicksDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTicksDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIPulseTicksDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTicksDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPulseTicksStartEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPulseTicksStartEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIPulseTicksStartEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPulseTicksStartEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIPulseTicksStartEdge(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPulseTicksStartEdge(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICtrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCICtrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCICtrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICtrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCICtrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICtrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICtrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICtrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICtrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICtrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICtrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICtrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICtrTimebaseActiveEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICtrTimebaseActiveEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCICtrTimebaseActiveEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICtrTimebaseActiveEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCICtrTimebaseActiveEdge(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICtrTimebaseActiveEdge(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICtrTimebaseDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICtrTimebaseDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCICtrTimebaseDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICtrTimebaseDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCICtrTimebaseDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICtrTimebaseDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICtrTimebaseDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICtrTimebaseDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICtrTimebaseDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICtrTimebaseDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICtrTimebaseDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICtrTimebaseDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICtrTimebaseDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCICtrTimebaseDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCICtrTimebaseDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICtrTimebaseDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCICtrTimebaseDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICtrTimebaseDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICtrTimebaseDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICtrTimebaseDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCICtrTimebaseDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICtrTimebaseDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCICtrTimebaseDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICtrTimebaseDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICtrTimebaseDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICtrTimebaseDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCICtrTimebaseDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICtrTimebaseDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCICtrTimebaseDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICtrTimebaseDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIThreshVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIThreshVoltage(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIThreshVoltage(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIThreshVoltage(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFilterEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFilterEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIFilterEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFilterEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIFilterEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFilterEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFilterFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFilterFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIFilterFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFilterFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIFilterFreq(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFilterFreq(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFilterResponse(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFilterResponse(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIFilterResponse(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFilterResponse(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIFilterResponse(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFilterResponse(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFilterOrder(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFilterOrder(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCIFilterOrder(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFilterOrder(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCIFilterOrder(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFilterOrder(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIFilterDelay(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFilterDelay(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetCIFilterDelayUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIFilterDelayUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIFilterDelayUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIFilterDelayUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIFilterDelayUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIFilterDelayUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCICount(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICount(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetCIOutputState(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIOutputState(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetCITCReached(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCITCReached(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetCICtrTimebaseMasterTimebaseDiv(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCICtrTimebaseMasterTimebaseDiv(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCICtrTimebaseMasterTimebaseDiv(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCICtrTimebaseMasterTimebaseDiv(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCICtrTimebaseMasterTimebaseDiv(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCICtrTimebaseMasterTimebaseDiv(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCISampClkOverrunBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCISampClkOverrunBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCISampClkOverrunBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCISampClkOverrunBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCISampClkOverrunBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCISampClkOverrunBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCISampClkOverrunSentinelVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCISampClkOverrunSentinelVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCISampClkOverrunSentinelVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCISampClkOverrunSentinelVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCISampClkOverrunSentinelVal(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCISampClkOverrunSentinelVal(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIDataXferMech(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIDataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIDataXferMech(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIDataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIDataXferMech(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIDataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIDataXferReqCond(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIDataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCIDataXferReqCond(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIDataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCIDataXferReqCond(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIDataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIUsbXferReqSize(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCIUsbXferReqSize(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCIUsbXferReqSize(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIUsbXferReqCount(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCIUsbXferReqCount(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCIUsbXferReqCount(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIMemMapEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIMemMapEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIMemMapEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCINumPossiblyInvalidSamps(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCINumPossiblyInvalidSamps(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetCIDupCountPrevent(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIDupCountPrevent(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCIDupCountPrevent(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIDupCountPrevent(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCIDupCountPrevent(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIDupCountPrevent(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIPrescaler(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIPrescaler(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCIPrescaler(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIPrescaler(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCIPrescaler(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIPrescaler(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCIMaxMeasPeriod(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCIMaxMeasPeriod(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCIMaxMeasPeriod(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCIMaxMeasPeriod(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCIMaxMeasPeriod(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCIMaxMeasPeriod(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOOutputType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOOutputType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetCOPulseIdleState(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOPulseIdleState(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCOPulseIdleState(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOPulseIdleState(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCOPulseIdleState(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOPulseIdleState(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOPulseTerm(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCOPulseTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCOPulseTerm(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOPulseTerm(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCOPulseTerm(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOPulseTerm(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOPulseTimeUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOPulseTimeUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCOPulseTimeUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOPulseTimeUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCOPulseTimeUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOPulseTimeUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOPulseHighTime(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOPulseHighTime(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCOPulseHighTime(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOPulseHighTime(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCOPulseHighTime(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOPulseHighTime(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOPulseLowTime(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOPulseLowTime(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCOPulseLowTime(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOPulseLowTime(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCOPulseLowTime(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOPulseLowTime(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOPulseTimeInitialDelay(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOPulseTimeInitialDelay(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCOPulseTimeInitialDelay(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOPulseTimeInitialDelay(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCOPulseTimeInitialDelay(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOPulseTimeInitialDelay(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOPulseDutyCyc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOPulseDutyCyc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCOPulseDutyCyc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOPulseDutyCyc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCOPulseDutyCyc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOPulseDutyCyc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOPulseFreqUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOPulseFreqUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCOPulseFreqUnits(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOPulseFreqUnits(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCOPulseFreqUnits(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOPulseFreqUnits(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOPulseFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOPulseFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCOPulseFreq(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOPulseFreq(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCOPulseFreq(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOPulseFreq(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOPulseFreqInitialDelay(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOPulseFreqInitialDelay(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCOPulseFreqInitialDelay(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOPulseFreqInitialDelay(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCOPulseFreqInitialDelay(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOPulseFreqInitialDelay(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOPulseHighTicks(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOPulseHighTicks(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCOPulseHighTicks(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOPulseHighTicks(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCOPulseHighTicks(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOPulseHighTicks(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOPulseLowTicks(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOPulseLowTicks(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCOPulseLowTicks(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOPulseLowTicks(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCOPulseLowTicks(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOPulseLowTicks(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOPulseTicksInitialDelay(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOPulseTicksInitialDelay(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCOPulseTicksInitialDelay(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOPulseTicksInitialDelay(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCOPulseTicksInitialDelay(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOPulseTicksInitialDelay(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOCtrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCOCtrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCOCtrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOCtrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCOCtrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOCtrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOCtrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOCtrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCOCtrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOCtrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCOCtrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOCtrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOCtrTimebaseActiveEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOCtrTimebaseActiveEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCOCtrTimebaseActiveEdge(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOCtrTimebaseActiveEdge(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCOCtrTimebaseActiveEdge(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOCtrTimebaseActiveEdge(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOCtrTimebaseDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOCtrTimebaseDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCOCtrTimebaseDigFltrEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOCtrTimebaseDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCOCtrTimebaseDigFltrEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOCtrTimebaseDigFltrEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOCtrTimebaseDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOCtrTimebaseDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCOCtrTimebaseDigFltrMinPulseWidth(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOCtrTimebaseDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCOCtrTimebaseDigFltrMinPulseWidth(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOCtrTimebaseDigFltrMinPulseWidth(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOCtrTimebaseDigFltrTimebaseSrc(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetCOCtrTimebaseDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetCOCtrTimebaseDigFltrTimebaseSrc(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOCtrTimebaseDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetCOCtrTimebaseDigFltrTimebaseSrc(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOCtrTimebaseDigFltrTimebaseSrc(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOCtrTimebaseDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOCtrTimebaseDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetCOCtrTimebaseDigFltrTimebaseRate(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOCtrTimebaseDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetCOCtrTimebaseDigFltrTimebaseRate(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOCtrTimebaseDigFltrTimebaseRate(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOCtrTimebaseDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOCtrTimebaseDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCOCtrTimebaseDigSyncEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOCtrTimebaseDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCOCtrTimebaseDigSyncEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOCtrTimebaseDigSyncEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOCount(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOCount(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetCOOutputState(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOOutputState(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetCOAutoIncrCnt(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOAutoIncrCnt(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCOAutoIncrCnt(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOAutoIncrCnt(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCOAutoIncrCnt(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOAutoIncrCnt(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOCtrTimebaseMasterTimebaseDiv(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOCtrTimebaseMasterTimebaseDiv(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCOCtrTimebaseMasterTimebaseDiv(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOCtrTimebaseMasterTimebaseDiv(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCOCtrTimebaseMasterTimebaseDiv(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOCtrTimebaseMasterTimebaseDiv(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOPulseDone(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOPulseDone(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetCOEnableInitialDelayOnRetrigger(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOEnableInitialDelayOnRetrigger(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCOEnableInitialDelayOnRetrigger(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOEnableInitialDelayOnRetrigger(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCOEnableInitialDelayOnRetrigger(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOEnableInitialDelayOnRetrigger(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOConstrainedGenMode(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOConstrainedGenMode(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCOConstrainedGenMode(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOConstrainedGenMode(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCOConstrainedGenMode(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOConstrainedGenMode(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOUseOnlyOnBrdMem(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOUseOnlyOnBrdMem(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCOUseOnlyOnBrdMem(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOUseOnlyOnBrdMem(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCOUseOnlyOnBrdMem(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOUseOnlyOnBrdMem(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCODataXferMech(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCODataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCODataXferMech(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCODataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCODataXferMech(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCODataXferMech(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCODataXferReqCond(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCODataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetCODataXferReqCond(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCODataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetCODataXferReqCond(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCODataXferReqCond(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOUsbXferReqSize(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCOUsbXferReqSize(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCOUsbXferReqSize(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOUsbXferReqSize(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOUsbXferReqCount(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCOUsbXferReqCount(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCOUsbXferReqCount(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOUsbXferReqCount(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOMemMapEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetCOMemMapEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetCOMemMapEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOMemMapEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCOPrescaler(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCOPrescaler(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetCOPrescaler(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetCOPrescaler(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetCOPrescaler(taskHandle, channel)
    @ccall libnidaq.DAQmxResetCOPrescaler(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetCORdyForNewVal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetCORdyForNewVal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetPwrVoltageSetpoint(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetPwrVoltageSetpoint(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetPwrVoltageSetpoint(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetPwrVoltageSetpoint(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetPwrVoltageSetpoint(taskHandle, channel)
    @ccall libnidaq.DAQmxResetPwrVoltageSetpoint(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetPwrVoltageDevScalingCoeff(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetPwrVoltageDevScalingCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetPwrCurrentSetpoint(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetPwrCurrentSetpoint(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetPwrCurrentSetpoint(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetPwrCurrentSetpoint(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetPwrCurrentSetpoint(taskHandle, channel)
    @ccall libnidaq.DAQmxResetPwrCurrentSetpoint(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetPwrCurrentDevScalingCoeff(taskHandle, channel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetPwrCurrentDevScalingCoeff(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetPwrOutputEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetPwrOutputEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetPwrOutputEnable(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetPwrOutputEnable(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetPwrOutputEnable(taskHandle, channel)
    @ccall libnidaq.DAQmxResetPwrOutputEnable(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetPwrOutputState(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetPwrOutputState(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetPwrIdleOutputBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetPwrIdleOutputBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetPwrIdleOutputBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetPwrIdleOutputBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetPwrIdleOutputBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetPwrIdleOutputBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetPwrRemoteSense(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetPwrRemoteSense(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetPwrRemoteSense(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetPwrRemoteSense(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetPwrRemoteSense(taskHandle, channel)
    @ccall libnidaq.DAQmxResetPwrRemoteSense(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetChanType(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetChanType(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetPhysicalChanName(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetPhysicalChanName(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetPhysicalChanName(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetPhysicalChanName(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxGetChanDescr(taskHandle, channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetChanDescr(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetChanDescr(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetChanDescr(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetChanDescr(taskHandle, channel)
    @ccall libnidaq.DAQmxResetChanDescr(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetChanIsGlobal(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetChanIsGlobal(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetChanSyncUnlockBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxGetChanSyncUnlockBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetChanSyncUnlockBehavior(taskHandle, channel, data)
    @ccall libnidaq.DAQmxSetChanSyncUnlockBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetChanSyncUnlockBehavior(taskHandle, channel)
    @ccall libnidaq.DAQmxResetChanSyncUnlockBehavior(taskHandle::TaskHandle, channel::Ptr{Cchar})::int32
end

function DAQmxGetDevIsSimulated(device, data)
    @ccall libnidaq.DAQmxGetDevIsSimulated(device::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetDevProductCategory(device, data)
    @ccall libnidaq.DAQmxGetDevProductCategory(device::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetDevProductType(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevProductType(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevProductNum(device, data)
    @ccall libnidaq.DAQmxGetDevProductNum(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevSerialNum(device, data)
    @ccall libnidaq.DAQmxGetDevSerialNum(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevAccessoryProductTypes(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevAccessoryProductTypes(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevAccessoryProductNums(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAccessoryProductNums(device::Ptr{Cchar}, data::Ptr{uInt32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAccessorySerialNums(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAccessorySerialNums(device::Ptr{Cchar}, data::Ptr{uInt32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetCarrierSerialNum(device, data)
    @ccall libnidaq.DAQmxGetCarrierSerialNum(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetFieldDAQDevName(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetFieldDAQDevName(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetFieldDAQBankDevNames(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetFieldDAQBankDevNames(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevIDPinPinNames(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevIDPinPinNames(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevIDPinPinStatuses(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevIDPinPinStatuses(device::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevIDPinMemFamilyCodes(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevIDPinMemFamilyCodes(device::Ptr{Cchar}, data::Ptr{uInt32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevIDPinMemSerialNums(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevIDPinMemSerialNums(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevIDPinMemSizes(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevIDPinMemSizes(device::Ptr{Cchar}, data::Ptr{uInt32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevChassisModuleDevNames(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevChassisModuleDevNames(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevAnlgTrigSupported(device, data)
    @ccall libnidaq.DAQmxGetDevAnlgTrigSupported(device::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetDevDigTrigSupported(device, data)
    @ccall libnidaq.DAQmxGetDevDigTrigSupported(device::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetDevTimeTrigSupported(device, data)
    @ccall libnidaq.DAQmxGetDevTimeTrigSupported(device::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetDevAIPhysicalChans(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevAIPhysicalChans(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevAISupportedMeasTypes(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAISupportedMeasTypes(device::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAIMaxSingleChanRate(device, data)
    @ccall libnidaq.DAQmxGetDevAIMaxSingleChanRate(device::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetDevAIMaxMultiChanRate(device, data)
    @ccall libnidaq.DAQmxGetDevAIMaxMultiChanRate(device::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetDevAIMinRate(device, data)
    @ccall libnidaq.DAQmxGetDevAIMinRate(device::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetDevAISimultaneousSamplingSupported(device, data)
    @ccall libnidaq.DAQmxGetDevAISimultaneousSamplingSupported(device::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetDevAINumSampTimingEngines(device, data)
    @ccall libnidaq.DAQmxGetDevAINumSampTimingEngines(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevAISampModes(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAISampModes(device::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAINumSyncPulseSrcs(device, data)
    @ccall libnidaq.DAQmxGetDevAINumSyncPulseSrcs(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevAITrigUsage(device, data)
    @ccall libnidaq.DAQmxGetDevAITrigUsage(device::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetDevAIVoltageRngs(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAIVoltageRngs(device::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAIVoltageIntExcitDiscreteVals(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAIVoltageIntExcitDiscreteVals(device::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAIVoltageIntExcitRangeVals(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAIVoltageIntExcitRangeVals(device::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAIChargeRngs(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAIChargeRngs(device::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAICurrentRngs(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAICurrentRngs(device::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAICurrentIntExcitDiscreteVals(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAICurrentIntExcitDiscreteVals(device::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAIBridgeRngs(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAIBridgeRngs(device::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAIResistanceRngs(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAIResistanceRngs(device::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAIFreqRngs(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAIFreqRngs(device::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAIGains(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAIGains(device::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAICouplings(device, data)
    @ccall libnidaq.DAQmxGetDevAICouplings(device::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetDevAILowpassCutoffFreqDiscreteVals(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAILowpassCutoffFreqDiscreteVals(device::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAILowpassCutoffFreqRangeVals(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAILowpassCutoffFreqRangeVals(device::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetAIDigFltrTypes(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAIDigFltrTypes(device::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAIDigFltrLowpassCutoffFreqDiscreteVals(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAIDigFltrLowpassCutoffFreqDiscreteVals(device::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAIDigFltrLowpassCutoffFreqRangeVals(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAIDigFltrLowpassCutoffFreqRangeVals(device::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAOPhysicalChans(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevAOPhysicalChans(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevAOSupportedOutputTypes(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAOSupportedOutputTypes(device::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAOMaxRate(device, data)
    @ccall libnidaq.DAQmxGetDevAOMaxRate(device::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetDevAOMinRate(device, data)
    @ccall libnidaq.DAQmxGetDevAOMinRate(device::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetDevAOSampClkSupported(device, data)
    @ccall libnidaq.DAQmxGetDevAOSampClkSupported(device::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetDevAONumSampTimingEngines(device, data)
    @ccall libnidaq.DAQmxGetDevAONumSampTimingEngines(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevAOSampModes(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAOSampModes(device::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAONumSyncPulseSrcs(device, data)
    @ccall libnidaq.DAQmxGetDevAONumSyncPulseSrcs(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevAOTrigUsage(device, data)
    @ccall libnidaq.DAQmxGetDevAOTrigUsage(device::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetDevAOVoltageRngs(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAOVoltageRngs(device::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAOCurrentRngs(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAOCurrentRngs(device::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevAOGains(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevAOGains(device::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevDILines(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevDILines(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevDIPorts(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevDIPorts(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevDIMaxRate(device, data)
    @ccall libnidaq.DAQmxGetDevDIMaxRate(device::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetDevDINumSampTimingEngines(device, data)
    @ccall libnidaq.DAQmxGetDevDINumSampTimingEngines(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevDITrigUsage(device, data)
    @ccall libnidaq.DAQmxGetDevDITrigUsage(device::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetDevDOLines(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevDOLines(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevDOPorts(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevDOPorts(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevDOMaxRate(device, data)
    @ccall libnidaq.DAQmxGetDevDOMaxRate(device::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetDevDONumSampTimingEngines(device, data)
    @ccall libnidaq.DAQmxGetDevDONumSampTimingEngines(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevDOTrigUsage(device, data)
    @ccall libnidaq.DAQmxGetDevDOTrigUsage(device::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetDevCIPhysicalChans(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevCIPhysicalChans(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevCISupportedMeasTypes(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevCISupportedMeasTypes(device::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevCITrigUsage(device, data)
    @ccall libnidaq.DAQmxGetDevCITrigUsage(device::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetDevCISampClkSupported(device, data)
    @ccall libnidaq.DAQmxGetDevCISampClkSupported(device::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetDevCISampModes(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevCISampModes(device::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevCIMaxSize(device, data)
    @ccall libnidaq.DAQmxGetDevCIMaxSize(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevCIMaxTimebase(device, data)
    @ccall libnidaq.DAQmxGetDevCIMaxTimebase(device::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetDevCOPhysicalChans(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevCOPhysicalChans(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevCOSupportedOutputTypes(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevCOSupportedOutputTypes(device::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevCOSampClkSupported(device, data)
    @ccall libnidaq.DAQmxGetDevCOSampClkSupported(device::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetDevCOSampModes(device, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetDevCOSampModes(device::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetDevCOTrigUsage(device, data)
    @ccall libnidaq.DAQmxGetDevCOTrigUsage(device::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetDevCOMaxSize(device, data)
    @ccall libnidaq.DAQmxGetDevCOMaxSize(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevCOMaxTimebase(device, data)
    @ccall libnidaq.DAQmxGetDevCOMaxTimebase(device::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetDevTEDSHWTEDSSupported(device, data)
    @ccall libnidaq.DAQmxGetDevTEDSHWTEDSSupported(device::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetDevNumDMAChans(device, data)
    @ccall libnidaq.DAQmxGetDevNumDMAChans(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevBusType(device, data)
    @ccall libnidaq.DAQmxGetDevBusType(device::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetDevPCIBusNum(device, data)
    @ccall libnidaq.DAQmxGetDevPCIBusNum(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevPCIDevNum(device, data)
    @ccall libnidaq.DAQmxGetDevPCIDevNum(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevPXIChassisNum(device, data)
    @ccall libnidaq.DAQmxGetDevPXIChassisNum(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevPXISlotNum(device, data)
    @ccall libnidaq.DAQmxGetDevPXISlotNum(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevCompactDAQChassisDevName(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevCompactDAQChassisDevName(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevCompactDAQSlotNum(device, data)
    @ccall libnidaq.DAQmxGetDevCompactDAQSlotNum(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevCompactRIOChassisDevName(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevCompactRIOChassisDevName(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevCompactRIOSlotNum(device, data)
    @ccall libnidaq.DAQmxGetDevCompactRIOSlotNum(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevTCPIPHostname(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevTCPIPHostname(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevTCPIPEthernetIP(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevTCPIPEthernetIP(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevTCPIPWirelessIP(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevTCPIPWirelessIP(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevTerminals(device, data, bufferSize)
    @ccall libnidaq.DAQmxGetDevTerminals(device::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDevNumTimeTrigs(device, data)
    @ccall libnidaq.DAQmxGetDevNumTimeTrigs(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetDevNumTimestampEngines(device, data)
    @ccall libnidaq.DAQmxGetDevNumTimestampEngines(device::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetExportedAIConvClkOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedAIConvClkOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedAIConvClkOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedAIConvClkOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedAIConvClkOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedAIConvClkOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedAIConvClkPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedAIConvClkPulsePolarity(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxGetExported10MHzRefClkOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExported10MHzRefClkOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExported10MHzRefClkOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExported10MHzRefClkOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExported10MHzRefClkOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExported10MHzRefClkOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExported20MHzTimebaseOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExported20MHzTimebaseOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExported20MHzTimebaseOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExported20MHzTimebaseOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExported20MHzTimebaseOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExported20MHzTimebaseOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedSampClkOutputBehavior(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedSampClkOutputBehavior(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedSampClkOutputBehavior(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedSampClkOutputBehavior(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedSampClkOutputBehavior(taskHandle)
    @ccall libnidaq.DAQmxResetExportedSampClkOutputBehavior(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedSampClkOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedSampClkOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedSampClkOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedSampClkOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedSampClkOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedSampClkOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedSampClkDelayOffset(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedSampClkDelayOffset(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetExportedSampClkDelayOffset(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedSampClkDelayOffset(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetExportedSampClkDelayOffset(taskHandle)
    @ccall libnidaq.DAQmxResetExportedSampClkDelayOffset(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedSampClkPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedSampClkPulsePolarity(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedSampClkPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedSampClkPulsePolarity(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedSampClkPulsePolarity(taskHandle)
    @ccall libnidaq.DAQmxResetExportedSampClkPulsePolarity(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedSampClkTimebaseOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedSampClkTimebaseOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedSampClkTimebaseOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedSampClkTimebaseOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedSampClkTimebaseOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedSampClkTimebaseOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedDividedSampClkTimebaseOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedDividedSampClkTimebaseOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedDividedSampClkTimebaseOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedDividedSampClkTimebaseOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedDividedSampClkTimebaseOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedDividedSampClkTimebaseOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedAdvTrigOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedAdvTrigOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedAdvTrigOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedAdvTrigOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedAdvTrigOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedAdvTrigOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedAdvTrigPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedAdvTrigPulsePolarity(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxGetExportedAdvTrigPulseWidthUnits(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedAdvTrigPulseWidthUnits(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedAdvTrigPulseWidthUnits(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedAdvTrigPulseWidthUnits(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedAdvTrigPulseWidthUnits(taskHandle)
    @ccall libnidaq.DAQmxResetExportedAdvTrigPulseWidthUnits(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedAdvTrigPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedAdvTrigPulseWidth(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetExportedAdvTrigPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedAdvTrigPulseWidth(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetExportedAdvTrigPulseWidth(taskHandle)
    @ccall libnidaq.DAQmxResetExportedAdvTrigPulseWidth(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedPauseTrigOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedPauseTrigOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedPauseTrigOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedPauseTrigOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedPauseTrigOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedPauseTrigOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedPauseTrigLvlActiveLvl(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedPauseTrigLvlActiveLvl(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedPauseTrigLvlActiveLvl(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedPauseTrigLvlActiveLvl(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedPauseTrigLvlActiveLvl(taskHandle)
    @ccall libnidaq.DAQmxResetExportedPauseTrigLvlActiveLvl(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedRefTrigOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedRefTrigOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedRefTrigOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedRefTrigOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedRefTrigOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedRefTrigOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedRefTrigPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedRefTrigPulsePolarity(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedRefTrigPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedRefTrigPulsePolarity(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedRefTrigPulsePolarity(taskHandle)
    @ccall libnidaq.DAQmxResetExportedRefTrigPulsePolarity(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedStartTrigOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedStartTrigOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedStartTrigOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedStartTrigOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedStartTrigOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedStartTrigOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedStartTrigPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedStartTrigPulsePolarity(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedStartTrigPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedStartTrigPulsePolarity(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedStartTrigPulsePolarity(taskHandle)
    @ccall libnidaq.DAQmxResetExportedStartTrigPulsePolarity(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedAdvCmpltEventOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedAdvCmpltEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedAdvCmpltEventOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedAdvCmpltEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedAdvCmpltEventOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedAdvCmpltEventOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedAdvCmpltEventDelay(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedAdvCmpltEventDelay(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetExportedAdvCmpltEventDelay(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedAdvCmpltEventDelay(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetExportedAdvCmpltEventDelay(taskHandle)
    @ccall libnidaq.DAQmxResetExportedAdvCmpltEventDelay(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedAdvCmpltEventPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedAdvCmpltEventPulsePolarity(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedAdvCmpltEventPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedAdvCmpltEventPulsePolarity(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedAdvCmpltEventPulsePolarity(taskHandle)
    @ccall libnidaq.DAQmxResetExportedAdvCmpltEventPulsePolarity(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedAdvCmpltEventPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedAdvCmpltEventPulseWidth(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetExportedAdvCmpltEventPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedAdvCmpltEventPulseWidth(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetExportedAdvCmpltEventPulseWidth(taskHandle)
    @ccall libnidaq.DAQmxResetExportedAdvCmpltEventPulseWidth(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedAIHoldCmpltEventOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedAIHoldCmpltEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedAIHoldCmpltEventOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedAIHoldCmpltEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedAIHoldCmpltEventOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedAIHoldCmpltEventOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedAIHoldCmpltEventPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedAIHoldCmpltEventPulsePolarity(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedAIHoldCmpltEventPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedAIHoldCmpltEventPulsePolarity(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedAIHoldCmpltEventPulsePolarity(taskHandle)
    @ccall libnidaq.DAQmxResetExportedAIHoldCmpltEventPulsePolarity(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedChangeDetectEventOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedChangeDetectEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedChangeDetectEventOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedChangeDetectEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedChangeDetectEventOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedChangeDetectEventOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedChangeDetectEventPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedChangeDetectEventPulsePolarity(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedChangeDetectEventPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedChangeDetectEventPulsePolarity(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedChangeDetectEventPulsePolarity(taskHandle)
    @ccall libnidaq.DAQmxResetExportedChangeDetectEventPulsePolarity(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedCtrOutEventOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedCtrOutEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedCtrOutEventOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedCtrOutEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedCtrOutEventOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedCtrOutEventOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedCtrOutEventOutputBehavior(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedCtrOutEventOutputBehavior(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedCtrOutEventOutputBehavior(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedCtrOutEventOutputBehavior(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedCtrOutEventOutputBehavior(taskHandle)
    @ccall libnidaq.DAQmxResetExportedCtrOutEventOutputBehavior(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedCtrOutEventPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedCtrOutEventPulsePolarity(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedCtrOutEventPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedCtrOutEventPulsePolarity(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedCtrOutEventPulsePolarity(taskHandle)
    @ccall libnidaq.DAQmxResetExportedCtrOutEventPulsePolarity(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedCtrOutEventToggleIdleState(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedCtrOutEventToggleIdleState(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedCtrOutEventToggleIdleState(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedCtrOutEventToggleIdleState(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedCtrOutEventToggleIdleState(taskHandle)
    @ccall libnidaq.DAQmxResetExportedCtrOutEventToggleIdleState(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedHshkEventOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedHshkEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedHshkEventOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedHshkEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedHshkEventOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedHshkEventOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedHshkEventOutputBehavior(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedHshkEventOutputBehavior(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedHshkEventOutputBehavior(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedHshkEventOutputBehavior(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedHshkEventOutputBehavior(taskHandle)
    @ccall libnidaq.DAQmxResetExportedHshkEventOutputBehavior(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedHshkEventDelay(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedHshkEventDelay(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetExportedHshkEventDelay(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedHshkEventDelay(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetExportedHshkEventDelay(taskHandle)
    @ccall libnidaq.DAQmxResetExportedHshkEventDelay(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedHshkEventInterlockedAssertedLvl(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedHshkEventInterlockedAssertedLvl(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedHshkEventInterlockedAssertedLvl(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedHshkEventInterlockedAssertedLvl(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedHshkEventInterlockedAssertedLvl(taskHandle)
    @ccall libnidaq.DAQmxResetExportedHshkEventInterlockedAssertedLvl(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedHshkEventInterlockedAssertOnStart(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedHshkEventInterlockedAssertOnStart(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetExportedHshkEventInterlockedAssertOnStart(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedHshkEventInterlockedAssertOnStart(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetExportedHshkEventInterlockedAssertOnStart(taskHandle)
    @ccall libnidaq.DAQmxResetExportedHshkEventInterlockedAssertOnStart(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedHshkEventInterlockedDeassertDelay(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedHshkEventInterlockedDeassertDelay(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetExportedHshkEventInterlockedDeassertDelay(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedHshkEventInterlockedDeassertDelay(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetExportedHshkEventInterlockedDeassertDelay(taskHandle)
    @ccall libnidaq.DAQmxResetExportedHshkEventInterlockedDeassertDelay(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedHshkEventPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedHshkEventPulsePolarity(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedHshkEventPulsePolarity(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedHshkEventPulsePolarity(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedHshkEventPulsePolarity(taskHandle)
    @ccall libnidaq.DAQmxResetExportedHshkEventPulsePolarity(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedHshkEventPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedHshkEventPulseWidth(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetExportedHshkEventPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedHshkEventPulseWidth(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetExportedHshkEventPulseWidth(taskHandle)
    @ccall libnidaq.DAQmxResetExportedHshkEventPulseWidth(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedRdyForXferEventOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedRdyForXferEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedRdyForXferEventOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedRdyForXferEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedRdyForXferEventOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedRdyForXferEventOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedRdyForXferEventLvlActiveLvl(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedRdyForXferEventLvlActiveLvl(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedRdyForXferEventLvlActiveLvl(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedRdyForXferEventLvlActiveLvl(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedRdyForXferEventLvlActiveLvl(taskHandle)
    @ccall libnidaq.DAQmxResetExportedRdyForXferEventLvlActiveLvl(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedRdyForXferEventDeassertCond(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedRdyForXferEventDeassertCond(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedRdyForXferEventDeassertCond(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedRdyForXferEventDeassertCond(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedRdyForXferEventDeassertCond(taskHandle)
    @ccall libnidaq.DAQmxResetExportedRdyForXferEventDeassertCond(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedRdyForXferEventDeassertCondCustomThreshold(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedRdyForXferEventDeassertCondCustomThreshold(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxSetExportedRdyForXferEventDeassertCondCustomThreshold(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedRdyForXferEventDeassertCondCustomThreshold(taskHandle::TaskHandle, data::uInt32)::int32
end

function DAQmxResetExportedRdyForXferEventDeassertCondCustomThreshold(taskHandle)
    @ccall libnidaq.DAQmxResetExportedRdyForXferEventDeassertCondCustomThreshold(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedDataActiveEventOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedDataActiveEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedDataActiveEventOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedDataActiveEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedDataActiveEventOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedDataActiveEventOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedDataActiveEventLvlActiveLvl(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedDataActiveEventLvlActiveLvl(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedDataActiveEventLvlActiveLvl(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedDataActiveEventLvlActiveLvl(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedDataActiveEventLvlActiveLvl(taskHandle)
    @ccall libnidaq.DAQmxResetExportedDataActiveEventLvlActiveLvl(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedRdyForStartEventOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedRdyForStartEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedRdyForStartEventOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedRdyForStartEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedRdyForStartEventOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedRdyForStartEventOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedRdyForStartEventLvlActiveLvl(taskHandle, data)
    @ccall libnidaq.DAQmxGetExportedRdyForStartEventLvlActiveLvl(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetExportedRdyForStartEventLvlActiveLvl(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedRdyForStartEventLvlActiveLvl(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetExportedRdyForStartEventLvlActiveLvl(taskHandle)
    @ccall libnidaq.DAQmxResetExportedRdyForStartEventLvlActiveLvl(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedSyncPulseEventOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedSyncPulseEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedSyncPulseEventOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedSyncPulseEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedSyncPulseEventOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedSyncPulseEventOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetExportedWatchdogExpiredEventOutputTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetExportedWatchdogExpiredEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetExportedWatchdogExpiredEventOutputTerm(taskHandle, data)
    @ccall libnidaq.DAQmxSetExportedWatchdogExpiredEventOutputTerm(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetExportedWatchdogExpiredEventOutputTerm(taskHandle)
    @ccall libnidaq.DAQmxResetExportedWatchdogExpiredEventOutputTerm(taskHandle::TaskHandle)::int32
end

function DAQmxGetPersistedChanAuthor(channel, data, bufferSize)
    @ccall libnidaq.DAQmxGetPersistedChanAuthor(channel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetPersistedChanAllowInteractiveEditing(channel, data)
    @ccall libnidaq.DAQmxGetPersistedChanAllowInteractiveEditing(channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetPersistedChanAllowInteractiveDeletion(channel, data)
    @ccall libnidaq.DAQmxGetPersistedChanAllowInteractiveDeletion(channel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetPersistedScaleAuthor(scaleName, data, bufferSize)
    @ccall libnidaq.DAQmxGetPersistedScaleAuthor(scaleName::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetPersistedScaleAllowInteractiveEditing(scaleName, data)
    @ccall libnidaq.DAQmxGetPersistedScaleAllowInteractiveEditing(scaleName::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetPersistedScaleAllowInteractiveDeletion(scaleName, data)
    @ccall libnidaq.DAQmxGetPersistedScaleAllowInteractiveDeletion(scaleName::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetPersistedTaskAuthor(taskName, data, bufferSize)
    @ccall libnidaq.DAQmxGetPersistedTaskAuthor(taskName::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetPersistedTaskAllowInteractiveEditing(taskName, data)
    @ccall libnidaq.DAQmxGetPersistedTaskAllowInteractiveEditing(taskName::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetPersistedTaskAllowInteractiveDeletion(taskName, data)
    @ccall libnidaq.DAQmxGetPersistedTaskAllowInteractiveDeletion(taskName::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetPhysicalChanAISupportedMeasTypes(physicalChannel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetPhysicalChanAISupportedMeasTypes(physicalChannel::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetPhysicalChanAITermCfgs(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanAITermCfgs(physicalChannel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetPhysicalChanAIInputSrcs(physicalChannel, data, bufferSize)
    @ccall libnidaq.DAQmxGetPhysicalChanAIInputSrcs(physicalChannel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetPhysicalChanAISensorPowerTypes(physicalChannel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetPhysicalChanAISensorPowerTypes(physicalChannel::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetPhysicalChanAISensorPowerVoltageRangeVals(physicalChannel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetPhysicalChanAISensorPowerVoltageRangeVals(physicalChannel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetPhysicalChanAIPowerControlVoltage(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanAIPowerControlVoltage(physicalChannel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetPhysicalChanAIPowerControlVoltage(physicalChannel, data)
    @ccall libnidaq.DAQmxSetPhysicalChanAIPowerControlVoltage(physicalChannel::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetPhysicalChanAIPowerControlVoltage(physicalChannel)
    @ccall libnidaq.DAQmxResetPhysicalChanAIPowerControlVoltage(physicalChannel::Ptr{Cchar})::int32
end

function DAQmxGetPhysicalChanAIPowerControlEnable(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanAIPowerControlEnable(physicalChannel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetPhysicalChanAIPowerControlEnable(physicalChannel, data)
    @ccall libnidaq.DAQmxSetPhysicalChanAIPowerControlEnable(physicalChannel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetPhysicalChanAIPowerControlEnable(physicalChannel)
    @ccall libnidaq.DAQmxResetPhysicalChanAIPowerControlEnable(physicalChannel::Ptr{Cchar})::int32
end

function DAQmxGetPhysicalChanAIPowerControlType(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanAIPowerControlType(physicalChannel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetPhysicalChanAIPowerControlType(physicalChannel, data)
    @ccall libnidaq.DAQmxSetPhysicalChanAIPowerControlType(physicalChannel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetPhysicalChanAIPowerControlType(physicalChannel)
    @ccall libnidaq.DAQmxResetPhysicalChanAIPowerControlType(physicalChannel::Ptr{Cchar})::int32
end

function DAQmxGetPhysicalChanAISensorPowerOpenChan(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanAISensorPowerOpenChan(physicalChannel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetPhysicalChanAISensorPowerOvercurrent(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanAISensorPowerOvercurrent(physicalChannel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetPhysicalChanAOSupportedOutputTypes(physicalChannel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetPhysicalChanAOSupportedOutputTypes(physicalChannel::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetPhysicalChanAOSupportedPowerUpOutputTypes(physicalChannel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetPhysicalChanAOSupportedPowerUpOutputTypes(physicalChannel::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetPhysicalChanAOTermCfgs(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanAOTermCfgs(physicalChannel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetPhysicalChanAOManualControlEnable(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanAOManualControlEnable(physicalChannel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetPhysicalChanAOManualControlEnable(physicalChannel, data)
    @ccall libnidaq.DAQmxSetPhysicalChanAOManualControlEnable(physicalChannel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetPhysicalChanAOManualControlEnable(physicalChannel)
    @ccall libnidaq.DAQmxResetPhysicalChanAOManualControlEnable(physicalChannel::Ptr{Cchar})::int32
end

function DAQmxGetPhysicalChanAOManualControlShortDetected(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanAOManualControlShortDetected(physicalChannel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetPhysicalChanAOManualControlAmplitude(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanAOManualControlAmplitude(physicalChannel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetPhysicalChanAOManualControlFreq(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanAOManualControlFreq(physicalChannel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetAOPowerAmpChannelEnable(physicalChannel, data)
    @ccall libnidaq.DAQmxGetAOPowerAmpChannelEnable(physicalChannel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAOPowerAmpChannelEnable(physicalChannel, data)
    @ccall libnidaq.DAQmxSetAOPowerAmpChannelEnable(physicalChannel::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAOPowerAmpChannelEnable(physicalChannel)
    @ccall libnidaq.DAQmxResetAOPowerAmpChannelEnable(physicalChannel::Ptr{Cchar})::int32
end

function DAQmxGetAOPowerAmpScalingCoeff(physicalChannel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAOPowerAmpScalingCoeff(physicalChannel::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetAOPowerAmpOvercurrent(physicalChannel, data)
    @ccall libnidaq.DAQmxGetAOPowerAmpOvercurrent(physicalChannel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetAOPowerAmpGain(physicalChannel, data)
    @ccall libnidaq.DAQmxGetAOPowerAmpGain(physicalChannel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetAOPowerAmpOffset(physicalChannel, data)
    @ccall libnidaq.DAQmxGetAOPowerAmpOffset(physicalChannel::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetPhysicalChanDIPortWidth(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanDIPortWidth(physicalChannel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetPhysicalChanDISampClkSupported(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanDISampClkSupported(physicalChannel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetPhysicalChanDISampModes(physicalChannel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetPhysicalChanDISampModes(physicalChannel::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetPhysicalChanDIChangeDetectSupported(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanDIChangeDetectSupported(physicalChannel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetPhysicalChanDOPortWidth(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanDOPortWidth(physicalChannel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetPhysicalChanDOSampClkSupported(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanDOSampClkSupported(physicalChannel::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetPhysicalChanDOSampModes(physicalChannel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetPhysicalChanDOSampModes(physicalChannel::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetPhysicalChanCISupportedMeasTypes(physicalChannel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetPhysicalChanCISupportedMeasTypes(physicalChannel::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetPhysicalChanCOSupportedOutputTypes(physicalChannel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetPhysicalChanCOSupportedOutputTypes(physicalChannel::Ptr{Cchar}, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetPhysicalChanDigPortLogicFamily(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanDigPortLogicFamily(physicalChannel::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetPhysicalChanDigPortLogicFamily(physicalChannel, data)
    @ccall libnidaq.DAQmxSetPhysicalChanDigPortLogicFamily(physicalChannel::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetPhysicalChanDigPortLogicFamily(physicalChannel)
    @ccall libnidaq.DAQmxResetPhysicalChanDigPortLogicFamily(physicalChannel::Ptr{Cchar})::int32
end

function DAQmxGetPhysicalChanTEDSMfgID(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanTEDSMfgID(physicalChannel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetPhysicalChanTEDSModelNum(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanTEDSModelNum(physicalChannel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetPhysicalChanTEDSSerialNum(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanTEDSSerialNum(physicalChannel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetPhysicalChanTEDSVersionNum(physicalChannel, data)
    @ccall libnidaq.DAQmxGetPhysicalChanTEDSVersionNum(physicalChannel::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetPhysicalChanTEDSVersionLetter(physicalChannel, data, bufferSize)
    @ccall libnidaq.DAQmxGetPhysicalChanTEDSVersionLetter(physicalChannel::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetPhysicalChanTEDSBitStream(physicalChannel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetPhysicalChanTEDSBitStream(physicalChannel::Ptr{Cchar}, data::Ptr{uInt8}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetPhysicalChanTEDSTemplateIDs(physicalChannel, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetPhysicalChanTEDSTemplateIDs(physicalChannel::Ptr{Cchar}, data::Ptr{uInt32}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetReadRelativeTo(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadRelativeTo(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetReadRelativeTo(taskHandle, data)
    @ccall libnidaq.DAQmxSetReadRelativeTo(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetReadRelativeTo(taskHandle)
    @ccall libnidaq.DAQmxResetReadRelativeTo(taskHandle::TaskHandle)::int32
end

function DAQmxGetReadOffset(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadOffset(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetReadOffset(taskHandle, data)
    @ccall libnidaq.DAQmxSetReadOffset(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetReadOffset(taskHandle)
    @ccall libnidaq.DAQmxResetReadOffset(taskHandle::TaskHandle)::int32
end

function DAQmxGetReadChannelsToRead(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetReadChannelsToRead(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetReadChannelsToRead(taskHandle, data)
    @ccall libnidaq.DAQmxSetReadChannelsToRead(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetReadChannelsToRead(taskHandle)
    @ccall libnidaq.DAQmxResetReadChannelsToRead(taskHandle::TaskHandle)::int32
end

function DAQmxGetReadReadAllAvailSamp(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadReadAllAvailSamp(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetReadReadAllAvailSamp(taskHandle, data)
    @ccall libnidaq.DAQmxSetReadReadAllAvailSamp(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetReadReadAllAvailSamp(taskHandle)
    @ccall libnidaq.DAQmxResetReadReadAllAvailSamp(taskHandle::TaskHandle)::int32
end

function DAQmxGetReadAutoStart(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadAutoStart(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetReadAutoStart(taskHandle, data)
    @ccall libnidaq.DAQmxSetReadAutoStart(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetReadAutoStart(taskHandle)
    @ccall libnidaq.DAQmxResetReadAutoStart(taskHandle::TaskHandle)::int32
end

function DAQmxGetReadOverWrite(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadOverWrite(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetReadOverWrite(taskHandle, data)
    @ccall libnidaq.DAQmxSetReadOverWrite(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetReadOverWrite(taskHandle)
    @ccall libnidaq.DAQmxResetReadOverWrite(taskHandle::TaskHandle)::int32
end

function DAQmxGetLoggingFilePath(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetLoggingFilePath(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetLoggingFilePath(taskHandle, data)
    @ccall libnidaq.DAQmxSetLoggingFilePath(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetLoggingFilePath(taskHandle)
    @ccall libnidaq.DAQmxResetLoggingFilePath(taskHandle::TaskHandle)::int32
end

function DAQmxGetLoggingMode(taskHandle, data)
    @ccall libnidaq.DAQmxGetLoggingMode(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetLoggingMode(taskHandle, data)
    @ccall libnidaq.DAQmxSetLoggingMode(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetLoggingMode(taskHandle)
    @ccall libnidaq.DAQmxResetLoggingMode(taskHandle::TaskHandle)::int32
end

function DAQmxGetLoggingTDMSGroupName(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetLoggingTDMSGroupName(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetLoggingTDMSGroupName(taskHandle, data)
    @ccall libnidaq.DAQmxSetLoggingTDMSGroupName(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetLoggingTDMSGroupName(taskHandle)
    @ccall libnidaq.DAQmxResetLoggingTDMSGroupName(taskHandle::TaskHandle)::int32
end

function DAQmxGetLoggingTDMSOperation(taskHandle, data)
    @ccall libnidaq.DAQmxGetLoggingTDMSOperation(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetLoggingTDMSOperation(taskHandle, data)
    @ccall libnidaq.DAQmxSetLoggingTDMSOperation(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetLoggingTDMSOperation(taskHandle)
    @ccall libnidaq.DAQmxResetLoggingTDMSOperation(taskHandle::TaskHandle)::int32
end

function DAQmxGetLoggingPause(taskHandle, data)
    @ccall libnidaq.DAQmxGetLoggingPause(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetLoggingPause(taskHandle, data)
    @ccall libnidaq.DAQmxSetLoggingPause(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetLoggingPause(taskHandle)
    @ccall libnidaq.DAQmxResetLoggingPause(taskHandle::TaskHandle)::int32
end

function DAQmxGetLoggingSampsPerFile(taskHandle, data)
    @ccall libnidaq.DAQmxGetLoggingSampsPerFile(taskHandle::TaskHandle, data::Ptr{uInt64})::int32
end

function DAQmxSetLoggingSampsPerFile(taskHandle, data)
    @ccall libnidaq.DAQmxSetLoggingSampsPerFile(taskHandle::TaskHandle, data::uInt64)::int32
end

function DAQmxResetLoggingSampsPerFile(taskHandle)
    @ccall libnidaq.DAQmxResetLoggingSampsPerFile(taskHandle::TaskHandle)::int32
end

function DAQmxGetLoggingFileWriteSize(taskHandle, data)
    @ccall libnidaq.DAQmxGetLoggingFileWriteSize(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxSetLoggingFileWriteSize(taskHandle, data)
    @ccall libnidaq.DAQmxSetLoggingFileWriteSize(taskHandle::TaskHandle, data::uInt32)::int32
end

function DAQmxResetLoggingFileWriteSize(taskHandle)
    @ccall libnidaq.DAQmxResetLoggingFileWriteSize(taskHandle::TaskHandle)::int32
end

function DAQmxGetLoggingFilePreallocationSize(taskHandle, data)
    @ccall libnidaq.DAQmxGetLoggingFilePreallocationSize(taskHandle::TaskHandle, data::Ptr{uInt64})::int32
end

function DAQmxSetLoggingFilePreallocationSize(taskHandle, data)
    @ccall libnidaq.DAQmxSetLoggingFilePreallocationSize(taskHandle::TaskHandle, data::uInt64)::int32
end

function DAQmxResetLoggingFilePreallocationSize(taskHandle)
    @ccall libnidaq.DAQmxResetLoggingFilePreallocationSize(taskHandle::TaskHandle)::int32
end

function DAQmxGetReadCurrReadPos(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadCurrReadPos(taskHandle::TaskHandle, data::Ptr{uInt64})::int32
end

function DAQmxGetReadAvailSampPerChan(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadAvailSampPerChan(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxGetReadTotalSampPerChanAcquired(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadTotalSampPerChanAcquired(taskHandle::TaskHandle, data::Ptr{uInt64})::int32
end

function DAQmxGetReadCommonModeRangeErrorChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadCommonModeRangeErrorChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetReadCommonModeRangeErrorChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetReadCommonModeRangeErrorChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetReadExcitFaultChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadExcitFaultChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetReadExcitFaultChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetReadExcitFaultChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetReadOvercurrentChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadOvercurrentChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetReadOvercurrentChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetReadOvercurrentChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetReadOvertemperatureChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadOvertemperatureChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetReadOvertemperatureChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetReadOvertemperatureChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetReadOpenChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadOpenChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetReadOpenChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetReadOpenChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetReadOpenChansDetails(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetReadOpenChansDetails(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetReadOpenCurrentLoopChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadOpenCurrentLoopChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetReadOpenCurrentLoopChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetReadOpenCurrentLoopChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetReadOpenThrmcplChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadOpenThrmcplChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetReadOpenThrmcplChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetReadOpenThrmcplChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetReadOverloadedChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadOverloadedChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetReadOverloadedChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetReadOverloadedChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetReadInputLimitsFaultChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadInputLimitsFaultChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetReadInputLimitsFaultChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetReadInputLimitsFaultChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetReadPLLUnlockedChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadPLLUnlockedChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetReadPLLUnlockedChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetReadPLLUnlockedChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetReadPowerSupplyFaultChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadPowerSupplyFaultChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetReadPowerSupplyFaultChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetReadPowerSupplyFaultChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetReadSyncUnlockedChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadSyncUnlockedChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetReadSyncUnlockedChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetReadSyncUnlockedChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetReadAccessoryInsertionOrRemovalDetected(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadAccessoryInsertionOrRemovalDetected(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetReadDevsWithInsertedOrRemovedAccessories(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetReadDevsWithInsertedOrRemovedAccessories(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetRemoteSenseErrorChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetRemoteSenseErrorChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetRemoteSenseErrorChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetRemoteSenseErrorChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetAuxPowerErrorChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetAuxPowerErrorChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetAuxPowerErrorChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetAuxPowerErrorChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetReverseVoltageErrorChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetReverseVoltageErrorChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetReverseVoltageErrorChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetReverseVoltageErrorChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetReadChangeDetectHasOverflowed(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadChangeDetectHasOverflowed(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetReadRawDataWidth(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadRawDataWidth(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxGetReadNumChans(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadNumChans(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxGetReadDigitalLinesBytesPerChan(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadDigitalLinesBytesPerChan(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxGetReadWaitMode(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadWaitMode(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetReadWaitMode(taskHandle, data)
    @ccall libnidaq.DAQmxSetReadWaitMode(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetReadWaitMode(taskHandle)
    @ccall libnidaq.DAQmxResetReadWaitMode(taskHandle::TaskHandle)::int32
end

function DAQmxGetReadSleepTime(taskHandle, data)
    @ccall libnidaq.DAQmxGetReadSleepTime(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetReadSleepTime(taskHandle, data)
    @ccall libnidaq.DAQmxSetReadSleepTime(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetReadSleepTime(taskHandle)
    @ccall libnidaq.DAQmxResetReadSleepTime(taskHandle::TaskHandle)::int32
end

function DAQmxGetRealTimeConvLateErrorsToWarnings(taskHandle, data)
    @ccall libnidaq.DAQmxGetRealTimeConvLateErrorsToWarnings(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetRealTimeConvLateErrorsToWarnings(taskHandle, data)
    @ccall libnidaq.DAQmxSetRealTimeConvLateErrorsToWarnings(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetRealTimeConvLateErrorsToWarnings(taskHandle)
    @ccall libnidaq.DAQmxResetRealTimeConvLateErrorsToWarnings(taskHandle::TaskHandle)::int32
end

function DAQmxGetRealTimeNumOfWarmupIters(taskHandle, data)
    @ccall libnidaq.DAQmxGetRealTimeNumOfWarmupIters(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxSetRealTimeNumOfWarmupIters(taskHandle, data)
    @ccall libnidaq.DAQmxSetRealTimeNumOfWarmupIters(taskHandle::TaskHandle, data::uInt32)::int32
end

function DAQmxResetRealTimeNumOfWarmupIters(taskHandle)
    @ccall libnidaq.DAQmxResetRealTimeNumOfWarmupIters(taskHandle::TaskHandle)::int32
end

function DAQmxGetRealTimeWaitForNextSampClkWaitMode(taskHandle, data)
    @ccall libnidaq.DAQmxGetRealTimeWaitForNextSampClkWaitMode(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetRealTimeWaitForNextSampClkWaitMode(taskHandle, data)
    @ccall libnidaq.DAQmxSetRealTimeWaitForNextSampClkWaitMode(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetRealTimeWaitForNextSampClkWaitMode(taskHandle)
    @ccall libnidaq.DAQmxResetRealTimeWaitForNextSampClkWaitMode(taskHandle::TaskHandle)::int32
end

function DAQmxGetRealTimeReportMissedSamp(taskHandle, data)
    @ccall libnidaq.DAQmxGetRealTimeReportMissedSamp(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetRealTimeReportMissedSamp(taskHandle, data)
    @ccall libnidaq.DAQmxSetRealTimeReportMissedSamp(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetRealTimeReportMissedSamp(taskHandle)
    @ccall libnidaq.DAQmxResetRealTimeReportMissedSamp(taskHandle::TaskHandle)::int32
end

function DAQmxGetRealTimeWriteRecoveryMode(taskHandle, data)
    @ccall libnidaq.DAQmxGetRealTimeWriteRecoveryMode(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetRealTimeWriteRecoveryMode(taskHandle, data)
    @ccall libnidaq.DAQmxSetRealTimeWriteRecoveryMode(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetRealTimeWriteRecoveryMode(taskHandle)
    @ccall libnidaq.DAQmxResetRealTimeWriteRecoveryMode(taskHandle::TaskHandle)::int32
end

function DAQmxGetScaleDescr(scaleName, data, bufferSize)
    @ccall libnidaq.DAQmxGetScaleDescr(scaleName::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetScaleDescr(scaleName, data)
    @ccall libnidaq.DAQmxSetScaleDescr(scaleName::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxGetScaleScaledUnits(scaleName, data, bufferSize)
    @ccall libnidaq.DAQmxGetScaleScaledUnits(scaleName::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetScaleScaledUnits(scaleName, data)
    @ccall libnidaq.DAQmxSetScaleScaledUnits(scaleName::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxGetScalePreScaledUnits(scaleName, data)
    @ccall libnidaq.DAQmxGetScalePreScaledUnits(scaleName::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetScalePreScaledUnits(scaleName, data)
    @ccall libnidaq.DAQmxSetScalePreScaledUnits(scaleName::Ptr{Cchar}, data::int32)::int32
end

function DAQmxGetScaleType(scaleName, data)
    @ccall libnidaq.DAQmxGetScaleType(scaleName::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxGetScaleLinSlope(scaleName, data)
    @ccall libnidaq.DAQmxGetScaleLinSlope(scaleName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetScaleLinSlope(scaleName, data)
    @ccall libnidaq.DAQmxSetScaleLinSlope(scaleName::Ptr{Cchar}, data::float64)::int32
end

function DAQmxGetScaleLinYIntercept(scaleName, data)
    @ccall libnidaq.DAQmxGetScaleLinYIntercept(scaleName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetScaleLinYIntercept(scaleName, data)
    @ccall libnidaq.DAQmxSetScaleLinYIntercept(scaleName::Ptr{Cchar}, data::float64)::int32
end

function DAQmxGetScaleMapScaledMax(scaleName, data)
    @ccall libnidaq.DAQmxGetScaleMapScaledMax(scaleName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetScaleMapScaledMax(scaleName, data)
    @ccall libnidaq.DAQmxSetScaleMapScaledMax(scaleName::Ptr{Cchar}, data::float64)::int32
end

function DAQmxGetScaleMapPreScaledMax(scaleName, data)
    @ccall libnidaq.DAQmxGetScaleMapPreScaledMax(scaleName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetScaleMapPreScaledMax(scaleName, data)
    @ccall libnidaq.DAQmxSetScaleMapPreScaledMax(scaleName::Ptr{Cchar}, data::float64)::int32
end

function DAQmxGetScaleMapScaledMin(scaleName, data)
    @ccall libnidaq.DAQmxGetScaleMapScaledMin(scaleName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetScaleMapScaledMin(scaleName, data)
    @ccall libnidaq.DAQmxSetScaleMapScaledMin(scaleName::Ptr{Cchar}, data::float64)::int32
end

function DAQmxGetScaleMapPreScaledMin(scaleName, data)
    @ccall libnidaq.DAQmxGetScaleMapPreScaledMin(scaleName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetScaleMapPreScaledMin(scaleName, data)
    @ccall libnidaq.DAQmxSetScaleMapPreScaledMin(scaleName::Ptr{Cchar}, data::float64)::int32
end

function DAQmxGetScalePolyForwardCoeff(scaleName, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetScalePolyForwardCoeff(scaleName::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetScalePolyForwardCoeff(scaleName, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetScalePolyForwardCoeff(scaleName::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetScalePolyReverseCoeff(scaleName, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetScalePolyReverseCoeff(scaleName::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetScalePolyReverseCoeff(scaleName, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetScalePolyReverseCoeff(scaleName::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetScaleTableScaledVals(scaleName, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetScaleTableScaledVals(scaleName::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetScaleTableScaledVals(scaleName, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetScaleTableScaledVals(scaleName::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetScaleTablePreScaledVals(scaleName, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetScaleTablePreScaledVals(scaleName::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetScaleTablePreScaledVals(scaleName, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetScaleTablePreScaledVals(scaleName::Ptr{Cchar}, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxGetSwitchChanUsage(switchChannelName, data)
    @ccall libnidaq.DAQmxGetSwitchChanUsage(switchChannelName::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetSwitchChanUsage(switchChannelName, data)
    @ccall libnidaq.DAQmxSetSwitchChanUsage(switchChannelName::Ptr{Cchar}, data::int32)::int32
end

function DAQmxGetSwitchChanAnlgBusSharingEnable(switchChannelName, data)
    @ccall libnidaq.DAQmxGetSwitchChanAnlgBusSharingEnable(switchChannelName::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetSwitchChanAnlgBusSharingEnable(switchChannelName, data)
    @ccall libnidaq.DAQmxSetSwitchChanAnlgBusSharingEnable(switchChannelName::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxGetSwitchChanMaxACCarryCurrent(switchChannelName, data)
    @ccall libnidaq.DAQmxGetSwitchChanMaxACCarryCurrent(switchChannelName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetSwitchChanMaxACSwitchCurrent(switchChannelName, data)
    @ccall libnidaq.DAQmxGetSwitchChanMaxACSwitchCurrent(switchChannelName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetSwitchChanMaxACCarryPwr(switchChannelName, data)
    @ccall libnidaq.DAQmxGetSwitchChanMaxACCarryPwr(switchChannelName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetSwitchChanMaxACSwitchPwr(switchChannelName, data)
    @ccall libnidaq.DAQmxGetSwitchChanMaxACSwitchPwr(switchChannelName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetSwitchChanMaxDCCarryCurrent(switchChannelName, data)
    @ccall libnidaq.DAQmxGetSwitchChanMaxDCCarryCurrent(switchChannelName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetSwitchChanMaxDCSwitchCurrent(switchChannelName, data)
    @ccall libnidaq.DAQmxGetSwitchChanMaxDCSwitchCurrent(switchChannelName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetSwitchChanMaxDCCarryPwr(switchChannelName, data)
    @ccall libnidaq.DAQmxGetSwitchChanMaxDCCarryPwr(switchChannelName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetSwitchChanMaxDCSwitchPwr(switchChannelName, data)
    @ccall libnidaq.DAQmxGetSwitchChanMaxDCSwitchPwr(switchChannelName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetSwitchChanMaxACVoltage(switchChannelName, data)
    @ccall libnidaq.DAQmxGetSwitchChanMaxACVoltage(switchChannelName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetSwitchChanMaxDCVoltage(switchChannelName, data)
    @ccall libnidaq.DAQmxGetSwitchChanMaxDCVoltage(switchChannelName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetSwitchChanWireMode(switchChannelName, data)
    @ccall libnidaq.DAQmxGetSwitchChanWireMode(switchChannelName::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetSwitchChanBandwidth(switchChannelName, data)
    @ccall libnidaq.DAQmxGetSwitchChanBandwidth(switchChannelName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetSwitchChanImpedance(switchChannelName, data)
    @ccall libnidaq.DAQmxGetSwitchChanImpedance(switchChannelName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetSwitchDevSettlingTime(deviceName, data)
    @ccall libnidaq.DAQmxGetSwitchDevSettlingTime(deviceName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetSwitchDevSettlingTime(deviceName, data)
    @ccall libnidaq.DAQmxSetSwitchDevSettlingTime(deviceName::Ptr{Cchar}, data::float64)::int32
end

function DAQmxGetSwitchDevAutoConnAnlgBus(deviceName, data)
    @ccall libnidaq.DAQmxGetSwitchDevAutoConnAnlgBus(deviceName::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetSwitchDevAutoConnAnlgBus(deviceName, data)
    @ccall libnidaq.DAQmxSetSwitchDevAutoConnAnlgBus(deviceName::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxGetSwitchDevPwrDownLatchRelaysAfterSettling(deviceName, data)
    @ccall libnidaq.DAQmxGetSwitchDevPwrDownLatchRelaysAfterSettling(deviceName::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetSwitchDevPwrDownLatchRelaysAfterSettling(deviceName, data)
    @ccall libnidaq.DAQmxSetSwitchDevPwrDownLatchRelaysAfterSettling(deviceName::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxGetSwitchDevSettled(deviceName, data)
    @ccall libnidaq.DAQmxGetSwitchDevSettled(deviceName::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxGetSwitchDevRelayList(deviceName, data, bufferSize)
    @ccall libnidaq.DAQmxGetSwitchDevRelayList(deviceName::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetSwitchDevNumRelays(deviceName, data)
    @ccall libnidaq.DAQmxGetSwitchDevNumRelays(deviceName::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetSwitchDevSwitchChanList(deviceName, data, bufferSize)
    @ccall libnidaq.DAQmxGetSwitchDevSwitchChanList(deviceName::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetSwitchDevNumSwitchChans(deviceName, data)
    @ccall libnidaq.DAQmxGetSwitchDevNumSwitchChans(deviceName::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetSwitchDevNumRows(deviceName, data)
    @ccall libnidaq.DAQmxGetSwitchDevNumRows(deviceName::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetSwitchDevNumColumns(deviceName, data)
    @ccall libnidaq.DAQmxGetSwitchDevNumColumns(deviceName::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxGetSwitchDevTopology(deviceName, data, bufferSize)
    @ccall libnidaq.DAQmxGetSwitchDevTopology(deviceName::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetSwitchDevTemperature(deviceName, data)
    @ccall libnidaq.DAQmxGetSwitchDevTemperature(deviceName::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetSwitchScanBreakMode(taskHandle, data)
    @ccall libnidaq.DAQmxGetSwitchScanBreakMode(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetSwitchScanBreakMode(taskHandle, data)
    @ccall libnidaq.DAQmxSetSwitchScanBreakMode(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetSwitchScanBreakMode(taskHandle)
    @ccall libnidaq.DAQmxResetSwitchScanBreakMode(taskHandle::TaskHandle)::int32
end

function DAQmxGetSwitchScanRepeatMode(taskHandle, data)
    @ccall libnidaq.DAQmxGetSwitchScanRepeatMode(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetSwitchScanRepeatMode(taskHandle, data)
    @ccall libnidaq.DAQmxSetSwitchScanRepeatMode(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetSwitchScanRepeatMode(taskHandle)
    @ccall libnidaq.DAQmxResetSwitchScanRepeatMode(taskHandle::TaskHandle)::int32
end

function DAQmxGetSwitchScanWaitingForAdv(taskHandle, data)
    @ccall libnidaq.DAQmxGetSwitchScanWaitingForAdv(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetSysGlobalChans(data, bufferSize)
    @ccall libnidaq.DAQmxGetSysGlobalChans(data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetSysScales(data, bufferSize)
    @ccall libnidaq.DAQmxGetSysScales(data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetSysTasks(data, bufferSize)
    @ccall libnidaq.DAQmxGetSysTasks(data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetSysDevNames(data, bufferSize)
    @ccall libnidaq.DAQmxGetSysDevNames(data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetSysNIDAQMajorVersion(data)
    @ccall libnidaq.DAQmxGetSysNIDAQMajorVersion(data::Ptr{uInt32})::int32
end

function DAQmxGetSysNIDAQMinorVersion(data)
    @ccall libnidaq.DAQmxGetSysNIDAQMinorVersion(data::Ptr{uInt32})::int32
end

function DAQmxGetSysNIDAQUpdateVersion(data)
    @ccall libnidaq.DAQmxGetSysNIDAQUpdateVersion(data::Ptr{uInt32})::int32
end

function DAQmxGetTaskName(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetTaskName(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetTaskChannels(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetTaskChannels(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetTaskNumChans(taskHandle, data)
    @ccall libnidaq.DAQmxGetTaskNumChans(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxGetTaskDevices(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetTaskDevices(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetTaskNumDevices(taskHandle, data)
    @ccall libnidaq.DAQmxGetTaskNumDevices(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxGetTaskComplete(taskHandle, data)
    @ccall libnidaq.DAQmxGetTaskComplete(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetSampQuantSampMode(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampQuantSampMode(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetSampQuantSampMode(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampQuantSampMode(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetSampQuantSampMode(taskHandle)
    @ccall libnidaq.DAQmxResetSampQuantSampMode(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampQuantSampPerChan(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampQuantSampPerChan(taskHandle::TaskHandle, data::Ptr{uInt64})::int32
end

function DAQmxSetSampQuantSampPerChan(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampQuantSampPerChan(taskHandle::TaskHandle, data::uInt64)::int32
end

function DAQmxResetSampQuantSampPerChan(taskHandle)
    @ccall libnidaq.DAQmxResetSampQuantSampPerChan(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampTimingType(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampTimingType(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetSampTimingType(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampTimingType(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetSampTimingType(taskHandle)
    @ccall libnidaq.DAQmxResetSampTimingType(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampClkRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampClkRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetSampClkRate(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampClkRate(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetSampClkRate(taskHandle)
    @ccall libnidaq.DAQmxResetSampClkRate(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampClkMaxRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampClkMaxRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxGetSampClkSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetSampClkSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetSampClkSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampClkSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetSampClkSrc(taskHandle)
    @ccall libnidaq.DAQmxResetSampClkSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampClkActiveEdge(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampClkActiveEdge(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetSampClkActiveEdge(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampClkActiveEdge(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetSampClkActiveEdge(taskHandle)
    @ccall libnidaq.DAQmxResetSampClkActiveEdge(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampClkOverrunBehavior(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampClkOverrunBehavior(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetSampClkOverrunBehavior(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampClkOverrunBehavior(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetSampClkOverrunBehavior(taskHandle)
    @ccall libnidaq.DAQmxResetSampClkOverrunBehavior(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampClkUnderflowBehavior(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampClkUnderflowBehavior(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetSampClkUnderflowBehavior(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampClkUnderflowBehavior(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetSampClkUnderflowBehavior(taskHandle)
    @ccall libnidaq.DAQmxResetSampClkUnderflowBehavior(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampClkTimebaseDiv(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampClkTimebaseDiv(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxSetSampClkTimebaseDiv(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampClkTimebaseDiv(taskHandle::TaskHandle, data::uInt32)::int32
end

function DAQmxResetSampClkTimebaseDiv(taskHandle)
    @ccall libnidaq.DAQmxResetSampClkTimebaseDiv(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampClkTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetSampClkTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetSampClkTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampClkTimebaseRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetSampClkTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampClkTimebaseRate(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetSampClkTimebaseRate(taskHandle)
    @ccall libnidaq.DAQmxResetSampClkTimebaseRate(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampClkTimebaseSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetSampClkTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetSampClkTimebaseSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampClkTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetSampClkTimebaseSrc(taskHandle)
    @ccall libnidaq.DAQmxResetSampClkTimebaseSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampClkTimebaseActiveEdge(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampClkTimebaseActiveEdge(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetSampClkTimebaseActiveEdge(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampClkTimebaseActiveEdge(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetSampClkTimebaseActiveEdge(taskHandle)
    @ccall libnidaq.DAQmxResetSampClkTimebaseActiveEdge(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampClkTimebaseMasterTimebaseDiv(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampClkTimebaseMasterTimebaseDiv(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxSetSampClkTimebaseMasterTimebaseDiv(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampClkTimebaseMasterTimebaseDiv(taskHandle::TaskHandle, data::uInt32)::int32
end

function DAQmxResetSampClkTimebaseMasterTimebaseDiv(taskHandle)
    @ccall libnidaq.DAQmxResetSampClkTimebaseMasterTimebaseDiv(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampClkTimebaseTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetSampClkTimebaseTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetSampClkDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampClkDigFltrEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetSampClkDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampClkDigFltrEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetSampClkDigFltrEnable(taskHandle)
    @ccall libnidaq.DAQmxResetSampClkDigFltrEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampClkDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampClkDigFltrMinPulseWidth(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetSampClkDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampClkDigFltrMinPulseWidth(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetSampClkDigFltrMinPulseWidth(taskHandle)
    @ccall libnidaq.DAQmxResetSampClkDigFltrMinPulseWidth(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampClkDigFltrTimebaseSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetSampClkDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetSampClkDigFltrTimebaseSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampClkDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetSampClkDigFltrTimebaseSrc(taskHandle)
    @ccall libnidaq.DAQmxResetSampClkDigFltrTimebaseSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampClkDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampClkDigFltrTimebaseRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetSampClkDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampClkDigFltrTimebaseRate(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetSampClkDigFltrTimebaseRate(taskHandle)
    @ccall libnidaq.DAQmxResetSampClkDigFltrTimebaseRate(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampClkDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampClkDigSyncEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetSampClkDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampClkDigSyncEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetSampClkDigSyncEnable(taskHandle)
    @ccall libnidaq.DAQmxResetSampClkDigSyncEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampClkWriteWfmUseInitialWfmDT(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampClkWriteWfmUseInitialWfmDT(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetSampClkWriteWfmUseInitialWfmDT(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampClkWriteWfmUseInitialWfmDT(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetSampClkWriteWfmUseInitialWfmDT(taskHandle)
    @ccall libnidaq.DAQmxResetSampClkWriteWfmUseInitialWfmDT(taskHandle::TaskHandle)::int32
end

function DAQmxGetHshkDelayAfterXfer(taskHandle, data)
    @ccall libnidaq.DAQmxGetHshkDelayAfterXfer(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetHshkDelayAfterXfer(taskHandle, data)
    @ccall libnidaq.DAQmxSetHshkDelayAfterXfer(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetHshkDelayAfterXfer(taskHandle)
    @ccall libnidaq.DAQmxResetHshkDelayAfterXfer(taskHandle::TaskHandle)::int32
end

function DAQmxGetHshkStartCond(taskHandle, data)
    @ccall libnidaq.DAQmxGetHshkStartCond(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetHshkStartCond(taskHandle, data)
    @ccall libnidaq.DAQmxSetHshkStartCond(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetHshkStartCond(taskHandle)
    @ccall libnidaq.DAQmxResetHshkStartCond(taskHandle::TaskHandle)::int32
end

function DAQmxGetHshkSampleInputDataWhen(taskHandle, data)
    @ccall libnidaq.DAQmxGetHshkSampleInputDataWhen(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetHshkSampleInputDataWhen(taskHandle, data)
    @ccall libnidaq.DAQmxSetHshkSampleInputDataWhen(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetHshkSampleInputDataWhen(taskHandle)
    @ccall libnidaq.DAQmxResetHshkSampleInputDataWhen(taskHandle::TaskHandle)::int32
end

function DAQmxGetChangeDetectDIRisingEdgePhysicalChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetChangeDetectDIRisingEdgePhysicalChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetChangeDetectDIRisingEdgePhysicalChans(taskHandle, data)
    @ccall libnidaq.DAQmxSetChangeDetectDIRisingEdgePhysicalChans(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetChangeDetectDIRisingEdgePhysicalChans(taskHandle)
    @ccall libnidaq.DAQmxResetChangeDetectDIRisingEdgePhysicalChans(taskHandle::TaskHandle)::int32
end

function DAQmxGetChangeDetectDIFallingEdgePhysicalChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetChangeDetectDIFallingEdgePhysicalChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetChangeDetectDIFallingEdgePhysicalChans(taskHandle, data)
    @ccall libnidaq.DAQmxSetChangeDetectDIFallingEdgePhysicalChans(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetChangeDetectDIFallingEdgePhysicalChans(taskHandle)
    @ccall libnidaq.DAQmxResetChangeDetectDIFallingEdgePhysicalChans(taskHandle::TaskHandle)::int32
end

function DAQmxGetChangeDetectDITristate(taskHandle, data)
    @ccall libnidaq.DAQmxGetChangeDetectDITristate(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetChangeDetectDITristate(taskHandle, data)
    @ccall libnidaq.DAQmxSetChangeDetectDITristate(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetChangeDetectDITristate(taskHandle)
    @ccall libnidaq.DAQmxResetChangeDetectDITristate(taskHandle::TaskHandle)::int32
end

function DAQmxGetOnDemandSimultaneousAOEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetOnDemandSimultaneousAOEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetOnDemandSimultaneousAOEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetOnDemandSimultaneousAOEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetOnDemandSimultaneousAOEnable(taskHandle)
    @ccall libnidaq.DAQmxResetOnDemandSimultaneousAOEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetImplicitUnderflowBehavior(taskHandle, data)
    @ccall libnidaq.DAQmxGetImplicitUnderflowBehavior(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetImplicitUnderflowBehavior(taskHandle, data)
    @ccall libnidaq.DAQmxSetImplicitUnderflowBehavior(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetImplicitUnderflowBehavior(taskHandle)
    @ccall libnidaq.DAQmxResetImplicitUnderflowBehavior(taskHandle::TaskHandle)::int32
end

function DAQmxGetAIConvRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetAIConvRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAIConvRate(taskHandle, data)
    @ccall libnidaq.DAQmxSetAIConvRate(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAIConvRate(taskHandle)
    @ccall libnidaq.DAQmxResetAIConvRate(taskHandle::TaskHandle)::int32
end

function DAQmxGetAIConvRateEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxGetAIConvRateEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIConvRateEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxSetAIConvRateEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIConvRateEx(taskHandle, deviceNames)
    @ccall libnidaq.DAQmxResetAIConvRateEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar})::int32
end

function DAQmxGetAIConvMaxRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetAIConvMaxRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxGetAIConvMaxRateEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxGetAIConvMaxRateEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxGetAIConvSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetAIConvSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAIConvSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetAIConvSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetAIConvSrc(taskHandle)
    @ccall libnidaq.DAQmxResetAIConvSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetAIConvSrcEx(taskHandle, deviceNames, data, bufferSize)
    @ccall libnidaq.DAQmxGetAIConvSrcEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAIConvSrcEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxSetAIConvSrcEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetAIConvSrcEx(taskHandle, deviceNames)
    @ccall libnidaq.DAQmxResetAIConvSrcEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar})::int32
end

function DAQmxGetAIConvActiveEdge(taskHandle, data)
    @ccall libnidaq.DAQmxGetAIConvActiveEdge(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetAIConvActiveEdge(taskHandle, data)
    @ccall libnidaq.DAQmxSetAIConvActiveEdge(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetAIConvActiveEdge(taskHandle)
    @ccall libnidaq.DAQmxResetAIConvActiveEdge(taskHandle::TaskHandle)::int32
end

function DAQmxGetAIConvActiveEdgeEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxGetAIConvActiveEdgeEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIConvActiveEdgeEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxSetAIConvActiveEdgeEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIConvActiveEdgeEx(taskHandle, deviceNames)
    @ccall libnidaq.DAQmxResetAIConvActiveEdgeEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar})::int32
end

function DAQmxGetAIConvTimebaseDiv(taskHandle, data)
    @ccall libnidaq.DAQmxGetAIConvTimebaseDiv(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxSetAIConvTimebaseDiv(taskHandle, data)
    @ccall libnidaq.DAQmxSetAIConvTimebaseDiv(taskHandle::TaskHandle, data::uInt32)::int32
end

function DAQmxResetAIConvTimebaseDiv(taskHandle)
    @ccall libnidaq.DAQmxResetAIConvTimebaseDiv(taskHandle::TaskHandle)::int32
end

function DAQmxGetAIConvTimebaseDivEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxGetAIConvTimebaseDivEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::Ptr{uInt32})::int32
end

function DAQmxSetAIConvTimebaseDivEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxSetAIConvTimebaseDivEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::uInt32)::int32
end

function DAQmxResetAIConvTimebaseDivEx(taskHandle, deviceNames)
    @ccall libnidaq.DAQmxResetAIConvTimebaseDivEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar})::int32
end

function DAQmxGetAIConvTimebaseSrc(taskHandle, data)
    @ccall libnidaq.DAQmxGetAIConvTimebaseSrc(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetAIConvTimebaseSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetAIConvTimebaseSrc(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetAIConvTimebaseSrc(taskHandle)
    @ccall libnidaq.DAQmxResetAIConvTimebaseSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetAIConvTimebaseSrcEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxGetAIConvTimebaseSrcEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetAIConvTimebaseSrcEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxSetAIConvTimebaseSrcEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetAIConvTimebaseSrcEx(taskHandle, deviceNames)
    @ccall libnidaq.DAQmxResetAIConvTimebaseSrcEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar})::int32
end

function DAQmxGetDelayFromSampClkDelayUnits(taskHandle, data)
    @ccall libnidaq.DAQmxGetDelayFromSampClkDelayUnits(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetDelayFromSampClkDelayUnits(taskHandle, data)
    @ccall libnidaq.DAQmxSetDelayFromSampClkDelayUnits(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetDelayFromSampClkDelayUnits(taskHandle)
    @ccall libnidaq.DAQmxResetDelayFromSampClkDelayUnits(taskHandle::TaskHandle)::int32
end

function DAQmxGetDelayFromSampClkDelayUnitsEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxGetDelayFromSampClkDelayUnitsEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetDelayFromSampClkDelayUnitsEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxSetDelayFromSampClkDelayUnitsEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetDelayFromSampClkDelayUnitsEx(taskHandle, deviceNames)
    @ccall libnidaq.DAQmxResetDelayFromSampClkDelayUnitsEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar})::int32
end

function DAQmxGetDelayFromSampClkDelay(taskHandle, data)
    @ccall libnidaq.DAQmxGetDelayFromSampClkDelay(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetDelayFromSampClkDelay(taskHandle, data)
    @ccall libnidaq.DAQmxSetDelayFromSampClkDelay(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetDelayFromSampClkDelay(taskHandle)
    @ccall libnidaq.DAQmxResetDelayFromSampClkDelay(taskHandle::TaskHandle)::int32
end

function DAQmxGetDelayFromSampClkDelayEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxGetDelayFromSampClkDelayEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetDelayFromSampClkDelayEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxSetDelayFromSampClkDelayEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetDelayFromSampClkDelayEx(taskHandle, deviceNames)
    @ccall libnidaq.DAQmxResetDelayFromSampClkDelayEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar})::int32
end

function DAQmxGetAIConvDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetAIConvDigFltrEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetAIConvDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetAIConvDigFltrEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetAIConvDigFltrEnable(taskHandle)
    @ccall libnidaq.DAQmxResetAIConvDigFltrEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetAIConvDigFltrEnableEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxGetAIConvDigFltrEnableEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIConvDigFltrEnableEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxSetAIConvDigFltrEnableEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIConvDigFltrEnableEx(taskHandle, deviceNames)
    @ccall libnidaq.DAQmxResetAIConvDigFltrEnableEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar})::int32
end

function DAQmxGetAIConvDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxGetAIConvDigFltrMinPulseWidth(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAIConvDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxSetAIConvDigFltrMinPulseWidth(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAIConvDigFltrMinPulseWidth(taskHandle)
    @ccall libnidaq.DAQmxResetAIConvDigFltrMinPulseWidth(taskHandle::TaskHandle)::int32
end

function DAQmxGetAIConvDigFltrMinPulseWidthEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxGetAIConvDigFltrMinPulseWidthEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIConvDigFltrMinPulseWidthEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxSetAIConvDigFltrMinPulseWidthEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIConvDigFltrMinPulseWidthEx(taskHandle, deviceNames)
    @ccall libnidaq.DAQmxResetAIConvDigFltrMinPulseWidthEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar})::int32
end

function DAQmxGetAIConvDigFltrTimebaseSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetAIConvDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAIConvDigFltrTimebaseSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetAIConvDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetAIConvDigFltrTimebaseSrc(taskHandle)
    @ccall libnidaq.DAQmxResetAIConvDigFltrTimebaseSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetAIConvDigFltrTimebaseSrcEx(taskHandle, deviceNames, data, bufferSize)
    @ccall libnidaq.DAQmxGetAIConvDigFltrTimebaseSrcEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAIConvDigFltrTimebaseSrcEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxSetAIConvDigFltrTimebaseSrcEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::Ptr{Cchar})::int32
end

function DAQmxResetAIConvDigFltrTimebaseSrcEx(taskHandle, deviceNames)
    @ccall libnidaq.DAQmxResetAIConvDigFltrTimebaseSrcEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar})::int32
end

function DAQmxGetAIConvDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetAIConvDigFltrTimebaseRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAIConvDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxSetAIConvDigFltrTimebaseRate(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAIConvDigFltrTimebaseRate(taskHandle)
    @ccall libnidaq.DAQmxResetAIConvDigFltrTimebaseRate(taskHandle::TaskHandle)::int32
end

function DAQmxGetAIConvDigFltrTimebaseRateEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxGetAIConvDigFltrTimebaseRateEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetAIConvDigFltrTimebaseRateEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxSetAIConvDigFltrTimebaseRateEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetAIConvDigFltrTimebaseRateEx(taskHandle, deviceNames)
    @ccall libnidaq.DAQmxResetAIConvDigFltrTimebaseRateEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar})::int32
end

function DAQmxGetAIConvDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetAIConvDigSyncEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetAIConvDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetAIConvDigSyncEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetAIConvDigSyncEnable(taskHandle)
    @ccall libnidaq.DAQmxResetAIConvDigSyncEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetAIConvDigSyncEnableEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxGetAIConvDigSyncEnableEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::Ptr{bool32})::int32
end

function DAQmxSetAIConvDigSyncEnableEx(taskHandle, deviceNames, data)
    @ccall libnidaq.DAQmxSetAIConvDigSyncEnableEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar}, data::bool32)::int32
end

function DAQmxResetAIConvDigSyncEnableEx(taskHandle, deviceNames)
    @ccall libnidaq.DAQmxResetAIConvDigSyncEnableEx(taskHandle::TaskHandle, deviceNames::Ptr{Cchar})::int32
end

function DAQmxGetMasterTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetMasterTimebaseRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetMasterTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxSetMasterTimebaseRate(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetMasterTimebaseRate(taskHandle)
    @ccall libnidaq.DAQmxResetMasterTimebaseRate(taskHandle::TaskHandle)::int32
end

function DAQmxGetMasterTimebaseSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetMasterTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetMasterTimebaseSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetMasterTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetMasterTimebaseSrc(taskHandle)
    @ccall libnidaq.DAQmxResetMasterTimebaseSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetRefClkRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetRefClkRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetRefClkRate(taskHandle, data)
    @ccall libnidaq.DAQmxSetRefClkRate(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetRefClkRate(taskHandle)
    @ccall libnidaq.DAQmxResetRefClkRate(taskHandle::TaskHandle)::int32
end

function DAQmxGetRefClkSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetRefClkSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetRefClkSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetRefClkSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetRefClkSrc(taskHandle)
    @ccall libnidaq.DAQmxResetRefClkSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetSyncPulseType(taskHandle, data)
    @ccall libnidaq.DAQmxGetSyncPulseType(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetSyncPulseType(taskHandle, data)
    @ccall libnidaq.DAQmxSetSyncPulseType(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetSyncPulseType(taskHandle)
    @ccall libnidaq.DAQmxResetSyncPulseType(taskHandle::TaskHandle)::int32
end

function DAQmxGetSyncPulseSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetSyncPulseSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetSyncPulseSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetSyncPulseSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetSyncPulseSrc(taskHandle)
    @ccall libnidaq.DAQmxResetSyncPulseSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetSyncPulseTimeWhen(taskHandle, data)
    @ccall libnidaq.DAQmxGetSyncPulseTimeWhen(taskHandle::TaskHandle, data::Ptr{CVIAbsoluteTime})::int32
end

function DAQmxSetSyncPulseTimeWhen(taskHandle, data)
    @ccall libnidaq.DAQmxSetSyncPulseTimeWhen(taskHandle::TaskHandle, data::CVIAbsoluteTime)::int32
end

function DAQmxResetSyncPulseTimeWhen(taskHandle)
    @ccall libnidaq.DAQmxResetSyncPulseTimeWhen(taskHandle::TaskHandle)::int32
end

function DAQmxGetSyncPulseTimeTimescale(taskHandle, data)
    @ccall libnidaq.DAQmxGetSyncPulseTimeTimescale(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetSyncPulseTimeTimescale(taskHandle, data)
    @ccall libnidaq.DAQmxSetSyncPulseTimeTimescale(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetSyncPulseTimeTimescale(taskHandle)
    @ccall libnidaq.DAQmxResetSyncPulseTimeTimescale(taskHandle::TaskHandle)::int32
end

function DAQmxGetSyncPulseSyncTime(taskHandle, data)
    @ccall libnidaq.DAQmxGetSyncPulseSyncTime(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxGetSyncPulseMinDelayToStart(taskHandle, data)
    @ccall libnidaq.DAQmxGetSyncPulseMinDelayToStart(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetSyncPulseMinDelayToStart(taskHandle, data)
    @ccall libnidaq.DAQmxSetSyncPulseMinDelayToStart(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetSyncPulseMinDelayToStart(taskHandle)
    @ccall libnidaq.DAQmxResetSyncPulseMinDelayToStart(taskHandle::TaskHandle)::int32
end

function DAQmxGetSyncPulseResetTime(taskHandle, data)
    @ccall libnidaq.DAQmxGetSyncPulseResetTime(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxGetSyncPulseResetDelay(taskHandle, data)
    @ccall libnidaq.DAQmxGetSyncPulseResetDelay(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetSyncPulseResetDelay(taskHandle, data)
    @ccall libnidaq.DAQmxSetSyncPulseResetDelay(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetSyncPulseResetDelay(taskHandle)
    @ccall libnidaq.DAQmxResetSyncPulseResetDelay(taskHandle::TaskHandle)::int32
end

function DAQmxGetSyncPulseTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetSyncPulseTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetSyncClkInterval(taskHandle, data)
    @ccall libnidaq.DAQmxGetSyncClkInterval(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxSetSyncClkInterval(taskHandle, data)
    @ccall libnidaq.DAQmxSetSyncClkInterval(taskHandle::TaskHandle, data::uInt32)::int32
end

function DAQmxResetSyncClkInterval(taskHandle)
    @ccall libnidaq.DAQmxResetSyncClkInterval(taskHandle::TaskHandle)::int32
end

function DAQmxGetSampTimingEngine(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampTimingEngine(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxSetSampTimingEngine(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampTimingEngine(taskHandle::TaskHandle, data::uInt32)::int32
end

function DAQmxResetSampTimingEngine(taskHandle)
    @ccall libnidaq.DAQmxResetSampTimingEngine(taskHandle::TaskHandle)::int32
end

function DAQmxGetFirstSampTimestampEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetFirstSampTimestampEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetFirstSampTimestampEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetFirstSampTimestampEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetFirstSampTimestampEnable(taskHandle)
    @ccall libnidaq.DAQmxResetFirstSampTimestampEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetFirstSampTimestampTimescale(taskHandle, data)
    @ccall libnidaq.DAQmxGetFirstSampTimestampTimescale(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetFirstSampTimestampTimescale(taskHandle, data)
    @ccall libnidaq.DAQmxSetFirstSampTimestampTimescale(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetFirstSampTimestampTimescale(taskHandle)
    @ccall libnidaq.DAQmxResetFirstSampTimestampTimescale(taskHandle::TaskHandle)::int32
end

function DAQmxGetFirstSampTimestampVal(taskHandle, data)
    @ccall libnidaq.DAQmxGetFirstSampTimestampVal(taskHandle::TaskHandle, data::Ptr{CVIAbsoluteTime})::int32
end

function DAQmxGetFirstSampClkWhen(taskHandle, data)
    @ccall libnidaq.DAQmxGetFirstSampClkWhen(taskHandle::TaskHandle, data::Ptr{CVIAbsoluteTime})::int32
end

function DAQmxSetFirstSampClkWhen(taskHandle, data)
    @ccall libnidaq.DAQmxSetFirstSampClkWhen(taskHandle::TaskHandle, data::CVIAbsoluteTime)::int32
end

function DAQmxResetFirstSampClkWhen(taskHandle)
    @ccall libnidaq.DAQmxResetFirstSampClkWhen(taskHandle::TaskHandle)::int32
end

function DAQmxGetFirstSampClkTimescale(taskHandle, data)
    @ccall libnidaq.DAQmxGetFirstSampClkTimescale(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetFirstSampClkTimescale(taskHandle, data)
    @ccall libnidaq.DAQmxSetFirstSampClkTimescale(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetFirstSampClkTimescale(taskHandle)
    @ccall libnidaq.DAQmxResetFirstSampClkTimescale(taskHandle::TaskHandle)::int32
end

function DAQmxGetFirstSampClkOffset(taskHandle, data)
    @ccall libnidaq.DAQmxGetFirstSampClkOffset(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetFirstSampClkOffset(taskHandle, data)
    @ccall libnidaq.DAQmxSetFirstSampClkOffset(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetFirstSampClkOffset(taskHandle)
    @ccall libnidaq.DAQmxResetFirstSampClkOffset(taskHandle::TaskHandle)::int32
end

function DAQmxGetStartTrigType(taskHandle, data)
    @ccall libnidaq.DAQmxGetStartTrigType(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetStartTrigType(taskHandle, data)
    @ccall libnidaq.DAQmxSetStartTrigType(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetStartTrigType(taskHandle)
    @ccall libnidaq.DAQmxResetStartTrigType(taskHandle::TaskHandle)::int32
end

function DAQmxGetStartTrigTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetStartTrigTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDigEdgeStartTrigSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetDigEdgeStartTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetDigEdgeStartTrigSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeStartTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetDigEdgeStartTrigSrc(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeStartTrigSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeStartTrigEdge(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeStartTrigEdge(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetDigEdgeStartTrigEdge(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeStartTrigEdge(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetDigEdgeStartTrigEdge(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeStartTrigEdge(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeStartTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeStartTrigDigFltrEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetDigEdgeStartTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeStartTrigDigFltrEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetDigEdgeStartTrigDigFltrEnable(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeStartTrigDigFltrEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeStartTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeStartTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetDigEdgeStartTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeStartTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetDigEdgeStartTrigDigFltrMinPulseWidth(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeStartTrigDigFltrMinPulseWidth(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeStartTrigDigFltrTimebaseSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetDigEdgeStartTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetDigEdgeStartTrigDigFltrTimebaseSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeStartTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetDigEdgeStartTrigDigFltrTimebaseSrc(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeStartTrigDigFltrTimebaseSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeStartTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeStartTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetDigEdgeStartTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeStartTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetDigEdgeStartTrigDigFltrTimebaseRate(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeStartTrigDigFltrTimebaseRate(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeStartTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeStartTrigDigSyncEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetDigEdgeStartTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeStartTrigDigSyncEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetDigEdgeStartTrigDigSyncEnable(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeStartTrigDigSyncEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigPatternStartTrigSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetDigPatternStartTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetDigPatternStartTrigSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigPatternStartTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetDigPatternStartTrigSrc(taskHandle)
    @ccall libnidaq.DAQmxResetDigPatternStartTrigSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigPatternStartTrigPattern(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetDigPatternStartTrigPattern(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetDigPatternStartTrigPattern(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigPatternStartTrigPattern(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetDigPatternStartTrigPattern(taskHandle)
    @ccall libnidaq.DAQmxResetDigPatternStartTrigPattern(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigPatternStartTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigPatternStartTrigWhen(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetDigPatternStartTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigPatternStartTrigWhen(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetDigPatternStartTrigWhen(taskHandle)
    @ccall libnidaq.DAQmxResetDigPatternStartTrigWhen(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeStartTrigSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetAnlgEdgeStartTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAnlgEdgeStartTrigSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeStartTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetAnlgEdgeStartTrigSrc(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeStartTrigSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeStartTrigSlope(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgEdgeStartTrigSlope(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetAnlgEdgeStartTrigSlope(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeStartTrigSlope(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetAnlgEdgeStartTrigSlope(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeStartTrigSlope(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeStartTrigLvl(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgEdgeStartTrigLvl(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgEdgeStartTrigLvl(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeStartTrigLvl(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgEdgeStartTrigLvl(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeStartTrigLvl(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeStartTrigHyst(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgEdgeStartTrigHyst(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgEdgeStartTrigHyst(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeStartTrigHyst(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgEdgeStartTrigHyst(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeStartTrigHyst(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeStartTrigCoupling(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgEdgeStartTrigCoupling(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetAnlgEdgeStartTrigCoupling(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeStartTrigCoupling(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetAnlgEdgeStartTrigCoupling(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeStartTrigCoupling(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeStartTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgEdgeStartTrigDigFltrEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetAnlgEdgeStartTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeStartTrigDigFltrEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetAnlgEdgeStartTrigDigFltrEnable(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeStartTrigDigFltrEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeStartTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgEdgeStartTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgEdgeStartTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeStartTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgEdgeStartTrigDigFltrMinPulseWidth(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeStartTrigDigFltrMinPulseWidth(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeStartTrigDigFltrTimebaseSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetAnlgEdgeStartTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAnlgEdgeStartTrigDigFltrTimebaseSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeStartTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetAnlgEdgeStartTrigDigFltrTimebaseSrc(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeStartTrigDigFltrTimebaseSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeStartTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgEdgeStartTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgEdgeStartTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeStartTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgEdgeStartTrigDigFltrTimebaseRate(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeStartTrigDigFltrTimebaseRate(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeStartTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgEdgeStartTrigDigSyncEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetAnlgEdgeStartTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeStartTrigDigSyncEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetAnlgEdgeStartTrigDigSyncEnable(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeStartTrigDigSyncEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgMultiEdgeStartTrigSrcs(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetAnlgMultiEdgeStartTrigSrcs(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAnlgMultiEdgeStartTrigSrcs(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgMultiEdgeStartTrigSrcs(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetAnlgMultiEdgeStartTrigSrcs(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgMultiEdgeStartTrigSrcs(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgMultiEdgeStartTrigSlopes(taskHandle, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAnlgMultiEdgeStartTrigSlopes(taskHandle::TaskHandle, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAnlgMultiEdgeStartTrigSlopes(taskHandle, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAnlgMultiEdgeStartTrigSlopes(taskHandle::TaskHandle, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAnlgMultiEdgeStartTrigSlopes(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgMultiEdgeStartTrigSlopes(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgMultiEdgeStartTrigLvls(taskHandle, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAnlgMultiEdgeStartTrigLvls(taskHandle::TaskHandle, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAnlgMultiEdgeStartTrigLvls(taskHandle, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAnlgMultiEdgeStartTrigLvls(taskHandle::TaskHandle, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAnlgMultiEdgeStartTrigLvls(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgMultiEdgeStartTrigLvls(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgMultiEdgeStartTrigHysts(taskHandle, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAnlgMultiEdgeStartTrigHysts(taskHandle::TaskHandle, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAnlgMultiEdgeStartTrigHysts(taskHandle, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAnlgMultiEdgeStartTrigHysts(taskHandle::TaskHandle, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAnlgMultiEdgeStartTrigHysts(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgMultiEdgeStartTrigHysts(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgMultiEdgeStartTrigCouplings(taskHandle, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAnlgMultiEdgeStartTrigCouplings(taskHandle::TaskHandle, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAnlgMultiEdgeStartTrigCouplings(taskHandle, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAnlgMultiEdgeStartTrigCouplings(taskHandle::TaskHandle, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAnlgMultiEdgeStartTrigCouplings(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgMultiEdgeStartTrigCouplings(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinStartTrigSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetAnlgWinStartTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAnlgWinStartTrigSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinStartTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetAnlgWinStartTrigSrc(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinStartTrigSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinStartTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinStartTrigWhen(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetAnlgWinStartTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinStartTrigWhen(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetAnlgWinStartTrigWhen(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinStartTrigWhen(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinStartTrigTop(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinStartTrigTop(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgWinStartTrigTop(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinStartTrigTop(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgWinStartTrigTop(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinStartTrigTop(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinStartTrigBtm(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinStartTrigBtm(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgWinStartTrigBtm(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinStartTrigBtm(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgWinStartTrigBtm(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinStartTrigBtm(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinStartTrigCoupling(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinStartTrigCoupling(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetAnlgWinStartTrigCoupling(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinStartTrigCoupling(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetAnlgWinStartTrigCoupling(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinStartTrigCoupling(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinStartTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinStartTrigDigFltrEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetAnlgWinStartTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinStartTrigDigFltrEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetAnlgWinStartTrigDigFltrEnable(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinStartTrigDigFltrEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinStartTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinStartTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgWinStartTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinStartTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgWinStartTrigDigFltrMinPulseWidth(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinStartTrigDigFltrMinPulseWidth(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinStartTrigDigFltrTimebaseSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetAnlgWinStartTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

