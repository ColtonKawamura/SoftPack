# SoftPack benchmark sweep. Run with
#     julia --project=. benchmarks/bench.jl
# from the repository root; it appends one CSV line per run to bench.csv and prints the
# same line. The table in results.md was built from such a file.
using SoftPack, Printf

const OUTPUT_PATH = joinpath(@__DIR__, "bench.csv")
open(OUTPUT_PATH, "w") do io
    println(io, "group,dimension,particles_number,pressure_target,friction_model," *
                "law_contact,algorithm,tolerance_force,seed,converged,status,seconds," *
                "steps_number,compressions_number_accepted,compressions_number_rejected," *
                "fraction_packing,contacts_number_per_particle,rattlers_number,pressure")
end

function run_benchmark(group; dimension = 2, particles_number = 256, pressure_target = 1e-4,
                       friction_label = "none", contact_label = "Hookean",
                       algorithm_label = "FIRE", tolerance_force = 1e-8, seed = 1,
                       options...)
    print(group, " ", particles_number, " ", friction_label, " ", algorithm_label, " ... ")
    time_started = time()
    packing = try
        pack(; dimension = dimension, particles_number = particles_number,
             target = Pressure(pressure_target), seed = seed, options...)
    catch exception
        println("FAILED: ", sprint(showerror, exception)[1:min(end, 200)])
        return
    end
    seconds = time() - time_started
    csv_line = join(Any[group, dimension, particles_number, pressure_target, friction_label,
                        contact_label, algorithm_label, tolerance_force, seed,
                        packing.converged, packing.stop_reason, @sprintf("%.3f", seconds),
                        packing.steps_number, packing.compressions_number_accepted,
                        packing.compressions_number_rejected,
                        @sprintf("%.5f", packing.fraction_packing),
                        @sprintf("%.4f", packing.contacts_number_per_particle),
                        sum(packing.is_rattler), @sprintf("%.4e", packing.pressure)],
                    ",")
    open(io -> println(io, csv_line), OUTPUT_PATH, "a")
    println(csv_line)
    flush(stdout)
    return packing
end

pack(particles_number = 32)   # compile

for particles_number in (256, 1024, 4096)
    run_benchmark("scaling"; particles_number = particles_number)
end
for particles_number in (512, 4096)
    run_benchmark("scaling3d"; dimension = 3, particles_number = particles_number)
end
for pressure_target in (1e-2, 1e-3, 1e-4, 1e-5), seed in 1:3
    run_benchmark("pressure"; pressure_target = pressure_target, seed = seed)
end
for coefficient_friction in (0.1, 0.3, 0.5)
    run_benchmark("friction"; friction_label = "CundallStrack($coefficient_friction)",
                  friction_model = CundallStrack(coefficient_friction =
                                                     coefficient_friction))
end
run_benchmark("hertzian"; contact_label = "Hertzian", law_contact = Hertzian())
run_benchmark("hertzian_mindlin"; particles_number = 128, contact_label = "Hertzian",
              friction_label = "Mindlin", law_contact = Hertzian(),
              friction_model = Mindlin(ratio_poisson = 0.0))
run_benchmark("walls"; boundary = Walls())
run_benchmark("walls_frictionless"; boundary = Walls(has_friction = false),
              friction_model = CundallStrack(coefficient_friction = 0.3))
run_benchmark("density"; mass_rule = Density(1.0))
for tolerance_force in (1e-4, 1e-6), seed in 1:2
    run_benchmark("tolerance"; tolerance_force = tolerance_force, seed = seed,
                  convergence_criteria = RelativeForce(tolerance_force = tolerance_force))
end
# damped dynamics, the slow path (see results.md)
run_benchmark("damped_dynamics"; particles_number = 32, algorithm_label = "DampedDynamics",
              tolerance_force = 1e-4,
              algorithm = DampedDynamics(drag_model = StokesDrag(rate_drag_velocity = 1.0,
                                                                 active_during =
                                                                     :compression)),
              convergence_criteria = RelativeForce(tolerance_force = 1e-4),
              steps_number_max = 500_000)
run_benchmark(
    "damped_dynamics_friction"; particles_number = 32,
    friction_label = "CundallStrack(0.3)", algorithm_label = "DampedDynamics",
    tolerance_force = 1e-3, friction_model = CundallStrack(coefficient_friction = 0.3),
    algorithm = DampedDynamics(drag_model = StokesDrag(rate_drag_velocity = 1.0,
                                                       active_during = :compression)),
    convergence_criteria = RelativeForce(tolerance_force = 1e-3),
    steps_number_max = 500_000)
