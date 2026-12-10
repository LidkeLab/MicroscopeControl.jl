# A beam-steering backend that records what it was told to write instead of moving
# hardware, so the voltage/angle/limit/scan logic in the BeamSteerer interface can be run
# with no Triggerscope and no NI card attached. Same seam idea as the fake SDK files for
# the TCube laser and the PI controllers.
#
# Must be included at top level, before the testsets: a struct cannot be defined inside a
# @testset block.

const BeamSteeringInterface = MicroscopeControl.HardwareInterfaces.BeamSteeringInterface

mutable struct RecordingBackend <: SteeringBackend
    writes::Vector{Tuple{Float64,Float64}}
    opened::Int
    closed::Int
end
RecordingBackend() = RecordingBackend(Tuple{Float64,Float64}[], 0, 0)

BeamSteeringInterface.backend_limits(::RecordingBackend) = ((-10.0, 10.0), (-10.0, 10.0))
BeamSteeringInterface.openbackend!(b::RecordingBackend) = (b.opened += 1; nothing)
BeamSteeringInterface.closebackend!(b::RecordingBackend) = (b.closed += 1; nothing)
BeamSteeringInterface.write_voltages!(b::RecordingBackend, vx::Float64, vy::Float64) =
    (push!(b.writes, (vx, vy)); nothing)

# A recorder that can be told to fail the way real hardware does: the Y write after the X
# write has gone out, or the park at shutdown. Releasing still counts as `closed`, which is
# what a real backend does when its park fails.
mutable struct FailingBackend <: SteeringBackend
    writes::Vector{Tuple{Symbol,Float64}}
    fail_y::Bool
    fail_park::Bool
    closed::Int
end
FailingBackend() = FailingBackend(Tuple{Symbol,Float64}[], false, false, 0)

BeamSteeringInterface.backend_limits(::FailingBackend) = ((-10.0, 10.0), (-10.0, 10.0))
BeamSteeringInterface.openbackend!(::FailingBackend) = nothing
function BeamSteeringInterface.write_voltages!(b::FailingBackend, vx::Float64, vy::Float64)
    push!(b.writes, (:x, vx))
    b.fail_y && error("fake Y write failure")
    push!(b.writes, (:y, vy))
    return nothing
end
function BeamSteeringInterface.closebackend!(b::FailingBackend)
    b.closed += 1
    b.fail_park && error("fake park failure")
    return nothing
end

# A recorder on a 0.25 V grid over ±10 V, standing in for a DAC: its limits snap inward.
struct QuantizedBackend <: SteeringBackend end
BeamSteeringInterface.backend_limits(::QuantizedBackend) = ((-10.0, 10.0), (-10.0, 10.0))
BeamSteeringInterface.snap_limits(::QuantizedBackend, lims::Tuple{Float64,Float64}) =
    (ceil(lims[1] / 0.25) * 0.25, floor(lims[2] / 0.25) * 0.25)
BeamSteeringInterface.openbackend!(::QuantizedBackend) = nothing
BeamSteeringInterface.closebackend!(::QuantizedBackend) = nothing
BeamSteeringInterface.write_voltages!(::QuantizedBackend, ::Float64, ::Float64) = nothing

# A backend with none of the three contract methods, used to check that the interface
# stubs throw rather than silently returning nothing (CLAUDE.md, "Interface Contract").
struct _BareBackend <: SteeringBackend end

# A recorder whose writes yield between the two axes, the way a serial or NI write that waits on its
# transport does, so two tasks calling `setvoltage` can interleave unless the device serializes them.
mutable struct SlowBackend <: SteeringBackend
    writes::Vector{Tuple{Symbol,Float64}}
end
SlowBackend() = SlowBackend(Tuple{Symbol,Float64}[])

BeamSteeringInterface.backend_limits(::SlowBackend) = ((-10.0, 10.0), (-10.0, 10.0))
BeamSteeringInterface.openbackend!(::SlowBackend) = nothing
BeamSteeringInterface.closebackend!(::SlowBackend) = nothing
function BeamSteeringInterface.write_voltages!(b::SlowBackend, vx::Float64, vy::Float64)
    push!(b.writes, (:x, vx))
    sleep(0.002)
    push!(b.writes, (:y, vy))
    return nothing
end

# A Triggerscope4 that never touches a serial port: its `SerialPort` is the never-opened one on a NULL port, and
# the two driver calls the Triggerscope backend makes (`triggerscope_setrange`, `triggerscope_setdac`) are answered
# by `FakeBoard`, which echoes a command with a leading "!" as the board does, or answers what a test tells it to.
# The replacement is global and permanent for the process, like the other fakes.
const BeamSteeringBackends = MicroscopeControl.HardwareImplementations.BeamSteeringBackends
const TriggerscopeDriver = MicroscopeControl.HardwareImplementations.Triggerscope

function fake_triggerscope()
    LSP = TriggerscopeDriver.LibSerialPort
    sp = LSP.SerialPort(Ptr{LSP.Lib.SPPort}(C_NULL), false, false)
    dacvalues = zeros(Int, 16)
    dacranges = fill(PLUSMINUS10, 16)
    ttlvalues = zeros(Bool, 16)
    ttlreadings = zeros(Bool, 4)
    outputs = [TriggerscopeDriver.Output("DAC", Float64, 16, dacranges, dacvalues, true),
        TriggerscopeDriver.Output("TTL", Bool, 16, [false, true], ttlvalues, false)]
    inputs = [TriggerscopeDriver.Input("TTL", Bool, 4, [false, true], ttlreadings, false)]
    return TriggerscopeDriver.Triggerscope4("FakeScope", "FAKE", 115200, 1.0, 0.0, sp, 16, 16, dacvalues,
        dacranges, 16, ttlvalues, fill((false, true), 16), 4, ttlreadings, fill((false, true), 4),
        TriggerscopeDriver.RISING, outputs, inputs)
end

module FakeBoard
"Every command the backend sent, in order, as the driver would write it (without the newline)."
const commands = String[]
"A command starting with one of these is answered `?` instead of being echoed."
const refuse = String[]
"When set, the reply to every command, whatever it was."
const reply = Ref{Any}(nothing)
reset!() = (empty!(commands); empty!(refuse); reply[] = nothing; nothing)
function answer(command::String)
    push!(commands, command)
    reply[] === nothing || return reply[]
    return any(p -> startswith(command, p), refuse) ? "?" : "!" * command
end
end

function BeamSteeringBackends.triggerscope_setrange(scope::Triggerscope4, channel::Int, range::Range)
    scope.dacranges[channel] = range
    return FakeBoard.answer("RANGE$channel,$(Int(range))")
end
function BeamSteeringBackends.triggerscope_setdac(scope::Triggerscope4, channel::Int, volts::Float64)
    code = TriggerscopeDriver.volttooutput(scope, channel, volts)
    return FakeBoard.answer("DAC$channel,$code")
end
