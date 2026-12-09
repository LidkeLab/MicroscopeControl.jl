# Generate MicroscopeControl.NIDAQmx's raw wrappers from NI's C header.
#
#   julia --project=gen/nidaqmx gen/nidaqmx/generator.jl <path/to/NIDAQmx.h> [version=<label>] [package=<label>] [out=<file>]
#
# `version` labels the header in the generated file (default: the name of the header's directory, which in the lab's
# instrument archive is NI's full version, e.g. 26.8.0.49592-linux). `package` names the NI package the header came
# from, if any. `out` defaults to src/hardware_implementations/nidaq/nidaqmx/libnidaqmx.jl in this repository. The
# generated file's stamp records the invocation that wrote it.
#
# The committed libnidaqmx.jl was written, from the repository root with the archive linked at manuals/ (see
# CLAUDE.md), by:
#
#   julia --project=gen/nidaqmx gen/nidaqmx/generator.jl \
#       manuals/NationalInstruments/SDK/nidaqmx/include/26.8.0.49592-linux/NIDAQmx.h \
#       version=26.8.0.49592-linux 'package=libnidaqmx-devel 26.8.0.49592-0+f440'
#
# NI's header is copyrighted and is never committed here; only the Julia this script writes is. The lab keeps the
# headers in its instrument archive, under NationalInstruments/SDK/nidaqmx/include/<version>/.
#
# What comes out, and why:
#
# - one wrapper per C function, NI's own name, untyped Julia arguments: `ccall` converts each argument to the C type
#   the header gives and keeps a String, Vector or Ref alive for the length of the call, so callers pass those
#   directly, never a bare pointer.
# - the 41 C variadic functions (the `...Attribute` getters and setters, `DAQmxCreateWatchdogTimerTask`) through
#   Clang.jl's `@generated` `@ccall` form, which passes each trailing argument with its own Julia type. The prologue
#   below makes that type follow C's default argument promotions, as a C compiler would for the same call.
# - every macro constant: the `DAQmx_*` attribute ids and values, the `DAQmxError*` and `DAQmxWarning*` codes.
# - no `__init__`, nothing that runs at load: the library is opened by the first wrapper that is called, and a
#   function the installed driver lacks fails when it is called.
#
# The script ends by comparing the generated names with the header's own declarations, and fails if a function or
# macro the header declares was not generated.

using Clang.Generators
using Clang: Clang
using SHA
using Pkg

const REPO = normpath(joinpath(@__DIR__, "..", ".."))
const DEFAULT_OUT = joinpath(REPO, "src", "hardware_implementations", "nidaq", "nidaqmx", "libnidaqmx.jl")

# C's default argument promotions for the variadic wrappers: what a C compiler does to an argument passed through
# `...`. Clang.jl's own `to_c_type(t::Type) = t`, printed just before this, keeps every other type as it is.
const PROLOGUE = """
# C's default argument promotions for arguments passed through `...` (the variadic wrappers below): a Bool or an
# integer narrower than `int`, signed or unsigned, goes as an `int` (`Cint`), a float as a double, and a String as a
# NUL-terminated C string that `ccall` keeps alive for the call. NI reads a `bool32` argument as 32 bits, which a
# promoted Bool fills; a caller passing NI's `bool32` (`UInt32`) explicitly passes it unchanged. A `Ref` or an `Array`
# goes as a pointer to its contents, which `ccall` keeps alive for the call: declared as its own Julia type, `ccall`
# would pass a pointer to the Julia object instead (an array's header, not its data).
to_c_type(::Type{Bool}) = Cint
to_c_type(::Type{Int8}) = Cint
to_c_type(::Type{Int16}) = Cint
to_c_type(::Type{UInt8}) = Cint
to_c_type(::Type{UInt16}) = Cint
to_c_type(::Type{Float32}) = Float64
to_c_type(::Type{String}) = Cstring
to_c_type(::Type{<:Ref{T}}) where {T} = Ptr{T}
to_c_type(::Type{<:Array{T}}) where {T} = Ptr{T}
"""

function parse_args(args)
    isempty(args) && error("usage: generator.jl <path/to/NIDAQmx.h> [version=<label>] [package=<label>] [out=<file>]")
    header = abspath(args[1])
    kw = Dict{String,String}()
    for a in args[2:end]
        k, v = split(a, "="; limit = 2)
        k in ("version", "package", "out") || error("unknown argument $k")
        kw[k] = v
    end
    version = get(kw, "version", basename(dirname(header)))
    package = get(kw, "package", "")
    out = abspath(get(kw, "out", DEFAULT_OUT))
    return header, version, package, out
end

# The command that wrote the file, as it can be run again from the repository root: the header's path relative to the
# repository when it is inside it (the archive linked at manuals/), every argument quoted as a shell needs.
function invocation(args)
    header = abspath(args[1])
    inside = startswith(header, REPO)
    shown = [inside ? relpath(header, REPO) : header; args[2:end]]
    quoted = [occursin(r"[^\w@%+=:,./-]", a) ? "'" * replace(a, "'" => "'\\''") * "'" : a for a in shown]
    return "julia --project=gen/nidaqmx gen/nidaqmx/generator.jl " * join(quoted, " ")
