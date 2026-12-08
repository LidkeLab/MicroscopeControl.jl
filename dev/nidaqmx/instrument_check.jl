# Check MicroscopeControl.NIDAQmx against NI's real driver on an instrument computer. One line per step: the step's
# result, or ERROR and the error. By default it only reads; an output is written only when asked with `write=`.
#
#   julia --project=<a MicroscopeControl checkout, or an environment that has it> dev/nidaqmx/instrument_check.jl \
#       [device=Dev1] [ai=Dev1/ai0] [di=Dev1/port0/line3] [ci=Dev1/ctr0 terminal=/Dev1/PFI8 [seconds=1]] \
#       [ao=Dev1/ao0 write=0.5]
#
# Steps, each run only when its arguments are given (the first two always):
#   library   which library name the wrappers call, and NI-DAQmx's version as the driver reports it
#   devices   every device NI-DAQmx knows, with its product type
#   device=   that device's analog input and output channels, counters, digital lines and voltage ranges
#   ai=       one analog voltage read through the NIdaq driver (createtask, readvoltage, deletetask)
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

# Run one step and print one line: its result, or ERROR and the error, never a stack trace.
function step(f, label)
    line = try
        string(f())
    catch e
        "ERROR " * replace(sprint(showerror, e), '\n' => " | ")
    end
    println(rpad(label, 28), " ", line)
    flush(stdout)
end

function main(args)
    opts = try
        parse_args(args)
    catch e
        println("arguments: ERROR ", sprint(showerror, e))
        return nothing
    end
    println(rpad("julia", 28), " ", VERSION, ", ", Sys.KERNEL, ", MicroscopeControl ", pkgversion(MicroscopeControl))
    step(() -> "$(N.libnidaq), NI-DAQmx $(N.library_version())", "library")
    step("devices") do
        names = N.device_names()
        isempty(names) ? "none" : join(("$d ($(N.product_type(d)))" for d in names), ", ")
    end

    if haskey(opts, "device")
        d = opts["device"]
        step(() -> join(N.ai_channels(d), ", "), "$d ai")
        step(() -> join(N.ao_channels(d), ", "), "$d ao")
        step(() -> join(N.ci_channels(d), ", "), "$d ci")
        step(() -> join(N.co_channels(d), ", "), "$d co")
        step(() -> join(N.do_lines(d), ", "), "$d do lines")
        step(() -> join(N.di_lines(d), ", "), "$d di lines")
        step(() -> string(N.ai_voltage_ranges(d)), "$d ai ranges (V)")
        step(() -> string(N.ao_voltage_ranges(d)), "$d ao ranges (V)")
    end

    daq = NIdaq()
    if haskey(opts, "ai")
        step("ai $(opts["ai"])") do
            t = createtask(daq, "AI", opts["ai"])
            try
                "$(readvoltage(daq, t)) V ($(typeof(t)))"
            finally
                deletetask(daq, t)
            end
        end
    end

    if haskey(opts, "di")
        step("di $(opts["di"]) level") do
            t = createtask(daq, "DI", opts["di"])
            try
                "$(readvoltage(daq, t)) ($(typeof(t)))"
            finally
                deletetask(daq, t)
            end
        end
        step("di $(opts["di"]) raw") do
            t = N.DITask(opts["di"])
            try
                "$(Int(N.read_scalar(t))) (NI-DAQmx's scalar word)"
            finally
                N.clear!(t)
            end
        end
    end

    if haskey(opts, "ci")
        haskey(opts, "terminal") || (println("ci: ERROR ci= needs terminal=, the input to count"); return nothing)
        ctr, term = opts["ci"], opts["terminal"]
        seconds = parse(Float64, get(opts, "seconds", "1"))
        step("ci count edges") do
            t = N.CITask()
            try
                N.add_ci_count_edges!(t, ctr; terminal = term)
                set = N._get_string((buf, n) -> N.DAQmxGetCICountEdgesTerm(t.handle, ctr, buf, n))
                N.start!(t)
                sleep(seconds)
                count = N.read_scalar(t)
                N.stop!(t)
                "$count edges in $seconds s on $set"
            finally
                N.clear!(t)
            end
        end
        step("ci pulse width") do
            t = N.CITask()
            try
                N.add_ci_pulse_width!(t, ctr; terminal = term, max_val = 10.0)
                set = N._get_string((buf, n) -> N.DAQmxGetCIPulseWidthTerm(t.handle, ctr, buf, n))
                N.start!(t)
                w = N.read(t, Float64; samples_per_channel = 1, timeout = 12.0)
                N.stop!(t)
                isempty(w) ? "no sample read, on $set" : "$(w[1]) s on $set"
            finally
                N.clear!(t)
            end
        end
        step("ci period") do
            t = N.CITask()
            try
                N.add_ci_period!(t, ctr; terminal = term, meas_method = :LowFreq1Ctr, max_val = 10.0)
                set = N._get_string((buf, n) -> N.DAQmxGetCIPeriodTerm(t.handle, ctr, buf, n))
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
            (println("ao: ERROR an output is written only with both ao= and write="); return nothing)
        v = parse(Float64, opts["write"])
        step("ao $(opts["ao"]) write") do
            t = createtask(daq, "AO", opts["ao"])
            try
                setvoltage(daq, t, v)
                "wrote $v V ($(typeof(t)))"
            finally
                deletetask(daq, t)
            end
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && main(ARGS)
