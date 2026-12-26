# Data for the default run (256 disks) under `DampedDynamics()` at its defaults.
#
#   julia --project=. docs/figures/runs/damped_default.jl
#
# Writes docs/figures/data/damped_default.csv.

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

packing = pack(seed = 1, algorithm = DampedDynamics(),
               steps_number_max = 2_000_000, failure_action = :warn)
path = write_trace(joinpath(DATA_ROOT, "damped_default.csv"), packing)

println("converged = ", packing.converged, "  stop = ", packing.stop_reason)
println("steps     = ", packing.steps_number)
println("pressure  = ", packing.pressure)
println("wrote     = ", path)
