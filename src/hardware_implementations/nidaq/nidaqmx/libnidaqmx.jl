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

function DAQmxSetAnlgWinStartTrigDigFltrTimebaseSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinStartTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetAnlgWinStartTrigDigFltrTimebaseSrc(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinStartTrigDigFltrTimebaseSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinStartTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinStartTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgWinStartTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinStartTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgWinStartTrigDigFltrTimebaseRate(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinStartTrigDigFltrTimebaseRate(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinStartTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinStartTrigDigSyncEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetAnlgWinStartTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinStartTrigDigSyncEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetAnlgWinStartTrigDigSyncEnable(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinStartTrigDigSyncEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetStartTrigTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxGetStartTrigTrigWhen(taskHandle::TaskHandle, data::Ptr{CVIAbsoluteTime})::int32
end

function DAQmxSetStartTrigTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxSetStartTrigTrigWhen(taskHandle::TaskHandle, data::CVIAbsoluteTime)::int32
end

function DAQmxResetStartTrigTrigWhen(taskHandle)
    @ccall libnidaq.DAQmxResetStartTrigTrigWhen(taskHandle::TaskHandle)::int32
end

function DAQmxGetStartTrigTimescale(taskHandle, data)
    @ccall libnidaq.DAQmxGetStartTrigTimescale(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetStartTrigTimescale(taskHandle, data)
    @ccall libnidaq.DAQmxSetStartTrigTimescale(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetStartTrigTimescale(taskHandle)
    @ccall libnidaq.DAQmxResetStartTrigTimescale(taskHandle::TaskHandle)::int32
end

function DAQmxGetStartTrigTimestampEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetStartTrigTimestampEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetStartTrigTimestampEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetStartTrigTimestampEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetStartTrigTimestampEnable(taskHandle)
    @ccall libnidaq.DAQmxResetStartTrigTimestampEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetStartTrigTimestampTimescale(taskHandle, data)
    @ccall libnidaq.DAQmxGetStartTrigTimestampTimescale(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetStartTrigTimestampTimescale(taskHandle, data)
    @ccall libnidaq.DAQmxSetStartTrigTimestampTimescale(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetStartTrigTimestampTimescale(taskHandle)
    @ccall libnidaq.DAQmxResetStartTrigTimestampTimescale(taskHandle::TaskHandle)::int32
end

function DAQmxGetStartTrigTimestampVal(taskHandle, data)
    @ccall libnidaq.DAQmxGetStartTrigTimestampVal(taskHandle::TaskHandle, data::Ptr{CVIAbsoluteTime})::int32
end

function DAQmxGetStartTrigDelay(taskHandle, data)
    @ccall libnidaq.DAQmxGetStartTrigDelay(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetStartTrigDelay(taskHandle, data)
    @ccall libnidaq.DAQmxSetStartTrigDelay(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetStartTrigDelay(taskHandle)
    @ccall libnidaq.DAQmxResetStartTrigDelay(taskHandle::TaskHandle)::int32
end

function DAQmxGetStartTrigDelayUnits(taskHandle, data)
    @ccall libnidaq.DAQmxGetStartTrigDelayUnits(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetStartTrigDelayUnits(taskHandle, data)
    @ccall libnidaq.DAQmxSetStartTrigDelayUnits(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetStartTrigDelayUnits(taskHandle)
    @ccall libnidaq.DAQmxResetStartTrigDelayUnits(taskHandle::TaskHandle)::int32
end

function DAQmxGetStartTrigRetriggerable(taskHandle, data)
    @ccall libnidaq.DAQmxGetStartTrigRetriggerable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetStartTrigRetriggerable(taskHandle, data)
    @ccall libnidaq.DAQmxSetStartTrigRetriggerable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetStartTrigRetriggerable(taskHandle)
    @ccall libnidaq.DAQmxResetStartTrigRetriggerable(taskHandle::TaskHandle)::int32
end

function DAQmxGetStartTrigTrigWin(taskHandle, data)
    @ccall libnidaq.DAQmxGetStartTrigTrigWin(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetStartTrigTrigWin(taskHandle, data)
    @ccall libnidaq.DAQmxSetStartTrigTrigWin(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetStartTrigTrigWin(taskHandle)
    @ccall libnidaq.DAQmxResetStartTrigTrigWin(taskHandle::TaskHandle)::int32
end

function DAQmxGetStartTrigRetriggerWin(taskHandle, data)
    @ccall libnidaq.DAQmxGetStartTrigRetriggerWin(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetStartTrigRetriggerWin(taskHandle, data)
    @ccall libnidaq.DAQmxSetStartTrigRetriggerWin(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetStartTrigRetriggerWin(taskHandle)
    @ccall libnidaq.DAQmxResetStartTrigRetriggerWin(taskHandle::TaskHandle)::int32
end

function DAQmxGetStartTrigMaxNumTrigsToDetect(taskHandle, data)
    @ccall libnidaq.DAQmxGetStartTrigMaxNumTrigsToDetect(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxSetStartTrigMaxNumTrigsToDetect(taskHandle, data)
    @ccall libnidaq.DAQmxSetStartTrigMaxNumTrigsToDetect(taskHandle::TaskHandle, data::uInt32)::int32
end

function DAQmxResetStartTrigMaxNumTrigsToDetect(taskHandle)
    @ccall libnidaq.DAQmxResetStartTrigMaxNumTrigsToDetect(taskHandle::TaskHandle)::int32
end

function DAQmxGetRefTrigType(taskHandle, data)
    @ccall libnidaq.DAQmxGetRefTrigType(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetRefTrigType(taskHandle, data)
    @ccall libnidaq.DAQmxSetRefTrigType(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetRefTrigType(taskHandle)
    @ccall libnidaq.DAQmxResetRefTrigType(taskHandle::TaskHandle)::int32
end

function DAQmxGetRefTrigPretrigSamples(taskHandle, data)
    @ccall libnidaq.DAQmxGetRefTrigPretrigSamples(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxSetRefTrigPretrigSamples(taskHandle, data)
    @ccall libnidaq.DAQmxSetRefTrigPretrigSamples(taskHandle::TaskHandle, data::uInt32)::int32
end

function DAQmxResetRefTrigPretrigSamples(taskHandle)
    @ccall libnidaq.DAQmxResetRefTrigPretrigSamples(taskHandle::TaskHandle)::int32
end

function DAQmxGetRefTrigTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetRefTrigTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDigEdgeRefTrigSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetDigEdgeRefTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetDigEdgeRefTrigSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeRefTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetDigEdgeRefTrigSrc(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeRefTrigSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeRefTrigEdge(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeRefTrigEdge(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetDigEdgeRefTrigEdge(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeRefTrigEdge(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetDigEdgeRefTrigEdge(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeRefTrigEdge(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeRefTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeRefTrigDigFltrEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetDigEdgeRefTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeRefTrigDigFltrEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetDigEdgeRefTrigDigFltrEnable(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeRefTrigDigFltrEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeRefTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeRefTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetDigEdgeRefTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeRefTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetDigEdgeRefTrigDigFltrMinPulseWidth(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeRefTrigDigFltrMinPulseWidth(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeRefTrigDigFltrTimebaseSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetDigEdgeRefTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetDigEdgeRefTrigDigFltrTimebaseSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeRefTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetDigEdgeRefTrigDigFltrTimebaseSrc(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeRefTrigDigFltrTimebaseSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeRefTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeRefTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetDigEdgeRefTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeRefTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetDigEdgeRefTrigDigFltrTimebaseRate(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeRefTrigDigFltrTimebaseRate(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeRefTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeRefTrigDigSyncEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetDigEdgeRefTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeRefTrigDigSyncEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetDigEdgeRefTrigDigSyncEnable(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeRefTrigDigSyncEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigPatternRefTrigSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetDigPatternRefTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetDigPatternRefTrigSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigPatternRefTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetDigPatternRefTrigSrc(taskHandle)
    @ccall libnidaq.DAQmxResetDigPatternRefTrigSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigPatternRefTrigPattern(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetDigPatternRefTrigPattern(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetDigPatternRefTrigPattern(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigPatternRefTrigPattern(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetDigPatternRefTrigPattern(taskHandle)
    @ccall libnidaq.DAQmxResetDigPatternRefTrigPattern(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigPatternRefTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigPatternRefTrigWhen(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetDigPatternRefTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigPatternRefTrigWhen(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetDigPatternRefTrigWhen(taskHandle)
    @ccall libnidaq.DAQmxResetDigPatternRefTrigWhen(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeRefTrigSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetAnlgEdgeRefTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAnlgEdgeRefTrigSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeRefTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetAnlgEdgeRefTrigSrc(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeRefTrigSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeRefTrigSlope(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgEdgeRefTrigSlope(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetAnlgEdgeRefTrigSlope(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeRefTrigSlope(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetAnlgEdgeRefTrigSlope(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeRefTrigSlope(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeRefTrigLvl(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgEdgeRefTrigLvl(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgEdgeRefTrigLvl(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeRefTrigLvl(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgEdgeRefTrigLvl(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeRefTrigLvl(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeRefTrigHyst(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgEdgeRefTrigHyst(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgEdgeRefTrigHyst(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeRefTrigHyst(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgEdgeRefTrigHyst(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeRefTrigHyst(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeRefTrigCoupling(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgEdgeRefTrigCoupling(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetAnlgEdgeRefTrigCoupling(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeRefTrigCoupling(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetAnlgEdgeRefTrigCoupling(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeRefTrigCoupling(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeRefTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgEdgeRefTrigDigFltrEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetAnlgEdgeRefTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeRefTrigDigFltrEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetAnlgEdgeRefTrigDigFltrEnable(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeRefTrigDigFltrEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeRefTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgEdgeRefTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgEdgeRefTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeRefTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgEdgeRefTrigDigFltrMinPulseWidth(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeRefTrigDigFltrMinPulseWidth(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeRefTrigDigFltrTimebaseSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetAnlgEdgeRefTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAnlgEdgeRefTrigDigFltrTimebaseSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeRefTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetAnlgEdgeRefTrigDigFltrTimebaseSrc(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeRefTrigDigFltrTimebaseSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeRefTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgEdgeRefTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgEdgeRefTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeRefTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgEdgeRefTrigDigFltrTimebaseRate(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeRefTrigDigFltrTimebaseRate(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgEdgeRefTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgEdgeRefTrigDigSyncEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetAnlgEdgeRefTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgEdgeRefTrigDigSyncEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetAnlgEdgeRefTrigDigSyncEnable(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgEdgeRefTrigDigSyncEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgMultiEdgeRefTrigSrcs(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetAnlgMultiEdgeRefTrigSrcs(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAnlgMultiEdgeRefTrigSrcs(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgMultiEdgeRefTrigSrcs(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetAnlgMultiEdgeRefTrigSrcs(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgMultiEdgeRefTrigSrcs(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgMultiEdgeRefTrigSlopes(taskHandle, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAnlgMultiEdgeRefTrigSlopes(taskHandle::TaskHandle, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAnlgMultiEdgeRefTrigSlopes(taskHandle, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAnlgMultiEdgeRefTrigSlopes(taskHandle::TaskHandle, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAnlgMultiEdgeRefTrigSlopes(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgMultiEdgeRefTrigSlopes(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgMultiEdgeRefTrigLvls(taskHandle, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAnlgMultiEdgeRefTrigLvls(taskHandle::TaskHandle, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAnlgMultiEdgeRefTrigLvls(taskHandle, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAnlgMultiEdgeRefTrigLvls(taskHandle::TaskHandle, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAnlgMultiEdgeRefTrigLvls(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgMultiEdgeRefTrigLvls(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgMultiEdgeRefTrigHysts(taskHandle, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAnlgMultiEdgeRefTrigHysts(taskHandle::TaskHandle, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAnlgMultiEdgeRefTrigHysts(taskHandle, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAnlgMultiEdgeRefTrigHysts(taskHandle::TaskHandle, data::Ptr{float64}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAnlgMultiEdgeRefTrigHysts(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgMultiEdgeRefTrigHysts(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgMultiEdgeRefTrigCouplings(taskHandle, data, arraySizeInElements)
    @ccall libnidaq.DAQmxGetAnlgMultiEdgeRefTrigCouplings(taskHandle::TaskHandle, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxSetAnlgMultiEdgeRefTrigCouplings(taskHandle, data, arraySizeInElements)
    @ccall libnidaq.DAQmxSetAnlgMultiEdgeRefTrigCouplings(taskHandle::TaskHandle, data::Ptr{int32}, arraySizeInElements::uInt32)::int32
end

function DAQmxResetAnlgMultiEdgeRefTrigCouplings(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgMultiEdgeRefTrigCouplings(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinRefTrigSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetAnlgWinRefTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAnlgWinRefTrigSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinRefTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetAnlgWinRefTrigSrc(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinRefTrigSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinRefTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinRefTrigWhen(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetAnlgWinRefTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinRefTrigWhen(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetAnlgWinRefTrigWhen(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinRefTrigWhen(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinRefTrigTop(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinRefTrigTop(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgWinRefTrigTop(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinRefTrigTop(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgWinRefTrigTop(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinRefTrigTop(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinRefTrigBtm(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinRefTrigBtm(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgWinRefTrigBtm(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinRefTrigBtm(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgWinRefTrigBtm(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinRefTrigBtm(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinRefTrigCoupling(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinRefTrigCoupling(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetAnlgWinRefTrigCoupling(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinRefTrigCoupling(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetAnlgWinRefTrigCoupling(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinRefTrigCoupling(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinRefTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinRefTrigDigFltrEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetAnlgWinRefTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinRefTrigDigFltrEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetAnlgWinRefTrigDigFltrEnable(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinRefTrigDigFltrEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinRefTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinRefTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgWinRefTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinRefTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgWinRefTrigDigFltrMinPulseWidth(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinRefTrigDigFltrMinPulseWidth(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinRefTrigDigFltrTimebaseSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetAnlgWinRefTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAnlgWinRefTrigDigFltrTimebaseSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinRefTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetAnlgWinRefTrigDigFltrTimebaseSrc(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinRefTrigDigFltrTimebaseSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinRefTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinRefTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgWinRefTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinRefTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgWinRefTrigDigFltrTimebaseRate(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinRefTrigDigFltrTimebaseRate(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinRefTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinRefTrigDigSyncEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetAnlgWinRefTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinRefTrigDigSyncEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetAnlgWinRefTrigDigSyncEnable(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinRefTrigDigSyncEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetRefTrigAutoTrigEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetRefTrigAutoTrigEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetRefTrigAutoTrigEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetRefTrigAutoTrigEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetRefTrigAutoTrigEnable(taskHandle)
    @ccall libnidaq.DAQmxResetRefTrigAutoTrigEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetRefTrigAutoTriggered(taskHandle, data)
    @ccall libnidaq.DAQmxGetRefTrigAutoTriggered(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetRefTrigTimestampEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetRefTrigTimestampEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetRefTrigTimestampEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetRefTrigTimestampEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetRefTrigTimestampEnable(taskHandle)
    @ccall libnidaq.DAQmxResetRefTrigTimestampEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetRefTrigTimestampTimescale(taskHandle, data)
    @ccall libnidaq.DAQmxGetRefTrigTimestampTimescale(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetRefTrigTimestampTimescale(taskHandle, data)
    @ccall libnidaq.DAQmxSetRefTrigTimestampTimescale(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetRefTrigTimestampTimescale(taskHandle)
    @ccall libnidaq.DAQmxResetRefTrigTimestampTimescale(taskHandle::TaskHandle)::int32
end

function DAQmxGetRefTrigTimestampVal(taskHandle, data)
    @ccall libnidaq.DAQmxGetRefTrigTimestampVal(taskHandle::TaskHandle, data::Ptr{CVIAbsoluteTime})::int32
end

function DAQmxGetRefTrigDelay(taskHandle, data)
    @ccall libnidaq.DAQmxGetRefTrigDelay(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetRefTrigDelay(taskHandle, data)
    @ccall libnidaq.DAQmxSetRefTrigDelay(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetRefTrigDelay(taskHandle)
    @ccall libnidaq.DAQmxResetRefTrigDelay(taskHandle::TaskHandle)::int32
end

function DAQmxGetRefTrigRetriggerable(taskHandle, data)
    @ccall libnidaq.DAQmxGetRefTrigRetriggerable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetRefTrigRetriggerable(taskHandle, data)
    @ccall libnidaq.DAQmxSetRefTrigRetriggerable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetRefTrigRetriggerable(taskHandle)
    @ccall libnidaq.DAQmxResetRefTrigRetriggerable(taskHandle::TaskHandle)::int32
end

function DAQmxGetRefTrigTrigWin(taskHandle, data)
    @ccall libnidaq.DAQmxGetRefTrigTrigWin(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetRefTrigTrigWin(taskHandle, data)
    @ccall libnidaq.DAQmxSetRefTrigTrigWin(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetRefTrigTrigWin(taskHandle)
    @ccall libnidaq.DAQmxResetRefTrigTrigWin(taskHandle::TaskHandle)::int32
end

function DAQmxGetRefTrigRetriggerWin(taskHandle, data)
    @ccall libnidaq.DAQmxGetRefTrigRetriggerWin(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetRefTrigRetriggerWin(taskHandle, data)
    @ccall libnidaq.DAQmxSetRefTrigRetriggerWin(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetRefTrigRetriggerWin(taskHandle)
    @ccall libnidaq.DAQmxResetRefTrigRetriggerWin(taskHandle::TaskHandle)::int32
end

function DAQmxGetRefTrigMaxNumTrigsToDetect(taskHandle, data)
    @ccall libnidaq.DAQmxGetRefTrigMaxNumTrigsToDetect(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxSetRefTrigMaxNumTrigsToDetect(taskHandle, data)
    @ccall libnidaq.DAQmxSetRefTrigMaxNumTrigsToDetect(taskHandle::TaskHandle, data::uInt32)::int32
end

function DAQmxResetRefTrigMaxNumTrigsToDetect(taskHandle)
    @ccall libnidaq.DAQmxResetRefTrigMaxNumTrigsToDetect(taskHandle::TaskHandle)::int32
end

function DAQmxGetAdvTrigType(taskHandle, data)
    @ccall libnidaq.DAQmxGetAdvTrigType(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetAdvTrigType(taskHandle, data)
    @ccall libnidaq.DAQmxSetAdvTrigType(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetAdvTrigType(taskHandle)
    @ccall libnidaq.DAQmxResetAdvTrigType(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeAdvTrigSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetDigEdgeAdvTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetDigEdgeAdvTrigSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeAdvTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetDigEdgeAdvTrigSrc(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeAdvTrigSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeAdvTrigEdge(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeAdvTrigEdge(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetDigEdgeAdvTrigEdge(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeAdvTrigEdge(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetDigEdgeAdvTrigEdge(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeAdvTrigEdge(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeAdvTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeAdvTrigDigFltrEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetDigEdgeAdvTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeAdvTrigDigFltrEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetDigEdgeAdvTrigDigFltrEnable(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeAdvTrigDigFltrEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetHshkTrigType(taskHandle, data)
    @ccall libnidaq.DAQmxGetHshkTrigType(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetHshkTrigType(taskHandle, data)
    @ccall libnidaq.DAQmxSetHshkTrigType(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetHshkTrigType(taskHandle)
    @ccall libnidaq.DAQmxResetHshkTrigType(taskHandle::TaskHandle)::int32
end

function DAQmxGetInterlockedHshkTrigSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetInterlockedHshkTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetInterlockedHshkTrigSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetInterlockedHshkTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetInterlockedHshkTrigSrc(taskHandle)
    @ccall libnidaq.DAQmxResetInterlockedHshkTrigSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetInterlockedHshkTrigAssertedLvl(taskHandle, data)
    @ccall libnidaq.DAQmxGetInterlockedHshkTrigAssertedLvl(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetInterlockedHshkTrigAssertedLvl(taskHandle, data)
    @ccall libnidaq.DAQmxSetInterlockedHshkTrigAssertedLvl(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetInterlockedHshkTrigAssertedLvl(taskHandle)
    @ccall libnidaq.DAQmxResetInterlockedHshkTrigAssertedLvl(taskHandle::TaskHandle)::int32
end

function DAQmxGetPauseTrigType(taskHandle, data)
    @ccall libnidaq.DAQmxGetPauseTrigType(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetPauseTrigType(taskHandle, data)
    @ccall libnidaq.DAQmxSetPauseTrigType(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetPauseTrigType(taskHandle)
    @ccall libnidaq.DAQmxResetPauseTrigType(taskHandle::TaskHandle)::int32
end

function DAQmxGetPauseTrigTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetPauseTrigTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetAnlgLvlPauseTrigSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetAnlgLvlPauseTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAnlgLvlPauseTrigSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgLvlPauseTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetAnlgLvlPauseTrigSrc(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgLvlPauseTrigSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgLvlPauseTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgLvlPauseTrigWhen(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetAnlgLvlPauseTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgLvlPauseTrigWhen(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetAnlgLvlPauseTrigWhen(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgLvlPauseTrigWhen(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgLvlPauseTrigLvl(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgLvlPauseTrigLvl(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgLvlPauseTrigLvl(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgLvlPauseTrigLvl(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgLvlPauseTrigLvl(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgLvlPauseTrigLvl(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgLvlPauseTrigHyst(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgLvlPauseTrigHyst(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgLvlPauseTrigHyst(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgLvlPauseTrigHyst(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgLvlPauseTrigHyst(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgLvlPauseTrigHyst(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgLvlPauseTrigCoupling(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgLvlPauseTrigCoupling(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetAnlgLvlPauseTrigCoupling(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgLvlPauseTrigCoupling(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetAnlgLvlPauseTrigCoupling(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgLvlPauseTrigCoupling(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgLvlPauseTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgLvlPauseTrigDigFltrEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetAnlgLvlPauseTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgLvlPauseTrigDigFltrEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetAnlgLvlPauseTrigDigFltrEnable(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgLvlPauseTrigDigFltrEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgLvlPauseTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgLvlPauseTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgLvlPauseTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgLvlPauseTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgLvlPauseTrigDigFltrMinPulseWidth(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgLvlPauseTrigDigFltrMinPulseWidth(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgLvlPauseTrigDigFltrTimebaseSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetAnlgLvlPauseTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAnlgLvlPauseTrigDigFltrTimebaseSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgLvlPauseTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetAnlgLvlPauseTrigDigFltrTimebaseSrc(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgLvlPauseTrigDigFltrTimebaseSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgLvlPauseTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgLvlPauseTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgLvlPauseTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgLvlPauseTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgLvlPauseTrigDigFltrTimebaseRate(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgLvlPauseTrigDigFltrTimebaseRate(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgLvlPauseTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgLvlPauseTrigDigSyncEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetAnlgLvlPauseTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgLvlPauseTrigDigSyncEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetAnlgLvlPauseTrigDigSyncEnable(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgLvlPauseTrigDigSyncEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinPauseTrigSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetAnlgWinPauseTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAnlgWinPauseTrigSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinPauseTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetAnlgWinPauseTrigSrc(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinPauseTrigSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinPauseTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinPauseTrigWhen(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetAnlgWinPauseTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinPauseTrigWhen(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetAnlgWinPauseTrigWhen(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinPauseTrigWhen(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinPauseTrigTop(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinPauseTrigTop(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgWinPauseTrigTop(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinPauseTrigTop(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgWinPauseTrigTop(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinPauseTrigTop(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinPauseTrigBtm(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinPauseTrigBtm(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgWinPauseTrigBtm(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinPauseTrigBtm(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgWinPauseTrigBtm(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinPauseTrigBtm(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinPauseTrigCoupling(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinPauseTrigCoupling(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetAnlgWinPauseTrigCoupling(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinPauseTrigCoupling(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetAnlgWinPauseTrigCoupling(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinPauseTrigCoupling(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinPauseTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinPauseTrigDigFltrEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetAnlgWinPauseTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinPauseTrigDigFltrEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetAnlgWinPauseTrigDigFltrEnable(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinPauseTrigDigFltrEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinPauseTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinPauseTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgWinPauseTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinPauseTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgWinPauseTrigDigFltrMinPulseWidth(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinPauseTrigDigFltrMinPulseWidth(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinPauseTrigDigFltrTimebaseSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetAnlgWinPauseTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetAnlgWinPauseTrigDigFltrTimebaseSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinPauseTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetAnlgWinPauseTrigDigFltrTimebaseSrc(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinPauseTrigDigFltrTimebaseSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinPauseTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinPauseTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetAnlgWinPauseTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinPauseTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetAnlgWinPauseTrigDigFltrTimebaseRate(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinPauseTrigDigFltrTimebaseRate(taskHandle::TaskHandle)::int32
end

function DAQmxGetAnlgWinPauseTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetAnlgWinPauseTrigDigSyncEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetAnlgWinPauseTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetAnlgWinPauseTrigDigSyncEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetAnlgWinPauseTrigDigSyncEnable(taskHandle)
    @ccall libnidaq.DAQmxResetAnlgWinPauseTrigDigSyncEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigLvlPauseTrigSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetDigLvlPauseTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetDigLvlPauseTrigSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigLvlPauseTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetDigLvlPauseTrigSrc(taskHandle)
    @ccall libnidaq.DAQmxResetDigLvlPauseTrigSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigLvlPauseTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigLvlPauseTrigWhen(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetDigLvlPauseTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigLvlPauseTrigWhen(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetDigLvlPauseTrigWhen(taskHandle)
    @ccall libnidaq.DAQmxResetDigLvlPauseTrigWhen(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigLvlPauseTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigLvlPauseTrigDigFltrEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetDigLvlPauseTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigLvlPauseTrigDigFltrEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetDigLvlPauseTrigDigFltrEnable(taskHandle)
    @ccall libnidaq.DAQmxResetDigLvlPauseTrigDigFltrEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigLvlPauseTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigLvlPauseTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetDigLvlPauseTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigLvlPauseTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetDigLvlPauseTrigDigFltrMinPulseWidth(taskHandle)
    @ccall libnidaq.DAQmxResetDigLvlPauseTrigDigFltrMinPulseWidth(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigLvlPauseTrigDigFltrTimebaseSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetDigLvlPauseTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetDigLvlPauseTrigDigFltrTimebaseSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigLvlPauseTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetDigLvlPauseTrigDigFltrTimebaseSrc(taskHandle)
    @ccall libnidaq.DAQmxResetDigLvlPauseTrigDigFltrTimebaseSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigLvlPauseTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigLvlPauseTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetDigLvlPauseTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigLvlPauseTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetDigLvlPauseTrigDigFltrTimebaseRate(taskHandle)
    @ccall libnidaq.DAQmxResetDigLvlPauseTrigDigFltrTimebaseRate(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigLvlPauseTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigLvlPauseTrigDigSyncEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetDigLvlPauseTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigLvlPauseTrigDigSyncEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetDigLvlPauseTrigDigSyncEnable(taskHandle)
    @ccall libnidaq.DAQmxResetDigLvlPauseTrigDigSyncEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigPatternPauseTrigSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetDigPatternPauseTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetDigPatternPauseTrigSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigPatternPauseTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetDigPatternPauseTrigSrc(taskHandle)
    @ccall libnidaq.DAQmxResetDigPatternPauseTrigSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigPatternPauseTrigPattern(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetDigPatternPauseTrigPattern(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetDigPatternPauseTrigPattern(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigPatternPauseTrigPattern(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetDigPatternPauseTrigPattern(taskHandle)
    @ccall libnidaq.DAQmxResetDigPatternPauseTrigPattern(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigPatternPauseTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigPatternPauseTrigWhen(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetDigPatternPauseTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigPatternPauseTrigWhen(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetDigPatternPauseTrigWhen(taskHandle)
    @ccall libnidaq.DAQmxResetDigPatternPauseTrigWhen(taskHandle::TaskHandle)::int32
end

function DAQmxGetArmStartTrigType(taskHandle, data)
    @ccall libnidaq.DAQmxGetArmStartTrigType(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetArmStartTrigType(taskHandle, data)
    @ccall libnidaq.DAQmxSetArmStartTrigType(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetArmStartTrigType(taskHandle)
    @ccall libnidaq.DAQmxResetArmStartTrigType(taskHandle::TaskHandle)::int32
end

function DAQmxGetArmStartTerm(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetArmStartTerm(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetDigEdgeArmStartTrigSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetDigEdgeArmStartTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetDigEdgeArmStartTrigSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeArmStartTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetDigEdgeArmStartTrigSrc(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeArmStartTrigSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeArmStartTrigEdge(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeArmStartTrigEdge(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetDigEdgeArmStartTrigEdge(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeArmStartTrigEdge(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetDigEdgeArmStartTrigEdge(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeArmStartTrigEdge(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeArmStartTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeArmStartTrigDigFltrEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetDigEdgeArmStartTrigDigFltrEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeArmStartTrigDigFltrEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetDigEdgeArmStartTrigDigFltrEnable(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeArmStartTrigDigFltrEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeArmStartTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeArmStartTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetDigEdgeArmStartTrigDigFltrMinPulseWidth(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeArmStartTrigDigFltrMinPulseWidth(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetDigEdgeArmStartTrigDigFltrMinPulseWidth(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeArmStartTrigDigFltrMinPulseWidth(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeArmStartTrigDigFltrTimebaseSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetDigEdgeArmStartTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetDigEdgeArmStartTrigDigFltrTimebaseSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeArmStartTrigDigFltrTimebaseSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetDigEdgeArmStartTrigDigFltrTimebaseSrc(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeArmStartTrigDigFltrTimebaseSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeArmStartTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeArmStartTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetDigEdgeArmStartTrigDigFltrTimebaseRate(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeArmStartTrigDigFltrTimebaseRate(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetDigEdgeArmStartTrigDigFltrTimebaseRate(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeArmStartTrigDigFltrTimebaseRate(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeArmStartTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeArmStartTrigDigSyncEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetDigEdgeArmStartTrigDigSyncEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeArmStartTrigDigSyncEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetDigEdgeArmStartTrigDigSyncEnable(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeArmStartTrigDigSyncEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetArmStartTrigTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxGetArmStartTrigTrigWhen(taskHandle::TaskHandle, data::Ptr{CVIAbsoluteTime})::int32
end

function DAQmxSetArmStartTrigTrigWhen(taskHandle, data)
    @ccall libnidaq.DAQmxSetArmStartTrigTrigWhen(taskHandle::TaskHandle, data::CVIAbsoluteTime)::int32
end

function DAQmxResetArmStartTrigTrigWhen(taskHandle)
    @ccall libnidaq.DAQmxResetArmStartTrigTrigWhen(taskHandle::TaskHandle)::int32
end

function DAQmxGetArmStartTrigTimescale(taskHandle, data)
    @ccall libnidaq.DAQmxGetArmStartTrigTimescale(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetArmStartTrigTimescale(taskHandle, data)
    @ccall libnidaq.DAQmxSetArmStartTrigTimescale(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetArmStartTrigTimescale(taskHandle)
    @ccall libnidaq.DAQmxResetArmStartTrigTimescale(taskHandle::TaskHandle)::int32
end

function DAQmxGetArmStartTrigTimestampEnable(taskHandle, data)
    @ccall libnidaq.DAQmxGetArmStartTrigTimestampEnable(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetArmStartTrigTimestampEnable(taskHandle, data)
    @ccall libnidaq.DAQmxSetArmStartTrigTimestampEnable(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetArmStartTrigTimestampEnable(taskHandle)
    @ccall libnidaq.DAQmxResetArmStartTrigTimestampEnable(taskHandle::TaskHandle)::int32
end

function DAQmxGetArmStartTrigTimestampTimescale(taskHandle, data)
    @ccall libnidaq.DAQmxGetArmStartTrigTimestampTimescale(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetArmStartTrigTimestampTimescale(taskHandle, data)
    @ccall libnidaq.DAQmxSetArmStartTrigTimestampTimescale(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetArmStartTrigTimestampTimescale(taskHandle)
    @ccall libnidaq.DAQmxResetArmStartTrigTimestampTimescale(taskHandle::TaskHandle)::int32
end

function DAQmxGetArmStartTrigTimestampVal(taskHandle, data)
    @ccall libnidaq.DAQmxGetArmStartTrigTimestampVal(taskHandle::TaskHandle, data::Ptr{CVIAbsoluteTime})::int32
end

function DAQmxGetTriggerSyncType(taskHandle, data)
    @ccall libnidaq.DAQmxGetTriggerSyncType(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetTriggerSyncType(taskHandle, data)
    @ccall libnidaq.DAQmxSetTriggerSyncType(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetTriggerSyncType(taskHandle)
    @ccall libnidaq.DAQmxResetTriggerSyncType(taskHandle::TaskHandle)::int32
end

function DAQmxGetWatchdogTimeout(taskHandle, data)
    @ccall libnidaq.DAQmxGetWatchdogTimeout(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetWatchdogTimeout(taskHandle, data)
    @ccall libnidaq.DAQmxSetWatchdogTimeout(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetWatchdogTimeout(taskHandle)
    @ccall libnidaq.DAQmxResetWatchdogTimeout(taskHandle::TaskHandle)::int32
end

function DAQmxGetWatchdogExpirTrigType(taskHandle, data)
    @ccall libnidaq.DAQmxGetWatchdogExpirTrigType(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetWatchdogExpirTrigType(taskHandle, data)
    @ccall libnidaq.DAQmxSetWatchdogExpirTrigType(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetWatchdogExpirTrigType(taskHandle)
    @ccall libnidaq.DAQmxResetWatchdogExpirTrigType(taskHandle::TaskHandle)::int32
end

function DAQmxGetWatchdogExpirTrigTrigOnNetworkConnLoss(taskHandle, data)
    @ccall libnidaq.DAQmxGetWatchdogExpirTrigTrigOnNetworkConnLoss(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxSetWatchdogExpirTrigTrigOnNetworkConnLoss(taskHandle, data)
    @ccall libnidaq.DAQmxSetWatchdogExpirTrigTrigOnNetworkConnLoss(taskHandle::TaskHandle, data::bool32)::int32
end

function DAQmxResetWatchdogExpirTrigTrigOnNetworkConnLoss(taskHandle)
    @ccall libnidaq.DAQmxResetWatchdogExpirTrigTrigOnNetworkConnLoss(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeWatchdogExpirTrigSrc(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetDigEdgeWatchdogExpirTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxSetDigEdgeWatchdogExpirTrigSrc(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeWatchdogExpirTrigSrc(taskHandle::TaskHandle, data::Ptr{Cchar})::int32
end

function DAQmxResetDigEdgeWatchdogExpirTrigSrc(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeWatchdogExpirTrigSrc(taskHandle::TaskHandle)::int32
end

function DAQmxGetDigEdgeWatchdogExpirTrigEdge(taskHandle, data)
    @ccall libnidaq.DAQmxGetDigEdgeWatchdogExpirTrigEdge(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetDigEdgeWatchdogExpirTrigEdge(taskHandle, data)
    @ccall libnidaq.DAQmxSetDigEdgeWatchdogExpirTrigEdge(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetDigEdgeWatchdogExpirTrigEdge(taskHandle)
    @ccall libnidaq.DAQmxResetDigEdgeWatchdogExpirTrigEdge(taskHandle::TaskHandle)::int32
end

function DAQmxGetWatchdogDOExpirState(taskHandle, lines, data)
    @ccall libnidaq.DAQmxGetWatchdogDOExpirState(taskHandle::TaskHandle, lines::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetWatchdogDOExpirState(taskHandle, lines, data)
    @ccall libnidaq.DAQmxSetWatchdogDOExpirState(taskHandle::TaskHandle, lines::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetWatchdogDOExpirState(taskHandle, lines)
    @ccall libnidaq.DAQmxResetWatchdogDOExpirState(taskHandle::TaskHandle, lines::Ptr{Cchar})::int32
end

function DAQmxGetWatchdogAOOutputType(taskHandle, lines, data)
    @ccall libnidaq.DAQmxGetWatchdogAOOutputType(taskHandle::TaskHandle, lines::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetWatchdogAOOutputType(taskHandle, lines, data)
    @ccall libnidaq.DAQmxSetWatchdogAOOutputType(taskHandle::TaskHandle, lines::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetWatchdogAOOutputType(taskHandle, lines)
    @ccall libnidaq.DAQmxResetWatchdogAOOutputType(taskHandle::TaskHandle, lines::Ptr{Cchar})::int32
end

function DAQmxGetWatchdogAOExpirState(taskHandle, lines, data)
    @ccall libnidaq.DAQmxGetWatchdogAOExpirState(taskHandle::TaskHandle, lines::Ptr{Cchar}, data::Ptr{float64})::int32
end

function DAQmxSetWatchdogAOExpirState(taskHandle, lines, data)
    @ccall libnidaq.DAQmxSetWatchdogAOExpirState(taskHandle::TaskHandle, lines::Ptr{Cchar}, data::float64)::int32
end

function DAQmxResetWatchdogAOExpirState(taskHandle, lines)
    @ccall libnidaq.DAQmxResetWatchdogAOExpirState(taskHandle::TaskHandle, lines::Ptr{Cchar})::int32
end

function DAQmxGetWatchdogCOExpirState(taskHandle, lines, data)
    @ccall libnidaq.DAQmxGetWatchdogCOExpirState(taskHandle::TaskHandle, lines::Ptr{Cchar}, data::Ptr{int32})::int32
end

function DAQmxSetWatchdogCOExpirState(taskHandle, lines, data)
    @ccall libnidaq.DAQmxSetWatchdogCOExpirState(taskHandle::TaskHandle, lines::Ptr{Cchar}, data::int32)::int32
end

function DAQmxResetWatchdogCOExpirState(taskHandle, lines)
    @ccall libnidaq.DAQmxResetWatchdogCOExpirState(taskHandle::TaskHandle, lines::Ptr{Cchar})::int32
end

function DAQmxGetWatchdogHasExpired(taskHandle, data)
    @ccall libnidaq.DAQmxGetWatchdogHasExpired(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetWriteRelativeTo(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteRelativeTo(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetWriteRelativeTo(taskHandle, data)
    @ccall libnidaq.DAQmxSetWriteRelativeTo(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetWriteRelativeTo(taskHandle)
    @ccall libnidaq.DAQmxResetWriteRelativeTo(taskHandle::TaskHandle)::int32
end

function DAQmxGetWriteOffset(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteOffset(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetWriteOffset(taskHandle, data)
    @ccall libnidaq.DAQmxSetWriteOffset(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetWriteOffset(taskHandle)
    @ccall libnidaq.DAQmxResetWriteOffset(taskHandle::TaskHandle)::int32
end

function DAQmxGetWriteRegenMode(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteRegenMode(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetWriteRegenMode(taskHandle, data)
    @ccall libnidaq.DAQmxSetWriteRegenMode(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetWriteRegenMode(taskHandle)
    @ccall libnidaq.DAQmxResetWriteRegenMode(taskHandle::TaskHandle)::int32
end

function DAQmxGetWriteCurrWritePos(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteCurrWritePos(taskHandle::TaskHandle, data::Ptr{uInt64})::int32
end

function DAQmxGetWriteOvercurrentChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteOvercurrentChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetWriteOvercurrentChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetWriteOvercurrentChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetWriteOvertemperatureChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteOvertemperatureChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetWriteOvertemperatureChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetWriteOvertemperatureChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetWriteExternalOvervoltageChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteExternalOvervoltageChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetWriteExternalOvervoltageChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetWriteExternalOvervoltageChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetWriteOverloadedChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteOverloadedChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetWriteOverloadedChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetWriteOverloadedChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetWriteOpenCurrentLoopChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteOpenCurrentLoopChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetWriteOpenCurrentLoopChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetWriteOpenCurrentLoopChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetWritePowerSupplyFaultChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetWritePowerSupplyFaultChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetWritePowerSupplyFaultChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetWritePowerSupplyFaultChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetWriteSyncUnlockedChansExist(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteSyncUnlockedChansExist(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetWriteSyncUnlockedChans(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetWriteSyncUnlockedChans(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetWriteSpaceAvail(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteSpaceAvail(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxGetWriteTotalSampPerChanGenerated(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteTotalSampPerChanGenerated(taskHandle::TaskHandle, data::Ptr{uInt64})::int32
end

function DAQmxGetWriteAccessoryInsertionOrRemovalDetected(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteAccessoryInsertionOrRemovalDetected(taskHandle::TaskHandle, data::Ptr{bool32})::int32
end

function DAQmxGetWriteDevsWithInsertedOrRemovedAccessories(taskHandle, data, bufferSize)
    @ccall libnidaq.DAQmxGetWriteDevsWithInsertedOrRemovedAccessories(taskHandle::TaskHandle, data::Ptr{Cchar}, bufferSize::uInt32)::int32
end

function DAQmxGetWriteRawDataWidth(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteRawDataWidth(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxGetWriteNumChans(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteNumChans(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxGetWriteWaitMode(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteWaitMode(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetWriteWaitMode(taskHandle, data)
    @ccall libnidaq.DAQmxSetWriteWaitMode(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetWriteWaitMode(taskHandle)
    @ccall libnidaq.DAQmxResetWriteWaitMode(taskHandle::TaskHandle)::int32
end

function DAQmxGetWriteSleepTime(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteSleepTime(taskHandle::TaskHandle, data::Ptr{float64})::int32
end

function DAQmxSetWriteSleepTime(taskHandle, data)
    @ccall libnidaq.DAQmxSetWriteSleepTime(taskHandle::TaskHandle, data::float64)::int32
end

function DAQmxResetWriteSleepTime(taskHandle)
    @ccall libnidaq.DAQmxResetWriteSleepTime(taskHandle::TaskHandle)::int32
end

function DAQmxGetWriteDigitalLinesBytesPerChan(taskHandle, data)
    @ccall libnidaq.DAQmxGetWriteDigitalLinesBytesPerChan(taskHandle::TaskHandle, data::Ptr{uInt32})::int32
end

function DAQmxGetSampClkTimingResponseMode(taskHandle, data)
    @ccall libnidaq.DAQmxGetSampClkTimingResponseMode(taskHandle::TaskHandle, data::Ptr{int32})::int32
end

function DAQmxSetSampClkTimingResponseMode(taskHandle, data)
    @ccall libnidaq.DAQmxSetSampClkTimingResponseMode(taskHandle::TaskHandle, data::int32)::int32
end

function DAQmxResetSampClkTimingResponseMode(taskHandle)
    @ccall libnidaq.DAQmxResetSampClkTimingResponseMode(taskHandle::TaskHandle)::int32
end

const DAQmx_Buf_Input_BufSize = 0x186c

const DAQmx_Buf_Input_OnbrdBufSize = 0x230a

const DAQmx_Buf_Output_BufSize = 0x186d

const DAQmx_Buf_Output_OnbrdBufSize = 0x230b

const DAQmx_SelfCal_Supported = 0x1860

const DAQmx_SelfCal_LastTemp = 0x1864

const DAQmx_ExtCal_RecommendedInterval = 0x1868

const DAQmx_ExtCal_LastTemp = 0x1867

const DAQmx_Cal_UserDefinedInfo = 0x1861

const DAQmx_Cal_UserDefinedInfo_MaxSize = 0x191c

const DAQmx_Cal_DevTemp = 0x223b

const DAQmx_Cal_AccConnectionCount = 0x2feb

const DAQmx_Cal_RecommendedAccConnectionCountLimit = 0x2fec

const DAQmx_AI_Max = 0x17dd

const DAQmx_AI_Min = 0x17de

const DAQmx_AI_CustomScaleName = 0x17e0

const DAQmx_AI_MeasType = 0x0695

const DAQmx_AI_Voltage_Units = 0x1094

const DAQmx_AI_Voltage_dBRef = 0x29b0

const DAQmx_AI_Voltage_ACRMS_Units = 0x17e2

const DAQmx_AI_Temp_Units = 0x1033

const DAQmx_AI_Thrmcpl_Type = 0x1050

const DAQmx_AI_Thrmcpl_ScaleType = 0x29d0

const DAQmx_AI_Thrmcpl_CJCSrc = 0x1035

const DAQmx_AI_Thrmcpl_CJCVal = 0x1036

const DAQmx_AI_Thrmcpl_CJCChan = 0x1034

const DAQmx_AI_RTD_Type = 0x1032

const DAQmx_AI_RTD_R0 = 0x1030

const DAQmx_AI_RTD_A = 0x1010

const DAQmx_AI_RTD_B = 0x1011

const DAQmx_AI_RTD_C = 0x1013

const DAQmx_AI_Thrmstr_A = 0x18c9

const DAQmx_AI_Thrmstr_B = 0x18cb

const DAQmx_AI_Thrmstr_C = 0x18ca

const DAQmx_AI_Thrmstr_R1 = 0x1061

const DAQmx_AI_ForceReadFromChan = 0x18f8

const DAQmx_AI_Current_Units = 0x0701

const DAQmx_AI_Current_ACRMS_Units = 0x17e3

const DAQmx_AI_Strain_Units = 0x0981

const DAQmx_AI_StrainGage_ForceReadFromChan = 0x2ffa

const DAQmx_AI_StrainGage_GageFactor = 0x0994

const DAQmx_AI_StrainGage_PoissonRatio = 0x0998

const DAQmx_AI_StrainGage_Cfg = 0x0982

const DAQmx_AI_RosetteStrainGage_RosetteType = 0x2ffe

const DAQmx_AI_RosetteStrainGage_Orientation = 0x2ffc

const DAQmx_AI_RosetteStrainGage_StrainChans = 0x2ffb

const DAQmx_AI_RosetteStrainGage_RosetteMeasType = 0x2ffd

const DAQmx_AI_Resistance_Units = 0x0955

const DAQmx_AI_Freq_Units = 0x0806

const DAQmx_AI_Freq_ThreshVoltage = 0x0815

const DAQmx_AI_Freq_Hyst = 0x0814

const DAQmx_AI_LVDT_Units = 0x0910

const DAQmx_AI_LVDT_Sensitivity = 0x0939

const DAQmx_AI_LVDT_SensitivityUnits = 0x219a

const DAQmx_AI_RVDT_Units = 0x0877

const DAQmx_AI_RVDT_Sensitivity = 0x0903

const DAQmx_AI_RVDT_SensitivityUnits = 0x219b

const DAQmx_AI_EddyCurrentProxProbe_Units = 0x2ac0

const DAQmx_AI_EddyCurrentProxProbe_Sensitivity = 0x2abe

const DAQmx_AI_EddyCurrentProxProbe_SensitivityUnits = 0x2abf

const DAQmx_AI_Power_Units = 0x31ec

const DAQmx_AI_CalculatedPowerVoltage_Max = 0x31ed

const DAQmx_AI_CalculatedPowerVoltage_Min = 0x31ee

const DAQmx_AI_CalculatedPowerCurrent_Max = 0x31ef

const DAQmx_AI_CalculatedPowerCurrent_Min = 0x31f0

const DAQmx_AI_SoundPressure_MaxSoundPressureLvl = 0x223a

const DAQmx_AI_SoundPressure_Units = 0x1528

const DAQmx_AI_SoundPressure_dBRef = 0x29b1

const DAQmx_AI_Microphone_Sensitivity = 0x1536

const DAQmx_AI_Accel_Units = 0x0673

const DAQmx_AI_Accel_dBRef = 0x29b2

const DAQmx_AI_Accel_4WireDCVoltage_Sensitivity = 0x3115

const DAQmx_AI_Accel_4WireDCVoltage_SensitivityUnits = 0x3116

const DAQmx_AI_Accel_Sensitivity = 0x0692

const DAQmx_AI_Accel_SensitivityUnits = 0x219c

const DAQmx_AI_Accel_Charge_Sensitivity = 0x3113

const DAQmx_AI_Accel_Charge_SensitivityUnits = 0x3114

const DAQmx_AI_Velocity_Units = 0x2ff4

const DAQmx_AI_Velocity_IEPESensor_dBRef = 0x2ff5

const DAQmx_AI_Velocity_IEPESensor_Sensitivity = 0x2ff6

const DAQmx_AI_Velocity_IEPESensor_SensitivityUnits = 0x2ff7

const DAQmx_AI_Force_Units = 0x2f75

const DAQmx_AI_Force_IEPESensor_Sensitivity = 0x2f81

const DAQmx_AI_Force_IEPESensor_SensitivityUnits = 0x2f82

const DAQmx_AI_Pressure_Units = 0x2f76

const DAQmx_AI_Torque_Units = 0x2f77

const DAQmx_AI_Bridge_Units = 0x2f92

const DAQmx_AI_Bridge_ElectricalUnits = 0x2f87

const DAQmx_AI_Bridge_PhysicalUnits = 0x2f88

const DAQmx_AI_Bridge_ScaleType = 0x2f89

const DAQmx_AI_Bridge_TwoPointLin_First_ElectricalVal = 0x2f8a

const DAQmx_AI_Bridge_TwoPointLin_First_PhysicalVal = 0x2f8b

const DAQmx_AI_Bridge_TwoPointLin_Second_ElectricalVal = 0x2f8c

const DAQmx_AI_Bridge_TwoPointLin_Second_PhysicalVal = 0x2f8d

const DAQmx_AI_Bridge_Table_ElectricalVals = 0x2f8e

const DAQmx_AI_Bridge_Table_PhysicalVals = 0x2f8f

const DAQmx_AI_Bridge_Poly_ForwardCoeff = 0x2f90

const DAQmx_AI_Bridge_Poly_ReverseCoeff = 0x2f91

const DAQmx_AI_Charge_Units = 0x3112

const DAQmx_AI_Is_TEDS = 0x2983

const DAQmx_AI_TEDS_Units = 0x21e0

const DAQmx_AI_Coupling = 0x0064

const DAQmx_AI_Impedance = 0x0062

const DAQmx_AI_TermCfg = 0x1097

const DAQmx_AI_InputSrc = 0x2198

const DAQmx_AI_ResistanceCfg = 0x1881

const DAQmx_AI_LeadWireResistance = 0x17ee

const DAQmx_AI_Bridge_Cfg = 0x0087

const DAQmx_AI_Bridge_NomResistance = 0x17ec

const DAQmx_AI_Bridge_InitialVoltage = 0x17ed

const DAQmx_AI_Bridge_InitialRatio = 0x2f86

const DAQmx_AI_Bridge_ShuntCal_Enable = 0x0094

const DAQmx_AI_Bridge_ShuntCal_Select = 0x21d5

const DAQmx_AI_Bridge_ShuntCal_ShuntCalASrc = 0x30ca

const DAQmx_AI_Bridge_ShuntCal_GainAdjust = 0x193f

const DAQmx_AI_Bridge_ShuntCal_ShuntCalAResistance = 0x2f78

const DAQmx_AI_Bridge_ShuntCal_ShuntCalAActualResistance = 0x2f79

const DAQmx_AI_Bridge_ShuntCal_ShuntCalBResistance = 0x2f7a

const DAQmx_AI_Bridge_ShuntCal_ShuntCalBActualResistance = 0x2f7b

const DAQmx_AI_Bridge_Balance_CoarsePot = 0x17f1

const DAQmx_AI_Bridge_Balance_FinePot = 0x18f4

const DAQmx_AI_CurrentShunt_Loc = 0x17f2

const DAQmx_AI_CurrentShunt_Resistance = 0x17f3

const DAQmx_AI_Excit_Sense = 0x30fd

const DAQmx_AI_Excit_Src = 0x17f4

const DAQmx_AI_Excit_Val = 0x17f5

const DAQmx_AI_Excit_UseForScaling = 0x17fc

const DAQmx_AI_Excit_UseMultiplexed = 0x2180

const DAQmx_AI_Excit_ActualVal = 0x1883

const DAQmx_AI_Excit_DCorAC = 0x17fb

const DAQmx_AI_Excit_VoltageOrCurrent = 0x17f6

const DAQmx_AI_Excit_IdleOutputBehavior = 0x30b8

const DAQmx_AI_ACExcit_Freq = 0x0101

const DAQmx_AI_ACExcit_SyncEnable = 0x0102

const DAQmx_AI_ACExcit_WireMode = 0x18cd

const DAQmx_AI_SensorPower_Voltage = 0x3169

const DAQmx_AI_SensorPower_Cfg = 0x316a

const DAQmx_AI_SensorPower_Type = 0x316b

const DAQmx_AI_OpenThrmcplDetectEnable = 0x2f72

const DAQmx_AI_Thrmcpl_LeadOffsetVoltage = 0x2fb8

const DAQmx_AI_Atten = 0x1801

const DAQmx_AI_ProbeAtten = 0x2a88

const DAQmx_AI_Lowpass_Enable = 0x1802

const DAQmx_AI_Lowpass_CutoffFreq = 0x1803

const DAQmx_AI_Lowpass_SwitchCap_ClkSrc = 0x1884

const DAQmx_AI_Lowpass_SwitchCap_ExtClkFreq = 0x1885

const DAQmx_AI_Lowpass_SwitchCap_ExtClkDiv = 0x1886

const DAQmx_AI_Lowpass_SwitchCap_OutClkDiv = 0x1887

const DAQmx_AI_DigFltr_Enable = 0x30bd

const DAQmx_AI_DigFltr_Type = 0x30be

const DAQmx_AI_DigFltr_Response = 0x30bf

const DAQmx_AI_DigFltr_Order = 0x30c0

const DAQmx_AI_DigFltr_Lowpass_CutoffFreq = 0x30c1

const DAQmx_AI_DigFltr_Highpass_CutoffFreq = 0x30c2

const DAQmx_AI_DigFltr_Bandpass_CenterFreq = 0x30c3

const DAQmx_AI_DigFltr_Bandpass_Width = 0x30c4

const DAQmx_AI_DigFltr_Notch_CenterFreq = 0x30c5

const DAQmx_AI_DigFltr_Notch_Width = 0x30c6

const DAQmx_AI_DigFltr_Coeff = 0x30c7

const DAQmx_AI_Filter_Enable = 0x3173

const DAQmx_AI_Filter_Freq = 0x3174

const DAQmx_AI_Filter_Response = 0x3175

const DAQmx_AI_Filter_Order = 0x3176

const DAQmx_AI_FilterDelay = 0x2fed

const DAQmx_AI_FilterDelayUnits = 0x3071

const DAQmx_AI_RemoveFilterDelay = 0x2fbd

const DAQmx_AI_FilterDelayAdjustment = 0x3074

const DAQmx_AI_AnalogPathDelay = 0x31f7

const DAQmx_AI_AnalogPathDelayUnits = 0x31f8

const DAQmx_AI_RemoveAnalogPathDelay = 0x31f6

const DAQmx_AI_AveragingWinSize = 0x2fee

const DAQmx_AI_ResolutionUnits = 0x1764

const DAQmx_AI_Resolution = 0x1765

const DAQmx_AI_RawSampSize = 0x22da

const DAQmx_AI_RawSampJustification = 0x0050

const DAQmx_AI_ADCTimingMode = 0x29f9

const DAQmx_AI_ADCCustomTimingMode = 0x2f6b

const DAQmx_AI_Dither_Enable = 0x0068

const DAQmx_AI_ChanCal_HasValidCalInfo = 0x2297

const DAQmx_AI_ChanCal_EnableCal = 0x2298

const DAQmx_AI_ChanCal_ApplyCalIfExp = 0x2299

const DAQmx_AI_ChanCal_ScaleType = 0x229c

const DAQmx_AI_ChanCal_Table_PreScaledVals = 0x229d

const DAQmx_AI_ChanCal_Table_ScaledVals = 0x229e

const DAQmx_AI_ChanCal_Poly_ForwardCoeff = 0x229f

const DAQmx_AI_ChanCal_Poly_ReverseCoeff = 0x22a0

const DAQmx_AI_ChanCal_OperatorName = 0x22a3

const DAQmx_AI_ChanCal_Desc = 0x22a4

const DAQmx_AI_ChanCal_Verif_RefVals = 0x22a1

const DAQmx_AI_ChanCal_Verif_AcqVals = 0x22a2

const DAQmx_AI_Rng_High = 0x1815

const DAQmx_AI_Rng_Low = 0x1816

const DAQmx_AI_DCOffset = 0x2a89

const DAQmx_AI_Gain = 0x1818

const DAQmx_AI_SampAndHold_Enable = 0x181a

const DAQmx_AI_AutoZeroMode = 0x1760

const DAQmx_AI_ChopEnable = 0x3143

const DAQmx_AI_DataXferMaxRate = 0x3117

const DAQmx_AI_DataXferMech = 0x1821

const DAQmx_AI_DataXferReqCond = 0x188b

const DAQmx_AI_DataXferCustomThreshold = 0x230c

const DAQmx_AI_UsbXferReqSize = 0x2a8e

const DAQmx_AI_UsbXferReqCount = 0x3000

const DAQmx_AI_MemMapEnable = 0x188c

const DAQmx_AI_RawDataCompressionType = 0x22d8

const DAQmx_AI_LossyLSBRemoval_CompressedSampSize = 0x22d9

const DAQmx_AI_DevScalingCoeff = 0x1930

const DAQmx_AI_EnhancedAliasRejectionEnable = 0x2294

const DAQmx_AI_OpenChanDetectEnable = 0x30ff

const DAQmx_AI_InputLimitsFaultDetect_UpperLimit = 0x318c

const DAQmx_AI_InputLimitsFaultDetect_LowerLimit = 0x318d

const DAQmx_AI_InputLimitsFaultDetectEnable = 0x318e

const DAQmx_AI_PowerSupplyFaultDetectEnable = 0x3191

const DAQmx_AI_OvercurrentDetectEnable = 0x3194

const DAQmx_AO_Max = 0x1186

const DAQmx_AO_Min = 0x1187

const DAQmx_AO_CustomScaleName = 0x1188

const DAQmx_AO_OutputType = 0x1108

const DAQmx_AO_Voltage_Units = 0x1184

const DAQmx_AO_Voltage_CurrentLimit = 0x2a1d

const DAQmx_AO_Current_Units = 0x1109

const DAQmx_AO_FuncGen_Type = 0x2a18

const DAQmx_AO_FuncGen_Freq = 0x2a19

const DAQmx_AO_FuncGen_Amplitude = 0x2a1a

const DAQmx_AO_FuncGen_Offset = 0x2a1b

const DAQmx_AO_FuncGen_StartPhase = 0x31c4

const DAQmx_AO_FuncGen_Square_DutyCycle = 0x2a1c

const DAQmx_AO_FuncGen_ModulationType = 0x2a22

const DAQmx_AO_FuncGen_FMDeviation = 0x2a23

const DAQmx_AO_OutputImpedance = 0x1490

const DAQmx_AO_LoadImpedance = 0x0121

const DAQmx_AO_IdleOutputBehavior = 0x2240

const DAQmx_AO_TermCfg = 0x188e

const DAQmx_AO_Common_Mode_Offset = 0x31cc

const DAQmx_AO_ResolutionUnits = 0x182b

const DAQmx_AO_Resolution = 0x182c

const DAQmx_AO_DAC_Rng_High = 0x182e

const DAQmx_AO_DAC_Rng_Low = 0x182d

const DAQmx_AO_DAC_Ref_ConnToGnd = 0x0130

const DAQmx_AO_DAC_Ref_AllowConnToGnd = 0x1830

const DAQmx_AO_DAC_Ref_Src = 0x0132

const DAQmx_AO_DAC_Ref_ExtSrc = 0x2252

const DAQmx_AO_DAC_Ref_Val = 0x1832

const DAQmx_AO_DAC_Offset_Src = 0x2253

const DAQmx_AO_DAC_Offset_ExtSrc = 0x2254

const DAQmx_AO_DAC_Offset_Val = 0x2255

const DAQmx_AO_ReglitchEnable = 0x0133

const DAQmx_AO_FilterDelay = 0x3075

const DAQmx_AO_FilterDelayUnits = 0x3076

const DAQmx_AO_FilterDelayAdjustment = 0x3072

const DAQmx_AO_Gain = 0x0118

const DAQmx_AO_UseOnlyOnBrdMem = 0x183a

const DAQmx_AO_DataXferMech = 0x0134

const DAQmx_AO_DataXferReqCond = 0x183c

const DAQmx_AO_UsbXferReqSize = 0x2a8f

const DAQmx_AO_UsbXferReqCount = 0x3001

const DAQmx_AO_MemMapEnable = 0x188f

const DAQmx_AO_DevScalingCoeff = 0x1931

const DAQmx_AO_EnhancedImageRejectionEnable = 0x2241

const DAQmx_DI_InvertLines = 0x0793

const DAQmx_DI_NumLines = 0x2178

const DAQmx_DI_DigFltr_Enable = 0x21d6

const DAQmx_DI_DigFltr_MinPulseWidth = 0x21d7

const DAQmx_DI_DigFltr_EnableBusMode = 0x2efe

const DAQmx_DI_DigFltr_TimebaseSrc = 0x2ed4

const DAQmx_DI_DigFltr_TimebaseRate = 0x2ed5

const DAQmx_DI_DigSync_Enable = 0x2ed6

const DAQmx_DI_Tristate = 0x1890

const DAQmx_DI_LogicFamily = 0x296d

const DAQmx_DI_DataXferMech = 0x2263

const DAQmx_DI_DataXferReqCond = 0x2264

const DAQmx_DI_UsbXferReqSize = 0x2a90

const DAQmx_DI_UsbXferReqCount = 0x3002

const DAQmx_DI_MemMapEnable = 0x296a

const DAQmx_DI_AcquireOn = 0x2966

const DAQmx_DO_OutputDriveType = 0x1137

const DAQmx_DO_InvertLines = 0x1133

const DAQmx_DO_NumLines = 0x2179

const DAQmx_DO_Tristate = 0x18f3

const DAQmx_DO_LineStates_StartState = 0x2972

const DAQmx_DO_LineStates_PausedState = 0x2967

const DAQmx_DO_LineStates_DoneState = 0x2968

const DAQmx_DO_LogicFamily = 0x296e

const DAQmx_DO_Overcurrent_Limit = 0x2a85

const DAQmx_DO_Overcurrent_AutoReenable = 0x2a86

const DAQmx_DO_Overcurrent_ReenablePeriod = 0x2a87

const DAQmx_DO_UseOnlyOnBrdMem = 0x2265

const DAQmx_DO_DataXferMech = 0x2266

const DAQmx_DO_DataXferReqCond = 0x2267

const DAQmx_DO_UsbXferReqSize = 0x2a91

const DAQmx_DO_UsbXferReqCount = 0x3003

const DAQmx_DO_MemMapEnable = 0x296b

const DAQmx_DO_GenerateOn = 0x2969

const DAQmx_CI_Max = 0x189c

const DAQmx_CI_Min = 0x189d

const DAQmx_CI_CustomScaleName = 0x189e

const DAQmx_CI_MeasType = 0x18a0

const DAQmx_CI_Freq_Units = 0x18a1

const DAQmx_CI_Freq_Term = 0x18a2

const DAQmx_CI_Freq_TermCfg = 0x3097

const DAQmx_CI_Freq_LogicLvlBehavior = 0x3098

const DAQmx_CI_Freq_ThreshVoltage = 0x31ab

const DAQmx_CI_Freq_Hyst = 0x31ac

const DAQmx_CI_Freq_DigFltr_Enable = 0x21e7

const DAQmx_CI_Freq_DigFltr_MinPulseWidth = 0x21e8

const DAQmx_CI_Freq_DigFltr_TimebaseSrc = 0x21e9

const DAQmx_CI_Freq_DigFltr_TimebaseRate = 0x21ea

const DAQmx_CI_Freq_DigSync_Enable = 0x21eb

const DAQmx_CI_Freq_StartingEdge = 0x0799

const DAQmx_CI_Freq_MeasMeth = 0x0144

const DAQmx_CI_Freq_EnableAveraging = 0x2ed0

const DAQmx_CI_Freq_MeasTime = 0x0145

const DAQmx_CI_Freq_Div = 0x0147

const DAQmx_CI_Period_Units = 0x18a3

const DAQmx_CI_Period_Term = 0x18a4

const DAQmx_CI_Period_TermCfg = 0x3099

const DAQmx_CI_Period_LogicLvlBehavior = 0x309a

const DAQmx_CI_Period_ThreshVoltage = 0x31ad

const DAQmx_CI_Period_Hyst = 0x31ae

const DAQmx_CI_Period_DigFltr_Enable = 0x21ec

const DAQmx_CI_Period_DigFltr_MinPulseWidth = 0x21ed

const DAQmx_CI_Period_DigFltr_TimebaseSrc = 0x21ee

const DAQmx_CI_Period_DigFltr_TimebaseRate = 0x21ef

const DAQmx_CI_Period_DigSync_Enable = 0x21f0

const DAQmx_CI_Period_StartingEdge = 0x0852

const DAQmx_CI_Period_MeasMeth = 0x192c

const DAQmx_CI_Period_EnableAveraging = 0x2ed1

const DAQmx_CI_Period_MeasTime = 0x192d

const DAQmx_CI_Period_Div = 0x192e

const DAQmx_CI_CountEdges_Term = 0x18c7

const DAQmx_CI_CountEdges_TermCfg = 0x309b

const DAQmx_CI_CountEdges_LogicLvlBehavior = 0x309c

const DAQmx_CI_CountEdges_ThreshVoltage = 0x31af

const DAQmx_CI_CountEdges_Hyst = 0x31b0

const DAQmx_CI_CountEdges_DigFltr_Enable = 0x21f6

const DAQmx_CI_CountEdges_DigFltr_MinPulseWidth = 0x21f7

const DAQmx_CI_CountEdges_DigFltr_TimebaseSrc = 0x21f8

const DAQmx_CI_CountEdges_DigFltr_TimebaseRate = 0x21f9

const DAQmx_CI_CountEdges_DigSync_Enable = 0x21fa

const DAQmx_CI_CountEdges_Dir = 0x0696

const DAQmx_CI_CountEdges_DirTerm = 0x21e1

const DAQmx_CI_CountEdges_CountDir_TermCfg = 0x309d

const DAQmx_CI_CountEdges_CountDir_LogicLvlBehavior = 0x309e

const DAQmx_CI_CountEdges_CountDir_ThreshVoltage = 0x31b1

const DAQmx_CI_CountEdges_CountDir_Hyst = 0x31b2

const DAQmx_CI_CountEdges_CountDir_DigFltr_Enable = 0x21f1

const DAQmx_CI_CountEdges_CountDir_DigFltr_MinPulseWidth = 0x21f2

const DAQmx_CI_CountEdges_CountDir_DigFltr_TimebaseSrc = 0x21f3

const DAQmx_CI_CountEdges_CountDir_DigFltr_TimebaseRate = 0x21f4

const DAQmx_CI_CountEdges_CountDir_DigSync_Enable = 0x21f5

const DAQmx_CI_CountEdges_InitialCnt = 0x0698

const DAQmx_CI_CountEdges_ActiveEdge = 0x0697

const DAQmx_CI_CountEdges_CountReset_Enable = 0x2faf

const DAQmx_CI_CountEdges_CountReset_ResetCount = 0x2fb0

const DAQmx_CI_CountEdges_CountReset_Term = 0x2fb1

const DAQmx_CI_CountEdges_CountReset_TermCfg = 0x309f

const DAQmx_CI_CountEdges_CountReset_LogicLvlBehavior = 0x30a0

const DAQmx_CI_CountEdges_CountReset_ThreshVoltage = 0x31b3

const DAQmx_CI_CountEdges_CountReset_Hyst = 0x31b4

const DAQmx_CI_CountEdges_CountReset_DigFltr_Enable = 0x2fb3

const DAQmx_CI_CountEdges_CountReset_DigFltr_MinPulseWidth = 0x2fb4

const DAQmx_CI_CountEdges_CountReset_DigFltr_TimebaseSrc = 0x2fb5

const DAQmx_CI_CountEdges_CountReset_DigFltr_TimebaseRate = 0x2fb6

const DAQmx_CI_CountEdges_CountReset_DigSync_Enable = 0x2fb7

const DAQmx_CI_CountEdges_CountReset_ActiveEdge = 0x2fb2

const DAQmx_CI_CountEdges_Gate_Enable = 0x30ed

const DAQmx_CI_CountEdges_Gate_Term = 0x30ee

const DAQmx_CI_CountEdges_Gate_TermCfg = 0x30ef

const DAQmx_CI_CountEdges_Gate_LogicLvlBehavior = 0x30f0

const DAQmx_CI_CountEdges_Gate_ThreshVoltage = 0x31b5

const DAQmx_CI_CountEdges_Gate_Hyst = 0x31b6

const DAQmx_CI_CountEdges_Gate_DigFltrEnable = 0x30f1

const DAQmx_CI_CountEdges_Gate_DigFltrMinPulseWidth = 0x30f2

const DAQmx_CI_CountEdges_Gate_DigFltrTimebaseSrc = 0x30f3

const DAQmx_CI_CountEdges_Gate_DigFltrTimebaseRate = 0x30f4

const DAQmx_CI_CountEdges_GateWhen = 0x30f5

const DAQmx_CI_DutyCycle_Term = 0x308d

const DAQmx_CI_DutyCycle_TermCfg = 0x30a1

const DAQmx_CI_DutyCycle_LogicLvlBehavior = 0x30a2

const DAQmx_CI_DutyCycle_DigFltr_Enable = 0x308e

const DAQmx_CI_DutyCycle_DigFltr_MinPulseWidth = 0x308f

const DAQmx_CI_DutyCycle_DigFltr_TimebaseSrc = 0x3090

const DAQmx_CI_DutyCycle_DigFltr_TimebaseRate = 0x3091

const DAQmx_CI_DutyCycle_StartingEdge = 0x3092

const DAQmx_CI_AngEncoder_Units = 0x18a6

const DAQmx_CI_AngEncoder_PulsesPerRev = 0x0875

const DAQmx_CI_AngEncoder_InitialAngle = 0x0881

const DAQmx_CI_LinEncoder_Units = 0x18a9

const DAQmx_CI_LinEncoder_DistPerPulse = 0x0911

const DAQmx_CI_LinEncoder_InitialPos = 0x0915

const DAQmx_CI_Encoder_DecodingType = 0x21e6

const DAQmx_CI_Encoder_AInputTerm = 0x219d

const DAQmx_CI_Encoder_AInputTermCfg = 0x30a3

const DAQmx_CI_Encoder_AInputLogicLvlBehavior = 0x30a4

const DAQmx_CI_Encoder_AInput_DigFltr_Enable = 0x21fb

const DAQmx_CI_Encoder_AInput_DigFltr_MinPulseWidth = 0x21fc

const DAQmx_CI_Encoder_AInput_DigFltr_TimebaseSrc = 0x21fd

const DAQmx_CI_Encoder_AInput_DigFltr_TimebaseRate = 0x21fe

const DAQmx_CI_Encoder_AInput_DigSync_Enable = 0x21ff

const DAQmx_CI_Encoder_BInputTerm = 0x219e

const DAQmx_CI_Encoder_BInputTermCfg = 0x30a5

const DAQmx_CI_Encoder_BInputLogicLvlBehavior = 0x30a6

const DAQmx_CI_Encoder_BInput_DigFltr_Enable = 0x2200

const DAQmx_CI_Encoder_BInput_DigFltr_MinPulseWidth = 0x2201

const DAQmx_CI_Encoder_BInput_DigFltr_TimebaseSrc = 0x2202

const DAQmx_CI_Encoder_BInput_DigFltr_TimebaseRate = 0x2203

const DAQmx_CI_Encoder_BInput_DigSync_Enable = 0x2204

const DAQmx_CI_Encoder_ZInputTerm = 0x219f

const DAQmx_CI_Encoder_ZInputTermCfg = 0x30a7

const DAQmx_CI_Encoder_ZInputLogicLvlBehavior = 0x30a8

const DAQmx_CI_Encoder_ZInput_DigFltr_Enable = 0x2205

const DAQmx_CI_Encoder_ZInput_DigFltr_MinPulseWidth = 0x2206

const DAQmx_CI_Encoder_ZInput_DigFltr_TimebaseSrc = 0x2207

const DAQmx_CI_Encoder_ZInput_DigFltr_TimebaseRate = 0x2208

const DAQmx_CI_Encoder_ZInput_DigSync_Enable = 0x2209

const DAQmx_CI_Encoder_ZIndexEnable = 0x0890

const DAQmx_CI_Encoder_ZIndexVal = 0x0888

const DAQmx_CI_Encoder_ZIndexPhase = 0x0889

const DAQmx_CI_PulseWidth_Units = 0x0823

const DAQmx_CI_PulseWidth_Term = 0x18aa

const DAQmx_CI_PulseWidth_TermCfg = 0x30a9

const DAQmx_CI_PulseWidth_LogicLvlBehavior = 0x30aa

const DAQmx_CI_PulseWidth_DigFltr_Enable = 0x220a

const DAQmx_CI_PulseWidth_DigFltr_MinPulseWidth = 0x220b

const DAQmx_CI_PulseWidth_DigFltr_TimebaseSrc = 0x220c

const DAQmx_CI_PulseWidth_DigFltr_TimebaseRate = 0x220d

const DAQmx_CI_PulseWidth_DigSync_Enable = 0x220e

const DAQmx_CI_PulseWidth_StartingEdge = 0x0825

const DAQmx_CI_Timestamp_Units = 0x22b3

const DAQmx_CI_Timestamp_InitialSeconds = 0x22b4

const DAQmx_CI_GPS_SyncMethod = 0x1092

const DAQmx_CI_GPS_SyncSrc = 0x1093

const DAQmx_CI_Velocity_AngEncoder_Units = 0x30d8

const DAQmx_CI_Velocity_AngEncoder_PulsesPerRev = 0x30d9

const DAQmx_CI_Velocity_LinEncoder_Units = 0x30da

const DAQmx_CI_Velocity_LinEncoder_DistPerPulse = 0x30db

const DAQmx_CI_Velocity_Encoder_DecodingType = 0x30dc

const DAQmx_CI_Velocity_Encoder_AInputTerm = 0x30dd

const DAQmx_CI_Velocity_Encoder_AInputTermCfg = 0x30de

const DAQmx_CI_Velocity_Encoder_AInputLogicLvlBehavior = 0x30df

const DAQmx_CI_Velocity_Encoder_AInputDigFltr_Enable = 0x30e0

const DAQmx_CI_Velocity_Encoder_AInputDigFltr_MinPulseWidth = 0x30e1

const DAQmx_CI_Velocity_Encoder_AInputDigFltr_TimebaseSrc = 0x30e2

const DAQmx_CI_Velocity_Encoder_AInputDigFltr_TimebaseRate = 0x30e3

const DAQmx_CI_Velocity_Encoder_BInputTerm = 0x30e4

const DAQmx_CI_Velocity_Encoder_BInputTermCfg = 0x30e5

const DAQmx_CI_Velocity_Encoder_BInputLogicLvlBehavior = 0x30e6

const DAQmx_CI_Velocity_Encoder_BInputDigFltr_Enable = 0x30e7

const DAQmx_CI_Velocity_Encoder_BInputDigFltr_MinPulseWidth = 0x30e8

const DAQmx_CI_Velocity_Encoder_BInputDigFltr_TimebaseSrc = 0x30e9

const DAQmx_CI_Velocity_Encoder_BInputDigFltr_TimebaseRate = 0x30ea

const DAQmx_CI_Velocity_MeasTime = 0x30eb

const DAQmx_CI_Velocity_Div = 0x30ec

const DAQmx_CI_TwoEdgeSep_Units = 0x18ac

const DAQmx_CI_TwoEdgeSep_FirstTerm = 0x18ad

const DAQmx_CI_TwoEdgeSep_FirstTermCfg = 0x30ab

const DAQmx_CI_TwoEdgeSep_FirstLogicLvlBehavior = 0x30ac

const DAQmx_CI_TwoEdgeSep_First_DigFltr_Enable = 0x220f

const DAQmx_CI_TwoEdgeSep_First_DigFltr_MinPulseWidth = 0x2210

const DAQmx_CI_TwoEdgeSep_First_DigFltr_TimebaseSrc = 0x2211

const DAQmx_CI_TwoEdgeSep_First_DigFltr_TimebaseRate = 0x2212

const DAQmx_CI_TwoEdgeSep_First_DigSync_Enable = 0x2213

const DAQmx_CI_TwoEdgeSep_FirstEdge = 0x0833

const DAQmx_CI_TwoEdgeSep_SecondTerm = 0x18ae

const DAQmx_CI_TwoEdgeSep_SecondTermCfg = 0x30ad

const DAQmx_CI_TwoEdgeSep_SecondLogicLvlBehavior = 0x30ae

const DAQmx_CI_TwoEdgeSep_Second_DigFltr_Enable = 0x2214

const DAQmx_CI_TwoEdgeSep_Second_DigFltr_MinPulseWidth = 0x2215

const DAQmx_CI_TwoEdgeSep_Second_DigFltr_TimebaseSrc = 0x2216

const DAQmx_CI_TwoEdgeSep_Second_DigFltr_TimebaseRate = 0x2217

const DAQmx_CI_TwoEdgeSep_Second_DigSync_Enable = 0x2218

const DAQmx_CI_TwoEdgeSep_SecondEdge = 0x0834

const DAQmx_CI_SemiPeriod_Units = 0x18af

const DAQmx_CI_SemiPeriod_Term = 0x18b0

const DAQmx_CI_SemiPeriod_TermCfg = 0x30af

const DAQmx_CI_SemiPeriod_LogicLvlBehavior = 0x30b0

const DAQmx_CI_SemiPeriod_DigFltr_Enable = 0x2219

const DAQmx_CI_SemiPeriod_DigFltr_MinPulseWidth = 0x221a

const DAQmx_CI_SemiPeriod_DigFltr_TimebaseSrc = 0x221b

const DAQmx_CI_SemiPeriod_DigFltr_TimebaseRate = 0x221c

const DAQmx_CI_SemiPeriod_DigSync_Enable = 0x221d

const DAQmx_CI_SemiPeriod_StartingEdge = 0x22fe

const DAQmx_CI_Pulse_Freq_Units = 0x2f0b

const DAQmx_CI_Pulse_Freq_Term = 0x2f04

const DAQmx_CI_Pulse_Freq_TermCfg = 0x30b1

const DAQmx_CI_Pulse_Freq_LogicLvlBehavior = 0x30b2

const DAQmx_CI_Pulse_Freq_DigFltr_Enable = 0x2f06

const DAQmx_CI_Pulse_Freq_DigFltr_MinPulseWidth = 0x2f07

const DAQmx_CI_Pulse_Freq_DigFltr_TimebaseSrc = 0x2f08

const DAQmx_CI_Pulse_Freq_DigFltr_TimebaseRate = 0x2f09

const DAQmx_CI_Pulse_Freq_DigSync_Enable = 0x2f0a

const DAQmx_CI_Pulse_Freq_Start_Edge = 0x2f05

const DAQmx_CI_Pulse_Time_Units = 0x2f13

const DAQmx_CI_Pulse_Time_Term = 0x2f0c

const DAQmx_CI_Pulse_Time_TermCfg = 0x30b3

const DAQmx_CI_Pulse_Time_LogicLvlBehavior = 0x30b4

const DAQmx_CI_Pulse_Time_DigFltr_Enable = 0x2f0e

const DAQmx_CI_Pulse_Time_DigFltr_MinPulseWidth = 0x2f0f

const DAQmx_CI_Pulse_Time_DigFltr_TimebaseSrc = 0x2f10

const DAQmx_CI_Pulse_Time_DigFltr_TimebaseRate = 0x2f11

const DAQmx_CI_Pulse_Time_DigSync_Enable = 0x2f12

const DAQmx_CI_Pulse_Time_StartEdge = 0x2f0d

const DAQmx_CI_Pulse_Ticks_Term = 0x2f14

const DAQmx_CI_Pulse_Ticks_TermCfg = 0x30b5

const DAQmx_CI_Pulse_Ticks_LogicLvlBehavior = 0x30b6

const DAQmx_CI_Pulse_Ticks_DigFltr_Enable = 0x2f16

const DAQmx_CI_Pulse_Ticks_DigFltr_MinPulseWidth = 0x2f17

const DAQmx_CI_Pulse_Ticks_DigFltr_TimebaseSrc = 0x2f18

const DAQmx_CI_Pulse_Ticks_DigFltr_TimebaseRate = 0x2f19

const DAQmx_CI_Pulse_Ticks_DigSync_Enable = 0x2f1a

const DAQmx_CI_Pulse_Ticks_StartEdge = 0x2f15

const DAQmx_CI_CtrTimebaseSrc = 0x0143

const DAQmx_CI_CtrTimebaseRate = 0x18b2

const DAQmx_CI_CtrTimebaseActiveEdge = 0x0142

const DAQmx_CI_CtrTimebase_DigFltr_Enable = 0x2271

const DAQmx_CI_CtrTimebase_DigFltr_MinPulseWidth = 0x2272

const DAQmx_CI_CtrTimebase_DigFltr_TimebaseSrc = 0x2273

const DAQmx_CI_CtrTimebase_DigFltr_TimebaseRate = 0x2274

const DAQmx_CI_CtrTimebase_DigSync_Enable = 0x2275

const DAQmx_CI_ThreshVoltage = 0x30b7

const DAQmx_CI_Filter_Enable = 0x31b7

const DAQmx_CI_Filter_Freq = 0x31b8

const DAQmx_CI_Filter_Response = 0x31b9

const DAQmx_CI_Filter_Order = 0x31ba

const DAQmx_CI_FilterDelay = 0x31bb

const DAQmx_CI_FilterDelayUnits = 0x31bc

const DAQmx_CI_Count = 0x0148

const DAQmx_CI_OutputState = 0x0149

const DAQmx_CI_TCReached = 0x0150

const DAQmx_CI_CtrTimebaseMasterTimebaseDiv = 0x18b3

const DAQmx_CI_SampClkOverrunBehavior = 0x3093

const DAQmx_CI_SampClkOverrunSentinelVal = 0x3094

const DAQmx_CI_DataXferMech = 0x0200

const DAQmx_CI_DataXferReqCond = 0x2efb

const DAQmx_CI_UsbXferReqSize = 0x2a92

const DAQmx_CI_UsbXferReqCount = 0x3004

const DAQmx_CI_MemMapEnable = 0x2ed2

const DAQmx_CI_NumPossiblyInvalidSamps = 0x193c

const DAQmx_CI_DupCountPrevent = 0x21ac

const DAQmx_CI_Prescaler = 0x2239

const DAQmx_CI_MaxMeasPeriod = 0x3095

const DAQmx_CO_OutputType = 0x18b5

const DAQmx_CO_Pulse_IdleState = 0x1170

const DAQmx_CO_Pulse_Term = 0x18e1

const DAQmx_CO_Pulse_Time_Units = 0x18d6

const DAQmx_CO_Pulse_HighTime = 0x18ba

const DAQmx_CO_Pulse_LowTime = 0x18bb

const DAQmx_CO_Pulse_Time_InitialDelay = 0x18bc

const DAQmx_CO_Pulse_DutyCyc = 0x1176

const DAQmx_CO_Pulse_Freq_Units = 0x18d5

const DAQmx_CO_Pulse_Freq = 0x1178

const DAQmx_CO_Pulse_Freq_InitialDelay = 0x0299

const DAQmx_CO_Pulse_HighTicks = 0x1169

const DAQmx_CO_Pulse_LowTicks = 0x1171

const DAQmx_CO_Pulse_Ticks_InitialDelay = 0x0298

const DAQmx_CO_CtrTimebaseSrc = 0x0339

const DAQmx_CO_CtrTimebaseRate = 0x18c2

const DAQmx_CO_CtrTimebaseActiveEdge = 0x0341

const DAQmx_CO_CtrTimebase_DigFltr_Enable = 0x2276

const DAQmx_CO_CtrTimebase_DigFltr_MinPulseWidth = 0x2277

const DAQmx_CO_CtrTimebase_DigFltr_TimebaseSrc = 0x2278

const DAQmx_CO_CtrTimebase_DigFltr_TimebaseRate = 0x2279

const DAQmx_CO_CtrTimebase_DigSync_Enable = 0x227a

const DAQmx_CO_Count = 0x0293

const DAQmx_CO_OutputState = 0x0294

const DAQmx_CO_AutoIncrCnt = 0x0295

const DAQmx_CO_CtrTimebaseMasterTimebaseDiv = 0x18c3

const DAQmx_CO_PulseDone = 0x190e

const DAQmx_CO_EnableInitialDelayOnRetrigger = 0x2ec9

const DAQmx_CO_ConstrainedGenMode = 0x29f2

const DAQmx_CO_UseOnlyOnBrdMem = 0x2ecb

const DAQmx_CO_DataXferMech = 0x2ecc

const DAQmx_CO_DataXferReqCond = 0x2ecd

const DAQmx_CO_UsbXferReqSize = 0x2a93

const DAQmx_CO_UsbXferReqCount = 0x3005

const DAQmx_CO_MemMapEnable = 0x2ed3

const DAQmx_CO_Prescaler = 0x226d

const DAQmx_CO_RdyForNewVal = 0x22ff

const DAQmx_Pwr_Voltage_Setpoint = 0x31d4

const DAQmx_Pwr_Voltage_DevScalingCoeff = 0x31d9

const DAQmx_Pwr_Current_Setpoint = 0x31d5

const DAQmx_Pwr_Current_DevScalingCoeff = 0x31da

const DAQmx_Pwr_OutputEnable = 0x31d6

const DAQmx_Pwr_OutputState = 0x31d7

const DAQmx_Pwr_IdleOutputBehavior = 0x31d8

const DAQmx_Pwr_RemoteSense = 0x31db

const DAQmx_ChanType = 0x187f

const DAQmx_PhysicalChanName = 0x18f5

const DAQmx_ChanDescr = 0x1926

const DAQmx_ChanIsGlobal = 0x2304

const DAQmx_Chan_SyncUnlockBehavior = 0x313c

const DAQmx_Dev_IsSimulated = 0x22ca

const DAQmx_Dev_ProductCategory = 0x29a9

const DAQmx_Dev_ProductType = 0x0631

const DAQmx_Dev_ProductNum = 0x231d

const DAQmx_Dev_SerialNum = 0x0632

const DAQmx_Dev_Accessory_ProductTypes = 0x2f6d

const DAQmx_Dev_Accessory_ProductNums = 0x2f6e

const DAQmx_Dev_Accessory_SerialNums = 0x2f6f

const DAQmx_Carrier_SerialNum = 0x2a8a

const DAQmx_FieldDAQ_DevName = 0x3171

const DAQmx_FieldDAQ_BankDevNames = 0x3178

const DAQmx_Dev_IDPin_PinNames = 0x31f1

const DAQmx_Dev_IDPin_PinStatuses = 0x31f2

const DAQmx_Dev_IDPin_MemFamilyCodes = 0x31f3

const DAQmx_Dev_IDPin_MemSerialNums = 0x31f4

const DAQmx_Dev_IDPin_MemSizes = 0x31f5

const DAQmx_Dev_Chassis_ModuleDevNames = 0x29b6

const DAQmx_Dev_AnlgTrigSupported = 0x2984

const DAQmx_Dev_DigTrigSupported = 0x2985

const DAQmx_Dev_TimeTrigSupported = 0x301f

const DAQmx_Dev_AI_PhysicalChans = 0x231e

const DAQmx_Dev_AI_SupportedMeasTypes = 0x2fd2

const DAQmx_Dev_AI_MaxSingleChanRate = 0x298c

const DAQmx_Dev_AI_MaxMultiChanRate = 0x298d

const DAQmx_Dev_AI_MinRate = 0x298e

const DAQmx_Dev_AI_SimultaneousSamplingSupported = 0x298f

const DAQmx_Dev_AI_NumSampTimingEngines = 0x3163

const DAQmx_Dev_AI_SampModes = 0x2fdc

const DAQmx_Dev_AI_NumSyncPulseSrcs = 0x3164

const DAQmx_Dev_AI_TrigUsage = 0x2986

const DAQmx_Dev_AI_VoltageRngs = 0x2990

const DAQmx_Dev_AI_VoltageIntExcitDiscreteVals = 0x29c9

const DAQmx_Dev_AI_VoltageIntExcitRangeVals = 0x29ca

const DAQmx_Dev_AI_ChargeRngs = 0x3111

const DAQmx_Dev_AI_CurrentRngs = 0x2991

const DAQmx_Dev_AI_CurrentIntExcitDiscreteVals = 0x29cb

const DAQmx_Dev_AI_BridgeRngs = 0x2fd0

const DAQmx_Dev_AI_ResistanceRngs = 0x2a15

const DAQmx_Dev_AI_FreqRngs = 0x2992

const DAQmx_Dev_AI_Gains = 0x2993

const DAQmx_Dev_AI_Couplings = 0x2994

const DAQmx_Dev_AI_LowpassCutoffFreqDiscreteVals = 0x2995

const DAQmx_Dev_AI_LowpassCutoffFreqRangeVals = 0x29cf

const DAQmx_AI_DigFltr_Types = 0x3107

const DAQmx_Dev_AI_DigFltr_LowpassCutoffFreqDiscreteVals = 0x30c8

const DAQmx_Dev_AI_DigFltr_LowpassCutoffFreqRangeVals = 0x30c9

const DAQmx_Dev_AO_PhysicalChans = 0x231f

const DAQmx_Dev_AO_SupportedOutputTypes = 0x2fd3

const DAQmx_Dev_AO_MaxRate = 0x2997

const DAQmx_Dev_AO_MinRate = 0x2998

const DAQmx_Dev_AO_SampClkSupported = 0x2996

const DAQmx_Dev_AO_NumSampTimingEngines = 0x3165

const DAQmx_Dev_AO_SampModes = 0x2fdd

const DAQmx_Dev_AO_NumSyncPulseSrcs = 0x3166

const DAQmx_Dev_AO_TrigUsage = 0x2987

const DAQmx_Dev_AO_VoltageRngs = 0x299b

const DAQmx_Dev_AO_CurrentRngs = 0x299c

const DAQmx_Dev_AO_Gains = 0x299d

const DAQmx_Dev_DI_Lines = 0x2320

const DAQmx_Dev_DI_Ports = 0x2321

const DAQmx_Dev_DI_MaxRate = 0x2999

const DAQmx_Dev_DI_NumSampTimingEngines = 0x3167

const DAQmx_Dev_DI_TrigUsage = 0x2988

const DAQmx_Dev_DO_Lines = 0x2322

const DAQmx_Dev_DO_Ports = 0x2323

const DAQmx_Dev_DO_MaxRate = 0x299a

const DAQmx_Dev_DO_NumSampTimingEngines = 0x3168

const DAQmx_Dev_DO_TrigUsage = 0x2989

const DAQmx_Dev_CI_PhysicalChans = 0x2324

const DAQmx_Dev_CI_SupportedMeasTypes = 0x2fd4

const DAQmx_Dev_CI_TrigUsage = 0x298a

const DAQmx_Dev_CI_SampClkSupported = 0x299e

const DAQmx_Dev_CI_SampModes = 0x2fde

const DAQmx_Dev_CI_MaxSize = 0x299f

const DAQmx_Dev_CI_MaxTimebase = 0x29a0

const DAQmx_Dev_CO_PhysicalChans = 0x2325

const DAQmx_Dev_CO_SupportedOutputTypes = 0x2fd5

const DAQmx_Dev_CO_SampClkSupported = 0x2f5b

const DAQmx_Dev_CO_SampModes = 0x2fdf

const DAQmx_Dev_CO_TrigUsage = 0x298b

const DAQmx_Dev_CO_MaxSize = 0x29a1

const DAQmx_Dev_CO_MaxTimebase = 0x29a2

const DAQmx_Dev_TEDS_HWTEDSSupported = 0x2fd6

const DAQmx_Dev_NumDMAChans = 0x233c

const DAQmx_Dev_BusType = 0x2326

const DAQmx_Dev_PCI_BusNum = 0x2327

const DAQmx_Dev_PCI_DevNum = 0x2328

const DAQmx_Dev_PXI_ChassisNum = 0x2329

const DAQmx_Dev_PXI_SlotNum = 0x232a

const DAQmx_Dev_CompactDAQ_ChassisDevName = 0x29b7

const DAQmx_Dev_CompactDAQ_SlotNum = 0x29b8

const DAQmx_Dev_CompactRIO_ChassisDevName = 0x3161

const DAQmx_Dev_CompactRIO_SlotNum = 0x3162

const DAQmx_Dev_TCPIP_Hostname = 0x2a8b

const DAQmx_Dev_TCPIP_EthernetIP = 0x2a8c

const DAQmx_Dev_TCPIP_WirelessIP = 0x2a8d

const DAQmx_Dev_Terminals = 0x2a40

const DAQmx_Dev_NumTimeTrigs = 0x3141

const DAQmx_Dev_NumTimestampEngines = 0x3142

const DAQmx_Exported_AIConvClk_OutputTerm = 0x1687

const DAQmx_Exported_AIConvClk_Pulse_Polarity = 0x1688

const DAQmx_Exported_10MHzRefClk_OutputTerm = 0x226e

const DAQmx_Exported_20MHzTimebase_OutputTerm = 0x1657

const DAQmx_Exported_SampClk_OutputBehavior = 0x186b

const DAQmx_Exported_SampClk_OutputTerm = 0x1663

const DAQmx_Exported_SampClk_DelayOffset = 0x21c4

const DAQmx_Exported_SampClk_Pulse_Polarity = 0x1664

const DAQmx_Exported_SampClkTimebase_OutputTerm = 0x18f9

const DAQmx_Exported_DividedSampClkTimebase_OutputTerm = 0x21a1

const DAQmx_Exported_AdvTrig_OutputTerm = 0x1645

const DAQmx_Exported_AdvTrig_Pulse_Polarity = 0x1646

const DAQmx_Exported_AdvTrig_Pulse_WidthUnits = 0x1647

const DAQmx_Exported_AdvTrig_Pulse_Width = 0x1648

const DAQmx_Exported_PauseTrig_OutputTerm = 0x1615

const DAQmx_Exported_PauseTrig_Lvl_ActiveLvl = 0x1616

const DAQmx_Exported_RefTrig_OutputTerm = 0x0590

const DAQmx_Exported_RefTrig_Pulse_Polarity = 0x0591

const DAQmx_Exported_StartTrig_OutputTerm = 0x0584

const DAQmx_Exported_StartTrig_Pulse_Polarity = 0x0585

const DAQmx_Exported_AdvCmpltEvent_OutputTerm = 0x1651

const DAQmx_Exported_AdvCmpltEvent_Delay = 0x1757

const DAQmx_Exported_AdvCmpltEvent_Pulse_Polarity = 0x1652

const DAQmx_Exported_AdvCmpltEvent_Pulse_Width = 0x1654

const DAQmx_Exported_AIHoldCmpltEvent_OutputTerm = 0x18ed

const DAQmx_Exported_AIHoldCmpltEvent_PulsePolarity = 0x18ee

const DAQmx_Exported_ChangeDetectEvent_OutputTerm = 0x2197

const DAQmx_Exported_ChangeDetectEvent_Pulse_Polarity = 0x2303

const DAQmx_Exported_CtrOutEvent_OutputTerm = 0x1717

const DAQmx_Exported_CtrOutEvent_OutputBehavior = 0x174f

const DAQmx_Exported_CtrOutEvent_Pulse_Polarity = 0x1718

const DAQmx_Exported_CtrOutEvent_Toggle_IdleState = 0x186a

const DAQmx_Exported_HshkEvent_OutputTerm = 0x22ba

const DAQmx_Exported_HshkEvent_OutputBehavior = 0x22bb

const DAQmx_Exported_HshkEvent_Delay = 0x22bc

const DAQmx_Exported_HshkEvent_Interlocked_AssertedLvl = 0x22bd

const DAQmx_Exported_HshkEvent_Interlocked_AssertOnStart = 0x22be

const DAQmx_Exported_HshkEvent_Interlocked_DeassertDelay = 0x22bf

const DAQmx_Exported_HshkEvent_Pulse_Polarity = 0x22c0

const DAQmx_Exported_HshkEvent_Pulse_Width = 0x22c1

const DAQmx_Exported_RdyForXferEvent_OutputTerm = 0x22b5

const DAQmx_Exported_RdyForXferEvent_Lvl_ActiveLvl = 0x22b6

const DAQmx_Exported_RdyForXferEvent_DeassertCond = 0x2963

const DAQmx_Exported_RdyForXferEvent_DeassertCondCustomThreshold = 0x2964

const DAQmx_Exported_DataActiveEvent_OutputTerm = 0x1633

const DAQmx_Exported_DataActiveEvent_Lvl_ActiveLvl = 0x1634

const DAQmx_Exported_RdyForStartEvent_OutputTerm = 0x1609

const DAQmx_Exported_RdyForStartEvent_Lvl_ActiveLvl = 0x1751

const DAQmx_Exported_SyncPulseEvent_OutputTerm = 0x223c

const DAQmx_Exported_WatchdogExpiredEvent_OutputTerm = 0x21aa

const DAQmx_PersistedChan_Author = 0x22d0

const DAQmx_PersistedChan_AllowInteractiveEditing = 0x22d1

const DAQmx_PersistedChan_AllowInteractiveDeletion = 0x22d2

const DAQmx_PersistedScale_Author = 0x22d4

const DAQmx_PersistedScale_AllowInteractiveEditing = 0x22d5

const DAQmx_PersistedScale_AllowInteractiveDeletion = 0x22d6

const DAQmx_PersistedTask_Author = 0x22cc

const DAQmx_PersistedTask_AllowInteractiveEditing = 0x22cd

const DAQmx_PersistedTask_AllowInteractiveDeletion = 0x22ce

const DAQmx_PhysicalChan_AI_SupportedMeasTypes = 0x2fd7

const DAQmx_PhysicalChan_AI_TermCfgs = 0x2342

const DAQmx_PhysicalChan_AI_InputSrcs = 0x2fd8

const DAQmx_PhysicalChan_AI_SensorPower_Types = 0x3179

const DAQmx_PhysicalChan_AI_SensorPower_VoltageRangeVals = 0x317a

const DAQmx_PhysicalChan_AI_PowerControl_Voltage = 0x316c

const DAQmx_PhysicalChan_AI_PowerControl_Enable = 0x316d

const DAQmx_PhysicalChan_AI_PowerControl_Type = 0x316e

const DAQmx_PhysicalChan_AI_SensorPower_OpenChan = 0x317c

const DAQmx_PhysicalChan_AI_SensorPower_Overcurrent = 0x317d

const DAQmx_PhysicalChan_AO_SupportedOutputTypes = 0x2fd9

const DAQmx_PhysicalChan_AO_SupportedPowerUpOutputTypes = 0x304e

const DAQmx_PhysicalChan_AO_TermCfgs = 0x29a3

const DAQmx_PhysicalChan_AO_ManualControlEnable = 0x2a1e

const DAQmx_PhysicalChan_AO_ManualControl_ShortDetected = 0x2ec3

const DAQmx_PhysicalChan_AO_ManualControlAmplitude = 0x2a1f

const DAQmx_PhysicalChan_AO_ManualControlFreq = 0x2a20

const DAQmx_AO_PowerAmp_ChannelEnable = 0x3062

const DAQmx_AO_PowerAmp_ScalingCoeff = 0x3063

const DAQmx_AO_PowerAmp_Overcurrent = 0x3064

const DAQmx_AO_PowerAmp_Gain = 0x3065

const DAQmx_AO_PowerAmp_Offset = 0x3066

const DAQmx_PhysicalChan_DI_PortWidth = 0x29a4

const DAQmx_PhysicalChan_DI_SampClkSupported = 0x29a5

const DAQmx_PhysicalChan_DI_SampModes = 0x2fe0

const DAQmx_PhysicalChan_DI_ChangeDetectSupported = 0x29a6

const DAQmx_PhysicalChan_DO_PortWidth = 0x29a7

const DAQmx_PhysicalChan_DO_SampClkSupported = 0x29a8

const DAQmx_PhysicalChan_DO_SampModes = 0x2fe1

const DAQmx_PhysicalChan_CI_SupportedMeasTypes = 0x2fda

const DAQmx_PhysicalChan_CO_SupportedOutputTypes = 0x2fdb

const DAQmx_PhysicalChan_Dig_PortLogicFamily = 0x31eb

const DAQmx_PhysicalChan_TEDS_MfgID = 0x21da

const DAQmx_PhysicalChan_TEDS_ModelNum = 0x21db

const DAQmx_PhysicalChan_TEDS_SerialNum = 0x21dc

const DAQmx_PhysicalChan_TEDS_VersionNum = 0x21dd

const DAQmx_PhysicalChan_TEDS_VersionLetter = 0x21de

const DAQmx_PhysicalChan_TEDS_BitStream = 0x21df

const DAQmx_PhysicalChan_TEDS_TemplateIDs = 0x228f

const DAQmx_Read_RelativeTo = 0x190a

const DAQmx_Read_Offset = 0x190b

const DAQmx_Read_ChannelsToRead = 0x1823

const DAQmx_Read_ReadAllAvailSamp = 0x1215

const DAQmx_Read_AutoStart = 0x1826

const DAQmx_Read_OverWrite = 0x1211

const DAQmx_Logging_FilePath = 0x2ec4

const DAQmx_Logging_Mode = 0x2ec5

const DAQmx_Logging_TDMS_GroupName = 0x2ec6

const DAQmx_Logging_TDMS_Operation = 0x2ec7

const DAQmx_Logging_Pause = 0x2fe3

const DAQmx_Logging_SampsPerFile = 0x2fe4

const DAQmx_Logging_FileWriteSize = 0x2fc3

const DAQmx_Logging_FilePreallocationSize = 0x2fc6

const DAQmx_Read_CurrReadPos = 0x1221

const DAQmx_Read_AvailSampPerChan = 0x1223

const DAQmx_Read_TotalSampPerChanAcquired = 0x192a

const DAQmx_Read_CommonModeRangeErrorChansExist = 0x2a98

const DAQmx_Read_CommonModeRangeErrorChans = 0x2a99

const DAQmx_Read_ExcitFaultChansExist = 0x3088

const DAQmx_Read_ExcitFaultChans = 0x3089

const DAQmx_Read_OvercurrentChansExist = 0x29e6

const DAQmx_Read_OvercurrentChans = 0x29e7

const DAQmx_Read_OvertemperatureChansExist = 0x3081

const DAQmx_Read_OvertemperatureChans = 0x3082

const DAQmx_Read_OpenChansExist = 0x3100

const DAQmx_Read_OpenChans = 0x3101

const DAQmx_Read_OpenChansDetails = 0x3102

const DAQmx_Read_OpenCurrentLoopChansExist = 0x2a09

const DAQmx_Read_OpenCurrentLoopChans = 0x2a0a

const DAQmx_Read_OpenThrmcplChansExist = 0x2a96

const DAQmx_Read_OpenThrmcplChans = 0x2a97

const DAQmx_Read_OverloadedChansExist = 0x2174

const DAQmx_Read_OverloadedChans = 0x2175

const DAQmx_Read_InputLimitsFaultChansExist = 0x318f

const DAQmx_Read_InputLimitsFaultChans = 0x3190

const DAQmx_Read_PLL_UnlockedChansExist = 0x3118

const DAQmx_Read_PLL_UnlockedChans = 0x3119

const DAQmx_Read_PowerSupplyFaultChansExist = 0x3192

const DAQmx_Read_PowerSupplyFaultChans = 0x3193

const DAQmx_Read_Sync_UnlockedChansExist = 0x313d

const DAQmx_Read_Sync_UnlockedChans = 0x313e

const DAQmx_Read_AccessoryInsertionOrRemovalDetected = 0x2f70

const DAQmx_Read_DevsWithInsertedOrRemovedAccessories = 0x2f71

const DAQmx_RemoteSenseErrorChansExist = 0x31dd

const DAQmx_RemoteSenseErrorChans = 0x31de

const DAQmx_AuxPowerErrorChansExist = 0x31df

const DAQmx_AuxPowerErrorChans = 0x31e0

const DAQmx_ReverseVoltageErrorChansExist = 0x31e6

const DAQmx_ReverseVoltageErrorChans = 0x31e7

const DAQmx_Read_ChangeDetect_HasOverflowed = 0x2194

const DAQmx_Read_RawDataWidth = 0x217a

const DAQmx_Read_NumChans = 0x217b

const DAQmx_Read_DigitalLines_BytesPerChan = 0x217c

const DAQmx_Read_WaitMode = 0x2232

const DAQmx_Read_SleepTime = 0x22b0

const DAQmx_RealTime_ConvLateErrorsToWarnings = 0x22ee

const DAQmx_RealTime_NumOfWarmupIters = 0x22ed

const DAQmx_RealTime_WaitForNextSampClkWaitMode = 0x22ef

const DAQmx_RealTime_ReportMissedSamp = 0x2319

const DAQmx_RealTime_WriteRecoveryMode = 0x231a

const DAQmx_Scale_Descr = 0x1226

const DAQmx_Scale_ScaledUnits = 0x191b

const DAQmx_Scale_PreScaledUnits = 0x18f7

const DAQmx_Scale_Type = 0x1929

const DAQmx_Scale_Lin_Slope = 0x1227

const DAQmx_Scale_Lin_YIntercept = 0x1228

const DAQmx_Scale_Map_ScaledMax = 0x1229

const DAQmx_Scale_Map_PreScaledMax = 0x1231

const DAQmx_Scale_Map_ScaledMin = 0x1230

const DAQmx_Scale_Map_PreScaledMin = 0x1232

const DAQmx_Scale_Poly_ForwardCoeff = 0x1234

const DAQmx_Scale_Poly_ReverseCoeff = 0x1235

const DAQmx_Scale_Table_ScaledVals = 0x1236

const DAQmx_Scale_Table_PreScaledVals = 0x1237

const DAQmx_SwitchChan_Usage = 0x18e4

const DAQmx_SwitchChan_AnlgBusSharingEnable = 0x2f9e

const DAQmx_SwitchChan_MaxACCarryCurrent = 0x0648

const DAQmx_SwitchChan_MaxACSwitchCurrent = 0x0646

const DAQmx_SwitchChan_MaxACCarryPwr = 0x0642

const DAQmx_SwitchChan_MaxACSwitchPwr = 0x0644

const DAQmx_SwitchChan_MaxDCCarryCurrent = 0x0647

const DAQmx_SwitchChan_MaxDCSwitchCurrent = 0x0645

const DAQmx_SwitchChan_MaxDCCarryPwr = 0x0643

const DAQmx_SwitchChan_MaxDCSwitchPwr = 0x0649

const DAQmx_SwitchChan_MaxACVoltage = 0x0651

const DAQmx_SwitchChan_MaxDCVoltage = 0x0650

const DAQmx_SwitchChan_WireMode = 0x18e5

const DAQmx_SwitchChan_Bandwidth = 0x0640

const DAQmx_SwitchChan_Impedance = 0x0641

const DAQmx_SwitchDev_SettlingTime = 0x1244

const DAQmx_SwitchDev_AutoConnAnlgBus = 0x17da

const DAQmx_SwitchDev_PwrDownLatchRelaysAfterSettling = 0x22db

const DAQmx_SwitchDev_Settled = 0x1243

const DAQmx_SwitchDev_RelayList = 0x17dc

const DAQmx_SwitchDev_NumRelays = 0x18e6

const DAQmx_SwitchDev_SwitchChanList = 0x18e7

const DAQmx_SwitchDev_NumSwitchChans = 0x18e8

const DAQmx_SwitchDev_NumRows = 0x18e9

const DAQmx_SwitchDev_NumColumns = 0x18ea

const DAQmx_SwitchDev_Topology = 0x193d

const DAQmx_SwitchDev_Temperature = 0x301a

const DAQmx_SwitchScan_BreakMode = 0x1247

const DAQmx_SwitchScan_RepeatMode = 0x1248

const DAQmx_SwitchScan_WaitingForAdv = 0x17d9

const DAQmx_Sys_GlobalChans = 0x1265

const DAQmx_Sys_Scales = 0x1266

const DAQmx_Sys_Tasks = 0x1267

const DAQmx_Sys_DevNames = 0x193b

const DAQmx_Sys_NIDAQMajorVersion = 0x1272

const DAQmx_Sys_NIDAQMinorVersion = 0x1923

const DAQmx_Sys_NIDAQUpdateVersion = 0x2f22

const DAQmx_Task_Name = 0x1276

const DAQmx_Task_Channels = 0x1273

const DAQmx_Task_NumChans = 0x2181

const DAQmx_Task_Devices = 0x230e

const DAQmx_Task_NumDevices = 0x29ba

const DAQmx_Task_Complete = 0x1274

const DAQmx_SampQuant_SampMode = 0x1300

const DAQmx_SampQuant_SampPerChan = 0x1310

const DAQmx_SampTimingType = 0x1347

const DAQmx_SampClk_Rate = 0x1344

const DAQmx_SampClk_MaxRate = 0x22c8

const DAQmx_SampClk_Src = 0x1852

const DAQmx_SampClk_ActiveEdge = 0x1301

const DAQmx_SampClk_OverrunBehavior = 0x2efc

const DAQmx_SampClk_UnderflowBehavior = 0x2961

const DAQmx_SampClk_TimebaseDiv = 0x18eb

const DAQmx_SampClk_Term = 0x2f1b

const DAQmx_SampClk_Timebase_Rate = 0x1303

const DAQmx_SampClk_Timebase_Src = 0x1308

const DAQmx_SampClk_Timebase_ActiveEdge = 0x18ec

const DAQmx_SampClk_Timebase_MasterTimebaseDiv = 0x1305

const DAQmx_SampClkTimebase_Term = 0x2f1c

const DAQmx_SampClk_DigFltr_Enable = 0x221e

const DAQmx_SampClk_DigFltr_MinPulseWidth = 0x221f

const DAQmx_SampClk_DigFltr_TimebaseSrc = 0x2220

const DAQmx_SampClk_DigFltr_TimebaseRate = 0x2221

const DAQmx_SampClk_DigSync_Enable = 0x2222

const DAQmx_SampClk_WriteWfm_UseInitialWfmDT = 0x30fc

const DAQmx_Hshk_DelayAfterXfer = 0x22c2

const DAQmx_Hshk_StartCond = 0x22c3

const DAQmx_Hshk_SampleInputDataWhen = 0x22c4

const DAQmx_ChangeDetect_DI_RisingEdgePhysicalChans = 0x2195

const DAQmx_ChangeDetect_DI_FallingEdgePhysicalChans = 0x2196

const DAQmx_ChangeDetect_DI_Tristate = 0x2efa

const DAQmx_OnDemand_SimultaneousAOEnable = 0x21a0

const DAQmx_Implicit_UnderflowBehavior = 0x2efd

const DAQmx_AIConv_Rate = 0x1848

const DAQmx_AIConv_MaxRate = 0x22c9

const DAQmx_AIConv_Src = 0x1502

const DAQmx_AIConv_ActiveEdge = 0x1853

const DAQmx_AIConv_TimebaseDiv = 0x1335

const DAQmx_AIConv_Timebase_Src = 0x1339

const DAQmx_DelayFromSampClk_DelayUnits = 0x1304

const DAQmx_DelayFromSampClk_Delay = 0x1317

const DAQmx_AIConv_DigFltr_Enable = 0x2edc

const DAQmx_AIConv_DigFltr_MinPulseWidth = 0x2edd

const DAQmx_AIConv_DigFltr_TimebaseSrc = 0x2ede

const DAQmx_AIConv_DigFltr_TimebaseRate = 0x2edf

const DAQmx_AIConv_DigSync_Enable = 0x2ee0

const DAQmx_MasterTimebase_Rate = 0x1495

const DAQmx_MasterTimebase_Src = 0x1343

const DAQmx_RefClk_Rate = 0x1315

const DAQmx_RefClk_Src = 0x1316

const DAQmx_SyncPulse_Type = 0x3136

const DAQmx_SyncPulse_Src = 0x223d

const DAQmx_SyncPulse_Time_When = 0x3137

const DAQmx_SyncPulse_Time_Timescale = 0x3138

const DAQmx_SyncPulse_SyncTime = 0x223e

const DAQmx_SyncPulse_MinDelayToStart = 0x223f

const DAQmx_SyncPulse_ResetTime = 0x2f7c

const DAQmx_SyncPulse_ResetDelay = 0x2f7d

const DAQmx_SyncPulse_Term = 0x2f85

const DAQmx_SyncClk_Interval = 0x2f7e

const DAQmx_SampTimingEngine = 0x2a26

const DAQmx_FirstSampTimestamp_Enable = 0x3139

const DAQmx_FirstSampTimestamp_Timescale = 0x313b

const DAQmx_FirstSampTimestamp_Val = 0x313a

const DAQmx_FirstSampClk_When = 0x3182

const DAQmx_FirstSampClk_Timescale = 0x3183

const DAQmx_FirstSampClk_Offset = 0x31aa

const DAQmx_StartTrig_Type = 0x1393

const DAQmx_StartTrig_Term = 0x2f1e

const DAQmx_DigEdge_StartTrig_Src = 0x1407

const DAQmx_DigEdge_StartTrig_Edge = 0x1404

const DAQmx_DigEdge_StartTrig_DigFltr_Enable = 0x2223

const DAQmx_DigEdge_StartTrig_DigFltr_MinPulseWidth = 0x2224

const DAQmx_DigEdge_StartTrig_DigFltr_TimebaseSrc = 0x2225

const DAQmx_DigEdge_StartTrig_DigFltr_TimebaseRate = 0x2226

const DAQmx_DigEdge_StartTrig_DigSync_Enable = 0x2227

const DAQmx_DigPattern_StartTrig_Src = 0x1410

const DAQmx_DigPattern_StartTrig_Pattern = 0x2186

const DAQmx_DigPattern_StartTrig_When = 0x1411

const DAQmx_AnlgEdge_StartTrig_Src = 0x1398

const DAQmx_AnlgEdge_StartTrig_Slope = 0x1397

const DAQmx_AnlgEdge_StartTrig_Lvl = 0x1396

const DAQmx_AnlgEdge_StartTrig_Hyst = 0x1395

const DAQmx_AnlgEdge_StartTrig_Coupling = 0x2233

const DAQmx_AnlgEdge_StartTrig_DigFltr_Enable = 0x2ee1

const DAQmx_AnlgEdge_StartTrig_DigFltr_MinPulseWidth = 0x2ee2

const DAQmx_AnlgEdge_StartTrig_DigFltr_TimebaseSrc = 0x2ee3

const DAQmx_AnlgEdge_StartTrig_DigFltr_TimebaseRate = 0x2ee4

const DAQmx_AnlgEdge_StartTrig_DigSync_Enable = 0x2ee5

const DAQmx_AnlgMultiEdge_StartTrig_Srcs = 0x3121

const DAQmx_AnlgMultiEdge_StartTrig_Slopes = 0x3122

const DAQmx_AnlgMultiEdge_StartTrig_Lvls = 0x3123

const DAQmx_AnlgMultiEdge_StartTrig_Hysts = 0x3124

const DAQmx_AnlgMultiEdge_StartTrig_Couplings = 0x3125

const DAQmx_AnlgWin_StartTrig_Src = 0x1400

const DAQmx_AnlgWin_StartTrig_When = 0x1401

const DAQmx_AnlgWin_StartTrig_Top = 0x1403

const DAQmx_AnlgWin_StartTrig_Btm = 0x1402

const DAQmx_AnlgWin_StartTrig_Coupling = 0x2234

const DAQmx_AnlgWin_StartTrig_DigFltr_Enable = 0x2eff

const DAQmx_AnlgWin_StartTrig_DigFltr_MinPulseWidth = 0x2f00

const DAQmx_AnlgWin_StartTrig_DigFltr_TimebaseSrc = 0x2f01

const DAQmx_AnlgWin_StartTrig_DigFltr_TimebaseRate = 0x2f02

const DAQmx_AnlgWin_StartTrig_DigSync_Enable = 0x2f03

const DAQmx_StartTrig_TrigWhen = 0x304d

const DAQmx_StartTrig_Timescale = 0x3036

const DAQmx_StartTrig_TimestampEnable = 0x314a

const DAQmx_StartTrig_TimestampTimescale = 0x312d

const DAQmx_StartTrig_TimestampVal = 0x314b

const DAQmx_StartTrig_Delay = 0x1856

const DAQmx_StartTrig_DelayUnits = 0x18c8

const DAQmx_StartTrig_Retriggerable = 0x190f

const DAQmx_StartTrig_TrigWin = 0x311a

const DAQmx_StartTrig_RetriggerWin = 0x311b

const DAQmx_StartTrig_MaxNumTrigsToDetect = 0x311c

const DAQmx_RefTrig_Type = 0x1419

const DAQmx_RefTrig_PretrigSamples = 0x1445

const DAQmx_RefTrig_Term = 0x2f1f

const DAQmx_DigEdge_RefTrig_Src = 0x1434

const DAQmx_DigEdge_RefTrig_Edge = 0x1430

const DAQmx_DigEdge_RefTrig_DigFltr_Enable = 0x2ed7

const DAQmx_DigEdge_RefTrig_DigFltr_MinPulseWidth = 0x2ed8

const DAQmx_DigEdge_RefTrig_DigFltr_TimebaseSrc = 0x2ed9

const DAQmx_DigEdge_RefTrig_DigFltr_TimebaseRate = 0x2eda

const DAQmx_DigEdge_RefTrig_DigSync_Enable = 0x2edb

const DAQmx_DigPattern_RefTrig_Src = 0x1437

const DAQmx_DigPattern_RefTrig_Pattern = 0x2187

const DAQmx_DigPattern_RefTrig_When = 0x1438

const DAQmx_AnlgEdge_RefTrig_Src = 0x1424

const DAQmx_AnlgEdge_RefTrig_Slope = 0x1423

const DAQmx_AnlgEdge_RefTrig_Lvl = 0x1422

const DAQmx_AnlgEdge_RefTrig_Hyst = 0x1421

const DAQmx_AnlgEdge_RefTrig_Coupling = 0x2235

const DAQmx_AnlgEdge_RefTrig_DigFltr_Enable = 0x2ee6

const DAQmx_AnlgEdge_RefTrig_DigFltr_MinPulseWidth = 0x2ee7

const DAQmx_AnlgEdge_RefTrig_DigFltr_TimebaseSrc = 0x2ee8

const DAQmx_AnlgEdge_RefTrig_DigFltr_TimebaseRate = 0x2ee9

const DAQmx_AnlgEdge_RefTrig_DigSync_Enable = 0x2eea

const DAQmx_AnlgMultiEdge_RefTrig_Srcs = 0x3126

const DAQmx_AnlgMultiEdge_RefTrig_Slopes = 0x3127

const DAQmx_AnlgMultiEdge_RefTrig_Lvls = 0x3128

const DAQmx_AnlgMultiEdge_RefTrig_Hysts = 0x3129

const DAQmx_AnlgMultiEdge_RefTrig_Couplings = 0x312a

const DAQmx_AnlgWin_RefTrig_Src = 0x1426

const DAQmx_AnlgWin_RefTrig_When = 0x1427

const DAQmx_AnlgWin_RefTrig_Top = 0x1429

const DAQmx_AnlgWin_RefTrig_Btm = 0x1428

const DAQmx_AnlgWin_RefTrig_Coupling = 0x1857

const DAQmx_AnlgWin_RefTrig_DigFltr_Enable = 0x2eeb

const DAQmx_AnlgWin_RefTrig_DigFltr_MinPulseWidth = 0x2eec

const DAQmx_AnlgWin_RefTrig_DigFltr_TimebaseSrc = 0x2eed

const DAQmx_AnlgWin_RefTrig_DigFltr_TimebaseRate = 0x2eee

const DAQmx_AnlgWin_RefTrig_DigSync_Enable = 0x2eef

const DAQmx_RefTrig_AutoTrigEnable = 0x2ec1

const DAQmx_RefTrig_AutoTriggered = 0x2ec2

const DAQmx_RefTrig_TimestampEnable = 0x312e

const DAQmx_RefTrig_TimestampTimescale = 0x3130

const DAQmx_RefTrig_TimestampVal = 0x312f

const DAQmx_RefTrig_Delay = 0x1483

const DAQmx_RefTrig_Retriggerable = 0x311d

const DAQmx_RefTrig_TrigWin = 0x311e

const DAQmx_RefTrig_RetriggerWin = 0x311f

const DAQmx_RefTrig_MaxNumTrigsToDetect = 0x3120

const DAQmx_AdvTrig_Type = 0x1365

const DAQmx_DigEdge_AdvTrig_Src = 0x1362

const DAQmx_DigEdge_AdvTrig_Edge = 0x1360

const DAQmx_DigEdge_AdvTrig_DigFltr_Enable = 0x2238

const DAQmx_HshkTrig_Type = 0x22b7

const DAQmx_Interlocked_HshkTrig_Src = 0x22b8

const DAQmx_Interlocked_HshkTrig_AssertedLvl = 0x22b9

const DAQmx_PauseTrig_Type = 0x1366

const DAQmx_PauseTrig_Term = 0x2f20

const DAQmx_AnlgLvl_PauseTrig_Src = 0x1370

const DAQmx_AnlgLvl_PauseTrig_When = 0x1371

const DAQmx_AnlgLvl_PauseTrig_Lvl = 0x1369

const DAQmx_AnlgLvl_PauseTrig_Hyst = 0x1368

const DAQmx_AnlgLvl_PauseTrig_Coupling = 0x2236

const DAQmx_AnlgLvl_PauseTrig_DigFltr_Enable = 0x2ef0

const DAQmx_AnlgLvl_PauseTrig_DigFltr_MinPulseWidth = 0x2ef1

const DAQmx_AnlgLvl_PauseTrig_DigFltr_TimebaseSrc = 0x2ef2

const DAQmx_AnlgLvl_PauseTrig_DigFltr_TimebaseRate = 0x2ef3

const DAQmx_AnlgLvl_PauseTrig_DigSync_Enable = 0x2ef4

const DAQmx_AnlgWin_PauseTrig_Src = 0x1373

const DAQmx_AnlgWin_PauseTrig_When = 0x1374

const DAQmx_AnlgWin_PauseTrig_Top = 0x1376

const DAQmx_AnlgWin_PauseTrig_Btm = 0x1375

const DAQmx_AnlgWin_PauseTrig_Coupling = 0x2237

const DAQmx_AnlgWin_PauseTrig_DigFltr_Enable = 0x2ef5

const DAQmx_AnlgWin_PauseTrig_DigFltr_MinPulseWidth = 0x2ef6

const DAQmx_AnlgWin_PauseTrig_DigFltr_TimebaseSrc = 0x2ef7

const DAQmx_AnlgWin_PauseTrig_DigFltr_TimebaseRate = 0x2ef8

const DAQmx_AnlgWin_PauseTrig_DigSync_Enable = 0x2ef9

const DAQmx_DigLvl_PauseTrig_Src = 0x1379

const DAQmx_DigLvl_PauseTrig_When = 0x1380

const DAQmx_DigLvl_PauseTrig_DigFltr_Enable = 0x2228

const DAQmx_DigLvl_PauseTrig_DigFltr_MinPulseWidth = 0x2229

const DAQmx_DigLvl_PauseTrig_DigFltr_TimebaseSrc = 0x222a

const DAQmx_DigLvl_PauseTrig_DigFltr_TimebaseRate = 0x222b

const DAQmx_DigLvl_PauseTrig_DigSync_Enable = 0x222c

const DAQmx_DigPattern_PauseTrig_Src = 0x216f

const DAQmx_DigPattern_PauseTrig_Pattern = 0x2188

const DAQmx_DigPattern_PauseTrig_When = 0x2170

const DAQmx_ArmStartTrig_Type = 0x1414

const DAQmx_ArmStart_Term = 0x2f7f

const DAQmx_DigEdge_ArmStartTrig_Src = 0x1417

const DAQmx_DigEdge_ArmStartTrig_Edge = 0x1415

const DAQmx_DigEdge_ArmStartTrig_DigFltr_Enable = 0x222d

const DAQmx_DigEdge_ArmStartTrig_DigFltr_MinPulseWidth = 0x222e

const DAQmx_DigEdge_ArmStartTrig_DigFltr_TimebaseSrc = 0x222f

const DAQmx_DigEdge_ArmStartTrig_DigFltr_TimebaseRate = 0x2230

const DAQmx_DigEdge_ArmStartTrig_DigSync_Enable = 0x2231

const DAQmx_ArmStartTrig_TrigWhen = 0x3131

const DAQmx_ArmStartTrig_Timescale = 0x3132

const DAQmx_ArmStartTrig_TimestampEnable = 0x3133

const DAQmx_ArmStartTrig_TimestampTimescale = 0x3135

const DAQmx_ArmStartTrig_TimestampVal = 0x3134

const DAQmx_Trigger_SyncType = 0x2f80

const DAQmx_Watchdog_Timeout = 0x21a9

const DAQmx_WatchdogExpirTrig_Type = 0x21a3

const DAQmx_WatchdogExpirTrig_TrigOnNetworkConnLoss = 0x305d

const DAQmx_DigEdge_WatchdogExpirTrig_Src = 0x21a4

const DAQmx_DigEdge_WatchdogExpirTrig_Edge = 0x21a5

const DAQmx_Watchdog_DO_ExpirState = 0x21a7

const DAQmx_Watchdog_AO_OutputType = 0x305e

const DAQmx_Watchdog_AO_ExpirState = 0x305f

const DAQmx_Watchdog_CO_ExpirState = 0x3060

const DAQmx_Watchdog_HasExpired = 0x21a8

const DAQmx_Write_RelativeTo = 0x190c

const DAQmx_Write_Offset = 0x190d

const DAQmx_Write_RegenMode = 0x1453

const DAQmx_Write_CurrWritePos = 0x1458

const DAQmx_Write_OvercurrentChansExist = 0x29e8

const DAQmx_Write_OvercurrentChans = 0x29e9

const DAQmx_Write_OvertemperatureChansExist = 0x2a84

const DAQmx_Write_OvertemperatureChans = 0x3083

const DAQmx_Write_ExternalOvervoltageChansExist = 0x30bb

const DAQmx_Write_ExternalOvervoltageChans = 0x30bc

const DAQmx_Write_OverloadedChansExist = 0x3084

const DAQmx_Write_OverloadedChans = 0x3085

const DAQmx_Write_OpenCurrentLoopChansExist = 0x29ea

const DAQmx_Write_OpenCurrentLoopChans = 0x29eb

const DAQmx_Write_PowerSupplyFaultChansExist = 0x29ec

const DAQmx_Write_PowerSupplyFaultChans = 0x29ed

const DAQmx_Write_Sync_UnlockedChansExist = 0x313f

const DAQmx_Write_Sync_UnlockedChans = 0x3140

const DAQmx_Write_SpaceAvail = 0x1460

const DAQmx_Write_TotalSampPerChanGenerated = 0x192b

const DAQmx_Write_AccessoryInsertionOrRemovalDetected = 0x3053

const DAQmx_Write_DevsWithInsertedOrRemovedAccessories = 0x3054

const DAQmx_Write_RawDataWidth = 0x217d

const DAQmx_Write_NumChans = 0x217e

const DAQmx_Write_WaitMode = 0x22b1

const DAQmx_Write_SleepTime = 0x22b2

const DAQmx_Write_DigitalLines_BytesPerChan = 0x217f

const DAQmx_ReadWaitMode = DAQmx_Read_WaitMode

const DAQmx_Val_Task_Start = 0

const DAQmx_Val_Task_Stop = 1

const DAQmx_Val_Task_Verify = 2

const DAQmx_Val_Task_Commit = 3

const DAQmx_Val_Task_Reserve = 4

const DAQmx_Val_Task_Unreserve = 5

const DAQmx_Val_Task_Abort = 6

const DAQmx_Val_SynchronousEventCallbacks = 1 << 0

const DAQmx_Val_Acquired_Into_Buffer = 1

const DAQmx_Val_Transferred_From_Buffer = 2

const DAQmx_Val_ResetTimer = 0

const DAQmx_Val_ClearExpiration = 1

const DAQmx_Val_ChanPerLine = 0

const DAQmx_Val_ChanForAllLines = 1

const DAQmx_Val_GroupByChannel = 0

const DAQmx_Val_GroupByScanNumber = 1

const DAQmx_Val_DoNotInvertPolarity = 0

const DAQmx_Val_InvertPolarity = 1

const DAQmx_Val_Action_Commit = 0

const DAQmx_Val_Action_Cancel = 1

const DAQmx_Val_AdvanceTrigger = 12488

const DAQmx_Val_Rising = 10280

const DAQmx_Val_Falling = 10171

const DAQmx_Val_PathStatus_Available = 10431

const DAQmx_Val_PathStatus_AlreadyExists = 10432

const DAQmx_Val_PathStatus_Unsupported = 10433

const DAQmx_Val_PathStatus_ChannelInUse = 10434

const DAQmx_Val_PathStatus_SourceChannelConflict = 10435

const DAQmx_Val_PathStatus_ChannelReservedForRouting = 10436

const DAQmx_Val_DegC = 10143

const DAQmx_Val_DegF = 10144

const DAQmx_Val_Kelvins = 10325

const DAQmx_Val_DegR = 10145

const DAQmx_Val_High = 10192

const DAQmx_Val_Low = 10214

const DAQmx_Val_Tristate = 10310

const DAQmx_Val_PullUp = 15950

const DAQmx_Val_PullDown = 15951

const DAQmx_Val_ChannelVoltage = 0

const DAQmx_Val_ChannelCurrent = 1

const DAQmx_Val_ChannelHighImpedance = 2

const DAQmx_Val_Open = 10437

const DAQmx_Val_Closed = 10438

const DAQmx_Val_Loopback0 = 0

const DAQmx_Val_Loopback180 = 1

const DAQmx_Val_Ground = 2

const DAQmx_Val_Voltage = 10322

const DAQmx_Val_Bridge = 15908

const DAQmx_Val_Current = 10134

const DAQmx_Val_Diff = 10106

const DAQmx_Val_PseudoDiff = 12529

const DAQmx_Val_Charge = 16105

const DAQmx_Val_PowerCalibrationType_RemoteVoltage = 15100

const DAQmx_Val_PowerCalibrationType_LocalVoltage = 15101

const DAQmx_Val_PowerCalibrationType_Current = 15102

const DAQmx_Val_A = 12513

const DAQmx_Val_B = 12514

const DAQmx_Val_Newtons = 15875

const DAQmx_Val_Pounds = 15876

const DAQmx_Val_FromCustomScale = 10065

const DAQmx_Val_StartTrigger = 12491

const DAQmx_Val_ReferenceTrigger = 12490

const DAQmx_Val_ArmStartTrigger = 14641

const DAQmx_Val_FirstSampleTimestamp = 16130

const DAQmx_Val_FullBridge = 10182

const DAQmx_Val_HalfBridge = 10187

const DAQmx_Val_QuarterBridge120OhmCompletionResistor = 16163

const DAQmx_Val_QuarterBridge350OhmCompletionResistor = 16164

const DAQmx_Val_Cfg_Default = -1

const DAQmx_Val_Default = -1

const DAQmx_Val_WaitInfinitely = -1.0

const DAQmx_Val_Auto = -1

const DAQmx_Val_Save_Overwrite = 1 << 0

const DAQmx_Val_Save_AllowInteractiveEditing = 1 << 1

const DAQmx_Val_Save_AllowInteractiveDeletion = 1 << 2

const DAQmx_Val_Bit_TriggerUsageTypes_Advance = 1 << 0

const DAQmx_Val_Bit_TriggerUsageTypes_Pause = 1 << 1

const DAQmx_Val_Bit_TriggerUsageTypes_Reference = 1 << 2

const DAQmx_Val_Bit_TriggerUsageTypes_Start = 1 << 3

const DAQmx_Val_Bit_TriggerUsageTypes_Handshake = 1 << 4

const DAQmx_Val_Bit_TriggerUsageTypes_ArmStart = 1 << 5

const DAQmx_Val_Bit_CouplingTypes_AC = 1 << 0

const DAQmx_Val_Bit_CouplingTypes_DC = 1 << 1

const DAQmx_Val_Bit_CouplingTypes_Ground = 1 << 2

const DAQmx_Val_Bit_CouplingTypes_HFReject = 1 << 3

const DAQmx_Val_Bit_CouplingTypes_LFReject = 1 << 4

const DAQmx_Val_Bit_CouplingTypes_NoiseReject = 1 << 5

const DAQmx_Val_Bit_TermCfg_RSE = 1 << 0

const DAQmx_Val_Bit_TermCfg_NRSE = 1 << 1

const DAQmx_Val_Bit_TermCfg_Diff = 1 << 2

const DAQmx_Val_Bit_TermCfg_PseudoDIFF = 1 << 3

const DAQmx_Val_4Wire = 4

const DAQmx_Val_5Wire = 5

const DAQmx_Val_6Wire = 6

const DAQmx_Val_Automatic = 16097

const DAQmx_Val_HighResolution = 10195

const DAQmx_Val_HighSpeed = 14712

const DAQmx_Val_Best50HzRejection = 14713

const DAQmx_Val_Best60HzRejection = 14714

const DAQmx_Val_Custom = 10137

const DAQmx_Val_VoltageRMS = 10350

const DAQmx_Val_CurrentRMS = 10351

const DAQmx_Val_Voltage_CustomWithExcitation = 10323

const DAQmx_Val_Freq_Voltage = 10181

const DAQmx_Val_Resistance = 10278

const DAQmx_Val_Temp_TC = 10303

const DAQmx_Val_Temp_Thrmstr = 10302

const DAQmx_Val_Temp_RTD = 10301

const DAQmx_Val_Temp_BuiltInSensor = 10311

const DAQmx_Val_Strain_Gage = 10300

const DAQmx_Val_Rosette_Strain_Gage = 15980

const DAQmx_Val_Position_LVDT = 10352

const DAQmx_Val_Position_RVDT = 10353

const DAQmx_Val_Position_EddyCurrentProximityProbe = 14835

const DAQmx_Val_Accelerometer = 10356

const DAQmx_Val_Acceleration_Charge = 16104

const DAQmx_Val_Acceleration_4WireDCVoltage = 16106

const DAQmx_Val_Velocity_IEPESensor = 15966

const DAQmx_Val_Force_Bridge = 15899

const DAQmx_Val_Force_IEPESensor = 15895

const DAQmx_Val_Pressure_Bridge = 15902

const DAQmx_Val_SoundPressure_Microphone = 10354

const DAQmx_Val_Torque_Bridge = 15905

const DAQmx_Val_TEDS_Sensor = 12531

const DAQmx_Val_Power = 16201

const DAQmx_Val_Calculated_Power = 16204

const DAQmx_Val_ZeroVolts = 12526

const DAQmx_Val_HighImpedance = 12527

const DAQmx_Val_MaintainExistingValue = 12528

const DAQmx_Val_FuncGen = 14750

const DAQmx_Val_PicoCoulombsPerG = 16099

const DAQmx_Val_PicoCoulombsPerMetersPerSecondSquared = 16100

const DAQmx_Val_PicoCoulombsPerInchesPerSecondSquared = 16101

const DAQmx_Val_mVoltsPerG = 12509

const DAQmx_Val_VoltsPerG = 12510

const DAQmx_Val_AccelUnit_g = 10186

const DAQmx_Val_MetersPerSecondSquared = 12470

const DAQmx_Val_InchesPerSecondSquared = 12471

const DAQmx_Val_FiniteSamps = 10178

const DAQmx_Val_ContSamps = 10123

const DAQmx_Val_HWTimedSinglePoint = 12522

const DAQmx_Val_AboveLvl = 10093

const DAQmx_Val_BelowLvl = 10107

const DAQmx_Val_Degrees = 10146

const DAQmx_Val_Radians = 10273

const DAQmx_Val_Ticks = 10304

const DAQmx_Val_RPM = 16080

const DAQmx_Val_RadiansPerSecond = 16081

const DAQmx_Val_DegreesPerSecond = 16082

const DAQmx_Val_None = 10230

const DAQmx_Val_Once = 10244

const DAQmx_Val_EverySample = 10164

const DAQmx_Val_NoAction = 10227

const DAQmx_Val_BreakBeforeMake = 10110

const DAQmx_Val_QuarterBridge = 10270

const DAQmx_Val_NoBridge = 10228

const DAQmx_Val_VoltsPerVolt = 15896

const DAQmx_Val_mVoltsPerVolt = 15897

const DAQmx_Val_KilogramForce = 15877

const DAQmx_Val_Pascals = 10081

const DAQmx_Val_PoundsPerSquareInch = 15879

const DAQmx_Val_Bar = 15880

const DAQmx_Val_NewtonMeters = 15881

const DAQmx_Val_InchOunces = 15882

const DAQmx_Val_InchPounds = 15883

const DAQmx_Val_FootPounds = 15884

const DAQmx_Val_FromTEDS = 12516

const DAQmx_Val_PCI = 12582

const DAQmx_Val_PCIe = 13612

const DAQmx_Val_PXI = 12583

const DAQmx_Val_PXIe = 14706

const DAQmx_Val_SCXI = 12584

const DAQmx_Val_SCC = 14707

const DAQmx_Val_PCCard = 12585

const DAQmx_Val_USB = 12586

const DAQmx_Val_CompactDAQ = 14637

const DAQmx_Val_CompactRIO = 16143

const DAQmx_Val_TCPIP = 14828

const DAQmx_Val_Unknown = 12588

const DAQmx_Val_SwitchBlock = 15870

const DAQmx_Val_CountEdges = 10125

const DAQmx_Val_Freq = 10179

const DAQmx_Val_Period = 10256

const DAQmx_Val_PulseWidth = 10359

const DAQmx_Val_SemiPeriod = 10289

const DAQmx_Val_PulseFrequency = 15864

const DAQmx_Val_PulseTime = 15865

const DAQmx_Val_PulseTicks = 15866

const DAQmx_Val_DutyCycle = 16070

const DAQmx_Val_Position_AngEncoder = 10360

const DAQmx_Val_Position_LinEncoder = 10361

const DAQmx_Val_Velocity_AngEncoder = 16078

const DAQmx_Val_Velocity_LinEncoder = 16079

const DAQmx_Val_TwoEdgeSep = 10267

const DAQmx_Val_GPS_Timestamp = 10362

const DAQmx_Val_BuiltIn = 10200

const DAQmx_Val_ConstVal = 10116

const DAQmx_Val_Chan = 10113

const DAQmx_Val_Pulse_Time = 10269

const DAQmx_Val_Pulse_Freq = 10119

const DAQmx_Val_Pulse_Ticks = 10268

const DAQmx_Val_AI = 10100

const DAQmx_Val_AO = 10102

const DAQmx_Val_DI = 10151

const DAQmx_Val_DO = 10153

const DAQmx_Val_CI = 10131

const DAQmx_Val_CO = 10132

const DAQmx_Val_Unconstrained = 14708

const DAQmx_Val_FixedHighFreq = 14709

const DAQmx_Val_FixedLowFreq = 14710

const DAQmx_Val_Fixed50PercentDutyCycle = 14711

const DAQmx_Val_CountUp = 10128

const DAQmx_Val_CountDown = 10124

const DAQmx_Val_ExtControlled = 10326

const DAQmx_Val_LowFreq1Ctr = 10105

const DAQmx_Val_HighFreq2Ctr = 10157

const DAQmx_Val_LargeRng2Ctr = 10205

const DAQmx_Val_DynAvg = 16065

const DAQmx_Val_AC = 10045

const DAQmx_Val_DC = 10050

const DAQmx_Val_GND = 10066

const DAQmx_Val_Internal = 10200

const DAQmx_Val_External = 10167

const DAQmx_Val_UserProvided = 10167

const DAQmx_Val_Coulombs = 16102

const DAQmx_Val_PicoCoulombs = 16103

const DAQmx_Val_Amps = 10342

const DAQmx_Val_RightJustified = 10279

const DAQmx_Val_LeftJustified = 10209

const DAQmx_Val_DMA = 10054

const DAQmx_Val_Interrupts = 10204

const DAQmx_Val_ProgrammedIO = 10264

const DAQmx_Val_USBbulk = 12590

const DAQmx_Val_OnbrdMemMoreThanHalfFull = 10237

const DAQmx_Val_OnbrdMemFull = 10236

const DAQmx_Val_OnbrdMemCustomThreshold = 12577

const DAQmx_Val_ActiveDrive = 12573

const DAQmx_Val_OpenCollector = 12574

const DAQmx_Val_NoChange = 10160

const DAQmx_Val_PatternMatches = 10254

const DAQmx_Val_PatternDoesNotMatch = 10253

const DAQmx_Val_SampClkPeriods = 10286

const DAQmx_Val_Seconds = 10364

const DAQmx_Val_SampleClkPeriods = 10286

const DAQmx_Val_mVoltsPerMil = 14836

const DAQmx_Val_VoltsPerMil = 14837

const DAQmx_Val_mVoltsPerMillimeter = 14838

const DAQmx_Val_VoltsPerMillimeter = 14839

const DAQmx_Val_mVoltsPerMicron = 14840

const DAQmx_Val_X1 = 10090

const DAQmx_Val_X2 = 10091

const DAQmx_Val_X4 = 10092

const DAQmx_Val_TwoPulseCounting = 10313

const DAQmx_Val_AHighBHigh = 10040

const DAQmx_Val_AHighBLow = 10041

const DAQmx_Val_ALowBHigh = 10042

const DAQmx_Val_ALowBLow = 10043

const DAQmx_Val_Pulse = 10265

const DAQmx_Val_Toggle = 10307

const DAQmx_Val_Lvl = 10210

const DAQmx_Val_Interlocked = 12549

const DAQmx_Val_Lowpass = 16071

const DAQmx_Val_Highpass = 16072

const DAQmx_Val_Bandpass = 16073

const DAQmx_Val_Notch = 16074

const DAQmx_Val_ConstantGroupDelay = 16075

const DAQmx_Val_Butterworth = 16076

const DAQmx_Val_Elliptical = 16077

const DAQmx_Val_HardwareDefined = 10191

const DAQmx_Val_Comb = 16152

const DAQmx_Val_Bessel = 16153

const DAQmx_Val_Brickwall = 16155

const DAQmx_Val_mVoltsPerNewton = 15891

const DAQmx_Val_mVoltsPerPound = 15892

const DAQmx_Val_Hz = 10373

const DAQmx_Val_Sine = 14751

const DAQmx_Val_Triangle = 14752

const DAQmx_Val_Square = 14753

const DAQmx_Val_Sawtooth = 14754

const DAQmx_Val_IRIGB = 10070

const DAQmx_Val_PPS = 10080

const DAQmx_Val_Immediate = 10198

const DAQmx_Val_WaitForHandshakeTriggerAssert = 12550

const DAQmx_Val_WaitForHandshakeTriggerDeassert = 12551

const DAQmx_Val_MemoryNotPresent = 16205

const DAQmx_Val_MemoryPresent = 16206

const DAQmx_Val_OnBrdMemMoreThanHalfFull = 10237

const DAQmx_Val_OnBrdMemNotEmpty = 10241

const DAQmx_Val_WhenAcqComplete = 12546

const DAQmx_Val_RSE = 10083

const DAQmx_Val_NRSE = 10078

const DAQmx_Val_mVoltsPerVoltPerMillimeter = 12506

const DAQmx_Val_mVoltsPerVoltPerMilliInch = 12505

const DAQmx_Val_Meters = 10219

const DAQmx_Val_Inches = 10379

const DAQmx_Val_Off = 10231

const DAQmx_Val_Log = 15844

const DAQmx_Val_LogAndRead = 15842

const DAQmx_Val_OpenOrCreate = 15846

const DAQmx_Val_CreateOrReplace = 15847

const DAQmx_Val_Create = 15848

const DAQmx_Val_1point8V = 16184

const DAQmx_Val_2point5V = 14620

const DAQmx_Val_3point3V = 14621

const DAQmx_Val_5V = 14619

const DAQmx_Val_SameAsSampTimebase = 10284

const DAQmx_Val_SameAsMasterTimebase = 10282

const DAQmx_Val_100MHzTimebase = 15857

const DAQmx_Val_80MHzTimebase = 14636

const DAQmx_Val_20MHzTimebase = 12537

const DAQmx_Val_8MHzTimebase = 16023

const DAQmx_Val_AM = 14756

const DAQmx_Val_FM = 14757

const DAQmx_Val_OnBrdMemEmpty = 10235

const DAQmx_Val_OnBrdMemHalfFullOrLess = 10239

const DAQmx_Val_OnBrdMemNotFull = 10242

const DAQmx_Val_StopTaskAndError = 15862

const DAQmx_Val_IgnoreOverruns = 15863

const DAQmx_Val_OverwriteUnreadSamps = 10252

const DAQmx_Val_DoNotOverwriteUnreadSamps = 10159

const DAQmx_Val_ActiveHigh = 10095

const DAQmx_Val_ActiveLow = 10096

const DAQmx_Val_OutputDisabled = 15503

const DAQmx_Val_ConstantVoltage = 15500

const DAQmx_Val_ConstantCurrent = 15501

const DAQmx_Val_Overvoltage = 15502

const DAQmx_Val_Watts = 16203

const DAQmx_Val_MSeriesDAQ = 14643

const DAQmx_Val_XSeriesDAQ = 15858

const DAQmx_Val_ESeriesDAQ = 14642

const DAQmx_Val_SSeriesDAQ = 14644

const DAQmx_Val_BSeriesDAQ = 14662

const DAQmx_Val_SCSeriesDAQ = 14645

const DAQmx_Val_USBDAQ = 14646

const DAQmx_Val_AOSeries = 14647

const DAQmx_Val_DigitalIO = 14648

const DAQmx_Val_TIOSeries = 14661

const DAQmx_Val_DynamicSignalAcquisition = 14649

const DAQmx_Val_Switches = 14650

const DAQmx_Val_CompactDAQChassis = 14658

const DAQmx_Val_CompactRIOChassis = 16144

const DAQmx_Val_CSeriesModule = 14659

const DAQmx_Val_SCXIModule = 14660

const DAQmx_Val_SCCConnectorBlock = 14704

const DAQmx_Val_SCCModule = 14705

const DAQmx_Val_NIELVIS = 14755

const DAQmx_Val_NetworkDAQ = 14829

const DAQmx_Val_SCExpress = 15886

const DAQmx_Val_FieldDAQ = 16151

const DAQmx_Val_TestScaleChassis = 16180

const DAQmx_Val_TestScaleModule = 16181

const DAQmx_Val_mioDAQ = 16182

const DAQmx_Val_Pt3750 = 12481

const DAQmx_Val_Pt3851 = 10071

const DAQmx_Val_Pt3911 = 12482

const DAQmx_Val_Pt3916 = 10069

const DAQmx_Val_Pt3920 = 10053

const DAQmx_Val_Pt3928 = 12483

const DAQmx_Val_mVoltsPerVoltPerDegree = 12507

const DAQmx_Val_mVoltsPerVoltPerRadian = 12508

const DAQmx_Val_LosslessPacking = 12555

const DAQmx_Val_LossyLSBRemoval = 12556

const DAQmx_Val_FirstSample = 10424

const DAQmx_Val_CurrReadPos = 10425

const DAQmx_Val_RefTrig = 10426

const DAQmx_Val_FirstPretrigSamp = 10427

const DAQmx_Val_MostRecentSamp = 10428

const DAQmx_Val_AllowRegen = 10097

const DAQmx_Val_DoNotAllowRegen = 10158

const DAQmx_Val_2Wire = 2

const DAQmx_Val_3Wire = 3

const DAQmx_Val_Ohms = 10384

const DAQmx_Val_Bits = 10109

const DAQmx_Val_SCXI1124Range0to1V = 14629

const DAQmx_Val_SCXI1124Range0to5V = 14630

const DAQmx_Val_SCXI1124Range0to10V = 14631

const DAQmx_Val_SCXI1124RangeNeg1to1V = 14632

const DAQmx_Val_SCXI1124RangeNeg5to5V = 14633

const DAQmx_Val_SCXI1124RangeNeg10to10V = 14634

const DAQmx_Val_SCXI1124Range0to20mA = 14635

const DAQmx_Val_SampClkActiveEdge = 14617

const DAQmx_Val_SampClkInactiveEdge = 14618

const DAQmx_Val_HandshakeTriggerAsserts = 12552

const DAQmx_Val_HandshakeTriggerDeasserts = 12553

const DAQmx_Val_SampClk = 10388

const DAQmx_Val_BurstHandshake = 12548

const DAQmx_Val_Handshake = 10389

const DAQmx_Val_Implicit = 10451

const DAQmx_Val_OnDemand = 10390

const DAQmx_Val_ChangeDetection = 12504

const DAQmx_Val_PipelinedSampClk = 14668

const DAQmx_Val_Linear = 10447

const DAQmx_Val_MapRanges = 10448

const DAQmx_Val_Polynomial = 10449

const DAQmx_Val_Table = 10450

const DAQmx_Val_TwoPointLinear = 15898

const DAQmx_Val_Enabled = 16145

const DAQmx_Val_Disabled = 16146

const DAQmx_Val_BipolarDC = 16147

const DAQmx_Val_AandB = 12515

const DAQmx_Val_R1 = 12465

const DAQmx_Val_R2 = 12466

const DAQmx_Val_R3 = 12467

const DAQmx_Val_R4 = 14813

const DAQmx_Val_AIConvertClock = 12484

const DAQmx_Val_10MHzRefClock = 12536

const DAQmx_Val_20MHzTimebaseClock = 12486

const DAQmx_Val_SampleClock = 12487

const DAQmx_Val_AdvCmpltEvent = 12492

const DAQmx_Val_AIHoldCmpltEvent = 12493

const DAQmx_Val_CounterOutputEvent = 12494

const DAQmx_Val_ChangeDetectionEvent = 12511

const DAQmx_Val_WDTExpiredEvent = 12512

const DAQmx_Val_SampleCompleteEvent = 12530

const DAQmx_Val_RisingSlope = 10280

const DAQmx_Val_FallingSlope = 10171

const DAQmx_Val_FullBridgeI = 10183

const DAQmx_Val_FullBridgeII = 10184

const DAQmx_Val_FullBridgeIII = 10185

const DAQmx_Val_HalfBridgeI = 10188

const DAQmx_Val_HalfBridgeII = 10189

const DAQmx_Val_QuarterBridgeI = 10271

const DAQmx_Val_QuarterBridgeII = 10272

const DAQmx_Val_RectangularRosette = 15968

const DAQmx_Val_DeltaRosette = 15969

const DAQmx_Val_TeeRosette = 15970

const DAQmx_Val_PrincipalStrain1 = 15971

const DAQmx_Val_PrincipalStrain2 = 15972

const DAQmx_Val_PrincipalStrainAngle = 15973

const DAQmx_Val_CartesianStrainX = 15974

const DAQmx_Val_CartesianStrainY = 15975

const DAQmx_Val_CartesianShearStrainXY = 15976

const DAQmx_Val_MaxShearStrain = 15977

const DAQmx_Val_MaxShearStrainAngle = 15978

const DAQmx_Val_Strain = 10299

const DAQmx_Val_Finite = 10172

const DAQmx_Val_Cont = 10117

const DAQmx_Val_Source = 10439

const DAQmx_Val_Load = 10440

const DAQmx_Val_ReservedForRouting = 10441

const DAQmx_Val_Onboard = 16128

const DAQmx_Val_DigEdge = 10150

const DAQmx_Val_Time = 15996

const DAQmx_Val_Master = 15888

const DAQmx_Val_Slave = 15889

const DAQmx_Val_IgnoreLostSyncLock = 16129

const DAQmx_Val_J_Type_TC = 10072

const DAQmx_Val_K_Type_TC = 10073

const DAQmx_Val_N_Type_TC = 10077

const DAQmx_Val_R_Type_TC = 10082

const DAQmx_Val_S_Type_TC = 10085

const DAQmx_Val_T_Type_TC = 10086

const DAQmx_Val_B_Type_TC = 10047

const DAQmx_Val_E_Type_TC = 10055

const DAQmx_Val_A_Type_TC = 16208

const DAQmx_Val_C_Type_TC = 16209

const DAQmx_Val_HostTime = 16126

const DAQmx_Val_IODeviceTime = 16127

const DAQmx_Val_SingleCycle = 14613

const DAQmx_Val_Multicycle = 14614

const DAQmx_Val_Software = 10292

const DAQmx_Val_AnlgLvl = 10101

const DAQmx_Val_AnlgWin = 10103

const DAQmx_Val_DigLvl = 10152

const DAQmx_Val_DigPattern = 10398

const DAQmx_Val_AnlgEdge = 10099

const DAQmx_Val_AnlgMultiEdge = 16108

const DAQmx_Val_HaltOutputAndError = 14615

const DAQmx_Val_PauseUntilDataAvailable = 14616

const DAQmx_Val_Volts = 10348

const DAQmx_Val_g = 10186

const DAQmx_Val_MetersPerSecond = 15959

const DAQmx_Val_InchesPerSecond = 15960

const DAQmx_Val_MillivoltsPerMillimeterPerSecond = 15963

const DAQmx_Val_MilliVoltsPerInchPerSecond = 15964

const DAQmx_Val_WaitForInterrupt = 12523

const DAQmx_Val_Poll = 12524

const DAQmx_Val_Yield = 12525

const DAQmx_Val_Sleep = 12547

const DAQmx_Val_EnteringWin = 10163

const DAQmx_Val_LeavingWin = 10208

const DAQmx_Val_InsideWin = 10199

const DAQmx_Val_OutsideWin = 10251

const DAQmx_Val_WriteToEEPROM = 12538

const DAQmx_Val_WriteToPROM = 12539

const DAQmx_Val_DoNotWrite = 12540

const DAQmx_Val_CurrWritePos = 10430

const DAQmx_Val_ZeroVoltsOrAmps = 12526

const DAQmx_Val_RepeatedData = 16062

const DAQmx_Val_SentinelValue = 16063

const DAQmx_Val_LogicLevelPullUp = 16064

const DAQmx_Val_Local = 16095

const DAQmx_Val_Remote = 16096

const DAQmx_Val_Switch_Topology_Configured_Topology = "Configured Topology"

const DAQmx_Val_Switch_Topology_1127_1_Wire_64x1_Mux = "1127/1-Wire 64x1 Mux"

const DAQmx_Val_Switch_Topology_1127_2_Wire_32x1_Mux = "1127/2-Wire 32x1 Mux"

const DAQmx_Val_Switch_Topology_1127_2_Wire_4x8_Matrix = "1127/2-Wire 4x8 Matrix"

const DAQmx_Val_Switch_Topology_1127_4_Wire_16x1_Mux = "1127/4-Wire 16x1 Mux"

const DAQmx_Val_Switch_Topology_1127_Independent = "1127/Independent"

const DAQmx_Val_Switch_Topology_1128_1_Wire_64x1_Mux = "1128/1-Wire 64x1 Mux"

const DAQmx_Val_Switch_Topology_1128_2_Wire_32x1_Mux = "1128/2-Wire 32x1 Mux"

const DAQmx_Val_Switch_Topology_1128_2_Wire_4x8_Matrix = "1128/2-Wire 4x8 Matrix"

const DAQmx_Val_Switch_Topology_1128_4_Wire_16x1_Mux = "1128/4-Wire 16x1 Mux"

const DAQmx_Val_Switch_Topology_1128_Independent = "1128/Independent"

const DAQmx_Val_Switch_Topology_1129_2_Wire_16x16_Matrix = "1129/2-Wire 16x16 Matrix"

const DAQmx_Val_Switch_Topology_1129_2_Wire_8x32_Matrix = "1129/2-Wire 8x32 Matrix"

const DAQmx_Val_Switch_Topology_1129_2_Wire_4x64_Matrix = "1129/2-Wire 4x64 Matrix"

const DAQmx_Val_Switch_Topology_1129_2_Wire_Dual_8x16_Matrix = "1129/2-Wire Dual 8x16 Matrix"

const DAQmx_Val_Switch_Topology_1129_2_Wire_Dual_4x32_Matrix = "1129/2-Wire Dual 4x32 Matrix"

const DAQmx_Val_Switch_Topology_1129_2_Wire_Quad_4x16_Matrix = "1129/2-Wire Quad 4x16 Matrix"

const DAQmx_Val_Switch_Topology_1130_1_Wire_256x1_Mux = "1130/1-Wire 256x1 Mux"

const DAQmx_Val_Switch_Topology_1130_1_Wire_Dual_128x1_Mux = "1130/1-Wire Dual 128x1 Mux"

const DAQmx_Val_Switch_Topology_1130_2_Wire_128x1_Mux = "1130/2-Wire 128x1 Mux"

const DAQmx_Val_Switch_Topology_1130_4_Wire_64x1_Mux = "1130/4-Wire 64x1 Mux"

const DAQmx_Val_Switch_Topology_1130_1_Wire_4x64_Matrix = "1130/1-Wire 4x64 Matrix"

const DAQmx_Val_Switch_Topology_1130_1_Wire_8x32_Matrix = "1130/1-Wire 8x32 Matrix"

const DAQmx_Val_Switch_Topology_1130_1_Wire_Octal_32x1_Mux = "1130/1-Wire Octal 32x1 Mux"

const DAQmx_Val_Switch_Topology_1130_1_Wire_Quad_64x1_Mux = "1130/1-Wire Quad 64x1 Mux"

const DAQmx_Val_Switch_Topology_1130_1_Wire_Sixteen_16x1_Mux = "1130/1-Wire Sixteen 16x1 Mux"

const DAQmx_Val_Switch_Topology_1130_2_Wire_4x32_Matrix = "1130/2-Wire 4x32 Matrix"

const DAQmx_Val_Switch_Topology_1130_2_Wire_Octal_16x1_Mux = "1130/2-Wire Octal 16x1 Mux"

const DAQmx_Val_Switch_Topology_1130_2_Wire_Quad_32x1_Mux = "1130/2-Wire Quad 32x1 Mux"

const DAQmx_Val_Switch_Topology_1130_4_Wire_Quad_16x1_Mux = "1130/4-Wire Quad 16x1 Mux"

const DAQmx_Val_Switch_Topology_1130_Independent = "1130/Independent"

const DAQmx_Val_Switch_Topology_1160_16_SPDT = "1160/16-SPDT"

const DAQmx_Val_Switch_Topology_1161_8_SPDT = "1161/8-SPDT"

const DAQmx_Val_Switch_Topology_1163R_Octal_4x1_Mux = "1163R/Octal 4x1 Mux"

const DAQmx_Val_Switch_Topology_1166_32_SPDT = "1166/32-SPDT"

const DAQmx_Val_Switch_Topology_1166_16_DPDT = "1166/16-DPDT"

const DAQmx_Val_Switch_Topology_1167_Independent = "1167/Independent"

const DAQmx_Val_Switch_Topology_1169_100_SPST = "1169/100-SPST"

const DAQmx_Val_Switch_Topology_1169_50_DPST = "1169/50-DPST"

const DAQmx_Val_Switch_Topology_1175_1_Wire_196x1_Mux = "1175/1-Wire 196x1 Mux"

const DAQmx_Val_Switch_Topology_1175_2_Wire_98x1_Mux = "1175/2-Wire 98x1 Mux"

const DAQmx_Val_Switch_Topology_1175_2_Wire_95x1_Mux = "1175/2-Wire 95x1 Mux"

const DAQmx_Val_Switch_Topology_1190_Quad_4x1_Mux = "1190/Quad 4x1 Mux"

const DAQmx_Val_Switch_Topology_1191_Quad_4x1_Mux = "1191/Quad 4x1 Mux"

const DAQmx_Val_Switch_Topology_1192_8_SPDT = "1192/8-SPDT"

const DAQmx_Val_Switch_Topology_1193_32x1_Mux = "1193/32x1 Mux"

const DAQmx_Val_Switch_Topology_1193_Dual_16x1_Mux = "1193/Dual 16x1 Mux"

const DAQmx_Val_Switch_Topology_1193_Quad_8x1_Mux = "1193/Quad 8x1 Mux"

const DAQmx_Val_Switch_Topology_1193_16x1_Terminated_Mux = "1193/16x1 Terminated Mux"

const DAQmx_Val_Switch_Topology_1193_Dual_8x1_Terminated_Mux = "1193/Dual 8x1 Terminated Mux"

const DAQmx_Val_Switch_Topology_1193_Quad_4x1_Terminated_Mux = "1193/Quad 4x1 Terminated Mux"

const DAQmx_Val_Switch_Topology_1193_Independent = "1193/Independent"

const DAQmx_Val_Switch_Topology_1194_Quad_4x1_Mux = "1194/Quad 4x1 Mux"

const DAQmx_Val_Switch_Topology_1195_Quad_4x1_Mux = "1195/Quad 4x1 Mux"

const DAQmx_Val_Switch_Topology_2501_1_Wire_48x1_Mux = "2501/1-Wire 48x1 Mux"

const DAQmx_Val_Switch_Topology_2501_1_Wire_48x1_Amplified_Mux = "2501/1-Wire 48x1 Amplified Mux"

const DAQmx_Val_Switch_Topology_2501_2_Wire_24x1_Mux = "2501/2-Wire 24x1 Mux"

const DAQmx_Val_Switch_Topology_2501_2_Wire_24x1_Amplified_Mux = "2501/2-Wire 24x1 Amplified Mux"

const DAQmx_Val_Switch_Topology_2501_2_Wire_Dual_12x1_Mux = "2501/2-Wire Dual 12x1 Mux"

const DAQmx_Val_Switch_Topology_2501_2_Wire_Quad_6x1_Mux = "2501/2-Wire Quad 6x1 Mux"

const DAQmx_Val_Switch_Topology_2501_2_Wire_4x6_Matrix = "2501/2-Wire 4x6 Matrix"

const DAQmx_Val_Switch_Topology_2501_4_Wire_12x1_Mux = "2501/4-Wire 12x1 Mux"

const DAQmx_Val_Switch_Topology_2503_1_Wire_48x1_Mux = "2503/1-Wire 48x1 Mux"

const DAQmx_Val_Switch_Topology_2503_2_Wire_24x1_Mux = "2503/2-Wire 24x1 Mux"

const DAQmx_Val_Switch_Topology_2503_2_Wire_Dual_12x1_Mux = "2503/2-Wire Dual 12x1 Mux"

const DAQmx_Val_Switch_Topology_2503_2_Wire_Quad_6x1_Mux = "2503/2-Wire Quad 6x1 Mux"

const DAQmx_Val_Switch_Topology_2503_2_Wire_4x6_Matrix = "2503/2-Wire 4x6 Matrix"

const DAQmx_Val_Switch_Topology_2503_4_Wire_12x1_Mux = "2503/4-Wire 12x1 Mux"

const DAQmx_Val_Switch_Topology_2510_Independent = "2510/Independent"

const DAQmx_Val_Switch_Topology_2512_Independent = "2512/Independent"

const DAQmx_Val_Switch_Topology_2514_Independent = "2514/Independent"

const DAQmx_Val_Switch_Topology_2515_Independent = "2515/Independent"

const DAQmx_Val_Switch_Topology_2520_80_SPST = "2520/80-SPST"

const DAQmx_Val_Switch_Topology_2521_40_DPST = "2521/40-DPST"

const DAQmx_Val_Switch_Topology_2522_53_SPDT = "2522/53-SPDT"

const DAQmx_Val_Switch_Topology_2523_26_DPDT = "2523/26-DPDT"

const DAQmx_Val_Switch_Topology_2527_1_Wire_64x1_Mux = "2527/1-Wire 64x1 Mux"

const DAQmx_Val_Switch_Topology_2527_1_Wire_Dual_32x1_Mux = "2527/1-Wire Dual 32x1 Mux"

const DAQmx_Val_Switch_Topology_2527_2_Wire_32x1_Mux = "2527/2-Wire 32x1 Mux"

const DAQmx_Val_Switch_Topology_2527_2_Wire_Dual_16x1_Mux = "2527/2-Wire Dual 16x1 Mux"

const DAQmx_Val_Switch_Topology_2527_4_Wire_16x1_Mux = "2527/4-Wire 16x1 Mux"

const DAQmx_Val_Switch_Topology_2527_Independent = "2527/Independent"

const DAQmx_Val_Switch_Topology_2529_2_Wire_8x16_Matrix = "2529/2-Wire 8x16 Matrix"

const DAQmx_Val_Switch_Topology_2529_2_Wire_4x32_Matrix = "2529/2-Wire 4x32 Matrix"

const DAQmx_Val_Switch_Topology_2529_2_Wire_Dual_4x16_Matrix = "2529/2-Wire Dual 4x16 Matrix"

const DAQmx_Val_Switch_Topology_2530_1_Wire_128x1_Mux = "2530/1-Wire 128x1 Mux"

const DAQmx_Val_Switch_Topology_2530_1_Wire_Dual_64x1_Mux = "2530/1-Wire Dual 64x1 Mux"

const DAQmx_Val_Switch_Topology_2530_2_Wire_64x1_Mux = "2530/2-Wire 64x1 Mux"

const DAQmx_Val_Switch_Topology_2530_4_Wire_32x1_Mux = "2530/4-Wire 32x1 Mux"

const DAQmx_Val_Switch_Topology_2530_1_Wire_4x32_Matrix = "2530/1-Wire 4x32 Matrix"

const DAQmx_Val_Switch_Topology_2530_1_Wire_8x16_Matrix = "2530/1-Wire 8x16 Matrix"

const DAQmx_Val_Switch_Topology_2530_1_Wire_Octal_16x1_Mux = "2530/1-Wire Octal 16x1 Mux"

const DAQmx_Val_Switch_Topology_2530_1_Wire_Quad_32x1_Mux = "2530/1-Wire Quad 32x1 Mux"

const DAQmx_Val_Switch_Topology_2530_2_Wire_4x16_Matrix = "2530/2-Wire 4x16 Matrix"

const DAQmx_Val_Switch_Topology_2530_2_Wire_Dual_32x1_Mux = "2530/2-Wire Dual 32x1 Mux"

const DAQmx_Val_Switch_Topology_2530_2_Wire_Quad_16x1_Mux = "2530/2-Wire Quad 16x1 Mux"

const DAQmx_Val_Switch_Topology_2530_4_Wire_Dual_16x1_Mux = "2530/4-Wire Dual 16x1 Mux"

const DAQmx_Val_Switch_Topology_2530_Independent = "2530/Independent"

const DAQmx_Val_Switch_Topology_2531_1_Wire_4x128_Matrix = "2531/1-Wire 4x128 Matrix"

const DAQmx_Val_Switch_Topology_2531_1_Wire_8x64_Matrix = "2531/1-Wire 8x64 Matrix"

const DAQmx_Val_Switch_Topology_2531_1_Wire_Dual_4x64_Matrix = "2531/1-Wire Dual 4x64 Matrix"

const DAQmx_Val_Switch_Topology_2531_1_Wire_Dual_8x32_Matrix = "2531/1-Wire Dual 8x32 Matrix"

const DAQmx_Val_Switch_Topology_2531_1_Wire_Sixteen_2x16_Matrix = "2531/1-Wire Sixteen 2x16 Matrix"

const DAQmx_Val_Switch_Topology_2532_1_Wire_16x32_Matrix = "2532/1-Wire 16x32 Matrix"

const DAQmx_Val_Switch_Topology_2532_1_Wire_4x128_Matrix = "2532/1-Wire 4x128 Matrix"

const DAQmx_Val_Switch_Topology_2532_1_Wire_8x64_Matrix = "2532/1-Wire 8x64 Matrix"

const DAQmx_Val_Switch_Topology_2532_1_Wire_Dual_16x16_Matrix = "2532/1-Wire Dual 16x16 Matrix"

const DAQmx_Val_Switch_Topology_2532_1_Wire_Dual_4x64_Matrix = "2532/1-Wire Dual 4x64 Matrix"

const DAQmx_Val_Switch_Topology_2532_1_Wire_Dual_8x32_Matrix = "2532/1-Wire Dual 8x32 Matrix"

const DAQmx_Val_Switch_Topology_2532_1_Wire_Quad_4x32_Matrix = "2532/1-Wire Quad 4x32 Matrix"

const DAQmx_Val_Switch_Topology_2532_1_Wire_Sixteen_2x16_Matrix = "2532/1-Wire Sixteen 2x16 Matrix"

const DAQmx_Val_Switch_Topology_2532_2_Wire_16x16_Matrix = "2532/2-Wire 16x16 Matrix"

const DAQmx_Val_Switch_Topology_2532_2_Wire_4x64_Matrix = "2532/2-Wire 4x64 Matrix"

const DAQmx_Val_Switch_Topology_2532_2_Wire_8x32_Matrix = "2532/2-Wire 8x32 Matrix"

const DAQmx_Val_Switch_Topology_2532_2_Wire_Dual_4x32_Matrix = "2532/2-Wire Dual 4x32 Matrix"

const DAQmx_Val_Switch_Topology_2533_1_Wire_4x64_Matrix = "2533/1-Wire 4x64 Matrix"

const DAQmx_Val_Switch_Topology_2534_1_Wire_8x32_Matrix = "2534/1-Wire 8x32 Matrix"

const DAQmx_Val_Switch_Topology_2535_1_Wire_4x136_Matrix = "2535/1-Wire 4x136 Matrix"

const DAQmx_Val_Switch_Topology_2536_1_Wire_8x68_Matrix = "2536/1-Wire 8x68 Matrix"

const DAQmx_Val_Switch_Topology_2540_1_Wire_8x9_Matrix = "2540/1-Wire 8x9 Matrix"

const DAQmx_Val_Switch_Topology_2541_1_Wire_8x12_Matrix = "2541/1-Wire 8x12 Matrix"

const DAQmx_Val_Switch_Topology_2542_Quad_2x1_Terminated_Mux = "2542/Quad 2x1 Terminated Mux"

const DAQmx_Val_Switch_Topology_2543_Dual_4x1_Terminated_Mux = "2543/Dual 4x1 Terminated Mux"

const DAQmx_Val_Switch_Topology_2544_8x1_Terminated_Mux = "2544/8x1 Terminated Mux"

const DAQmx_Val_Switch_Topology_2545_4x1_Terminated_Mux = "2545/4x1 Terminated Mux"

const DAQmx_Val_Switch_Topology_2546_Dual_4x1_Mux = "2546/Dual 4x1 Mux"

const DAQmx_Val_Switch_Topology_2547_8x1_Mux = "2547/8x1 Mux"

const DAQmx_Val_Switch_Topology_2548_4_SPDT = "2548/4-SPDT"

const DAQmx_Val_Switch_Topology_2549_Terminated_2_SPDT = "2549/Terminated 2-SPDT"

const DAQmx_Val_Switch_Topology_2554_4x1_Mux = "2554/4x1 Mux"

const DAQmx_Val_Switch_Topology_2555_4x1_Terminated_Mux = "2555/4x1 Terminated Mux"

const DAQmx_Val_Switch_Topology_2556_Dual_4x1_Mux = "2556/Dual 4x1 Mux"

const DAQmx_Val_Switch_Topology_2557_8x1_Mux = "2557/8x1 Mux"

const DAQmx_Val_Switch_Topology_2558_4_SPDT = "2558/4-SPDT"

const DAQmx_Val_Switch_Topology_2559_Terminated_2_SPDT = "2559/Terminated 2-SPDT"

const DAQmx_Val_Switch_Topology_2564_16_SPST = "2564/16-SPST"

const DAQmx_Val_Switch_Topology_2564_8_DPST = "2564/8-DPST"

const DAQmx_Val_Switch_Topology_2565_16_SPST = "2565/16-SPST"

const DAQmx_Val_Switch_Topology_2566_16_SPDT = "2566/16-SPDT"

const DAQmx_Val_Switch_Topology_2566_8_DPDT = "2566/8-DPDT"

const DAQmx_Val_Switch_Topology_2567_Independent = "2567/Independent"

const DAQmx_Val_Switch_Topology_2568_31_SPST = "2568/31-SPST"

const DAQmx_Val_Switch_Topology_2568_15_DPST = "2568/15-DPST"

const DAQmx_Val_Switch_Topology_2569_100_SPST = "2569/100-SPST"

const DAQmx_Val_Switch_Topology_2569_50_DPST = "2569/50-DPST"

const DAQmx_Val_Switch_Topology_2570_40_SPDT = "2570/40-SPDT"

const DAQmx_Val_Switch_Topology_2570_20_DPDT = "2570/20-DPDT"

const DAQmx_Val_Switch_Topology_2571_66_SPDT = "2571/66-SPDT"

const DAQmx_Val_Switch_Topology_2575_1_Wire_196x1_Mux = "2575/1-Wire 196x1 Mux"

const DAQmx_Val_Switch_Topology_2575_2_Wire_98x1_Mux = "2575/2-Wire 98x1 Mux"

const DAQmx_Val_Switch_Topology_2575_2_Wire_95x1_Mux = "2575/2-Wire 95x1 Mux"

const DAQmx_Val_Switch_Topology_2576_2_Wire_64x1_Mux = "2576/2-Wire 64x1 Mux"

const DAQmx_Val_Switch_Topology_2576_2_Wire_Dual_32x1_Mux = "2576/2-Wire Dual 32x1 Mux"

const DAQmx_Val_Switch_Topology_2576_2_Wire_Octal_8x1_Mux = "2576/2-Wire Octal 8x1 Mux"

const DAQmx_Val_Switch_Topology_2576_2_Wire_Quad_16x1_Mux = "2576/2-Wire Quad 16x1 Mux"

const DAQmx_Val_Switch_Topology_2576_2_Wire_Sixteen_4x1_Mux = "2576/2-Wire Sixteen 4x1 Mux"

const DAQmx_Val_Switch_Topology_2576_Independent = "2576/Independent"

const DAQmx_Val_Switch_Topology_2584_1_Wire_12x1_Mux = "2584/1-Wire 12x1 Mux"

const DAQmx_Val_Switch_Topology_2584_1_Wire_Dual_6x1_Mux = "2584/1-Wire Dual 6x1 Mux"

const DAQmx_Val_Switch_Topology_2584_2_Wire_6x1_Mux = "2584/2-Wire 6x1 Mux"

const DAQmx_Val_Switch_Topology_2584_Independent = "2584/Independent"

const DAQmx_Val_Switch_Topology_2585_1_Wire_10x1_Mux = "2585/1-Wire 10x1 Mux"

const DAQmx_Val_Switch_Topology_2586_10_SPST = "2586/10-SPST"

const DAQmx_Val_Switch_Topology_2586_5_DPST = "2586/5-DPST"

const DAQmx_Val_Switch_Topology_2590_4x1_Mux = "2590/4x1 Mux"

const DAQmx_Val_Switch_Topology_2591_4x1_Mux = "2591/4x1 Mux"

const DAQmx_Val_Switch_Topology_2593_16x1_Mux = "2593/16x1 Mux"

const DAQmx_Val_Switch_Topology_2593_Dual_8x1_Mux = "2593/Dual 8x1 Mux"

const DAQmx_Val_Switch_Topology_2593_8x1_Terminated_Mux = "2593/8x1 Terminated Mux"

const DAQmx_Val_Switch_Topology_2593_Dual_4x1_Terminated_Mux = "2593/Dual 4x1 Terminated Mux"

const DAQmx_Val_Switch_Topology_2593_Independent = "2593/Independent"

const DAQmx_Val_Switch_Topology_2594_4x1_Mux = "2594/4x1 Mux"

const DAQmx_Val_Switch_Topology_2595_4x1_Mux = "2595/4x1 Mux"

const DAQmx_Val_Switch_Topology_2596_Dual_6x1_Mux = "2596/Dual 6x1 Mux"

const DAQmx_Val_Switch_Topology_2597_6x1_Terminated_Mux = "2597/6x1 Terminated Mux"

const DAQmx_Val_Switch_Topology_2598_Dual_Transfer = "2598/Dual Transfer"

const DAQmx_Val_Switch_Topology_2599_2_SPDT = "2599/2-SPDT"

const DAQmx_Val_Switch_Topology_2720_Independent = "2720/Independent"

const DAQmx_Val_Switch_Topology_2722_Independent = "2722/Independent"

const DAQmx_Val_Switch_Topology_2725_Independent = "2725/Independent"

const DAQmx_Val_Switch_Topology_2727_Independent = "2727/Independent"

const DAQmx_Val_Switch_Topology_2790_Independent = "2790/Independent"

const DAQmx_Val_Switch_Topology_2796_Dual_6x1_Mux = "2796/Dual 6x1 Mux"

const DAQmx_Val_Switch_Topology_2797_6x1_Terminated_Mux = "2797/6x1 Terminated Mux"

const DAQmx_Val_Switch_Topology_2798_Dual_Transfer = "2798/Dual Transfer"

const DAQmx_Val_Switch_Topology_2799_2_SPDT = "2799/2-SPDT"

const DAQmxSuccess = 0

const DAQmxErrorDebugSessionCommunicationFailure = -209913

const DAQmxErrorDebugSessionProtocolFailure = -209912

const DAQmxErrorDebugSessionTransportFailure = -209911

const DAQmxErrorDebugSessionTransportTimedOut = -209910

const DAQmxErrorDebugSessionTransportConnectionLost = -209909

const DAQmxErrorDebugSessionTransportEndpointUnreachable = -209908

const DAQmxErrorDebugSessionTransportEndpointNotFound = -209907

const DAQmxErrorDebugSessionTransportOperationAborted = -209906

const DAQmxError58WPowerAndCoolingChassisRequired = -209905

const DAQmxErrorIDPinNoEEPROM = -209904

const DAQmxErrorIDPinNameInvalid = -209903

const DAQmxErrorIDPinDataWriteError = -209902

const DAQmxErrorIDPinUnsupportedFormatCode = -209901

const DAQmxErrorIDPinDataTooLarge = -209900

const DAQmxErrorIDPinUnsupportedFamilyCode = -209899

const DAQmxErrorPropertyNotSpecdForEntirePort = -209898

const DAQmxErrorCannotSetPropertyWhenDAQmxTaskRunning = -209897

const DAQmxErrorAttrNotSupportedUsePhysicalChannelProperty = -209896

const DAQmxErrorAICalculatedPowerMinMaxAttrNotSupported = -209895

const DAQmxErrorAIMinMaxAttrWriteNotSupportedForCalcPower = -209894

const DAQmxErrorPowerVoltageAndCurrentConfigurationMismatch = -209893

const DAQmxErrorVoltageAndCurrentChannelsNotSameDevice = -209892

const DAQmxErrorVoltageAndCurrentChannelCountMismatch = -209891

const DAQmxErrorBreakpointModesInconsistent = -209890

const DAQmxErrorNeedsUsbSuperSpeed = -209889

const DAQmxErrorRemoteSense = -209888

const DAQmxErrorOverTemperatureProtectionActivated = -209887

const DAQmxErrorMultiTaskCfgSampRateNotSupportedWithPropSet = -209886

const DAQmxErrorMultiTaskCfgSampRateConflictingProp = -209885

const DAQmxErrorNoCommonSampRateFoundNoRepeatSamps = -209884

const DAQmxErrorNoCommonSampRateFound = -209883

const DAQmxErrorMultiTaskCfgDoesNotSupportMultiDevTask = -209882

const DAQmxErrorMultiTaskSampRateCfgNotSupported = -209881

const DAQmxErrorDebugSessionNotAllowedTimingSourceRegistered = -209880

const DAQmxErrorDebugSessionNotAllowedWhenLogging = -209879

const DAQmxErrorDebugSessionNotAllowedEventRegistered = -209878

const DAQmxErrorInvalidTargetTaskForDebugSession = -209877

const DAQmxErrorFunctionNotSupportedForDevice = -209876

const DAQmxErrorMultipleTargetTasksFoundForDebugSession = -209875

const DAQmxErrorTargetTaskNotFoundForDebugSession = -209874

const DAQmxErrorOperationNotSupportedInDebugSession = -209873

const DAQmxErrorOperationNotPermittedInMonitorModeForDebugSession = -209872

const DAQmxErrorGetActiveDevPrptyFailedDueToDifftVals = -209871

const DAQmxErrorTaskAlreadyRegisteredATimingSource = -209870

const DAQmxErrorFilterNotSupportedOnHWRev = -209869

const DAQmxErrorSensorPowerSupplyVoltageLevel = -209868

const DAQmxErrorSensorPowerSupply = -209867

const DAQmxErrorInvalidScanlist = -209866

const DAQmxErrorTimeResourceCannotBeRouted = -209865

const DAQmxErrorInvalidResetDelayRequested = -209864

const DAQmxErrorExceededTotalTimetriggersAvailable = -209863

const DAQmxErrorExceededTotalTimestampsAvailable = -209862

const DAQmxErrorNoSynchronizationProtocolRunning = -209861

const DAQmxErrorConflictingCoherencyRequirements = -209860

const DAQmxErrorNoSharedTimescale = -209859

const DAQmxErrorInvalidFieldDAQBankName = -209858

const DAQmxErrorDeviceDoesNotSupportHWTSP = -209857

const DAQmxErrorBankTypeDoesNotMatchBankTypeInDestination = -209856

const DAQmxErrorInvalidFieldDAQBankNumberSpecd = -209855

const DAQmxErrorUnsupportedSimulatedBankForSimulatedFieldDAQ = -209854

const DAQmxErrorFieldDAQBankSimMustMatchFieldDAQSim = -209853

const DAQmxErrorDevNoLongerSupportedWithinDAQmxAPI = -209852

const DAQmxErrorTimingEngineDoesNotSupportOnBoardMemory = -209851

const DAQmxErrorDuplicateTaskCrossProject = -209850

const DAQmxErrorTimeStartTriggerBeforeArmStartTrigger = -209849

const DAQmxErrorTimeTriggerCannotBeSet = -209848

const DAQmxErrorInvalidTriggerWindowValue = -209847

const DAQmxErrorCannotQueryPropertyBeforeOrDuringAcquisition = -209846

const DAQmxErrorSampleClockTimebaseNotSupported = -209845

const DAQmxErrorTimestampNotYetReceived = -209844

const DAQmxErrorTimeTriggerNotSupported = -209843

const DAQmxErrorTimestampNotEnabled = -209842

const DAQmxErrorTimeTriggersInconsistent = -209841

const DAQmxErrorTriggerConfiguredIsInThePast = -209840

const DAQmxErrorTriggerConfiguredIsTooFarFromCurrentTime = -209839

const DAQmxErrorSynchronizationLockLost = -209838

const DAQmxErrorInconsistentTimescales = -209837

const DAQmxErrorCannotSynchronizeDevices = -209836

const DAQmxErrorAssociatedChansHaveAttributeConflictWithMultipleMaxMinRanges = -209835

const DAQmxErrorSampleRateNumChansOrAttributeValues = -209834

const DAQmxErrorWaitForValidTimestampNotSupported = -209833

const DAQmxErrorTrigWinTimeoutExpired = -209832

const DAQmxErrorInvalidTriggerCfgForDevice = -209831

const DAQmxErrorInvalidDataTransferMechanismForDevice = -209830

const DAQmxErrorInputFIFOOverflow3 = -209829

const DAQmxErrorTooManyDevicesForAnalogMultiEdgeTrigCDAQ = -209828

const DAQmxErrorTooManyTriggersTypesSpecifiedInTask = -209827

const DAQmxErrorMismatchedMultiTriggerConfigValues = -209826

const DAQmxErrorInconsistentAODACRangeAcrossTasks = -209825

const DAQmxErrorInconsistentDTToWrite = -209824

const DAQmxErrorFunctionObsolete = -209823

const DAQmxErrorNegativeDurationNotSupported = -209822

const DAQmxErrorDurationTooSmall = -209821

const DAQmxErrorDurationTooLong = -209820

const DAQmxErrorDurationBasedNotSupportedForSpecifiedTimingMode = -209819

const DAQmxErrorInvalidLEDState = -209818

const DAQmxErrorWatchdogStatesNotUniform = -209817

const DAQmxErrorSelfTestFailedPowerSupplyOutOfTolerance = -209816

const DAQmxErrorHWTSPMultiSampleWrite = -209815

const DAQmxErrorOnboardRegenExceedsChannelLimit = -209814

const DAQmxErrorWatchdogChannelExpirationStateNotSpecified = -209813

const DAQmxErrorInvalidShuntSourceForCalibration = -209812

const DAQmxErrorInvalidShuntSelectForCalibration = -209811

const DAQmxErrorInvalidShuntCalibrationConfiguration = -209810

const DAQmxErrorBufferedOperationsNotSupportedOnChannelStandalone = -209809

const DAQmxErrorFeatureNotAvailableOnAccessory = -209808

const DAQmxErrorInconsistentThreshVoltageAcrossTerminals = -209807

const DAQmxErrorDAQmxIsNotInstalledOnTarget = -209806

const DAQmxErrorCOCannotKeepUpInHWTimedSinglePoint = -209805

const DAQmxErrorWaitForNextSampClkDetected3OrMoreSampClks = -209803

const DAQmxErrorWaitForNextSampClkDetectedMissedSampClk = -209802

const DAQmxErrorWriteNotCompleteBeforeSampClk = -209801

const DAQmxErrorReadNotCompleteBeforeSampClk = -209800

const DAQmxErrorInconsistentDigitalFilteringAcrossTerminals = -201510

const DAQmxErrorInconsistentPullUpCfgAcrossTerminals = -201509

const DAQmxErrorInconsistentTermCfgAcrossTerminals = -201508

const DAQmxErrorVCXODCMBecameUnlocked = -201507

const DAQmxErrorPLLDACUpdateFailed = -201506

const DAQmxErrorNoCabledDevice = -201505

const DAQmxErrorLostRefClk = -201504

const DAQmxErrorCantUseAITimingEngineWithCounters = -201503

const DAQmxErrorDACOffsetValNotSet = -201502

const DAQmxErrorCalAdjustRefValOutOfRange = -201501

const DAQmxErrorChansForCalAdjustMustPerformSetContext = -201500

const DAQmxErrorGetCalDataInvalidForCalMode = -201499

const DAQmxErrorNoIEPEWithACNotAllowed = -201498

const DAQmxErrorSetupCalNeededBeforeGetCalDataPoints = -201497

const DAQmxErrorVoltageNotCalibrated = -201496

const DAQmxErrorMissingRangeForCalibration = -201495

const DAQmxErrorMultipleChansNotSupportedDuringCalAdjust = -201494

const DAQmxErrorShuntCalFailedOutOfRange = -201493

const DAQmxErrorOperationNotSupportedOnSimulatedDevice = -201492

const DAQmxErrorFirmwareVersionSameAsInstalledVersion = -201491

const DAQmxErrorFirmwareVersionOlderThanInstalledVersion = -201490

const DAQmxErrorFirmwareUpdateInvalidState = -201489

const DAQmxErrorFirmwareUpdateInvalidID = -201488

const DAQmxErrorFirmwareUpdateAutomaticManagementEnabled = -201487

const DAQmxErrorSetupCalibrationNotCalled = -201486

const DAQmxErrorCalMeasuredDataSizeVsActualDataSizeMismatch = -201485

const DAQmxErrorCDAQMissingDSAMasterForChanExpansion = -201484

const DAQmxErrorCDAQMasterNotFoundForChanExpansion = -201483

const DAQmxErrorAllChansShouldBeProvidedForCalibration = -201482

const DAQmxErrorMustSpecifyExpirationStateForAllLinesInRange = -201481

const DAQmxErrorOpenSessionExists = -201480

const DAQmxErrorCannotQueryTerminalForSWArmStart = -201479

const DAQmxErrorChassisWatchdogTimerExpired = -201478

const DAQmxErrorCantReserveWatchdogTaskWhileOtherTasksReserved = -201477

const DAQmxErrorCantReserveTaskWhileWatchdogTaskReserving = -201476

const DAQmxErrorAuxPowerSourceRequired = -201475

const DAQmxErrorDeviceNotSupportedOnLocalSystem = -201474

const DAQmxErrorOneTimestampChannelRequiredForCombinedNavigationRead = -201472

const DAQmxErrorMultDevsMultPhysChans = -201471

const DAQmxErrorInvalidCalAdjustmentPointValues = -201470

const DAQmxErrorDifferentDigitizerFromCommunicator = -201469

const DAQmxErrorCDAQSyncMasterClockNotPresent = -201468

const DAQmxErrorAssociatedChansHaveConflictingProps = -201467

const DAQmxErrorAutoConfigBetweenMultipleDeviceStatesInvalid = -201466

const DAQmxErrorAutoConfigOfOfflineDevicesInvalid = -201465

const DAQmxErrorExternalFIFOFault = -201464

const DAQmxErrorConnectionsNotReciprocal = -201463

const DAQmxErrorInvalidOutputToInputCDAQSyncConnection = -201462

const DAQmxErrorReferenceClockNotPresent = -201461

const DAQmxErrorBlankStringExpansionFoundNoSupportedCDAQSyncConnectionDevices = -201460

const DAQmxErrorNoDevicesSupportCDAQSyncConnections = -201459

const DAQmxErrorInvalidCDAQSyncTimeoutValue = -201458

const DAQmxErrorCDAQSyncConnectionToSamePort = -201457

const DAQmxErrorDevsWithoutCommonSyncConnectionStrategy = -201456

const DAQmxErrorNoCDAQSyncBetweenPhysAndSimulatedDevs = -201455

const DAQmxErrorUnableToContainCards = -201454

const DAQmxErrorFindDisconnectedBetweenPhysAndSimDeviceStatesInvalid = -201453

const DAQmxErrorOperationAborted = -201452

const DAQmxErrorTwoPortsRequired = -201451

const DAQmxErrorDeviceDoesNotSupportCDAQSyncConnections = -201450

const DAQmxErrorInvalidcDAQSyncPortConnectionFormat = -201449

const DAQmxErrorRosetteMeasurementsNotSpecified = -201448

const DAQmxErrorInvalidNumOfPhysChansForDeltaRosette = -201447

const DAQmxErrorInvalidNumOfPhysChansForTeeRosette = -201446

const DAQmxErrorRosetteStrainChanNamesNeeded = -201445

const DAQmxErrorMultideviceWithOnDemandTiming = -201444

const DAQmxErrorFREQOUTCannotProduceDesiredFrequency3 = -201443

const DAQmxErrorTwoEdgeSeparationSameTerminalSameEdge = -201442

const DAQmxErrorDontMixSyncPulseAndSampClkTimebaseOn449x = -201441

const DAQmxErrorNeitherRefClkNorSampClkTimebaseConfiguredForDSASync = -201440

const DAQmxErrorRetriggeringFiniteCONotAllowed = -201439

const DAQmxErrorDeviceRebootedFromWDTTimeout = -201438

const DAQmxErrorTimeoutValueExceedsMaximum = -201437

const DAQmxErrorSharingDifferentWireModes = -201436

const DAQmxErrorCantPrimeWithEmptyBuffer = -201435

const DAQmxErrorConfigFailedBecauseWatchdogExpired = -201434

const DAQmxErrorWriteFailedBecauseWatchdogChangedLineDirection = -201433

const DAQmxErrorMultipleSubsytemCalibration = -201432

const DAQmxErrorIncorrectChannelForOffsetAdjustment = -201431

const DAQmxErrorInvalidNumRefVoltagesToWrite = -201430

const DAQmxErrorStartTrigDelayWithDSAModule = -201429

const DAQmxErrorMoreThanOneSyncPulseDetected = -201428

const DAQmxErrorDevNotSupportedWithinDAQmxAPI = -201427

const DAQmxErrorDevsWithoutSyncStrategies = -201426

const DAQmxErrorDevsWithoutCommonSyncStrategy = -201425

const DAQmxErrorSyncStrategiesCannotSync = -201424

const DAQmxErrorChassisCommunicationInterrupted = -201423

const DAQmxErrorUnknownCardPowerProfileInCarrier = -201422

const DAQmxErrorAttrNotSupportedOnAccessory = -201421

const DAQmxErrorNetworkDeviceReservedByAnotherHost = -201420

const DAQmxErrorIncorrectFirmwareFileUploaded = -201419

const DAQmxErrorInvalidFirmwareFileUploaded = -201418

const DAQmxErrorInTimerTimeoutOnArm = -201417

const DAQmxErrorCantExceedSlotRelayDriveLimit = -201416

const DAQmxErrorModuleUnsupportedFor9163 = -201415

const DAQmxErrorConnectionsNotSupported = -201414

const DAQmxErrorAccessoryNotPresent = -201413

const DAQmxErrorSpecifiedAccessoryChannelsNotPresentOnDevice = -201412

const DAQmxErrorConnectionsNotSupportedOnAccessory = -201411

const DAQmxErrorRateTooFastForHWTSP = -201410

const DAQmxErrorDelayFromSampleClockOutOfRangeForHWTSP = -201409

const DAQmxErrorAveragingWhenNotInternalHWTSP = -201408

const DAQmxErrorAttributeNotSupportedUnlessHWTSP = -201407

const DAQmxErrorFiveVoltDetectFailed = -201406

const DAQmxErrorAnalogBusStateInconsistent = -201405

const DAQmxErrorCardDetectedDoesNotMatchExpectedCard = -201404

const DAQmxErrorLoggingStartNewFileNotCalled = -201403

const DAQmxErrorLoggingSampsPerFileNotDivisible = -201402

const DAQmxErrorRetrievingNetworkDeviceProperties = -201401

const DAQmxErrorFilePreallocationFailed = -201400

const DAQmxErrorModuleMismatchInSameTimedTask = -201399

const DAQmxErrorInvalidAttributeValuePossiblyDueToOtherAttributeValues = -201398

const DAQmxErrorChangeDetectionStoppedToPreventDeviceHang = -201397

const DAQmxErrorFilterDelayRemovalNotPosssibleWithAnalogTrigger = -201396

const DAQmxErrorNonbufferedOrNoChannels = -201395

const DAQmxErrorTristateLogicLevelNotSpecdForEntirePort = -201394

const DAQmxErrorTristateLogicLevelNotSupportedOnDigOutChan = -201393

const DAQmxErrorTristateLogicLevelNotSupported = -201392

const DAQmxErrorIncompleteGainAndCouplingCalAdjustment = -201391

const DAQmxErrorNetworkStatusConnectionLost = -201390

const DAQmxErrorModuleChangeDuringConnectionLoss = -201389

const DAQmxErrorNetworkDeviceNotReservedByHost = -201388

const DAQmxErrorDuplicateCalibrationAdjustmentInput = -201387

const DAQmxErrorSelfCalFailedContactTechSupport = -201386

const DAQmxErrorSelfCalFailedToConverge = -201385

const DAQmxErrorUnsupportedSimulatedModuleForSimulatedChassis = -201384

const DAQmxErrorLoggingWriteSizeTooBig = -201383

const DAQmxErrorLoggingWriteSizeNotDivisible = -201382

const DAQmxErrorMyDAQPowerRailFault = -201381

const DAQmxErrorDeviceDoesNotSupportThisOperation = -201380

const DAQmxErrorNetworkDevicesNotSupportedOnThisPlatform = -201379

const DAQmxErrorUnknownFirmwareVersion = -201378

const DAQmxErrorFirmwareIsUpdating = -201377

const DAQmxErrorAccessoryEEPROMIsCorrupt = -201376

const DAQmxErrorThrmcplLeadOffsetNullingCalNotSupported = -201375

const DAQmxErrorSelfCalFailedTryExtCal = -201374

const DAQmxErrorOutputP2PNotSupportedWithMultithreadedScripts = -201373

const DAQmxErrorThrmcplCalibrationChannelsOpen = -201372

const DAQmxErrorMDNSServiceInstanceAlreadyInUse = -201371

const DAQmxErrorIPAddressAlreadyInUse = -201370

const DAQmxErrorHostnameAlreadyInUse = -201369

const DAQmxErrorInvalidNumberOfCalAdjustmentPoints = -201368

const DAQmxErrorFilterOrDigitalSyncInternalSignal = -201367

const DAQmxErrorBadDDSSource = -201366

const DAQmxErrorOnboardRegenWithMoreThan16Channels = -201365

const DAQmxErrorTriggerTooFast = -201364

const DAQmxErrorMinMaxOutsideTableRange = -201363

const DAQmxErrorChannelExpansionWithInvalidAnalogTriggerDevice = -201362

const DAQmxErrorSyncPulseSrcInvalidForTask = -201361

const DAQmxErrorInvalidCarrierSlotNumberSpecd = -201360

const DAQmxErrorCardsMustBeInSameCarrier = -201359

const DAQmxErrorCardDevCarrierSimMustMatch = -201358

const DAQmxErrorDevMustHaveAtLeastOneCard = -201357

const DAQmxErrorCardTopologyError = -201356

const DAQmxErrorExceededCarrierPowerLimit = -201355

const DAQmxErrorCardsIncompatible = -201354

const DAQmxErrorAnalogBusNotValid = -201353

const DAQmxErrorReservationConflict = -201352

const DAQmxErrorMemMappedOnDemandNotSupported = -201351

const DAQmxErrorSlaveWithNoStartTriggerConfigured = -201350

const DAQmxErrorChannelExpansionWithDifferentTriggerDevices = -201349

const DAQmxErrorCounterSyncAndRetriggered = -201348

const DAQmxErrorNoExternalSyncPulseDetected = -201347

const DAQmxErrorSlaveAndNoExternalSyncPulse = -201346

const DAQmxErrorCustomTimingRequiredForAttribute = -201345

const DAQmxErrorCustomTimingModeNotSet = -201344

const DAQmxErrorAccessoryPowerTripped = -201343

const DAQmxErrorUnsupportedAccessory = -201342

const DAQmxErrorInvalidAccessoryChange = -201341

const DAQmxErrorFirmwareRequiresUpgrade = -201340

const DAQmxErrorFastExternalTimebaseNotSupportedForDevice = -201339

const DAQmxErrorInvalidShuntLocationForCalibration = -201338

const DAQmxErrorDeviceNameTooLong = -201337

const DAQmxErrorBridgeScalesUnsupported = -201336

const DAQmxErrorMismatchedElecPhysValues = -201335

const DAQmxErrorLinearRequiresUniquePoints = -201334

const DAQmxErrorMissingRequiredScalingParameter = -201333

const DAQmxErrorLoggingNotSupportOnOutputTasks = -201332

const DAQmxErrorMemoryMappedHardwareTimedNonBufferedUnsupported = -201331

const DAQmxErrorCannotUpdatePulseTrainWithAutoIncrementEnabled = -201330

const DAQmxErrorHWTimedSinglePointAndDataXferNotDMA = -201329

const DAQmxErrorSCCSecondStageEmpty = -201328

const DAQmxErrorSCCInvalidDualStageCombo = -201327

const DAQmxErrorSCCInvalidSecondStage = -201326

const DAQmxErrorSCCInvalidFirstStage = -201325

const DAQmxErrorCounterMultipleSampleClockedChannels = -201324

const DAQmxError2CounterMeasurementModeAndSampleClocked = -201323

const DAQmxErrorCantHaveBothMemMappedAndNonMemMappedTasks = -201322

const DAQmxErrorMemMappedDataReadByAnotherProcess = -201321

const DAQmxErrorRetriggeringInvalidForGivenSettings = -201320

const DAQmxErrorAIOverrun = -201319

const DAQmxErrorCOOverrun = -201318

const DAQmxErrorCounterMultipleBufferedChannels = -201317

const DAQmxErrorInvalidTimebaseForCOHWTSP = -201316

const DAQmxErrorWriteBeforeEvent = -201315

const DAQmxErrorCIOverrun = -201314

const DAQmxErrorCounterNonResponsiveAndReset = -201313

const DAQmxErrorMeasTypeOrChannelNotSupportedForLogging = -201312

const DAQmxErrorFileAlreadyOpenedForWrite = -201311

const DAQmxErrorTdmsNotFound = -201310

const DAQmxErrorGenericFileIO = -201309

const DAQmxErrorFiniteSTCCounterNotSupportedForLogging = -201308

const DAQmxErrorMeasurementTypeNotSupportedForLogging = -201307

const DAQmxErrorFileAlreadyOpened = -201306

const DAQmxErrorDiskFull = -201305

const DAQmxErrorFilePathInvalid = -201304

const DAQmxErrorFileVersionMismatch = -201303

const DAQmxErrorFileWriteProtected = -201302

const DAQmxErrorReadNotSupportedForLoggingMode = -201301

const DAQmxErrorAttributeNotSupportedWhenLogging = -201300

const DAQmxErrorLoggingModeNotSupportedNonBuffered = -201299

const DAQmxErrorPropertyNotSupportedWithConflictingProperty = -201298

const DAQmxErrorParallelSSHOnConnector1 = -201297

const DAQmxErrorCOOnlyImplicitSampleTimingTypeSupported = -201296

const DAQmxErrorCalibrationFailedAOOutOfRange = -201295

const DAQmxErrorCalibrationFailedAIOutOfRange = -201294

const DAQmxErrorCalPWMLinearityFailed = -201293

const DAQmxErrorOverrunUnderflowConfigurationCombo = -201292

const DAQmxErrorCannotWriteToFiniteCOTask = -201291

const DAQmxErrorNetworkDAQInvalidWEPKeyLength = -201290

const DAQmxErrorCalInputsShortedNotSupported = -201289

const DAQmxErrorCannotSetPropertyWhenTaskIsReserved = -201288

const DAQmxErrorMinus12VFuseBlown = -201287

const DAQmxErrorPlus12VFuseBlown = -201286

const DAQmxErrorPlus5VFuseBlown = -201285

const DAQmxErrorPlus3VFuseBlown = -201284

const DAQmxErrorDeviceSerialPortError = -201283

const DAQmxErrorPowerUpStateMachineNotDone = -201282

const DAQmxErrorTooManyTriggersSpecifiedInTask = -201281

const DAQmxErrorVerticalOffsetNotSupportedOnDevice = -201280

const DAQmxErrorInvalidCouplingForMeasurementType = -201279

const DAQmxErrorDigitalLineUpdateTooFastForDevice = -201278

const DAQmxErrorCertificateIsTooBigToTransfer = -201277

const DAQmxErrorOnlyPEMOrDERCertiticatesAccepted = -201276

const DAQmxErrorCalCouplingNotSupported = -201275

const DAQmxErrorDeviceNotSupportedIn64Bit = -201274

const DAQmxErrorNetworkDeviceInUse = -201273

const DAQmxErrorInvalidIPv4AddressFormat = -201272

const DAQmxErrorNetworkProductTypeMismatch = -201271

const DAQmxErrorOnlyPEMCertificatesAccepted = -201270

const DAQmxErrorCalibrationRequiresPrototypingBoardEnabled = -201269

const DAQmxErrorAllCurrentLimitingResourcesAlreadyTaken = -201268

const DAQmxErrorUserDefInfoStringBadLength = -201267

const DAQmxErrorPropertyNotFound = -201266

const DAQmxErrorOverVoltageProtectionActivated = -201265

const DAQmxErrorScaledIQWaveformTooLarge = -201264

const DAQmxErrorFirmwareFailedToDownload = -201263

const DAQmxErrorPropertyNotSupportedForBusType = -201262

const DAQmxErrorChangeRateWhileRunningCouldNotBeCompleted = -201261

const DAQmxErrorCannotQueryManualControlAttribute = -201260

const DAQmxErrorInvalidNetworkConfiguration = -201259

const DAQmxErrorInvalidWirelessConfiguration = -201258

const DAQmxErrorInvalidWirelessCountryCode = -201257

const DAQmxErrorInvalidWirelessChannel = -201256

const DAQmxErrorNetworkEEPROMHasChanged = -201255

const DAQmxErrorNetworkSerialNumberMismatch = -201254

const DAQmxErrorNetworkStatusDown = -201253

const DAQmxErrorNetworkTargetUnreachable = -201252

const DAQmxErrorNetworkTargetNotFound = -201251

const DAQmxErrorNetworkStatusTimedOut = -201250

const DAQmxErrorInvalidWirelessSecuritySelection = -201249

const DAQmxErrorNetworkDeviceConfigurationLocked = -201248

const DAQmxErrorNetworkDAQDeviceNotSupported = -201247

const DAQmxErrorNetworkDAQCannotCreateEmptySleeve = -201246

const DAQmxErrorUserDefInfoStringTooLong = -201245

const DAQmxErrorModuleTypeDoesNotMatchModuleTypeInDestination = -201244

const DAQmxErrorInvalidTEDSInterfaceAddress = -201243

const DAQmxErrorDevDoesNotSupportSCXIComm = -201242

const DAQmxErrorSCXICommDevConnector0MustBeCabledToModule = -201241

const DAQmxErrorSCXIModuleDoesNotSupportDigitizationMode = -201240

const DAQmxErrorDevDoesNotSupportMultiplexedSCXIDigitizationMode = -201239

const DAQmxErrorDevOrDevPhysChanDoesNotSupportSCXIDigitization = -201238

const DAQmxErrorInvalidPhysChanName = -201237

const DAQmxErrorSCXIChassisCommModeInvalid = -201236

const DAQmxErrorRequiredDependencyNotFound = -201235

const DAQmxErrorInvalidStorage = -201234

const DAQmxErrorInvalidObject = -201233

const DAQmxErrorStorageAlteredPriorToSave = -201232

const DAQmxErrorTaskDoesNotReferenceLocalChannel = -201231

const DAQmxErrorReferencedDevSimMustMatchTarget = -201230

const DAQmxErrorProgrammedIOFailsBecauseOfWatchdogTimer = -201229

const DAQmxErrorWatchdogTimerFailsBecauseOfProgrammedIO = -201228

const DAQmxErrorCantUseThisTimingEngineWithAPort = -201227

const DAQmxErrorProgrammedIOConflict = -201226

const DAQmxErrorChangeDetectionIncompatibleWithProgrammedIO = -201225

const DAQmxErrorTristateNotEnoughLines = -201224

const DAQmxErrorTristateConflict = -201223

const DAQmxErrorGenerateOrFiniteWaitExpectedBeforeBreakBlock = -201222

const DAQmxErrorBreakBlockNotAllowedInLoop = -201221

const DAQmxErrorClearTriggerNotAllowedInBreakBlock = -201220

const DAQmxErrorNestingNotAllowedInBreakBlock = -201219

const DAQmxErrorIfElseBlockNotAllowedInBreakBlock = -201218

const DAQmxErrorRepeatUntilTriggerLoopNotAllowedInBreakBlock = -201217

const DAQmxErrorWaitUntilTriggerNotAllowedInBreakBlock = -201216

const DAQmxErrorMarkerPosInvalidInBreakBlock = -201215

const DAQmxErrorInvalidWaitDurationInBreakBlock = -201214

const DAQmxErrorInvalidSubsetLengthInBreakBlock = -201213

const DAQmxErrorInvalidWaveformLengthInBreakBlock = -201212

const DAQmxErrorInvalidWaitDurationBeforeBreakBlock = -201211

const DAQmxErrorInvalidSubsetLengthBeforeBreakBlock = -201210

const DAQmxErrorInvalidWaveformLengthBeforeBreakBlock = -201209

const DAQmxErrorSampleRateTooHighForADCTimingMode = -201208

const DAQmxErrorActiveDevNotSupportedWithMultiDevTask = -201207

const DAQmxErrorRealDevAndSimDevNotSupportedInSameTask = -201206

const DAQmxErrorRTSISimMustMatchDevSim = -201205

const DAQmxErrorBridgeShuntCaNotSupported = -201204

const DAQmxErrorStrainShuntCaNotSupported = -201203

const DAQmxErrorGainTooLargeForGainCalConst = -201202

const DAQmxErrorOffsetTooLargeForOffsetCalConst = -201201

const DAQmxErrorElvisPrototypingBoardRemoved = -201200

const DAQmxErrorElvis2PowerRailFault = -201199

const DAQmxErrorElvis2PhysicalChansFault = -201198

const DAQmxErrorElvis2PhysicalChansThermalEvent = -201197

const DAQmxErrorRXBitErrorRateLimitExceeded = -201196

const DAQmxErrorPHYBitErrorRateLimitExceeded = -201195

const DAQmxErrorTwoPartAttributeCalledOutOfOrder = -201194

const DAQmxErrorInvalidSCXIChassisAddress = -201193

const DAQmxErrorCouldNotConnectToRemoteMXS = -201192

const DAQmxErrorExcitationStateRequiredForAttributes = -201191

const DAQmxErrorDeviceNotUsableUntilUSBReplug = -201190

const DAQmxErrorInputFIFOOverflowDuringCalibrationOnFullSpeedUSB = -201189

const DAQmxErrorInputFIFOOverflowDuringCalibration = -201188

const DAQmxErrorCJCChanConflictsWithNonThermocoupleChan = -201187

const DAQmxErrorCommDeviceForPXIBackplaneNotInRightmostSlot = -201186

const DAQmxErrorCommDeviceForPXIBackplaneNotInSameChassis = -201185

const DAQmxErrorCommDeviceForPXIBackplaneNotPXI = -201184

const DAQmxErrorInvalidCalExcitFrequency = -201183

const DAQmxErrorInvalidCalExcitVoltage = -201182

const DAQmxErrorInvalidAIInputSrc = -201181

const DAQmxErrorInvalidCalInputRef = -201180

const DAQmxErrordBReferenceValueNotGreaterThanZero = -201179

const DAQmxErrorSampleClockRateIsTooFastForSampleClockTiming = -201178

const DAQmxErrorDeviceNotUsableUntilColdStart = -201177

const DAQmxErrorSampleClockRateIsTooFastForBurstTiming = -201176

const DAQmxErrorDevImportFailedAssociatedResourceIDsNotSupported = -201175

const DAQmxErrorSCXI1600ImportNotSupported = -201174

const DAQmxErrorPowerSupplyConfigurationFailed = -201173

const DAQmxErrorIEPEWithDCNotAllowed = -201172

const DAQmxErrorMinTempForThermocoupleTypeOutsideAccuracyForPolyScaling = -201171

const DAQmxErrorDevImportFailedNoDeviceToOverwriteAndSimulationNotSupported = -201170

const DAQmxErrorDevImportFailedDeviceNotSupportedOnDestination = -201169

const DAQmxErrorFirmwareIsTooOld = -201168

const DAQmxErrorFirmwareCouldntUpdate = -201167

const DAQmxErrorFirmwareIsCorrupt = -201166

const DAQmxErrorFirmwareTooNew = -201165

const DAQmxErrorSampClockCannotBeExportedFromExternalSampClockSrc = -201164

const DAQmxErrorPhysChanReservedForInputWhenDesiredForOutput = -201163

const DAQmxErrorPhysChanReservedForOutputWhenDesiredForInput = -201162

const DAQmxErrorSpecifiedCDAQSlotNotEmpty = -201161

const DAQmxErrorDeviceDoesNotSupportSimulation = -201160

const DAQmxErrorInvalidCDAQSlotNumberSpecd = -201159

const DAQmxErrorCSeriesModSimMustMatchCDAQChassisSim = -201158

const DAQmxErrorSCCCabledDevMustNotBeSimWhenSCCCarrierIsNotSim = -201157

const DAQmxErrorSCCModSimMustMatchSCCCarrierSim = -201156

const DAQmxErrorSCXIModuleDoesNotSupportSimulation = -201155

const DAQmxErrorSCXICableDevMustNotBeSimWhenModIsNotSim = -201154

const DAQmxErrorSCXIDigitizerSimMustNotBeSimWhenModIsNotSim = -201153

const DAQmxErrorSCXIModSimMustMatchSCXIChassisSim = -201152

const DAQmxErrorSimPXIDevReqSlotAndChassisSpecd = -201151

const DAQmxErrorSimDevConflictWithRealDev = -201150

const DAQmxErrorInsufficientDataForCalibration = -201149

const DAQmxErrorTriggerChannelMustBeEnabled = -201148

const DAQmxErrorCalibrationDataConflictCouldNotBeResolved = -201147

const DAQmxErrorSoftwareTooNewForSelfCalibrationData = -201146

const DAQmxErrorSoftwareTooNewForExtCalibrationData = -201145

const DAQmxErrorSelfCalibrationDataTooNewForSoftware = -201144

const DAQmxErrorExtCalibrationDataTooNewForSoftware = -201143

const DAQmxErrorSoftwareTooNewForEEPROM = -201142

const DAQmxErrorEEPROMTooNewForSoftware = -201141

const DAQmxErrorSoftwareTooNewForHardware = -201140

const DAQmxErrorHardwareTooNewForSoftware = -201139

const DAQmxErrorTaskCannotRestartFirstSampNotAvailToGenerate = -201138

const DAQmxErrorOnlyUseStartTrigSrcPrptyWithDevDataLines = -201137

const DAQmxErrorOnlyUsePauseTrigSrcPrptyWithDevDataLines = -201136

const DAQmxErrorOnlyUseRefTrigSrcPrptyWithDevDataLines = -201135

const DAQmxErrorPauseTrigDigPatternSizeDoesNotMatchSrcSize = -201134

const DAQmxErrorLineConflictCDAQ = -201133

const DAQmxErrorCannotWriteBeyondFinalFiniteSample = -201132

const DAQmxErrorRefAndStartTriggerSrcCantBeSame = -201131

const DAQmxErrorMemMappingIncompatibleWithPhysChansInTask = -201130

const DAQmxErrorOutputDriveTypeMemMappingConflict = -201129

const DAQmxErrorCAPIDeviceIndexInvalid = -201128

const DAQmxErrorRatiometricDevicesMustUseExcitationForScaling = -201127

const DAQmxErrorPropertyRequiresPerDeviceCfg = -201126

const DAQmxErrorAICouplingAndAIInputSourceConflict = -201125

const DAQmxErrorOnlyOneTaskCanPerformDOMemoryMappingAtATime = -201124

const DAQmxErrorTooManyChansForAnalogRefTrigCDAQ = -201123

const DAQmxErrorSpecdPropertyValueIsIncompatibleWithSampleTimingType = -201122

const DAQmxErrorCPUNotSupportedRequireSSE = -201121

const DAQmxErrorSpecdPropertyValueIsIncompatibleWithSampleTimingResponseMode = -201120

const DAQmxErrorConflictingNextWriteIsLastAndRegenModeProperties = -201119

const DAQmxErrorMStudioOperationDoesNotSupportDeviceContext = -201118

const DAQmxErrorPropertyValueInChannelExpansionContextInvalid = -201117

const DAQmxErrorHWTimedNonBufferedAONotSupported = -201116

const DAQmxErrorWaveformLengthNotMultOfQuantum = -201115

const DAQmxErrorDSAExpansionMixedBoardsWrongOrderInPXIChassis = -201114

const DAQmxErrorPowerLevelTooLowForOOK = -201113

const DAQmxErrorDeviceComponentTestFailure = -201112

const DAQmxErrorUserDefinedWfmWithOOKUnsupported = -201111

const DAQmxErrorInvalidDigitalModulationUserDefinedWaveform = -201110

const DAQmxErrorBothRefInAndRefOutEnabled = -201109

const DAQmxErrorBothAnalogAndDigitalModulationEnabled = -201108

const DAQmxErrorBufferedOpsNotSupportedInSpecdSlotForCDAQ = -201107

const DAQmxErrorPhysChanNotSupportedInSpecdSlotForCDAQ = -201106

const DAQmxErrorResourceReservedWithConflictingSettings = -201105

const DAQmxErrorInconsistentAnalogTrigSettingsCDAQ = -201104

const DAQmxErrorTooManyChansForAnalogPauseTrigCDAQ = -201103

const DAQmxErrorAnalogTrigNotFirstInScanListCDAQ = -201102

const DAQmxErrorTooManyChansGivenTimingType = -201101

const DAQmxErrorSampClkTimebaseDivWithExtSampClk = -201100

const DAQmxErrorCantSaveTaskWithPerDeviceTimingProperties = -201099

const DAQmxErrorConflictingAutoZeroMode = -201098

const DAQmxErrorSampClkRateNotSupportedWithEAREnabled = -201097

const DAQmxErrorSampClkTimebaseRateNotSpecd = -201096

const DAQmxErrorSessionCorruptedByDLLReload = -201095

const DAQmxErrorActiveDevNotSupportedWithChanExpansion = -201094

const DAQmxErrorSampClkRateInvalid = -201093

const DAQmxErrorExtSyncPulseSrcCannotBeExported = -201092

const DAQmxErrorSyncPulseMinDelayToStartNeededForExtSyncPulseSrc = -201091

const DAQmxErrorSyncPulseSrcInvalid = -201090

const DAQmxErrorSampClkTimebaseRateInvalid = -201089

const DAQmxErrorSampClkTimebaseSrcInvalid = -201088

const DAQmxErrorSampClkRateMustBeSpecd = -201087

const DAQmxErrorInvalidAttributeName = -201086

const DAQmxErrorCJCChanNameMustBeSetWhenCJCSrcIsScannableChan = -201085

const DAQmxErrorHiddenChanMissingInChansPropertyInCfgFile = -201084

const DAQmxErrorChanNamesNotSpecdInCfgFile = -201083

const DAQmxErrorDuplicateHiddenChanNamesInCfgFile = -201082

const DAQmxErrorDuplicateChanNameInCfgFile = -201081

const DAQmxErrorInvalidSCCModuleForSlotSpecd = -201080

const DAQmxErrorInvalidSCCSlotNumberSpecd = -201079

const DAQmxErrorInvalidSectionIdentifier = -201078

const DAQmxErrorInvalidSectionName = -201077

const DAQmxErrorDAQmxVersionNotSupported = -201076

const DAQmxErrorSWObjectsFoundInFile = -201075

const DAQmxErrorHWObjectsFoundInFile = -201074

const DAQmxErrorLocalChannelSpecdWithNoParentTask = -201073

const DAQmxErrorTaskReferencesMissingLocalChannel = -201072

const DAQmxErrorTaskReferencesLocalChannelFromOtherTask = -201071

const DAQmxErrorTaskMissingChannelProperty = -201070

const DAQmxErrorInvalidLocalChanName = -201069

const DAQmxErrorInvalidEscapeCharacterInString = -201068

const DAQmxErrorInvalidTableIdentifier = -201067

const DAQmxErrorValueFoundInInvalidColumn = -201066

const DAQmxErrorMissingStartOfTable = -201065

const DAQmxErrorFileMissingRequiredDAQmxHeader = -201064

const DAQmxErrorDeviceIDDoesNotMatch = -201063

const DAQmxErrorBufferedOperationsNotSupportedOnSelectedLines = -201062

const DAQmxErrorPropertyConflictsWithScale = -201061

const DAQmxErrorInvalidINIFileSyntax = -201060

const DAQmxErrorDeviceInfoFailedPXIChassisNotIdentified = -201059

const DAQmxErrorInvalidHWProductNumber = -201058

const DAQmxErrorInvalidHWProductType = -201057

const DAQmxErrorInvalidNumericFormatSpecd = -201056

const DAQmxErrorDuplicatePropertyInObject = -201055

const DAQmxErrorInvalidEnumValueSpecd = -201054

const DAQmxErrorTEDSSensorPhysicalChannelConflict = -201053

const DAQmxErrorTooManyPhysicalChansForTEDSInterfaceSpecd = -201052

const DAQmxErrorIncapableTEDSInterfaceControllingDeviceSpecd = -201051

const DAQmxErrorSCCCarrierSpecdIsMissing = -201050

const DAQmxErrorIncapableSCCDigitizingDeviceSpecd = -201049

const DAQmxErrorAccessorySettingNotApplicable = -201048

const DAQmxErrorDeviceAndConnectorSpecdAlreadyOccupied = -201047

const DAQmxErrorIllegalAccessoryTypeForDeviceSpecd = -201046

const DAQmxErrorInvalidDeviceConnectorNumberSpecd = -201045

const DAQmxErrorInvalidAccessoryName = -201044

const DAQmxErrorMoreThanOneMatchForSpecdDevice = -201043

const DAQmxErrorNoMatchForSpecdDevice = -201042

const DAQmxErrorProductTypeAndProductNumberConflict = -201041

const DAQmxErrorExtraPropertyDetectedInSpecdObject = -201040

const DAQmxErrorRequiredPropertyMissing = -201039

const DAQmxErrorCantSetAuthorForLocalChan = -201038

const DAQmxErrorInvalidTimeValue = -201037

const DAQmxErrorInvalidTimeFormat = -201036

const DAQmxErrorDigDevChansSpecdInModeOtherThanParallel = -201035

const DAQmxErrorCascadeDigitizationModeNotSupported = -201034

const DAQmxErrorSpecdSlotAlreadyOccupied = -201033

const DAQmxErrorInvalidSCXISlotNumberSpecd = -201032

const DAQmxErrorAddressAlreadyInUse = -201031

const DAQmxErrorSpecdDeviceDoesNotSupportRTSI = -201030

const DAQmxErrorSpecdDeviceIsAlreadyOnRTSIBus = -201029

const DAQmxErrorIdentifierInUse = -201028

const DAQmxErrorWaitForNextSampleClockOrReadDetected3OrMoreMissedSampClks = -201027

const DAQmxErrorHWTimedAndDataXferPIO = -201026

const DAQmxErrorNonBufferedAndHWTimed = -201025

const DAQmxErrorCTROutSampClkPeriodShorterThanGenPulseTrainPeriodPolled = -201024

const DAQmxErrorCTROutSampClkPeriodShorterThanGenPulseTrainPeriod2 = -201023

const DAQmxErrorCOCannotKeepUpInHWTimedSinglePointPolled = -201022

const DAQmxErrorWriteRecoveryCannotKeepUpInHWTimedSinglePoint = -201021

const DAQmxErrorNoChangeDetectionOnSelectedLineForDevice = -201020

const DAQmxErrorSMIOPauseTriggersNotSupportedWithChannelExpansion = -201019

const DAQmxErrorClockMasterForExternalClockNotLongestPipeline = -201018

const DAQmxErrorUnsupportedUnicodeByteOrderMarker = -201017

const DAQmxErrorTooManyInstructionsInLoopInScript = -201016

const DAQmxErrorPLLNotLocked = -201015

const DAQmxErrorIfElseBlockNotAllowedInFiniteRepeatLoopInScript = -201014

const DAQmxErrorIfElseBlockNotAllowedInConditionalRepeatLoopInScript = -201013

const DAQmxErrorClearIsLastInstructionInIfElseBlockInScript = -201012

const DAQmxErrorInvalidWaitDurationBeforeIfElseBlockInScript = -201011

const DAQmxErrorMarkerPosInvalidBeforeIfElseBlockInScript = -201010

const DAQmxErrorInvalidSubsetLengthBeforeIfElseBlockInScript = -201009

const DAQmxErrorInvalidWaveformLengthBeforeIfElseBlockInScript = -201008

const DAQmxErrorGenerateOrFiniteWaitInstructionExpectedBeforeIfElseBlockInScript = -201007

const DAQmxErrorCalPasswordNotSupported = -201006

const DAQmxErrorSetupCalNeededBeforeAdjustCal = -201005

const DAQmxErrorMultipleChansNotSupportedDuringCalSetup = -201004

const DAQmxErrorDevCannotBeAccessed = -201003

const DAQmxErrorSampClkRateDoesntMatchSampClkSrc = -201002

const DAQmxErrorSampClkRateNotSupportedWithEARDisabled = -201001

const DAQmxErrorLabVIEWVersionDoesntSupportDAQmxEvents = -201000

const DAQmxErrorCOReadyForNewValNotSupportedWithOnDemand = -200999

const DAQmxErrorCIHWTimedSinglePointNotSupportedForMeasType = -200998

const DAQmxErrorOnDemandNotSupportedWithHWTimedSinglePoint = -200997

const DAQmxErrorHWTimedSinglePointAndDataXferNotProgIO = -200996

const DAQmxErrorMemMapAndHWTimedSinglePoint = -200995

const DAQmxErrorCannotSetPropertyWhenHWTimedSinglePointTaskIsRunning = -200994

const DAQmxErrorCTROutSampClkPeriodShorterThanGenPulseTrainPeriod = -200993

const DAQmxErrorTooManyEventsGenerated = -200992

const DAQmxErrorMStudioCppRemoveEventsBeforeStop = -200991

const DAQmxErrorCAPICannotRegisterSyncEventsFromMultipleThreads = -200990

const DAQmxErrorReadWaitNextSampClkWaitMismatchTwo = -200989

const DAQmxErrorReadWaitNextSampClkWaitMismatchOne = -200988

const DAQmxErrorDAQmxSignalEventTypeNotSupportedByChanTypesOrDevicesInTask = -200987

const DAQmxErrorCannotUnregisterDAQmxSoftwareEventWhileTaskIsRunning = -200986

const DAQmxErrorAutoStartWriteNotAllowedEventRegistered = -200985

const DAQmxErrorAutoStartReadNotAllowedEventRegistered = -200984

const DAQmxErrorCannotGetPropertyWhenTaskNotReservedCommittedOrRunning = -200983

const DAQmxErrorSignalEventsNotSupportedByDevice = -200982

const DAQmxErrorEveryNSamplesAcqIntoBufferEventNotSupportedByDevice = -200981

const DAQmxErrorEveryNSampsTransferredFromBufferEventNotSupportedByDevice = -200980

const DAQmxErrorCAPISyncEventsTaskStateChangeNotAllowedFromDifferentThread = -200979

const DAQmxErrorDAQmxSWEventsWithDifferentCallMechanisms = -200978

const DAQmxErrorCantSaveChanWithPolyCalScaleAndAllowInteractiveEdit = -200977

const DAQmxErrorChanDoesNotSupportCJC = -200976

const DAQmxErrorCOReadyForNewValNotSupportedWithHWTimedSinglePoint = -200975

const DAQmxErrorDACAllowConnToGndNotSupportedByDevWhenRefSrcExt = -200974

const DAQmxErrorCantGetPropertyTaskNotRunning = -200973

const DAQmxErrorCantSetPropertyTaskNotRunning = -200972

const DAQmxErrorCantSetPropertyTaskNotRunningCommitted = -200971

const DAQmxErrorAIEveryNSampsEventIntervalNotMultipleOf2 = -200970

const DAQmxErrorInvalidTEDSPhysChanNotAI = -200969

const DAQmxErrorCAPICannotPerformTaskOperationInAsyncCallback = -200968

const DAQmxErrorEveryNSampsTransferredFromBufferEventAlreadyRegistered = -200967

const DAQmxErrorEveryNSampsAcqIntoBufferEventAlreadyRegistered = -200966

const DAQmxErrorEveryNSampsTransferredFromBufferNotForInput = -200965

const DAQmxErrorEveryNSampsAcqIntoBufferNotForOutput = -200964

const DAQmxErrorAOSampTimingTypeDifferentIn2Tasks = -200963

const DAQmxErrorCouldNotDownloadFirmwareHWDamaged = -200962

const DAQmxErrorCouldNotDownloadFirmwareFileMissingOrDamaged = -200961

const DAQmxErrorCannotRegisterDAQmxSoftwareEventWhileTaskIsRunning = -200960

const DAQmxErrorDifferentRawDataCompression = -200959

const DAQmxErrorConfiguredTEDSInterfaceDevNotDetected = -200958

const DAQmxErrorCompressedSampSizeExceedsResolution = -200957

const DAQmxErrorChanDoesNotSupportCompression = -200956

const DAQmxErrorDifferentRawDataFormats = -200955

const DAQmxErrorSampClkOutputTermIncludesStartTrigSrc = -200954

const DAQmxErrorStartTrigSrcEqualToSampClkSrc = -200953

const DAQmxErrorEventOutputTermIncludesTrigSrc = -200952

const DAQmxErrorCOMultipleWritesBetweenSampClks = -200951

const DAQmxErrorDoneEventAlreadyRegistered = -200950

const DAQmxErrorSignalEventAlreadyRegistered = -200949

const DAQmxErrorCannotHaveTimedLoopAndDAQmxSignalEventsInSameTask = -200948

const DAQmxErrorNeedLabVIEW711PatchToUseDAQmxEvents = -200947

const DAQmxErrorStartFailedDueToWriteFailure = -200946

const DAQmxErrorDataXferCustomThresholdNotDMAXferMethodSpecifiedForDev = -200945

const DAQmxErrorDataXferRequestConditionNotSpecifiedForCustomThreshold = -200944

const DAQmxErrorDataXferCustomThresholdNotSpecified = -200943

const DAQmxErrorCAPISyncCallbackNotSupportedOnThisPlatform = -200942

const DAQmxErrorCalChanReversePolyCoefNotSpecd = -200941

const DAQmxErrorCalChanForwardPolyCoefNotSpecd = -200940

const DAQmxErrorChanCalRepeatedNumberInPreScaledVals = -200939

const DAQmxErrorChanCalTableNumScaledNotEqualNumPrescaledVals = -200938

const DAQmxErrorChanCalTableScaledValsNotSpecd = -200937

const DAQmxErrorChanCalTablePreScaledValsNotSpecd = -200936

const DAQmxErrorChanCalScaleTypeNotSet = -200935

const DAQmxErrorChanCalExpired = -200934

const DAQmxErrorChanCalExpirationDateNotSet = -200933

const DAQmxError3OutputPortCombinationGivenSampTimingType653x = -200932

const DAQmxError3InputPortCombinationGivenSampTimingType653x = -200931

const DAQmxError2OutputPortCombinationGivenSampTimingType653x = -200930

const DAQmxError2InputPortCombinationGivenSampTimingType653x = -200929

const DAQmxErrorPatternMatcherMayBeUsedByOneTrigOnly = -200928

const DAQmxErrorNoChansSpecdForPatternSource = -200927

const DAQmxErrorChangeDetectionChanNotInTask = -200926

const DAQmxErrorChangeDetectionChanNotTristated = -200925

const DAQmxErrorWaitModeValueNotSupportedNonBuffered = -200924

const DAQmxErrorWaitModePropertyNotSupportedNonBuffered = -200923

const DAQmxErrorCantSavePerLineConfigDigChanSoInteractiveEditsAllowed = -200922

const DAQmxErrorCantSaveNonPortMultiLineDigChanSoInteractiveEditsAllowed = -200921

const DAQmxErrorBufferSizeNotMultipleOfEveryNSampsEventIntervalNoIrqOnDev = -200920

const DAQmxErrorGlobalTaskNameAlreadyChanName = -200919

const DAQmxErrorGlobalChanNameAlreadyTaskName = -200918

const DAQmxErrorAOEveryNSampsEventIntervalNotMultipleOf2 = -200917

const DAQmxErrorSampleTimebaseDivisorNotSupportedGivenTimingType = -200916

const DAQmxErrorHandshakeEventOutputTermNotSupportedGivenTimingType = -200915

const DAQmxErrorChangeDetectionOutputTermNotSupportedGivenTimingType = -200914

const DAQmxErrorReadyForTransferOutputTermNotSupportedGivenTimingType = -200913

const DAQmxErrorRefTrigOutputTermNotSupportedGivenTimingType = -200912

const DAQmxErrorStartTrigOutputTermNotSupportedGivenTimingType = -200911

const DAQmxErrorSampClockOutputTermNotSupportedGivenTimingType = -200910

const DAQmxError20MhzTimebaseNotSupportedGivenTimingType = -200909

const DAQmxErrorSampClockSourceNotSupportedGivenTimingType = -200908

const DAQmxErrorRefTrigTypeNotSupportedGivenTimingType = -200907

const DAQmxErrorPauseTrigTypeNotSupportedGivenTimingType = -200906

const DAQmxErrorHandshakeTrigTypeNotSupportedGivenTimingType = -200905

const DAQmxErrorStartTrigTypeNotSupportedGivenTimingType = -200904

const DAQmxErrorRefClkSrcNotSupported = -200903

const DAQmxErrorDataVoltageLowAndHighIncompatible = -200902

const DAQmxErrorInvalidCharInDigPatternString = -200901

const DAQmxErrorCantUsePort3AloneGivenSampTimingTypeOn653x = -200900

const DAQmxErrorCantUsePort1AloneGivenSampTimingTypeOn653x = -200899

const DAQmxErrorPartialUseOfPhysicalLinesWithinPortNotSupported653x = -200898

const DAQmxErrorPhysicalChanNotSupportedGivenSampTimingType653x = -200897

const DAQmxErrorCanExportOnlyDigEdgeTrigs = -200896

const DAQmxErrorRefTrigDigPatternSizeDoesNotMatchSourceSize = -200895

const DAQmxErrorStartTrigDigPatternSizeDoesNotMatchSourceSize = -200894

const DAQmxErrorChangeDetectionRisingAndFallingEdgeChanDontMatch = -200893

const DAQmxErrorPhysicalChansForChangeDetectionAndPatternMatch653x = -200892

const DAQmxErrorCanExportOnlyOnboardSampClk = -200891

const DAQmxErrorInternalSampClkNotRisingEdge = -200890

const DAQmxErrorRefTrigDigPatternChanNotInTask = -200889

const DAQmxErrorRefTrigDigPatternChanNotTristated = -200888

const DAQmxErrorStartTrigDigPatternChanNotInTask = -200887

const DAQmxErrorStartTrigDigPatternChanNotTristated = -200886

const DAQmxErrorPXIStarAndClock10Sync = -200885

const DAQmxErrorGlobalChanCannotBeSavedSoInteractiveEditsAllowed = -200884

const DAQmxErrorTaskCannotBeSavedSoInteractiveEditsAllowed = -200883

const DAQmxErrorInvalidGlobalChan = -200882

const DAQmxErrorEveryNSampsEventAlreadyRegistered = -200881

const DAQmxErrorEveryNSampsEventIntervalZeroNotSupported = -200880

const DAQmxErrorChanSizeTooBigForU16PortWrite = -200879

const DAQmxErrorChanSizeTooBigForU16PortRead = -200878

const DAQmxErrorBufferSizeNotMultipleOfEveryNSampsEventIntervalWhenDMA = -200877

const DAQmxErrorWriteWhenTaskNotRunningCOTicks = -200876

const DAQmxErrorWriteWhenTaskNotRunningCOFreq = -200875

const DAQmxErrorWriteWhenTaskNotRunningCOTime = -200874

const DAQmxErrorAOMinMaxNotSupportedDACRangeTooSmall = -200873

const DAQmxErrorAOMinMaxNotSupportedGivenDACRange = -200872

const DAQmxErrorAOMinMaxNotSupportedGivenDACRangeAndOffsetVal = -200871

const DAQmxErrorAOMinMaxNotSupportedDACOffsetValInappropriate = -200870

const DAQmxErrorAOMinMaxNotSupportedGivenDACOffsetVal = -200869

const DAQmxErrorAOMinMaxNotSupportedDACRefValTooSmall = -200868

const DAQmxErrorAOMinMaxNotSupportedGivenDACRefVal = -200867

const DAQmxErrorAOMinMaxNotSupportedGivenDACRefAndOffsetVal = -200866

const DAQmxErrorWhenAcqCompAndNumSampsPerChanExceedsOnBrdBufSize = -200865

const DAQmxErrorWhenAcqCompAndNoRefTrig = -200864

const DAQmxErrorWaitForNextSampClkNotSupported = -200863

const DAQmxErrorDevInUnidentifiedPXIChassis = -200862

const DAQmxErrorMaxSoundPressureMicSensitivitRelatedAIPropertiesNotSupportedByDev = -200861

const DAQmxErrorMaxSoundPressureAndMicSensitivityNotSupportedByDev = -200860

const DAQmxErrorAOBufferSizeZeroForSampClkTimingType = -200859

const DAQmxErrorAOCallWriteBeforeStartForSampClkTimingType = -200858

const DAQmxErrorInvalidCalLowPassCutoffFreq = -200857

const DAQmxErrorSimulationCannotBeDisabledForDevCreatedAsSimulatedDev = -200856

const DAQmxErrorCannotAddNewDevsAfterTaskConfiguration = -200855

const DAQmxErrorDifftSyncPulseSrcAndSampClkTimebaseSrcDevMultiDevTask = -200854

const DAQmxErrorTermWithoutDevInMultiDevTask = -200853

const DAQmxErrorSyncNoDevSampClkTimebaseOrSyncPulseInPXISlot2 = -200852

const DAQmxErrorPhysicalChanNotOnThisConnector = -200851

const DAQmxErrorNumSampsToWaitNotGreaterThanZeroInScript = -200850

const DAQmxErrorNumSampsToWaitNotMultipleOfAlignmentQuantumInScript = -200849

const DAQmxErrorEveryNSamplesEventNotSupportedForNonBufferedTasks = -200848

const DAQmxErrorBufferedAndDataXferPIO = -200847

const DAQmxErrorCannotWriteWhenAutoStartFalseAndTaskNotRunning = -200846

const DAQmxErrorNonBufferedAndDataXferInterrupts = -200845

const DAQmxErrorWriteFailedMultipleCtrsWithFREQOUT = -200844

const DAQmxErrorReadNotCompleteBefore3SampClkEdges = -200843

const DAQmxErrorCtrHWTimedSinglePointAndDataXferNotProgIO = -200842

const DAQmxErrorPrescalerNot1ForInputTerminal = -200841

const DAQmxErrorPrescalerNot1ForTimebaseSrc = -200840

const DAQmxErrorSampClkTimingTypeWhenTristateIsFalse = -200839

const DAQmxErrorOutputBufferSizeNotMultOfXferSize = -200838

const DAQmxErrorSampPerChanNotMultOfXferSize = -200837

const DAQmxErrorWriteToTEDSFailed = -200836

const DAQmxErrorSCXIDevNotUsablePowerTurnedOff = -200835

const DAQmxErrorCannotReadWhenAutoStartFalseBufSizeZeroAndTaskNotRunning = -200834

const DAQmxErrorCannotReadWhenAutoStartFalseHWTimedSinglePtAndTaskNotRunning = -200833

const DAQmxErrorCannotReadWhenAutoStartFalseOnDemandAndTaskNotRunning = -200832

const DAQmxErrorSimultaneousAOWhenNotOnDemandTiming = -200831

const DAQmxErrorMemMapAndSimultaneousAO = -200830

const DAQmxErrorWriteFailedMultipleCOOutputTypes = -200829

const DAQmxErrorWriteToTEDSNotSupportedOnRT = -200828

const DAQmxErrorVirtualTEDSDataFileError = -200827

const DAQmxErrorTEDSSensorDataError = -200826

const DAQmxErrorDataSizeMoreThanSizeOfEEPROMOnTEDS = -200825

const DAQmxErrorPROMOnTEDSContainsBasicTEDSData = -200824

const DAQmxErrorPROMOnTEDSAlreadyWritten = -200823

const DAQmxErrorTEDSDoesNotContainPROM = -200822

const DAQmxErrorHWTimedSinglePointNotSupportedAI = -200821

const DAQmxErrorHWTimedSinglePointOddNumChansInAITask = -200820

const DAQmxErrorCantUseOnlyOnBoardMemWithProgrammedIO = -200819

const DAQmxErrorSwitchDevShutDownDueToHighTemp = -200818

const DAQmxErrorExcitationNotSupportedWhenTermCfgDiff = -200817

const DAQmxErrorTEDSMinElecValGEMaxElecVal = -200816

const DAQmxErrorTEDSMinPhysValGEMaxPhysVal = -200815

const DAQmxErrorCIOnboardClockNotSupportedAsInputTerm = -200814

const DAQmxErrorInvalidSampModeForPositionMeas = -200813

const DAQmxErrorTrigWhenAOHWTimedSinglePtSampMode = -200812

const DAQmxErrorDAQmxCantUseStringDueToUnknownChar = -200811

const DAQmxErrorDAQmxCantRetrieveStringDueToUnknownChar = -200810

const DAQmxErrorClearTEDSNotSupportedOnRT = -200809

const DAQmxErrorCfgTEDSNotSupportedOnRT = -200808

const DAQmxErrorProgFilterClkCfgdToDifferentMinPulseWidthBySameTask1PerDev = -200807

const DAQmxErrorProgFilterClkCfgdToDifferentMinPulseWidthByAnotherTask1PerDev = -200806

const DAQmxErrorNoLastExtCalDateTimeLastExtCalNotDAQmx = -200804

const DAQmxErrorCannotWriteNotStartedAutoStartFalseNotOnDemandHWTimedSglPt = -200803

const DAQmxErrorCannotWriteNotStartedAutoStartFalseNotOnDemandBufSizeZero = -200802

const DAQmxErrorCOInvalidTimingSrcDueToSignal = -200801

const DAQmxErrorCIInvalidTimingSrcForSampClkDueToSampTimingType = -200800

const DAQmxErrorCIInvalidTimingSrcForEventCntDueToSampMode = -200799

const DAQmxErrorNoChangeDetectOnNonInputDigLineForDev = -200798

const DAQmxErrorEmptyStringTermNameNotSupported = -200797

const DAQmxErrorMemMapEnabledForHWTimedNonBufferedAO = -200796

const DAQmxErrorDevOnboardMemOverflowDuringHWTimedNonBufferedGen = -200795

const DAQmxErrorCODAQmxWriteMultipleChans = -200794

const DAQmxErrorCantMaintainExistingValueAOSync = -200793

const DAQmxErrorMStudioMultiplePhysChansNotSupported = -200792

const DAQmxErrorCantConfigureTEDSForChan = -200791

const DAQmxErrorWriteDataTypeTooSmall = -200790

const DAQmxErrorReadDataTypeTooSmall = -200789

const DAQmxErrorMeasuredBridgeOffsetTooHigh = -200788

const DAQmxErrorStartTrigConflictWithCOHWTimedSinglePt = -200787

const DAQmxErrorSampClkRateExtSampClkTimebaseRateMismatch = -200786

const DAQmxErrorInvalidTimingSrcDueToSampTimingType = -200785

const DAQmxErrorVirtualTEDSFileNotFound = -200784

const DAQmxErrorMStudioNoForwardPolyScaleCoeffs = -200783

const DAQmxErrorMStudioNoReversePolyScaleCoeffs = -200782

const DAQmxErrorMStudioNoPolyScaleCoeffsUseCalc = -200781

const DAQmxErrorMStudioNoForwardPolyScaleCoeffsUseCalc = -200780

const DAQmxErrorMStudioNoReversePolyScaleCoeffsUseCalc = -200779

const DAQmxErrorCOSampModeSampTimingTypeSampClkConflict = -200778

const DAQmxErrorDevCannotProduceMinPulseWidth = -200777

const DAQmxErrorCannotProduceMinPulseWidthGivenPropertyValues = -200776

const DAQmxErrorTermCfgdToDifferentMinPulseWidthByAnotherTask = -200775

const DAQmxErrorTermCfgdToDifferentMinPulseWidthByAnotherProperty = -200774

const DAQmxErrorDigSyncNotAvailableOnTerm = -200773

const DAQmxErrorDigFilterNotAvailableOnTerm = -200772

const DAQmxErrorDigFilterEnabledMinPulseWidthNotCfg = -200771

const DAQmxErrorDigFilterAndSyncBothEnabled = -200770

const DAQmxErrorHWTimedSinglePointAOAndDataXferNotProgIO = -200769

const DAQmxErrorNonBufferedAOAndDataXferNotProgIO = -200768

const DAQmxErrorProgIODataXferForBufferedAO = -200767

const DAQmxErrorTEDSLegacyTemplateIDInvalidOrUnsupported = -200766

const DAQmxErrorTEDSMappingMethodInvalidOrUnsupported = -200765

const DAQmxErrorTEDSLinearMappingSlopeZero = -200764

const DAQmxErrorAIInputBufferSizeNotMultOfXferSize = -200763

const DAQmxErrorNoSyncPulseExtSampClkTimebase = -200762

const DAQmxErrorNoSyncPulseAnotherTaskRunning = -200761

const DAQmxErrorAOMinMaxNotInGainRange = -200760

const DAQmxErrorAOMinMaxNotInDACRange = -200759

const DAQmxErrorDevOnlySupportsSampClkTimingAO = -200758

const DAQmxErrorDevOnlySupportsSampClkTimingAI = -200757

const DAQmxErrorTEDSIncompatibleSensorAndMeasType = -200756

const DAQmxErrorTEDSMultipleCalTemplatesNotSupported = -200755

const DAQmxErrorTEDSTemplateParametersNotSupported = -200754

const DAQmxErrorParsingTEDSData = -200753

const DAQmxErrorMultipleActivePhysChansNotSupported = -200752

const DAQmxErrorNoChansSpecdForChangeDetect = -200751

const DAQmxErrorInvalidCalVoltageForGivenGain = -200750

const DAQmxErrorInvalidCalGain = -200749

const DAQmxErrorMultipleWritesBetweenSampClks = -200748

const DAQmxErrorInvalidAcqTypeForFREQOUT = -200747

const DAQmxErrorSuitableTimebaseNotFoundTimeCombo2 = -200746

const DAQmxErrorSuitableTimebaseNotFoundFrequencyCombo2 = -200745

const DAQmxErrorRefClkRateRefClkSrcMismatch = -200744

const DAQmxErrorNoTEDSTerminalBlock = -200743

const DAQmxErrorCorruptedTEDSMemory = -200742

const DAQmxErrorTEDSNotSupported = -200741

const DAQmxErrorTimingSrcTaskStartedBeforeTimedLoop = -200740

const DAQmxErrorPropertyNotSupportedForTimingSrc = -200739

const DAQmxErrorTimingSrcDoesNotExist = -200738

const DAQmxErrorInputBufferSizeNotEqualSampsPerChanForFiniteSampMode = -200737

const DAQmxErrorFREQOUTCannotProduceDesiredFrequency2 = -200736

const DAQmxErrorExtRefClkRateNotSpecified = -200735

const DAQmxErrorDeviceDoesNotSupportDMADataXferForNonBufferedAcq = -200734

const DAQmxErrorDigFilterMinPulseWidthSetWhenTristateIsFalse = -200733

const DAQmxErrorDigFilterEnableSetWhenTristateIsFalse = -200732

const DAQmxErrorNoHWTimingWithOnDemand = -200731

const DAQmxErrorCannotDetectChangesWhenTristateIsFalse = -200730

const DAQmxErrorCannotHandshakeWhenTristateIsFalse = -200729

const DAQmxErrorLinesUsedForStaticInputNotForHandshakingControl = -200728

const DAQmxErrorLinesUsedForHandshakingControlNotForStaticInput = -200727

const DAQmxErrorLinesUsedForStaticInputNotForHandshakingInput = -200726

const DAQmxErrorLinesUsedForHandshakingInputNotForStaticInput = -200725

const DAQmxErrorDifferentDITristateValsForChansInTask = -200724

const DAQmxErrorTimebaseCalFreqVarianceTooLarge = -200723

const DAQmxErrorTimebaseCalFailedToConverge = -200722

const DAQmxErrorInadequateResolutionForTimebaseCal = -200721

const DAQmxErrorInvalidAOGainCalConst = -200720

const DAQmxErrorInvalidAOOffsetCalConst = -200719

const DAQmxErrorInvalidAIGainCalConst = -200718

const DAQmxErrorInvalidAIOffsetCalConst = -200717

const DAQmxErrorDigOutputOverrun = -200716

const DAQmxErrorDigInputOverrun = -200715

const DAQmxErrorAcqStoppedDriverCantXferDataFastEnough = -200714

const DAQmxErrorChansCantAppearInSameTask = -200713

const DAQmxErrorInputCfgFailedBecauseWatchdogExpired = -200712

const DAQmxErrorAnalogTrigChanNotExternal = -200711

const DAQmxErrorTooManyChansForInternalAIInputSrc = -200710

const DAQmxErrorTEDSSensorNotDetected = -200709

const DAQmxErrorPrptyGetSpecdActiveItemFailedDueToDifftValues = -200708

const DAQmxErrorRoutingDestTermPXIClk10InNotInSlot2 = -200706

const DAQmxErrorRoutingDestTermPXIStarXNotInSlot2 = -200705

const DAQmxErrorRoutingSrcTermPXIStarXNotInSlot2 = -200704

const DAQmxErrorRoutingSrcTermPXIStarInSlot16AndAbove = -200703

const DAQmxErrorRoutingDestTermPXIStarInSlot16AndAbove = -200702

const DAQmxErrorRoutingDestTermPXIStarInSlot2 = -200701

const DAQmxErrorRoutingSrcTermPXIStarInSlot2 = -200700

const DAQmxErrorRoutingDestTermPXIChassisNotIdentified = -200699

const DAQmxErrorRoutingSrcTermPXIChassisNotIdentified = -200698

const DAQmxErrorFailedToAcquireCalData = -200697

const DAQmxErrorBridgeOffsetNullingCalNotSupported = -200696

const DAQmxErrorAIMaxNotSpecified = -200695

const DAQmxErrorAIMinNotSpecified = -200694

const DAQmxErrorOddTotalBufferSizeToWrite = -200693

const DAQmxErrorOddTotalNumSampsToWrite = -200692

const DAQmxErrorBufferWithWaitMode = -200691

const DAQmxErrorBufferWithHWTimedSinglePointSampMode = -200690

const DAQmxErrorCOWritePulseLowTicksNotSupported = -200689

const DAQmxErrorCOWritePulseHighTicksNotSupported = -200688

const DAQmxErrorCOWritePulseLowTimeOutOfRange = -200687

const DAQmxErrorCOWritePulseHighTimeOutOfRange = -200686

const DAQmxErrorCOWriteFreqOutOfRange = -200685

const DAQmxErrorCOWriteDutyCycleOutOfRange = -200684

const DAQmxErrorInvalidInstallation = -200683

const DAQmxErrorRefTrigMasterSessionUnavailable = -200682

const DAQmxErrorRouteFailedBecauseWatchdogExpired = -200681

const DAQmxErrorDeviceShutDownDueToHighTemp = -200680

const DAQmxErrorNoMemMapWhenHWTimedSinglePoint = -200679

const DAQmxErrorWriteFailedBecauseWatchdogExpired = -200678

const DAQmxErrorDifftInternalAIInputSrcs = -200677

const DAQmxErrorDifftAIInputSrcInOneChanGroup = -200676

const DAQmxErrorInternalAIInputSrcInMultChanGroups = -200675

const DAQmxErrorSwitchOpFailedDueToPrevError = -200674

const DAQmxErrorWroteMultiSampsUsingSingleSampWrite = -200673

const DAQmxErrorMismatchedInputArraySizes = -200672

const DAQmxErrorCantExceedRelayDriveLimit = -200671

const DAQmxErrorDACRngLowNotEqualToMinusRefVal = -200670

const DAQmxErrorCantAllowConnectDACToGnd = -200669

const DAQmxErrorWatchdogTimeoutOutOfRangeAndNotSpecialVal = -200668

const DAQmxErrorNoWatchdogOutputOnPortReservedForInput = -200667

const DAQmxErrorNoInputOnPortCfgdForWatchdogOutput = -200666

const DAQmxErrorWatchdogExpirationStateNotEqualForLinesInPort = -200665

const DAQmxErrorCannotPerformOpWhenTaskNotReserved = -200664

const DAQmxErrorPowerupStateNotSupported = -200663

const DAQmxErrorWatchdogTimerNotSupported = -200662

const DAQmxErrorOpNotSupportedWhenRefClkSrcNone = -200661

const DAQmxErrorSampClkRateUnavailable = -200660

const DAQmxErrorPrptyGetSpecdSingleActiveChanFailedDueToDifftVals = -200659

const DAQmxErrorPrptyGetImpliedActiveChanFailedDueToDifftVals = -200658

const DAQmxErrorPrptyGetSpecdActiveChanFailedDueToDifftVals = -200657

const DAQmxErrorNoRegenWhenUsingBrdMem = -200656

const DAQmxErrorNonbufferedReadMoreThanSampsPerChan = -200655

const DAQmxErrorWatchdogExpirationTristateNotSpecdForEntirePort = -200654

const DAQmxErrorPowerupTristateNotSpecdForEntirePort = -200653

const DAQmxErrorPowerupStateNotSpecdForEntirePort = -200652

const DAQmxErrorCantSetWatchdogExpirationOnDigInChan = -200651

const DAQmxErrorCantSetPowerupStateOnDigInChan = -200650

const DAQmxErrorPhysChanNotInTask = -200649

const DAQmxErrorPhysChanDevNotInTask = -200648

const DAQmxErrorDigInputNotSupported = -200647

const DAQmxErrorDigFilterIntervalNotEqualForLines = -200646

const DAQmxErrorDigFilterIntervalAlreadyCfgd = -200645

const DAQmxErrorCantResetExpiredWatchdog = -200644

const DAQmxErrorActiveChanTooManyLinesSpecdWhenGettingPrpty = -200643

const DAQmxErrorActiveChanNotSpecdWhenGetting1LinePrpty = -200642

const DAQmxErrorDigPrptyCannotBeSetPerLine = -200641

const DAQmxErrorSendAdvCmpltAfterWaitForTrigInScanlist = -200640

const DAQmxErrorDisconnectionRequiredInScanlist = -200639

const DAQmxErrorTwoWaitForTrigsAfterConnectionInScanlist = -200638

const DAQmxErrorActionSeparatorRequiredAfterBreakingConnectionInScanlist = -200637

const DAQmxErrorConnectionInScanlistMustWaitForTrig = -200636

const DAQmxErrorActionNotSupportedTaskNotWatchdog = -200635

const DAQmxErrorWfmNameSameAsScriptName = -200634

const DAQmxErrorScriptNameSameAsWfmName = -200633

const DAQmxErrorDSFStopClock = -200632

const DAQmxErrorDSFReadyForStartClock = -200631

const DAQmxErrorWriteOffsetNotMultOfIncr = -200630

const DAQmxErrorDifferentPrptyValsNotSupportedOnDev = -200629

const DAQmxErrorRefAndPauseTrigConfigured = -200628

const DAQmxErrorFailedToEnableHighSpeedInputClock = -200627

const DAQmxErrorEmptyPhysChanInPowerUpStatesArray = -200626

const DAQmxErrorActivePhysChanTooManyLinesSpecdWhenGettingPrpty = -200625

const DAQmxErrorActivePhysChanNotSpecdWhenGetting1LinePrpty = -200624

const DAQmxErrorPXIDevTempCausedShutDown = -200623

const DAQmxErrorInvalidNumSampsToWrite = -200622

const DAQmxErrorOutputFIFOUnderflow2 = -200621

const DAQmxErrorRepeatedAIPhysicalChan = -200620

const DAQmxErrorMultScanOpsInOneChassis = -200619

const DAQmxErrorInvalidAIChanOrder = -200618

const DAQmxErrorReversePowerProtectionActivated = -200617

const DAQmxErrorInvalidAsynOpHandle = -200616

const DAQmxErrorFailedToEnableHighSpeedOutput = -200615

const DAQmxErrorCannotReadPastEndOfRecord = -200614

const DAQmxErrorAcqStoppedToPreventInputBufferOverwriteOneDataXferMech = -200613

const DAQmxErrorZeroBasedChanIndexInvalid = -200612

const DAQmxErrorNoChansOfGivenTypeInTask = -200611

const DAQmxErrorSampClkSrcInvalidForOutputValidForInput = -200610

const DAQmxErrorOutputBufSizeTooSmallToStartGen = -200609

const DAQmxErrorInputBufSizeTooSmallToStartAcq = -200608

const DAQmxErrorExportTwoSignalsOnSameTerminal = -200607

const DAQmxErrorChanIndexInvalid = -200606

const DAQmxErrorRangeSyntaxNumberTooBig = -200605

const DAQmxErrorNULLPtr = -200604

const DAQmxErrorScaledMinEqualMax = -200603

const DAQmxErrorPreScaledMinEqualMax = -200602

const DAQmxErrorPropertyNotSupportedForScaleType = -200601

const DAQmxErrorChannelNameGenerationNumberTooBig = -200600

const DAQmxErrorRepeatedNumberInScaledValues = -200599

const DAQmxErrorRepeatedNumberInPreScaledValues = -200598

const DAQmxErrorLinesAlreadyReservedForOutput = -200597

const DAQmxErrorSwitchOperationChansSpanMultipleDevsInList = -200596

const DAQmxErrorInvalidIDInListAtBeginningOfSwitchOperation = -200595

const DAQmxErrorMStudioInvalidPolyDirection = -200594

const DAQmxErrorMStudioPropertyGetWhileTaskNotVerified = -200593

const DAQmxErrorRangeWithTooManyObjects = -200592

const DAQmxErrorCppDotNetAPINegativeBufferSize = -200591

const DAQmxErrorCppCantRemoveInvalidEventHandler = -200590

const DAQmxErrorCppCantRemoveEventHandlerTwice = -200589

const DAQmxErrorCppCantRemoveOtherObjectsEventHandler = -200588

const DAQmxErrorDigLinesReservedOrUnavailable = -200587

const DAQmxErrorDSFFailedToResetStream = -200586

const DAQmxErrorDSFReadyForOutputNotAsserted = -200585

const DAQmxErrorSampToWritePerChanNotMultipleOfIncr = -200584

const DAQmxErrorAOPropertiesCauseVoltageBelowMin = -200583

const DAQmxErrorAOPropertiesCauseVoltageOverMax = -200582

const DAQmxErrorPropertyNotSupportedWhenRefClkSrcNone = -200581

const DAQmxErrorAIMaxTooSmall = -200580

const DAQmxErrorAIMaxTooLarge = -200579

const DAQmxErrorAIMinTooSmall = -200578

const DAQmxErrorAIMinTooLarge = -200577

const DAQmxErrorBuiltInCJCSrcNotSupported = -200576

const DAQmxErrorTooManyPostTrigSampsPerChan = -200575

const DAQmxErrorTrigLineNotFoundSingleDevRoute = -200574

const DAQmxErrorDifferentInternalAIInputSources = -200573

const DAQmxErrorDifferentAIInputSrcInOneChanGroup = -200572

const DAQmxErrorInternalAIInputSrcInMultipleChanGroups = -200571

const DAQmxErrorCAPIChanIndexInvalid = -200570

const DAQmxErrorCollectionDoesNotMatchChanType = -200569

const DAQmxErrorOutputCantStartChangedRegenerationMode = -200568

const DAQmxErrorOutputCantStartChangedBufferSize = -200567

const DAQmxErrorChanSizeTooBigForU32PortWrite = -200566

const DAQmxErrorChanSizeTooBigForU8PortWrite = -200565

const DAQmxErrorChanSizeTooBigForU32PortRead = -200564

const DAQmxErrorChanSizeTooBigForU8PortRead = -200563

const DAQmxErrorInvalidDigDataWrite = -200562

const DAQmxErrorInvalidAODataWrite = -200561

const DAQmxErrorWaitUntilDoneDoesNotIndicateDone = -200560

const DAQmxErrorMultiChanTypesInTask = -200559

const DAQmxErrorMultiDevsInTask = -200558

const DAQmxErrorCannotSetPropertyWhenTaskRunning = -200557

const DAQmxErrorCannotGetPropertyWhenTaskNotCommittedOrRunning = -200556

const DAQmxErrorLeadingUnderscoreInString = -200555

const DAQmxErrorTrailingSpaceInString = -200554

const DAQmxErrorLeadingSpaceInString = -200553

const DAQmxErrorInvalidCharInString = -200552

const DAQmxErrorDLLBecameUnlocked = -200551

const DAQmxErrorDLLLock = -200550

const DAQmxErrorSelfCalConstsInvalid = -200549

const DAQmxErrorInvalidTrigCouplingExceptForExtTrigChan = -200548

const DAQmxErrorWriteFailsBufferSizeAutoConfigured = -200547

const DAQmxErrorExtCalAdjustExtRefVoltageFailed = -200546

const DAQmxErrorSelfCalFailedExtNoiseOrRefVoltageOutOfCal = -200545

const DAQmxErrorExtCalTemperatureNotDAQmx = -200544

const DAQmxErrorExtCalDateTimeNotDAQmx = -200543

const DAQmxErrorSelfCalTemperatureNotDAQmx = -200542

const DAQmxErrorSelfCalDateTimeNotDAQmx = -200541

const DAQmxErrorDACRefValNotSet = -200540

const DAQmxErrorAnalogMultiSampWriteNotSupported = -200539

const DAQmxErrorInvalidActionInControlTask = -200538

const DAQmxErrorPolyCoeffsInconsistent = -200537

const DAQmxErrorSensorValTooLow = -200536

const DAQmxErrorSensorValTooHigh = -200535

const DAQmxErrorWaveformNameTooLong = -200534

const DAQmxErrorIdentifierTooLongInScript = -200533

const DAQmxErrorUnexpectedIDFollowingSwitchChanName = -200532

const DAQmxErrorRelayNameNotSpecifiedInList = -200531

const DAQmxErrorUnexpectedIDFollowingRelayNameInList = -200530

const DAQmxErrorUnexpectedIDFollowingSwitchOpInList = -200529

const DAQmxErrorInvalidLineGrouping = -200528

const DAQmxErrorCtrMinMax = -200527

const DAQmxErrorWriteChanTypeMismatch = -200526

const DAQmxErrorReadChanTypeMismatch = -200525

const DAQmxErrorWriteNumChansMismatch = -200524

const DAQmxErrorOneChanReadForMultiChanTask = -200523

const DAQmxErrorCannotSelfCalDuringExtCal = -200522

const DAQmxErrorMeasCalAdjustOscillatorPhaseDAC = -200521

const DAQmxErrorInvalidCalConstCalADCAdjustment = -200520

const DAQmxErrorInvalidCalConstOscillatorFreqDACValue = -200519

const DAQmxErrorInvalidCalConstOscillatorPhaseDACValue = -200518

const DAQmxErrorInvalidCalConstOffsetDACValue = -200517

const DAQmxErrorInvalidCalConstGainDACValue = -200516

const DAQmxErrorInvalidNumCalADCReadsToAverage = -200515

const DAQmxErrorInvalidCfgCalAdjustDirectPathOutputImpedance = -200514

const DAQmxErrorInvalidCfgCalAdjustMainPathOutputImpedance = -200513

const DAQmxErrorInvalidCfgCalAdjustMainPathPostAmpGainAndOffset = -200512

const DAQmxErrorInvalidCfgCalAdjustMainPathPreAmpGain = -200511

const DAQmxErrorInvalidCfgCalAdjustMainPreAmpOffset = -200510

const DAQmxErrorMeasCalAdjustCalADC = -200509

const DAQmxErrorMeasCalAdjustOscillatorFrequency = -200508

const DAQmxErrorMeasCalAdjustDirectPathOutputImpedance = -200507

const DAQmxErrorMeasCalAdjustMainPathOutputImpedance = -200506

const DAQmxErrorMeasCalAdjustDirectPathGain = -200505

const DAQmxErrorMeasCalAdjustMainPathPostAmpGainAndOffset = -200504

const DAQmxErrorMeasCalAdjustMainPathPreAmpGain = -200503

const DAQmxErrorMeasCalAdjustMainPathPreAmpOffset = -200502

const DAQmxErrorInvalidDateTimeInEEPROM = -200501

const DAQmxErrorUnableToLocateErrorResources = -200500

const DAQmxErrorDotNetAPINotUnsigned32BitNumber = -200499

const DAQmxErrorInvalidRangeOfObjectsSyntaxInString = -200498

const DAQmxErrorAttemptToEnableLineNotPreviouslyDisabled = -200497

const DAQmxErrorInvalidCharInPattern = -200496

const DAQmxErrorIntermediateBufferFull = -200495

const DAQmxErrorLoadTaskFailsBecauseNoTimingOnDev = -200494

const DAQmxErrorCAPIReservedParamNotNULLNorEmpty = -200493

const DAQmxErrorCAPIReservedParamNotNULL = -200492

const DAQmxErrorCAPIReservedParamNotZero = -200491

const DAQmxErrorSampleValueOutOfRange = -200490

const DAQmxErrorChanAlreadyInTask = -200489

const DAQmxErrorVirtualChanDoesNotExist = -200488

const DAQmxErrorChanNotInTask = -200486

const DAQmxErrorTaskNotInDataNeighborhood = -200485

const DAQmxErrorCantSaveTaskWithoutReplace = -200484

const DAQmxErrorCantSaveChanWithoutReplace = -200483

const DAQmxErrorDevNotInTask = -200482

const DAQmxErrorDevAlreadyInTask = -200481

const DAQmxErrorCanNotPerformOpWhileTaskRunning = -200479

const DAQmxErrorCanNotPerformOpWhenNoChansInTask = -200478

const DAQmxErrorCanNotPerformOpWhenNoDevInTask = -200477

const DAQmxErrorCannotPerformOpWhenTaskNotRunning = -200475

const DAQmxErrorOperationTimedOut = -200474

const DAQmxErrorCannotReadWhenAutoStartFalseAndTaskNotRunningOrCommitted = -200473

const DAQmxErrorCannotWriteWhenAutoStartFalseAndTaskNotRunningOrCommitted = -200472

const DAQmxErrorTaskVersionNew = -200470

const DAQmxErrorChanVersionNew = -200469

const DAQmxErrorEmptyString = -200467

const DAQmxErrorChannelSizeTooBigForPortReadType = -200466

const DAQmxErrorChannelSizeTooBigForPortWriteType = -200465

const DAQmxErrorExpectedNumberOfChannelsVerificationFailed = -200464

const DAQmxErrorNumLinesMismatchInReadOrWrite = -200463

const DAQmxErrorOutputBufferEmpty = -200462

const DAQmxErrorInvalidChanName = -200461

const DAQmxErrorReadNoInputChansInTask = -200460

const DAQmxErrorWriteNoOutputChansInTask = -200459

const DAQmxErrorPropertyNotSupportedNotInputTask = -200457

const DAQmxErrorPropertyNotSupportedNotOutputTask = -200456

const DAQmxErrorGetPropertyNotInputBufferedTask = -200455

const DAQmxErrorGetPropertyNotOutputBufferedTask = -200454

const DAQmxErrorInvalidTimeoutVal = -200453

const DAQmxErrorAttributeNotSupportedInTaskContext = -200452

const DAQmxErrorAttributeNotQueryableUnlessTaskIsCommitted = -200451

const DAQmxErrorAttributeNotSettableWhenTaskIsRunning = -200450

const DAQmxErrorDACRngLowNotMinusRefValNorZero = -200449

const DAQmxErrorDACRngHighNotEqualRefVal = -200448

const DAQmxErrorUnitsNotFromCustomScale = -200447

const DAQmxErrorInvalidVoltageReadingDuringExtCal = -200446

const DAQmxErrorCalFunctionNotSupported = -200445

const DAQmxErrorInvalidPhysicalChanForCal = -200444

const DAQmxErrorExtCalNotComplete = -200443

const DAQmxErrorCantSyncToExtStimulusFreqDuringCal = -200442

const DAQmxErrorUnableToDetectExtStimulusFreqDuringCal = -200441

const DAQmxErrorInvalidCloseAction = -200440

const DAQmxErrorExtCalFunctionOutsideExtCalSession = -200439

const DAQmxErrorInvalidCalArea = -200438

const DAQmxErrorExtCalConstsInvalid = -200437

const DAQmxErrorStartTrigDelayWithExtSampClk = -200436

const DAQmxErrorDelayFromSampClkWithExtConv = -200435

const DAQmxErrorFewerThan2PreScaledVals = -200434

const DAQmxErrorFewerThan2ScaledValues = -200433

const DAQmxErrorPhysChanOutputType = -200432

const DAQmxErrorPhysChanMeasType = -200431

const DAQmxErrorInvalidPhysChanType = -200430

const DAQmxErrorLabVIEWEmptyTaskOrChans = -200429

const DAQmxErrorLabVIEWInvalidTaskOrChans = -200428

const DAQmxErrorInvalidRefClkRate = -200427

const DAQmxErrorInvalidExtTrigImpedance = -200426

const DAQmxErrorHystTrigLevelAIMax = -200425

const DAQmxErrorLineNumIncompatibleWithVideoSignalFormat = -200424

const DAQmxErrorTrigWindowAIMinAIMaxCombo = -200423

const DAQmxErrorTrigAIMinAIMax = -200422

const DAQmxErrorHystTrigLevelAIMin = -200421

const DAQmxErrorInvalidSampRateConsiderRIS = -200420

const DAQmxErrorInvalidReadPosDuringRIS = -200419

const DAQmxErrorImmedTrigDuringRISMode = -200418

const DAQmxErrorTDCNotEnabledDuringRISMode = -200417

const DAQmxErrorMultiRecWithRIS = -200416

const DAQmxErrorInvalidRefClkSrc = -200415

const DAQmxErrorInvalidSampClkSrc = -200414

const DAQmxErrorInsufficientOnBoardMemForNumRecsAndSamps = -200413

const DAQmxErrorInvalidAIAttenuation = -200412

const DAQmxErrorACCouplingNotAllowedWith50OhmImpedance = -200411

const DAQmxErrorInvalidRecordNum = -200410

const DAQmxErrorZeroSlopeLinearScale = -200409

const DAQmxErrorZeroReversePolyScaleCoeffs = -200408

const DAQmxErrorZeroForwardPolyScaleCoeffs = -200407

const DAQmxErrorNoReversePolyScaleCoeffs = -200406

const DAQmxErrorNoForwardPolyScaleCoeffs = -200405

const DAQmxErrorNoPolyScaleCoeffs = -200404

const DAQmxErrorReversePolyOrderLessThanNumPtsToCompute = -200403

const DAQmxErrorReversePolyOrderNotPositive = -200402

const DAQmxErrorNumPtsToComputeNotPositive = -200401

const DAQmxErrorWaveformLengthNotMultipleOfIncr = -200400

const DAQmxErrorCAPINoExtendedErrorInfoAvailable = -200399

const DAQmxErrorCVIFunctionNotFoundInDAQmxDLL = -200398

const DAQmxErrorCVIFailedToLoadDAQmxDLL = -200397

const DAQmxErrorNoCommonTrigLineForImmedRoute = -200396

const DAQmxErrorNoCommonTrigLineForTaskRoute = -200395

const DAQmxErrorF64PrptyValNotUnsignedInt = -200394

const DAQmxErrorRegisterNotWritable = -200393

const DAQmxErrorInvalidOutputVoltageAtSampClkRate = -200392

const DAQmxErrorStrobePhaseShiftDCMBecameUnlocked = -200391

const DAQmxErrorDrivePhaseShiftDCMBecameUnlocked = -200390

const DAQmxErrorClkOutPhaseShiftDCMBecameUnlocked = -200389

const DAQmxErrorOutputBoardClkDCMBecameUnlocked = -200388

const DAQmxErrorInputBoardClkDCMBecameUnlocked = -200387

const DAQmxErrorInternalClkDCMBecameUnlocked = -200386

const DAQmxErrorDCMLock = -200385

const DAQmxErrorDataLineReservedForDynamicOutput = -200384

const DAQmxErrorInvalidRefClkSrcGivenSampClkSrc = -200383

const DAQmxErrorNoPatternMatcherAvailable = -200382

const DAQmxErrorInvalidDelaySampRateBelowPhaseShiftDCMThresh = -200381

const DAQmxErrorStrainGageCalibration = -200380

const DAQmxErrorInvalidExtClockFreqAndDivCombo = -200379

const DAQmxErrorCustomScaleDoesNotExist = -200378

const DAQmxErrorOnlyFrontEndChanOpsDuringScan = -200377

const DAQmxErrorInvalidOptionForDigitalPortChannel = -200376

const DAQmxErrorUnsupportedSignalTypeExportSignal = -200375

const DAQmxErrorInvalidSignalTypeExportSignal = -200374

const DAQmxErrorUnsupportedTrigTypeSendsSWTrig = -200373

const DAQmxErrorInvalidTrigTypeSendsSWTrig = -200372

const DAQmxErrorRepeatedPhysicalChan = -200371

const DAQmxErrorResourcesInUseForRouteInTask = -200370

const DAQmxErrorResourcesInUseForRoute = -200369

const DAQmxErrorRouteNotSupportedByHW = -200368

const DAQmxErrorResourcesInUseForExportSignalPolarity = -200367

const DAQmxErrorResourcesInUseForInversionInTask = -200366

const DAQmxErrorResourcesInUseForInversion = -200365

const DAQmxErrorExportSignalPolarityNotSupportedByHW = -200364

const DAQmxErrorInversionNotSupportedByHW = -200363

const DAQmxErrorOverloadedChansExistNotRead = -200362

const DAQmxErrorInputFIFOOverflow2 = -200361

const DAQmxErrorCJCChanNotSpecd = -200360

const DAQmxErrorCtrExportSignalNotPossible = -200359

const DAQmxErrorRefTrigWhenContinuous = -200358

const DAQmxErrorIncompatibleSensorOutputAndDeviceInputRanges = -200357

const DAQmxErrorCustomScaleNameUsed = -200356

const DAQmxErrorPropertyValNotSupportedByHW = -200355

const DAQmxErrorPropertyValNotValidTermName = -200354

const DAQmxErrorResourcesInUseForProperty = -200353

const DAQmxErrorCJCChanAlreadyUsed = -200352

const DAQmxErrorForwardPolynomialCoefNotSpecd = -200351

const DAQmxErrorTableScaleNumPreScaledAndScaledValsNotEqual = -200350

const DAQmxErrorTableScalePreScaledValsNotSpecd = -200349

const DAQmxErrorTableScaleScaledValsNotSpecd = -200348

const DAQmxErrorIntermediateBufferSizeNotMultipleOfIncr = -200347

const DAQmxErrorEventPulseWidthOutOfRange = -200346

const DAQmxErrorEventDelayOutOfRange = -200345

const DAQmxErrorSampPerChanNotMultipleOfIncr = -200344

const DAQmxErrorCannotCalculateNumSampsTaskNotStarted = -200343

const DAQmxErrorScriptNotInMem = -200342

const DAQmxErrorOnboardMemTooSmall = -200341

const DAQmxErrorReadAllAvailableDataWithoutBuffer = -200340

const DAQmxErrorPulseActiveAtStart = -200339

const DAQmxErrorCalTempNotSupported = -200338

const DAQmxErrorDelayFromSampClkTooLong = -200337

const DAQmxErrorDelayFromSampClkTooShort = -200336

const DAQmxErrorAIConvRateTooHigh = -200335

const DAQmxErrorDelayFromStartTrigTooLong = -200334

const DAQmxErrorDelayFromStartTrigTooShort = -200333

const DAQmxErrorSampRateTooHigh = -200332

const DAQmxErrorSampRateTooLow = -200331

const DAQmxErrorPFI0UsedForAnalogAndDigitalSrc = -200330

const DAQmxErrorPrimingCfgFIFO = -200329

const DAQmxErrorCannotOpenTopologyCfgFile = -200328

const DAQmxErrorInvalidDTInsideWfmDataType = -200327

const DAQmxErrorRouteSrcAndDestSame = -200326

const DAQmxErrorReversePolynomialCoefNotSpecd = -200325

const DAQmxErrorDevAbsentOrUnavailable = -200324

const DAQmxErrorNoAdvTrigForMultiDevScan = -200323

const DAQmxErrorInterruptsInsufficientDataXferMech = -200322

const DAQmxErrorInvalidAttentuationBasedOnMinMax = -200321

const DAQmxErrorCabledModuleCannotRouteSSH = -200320

const DAQmxErrorCabledModuleCannotRouteConvClk = -200319

const DAQmxErrorInvalidExcitValForScaling = -200318

const DAQmxErrorNoDevMemForScript = -200317

const DAQmxErrorScriptDataUnderflow = -200316

const DAQmxErrorNoDevMemForWaveform = -200315

const DAQmxErrorStreamDCMBecameUnlocked = -200314

const DAQmxErrorStreamDCMLock = -200313

const DAQmxErrorWaveformNotInMem = -200312

const DAQmxErrorWaveformWriteOutOfBounds = -200311

const DAQmxErrorWaveformPreviouslyAllocated = -200310

const DAQmxErrorSampClkTbMasterTbDivNotAppropriateForSampTbSrc = -200309

const DAQmxErrorSampTbRateSampTbSrcMismatch = -200308

const DAQmxErrorMasterTbRateMasterTbSrcMismatch = -200307

const DAQmxErrorSampsPerChanTooBig = -200306

const DAQmxErrorFinitePulseTrainNotPossible = -200305

const DAQmxErrorExtMasterTimebaseRateNotSpecified = -200304

const DAQmxErrorExtSampClkSrcNotSpecified = -200303

const DAQmxErrorInputSignalSlowerThanMeasTime = -200302

const DAQmxErrorCannotUpdatePulseGenProperty = -200301

const DAQmxErrorInvalidTimingType = -200300

const DAQmxErrorPropertyUnavailWhenUsingOnboardMemory = -200297

const DAQmxErrorCannotWriteAfterStartWithOnboardMemory = -200295

const DAQmxErrorNotEnoughSampsWrittenForInitialXferRqstCondition = -200294

const DAQmxErrorNoMoreSpace = -200293

const DAQmxErrorSamplesCanNotYetBeWritten = -200292

const DAQmxErrorGenStoppedToPreventIntermediateBufferRegenOfOldSamples = -200291

const DAQmxErrorGenStoppedToPreventRegenOfOldSamples = -200290

const DAQmxErrorSamplesNoLongerWriteable = -200289

const DAQmxErrorSamplesWillNeverBeGenerated = -200288

const DAQmxErrorNegativeWriteSampleNumber = -200287

const DAQmxErrorNoAcqStarted = -200286

const DAQmxErrorSamplesNotYetAvailable = -200284

const DAQmxErrorAcqStoppedToPreventIntermediateBufferOverflow = -200283

const DAQmxErrorNoRefTrigConfigured = -200282

const DAQmxErrorCannotReadRelativeToRefTrigUntilDone = -200281

const DAQmxErrorSamplesNoLongerAvailable = -200279

const DAQmxErrorSamplesWillNeverBeAvailable = -200278

const DAQmxErrorNegativeReadSampleNumber = -200277

const DAQmxErrorExternalSampClkAndRefClkThruSameTerm = -200276

const DAQmxErrorExtSampClkRateTooLowForClkIn = -200275

const DAQmxErrorExtSampClkRateTooHighForBackplane = -200274

const DAQmxErrorSampClkRateAndDivCombo = -200273

const DAQmxErrorSampClkRateTooLowForDivDown = -200272

const DAQmxErrorProductOfAOMinAndGainTooSmall = -200271

const DAQmxErrorInterpolationRateNotPossible = -200270

const DAQmxErrorOffsetTooLarge = -200269

const DAQmxErrorOffsetTooSmall = -200268

const DAQmxErrorProductOfAOMaxAndGainTooLarge = -200267

const DAQmxErrorMinAndMaxNotSymmetric = -200266

const DAQmxErrorInvalidAnalogTrigSrc = -200265

const DAQmxErrorTooManyChansForAnalogRefTrig = -200264

const DAQmxErrorTooManyChansForAnalogPauseTrig = -200263

const DAQmxErrorTrigWhenOnDemandSampTiming = -200262

const DAQmxErrorInconsistentAnalogTrigSettings = -200261

const DAQmxErrorMemMapDataXferModeSampTimingCombo = -200260

const DAQmxErrorInvalidJumperedAttr = -200259

const DAQmxErrorInvalidGainBasedOnMinMax = -200258

const DAQmxErrorInconsistentExcit = -200257

const DAQmxErrorTopologyNotSupportedByCfgTermBlock = -200256

const DAQmxErrorBuiltInTempSensorNotSupported = -200255

const DAQmxErrorInvalidTerm = -200254

const DAQmxErrorCannotTristateTerm = -200253

const DAQmxErrorCannotTristateBusyTerm = -200252

const DAQmxErrorNoDMAChansAvailable = -200251

const DAQmxErrorInvalidWaveformLengthWithinLoopInScript = -200250

const DAQmxErrorInvalidSubsetLengthWithinLoopInScript = -200249

const DAQmxErrorMarkerPosInvalidForLoopInScript = -200248

const DAQmxErrorIntegerExpectedInScript = -200247

const DAQmxErrorPLLBecameUnlocked = -200246

const DAQmxErrorPLLLock = -200245

const DAQmxErrorDDCClkOutDCMBecameUnlocked = -200244

const DAQmxErrorDDCClkOutDCMLock = -200243

const DAQmxErrorClkDoublerDCMBecameUnlocked = -200242

const DAQmxErrorClkDoublerDCMLock = -200241

const DAQmxErrorSampClkDCMBecameUnlocked = -200240

const DAQmxErrorSampClkDCMLock = -200239

const DAQmxErrorSampClkTimebaseDCMBecameUnlocked = -200238

const DAQmxErrorSampClkTimebaseDCMLock = -200237

const DAQmxErrorAttrCannotBeReset = -200236

const DAQmxErrorExplanationNotFound = -200235

const DAQmxErrorWriteBufferTooSmall = -200234

const DAQmxErrorSpecifiedAttrNotValid = -200233

const DAQmxErrorAttrCannotBeRead = -200232

const DAQmxErrorAttrCannotBeSet = -200231

const DAQmxErrorNULLPtrForC_Api = -200230

const DAQmxErrorReadBufferTooSmall = -200229

const DAQmxErrorBufferTooSmallForString = -200228

const DAQmxErrorNoAvailTrigLinesOnDevice = -200227

const DAQmxErrorTrigBusLineNotAvail = -200226

const DAQmxErrorCouldNotReserveRequestedTrigLine = -200225

const DAQmxErrorTrigLineNotFound = -200224

const DAQmxErrorSCXI1126ThreshHystCombination = -200223

const DAQmxErrorAcqStoppedToPreventInputBufferOverwrite = -200222

const DAQmxErrorTimeoutExceeded = -200221

const DAQmxErrorInvalidDeviceID = -200220

const DAQmxErrorInvalidAOChanOrder = -200219

const DAQmxErrorSampleTimingTypeAndDataXferMode = -200218

const DAQmxErrorBufferWithOnDemandSampTiming = -200217

const DAQmxErrorBufferAndDataXferMode = -200216

const DAQmxErrorMemMapAndBuffer = -200215

const DAQmxErrorNoAnalogTrigHW = -200214

const DAQmxErrorTooManyPretrigPlusMinPostTrigSamps = -200213

const DAQmxErrorInconsistentUnitsSpecified = -200212

const DAQmxErrorMultipleRelaysForSingleRelayOp = -200211

const DAQmxErrorMultipleDevIDsPerChassisSpecifiedInList = -200210

const DAQmxErrorDuplicateDevIDInList = -200209

const DAQmxErrorInvalidRangeStatementCharInList = -200208

const DAQmxErrorInvalidDeviceIDInList = -200207

const DAQmxErrorTriggerPolarityConflict = -200206

const DAQmxErrorCannotScanWithCurrentTopology = -200205

const DAQmxErrorUnexpectedIdentifierInFullySpecifiedPathInList = -200204

const DAQmxErrorSwitchCannotDriveMultipleTrigLines = -200203

const DAQmxErrorInvalidRelayName = -200202

const DAQmxErrorSwitchScanlistTooBig = -200201

const DAQmxErrorSwitchChanInUse = -200200

const DAQmxErrorSwitchNotResetBeforeScan = -200199

const DAQmxErrorInvalidTopology = -200198

const DAQmxErrorAttrNotSupported = -200197

const DAQmxErrorUnexpectedEndOfActionsInList = -200196

const DAQmxErrorPowerLimitExceeded = -200195

const DAQmxErrorHWUnexpectedlyPoweredOffAndOn = -200194

const DAQmxErrorSwitchOperationNotSupported = -200193

const DAQmxErrorOnlyContinuousScanSupported = -200192

const DAQmxErrorSwitchDifferentTopologyWhenScanning = -200191

const DAQmxErrorDisconnectPathNotSameAsExistingPath = -200190

const DAQmxErrorConnectionNotPermittedOnChanReservedForRouting = -200189

const DAQmxErrorCannotConnectSrcChans = -200188

const DAQmxErrorCannotConnectChannelToItself = -200187

const DAQmxErrorChannelNotReservedForRouting = -200186

const DAQmxErrorCannotConnectChansDirectly = -200185

const DAQmxErrorChansAlreadyConnected = -200184

const DAQmxErrorChanDuplicatedInPath = -200183

const DAQmxErrorNoPathToDisconnect = -200182

const DAQmxErrorInvalidSwitchChan = -200181

const DAQmxErrorNoPathAvailableBetween2SwitchChans = -200180

const DAQmxErrorExplicitConnectionExists = -200179

const DAQmxErrorSwitchDifferentSettlingTimeWhenScanning = -200178

const DAQmxErrorOperationOnlyPermittedWhileScanning = -200177

const DAQmxErrorOperationNotPermittedWhileScanning = -200176

const DAQmxErrorHardwareNotResponding = -200175

const DAQmxErrorInvalidSampAndMasterTimebaseRateCombo = -200173

const DAQmxErrorNonZeroBufferSizeInProgIOXfer = -200172

const DAQmxErrorVirtualChanNameUsed = -200171

const DAQmxErrorPhysicalChanDoesNotExist = -200170

const DAQmxErrorMemMapOnlyForProgIOXfer = -200169

const DAQmxErrorTooManyChans = -200168

const DAQmxErrorCannotHaveCJTempWithOtherChans = -200167

const DAQmxErrorOutputBufferUnderwrite = -200166

const DAQmxErrorSensorInvalidCompletionResistance = -200163

const DAQmxErrorVoltageExcitIncompatibleWith2WireCfg = -200162

const DAQmxErrorIntExcitSrcNotAvailable = -200161

const DAQmxErrorCannotCreateChannelAfterTaskVerified = -200160

const DAQmxErrorLinesReservedForSCXIControl = -200159

const DAQmxErrorCouldNotReserveLinesForSCXIControl = -200158

const DAQmxErrorCalibrationFailed = -200157

const DAQmxErrorReferenceFrequencyInvalid = -200156

const DAQmxErrorReferenceResistanceInvalid = -200155

const DAQmxErrorReferenceCurrentInvalid = -200154

const DAQmxErrorReferenceVoltageInvalid = -200153

const DAQmxErrorEEPROMDataInvalid = -200152

const DAQmxErrorCabledModuleNotCapableOfRoutingAI = -200151

const DAQmxErrorChannelNotAvailableInParallelMode = -200150

const DAQmxErrorExternalTimebaseRateNotKnownForDelay = -200149

const DAQmxErrorFREQOUTCannotProduceDesiredFrequency = -200148

const DAQmxErrorMultipleCounterInputTask = -200147

const DAQmxErrorCounterStartPauseTriggerConflict = -200146

const DAQmxErrorCounterInputPauseTriggerAndSampleClockInvalid = -200145

const DAQmxErrorCounterOutputPauseTriggerInvalid = -200144

const DAQmxErrorCounterTimebaseRateNotSpecified = -200143

const DAQmxErrorCounterTimebaseRateNotFound = -200142

const DAQmxErrorCounterOverflow = -200141

const DAQmxErrorCounterNoTimebaseEdgesBetweenGates = -200140

const DAQmxErrorCounterMaxMinRangeFreq = -200139

const DAQmxErrorCounterMaxMinRangeTime = -200138

const DAQmxErrorSuitableTimebaseNotFoundTimeCombo = -200137

const DAQmxErrorSuitableTimebaseNotFoundFrequencyCombo = -200136

const DAQmxErrorInternalTimebaseSourceDivisorCombo = -200135

const DAQmxErrorInternalTimebaseSourceRateCombo = -200134

const DAQmxErrorInternalTimebaseRateDivisorSourceCombo = -200133

const DAQmxErrorExternalTimebaseRateNotknownForRate = -200132

const DAQmxErrorAnalogTrigChanNotFirstInScanList = -200131

const DAQmxErrorNoDivisorForExternalSignal = -200130

const DAQmxErrorAttributeInconsistentAcrossRepeatedPhysicalChannels = -200128

const DAQmxErrorCannotHandshakeWithPort0 = -200127

const DAQmxErrorControlLineConflictOnPortC = -200126

const DAQmxErrorLines4To7ConfiguredForOutput = -200125

const DAQmxErrorLines4To7ConfiguredForInput = -200124

const DAQmxErrorLines0To3ConfiguredForOutput = -200123

const DAQmxErrorLines0To3ConfiguredForInput = -200122

const DAQmxErrorPortConfiguredForOutput = -200121

const DAQmxErrorPortConfiguredForInput = -200120

const DAQmxErrorPortConfiguredForStaticDigitalOps = -200119

const DAQmxErrorPortReservedForHandshaking = -200118

const DAQmxErrorPortDoesNotSupportHandshakingDataIO = -200117

const DAQmxErrorCannotTristate8255OutputLines = -200116

const DAQmxErrorTemperatureOutOfRangeForCalibration = -200113

const DAQmxErrorCalibrationHandleInvalid = -200112

const DAQmxErrorPasswordRequired = -200111

const DAQmxErrorIncorrectPassword = -200110

const DAQmxErrorPasswordTooLong = -200109

const DAQmxErrorCalibrationSessionAlreadyOpen = -200108

const DAQmxErrorSCXIModuleIncorrect = -200107

const DAQmxErrorAttributeInconsistentAcrossChannelsOnDevice = -200106

const DAQmxErrorSCXI1122ResistanceChanNotSupportedForCfg = -200105

const DAQmxErrorBracketPairingMismatchInList = -200104

const DAQmxErrorInconsistentNumSamplesToWrite = -200103

const DAQmxErrorIncorrectDigitalPattern = -200102

const DAQmxErrorIncorrectNumChannelsToWrite = -200101

const DAQmxErrorIncorrectReadFunction = -200100

const DAQmxErrorPhysicalChannelNotSpecified = -200099

const DAQmxErrorMoreThanOneTerminal = -200098

const DAQmxErrorMoreThanOneActiveChannelSpecified = -200097

const DAQmxErrorInvalidNumberSamplesToRead = -200096

const DAQmxErrorAnalogWaveformExpected = -200095

const DAQmxErrorDigitalWaveformExpected = -200094

const DAQmxErrorActiveChannelNotSpecified = -200093

const DAQmxErrorFunctionNotSupportedForDeviceTasks = -200092

const DAQmxErrorFunctionNotInLibrary = -200091

const DAQmxErrorLibraryNotPresent = -200090

const DAQmxErrorDuplicateTask = -200089

const DAQmxErrorInvalidTask = -200088

const DAQmxErrorInvalidChannel = -200087

const DAQmxErrorInvalidSyntaxForPhysicalChannelRange = -200086

const DAQmxErrorMinNotLessThanMax = -200082

const DAQmxErrorSampleRateNumChansConvertPeriodCombo = -200081

const DAQmxErrorAODuringCounter1DMAConflict = -200079

const DAQmxErrorAIDuringCounter0DMAConflict = -200078

const DAQmxErrorInvalidAttributeValue = -200077

const DAQmxErrorSuppliedCurrentDataOutsideSpecifiedRange = -200076

const DAQmxErrorSuppliedVoltageDataOutsideSpecifiedRange = -200075

const DAQmxErrorCannotStoreCalConst = -200074

const DAQmxErrorSCXIModuleNotFound = -200073

const DAQmxErrorDuplicatePhysicalChansNotSupported = -200072

const DAQmxErrorTooManyPhysicalChansInList = -200071

const DAQmxErrorInvalidAdvanceEventTriggerType = -200070

const DAQmxErrorDeviceIsNotAValidSwitch = -200069

const DAQmxErrorDeviceDoesNotSupportScanning = -200068

const DAQmxErrorScanListCannotBeTimed = -200067

const DAQmxErrorConnectOperatorInvalidAtPointInList = -200066

const DAQmxErrorUnexpectedSwitchActionInList = -200065

const DAQmxErrorUnexpectedSeparatorInList = -200064

const DAQmxErrorExpectedTerminatorInList = -200063

const DAQmxErrorExpectedConnectOperatorInList = -200062

const DAQmxErrorExpectedSeparatorInList = -200061

const DAQmxErrorFullySpecifiedPathInListContainsRange = -200060

const DAQmxErrorConnectionSeparatorAtEndOfList = -200059

const DAQmxErrorIdentifierInListTooLong = -200058

const DAQmxErrorDuplicateDeviceIDInListWhenSettling = -200057

const DAQmxErrorChannelNameNotSpecifiedInList = -200056

const DAQmxErrorDeviceIDNotSpecifiedInList = -200055

const DAQmxErrorSemicolonDoesNotFollowRangeInList = -200054

const DAQmxErrorSwitchActionInListSpansMultipleDevices = -200053

const DAQmxErrorRangeWithoutAConnectActionInList = -200052

const DAQmxErrorInvalidIdentifierFollowingSeparatorInList = -200051

const DAQmxErrorInvalidChannelNameInList = -200050

const DAQmxErrorInvalidNumberInRepeatStatementInList = -200049

const DAQmxErrorInvalidTriggerLineInList = -200048

const DAQmxErrorInvalidIdentifierInListFollowingDeviceID = -200047

const DAQmxErrorInvalidIdentifierInListAtEndOfSwitchAction = -200046

const DAQmxErrorDeviceRemoved = -200045

const DAQmxErrorRoutingPathNotAvailable = -200044

const DAQmxErrorRoutingHardwareBusy = -200043

const DAQmxErrorRequestedSignalInversionForRoutingNotPossible = -200042

const DAQmxErrorInvalidRoutingDestinationTerminalName = -200041

const DAQmxErrorInvalidRoutingSourceTerminalName = -200040

const DAQmxErrorRoutingNotSupportedForDevice = -200039

const DAQmxErrorWaitIsLastInstructionOfLoopInScript = -200038

const DAQmxErrorClearIsLastInstructionOfLoopInScript = -200037

const DAQmxErrorInvalidLoopIterationsInScript = -200036

const DAQmxErrorRepeatLoopNestingTooDeepInScript = -200035

const DAQmxErrorMarkerPositionOutsideSubsetInScript = -200034

const DAQmxErrorSubsetStartOffsetNotAlignedInScript = -200033

const DAQmxErrorInvalidSubsetLengthInScript = -200032

const DAQmxErrorMarkerPositionNotAlignedInScript = -200031

const DAQmxErrorSubsetOutsideWaveformInScript = -200030

const DAQmxErrorMarkerOutsideWaveformInScript = -200029

const DAQmxErrorWaveformInScriptNotInMem = -200028

const DAQmxErrorKeywordExpectedInScript = -200027

const DAQmxErrorBufferNameExpectedInScript = -200026

const DAQmxErrorProcedureNameExpectedInScript = -200025

const DAQmxErrorScriptHasInvalidIdentifier = -200024

const DAQmxErrorScriptHasInvalidCharacter = -200023

const DAQmxErrorResourceAlreadyReserved = -200022

const DAQmxErrorSelfTestFailed = -200020

const DAQmxErrorADCOverrun = -200019

const DAQmxErrorDACUnderflow = -200018

const DAQmxErrorInputFIFOUnderflow = -200017

const DAQmxErrorOutputFIFOUnderflow = -200016

const DAQmxErrorSCXISerialCommunication = -200015

const DAQmxErrorDigitalTerminalSpecifiedMoreThanOnce = -200014

const DAQmxErrorDigitalOutputNotSupported = -200012

const DAQmxErrorInconsistentChannelDirections = -200011

const DAQmxErrorInputFIFOOverflow = -200010

const DAQmxErrorTimeStampOverwritten = -200009

const DAQmxErrorStopTriggerHasNotOccurred = -200008

const DAQmxErrorRecordNotAvailable = -200007

const DAQmxErrorRecordOverwritten = -200006

const DAQmxErrorDataNotAvailable = -200005

const DAQmxErrorDataOverwrittenInDeviceMemory = -200004

const DAQmxErrorDuplicatedChannel = -200003

const DAQmxWarningTimestampCounterRolledOver = 200003

const DAQmxWarningInputTerminationOverloaded = 200004

const DAQmxWarningADCOverloaded = 200005

const DAQmxWarningPLLUnlocked = 200007

const DAQmxWarningCounter0DMADuringAIConflict = 200008

const DAQmxWarningCounter1DMADuringAOConflict = 200009

const DAQmxWarningStoppedBeforeDone = 200010

const DAQmxWarningRateViolatesSettlingTime = 200011

const DAQmxWarningRateViolatesMaxADCRate = 200012

const DAQmxWarningUserDefInfoStringTooLong = 200013

const DAQmxWarningTooManyInterruptsPerSecond = 200014

const DAQmxWarningPotentialGlitchDuringWrite = 200015

const DAQmxWarningDevNotSelfCalibratedWithDAQmx = 200016

const DAQmxWarningAISampRateTooLow = 200017

const DAQmxWarningAIConvRateTooLow = 200018

const DAQmxWarningReadOffsetCoercion = 200019

const DAQmxWarningPretrigCoercion = 200020

const DAQmxWarningSampValCoercedToMax = 200021

const DAQmxWarningSampValCoercedToMin = 200022

const DAQmxWarningPropertyVersionNew = 200024

const DAQmxWarningUserDefinedInfoTooLong = 200025

const DAQmxWarningCAPIStringTruncatedToFitBuffer = 200026

const DAQmxWarningSampClkRateTooLow = 200027

const DAQmxWarningPossiblyInvalidCTRSampsInFiniteDMAAcq = 200028

const DAQmxWarningRISAcqCompletedSomeBinsNotFilled = 200029

const DAQmxWarningPXIDevTempExceedsMaxOpTemp = 200030

const DAQmxWarningOutputGainTooLowForRFFreq = 200031

const DAQmxWarningOutputGainTooHighForRFFreq = 200032

const DAQmxWarningMultipleWritesBetweenSampClks = 200033

const DAQmxWarningDeviceMayShutDownDueToHighTemp = 200034

const DAQmxWarningRateViolatesMinADCRate = 200035

const DAQmxWarningSampClkRateAboveDevSpecs = 200036

const DAQmxWarningCOPrevDAQmxWriteSettingsOverwrittenForHWTimedSinglePoint = 200037

const DAQmxWarningLowpassFilterSettlingTimeExceedsUserTimeBetween2ADCConversions = 200038

const DAQmxWarningLowpassFilterSettlingTimeExceedsDriverTimeBetween2ADCConversions = 200039

const DAQmxWarningSampClkRateViolatesSettlingTimeForGen = 200040

const DAQmxWarningInvalidCalConstValueForAI = 200041

const DAQmxWarningInvalidCalConstValueForAO = 200042

const DAQmxWarningChanCalExpired = 200043

const DAQmxWarningUnrecognizedEnumValueEncounteredInStorage = 200044

const DAQmxWarningTableCRCNotCorrect = 200045

const DAQmxWarningExternalCRCNotCorrect = 200046

const DAQmxWarningSelfCalCRCNotCorrect = 200047

const DAQmxWarningDeviceSpecExceeded = 200048

const DAQmxWarningOnlyGainCalibrated = 200049

const DAQmxWarningReversePowerProtectionActivated = 200050

const DAQmxWarningOverVoltageProtectionActivated = 200051

const DAQmxWarningBufferSizeNotMultipleOfSectorSize = 200052

const DAQmxWarningSampleRateMayCauseAcqToFail = 200053

const DAQmxWarningUserAreaCRCNotCorrect = 200054

const DAQmxWarningPowerUpInfoCRCNotCorrect = 200055

const DAQmxWarningConnectionCountHasExceededRecommendedLimit = 200056

const DAQmxWarningNetworkDeviceAlreadyAdded = 200057

const DAQmxWarningAccessoryConnectionCountIsInvalid = 200058

const DAQmxWarningUnableToDisconnectPorts = 200059

const DAQmxWarningReadRepeatedData = 200060

const DAQmxWarningPXI5600_NotConfigured = 200061

const DAQmxWarningPXI5661_IncorrectlyConfigured = 200062

const DAQmxWarningPXIe5601_NotConfigured = 200063

const DAQmxWarningPXIe5663_IncorrectlyConfigured = 200064

const DAQmxWarningPXIe5663E_IncorrectlyConfigured = 200065

const DAQmxWarningPXIe5603_NotConfigured = 200066

const DAQmxWarningPXIe5665_5603_IncorrectlyConfigured = 200067

const DAQmxWarningPXIe5667_5603_IncorrectlyConfigured = 200068

const DAQmxWarningPXIe5605_NotConfigured = 200069

const DAQmxWarningPXIe5665_5605_IncorrectlyConfigured = 200070

const DAQmxWarningPXIe5667_5605_IncorrectlyConfigured = 200071

const DAQmxWarningPXIe5606_NotConfigured = 200072

const DAQmxWarningPXIe5665_5606_IncorrectlyConfigured = 200073

const DAQmxWarningPXI5610_NotConfigured = 200074

const DAQmxWarningPXI5610_IncorrectlyConfigured = 200075

const DAQmxWarningPXIe5611_NotConfigured = 200076

const DAQmxWarningPXIe5611_IncorrectlyConfigured = 200077

const DAQmxWarningUSBHotfixForDAQ = 200078

const DAQmxWarningNoChangeSupersededByIdleBehavior = 200079

const DAQmxWarningReadNotCompleteBeforeSampClk = 209800

const DAQmxWarningWriteNotCompleteBeforeSampClk = 209801

const DAQmxWarningWaitForNextSampClkDetectedMissedSampClk = 209802

const DAQmxWarningOutputDataTransferConditionNotSupported = 209803

const DAQmxWarningTimestampMayBeInvalid = 209804

const DAQmxWarningFirstSampleTimestampInaccurate = 209805

const DAQmxErrorInterfaceObsoleted_Routing = -89169

const DAQmxErrorRoCoServiceNotAvailable_Routing = -89168

const DAQmxErrorRoutingDestTermPXIDStarXNotInSystemTimingSlot_Routing = -89167

const DAQmxErrorRoutingSrcTermPXIDStarXNotInSystemTimingSlot_Routing = -89166

const DAQmxErrorRoutingSrcTermPXIDStarInNonDStarTriggerSlot_Routing = -89165

const DAQmxErrorRoutingDestTermPXIDStarInNonDStarTriggerSlot_Routing = -89164

const DAQmxErrorRoutingDestTermPXIClk10InNotInStarTriggerSlot_Routing = -89162

const DAQmxErrorRoutingDestTermPXIClk10InNotInSystemTimingSlot_Routing = -89161

const DAQmxErrorRoutingDestTermPXIStarXNotInStarTriggerSlot_Routing = -89160

const DAQmxErrorRoutingDestTermPXIStarXNotInSystemTimingSlot_Routing = -89159

const DAQmxErrorRoutingSrcTermPXIStarXNotInStarTriggerSlot_Routing = -89158

const DAQmxErrorRoutingSrcTermPXIStarXNotInSystemTimingSlot_Routing = -89157

const DAQmxErrorRoutingSrcTermPXIStarInNonStarTriggerSlot_Routing = -89156

const DAQmxErrorRoutingDestTermPXIStarInNonStarTriggerSlot_Routing = -89155

const DAQmxErrorRoutingDestTermPXIStarInStarTriggerSlot_Routing = -89154

const DAQmxErrorRoutingDestTermPXIStarInSystemTimingSlot_Routing = -89153

const DAQmxErrorRoutingSrcTermPXIStarInStarTriggerSlot_Routing = -89152

const DAQmxErrorRoutingSrcTermPXIStarInSystemTimingSlot_Routing = -89151

const DAQmxErrorInvalidSignalModifier_Routing = -89150

const DAQmxErrorRoutingDestTermPXIClk10InNotInSlot2_Routing = -89149

const DAQmxErrorRoutingDestTermPXIStarXNotInSlot2_Routing = -89148

const DAQmxErrorRoutingSrcTermPXIStarXNotInSlot2_Routing = -89147

const DAQmxErrorRoutingSrcTermPXIStarInSlot16AndAbove_Routing = -89146

const DAQmxErrorRoutingDestTermPXIStarInSlot16AndAbove_Routing = -89145

const DAQmxErrorRoutingDestTermPXIStarInSlot2_Routing = -89144

const DAQmxErrorRoutingSrcTermPXIStarInSlot2_Routing = -89143

const DAQmxErrorRoutingDestTermPXIChassisNotIdentified_Routing = -89142

const DAQmxErrorRoutingSrcTermPXIChassisNotIdentified_Routing = -89141

const DAQmxErrorTrigLineNotFoundSingleDevRoute_Routing = -89140

const DAQmxErrorNoCommonTrigLineForRoute_Routing = -89139

const DAQmxErrorResourcesInUseForRouteInTask_Routing = -89138

const DAQmxErrorResourcesInUseForRoute_Routing = -89137

const DAQmxErrorRouteNotSupportedByHW_Routing = -89136

const DAQmxErrorResourcesInUseForInversionInTask_Routing = -89135

const DAQmxErrorResourcesInUseForInversion_Routing = -89134

const DAQmxErrorInversionNotSupportedByHW_Routing = -89133

const DAQmxErrorResourcesInUseForProperty_Routing = -89132

const DAQmxErrorRouteSrcAndDestSame_Routing = -89131

const DAQmxErrorDevAbsentOrUnavailable_Routing = -89130

const DAQmxErrorInvalidTerm_Routing = -89129

const DAQmxErrorCannotTristateTerm_Routing = -89128

const DAQmxErrorCannotTristateBusyTerm_Routing = -89127

const DAQmxErrorCouldNotReserveRequestedTrigLine_Routing = -89126

const DAQmxErrorTrigLineNotFound_Routing = -89125

const DAQmxErrorRoutingPathNotAvailable_Routing = -89124

const DAQmxErrorRoutingHardwareBusy_Routing = -89123

const DAQmxErrorRequestedSignalInversionForRoutingNotPossible_Routing = -89122

const DAQmxErrorInvalidRoutingDestinationTerminalName_Routing = -89121

const DAQmxErrorInvalidRoutingSourceTerminalName_Routing = -89120

const DAQmxErrorServiceLocatorNotAvailable_Routing = -88907

const DAQmxErrorCouldNotConnectToServer_Routing = -88900

const DAQmxErrorDeviceNameContainsSpacesOrPunctuation_Routing = -88720

const DAQmxErrorDeviceNameContainsNonprintableCharacters_Routing = -88719

const DAQmxErrorDeviceNameIsEmpty_Routing = -88718

const DAQmxErrorDeviceNameNotFound_Routing = -88717

const DAQmxErrorLocalRemoteDriverVersionMismatch_Routing = -88716

const DAQmxErrorDuplicateDeviceName_Routing = -88715

const DAQmxErrorRuntimeAborting_Routing = -88710

const DAQmxErrorRuntimeAborted_Routing = -88709

const DAQmxErrorResourceNotInPool_Routing = -88708

const DAQmxErrorDriverDeviceGUIDNotFound_Routing = -88705

const DAQmxErrorPALUSBTransactionError = -50808

const DAQmxErrorPALIsocStreamBufferError = -50807

const DAQmxErrorPALInvalidAddressComponent = -50806

const DAQmxErrorPALSharingViolation = -50805

const DAQmxErrorPALInvalidDeviceState = -50804

const DAQmxErrorPALConnectionReset = -50803

const DAQmxErrorPALConnectionAborted = -50802

const DAQmxErrorPALConnectionRefused = -50801

const DAQmxErrorPALBusResetOccurred = -50800

const DAQmxErrorPALWaitInterrupted = -50700

const DAQmxErrorPALMessageUnderflow = -50651

const DAQmxErrorPALMessageOverflow = -50650

const DAQmxErrorPALThreadAlreadyDead = -50604

const DAQmxErrorPALThreadStackSizeNotSupported = -50603

const DAQmxErrorPALThreadControllerIsNotThreadCreator = -50602

const DAQmxErrorPALThreadHasNoThreadObject = -50601

const DAQmxErrorPALThreadCouldNotRun = -50600

const DAQmxErrorPALSyncAbandoned = -50551

const DAQmxErrorPALSyncTimedOut = -50550

const DAQmxErrorPALReceiverSocketInvalid = -50503

const DAQmxErrorPALSocketListenerInvalid = -50502

const DAQmxErrorPALSocketListenerAlreadyRegistered = -50501

const DAQmxErrorPALDispatcherAlreadyExported = -50500

const DAQmxErrorPALDMALinkEventMissed = -50450

const DAQmxErrorPALBusError = -50413

const DAQmxErrorPALRetryLimitExceeded = -50412

const DAQmxErrorPALTransferOverread = -50411

const DAQmxErrorPALTransferOverwritten = -50410

const DAQmxErrorPALPhysicalBufferFull = -50409

const DAQmxErrorPALPhysicalBufferEmpty = -50408

const DAQmxErrorPALLogicalBufferFull = -50407

const DAQmxErrorPALLogicalBufferEmpty = -50406

const DAQmxErrorPALTransferAborted = -50405

const DAQmxErrorPALTransferStopped = -50404

const DAQmxErrorPALTransferInProgress = -50403

const DAQmxErrorPALTransferNotInProgress = -50402

const DAQmxErrorPALCommunicationsFault = -50401

const DAQmxErrorPALTransferTimedOut = -50400

const DAQmxErrorPALMemoryHeapNotEmpty = -50355

const DAQmxErrorPALMemoryBlockCheckFailed = -50354

const DAQmxErrorPALMemoryPageLockFailed = -50353

const DAQmxErrorPALMemoryFull = -50352

const DAQmxErrorPALMemoryAlignmentFault = -50351

const DAQmxErrorPALMemoryConfigurationFault = -50350

const DAQmxErrorPALDeviceInitializationFault = -50303

const DAQmxErrorPALDeviceNotSupported = -50302

const DAQmxErrorPALDeviceUnknown = -50301

const DAQmxErrorPALDeviceNotFound = -50300

const DAQmxErrorPALFeatureDisabled = -50265

const DAQmxErrorPALComponentBusy = -50264

const DAQmxErrorPALComponentAlreadyInstalled = -50263

const DAQmxErrorPALComponentNotUnloadable = -50262

const DAQmxErrorPALComponentNeverLoaded = -50261

const DAQmxErrorPALComponentAlreadyLoaded = -50260

const DAQmxErrorPALComponentCircularDependency = -50259

const DAQmxErrorPALComponentInitializationFault = -50258

const DAQmxErrorPALComponentImageCorrupt = -50257

const DAQmxErrorPALFeatureNotSupported = -50256

const DAQmxErrorPALFunctionNotFound = -50255

const DAQmxErrorPALFunctionObsolete = -50254

const DAQmxErrorPALComponentTooNew = -50253

const DAQmxErrorPALComponentTooOld = -50252

const DAQmxErrorPALComponentNotFound = -50251

const DAQmxErrorPALVersionMismatch = -50250

const DAQmxErrorPALFileFault = -50209

const DAQmxErrorPALFileWriteFault = -50208

const DAQmxErrorPALFileReadFault = -50207

const DAQmxErrorPALFileSeekFault = -50206

const DAQmxErrorPALFileCloseFault = -50205

const DAQmxErrorPALFileOpenFault = -50204

const DAQmxErrorPALDiskFull = -50203

const DAQmxErrorPALOSFault = -50202

const DAQmxErrorPALOSInitializationFault = -50201

const DAQmxErrorPALOSUnsupported = -50200

const DAQmxErrorPALCalculationOverflow = -50175

const DAQmxErrorPALHardwareFault = -50152

const DAQmxErrorPALFirmwareFault = -50151

const DAQmxErrorPALSoftwareFault = -50150

const DAQmxErrorPALMessageQueueFull = -50108

const DAQmxErrorPALResourceAmbiguous = -50107

const DAQmxErrorPALResourceBusy = -50106

const DAQmxErrorPALResourceInitialized = -50105

const DAQmxErrorPALResourceNotInitialized = -50104

const DAQmxErrorPALResourceReserved = -50103

const DAQmxErrorPALResourceNotReserved = -50102

const DAQmxErrorPALResourceNotAvailable = -50101

const DAQmxErrorPALResourceOwnedBySystem = -50100

const DAQmxErrorPALBadToken = -50020

const DAQmxErrorPALBadThreadMultitask = -50019

const DAQmxErrorPALBadLibrarySpecifier = -50018

const DAQmxErrorPALBadAddressSpace = -50017

const DAQmxErrorPALBadWindowType = -50016

const DAQmxErrorPALBadAddressClass = -50015

const DAQmxErrorPALBadWriteCount = -50014

const DAQmxErrorPALBadWriteOffset = -50013

const DAQmxErrorPALBadWriteMode = -50012

const DAQmxErrorPALBadReadCount = -50011

const DAQmxErrorPALBadReadOffset = -50010

const DAQmxErrorPALBadReadMode = -50009

const DAQmxErrorPALBadCount = -50008

const DAQmxErrorPALBadOffset = -50007

const DAQmxErrorPALBadMode = -50006

const DAQmxErrorPALBadDataSize = -50005

const DAQmxErrorPALBadPointer = -50004

const DAQmxErrorPALBadSelector = -50003

const DAQmxErrorPALBadDevice = -50002

const DAQmxErrorPALIrrelevantAttribute = -50001

const DAQmxErrorPALValueConflict = -50000

const DAQmxWarningPALValueConflict = 50000

const DAQmxWarningPALIrrelevantAttribute = 50001

const DAQmxWarningPALBadDevice = 50002

const DAQmxWarningPALBadSelector = 50003

const DAQmxWarningPALBadPointer = 50004

const DAQmxWarningPALBadDataSize = 50005

const DAQmxWarningPALBadMode = 50006

const DAQmxWarningPALBadOffset = 50007

const DAQmxWarningPALBadCount = 50008

const DAQmxWarningPALBadReadMode = 50009

const DAQmxWarningPALBadReadOffset = 50010

const DAQmxWarningPALBadReadCount = 50011

const DAQmxWarningPALBadWriteMode = 50012

const DAQmxWarningPALBadWriteOffset = 50013

const DAQmxWarningPALBadWriteCount = 50014

const DAQmxWarningPALBadAddressClass = 50015

const DAQmxWarningPALBadWindowType = 50016

const DAQmxWarningPALBadThreadMultitask = 50019

const DAQmxWarningPALResourceOwnedBySystem = 50100

const DAQmxWarningPALResourceNotAvailable = 50101

const DAQmxWarningPALResourceNotReserved = 50102

const DAQmxWarningPALResourceReserved = 50103

const DAQmxWarningPALResourceNotInitialized = 50104

const DAQmxWarningPALResourceInitialized = 50105

const DAQmxWarningPALResourceBusy = 50106

const DAQmxWarningPALResourceAmbiguous = 50107

const DAQmxWarningPALFirmwareFault = 50151

const DAQmxWarningPALHardwareFault = 50152

const DAQmxWarningPALOSUnsupported = 50200

const DAQmxWarningPALOSFault = 50202

const DAQmxWarningPALFunctionObsolete = 50254

const DAQmxWarningPALFunctionNotFound = 50255

const DAQmxWarningPALFeatureNotSupported = 50256

const DAQmxWarningPALComponentInitializationFault = 50258

const DAQmxWarningPALComponentAlreadyLoaded = 50260

const DAQmxWarningPALComponentNotUnloadable = 50262

const DAQmxWarningPALMemoryAlignmentFault = 50351

const DAQmxWarningPALMemoryHeapNotEmpty = 50355

const DAQmxWarningPALTransferNotInProgress = 50402

const DAQmxWarningPALTransferInProgress = 50403

const DAQmxWarningPALTransferStopped = 50404

const DAQmxWarningPALTransferAborted = 50405

const DAQmxWarningPALLogicalBufferEmpty = 50406

const DAQmxWarningPALLogicalBufferFull = 50407

const DAQmxWarningPALPhysicalBufferEmpty = 50408

const DAQmxWarningPALPhysicalBufferFull = 50409

const DAQmxWarningPALTransferOverwritten = 50410

const DAQmxWarningPALTransferOverread = 50411

const DAQmxWarningPALDispatcherAlreadyExported = 50500

const DAQmxWarningPALSyncAbandoned = 50551


# Public, not exported: the raw C API under NI's names.
public int8, uInt8, int16, uInt16, int32, uInt32
public float32, float64, int64, uInt64, CVITime, CVIAbsoluteTime
public bool32, TaskHandle, CalHandle, DAQmxLoadTask, DAQmxCreateTask, DAQmxAddGlobalChansToTask
public DAQmxStartTask, DAQmxStopTask, DAQmxClearTask, DAQmxWaitUntilTaskDone, DAQmxWaitForValidTimestamp, DAQmxIsTaskDone
public DAQmxTaskControl, DAQmxGetNthTaskChannel, DAQmxGetNthTaskDevice, DAQmxGetTaskAttribute, DAQmxEveryNSamplesEventCallbackPtr, DAQmxDoneEventCallbackPtr
public DAQmxSignalEventCallbackPtr, DAQmxRegisterEveryNSamplesEvent, DAQmxRegisterDoneEvent, DAQmxRegisterSignalEvent, DAQmxCreateAIVoltageChan, DAQmxCreateAICurrentChan
public DAQmxCreateAIVoltageRMSChan, DAQmxCreateAICurrentRMSChan, DAQmxCreateAIThrmcplChan, DAQmxCreateAIRTDChan, DAQmxCreateAIThrmstrChanIex, DAQmxCreateAIThrmstrChanVex
public DAQmxCreateAIFreqVoltageChan, DAQmxCreateAIResistanceChan, DAQmxCreateAIStrainGageChan, DAQmxCreateAIRosetteStrainGageChan, DAQmxCreateAIForceBridgeTwoPointLinChan, DAQmxCreateAIForceBridgeTableChan
public DAQmxCreateAIForceBridgePolynomialChan, DAQmxCreateAIPressureBridgeTwoPointLinChan, DAQmxCreateAIPressureBridgeTableChan, DAQmxCreateAIPressureBridgePolynomialChan, DAQmxCreateAITorqueBridgeTwoPointLinChan, DAQmxCreateAITorqueBridgeTableChan
public DAQmxCreateAITorqueBridgePolynomialChan, DAQmxCreateAIBridgeChan, DAQmxCreateAIVoltageChanWithExcit, DAQmxCreateAITempBuiltInSensorChan, DAQmxCreateAIAccelChan, DAQmxCreateAIVelocityIEPEChan
public DAQmxCreateAIForceIEPEChan, DAQmxCreateAIMicrophoneChan, DAQmxCreateAIChargeChan, DAQmxCreateAIAccelChargeChan, DAQmxCreateAIAccel4WireDCVoltageChan, DAQmxCreateAIPosLVDTChan
public DAQmxCreateAIPosRVDTChan, DAQmxCreateAIPosEddyCurrProxProbeChan, DAQmxCreateAIDeviceTempChan, DAQmxCreateTEDSAIVoltageChan, DAQmxCreateTEDSAICurrentChan, DAQmxCreateTEDSAIThrmcplChan
public DAQmxCreateTEDSAIRTDChan, DAQmxCreateTEDSAIThrmstrChanIex, DAQmxCreateTEDSAIThrmstrChanVex, DAQmxCreateTEDSAIResistanceChan, DAQmxCreateTEDSAIStrainGageChan, DAQmxCreateTEDSAIForceBridgeChan
public DAQmxCreateTEDSAIPressureBridgeChan, DAQmxCreateTEDSAITorqueBridgeChan, DAQmxCreateTEDSAIBridgeChan, DAQmxCreateTEDSAIVoltageChanWithExcit, DAQmxCreateTEDSAIAccelChan, DAQmxCreateTEDSAIForceIEPEChan
public DAQmxCreateTEDSAIMicrophoneChan, DAQmxCreateTEDSAIPosLVDTChan, DAQmxCreateTEDSAIPosRVDTChan, DAQmxCreateAOVoltageChan, DAQmxCreateAOCurrentChan, DAQmxCreateAOFuncGenChan
public DAQmxCreateDIChan, DAQmxCreateDOChan, DAQmxCreateCIFreqChan, DAQmxCreateCIPeriodChan, DAQmxCreateCICountEdgesChan, DAQmxCreateCIDutyCycleChan
public DAQmxCreateCIPulseWidthChan, DAQmxCreateCISemiPeriodChan, DAQmxCreateCITwoEdgeSepChan, DAQmxCreateCIPulseChanFreq, DAQmxCreateCIPulseChanTime, DAQmxCreateCIPulseChanTicks
public DAQmxCreateCILinEncoderChan, DAQmxCreateCIAngEncoderChan, DAQmxCreateCILinVelocityChan, DAQmxCreateCIAngVelocityChan, DAQmxCreateCIGPSTimestampChan, DAQmxCreateCOPulseChanFreq
public DAQmxCreateCOPulseChanTime, DAQmxCreateCOPulseChanTicks, DAQmxCreateAIPowerChan, DAQmxCreateAICalculatedPowerChan, DAQmxGetAIChanCalCalDate, DAQmxSetAIChanCalCalDate
public DAQmxGetAIChanCalExpDate, DAQmxSetAIChanCalExpDate, DAQmxGetChanAttribute, DAQmxSetChanAttribute, DAQmxResetChanAttribute, DAQmxCfgSampClkTiming
public DAQmxCfgHandshakingTiming, DAQmxCfgBurstHandshakingTimingImportClock, DAQmxCfgBurstHandshakingTimingExportClock, DAQmxCfgChangeDetectionTiming, DAQmxCfgImplicitTiming, DAQmxCfgPipelinedSampClkTiming
public DAQmxGetTimingAttribute, DAQmxSetTimingAttribute, DAQmxResetTimingAttribute, DAQmxGetTimingAttributeEx, DAQmxSetTimingAttributeEx, DAQmxResetTimingAttributeEx
public DAQmxDisableStartTrig, DAQmxCfgDigEdgeStartTrig, DAQmxCfgAnlgEdgeStartTrig, DAQmxCfgAnlgMultiEdgeStartTrig, DAQmxCfgAnlgWindowStartTrig, DAQmxCfgTimeStartTrig
public DAQmxCfgDigPatternStartTrig, DAQmxDisableRefTrig, DAQmxCfgDigEdgeRefTrig, DAQmxCfgAnlgEdgeRefTrig, DAQmxCfgAnlgMultiEdgeRefTrig, DAQmxCfgAnlgMultiEdgeRefTrigEx
public DAQmxCfgAnlgWindowRefTrig, DAQmxCfgDigPatternRefTrig, DAQmxGetTrigAttribute, DAQmxSetTrigAttribute, DAQmxResetTrigAttribute, DAQmxReadAnalogF64
public DAQmxReadAnalogScalarF64, DAQmxReadBinaryI16, DAQmxReadBinaryU16, DAQmxReadBinaryI32, DAQmxReadBinaryU32, DAQmxReadDigitalU8
public DAQmxReadDigitalU16, DAQmxReadDigitalU32, DAQmxReadDigitalScalarU32, DAQmxReadDigitalLines, DAQmxReadCounterF64, DAQmxReadCounterU32
public DAQmxReadCounterF64Ex, DAQmxReadCounterU32Ex, DAQmxReadCounterScalarF64, DAQmxReadCounterScalarU32, DAQmxReadPowerF64, DAQmxReadPowerBinaryI16
public DAQmxReadPowerScalarF64, DAQmxReadCtrFreq, DAQmxReadCtrTime, DAQmxReadCtrTicks, DAQmxReadCtrFreqScalar, DAQmxReadCtrTimeScalar
public DAQmxReadCtrTicksScalar, DAQmxReadRaw, DAQmxGetNthTaskReadChannel, DAQmxGetReadAttribute, DAQmxSetReadAttribute, DAQmxResetReadAttribute
public DAQmxConfigureLogging, DAQmxStartNewFile, DAQmxWriteAnalogF64, DAQmxWriteAnalogScalarF64, DAQmxWriteBinaryI16, DAQmxWriteBinaryU16
public DAQmxWriteBinaryI32, DAQmxWriteBinaryU32, DAQmxWriteDigitalU8, DAQmxWriteDigitalU16, DAQmxWriteDigitalU32, DAQmxWriteDigitalScalarU32
public DAQmxWriteDigitalLines, DAQmxWriteCtrFreq, DAQmxWriteCtrFreqScalar, DAQmxWriteCtrTime, DAQmxWriteCtrTimeScalar, DAQmxWriteCtrTicks
public DAQmxWriteCtrTicksScalar, DAQmxWriteRaw, DAQmxGetWriteAttribute, DAQmxSetWriteAttribute, DAQmxResetWriteAttribute, DAQmxExportSignal
public DAQmxGetExportedSignalAttribute, DAQmxSetExportedSignalAttribute, DAQmxResetExportedSignalAttribute, DAQmxCreateLinScale, DAQmxCreateMapScale, DAQmxCreatePolynomialScale
public DAQmxCreateTableScale, DAQmxCalculateReversePolyCoeff, DAQmxGetScaleAttribute, DAQmxSetScaleAttribute, DAQmxCfgInputBuffer, DAQmxCfgOutputBuffer
public DAQmxGetBufferAttribute, DAQmxSetBufferAttribute, DAQmxResetBufferAttribute, DAQmxSwitchCreateScanList, DAQmxSwitchCreateScanListEx, DAQmxSwitchConnect
public DAQmxSwitchConnectMulti, DAQmxSwitchDisconnect, DAQmxSwitchDisconnectMulti, DAQmxSwitchDisconnectAll, DAQmxSwitchSetTopologyAndReset, DAQmxSwitchFindPath
public DAQmxSwitchOpenRelays, DAQmxSwitchCloseRelays, DAQmxSwitchGetSingleRelayCount, DAQmxSwitchGetMultiRelayCount, DAQmxSwitchGetSingleRelayPos, DAQmxSwitchGetMultiRelayPos
public DAQmxSwitchWaitForSettling, DAQmxGetSwitchChanAttribute, DAQmxSetSwitchChanAttribute, DAQmxGetSwitchDeviceAttribute, DAQmxSetSwitchDeviceAttribute, DAQmxGetSwitchScanAttribute
public DAQmxSetSwitchScanAttribute, DAQmxResetSwitchScanAttribute, DAQmxDisableAdvTrig, DAQmxCfgDigEdgeAdvTrig, DAQmxSendSoftwareTrigger, DAQmxConnectTerms
public DAQmxDisconnectTerms, DAQmxTristateOutputTerm, DAQmxResetDevice, DAQmxSelfTestDevice, DAQmxGetDeviceAttribute, DAQmxCreateWatchdogTimerTask
public DAQmxCreateWatchdogTimerTaskEx, DAQmxControlWatchdogTask, DAQmxCfgWatchdogAOExpirStates, DAQmxCfgWatchdogCOExpirStates, DAQmxCfgWatchdogDOExpirStates, DAQmxGetWatchdogAttribute
public DAQmxSetWatchdogAttribute, DAQmxResetWatchdogAttribute, DAQmxSelfCal, DAQmxPerformBridgeOffsetNullingCal, DAQmxPerformBridgeOffsetNullingCalEx, DAQmxPerformThrmcplLeadOffsetNullingCal
public DAQmxPerformStrainShuntCal, DAQmxPerformStrainShuntCalEx, DAQmxPerformBridgeShuntCal, DAQmxPerformBridgeShuntCalEx, DAQmxGetSelfCalLastDateAndTime, DAQmxGetSelfCalLastDateAndTimeEx
public DAQmxGetExtCalLastDateAndTime, DAQmxGetExtCalLastDateAndTimeEx, DAQmxRestoreLastExtCalConst, DAQmxESeriesCalAdjust, DAQmxMSeriesCalAdjust, DAQmxSSeriesCalAdjust
public DAQmxSCBaseboardCalAdjust, DAQmxAOSeriesCalAdjust, DAQmxXSeriesCalAdjust, DAQmxAdjust64xxCal, DAQmxDeviceSupportsCal, DAQmxGetCalInfoAttribute
public DAQmxSetCalInfoAttribute, DAQmxInitExtCal, DAQmxCloseExtCal, DAQmxChangeExtCalPassword, DAQmxDSASetCalTemp, DAQmxAdjustDSAAICal
public DAQmxAdjustDSAAICalEx, DAQmxAdjustDSAAICalWithGainAndCoupling, DAQmxAdjustDSAAOCal, DAQmxAdjust4610Cal, DAQmxAdjustDSATimebaseCal, DAQmxAdjustDSAAOTimebaseCal
public DAQmxSetupDSAAOTimebaseCal, DAQmxGet4463AdjustPoints, DAQmxAdjust4463Cal, DAQmxSetup4463Cal, DAQmxSetup4480Cal, DAQmxAdjustTIOTimebaseCal
public DAQmxAdjust4204Cal, DAQmxAdjust4220Cal, DAQmxAdjust4224Cal, DAQmxAdjust4225Cal, DAQmxSetup433xCal, DAQmxAdjust433xCal
public DAQmxSetup4339Cal, DAQmxAdjust4339Cal, DAQmxGet4339CalAdjustPoints, DAQmxAdjust4300Cal, DAQmxSetup4302Cal, DAQmxGet4302CalAdjustPoints
public DAQmxAdjust4302Cal, DAQmxSetup4303Cal, DAQmxGet4303CalAdjustPoints, DAQmxAdjust4303Cal, DAQmxSetup4304Cal, DAQmxGet4304CalAdjustPoints
public DAQmxAdjust4304Cal, DAQmxSetup4305Cal, DAQmxGet4305CalAdjustPoints, DAQmxAdjust4305Cal, DAQmxAdjust4309Cal, DAQmxAdjust4310Cal
public DAQmxAdjust4311Cal, DAQmxAdjust4353Cal, DAQmxAdjust4357Cal, DAQmxSetup4322Cal, DAQmxAdjust4322Cal, DAQmxGet4322CalAdjustPoints
public DAQmxConnectSCExpressCalAccChans, DAQmxDisconnectSCExpressCalAccChans, DAQmxGetPossibleSCExpressCalAccConnections, DAQmxSetSCExpressCalAccBridgeOutput, DAQmxFieldDAQSetCalTemp, DAQmxGet11601CalAdjustPoints
public DAQmxAdjust11601Cal, DAQmxGet11603CalAdjustPoints, DAQmxAdjust11603Cal, DAQmxSetup11605Cal, DAQmxGet11605CalAdjustPoints, DAQmxAdjust11605Cal
public DAQmxGet11613CalAdjustPoints, DAQmxAdjust11613Cal, DAQmxGet11614CalAdjustPoints, DAQmxAdjust11614Cal, DAQmxSetup11634Cal, DAQmxGet11634CalAdjustPoints
public DAQmxAdjust11634Cal, DAQmxSetup11637Cal, DAQmxAdjust11637Cal, DAQmxGet9201CalAdjustPoints, DAQmxCSeriesSetCalTemp, DAQmxAdjust9201Cal
public DAQmxGet9202CalAdjustPoints, DAQmxAdjust9202Cal, DAQmxGet9203CalAdjustPoints, DAQmxAdjust9203GainCal, DAQmxAdjust9203OffsetCal, DAQmxAdjust9204Cal
public DAQmxAdjust9205Cal, DAQmxAdjust9206Cal, DAQmxGet9207CalAdjustPoints, DAQmxAdjust9207GainCal, DAQmxAdjust9207OffsetCal, DAQmxGet9208CalAdjustPoints
public DAQmxAdjust9208GainCal, DAQmxAdjust9208OffsetCal, DAQmxGet9209CalAdjustPoints, DAQmxAdjust9209GainCal, DAQmxAdjust9209OffsetCal, DAQmxAdjust9210Cal
public DAQmxAdjust9211Cal, DAQmxGet9212CalAdjustPoints, DAQmxAdjust9212Cal, DAQmxGet9213CalAdjustPoints, DAQmxAdjust9213Cal, DAQmxGet9214CalAdjustPoints
public DAQmxAdjust9214Cal, DAQmxGet9215CalAdjustPoints, DAQmxAdjust9215Cal, DAQmxGet9216CalAdjustPoints, DAQmxAdjust9216Cal, DAQmxGet9217CalAdjustPoints
public DAQmxAdjust9217Cal, DAQmxSetup9218Cal, DAQmxGet9218CalAdjustPoints, DAQmxAdjust9218Cal, DAQmxSetup9219Cal, DAQmxGet9219CalAdjustPoints
public DAQmxAdjust9219Cal, DAQmxGet9220CalAdjustPoints, DAQmxAdjust9220Cal, DAQmxGet9221CalAdjustPoints, DAQmxAdjust9221Cal, DAQmxGet9222CalAdjustPoints
public DAQmxAdjust9222Cal, DAQmxGet9223CalAdjustPoints, DAQmxAdjust9223Cal, DAQmxGet9224CalAdjustPoints, DAQmxAdjust9224Cal, DAQmxGet9225CalAdjustPoints
public DAQmxAdjust9225Cal, DAQmxGet9226CalAdjustPoints, DAQmxAdjust9226Cal, DAQmxGet9227CalAdjustPoints, DAQmxAdjust9227Cal, DAQmxGet9228CalAdjustPoints
public DAQmxAdjust9228Cal, DAQmxGet9229CalAdjustPoints, DAQmxAdjust9229Cal, DAQmxGet9230CalAdjustPoints, DAQmxAdjust9230Cal, DAQmxGet9231CalAdjustPoints
public DAQmxAdjust9231Cal, DAQmxGet9232CalAdjustPoints, DAQmxAdjust9232Cal, DAQmxGet9234CalAdjustPoints, DAQmxAdjust9234GainCal, DAQmxAdjust9234OffsetCal
public DAQmxGet9238CalAdjustPoints, DAQmxAdjust9238Cal, DAQmxGet9239CalAdjustPoints, DAQmxAdjust9239Cal, DAQmxGet9242CalAdjustPoints, DAQmxSetup9242Cal
public DAQmxAdjust9242Cal, DAQmxGet9244CalAdjustPoints, DAQmxSetup9244Cal, DAQmxAdjust9244Cal, DAQmxGet9246CalAdjustPoints, DAQmxAdjust9246Cal
public DAQmxGet9247CalAdjustPoints, DAQmxAdjust9247Cal, DAQmxGet9250CalAdjustPoints, DAQmxAdjust9250Cal, DAQmxGet9251CalAdjustPoints, DAQmxAdjust9251Cal
public DAQmxGet9252CalAdjustPoints, DAQmxAdjust9252Cal, DAQmxGet9253CalAdjustPoints, DAQmxAdjust9253Cal, DAQmxGet9260CalAdjustPoints, DAQmxSetup9260Cal
public DAQmxAdjust9260Cal, DAQmxGet9262CalAdjustPoints, DAQmxSetup9262Cal, DAQmxAdjust9262Cal, DAQmxGet9263CalAdjustPoints, DAQmxSetup9263Cal
public DAQmxAdjust9263Cal, DAQmxGet9264CalAdjustPoints, DAQmxSetup9264Cal, DAQmxAdjust9264Cal, DAQmxGet9265CalAdjustPoints, DAQmxSetup9265Cal
public DAQmxAdjust9265Cal, DAQmxGet9266CalAdjustPoints, DAQmxSetup9266Cal, DAQmxAdjust9266Cal, DAQmxGet9269CalAdjustPoints, DAQmxSetup9269Cal
public DAQmxAdjust9269Cal, DAQmxGet9313CalAdjustPoints, DAQmxAdjust9313Cal, DAQmxGet9320CalAdjustPoints, DAQmxAdjust9320Cal, DAQmxGet9628AICalAdjustPoints
public DAQmxAdjust9628AICal, DAQmxGet9629AICalAdjustPoints, DAQmxAdjust9629AICal, DAQmxGet9638AICalAdjustPoints, DAQmxAdjust9638AICal, DAQmxGet9628AOCalAdjustPoints
public DAQmxSetup9628AOCal, DAQmxAdjust9628AOCal, DAQmxGet9629AOCalAdjustPoints, DAQmxSetup9629AOCal, DAQmxAdjust9629AOCal, DAQmxGet9638AOCalAdjustPoints
public DAQmxSetup9638AOCal, DAQmxAdjust9638AOCal, DAQmxGet9775CalAdjustPoints, DAQmxAdjust9775Cal, DAQmxGet15110CalAdjustPoints, DAQmxSetup15110Cal
public DAQmxAdjust15110Cal, DAQmxAdjust15100Cal, DAQmxGet15200CalAdjustPoints, DAQmxSetup15200Cal, DAQmxAdjust15200Cal, DAQmxSetup1102Cal
public DAQmxAdjust1102Cal, DAQmxSetup1104Cal, DAQmxAdjust1104Cal, DAQmxSetup1112Cal, DAQmxAdjust1112Cal, DAQmxSetup1122Cal
public DAQmxAdjust1122Cal, DAQmxSetup1124Cal, DAQmxAdjust1124Cal, DAQmxSetup1125Cal, DAQmxAdjust1125Cal, DAQmxSetup1126Cal
public DAQmxAdjust1126Cal, DAQmxSetup1141Cal, DAQmxAdjust1141Cal, DAQmxSetup1142Cal, DAQmxAdjust1142Cal, DAQmxSetup1143Cal
public DAQmxAdjust1143Cal, DAQmxSetup1502Cal, DAQmxAdjust1502Cal, DAQmxSetup1503Cal, DAQmxAdjust1503Cal, DAQmxAdjust1503CurrentCal
public DAQmxSetup1520Cal, DAQmxAdjust1520Cal, DAQmxSetup1521Cal, DAQmxAdjust1521Cal, DAQmxSetup153xCal, DAQmxAdjust153xCal
public DAQmxSetup1540Cal, DAQmxAdjust1540Cal, DAQmxConfigureTEDS, DAQmxClearTEDS, DAQmxWriteToTEDSFromArray, DAQmxWriteToTEDSFromFile
public DAQmxGetPhysicalChanAttribute, DAQmxWriteIDPinMemory, DAQmxReadIDPinMemory, DAQmxWaitForNextSampleClock, DAQmxGetRealTimeAttribute, DAQmxSetRealTimeAttribute
public DAQmxResetRealTimeAttribute, DAQmxIsReadOrWriteLate, DAQmxSaveTask, DAQmxSaveGlobalChan, DAQmxSaveScale, DAQmxDeleteSavedTask
public DAQmxDeleteSavedGlobalChan, DAQmxDeleteSavedScale, DAQmxGetPersistedTaskAttribute, DAQmxGetPersistedChanAttribute, DAQmxGetPersistedScaleAttribute, DAQmxGetSystemInfoAttribute
public DAQmxSetDigitalPowerUpStates, DAQmxSetDigitalPowerUpStatesEx, DAQmxGetDigitalPowerUpStates, DAQmxGetDigitalPowerUpStatesEx, DAQmxSetDigitalPullUpPullDownStates, DAQmxSetDigitalPullUpPullDownStatesEx
public DAQmxGetDigitalPullUpPullDownStates, DAQmxGetDigitalPullUpPullDownStatesEx, DAQmxSetAnalogPowerUpStates, DAQmxSetAnalogPowerUpStatesWithOutputType, DAQmxGetAnalogPowerUpStates, DAQmxGetAnalogPowerUpStatesWithOutputType
public DAQmxSetDigitalLogicFamilyPowerUpState, DAQmxGetDigitalLogicFamilyPowerUpState, DAQmxAddNetworkDevice, DAQmxDeleteNetworkDevice, DAQmxReserveNetworkDevice, DAQmxUnreserveNetworkDevice
public DAQmxAutoConfigureCDAQSyncConnections, DAQmxGetAutoConfiguredCDAQSyncConnections, DAQmxAreConfiguredCDAQSyncPortsDisconnected, DAQmxGetDisconnectedCDAQSyncPorts, DAQmxAddCDAQSyncConnection, DAQmxRemoveCDAQSyncConnection
public DAQmxGetErrorString, DAQmxGetExtendedErrorInfo, DAQmxGetBufInputBufSize, DAQmxSetBufInputBufSize, DAQmxResetBufInputBufSize, DAQmxGetBufInputOnbrdBufSize
public DAQmxGetBufOutputBufSize, DAQmxSetBufOutputBufSize, DAQmxResetBufOutputBufSize, DAQmxGetBufOutputOnbrdBufSize, DAQmxSetBufOutputOnbrdBufSize, DAQmxResetBufOutputOnbrdBufSize
public DAQmxGetSelfCalSupported, DAQmxGetSelfCalLastTemp, DAQmxGetExtCalRecommendedInterval, DAQmxGetExtCalLastTemp, DAQmxGetCalUserDefinedInfo, DAQmxSetCalUserDefinedInfo
public DAQmxGetCalUserDefinedInfoMaxSize, DAQmxGetCalDevTemp, DAQmxGetCalAccConnectionCount, DAQmxSetCalAccConnectionCount, DAQmxGetCalRecommendedAccConnectionCountLimit, DAQmxGetAIMax
public DAQmxSetAIMax, DAQmxResetAIMax, DAQmxGetAIMin, DAQmxSetAIMin, DAQmxResetAIMin, DAQmxGetAICustomScaleName
public DAQmxSetAICustomScaleName, DAQmxResetAICustomScaleName, DAQmxGetAIMeasType, DAQmxGetAIVoltageUnits, DAQmxSetAIVoltageUnits, DAQmxResetAIVoltageUnits
public DAQmxGetAIVoltagedBRef, DAQmxSetAIVoltagedBRef, DAQmxResetAIVoltagedBRef, DAQmxGetAIVoltageACRMSUnits, DAQmxSetAIVoltageACRMSUnits, DAQmxResetAIVoltageACRMSUnits
public DAQmxGetAITempUnits, DAQmxSetAITempUnits, DAQmxResetAITempUnits, DAQmxGetAIThrmcplType, DAQmxSetAIThrmcplType, DAQmxResetAIThrmcplType
public DAQmxGetAIThrmcplScaleType, DAQmxSetAIThrmcplScaleType, DAQmxResetAIThrmcplScaleType, DAQmxGetAIThrmcplCJCSrc, DAQmxGetAIThrmcplCJCVal, DAQmxSetAIThrmcplCJCVal
public DAQmxResetAIThrmcplCJCVal, DAQmxGetAIThrmcplCJCChan, DAQmxGetAIRTDType, DAQmxSetAIRTDType, DAQmxResetAIRTDType, DAQmxGetAIRTDR0
public DAQmxSetAIRTDR0, DAQmxResetAIRTDR0, DAQmxGetAIRTDA, DAQmxSetAIRTDA, DAQmxResetAIRTDA, DAQmxGetAIRTDB
public DAQmxSetAIRTDB, DAQmxResetAIRTDB, DAQmxGetAIRTDC, DAQmxSetAIRTDC, DAQmxResetAIRTDC, DAQmxGetAIThrmstrA
public DAQmxSetAIThrmstrA, DAQmxResetAIThrmstrA, DAQmxGetAIThrmstrB, DAQmxSetAIThrmstrB, DAQmxResetAIThrmstrB, DAQmxGetAIThrmstrC
public DAQmxSetAIThrmstrC, DAQmxResetAIThrmstrC, DAQmxGetAIThrmstrR1, DAQmxSetAIThrmstrR1, DAQmxResetAIThrmstrR1, DAQmxGetAIForceReadFromChan
public DAQmxSetAIForceReadFromChan, DAQmxResetAIForceReadFromChan, DAQmxGetAICurrentUnits, DAQmxSetAICurrentUnits, DAQmxResetAICurrentUnits, DAQmxGetAICurrentACRMSUnits
public DAQmxSetAICurrentACRMSUnits, DAQmxResetAICurrentACRMSUnits, DAQmxGetAIStrainUnits, DAQmxSetAIStrainUnits, DAQmxResetAIStrainUnits, DAQmxGetAIStrainGageForceReadFromChan
public DAQmxSetAIStrainGageForceReadFromChan, DAQmxResetAIStrainGageForceReadFromChan, DAQmxGetAIStrainGageGageFactor, DAQmxSetAIStrainGageGageFactor, DAQmxResetAIStrainGageGageFactor, DAQmxGetAIStrainGagePoissonRatio
public DAQmxSetAIStrainGagePoissonRatio, DAQmxResetAIStrainGagePoissonRatio, DAQmxGetAIStrainGageCfg, DAQmxSetAIStrainGageCfg, DAQmxResetAIStrainGageCfg, DAQmxGetAIRosetteStrainGageRosetteType
public DAQmxGetAIRosetteStrainGageOrientation, DAQmxSetAIRosetteStrainGageOrientation, DAQmxResetAIRosetteStrainGageOrientation, DAQmxGetAIRosetteStrainGageStrainChans, DAQmxGetAIRosetteStrainGageRosetteMeasType, DAQmxSetAIRosetteStrainGageRosetteMeasType
public DAQmxResetAIRosetteStrainGageRosetteMeasType, DAQmxGetAIResistanceUnits, DAQmxSetAIResistanceUnits, DAQmxResetAIResistanceUnits, DAQmxGetAIFreqUnits, DAQmxSetAIFreqUnits
public DAQmxResetAIFreqUnits, DAQmxGetAIFreqThreshVoltage, DAQmxSetAIFreqThreshVoltage, DAQmxResetAIFreqThreshVoltage, DAQmxGetAIFreqHyst, DAQmxSetAIFreqHyst
public DAQmxResetAIFreqHyst, DAQmxGetAILVDTUnits, DAQmxSetAILVDTUnits, DAQmxResetAILVDTUnits, DAQmxGetAILVDTSensitivity, DAQmxSetAILVDTSensitivity
public DAQmxResetAILVDTSensitivity, DAQmxGetAILVDTSensitivityUnits, DAQmxSetAILVDTSensitivityUnits, DAQmxResetAILVDTSensitivityUnits, DAQmxGetAIRVDTUnits, DAQmxSetAIRVDTUnits
public DAQmxResetAIRVDTUnits, DAQmxGetAIRVDTSensitivity, DAQmxSetAIRVDTSensitivity, DAQmxResetAIRVDTSensitivity, DAQmxGetAIRVDTSensitivityUnits, DAQmxSetAIRVDTSensitivityUnits
public DAQmxResetAIRVDTSensitivityUnits, DAQmxGetAIEddyCurrentProxProbeUnits, DAQmxSetAIEddyCurrentProxProbeUnits, DAQmxResetAIEddyCurrentProxProbeUnits, DAQmxGetAIEddyCurrentProxProbeSensitivity, DAQmxSetAIEddyCurrentProxProbeSensitivity
public DAQmxResetAIEddyCurrentProxProbeSensitivity, DAQmxGetAIEddyCurrentProxProbeSensitivityUnits, DAQmxSetAIEddyCurrentProxProbeSensitivityUnits, DAQmxResetAIEddyCurrentProxProbeSensitivityUnits, DAQmxGetAIPowerUnits, DAQmxSetAIPowerUnits
public DAQmxResetAIPowerUnits, DAQmxGetAICalculatedPowerVoltageMax, DAQmxSetAICalculatedPowerVoltageMax, DAQmxResetAICalculatedPowerVoltageMax, DAQmxGetAICalculatedPowerVoltageMin, DAQmxSetAICalculatedPowerVoltageMin
public DAQmxResetAICalculatedPowerVoltageMin, DAQmxGetAICalculatedPowerCurrentMax, DAQmxSetAICalculatedPowerCurrentMax, DAQmxResetAICalculatedPowerCurrentMax, DAQmxGetAICalculatedPowerCurrentMin, DAQmxSetAICalculatedPowerCurrentMin
public DAQmxResetAICalculatedPowerCurrentMin, DAQmxGetAISoundPressureMaxSoundPressureLvl, DAQmxSetAISoundPressureMaxSoundPressureLvl, DAQmxResetAISoundPressureMaxSoundPressureLvl, DAQmxGetAISoundPressureUnits, DAQmxSetAISoundPressureUnits
public DAQmxResetAISoundPressureUnits, DAQmxGetAISoundPressuredBRef, DAQmxSetAISoundPressuredBRef, DAQmxResetAISoundPressuredBRef, DAQmxGetAIMicrophoneSensitivity, DAQmxSetAIMicrophoneSensitivity
public DAQmxResetAIMicrophoneSensitivity, DAQmxGetAIAccelUnits, DAQmxSetAIAccelUnits, DAQmxResetAIAccelUnits, DAQmxGetAIAcceldBRef, DAQmxSetAIAcceldBRef
public DAQmxResetAIAcceldBRef, DAQmxGetAIAccel4WireDCVoltageSensitivity, DAQmxSetAIAccel4WireDCVoltageSensitivity, DAQmxResetAIAccel4WireDCVoltageSensitivity, DAQmxGetAIAccel4WireDCVoltageSensitivityUnits, DAQmxSetAIAccel4WireDCVoltageSensitivityUnits
public DAQmxResetAIAccel4WireDCVoltageSensitivityUnits, DAQmxGetAIAccelSensitivity, DAQmxSetAIAccelSensitivity, DAQmxResetAIAccelSensitivity, DAQmxGetAIAccelSensitivityUnits, DAQmxSetAIAccelSensitivityUnits
public DAQmxResetAIAccelSensitivityUnits, DAQmxGetAIAccelChargeSensitivity, DAQmxSetAIAccelChargeSensitivity, DAQmxResetAIAccelChargeSensitivity, DAQmxGetAIAccelChargeSensitivityUnits, DAQmxSetAIAccelChargeSensitivityUnits
public DAQmxResetAIAccelChargeSensitivityUnits, DAQmxGetAIVelocityUnits, DAQmxSetAIVelocityUnits, DAQmxResetAIVelocityUnits, DAQmxGetAIVelocityIEPESensordBRef, DAQmxSetAIVelocityIEPESensordBRef
public DAQmxResetAIVelocityIEPESensordBRef, DAQmxGetAIVelocityIEPESensorSensitivity, DAQmxSetAIVelocityIEPESensorSensitivity, DAQmxResetAIVelocityIEPESensorSensitivity, DAQmxGetAIVelocityIEPESensorSensitivityUnits, DAQmxSetAIVelocityIEPESensorSensitivityUnits
public DAQmxResetAIVelocityIEPESensorSensitivityUnits, DAQmxGetAIForceUnits, DAQmxSetAIForceUnits, DAQmxResetAIForceUnits, DAQmxGetAIForceIEPESensorSensitivity, DAQmxSetAIForceIEPESensorSensitivity
public DAQmxResetAIForceIEPESensorSensitivity, DAQmxGetAIForceIEPESensorSensitivityUnits, DAQmxSetAIForceIEPESensorSensitivityUnits, DAQmxResetAIForceIEPESensorSensitivityUnits, DAQmxGetAIPressureUnits, DAQmxSetAIPressureUnits
public DAQmxResetAIPressureUnits, DAQmxGetAITorqueUnits, DAQmxSetAITorqueUnits, DAQmxResetAITorqueUnits, DAQmxGetAIBridgeUnits, DAQmxSetAIBridgeUnits
public DAQmxResetAIBridgeUnits, DAQmxGetAIBridgeElectricalUnits, DAQmxSetAIBridgeElectricalUnits, DAQmxResetAIBridgeElectricalUnits, DAQmxGetAIBridgePhysicalUnits, DAQmxSetAIBridgePhysicalUnits
public DAQmxResetAIBridgePhysicalUnits, DAQmxGetAIBridgeScaleType, DAQmxSetAIBridgeScaleType, DAQmxResetAIBridgeScaleType, DAQmxGetAIBridgeTwoPointLinFirstElectricalVal, DAQmxSetAIBridgeTwoPointLinFirstElectricalVal
public DAQmxResetAIBridgeTwoPointLinFirstElectricalVal, DAQmxGetAIBridgeTwoPointLinFirstPhysicalVal, DAQmxSetAIBridgeTwoPointLinFirstPhysicalVal, DAQmxResetAIBridgeTwoPointLinFirstPhysicalVal, DAQmxGetAIBridgeTwoPointLinSecondElectricalVal, DAQmxSetAIBridgeTwoPointLinSecondElectricalVal
public DAQmxResetAIBridgeTwoPointLinSecondElectricalVal, DAQmxGetAIBridgeTwoPointLinSecondPhysicalVal, DAQmxSetAIBridgeTwoPointLinSecondPhysicalVal, DAQmxResetAIBridgeTwoPointLinSecondPhysicalVal, DAQmxGetAIBridgeTableElectricalVals, DAQmxSetAIBridgeTableElectricalVals
public DAQmxResetAIBridgeTableElectricalVals, DAQmxGetAIBridgeTablePhysicalVals, DAQmxSetAIBridgeTablePhysicalVals, DAQmxResetAIBridgeTablePhysicalVals, DAQmxGetAIBridgePolyForwardCoeff, DAQmxSetAIBridgePolyForwardCoeff
public DAQmxResetAIBridgePolyForwardCoeff, DAQmxGetAIBridgePolyReverseCoeff, DAQmxSetAIBridgePolyReverseCoeff, DAQmxResetAIBridgePolyReverseCoeff, DAQmxGetAIChargeUnits, DAQmxSetAIChargeUnits
public DAQmxResetAIChargeUnits, DAQmxGetAIIsTEDS, DAQmxGetAITEDSUnits, DAQmxGetAICoupling, DAQmxSetAICoupling, DAQmxResetAICoupling
public DAQmxGetAIImpedance, DAQmxSetAIImpedance, DAQmxResetAIImpedance, DAQmxGetAITermCfg, DAQmxSetAITermCfg, DAQmxResetAITermCfg
public DAQmxGetAIInputSrc, DAQmxSetAIInputSrc, DAQmxResetAIInputSrc, DAQmxGetAIResistanceCfg, DAQmxSetAIResistanceCfg, DAQmxResetAIResistanceCfg
public DAQmxGetAILeadWireResistance, DAQmxSetAILeadWireResistance, DAQmxResetAILeadWireResistance, DAQmxGetAIBridgeCfg, DAQmxSetAIBridgeCfg, DAQmxResetAIBridgeCfg
public DAQmxGetAIBridgeNomResistance, DAQmxSetAIBridgeNomResistance, DAQmxResetAIBridgeNomResistance, DAQmxGetAIBridgeInitialVoltage, DAQmxSetAIBridgeInitialVoltage, DAQmxResetAIBridgeInitialVoltage
public DAQmxGetAIBridgeInitialRatio, DAQmxSetAIBridgeInitialRatio, DAQmxResetAIBridgeInitialRatio, DAQmxGetAIBridgeShuntCalEnable, DAQmxSetAIBridgeShuntCalEnable, DAQmxResetAIBridgeShuntCalEnable
public DAQmxGetAIBridgeShuntCalSelect, DAQmxSetAIBridgeShuntCalSelect, DAQmxResetAIBridgeShuntCalSelect, DAQmxGetAIBridgeShuntCalShuntCalASrc, DAQmxSetAIBridgeShuntCalShuntCalASrc, DAQmxResetAIBridgeShuntCalShuntCalASrc
public DAQmxGetAIBridgeShuntCalGainAdjust, DAQmxSetAIBridgeShuntCalGainAdjust, DAQmxResetAIBridgeShuntCalGainAdjust, DAQmxGetAIBridgeShuntCalShuntCalAResistance, DAQmxSetAIBridgeShuntCalShuntCalAResistance, DAQmxResetAIBridgeShuntCalShuntCalAResistance
public DAQmxGetAIBridgeShuntCalShuntCalAActualResistance, DAQmxSetAIBridgeShuntCalShuntCalAActualResistance, DAQmxResetAIBridgeShuntCalShuntCalAActualResistance, DAQmxGetAIBridgeShuntCalShuntCalBResistance, DAQmxSetAIBridgeShuntCalShuntCalBResistance, DAQmxResetAIBridgeShuntCalShuntCalBResistance
public DAQmxGetAIBridgeShuntCalShuntCalBActualResistance, DAQmxSetAIBridgeShuntCalShuntCalBActualResistance, DAQmxResetAIBridgeShuntCalShuntCalBActualResistance, DAQmxGetAIBridgeBalanceCoarsePot, DAQmxSetAIBridgeBalanceCoarsePot, DAQmxResetAIBridgeBalanceCoarsePot
public DAQmxGetAIBridgeBalanceFinePot, DAQmxSetAIBridgeBalanceFinePot, DAQmxResetAIBridgeBalanceFinePot, DAQmxGetAICurrentShuntLoc, DAQmxSetAICurrentShuntLoc, DAQmxResetAICurrentShuntLoc
public DAQmxGetAICurrentShuntResistance, DAQmxSetAICurrentShuntResistance, DAQmxResetAICurrentShuntResistance, DAQmxGetAIExcitSense, DAQmxSetAIExcitSense, DAQmxResetAIExcitSense
public DAQmxGetAIExcitSrc, DAQmxSetAIExcitSrc, DAQmxResetAIExcitSrc, DAQmxGetAIExcitVal, DAQmxSetAIExcitVal, DAQmxResetAIExcitVal
public DAQmxGetAIExcitUseForScaling, DAQmxSetAIExcitUseForScaling, DAQmxResetAIExcitUseForScaling, DAQmxGetAIExcitUseMultiplexed, DAQmxSetAIExcitUseMultiplexed, DAQmxResetAIExcitUseMultiplexed
public DAQmxGetAIExcitActualVal, DAQmxSetAIExcitActualVal, DAQmxResetAIExcitActualVal, DAQmxGetAIExcitDCorAC, DAQmxSetAIExcitDCorAC, DAQmxResetAIExcitDCorAC
public DAQmxGetAIExcitVoltageOrCurrent, DAQmxSetAIExcitVoltageOrCurrent, DAQmxResetAIExcitVoltageOrCurrent, DAQmxGetAIExcitIdleOutputBehavior, DAQmxSetAIExcitIdleOutputBehavior, DAQmxResetAIExcitIdleOutputBehavior
public DAQmxGetAIACExcitFreq, DAQmxSetAIACExcitFreq, DAQmxResetAIACExcitFreq, DAQmxGetAIACExcitSyncEnable, DAQmxSetAIACExcitSyncEnable, DAQmxResetAIACExcitSyncEnable
public DAQmxGetAIACExcitWireMode, DAQmxSetAIACExcitWireMode, DAQmxResetAIACExcitWireMode, DAQmxGetAISensorPowerVoltage, DAQmxSetAISensorPowerVoltage, DAQmxResetAISensorPowerVoltage
public DAQmxGetAISensorPowerCfg, DAQmxSetAISensorPowerCfg, DAQmxResetAISensorPowerCfg, DAQmxGetAISensorPowerType, DAQmxSetAISensorPowerType, DAQmxResetAISensorPowerType
public DAQmxGetAIOpenThrmcplDetectEnable, DAQmxSetAIOpenThrmcplDetectEnable, DAQmxResetAIOpenThrmcplDetectEnable, DAQmxGetAIThrmcplLeadOffsetVoltage, DAQmxSetAIThrmcplLeadOffsetVoltage, DAQmxResetAIThrmcplLeadOffsetVoltage
public DAQmxGetAIAtten, DAQmxSetAIAtten, DAQmxResetAIAtten, DAQmxGetAIProbeAtten, DAQmxSetAIProbeAtten, DAQmxResetAIProbeAtten
public DAQmxGetAILowpassEnable, DAQmxSetAILowpassEnable, DAQmxResetAILowpassEnable, DAQmxGetAILowpassCutoffFreq, DAQmxSetAILowpassCutoffFreq, DAQmxResetAILowpassCutoffFreq
public DAQmxGetAILowpassSwitchCapClkSrc, DAQmxSetAILowpassSwitchCapClkSrc, DAQmxResetAILowpassSwitchCapClkSrc, DAQmxGetAILowpassSwitchCapExtClkFreq, DAQmxSetAILowpassSwitchCapExtClkFreq, DAQmxResetAILowpassSwitchCapExtClkFreq
public DAQmxGetAILowpassSwitchCapExtClkDiv, DAQmxSetAILowpassSwitchCapExtClkDiv, DAQmxResetAILowpassSwitchCapExtClkDiv, DAQmxGetAILowpassSwitchCapOutClkDiv, DAQmxSetAILowpassSwitchCapOutClkDiv, DAQmxResetAILowpassSwitchCapOutClkDiv
public DAQmxGetAIDigFltrEnable, DAQmxSetAIDigFltrEnable, DAQmxResetAIDigFltrEnable, DAQmxGetAIDigFltrType, DAQmxSetAIDigFltrType, DAQmxResetAIDigFltrType
public DAQmxGetAIDigFltrResponse, DAQmxSetAIDigFltrResponse, DAQmxResetAIDigFltrResponse, DAQmxGetAIDigFltrOrder, DAQmxSetAIDigFltrOrder, DAQmxResetAIDigFltrOrder
public DAQmxGetAIDigFltrLowpassCutoffFreq, DAQmxSetAIDigFltrLowpassCutoffFreq, DAQmxResetAIDigFltrLowpassCutoffFreq, DAQmxGetAIDigFltrHighpassCutoffFreq, DAQmxSetAIDigFltrHighpassCutoffFreq, DAQmxResetAIDigFltrHighpassCutoffFreq
public DAQmxGetAIDigFltrBandpassCenterFreq, DAQmxSetAIDigFltrBandpassCenterFreq, DAQmxResetAIDigFltrBandpassCenterFreq, DAQmxGetAIDigFltrBandpassWidth, DAQmxSetAIDigFltrBandpassWidth, DAQmxResetAIDigFltrBandpassWidth
public DAQmxGetAIDigFltrNotchCenterFreq, DAQmxSetAIDigFltrNotchCenterFreq, DAQmxResetAIDigFltrNotchCenterFreq, DAQmxGetAIDigFltrNotchWidth, DAQmxSetAIDigFltrNotchWidth, DAQmxResetAIDigFltrNotchWidth
public DAQmxGetAIDigFltrCoeff, DAQmxSetAIDigFltrCoeff, DAQmxResetAIDigFltrCoeff, DAQmxGetAIFilterEnable, DAQmxSetAIFilterEnable, DAQmxResetAIFilterEnable
public DAQmxGetAIFilterFreq, DAQmxSetAIFilterFreq, DAQmxResetAIFilterFreq, DAQmxGetAIFilterResponse, DAQmxSetAIFilterResponse, DAQmxResetAIFilterResponse
public DAQmxGetAIFilterOrder, DAQmxSetAIFilterOrder, DAQmxResetAIFilterOrder, DAQmxGetAIFilterDelay, DAQmxGetAIFilterDelayUnits, DAQmxSetAIFilterDelayUnits
public DAQmxResetAIFilterDelayUnits, DAQmxGetAIRemoveFilterDelay, DAQmxSetAIRemoveFilterDelay, DAQmxResetAIRemoveFilterDelay, DAQmxGetAIFilterDelayAdjustment, DAQmxSetAIFilterDelayAdjustment
public DAQmxResetAIFilterDelayAdjustment, DAQmxGetAIAnalogPathDelay, DAQmxGetAIAnalogPathDelayUnits, DAQmxSetAIAnalogPathDelayUnits, DAQmxResetAIAnalogPathDelayUnits, DAQmxGetAIRemoveAnalogPathDelay
public DAQmxSetAIRemoveAnalogPathDelay, DAQmxResetAIRemoveAnalogPathDelay, DAQmxGetAIAveragingWinSize, DAQmxSetAIAveragingWinSize, DAQmxResetAIAveragingWinSize, DAQmxGetAIResolutionUnits
public DAQmxGetAIResolution, DAQmxGetAIRawSampSize, DAQmxGetAIRawSampJustification, DAQmxGetAIADCTimingMode, DAQmxSetAIADCTimingMode, DAQmxResetAIADCTimingMode
public DAQmxGetAIADCCustomTimingMode, DAQmxSetAIADCCustomTimingMode, DAQmxResetAIADCCustomTimingMode, DAQmxGetAIDitherEnable, DAQmxSetAIDitherEnable, DAQmxResetAIDitherEnable
public DAQmxGetAIChanCalHasValidCalInfo, DAQmxGetAIChanCalEnableCal, DAQmxSetAIChanCalEnableCal, DAQmxResetAIChanCalEnableCal, DAQmxGetAIChanCalApplyCalIfExp, DAQmxSetAIChanCalApplyCalIfExp
public DAQmxResetAIChanCalApplyCalIfExp, DAQmxGetAIChanCalScaleType, DAQmxSetAIChanCalScaleType, DAQmxResetAIChanCalScaleType, DAQmxGetAIChanCalTablePreScaledVals, DAQmxSetAIChanCalTablePreScaledVals
public DAQmxResetAIChanCalTablePreScaledVals, DAQmxGetAIChanCalTableScaledVals, DAQmxSetAIChanCalTableScaledVals, DAQmxResetAIChanCalTableScaledVals, DAQmxGetAIChanCalPolyForwardCoeff, DAQmxSetAIChanCalPolyForwardCoeff
public DAQmxResetAIChanCalPolyForwardCoeff, DAQmxGetAIChanCalPolyReverseCoeff, DAQmxSetAIChanCalPolyReverseCoeff, DAQmxResetAIChanCalPolyReverseCoeff, DAQmxGetAIChanCalOperatorName, DAQmxSetAIChanCalOperatorName
public DAQmxResetAIChanCalOperatorName, DAQmxGetAIChanCalDesc, DAQmxSetAIChanCalDesc, DAQmxResetAIChanCalDesc, DAQmxGetAIChanCalVerifRefVals, DAQmxSetAIChanCalVerifRefVals
public DAQmxResetAIChanCalVerifRefVals, DAQmxGetAIChanCalVerifAcqVals, DAQmxSetAIChanCalVerifAcqVals, DAQmxResetAIChanCalVerifAcqVals, DAQmxGetAIRngHigh, DAQmxSetAIRngHigh
public DAQmxResetAIRngHigh, DAQmxGetAIRngLow, DAQmxSetAIRngLow, DAQmxResetAIRngLow, DAQmxGetAIDCOffset, DAQmxSetAIDCOffset
public DAQmxResetAIDCOffset, DAQmxGetAIGain, DAQmxSetAIGain, DAQmxResetAIGain, DAQmxGetAISampAndHoldEnable, DAQmxSetAISampAndHoldEnable
public DAQmxResetAISampAndHoldEnable, DAQmxGetAIAutoZeroMode, DAQmxSetAIAutoZeroMode, DAQmxResetAIAutoZeroMode, DAQmxGetAIChopEnable, DAQmxSetAIChopEnable
public DAQmxResetAIChopEnable, DAQmxGetAIDataXferMaxRate, DAQmxSetAIDataXferMaxRate, DAQmxResetAIDataXferMaxRate, DAQmxGetAIDataXferMech, DAQmxSetAIDataXferMech
public DAQmxResetAIDataXferMech, DAQmxGetAIDataXferReqCond, DAQmxSetAIDataXferReqCond, DAQmxResetAIDataXferReqCond, DAQmxGetAIDataXferCustomThreshold, DAQmxSetAIDataXferCustomThreshold
public DAQmxResetAIDataXferCustomThreshold, DAQmxGetAIUsbXferReqSize, DAQmxSetAIUsbXferReqSize, DAQmxResetAIUsbXferReqSize, DAQmxGetAIUsbXferReqCount, DAQmxSetAIUsbXferReqCount
public DAQmxResetAIUsbXferReqCount, DAQmxGetAIMemMapEnable, DAQmxSetAIMemMapEnable, DAQmxResetAIMemMapEnable, DAQmxGetAIRawDataCompressionType, DAQmxSetAIRawDataCompressionType
public DAQmxResetAIRawDataCompressionType, DAQmxGetAILossyLSBRemovalCompressedSampSize, DAQmxSetAILossyLSBRemovalCompressedSampSize, DAQmxResetAILossyLSBRemovalCompressedSampSize, DAQmxGetAIDevScalingCoeff, DAQmxGetAIEnhancedAliasRejectionEnable
public DAQmxSetAIEnhancedAliasRejectionEnable, DAQmxResetAIEnhancedAliasRejectionEnable, DAQmxGetAIOpenChanDetectEnable, DAQmxSetAIOpenChanDetectEnable, DAQmxResetAIOpenChanDetectEnable, DAQmxGetAIInputLimitsFaultDetectUpperLimit
public DAQmxSetAIInputLimitsFaultDetectUpperLimit, DAQmxResetAIInputLimitsFaultDetectUpperLimit, DAQmxGetAIInputLimitsFaultDetectLowerLimit, DAQmxSetAIInputLimitsFaultDetectLowerLimit, DAQmxResetAIInputLimitsFaultDetectLowerLimit, DAQmxGetAIInputLimitsFaultDetectEnable
public DAQmxSetAIInputLimitsFaultDetectEnable, DAQmxResetAIInputLimitsFaultDetectEnable, DAQmxGetAIPowerSupplyFaultDetectEnable, DAQmxSetAIPowerSupplyFaultDetectEnable, DAQmxResetAIPowerSupplyFaultDetectEnable, DAQmxGetAIOvercurrentDetectEnable
public DAQmxSetAIOvercurrentDetectEnable, DAQmxResetAIOvercurrentDetectEnable, DAQmxGetAOMax, DAQmxSetAOMax, DAQmxResetAOMax, DAQmxGetAOMin
public DAQmxSetAOMin, DAQmxResetAOMin, DAQmxGetAOCustomScaleName, DAQmxSetAOCustomScaleName, DAQmxResetAOCustomScaleName, DAQmxGetAOOutputType
public DAQmxGetAOVoltageUnits, DAQmxSetAOVoltageUnits, DAQmxResetAOVoltageUnits, DAQmxGetAOVoltageCurrentLimit, DAQmxSetAOVoltageCurrentLimit, DAQmxResetAOVoltageCurrentLimit
public DAQmxGetAOCurrentUnits, DAQmxSetAOCurrentUnits, DAQmxResetAOCurrentUnits, DAQmxGetAOFuncGenType, DAQmxSetAOFuncGenType, DAQmxResetAOFuncGenType
public DAQmxGetAOFuncGenFreq, DAQmxSetAOFuncGenFreq, DAQmxResetAOFuncGenFreq, DAQmxGetAOFuncGenAmplitude, DAQmxSetAOFuncGenAmplitude, DAQmxResetAOFuncGenAmplitude
public DAQmxGetAOFuncGenOffset, DAQmxSetAOFuncGenOffset, DAQmxResetAOFuncGenOffset, DAQmxGetAOFuncGenStartPhase, DAQmxSetAOFuncGenStartPhase, DAQmxResetAOFuncGenStartPhase
public DAQmxGetAOFuncGenSquareDutyCycle, DAQmxSetAOFuncGenSquareDutyCycle, DAQmxResetAOFuncGenSquareDutyCycle, DAQmxGetAOFuncGenModulationType, DAQmxSetAOFuncGenModulationType, DAQmxResetAOFuncGenModulationType
public DAQmxGetAOFuncGenFMDeviation, DAQmxSetAOFuncGenFMDeviation, DAQmxResetAOFuncGenFMDeviation, DAQmxGetAOOutputImpedance, DAQmxSetAOOutputImpedance, DAQmxResetAOOutputImpedance
public DAQmxGetAOLoadImpedance, DAQmxSetAOLoadImpedance, DAQmxResetAOLoadImpedance, DAQmxGetAOIdleOutputBehavior, DAQmxSetAOIdleOutputBehavior, DAQmxResetAOIdleOutputBehavior
public DAQmxGetAOTermCfg, DAQmxSetAOTermCfg, DAQmxResetAOTermCfg, DAQmxGetAOCommonModeOffset, DAQmxSetAOCommonModeOffset, DAQmxResetAOCommonModeOffset
public DAQmxGetAOResolutionUnits, DAQmxSetAOResolutionUnits, DAQmxResetAOResolutionUnits, DAQmxGetAOResolution, DAQmxGetAODACRngHigh, DAQmxSetAODACRngHigh
public DAQmxResetAODACRngHigh, DAQmxGetAODACRngLow, DAQmxSetAODACRngLow, DAQmxResetAODACRngLow, DAQmxGetAODACRefConnToGnd, DAQmxSetAODACRefConnToGnd
public DAQmxResetAODACRefConnToGnd, DAQmxGetAODACRefAllowConnToGnd, DAQmxSetAODACRefAllowConnToGnd, DAQmxResetAODACRefAllowConnToGnd, DAQmxGetAODACRefSrc, DAQmxSetAODACRefSrc
public DAQmxResetAODACRefSrc, DAQmxGetAODACRefExtSrc, DAQmxSetAODACRefExtSrc, DAQmxResetAODACRefExtSrc, DAQmxGetAODACRefVal, DAQmxSetAODACRefVal
public DAQmxResetAODACRefVal, DAQmxGetAODACOffsetSrc, DAQmxSetAODACOffsetSrc, DAQmxResetAODACOffsetSrc, DAQmxGetAODACOffsetExtSrc, DAQmxSetAODACOffsetExtSrc
public DAQmxResetAODACOffsetExtSrc, DAQmxGetAODACOffsetVal, DAQmxSetAODACOffsetVal, DAQmxResetAODACOffsetVal, DAQmxGetAOReglitchEnable, DAQmxSetAOReglitchEnable
public DAQmxResetAOReglitchEnable, DAQmxGetAOFilterDelay, DAQmxSetAOFilterDelay, DAQmxResetAOFilterDelay, DAQmxGetAOFilterDelayUnits, DAQmxSetAOFilterDelayUnits
public DAQmxResetAOFilterDelayUnits, DAQmxGetAOFilterDelayAdjustment, DAQmxSetAOFilterDelayAdjustment, DAQmxResetAOFilterDelayAdjustment, DAQmxGetAOGain, DAQmxSetAOGain
public DAQmxResetAOGain, DAQmxGetAOUseOnlyOnBrdMem, DAQmxSetAOUseOnlyOnBrdMem, DAQmxResetAOUseOnlyOnBrdMem, DAQmxGetAODataXferMech, DAQmxSetAODataXferMech
public DAQmxResetAODataXferMech, DAQmxGetAODataXferReqCond, DAQmxSetAODataXferReqCond, DAQmxResetAODataXferReqCond, DAQmxGetAOUsbXferReqSize, DAQmxSetAOUsbXferReqSize
public DAQmxResetAOUsbXferReqSize, DAQmxGetAOUsbXferReqCount, DAQmxSetAOUsbXferReqCount, DAQmxResetAOUsbXferReqCount, DAQmxGetAOMemMapEnable, DAQmxSetAOMemMapEnable
public DAQmxResetAOMemMapEnable, DAQmxGetAODevScalingCoeff, DAQmxGetAOEnhancedImageRejectionEnable, DAQmxSetAOEnhancedImageRejectionEnable, DAQmxResetAOEnhancedImageRejectionEnable, DAQmxGetDIInvertLines
public DAQmxSetDIInvertLines, DAQmxResetDIInvertLines, DAQmxGetDINumLines, DAQmxGetDIDigFltrEnable, DAQmxSetDIDigFltrEnable, DAQmxResetDIDigFltrEnable
public DAQmxGetDIDigFltrMinPulseWidth, DAQmxSetDIDigFltrMinPulseWidth, DAQmxResetDIDigFltrMinPulseWidth, DAQmxGetDIDigFltrEnableBusMode, DAQmxSetDIDigFltrEnableBusMode, DAQmxResetDIDigFltrEnableBusMode
public DAQmxGetDIDigFltrTimebaseSrc, DAQmxSetDIDigFltrTimebaseSrc, DAQmxResetDIDigFltrTimebaseSrc, DAQmxGetDIDigFltrTimebaseRate, DAQmxSetDIDigFltrTimebaseRate, DAQmxResetDIDigFltrTimebaseRate
public DAQmxGetDIDigSyncEnable, DAQmxSetDIDigSyncEnable, DAQmxResetDIDigSyncEnable, DAQmxGetDITristate, DAQmxSetDITristate, DAQmxResetDITristate
public DAQmxGetDILogicFamily, DAQmxSetDILogicFamily, DAQmxResetDILogicFamily, DAQmxGetDIDataXferMech, DAQmxSetDIDataXferMech, DAQmxResetDIDataXferMech
public DAQmxGetDIDataXferReqCond, DAQmxSetDIDataXferReqCond, DAQmxResetDIDataXferReqCond, DAQmxGetDIUsbXferReqSize, DAQmxSetDIUsbXferReqSize, DAQmxResetDIUsbXferReqSize
public DAQmxGetDIUsbXferReqCount, DAQmxSetDIUsbXferReqCount, DAQmxResetDIUsbXferReqCount, DAQmxGetDIMemMapEnable, DAQmxSetDIMemMapEnable, DAQmxResetDIMemMapEnable
public DAQmxGetDIAcquireOn, DAQmxSetDIAcquireOn, DAQmxResetDIAcquireOn, DAQmxGetDOOutputDriveType, DAQmxSetDOOutputDriveType, DAQmxResetDOOutputDriveType
public DAQmxGetDOInvertLines, DAQmxSetDOInvertLines, DAQmxResetDOInvertLines, DAQmxGetDONumLines, DAQmxGetDOTristate, DAQmxSetDOTristate
public DAQmxResetDOTristate, DAQmxGetDOLineStatesStartState, DAQmxSetDOLineStatesStartState, DAQmxResetDOLineStatesStartState, DAQmxGetDOLineStatesPausedState, DAQmxSetDOLineStatesPausedState
public DAQmxResetDOLineStatesPausedState, DAQmxGetDOLineStatesDoneState, DAQmxSetDOLineStatesDoneState, DAQmxResetDOLineStatesDoneState, DAQmxGetDOLogicFamily, DAQmxSetDOLogicFamily
public DAQmxResetDOLogicFamily, DAQmxGetDOOvercurrentLimit, DAQmxSetDOOvercurrentLimit, DAQmxResetDOOvercurrentLimit, DAQmxGetDOOvercurrentAutoReenable, DAQmxSetDOOvercurrentAutoReenable
public DAQmxResetDOOvercurrentAutoReenable, DAQmxGetDOOvercurrentReenablePeriod, DAQmxSetDOOvercurrentReenablePeriod, DAQmxResetDOOvercurrentReenablePeriod, DAQmxGetDOUseOnlyOnBrdMem, DAQmxSetDOUseOnlyOnBrdMem
public DAQmxResetDOUseOnlyOnBrdMem, DAQmxGetDODataXferMech, DAQmxSetDODataXferMech, DAQmxResetDODataXferMech, DAQmxGetDODataXferReqCond, DAQmxSetDODataXferReqCond
public DAQmxResetDODataXferReqCond, DAQmxGetDOUsbXferReqSize, DAQmxSetDOUsbXferReqSize, DAQmxResetDOUsbXferReqSize, DAQmxGetDOUsbXferReqCount, DAQmxSetDOUsbXferReqCount
public DAQmxResetDOUsbXferReqCount, DAQmxGetDOMemMapEnable, DAQmxSetDOMemMapEnable, DAQmxResetDOMemMapEnable, DAQmxGetDOGenerateOn, DAQmxSetDOGenerateOn
public DAQmxResetDOGenerateOn, DAQmxGetCIMax, DAQmxSetCIMax, DAQmxResetCIMax, DAQmxGetCIMin, DAQmxSetCIMin
public DAQmxResetCIMin, DAQmxGetCICustomScaleName, DAQmxSetCICustomScaleName, DAQmxResetCICustomScaleName, DAQmxGetCIMeasType, DAQmxGetCIFreqUnits
public DAQmxSetCIFreqUnits, DAQmxResetCIFreqUnits, DAQmxGetCIFreqTerm, DAQmxSetCIFreqTerm, DAQmxResetCIFreqTerm, DAQmxGetCIFreqTermCfg
public DAQmxSetCIFreqTermCfg, DAQmxResetCIFreqTermCfg, DAQmxGetCIFreqLogicLvlBehavior, DAQmxSetCIFreqLogicLvlBehavior, DAQmxResetCIFreqLogicLvlBehavior, DAQmxGetCIFreqThreshVoltage
public DAQmxSetCIFreqThreshVoltage, DAQmxResetCIFreqThreshVoltage, DAQmxGetCIFreqHyst, DAQmxSetCIFreqHyst, DAQmxResetCIFreqHyst, DAQmxGetCIFreqDigFltrEnable
public DAQmxSetCIFreqDigFltrEnable, DAQmxResetCIFreqDigFltrEnable, DAQmxGetCIFreqDigFltrMinPulseWidth, DAQmxSetCIFreqDigFltrMinPulseWidth, DAQmxResetCIFreqDigFltrMinPulseWidth, DAQmxGetCIFreqDigFltrTimebaseSrc
public DAQmxSetCIFreqDigFltrTimebaseSrc, DAQmxResetCIFreqDigFltrTimebaseSrc, DAQmxGetCIFreqDigFltrTimebaseRate, DAQmxSetCIFreqDigFltrTimebaseRate, DAQmxResetCIFreqDigFltrTimebaseRate, DAQmxGetCIFreqDigSyncEnable
public DAQmxSetCIFreqDigSyncEnable, DAQmxResetCIFreqDigSyncEnable, DAQmxGetCIFreqStartingEdge, DAQmxSetCIFreqStartingEdge, DAQmxResetCIFreqStartingEdge, DAQmxGetCIFreqMeasMeth
public DAQmxSetCIFreqMeasMeth, DAQmxResetCIFreqMeasMeth, DAQmxGetCIFreqEnableAveraging, DAQmxSetCIFreqEnableAveraging, DAQmxResetCIFreqEnableAveraging, DAQmxGetCIFreqMeasTime
public DAQmxSetCIFreqMeasTime, DAQmxResetCIFreqMeasTime, DAQmxGetCIFreqDiv, DAQmxSetCIFreqDiv, DAQmxResetCIFreqDiv, DAQmxGetCIPeriodUnits
public DAQmxSetCIPeriodUnits, DAQmxResetCIPeriodUnits, DAQmxGetCIPeriodTerm, DAQmxSetCIPeriodTerm, DAQmxResetCIPeriodTerm, DAQmxGetCIPeriodTermCfg
public DAQmxSetCIPeriodTermCfg, DAQmxResetCIPeriodTermCfg, DAQmxGetCIPeriodLogicLvlBehavior, DAQmxSetCIPeriodLogicLvlBehavior, DAQmxResetCIPeriodLogicLvlBehavior, DAQmxGetCIPeriodThreshVoltage
public DAQmxSetCIPeriodThreshVoltage, DAQmxResetCIPeriodThreshVoltage, DAQmxGetCIPeriodHyst, DAQmxSetCIPeriodHyst, DAQmxResetCIPeriodHyst, DAQmxGetCIPeriodDigFltrEnable
public DAQmxSetCIPeriodDigFltrEnable, DAQmxResetCIPeriodDigFltrEnable, DAQmxGetCIPeriodDigFltrMinPulseWidth, DAQmxSetCIPeriodDigFltrMinPulseWidth, DAQmxResetCIPeriodDigFltrMinPulseWidth, DAQmxGetCIPeriodDigFltrTimebaseSrc
public DAQmxSetCIPeriodDigFltrTimebaseSrc, DAQmxResetCIPeriodDigFltrTimebaseSrc, DAQmxGetCIPeriodDigFltrTimebaseRate, DAQmxSetCIPeriodDigFltrTimebaseRate, DAQmxResetCIPeriodDigFltrTimebaseRate, DAQmxGetCIPeriodDigSyncEnable
public DAQmxSetCIPeriodDigSyncEnable, DAQmxResetCIPeriodDigSyncEnable, DAQmxGetCIPeriodStartingEdge, DAQmxSetCIPeriodStartingEdge, DAQmxResetCIPeriodStartingEdge, DAQmxGetCIPeriodMeasMeth
public DAQmxSetCIPeriodMeasMeth, DAQmxResetCIPeriodMeasMeth, DAQmxGetCIPeriodEnableAveraging, DAQmxSetCIPeriodEnableAveraging, DAQmxResetCIPeriodEnableAveraging, DAQmxGetCIPeriodMeasTime
public DAQmxSetCIPeriodMeasTime, DAQmxResetCIPeriodMeasTime, DAQmxGetCIPeriodDiv, DAQmxSetCIPeriodDiv, DAQmxResetCIPeriodDiv, DAQmxGetCICountEdgesTerm
public DAQmxSetCICountEdgesTerm, DAQmxResetCICountEdgesTerm, DAQmxGetCICountEdgesTermCfg, DAQmxSetCICountEdgesTermCfg, DAQmxResetCICountEdgesTermCfg, DAQmxGetCICountEdgesLogicLvlBehavior
public DAQmxSetCICountEdgesLogicLvlBehavior, DAQmxResetCICountEdgesLogicLvlBehavior, DAQmxGetCICountEdgesThreshVoltage, DAQmxSetCICountEdgesThreshVoltage, DAQmxResetCICountEdgesThreshVoltage, DAQmxGetCICountEdgesHyst
public DAQmxSetCICountEdgesHyst, DAQmxResetCICountEdgesHyst, DAQmxGetCICountEdgesDigFltrEnable, DAQmxSetCICountEdgesDigFltrEnable, DAQmxResetCICountEdgesDigFltrEnable, DAQmxGetCICountEdgesDigFltrMinPulseWidth
public DAQmxSetCICountEdgesDigFltrMinPulseWidth, DAQmxResetCICountEdgesDigFltrMinPulseWidth, DAQmxGetCICountEdgesDigFltrTimebaseSrc, DAQmxSetCICountEdgesDigFltrTimebaseSrc, DAQmxResetCICountEdgesDigFltrTimebaseSrc, DAQmxGetCICountEdgesDigFltrTimebaseRate
public DAQmxSetCICountEdgesDigFltrTimebaseRate, DAQmxResetCICountEdgesDigFltrTimebaseRate, DAQmxGetCICountEdgesDigSyncEnable, DAQmxSetCICountEdgesDigSyncEnable, DAQmxResetCICountEdgesDigSyncEnable, DAQmxGetCICountEdgesDir
public DAQmxSetCICountEdgesDir, DAQmxResetCICountEdgesDir, DAQmxGetCICountEdgesDirTerm, DAQmxSetCICountEdgesDirTerm, DAQmxResetCICountEdgesDirTerm, DAQmxGetCICountEdgesCountDirTermCfg
public DAQmxSetCICountEdgesCountDirTermCfg, DAQmxResetCICountEdgesCountDirTermCfg, DAQmxGetCICountEdgesCountDirLogicLvlBehavior, DAQmxSetCICountEdgesCountDirLogicLvlBehavior, DAQmxResetCICountEdgesCountDirLogicLvlBehavior, DAQmxGetCICountEdgesCountDirThreshVoltage
public DAQmxSetCICountEdgesCountDirThreshVoltage, DAQmxResetCICountEdgesCountDirThreshVoltage, DAQmxGetCICountEdgesCountDirHyst, DAQmxSetCICountEdgesCountDirHyst, DAQmxResetCICountEdgesCountDirHyst, DAQmxGetCICountEdgesCountDirDigFltrEnable
public DAQmxSetCICountEdgesCountDirDigFltrEnable, DAQmxResetCICountEdgesCountDirDigFltrEnable, DAQmxGetCICountEdgesCountDirDigFltrMinPulseWidth, DAQmxSetCICountEdgesCountDirDigFltrMinPulseWidth, DAQmxResetCICountEdgesCountDirDigFltrMinPulseWidth, DAQmxGetCICountEdgesCountDirDigFltrTimebaseSrc
public DAQmxSetCICountEdgesCountDirDigFltrTimebaseSrc, DAQmxResetCICountEdgesCountDirDigFltrTimebaseSrc, DAQmxGetCICountEdgesCountDirDigFltrTimebaseRate, DAQmxSetCICountEdgesCountDirDigFltrTimebaseRate, DAQmxResetCICountEdgesCountDirDigFltrTimebaseRate, DAQmxGetCICountEdgesCountDirDigSyncEnable
public DAQmxSetCICountEdgesCountDirDigSyncEnable, DAQmxResetCICountEdgesCountDirDigSyncEnable, DAQmxGetCICountEdgesInitialCnt, DAQmxSetCICountEdgesInitialCnt, DAQmxResetCICountEdgesInitialCnt, DAQmxGetCICountEdgesActiveEdge
public DAQmxSetCICountEdgesActiveEdge, DAQmxResetCICountEdgesActiveEdge, DAQmxGetCICountEdgesCountResetEnable, DAQmxSetCICountEdgesCountResetEnable, DAQmxResetCICountEdgesCountResetEnable, DAQmxGetCICountEdgesCountResetResetCount
public DAQmxSetCICountEdgesCountResetResetCount, DAQmxResetCICountEdgesCountResetResetCount, DAQmxGetCICountEdgesCountResetTerm, DAQmxSetCICountEdgesCountResetTerm, DAQmxResetCICountEdgesCountResetTerm, DAQmxGetCICountEdgesCountResetTermCfg
public DAQmxSetCICountEdgesCountResetTermCfg, DAQmxResetCICountEdgesCountResetTermCfg, DAQmxGetCICountEdgesCountResetLogicLvlBehavior, DAQmxSetCICountEdgesCountResetLogicLvlBehavior, DAQmxResetCICountEdgesCountResetLogicLvlBehavior, DAQmxGetCICountEdgesCountResetThreshVoltage
public DAQmxSetCICountEdgesCountResetThreshVoltage, DAQmxResetCICountEdgesCountResetThreshVoltage, DAQmxGetCICountEdgesCountResetHyst, DAQmxSetCICountEdgesCountResetHyst, DAQmxResetCICountEdgesCountResetHyst, DAQmxGetCICountEdgesCountResetDigFltrEnable
public DAQmxSetCICountEdgesCountResetDigFltrEnable, DAQmxResetCICountEdgesCountResetDigFltrEnable, DAQmxGetCICountEdgesCountResetDigFltrMinPulseWidth, DAQmxSetCICountEdgesCountResetDigFltrMinPulseWidth, DAQmxResetCICountEdgesCountResetDigFltrMinPulseWidth, DAQmxGetCICountEdgesCountResetDigFltrTimebaseSrc
public DAQmxSetCICountEdgesCountResetDigFltrTimebaseSrc, DAQmxResetCICountEdgesCountResetDigFltrTimebaseSrc, DAQmxGetCICountEdgesCountResetDigFltrTimebaseRate, DAQmxSetCICountEdgesCountResetDigFltrTimebaseRate, DAQmxResetCICountEdgesCountResetDigFltrTimebaseRate, DAQmxGetCICountEdgesCountResetDigSyncEnable
public DAQmxSetCICountEdgesCountResetDigSyncEnable, DAQmxResetCICountEdgesCountResetDigSyncEnable, DAQmxGetCICountEdgesCountResetActiveEdge, DAQmxSetCICountEdgesCountResetActiveEdge, DAQmxResetCICountEdgesCountResetActiveEdge, DAQmxGetCICountEdgesGateEnable
public DAQmxSetCICountEdgesGateEnable, DAQmxResetCICountEdgesGateEnable, DAQmxGetCICountEdgesGateTerm, DAQmxSetCICountEdgesGateTerm, DAQmxResetCICountEdgesGateTerm, DAQmxGetCICountEdgesGateTermCfg
public DAQmxSetCICountEdgesGateTermCfg, DAQmxResetCICountEdgesGateTermCfg, DAQmxGetCICountEdgesGateLogicLvlBehavior, DAQmxSetCICountEdgesGateLogicLvlBehavior, DAQmxResetCICountEdgesGateLogicLvlBehavior, DAQmxGetCICountEdgesGateThreshVoltage
public DAQmxSetCICountEdgesGateThreshVoltage, DAQmxResetCICountEdgesGateThreshVoltage, DAQmxGetCICountEdgesGateHyst, DAQmxSetCICountEdgesGateHyst, DAQmxResetCICountEdgesGateHyst, DAQmxGetCICountEdgesGateDigFltrEnable
public DAQmxSetCICountEdgesGateDigFltrEnable, DAQmxResetCICountEdgesGateDigFltrEnable, DAQmxGetCICountEdgesGateDigFltrMinPulseWidth, DAQmxSetCICountEdgesGateDigFltrMinPulseWidth, DAQmxResetCICountEdgesGateDigFltrMinPulseWidth, DAQmxGetCICountEdgesGateDigFltrTimebaseSrc
public DAQmxSetCICountEdgesGateDigFltrTimebaseSrc, DAQmxResetCICountEdgesGateDigFltrTimebaseSrc, DAQmxGetCICountEdgesGateDigFltrTimebaseRate, DAQmxSetCICountEdgesGateDigFltrTimebaseRate, DAQmxResetCICountEdgesGateDigFltrTimebaseRate, DAQmxGetCICountEdgesGateWhen
public DAQmxSetCICountEdgesGateWhen, DAQmxResetCICountEdgesGateWhen, DAQmxGetCIDutyCycleTerm, DAQmxSetCIDutyCycleTerm, DAQmxResetCIDutyCycleTerm, DAQmxGetCIDutyCycleTermCfg
public DAQmxSetCIDutyCycleTermCfg, DAQmxResetCIDutyCycleTermCfg, DAQmxGetCIDutyCycleLogicLvlBehavior, DAQmxSetCIDutyCycleLogicLvlBehavior, DAQmxResetCIDutyCycleLogicLvlBehavior, DAQmxGetCIDutyCycleDigFltrEnable
public DAQmxSetCIDutyCycleDigFltrEnable, DAQmxResetCIDutyCycleDigFltrEnable, DAQmxGetCIDutyCycleDigFltrMinPulseWidth, DAQmxSetCIDutyCycleDigFltrMinPulseWidth, DAQmxResetCIDutyCycleDigFltrMinPulseWidth, DAQmxGetCIDutyCycleDigFltrTimebaseSrc
public DAQmxSetCIDutyCycleDigFltrTimebaseSrc, DAQmxResetCIDutyCycleDigFltrTimebaseSrc, DAQmxGetCIDutyCycleDigFltrTimebaseRate, DAQmxSetCIDutyCycleDigFltrTimebaseRate, DAQmxResetCIDutyCycleDigFltrTimebaseRate, DAQmxGetCIDutyCycleStartingEdge
public DAQmxSetCIDutyCycleStartingEdge, DAQmxResetCIDutyCycleStartingEdge, DAQmxGetCIAngEncoderUnits, DAQmxSetCIAngEncoderUnits, DAQmxResetCIAngEncoderUnits, DAQmxGetCIAngEncoderPulsesPerRev
public DAQmxSetCIAngEncoderPulsesPerRev, DAQmxResetCIAngEncoderPulsesPerRev, DAQmxGetCIAngEncoderInitialAngle, DAQmxSetCIAngEncoderInitialAngle, DAQmxResetCIAngEncoderInitialAngle, DAQmxGetCILinEncoderUnits
public DAQmxSetCILinEncoderUnits, DAQmxResetCILinEncoderUnits, DAQmxGetCILinEncoderDistPerPulse, DAQmxSetCILinEncoderDistPerPulse, DAQmxResetCILinEncoderDistPerPulse, DAQmxGetCILinEncoderInitialPos
public DAQmxSetCILinEncoderInitialPos, DAQmxResetCILinEncoderInitialPos, DAQmxGetCIEncoderDecodingType, DAQmxSetCIEncoderDecodingType, DAQmxResetCIEncoderDecodingType, DAQmxGetCIEncoderAInputTerm
public DAQmxSetCIEncoderAInputTerm, DAQmxResetCIEncoderAInputTerm, DAQmxGetCIEncoderAInputTermCfg, DAQmxSetCIEncoderAInputTermCfg, DAQmxResetCIEncoderAInputTermCfg, DAQmxGetCIEncoderAInputLogicLvlBehavior
public DAQmxSetCIEncoderAInputLogicLvlBehavior, DAQmxResetCIEncoderAInputLogicLvlBehavior, DAQmxGetCIEncoderAInputDigFltrEnable, DAQmxSetCIEncoderAInputDigFltrEnable, DAQmxResetCIEncoderAInputDigFltrEnable, DAQmxGetCIEncoderAInputDigFltrMinPulseWidth
public DAQmxSetCIEncoderAInputDigFltrMinPulseWidth, DAQmxResetCIEncoderAInputDigFltrMinPulseWidth, DAQmxGetCIEncoderAInputDigFltrTimebaseSrc, DAQmxSetCIEncoderAInputDigFltrTimebaseSrc, DAQmxResetCIEncoderAInputDigFltrTimebaseSrc, DAQmxGetCIEncoderAInputDigFltrTimebaseRate
public DAQmxSetCIEncoderAInputDigFltrTimebaseRate, DAQmxResetCIEncoderAInputDigFltrTimebaseRate, DAQmxGetCIEncoderAInputDigSyncEnable, DAQmxSetCIEncoderAInputDigSyncEnable, DAQmxResetCIEncoderAInputDigSyncEnable, DAQmxGetCIEncoderBInputTerm
public DAQmxSetCIEncoderBInputTerm, DAQmxResetCIEncoderBInputTerm, DAQmxGetCIEncoderBInputTermCfg, DAQmxSetCIEncoderBInputTermCfg, DAQmxResetCIEncoderBInputTermCfg, DAQmxGetCIEncoderBInputLogicLvlBehavior
public DAQmxSetCIEncoderBInputLogicLvlBehavior, DAQmxResetCIEncoderBInputLogicLvlBehavior, DAQmxGetCIEncoderBInputDigFltrEnable, DAQmxSetCIEncoderBInputDigFltrEnable, DAQmxResetCIEncoderBInputDigFltrEnable, DAQmxGetCIEncoderBInputDigFltrMinPulseWidth
public DAQmxSetCIEncoderBInputDigFltrMinPulseWidth, DAQmxResetCIEncoderBInputDigFltrMinPulseWidth, DAQmxGetCIEncoderBInputDigFltrTimebaseSrc, DAQmxSetCIEncoderBInputDigFltrTimebaseSrc, DAQmxResetCIEncoderBInputDigFltrTimebaseSrc, DAQmxGetCIEncoderBInputDigFltrTimebaseRate
public DAQmxSetCIEncoderBInputDigFltrTimebaseRate, DAQmxResetCIEncoderBInputDigFltrTimebaseRate, DAQmxGetCIEncoderBInputDigSyncEnable, DAQmxSetCIEncoderBInputDigSyncEnable, DAQmxResetCIEncoderBInputDigSyncEnable, DAQmxGetCIEncoderZInputTerm
public DAQmxSetCIEncoderZInputTerm, DAQmxResetCIEncoderZInputTerm, DAQmxGetCIEncoderZInputTermCfg, DAQmxSetCIEncoderZInputTermCfg, DAQmxResetCIEncoderZInputTermCfg, DAQmxGetCIEncoderZInputLogicLvlBehavior
public DAQmxSetCIEncoderZInputLogicLvlBehavior, DAQmxResetCIEncoderZInputLogicLvlBehavior, DAQmxGetCIEncoderZInputDigFltrEnable, DAQmxSetCIEncoderZInputDigFltrEnable, DAQmxResetCIEncoderZInputDigFltrEnable, DAQmxGetCIEncoderZInputDigFltrMinPulseWidth
public DAQmxSetCIEncoderZInputDigFltrMinPulseWidth, DAQmxResetCIEncoderZInputDigFltrMinPulseWidth, DAQmxGetCIEncoderZInputDigFltrTimebaseSrc, DAQmxSetCIEncoderZInputDigFltrTimebaseSrc, DAQmxResetCIEncoderZInputDigFltrTimebaseSrc, DAQmxGetCIEncoderZInputDigFltrTimebaseRate
public DAQmxSetCIEncoderZInputDigFltrTimebaseRate, DAQmxResetCIEncoderZInputDigFltrTimebaseRate, DAQmxGetCIEncoderZInputDigSyncEnable, DAQmxSetCIEncoderZInputDigSyncEnable, DAQmxResetCIEncoderZInputDigSyncEnable, DAQmxGetCIEncoderZIndexEnable
public DAQmxSetCIEncoderZIndexEnable, DAQmxResetCIEncoderZIndexEnable, DAQmxGetCIEncoderZIndexVal, DAQmxSetCIEncoderZIndexVal, DAQmxResetCIEncoderZIndexVal, DAQmxGetCIEncoderZIndexPhase
public DAQmxSetCIEncoderZIndexPhase, DAQmxResetCIEncoderZIndexPhase, DAQmxGetCIPulseWidthUnits, DAQmxSetCIPulseWidthUnits, DAQmxResetCIPulseWidthUnits, DAQmxGetCIPulseWidthTerm
public DAQmxSetCIPulseWidthTerm, DAQmxResetCIPulseWidthTerm, DAQmxGetCIPulseWidthTermCfg, DAQmxSetCIPulseWidthTermCfg, DAQmxResetCIPulseWidthTermCfg, DAQmxGetCIPulseWidthLogicLvlBehavior
public DAQmxSetCIPulseWidthLogicLvlBehavior, DAQmxResetCIPulseWidthLogicLvlBehavior, DAQmxGetCIPulseWidthDigFltrEnable, DAQmxSetCIPulseWidthDigFltrEnable, DAQmxResetCIPulseWidthDigFltrEnable, DAQmxGetCIPulseWidthDigFltrMinPulseWidth
public DAQmxSetCIPulseWidthDigFltrMinPulseWidth, DAQmxResetCIPulseWidthDigFltrMinPulseWidth, DAQmxGetCIPulseWidthDigFltrTimebaseSrc, DAQmxSetCIPulseWidthDigFltrTimebaseSrc, DAQmxResetCIPulseWidthDigFltrTimebaseSrc, DAQmxGetCIPulseWidthDigFltrTimebaseRate
public DAQmxSetCIPulseWidthDigFltrTimebaseRate, DAQmxResetCIPulseWidthDigFltrTimebaseRate, DAQmxGetCIPulseWidthDigSyncEnable, DAQmxSetCIPulseWidthDigSyncEnable, DAQmxResetCIPulseWidthDigSyncEnable, DAQmxGetCIPulseWidthStartingEdge
public DAQmxSetCIPulseWidthStartingEdge, DAQmxResetCIPulseWidthStartingEdge, DAQmxGetCITimestampUnits, DAQmxSetCITimestampUnits, DAQmxResetCITimestampUnits, DAQmxGetCITimestampInitialSeconds
public DAQmxSetCITimestampInitialSeconds, DAQmxResetCITimestampInitialSeconds, DAQmxGetCIGPSSyncMethod, DAQmxSetCIGPSSyncMethod, DAQmxResetCIGPSSyncMethod, DAQmxGetCIGPSSyncSrc
public DAQmxSetCIGPSSyncSrc, DAQmxResetCIGPSSyncSrc, DAQmxGetCIVelocityAngEncoderUnits, DAQmxSetCIVelocityAngEncoderUnits, DAQmxResetCIVelocityAngEncoderUnits, DAQmxGetCIVelocityAngEncoderPulsesPerRev
public DAQmxSetCIVelocityAngEncoderPulsesPerRev, DAQmxResetCIVelocityAngEncoderPulsesPerRev, DAQmxGetCIVelocityLinEncoderUnits, DAQmxSetCIVelocityLinEncoderUnits, DAQmxResetCIVelocityLinEncoderUnits, DAQmxGetCIVelocityLinEncoderDistPerPulse
public DAQmxSetCIVelocityLinEncoderDistPerPulse, DAQmxResetCIVelocityLinEncoderDistPerPulse, DAQmxGetCIVelocityEncoderDecodingType, DAQmxSetCIVelocityEncoderDecodingType, DAQmxResetCIVelocityEncoderDecodingType, DAQmxGetCIVelocityEncoderAInputTerm
public DAQmxSetCIVelocityEncoderAInputTerm, DAQmxResetCIVelocityEncoderAInputTerm, DAQmxGetCIVelocityEncoderAInputTermCfg, DAQmxSetCIVelocityEncoderAInputTermCfg, DAQmxResetCIVelocityEncoderAInputTermCfg, DAQmxGetCIVelocityEncoderAInputLogicLvlBehavior
public DAQmxSetCIVelocityEncoderAInputLogicLvlBehavior, DAQmxResetCIVelocityEncoderAInputLogicLvlBehavior, DAQmxGetCIVelocityEncoderAInputDigFltrEnable, DAQmxSetCIVelocityEncoderAInputDigFltrEnable, DAQmxResetCIVelocityEncoderAInputDigFltrEnable, DAQmxGetCIVelocityEncoderAInputDigFltrMinPulseWidth
public DAQmxSetCIVelocityEncoderAInputDigFltrMinPulseWidth, DAQmxResetCIVelocityEncoderAInputDigFltrMinPulseWidth, DAQmxGetCIVelocityEncoderAInputDigFltrTimebaseSrc, DAQmxSetCIVelocityEncoderAInputDigFltrTimebaseSrc, DAQmxResetCIVelocityEncoderAInputDigFltrTimebaseSrc, DAQmxGetCIVelocityEncoderAInputDigFltrTimebaseRate
public DAQmxSetCIVelocityEncoderAInputDigFltrTimebaseRate, DAQmxResetCIVelocityEncoderAInputDigFltrTimebaseRate, DAQmxGetCIVelocityEncoderBInputTerm, DAQmxSetCIVelocityEncoderBInputTerm, DAQmxResetCIVelocityEncoderBInputTerm, DAQmxGetCIVelocityEncoderBInputTermCfg
public DAQmxSetCIVelocityEncoderBInputTermCfg, DAQmxResetCIVelocityEncoderBInputTermCfg, DAQmxGetCIVelocityEncoderBInputLogicLvlBehavior, DAQmxSetCIVelocityEncoderBInputLogicLvlBehavior, DAQmxResetCIVelocityEncoderBInputLogicLvlBehavior, DAQmxGetCIVelocityEncoderBInputDigFltrEnable
public DAQmxSetCIVelocityEncoderBInputDigFltrEnable, DAQmxResetCIVelocityEncoderBInputDigFltrEnable, DAQmxGetCIVelocityEncoderBInputDigFltrMinPulseWidth, DAQmxSetCIVelocityEncoderBInputDigFltrMinPulseWidth, DAQmxResetCIVelocityEncoderBInputDigFltrMinPulseWidth, DAQmxGetCIVelocityEncoderBInputDigFltrTimebaseSrc
public DAQmxSetCIVelocityEncoderBInputDigFltrTimebaseSrc, DAQmxResetCIVelocityEncoderBInputDigFltrTimebaseSrc, DAQmxGetCIVelocityEncoderBInputDigFltrTimebaseRate, DAQmxSetCIVelocityEncoderBInputDigFltrTimebaseRate, DAQmxResetCIVelocityEncoderBInputDigFltrTimebaseRate, DAQmxGetCIVelocityMeasTime
public DAQmxSetCIVelocityMeasTime, DAQmxResetCIVelocityMeasTime, DAQmxGetCIVelocityDiv, DAQmxSetCIVelocityDiv, DAQmxResetCIVelocityDiv, DAQmxGetCITwoEdgeSepUnits
public DAQmxSetCITwoEdgeSepUnits, DAQmxResetCITwoEdgeSepUnits, DAQmxGetCITwoEdgeSepFirstTerm, DAQmxSetCITwoEdgeSepFirstTerm, DAQmxResetCITwoEdgeSepFirstTerm, DAQmxGetCITwoEdgeSepFirstTermCfg
public DAQmxSetCITwoEdgeSepFirstTermCfg, DAQmxResetCITwoEdgeSepFirstTermCfg, DAQmxGetCITwoEdgeSepFirstLogicLvlBehavior, DAQmxSetCITwoEdgeSepFirstLogicLvlBehavior, DAQmxResetCITwoEdgeSepFirstLogicLvlBehavior, DAQmxGetCITwoEdgeSepFirstDigFltrEnable
public DAQmxSetCITwoEdgeSepFirstDigFltrEnable, DAQmxResetCITwoEdgeSepFirstDigFltrEnable, DAQmxGetCITwoEdgeSepFirstDigFltrMinPulseWidth, DAQmxSetCITwoEdgeSepFirstDigFltrMinPulseWidth, DAQmxResetCITwoEdgeSepFirstDigFltrMinPulseWidth, DAQmxGetCITwoEdgeSepFirstDigFltrTimebaseSrc
public DAQmxSetCITwoEdgeSepFirstDigFltrTimebaseSrc, DAQmxResetCITwoEdgeSepFirstDigFltrTimebaseSrc, DAQmxGetCITwoEdgeSepFirstDigFltrTimebaseRate, DAQmxSetCITwoEdgeSepFirstDigFltrTimebaseRate, DAQmxResetCITwoEdgeSepFirstDigFltrTimebaseRate, DAQmxGetCITwoEdgeSepFirstDigSyncEnable
public DAQmxSetCITwoEdgeSepFirstDigSyncEnable, DAQmxResetCITwoEdgeSepFirstDigSyncEnable, DAQmxGetCITwoEdgeSepFirstEdge, DAQmxSetCITwoEdgeSepFirstEdge, DAQmxResetCITwoEdgeSepFirstEdge, DAQmxGetCITwoEdgeSepSecondTerm
public DAQmxSetCITwoEdgeSepSecondTerm, DAQmxResetCITwoEdgeSepSecondTerm, DAQmxGetCITwoEdgeSepSecondTermCfg, DAQmxSetCITwoEdgeSepSecondTermCfg, DAQmxResetCITwoEdgeSepSecondTermCfg, DAQmxGetCITwoEdgeSepSecondLogicLvlBehavior
public DAQmxSetCITwoEdgeSepSecondLogicLvlBehavior, DAQmxResetCITwoEdgeSepSecondLogicLvlBehavior, DAQmxGetCITwoEdgeSepSecondDigFltrEnable, DAQmxSetCITwoEdgeSepSecondDigFltrEnable, DAQmxResetCITwoEdgeSepSecondDigFltrEnable, DAQmxGetCITwoEdgeSepSecondDigFltrMinPulseWidth
public DAQmxSetCITwoEdgeSepSecondDigFltrMinPulseWidth, DAQmxResetCITwoEdgeSepSecondDigFltrMinPulseWidth, DAQmxGetCITwoEdgeSepSecondDigFltrTimebaseSrc, DAQmxSetCITwoEdgeSepSecondDigFltrTimebaseSrc, DAQmxResetCITwoEdgeSepSecondDigFltrTimebaseSrc, DAQmxGetCITwoEdgeSepSecondDigFltrTimebaseRate
public DAQmxSetCITwoEdgeSepSecondDigFltrTimebaseRate, DAQmxResetCITwoEdgeSepSecondDigFltrTimebaseRate, DAQmxGetCITwoEdgeSepSecondDigSyncEnable, DAQmxSetCITwoEdgeSepSecondDigSyncEnable, DAQmxResetCITwoEdgeSepSecondDigSyncEnable, DAQmxGetCITwoEdgeSepSecondEdge
public DAQmxSetCITwoEdgeSepSecondEdge, DAQmxResetCITwoEdgeSepSecondEdge, DAQmxGetCISemiPeriodUnits, DAQmxSetCISemiPeriodUnits, DAQmxResetCISemiPeriodUnits, DAQmxGetCISemiPeriodTerm
public DAQmxSetCISemiPeriodTerm, DAQmxResetCISemiPeriodTerm, DAQmxGetCISemiPeriodTermCfg, DAQmxSetCISemiPeriodTermCfg, DAQmxResetCISemiPeriodTermCfg, DAQmxGetCISemiPeriodLogicLvlBehavior
public DAQmxSetCISemiPeriodLogicLvlBehavior, DAQmxResetCISemiPeriodLogicLvlBehavior, DAQmxGetCISemiPeriodDigFltrEnable, DAQmxSetCISemiPeriodDigFltrEnable, DAQmxResetCISemiPeriodDigFltrEnable, DAQmxGetCISemiPeriodDigFltrMinPulseWidth
public DAQmxSetCISemiPeriodDigFltrMinPulseWidth, DAQmxResetCISemiPeriodDigFltrMinPulseWidth, DAQmxGetCISemiPeriodDigFltrTimebaseSrc, DAQmxSetCISemiPeriodDigFltrTimebaseSrc, DAQmxResetCISemiPeriodDigFltrTimebaseSrc, DAQmxGetCISemiPeriodDigFltrTimebaseRate
public DAQmxSetCISemiPeriodDigFltrTimebaseRate, DAQmxResetCISemiPeriodDigFltrTimebaseRate, DAQmxGetCISemiPeriodDigSyncEnable, DAQmxSetCISemiPeriodDigSyncEnable, DAQmxResetCISemiPeriodDigSyncEnable, DAQmxGetCISemiPeriodStartingEdge
public DAQmxSetCISemiPeriodStartingEdge, DAQmxResetCISemiPeriodStartingEdge, DAQmxGetCIPulseFreqUnits, DAQmxSetCIPulseFreqUnits, DAQmxResetCIPulseFreqUnits, DAQmxGetCIPulseFreqTerm
public DAQmxSetCIPulseFreqTerm, DAQmxResetCIPulseFreqTerm, DAQmxGetCIPulseFreqTermCfg, DAQmxSetCIPulseFreqTermCfg, DAQmxResetCIPulseFreqTermCfg, DAQmxGetCIPulseFreqLogicLvlBehavior
public DAQmxSetCIPulseFreqLogicLvlBehavior, DAQmxResetCIPulseFreqLogicLvlBehavior, DAQmxGetCIPulseFreqDigFltrEnable, DAQmxSetCIPulseFreqDigFltrEnable, DAQmxResetCIPulseFreqDigFltrEnable, DAQmxGetCIPulseFreqDigFltrMinPulseWidth
public DAQmxSetCIPulseFreqDigFltrMinPulseWidth, DAQmxResetCIPulseFreqDigFltrMinPulseWidth, DAQmxGetCIPulseFreqDigFltrTimebaseSrc, DAQmxSetCIPulseFreqDigFltrTimebaseSrc, DAQmxResetCIPulseFreqDigFltrTimebaseSrc, DAQmxGetCIPulseFreqDigFltrTimebaseRate
public DAQmxSetCIPulseFreqDigFltrTimebaseRate, DAQmxResetCIPulseFreqDigFltrTimebaseRate, DAQmxGetCIPulseFreqDigSyncEnable, DAQmxSetCIPulseFreqDigSyncEnable, DAQmxResetCIPulseFreqDigSyncEnable, DAQmxGetCIPulseFreqStartEdge
public DAQmxSetCIPulseFreqStartEdge, DAQmxResetCIPulseFreqStartEdge, DAQmxGetCIPulseTimeUnits, DAQmxSetCIPulseTimeUnits, DAQmxResetCIPulseTimeUnits, DAQmxGetCIPulseTimeTerm
public DAQmxSetCIPulseTimeTerm, DAQmxResetCIPulseTimeTerm, DAQmxGetCIPulseTimeTermCfg, DAQmxSetCIPulseTimeTermCfg, DAQmxResetCIPulseTimeTermCfg, DAQmxGetCIPulseTimeLogicLvlBehavior
public DAQmxSetCIPulseTimeLogicLvlBehavior, DAQmxResetCIPulseTimeLogicLvlBehavior, DAQmxGetCIPulseTimeDigFltrEnable, DAQmxSetCIPulseTimeDigFltrEnable, DAQmxResetCIPulseTimeDigFltrEnable, DAQmxGetCIPulseTimeDigFltrMinPulseWidth
public DAQmxSetCIPulseTimeDigFltrMinPulseWidth, DAQmxResetCIPulseTimeDigFltrMinPulseWidth, DAQmxGetCIPulseTimeDigFltrTimebaseSrc, DAQmxSetCIPulseTimeDigFltrTimebaseSrc, DAQmxResetCIPulseTimeDigFltrTimebaseSrc, DAQmxGetCIPulseTimeDigFltrTimebaseRate
public DAQmxSetCIPulseTimeDigFltrTimebaseRate, DAQmxResetCIPulseTimeDigFltrTimebaseRate, DAQmxGetCIPulseTimeDigSyncEnable, DAQmxSetCIPulseTimeDigSyncEnable, DAQmxResetCIPulseTimeDigSyncEnable, DAQmxGetCIPulseTimeStartEdge
public DAQmxSetCIPulseTimeStartEdge, DAQmxResetCIPulseTimeStartEdge, DAQmxGetCIPulseTicksTerm, DAQmxSetCIPulseTicksTerm, DAQmxResetCIPulseTicksTerm, DAQmxGetCIPulseTicksTermCfg
public DAQmxSetCIPulseTicksTermCfg, DAQmxResetCIPulseTicksTermCfg, DAQmxGetCIPulseTicksLogicLvlBehavior, DAQmxSetCIPulseTicksLogicLvlBehavior, DAQmxResetCIPulseTicksLogicLvlBehavior, DAQmxGetCIPulseTicksDigFltrEnable
public DAQmxSetCIPulseTicksDigFltrEnable, DAQmxResetCIPulseTicksDigFltrEnable, DAQmxGetCIPulseTicksDigFltrMinPulseWidth, DAQmxSetCIPulseTicksDigFltrMinPulseWidth, DAQmxResetCIPulseTicksDigFltrMinPulseWidth, DAQmxGetCIPulseTicksDigFltrTimebaseSrc
public DAQmxSetCIPulseTicksDigFltrTimebaseSrc, DAQmxResetCIPulseTicksDigFltrTimebaseSrc, DAQmxGetCIPulseTicksDigFltrTimebaseRate, DAQmxSetCIPulseTicksDigFltrTimebaseRate, DAQmxResetCIPulseTicksDigFltrTimebaseRate, DAQmxGetCIPulseTicksDigSyncEnable
public DAQmxSetCIPulseTicksDigSyncEnable, DAQmxResetCIPulseTicksDigSyncEnable, DAQmxGetCIPulseTicksStartEdge, DAQmxSetCIPulseTicksStartEdge, DAQmxResetCIPulseTicksStartEdge, DAQmxGetCICtrTimebaseSrc
public DAQmxSetCICtrTimebaseSrc, DAQmxResetCICtrTimebaseSrc, DAQmxGetCICtrTimebaseRate, DAQmxSetCICtrTimebaseRate, DAQmxResetCICtrTimebaseRate, DAQmxGetCICtrTimebaseActiveEdge
public DAQmxSetCICtrTimebaseActiveEdge, DAQmxResetCICtrTimebaseActiveEdge, DAQmxGetCICtrTimebaseDigFltrEnable, DAQmxSetCICtrTimebaseDigFltrEnable, DAQmxResetCICtrTimebaseDigFltrEnable, DAQmxGetCICtrTimebaseDigFltrMinPulseWidth
public DAQmxSetCICtrTimebaseDigFltrMinPulseWidth, DAQmxResetCICtrTimebaseDigFltrMinPulseWidth, DAQmxGetCICtrTimebaseDigFltrTimebaseSrc, DAQmxSetCICtrTimebaseDigFltrTimebaseSrc, DAQmxResetCICtrTimebaseDigFltrTimebaseSrc, DAQmxGetCICtrTimebaseDigFltrTimebaseRate
public DAQmxSetCICtrTimebaseDigFltrTimebaseRate, DAQmxResetCICtrTimebaseDigFltrTimebaseRate, DAQmxGetCICtrTimebaseDigSyncEnable, DAQmxSetCICtrTimebaseDigSyncEnable, DAQmxResetCICtrTimebaseDigSyncEnable, DAQmxGetCIThreshVoltage
public DAQmxSetCIThreshVoltage, DAQmxResetCIThreshVoltage, DAQmxGetCIFilterEnable, DAQmxSetCIFilterEnable, DAQmxResetCIFilterEnable, DAQmxGetCIFilterFreq
public DAQmxSetCIFilterFreq, DAQmxResetCIFilterFreq, DAQmxGetCIFilterResponse, DAQmxSetCIFilterResponse, DAQmxResetCIFilterResponse, DAQmxGetCIFilterOrder
public DAQmxSetCIFilterOrder, DAQmxResetCIFilterOrder, DAQmxGetCIFilterDelay, DAQmxGetCIFilterDelayUnits, DAQmxSetCIFilterDelayUnits, DAQmxResetCIFilterDelayUnits
public DAQmxGetCICount, DAQmxGetCIOutputState, DAQmxGetCITCReached, DAQmxGetCICtrTimebaseMasterTimebaseDiv, DAQmxSetCICtrTimebaseMasterTimebaseDiv, DAQmxResetCICtrTimebaseMasterTimebaseDiv
public DAQmxGetCISampClkOverrunBehavior, DAQmxSetCISampClkOverrunBehavior, DAQmxResetCISampClkOverrunBehavior, DAQmxGetCISampClkOverrunSentinelVal, DAQmxSetCISampClkOverrunSentinelVal, DAQmxResetCISampClkOverrunSentinelVal
public DAQmxGetCIDataXferMech, DAQmxSetCIDataXferMech, DAQmxResetCIDataXferMech, DAQmxGetCIDataXferReqCond, DAQmxSetCIDataXferReqCond, DAQmxResetCIDataXferReqCond
public DAQmxGetCIUsbXferReqSize, DAQmxSetCIUsbXferReqSize, DAQmxResetCIUsbXferReqSize, DAQmxGetCIUsbXferReqCount, DAQmxSetCIUsbXferReqCount, DAQmxResetCIUsbXferReqCount
public DAQmxGetCIMemMapEnable, DAQmxSetCIMemMapEnable, DAQmxResetCIMemMapEnable, DAQmxGetCINumPossiblyInvalidSamps, DAQmxGetCIDupCountPrevent, DAQmxSetCIDupCountPrevent
public DAQmxResetCIDupCountPrevent, DAQmxGetCIPrescaler, DAQmxSetCIPrescaler, DAQmxResetCIPrescaler, DAQmxGetCIMaxMeasPeriod, DAQmxSetCIMaxMeasPeriod
public DAQmxResetCIMaxMeasPeriod, DAQmxGetCOOutputType, DAQmxGetCOPulseIdleState, DAQmxSetCOPulseIdleState, DAQmxResetCOPulseIdleState, DAQmxGetCOPulseTerm
public DAQmxSetCOPulseTerm, DAQmxResetCOPulseTerm, DAQmxGetCOPulseTimeUnits, DAQmxSetCOPulseTimeUnits, DAQmxResetCOPulseTimeUnits, DAQmxGetCOPulseHighTime
public DAQmxSetCOPulseHighTime, DAQmxResetCOPulseHighTime, DAQmxGetCOPulseLowTime, DAQmxSetCOPulseLowTime, DAQmxResetCOPulseLowTime, DAQmxGetCOPulseTimeInitialDelay
public DAQmxSetCOPulseTimeInitialDelay, DAQmxResetCOPulseTimeInitialDelay, DAQmxGetCOPulseDutyCyc, DAQmxSetCOPulseDutyCyc, DAQmxResetCOPulseDutyCyc, DAQmxGetCOPulseFreqUnits
public DAQmxSetCOPulseFreqUnits, DAQmxResetCOPulseFreqUnits, DAQmxGetCOPulseFreq, DAQmxSetCOPulseFreq, DAQmxResetCOPulseFreq, DAQmxGetCOPulseFreqInitialDelay
public DAQmxSetCOPulseFreqInitialDelay, DAQmxResetCOPulseFreqInitialDelay, DAQmxGetCOPulseHighTicks, DAQmxSetCOPulseHighTicks, DAQmxResetCOPulseHighTicks, DAQmxGetCOPulseLowTicks
public DAQmxSetCOPulseLowTicks, DAQmxResetCOPulseLowTicks, DAQmxGetCOPulseTicksInitialDelay, DAQmxSetCOPulseTicksInitialDelay, DAQmxResetCOPulseTicksInitialDelay, DAQmxGetCOCtrTimebaseSrc
public DAQmxSetCOCtrTimebaseSrc, DAQmxResetCOCtrTimebaseSrc, DAQmxGetCOCtrTimebaseRate, DAQmxSetCOCtrTimebaseRate, DAQmxResetCOCtrTimebaseRate, DAQmxGetCOCtrTimebaseActiveEdge
public DAQmxSetCOCtrTimebaseActiveEdge, DAQmxResetCOCtrTimebaseActiveEdge, DAQmxGetCOCtrTimebaseDigFltrEnable, DAQmxSetCOCtrTimebaseDigFltrEnable, DAQmxResetCOCtrTimebaseDigFltrEnable, DAQmxGetCOCtrTimebaseDigFltrMinPulseWidth
public DAQmxSetCOCtrTimebaseDigFltrMinPulseWidth, DAQmxResetCOCtrTimebaseDigFltrMinPulseWidth, DAQmxGetCOCtrTimebaseDigFltrTimebaseSrc, DAQmxSetCOCtrTimebaseDigFltrTimebaseSrc, DAQmxResetCOCtrTimebaseDigFltrTimebaseSrc, DAQmxGetCOCtrTimebaseDigFltrTimebaseRate
public DAQmxSetCOCtrTimebaseDigFltrTimebaseRate, DAQmxResetCOCtrTimebaseDigFltrTimebaseRate, DAQmxGetCOCtrTimebaseDigSyncEnable, DAQmxSetCOCtrTimebaseDigSyncEnable, DAQmxResetCOCtrTimebaseDigSyncEnable, DAQmxGetCOCount
public DAQmxGetCOOutputState, DAQmxGetCOAutoIncrCnt, DAQmxSetCOAutoIncrCnt, DAQmxResetCOAutoIncrCnt, DAQmxGetCOCtrTimebaseMasterTimebaseDiv, DAQmxSetCOCtrTimebaseMasterTimebaseDiv
public DAQmxResetCOCtrTimebaseMasterTimebaseDiv, DAQmxGetCOPulseDone, DAQmxGetCOEnableInitialDelayOnRetrigger, DAQmxSetCOEnableInitialDelayOnRetrigger, DAQmxResetCOEnableInitialDelayOnRetrigger, DAQmxGetCOConstrainedGenMode
public DAQmxSetCOConstrainedGenMode, DAQmxResetCOConstrainedGenMode, DAQmxGetCOUseOnlyOnBrdMem, DAQmxSetCOUseOnlyOnBrdMem, DAQmxResetCOUseOnlyOnBrdMem, DAQmxGetCODataXferMech
public DAQmxSetCODataXferMech, DAQmxResetCODataXferMech, DAQmxGetCODataXferReqCond, DAQmxSetCODataXferReqCond, DAQmxResetCODataXferReqCond, DAQmxGetCOUsbXferReqSize
public DAQmxSetCOUsbXferReqSize, DAQmxResetCOUsbXferReqSize, DAQmxGetCOUsbXferReqCount, DAQmxSetCOUsbXferReqCount, DAQmxResetCOUsbXferReqCount, DAQmxGetCOMemMapEnable
public DAQmxSetCOMemMapEnable, DAQmxResetCOMemMapEnable, DAQmxGetCOPrescaler, DAQmxSetCOPrescaler, DAQmxResetCOPrescaler, DAQmxGetCORdyForNewVal
public DAQmxGetPwrVoltageSetpoint, DAQmxSetPwrVoltageSetpoint, DAQmxResetPwrVoltageSetpoint, DAQmxGetPwrVoltageDevScalingCoeff, DAQmxGetPwrCurrentSetpoint, DAQmxSetPwrCurrentSetpoint
public DAQmxResetPwrCurrentSetpoint, DAQmxGetPwrCurrentDevScalingCoeff, DAQmxGetPwrOutputEnable, DAQmxSetPwrOutputEnable, DAQmxResetPwrOutputEnable, DAQmxGetPwrOutputState
public DAQmxGetPwrIdleOutputBehavior, DAQmxSetPwrIdleOutputBehavior, DAQmxResetPwrIdleOutputBehavior, DAQmxGetPwrRemoteSense, DAQmxSetPwrRemoteSense, DAQmxResetPwrRemoteSense
public DAQmxGetChanType, DAQmxGetPhysicalChanName, DAQmxSetPhysicalChanName, DAQmxGetChanDescr, DAQmxSetChanDescr, DAQmxResetChanDescr
public DAQmxGetChanIsGlobal, DAQmxGetChanSyncUnlockBehavior, DAQmxSetChanSyncUnlockBehavior, DAQmxResetChanSyncUnlockBehavior, DAQmxGetDevIsSimulated, DAQmxGetDevProductCategory
public DAQmxGetDevProductType, DAQmxGetDevProductNum, DAQmxGetDevSerialNum, DAQmxGetDevAccessoryProductTypes, DAQmxGetDevAccessoryProductNums, DAQmxGetDevAccessorySerialNums
public DAQmxGetCarrierSerialNum, DAQmxGetFieldDAQDevName, DAQmxGetFieldDAQBankDevNames, DAQmxGetDevIDPinPinNames, DAQmxGetDevIDPinPinStatuses, DAQmxGetDevIDPinMemFamilyCodes
public DAQmxGetDevIDPinMemSerialNums, DAQmxGetDevIDPinMemSizes, DAQmxGetDevChassisModuleDevNames, DAQmxGetDevAnlgTrigSupported, DAQmxGetDevDigTrigSupported, DAQmxGetDevTimeTrigSupported
public DAQmxGetDevAIPhysicalChans, DAQmxGetDevAISupportedMeasTypes, DAQmxGetDevAIMaxSingleChanRate, DAQmxGetDevAIMaxMultiChanRate, DAQmxGetDevAIMinRate, DAQmxGetDevAISimultaneousSamplingSupported
public DAQmxGetDevAINumSampTimingEngines, DAQmxGetDevAISampModes, DAQmxGetDevAINumSyncPulseSrcs, DAQmxGetDevAITrigUsage, DAQmxGetDevAIVoltageRngs, DAQmxGetDevAIVoltageIntExcitDiscreteVals
public DAQmxGetDevAIVoltageIntExcitRangeVals, DAQmxGetDevAIChargeRngs, DAQmxGetDevAICurrentRngs, DAQmxGetDevAICurrentIntExcitDiscreteVals, DAQmxGetDevAIBridgeRngs, DAQmxGetDevAIResistanceRngs
public DAQmxGetDevAIFreqRngs, DAQmxGetDevAIGains, DAQmxGetDevAICouplings, DAQmxGetDevAILowpassCutoffFreqDiscreteVals, DAQmxGetDevAILowpassCutoffFreqRangeVals, DAQmxGetAIDigFltrTypes
public DAQmxGetDevAIDigFltrLowpassCutoffFreqDiscreteVals, DAQmxGetDevAIDigFltrLowpassCutoffFreqRangeVals, DAQmxGetDevAOPhysicalChans, DAQmxGetDevAOSupportedOutputTypes, DAQmxGetDevAOMaxRate, DAQmxGetDevAOMinRate
public DAQmxGetDevAOSampClkSupported, DAQmxGetDevAONumSampTimingEngines, DAQmxGetDevAOSampModes, DAQmxGetDevAONumSyncPulseSrcs, DAQmxGetDevAOTrigUsage, DAQmxGetDevAOVoltageRngs
public DAQmxGetDevAOCurrentRngs, DAQmxGetDevAOGains, DAQmxGetDevDILines, DAQmxGetDevDIPorts, DAQmxGetDevDIMaxRate, DAQmxGetDevDINumSampTimingEngines
public DAQmxGetDevDITrigUsage, DAQmxGetDevDOLines, DAQmxGetDevDOPorts, DAQmxGetDevDOMaxRate, DAQmxGetDevDONumSampTimingEngines, DAQmxGetDevDOTrigUsage
public DAQmxGetDevCIPhysicalChans, DAQmxGetDevCISupportedMeasTypes, DAQmxGetDevCITrigUsage, DAQmxGetDevCISampClkSupported, DAQmxGetDevCISampModes, DAQmxGetDevCIMaxSize
public DAQmxGetDevCIMaxTimebase, DAQmxGetDevCOPhysicalChans, DAQmxGetDevCOSupportedOutputTypes, DAQmxGetDevCOSampClkSupported, DAQmxGetDevCOSampModes, DAQmxGetDevCOTrigUsage
public DAQmxGetDevCOMaxSize, DAQmxGetDevCOMaxTimebase, DAQmxGetDevTEDSHWTEDSSupported, DAQmxGetDevNumDMAChans, DAQmxGetDevBusType, DAQmxGetDevPCIBusNum
public DAQmxGetDevPCIDevNum, DAQmxGetDevPXIChassisNum, DAQmxGetDevPXISlotNum, DAQmxGetDevCompactDAQChassisDevName, DAQmxGetDevCompactDAQSlotNum, DAQmxGetDevCompactRIOChassisDevName
public DAQmxGetDevCompactRIOSlotNum, DAQmxGetDevTCPIPHostname, DAQmxGetDevTCPIPEthernetIP, DAQmxGetDevTCPIPWirelessIP, DAQmxGetDevTerminals, DAQmxGetDevNumTimeTrigs
public DAQmxGetDevNumTimestampEngines, DAQmxGetExportedAIConvClkOutputTerm, DAQmxSetExportedAIConvClkOutputTerm, DAQmxResetExportedAIConvClkOutputTerm, DAQmxGetExportedAIConvClkPulsePolarity, DAQmxGetExported10MHzRefClkOutputTerm
public DAQmxSetExported10MHzRefClkOutputTerm, DAQmxResetExported10MHzRefClkOutputTerm, DAQmxGetExported20MHzTimebaseOutputTerm, DAQmxSetExported20MHzTimebaseOutputTerm, DAQmxResetExported20MHzTimebaseOutputTerm, DAQmxGetExportedSampClkOutputBehavior
public DAQmxSetExportedSampClkOutputBehavior, DAQmxResetExportedSampClkOutputBehavior, DAQmxGetExportedSampClkOutputTerm, DAQmxSetExportedSampClkOutputTerm, DAQmxResetExportedSampClkOutputTerm, DAQmxGetExportedSampClkDelayOffset
public DAQmxSetExportedSampClkDelayOffset, DAQmxResetExportedSampClkDelayOffset, DAQmxGetExportedSampClkPulsePolarity, DAQmxSetExportedSampClkPulsePolarity, DAQmxResetExportedSampClkPulsePolarity, DAQmxGetExportedSampClkTimebaseOutputTerm
public DAQmxSetExportedSampClkTimebaseOutputTerm, DAQmxResetExportedSampClkTimebaseOutputTerm, DAQmxGetExportedDividedSampClkTimebaseOutputTerm, DAQmxSetExportedDividedSampClkTimebaseOutputTerm, DAQmxResetExportedDividedSampClkTimebaseOutputTerm, DAQmxGetExportedAdvTrigOutputTerm
public DAQmxSetExportedAdvTrigOutputTerm, DAQmxResetExportedAdvTrigOutputTerm, DAQmxGetExportedAdvTrigPulsePolarity, DAQmxGetExportedAdvTrigPulseWidthUnits, DAQmxSetExportedAdvTrigPulseWidthUnits, DAQmxResetExportedAdvTrigPulseWidthUnits
public DAQmxGetExportedAdvTrigPulseWidth, DAQmxSetExportedAdvTrigPulseWidth, DAQmxResetExportedAdvTrigPulseWidth, DAQmxGetExportedPauseTrigOutputTerm, DAQmxSetExportedPauseTrigOutputTerm, DAQmxResetExportedPauseTrigOutputTerm
public DAQmxGetExportedPauseTrigLvlActiveLvl, DAQmxSetExportedPauseTrigLvlActiveLvl, DAQmxResetExportedPauseTrigLvlActiveLvl, DAQmxGetExportedRefTrigOutputTerm, DAQmxSetExportedRefTrigOutputTerm, DAQmxResetExportedRefTrigOutputTerm
public DAQmxGetExportedRefTrigPulsePolarity, DAQmxSetExportedRefTrigPulsePolarity, DAQmxResetExportedRefTrigPulsePolarity, DAQmxGetExportedStartTrigOutputTerm, DAQmxSetExportedStartTrigOutputTerm, DAQmxResetExportedStartTrigOutputTerm
public DAQmxGetExportedStartTrigPulsePolarity, DAQmxSetExportedStartTrigPulsePolarity, DAQmxResetExportedStartTrigPulsePolarity, DAQmxGetExportedAdvCmpltEventOutputTerm, DAQmxSetExportedAdvCmpltEventOutputTerm, DAQmxResetExportedAdvCmpltEventOutputTerm
public DAQmxGetExportedAdvCmpltEventDelay, DAQmxSetExportedAdvCmpltEventDelay, DAQmxResetExportedAdvCmpltEventDelay, DAQmxGetExportedAdvCmpltEventPulsePolarity, DAQmxSetExportedAdvCmpltEventPulsePolarity, DAQmxResetExportedAdvCmpltEventPulsePolarity
public DAQmxGetExportedAdvCmpltEventPulseWidth, DAQmxSetExportedAdvCmpltEventPulseWidth, DAQmxResetExportedAdvCmpltEventPulseWidth, DAQmxGetExportedAIHoldCmpltEventOutputTerm, DAQmxSetExportedAIHoldCmpltEventOutputTerm, DAQmxResetExportedAIHoldCmpltEventOutputTerm
public DAQmxGetExportedAIHoldCmpltEventPulsePolarity, DAQmxSetExportedAIHoldCmpltEventPulsePolarity, DAQmxResetExportedAIHoldCmpltEventPulsePolarity, DAQmxGetExportedChangeDetectEventOutputTerm, DAQmxSetExportedChangeDetectEventOutputTerm, DAQmxResetExportedChangeDetectEventOutputTerm
public DAQmxGetExportedChangeDetectEventPulsePolarity, DAQmxSetExportedChangeDetectEventPulsePolarity, DAQmxResetExportedChangeDetectEventPulsePolarity, DAQmxGetExportedCtrOutEventOutputTerm, DAQmxSetExportedCtrOutEventOutputTerm, DAQmxResetExportedCtrOutEventOutputTerm
public DAQmxGetExportedCtrOutEventOutputBehavior, DAQmxSetExportedCtrOutEventOutputBehavior, DAQmxResetExportedCtrOutEventOutputBehavior, DAQmxGetExportedCtrOutEventPulsePolarity, DAQmxSetExportedCtrOutEventPulsePolarity, DAQmxResetExportedCtrOutEventPulsePolarity
public DAQmxGetExportedCtrOutEventToggleIdleState, DAQmxSetExportedCtrOutEventToggleIdleState, DAQmxResetExportedCtrOutEventToggleIdleState, DAQmxGetExportedHshkEventOutputTerm, DAQmxSetExportedHshkEventOutputTerm, DAQmxResetExportedHshkEventOutputTerm
public DAQmxGetExportedHshkEventOutputBehavior, DAQmxSetExportedHshkEventOutputBehavior, DAQmxResetExportedHshkEventOutputBehavior, DAQmxGetExportedHshkEventDelay, DAQmxSetExportedHshkEventDelay, DAQmxResetExportedHshkEventDelay
public DAQmxGetExportedHshkEventInterlockedAssertedLvl, DAQmxSetExportedHshkEventInterlockedAssertedLvl, DAQmxResetExportedHshkEventInterlockedAssertedLvl, DAQmxGetExportedHshkEventInterlockedAssertOnStart, DAQmxSetExportedHshkEventInterlockedAssertOnStart, DAQmxResetExportedHshkEventInterlockedAssertOnStart
public DAQmxGetExportedHshkEventInterlockedDeassertDelay, DAQmxSetExportedHshkEventInterlockedDeassertDelay, DAQmxResetExportedHshkEventInterlockedDeassertDelay, DAQmxGetExportedHshkEventPulsePolarity, DAQmxSetExportedHshkEventPulsePolarity, DAQmxResetExportedHshkEventPulsePolarity
public DAQmxGetExportedHshkEventPulseWidth, DAQmxSetExportedHshkEventPulseWidth, DAQmxResetExportedHshkEventPulseWidth, DAQmxGetExportedRdyForXferEventOutputTerm, DAQmxSetExportedRdyForXferEventOutputTerm, DAQmxResetExportedRdyForXferEventOutputTerm
public DAQmxGetExportedRdyForXferEventLvlActiveLvl, DAQmxSetExportedRdyForXferEventLvlActiveLvl, DAQmxResetExportedRdyForXferEventLvlActiveLvl, DAQmxGetExportedRdyForXferEventDeassertCond, DAQmxSetExportedRdyForXferEventDeassertCond, DAQmxResetExportedRdyForXferEventDeassertCond
public DAQmxGetExportedRdyForXferEventDeassertCondCustomThreshold, DAQmxSetExportedRdyForXferEventDeassertCondCustomThreshold, DAQmxResetExportedRdyForXferEventDeassertCondCustomThreshold, DAQmxGetExportedDataActiveEventOutputTerm, DAQmxSetExportedDataActiveEventOutputTerm, DAQmxResetExportedDataActiveEventOutputTerm
public DAQmxGetExportedDataActiveEventLvlActiveLvl, DAQmxSetExportedDataActiveEventLvlActiveLvl, DAQmxResetExportedDataActiveEventLvlActiveLvl, DAQmxGetExportedRdyForStartEventOutputTerm, DAQmxSetExportedRdyForStartEventOutputTerm, DAQmxResetExportedRdyForStartEventOutputTerm
public DAQmxGetExportedRdyForStartEventLvlActiveLvl, DAQmxSetExportedRdyForStartEventLvlActiveLvl, DAQmxResetExportedRdyForStartEventLvlActiveLvl, DAQmxGetExportedSyncPulseEventOutputTerm, DAQmxSetExportedSyncPulseEventOutputTerm, DAQmxResetExportedSyncPulseEventOutputTerm
public DAQmxGetExportedWatchdogExpiredEventOutputTerm, DAQmxSetExportedWatchdogExpiredEventOutputTerm, DAQmxResetExportedWatchdogExpiredEventOutputTerm, DAQmxGetPersistedChanAuthor, DAQmxGetPersistedChanAllowInteractiveEditing, DAQmxGetPersistedChanAllowInteractiveDeletion
public DAQmxGetPersistedScaleAuthor, DAQmxGetPersistedScaleAllowInteractiveEditing, DAQmxGetPersistedScaleAllowInteractiveDeletion, DAQmxGetPersistedTaskAuthor, DAQmxGetPersistedTaskAllowInteractiveEditing, DAQmxGetPersistedTaskAllowInteractiveDeletion
public DAQmxGetPhysicalChanAISupportedMeasTypes, DAQmxGetPhysicalChanAITermCfgs, DAQmxGetPhysicalChanAIInputSrcs, DAQmxGetPhysicalChanAISensorPowerTypes, DAQmxGetPhysicalChanAISensorPowerVoltageRangeVals, DAQmxGetPhysicalChanAIPowerControlVoltage
public DAQmxSetPhysicalChanAIPowerControlVoltage, DAQmxResetPhysicalChanAIPowerControlVoltage, DAQmxGetPhysicalChanAIPowerControlEnable, DAQmxSetPhysicalChanAIPowerControlEnable, DAQmxResetPhysicalChanAIPowerControlEnable, DAQmxGetPhysicalChanAIPowerControlType
public DAQmxSetPhysicalChanAIPowerControlType, DAQmxResetPhysicalChanAIPowerControlType, DAQmxGetPhysicalChanAISensorPowerOpenChan, DAQmxGetPhysicalChanAISensorPowerOvercurrent, DAQmxGetPhysicalChanAOSupportedOutputTypes, DAQmxGetPhysicalChanAOSupportedPowerUpOutputTypes
public DAQmxGetPhysicalChanAOTermCfgs, DAQmxGetPhysicalChanAOManualControlEnable, DAQmxSetPhysicalChanAOManualControlEnable, DAQmxResetPhysicalChanAOManualControlEnable, DAQmxGetPhysicalChanAOManualControlShortDetected, DAQmxGetPhysicalChanAOManualControlAmplitude
public DAQmxGetPhysicalChanAOManualControlFreq, DAQmxGetAOPowerAmpChannelEnable, DAQmxSetAOPowerAmpChannelEnable, DAQmxResetAOPowerAmpChannelEnable, DAQmxGetAOPowerAmpScalingCoeff, DAQmxGetAOPowerAmpOvercurrent
public DAQmxGetAOPowerAmpGain, DAQmxGetAOPowerAmpOffset, DAQmxGetPhysicalChanDIPortWidth, DAQmxGetPhysicalChanDISampClkSupported, DAQmxGetPhysicalChanDISampModes, DAQmxGetPhysicalChanDIChangeDetectSupported
public DAQmxGetPhysicalChanDOPortWidth, DAQmxGetPhysicalChanDOSampClkSupported, DAQmxGetPhysicalChanDOSampModes, DAQmxGetPhysicalChanCISupportedMeasTypes, DAQmxGetPhysicalChanCOSupportedOutputTypes, DAQmxGetPhysicalChanDigPortLogicFamily
public DAQmxSetPhysicalChanDigPortLogicFamily, DAQmxResetPhysicalChanDigPortLogicFamily, DAQmxGetPhysicalChanTEDSMfgID, DAQmxGetPhysicalChanTEDSModelNum, DAQmxGetPhysicalChanTEDSSerialNum, DAQmxGetPhysicalChanTEDSVersionNum
public DAQmxGetPhysicalChanTEDSVersionLetter, DAQmxGetPhysicalChanTEDSBitStream, DAQmxGetPhysicalChanTEDSTemplateIDs, DAQmxGetReadRelativeTo, DAQmxSetReadRelativeTo, DAQmxResetReadRelativeTo
public DAQmxGetReadOffset, DAQmxSetReadOffset, DAQmxResetReadOffset, DAQmxGetReadChannelsToRead, DAQmxSetReadChannelsToRead, DAQmxResetReadChannelsToRead
public DAQmxGetReadReadAllAvailSamp, DAQmxSetReadReadAllAvailSamp, DAQmxResetReadReadAllAvailSamp, DAQmxGetReadAutoStart, DAQmxSetReadAutoStart, DAQmxResetReadAutoStart
public DAQmxGetReadOverWrite, DAQmxSetReadOverWrite, DAQmxResetReadOverWrite, DAQmxGetLoggingFilePath, DAQmxSetLoggingFilePath, DAQmxResetLoggingFilePath
public DAQmxGetLoggingMode, DAQmxSetLoggingMode, DAQmxResetLoggingMode, DAQmxGetLoggingTDMSGroupName, DAQmxSetLoggingTDMSGroupName, DAQmxResetLoggingTDMSGroupName
public DAQmxGetLoggingTDMSOperation, DAQmxSetLoggingTDMSOperation, DAQmxResetLoggingTDMSOperation, DAQmxGetLoggingPause, DAQmxSetLoggingPause, DAQmxResetLoggingPause
public DAQmxGetLoggingSampsPerFile, DAQmxSetLoggingSampsPerFile, DAQmxResetLoggingSampsPerFile, DAQmxGetLoggingFileWriteSize, DAQmxSetLoggingFileWriteSize, DAQmxResetLoggingFileWriteSize
public DAQmxGetLoggingFilePreallocationSize, DAQmxSetLoggingFilePreallocationSize, DAQmxResetLoggingFilePreallocationSize, DAQmxGetReadCurrReadPos, DAQmxGetReadAvailSampPerChan, DAQmxGetReadTotalSampPerChanAcquired
public DAQmxGetReadCommonModeRangeErrorChansExist, DAQmxGetReadCommonModeRangeErrorChans, DAQmxGetReadExcitFaultChansExist, DAQmxGetReadExcitFaultChans, DAQmxGetReadOvercurrentChansExist, DAQmxGetReadOvercurrentChans
public DAQmxGetReadOvertemperatureChansExist, DAQmxGetReadOvertemperatureChans, DAQmxGetReadOpenChansExist, DAQmxGetReadOpenChans, DAQmxGetReadOpenChansDetails, DAQmxGetReadOpenCurrentLoopChansExist
public DAQmxGetReadOpenCurrentLoopChans, DAQmxGetReadOpenThrmcplChansExist, DAQmxGetReadOpenThrmcplChans, DAQmxGetReadOverloadedChansExist, DAQmxGetReadOverloadedChans, DAQmxGetReadInputLimitsFaultChansExist
public DAQmxGetReadInputLimitsFaultChans, DAQmxGetReadPLLUnlockedChansExist, DAQmxGetReadPLLUnlockedChans, DAQmxGetReadPowerSupplyFaultChansExist, DAQmxGetReadPowerSupplyFaultChans, DAQmxGetReadSyncUnlockedChansExist
public DAQmxGetReadSyncUnlockedChans, DAQmxGetReadAccessoryInsertionOrRemovalDetected, DAQmxGetReadDevsWithInsertedOrRemovedAccessories, DAQmxGetRemoteSenseErrorChansExist, DAQmxGetRemoteSenseErrorChans, DAQmxGetAuxPowerErrorChansExist
public DAQmxGetAuxPowerErrorChans, DAQmxGetReverseVoltageErrorChansExist, DAQmxGetReverseVoltageErrorChans, DAQmxGetReadChangeDetectHasOverflowed, DAQmxGetReadRawDataWidth, DAQmxGetReadNumChans
public DAQmxGetReadDigitalLinesBytesPerChan, DAQmxGetReadWaitMode, DAQmxSetReadWaitMode, DAQmxResetReadWaitMode, DAQmxGetReadSleepTime, DAQmxSetReadSleepTime
public DAQmxResetReadSleepTime, DAQmxGetRealTimeConvLateErrorsToWarnings, DAQmxSetRealTimeConvLateErrorsToWarnings, DAQmxResetRealTimeConvLateErrorsToWarnings, DAQmxGetRealTimeNumOfWarmupIters, DAQmxSetRealTimeNumOfWarmupIters
public DAQmxResetRealTimeNumOfWarmupIters, DAQmxGetRealTimeWaitForNextSampClkWaitMode, DAQmxSetRealTimeWaitForNextSampClkWaitMode, DAQmxResetRealTimeWaitForNextSampClkWaitMode, DAQmxGetRealTimeReportMissedSamp, DAQmxSetRealTimeReportMissedSamp
public DAQmxResetRealTimeReportMissedSamp, DAQmxGetRealTimeWriteRecoveryMode, DAQmxSetRealTimeWriteRecoveryMode, DAQmxResetRealTimeWriteRecoveryMode, DAQmxGetScaleDescr, DAQmxSetScaleDescr
public DAQmxGetScaleScaledUnits, DAQmxSetScaleScaledUnits, DAQmxGetScalePreScaledUnits, DAQmxSetScalePreScaledUnits, DAQmxGetScaleType, DAQmxGetScaleLinSlope
public DAQmxSetScaleLinSlope, DAQmxGetScaleLinYIntercept, DAQmxSetScaleLinYIntercept, DAQmxGetScaleMapScaledMax, DAQmxSetScaleMapScaledMax, DAQmxGetScaleMapPreScaledMax
public DAQmxSetScaleMapPreScaledMax, DAQmxGetScaleMapScaledMin, DAQmxSetScaleMapScaledMin, DAQmxGetScaleMapPreScaledMin, DAQmxSetScaleMapPreScaledMin, DAQmxGetScalePolyForwardCoeff
public DAQmxSetScalePolyForwardCoeff, DAQmxGetScalePolyReverseCoeff, DAQmxSetScalePolyReverseCoeff, DAQmxGetScaleTableScaledVals, DAQmxSetScaleTableScaledVals, DAQmxGetScaleTablePreScaledVals
public DAQmxSetScaleTablePreScaledVals, DAQmxGetSwitchChanUsage, DAQmxSetSwitchChanUsage, DAQmxGetSwitchChanAnlgBusSharingEnable, DAQmxSetSwitchChanAnlgBusSharingEnable, DAQmxGetSwitchChanMaxACCarryCurrent
public DAQmxGetSwitchChanMaxACSwitchCurrent, DAQmxGetSwitchChanMaxACCarryPwr, DAQmxGetSwitchChanMaxACSwitchPwr, DAQmxGetSwitchChanMaxDCCarryCurrent, DAQmxGetSwitchChanMaxDCSwitchCurrent, DAQmxGetSwitchChanMaxDCCarryPwr
public DAQmxGetSwitchChanMaxDCSwitchPwr, DAQmxGetSwitchChanMaxACVoltage, DAQmxGetSwitchChanMaxDCVoltage, DAQmxGetSwitchChanWireMode, DAQmxGetSwitchChanBandwidth, DAQmxGetSwitchChanImpedance
public DAQmxGetSwitchDevSettlingTime, DAQmxSetSwitchDevSettlingTime, DAQmxGetSwitchDevAutoConnAnlgBus, DAQmxSetSwitchDevAutoConnAnlgBus, DAQmxGetSwitchDevPwrDownLatchRelaysAfterSettling, DAQmxSetSwitchDevPwrDownLatchRelaysAfterSettling
public DAQmxGetSwitchDevSettled, DAQmxGetSwitchDevRelayList, DAQmxGetSwitchDevNumRelays, DAQmxGetSwitchDevSwitchChanList, DAQmxGetSwitchDevNumSwitchChans, DAQmxGetSwitchDevNumRows
public DAQmxGetSwitchDevNumColumns, DAQmxGetSwitchDevTopology, DAQmxGetSwitchDevTemperature, DAQmxGetSwitchScanBreakMode, DAQmxSetSwitchScanBreakMode, DAQmxResetSwitchScanBreakMode
public DAQmxGetSwitchScanRepeatMode, DAQmxSetSwitchScanRepeatMode, DAQmxResetSwitchScanRepeatMode, DAQmxGetSwitchScanWaitingForAdv, DAQmxGetSysGlobalChans, DAQmxGetSysScales
public DAQmxGetSysTasks, DAQmxGetSysDevNames, DAQmxGetSysNIDAQMajorVersion, DAQmxGetSysNIDAQMinorVersion, DAQmxGetSysNIDAQUpdateVersion, DAQmxGetTaskName
public DAQmxGetTaskChannels, DAQmxGetTaskNumChans, DAQmxGetTaskDevices, DAQmxGetTaskNumDevices, DAQmxGetTaskComplete, DAQmxGetSampQuantSampMode
public DAQmxSetSampQuantSampMode, DAQmxResetSampQuantSampMode, DAQmxGetSampQuantSampPerChan, DAQmxSetSampQuantSampPerChan, DAQmxResetSampQuantSampPerChan, DAQmxGetSampTimingType
public DAQmxSetSampTimingType, DAQmxResetSampTimingType, DAQmxGetSampClkRate, DAQmxSetSampClkRate, DAQmxResetSampClkRate, DAQmxGetSampClkMaxRate
public DAQmxGetSampClkSrc, DAQmxSetSampClkSrc, DAQmxResetSampClkSrc, DAQmxGetSampClkActiveEdge, DAQmxSetSampClkActiveEdge, DAQmxResetSampClkActiveEdge
public DAQmxGetSampClkOverrunBehavior, DAQmxSetSampClkOverrunBehavior, DAQmxResetSampClkOverrunBehavior, DAQmxGetSampClkUnderflowBehavior, DAQmxSetSampClkUnderflowBehavior, DAQmxResetSampClkUnderflowBehavior
public DAQmxGetSampClkTimebaseDiv, DAQmxSetSampClkTimebaseDiv, DAQmxResetSampClkTimebaseDiv, DAQmxGetSampClkTerm, DAQmxGetSampClkTimebaseRate, DAQmxSetSampClkTimebaseRate
public DAQmxResetSampClkTimebaseRate, DAQmxGetSampClkTimebaseSrc, DAQmxSetSampClkTimebaseSrc, DAQmxResetSampClkTimebaseSrc, DAQmxGetSampClkTimebaseActiveEdge, DAQmxSetSampClkTimebaseActiveEdge
public DAQmxResetSampClkTimebaseActiveEdge, DAQmxGetSampClkTimebaseMasterTimebaseDiv, DAQmxSetSampClkTimebaseMasterTimebaseDiv, DAQmxResetSampClkTimebaseMasterTimebaseDiv, DAQmxGetSampClkTimebaseTerm, DAQmxGetSampClkDigFltrEnable
public DAQmxSetSampClkDigFltrEnable, DAQmxResetSampClkDigFltrEnable, DAQmxGetSampClkDigFltrMinPulseWidth, DAQmxSetSampClkDigFltrMinPulseWidth, DAQmxResetSampClkDigFltrMinPulseWidth, DAQmxGetSampClkDigFltrTimebaseSrc
public DAQmxSetSampClkDigFltrTimebaseSrc, DAQmxResetSampClkDigFltrTimebaseSrc, DAQmxGetSampClkDigFltrTimebaseRate, DAQmxSetSampClkDigFltrTimebaseRate, DAQmxResetSampClkDigFltrTimebaseRate, DAQmxGetSampClkDigSyncEnable
public DAQmxSetSampClkDigSyncEnable, DAQmxResetSampClkDigSyncEnable, DAQmxGetSampClkWriteWfmUseInitialWfmDT, DAQmxSetSampClkWriteWfmUseInitialWfmDT, DAQmxResetSampClkWriteWfmUseInitialWfmDT, DAQmxGetHshkDelayAfterXfer
public DAQmxSetHshkDelayAfterXfer, DAQmxResetHshkDelayAfterXfer, DAQmxGetHshkStartCond, DAQmxSetHshkStartCond, DAQmxResetHshkStartCond, DAQmxGetHshkSampleInputDataWhen
public DAQmxSetHshkSampleInputDataWhen, DAQmxResetHshkSampleInputDataWhen, DAQmxGetChangeDetectDIRisingEdgePhysicalChans, DAQmxSetChangeDetectDIRisingEdgePhysicalChans, DAQmxResetChangeDetectDIRisingEdgePhysicalChans, DAQmxGetChangeDetectDIFallingEdgePhysicalChans
public DAQmxSetChangeDetectDIFallingEdgePhysicalChans, DAQmxResetChangeDetectDIFallingEdgePhysicalChans, DAQmxGetChangeDetectDITristate, DAQmxSetChangeDetectDITristate, DAQmxResetChangeDetectDITristate, DAQmxGetOnDemandSimultaneousAOEnable
public DAQmxSetOnDemandSimultaneousAOEnable, DAQmxResetOnDemandSimultaneousAOEnable, DAQmxGetImplicitUnderflowBehavior, DAQmxSetImplicitUnderflowBehavior, DAQmxResetImplicitUnderflowBehavior, DAQmxGetAIConvRate
public DAQmxSetAIConvRate, DAQmxResetAIConvRate, DAQmxGetAIConvRateEx, DAQmxSetAIConvRateEx, DAQmxResetAIConvRateEx, DAQmxGetAIConvMaxRate
public DAQmxGetAIConvMaxRateEx, DAQmxGetAIConvSrc, DAQmxSetAIConvSrc, DAQmxResetAIConvSrc, DAQmxGetAIConvSrcEx, DAQmxSetAIConvSrcEx
public DAQmxResetAIConvSrcEx, DAQmxGetAIConvActiveEdge, DAQmxSetAIConvActiveEdge, DAQmxResetAIConvActiveEdge, DAQmxGetAIConvActiveEdgeEx, DAQmxSetAIConvActiveEdgeEx
public DAQmxResetAIConvActiveEdgeEx, DAQmxGetAIConvTimebaseDiv, DAQmxSetAIConvTimebaseDiv, DAQmxResetAIConvTimebaseDiv, DAQmxGetAIConvTimebaseDivEx, DAQmxSetAIConvTimebaseDivEx
public DAQmxResetAIConvTimebaseDivEx, DAQmxGetAIConvTimebaseSrc, DAQmxSetAIConvTimebaseSrc, DAQmxResetAIConvTimebaseSrc, DAQmxGetAIConvTimebaseSrcEx, DAQmxSetAIConvTimebaseSrcEx
public DAQmxResetAIConvTimebaseSrcEx, DAQmxGetDelayFromSampClkDelayUnits, DAQmxSetDelayFromSampClkDelayUnits, DAQmxResetDelayFromSampClkDelayUnits, DAQmxGetDelayFromSampClkDelayUnitsEx, DAQmxSetDelayFromSampClkDelayUnitsEx
public DAQmxResetDelayFromSampClkDelayUnitsEx, DAQmxGetDelayFromSampClkDelay, DAQmxSetDelayFromSampClkDelay, DAQmxResetDelayFromSampClkDelay, DAQmxGetDelayFromSampClkDelayEx, DAQmxSetDelayFromSampClkDelayEx
public DAQmxResetDelayFromSampClkDelayEx, DAQmxGetAIConvDigFltrEnable, DAQmxSetAIConvDigFltrEnable, DAQmxResetAIConvDigFltrEnable, DAQmxGetAIConvDigFltrEnableEx, DAQmxSetAIConvDigFltrEnableEx
public DAQmxResetAIConvDigFltrEnableEx, DAQmxGetAIConvDigFltrMinPulseWidth, DAQmxSetAIConvDigFltrMinPulseWidth, DAQmxResetAIConvDigFltrMinPulseWidth, DAQmxGetAIConvDigFltrMinPulseWidthEx, DAQmxSetAIConvDigFltrMinPulseWidthEx
public DAQmxResetAIConvDigFltrMinPulseWidthEx, DAQmxGetAIConvDigFltrTimebaseSrc, DAQmxSetAIConvDigFltrTimebaseSrc, DAQmxResetAIConvDigFltrTimebaseSrc, DAQmxGetAIConvDigFltrTimebaseSrcEx, DAQmxSetAIConvDigFltrTimebaseSrcEx
public DAQmxResetAIConvDigFltrTimebaseSrcEx, DAQmxGetAIConvDigFltrTimebaseRate, DAQmxSetAIConvDigFltrTimebaseRate, DAQmxResetAIConvDigFltrTimebaseRate, DAQmxGetAIConvDigFltrTimebaseRateEx, DAQmxSetAIConvDigFltrTimebaseRateEx
public DAQmxResetAIConvDigFltrTimebaseRateEx, DAQmxGetAIConvDigSyncEnable, DAQmxSetAIConvDigSyncEnable, DAQmxResetAIConvDigSyncEnable, DAQmxGetAIConvDigSyncEnableEx, DAQmxSetAIConvDigSyncEnableEx
public DAQmxResetAIConvDigSyncEnableEx, DAQmxGetMasterTimebaseRate, DAQmxSetMasterTimebaseRate, DAQmxResetMasterTimebaseRate, DAQmxGetMasterTimebaseSrc, DAQmxSetMasterTimebaseSrc
public DAQmxResetMasterTimebaseSrc, DAQmxGetRefClkRate, DAQmxSetRefClkRate, DAQmxResetRefClkRate, DAQmxGetRefClkSrc, DAQmxSetRefClkSrc
public DAQmxResetRefClkSrc, DAQmxGetSyncPulseType, DAQmxSetSyncPulseType, DAQmxResetSyncPulseType, DAQmxGetSyncPulseSrc, DAQmxSetSyncPulseSrc
public DAQmxResetSyncPulseSrc, DAQmxGetSyncPulseTimeWhen, DAQmxSetSyncPulseTimeWhen, DAQmxResetSyncPulseTimeWhen, DAQmxGetSyncPulseTimeTimescale, DAQmxSetSyncPulseTimeTimescale
public DAQmxResetSyncPulseTimeTimescale, DAQmxGetSyncPulseSyncTime, DAQmxGetSyncPulseMinDelayToStart, DAQmxSetSyncPulseMinDelayToStart, DAQmxResetSyncPulseMinDelayToStart, DAQmxGetSyncPulseResetTime
public DAQmxGetSyncPulseResetDelay, DAQmxSetSyncPulseResetDelay, DAQmxResetSyncPulseResetDelay, DAQmxGetSyncPulseTerm, DAQmxGetSyncClkInterval, DAQmxSetSyncClkInterval
public DAQmxResetSyncClkInterval, DAQmxGetSampTimingEngine, DAQmxSetSampTimingEngine, DAQmxResetSampTimingEngine, DAQmxGetFirstSampTimestampEnable, DAQmxSetFirstSampTimestampEnable
public DAQmxResetFirstSampTimestampEnable, DAQmxGetFirstSampTimestampTimescale, DAQmxSetFirstSampTimestampTimescale, DAQmxResetFirstSampTimestampTimescale, DAQmxGetFirstSampTimestampVal, DAQmxGetFirstSampClkWhen
public DAQmxSetFirstSampClkWhen, DAQmxResetFirstSampClkWhen, DAQmxGetFirstSampClkTimescale, DAQmxSetFirstSampClkTimescale, DAQmxResetFirstSampClkTimescale, DAQmxGetFirstSampClkOffset
public DAQmxSetFirstSampClkOffset, DAQmxResetFirstSampClkOffset, DAQmxGetStartTrigType, DAQmxSetStartTrigType, DAQmxResetStartTrigType, DAQmxGetStartTrigTerm
public DAQmxGetDigEdgeStartTrigSrc, DAQmxSetDigEdgeStartTrigSrc, DAQmxResetDigEdgeStartTrigSrc, DAQmxGetDigEdgeStartTrigEdge, DAQmxSetDigEdgeStartTrigEdge, DAQmxResetDigEdgeStartTrigEdge
public DAQmxGetDigEdgeStartTrigDigFltrEnable, DAQmxSetDigEdgeStartTrigDigFltrEnable, DAQmxResetDigEdgeStartTrigDigFltrEnable, DAQmxGetDigEdgeStartTrigDigFltrMinPulseWidth, DAQmxSetDigEdgeStartTrigDigFltrMinPulseWidth, DAQmxResetDigEdgeStartTrigDigFltrMinPulseWidth
public DAQmxGetDigEdgeStartTrigDigFltrTimebaseSrc, DAQmxSetDigEdgeStartTrigDigFltrTimebaseSrc, DAQmxResetDigEdgeStartTrigDigFltrTimebaseSrc, DAQmxGetDigEdgeStartTrigDigFltrTimebaseRate, DAQmxSetDigEdgeStartTrigDigFltrTimebaseRate, DAQmxResetDigEdgeStartTrigDigFltrTimebaseRate
public DAQmxGetDigEdgeStartTrigDigSyncEnable, DAQmxSetDigEdgeStartTrigDigSyncEnable, DAQmxResetDigEdgeStartTrigDigSyncEnable, DAQmxGetDigPatternStartTrigSrc, DAQmxSetDigPatternStartTrigSrc, DAQmxResetDigPatternStartTrigSrc
public DAQmxGetDigPatternStartTrigPattern, DAQmxSetDigPatternStartTrigPattern, DAQmxResetDigPatternStartTrigPattern, DAQmxGetDigPatternStartTrigWhen, DAQmxSetDigPatternStartTrigWhen, DAQmxResetDigPatternStartTrigWhen
public DAQmxGetAnlgEdgeStartTrigSrc, DAQmxSetAnlgEdgeStartTrigSrc, DAQmxResetAnlgEdgeStartTrigSrc, DAQmxGetAnlgEdgeStartTrigSlope, DAQmxSetAnlgEdgeStartTrigSlope, DAQmxResetAnlgEdgeStartTrigSlope
public DAQmxGetAnlgEdgeStartTrigLvl, DAQmxSetAnlgEdgeStartTrigLvl, DAQmxResetAnlgEdgeStartTrigLvl, DAQmxGetAnlgEdgeStartTrigHyst, DAQmxSetAnlgEdgeStartTrigHyst, DAQmxResetAnlgEdgeStartTrigHyst
public DAQmxGetAnlgEdgeStartTrigCoupling, DAQmxSetAnlgEdgeStartTrigCoupling, DAQmxResetAnlgEdgeStartTrigCoupling, DAQmxGetAnlgEdgeStartTrigDigFltrEnable, DAQmxSetAnlgEdgeStartTrigDigFltrEnable, DAQmxResetAnlgEdgeStartTrigDigFltrEnable
public DAQmxGetAnlgEdgeStartTrigDigFltrMinPulseWidth, DAQmxSetAnlgEdgeStartTrigDigFltrMinPulseWidth, DAQmxResetAnlgEdgeStartTrigDigFltrMinPulseWidth, DAQmxGetAnlgEdgeStartTrigDigFltrTimebaseSrc, DAQmxSetAnlgEdgeStartTrigDigFltrTimebaseSrc, DAQmxResetAnlgEdgeStartTrigDigFltrTimebaseSrc
public DAQmxGetAnlgEdgeStartTrigDigFltrTimebaseRate, DAQmxSetAnlgEdgeStartTrigDigFltrTimebaseRate, DAQmxResetAnlgEdgeStartTrigDigFltrTimebaseRate, DAQmxGetAnlgEdgeStartTrigDigSyncEnable, DAQmxSetAnlgEdgeStartTrigDigSyncEnable, DAQmxResetAnlgEdgeStartTrigDigSyncEnable
public DAQmxGetAnlgMultiEdgeStartTrigSrcs, DAQmxSetAnlgMultiEdgeStartTrigSrcs, DAQmxResetAnlgMultiEdgeStartTrigSrcs, DAQmxGetAnlgMultiEdgeStartTrigSlopes, DAQmxSetAnlgMultiEdgeStartTrigSlopes, DAQmxResetAnlgMultiEdgeStartTrigSlopes
public DAQmxGetAnlgMultiEdgeStartTrigLvls, DAQmxSetAnlgMultiEdgeStartTrigLvls, DAQmxResetAnlgMultiEdgeStartTrigLvls, DAQmxGetAnlgMultiEdgeStartTrigHysts, DAQmxSetAnlgMultiEdgeStartTrigHysts, DAQmxResetAnlgMultiEdgeStartTrigHysts
public DAQmxGetAnlgMultiEdgeStartTrigCouplings, DAQmxSetAnlgMultiEdgeStartTrigCouplings, DAQmxResetAnlgMultiEdgeStartTrigCouplings, DAQmxGetAnlgWinStartTrigSrc, DAQmxSetAnlgWinStartTrigSrc, DAQmxResetAnlgWinStartTrigSrc
public DAQmxGetAnlgWinStartTrigWhen, DAQmxSetAnlgWinStartTrigWhen, DAQmxResetAnlgWinStartTrigWhen, DAQmxGetAnlgWinStartTrigTop, DAQmxSetAnlgWinStartTrigTop, DAQmxResetAnlgWinStartTrigTop
public DAQmxGetAnlgWinStartTrigBtm, DAQmxSetAnlgWinStartTrigBtm, DAQmxResetAnlgWinStartTrigBtm, DAQmxGetAnlgWinStartTrigCoupling, DAQmxSetAnlgWinStartTrigCoupling, DAQmxResetAnlgWinStartTrigCoupling
public DAQmxGetAnlgWinStartTrigDigFltrEnable, DAQmxSetAnlgWinStartTrigDigFltrEnable, DAQmxResetAnlgWinStartTrigDigFltrEnable, DAQmxGetAnlgWinStartTrigDigFltrMinPulseWidth, DAQmxSetAnlgWinStartTrigDigFltrMinPulseWidth, DAQmxResetAnlgWinStartTrigDigFltrMinPulseWidth
public DAQmxGetAnlgWinStartTrigDigFltrTimebaseSrc, DAQmxSetAnlgWinStartTrigDigFltrTimebaseSrc, DAQmxResetAnlgWinStartTrigDigFltrTimebaseSrc, DAQmxGetAnlgWinStartTrigDigFltrTimebaseRate, DAQmxSetAnlgWinStartTrigDigFltrTimebaseRate, DAQmxResetAnlgWinStartTrigDigFltrTimebaseRate
public DAQmxGetAnlgWinStartTrigDigSyncEnable, DAQmxSetAnlgWinStartTrigDigSyncEnable, DAQmxResetAnlgWinStartTrigDigSyncEnable, DAQmxGetStartTrigTrigWhen, DAQmxSetStartTrigTrigWhen, DAQmxResetStartTrigTrigWhen
public DAQmxGetStartTrigTimescale, DAQmxSetStartTrigTimescale, DAQmxResetStartTrigTimescale, DAQmxGetStartTrigTimestampEnable, DAQmxSetStartTrigTimestampEnable, DAQmxResetStartTrigTimestampEnable
public DAQmxGetStartTrigTimestampTimescale, DAQmxSetStartTrigTimestampTimescale, DAQmxResetStartTrigTimestampTimescale, DAQmxGetStartTrigTimestampVal, DAQmxGetStartTrigDelay, DAQmxSetStartTrigDelay
public DAQmxResetStartTrigDelay, DAQmxGetStartTrigDelayUnits, DAQmxSetStartTrigDelayUnits, DAQmxResetStartTrigDelayUnits, DAQmxGetStartTrigRetriggerable, DAQmxSetStartTrigRetriggerable
public DAQmxResetStartTrigRetriggerable, DAQmxGetStartTrigTrigWin, DAQmxSetStartTrigTrigWin, DAQmxResetStartTrigTrigWin, DAQmxGetStartTrigRetriggerWin, DAQmxSetStartTrigRetriggerWin
public DAQmxResetStartTrigRetriggerWin, DAQmxGetStartTrigMaxNumTrigsToDetect, DAQmxSetStartTrigMaxNumTrigsToDetect, DAQmxResetStartTrigMaxNumTrigsToDetect, DAQmxGetRefTrigType, DAQmxSetRefTrigType
public DAQmxResetRefTrigType, DAQmxGetRefTrigPretrigSamples, DAQmxSetRefTrigPretrigSamples, DAQmxResetRefTrigPretrigSamples, DAQmxGetRefTrigTerm, DAQmxGetDigEdgeRefTrigSrc
public DAQmxSetDigEdgeRefTrigSrc, DAQmxResetDigEdgeRefTrigSrc, DAQmxGetDigEdgeRefTrigEdge, DAQmxSetDigEdgeRefTrigEdge, DAQmxResetDigEdgeRefTrigEdge, DAQmxGetDigEdgeRefTrigDigFltrEnable
public DAQmxSetDigEdgeRefTrigDigFltrEnable, DAQmxResetDigEdgeRefTrigDigFltrEnable, DAQmxGetDigEdgeRefTrigDigFltrMinPulseWidth, DAQmxSetDigEdgeRefTrigDigFltrMinPulseWidth, DAQmxResetDigEdgeRefTrigDigFltrMinPulseWidth, DAQmxGetDigEdgeRefTrigDigFltrTimebaseSrc
public DAQmxSetDigEdgeRefTrigDigFltrTimebaseSrc, DAQmxResetDigEdgeRefTrigDigFltrTimebaseSrc, DAQmxGetDigEdgeRefTrigDigFltrTimebaseRate, DAQmxSetDigEdgeRefTrigDigFltrTimebaseRate, DAQmxResetDigEdgeRefTrigDigFltrTimebaseRate, DAQmxGetDigEdgeRefTrigDigSyncEnable
public DAQmxSetDigEdgeRefTrigDigSyncEnable, DAQmxResetDigEdgeRefTrigDigSyncEnable, DAQmxGetDigPatternRefTrigSrc, DAQmxSetDigPatternRefTrigSrc, DAQmxResetDigPatternRefTrigSrc, DAQmxGetDigPatternRefTrigPattern
public DAQmxSetDigPatternRefTrigPattern, DAQmxResetDigPatternRefTrigPattern, DAQmxGetDigPatternRefTrigWhen, DAQmxSetDigPatternRefTrigWhen, DAQmxResetDigPatternRefTrigWhen, DAQmxGetAnlgEdgeRefTrigSrc
public DAQmxSetAnlgEdgeRefTrigSrc, DAQmxResetAnlgEdgeRefTrigSrc, DAQmxGetAnlgEdgeRefTrigSlope, DAQmxSetAnlgEdgeRefTrigSlope, DAQmxResetAnlgEdgeRefTrigSlope, DAQmxGetAnlgEdgeRefTrigLvl
public DAQmxSetAnlgEdgeRefTrigLvl, DAQmxResetAnlgEdgeRefTrigLvl, DAQmxGetAnlgEdgeRefTrigHyst, DAQmxSetAnlgEdgeRefTrigHyst, DAQmxResetAnlgEdgeRefTrigHyst, DAQmxGetAnlgEdgeRefTrigCoupling
public DAQmxSetAnlgEdgeRefTrigCoupling, DAQmxResetAnlgEdgeRefTrigCoupling, DAQmxGetAnlgEdgeRefTrigDigFltrEnable, DAQmxSetAnlgEdgeRefTrigDigFltrEnable, DAQmxResetAnlgEdgeRefTrigDigFltrEnable, DAQmxGetAnlgEdgeRefTrigDigFltrMinPulseWidth
public DAQmxSetAnlgEdgeRefTrigDigFltrMinPulseWidth, DAQmxResetAnlgEdgeRefTrigDigFltrMinPulseWidth, DAQmxGetAnlgEdgeRefTrigDigFltrTimebaseSrc, DAQmxSetAnlgEdgeRefTrigDigFltrTimebaseSrc, DAQmxResetAnlgEdgeRefTrigDigFltrTimebaseSrc, DAQmxGetAnlgEdgeRefTrigDigFltrTimebaseRate
public DAQmxSetAnlgEdgeRefTrigDigFltrTimebaseRate, DAQmxResetAnlgEdgeRefTrigDigFltrTimebaseRate, DAQmxGetAnlgEdgeRefTrigDigSyncEnable, DAQmxSetAnlgEdgeRefTrigDigSyncEnable, DAQmxResetAnlgEdgeRefTrigDigSyncEnable, DAQmxGetAnlgMultiEdgeRefTrigSrcs
public DAQmxSetAnlgMultiEdgeRefTrigSrcs, DAQmxResetAnlgMultiEdgeRefTrigSrcs, DAQmxGetAnlgMultiEdgeRefTrigSlopes, DAQmxSetAnlgMultiEdgeRefTrigSlopes, DAQmxResetAnlgMultiEdgeRefTrigSlopes, DAQmxGetAnlgMultiEdgeRefTrigLvls
public DAQmxSetAnlgMultiEdgeRefTrigLvls, DAQmxResetAnlgMultiEdgeRefTrigLvls, DAQmxGetAnlgMultiEdgeRefTrigHysts, DAQmxSetAnlgMultiEdgeRefTrigHysts, DAQmxResetAnlgMultiEdgeRefTrigHysts, DAQmxGetAnlgMultiEdgeRefTrigCouplings
public DAQmxSetAnlgMultiEdgeRefTrigCouplings, DAQmxResetAnlgMultiEdgeRefTrigCouplings, DAQmxGetAnlgWinRefTrigSrc, DAQmxSetAnlgWinRefTrigSrc, DAQmxResetAnlgWinRefTrigSrc, DAQmxGetAnlgWinRefTrigWhen
public DAQmxSetAnlgWinRefTrigWhen, DAQmxResetAnlgWinRefTrigWhen, DAQmxGetAnlgWinRefTrigTop, DAQmxSetAnlgWinRefTrigTop, DAQmxResetAnlgWinRefTrigTop, DAQmxGetAnlgWinRefTrigBtm
public DAQmxSetAnlgWinRefTrigBtm, DAQmxResetAnlgWinRefTrigBtm, DAQmxGetAnlgWinRefTrigCoupling, DAQmxSetAnlgWinRefTrigCoupling, DAQmxResetAnlgWinRefTrigCoupling, DAQmxGetAnlgWinRefTrigDigFltrEnable
public DAQmxSetAnlgWinRefTrigDigFltrEnable, DAQmxResetAnlgWinRefTrigDigFltrEnable, DAQmxGetAnlgWinRefTrigDigFltrMinPulseWidth, DAQmxSetAnlgWinRefTrigDigFltrMinPulseWidth, DAQmxResetAnlgWinRefTrigDigFltrMinPulseWidth, DAQmxGetAnlgWinRefTrigDigFltrTimebaseSrc
public DAQmxSetAnlgWinRefTrigDigFltrTimebaseSrc, DAQmxResetAnlgWinRefTrigDigFltrTimebaseSrc, DAQmxGetAnlgWinRefTrigDigFltrTimebaseRate, DAQmxSetAnlgWinRefTrigDigFltrTimebaseRate, DAQmxResetAnlgWinRefTrigDigFltrTimebaseRate, DAQmxGetAnlgWinRefTrigDigSyncEnable
public DAQmxSetAnlgWinRefTrigDigSyncEnable, DAQmxResetAnlgWinRefTrigDigSyncEnable, DAQmxGetRefTrigAutoTrigEnable, DAQmxSetRefTrigAutoTrigEnable, DAQmxResetRefTrigAutoTrigEnable, DAQmxGetRefTrigAutoTriggered
public DAQmxGetRefTrigTimestampEnable, DAQmxSetRefTrigTimestampEnable, DAQmxResetRefTrigTimestampEnable, DAQmxGetRefTrigTimestampTimescale, DAQmxSetRefTrigTimestampTimescale, DAQmxResetRefTrigTimestampTimescale
public DAQmxGetRefTrigTimestampVal, DAQmxGetRefTrigDelay, DAQmxSetRefTrigDelay, DAQmxResetRefTrigDelay, DAQmxGetRefTrigRetriggerable, DAQmxSetRefTrigRetriggerable
public DAQmxResetRefTrigRetriggerable, DAQmxGetRefTrigTrigWin, DAQmxSetRefTrigTrigWin, DAQmxResetRefTrigTrigWin, DAQmxGetRefTrigRetriggerWin, DAQmxSetRefTrigRetriggerWin
public DAQmxResetRefTrigRetriggerWin, DAQmxGetRefTrigMaxNumTrigsToDetect, DAQmxSetRefTrigMaxNumTrigsToDetect, DAQmxResetRefTrigMaxNumTrigsToDetect, DAQmxGetAdvTrigType, DAQmxSetAdvTrigType
public DAQmxResetAdvTrigType, DAQmxGetDigEdgeAdvTrigSrc, DAQmxSetDigEdgeAdvTrigSrc, DAQmxResetDigEdgeAdvTrigSrc, DAQmxGetDigEdgeAdvTrigEdge, DAQmxSetDigEdgeAdvTrigEdge
public DAQmxResetDigEdgeAdvTrigEdge, DAQmxGetDigEdgeAdvTrigDigFltrEnable, DAQmxSetDigEdgeAdvTrigDigFltrEnable, DAQmxResetDigEdgeAdvTrigDigFltrEnable, DAQmxGetHshkTrigType, DAQmxSetHshkTrigType
public DAQmxResetHshkTrigType, DAQmxGetInterlockedHshkTrigSrc, DAQmxSetInterlockedHshkTrigSrc, DAQmxResetInterlockedHshkTrigSrc, DAQmxGetInterlockedHshkTrigAssertedLvl, DAQmxSetInterlockedHshkTrigAssertedLvl
public DAQmxResetInterlockedHshkTrigAssertedLvl, DAQmxGetPauseTrigType, DAQmxSetPauseTrigType, DAQmxResetPauseTrigType, DAQmxGetPauseTrigTerm, DAQmxGetAnlgLvlPauseTrigSrc
public DAQmxSetAnlgLvlPauseTrigSrc, DAQmxResetAnlgLvlPauseTrigSrc, DAQmxGetAnlgLvlPauseTrigWhen, DAQmxSetAnlgLvlPauseTrigWhen, DAQmxResetAnlgLvlPauseTrigWhen, DAQmxGetAnlgLvlPauseTrigLvl
public DAQmxSetAnlgLvlPauseTrigLvl, DAQmxResetAnlgLvlPauseTrigLvl, DAQmxGetAnlgLvlPauseTrigHyst, DAQmxSetAnlgLvlPauseTrigHyst, DAQmxResetAnlgLvlPauseTrigHyst, DAQmxGetAnlgLvlPauseTrigCoupling
public DAQmxSetAnlgLvlPauseTrigCoupling, DAQmxResetAnlgLvlPauseTrigCoupling, DAQmxGetAnlgLvlPauseTrigDigFltrEnable, DAQmxSetAnlgLvlPauseTrigDigFltrEnable, DAQmxResetAnlgLvlPauseTrigDigFltrEnable, DAQmxGetAnlgLvlPauseTrigDigFltrMinPulseWidth
public DAQmxSetAnlgLvlPauseTrigDigFltrMinPulseWidth, DAQmxResetAnlgLvlPauseTrigDigFltrMinPulseWidth, DAQmxGetAnlgLvlPauseTrigDigFltrTimebaseSrc, DAQmxSetAnlgLvlPauseTrigDigFltrTimebaseSrc, DAQmxResetAnlgLvlPauseTrigDigFltrTimebaseSrc, DAQmxGetAnlgLvlPauseTrigDigFltrTimebaseRate
public DAQmxSetAnlgLvlPauseTrigDigFltrTimebaseRate, DAQmxResetAnlgLvlPauseTrigDigFltrTimebaseRate, DAQmxGetAnlgLvlPauseTrigDigSyncEnable, DAQmxSetAnlgLvlPauseTrigDigSyncEnable, DAQmxResetAnlgLvlPauseTrigDigSyncEnable, DAQmxGetAnlgWinPauseTrigSrc
public DAQmxSetAnlgWinPauseTrigSrc, DAQmxResetAnlgWinPauseTrigSrc, DAQmxGetAnlgWinPauseTrigWhen, DAQmxSetAnlgWinPauseTrigWhen, DAQmxResetAnlgWinPauseTrigWhen, DAQmxGetAnlgWinPauseTrigTop
public DAQmxSetAnlgWinPauseTrigTop, DAQmxResetAnlgWinPauseTrigTop, DAQmxGetAnlgWinPauseTrigBtm, DAQmxSetAnlgWinPauseTrigBtm, DAQmxResetAnlgWinPauseTrigBtm, DAQmxGetAnlgWinPauseTrigCoupling
public DAQmxSetAnlgWinPauseTrigCoupling, DAQmxResetAnlgWinPauseTrigCoupling, DAQmxGetAnlgWinPauseTrigDigFltrEnable, DAQmxSetAnlgWinPauseTrigDigFltrEnable, DAQmxResetAnlgWinPauseTrigDigFltrEnable, DAQmxGetAnlgWinPauseTrigDigFltrMinPulseWidth
public DAQmxSetAnlgWinPauseTrigDigFltrMinPulseWidth, DAQmxResetAnlgWinPauseTrigDigFltrMinPulseWidth, DAQmxGetAnlgWinPauseTrigDigFltrTimebaseSrc, DAQmxSetAnlgWinPauseTrigDigFltrTimebaseSrc, DAQmxResetAnlgWinPauseTrigDigFltrTimebaseSrc, DAQmxGetAnlgWinPauseTrigDigFltrTimebaseRate
public DAQmxSetAnlgWinPauseTrigDigFltrTimebaseRate, DAQmxResetAnlgWinPauseTrigDigFltrTimebaseRate, DAQmxGetAnlgWinPauseTrigDigSyncEnable, DAQmxSetAnlgWinPauseTrigDigSyncEnable, DAQmxResetAnlgWinPauseTrigDigSyncEnable, DAQmxGetDigLvlPauseTrigSrc
public DAQmxSetDigLvlPauseTrigSrc, DAQmxResetDigLvlPauseTrigSrc, DAQmxGetDigLvlPauseTrigWhen, DAQmxSetDigLvlPauseTrigWhen, DAQmxResetDigLvlPauseTrigWhen, DAQmxGetDigLvlPauseTrigDigFltrEnable
public DAQmxSetDigLvlPauseTrigDigFltrEnable, DAQmxResetDigLvlPauseTrigDigFltrEnable, DAQmxGetDigLvlPauseTrigDigFltrMinPulseWidth, DAQmxSetDigLvlPauseTrigDigFltrMinPulseWidth, DAQmxResetDigLvlPauseTrigDigFltrMinPulseWidth, DAQmxGetDigLvlPauseTrigDigFltrTimebaseSrc
public DAQmxSetDigLvlPauseTrigDigFltrTimebaseSrc, DAQmxResetDigLvlPauseTrigDigFltrTimebaseSrc, DAQmxGetDigLvlPauseTrigDigFltrTimebaseRate, DAQmxSetDigLvlPauseTrigDigFltrTimebaseRate, DAQmxResetDigLvlPauseTrigDigFltrTimebaseRate, DAQmxGetDigLvlPauseTrigDigSyncEnable
public DAQmxSetDigLvlPauseTrigDigSyncEnable, DAQmxResetDigLvlPauseTrigDigSyncEnable, DAQmxGetDigPatternPauseTrigSrc, DAQmxSetDigPatternPauseTrigSrc, DAQmxResetDigPatternPauseTrigSrc, DAQmxGetDigPatternPauseTrigPattern
public DAQmxSetDigPatternPauseTrigPattern, DAQmxResetDigPatternPauseTrigPattern, DAQmxGetDigPatternPauseTrigWhen, DAQmxSetDigPatternPauseTrigWhen, DAQmxResetDigPatternPauseTrigWhen, DAQmxGetArmStartTrigType
public DAQmxSetArmStartTrigType, DAQmxResetArmStartTrigType, DAQmxGetArmStartTerm, DAQmxGetDigEdgeArmStartTrigSrc, DAQmxSetDigEdgeArmStartTrigSrc, DAQmxResetDigEdgeArmStartTrigSrc
public DAQmxGetDigEdgeArmStartTrigEdge, DAQmxSetDigEdgeArmStartTrigEdge, DAQmxResetDigEdgeArmStartTrigEdge, DAQmxGetDigEdgeArmStartTrigDigFltrEnable, DAQmxSetDigEdgeArmStartTrigDigFltrEnable, DAQmxResetDigEdgeArmStartTrigDigFltrEnable
public DAQmxGetDigEdgeArmStartTrigDigFltrMinPulseWidth, DAQmxSetDigEdgeArmStartTrigDigFltrMinPulseWidth, DAQmxResetDigEdgeArmStartTrigDigFltrMinPulseWidth, DAQmxGetDigEdgeArmStartTrigDigFltrTimebaseSrc, DAQmxSetDigEdgeArmStartTrigDigFltrTimebaseSrc, DAQmxResetDigEdgeArmStartTrigDigFltrTimebaseSrc
public DAQmxGetDigEdgeArmStartTrigDigFltrTimebaseRate, DAQmxSetDigEdgeArmStartTrigDigFltrTimebaseRate, DAQmxResetDigEdgeArmStartTrigDigFltrTimebaseRate, DAQmxGetDigEdgeArmStartTrigDigSyncEnable, DAQmxSetDigEdgeArmStartTrigDigSyncEnable, DAQmxResetDigEdgeArmStartTrigDigSyncEnable
public DAQmxGetArmStartTrigTrigWhen, DAQmxSetArmStartTrigTrigWhen, DAQmxResetArmStartTrigTrigWhen, DAQmxGetArmStartTrigTimescale, DAQmxSetArmStartTrigTimescale, DAQmxResetArmStartTrigTimescale
public DAQmxGetArmStartTrigTimestampEnable, DAQmxSetArmStartTrigTimestampEnable, DAQmxResetArmStartTrigTimestampEnable, DAQmxGetArmStartTrigTimestampTimescale, DAQmxSetArmStartTrigTimestampTimescale, DAQmxResetArmStartTrigTimestampTimescale
public DAQmxGetArmStartTrigTimestampVal, DAQmxGetTriggerSyncType, DAQmxSetTriggerSyncType, DAQmxResetTriggerSyncType, DAQmxGetWatchdogTimeout, DAQmxSetWatchdogTimeout
public DAQmxResetWatchdogTimeout, DAQmxGetWatchdogExpirTrigType, DAQmxSetWatchdogExpirTrigType, DAQmxResetWatchdogExpirTrigType, DAQmxGetWatchdogExpirTrigTrigOnNetworkConnLoss, DAQmxSetWatchdogExpirTrigTrigOnNetworkConnLoss
public DAQmxResetWatchdogExpirTrigTrigOnNetworkConnLoss, DAQmxGetDigEdgeWatchdogExpirTrigSrc, DAQmxSetDigEdgeWatchdogExpirTrigSrc, DAQmxResetDigEdgeWatchdogExpirTrigSrc, DAQmxGetDigEdgeWatchdogExpirTrigEdge, DAQmxSetDigEdgeWatchdogExpirTrigEdge
public DAQmxResetDigEdgeWatchdogExpirTrigEdge, DAQmxGetWatchdogDOExpirState, DAQmxSetWatchdogDOExpirState, DAQmxResetWatchdogDOExpirState, DAQmxGetWatchdogAOOutputType, DAQmxSetWatchdogAOOutputType
public DAQmxResetWatchdogAOOutputType, DAQmxGetWatchdogAOExpirState, DAQmxSetWatchdogAOExpirState, DAQmxResetWatchdogAOExpirState, DAQmxGetWatchdogCOExpirState, DAQmxSetWatchdogCOExpirState
public DAQmxResetWatchdogCOExpirState, DAQmxGetWatchdogHasExpired, DAQmxGetWriteRelativeTo, DAQmxSetWriteRelativeTo, DAQmxResetWriteRelativeTo, DAQmxGetWriteOffset
public DAQmxSetWriteOffset, DAQmxResetWriteOffset, DAQmxGetWriteRegenMode, DAQmxSetWriteRegenMode, DAQmxResetWriteRegenMode, DAQmxGetWriteCurrWritePos
public DAQmxGetWriteOvercurrentChansExist, DAQmxGetWriteOvercurrentChans, DAQmxGetWriteOvertemperatureChansExist, DAQmxGetWriteOvertemperatureChans, DAQmxGetWriteExternalOvervoltageChansExist, DAQmxGetWriteExternalOvervoltageChans
public DAQmxGetWriteOverloadedChansExist, DAQmxGetWriteOverloadedChans, DAQmxGetWriteOpenCurrentLoopChansExist, DAQmxGetWriteOpenCurrentLoopChans, DAQmxGetWritePowerSupplyFaultChansExist, DAQmxGetWritePowerSupplyFaultChans
public DAQmxGetWriteSyncUnlockedChansExist, DAQmxGetWriteSyncUnlockedChans, DAQmxGetWriteSpaceAvail, DAQmxGetWriteTotalSampPerChanGenerated, DAQmxGetWriteAccessoryInsertionOrRemovalDetected, DAQmxGetWriteDevsWithInsertedOrRemovedAccessories
public DAQmxGetWriteRawDataWidth, DAQmxGetWriteNumChans, DAQmxGetWriteWaitMode, DAQmxSetWriteWaitMode, DAQmxResetWriteWaitMode, DAQmxGetWriteSleepTime
public DAQmxSetWriteSleepTime, DAQmxResetWriteSleepTime, DAQmxGetWriteDigitalLinesBytesPerChan, DAQmxGetSampClkTimingResponseMode, DAQmxSetSampClkTimingResponseMode, DAQmxResetSampClkTimingResponseMode
public DAQmx_Buf_Input_BufSize, DAQmx_Buf_Input_OnbrdBufSize, DAQmx_Buf_Output_BufSize, DAQmx_Buf_Output_OnbrdBufSize, DAQmx_SelfCal_Supported, DAQmx_SelfCal_LastTemp
public DAQmx_ExtCal_RecommendedInterval, DAQmx_ExtCal_LastTemp, DAQmx_Cal_UserDefinedInfo, DAQmx_Cal_UserDefinedInfo_MaxSize, DAQmx_Cal_DevTemp, DAQmx_Cal_AccConnectionCount
public DAQmx_Cal_RecommendedAccConnectionCountLimit, DAQmx_AI_Max, DAQmx_AI_Min, DAQmx_AI_CustomScaleName, DAQmx_AI_MeasType, DAQmx_AI_Voltage_Units
public DAQmx_AI_Voltage_dBRef, DAQmx_AI_Voltage_ACRMS_Units, DAQmx_AI_Temp_Units, DAQmx_AI_Thrmcpl_Type, DAQmx_AI_Thrmcpl_ScaleType, DAQmx_AI_Thrmcpl_CJCSrc
public DAQmx_AI_Thrmcpl_CJCVal, DAQmx_AI_Thrmcpl_CJCChan, DAQmx_AI_RTD_Type, DAQmx_AI_RTD_R0, DAQmx_AI_RTD_A, DAQmx_AI_RTD_B
public DAQmx_AI_RTD_C, DAQmx_AI_Thrmstr_A, DAQmx_AI_Thrmstr_B, DAQmx_AI_Thrmstr_C, DAQmx_AI_Thrmstr_R1, DAQmx_AI_ForceReadFromChan
public DAQmx_AI_Current_Units, DAQmx_AI_Current_ACRMS_Units, DAQmx_AI_Strain_Units, DAQmx_AI_StrainGage_ForceReadFromChan, DAQmx_AI_StrainGage_GageFactor, DAQmx_AI_StrainGage_PoissonRatio
public DAQmx_AI_StrainGage_Cfg, DAQmx_AI_RosetteStrainGage_RosetteType, DAQmx_AI_RosetteStrainGage_Orientation, DAQmx_AI_RosetteStrainGage_StrainChans, DAQmx_AI_RosetteStrainGage_RosetteMeasType, DAQmx_AI_Resistance_Units
public DAQmx_AI_Freq_Units, DAQmx_AI_Freq_ThreshVoltage, DAQmx_AI_Freq_Hyst, DAQmx_AI_LVDT_Units, DAQmx_AI_LVDT_Sensitivity, DAQmx_AI_LVDT_SensitivityUnits
public DAQmx_AI_RVDT_Units, DAQmx_AI_RVDT_Sensitivity, DAQmx_AI_RVDT_SensitivityUnits, DAQmx_AI_EddyCurrentProxProbe_Units, DAQmx_AI_EddyCurrentProxProbe_Sensitivity, DAQmx_AI_EddyCurrentProxProbe_SensitivityUnits
public DAQmx_AI_Power_Units, DAQmx_AI_CalculatedPowerVoltage_Max, DAQmx_AI_CalculatedPowerVoltage_Min, DAQmx_AI_CalculatedPowerCurrent_Max, DAQmx_AI_CalculatedPowerCurrent_Min, DAQmx_AI_SoundPressure_MaxSoundPressureLvl
public DAQmx_AI_SoundPressure_Units, DAQmx_AI_SoundPressure_dBRef, DAQmx_AI_Microphone_Sensitivity, DAQmx_AI_Accel_Units, DAQmx_AI_Accel_dBRef, DAQmx_AI_Accel_4WireDCVoltage_Sensitivity
public DAQmx_AI_Accel_4WireDCVoltage_SensitivityUnits, DAQmx_AI_Accel_Sensitivity, DAQmx_AI_Accel_SensitivityUnits, DAQmx_AI_Accel_Charge_Sensitivity, DAQmx_AI_Accel_Charge_SensitivityUnits, DAQmx_AI_Velocity_Units
public DAQmx_AI_Velocity_IEPESensor_dBRef, DAQmx_AI_Velocity_IEPESensor_Sensitivity, DAQmx_AI_Velocity_IEPESensor_SensitivityUnits, DAQmx_AI_Force_Units, DAQmx_AI_Force_IEPESensor_Sensitivity, DAQmx_AI_Force_IEPESensor_SensitivityUnits
public DAQmx_AI_Pressure_Units, DAQmx_AI_Torque_Units, DAQmx_AI_Bridge_Units, DAQmx_AI_Bridge_ElectricalUnits, DAQmx_AI_Bridge_PhysicalUnits, DAQmx_AI_Bridge_ScaleType
public DAQmx_AI_Bridge_TwoPointLin_First_ElectricalVal, DAQmx_AI_Bridge_TwoPointLin_First_PhysicalVal, DAQmx_AI_Bridge_TwoPointLin_Second_ElectricalVal, DAQmx_AI_Bridge_TwoPointLin_Second_PhysicalVal, DAQmx_AI_Bridge_Table_ElectricalVals, DAQmx_AI_Bridge_Table_PhysicalVals
public DAQmx_AI_Bridge_Poly_ForwardCoeff, DAQmx_AI_Bridge_Poly_ReverseCoeff, DAQmx_AI_Charge_Units, DAQmx_AI_Is_TEDS, DAQmx_AI_TEDS_Units, DAQmx_AI_Coupling
public DAQmx_AI_Impedance, DAQmx_AI_TermCfg, DAQmx_AI_InputSrc, DAQmx_AI_ResistanceCfg, DAQmx_AI_LeadWireResistance, DAQmx_AI_Bridge_Cfg
public DAQmx_AI_Bridge_NomResistance, DAQmx_AI_Bridge_InitialVoltage, DAQmx_AI_Bridge_InitialRatio, DAQmx_AI_Bridge_ShuntCal_Enable, DAQmx_AI_Bridge_ShuntCal_Select, DAQmx_AI_Bridge_ShuntCal_ShuntCalASrc
public DAQmx_AI_Bridge_ShuntCal_GainAdjust, DAQmx_AI_Bridge_ShuntCal_ShuntCalAResistance, DAQmx_AI_Bridge_ShuntCal_ShuntCalAActualResistance, DAQmx_AI_Bridge_ShuntCal_ShuntCalBResistance, DAQmx_AI_Bridge_ShuntCal_ShuntCalBActualResistance, DAQmx_AI_Bridge_Balance_CoarsePot
public DAQmx_AI_Bridge_Balance_FinePot, DAQmx_AI_CurrentShunt_Loc, DAQmx_AI_CurrentShunt_Resistance, DAQmx_AI_Excit_Sense, DAQmx_AI_Excit_Src, DAQmx_AI_Excit_Val
public DAQmx_AI_Excit_UseForScaling, DAQmx_AI_Excit_UseMultiplexed, DAQmx_AI_Excit_ActualVal, DAQmx_AI_Excit_DCorAC, DAQmx_AI_Excit_VoltageOrCurrent, DAQmx_AI_Excit_IdleOutputBehavior
public DAQmx_AI_ACExcit_Freq, DAQmx_AI_ACExcit_SyncEnable, DAQmx_AI_ACExcit_WireMode, DAQmx_AI_SensorPower_Voltage, DAQmx_AI_SensorPower_Cfg, DAQmx_AI_SensorPower_Type
public DAQmx_AI_OpenThrmcplDetectEnable, DAQmx_AI_Thrmcpl_LeadOffsetVoltage, DAQmx_AI_Atten, DAQmx_AI_ProbeAtten, DAQmx_AI_Lowpass_Enable, DAQmx_AI_Lowpass_CutoffFreq
public DAQmx_AI_Lowpass_SwitchCap_ClkSrc, DAQmx_AI_Lowpass_SwitchCap_ExtClkFreq, DAQmx_AI_Lowpass_SwitchCap_ExtClkDiv, DAQmx_AI_Lowpass_SwitchCap_OutClkDiv, DAQmx_AI_DigFltr_Enable, DAQmx_AI_DigFltr_Type
public DAQmx_AI_DigFltr_Response, DAQmx_AI_DigFltr_Order, DAQmx_AI_DigFltr_Lowpass_CutoffFreq, DAQmx_AI_DigFltr_Highpass_CutoffFreq, DAQmx_AI_DigFltr_Bandpass_CenterFreq, DAQmx_AI_DigFltr_Bandpass_Width
public DAQmx_AI_DigFltr_Notch_CenterFreq, DAQmx_AI_DigFltr_Notch_Width, DAQmx_AI_DigFltr_Coeff, DAQmx_AI_Filter_Enable, DAQmx_AI_Filter_Freq, DAQmx_AI_Filter_Response
public DAQmx_AI_Filter_Order, DAQmx_AI_FilterDelay, DAQmx_AI_FilterDelayUnits, DAQmx_AI_RemoveFilterDelay, DAQmx_AI_FilterDelayAdjustment, DAQmx_AI_AnalogPathDelay
public DAQmx_AI_AnalogPathDelayUnits, DAQmx_AI_RemoveAnalogPathDelay, DAQmx_AI_AveragingWinSize, DAQmx_AI_ResolutionUnits, DAQmx_AI_Resolution, DAQmx_AI_RawSampSize
public DAQmx_AI_RawSampJustification, DAQmx_AI_ADCTimingMode, DAQmx_AI_ADCCustomTimingMode, DAQmx_AI_Dither_Enable, DAQmx_AI_ChanCal_HasValidCalInfo, DAQmx_AI_ChanCal_EnableCal
public DAQmx_AI_ChanCal_ApplyCalIfExp, DAQmx_AI_ChanCal_ScaleType, DAQmx_AI_ChanCal_Table_PreScaledVals, DAQmx_AI_ChanCal_Table_ScaledVals, DAQmx_AI_ChanCal_Poly_ForwardCoeff, DAQmx_AI_ChanCal_Poly_ReverseCoeff
public DAQmx_AI_ChanCal_OperatorName, DAQmx_AI_ChanCal_Desc, DAQmx_AI_ChanCal_Verif_RefVals, DAQmx_AI_ChanCal_Verif_AcqVals, DAQmx_AI_Rng_High, DAQmx_AI_Rng_Low
public DAQmx_AI_DCOffset, DAQmx_AI_Gain, DAQmx_AI_SampAndHold_Enable, DAQmx_AI_AutoZeroMode, DAQmx_AI_ChopEnable, DAQmx_AI_DataXferMaxRate
public DAQmx_AI_DataXferMech, DAQmx_AI_DataXferReqCond, DAQmx_AI_DataXferCustomThreshold, DAQmx_AI_UsbXferReqSize, DAQmx_AI_UsbXferReqCount, DAQmx_AI_MemMapEnable
public DAQmx_AI_RawDataCompressionType, DAQmx_AI_LossyLSBRemoval_CompressedSampSize, DAQmx_AI_DevScalingCoeff, DAQmx_AI_EnhancedAliasRejectionEnable, DAQmx_AI_OpenChanDetectEnable, DAQmx_AI_InputLimitsFaultDetect_UpperLimit
public DAQmx_AI_InputLimitsFaultDetect_LowerLimit, DAQmx_AI_InputLimitsFaultDetectEnable, DAQmx_AI_PowerSupplyFaultDetectEnable, DAQmx_AI_OvercurrentDetectEnable, DAQmx_AO_Max, DAQmx_AO_Min
public DAQmx_AO_CustomScaleName, DAQmx_AO_OutputType, DAQmx_AO_Voltage_Units, DAQmx_AO_Voltage_CurrentLimit, DAQmx_AO_Current_Units, DAQmx_AO_FuncGen_Type
public DAQmx_AO_FuncGen_Freq, DAQmx_AO_FuncGen_Amplitude, DAQmx_AO_FuncGen_Offset, DAQmx_AO_FuncGen_StartPhase, DAQmx_AO_FuncGen_Square_DutyCycle, DAQmx_AO_FuncGen_ModulationType
public DAQmx_AO_FuncGen_FMDeviation, DAQmx_AO_OutputImpedance, DAQmx_AO_LoadImpedance, DAQmx_AO_IdleOutputBehavior, DAQmx_AO_TermCfg, DAQmx_AO_Common_Mode_Offset
public DAQmx_AO_ResolutionUnits, DAQmx_AO_Resolution, DAQmx_AO_DAC_Rng_High, DAQmx_AO_DAC_Rng_Low, DAQmx_AO_DAC_Ref_ConnToGnd, DAQmx_AO_DAC_Ref_AllowConnToGnd
public DAQmx_AO_DAC_Ref_Src, DAQmx_AO_DAC_Ref_ExtSrc, DAQmx_AO_DAC_Ref_Val, DAQmx_AO_DAC_Offset_Src, DAQmx_AO_DAC_Offset_ExtSrc, DAQmx_AO_DAC_Offset_Val
public DAQmx_AO_ReglitchEnable, DAQmx_AO_FilterDelay, DAQmx_AO_FilterDelayUnits, DAQmx_AO_FilterDelayAdjustment, DAQmx_AO_Gain, DAQmx_AO_UseOnlyOnBrdMem
public DAQmx_AO_DataXferMech, DAQmx_AO_DataXferReqCond, DAQmx_AO_UsbXferReqSize, DAQmx_AO_UsbXferReqCount, DAQmx_AO_MemMapEnable, DAQmx_AO_DevScalingCoeff
public DAQmx_AO_EnhancedImageRejectionEnable, DAQmx_DI_InvertLines, DAQmx_DI_NumLines, DAQmx_DI_DigFltr_Enable, DAQmx_DI_DigFltr_MinPulseWidth, DAQmx_DI_DigFltr_EnableBusMode
public DAQmx_DI_DigFltr_TimebaseSrc, DAQmx_DI_DigFltr_TimebaseRate, DAQmx_DI_DigSync_Enable, DAQmx_DI_Tristate, DAQmx_DI_LogicFamily, DAQmx_DI_DataXferMech
public DAQmx_DI_DataXferReqCond, DAQmx_DI_UsbXferReqSize, DAQmx_DI_UsbXferReqCount, DAQmx_DI_MemMapEnable, DAQmx_DI_AcquireOn, DAQmx_DO_OutputDriveType
public DAQmx_DO_InvertLines, DAQmx_DO_NumLines, DAQmx_DO_Tristate, DAQmx_DO_LineStates_StartState, DAQmx_DO_LineStates_PausedState, DAQmx_DO_LineStates_DoneState
public DAQmx_DO_LogicFamily, DAQmx_DO_Overcurrent_Limit, DAQmx_DO_Overcurrent_AutoReenable, DAQmx_DO_Overcurrent_ReenablePeriod, DAQmx_DO_UseOnlyOnBrdMem, DAQmx_DO_DataXferMech
public DAQmx_DO_DataXferReqCond, DAQmx_DO_UsbXferReqSize, DAQmx_DO_UsbXferReqCount, DAQmx_DO_MemMapEnable, DAQmx_DO_GenerateOn, DAQmx_CI_Max
public DAQmx_CI_Min, DAQmx_CI_CustomScaleName, DAQmx_CI_MeasType, DAQmx_CI_Freq_Units, DAQmx_CI_Freq_Term, DAQmx_CI_Freq_TermCfg
public DAQmx_CI_Freq_LogicLvlBehavior, DAQmx_CI_Freq_ThreshVoltage, DAQmx_CI_Freq_Hyst, DAQmx_CI_Freq_DigFltr_Enable, DAQmx_CI_Freq_DigFltr_MinPulseWidth, DAQmx_CI_Freq_DigFltr_TimebaseSrc
public DAQmx_CI_Freq_DigFltr_TimebaseRate, DAQmx_CI_Freq_DigSync_Enable, DAQmx_CI_Freq_StartingEdge, DAQmx_CI_Freq_MeasMeth, DAQmx_CI_Freq_EnableAveraging, DAQmx_CI_Freq_MeasTime
public DAQmx_CI_Freq_Div, DAQmx_CI_Period_Units, DAQmx_CI_Period_Term, DAQmx_CI_Period_TermCfg, DAQmx_CI_Period_LogicLvlBehavior, DAQmx_CI_Period_ThreshVoltage
public DAQmx_CI_Period_Hyst, DAQmx_CI_Period_DigFltr_Enable, DAQmx_CI_Period_DigFltr_MinPulseWidth, DAQmx_CI_Period_DigFltr_TimebaseSrc, DAQmx_CI_Period_DigFltr_TimebaseRate, DAQmx_CI_Period_DigSync_Enable
public DAQmx_CI_Period_StartingEdge, DAQmx_CI_Period_MeasMeth, DAQmx_CI_Period_EnableAveraging, DAQmx_CI_Period_MeasTime, DAQmx_CI_Period_Div, DAQmx_CI_CountEdges_Term
public DAQmx_CI_CountEdges_TermCfg, DAQmx_CI_CountEdges_LogicLvlBehavior, DAQmx_CI_CountEdges_ThreshVoltage, DAQmx_CI_CountEdges_Hyst, DAQmx_CI_CountEdges_DigFltr_Enable, DAQmx_CI_CountEdges_DigFltr_MinPulseWidth
public DAQmx_CI_CountEdges_DigFltr_TimebaseSrc, DAQmx_CI_CountEdges_DigFltr_TimebaseRate, DAQmx_CI_CountEdges_DigSync_Enable, DAQmx_CI_CountEdges_Dir, DAQmx_CI_CountEdges_DirTerm, DAQmx_CI_CountEdges_CountDir_TermCfg
public DAQmx_CI_CountEdges_CountDir_LogicLvlBehavior, DAQmx_CI_CountEdges_CountDir_ThreshVoltage, DAQmx_CI_CountEdges_CountDir_Hyst, DAQmx_CI_CountEdges_CountDir_DigFltr_Enable, DAQmx_CI_CountEdges_CountDir_DigFltr_MinPulseWidth, DAQmx_CI_CountEdges_CountDir_DigFltr_TimebaseSrc
public DAQmx_CI_CountEdges_CountDir_DigFltr_TimebaseRate, DAQmx_CI_CountEdges_CountDir_DigSync_Enable, DAQmx_CI_CountEdges_InitialCnt, DAQmx_CI_CountEdges_ActiveEdge, DAQmx_CI_CountEdges_CountReset_Enable, DAQmx_CI_CountEdges_CountReset_ResetCount
public DAQmx_CI_CountEdges_CountReset_Term, DAQmx_CI_CountEdges_CountReset_TermCfg, DAQmx_CI_CountEdges_CountReset_LogicLvlBehavior, DAQmx_CI_CountEdges_CountReset_ThreshVoltage, DAQmx_CI_CountEdges_CountReset_Hyst, DAQmx_CI_CountEdges_CountReset_DigFltr_Enable
public DAQmx_CI_CountEdges_CountReset_DigFltr_MinPulseWidth, DAQmx_CI_CountEdges_CountReset_DigFltr_TimebaseSrc, DAQmx_CI_CountEdges_CountReset_DigFltr_TimebaseRate, DAQmx_CI_CountEdges_CountReset_DigSync_Enable, DAQmx_CI_CountEdges_CountReset_ActiveEdge, DAQmx_CI_CountEdges_Gate_Enable
public DAQmx_CI_CountEdges_Gate_Term, DAQmx_CI_CountEdges_Gate_TermCfg, DAQmx_CI_CountEdges_Gate_LogicLvlBehavior, DAQmx_CI_CountEdges_Gate_ThreshVoltage, DAQmx_CI_CountEdges_Gate_Hyst, DAQmx_CI_CountEdges_Gate_DigFltrEnable
public DAQmx_CI_CountEdges_Gate_DigFltrMinPulseWidth, DAQmx_CI_CountEdges_Gate_DigFltrTimebaseSrc, DAQmx_CI_CountEdges_Gate_DigFltrTimebaseRate, DAQmx_CI_CountEdges_GateWhen, DAQmx_CI_DutyCycle_Term, DAQmx_CI_DutyCycle_TermCfg
public DAQmx_CI_DutyCycle_LogicLvlBehavior, DAQmx_CI_DutyCycle_DigFltr_Enable, DAQmx_CI_DutyCycle_DigFltr_MinPulseWidth, DAQmx_CI_DutyCycle_DigFltr_TimebaseSrc, DAQmx_CI_DutyCycle_DigFltr_TimebaseRate, DAQmx_CI_DutyCycle_StartingEdge
public DAQmx_CI_AngEncoder_Units, DAQmx_CI_AngEncoder_PulsesPerRev, DAQmx_CI_AngEncoder_InitialAngle, DAQmx_CI_LinEncoder_Units, DAQmx_CI_LinEncoder_DistPerPulse, DAQmx_CI_LinEncoder_InitialPos
public DAQmx_CI_Encoder_DecodingType, DAQmx_CI_Encoder_AInputTerm, DAQmx_CI_Encoder_AInputTermCfg, DAQmx_CI_Encoder_AInputLogicLvlBehavior, DAQmx_CI_Encoder_AInput_DigFltr_Enable, DAQmx_CI_Encoder_AInput_DigFltr_MinPulseWidth
public DAQmx_CI_Encoder_AInput_DigFltr_TimebaseSrc, DAQmx_CI_Encoder_AInput_DigFltr_TimebaseRate, DAQmx_CI_Encoder_AInput_DigSync_Enable, DAQmx_CI_Encoder_BInputTerm, DAQmx_CI_Encoder_BInputTermCfg, DAQmx_CI_Encoder_BInputLogicLvlBehavior
public DAQmx_CI_Encoder_BInput_DigFltr_Enable, DAQmx_CI_Encoder_BInput_DigFltr_MinPulseWidth, DAQmx_CI_Encoder_BInput_DigFltr_TimebaseSrc, DAQmx_CI_Encoder_BInput_DigFltr_TimebaseRate, DAQmx_CI_Encoder_BInput_DigSync_Enable, DAQmx_CI_Encoder_ZInputTerm
public DAQmx_CI_Encoder_ZInputTermCfg, DAQmx_CI_Encoder_ZInputLogicLvlBehavior, DAQmx_CI_Encoder_ZInput_DigFltr_Enable, DAQmx_CI_Encoder_ZInput_DigFltr_MinPulseWidth, DAQmx_CI_Encoder_ZInput_DigFltr_TimebaseSrc, DAQmx_CI_Encoder_ZInput_DigFltr_TimebaseRate
public DAQmx_CI_Encoder_ZInput_DigSync_Enable, DAQmx_CI_Encoder_ZIndexEnable, DAQmx_CI_Encoder_ZIndexVal, DAQmx_CI_Encoder_ZIndexPhase, DAQmx_CI_PulseWidth_Units, DAQmx_CI_PulseWidth_Term
public DAQmx_CI_PulseWidth_TermCfg, DAQmx_CI_PulseWidth_LogicLvlBehavior, DAQmx_CI_PulseWidth_DigFltr_Enable, DAQmx_CI_PulseWidth_DigFltr_MinPulseWidth, DAQmx_CI_PulseWidth_DigFltr_TimebaseSrc, DAQmx_CI_PulseWidth_DigFltr_TimebaseRate
public DAQmx_CI_PulseWidth_DigSync_Enable, DAQmx_CI_PulseWidth_StartingEdge, DAQmx_CI_Timestamp_Units, DAQmx_CI_Timestamp_InitialSeconds, DAQmx_CI_GPS_SyncMethod, DAQmx_CI_GPS_SyncSrc
public DAQmx_CI_Velocity_AngEncoder_Units, DAQmx_CI_Velocity_AngEncoder_PulsesPerRev, DAQmx_CI_Velocity_LinEncoder_Units, DAQmx_CI_Velocity_LinEncoder_DistPerPulse, DAQmx_CI_Velocity_Encoder_DecodingType, DAQmx_CI_Velocity_Encoder_AInputTerm
public DAQmx_CI_Velocity_Encoder_AInputTermCfg, DAQmx_CI_Velocity_Encoder_AInputLogicLvlBehavior, DAQmx_CI_Velocity_Encoder_AInputDigFltr_Enable, DAQmx_CI_Velocity_Encoder_AInputDigFltr_MinPulseWidth, DAQmx_CI_Velocity_Encoder_AInputDigFltr_TimebaseSrc, DAQmx_CI_Velocity_Encoder_AInputDigFltr_TimebaseRate
public DAQmx_CI_Velocity_Encoder_BInputTerm, DAQmx_CI_Velocity_Encoder_BInputTermCfg, DAQmx_CI_Velocity_Encoder_BInputLogicLvlBehavior, DAQmx_CI_Velocity_Encoder_BInputDigFltr_Enable, DAQmx_CI_Velocity_Encoder_BInputDigFltr_MinPulseWidth, DAQmx_CI_Velocity_Encoder_BInputDigFltr_TimebaseSrc
public DAQmx_CI_Velocity_Encoder_BInputDigFltr_TimebaseRate, DAQmx_CI_Velocity_MeasTime, DAQmx_CI_Velocity_Div, DAQmx_CI_TwoEdgeSep_Units, DAQmx_CI_TwoEdgeSep_FirstTerm, DAQmx_CI_TwoEdgeSep_FirstTermCfg
public DAQmx_CI_TwoEdgeSep_FirstLogicLvlBehavior, DAQmx_CI_TwoEdgeSep_First_DigFltr_Enable, DAQmx_CI_TwoEdgeSep_First_DigFltr_MinPulseWidth, DAQmx_CI_TwoEdgeSep_First_DigFltr_TimebaseSrc, DAQmx_CI_TwoEdgeSep_First_DigFltr_TimebaseRate, DAQmx_CI_TwoEdgeSep_First_DigSync_Enable
public DAQmx_CI_TwoEdgeSep_FirstEdge, DAQmx_CI_TwoEdgeSep_SecondTerm, DAQmx_CI_TwoEdgeSep_SecondTermCfg, DAQmx_CI_TwoEdgeSep_SecondLogicLvlBehavior, DAQmx_CI_TwoEdgeSep_Second_DigFltr_Enable, DAQmx_CI_TwoEdgeSep_Second_DigFltr_MinPulseWidth
public DAQmx_CI_TwoEdgeSep_Second_DigFltr_TimebaseSrc, DAQmx_CI_TwoEdgeSep_Second_DigFltr_TimebaseRate, DAQmx_CI_TwoEdgeSep_Second_DigSync_Enable, DAQmx_CI_TwoEdgeSep_SecondEdge, DAQmx_CI_SemiPeriod_Units, DAQmx_CI_SemiPeriod_Term
public DAQmx_CI_SemiPeriod_TermCfg, DAQmx_CI_SemiPeriod_LogicLvlBehavior, DAQmx_CI_SemiPeriod_DigFltr_Enable, DAQmx_CI_SemiPeriod_DigFltr_MinPulseWidth, DAQmx_CI_SemiPeriod_DigFltr_TimebaseSrc, DAQmx_CI_SemiPeriod_DigFltr_TimebaseRate
public DAQmx_CI_SemiPeriod_DigSync_Enable, DAQmx_CI_SemiPeriod_StartingEdge, DAQmx_CI_Pulse_Freq_Units, DAQmx_CI_Pulse_Freq_Term, DAQmx_CI_Pulse_Freq_TermCfg, DAQmx_CI_Pulse_Freq_LogicLvlBehavior
public DAQmx_CI_Pulse_Freq_DigFltr_Enable, DAQmx_CI_Pulse_Freq_DigFltr_MinPulseWidth, DAQmx_CI_Pulse_Freq_DigFltr_TimebaseSrc, DAQmx_CI_Pulse_Freq_DigFltr_TimebaseRate, DAQmx_CI_Pulse_Freq_DigSync_Enable, DAQmx_CI_Pulse_Freq_Start_Edge
public DAQmx_CI_Pulse_Time_Units, DAQmx_CI_Pulse_Time_Term, DAQmx_CI_Pulse_Time_TermCfg, DAQmx_CI_Pulse_Time_LogicLvlBehavior, DAQmx_CI_Pulse_Time_DigFltr_Enable, DAQmx_CI_Pulse_Time_DigFltr_MinPulseWidth
public DAQmx_CI_Pulse_Time_DigFltr_TimebaseSrc, DAQmx_CI_Pulse_Time_DigFltr_TimebaseRate, DAQmx_CI_Pulse_Time_DigSync_Enable, DAQmx_CI_Pulse_Time_StartEdge, DAQmx_CI_Pulse_Ticks_Term, DAQmx_CI_Pulse_Ticks_TermCfg
public DAQmx_CI_Pulse_Ticks_LogicLvlBehavior, DAQmx_CI_Pulse_Ticks_DigFltr_Enable, DAQmx_CI_Pulse_Ticks_DigFltr_MinPulseWidth, DAQmx_CI_Pulse_Ticks_DigFltr_TimebaseSrc, DAQmx_CI_Pulse_Ticks_DigFltr_TimebaseRate, DAQmx_CI_Pulse_Ticks_DigSync_Enable
public DAQmx_CI_Pulse_Ticks_StartEdge, DAQmx_CI_CtrTimebaseSrc, DAQmx_CI_CtrTimebaseRate, DAQmx_CI_CtrTimebaseActiveEdge, DAQmx_CI_CtrTimebase_DigFltr_Enable, DAQmx_CI_CtrTimebase_DigFltr_MinPulseWidth
public DAQmx_CI_CtrTimebase_DigFltr_TimebaseSrc, DAQmx_CI_CtrTimebase_DigFltr_TimebaseRate, DAQmx_CI_CtrTimebase_DigSync_Enable, DAQmx_CI_ThreshVoltage, DAQmx_CI_Filter_Enable, DAQmx_CI_Filter_Freq
public DAQmx_CI_Filter_Response, DAQmx_CI_Filter_Order, DAQmx_CI_FilterDelay, DAQmx_CI_FilterDelayUnits, DAQmx_CI_Count, DAQmx_CI_OutputState
public DAQmx_CI_TCReached, DAQmx_CI_CtrTimebaseMasterTimebaseDiv, DAQmx_CI_SampClkOverrunBehavior, DAQmx_CI_SampClkOverrunSentinelVal, DAQmx_CI_DataXferMech, DAQmx_CI_DataXferReqCond
public DAQmx_CI_UsbXferReqSize, DAQmx_CI_UsbXferReqCount, DAQmx_CI_MemMapEnable, DAQmx_CI_NumPossiblyInvalidSamps, DAQmx_CI_DupCountPrevent, DAQmx_CI_Prescaler
public DAQmx_CI_MaxMeasPeriod, DAQmx_CO_OutputType, DAQmx_CO_Pulse_IdleState, DAQmx_CO_Pulse_Term, DAQmx_CO_Pulse_Time_Units, DAQmx_CO_Pulse_HighTime
public DAQmx_CO_Pulse_LowTime, DAQmx_CO_Pulse_Time_InitialDelay, DAQmx_CO_Pulse_DutyCyc, DAQmx_CO_Pulse_Freq_Units, DAQmx_CO_Pulse_Freq, DAQmx_CO_Pulse_Freq_InitialDelay
public DAQmx_CO_Pulse_HighTicks, DAQmx_CO_Pulse_LowTicks, DAQmx_CO_Pulse_Ticks_InitialDelay, DAQmx_CO_CtrTimebaseSrc, DAQmx_CO_CtrTimebaseRate, DAQmx_CO_CtrTimebaseActiveEdge
public DAQmx_CO_CtrTimebase_DigFltr_Enable, DAQmx_CO_CtrTimebase_DigFltr_MinPulseWidth, DAQmx_CO_CtrTimebase_DigFltr_TimebaseSrc, DAQmx_CO_CtrTimebase_DigFltr_TimebaseRate, DAQmx_CO_CtrTimebase_DigSync_Enable, DAQmx_CO_Count
public DAQmx_CO_OutputState, DAQmx_CO_AutoIncrCnt, DAQmx_CO_CtrTimebaseMasterTimebaseDiv, DAQmx_CO_PulseDone, DAQmx_CO_EnableInitialDelayOnRetrigger, DAQmx_CO_ConstrainedGenMode
public DAQmx_CO_UseOnlyOnBrdMem, DAQmx_CO_DataXferMech, DAQmx_CO_DataXferReqCond, DAQmx_CO_UsbXferReqSize, DAQmx_CO_UsbXferReqCount, DAQmx_CO_MemMapEnable
public DAQmx_CO_Prescaler, DAQmx_CO_RdyForNewVal, DAQmx_Pwr_Voltage_Setpoint, DAQmx_Pwr_Voltage_DevScalingCoeff, DAQmx_Pwr_Current_Setpoint, DAQmx_Pwr_Current_DevScalingCoeff
public DAQmx_Pwr_OutputEnable, DAQmx_Pwr_OutputState, DAQmx_Pwr_IdleOutputBehavior, DAQmx_Pwr_RemoteSense, DAQmx_ChanType, DAQmx_PhysicalChanName
public DAQmx_ChanDescr, DAQmx_ChanIsGlobal, DAQmx_Chan_SyncUnlockBehavior, DAQmx_Dev_IsSimulated, DAQmx_Dev_ProductCategory, DAQmx_Dev_ProductType
public DAQmx_Dev_ProductNum, DAQmx_Dev_SerialNum, DAQmx_Dev_Accessory_ProductTypes, DAQmx_Dev_Accessory_ProductNums, DAQmx_Dev_Accessory_SerialNums, DAQmx_Carrier_SerialNum
public DAQmx_FieldDAQ_DevName, DAQmx_FieldDAQ_BankDevNames, DAQmx_Dev_IDPin_PinNames, DAQmx_Dev_IDPin_PinStatuses, DAQmx_Dev_IDPin_MemFamilyCodes, DAQmx_Dev_IDPin_MemSerialNums
public DAQmx_Dev_IDPin_MemSizes, DAQmx_Dev_Chassis_ModuleDevNames, DAQmx_Dev_AnlgTrigSupported, DAQmx_Dev_DigTrigSupported, DAQmx_Dev_TimeTrigSupported, DAQmx_Dev_AI_PhysicalChans
public DAQmx_Dev_AI_SupportedMeasTypes, DAQmx_Dev_AI_MaxSingleChanRate, DAQmx_Dev_AI_MaxMultiChanRate, DAQmx_Dev_AI_MinRate, DAQmx_Dev_AI_SimultaneousSamplingSupported, DAQmx_Dev_AI_NumSampTimingEngines
public DAQmx_Dev_AI_SampModes, DAQmx_Dev_AI_NumSyncPulseSrcs, DAQmx_Dev_AI_TrigUsage, DAQmx_Dev_AI_VoltageRngs, DAQmx_Dev_AI_VoltageIntExcitDiscreteVals, DAQmx_Dev_AI_VoltageIntExcitRangeVals
public DAQmx_Dev_AI_ChargeRngs, DAQmx_Dev_AI_CurrentRngs, DAQmx_Dev_AI_CurrentIntExcitDiscreteVals, DAQmx_Dev_AI_BridgeRngs, DAQmx_Dev_AI_ResistanceRngs, DAQmx_Dev_AI_FreqRngs
public DAQmx_Dev_AI_Gains, DAQmx_Dev_AI_Couplings, DAQmx_Dev_AI_LowpassCutoffFreqDiscreteVals, DAQmx_Dev_AI_LowpassCutoffFreqRangeVals, DAQmx_AI_DigFltr_Types, DAQmx_Dev_AI_DigFltr_LowpassCutoffFreqDiscreteVals
public DAQmx_Dev_AI_DigFltr_LowpassCutoffFreqRangeVals, DAQmx_Dev_AO_PhysicalChans, DAQmx_Dev_AO_SupportedOutputTypes, DAQmx_Dev_AO_MaxRate, DAQmx_Dev_AO_MinRate, DAQmx_Dev_AO_SampClkSupported
public DAQmx_Dev_AO_NumSampTimingEngines, DAQmx_Dev_AO_SampModes, DAQmx_Dev_AO_NumSyncPulseSrcs, DAQmx_Dev_AO_TrigUsage, DAQmx_Dev_AO_VoltageRngs, DAQmx_Dev_AO_CurrentRngs
public DAQmx_Dev_AO_Gains, DAQmx_Dev_DI_Lines, DAQmx_Dev_DI_Ports, DAQmx_Dev_DI_MaxRate, DAQmx_Dev_DI_NumSampTimingEngines, DAQmx_Dev_DI_TrigUsage
public DAQmx_Dev_DO_Lines, DAQmx_Dev_DO_Ports, DAQmx_Dev_DO_MaxRate, DAQmx_Dev_DO_NumSampTimingEngines, DAQmx_Dev_DO_TrigUsage, DAQmx_Dev_CI_PhysicalChans
public DAQmx_Dev_CI_SupportedMeasTypes, DAQmx_Dev_CI_TrigUsage, DAQmx_Dev_CI_SampClkSupported, DAQmx_Dev_CI_SampModes, DAQmx_Dev_CI_MaxSize, DAQmx_Dev_CI_MaxTimebase
public DAQmx_Dev_CO_PhysicalChans, DAQmx_Dev_CO_SupportedOutputTypes, DAQmx_Dev_CO_SampClkSupported, DAQmx_Dev_CO_SampModes, DAQmx_Dev_CO_TrigUsage, DAQmx_Dev_CO_MaxSize
public DAQmx_Dev_CO_MaxTimebase, DAQmx_Dev_TEDS_HWTEDSSupported, DAQmx_Dev_NumDMAChans, DAQmx_Dev_BusType, DAQmx_Dev_PCI_BusNum, DAQmx_Dev_PCI_DevNum
public DAQmx_Dev_PXI_ChassisNum, DAQmx_Dev_PXI_SlotNum, DAQmx_Dev_CompactDAQ_ChassisDevName, DAQmx_Dev_CompactDAQ_SlotNum, DAQmx_Dev_CompactRIO_ChassisDevName, DAQmx_Dev_CompactRIO_SlotNum
public DAQmx_Dev_TCPIP_Hostname, DAQmx_Dev_TCPIP_EthernetIP, DAQmx_Dev_TCPIP_WirelessIP, DAQmx_Dev_Terminals, DAQmx_Dev_NumTimeTrigs, DAQmx_Dev_NumTimestampEngines
public DAQmx_Exported_AIConvClk_OutputTerm, DAQmx_Exported_AIConvClk_Pulse_Polarity, DAQmx_Exported_10MHzRefClk_OutputTerm, DAQmx_Exported_20MHzTimebase_OutputTerm, DAQmx_Exported_SampClk_OutputBehavior, DAQmx_Exported_SampClk_OutputTerm
public DAQmx_Exported_SampClk_DelayOffset, DAQmx_Exported_SampClk_Pulse_Polarity, DAQmx_Exported_SampClkTimebase_OutputTerm, DAQmx_Exported_DividedSampClkTimebase_OutputTerm, DAQmx_Exported_AdvTrig_OutputTerm, DAQmx_Exported_AdvTrig_Pulse_Polarity
public DAQmx_Exported_AdvTrig_Pulse_WidthUnits, DAQmx_Exported_AdvTrig_Pulse_Width, DAQmx_Exported_PauseTrig_OutputTerm, DAQmx_Exported_PauseTrig_Lvl_ActiveLvl, DAQmx_Exported_RefTrig_OutputTerm, DAQmx_Exported_RefTrig_Pulse_Polarity
public DAQmx_Exported_StartTrig_OutputTerm, DAQmx_Exported_StartTrig_Pulse_Polarity, DAQmx_Exported_AdvCmpltEvent_OutputTerm, DAQmx_Exported_AdvCmpltEvent_Delay, DAQmx_Exported_AdvCmpltEvent_Pulse_Polarity, DAQmx_Exported_AdvCmpltEvent_Pulse_Width
public DAQmx_Exported_AIHoldCmpltEvent_OutputTerm, DAQmx_Exported_AIHoldCmpltEvent_PulsePolarity, DAQmx_Exported_ChangeDetectEvent_OutputTerm, DAQmx_Exported_ChangeDetectEvent_Pulse_Polarity, DAQmx_Exported_CtrOutEvent_OutputTerm, DAQmx_Exported_CtrOutEvent_OutputBehavior
public DAQmx_Exported_CtrOutEvent_Pulse_Polarity, DAQmx_Exported_CtrOutEvent_Toggle_IdleState, DAQmx_Exported_HshkEvent_OutputTerm, DAQmx_Exported_HshkEvent_OutputBehavior, DAQmx_Exported_HshkEvent_Delay, DAQmx_Exported_HshkEvent_Interlocked_AssertedLvl
public DAQmx_Exported_HshkEvent_Interlocked_AssertOnStart, DAQmx_Exported_HshkEvent_Interlocked_DeassertDelay, DAQmx_Exported_HshkEvent_Pulse_Polarity, DAQmx_Exported_HshkEvent_Pulse_Width, DAQmx_Exported_RdyForXferEvent_OutputTerm, DAQmx_Exported_RdyForXferEvent_Lvl_ActiveLvl
public DAQmx_Exported_RdyForXferEvent_DeassertCond, DAQmx_Exported_RdyForXferEvent_DeassertCondCustomThreshold, DAQmx_Exported_DataActiveEvent_OutputTerm, DAQmx_Exported_DataActiveEvent_Lvl_ActiveLvl, DAQmx_Exported_RdyForStartEvent_OutputTerm, DAQmx_Exported_RdyForStartEvent_Lvl_ActiveLvl
public DAQmx_Exported_SyncPulseEvent_OutputTerm, DAQmx_Exported_WatchdogExpiredEvent_OutputTerm, DAQmx_PersistedChan_Author, DAQmx_PersistedChan_AllowInteractiveEditing, DAQmx_PersistedChan_AllowInteractiveDeletion, DAQmx_PersistedScale_Author
public DAQmx_PersistedScale_AllowInteractiveEditing, DAQmx_PersistedScale_AllowInteractiveDeletion, DAQmx_PersistedTask_Author, DAQmx_PersistedTask_AllowInteractiveEditing, DAQmx_PersistedTask_AllowInteractiveDeletion, DAQmx_PhysicalChan_AI_SupportedMeasTypes
