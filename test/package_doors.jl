# "Package doors": a package module may take a name from another package module only if the owning module exports it
# or declares it `public`. Julia gives no barrier, so a qualified reach into any module's insides always works; this
# test is the barrier. A "reach" is any of these, resolved to the module that owns the binding:
#
#   - a global or a `Module.name` in the lowered code of a method, including the closures a comprehension or a
#     generator lowers to;
#   - a type in a method's signature, through `UnionAll`, `Union` and type parameters, which also covers a method or a
#     constructor added to another module's function or type;
#   - the supertype and the field types of each type a package module defines;
#   - a global binding of a package module whose value comes from another package module: a name taken with `import`
#     or `using`, or a `const` alias of a function or type; and the functions and types held one level deep in a
#     global `Dict`, `Tuple`, `NamedTuple` or `Vector` (the NI channel function table).
#
# A renamed import (`import X: a as b`) is checked under `X.a`. Only the owning module's own declaration counts: a name
# declared `public` in an enclosing module does not make it a door. The methods walked are the ones the package had
# defined when `runtests.jl` finished loading it (`PACKAGE_WORLD`), so a method a test fake adds to a package module is
# not counted, and the original it replaces is still walked. Tests reach insides on purpose and are not checked.
#
# What it cannot see: a module or a symbol chosen at run time; a `getfield`, `getglobal` or `getproperty` call written
# out on a module (`getfield(Mod, :name)`), whose callee Julia lowers through a local; `@eval` or `Core.eval` of
# interpolated values; code
# that another module's `@eval` writes into a module (its methods belong to the module they are written into); a
# function reached through a `const` alias of it (the alias resolves to the function's own name, so the old names
# `StageInterface._export_position` and `LightSourceInterface._power_settings` look like their public targets); and
# the generated wrappers of `libnidaqmx.jl`, whose code cannot be read (the test fails if any other method is
# unreadable).
#
# The walk uses `Core.methodtable`, which exists from Julia 1.12; on 1.11, the oldest version the package supports,
# the testset is skipped.

module PackageDoors

using MicroscopeControl

const MC = MicroscopeControl

# The NI-line lights (`CrystaLaserControl`, `TransmissionDaqControl`, `VortranLaserControl`) call helpers that
# `NIDAQcard` keeps internal: each pair below is one light that may use one helper. They stay expected until a later
# change makes the three lights one module with their helpers, which deletes this list. Any other pair fails the test,
# and so does a listed pair that nothing reaches any more.
const EXPECTED_CROSSINGS = let
    crysta, transmission, vortran = "CrystaLaserControl", "TransmissionDaqControl", "VortranLaserControl"
    table = [
        "_discovered_channel" => (crysta, transmission, vortran),
        "_light_channels" => (crysta, transmission, vortran),
        "_voltage_light_state" => (crysta, transmission, vortran),
        "_voltage_panel_settings" => (crysta, transmission, vortran),
        "_enable_line_initialize!" => (transmission, vortran),
        "_enable_line_off!" => (transmission, vortran),
        "_enable_line_on!" => (transmission, vortran),
        "_enable_line_setpower!" => (transmission, vortran),
        "_enable_line_shutdown!" => (transmission, vortran),
        "_single_line_off!" => (crysta, transmission),
        "_single_line_on!" => (crysta, transmission),
        "_single_line_setpower!" => (crysta, transmission),
    ]
    Set("NIDAQcard.$name <- $user" for (name, users) in table for user in users)
end

# The walk must see at least this many methods (8,186 today), so a walk that sees nothing cannot pass.
const MIN_METHODS_WALKED = 4000

function submodules(m::Module, acc = Module[m])
    for n in names(m; all = true)
        isdefined(m, n) || continue
        v = getglobal(m, n)
        v isa Module && v !== m && parentmodule(v) === m && !(v in acc) && (push!(acc, v); submodules(v, acc))
    end
    return acc
end

owner_of(m::Module, n::Symbol) = isdefined(m, n) ? Base.binding_module(m, n) : nothing

