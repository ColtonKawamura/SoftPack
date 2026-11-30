# Data for the same 128-disk run under `DampedDynamics()` at its defaults.
#
#   julia --project=. docs/figures/runs/damped_default.jl
#
# Writes docs/figures/data/damped_default.csv.

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

packing = pack(particles_count = 128, seed = 1, algorithm = DampedDynamics(),
               steps_max = 2_000_000, failure_action = :warn)
path = write_trace(joinpath(DATA_ROOT, "damped_default.csv"), packing)

println("converged = ", packing.converged, "  stop = ", packing.stop_reason)
println("steps     = ", packing.steps)
println("pressure  = ", packing.pressure)
println("wrote     = ", path)
