# Full-factorial sweep of every legal combination of the pack() settings.
#
# Usage: julia --project=. benchmarks/factorial.jl [block ...]
# Blocks: physics algorithm convergence protocol timestep targets recording restart
#         sizes small stiffness friction determinism all
#
# Each block is a complete Cartesian product of its axes, at a small packing
# (N = 32 in 2D, 64 in 3D) and a loose stopping rule that finishes in seconds.
# The point is to exercise interactions, not to produce production packings.
#
# One CSV row per attempt, appended as soon as the attempt ends:
#   block, index_attempt, name, status, detail, seconds, fraction_packing,
#   contacts_number_per_particle, pressure, force_residual, steps_number, converged,
#   stop_reason
# status: ok, nonconverged, invalid, error, refused, unexpected-ok.
# "invalid" means pack() returned a value that breaks a physical or internal
# consistency check; "error" means it threw when it should not have.

using SoftPack, Printf, Logging, Random, TOML

Logging.disable_logging(Logging.Warn)

# The settings grid comes from factorial_grid.jl so that benchmarks/shear_modulus.jl
# can run its linear-response check over this very grid (see ATTEMPT_OBSERVER below).
include(joinpath(@__DIR__, "factorial_grid.jl"))

const FACTORIAL_DIRECTORY = @__DIR__
const FACTORIAL_CSV_PATH = get(ENV, "FACTORIAL_CSV",
                               joinpath(FACTORIAL_DIRECTORY, "factorial.csv"))
const FAILURES = String[]
const REFUSALS = String[]
const ROWS_NUMBER = Ref(0)

# A spectator sees every attempt that returned a packing, with its status:
# ATTEMPT_OBSERVER[](block, index_attempt, name, status, packing, seconds).
# benchmarks/shear_modulus.jl sets it to run the linear-response check on the same grid;
# nothing else uses it.
const ATTEMPT_OBSERVER = Ref{Any}(nothing)

# Structural equality for the settings round-trip; functions are not serializable.
function are_settings_equal(setting_first, setting_second)
    typeof(setting_first) === typeof(setting_second) || return false
    (setting_first === nothing || setting_first isa Number || setting_first isa String ||
     setting_first isa Symbol ||
        setting_first isa Bool) &&
    return setting_first == setting_second
    setting_first isa AbstractVector &&
    return length(setting_first) == length(setting_second) &&
        all(are_settings_equal(setting_first[index_element], setting_second[index_element])
            for index_element in eachindex(setting_first))
    return all(are_settings_equal(getfield(setting_first, field_name),
                                  getfield(setting_second, field_name))
               for field_name in fieldnames(typeof(setting_first)))
end

if !isfile(FACTORIAL_CSV_PATH)
    open(io -> println(
             io,
             "block,index_attempt,name,status,detail,seconds,fraction_packing," *
             "contacts_number_per_particle,pressure,force_residual,steps_number," *
             "converged,stop_reason"),
         FACTORIAL_CSV_PATH, "w")
end

function write_csv_row(block, index_attempt, name, status, detail, seconds;
                       packing = nothing)
    if packing === nothing
        packing_fields = ",,,,,"
    else
        packing_fields =
            @sprintf("%.8g,%.8g,%.8g,%.3g,%d,%s,%s", packing.fraction_packing,
                     packing.contacts_number_per_particle, packing.pressure,
                     packing.force_residual, packing.steps_number, packing.converged,
                     packing.stop_reason)
    end
    csv_line = join((block, string(index_attempt), replace(name, "," => ";"), status,
                     replace(detail, "," => ";"), @sprintf("%.2f", seconds),
                     packing_fields),
                    ",")
    open(io -> println(io, csv_line), FACTORIAL_CSV_PATH, "a")
    ROWS_NUMBER[] += 1
    return nothing
end

