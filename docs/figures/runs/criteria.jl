# Data for the kinetic-energy and Leiden-acceleration criteria on the same 128-disk run.
# The force criterion is the default run, `data/default_run.csv`.
#
#   julia --project=. docs/figures/runs/criteria.jl

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

packing = pack(particles_count = 128, seed = 1, convergence = KineticEnergy(1e-8))
println("kinetic    steps = ", packing.steps, "  converged = ", packing.converged)
write_trace(joinpath(DATA_ROOT, "criterion_kinetic.csv"), packing)

packing = pack(particles_count = 128, seed = 1, convergence = LeidenAcceleration(1e-10))
println("leiden     steps = ", packing.steps, "  converged = ", packing.converged)
write_trace(joinpath(DATA_ROOT, "criterion_leiden.csv"), packing)
