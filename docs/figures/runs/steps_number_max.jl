# Data for docs/src/pack/options/steps-number-max.svg: a 128-disk run stopped by the step cap.
#
#   julia --project=. docs/figures/runs/steps_number_max.jl
#
# Writes docs/figures/data/steps_number_max.csv and prints what the figure's caption says.

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

packing = pack(particles_number = 128, steps_number_max = 5000, seed = 1)
path = write_trace(joinpath(DATA_ROOT, "steps_number_max.csv"), packing)

println("converged = ", packing.converged, "  stop_reason = ", packing.stop_reason)
println("steps      = ", packing.steps_number)
println("pressure   = ", packing.pressure)
println("residual   = ", packing.force_residual)
println("wrote      = ", path)