"""
    find_packing_issues(packing, options, particles_number_expected) -> Vector{String}

Every check a returned packing must pass. Empty means clean.
"""
function find_packing_issues(packing, options, particles_number_expected)
    issues = String[]
    all(isfinite, packing.positions) || push!(issues, "non-finite positions")
    all(isfinite, packing.forces) || push!(issues, "non-finite forces")
    all(isfinite, packing.torques) || push!(issues, "non-finite torques")
    all(isfinite, packing.diameters) || push!(issues, "non-finite diameters")
    all(isfinite, packing.masses) || push!(issues, "non-finite masses")
    all(>(0), packing.diameters) || push!(issues, "non-positive diameter")
    all(>(0), packing.masses) || push!(issues, "non-positive mass")
    isfinite(packing.pressure) || push!(issues, "non-finite pressure")
    isfinite(packing.fraction_packing) || push!(issues, "non-finite packing fraction")
    isfinite(packing.contacts_number_per_particle) ||
        push!(issues, "non-finite contact number")
    isfinite(packing.length_box_side) && packing.length_box_side > 0 ||
        push!(issues, "bad box side")
    isfinite(packing.strain_step_final) && packing.strain_step_final > 0 ||
        push!(issues, "bad final strain step")
    isfinite(packing.timestep_start) && packing.timestep_start > 0 ||
        push!(issues, "bad start step")
    isfinite(packing.diameter_reference) && packing.diameter_reference > 0 ||
        push!(issues, "bad diameter reference")
    isfinite(packing.diameter_mean) && packing.diameter_mean > 0 ||
        push!(issues, "bad diameter mean")
    isfinite(packing.mass_reference) && packing.mass_reference > 0 ||
        push!(issues, "bad mass reference")
    (isfinite(packing.force_residual) || isempty(packing.contacts_table.particles_first)) ||
        push!(issues, "non-finite force residual with contacts")
    if isfinite(packing.fraction_packing) && !(0 < packing.fraction_packing < 1.5)
        push!(issues, "packing fraction $(packing.fraction_packing)")
    end
    if isfinite(packing.pressure) && packing.pressure < 0
        push!(issues, "negative pressure")
    end
    packing.steps_number >= 0 || push!(issues, "negative steps")
    # On a restart, steps_number_max is a new budget counted from the restart (design §6),
    # so the absolute step count may exceed it.
    haskey(options, :restart_packing) ||
    (packing.steps_number <= packing.settings.steps_number_max ||
        push!(issues, "steps above steps_number_max"))
    packing.contacts_number_per_particle >= 0 || push!(issues, "negative contact number")
    length(packing.diameters) == particles_number_expected ||
    push!(issues,
          "expected $particles_number_expected particles, got $(length(packing.diameters))")
    size(packing.positions, 2) == particles_number_expected ||
        push!(issues, "positions have $(size(packing.positions, 2)) columns")
    size(packing.forces, 2) == particles_number_expected ||
        push!(issues, "forces have $(size(packing.forces, 2)) columns")
    size(packing.torques, 2) == particles_number_expected ||
        push!(issues, "torques have $(size(packing.torques, 2)) columns")
    dimension = packing.settings.dimension
    size(packing.positions, 1) == dimension ||
        push!(issues, "positions have $(size(packing.positions, 1)) rows")
    size(packing.forces, 1) == dimension ||
        push!(issues, "forces have $(size(packing.forces, 1)) rows")
    size(packing.torques, 1) == SoftPack.count_packing_rotation_components(packing) ||
        push!(issues, "torques have $(size(packing.torques, 1)) rows")
    # packing fraction must agree with the geometry it reports
    volume_particles = dimension == 2 ? sum(pi * diameter^2 / 4
                                            for diameter in packing.diameters) :
                       sum(pi * diameter^3 / 6 for diameter in packing.diameters)
    fraction_packing_recomputed = volume_particles / packing.length_box_side^dimension
    if isfinite(fraction_packing_recomputed) && isfinite(packing.fraction_packing) &&
       abs(fraction_packing_recomputed - packing.fraction_packing) >
       1e-10 * max(1.0, abs(fraction_packing_recomputed))
        push!(issues,
              "packing fraction $(packing.fraction_packing) != volume/box " *
              "$(fraction_packing_recomputed)")
    end
    # a converged run must satisfy its own pressure band
    pressure_target = packing.settings.target.pressure_target
    pressure_band = packing.settings.tolerance_pressure * pressure_target
    if packing.converged &&
       abs(packing.pressure - pressure_target) > pressure_band * (1 + 1e-9)
        push!(issues, "converged but P = $(packing.pressure) outside the band")
    end
    packing.seed == packing.settings.seed || push!(issues, "seed not echoed")
    packing.julia_version == string(VERSION) || push!(issues, "Julia version not echoed")
    occursin("StableRNGs", packing.random_number_generator) ||
        push!(issues, "RNG provenance missing")
    isempty(packing.softpack_commit) && push!(issues, "empty SoftPack commit")
    return issues
end

function find_particles_number_expected(options, packing)
    haskey(options, :particles_diameters) &&
        options.particles_diameters !== nothing &&
        return length(options.particles_diameters)
    haskey(options, :particles_number) && return options.particles_number
    return length(packing.diameters)
end

function run_attempt(block, index_attempt, name, options; expect_refusal::Bool = false)
    time_started = time()
    status, detail, packing = "ok", "", nothing
    try
        packing = pack(; options...)
        issues = find_packing_issues(packing, options,
                                     find_particles_number_expected(options, packing))
        if !isempty(issues)
            status, detail = "invalid", join(issues, "; ")
            push!(FAILURES, "$block | $name | $detail")
        elseif !packing.converged
            status = "nonconverged"
            detail = @sprintf("stop=%s P=%.3g steps=%d", packing.stop_reason,
                              packing.pressure, packing.steps_number)
        end
        if expect_refusal
            status, detail = "unexpected-ok", @sprintf("phi=%.4f z=%.4f",
                                                       packing.fraction_packing,
                                                       packing.contacts_number_per_particle)
            push!(FAILURES, "$block | $name | unexpected success")
        end
    catch exception
        message = replace(sprint(showerror, exception), "\n" => " ")
        message = message[1:min(end, 240)]
        if expect_refusal &&
           (exception isa SoftPack.PackingError || exception isa ArgumentError)
            status, detail = "refused", message
        elseif exception isa ArgumentError &&
               (occursin("nearest-image rule", message) ||
                occursin("could not place particle", message))
            # geometric limits of a tiny box, not a code failure: the message names
            # the remedy (more particles or a lower initial packing fraction)
            status, detail = "refused", message
            push!(REFUSALS, "$block | $name | $message")
        else
            status, detail = "error", message
            push!(FAILURES, "$block | $name | $message")
        end
    end
    seconds = time() - time_started
    observer = ATTEMPT_OBSERVER[]
    observer === nothing || observer(block, index_attempt, name, status, packing, seconds)
    write_csv_row(block, index_attempt, name, status, detail, seconds; packing = packing)
    ROWS_NUMBER[] % 100 == 0 &&
        (println("  ... ", ROWS_NUMBER[], " attempts"); flush(stdout))
    if status in ("error", "invalid", "unexpected-ok")
        println("  FAIL ", block, " / ", name, ": ", status, " ", detail)
        flush(stdout)
    end
    return status
