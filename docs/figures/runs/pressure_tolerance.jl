# Data for the loose tolerance: the same 128-disk run with `pressure_tolerance = 1e-2`.
# The default tolerance is the default run, `data/default_run.csv`.
#
#   julia --project=. docs/figures/runs/pressure_tolerance.jl

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

packing = pack(particles_count = 128, seed = 1, pressure_tolerance = 1e-2)
path = write_trace(joinpath(DATA_ROOT, "pressure_tolerance_1e-2.csv"), packing)

println("steps    = ", packing.steps)
println("pressure = ", packing.pressure)
println("wrote    = ", path)
