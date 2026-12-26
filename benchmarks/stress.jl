# Stress test for pack(): wide parameter combinations and large packings.
#
# Usage: julia --project=. benchmarks/stress.jl <section> [more sections...]
#
# Sections:
#   corners   - extreme values of every single setting at N = 32 (fast, finds crashes)
#   physics   - cross products of law, friction, mass, boundary, distribution at N = 64/128
#   targets   - pressure and tolerance sweeps at N = 256
#   large2d   - 2D scaling to N = 65536
#   large3d   - 3D scaling to N = 16384
#   record    - output, snapshots, movie and restart round trips
#   all       - every section above except large2d/large3d
#
# One CSV row per attempt, appended as soon as the attempt ends, so a killed process keeps
# every finished row: section, name, status, detail, seconds, fraction_packing,
# contacts_number_per_particle, pressure, force_residual, steps_number
#
# status is one of: ok, nonconverged, invalid, error, unexpected-ok, refused.
# "invalid" means pack() returned but the result fails a physical sanity check
# (non-finite numbers, packing fraction out of range, pressure outside the band
# while converged = true).

using SoftPack, Printf, Dates

const SCRIPT_DIRECTORY = @__DIR__
const OUTPUT_PATH = get(ENV, "STRESS_CSV", joinpath(SCRIPT_DIRECTORY, "stress.csv"))
if !isfile(OUTPUT_PATH)
    open(io -> println(io,
                       "section,name,status,detail,seconds,fraction_packing," *
                       "contacts_number_per_particle,pressure,force_residual," *
                       "steps_number"),
         OUTPUT_PATH, "w")
end
const FAILURES = String[]

function write_csv_row(section, name, status, detail, seconds; packing = nothing)
    if packing === nothing
        packing_fields = ",,,,"
    else
        packing_fields =
            @sprintf("%.6g,%.6g,%.6g,%.3g,%d", packing.fraction_packing,
                     packing.contacts_number_per_particle, packing.pressure,
                     packing.force_residual, packing.steps_number)
    end
    csv_line = join((section, name, status, replace(detail, "," => ";"),
                     @sprintf("%.2f", seconds), packing_fields),
                    ",")
    open(io -> println(io, csv_line), OUTPUT_PATH, "a")
    return nothing
end

"""
    find_packing_issues(packing, options) -> Vector{String}

Checks a returned packing for non-finite numbers, an impossible packing fraction
and a converged flag that contradicts the pressure band. Empty means clean.
"""
function find_packing_issues(packing, options)
    issues = String[]
    all(isfinite, packing.positions) || push!(issues, "non-finite positions")
    all(isfinite, packing.forces) || push!(issues, "non-finite forces")
    isfinite(packing.pressure) || push!(issues, "non-finite pressure")
    isfinite(packing.fraction_packing) || push!(issues, "non-finite packing fraction")
    isfinite(packing.contacts_number_per_particle) ||
        push!(issues, "non-finite contact number")
    # The residual divides by the scale the convergence test uses, so it is finite for every
    # run.
    (isfinite(packing.force_residual) || isempty(packing.contacts_table.particles_first)) ||
        push!(issues, "non-finite force residual")
    if isfinite(packing.fraction_packing) && !(0 < packing.fraction_packing < 1.5)
        push!(issues, "packing fraction $(packing.fraction_packing)")
    end
    pressure_target = packing.settings.target.pressure_target
    pressure_band = packing.settings.tolerance_pressure * pressure_target
    if packing.converged &&
       abs(packing.pressure - pressure_target) > pressure_band * (1 + 1e-9)
        push!(issues, "converged but P = $(packing.pressure) outside the band")
    end
    if isfinite(packing.pressure) && packing.pressure < 0
        push!(issues, "negative pressure")
    end
    if any(isnan, packing.diameters) || any(isnan, packing.masses)
        push!(issues, "non-finite diameters or masses")
    end
    return issues
end