end

# --- block: physics ---------------------------------------------------------
function run_block_physics()
    println("== physics: dimension x size rule x contact/friction x mass x boundary ==")
    index_attempt = 0
    friction_pairs = [
        ("frictionless", Hookean(), nothing),
        ("Hookean-CS-matched", Hookean(), CundallStrack(coefficient_friction = 0.5)),
        ("Hookean-CS-ratio0.5", Hookean(), CundallStrack(coefficient_friction = 0.5,
                                                         ratio_stiffness = 0.5)),
        ("Hertzian-frictionless", Hertzian(), nothing),
        ("Hertzian-CS-matched", Hertzian(), CundallStrack(coefficient_friction = 0.5)),
        ("Hertzian-CS-ratio0.5", Hertzian(), CundallStrack(coefficient_friction = 0.5,
                                                           ratio_stiffness = 0.5)),
        ("Hertzian-Mindlin", Hertzian(), Mindlin(coefficient_friction = 0.5)),
    ]
    for dimension in (2, 3), size_case in (("bidisperse", Bidisperse()),
                                           ("polydisperse", UniformPolydisperse()),
                                           ("monodisperse", Monodisperse()),
                                           ("custom", nothing)),
        (friction_name, law_contact, friction_model) in friction_pairs,
        mass_case in (("EqualMass", EqualMass()), ("Density", Density())),
        boundary_case in (("Periodic", Periodic()), ("Walls", Walls()),
                          ("Walls-no-friction", Walls(has_friction = false)))
        index_attempt += 1
        options_extra =
            Dict{Symbol,Any}(:dimension => dimension,
                             :particles_number => choose_particles_number(dimension),
                             :law_contact => law_contact, :friction_model => friction_model,
                             :mass_rule => mass_case[2], :boundary => boundary_case[2])
        if size_case[1] == "custom"
            particles_number = choose_particles_number(dimension)
            options_extra[:particles_diameters] = [isodd(index_particle) ? 1.0 : 1.4
                                                   for index_particle in 1:particles_number]
        else
            options_extra[:particles_size_distribution] = size_case[2]
        end
        name =
            "D$dimension|$(size_case[1])|$friction_name|$(mass_case[1])|$(boundary_case[1])"
        run_attempt("physics", index_attempt, name, build_options(; options_extra...))
    end
end

# --- block: algorithm -------------------------------------------------------
function run_block_algorithm()
    println("== algorithm: algorithm x damping x drag x friction x D x boundary ==")
    index_attempt = 0
    algorithm_cases = [("FIRE", :fire), ("DD-centered", :centered_velocity_verlet),
                       ("DD-lagged", :lagged_velocity_verlet),
                       ("DD-euler", :semi_implicit_euler)]
    damping_cases = [("none", nothing), ("ContactDamping", ContactDamping()),
                     ("ViscousRate", ViscousRate()),
                     ("RelativeVelocityDamping", RelativeVelocityDamping())]
    drag_cases = [("none", nothing),
                  ("Stokes-always",
                   StokesDrag(rate_drag_velocity = 1.0, active_during = :always)),
                  ("Stokes-compression",
                   StokesDrag(rate_drag_velocity = 1.0, active_during = :compression))]
    for (algorithm_name, algorithm_kind) in algorithm_cases,
        (damping_name, damping_model) in damping_cases,
        (drag_name, drag_model) in drag_cases,
        friction_case in (("off", nothing),
                          ("on", CundallStrack(coefficient_friction = 0.5))),
        dimension in (2, 3), boundary_case in (("Periodic", Periodic()), ("Walls", Walls()))
        index_attempt += 1
        algorithm = algorithm_kind === :fire ? FIRE(damping_model = damping_model,
                                                    drag_model = drag_model) :
                    DampedDynamics(integrator = algorithm_kind,
                                   damping_model = damping_model, drag_model = drag_model)
        name =
            "$algorithm_name|damping=$damping_name|drag=$drag_name|" *
            "friction=$(friction_case[1])|D$dimension|$(boundary_case[1])"
        run_attempt("algorithm", index_attempt, name,
                    build_options(dimension = dimension,
                                  particles_number = choose_particles_number(dimension),
                                  algorithm = algorithm, friction_model = friction_case[2],
                                  boundary = boundary_case[2],
                                  convergence_criteria = RelativeForce(tolerance_force =
                                                                           1e-2),
                                  steps_number_max = 20_000))
    end
end