# The owner of the binding `m.n` and the name it has there; follows `import X: a as b` to `X.a`. A function or type
# carries its own name; any other value is found in the owner by identity.
function origin(m::Module, n::Symbol)
    owner = owner_of(m, n)
    (owner === nothing || owner === m || isdefined(owner, n)) && return owner, n
    v = getglobal(m, n)
    v isa Function && return owner, nameof(v)
    v isa Type && return owner, Base.unwrap_unionall(v).name.name
    for k in names(owner; all = true)
        isdefined(owner, k) && getglobal(owner, k) === v && return owner, k
    end
    return owner, n
end

mutable struct Walk
    mods::Set{Module}
    reaches::Dict{Tuple{Module,Symbol},Set{Module}}   # (owner, name) => the package modules that reach it, doors too
    methods::Int                                       # methods walked
    unreadable::Vector{Method}                         # methods whose lowered code could not be read
end

function record!(w::Walk, from::Module, owner, n::Symbol)
    (owner === nothing || owner === from || !(owner in w.mods)) && return
    startswith(string(n), "#") && return
    isdefined(owner, n) && getglobal(owner, n) isa Module && return
    push!(get!(w.reaches, (owner, n), Set{Module}()), from)
    return
end

# A type, through `UnionAll`, `Union`, type variables and type parameters; a function's singleton type is a reach into
# the module that owns the function.
function walk_type!(w::Walk, from::Module, t, seen = Base.IdSet{Any}())
    t in seen && return
    push!(seen, t)
    if t isa TypeVar
        walk_type!(w, from, t.lb, seen)
        walk_type!(w, from, t.ub, seen)
    elseif t isa UnionAll
        walk_type!(w, from, t.var, seen)
        walk_type!(w, from, t.body, seen)
    elseif t isa Union
        foreach(u -> walk_type!(w, from, u, seen), Base.uniontypes(t))
    elseif t isa DataType
        t <: Function && isdefined(t, :instance) && record!(w, from, parentmodule(t.instance), nameof(t.instance))
        record!(w, from, t.name.module, t.name.name)
        foreach(p -> walk_type!(w, from, p, seen), t.parameters)
    end
    return
end

# What a global binding's value reaches: a function or type from another module; one level into a container.
function walk_value!(w::Walk, from::Module, v, depth::Int = 1)
    if v isa Function
        record!(w, from, parentmodule(v), nameof(v))
    elseif v isa Type
        t = Base.unwrap_unionall(v)
        t isa DataType && record!(w, from, t.name.module, t.name.name)
    elseif depth > 0
        if v isa AbstractDict
            for (k, x) in v
                walk_value!(w, from, k, depth - 1)
                walk_value!(w, from, x, depth - 1)
            end
        elseif v isa Union{Tuple,NamedTuple,AbstractVector}
            foreach(x -> walk_value!(w, from, x, depth - 1), v)
        end
    end
    return
end

# Every global binding of a package module: a name taken from another module, a `const` alias, a table of functions;
# and the supertype and field types of the types the module defines.
function walk_bindings!(w::Walk, m::Module)
    for n in names(m; all = true, imported = true)
        isdefined(m, n) || continue
        startswith(string(n), "#") && continue
        owner, orig = origin(m, n)
        if owner !== m
            record!(w, m, owner, orig)
            continue
        end
        v = getglobal(m, n)
        walk_value!(w, m, v)
        t = v isa Type ? Base.unwrap_unionall(v) : nothing
        if t isa DataType && t.name.module === m && t.name.name === n
            walk_type!(w, m, supertype(t))
            foreach(ft -> walk_type!(w, m, ft), t.types)
        end
    end
end

const PROPERTY_READERS = (GlobalRef(Base, :getproperty), GlobalRef(Core, :getproperty), GlobalRef(Base, :getfield),
                          GlobalRef(Core, :getfield), GlobalRef(Base, :getglobal), GlobalRef(Core, :getglobal))

# The module a lowered-code value stands for, or `nothing`.
modof(a, ssa, slots) = a isa Core.SSAValue ? get(ssa, a.id, nothing) :
                       a isa Core.SlotNumber ? get(slots, a.id, nothing) :
                       a isa GlobalRef && isdefined(a.mod, a.name) && getglobal(a.mod, a.name) isa Module ? getglobal(a.mod, a.name) :
                       nothing

