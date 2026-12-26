# Data for the kinetic-energy and Leiden-acceleration criteria on the default run (256
# disks). The force criterion is the default run, `data/default_run.csv`.
#
#   julia --project=. docs/figures/runs/criteria.jl

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

packing = pack(seed = 1, convergence_criteria = KineticEnergy(1e-8))
println("kinetic    steps = ", packing.steps_number, "  converged = ", packing.converged)
write_trace(joinpath(DATA_ROOT, "criterion_kinetic.csv"), packing)

packing = pack(seed = 1, convergence_criteria = LeidenAcceleration(1e-10))
println("leiden     steps = ", packing.steps_number, "  converged = ", packing.converged)
write_trace(joinpath(DATA_ROOT, "criterion_leiden.csv"), packing)