# --- block: convergence x rattlers x algorithm ------------------------------
function run_block_convergence()
    println("== convergence: convergence x rattlers x algorithm x friction x D x " *
            "boundary ==")
    index_attempt = 0
    criteria_cases = [("RelativeForce", RelativeForce(tolerance_force = 1e-2)),
                      ("Leiden", LeidenAcceleration(tolerance_acceleration = 1e-8)),
                      ("KineticEnergy", KineticEnergy(tolerance_energy = 1e-6)),
                      ("RestartTest", RestartTest()),
                      ("custom", state -> state.index_step >= 5000)]
    rattlers_cases = [("ContactCount", ContactCount()),
                      ("ContactCount-no-cone", ContactCount(use_cone_test = false)),
                      ("TwoContact", TwoContact()),
                      ("ForceFloor", ForceFloor(floor_force = 1e-3)),
                      ("Unresolved", Unresolved(floor_force = 1e-6)),
                      ("nothing", nothing),
                      ("custom", packing -> falses(length(packing.diameters)))]
    algorithm_cases = [("FIRE", FIRE()), ("DD-centered", DampedDynamics()),
                       ("DD-lagged", DampedDynamics(integrator = :lagged_velocity_verlet)),
                       ("DD-euler", DampedDynamics(integrator = :semi_implicit_euler))]
    for (criteria_name, convergence_criteria) in criteria_cases,
        (rattlers_name, rattlers_criteria) in rattlers_cases,
        (algorithm_name, algorithm) in algorithm_cases,
        friction_case in (("off", nothing),
                          ("on", CundallStrack(coefficient_friction = 0.5))),
        dimension in (2, 3), boundary_case in (("Periodic", Periodic()), ("Walls", Walls()))
        index_attempt += 1
        name =
            "$criteria_name|$rattlers_name|$algorithm_name|" *
            "friction=$(friction_case[1])|D$dimension|$(boundary_case[1])"
        run_attempt("convergence", index_attempt, name,
                    build_options(dimension = dimension,
                                  particles_number = choose_particles_number(dimension),
                                  convergence_criteria = convergence_criteria,
                                  rattlers_criteria = rattlers_criteria,
                                  algorithm = algorithm, friction_model = friction_case[2],
                                  boundary = boundary_case[2], steps_number_max = 20_000))
    end
end

# --- block: protocol --------------------------------------------------------
function run_block_protocol()
    println("== protocol: initial fraction x strain step x D x boundary ==")
    index_attempt = 0
    for fraction_packing_initial in (0.05, 0.15, 0.25, 0.30),
        strain_step in (1e-3, 5e-3, 1e-2, 5e-2), dimension in (2, 3),
        boundary_case in (("Periodic", Periodic()), ("Walls", Walls()))
        index_attempt += 1
        name =
            "phi0=$fraction_packing_initial|strain=$strain_step|" *
            "D$dimension|$(boundary_case[1])"
        run_attempt("protocol", index_attempt, name,
                    build_options(
                        dimension = dimension,
                        particles_number = choose_particles_number(dimension),
                        initial_state = Dilute(fraction_packing = fraction_packing_initial),
                        protocol = IsotropicCompression(strain_step = strain_step),
                        boundary = boundary_case[2]))
    end
end

# --- block: timestep --------------------------------------------------------
function run_block_timestep()
    println("== timestep: rule x friction x D x boundary ==")
    index_attempt = 0
    timestep_cases =
        [("CollisionTime-1/20", CollisionTime(fraction_collision_time = 1 / 20)),
         ("CollisionTime-1/50", CollisionTime(fraction_collision_time = 1 / 50)),
         ("CollisionTime-1/100", CollisionTime(fraction_collision_time = 1 / 100)),
         ("CollisionTime-1/200", CollisionTime(fraction_collision_time = 1 / 200)),
         ("fixed-1e-3", 1e-3), ("fixed-1e-2", 1e-2), ("fixed-1e-1", 1e-1)]
    for (rule_name, timestep_rule) in timestep_cases,
        friction_case in (("off", nothing),
                          ("on", CundallStrack(coefficient_friction = 0.5))),
        dimension in (2, 3), boundary_case in (("Periodic", Periodic()), ("Walls", Walls()))
        index_attempt += 1
        name = "$rule_name|friction=$(friction_case[1])|D$dimension|$(boundary_case[1])"
        run_attempt("timestep", index_attempt, name,
                    build_options(dimension = dimension,
                                  particles_number = choose_particles_number(dimension),
                                  timestep = timestep_rule,
                                  friction_model = friction_case[2],
                                  boundary = boundary_case[2], steps_number_max = 20_000))
    end
end

# --- block: targets ---------------------------------------------------------
function run_block_targets()
    println("== targets: target pressure x band x tolerance x D ==")
    index_attempt = 0
    for pressure_target in (1e-2, 1e-3, 1e-4, 1e-5),
        tolerance_pressure in (1e-1, 1e-2, 1e-4), tolerance_force in (1e-3, 1e-5),
        dimension in (2, 3)
        index_attempt += 1
        name =
            "P=$pressure_target|band=$tolerance_pressure|tol=$tolerance_force|D$dimension"
        run_attempt("targets", index_attempt, name,
                    build_options(dimension = dimension,
                                  particles_number = choose_particles_number(dimension),
                                  target = Pressure(pressure_target),
                                  tolerance_pressure = tolerance_pressure,
                                  convergence_criteria = RelativeForce(tolerance_force =
                                                                           tolerance_force),
                                  steps_number_max = 200_000))
    end
