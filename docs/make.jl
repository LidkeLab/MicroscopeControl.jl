using MicroscopeControl
using Documenter

DocMeta.setdocmeta!(MicroscopeControl, :DocTestSetup, :(using MicroscopeControl); recursive=true)

# The API pages split each module's docstrings in two. A docstring whose object is public in MicroscopeControl
# (exported, or declared `public`) goes in the device's own section; every other one goes in the page's
# "Internals" section, for driver authors. Documenter evaluates an `@autodocs` block's `Filter` in `Main`, where
# these are defined.
const MC_PUBLIC_OBJECTS = Any[getfield(MicroscopeControl, n) for n in names(MicroscopeControl)
                              if isdefined(MicroscopeControl, n)]
mc_public(obj) = any(o -> o === obj, MC_PUBLIC_OBJECTS)
mc_internal(obj) = !mc_public(obj)
# The agent layer is a public submodule: its own public names (exported, or declared `public` in it) are named on
# its page by `@docs` blocks, and its "Internals" section takes every other docstring.
const AGENT_PUBLIC_OBJECTS = Any[getfield(MicroscopeControl.Agent, n) for n in names(MicroscopeControl.Agent)
                                 if isdefined(MicroscopeControl.Agent, n)]
agent_internal(obj) = !any(o -> o === obj, AGENT_PUBLIC_OBJECTS)
# NIDAQmx, a public submodule too: the Julia layer's names (exported from it, or declared `public` there) and the
# `read`/`write` methods it adds go in its page's main section; every other docstring in its "Internals".
const NIDAQMX_PUBLIC_OBJECTS = Any[getfield(MicroscopeControl.NIDAQmx, n) for n in names(MicroscopeControl.NIDAQmx)
                                   if isdefined(MicroscopeControl.NIDAQmx, n)]
nidaqmx_public(obj) = obj === Base.read || obj === Base.write || any(o -> o === obj, NIDAQMX_PUBLIC_OBJECTS)

doc = makedocs(;
    modules=[MicroscopeControl],
    authors="klidke@unm.edu",
    sitename="MicroscopeControl.jl",
    format=Documenter.HTML(;
        canonical="https://LidkeLab.github.io/MicroscopeControl.jl",
        edit_link="main",
        assets=String[],
        size_threshold_warn=400 * 1024,
        # the search index grew past Documenter's default warning size (500 KiB) with the Prior stage drivers' docstrings
        search_size_threshold_warn=700 * 1024,
        size_threshold=800 * 1024,
    ),
    pages=[
        "Home" => "index.md",
        "Quick start" => "quickstart.md",
        "Image layout" => "conventions.md",
        "API reference" => [
            "Instruments and saving" => "api/instrument.md",
            "Cameras" => "api/cameras.md",
            "Stages" => "api/stages.md",
            "Light sources" => "api/lightsources.md",
            "DAQ and FPGA boards" => "api/daq.md",
            "NI-DAQmx" => "api/nidaqmx.md",
            "Attenuators" => "api/attenuators.md",
            "Spatial light modulators" => "api/slm.md",
            "Triggerscope" => "api/triggerscope.md",
            "Beam steering" => "api/beam_steering.md",
            "Instrument agent: commands" => "api/agent.md",
            "Index" => "api/index.md",
        ],
    ],
    debug=true,   # return the built document, for the coverage check below
)

# Every docstring of every submodule must be on a page. Documenter's own missing-docstring check compares one
# module's signatures per documented name, so it can miss a docstring of a name documented in several modules
# (`initialize`, `getdata`, ...). This check compares the docstrings the built pages actually contain with every
# docstring the package holds, before anything is deployed.
function submodules(m::Module, acc=Set{Module}([m]))
    for n in names(m; all=true)
        isdefined(m, n) || continue
        v = getfield(m, n)
        if v isa Module && v !== m && parentmodule(v) === m && !(v in acc)
            push!(acc, v)
            submodules(v, acc)
        end
    end
    return acc
end
function rendered!(acc, node)
    node.element isa Documenter.DocsNode && foreach(d -> push!(acc, d), node.element.results)
    foreach(child -> rendered!(acc, child), node.children)
    return acc
end
# Two source pages that build to the same HTML file (`api/cameras.md` and `api/cameras/index.md`, say) would both
# count below while the second write replaces the first, so require distinct outputs first.
let outputs = [replace(page, r"(^|/)index\.md$" => "", r"\.md$" => "") for page in keys(doc.blueprint.pages)]
    clashes = [o for o in unique(outputs) if count(==(o), outputs) > 1]
    isempty(clashes) || error("source pages that build to the same HTML file: " * join(clashes, ", "))
end
let shown = Base.IdSet{Base.Docs.DocStr}()
    foreach(page -> rendered!(shown, page.mdast), values(doc.blueprint.pages))
    left = ["$mod: $binding $sig" for mod in submodules(MicroscopeControl)
            for (binding, multidoc) in Base.Docs.meta(mod) for (sig, docstr) in multidoc.docs if !(docstr in shown)]
    isempty(left) || error("docstrings on no page of the manual (add their module to an @autodocs block, or " *
                           "name them in a @docs block):\n  " * join(left, "\n  "))
    @info "Coverage check: all $(length(shown)) docstrings on the built pages; none of the package's is missing."
end

deploydocs(;
    repo="github.com/LidkeLab/MicroscopeControl.jl",
    devbranch="main",
)