function run_attempt(section, name, options; outcome_expected = :ok)
    println("START ", section, " / ", name)
    flush(stdout)
    time_started = time()
    status, detail, packing = "ok", "", nothing
    try
        packing = pack(; options...)
        issues = find_packing_issues(packing, options)
        if !isempty(issues)
            status, detail = "invalid", join(issues, "; ")
        elseif !packing.converged
            status = "nonconverged"
            detail = @sprintf("stop=%s P=%.3g steps=%d", packing.stop_reason,
                              packing.pressure, packing.steps_number)
        end
        if outcome_expected === :error
            status, detail =
                "unexpected-ok",
                @sprintf("phi=%.4f z=%.4f", packing.fraction_packing,
                         packing.contacts_number_per_particle)
        end
    catch exception
        message = replace(sprint(showerror, exception), "\n" => " ")
        message = message[1:min(end, 260)]
        if outcome_expected === :error
            if exception isa SoftPack.PackingError
                status, detail = "refused", message
            else
                status, detail = "error", message
                push!(FAILURES, "$section | $name | $message")
            end
        else
            status, detail = "error", message
            push!(FAILURES, "$section | $name | $message")
        end
    end
    seconds = time() - time_started
    write_csv_row(section, name, status, detail, seconds; packing = packing)
    if status in ("error", "invalid", "unexpected-ok")
        println("  FAIL ", section, " / ", name, ": ", status, " ", detail)
    elseif status == "nonconverged"
        println("  NONCONV ", section, " / ", name, ": ", detail)
    end
    return nothing
end

const OPTIONS_BASE = (dimension = 2, particles_number = 32, target = Pressure(1e-3),
                      convergence_criteria = RelativeForce(tolerance_force = 1e-3),
                      tolerance_pressure = 0.05, steps_number_max = 80_000,
                      failure_action = :warn)

build_options(; options_extra...) = (; OPTIONS_BASE..., options_extra...)

