# Remeasure every figure's data, in order, each in its own Julia process.
#
#   julia --project=. docs/figures/run_all.jl
#
# This is the reproduction command in docs/figures/README.md: after it finishes, every CSV
# under docs/figures/data/ was written by a real `pack()` run on this build.

# Every run script that writes a CSV under data/. movies.jl and renders.jl write pictures
# and movies instead, and are run by their own commands (see README.md).
const SCRIPTS = [
    "steps_number_max.jl",
    "default_run.jl",
    "damped_default.jl",
    "tolerance_pressure.jl",
    "damping_models.jl",
    "integrators.jl",
    "drag.jl",
    "timestep.jl",
    "criteria.jl",
    "contact_laws.jl",
    "mass.jl",
]

const REPOSITORY_ROOT = normpath(joinpath(@__DIR__, "..", ".."))

for name in SCRIPTS
    path = joinpath(@__DIR__, "runs", name)
    println("\n=== ", name)
    time_started = time()
    run(`$(Base.julia_cmd()) --project=$(REPOSITORY_ROOT) $(path)`)
    println("--- ", name, " took ", round(time() - time_started, digits = 1), " s")
end

println("\nall data remeasured")