end

# --- block: recording and output -------------------------------------------
function run_block_recording()
    println("== recording: mode x boundary x friction x D ==")
    index_attempt = 0
    mktempdir() do directory
        for recording_mode in ("snapshots", "restart", "movie", "all-three"),
            boundary_case in (("Periodic", Periodic()), ("Walls", Walls())),
            friction_case in (("off", nothing),
                              ("on", CundallStrack(coefficient_friction = 0.5))),
            dimension in (2, 3)
            index_attempt += 1
            options_extra = Dict{Symbol,Any}()
            restart_path = joinpath(directory, "restart-$(index_attempt).h5")
            movie_path = joinpath(directory, "movie-$(index_attempt).mp4")
            recording_mode in ("snapshots", "all-three") &&
                (options_extra[:snapshots] = Snapshots(every = 2000))
            recording_mode in ("restart", "all-three") &&
                (options_extra[:restart_file] = RestartFile(restart_path; every = 2000))
            recording_mode in ("movie", "all-three") &&
                (options_extra[:movie] = Movie(movie_path; every = 4000, size_pixels = 160))
            name =
                "$recording_mode|$(boundary_case[1])|" *
                "friction=$(friction_case[1])|D$dimension"
            status = run_attempt("recording", index_attempt, name,
                                 build_options(dimension = dimension,
                                               particles_number =
                                                   choose_particles_number(dimension),
                                               boundary = boundary_case[2],
                                               friction_model = friction_case[2],
                                               steps_number_max = 60_000; options_extra...))
            if status == "ok" && recording_mode in ("restart", "all-three") &&
               isfile(restart_path)
                run_attempt("recording", index_attempt,
                            "continue|$recording_mode|$(boundary_case[1])|" *
                            "friction=$(friction_case[1])|D$dimension",
                            (restart_packing = restart_path, steps_number_max = 20_000))
            end
            recording_mode in ("movie", "all-three") && status == "ok" &&
            !isfile(movie_path) &&
                push!(FAILURES, "recording | $name | movie file missing")
        end
        # write_packing matrix on one small packing
        packing_base = pack(; build_options(particles_number = 32)...)
        index_file = 0
        for format in (:hdf5, :csv),
            compression in (nothing, :gzip, (:gzip, 1), (:gzip, 9)),
            rattlers_file in (false, true)
            format === :csv && compression !== nothing && continue
            index_file += 1
            path = joinpath(directory, "out$(index_file).$(format === :csv ? "csv" : "h5")")
            name = "write|$format|compression=$compression|rattlers=$rattlers_file"
            time_started = time()
            status, detail = "ok", ""
            try
                write_packing(path, packing_base; format = format,
                              compression = compression, rattlers_file = rattlers_file,
                              overwrite = true)
                if format === :hdf5 && rattlers_file
                    isfile(SoftPack.build_path_rattlers_file(path)) ||
                        error("the rattlers file was not written")
                end
                overwrite_path = joinpath(
                    directory, "overwrite$(index_file).$(format === :csv ? "csv" : "h5")")
                write_packing(overwrite_path, packing_base; format = format,
                              compression = compression, rattlers_file = rattlers_file)
                write_packing(overwrite_path, packing_base; format = format,
                              compression = compression, rattlers_file = rattlers_file,
                              overwrite = true)
            catch exception
                status = "error"
                detail = replace(sprint(showerror, exception), "\n" => " ")[1:min(end, 240)]
                push!(FAILURES, "recording | $name | $detail")
            end
            write_csv_row("recording", index_attempt + index_file, name, status, detail,
                          time() - time_started)
        end
    end
end

# --- block: restart round trips -------------------------------------------
function run_block_restart()
    println("== restart: source x D x boundary x friction x algorithm ==")
    index_attempt = 0
    mktempdir() do directory
        for source_kind in ("mid-run", "final-h5"), dimension in (2, 3),
            boundary_case in (("Periodic", Periodic()), ("Walls", Walls())),
            friction_case in (("off", nothing),
                              ("on", CundallStrack(coefficient_friction = 0.5))),
            algorithm_case in (("FIRE", FIRE()), ("DD", DampedDynamics()))
            source_kind == "final-h5" && algorithm_case[1] == "DD" && continue
            index_attempt += 1
            path = joinpath(directory, "source-$(index_attempt).h5")
            options_shared = build_options(
                dimension = dimension,
                particles_number = choose_particles_number(dimension),
                boundary = boundary_case[2], friction_model = friction_case[2])
            name =
                "$source_kind|D$dimension|$(boundary_case[1])|" *
                "friction=$(friction_case[1])|$(algorithm_case[1])"
            if source_kind == "mid-run"
                status = run_attempt("restart", index_attempt, "first|$name",
                                     build_options(
                                         ; options_shared..., algorithm = algorithm_case[2],
                                         restart_file = RestartFile(path; every = 50),
                                         steps_number_max = 300))
                isfile(path) || push!(FAILURES, "restart | $name | no restart file")
            else
                status = run_attempt("restart", index_attempt, "first|$name",
                                     build_options(; options_shared...,
                                                   algorithm = algorithm_case[2],
                                                   convergence_criteria = RelativeForce(
                                                       tolerance_force = 1e-2),
                                                   steps_number_max = 20_000))
                if status == "ok"
                    packing = pack(; build_options(; options_shared...,
                                                   algorithm = algorithm_case[2],
                                                   convergence_criteria = RelativeForce(
                                                       tolerance_force = 1e-2))...)
                    write_packing(path, packing; overwrite = true)
                else
                    push!(FAILURES, "restart | $name | first run $status")
                end
            end
            if isfile(path)
                run_attempt("restart", index_attempt, "continue|$name",
                            (restart_packing = path, steps_number_max = 20_000))
            end
        end
    end