function run_section_corners()
    println("== corners: extreme single-setting values, N = 32 ==")
    results_by_name = Dict{String,Any}()
    # Size distributions and custom diameters
    for (name, options_extra) in [
        ("dist Bidisperse ratio 1.0",
         (particles_size_distribution = Bidisperse(ratio_diameter = 1.0),)),
        ("dist Bidisperse ratio 2.0",
         (particles_size_distribution = Bidisperse(ratio_diameter = 2.0),)),
        ("dist Bidisperse fraction_small 0",
         (particles_size_distribution = Bidisperse(fraction_small = 0.0),)),
        ("dist Bidisperse fraction_small 1",
         (particles_size_distribution = Bidisperse(fraction_small = 1.0),)),
        ("dist Bidisperse diameter_small 0.1",
         (particles_size_distribution = Bidisperse(diameter_small = 0.1),)),
        ("dist Monodisperse", (particles_size_distribution = Monodisperse(),)),
        ("dist UniformPolydisperse spread 0",
         (particles_size_distribution = UniformPolydisperse(spread_diameter = 0.0),)),
        ("dist UniformPolydisperse spread 0.5",
         (particles_size_distribution = UniformPolydisperse(spread_diameter = 0.5),)),
        ("dist UniformPolydisperse spread 0.9",
         (particles_size_distribution = UniformPolydisperse(spread_diameter = 0.9),)),
        ("dist UniformPolydisperse mean 2",
         (particles_size_distribution = UniformPolydisperse(diameter_mean = 2.0),)),
        ("diameters two custom", (particles_diameters = [1.0, 2.0],)),
        ("diameters lognormal 32", (particles_diameters = exp.(0.3 .* randn(32)) .+ 0.5,)),]
        run_attempt("corners", name, build_options(; options_extra...))
    end
    # Contact laws and stiffnesses
    for (name, options_extra) in [
        ("contact Hertzian", (law_contact = Hertzian(),)),
        ("contact Hertzian stiff 1e3", (law_contact = Hertzian(stiffness = 1e3),)),
        ("contact Hooke stiff 1e-4", (law_contact = Hookean(stiffness = 1e-4),)),
        ("contact Hooke stiff 1e4", (law_contact = Hookean(stiffness = 1e4),)),
    ]
        run_attempt("corners", name, build_options(; options_extra...))
    end
    # Friction corners
    for (name, options_extra) in [
        ("friction CundallStrack mu 0",
         (friction_model = CundallStrack(coefficient_friction = 0.0),)),
        ("friction CundallStrack mu 1e-6",
         (friction_model = CundallStrack(coefficient_friction = 1e-6),)),
        ("friction CundallStrack mu 1.0",
         (friction_model = CundallStrack(coefficient_friction = 1.0),)),
        ("friction CundallStrack ratio 0.01",
         (friction_model = CundallStrack(ratio_stiffness = 0.01),)),
        ("friction CundallStrack ratio 1.0",
         (friction_model = CundallStrack(ratio_stiffness = 1.0),)),
        ("friction CundallStrack ratio 100",
         (friction_model = CundallStrack(ratio_stiffness = 100.0),)),
        ("friction Mindlin nu 0.49",
         (law_contact = Hertzian(), friction_model = Mindlin(ratio_poisson = 0.49))),
        ("friction Mindlin nu -0.99",
         (law_contact = Hertzian(), friction_model = Mindlin(ratio_poisson = -0.99))),
        ("friction Hertz CundallStrack",
         (law_contact = Hertzian(),
          friction_model = CundallStrack(coefficient_friction = 0.3))),]
        run_attempt("corners", name, build_options(; options_extra...))
    end
    # Mass corners
    for (name, options_extra) in [
        ("mass Density 1e-6", (mass_rule = Density(density = 1e-6),)),
        ("mass Density 1e6", (mass_rule = Density(density = 1e6),)),
        ("mass EqualMass 1e-6", (mass_rule = EqualMass(mass = 1e-6),)),
        ("mass EqualMass 1e6", (mass_rule = EqualMass(mass = 1e6),)),
    ]
        run_attempt("corners", name, build_options(; options_extra...))
    end
    # Target pressures
    for (name, options_extra) in [
        ("target P 1e-6", (target = Pressure(1e-6),)),
        ("target P 1e-2", (target = Pressure(1e-2),)),
        ("target P 1", (target = Pressure(1.0),)),
        ("target P 100", (target = Pressure(100.0),)),
    ]
        run_attempt("corners", name, build_options(; options_extra...))
    end
    # Start and protocol
    for (name, options_extra) in [
        ("start Dilute 0.05", (initial_state = Dilute(fraction_packing = 0.05),)),
        ("start Dilute 0.35", (initial_state = Dilute(fraction_packing = 0.35),)),
        ("start Dilute 0.40", (initial_state = Dilute(fraction_packing = 0.40),)),
        ("protocol strain 1e-3", (protocol = IsotropicCompression(strain_step = 1e-3),)),
        ("protocol strain 0.1", (protocol = IsotropicCompression(strain_step = 0.1),)),
        ("protocol strain 0.5", (protocol = IsotropicCompression(strain_step = 0.5),)),
    ]
        run_attempt("corners", name, build_options(; options_extra...))
    end
    # Convergence tests
    for (name, options_extra) in [
        ("conv RelativeForce 1e-4",
         (convergence_criteria = RelativeForce(tolerance_force = 1e-4),)),
        ("conv RelativeForce 1e-10",
         (convergence_criteria = RelativeForce(tolerance_force = 1e-10),)),
        ("conv Leiden 1e-10",
         (convergence_criteria = LeidenAcceleration(tolerance_acceleration = 1e-10),)),
        ("conv KineticEnergy 1e-6",
         (convergence_criteria = KineticEnergy(tolerance_energy = 1e-6),)),
        ("conv RestartTest", (convergence_criteria = RestartTest(),)),
        ("conv custom step 10000",
         (convergence_criteria = state -> state.index_step >= 10_000,)),]
        run_attempt("corners", name, build_options(; options_extra...))
    end
    # Timesteps
    for (name, options_extra) in [
        ("timestep CollisionTime 1/10",
         (timestep = CollisionTime(fraction_collision_time = 1 / 10),)),
        ("timestep CollisionTime 1/200",
         (timestep = CollisionTime(fraction_collision_time = 1 / 200),)),
        ("timestep 1e-3", (timestep = 1e-3,)), ("timestep 0.1", (timestep = 0.1,)),
        ("timestep 10", (timestep = 10.0,)),]
        run_attempt("corners", name, build_options(; options_extra...))
    end
    # FIRE knobs
    for (name, options_extra) in [
        ("FIRE timestep_max 1", (algorithm = FIRE(timestep_max = 1.0),)),
        ("FIRE timestep_min 1e-4", (algorithm = FIRE(timestep_min = 1e-4),)),
        ("FIRE delay 0", (algorithm = FIRE(steps_number_delay = 0),)),
        ("FIRE uphill_steps_number_max 1",
         (algorithm = FIRE(uphill_steps_number_max = 1),)),
        ("FIRE displacement_max 1e-6", (algorithm = FIRE(displacement_max = 1e-6),)),
        ("FIRE displacement_max 10", (algorithm = FIRE(displacement_max = 10.0),)),
        ("FIRE use_inertia_correction false",
         (algorithm = FIRE(use_inertia_correction = false),)),
        ("FIRE use_initial_delay false", (algorithm = FIRE(use_initial_delay = false),)),]
        run_attempt("corners", name, build_options(; options_extra...))
    end
    # Damped dynamics damping and drag corners
    for (name, options_extra) in [
        ("DD no damping", (algorithm = DampedDynamics(damping_model = nothing),)),
        ("DD zero ContactDamping",
         (algorithm = DampedDynamics(damping_model =
                                         ContactDamping(ratio_damping_normal = 0.0,
                                                        ratio_damping_tangential = 0.0)),)),
        ("DD ContactDamping 1.5",
         (algorithm = DampedDynamics(damping_model =
                                         ContactDamping(ratio_damping_normal = 1.5,
                                                        ratio_damping_tangential = 1.5)),)),
        ("DD zero ViscousRate",
         (algorithm = DampedDynamics(damping_model = ViscousRate(rate_damping_normal = 0.0,
                                                                 rate_damping_tangential =
                                                                     0.0)),)),
        ("DD zero RelativeVelocity",
         (algorithm = DampedDynamics(damping_model = RelativeVelocityDamping(rate_damping =
                                                                                 0.0)),)),
        ("DD attractive",
         (algorithm = DampedDynamics(damping_model = ContactDamping(allow_attraction =
                                                                        true)),)),
        ("DD tangential_pair",
         (algorithm = DampedDynamics(damping_model = ContactDamping(mass_tangential =
                                                                        :pair)),)),
        ("DD drag spin 0",
         (algorithm = DampedDynamics(drag_model = StokesDrag(rate_drag_velocity = 1.0,
                                                             rate_drag_spin = 0.0)),)),
        ("DD drag zero",
         (algorithm = DampedDynamics(drag_model = StokesDrag(rate_drag_velocity = 0.0)),)),
        ("DD friction no damping",
         (friction_model = CundallStrack(coefficient_friction = 0.3),
          algorithm = DampedDynamics(damping_model = nothing))),]
        run_attempt("corners", name, build_options(; options_extra...))
    end
    # Boundaries and rattlers
    for (name, options_extra) in [
        ("walls 2D", (boundary = Walls(),)),
        ("walls no friction with friction on",
         (boundary = Walls(has_friction = false),
          friction_model = CundallStrack(coefficient_friction = 0.3))),
        ("walls 3D", (dimension = 3, particles_number = 64, boundary = Walls())),
        ("rattlers cone off", (rattlers_criteria = ContactCount(use_cone_test = false),)),
        ("rattlers TwoContact", (rattlers_criteria = TwoContact(),)),
        ("rattlers ForceFloor 0", (rattlers_criteria = ForceFloor(floor_force = 0.0),)),
        ("rattlers Unresolved 1e-12",
         (rattlers_criteria = Unresolved(floor_force = 1e-12),)),
        ("rattlers keep all",
         (rattlers_criteria = packing -> falses(length(packing.diameters)),)),
        ("rattlers remove all",
         (rattlers_criteria = packing -> trues(length(packing.diameters)),)),]
        run_attempt("corners", name, build_options(; options_extra...))
    end
    # Small and tiny systems
    for (name, options_extra) in [
        ("N 2 2D", (particles_number = 2,)),
        ("N 3 2D", (particles_number = 3,)),
        ("N 4 2D", (particles_number = 4,)),
        ("N 2 3D", (dimension = 3, particles_number = 2)),
        ("N 64 3D default", (dimension = 3, particles_number = 64)),
        ("N 64 3D monodisperse", (dimension = 3, particles_number = 64,
                                  particles_size_distribution = Monodisperse())),
    ]
        run_attempt("corners", name, build_options(; options_extra...))
    end
    # Pressure tolerance and step cap
    for (name, options_extra) in [
        ("tolerance_pressure 0.5", (tolerance_pressure = 0.5,)),
        ("tolerance_pressure 1e-6", (tolerance_pressure = 1e-6,)),
        ("steps_number_max 1", (steps_number_max = 1,)),
        ("failure_action error steps 1", (steps_number_max = 1, failure_action = :error)),
    ]
        outcome_expected = startswith(name, "failure_action") ? :error : :ok
        run_attempt("corners", name, build_options(; options_extra...);
                    outcome_expected = outcome_expected)
    end
    return nothing