end

clang_version() = string(pkgversion(Clang))

# The header's md5, the checksum the lab's archive records for it, from the system's `md5sum` (no stdlib computes
# md5). The sha256 stamped beside it is computed in Julia, so it is there on every computer.
function md5_of(path)
    md5sum = Sys.which("md5sum")
    md5sum === nothing && return "not computed (no md5sum on this computer)"
    return first(split(read(`$md5sum $path`, String)))
end

function generate(header, version, package, out, command)
    isfile(header) || error("no header at $header")
    digest = bytes2hex(open(sha256, header))
    md5 = md5_of(header)

    options = load_options(joinpath(@__DIR__, "generator.toml"))
    options["general"]["output_file_path"] = out
    prologue = tempname() * ".jl"
    write(prologue, PROLOGUE)
    options["general"]["prologue_file_path"] = prologue
    args = get_default_args()
    mkpath(dirname(out))
    build!(create_context([header], args, options))
    rm(prologue)

    body = read(out, String)
    # Every generated type, constant and function is public (Julia's `public`), none exported.
    names = String[]
    for m in eachmatch(r"(?m)^(?:const (\w+) = |struct (\w+)$|(?:@generated )?function (\w+)\()", body)
        name = something(m.captures...)
        name in ("to_c_type", "to_c_type_pairs") || startswith(name, "Base.") || push!(names, name)
    end
    unique!(names)
    public_lines = ["public " * join(chunk, ", ") for chunk in Iterators.partition(names, 6)]
    body *= "\n# Public, not exported: the raw C API under NI's names.\n" * join(public_lines, "\n") * "\n"
    stamp = """
    # NI-DAQmx C API: one wrapper per function and every macro constant in NI's NIDAQmx.h.
    #
    # GENERATED FILE, do not edit. Regenerate with gen/nidaqmx/generator.jl (see that file).
    #   header:   NIDAQmx.h, NI-DAQmx $version$(isempty(package) ? "" : "\n#   package:  $package")
    #   sha256:   $digest
    #   md5:      $md5
    #   Clang.jl: v$(clang_version())
    #   command:  $command
    #
    # The raw names are NI's C names and are not exported from NIDAQmx. `libnidaq` is defined by the including
    # module. NI's header is copyrighted and is not part of this repository.

    """
    write(out, stamp * body)
    return digest
end

# The function and constant names the header declares, read with a pattern rather than with libclang, so that this
# check is independent of the generator it checks.
function header_names(header)
    text = read(header, String)
    funcs = Set(m.captures[2] for m in eachmatch(r"__CFUNC(_C)?\s+(DAQmx\w+)\s*\(", text))
    variadic = Set(m.captures[1] for m in eachmatch(r"__CFUNC_C\s+(DAQmx\w+)\s*\([^;]*\.\.\.\s*\)\s*;", text))
    consts = Set(m.captures[1] for m in eachmatch(r"(?m)^#define\s+(DAQmx\w*)\s+\S", text))
    return funcs, variadic, consts
end

function generated_names(out)
    text = read(out, String)
    funcs = Set(m.captures[1] for m in eachmatch(r"(?m)^(?:@generated )?function (DAQmx\w+)\(", text))
    consts = Set(m.captures[1] for m in eachmatch(r"(?m)^const (DAQmx\w*) = ", text))
    return funcs, consts
end

function report(header, out)
    hfuncs, hvariadic, hconsts = header_names(header)
    gfuncs, gconsts = generated_names(out)
    println("header:    $(length(hfuncs)) functions ($(length(hvariadic)) variadic), $(length(hconsts)) DAQmx macros")
    println("generated: $(length(gfuncs)) functions, $(length(gconsts)) constants")
    missing_f = sort!(collect(setdiff(hfuncs, gfuncs)))
    missing_c = sort!(collect(setdiff(hconsts, gconsts)))
    println("functions declared but not generated: ", isempty(missing_f) ? "none" : join(missing_f, ", "))
    println("macros declared but not generated:    ", isempty(missing_c) ? "none" : join(missing_c, ", "))
    extra = sort!(collect(setdiff(gfuncs, hfuncs)))
    isempty(extra) || println("generated but not matched in the header: ", join(extra, ", "))
    return (; missing_f, missing_c)
end

if abspath(PROGRAM_FILE) == @__FILE__
    header, version, package, out = parse_args(ARGS)
    digest = generate(header, version, package, out, invocation(ARGS))
    println("wrote $out from NIDAQmx.h $version (sha256 $digest)")
    missed = report(header, out)
    if !isempty(missed.missing_f) || !isempty(missed.missing_c)
        println(stderr, "generation incomplete: the header declares functions or macros that were not generated")
        exit(1)
    end
end
