# Exercise every exported entry point and every legal combination of the pack() options.
# One CSV row per attempt: section, name, status, detail, seconds.
using SoftPack, Printf

const SCRIPT_DIRECTORY = @__DIR__
const OUTPUT_PATH = joinpath(SCRIPT_DIRECTORY, "coverage.csv")
open(OUTPUT_PATH, "w") do io
    println(io, "section,name,status,detail,seconds")
end

const ROWS_NUMBER = Ref(0)
const FAILURES = String[]

function write_csv_row(section, name, status, detail, seconds)
    csv_line = join((section, name, status, replace(detail, "," => ";"),
                     @sprintf("%.2f", seconds)), ",")
    open(io -> println(io, csv_line), OUTPUT_PATH, "a")
    ROWS_NUMBER[] += 1
end

function run_attempt(section, name, options; expect_error::Bool = false)
    time_started = time()
    status, detail = "ok", ""
    try
        packing = pack(; options...)
        detail =
            @sprintf("phi=%.4f z=%.4f conv=%s steps=%d", packing.fraction_packing,
                     packing.contacts_number_per_particle, packing.converged,
                     packing.steps_number)
        expect_error && (status = "UNEXPECTED-OK")
    catch exception
        message = replace(sprint(showerror, exception), "\n" => " ")[1:min(end, 220)]
        if expect_error
            status, detail = "refused", message
        else
            status, detail = "error", message
            push!(FAILURES, "$section | $name | $message")
        end
    end
    write_csv_row(section, name, status, detail, time() - time_started)
    status == "error" && println("  FAIL ", section, " / ", name, ": ", detail)
    return nothing
end

const OPTIONS_BASE = (dimension = 2, particles_number = 32, target = Pressure(1e-3),
                      convergence_criteria = RelativeForce(tolerance_force = 1e-3),
                      tolerance_pressure = 0.05, steps_number_max = 80_000,
                      failure_action = :warn)

build_options(; options_extra...) = (; OPTIONS_BASE..., options_extra...)

println("section 1: every exported name")
packing = pack()
packing_small = pack(particles_number = 32)
write_csv_row("api", "compute_pressure_contact", "ok",
              string(compute_pressure_contact(packing_small)), 0.0)
write_csv_row("api", "compute_force_normal_mean", "ok",
              string(compute_force_normal_mean(packing_small)), 0.0)
write_csv_row("api", "is_converged", "ok", string(is_converged(packing_small)), 0.0)
write_csv_row("api", "build_run_state", "ok",
              "RunState of $(length(build_run_state(packing_small).positions)) particles",
              0.0)
state = build_run_state(packing_small)
@assert state isa RunState && length(state.positions) == 32
for rattlers_criteria in (ContactCount(), ContactCount(use_cone_test = false), TwoContact(),
                          ForceFloor(floor_force = 1e-3), Unresolved(floor_force = 1e-6),
                          packing -> falses(length(packing.diameters)))
    is_rattler = find_rattlers(packing_small, rattlers_criteria)
    @assert is_rattler isa BitVector && length(is_rattler) == 32
    write_csv_row(
        "api",
        "find_rattlers " *
        "$(rattlers_criteria isa Function ? "custom" : nameof(typeof(rattlers_criteria)))",
        "ok", "rattlers=$(sum(is_rattler))", 0.0)
end
@assert packing_small.settings isa PackParameters

mktempdir() do directory
    write_packing(joinpath(directory, "p.h5"), packing_small)
    write_packing(joinpath(directory, "p.csv"), packing_small; format = :csv)
end
write_csv_row("api", "write_packing hdf5 and csv", "ok", "", 0.0)

println("section 2: one factor at a time")
run_attempt("one_factor", "distribution Bidisperse",
            build_options(particles_size_distribution = Bidisperse()))
run_attempt("one_factor", "distribution Monodisperse",
            build_options(particles_size_distribution = Monodisperse()))
run_attempt("one_factor", "distribution UniformPolydisperse",
            build_options(particles_size_distribution = UniformPolydisperse()))