end

function run_section_corners_second()
    println("== corners2: size extremes, low pressures, reporting edge cases ==")
    for (name, options_extra) in [
        ("dist Bidisperse ratio 5",
         (particles_size_distribution = Bidisperse(ratio_diameter = 5.0),)),
        ("dist Bidisperse ratio 10",
         (particles_size_distribution = Bidisperse(ratio_diameter = 10.0),)),
        ("dist Bidisperse ratio 10 N 256",
         (particles_number = 256,
          particles_size_distribution = Bidisperse(ratio_diameter = 10.0))),
        ("dist UniformPolydisperse spread 0.95",
         (particles_size_distribution = UniformPolydisperse(spread_diameter = 0.95),)),
        ("diameters lognormal broad",
         (particles_diameters = exp.(0.8 .* randn(64)) .+ 0.2,)),
        ("diameters one huge", (particles_diameters = [100.0; fill(1.0, 31)],)),
        ("N 1024 monodisperse 2D",
         (particles_number = 1024, particles_size_distribution = Monodisperse())),
        ("N 256 monodisperse 3D", (dimension = 3, particles_number = 256,
                                   particles_size_distribution = Monodisperse())),]
        run_attempt("corners2", name, build_options(; options_extra...))
    end
    for (name, options_extra) in [
        ("target P 1e-6 N 64",
         (particles_number = 64, target = Pressure(1e-6), steps_number_max = 300_000)),
        ("target P 1e-7 N 64",
         (particles_number = 64, target = Pressure(1e-7), steps_number_max = 300_000)),
        ("target P 1e-8 N 64",
         (particles_number = 64, target = Pressure(1e-8), steps_number_max = 300_000)),
        ("tol 1e-12 N 64", (particles_number = 64,
                            convergence_criteria = RelativeForce(tolerance_force = 1e-12),
                            steps_number_max = 300_000)),
        ("FIRE timestep_max 1e-3", (algorithm = FIRE(timestep_max = 1e-3),)),
        ("FIRE timestep_min 10", (algorithm = FIRE(timestep_min = 10.0),)),
        ("timestep 1e-6", (timestep = 1e-6, steps_number_max = 50_000)),
        ("timestep 1e3", (timestep = 1e3, steps_number_max = 50_000)),]
        run_attempt("corners2", name, build_options(; options_extra...))
    end
    # recording edge cases: no frame is due, and wall-clock intervals
    mktempdir() do directory
        run_attempt("corners2", "movie no frame due",
                    build_options(particles_number = 32, steps_number_max = 2000,
                                  movie = Movie(joinpath(directory, "none.mp4");
                                                every = 10^9, size_pixels = 80)))
        run_attempt("corners2", "snapshots wall clock",
                    build_options(particles_number = 32, steps_number_max = 200_000,
                                  snapshots = Snapshots(every = Millisecond(100))))
        run_attempt("corners2", "restart_file wall clock",
                    build_options(particles_number = 32, steps_number_max = 200_000,
                                  restart_file = RestartFile(joinpath(directory,
                                                                      "clock.h5");
                                                             every = Millisecond(100))))
    end
    return nothing