end

# --- block: size rules ------------------------------------------------------
function run_block_sizes()
    println("== sizes: distribution parameters x D ==")
    index_attempt = 0
    for dimension in (2, 3), ratio_diameter in (1.0, 1.4, 2.0, 5.0),
        fraction_small in (0.0, 0.25, 0.5, 1.0)
        index_attempt += 1
        name = "bidisperse|ratio=$ratio_diameter|fraction=$fraction_small|D$dimension"
        run_attempt("sizes", index_attempt, name,
                    build_options(dimension = dimension,
                                  particles_number = choose_particles_number(dimension),
                                  particles_size_distribution =
                                      Bidisperse(ratio_diameter = ratio_diameter,
                                                 fraction_small = fraction_small)))
    end
    for dimension in (2, 3), spread_diameter in (0.0, 0.2, 0.5, 0.9),
        diameter_mean in (0.5, 1.0, 2.0)
        index_attempt += 1
        name = "polydisperse|spread=$spread_diameter|mean=$diameter_mean|D$dimension"
        run_attempt("sizes", index_attempt, name,
                    build_options(dimension = dimension,
                                  particles_number = choose_particles_number(dimension),
                                  particles_size_distribution = UniformPolydisperse(
                                      diameter_mean = diameter_mean,
                                      spread_diameter = spread_diameter)))
    end
    for dimension in (2, 3), diameter in (0.5, 1.0, 2.0)
        index_attempt += 1
        name = "monodisperse|diameter=$diameter|D$dimension"
        run_attempt("sizes", index_attempt, name,
                    build_options(dimension = dimension,
                                  particles_number = choose_particles_number(dimension),
                                  particles_size_distribution = Monodisperse(diameter =
                                                                                 diameter)))
    end
    for dimension in (2, 3)
        particles_number = choose_particles_number(dimension)
        pattern_cases = [("ones", ones(particles_number)),
                         ("alternating", [isodd(index_particle) ? 1.0 : 1.4
                                          for index_particle in 1:particles_number]),
                         ("half-small", [index_particle <= particles_number ÷ 2 ? 0.5 : 1.0
                                         for index_particle in 1:particles_number]),
                         ("one-large", [1.4; fill(1.0, particles_number - 1)])]
        for (pattern_name, diameters) in pattern_cases
            index_attempt += 1
            name = "custom-$pattern_name|D$dimension"
            run_attempt("sizes", index_attempt, name,
                        build_options(dimension = dimension,
                                      particles_number = particles_number,
                                      particles_diameters = diameters))
        end
    end
end

# --- block: small systems and seeds ---------------------------------------
function run_block_small()
    println("== small: N x D x boundary x friction, and seeds x D x boundary ==")
    index_attempt = 0
    for particles_number in (2, 3, 4, 8, 16, 32), dimension in (2, 3),
        boundary_case in (("Periodic", Periodic()), ("Walls", Walls())),
        friction_case in (("off", nothing),
                          ("on", CundallStrack(coefficient_friction = 0.5)))
        index_attempt += 1
        name =
            "N$particles_number|D$dimension|$(boundary_case[1])|" *
            "friction=$(friction_case[1])"
        # periodic boxes with N <= 4 are a documented refusal (nearest-image guard);
        # the default dilute fraction is also too dense for a two-sphere wall box.
        is_refusal_expected = boundary_case[1] == "Periodic" && particles_number <= 4
        run_attempt("small", index_attempt, name,
                    build_options(
                        dimension = dimension, particles_number = particles_number,
                        boundary = boundary_case[2], friction_model = friction_case[2],
                        initial_state = Dilute(fraction_packing =
                                                   particles_number <= 4 ? 0.15 : 0.25),
                        steps_number_max = 60_000);
                    expect_refusal = is_refusal_expected)
    end
    for seed in (0, 1, 2, 7, 2^31 - 1), dimension in (2, 3),
        boundary_case in (("Periodic", Periodic()), ("Walls", Walls()))
        index_attempt += 1
        name = "seed$seed|D$dimension|$(boundary_case[1])"
        run_attempt("small", index_attempt, name,
                    build_options(dimension = dimension,
                                  particles_number = choose_particles_number(dimension),
                                  seed = seed, boundary = boundary_case[2]))
    end
    # particles_number is ignored when an explicit diameter list is given
    for dimension in (2, 3), boundary_case in (("Periodic", Periodic()), ("Walls", Walls()))
        index_attempt += 1
        particles_number = choose_particles_number(dimension)
        name = "diameters-count-mismatch|D$dimension|$(boundary_case[1])"
        run_attempt("small", index_attempt, name,
                    build_options(
                        dimension = dimension, particles_number = 2particles_number,
                        particles_diameters = [isodd(index_particle) ? 1.0 : 1.4
                                               for index_particle in 1:particles_number],
                        boundary = boundary_case[2]))
    end
