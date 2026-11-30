# Data for docs/src/pack/options/steps-max.svg: a 128-disk run stopped by the step cap.
#
#   julia --project=. docs/figures/runs/steps_max.jl
#
# Writes docs/figures/data/steps_max.csv and prints what the figure's caption says.

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

packing = pack(particles_count = 128, steps_max = 5000, seed = 1)
path = write_trace(joinpath(DATA_ROOT, "steps_max.csv"), packing)

println("converged = ", packing.converged, "  stop_reason = ", packing.stop_reason)
println("steps      = ", packing.steps)
println("pressure   = ", packing.pressure)
println("residual   = ", packing.force_residual)
println("wrote      = ", path)