run_attempt("one_factor", "contact Hertzian", build_options(law_contact = Hertzian()))
run_attempt("one_factor", "friction CundallStrack",
            build_options(friction_model = CundallStrack(coefficient_friction = 0.3)))
run_attempt("one_factor", "friction Mindlin",
            build_options(law_contact = Hertzian(),
                          friction_model = Mindlin(coefficient_friction = 0.3)))
run_attempt("one_factor", "mass Density", build_options(mass_rule = Density(density = 1.0)))
run_attempt("one_factor", "boundary Walls", build_options(boundary = Walls()))
run_attempt("one_factor", "boundary Walls no friction",
            build_options(boundary = Walls(has_friction = false)))
run_attempt("one_factor", "initial Dilute",
            build_options(initial_state = Dilute(fraction_packing = 0.2)))
run_attempt("one_factor", "protocol IsotropicCompression",
            build_options(protocol = IsotropicCompression(strain_step = 5e-3)))
run_attempt("one_factor", "convergence LeidenAcceleration",
            build_options(convergence_criteria = LeidenAcceleration(tolerance_acceleration =
                                                                        1e-10)))
run_attempt("one_factor", "convergence KineticEnergy",
            build_options(convergence_criteria = KineticEnergy(tolerance_energy = 1e-6)))
run_attempt("one_factor", "convergence RestartTest",
            build_options(convergence_criteria = RestartTest()))
run_attempt("one_factor", "convergence custom",
            build_options(convergence_criteria = state -> state.index_step >= 10_000))
run_attempt("one_factor", "timestep CollisionTime",
            build_options(timestep = CollisionTime(fraction_collision_time = 0.1)))
run_attempt("one_factor", "timestep number", build_options(timestep = 0.02))
run_attempt("one_factor", "rattlers ContactCount cone off",
            build_options(rattlers_criteria = ContactCount(use_cone_test = false)))
run_attempt("one_factor", "rattlers TwoContact",
            build_options(rattlers_criteria = TwoContact()))
run_attempt("one_factor", "rattlers ForceFloor",
            build_options(rattlers_criteria = ForceFloor(floor_force = 1e-3)))
run_attempt("one_factor", "rattlers Unresolved",
            build_options(rattlers_criteria = Unresolved(floor_force = 1e-6)))
run_attempt("one_factor", "rattlers custom",
            build_options(rattlers_criteria = packing -> falses(length(packing.diameters))))
run_attempt("one_factor", "algorithm FIRE explicit", build_options(algorithm = FIRE()))
run_attempt("one_factor", "algorithm DD", build_options(algorithm = DampedDynamics()))
run_attempt("one_factor", "seed 7", build_options(seed = 7))

println("section 3: physics cross product")
contact_cases =
    [("Hookean", Hookean(),
      [("none", nothing), ("CundallStrack", CundallStrack(coefficient_friction = 0.3))]),
     ("Hertzian", Hertzian(),
      [("none", nothing), ("CundallStrack", CundallStrack(coefficient_friction = 0.3)),
       ("Mindlin", Mindlin(coefficient_friction = 0.3))])]
for (contact_name, law_contact, friction_cases) in contact_cases,
    (friction_name, friction_model) in friction_cases,
    mass_rule in (EqualMass(), Density(density = 1.0)),
    boundary in (Periodic(), Walls(), Walls(has_friction = false)),
    dimension in (2, 3)
    run_attempt("physics",
                "D$dimension $contact_name $friction_name $(nameof(typeof(mass_rule))) " *
                "$(nameof(typeof(boundary)))",
                build_options(dimension = dimension,
                              particles_number = dimension == 2 ? 32 : 64,
                              law_contact = law_contact, friction_model = friction_model,
                              mass_rule = mass_rule, boundary = boundary))
end

println("section 4: algorithm cross product")
algorithm_cases = [("FIRE", FIRE()),
                   ("DD-centered", DampedDynamics(integrator = :centered_velocity_verlet)),
                   ("DD-lagged", DampedDynamics(integrator = :lagged_velocity_verlet)),
                   ("DD-euler", DampedDynamics(integrator = :semi_implicit_euler))]