end

# --- block: stiffness and friction parameters -----------------------------
function run_block_stiffness()
    println("== stiffness: law x stiffness x D x friction ==")
    index_attempt = 0
    for law_case in (("Hookean", Hookean), ("Hertzian", Hertzian)),
        stiffness in (1e-2, 1.0, 1e2), dimension in (2, 3),
        friction_case in (("off", nothing),
                          ("on", CundallStrack(coefficient_friction = 0.5)))
        index_attempt += 1
        name = "$(law_case[1])|k=$stiffness|D$dimension|friction=$(friction_case[1])"
        run_attempt("stiffness", index_attempt, name,
                    build_options(dimension = dimension,
                                  particles_number = choose_particles_number(dimension),
                                  law_contact = law_case[2](stiffness = stiffness),
                                  friction_model = friction_case[2]))
    end
end

function run_block_friction()
    println("== friction: contact x model x coefficient x D ==")
    index_attempt = 0
    model_cases = [("CS-matched", :matched), ("CS-ratio0.5", 0.5), ("Mindlin", :mindlin)]
    for contact_case in (("Hookean", Hookean()), ("Hertzian", Hertzian())),
        (model_name, model_kind) in model_cases,
        coefficient_friction in (0.0, 0.1, 0.5, 1.0), dimension in (2, 3)
        model_kind === :mindlin && contact_case[1] == "Hookean" && continue
        index_attempt += 1
        friction_model = model_kind === :mindlin ?
                         Mindlin(coefficient_friction = coefficient_friction) :
                         CundallStrack(coefficient_friction = coefficient_friction,
                                       ratio_stiffness = model_kind)
        name = "$(contact_case[1])|$model_name|mu=$coefficient_friction|D$dimension"
        run_attempt("friction", index_attempt, name,
                    build_options(dimension = dimension,
                                  particles_number = choose_particles_number(dimension),
                                  law_contact = contact_case[2],
                                  friction_model = friction_model))
    end
end

# --- block: determinism -----------------------------------------------------
function run_block_determinism()
    println("== determinism: every reported setting must reproduce bit for bit ==")
    cases = [("default D2", build_options()),
             ("default D3", build_options(dimension = 3, particles_number = 64)),
             ("walls friction",
              build_options(boundary = Walls(),
                            friction_model = CundallStrack(coefficient_friction = 0.5))),
             ("Hertzian Mindlin",
              build_options(law_contact = Hertzian(),
                            friction_model = Mindlin(coefficient_friction = 0.5))),
             ("DD drag",
              build_options(algorithm = DampedDynamics(drag_model = StokesDrag(
                                                           rate_drag_velocity = 1.0)))),
             ("polydisperse",
              build_options(particles_size_distribution =
                                UniformPolydisperse(spread_diameter = 0.5))),
             ("Density 3D",
              build_options(dimension = 3, particles_number = 64, mass_rule = Density())),
             ("custom diameters",
              build_options(particles_diameters = [isodd(index_particle) ? 1.0 : 1.4
                                                   for index_particle in 1:32])),
             ("seed 7", build_options(seed = 7)),
             ("Leiden",
              build_options(convergence_criteria =
                                LeidenAcceleration(tolerance_acceleration = 1e-10))),]
    for (index_attempt, (name, options)) in enumerate(cases)
        time_started = time()
        status, detail = "ok", ""
        packing_first = nothing
        try
            packing_first = pack(; options...)
            packing_second = pack(; options...)
            isequal(packing_first.positions, packing_second.positions) ||
                error("positions differ between runs")
            isequal(packing_first.forces, packing_second.forces) ||
                error("forces differ between runs")
            isequal(packing_first.pressure, packing_second.pressure) ||
                error("pressure differs between runs")
            isequal(packing_first.fraction_packing, packing_second.fraction_packing) ||
                error("packing fraction differs between runs")
            isequal(packing_first.contacts_number_per_particle,
                    packing_second.contacts_number_per_particle) ||
                error("contact number differs between runs")
            isequal(packing_first.is_rattler, packing_second.is_rattler) ||
                error("rattlers differ between runs")
            isequal(packing_first.steps_number, packing_second.steps_number) ||
                error("step count differs between runs")
        catch exception
            status = "invalid"
            detail = replace(sprint(showerror, exception), "\n" => " ")[1:min(end, 240)]
            push!(FAILURES, "determinism | $name | $detail")
            println("  FAIL determinism / ", name, ": ", detail)
        end
        observer = ATTEMPT_OBSERVER[]
        observer === nothing ||
            observer("determinism", index_attempt, name, status, packing_first,
                     time() - time_started)
        write_csv_row("determinism", index_attempt, name, status, detail,
                      time() - time_started)
    end
