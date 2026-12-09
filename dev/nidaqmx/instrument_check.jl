# Check MicroscopeControl.NIDAQmx against NI's real driver on an instrument computer. One line per step: the step's
# result, or ERROR and the error. By default it only reads; an output is written only when asked with `write=`. The
# script exits with status 1 if any step failed (or the arguments were wrong), 0 otherwise.
#
#   julia --project=<a MicroscopeControl checkout, or an environment that has it> dev/nidaqmx/instrument_check.jl \
#       [device=Dev1] [ai=Dev1/ai0[,Dev1/ai1...]] [di=Dev1/port0/line3] \
#       [ci=Dev1/ctr0 terminal=/Dev1/PFI8 [seconds=1]] [ao=Dev1/ao0 write=0.5]
#
# Steps, each run only when its arguments are given (the first two always):
#   library   which library name the wrappers call, and NI-DAQmx's version as the driver reports it
#   devices   every device NI-DAQmx knows, with its product type
#   device=   that device's analog input and output channels, counters, digital lines and voltage ranges, and its
#             product type once more through a variadic wrapper (`DAQmxGetDeviceAttribute`), which must agree
#   ai=       one analog voltage read of the first channel through the NIdaq driver (createtask, readvoltage,
#             deletetask), and one read of it with `samples_per_channel = -1` on an untimed task, which reads one
#             sample. Given two or more channels (comma-separated), also one finite acquisition of 10 samples per
#             channel at 1 kHz of all of them, read twice: grouped by channel, then, from the first sample again
#             (`DAQmx_Read_RelativeTo` = first sample, offset 0), grouped by scan. The two reads must give the same
#             10 x channels matrix, value for value, or the step fails; a refused second read fails it with NI's
#             error.
#   di=       one digital input line read twice: through the NIdaq driver (its level, 0 or 1) and as NI-DAQmx's raw
#             scalar word (port format: bit n for line n, so a high line 3 reads 8). The two together check that
#             digital reads are port format, as writes are. NI-DAQmx makes a line it reads an input, so a line that
#             was an output stops driving: give only a line nothing uses as an output.
#   ci= terminal=
#             three counter-input reads with counter `ci` on input `terminal`, through NIDAQmx's layer, each reading
#             back the terminal NI-DAQmx has set: edges counted for `seconds` (default 1), one pulse width, and one
#             period (low-frequency, one counter). The width and period reads wait up to 12 s for a signal.
#   ao= write=
#             WRITES `write` volts to analog output `ao` through the NIdaq driver, then reads nothing back. Only with
#             both arguments. Leave the output at a safe level yourself afterwards.
#
# No step writes a digital output. Reads no data files and writes none.

using MicroscopeControl
const N = MicroscopeControl.NIDAQmx

function parse_args(args)
    opts = Dict{String,String}()
    for a in args
        k, v = occursin('=', a) ? split(a, '='; limit = 2) : (a, "")
        opts[k] = v
    end
    known = ("device", "ai", "di", "ci", "terminal", "seconds", "ao", "write")
    for k in keys(opts)
        k in known || error("unknown argument $k; known: $(join(known, ", "))")
    end
    return opts
end

# Run one step and print one line: its result, or ERROR and the error, never a stack trace. Returns whether it passed.
function step(f, label)
    ok = true
    line = try
        string(f())
    catch e
        ok = false
        "ERROR " * replace(sprint(showerror, e), '\n' => " | ")
    end
    println(rpad(label, 28), " ", line)
    flush(stdout)
    return ok
end

