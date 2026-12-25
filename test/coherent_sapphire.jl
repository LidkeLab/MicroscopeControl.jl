# CoherentSapphire against a fake serial port that models the laser. No hardware, no port.

module FakeSapphire

# A bidirectional `IO` standing in for the laser's serial port. `write` parses each CR/LF terminated command and
# queues the laser's answer; `bytesavailable`/`read` hand out the answers whose delivery time has come.
#
# `mode` picks the behavior:
#   :ok       answers every command; a set is acknowledged with an empty line
#   :quiet    answers queries only, nothing for a set
#   :silent   answers nothing
#   :refuse   as :ok, but `L=1` is answered with an error line and emission stays off
#   :junk     answers every command with an error line, takes nothing
#   :partial  answers queries with the value but no line end
#   :refusep  as :ok, but `P=` is answered with an error line and the setpoint stays
#   :stuck    as :ok, but `L=0` is ignored and emission stays on
#   :blank    as :ok, but each query's value comes after a blank line, 0.15 s later
mutable struct Port <: IO
    mode::Symbol
    L::Int
    SP::Float64
    sta::Int
    lag::Int            # `?L` keeps reporting the old emission state for this many reads after a change
    delay::Float64      # seconds before a query's answer is delivered
    pending::Vector{Tuple{Float64, Vector{UInt8}}}
    inbuf::Vector{UInt8}
    log::Vector{String}
    closed::Bool
    close_throws::Bool
    lagcount::Int
end
Port(mode::Symbol = :ok; L = 0, SP = 30.0, sta = 3, lag = 0, delay = 0.0) =
    Port(mode, L, SP, sta, lag, delay, Tuple{Float64, Vector{UInt8}}[], UInt8[], String[], false, false, 0)

emit!(p::Port, s::AbstractString, wait::Real = 0.0) = push!(p.pending, (time() + wait, collect(codeunits(s))))

function answer!(p::Port, cmd::AbstractString)
    push!(p.log, cmd)
    p.mode === :silent && return
    isquery = startswith(cmd, "?")
    if p.mode === :junk
        return emit!(p, "ERROR: bad command\r\n")
    end
    value = if cmd == "?STA"
        string(p.sta)
    elseif cmd == "?L"
        if p.lagcount > 0
            p.lagcount -= 1
            string(1 - p.L)
        else
            string(p.L)
        end
    elseif cmd == "?SP"
        string(p.SP)
    elseif cmd == "?P"
        p.L == 1 ? string(p.SP) : "0.0"
    else
        nothing
    end
    if isquery
        value === nothing && return emit!(p, "ERROR: unknown query\r\n")
        p.mode === :partial && return emit!(p, value)
        p.mode === :blank && return emit!(p, "\r\n" * value * "\r\n", 0.15)
        return emit!(p, value * "\r\n", p.delay)
    end
    if cmd == "L=1"
        if p.mode === :refuse
            return emit!(p, "ERROR: key switch is off\r\n")
        end
        p.L = 1
        p.lagcount = p.lag
    elseif cmd == "L=0"
        p.mode === :stuck || (p.L = 0)
        p.lagcount = p.lag
    elseif startswith(cmd, "P=")
        p.mode === :refusep && return emit!(p, "ERROR: setpoint out of range\r\n")
        p.SP = round(parse(Float64, cmd[3:end]), digits = 1)
    end
    p.mode === :quiet && return
    return emit!(p, "\r\n")
end

function Base.unsafe_write(p::Port, ptr::Ptr{UInt8}, n::UInt)
    p.closed && error("port closed")
    append!(p.inbuf, unsafe_wrap(Array, ptr, Int(n)))
    while (i = findfirst(==(UInt8('\n')), p.inbuf)) !== nothing
        line = String(p.inbuf[1:i])
        deleteat!(p.inbuf, 1:i)
        answer!(p, strip(line))
    end
    return Int(n)
end
Base.write(p::Port, b::UInt8) = (Base.unsafe_write(p, pointer([b]), UInt(1)); 1)

function ready(p::Port)
    now = time()
    return sum((length(b) for (t, b) in p.pending if t <= now); init = 0)
end
Base.bytesavailable(p::Port) = ready(p)
function Base.read(p::Port, n::Integer)
    now = time()
    out = UInt8[]
    while !isempty(p.pending) && p.pending[1][1] <= now && length(out) < n
        t, b = p.pending[1]
        take = min(n - length(out), length(b))
        append!(out, b[1:take])
        if take == length(b)
            popfirst!(p.pending)
        else
            p.pending[1] = (t, b[take+1:end])
        end
    end
    return out
end
Base.close(p::Port) = (p.closed = true; p.close_throws && error("close failed"); nothing)
Base.isopen(p::Port) = !p.closed

end # module FakeSapphire