end

# --- block: deep random combinations --------------------------------------
function run_block_deep()
    println("== deep: 150 random full combinations of every axis ==")
    random_number_generator = MersenneTwister(20261128)
    for index_attempt in 1:150
        parameters = build_pack_parameters_random(random_number_generator)
        format_type_name(setting) =
            setting === nothing ? "none" : string(nameof(typeof(setting)))
        name = "D$(parameters.dimension)|$(format_type_name(parameters.law_contact))|" *
               "friction=$(format_type_name(parameters.friction_model))|" *
               "$(format_type_name(parameters.mass_rule))|" *
               "$(format_type_name(parameters.boundary))|" *
               "$(format_type_name(parameters.algorithm))|RelativeForce0.1|" *
               "$(format_type_name(parameters.rattlers_criteria))|seed=$(parameters.seed)"
        # Hold convergence and step size fixed so a random sample still reaches the
        # compression, rattler and output paths; the other axes stay random.
        options = merge(collect_options(parameters),
                        (convergence_criteria = RelativeForce(tolerance_force = 0.1),
                         timestep = CollisionTime(fraction_collision_time = 1 / 50),
                         steps_number_max = 30_000, snapshots = nothing, movie = nothing,
                         restart_file = nothing))
        run_attempt("deep", index_attempt, name, options)
    end
end

# --- block: settings serialization matrix ---------------------------------
function run_block_serialization()
    println("== serialization: 250 random settings through format_settings_toml and back " *
            "==")
    random_number_generator = MersenneTwister(20261129)
    for index_attempt in 1:250
        time_started = time()
        status, detail = "ok", ""
        try
            parameters_original = build_pack_parameters_random(random_number_generator)
            parameters_restored = SoftPack.parse_pack_parameters(
                TOML.parse(SoftPack.format_settings_toml(parameters_original)))
            settings_changed = String[]
            for setting_name in SoftPack.SETTING_NAMES
                are_settings_equal(getfield(parameters_original, setting_name),
                                   getfield(parameters_restored, setting_name)) ||
                    push!(settings_changed, string(setting_name))
            end
            if !isempty(settings_changed)
                status, detail = "invalid",
                                 "fields changed: " * join(settings_changed, ", ")
                push!(FAILURES, "serialization | $index_attempt | $detail")
                println("  FAIL serialization / ", index_attempt, ": ", detail)
            end
        catch exception
            status = "error"
            detail = replace(sprint(showerror, exception), "\n" => " ")[1:min(end, 240)]
            push!(FAILURES, "serialization | $index_attempt | $detail")
            println("  FAIL serialization / ", index_attempt, ": ", detail)
        end
        write_csv_row("serialization", index_attempt, "random settings", status, detail,
                      time() - time_started)
    end
end

const BLOCKS = Dict(
    "physics" => run_block_physics,
    "algorithm" => run_block_algorithm,
    "convergence" => run_block_convergence,
    "protocol" => run_block_protocol,
    "timestep" => run_block_timestep,
    "targets" => run_block_targets,
    "recording" => run_block_recording,
    "restart" => run_block_restart,
    "sizes" => run_block_sizes,
    "small" => run_block_small,
    "stiffness" => run_block_stiffness,
    "friction" => run_block_friction,
    "deep" => run_block_deep,
    "serialization" => run_block_serialization,
    "determinism" => run_block_determinism,
)

const BLOCKS_ORDER = ["physics", "algorithm", "convergence", "protocol", "timestep",
                      "targets", "sizes", "small", "stiffness", "friction", "deep",
                      "serialization", "recording", "restart", "determinism"]

function main(arguments)
    blocks_requested = isempty(arguments) ? ["all"] : arguments
    if "all" in blocks_requested
        blocks_requested = BLOCKS_ORDER
    end
    time_started = time()
    for name in blocks_requested
        haskey(BLOCKS, name) ||
            error("unknown block $name; choose from $(join(BLOCKS_ORDER, ", ")), all")
        rows_number_before = ROWS_NUMBER[]
        time_block_started = time()
        try
            BLOCKS[name]()
        catch exception
            message = replace(sprint(showerror, exception), "\n" => " ")[1:min(end, 300)]
            push!(FAILURES, "harness | $name | $message")
            println("  HARNESS FAIL ", name, ": ", message)
        end
        println(@sprintf("  %s: %d attempts in %.1f s", name,
                         ROWS_NUMBER[] - rows_number_before, time() - time_block_started))
        flush(stdout)
    end
    println()
    println(@sprintf("attempts: %d in %.1f s", ROWS_NUMBER[], time() - time_started))
    println("failures: ", length(FAILURES))
    for failure in FAILURES
        println("  ", failure)
    end
    println("geometric refusals: ", length(REFUSALS))
    for refusal in REFUSALS
        println("  ", refusal)
    end
    return isempty(FAILURES) ? 0 : 1
end

# Run the sweep when this file is the program; stay quiet when another script
# (benchmarks/shear_modulus.jl) includes it to reuse the grid.
if abspath(PROGRAM_FILE) == abspath(@__FILE__)
    exit(main(ARGS))
end