end

function run_section_physics()
    println("== physics: cross products of law, friction, boundary, dimension ==")
    contact_cases = [
        ("Hookean", Hookean(),
         [("none", nothing), ("CundallStrack", CundallStrack(coefficient_friction = 0.3))]),
        ("Hertzian", Hertzian(),
         [("none", nothing), ("CundallStrack", CundallStrack(coefficient_friction = 0.3)),
          ("Mindlin", Mindlin(coefficient_friction = 0.3))])]
    for (contact_name, law_contact, friction_cases) in contact_cases,
        (friction_name, friction_model) in friction_cases,
        mass_rule in (EqualMass(), Density(density = 1.0)),
        boundary in (Periodic(), Walls(), Walls(has_friction = false)),
        dimension in (2, 3)
        particles_number = dimension == 2 ? 64 : 128
        run_attempt("physics",
                    "D$dimension $contact_name $friction_name " *
                    "$(nameof(typeof(mass_rule))) $(nameof(typeof(boundary)))",
                    build_options(
                        dimension = dimension, particles_number = particles_number,
                        law_contact = law_contact, friction_model = friction_model,
                        mass_rule = mass_rule, boundary = boundary))
    end
    return nothing
end

function run_section_small_3d()
    println("== small3d: convergence, rattlers and algorithms in 3D ==")
    for (name, options_extra) in [
        ("D3 Leiden 1e-10",
         (dimension = 3, particles_number = 64,
          convergence_criteria = LeidenAcceleration(tolerance_acceleration = 1e-10))),
        ("D3 KineticEnergy 1e-6",
         (dimension = 3, particles_number = 64,
          convergence_criteria = KineticEnergy(tolerance_energy = 1e-6))),
        ("D3 RestartTest",
         (dimension = 3, particles_number = 64, convergence_criteria = RestartTest())),
        ("D3 rattlers TwoContact",
         (dimension = 3, particles_number = 64, rattlers_criteria = TwoContact())),
        ("D3 rattlers ForceFloor", (dimension = 3, particles_number = 64,
                                    rattlers_criteria = ForceFloor(floor_force = 1e-3))),
        ("D3 rattlers Unresolved", (dimension = 3, particles_number = 64,
                                    rattlers_criteria = Unresolved(floor_force = 1e-6))),
        ("D3 friction Mindlin Density Walls",
         (dimension = 3, particles_number = 64, law_contact = Hertzian(),
          friction_model = Mindlin(coefficient_friction = 0.3),
          mass_rule = Density(density = 1.0), boundary = Walls())),
        ("D3 custom diameters",
         (dimension = 3, particles_diameters = [isodd(index_particle) ? 1.0 : 1.4
                                                for index_particle in 1:64])),
        ("D3 target 1e-2",
         (dimension = 3, particles_number = 128, target = Pressure(1e-2))),
        ("D3 target 1e-5", (dimension = 3, particles_number = 128, target = Pressure(1e-5),
                            steps_number_max = 500_000)),
        ("D2 FIRE ViscousRate", (algorithm = FIRE(damping_model = ViscousRate()),)),
        ("D2 FIRE RelativeVelocityDamping",
         (algorithm = FIRE(damping_model = RelativeVelocityDamping()),)),
        ("D3 DD lagged loose",
         (dimension = 3, particles_number = 64,
          algorithm = DampedDynamics(integrator = :lagged_velocity_verlet),
          convergence_criteria = RelativeForce(tolerance_force = 1e-3),
          steps_number_max = 100_000)),
        ("D3 DD euler loose",
         (dimension = 3, particles_number = 64,
          algorithm = DampedDynamics(integrator = :semi_implicit_euler),
          convergence_criteria = RelativeForce(tolerance_force = 1e-3),
          steps_number_max = 100_000)),]
        run_attempt("small3d", name, build_options(; options_extra...))
    end
    return nothing
