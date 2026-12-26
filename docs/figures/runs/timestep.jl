# Data for the fixed-step comparison: the same 128-disk run with a step of 0.05 and 0.5
# collision times (`tau = sqrt(m/k) = 1` in the package's units).
#
#   julia --project=. docs/figures/runs/timestep.jl

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

for (name, timestep) in (("0.05", 0.05), ("0.5", 0.5))
    packing = pack(particles_number = 128, seed = 1, timestep = timestep,
                   steps_number_max = 300_000, failure_action = :warn)
    path = write_trace(joinpath(DATA_ROOT, "timestep_$(name).csv"), packing)
    println(rpad(name, 6), " steps = ", packing.steps_number, "  converged = ",
            packing.converged, "  energy = ",
            isempty(packing.trace) ? NaN : last(packing.trace.energies_kinetic_mean),
            "  -> ", path)
end