damping_cases = [("none", nothing), ("ContactDamping", ContactDamping()),
                 ("ViscousRate", ViscousRate()),
                 ("RelativeVelocityDamping", RelativeVelocityDamping())]
drag_cases = [("none", nothing),
              ("always", StokesDrag(rate_drag_velocity = 1.0, active_during = :always)),
              ("compression",
               StokesDrag(rate_drag_velocity = 1.0, active_during = :compression))]
for (algorithm_name, algorithm) in algorithm_cases,
    (damping_name, damping_model) in damping_cases, (drag_name, drag_model) in drag_cases,
    friction_model in (nothing, CundallStrack(coefficient_friction = 0.3))
    algorithm_damped = algorithm isa FIRE ?
        FIRE(damping_model = damping_model, drag_model = drag_model) :
        DampedDynamics(integrator = algorithm.integrator, damping_model = damping_model,
                       drag_model = drag_model)
    run_attempt("algorithm",
                "$algorithm_name damping=$damping_name drag=$drag_name " *
                "friction=$(friction_model === nothing ? "off" : "on")",
                build_options(algorithm = algorithm_damped, friction_model = friction_model,
                              steps_number_max = 60_000))
end

println("section 5: convergence cross product")
criteria_cases =
    [("RelativeForce", RelativeForce(tolerance_force = 1e-3)),
     ("LeidenAcceleration", LeidenAcceleration(tolerance_acceleration = 1e-10)),
     ("KineticEnergy", KineticEnergy(tolerance_energy = 1e-6)),
     ("RestartTest", RestartTest()), ("custom", state -> state.index_step >= 10_000)]
for (criteria_name, convergence_criteria) in criteria_cases,
    (algorithm_name, algorithm) in algorithm_cases
    run_attempt("convergence", "$criteria_name $algorithm_name",
                build_options(convergence_criteria = convergence_criteria,
                              algorithm = algorithm))
end

println("section 6: rattlers cross product")
for rattlers_criteria in (ContactCount(), ContactCount(use_cone_test = false), TwoContact(),
                          ForceFloor(floor_force = 1e-3), Unresolved(floor_force = 1e-6)),
    (friction_name, friction_model) in (("off", nothing),
                                        ("on", CundallStrack(coefficient_friction = 0.3)))
    run_attempt("rattlers", "$(nameof(typeof(rattlers_criteria))) friction=$friction_name",
                build_options(rattlers_criteria = rattlers_criteria,
                              friction_model = friction_model))
end

println("section 7: output matrix")
mktempdir() do directory
    packing_base = pack(; build_options()...)
    index_file = 0
    for format in (:hdf5, :csv),
        compression in (nothing, :gzip, (:gzip, 1), (:gzip, 9)),
        rattlers_file in (false, true),
        overwrite in (false, true)
        format === :csv && compression !== nothing && continue
        index_file += 1
        path = joinpath(directory, "out$(index_file).$(format === :csv ? "csv" : "h5")")
        name =
            "format=$format compression=$compression rattlers_file=$rattlers_file " *
            "overwrite=$overwrite"
        time_started = time()
        status, detail = "ok", ""
        try
            overwrite && write_packing(path, packing_base; format = format,
                                       rattlers_file = rattlers_file)
            write_packing(path, packing_base; format = format, compression = compression,
                          rattlers_file = rattlers_file, overwrite = overwrite)
            if rattlers_file
                path_rattlers_file = SoftPack.build_path_rattlers_file(path)
                format === :hdf5 && !isfile(path_rattlers_file) &&
                    error("the rattlers file was not written")
            end
        catch exception
            status = "error"
            detail = replace(sprint(showerror, exception), "\n" => " ")[1:min(end, 220)]
            push!(FAILURES, "output | $name | $detail")
            println("  FAIL output / ", name, ": ", detail)
        end
        write_csv_row("output", name, status, detail, time() - time_started)
    end