end

function run_section_medium()
    println("== medium: common production combinations at N = 256-1024 ==")
    cases = [("D2 N512 default", (particles_number = 512,)),
             ("D2 N1024 default", (particles_number = 1024,)),
             ("D3 N256 default", (dimension = 3, particles_number = 256)),
             ("D2 N512 friction 0.3",
              (particles_number = 512,
               friction_model = CundallStrack(coefficient_friction = 0.3))),
             ("D3 N256 friction 0.3",
              (dimension = 3, particles_number = 256,
               friction_model = CundallStrack(coefficient_friction = 0.3))),
             ("D2 N512 Hertzian", (particles_number = 512, law_contact = Hertzian())),
             ("D2 N512 Hertzian Mindlin",
              (particles_number = 512, law_contact = Hertzian(),
               friction_model = Mindlin(coefficient_friction = 0.3))),
             ("D3 N256 Hertzian Mindlin",
              (dimension = 3, particles_number = 256, law_contact = Hertzian(),
               friction_model = Mindlin(coefficient_friction = 0.3))),
             ("D2 N512 walls", (particles_number = 512, boundary = Walls())),
             ("D3 N256 walls", (dimension = 3, particles_number = 256, boundary = Walls())),
             ("D2 N512 polydisperse",
              (particles_number = 512,
               particles_size_distribution = UniformPolydisperse(spread_diameter = 0.3))),
             ("D2 N512 density",
              (particles_number = 512, mass_rule = Density(density = 1.0))),
             ("D2 N512 target 1e-5", (particles_number = 512, target = Pressure(1e-5))),
             ("DD D2 N256 compression drag",
              (particles_number = 256,
               algorithm = DampedDynamics(drag_model = StokesDrag(rate_drag_velocity = 1.0,
                                                                  active_during =
                                                                      :compression)),
               convergence_criteria = RelativeForce(tolerance_force = 1e-4),
               steps_number_max = 300_000)),
             ("DD D3 N128 compression drag",
              (dimension = 3, particles_number = 128,
               algorithm = DampedDynamics(drag_model = StokesDrag(rate_drag_velocity = 1.0,
                                                                  active_during =
                                                                      :compression)),
               convergence_criteria = RelativeForce(tolerance_force = 1e-4),
               steps_number_max = 300_000)),
             ("FIRE friction drag compression",
              (particles_number = 512,
               friction_model = CundallStrack(coefficient_friction = 0.3),
               algorithm = FIRE(drag_model = StokesDrag(rate_drag_velocity = 1.0,
                                                        active_during = :compression)))),]
    for (name, options_extra) in cases
        run_attempt("medium", name, build_options(; options_extra...))
    end
    return nothing
