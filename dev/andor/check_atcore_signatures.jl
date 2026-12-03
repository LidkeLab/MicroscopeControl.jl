# Compare every `@ccall` of the Andor SDK3 binding (`src/hardware_implementations/andor_sdk3/atcore.jl`) with the
# declaration in `atcore.h`: argument types, in order, and the return type. Not a package test: it reads the vendor
# header from the lab instrument archive, reached through the repository's `manuals/` symlink.
#
#   julia dev/andor/check_atcore_signatures.jl [path/to/atcore.h]
#
# Exits nonzero on any difference. Its output goes in the merge request of any change to `atcore.jl`.

const ROOT = dirname(dirname(@__DIR__))
const HEADER = length(ARGS) >= 1 ? ARGS[1] :
    joinpath(ROOT, "manuals", "Andor", "SDK", "sdk3", "include", "linux-3.15.30175.0", "atcore.h")
const BINDING = joinpath(ROOT, "src", "hardware_implementations", "andor_sdk3", "atcore.jl")

# The header's types, from its typedefs (`AT_H` and `AT_BOOL` are `int`, `AT_64` is `long long`, `AT_WC` is
# `wchar_t`, `AT_U8` is `unsigned char`), as the Julia types a `@ccall` states. A `const AT_WC*` argument is a string.
const C_TYPES = Dict(
    "AT_H" => "Cint", "int" => "Cint", "AT_BOOL*" => "Ptr{Cint}", "AT_H*" => "Ptr{Cint}", "int*" => "Ptr{Cint}",
    "AT_64" => "Int64", "AT_64*" => "Ptr{Int64}", "double" => "Float64", "double*" => "Ptr{Float64}",
    "const AT_WC*" => "Cwstring", "AT_WC*" => "Ptr{Cwchar_t}", "AT_U8*" => "Ptr{UInt8}",
    "AT_U8**" => "Ptr{Ptr{UInt8}}", "unsigned int" => "Cuint", "AT_BOOL" => "Cint")

normalize_c(t) = replace(replace(strip(t), r"\s*\*" => "*"), r"\s+" => " ")
# `Ref{T}` in a `@ccall` passes a pointer to a `T`.
normalize_jl(t) = replace(strip(t), r"^Ref\{(.*)\}$" => s"Ptr{\1}")

function header_signatures(text)
    out = Dict{String,Tuple{Vector{String},String}}()
    for m in eachmatch(r"^\s*(int|unsigned int)\s+AT_EXP_CONV\s+(AT_\w+)\((.*)\);"m, text)
        args = isempty(strip(m.captures[3])) ? String[] :
               [begin
                    parts = split(strip(a))
                    type = normalize_c(join(parts[1:end-1], " ") * (startswith(parts[end], "*") ? "*"^count(==('*'), parts[end]) : ""))
                    # the parameter name may be glued to the star: "AT_BOOL *Implemented"
                    haskey(C_TYPES, type) ? C_TYPES[type] : "?($type)"
                end for a in split(m.captures[3], ',')]
        out[m.captures[2]] = (args, m.captures[1] == "int" ? "Cint" : "?")
    end
    return out
end

function binding_signatures(text)
    out = Dict{String,Tuple{Vector{String},String}}()
    for m in eachmatch(r"@ccall libatcore\.(\w+)\((.*?)\)::(\w+)"s, text)
        args = isempty(strip(m.captures[2])) ? String[] :
               [normalize_jl(split(strip(a), "::"; limit = 2)[2]) for a in split(replace(m.captures[2], r"\s+" => " "), ", ")]
        out[m.captures[1]] = (args, m.captures[3])
    end
    return out
end

header = header_signatures(read(HEADER, String))
binding = binding_signatures(read(BINDING, String))
println("header:  ", HEADER)
println("binding: ", BINDING)
bad = 0
for name in sort!(collect(keys(binding)))
    if !haskey(header, name)
        println("MISSING FROM HEADER  ", name)
        global bad += 1
        continue
    end
    jl, c = binding[name], header[name]
    ok = jl == c
    println(rpad(ok ? "ok" : "DIFFERS", 8), rpad(name, 26), "(", join(jl[1], ", "), ")::", jl[2],
            ok ? "" : "   header: (" * join(c[1], ", ") * ")::" * c[2])
    ok || (global bad += 1)
end
println("\n$(length(binding)) bound functions of $(length(header)) declared; $(bad) differ")
exit(bad == 0 ? 0 : 1)
