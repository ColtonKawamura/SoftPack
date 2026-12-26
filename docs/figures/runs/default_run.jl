# Data for the default run (256 disks, seed 1, every setting at its default): the pressure,
# packing-fraction, residual and kinetic energy histories the pages about FIRE, the force
# criterion, the target and the tolerance all show. The packing fraction it ends at is the
# 0.8387 the pages quote.
#
#   julia --project=. docs/figures/runs/default_run.jl
#
# Writes docs/figures/data/default_run.csv and prints the numbers the captions quote.

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

packing = pack(seed = 1)  # every setting at its default: 256 disks
path = write_trace(joinpath(DATA_ROOT, "default_run.csv"), packing)

println("converged        = ", packing.converged)
println("steps            = ", packing.steps_number)
println("packing fraction = ", packing.fraction_packing)
println("pressure         = ", packing.pressure)
println("residual         = ", packing.force_residual)
println("wrote            = ", path)