end

function run_section_targets()
    println("== targets: pressure sweep at N = 256, tolerance cost ==")
    for dimension in (2, 3),
        pressure_target in (1e-2, 1e-3, 1e-4, 1e-5),
        tolerance_force in (1e-4, 1e-6, 1e-8)
        particles_number = dimension == 2 ? 256 : 512
        run_attempt("targets", "D$dimension P$pressure_target tol$tolerance_force",
                    build_options(dimension = dimension,
                                  particles_number = particles_number,
                                  target = Pressure(pressure_target),
                                  convergence_criteria = RelativeForce(tolerance_force =
                                                                           tolerance_force),
                                  steps_number_max = 2_000_000))
    end
    return nothing
end

function run_section_large_2d()
    println("== large2d: scaling ==")
    for particles_number in (1024, 4096, 16384, 65536)
        run_attempt("large2d", "N $particles_number default",
                    build_options(particles_number = particles_number,
                                  steps_number_max = 5_000_000))
    end
    for particles_number in (2048, 8192, 32768)
        run_attempt("large2d", "N $particles_number frictional",
                    build_options(particles_number = particles_number,
                                  friction_model = CundallStrack(coefficient_friction =
                                                                     0.3),
                                  steps_number_max = 5_000_000))
    end
    run_attempt("large2d", "N 16384 P 1e-5",
                build_options(particles_number = 16384, target = Pressure(1e-5),
                              steps_number_max = 5_000_000))
    run_attempt("large2d", "N 16384 monodisperse",
                build_options(particles_number = 16384,
                              particles_size_distribution = Monodisperse(),
                              steps_number_max = 5_000_000))
    return nothing
end

