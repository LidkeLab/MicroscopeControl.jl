# "Package doors": a package module may take a name from another package module only if that module exports it or
# declares it `public`. Julia gives no barrier, so a qualified reach into any module's insides always works; this test
# is the barrier. It walks the lowered code of every method defined under `src`, resolves each global reference and
# each `Module.name` to the module that owns the binding, and counts a method added to another module's function as a
# reach too. A name public in an enclosing package module that names the same binding counts as public (the modulator
# lifecycle is declared `public` in `MicroscopeControl`, for one). Tests reach insides on purpose and are not checked.
#
# The walk uses `Core.methodtable`, which exists from Julia 1.12; on 1.11, the oldest version the package supports,
# the testset is skipped.

module PackageDoors

using MicroscopeControl

const MC = MicroscopeControl
const SRC = joinpath(pkgdir(MC), "src")

# The NI-line lights (`CrystaLaserControl`, `TransmissionDaqControl`, `VortranLaserControl`) and `ShutterTTLControl`
# call helpers that `NIDAQcard` keeps internal. They stay expected crossings until a later change makes the three
# lights one module with their helpers; that change deletes this list. Any other crossing fails the test.
const EXPECTED_CROSSINGS = Set([
    "NIDAQcard._discovered_channel",
    "NIDAQcard._enable_line_initialize!", "NIDAQcard._enable_line_off!", "NIDAQcard._enable_line_on!",
    "NIDAQcard._enable_line_setpower!", "NIDAQcard._enable_line_shutdown!",
    "NIDAQcard._light_channels",
    "NIDAQcard._single_line_off!", "NIDAQcard._single_line_on!", "NIDAQcard._single_line_setpower!",
    "NIDAQcard._voltage_light_state", "NIDAQcard._voltage_panel_settings",
    "NIDAQcard.digital_line", "NIDAQcard.write_line",
])

function submodules(m::Module, acc = Module[m])
    for n in names(m; all = true)
        isdefined(m, n) || continue
        v = getglobal(m, n)
        v isa Module && v !== m && parentmodule(v) === m && !(v in acc) && (push!(acc, v); submodules(v, acc))
    end
    return acc
end

owner_of(m::Module, n::Symbol) = isdefined(m, n) ? (try Base.binding_module(m, n) catch; nothing end) : nothing

# Public, exported or not, in the owner or in an enclosing package module that names the same binding.
function isdoor(owner::Module, n::Symbol)
    Base.ispublic(owner, n) && return true
    m = owner
    while m !== MC
        m = parentmodule(m)
        isdefined(m, n) && Base.ispublic(m, n) && owner_of(m, n) === owner && return true
    end
    return false
end

# `(owner, name) => the package modules whose methods reach it`, for every reach that is not a door.
function crossings()
    mods = Set(submodules(MC))
    found = Dict{Tuple{Module,Symbol},Set{Module}}()
    function check!(from, owner, n)
        (owner === nothing || owner === from || !(owner in mods)) && return
        startswith(string(n), "#") && return
        isdefined(owner, n) && getglobal(owner, n) isa Module && return
        isdoor(owner, n) || push!(get!(found, (owner, n), Set{Module}()), from)
    end
    modof(a, ssa) = a isa Core.SSAValue ? get(ssa, a.id, nothing) :
                    a isa GlobalRef && isdefined(a.mod, a.name) && getglobal(a.mod, a.name) isa Module ? getglobal(a.mod, a.name) : nothing
    function walk(from, x, ssa, id)
        if x isa GlobalRef
            check!(from, owner_of(x.mod, x.name), x.name)
        elseif x isa Expr
            if x.head === :call && length(x.args) >= 3 &&
               x.args[1] in (GlobalRef(Base, :getproperty), GlobalRef(Core, :getproperty)) &&
               x.args[3] isa QuoteNode && x.args[3].value isa Symbol
                m = modof(x.args[2], ssa)
                s = x.args[3].value
                if m !== nothing
                    v = isdefined(m, s) ? getglobal(m, s) : nothing
                    v isa Module ? (id > 0 && (ssa[id] = v)) : check!(from, owner_of(m, s), s)
                    return
                end
            end
            foreach(a -> walk(from, a, ssa, 0), x.args)
        end
    end
    Base.visit(Core.methodtable) do meth
        meth.module in mods || return
        startswith(string(meth.file), SRC) || return   # a method a test added to a package module is not the package's
        # A method added to another module's function is a reach too.
        ft = Base.unwrap_unionall(meth.sig).parameters[1]
        ft isa DataType && ft <: Function && isdefined(ft, :instance) &&
            check!(meth.module, parentmodule(ft.instance), nameof(ft.instance))
        ci = try Base.uncompressed_ir(meth) catch; return end
        ssa = Dict{Int,Module}()
        for (i, st) in enumerate(ci.code)
            m = modof(st, ssa)
            m !== nothing ? (ssa[i] = m) : walk(meth.module, st, ssa, i)
        end
    end
    return found
end

describe(found) = sort!(["$(nameof(owner)).$n <- " * join(sort!(string.(nameof.(collect(users)))), ", ")
                         for ((owner, n), users) in found])
name_of(owner, n) = "$(nameof(owner)).$n"

end # module PackageDoors

@testset "Package doors" begin
    if VERSION < v"1.12"
        @info "Package doors: skipped, the walk needs Core.methodtable (Julia 1.12 or later); this is Julia $VERSION"
    else
        found = PackageDoors.crossings()
        reached = Set(PackageDoors.name_of(owner, n) for (owner, n) in keys(found))
        unexpected = PackageDoors.describe(filter(kv -> !(PackageDoors.name_of(kv[1]...) in PackageDoors.EXPECTED_CROSSINGS), found))
        # Each of these is a name a package module takes from another's insides: export it or declare it `public` in
        # the module that owns it, with a docstring that says what it promises a driver author.
        @test unexpected == String[]
        # An expected crossing nobody reaches any more is stale: drop it from `EXPECTED_CROSSINGS`.
        @test sort!(collect(setdiff(PackageDoors.EXPECTED_CROSSINGS, reached))) == String[]
    end
end

@testset "Renamed helpers keep their old names" begin
    SI = MicroscopeControl.HardwareInterfaces.StageInterface
    LI = MicroscopeControl.HardwareInterfaces.LightSourceInterface
    @test SI._export_position === SI.export_position
    @test LI._power_settings === LI.power_settings
end