@testset "CoherentSapphire (fake serial port)" begin
    CS = MicroscopeControl.HardwareImplementations.CoherentSapphireControl
    Port = FakeSapphire.Port
    quiet(f) = Base.CoreLogging.with_logger(f, Base.CoreLogging.NullLogger())
    # A laser whose port is the fake; short timeouts so the silent cases are quick.
    function laser(port; timeout = 0.3, open = true, kw...)
        l = CoherentSapphire("FAKE"; timeout = timeout, kw...)
        open && (l.io = port)
        return l
    end
    wire(p) = filter(c -> !startswith(c, "?") && c != ">=0" && c != "E=0", p.log)

    @testset "names stay qualified" begin
        @test :CoherentSapphire in names(MicroscopeControl)
        for n in (:query, :status, :getpower)
            @test !(n in names(MicroscopeControl))
            @test !(n in names(CS))
        end
        # `max_power` and `min_power` take any real number
        l = CoherentSapphire("FAKE"; max_power = 100, min_power = 5)
        @test l.max_power === 100.0
        @test l.min_power === 5.0
        @test l.properties.max_power === 100.0
        @test l.properties.min_power === 5.0
        l = CoherentSapphire("FAKE")
        @test l.max_power === nothing && l.min_power === nothing
        a = export_state(l)[1]
        @test isnan(a["min_power"]) && isnan(a["max_power"])
        # the panel needs a finite range, which is display only
        @test l.properties.min_power == 10.0 && l.properties.max_power == 110.0
    end

    @testset "initialize reads the laser's state and leaves emission alone" begin
        p = Port(:ok; L = 1, SP = 42.5, sta = 5)
        l = laser(p)
        quiet(() -> initialize(l))
        @test l.connectionstatus
        @test l.properties.is_on == true
        @test l.properties.power == 42.5
        @test p.L == 1
        @test p.log == [">=0", "E=0", "?STA", "?L", "?SP"]
        @test CS.status(l) == 5
        @test export_state(l)[1]["power"] == 42.5
    end

    @testset "initialize on a silent port throws and can be retried" begin
        l = CoherentSapphire("FAKE"; timeout = 0.2)
        p = Port(:silent)
        l.io = p
        err = try quiet(() -> initialize(l)); nothing catch e e end
        @test err isa ErrorException
        @test occursin("?STA", err.msg)
        @test !l.connectionstatus
        @test l.io === p            # a port the caller supplied is left open
        @test !p.closed
        # a port `initialize` opened itself is closed, so the next call opens it again
        opened = Port[]
        orig_open = CS.open_port[]
        CS.open_port[] = (name, baud) -> (q = Port(length(opened) == 0 ? :silent : :ok; SP = 25.0); push!(opened, q); q)
        try
            l = CoherentSapphire("FAKE"; timeout = 0.2)
            @test_throws ErrorException quiet(() -> initialize(l))
            @test l.io === nothing && opened[1].closed && !l.connectionstatus
            quiet(() -> initialize(l))
            @test length(opened) == 2 && l.io === opened[2] && !opened[2].closed
            @test l.connectionstatus && l.properties.power == 25.0
        finally
            CS.open_port[] = orig_open
        end
    end

    @testset "initialize rejects an unrelated device" begin
        p = Port(:junk)
        l = laser(p)
        @test_throws ErrorException quiet(() -> initialize(l))
        @test !l.connectionstatus
        p = Port(:ok; sta = 3)
        l = laser(p)
        p.L = 7        # not 0 or 1
        err = try quiet(() -> initialize(l)); nothing catch e e end
        @test err isa ErrorException && occursin("?L", err.msg)
        @test !l.connectionstatus
    end

    @testset "an initialize that reads the laser on and then fails keeps that it is on" begin
        p = Port(:ok; L = 1)
        l = laser(p)
        t = @async begin
            while !("?L" in p.log)
                sleep(0.001)
            end
            p.mode = :silent
        end
        @test_throws r"\?SP" quiet(() -> initialize(l))
        wait(t)
        @test l.properties.is_on == true && !l.connectionstatus
    end

    @testset "query throws on silence and on an incomplete reply, naming the command" begin
        l = laser(Port(:silent))
        err = try CS.query(l, "?P"); nothing catch e e end
        @test err isa ErrorException
        @test occursin("?P", err.msg) && occursin("no reply", err.msg)
        l = laser(Port(:partial))
        err = try CS.query(l, "?P"); nothing catch e e end
        @test err isa ErrorException && occursin("incomplete", err.msg) && occursin("?P", err.msg)
        @test_throws ErrorException CS.getpower(l)      # an unterminated `0.0` is not 0.0 mW
        l = laser(Port(:junk))
        @test CS.query(l, "?P") == "ERROR: bad command"
        err = try CS.getpower(l); nothing catch e e end
        @test err isa ErrorException && occursin("not a number", err.msg)
        @test_throws ErrorException CS.status(l)
        l = CoherentSapphire("FAKE")
        @test_throws ErrorException CS.query(l, "?P")   # port not open
    end

    @testset "a reply is read whole: the value after a blank line" begin
        l = laser(Port(:blank; SP = 12.5); timeout = 1.0)
        @test CS.getpower(l) == 0.0
        l.io.L = 1
        @test CS.getpower(l) == 12.5
    end

    @testset "light_on and light_off read the state back" begin
        p = Port(:ok)
        l = laser(p)
        light_on(l)
        @test l.properties.is_on && p.L == 1
        @test wire(p) == ["L=1"]
        light_off(l)
        @test !l.properties.is_on && p.L == 0
        @test wire(p) == ["L=1", "L=0"]
        @test CS.getpower(l) == 0.0
        # a laser that sends no acknowledgement of a set is just as good
        p = Port(:quiet)
        l = laser(p)
        light_on(l)
        @test l.properties.is_on && p.L == 1
    end

    @testset "a set's late acknowledgement is not taken as the read-back's reply" begin
        # an acknowledgement still unread when the next command goes out; every command, a set's read-back included,
        # is one exchange that discards it first
        p = Port(:ok)
        l = laser(p)
        FakeSapphire.emit!(p, "OK\r\n")
        @test CS.query(l, "?L") == "0"
    end

    @testset "a set acknowledged with an empty line ends at the line, not at the deadline" begin
        # the laser's acknowledgement of a set is an empty line; the wait ends a short silence after it
        p = Port(:ok)
        l = laser(p)
        t = @elapsed CS._exchange(l, "L=0", 2.0)
        @test t < 1.0
        @test wire(p)[end] == "L=0"
    end

    @testset "a set keeps listening while the laser is still sending" begin
        # the echo of a set arrives at 0.21 s and an acknowledgement at 0.27 s, past the 0.25 s settle time; the
        # next command's reply comes 0.06 s after it is sent, so an acknowledgement left unread would be taken as it
        p = Port(:quiet; delay = 0.06)
        l = laser(p; timeout = 1.0)
        FakeSapphire.emit!(p, "E=0\r\n", 0.21)
        FakeSapphire.emit!(p, "OK\r\n", 0.27)
        CS._exchange(l, "E=0", CS.SETTLE)
        @test CS.status(l) == 3
        # a query's timeout is hard: a reply that never ends does not hold it past `timeout`
        p = Port(:silent)
        l = laser(p; timeout = 0.3)
        for k in 1:30
            FakeSapphire.emit!(p, "x", 0.05k)
        end
        t = @elapsed @test_throws ErrorException CS.query(l, "?P")
        @test t < 0.6
    end

    @testset "a refused L=1 throws and is_on stays off" begin
        p = Port(:refuse)
        l = laser(p)
        err = try light_on(l); nothing catch e e end
        @test err isa ErrorException
        @test occursin("L=1", err.msg)
        @test l.properties.is_on == false              # `?L` read 0
        @test p.L == 0
        @test wire(p) == ["L=1", "L=0"]
    end

    @testset "a light_on whose read-back fails switches off again, and claims off only if the laser says so" begin
        # the laser took L=1, and its answers do not end: nothing says that it is off
        p = Port(:partial)
        l = laser(p)
        err = try quiet(() -> light_on(l)); nothing catch e e end
        @test err isa ErrorException && occursin("incomplete", err.msg)
        @test wire(p) == ["L=1", "L=0"] && p.L == 0
        @test l.properties.is_on == true && export_state(l)[1]["is_on"] == true
        p.mode = :ok
        light_off(l)
        @test l.properties.is_on == false
        # only the first answer is lost: the switch-off after it is confirmed
        p = Port(:ok; delay = 0.4)                     # longer than the 0.3 s that `laser` waits
        l = laser(p)
        t = @async begin
            while !("?L" in p.log)
                sleep(0.001)
            end
            p.delay = 0.0
        end
        @test_throws ErrorException light_on(l)
        wait(t)
        @test p.L == 0 && l.properties.is_on == false
        # the first ?L still reads the state before L=1, and then the answers stop: that 0 is no switch-off
        p = Port(:ok; lag = 1)
        l = laser(p)
        t = @async begin
            while !("?L" in p.log)
                sleep(0.001)
            end
            p.mode = :silent
        end
        @test_throws ErrorException quiet(() -> light_on(l))
        wait(t)
        @test l.properties.is_on == true
        # a laser that answers nothing may be on
        l = laser(Port(:silent))
        @test_throws ErrorException quiet(() -> light_on(l))
        @test l.properties.is_on == true
        # nothing was sent: nothing changes
        l = CoherentSapphire("FAKE")
        @test_throws ErrorException light_on(l)
        @test l.properties.is_on == false
    end

    @testset "a laser that never stops sending does not keep lights_off from the next light" begin
        p = Port(:ok; L = 1)
        l = laser(p; timeout = 0.2)
        l.properties.is_on = true
        lamp = SimLight()
        light_on(lamp)
        for k in 1:100
            FakeSapphire.emit!(p, "x", 0.05k)          # 5 s of bytes, none of them a line end
        end
        t = @elapsed err = try lights_off(l, lamp); nothing catch e e end
        @test t < 2.0
        @test err isa MicroscopeControl.LightsOffError && length(err.failures) == 1 && !lamp.properties.is_on
        @test occursin("still sending", sprint(showerror, err)) && !("?L" in p.log)   # no answer is looked for in the stream
        @test p.L == 0 && l.properties.is_on == true   # it obeyed, and nothing it sent says so
    end

    @testset "a laser that does not switch off throws and is recorded as still on" begin
        p = Port(:stuck; L = 1)
        l = laser(p)
        err = try light_off(l); nothing catch e e end
        @test err isa ErrorException && occursin("L=0", err.msg) && occursin("?L", err.msg)
        @test l.properties.is_on == true
        @test export_state(l)[1]["is_on"] == true
    end

    @testset "state read-back waits out a laser that reports the old state for a few reads" begin
        p = Port(:ok; lag = 2)
        l = laser(p; timeout = 1.0)
        light_on(l)
        @test l.properties.is_on
        @test count(==("?L"), p.log) == 3
        light_off(l)
        @test !l.properties.is_on
    end

    @testset "setpower sends P= at the laser's resolution and records what ?SP reads" begin
        p = Port(:ok)
        l = laser(p)
        setpower(l, 57.143)
        @test wire(p) == ["P=57.1"]
        @test l.properties.power == 57.1
        l = laser(Port(:silent))
        @test_throws ErrorException setpower(l, 50.0)
        @test l.properties.power == 0.0
    end

    @testset "setpower with no bounds sends what the laser may accept" begin
        p = Port(:ok)
        l = laser(p)
        setpower(l, 5.0)
        setpower(l, 120.0)
        @test wire(p) == ["P=5.0", "P=120.0"]
        @test l.properties.power == 120.0
    end

    @testset "setpower with caller bounds throws before anything is sent" begin
        p = Port(:ok)
        l = laser(p; min_power = 10, max_power = 100)
        @test_throws ErrorException setpower(l, 5.0)
        @test_throws ErrorException setpower(l, 120.0)
        @test isempty(p.log)
        setpower(l, 50.0)
        @test wire(p) == ["P=50.0"]
        l = laser(Port(:ok); max_power = 100)          # one side only
        setpower(l, 1.0)
        @test_throws ErrorException setpower(l, 100.5)
    end

    @testset "a setpoint the laser refuses throws on read-back, and power holds what the laser read back" begin
        p = Port(:refusep; SP = 30.0)
        l = laser(p; timeout = 0.2)
        l.properties.power = 14.0
        err = try setpower(l, 150.0); nothing catch e e end
        @test err isa ErrorException && occursin("setpoint did not take", err.msg) && occursin("?SP", err.msg)
        @test wire(p) == ["P=150.0"]
        @test l.properties.power == 30.0
    end

    @testset "shutdown switches off, closes and clears state" begin
        p = Port(:ok; L = 1)
        l = laser(p)
        l.properties.is_on = true
        l.connectionstatus = true
        shutdown(l)
        @test wire(p) == ["L=0"]
        @test p.L == 0
        @test p.closed
        @test l.io === nothing
        @test !l.connectionstatus
        @test !l.properties.is_on
        shutdown(l)                       # a second call does nothing
        @test wire(p) == ["L=0"]
    end

    @testset "a failed switch-off in shutdown still closes the port, clears connectionstatus and throws" begin
        p = Port(:silent; L = 1)
        l = laser(p)
        l.properties.is_on = true
        l.connectionstatus = true
        @test_throws ErrorException shutdown(l)
        @test p.closed
        @test l.io === nothing
        @test !l.connectionstatus
        @test l.properties.is_on          # the switch-off was never confirmed
        @test_throws ErrorException light_off(l)    # port not open: nothing is claimed
        @test l.properties.is_on
    end

    @testset "two tasks do not take each other's replies" begin
        p = Port(:ok; sta = 3, SP = 20.0, delay = 0.12)
        p.L = 1
        l = laser(p; timeout = 1.0)
        sta_task = @async CS.status(l)
        sleep(0.03)
        pw_task = @async CS.getpower(l)
        @test fetch(sta_task) == 3
        @test fetch(pw_task) == 20.0
    end
end
