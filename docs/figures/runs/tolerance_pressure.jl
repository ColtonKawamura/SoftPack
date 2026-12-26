# Data for the loose tolerance: the default run (256 disks) with
# `tolerance_pressure = 1e-2`. The default tolerance is the default run,
# `data/default_run.csv`.
#
#   julia --project=. docs/figures/runs/tolerance_pressure.jl

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

packing = pack(seed = 1, tolerance_pressure = 1e-2)
path = write_trace(joinpath(DATA_ROOT, "tolerance_pressure_1e-2.csv"), packing)

println("steps    = ", packing.steps_number)
println("pressure = ", packing.pressure)
println("wrote    = ", path)