end

println("section 8: recording matrix")
mktempdir() do directory
    restart_path = joinpath(directory, "restart.h5")
    movie_path = joinpath(directory, "movie.mp4")
    run_attempt("recording", "restart_file",
                build_options(restart_file = RestartFile(restart_path; every = 2000)))
    run_attempt("recording", "snapshots",
                build_options(snapshots = Snapshots(every = 2000)))
    run_attempt("recording", "movie",
                build_options(movie = Movie(movie_path; every = 4000, size_pixels = 160)))
    run_attempt("recording", "all three",
                build_options(restart_file = RestartFile(restart_path; every = 2000),
                              snapshots = Snapshots(every = 2000),
                              movie = Movie(movie_path; every = 4000, size_pixels = 160)))
    if isfile(restart_path)
        run_attempt("recording", "restart_packing continuation",
                    (restart_packing = restart_path, steps_number_max = 200_000))
        run_attempt("recording", "restart rejects a physics change",
                    (restart_packing = restart_path,
                     friction_model = CundallStrack(coefficient_friction = 0.3));
                    expect_error = true)
    else
        push!(FAILURES, "recording | restart file was not written")
    end
end

println("section 9: restart round trips")
mktempdir() do directory
    for friction_model in (nothing, CundallStrack(coefficient_friction = 0.3)),
        boundary in (Periodic(), Walls()),
        algorithm in (FIRE(), DampedDynamics())
        path = joinpath(directory, "rt.h5")
        packing_first_run = try
            pack(; build_options(restart_file = RestartFile(path; every = 10),
                                 steps_number_max = 300, friction_model = friction_model,
                                 boundary = boundary, algorithm = algorithm)...)
        catch exception
            push!(FAILURES,
                  "restart | first run $(nameof(typeof(algorithm))) " *
                  "$(nameof(typeof(boundary))) | " *
                  replace(sprint(showerror, exception), "\n" => " "))
            nothing
        end
        packing_first_run === nothing && continue
        run_attempt("restart",
                    "continue $(nameof(typeof(algorithm))) $(nameof(typeof(boundary))) " *
                    "friction=$(friction_model === nothing ? "off" : "on")",
                    (restart_packing = path, steps_number_max = 200_000))
    end
end

println("section 10: refusals")
run_attempt("refusal", "dimension 4", build_options(dimension = 4); expect_error = true)
run_attempt("refusal", "one particle", build_options(particles_number = 1);
            expect_error = true)
run_attempt("refusal", "Mindlin with Hookean", build_options(friction_model = Mindlin());
            expect_error = true)
run_attempt("refusal", "unknown integrator",
            build_options(algorithm = DampedDynamics(integrator = :nope));
            expect_error = true)
run_attempt("refusal", "negative stiffness",
            build_options(law_contact = Hookean(stiffness = -1.0)); expect_error = true)
run_attempt("refusal", "steps_number_max 0", build_options(steps_number_max = 0);
            expect_error = true)
run_attempt("refusal", "failure_action bad", build_options(failure_action = :boom);
            expect_error = true)
run_attempt("refusal", "negative tolerance",
            build_options(convergence_criteria = RelativeForce(tolerance_force = -1.0));
            expect_error = true)
run_attempt("refusal", "bad drag during",
            build_options(algorithm = DampedDynamics(drag_model = StokesDrag(
                                                         rate_drag_velocity = 1.0,
                                                         active_during = :nope)));
            expect_error = true)
run_attempt("refusal", "limit_coulomb total",
            build_options(algorithm = DampedDynamics(damping_model = ContactDamping(
                                                         limit_coulomb = :total)));
            expect_error = true)
run_attempt("refusal", "negative rattler floor",
            build_options(rattlers_criteria = ForceFloor(floor_force = -1.0));
            expect_error = true)

println()
println("attempts: ", ROWS_NUMBER[])
println("failures: ", length(FAILURES))
for failure in FAILURES
    println("  ", failure)
end