# Every step, and whether all passed: `main` returns true only if no step failed.
function main(args)
    passed = true
    step!(f, label) = (passed &= step(f, label); passed)
    opts = try
        parse_args(args)
    catch e
        println("arguments: ERROR ", sprint(showerror, e))
        return false
    end
    println(rpad("julia", 28), " ", VERSION, ", ", Sys.KERNEL, ", MicroscopeControl ", pkgversion(MicroscopeControl))
    step!(() -> "$(N.libnidaq), $(N.library_version())", "library")
    step!("devices") do
        names = N.device_names()
        isempty(names) ? "none" : join(("$d ($(N.product_type(d)))" for d in names), ", ")
    end

    if haskey(opts, "device")
        d = opts["device"]
        step!(() -> join(N.ai_channels(d), ", "), "$d ai")
        step!(() -> join(N.ao_channels(d), ", "), "$d ao")
        step!(() -> join(N.ci_channels(d), ", "), "$d ci")
        step!(() -> join(N.co_channels(d), ", "), "$d co")
        step!(() -> join(N.do_lines(d), ", "), "$d do lines")
        step!(() -> join(N.di_lines(d), ", "), "$d di lines")
        step!(() -> string(N.ai_voltage_ranges(d)), "$d ai ranges (V)")
        step!(() -> string(N.ao_voltage_ranges(d)), "$d ao ranges (V)")
        step!("$d product type, variadic") do
            buf = zeros(UInt8, 256)
            N.check_error(N.DAQmxGetDeviceAttribute(d, Int32(N.DAQmx_Dev_ProductType), buf, UInt32(length(buf))))
            variadic = N._buffer_string(buf)
            fixed = N.product_type(d)
            variadic == fixed || error("the variadic getter answered \"$variadic\", DAQmxGetDevProductType \"$fixed\"")
            "$variadic, as DAQmxGetDevProductType"
        end
    end

    daq = NIdaq()
    if haskey(opts, "ai")
        channels = String.(strip.(split(opts["ai"], ",")))
        first_ai = channels[1]
        step!("ai $first_ai") do
            t = createtask(daq, "AI", first_ai)
            try
                "$(readvoltage(daq, t)) V ($(typeof(t)))"
            finally
                deletetask(daq, t)
            end
        end
        step!("ai $first_ai, -1 untimed") do
            t = N.AITask(first_ai)
            try
                v = N.read(t)
                length(v) == 1 || error("read $(length(v)) samples; an untimed task reads one")
                "$(v[1]) V, one sample"
            finally
                N.clear!(t)
            end
        end
        if length(channels) >= 2
            step!("ai $(join(channels, ",")) finite") do
                t = N.AITask()
                try
                    foreach(ch -> N.add_ai_voltage!(t, ch), channels)
                    N.configure_timing!(t; rate = 1000, sample_mode = N.FiniteSamples, samples_per_channel = 10)
                    N.start!(t)
                    # One acquisition, the same samples read in both layouts: a layout that swapped or mixed channels
                    # gives a different matrix.
                    by_channel = N.read(t; samples_per_channel = 10, timeout = 5.0, fill_mode = N.GroupByChannel)
                    N.check_error(N.DAQmxSetReadRelativeTo(t, N.DAQmx_Val_FirstSample))
                    N.check_error(N.DAQmxSetReadOffset(t, 0))
                    by_scan = N.read(t; samples_per_channel = 10, timeout = 5.0, fill_mode = N.GroupByScanNumber)
                    N.stop!(t)
                    size(by_channel) == size(by_scan) == (10, length(channels)) ||
                        error("shapes $(size(by_channel)) by channel, $(size(by_scan)) by scan; expected (10, $(length(channels)))")
                    by_channel == by_scan ||
                        error("the same samples differ between layouts: by channel $by_channel, by scan $by_scan")
                    means = [round(sum(by_scan[:, c]) / 10; sigdigits = 4) for c in 1:length(channels)]
                    "10 x $(length(channels)), the same samples in both fill modes; mean per channel (V) $means"
                finally
                    N.clear!(t)
                end
            end
        end
    end

    if haskey(opts, "di")
        step!("di $(opts["di"]) level") do
            t = createtask(daq, "DI", opts["di"])
            try
                "$(readvoltage(daq, t)) ($(typeof(t)))"
            finally
                deletetask(daq, t)
            end
        end
        step!("di $(opts["di"]) raw") do
            t = N.DITask(opts["di"])
            try
                "$(Int(N.read_scalar(t))) (NI-DAQmx's scalar word)"
            finally
                N.clear!(t)
            end
        end
    end

    if haskey(opts, "ci")
        haskey(opts, "terminal") || (println("ci: ERROR ci= needs terminal=, the input to count"); return false)
        ctr, term = opts["ci"], opts["terminal"]
        seconds = parse(Float64, get(opts, "seconds", "1"))
        step!("ci count edges") do
            t = N.CITask()
            try
                N.add_ci_count_edges!(t, ctr; terminal = term)
                set = N._get_string((buf, n) -> N.DAQmxGetCICountEdgesTerm(t, ctr, buf, n))
                N.start!(t)
                sleep(seconds)
                count = N.read_scalar(t)
                N.stop!(t)
                "$count edges in $seconds s on $set"
            finally
                N.clear!(t)
            end
        end
        step!("ci pulse width") do
            t = N.CITask()
            try
                N.add_ci_pulse_width!(t, ctr; terminal = term, max_val = 10.0)
                set = N._get_string((buf, n) -> N.DAQmxGetCIPulseWidthTerm(t, ctr, buf, n))
                N.start!(t)
                w = N.read(t, Float64; samples_per_channel = 1, timeout = 12.0)
                N.stop!(t)
                isempty(w) ? "no sample read, on $set" : "$(w[1]) s on $set"
            finally
                N.clear!(t)
            end
        end
        step!("ci period") do
            t = N.CITask()
            try
                N.add_ci_period!(t, ctr; terminal = term, meas_method = :LowFreq1Ctr, max_val = 10.0)
                set = N._get_string((buf, n) -> N.DAQmxGetCIPeriodTerm(t, ctr, buf, n))
                N.start!(t)
                p = N.read(t, Float64; samples_per_channel = 1, timeout = 12.0)
                N.stop!(t)
                isempty(p) ? "no sample read, on $set" : "$(p[1]) s on $set"
            finally
                N.clear!(t)
            end
        end
    end

    if haskey(opts, "ao") || haskey(opts, "write")
        (haskey(opts, "ao") && haskey(opts, "write")) ||
            (println("ao: ERROR an output is written only with both ao= and write="); return false)
        v = parse(Float64, opts["write"])
        step!("ao $(opts["ao"]) write") do
            t = createtask(daq, "AO", opts["ao"])
            try
                setvoltage(daq, t, v)
                "wrote $v V ($(typeof(t)))"
            finally
                deletetask(daq, t)
            end
        end
    end
    return passed
end

abspath(PROGRAM_FILE) == @__FILE__() && exit(main(ARGS) ? 0 : 1)
