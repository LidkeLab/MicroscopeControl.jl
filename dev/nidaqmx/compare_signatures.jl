# Compare DAQmx.jl's hand-picked C signatures with MicroscopeControl.NIDAQmx's generated ones.
#
#   julia dev/nidaqmx/compare_signatures.jl <path/to/DAQmx.jl checkout> [out=<file>]
#
# DAQmx.jl (github.com/LidkeLab/DAQmx.jl, read at commit 0390033) wrapped 157 NI-DAQmx functions by hand in
# src/generated/functions.jl, each a `ccall((:Name, libnidaq), Ret, (T1, ...), ...)`. This reads those, reads the
# generated `@ccall libnidaq.Name(a::T1, ...)::Ret` wrappers, and compares the return and argument types, both as
# written and as the Julia types they name (each side's type aliases are evaluated in a module of its own). Writes
# the comparison to dev/output/nidaqmx/signatures.txt unless `out=` says otherwise. Reads no data.

const REPO = normpath(joinpath(@__DIR__, "..", ".."))
const GENERATED = joinpath(REPO, "src", "hardware_implementations", "nidaq", "nidaqmx", "libnidaqmx.jl")

# Each side's type aliases, evaluated where its type expressions are resolved.
module OldTypes
    # DAQmx.jl src/generated/types.jl, the parts its signatures use.
    const int8 = Int8; const uInt8 = Cuchar; const int16 = Cshort; const uInt16 = Cushort
    const int32 = Cint; const uInt32 = Cuint; const float32 = Cfloat; const float64 = Cdouble
    const int64 = Clonglong; const uInt64 = Culonglong; const dType = Cchar
    primitive type Bool32 <: Integer 32 end
    const bool32 = Bool32
    const TaskHandle = Ptr{Cvoid}; const CalHandle = uInt32
    const DAQmxEveryNSamplesEventCallbackPtr = Ptr{Cvoid}
    const DAQmxDoneEventCallbackPtr = Ptr{Cvoid}
    const DAQmxSignalEventCallbackPtr = Ptr{Cvoid}
    struct CVITime; lsb::uInt32; msb::int64; end
    struct CVIAbsoluteTime; cviTime::CVITime; end
end

module NewTypes end

"Every `ccall((:Name, lib), Ret, (T...), ...)` in `file`, as name => (ret, argtypes)."
function old_signatures(file)
    sigs = Dict{String,Tuple{Any,Vector{Any}}}()
    walk(ex) = nothing
    function walk(ex::Expr)
        if ex.head === :call && ex.args[1] === :ccall
            fn = ex.args[2]       # (:Name, lib)
            name = string(fn.args[1].value)
            ret = ex.args[3]
            types = ex.args[4].args
            sigs[name] = (ret, collect(types))
        else
            foreach(walk, ex.args)
        end
    end
    walk(Meta.parseall(read(file, String)))
    return sigs
end

"Every `@ccall lib.Name(a::T, ...; va...)::Ret` in `file`, as name => (ret, argtypes, variadic)."
function new_signatures(file)
    sigs = Dict{String,Tuple{Any,Vector{Any},Bool}}()
    walk(ex) = nothing
    function walk(ex::Expr)
        if ex.head === :macrocall && ex.args[1] === Symbol("@ccall")
            call = ex.args[end]                     # Name(args)::Ret
            ret = call.args[2]
            c = call.args[1]
            name = string(c.args[1].args[2].value)  # lib.Name
            args = c.args[2:end]
            variadic = !isempty(args) && args[1] isa Expr && args[1].head === :parameters
            fixed = variadic ? args[2:end] : args
            sigs[name] = (ret, [a.args[2] for a in fixed], variadic)
        else
            foreach(walk, ex.args)
        end
    end
    walk(Meta.parseall(read(file, String)))
    return sigs
end

"Evaluate the generated file's type aliases and structs (not its functions) into `NewTypes`."
function load_new_types!(file)
    for ex in Meta.parseall(read(file, String)).args
        ex isa Expr || continue
        if ex.head === :const || ex.head === :struct
            Core.eval(NewTypes, ex)
        end
    end
end

resolve(m, ex) = try
    Core.eval(m, ex)
catch err
    "unresolved: $(sprint(showerror, err))"
end

"Why two different resolved types are expected to differ, or `nothing` if they are not."
function explain(o, n)
    if o === OldTypes.Bool32 && n === UInt32
        return "bool32: DAQmx.jl's own 32-bit primitive Bool32, the header's typedef uInt32 here; same width"
    elseif o === Ptr{OldTypes.Bool32} && n === Ptr{UInt32}
        return "bool32*: pointer to DAQmx.jl's Bool32, pointer to uInt32 here; same width"
    elseif o === OldTypes.CVIAbsoluteTime && n === NewTypes.CVIAbsoluteTime
        return "CVIAbsoluteTime by value: DAQmx.jl's struct has lsb::uInt32 (12 bytes of fields, 16 with padding), the header and this one 16 bytes {uInt64 lsb; int64 msb}"
    elseif o isa Type && n isa Type && o <: Ptr && n <: Ptr && nameof(eltype(o)) === nameof(eltype(n))
        return "pointer to a struct of the same name, defined once per side"
    end
    return nothing