function walk_code!(w::Walk, from::Module, x, ssa, slots, id)
    if x isa GlobalRef
        owner, orig = origin(x.mod, x.name)
        record!(w, from, owner, orig)
    elseif x isa Expr
        if x.head === :call && length(x.args) >= 3 && x.args[1] in PROPERTY_READERS
            s = x.args[3] isa QuoteNode ? x.args[3].value : x.args[3]
            m = modof(x.args[2], ssa, slots)
            if m !== nothing && s isa Symbol
                v = isdefined(m, s) ? getglobal(m, s) : nothing
                if v isa Module
                    id > 0 && (ssa[id] = v)
                else
                    owner, orig = origin(m, s)
                    record!(w, from, owner, orig)
                end
                return
            end
        end
        foreach(a -> walk_code!(w, from, a, ssa, slots, 0), x.args)
    end
end

function walk_method!(w::Walk, meth::Method)
    from = meth.module
    w.methods += 1
    walk_type!(w, from, meth.sig)
    ci = try Base.uncompressed_ir(meth) catch; push!(w.unreadable, meth); return end
    ssa = Dict{Int,Module}()
    slots = Dict{Int,Module}()
    for (i, st) in enumerate(ci.code)
        if st isa Expr && st.head === :(=) && st.args[1] isa Core.SlotNumber
            m = modof(st.args[2], ssa, slots)
            m === nothing ? delete!(slots, st.args[1].id) : (slots[st.args[1].id] = m)
        end
        m = modof(st, ssa, slots)
        m !== nothing ? (ssa[i] = m) : walk_code!(w, from, st, ssa, slots, i)
    end
end

# Walk the package as it was at world age `world`.
function walk(world::Integer)
    w = Walk(Set(submodules(MC)), Dict{Tuple{Module,Symbol},Set{Module}}(), 0, Method[])
    Base.visit(Core.methodtable) do meth
        meth.module in w.mods && meth.primary_world <= world && walk_method!(w, meth)
    end
    foreach(m -> walk_bindings!(w, m), w.mods)
    return w
end

door(owner::Module, n::Symbol) = Base.ispublic(owner, n)

# `"Owner.name <- Reaching"` for every reach of a name its owner neither exports nor declares `public` (`doors = false`),
# or for every reach of one it does (`doors = true`).
reach_pairs(w::Walk; doors::Bool) = Set("$(nameof(owner)).$n <- $(nameof(user))"
                                        for ((owner, n), users) in w.reaches if door(owner, n) == doors for user in users)

end # module PackageDoors

@testset "Package doors" begin
    if VERSION < v"1.12"
        @info "Package doors: skipped, the walk needs Core.methodtable (Julia 1.12 or later); this is Julia $VERSION"
    else
        # `runtests.jl` records the world age right after `using MicroscopeControl`; run alone, the file walks what is loaded.
        w = PackageDoors.walk(@isdefined(PACKAGE_WORLD) ? PACKAGE_WORLD : Base.get_world_counter())
        crossings = PackageDoors.reach_pairs(w; doors = false)
        # Each of these is a name a package module takes from another's insides: export it or declare it `public` in
        # the module that owns it, with a docstring that says what it promises a driver author.
        @test sort!(collect(setdiff(crossings, PackageDoors.EXPECTED_CROSSINGS))) == String[]
        # An expected pair nobody reaches any more is stale: drop it from `EXPECTED_CROSSINGS`.
        @test sort!(collect(setdiff(PackageDoors.EXPECTED_CROSSINGS, crossings))) == String[]
        # Code that cannot be read is not checked: only the generated wrappers of libnidaqmx.jl may be unreadable.
        @test sort!(["$(m.module).$(m.name) at $(m.file):$(m.line)" for m in w.unreadable
                     if basename(string(m.file)) != "libnidaqmx.jl"]) == String[]
        # The walk saw the package: enough methods, and a door that a driver is known to use.
        @test w.methods >= PackageDoors.MIN_METHODS_WALKED
        @test "StageInterface.export_position <- PI" in PackageDoors.reach_pairs(w; doors = true)
    end
end

@testset "Renamed helpers keep their old names" begin
    SI = MicroscopeControl.HardwareInterfaces.StageInterface
    LI = MicroscopeControl.HardwareInterfaces.LightSourceInterface
    @test SI._export_position === SI.export_position
    @test LI._power_settings === LI.power_settings
end
