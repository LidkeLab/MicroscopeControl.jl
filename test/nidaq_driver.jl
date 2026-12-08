# MicroscopeControl's NI card driver (`NIdaq`) at the C-call level: each operation's NI-DAQmx calls and arguments,
# through the production driver and MicroscopeControl.NIDAQmx, against the recording stand-in (`nidaqmx_fake.jl`).
# The return values and shapes a downstream instrument package relies on are pinned here too.
# Must run before `lightsource_modulation.jl`, which permanently replaces NIdaq's discovery and task seams.
module NIdaqDriverTests

using Test
using MicroscopeControl
const N = MicroscopeControl.NIDAQmx
const FK = Main.FakeNIDAQmx
const DAQ = MicroscopeControl.HardwareImplementations.NIDAQcard

task_calls(t) = [(c.name, c.args[2:end]) for c in FK.for_task(t.handle)]

@testset "NIdaq driver on NIDAQmx" begin
    daq = NIdaq()
    @test DAQ.NIDAQmx === N

    @testset "devices, channels and ranges" begin
        FK.reset!()
        @test showdevices(daq) == ["Dev1", "Dev2"]
        @test FK.names_called() == [:DAQmxGetSysDevNames, :DAQmxGetSysDevNames]   # size, then the string
        @test FK.calls[1].args == Any[C_NULL, UInt32(0)]
        @test length(FK.calls[2].args[1]) == ncodeunits("Dev1, Dev2") + 1 && FK.calls[2].args[2] == UInt32(11)
        for (kind, raw, list) in (("AI", :DAQmxGetDevAIPhysicalChans, "Dev1/ai0, Dev1/ai1"),
                                  ("AO", :DAQmxGetDevAOPhysicalChans, "Dev1/ao0, Dev1/ao1"),
                                  ("DI", :DAQmxGetDevDILines, "Dev1/port1/line0, Dev1/port1/line1"),
                                  ("DO", :DAQmxGetDevDOLines, "Dev1/port0/line0, Dev1/port0/line1"),
                                  ("CI", :DAQmxGetDevCIPhysicalChans, "Dev1/ctr0"),
                                  ("CO", :DAQmxGetDevCOPhysicalChans, "Dev1/ctr0"))
            FK.strings[(raw, "Dev1")] = list
            empty!(FK.calls)
            @test showchannels(daq, kind, "Dev1") == split(list, ", ")
            @test FK.names_called() == [raw, raw] && FK.calls[1].args[1] == "Dev1"
        end
        # A device with no channels of a kind: an empty list (NI answers the size of an empty string, 1).
        empty!(FK.calls)
        @test showchannels(daq, "AO", "Dev2") == String[]
        @test FK.names_called() == [:DAQmxGetDevAOPhysicalChans, :DAQmxGetDevAOPhysicalChans]
        # A device NI does not know: NI's error, not an empty list.
        FK.fail_once[:DAQmxGetDevAOPhysicalChans] = -200220
        err = try showchannels(daq, "AO", "Dev9"); nothing catch e; e end
        @test err isa N.DAQmxError && err.code == -200220
        # NI's range syntax, mixed with single names: each channel on its own.
        FK.strings[(:DAQmxGetDevAIPhysicalChans, "Dev1")] = "Dev1/ai0:3, Dev1/ai8"
        @test showchannels(daq, "AI", "Dev1") == ["Dev1/ai0", "Dev1/ai1", "Dev1/ai2", "Dev1/ai3", "Dev1/ai8"]
        FK.strings[(:DAQmxGetDevDOLines, "Dev1")] =
            "Dev1/port0/line0:7, Dev1/port1/line3:1, Dev1/port2/line08:Dev1/port2/line10"
        @test showchannels(daq, "DO", "Dev1") == vcat(["Dev1/port0/line$k" for k in 0:7],
                                                      ["Dev1/port1/line3", "Dev1/port1/line2", "Dev1/port1/line1"],
                                                      ["Dev1/port2/line08", "Dev1/port2/line09", "Dev1/port2/line10"])
        # Not a range: as given.
        @test N._expand_channels(["Dev1/x:y", "Dev1/ai0:Dev2/ai3"]) == ["Dev1/x:y", "Dev1/ai0:Dev2/ai3"]
        # A list that grows between NI's answer of its size and the read: asked again, never returned cut short.
        FK.strings[(:DAQmxGetDevAIPhysicalChans, "Dev3")] = "Dev3/ai0"
        FK.grows[(:DAQmxGetDevAIPhysicalChans, "Dev3")] = Any["Dev3/ai0, Dev3/ai1"]
        empty!(FK.calls)
        @test showchannels(daq, "AI", "Dev3") == ["Dev3/ai0", "Dev3/ai1"]
        @test length(FK.calls_to(:DAQmxGetDevAIPhysicalChans)) == 4
        # It grew again before the second read: an error, not part of a name.
        FK.strings[:DAQmxGetSysDevNames] = "Dev1"
        FK.grows[:DAQmxGetSysDevNames] = Any["Dev1, Dev2", "Dev1, Dev2, Dev3"]
        err = try showdevices(daq); nothing catch e; e end
        @test err isa N.DAQmxError && err.code == N.DAQmxWarningCAPIStringTruncatedToFitBuffer
        # A range list the same way.
        FK.ranges[(:DAQmxGetDevAOVoltageRngs, "Dev3")] = [-5.0, 5.0]
        FK.grows[(:DAQmxGetDevAOVoltageRngs, "Dev3")] = Any[[-5.0, 5.0, -10.0, 10.0]]
        @test N.ao_voltage_ranges("Dev3") == [-5.0 5.0; -10.0 10.0]
        FK.strings[:DAQmxGetSysDevNames] = "Dev1, Dev2"
    end

    @testset "analog output: ranged task, scalar write, delete" begin
        FK.reset!()
        t = createtask(daq, "AO", "Dev1/ao0"; min_val = 0, max_val = 5)
        @test t isa N.AOTask && t isa N.DAQTask
        h = t.handle
        @test task_calls(t) == [(:DAQmxCreateAOVoltageChan,
                                 Any["Dev1/ao0", "", 0.0, 5.0, Int32(N.DAQmx_Val_Volts), C_NULL])]
        r = setvoltage(daq, t, 1.5)
        @test r == 1 && length(r) == 1
        @test task_calls(t)[end] == (:DAQmxWriteAnalogScalarF64, Any[UInt32(1), 10.0, 1.5, C_NULL])
        r = setvoltage(daq, t, [0.0, 1.0, 2.0])
        @test r == 3 && length(r) == 1
        @test task_calls(t)[end][1] === :DAQmxWriteAnalogF64
        @test task_calls(t)[end][2][[1, 2, 5]] == Any[Int32(3), UInt32(1), [0.0, 1.0, 2.0]]
        deletetask(daq, t)
        @test FK.calls[end].name === :DAQmxClearTask && FK.calls[end].args == Any[h]
        @test t.handle == C_NULL && isempty(FK.live)
        # The modulator's write: an explicit timeout.
        t = createtask(daq, "AO", "Dev1/ao1"; min_val = 0.0, max_val = 5.0)
        DAQ.ao_write!(t, 2.5, 0.5)
        @test task_calls(t)[end] == (:DAQmxWriteAnalogScalarF64, Any[UInt32(1), 0.5, 2.5, C_NULL])
        deletetask(daq, t)
    end

    @testset "a range the card refuses" begin
        FK.reset!()
        FK.fail_once[:DAQmxCreateAOVoltageChan] = -200077
        err = try createtask(daq, "AO", "Dev1/ao0"; min_val = 0, max_val = 10); nothing catch e; e end
        @test err isa N.DAQmxError
        @test err.code == -200077 && err.code == N.DAQmxErrorInvalidAttributeValue
        @test err.message == "Fake NI-DAQmx: DAQmxCreateAOVoltageChan failed with status -200077."
        # The task it was to go in is cleared: nothing is left behind.
        @test FK.names_called()[end] === :DAQmxClearTask
        @test isempty(FK.live)
        # Without extended information, NI's short description of the code.
        FK.give_extended[] = false
        FK.fail_once[:DAQmxCreateAIVoltageChan] = -200077
        err = try createtask(daq, "AI", "Dev1/ai0"; min_val = 0, max_val = 10); nothing catch e; e end
        @test err isa N.DAQmxError && err.message == "Fake NI-DAQmx error -200077."
        @test isempty(FK.live)
        # A task NI will not clear either: handed back, still allocated, with the first error.
        FK.fail_once[:DAQmxCreateAOVoltageChan] = -200077
        FK.fail_once[:DAQmxClearTask] = -200088
        err = try createtask(daq, "AO", "Dev1/ao0"; min_val = 0, max_val = 10); nothing catch e; e end
        @test err isa MicroscopeControl.DAQInterface.UnreleasedTask
        @test err.task isa N.AOTask && err.task.handle != C_NULL
        @test err.cause isa N.DAQmxError && err.cause.code == -200077
        deletetask(daq, err.task)
        @test isempty(FK.live)
    end

    @testset "unranged tasks take the device's range, and clean up the same way" begin
        FK.reset!()
        FK.ranges[(:DAQmxGetDevAIVoltageRngs, "Dev1")] = [-1.0, 1.0, -10.0, 10.0]
        FK.ranges[(:DAQmxGetDevAOVoltageRngs, "Dev1")] = [-10.0, 10.0]
        ai = createtask(daq, "AI", "Dev1/ai0")
        @test ai isa N.AITask
        @test task_calls(ai)[1] == (:DAQmxCreateAIVoltageChan, Any["Dev1/ai0", "", Int32(N.DAQmx_Val_Diff), -10.0, 10.0,
                                                                   Int32(N.DAQmx_Val_Volts), C_NULL])
        ao = createtask(daq, "AO", "Dev1/ao0")
        @test task_calls(ao)[1][2][3:4] == Any[-10.0, 10.0]
        deletetask(daq, ai); deletetask(daq, ao)
        # DAQmx.jl's driver left the task allocated when an unranged channel was refused.
        FK.fail_once[:DAQmxCreateAOVoltageChan] = -200170
        @test_throws N.DAQmxError createtask(daq, "AO", "Dev1/ao7")
        @test isempty(FK.live)
        # A device that lists no ranges: NI's default range.
        t = createtask(daq, "AO", "Dev2/ao0")
        @test task_calls(t)[1][2][3:4] == Any[-10.0, 10.0]
        deletetask(daq, t)
    end

    @testset "analog input: scalar read" begin
        FK.reset!()
        t = createtask(daq, "AI", "Dev1/ai3"; min_val = -5, max_val = 5)
        FK.scalar[:ai] = 0.75
        v = readvoltage(daq, t)
        @test v === 0.75 && length(v) == 1
        @test first.(task_calls(t)) == [:DAQmxCreateAIVoltageChan, :DAQmxStartTask,
                                        :DAQmxReadAnalogScalarF64, :DAQmxStopTask]
        @test task_calls(t)[3][2][1] == 10.0 && task_calls(t)[3][2][3] === C_NULL
        deletetask(daq, t)
    end

    @testset "digital output: a line's level in port format" begin
        FK.reset!()
        t = createtask(daq, "DO", "Dev1/port0/line1")
        @test t isa N.DOTask
        @test task_calls(t)[1] == (:DAQmxCreateDOChan, Any["Dev1/port0/line1", "", Int32(N.DAQmx_Val_ChanPerLine)])
        r = setvoltage(daq, t, 1.0)
        @test r == 1 && length(r) == 1
        @test task_calls(t)[end] == (:DAQmxWriteDigitalScalarU32, Any[UInt32(1), 10.0, UInt32(2), C_NULL])
        setvoltage(daq, t, 0.0)
        @test task_calls(t)[end][2][3] === UInt32(0)
        # An array of levels: each in the line's bit, as UInt32 words (DAQmx.jl's driver wrote 0 and 1 as bytes, which
        # drove line 0, and a byte has no bit for line 8 and up).
        r = setvoltage(daq, t, [0.0, 1.0, 1.0])
        @test r == 3 && length(r) == 1
        @test task_calls(t)[end][1] === :DAQmxWriteDigitalU32 && task_calls(t)[end][2][5] == UInt32[0, 2, 2]
        @test_throws ErrorException setvoltage(daq, t, [0.0, 2.0])
        deletetask(daq, t)
        t = createtask(daq, "DO", "Dev1/port1/line12")
        setvoltage(daq, t, [1.0, 0.0])
        @test task_calls(t)[end][2][5] == UInt32[1 << 12, 0]
        deletetask(daq, t)
        # A port-wide task: one channel for all the port's lines (NI makes a channel per line otherwise), and the value
        # is the port word, scalar or array.
        p = createtask(daq, "DO", "Dev1/port0")
        @test task_calls(p)[1] == (:DAQmxCreateDOChan, Any["Dev1/port0", "", Int32(N.DAQmx_Val_ChanForAllLines)])
        setvoltage(daq, p, 9.0)
        @test task_calls(p)[end][2][3] === UInt32(9)
        setvoltage(daq, p, [9.0, 255.0])
        @test task_calls(p)[end][1] === :DAQmxWriteDigitalU32 && task_calls(p)[end][2][5] == UInt32[9, 255]
        @test addchannel!(daq, p, "DO", "Dev1/port2") === nothing
        @test task_calls(p)[end] == (:DAQmxCreateDOChan, Any["Dev1/port2", "", Int32(N.DAQmx_Val_ChanForAllLines)])
        # Two channels, a matrix: each column to its own channel's word.
        setvoltage(daq, p, [1.0 2.0; 3.0 4.0])
        @test task_calls(p)[end][2][[1, 4, 5]] ==
              Any[Int32(2), Int32(N.DAQmx_Val_GroupByChannel), vec(UInt32[1 2; 3 4])]   # each channel's samples together
        @test_throws ErrorException setvoltage(daq, p, 1.0)
        deletetask(daq, p)
        l = createtask(daq, "DO", "Dev1/port0/line1")
        addchannel!(daq, l, "DO", "Dev1/port0/line3")
        @test task_calls(l)[end][2][3] == Int32(N.DAQmx_Val_ChanPerLine)
        setvoltage(daq, l, [1.0 0.0; 0.0 1.0])
        @test task_calls(l)[end][2][5] == vec(UInt32[2 0; 0 8])
        @test_throws ArgumentError setvoltage(daq, l, [1.0 0.0 1.0])
        deletetask(daq, l)
        # A line with a name of its own: its physical line, from NI, decides the bit.
        n = N.DOTask("Dev1/port0/line5"; name = "shutter")
        @test N.channel_names(n) == ["shutter"] && N.physical_channel_names(n) == ["Dev1/port0/line5"]
        setvoltage(daq, n, 1.0)
        @test task_calls(n)[end][2][3] === UInt32(1 << 5)
        setvoltage(daq, n, [1.0, 0.0])
        @test task_calls(n)[end][2][5] == UInt32[1 << 5, 0]
        deletetask(daq, n)
        # Several lines grouped into ONE channel, as a range or a list: NI's data for that channel is port format, so
        # the value is the port word, scalar, array or matrix column alike.
        r = N.DOTask("Dev1/port0/line0:3"; line_grouping = N.ChannelForAllLines)
        @test N.physical_channel_names(r) == ["Dev1/port0/line0:3"]
        setvoltage(daq, r, 5.0)
        @test task_calls(r)[end][2][3] === UInt32(5)
        setvoltage(daq, r, [5.0, 10.0])
        @test task_calls(r)[end][2][5] == UInt32[5, 10]
        deletetask(daq, r)
        g = N.DOTask("Dev1/port0/line0,Dev1/port0/line3"; line_grouping = N.ChannelForAllLines)
        @test N.channel_names(g) == ["Dev1/port0/line0..."]   # NI's name for such a channel: no comma to split on
        setvoltage(daq, g, 9.0)
        @test task_calls(g)[end][2][3] === UInt32(9)
        setvoltage(daq, g, [1.0, 9.0])
        @test task_calls(g)[end][2][5] == UInt32[1, 9]          # the list's last line (line3) used to take the 1: 8
        setvoltage(daq, g, reshape([9.0, 0.0], 2, 1))
        @test task_calls(g)[end][2][5] == UInt32[9, 0]
        deletetask(daq, g)
        # NI's names are case-insensitive: `Line` gets a channel per line as `line` does, and each is a level.
        c = createtask(daq, "DO", "Dev1/Port0/Line0:1")
        @test task_calls(c)[1] == (:DAQmxCreateDOChan, Any["Dev1/Port0/Line0:1", "", Int32(N.DAQmx_Val_ChanPerLine)])
        @test N.channel_names(c) == ["Dev1/Port0/Line0", "Dev1/Port0/Line1"]
        setvoltage(daq, c, [1.0 0.0; 0.0 1.0])
        @test task_calls(c)[end][2][5] == vec(UInt32[1 0; 0 2])
        addchannel!(daq, c, "DO", "Dev1/PORT0/LINE5")
        @test task_calls(c)[end] == (:DAQmxCreateDOChan, Any["Dev1/PORT0/LINE5", "", Int32(N.DAQmx_Val_ChanPerLine)])
        deletetask(daq, c)
        @test isempty(FK.live)
    end

    @testset "task channel names: NI's ranges expanded, one physical lookup per channel" begin
        FK.reset!()
        # Two lines with one name assigned: NI names them gate0 and gate1 and may list them as the range `gate0:1`.
        q = N.DOTask("Dev1/port0/line1:2"; name = "gate")
        @test N._get_string((buf, n) -> N.DAQmxGetTaskChannels(q, buf, n)) == "gate0:1"
        @test N.channel_names(q) == ["gate0", "gate1"]
        empty!(FK.calls)
        setvoltage(daq, q, [1.0 0.0; 1.0 1.0])
        looked_up = [c.args[2] for c in FK.calls if c.name === :DAQmxGetPhysicalChanName]
        @test unique(looked_up) == ["gate0", "gate1"]   # each channel on its own, never the range
        @test task_calls(q)[end][2][[1, 5]] == Any[Int32(2), vec(UInt32[2 0; 2 4])]
        deletetask(daq, q)
        # Lines with no name: each is named after its line and listed compressed; the range expands back.
        u = createtask(daq, "DO", "Dev1/port0/line4:6")
        @test N._get_string((buf, n) -> N.DAQmxGetTaskChannels(u, buf, n)) == "Dev1/port0/line4:6"
        @test N.channel_names(u) == ["Dev1/port0/line4", "Dev1/port0/line5", "Dev1/port0/line6"]
        @test N.physical_channel_names(u) == N.channel_names(u)
        deletetask(daq, u)
        # The end of a range may repeat its prefix in another case.
        @test N._expand_channels(["Gate0:gate1"]) == ["Gate0", "Gate1"]
        @test isempty(FK.live)
    end

    @testset "digital input: a line's level from the port word" begin
        FK.reset!()
        t = createtask(daq, "DI", "Dev1/port1/line3")
        @test task_calls(t)[1] == (:DAQmxCreateDIChan, Any["Dev1/port1/line3", "", Int32(N.DAQmx_Val_ChanPerLine)])
        FK.scalar[:di] = UInt32(8)            # line 3 high, in port format
        v = readvoltage(daq, t)
        @test v === 1.0 && length(v) == 1     # DAQmx.jl's driver returned 8.0
        FK.scalar[:di] = UInt32(0)
        @test readvoltage(daq, t) === 0.0
        @test first.(task_calls(t))[2:4] == [:DAQmxStartTask, :DAQmxReadDigitalScalarU32, :DAQmxStopTask]
        deletetask(daq, t)
        # A port-wide task: one channel for all the port's lines, and the word as read.
        p = createtask(daq, "DI", "Dev1/port1")
        @test task_calls(p)[1] == (:DAQmxCreateDIChan, Any["Dev1/port1", "", Int32(N.DAQmx_Val_ChanForAllLines)])
        FK.scalar[:di] = UInt32(10)
        @test readvoltage(daq, p) === 10.0
        @test addchannel!(daq, p, "DI", "Dev1/port2") === nothing
        @test task_calls(p)[end] == (:DAQmxCreateDIChan, Any["Dev1/port2", "", Int32(N.DAQmx_Val_ChanForAllLines)])
        deletetask(daq, p)
        # A line with a name of its own: the level of its physical line.
        n = N.DITask("Dev1/port1/line2"; name = "sensor")
        FK.scalar[:di] = UInt32(4)
        @test readvoltage(daq, n) === 1.0
        deletetask(daq, n)
        @test DAQ.di_level(["Dev1/port0/line0"], 1) === 1.0
        @test DAQ.di_level(["Dev1/port0/line7"], 0x80) === 1.0
        @test DAQ.di_level(["Dev1/port0/line7"], 0x7f) === 0.0
        @test DAQ.di_level(["Dev1/port0/line0:3"], 4) === 4.0
        @test DAQ.di_level(["Dev1/Port0/Line3"], 8) === 1.0
        # Several lines grouped into one channel, as a list: the word as read, not the list's last line's bit.
        g = N.DITask("Dev1/port0/line0,Dev1/port0/line3"; line_grouping = N.ChannelForAllLines)
        FK.scalar[:di] = UInt32(1)
        @test readvoltage(daq, g) === 1.0
        FK.scalar[:di] = UInt32(9)
        @test readvoltage(daq, g) === 9.0
        deletetask(daq, g)
        # Capitalization does not change the grouping: a channel per line, and the level of each.
        c = createtask(daq, "DI", "Dev1/Port1/Line3")
        @test task_calls(c)[1] == (:DAQmxCreateDIChan, Any["Dev1/Port1/Line3", "", Int32(N.DAQmx_Val_ChanPerLine)])
        FK.scalar[:di] = UInt32(8)
        @test readvoltage(daq, c) === 1.0
        addchannel!(daq, c, "DI", "Dev1/Port1/Line4")
        @test task_calls(c)[end][2][3] == Int32(N.DAQmx_Val_ChanPerLine)
        deletetask(daq, c)
    end

    @testset "a failed read stops the task; a refused channel leaves no task" begin
        FK.reset!()
        for (kind, channel, read) in (("AI", "Dev1/ai0", :DAQmxReadAnalogScalarF64),
                                      ("DI", "Dev1/port1/line0", :DAQmxReadDigitalScalarU32))
            t = createtask(daq, kind, channel)
            FK.fail_once[read] = -200284
            err = try readvoltage(daq, t); nothing catch e; e end
            @test err isa N.DAQmxError && err.code == -200284
            @test first.(task_calls(t))[end-2:end] == [:DAQmxStartTask, read, :DAQmxStopTask]
            @test isempty(FK.started)
            # The stop refused too: the read's error, not the stop's.
            FK.fail_once[read] = -200284
            FK.fail_once[:DAQmxStopTask] = -200088
            err = try readvoltage(daq, t); nothing catch e; e end
            @test err isa N.DAQmxError && err.code == -200284
            deletetask(daq, t)
        end
        # Every createtask path: the channel refused, the task cleared; the clear refused too, the task handed back.
        FK.ranges[(:DAQmxGetDevAIVoltageRngs, "Dev1")] = [-10.0, 10.0]
        for (kind, channel, create, kw) in (("AI", "Dev1/ai0", :DAQmxCreateAIVoltageChan, (;)),
                                            ("AI", "Dev2/ai0", :DAQmxCreateAIVoltageChan, (;)),
                                            ("AI", "Dev1/ai0", :DAQmxCreateAIVoltageChan, (min_val = -1, max_val = 1)),
                                            ("AO", "Dev2/ao0", :DAQmxCreateAOVoltageChan, (;)),
                                            ("DI", "Dev1/port1/line0", :DAQmxCreateDIChan, (;)),
                                            ("DI", "Dev1/port1", :DAQmxCreateDIChan, (;)),
                                            ("DO", "Dev1/port0/line0", :DAQmxCreateDOChan, (;)),
                                            ("DO", "Dev1/port0", :DAQmxCreateDOChan, (;)))
            FK.fail_once[create] = -200170
            err = try createtask(daq, kind, channel; kw...); nothing catch e; e end
            @test err isa N.DAQmxError && err.code == -200170
            @test FK.names_called()[end] === :DAQmxClearTask && isempty(FK.live)
            FK.fail_once[create] = -200170
            FK.fail_once[:DAQmxClearTask] = -200088
            err = try createtask(daq, kind, channel; kw...); nothing catch e; e end
            @test err isa MicroscopeControl.DAQInterface.UnreleasedTask
            @test err.cause isa N.DAQmxError && err.cause.code == -200170 && err.task.handle in FK.live
            deletetask(daq, err.task)
            @test isempty(FK.live)
        end
        # The layer's convenience constructors: the clear refused too, the task and both errors in a TaskNotCleared.
        for (make, create) in ((() -> N.AITask("Dev1/ai0"), :DAQmxCreateAIVoltageChan),
                               (() -> N.AOTask("Dev1/ao0"), :DAQmxCreateAOVoltageChan),
                               (() -> N.DITask("Dev1/port1/line0"), :DAQmxCreateDIChan),
                               (() -> N.DOTask("Dev1/port0/line0"), :DAQmxCreateDOChan),
                               (() -> N.CITask("Dev1/ctr0"), :DAQmxCreateCICountEdgesChan),
                               (() -> N.COTask("Dev1/ctr1"), :DAQmxCreateCOPulseChanFreq))
            FK.fail_once[create] = -200170
            FK.fail_once[:DAQmxClearTask] = -200088
            err = try make(); nothing catch e; e end
            @test err isa N.TaskNotCleared
            @test err.cause isa N.DAQmxError && err.cause.code == -200170
            @test err.clear_error isa N.DAQmxError && err.clear_error.code == -200088
            @test err.task.handle in FK.live && occursin("still allocated", sprint(showerror, err))
            N.clear!(err.task)
        end
        @test isempty(FK.live)
    end

    @testset "what an instrument's start-up and scripts call" begin
        # Through DAQmx.jl before: device names and a device reset at start-up, the device and channel lists, and
        # stopping or clearing a task createtask made, through NIDAQcard's binding of the module.
        FK.reset!()
        FK.strings[(:DAQmxGetDevAIPhysicalChans, "Dev1")] = "Dev1/ai0"
        FK.strings[(:DAQmxGetDevAOPhysicalChans, "Dev1")] = "Dev1/ao0"
        FK.strings[(:DAQmxGetDevDILines, "Dev1")] = "Dev1/port1/line0"
        FK.strings[(:DAQmxGetDevDOLines, "Dev1")] = "Dev1/port0/line0"
        names = DAQ.NIDAQmx.device_names()
        @test names == ["Dev1", "Dev2"]
        for dev in (names[1], N.devices()[1])
            DAQ.NIDAQmx.reset!(dev)
            @test FK.calls[end].name === :DAQmxResetDevice && FK.calls[end].args == Any["Dev1"]
        end
        @test N.ai_channels("Dev1") == ["Dev1/ai0"] && N.ao_channels("Dev1") == ["Dev1/ao0"]
        @test N.di_lines("Dev1") == ["Dev1/port1/line0"] && N.do_lines(N.Device("Dev1")) == ["Dev1/port0/line0"]
        t = createtask(daq, "DO", "Dev1/port0/line0")
        h = t.handle
        DAQ.NIDAQmx.stop!(t)
        @test FK.calls[end].name === :DAQmxStopTask && FK.calls[end].args == Any[h]
        DAQ.NIDAQmx.clear!(t)
        @test FK.calls[end].name === :DAQmxClearTask && isempty(FK.live)
        # A DaqTrLight's daq is an NIdaq: the same discovery.
        @test showdevices(DaqTrLight().daq) == ["Dev1", "Dev2"]
    end

    @testset "addchannel! and task types" begin
        FK.reset!()
        t = createtask(daq, "AI", "Dev1/ai0"; min_val = -1, max_val = 1)
        @test addchannel!(daq, t, "AI", "Dev1/ai1") === nothing
        @test task_calls(t)[end][1] === :DAQmxCreateAIVoltageChan && task_calls(t)[end][2][1] == "Dev1/ai1"
        deletetask(daq, t)
        @test_throws ArgumentError createtask(daq, "DO", "Dev1/port0/line0"; min_val = 0, max_val = 1)
        @test_throws ArgumentError createtask(daq, "AO", "Dev1/ao0"; min_val = 0)
        @test isempty(FK.calls_to(:DAQmxCreateDOChan)) && isempty(FK.live)
        @test_throws ErrorException createtask(daq, "XX", "Dev1/ao0")
    end
end

end # module NIdaqDriverTests