end

function compare(daqmx_dir, out)
    old = old_signatures(joinpath(daqmx_dir, "src", "generated", "functions.jl"))
    new = new_signatures(GENERATED)
    load_new_types!(GENERATED)
    lines = String[]
    counts = Dict(:identical => 0, :spelling => 0, :explained => 0, :unexplained => 0, :absent => 0)
    unexplained = String[]
    for name in sort!(collect(keys(old)))
        oret, oargs = old[name]
        if !haskey(new, name)
            counts[:absent] += 1
            push!(lines, "ABSENT   $name: no generated wrapper")
            push!(unexplained, name)
            continue
        end
        nret, nargs, variadic = new[name]
        if length(oargs) != length(nargs)
            counts[:unexplained] += 1
            push!(lines, "ARITY    $name: DAQmx.jl $(length(oargs)) arguments, generated $(length(nargs))$(variadic ? " + variadic" : "")")
            push!(unexplained, name)
            continue
        end
        pairs = [(oret, nret); collect(zip(oargs, nargs))]
        labels = ["return"; ["arg $i" for i in 1:length(oargs)]]
        textsame = all(string(o) == string(n) for (o, n) in pairs)   # cleared below if an alike spelling differs
        notes = String[]
        bad = false
        spelled = false
        for ((o, n), label) in zip(pairs, labels)
            ro, rn = resolve(OldTypes, o), resolve(NewTypes, n)
            if string(o) == string(n)
                # Written alike, but each side's alias may name a different type (DAQmx.jl's bool32 is its own
                # primitive Bool32, the header's is uInt32).
                ro == rn && continue
                why = explain(ro, rn)
                why === nothing && (bad = true)
                push!(notes, "$label: $o written alike, resolves to $ro vs $rn -- $(something(why, "NOT EXPLAINED"))")
                textsame = false
                continue
            end
            if ro == rn
                spelled = true
                push!(notes, "$label: $o vs $n (both $ro)")
            elseif (why = explain(ro, rn)) !== nothing
                push!(notes, "$label: $o vs $n -- $why")
            else
                bad = true
                push!(notes, "$label: $o ($ro) vs $n ($rn) -- NOT EXPLAINED")
            end
        end
        if textsame
            counts[:identical] += 1
            push!(lines, "SAME     $name")
        elseif bad
            counts[:unexplained] += 1
            push!(unexplained, name)
            push!(lines, "DIFFERS  $name\n           " * join(notes, "\n           "))
        elseif spelled && all(occursin("(both ", s) for s in notes)
            counts[:spelling] += 1
            push!(lines, "SPELLING $name\n           " * join(notes, "\n           "))
        else
            counts[:explained] += 1
            push!(lines, "EXPLAINED $name\n           " * join(notes, "\n           "))
        end
    end
    mkpath(dirname(out))
    open(out, "w") do io
        println(io, "DAQmx.jl's hand-written C signatures against MicroscopeControl.NIDAQmx's generated wrappers")
        println(io, "DAQmx.jl: ", daqmx_dir, " (", strip(read(`git -C $daqmx_dir rev-parse --short HEAD`, String)), ")")
        println(io, "generated: ", relpath(GENERATED, REPO))
        println(io)
        println(io, "DAQmx.jl wrappers:            ", length(old))
        println(io, "identical (text and types):   ", counts[:identical])
        println(io, "same types, other spelling:   ", counts[:spelling])
        println(io, "different types, explained:   ", counts[:explained])
        println(io, "different types, unexplained: ", counts[:unexplained])
        println(io, "no generated wrapper:         ", counts[:absent])
        isempty(unexplained) || println(io, "UNEXPLAINED: ", join(unexplained, ", "))
        println(io)
        foreach(l -> println(io, l), lines)
    end
    return counts
end

function main(args)
    isempty(args) && error("usage: compare_signatures.jl <path/to/DAQmx.jl checkout> [out=<file>]")
    out = joinpath(REPO, "dev", "output", "nidaqmx", "signatures.txt")
    for a in args[2:end]
        startswith(a, "out=") && (out = abspath(a[5:end]))
    end
    counts = compare(abspath(args[1]), out)
    println(counts)
    println("wrote ", out)
end

abspath(PROGRAM_FILE) == @__FILE__() && main(ARGS)
