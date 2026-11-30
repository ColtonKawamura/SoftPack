# Data for the default 128-disk run: the pressure, packing-fraction, residual and kinetic
# energy histories the pages about FIRE, the force criterion, the target and the tolerance
# all show.
#
#   julia --project=. docs/figures/runs/default_run.jl
#
# Writes docs/figures/data/default_run.csv and prints the numbers the captions quote.

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

packing = pack(particles_count = 128, seed = 1)
path = write_trace(joinpath(DATA_ROOT, "default_run.csv"), packing)

println("converged        = ", packing.converged)
println("steps            = ", packing.steps)
println("packing fraction = ", packing.packing_fraction)
println("pressure         = ", packing.pressure)
println("residual         = ", packing.force_residual)
println("wrote            = ", path)
