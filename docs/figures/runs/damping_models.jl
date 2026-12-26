# Data for the three damping models on the default run (256 disks), at their defaults.
#
#   julia --project=. docs/figures/runs/damping_models.jl

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

for (name, damping_model) in (("contact_damping", ContactDamping()),
                              ("viscous_rate", ViscousRate()),
                              ("relative_velocity", RelativeVelocityDamping()))
    packing = pack(seed = 1,
                   algorithm = DampedDynamics(damping_model = damping_model),
                   steps_number_max = 600_000, failure_action = :warn)
    path = write_trace(joinpath(DATA_ROOT, "damping_$(name).csv"), packing)
    println(rpad(name, 18), " steps = ", packing.steps_number, "  converged = ",
            packing.converged, "  -> ", path)
end
