# Data for the three integrators of `DampedDynamics()` on the default run (256 disks).
#
#   julia --project=. docs/figures/runs/integrators.jl

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

for integrator in (:centered_velocity_verlet, :lagged_velocity_verlet, :semi_implicit_euler)
    packing = pack(seed = 1,
                   algorithm = DampedDynamics(integrator = integrator),
                   steps_number_max = 600_000, failure_action = :warn)
    path = write_trace(joinpath(DATA_ROOT, "integrator_$(integrator).csv"), packing)
    println(rpad(String(integrator), 26), " steps = ", packing.steps_number,
            "  converged = ", packing.converged, "  -> ", path)
end
