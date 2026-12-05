# Data for the three damping models on the default run (256 disks), at their defaults.
#
#   julia --project=. docs/figures/runs/damping_models.jl

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

for (name, damping) in (("contact_damping", ContactDamping()),
                        ("viscous_rate", ViscousRate()),
                        ("relative_velocity", RelativeVelocityDamping()))
    packing = pack(seed = 1,
                   algorithm = DampedDynamics(damping = damping),
                   steps_max = 600_000, failure_action = :warn)
    path = write_trace(joinpath(DATA_ROOT, "damping_$(name).csv"), packing)
    println(rpad(name, 18), " steps = ", packing.steps, "  converged = ", packing.converged,
            "  -> ", path)
end