function run_section_large_3d()
    println("== large3d: scaling ==")
    for particles_number in (512, 4096, 8192, 16384)
        run_attempt("large3d", "N $particles_number default",
                    build_options(dimension = 3, particles_number = particles_number,
                                  steps_number_max = 5_000_000))
    end
    for particles_number in (2048, 8192)
        run_attempt("large3d", "N $particles_number frictional",
                    build_options(dimension = 3, particles_number = particles_number,
                                  friction_model = CundallStrack(coefficient_friction =
                                                                     0.3),
                                  steps_number_max = 5_000_000))
    end
    run_attempt("large3d", "N 4096 walls",
                build_options(dimension = 3, particles_number = 4096, boundary = Walls(),
                              steps_number_max = 5_000_000))
    run_attempt("large3d", "N 4096 Hertzian Mindlin",
                build_options(dimension = 3, particles_number = 4096,
                              law_contact = Hertzian(),
                              friction_model = Mindlin(coefficient_friction = 0.3),
                              steps_number_max = 5_000_000))
    return nothing
end

function run_section_record()
    println("== record: output, snapshots, movies, restarts ==")
    mktempdir() do directory
        packing_base = pack(; build_options(particles_number = 256)...)
        for format in (:hdf5, :csv), compression in (nothing, :gzip)
            format === :csv && compression !== nothing && continue
            path = joinpath(directory, "out.$format")
            time_started = time()
            status, detail = "ok", ""
            try
                write_packing(path, packing_base; format = format,
                              compression = compression, rattlers_file = true,
                              overwrite = true)
                path_rattlers_file = SoftPack.build_path_rattlers_file(path)
                if format === :hdf5 && !isfile(path_rattlers_file)
                    error("the rattlers file was not written")
                end
            catch exception
                status = "error"
                detail = replace(sprint(showerror, exception), "\n" => " ")[1:min(end, 260)]
                push!(FAILURES, "record | output $format $compression | $detail")
            end
            write_csv_row("record", "output $format compression=$compression", status,
                          detail, time() - time_started)
        end
        restart_path = joinpath(directory, "restart.h5")
        run_attempt("record", "snapshots 256",
                    build_options(particles_number = 256,
                                  snapshots = Snapshots(every = 5000)))
        run_attempt("record", "movie 256",
                    build_options(particles_number = 256,
                                  movie = Movie(joinpath(directory, "movie.mp4");
                                                every = 10_000, size_pixels = 320)))
        run_attempt("record", "restart_file 256",
                    build_options(particles_number = 256,
                                  restart_file = RestartFile(restart_path; every = 5000)))
        if isfile(restart_path)
            run_attempt("record", "restart continuation", (restart_packing = restart_path,
                                                           steps_number_max = 2_000_000))
        else
            push!(FAILURES, "record | restart file missing")
        end
        path_restart_large = joinpath(directory, "restart_big.h5")
        run_attempt("record", "restart_file N 4096",
                    build_options(particles_number = 4096,
                                  restart_file = RestartFile(path_restart_large;
                                                             every = 20_000)))
        if isfile(path_restart_large)
            run_attempt("record", "restart continuation N 4096",
                        (restart_packing = path_restart_large,
                         steps_number_max = 2_000_000))
        end
    end
    return nothing
end

const SECTIONS = Dict("corners" => run_section_corners,
                      "corners2" => run_section_corners_second,
                      "physics" => run_section_physics, "small3d" => run_section_small_3d,
                      "medium" => run_section_medium, "targets" => run_section_targets,
                      "large2d" => run_section_large_2d, "large3d" => run_section_large_3d,
                      "record" => run_section_record)

function main(arguments)
    sections_requested = isempty(arguments) ? ["corners"] : arguments
    if "all" in sections_requested
        sections_requested = ["corners", "physics", "targets", "record"]
    end
    for name in sections_requested
        haskey(SECTIONS, name) ||
            error("unknown section $name; choose from $(join(keys(SECTIONS), ", ")), all")
        SECTIONS[name]()
    end
    println()
    println("failures: ", length(FAILURES))
    for failure in FAILURES
        println("  ", failure)
    end
    return isempty(FAILURES) ? 0 : 1
end

exit(main(ARGS))
