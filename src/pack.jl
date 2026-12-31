# ---------------------------------------------------------------------------
#  pack(): the entry point (design §1, §2, §6).
# ---------------------------------------------------------------------------

"""
    pack(; keywords...) -> Packing
    pack(parameters::PackParameters) -> Packing

Make a jammed packing. With no arguments: 256 frictionless Hookean disks (2D), a 50:50
bidisperse mixture of diameter ratio 1.4, compressed isotropically with FIRE in a
periodic box from packing fraction 0.25 until the elastic contact pressure is 1e-4
within a relative 1e-4, every net force below 1e-8 of the mean contact force, rattlers
removed, seed 1. Every keyword is a field of `PackParameters`; the design doc
(`DECISIONS.md`, §0) gives each default and its reason.

`pack(restart_packing = path, ...)` continues a run from a file written by `write_packing`
or a `RestartFile`: every setting is taken from the file and only the run-control ones
(`steps_number_max`, `failure_action`, `convergence_criteria`, `restart_file`, `snapshots`,
`movie`, `tolerance_pressure`) may change (design §6). `steps_number_max` counts steps from
the step the call starts at, so a restart gets a fresh budget of that many steps counted
from the step its interrupted compression trial began (the step the file stopped at when it
was written between trials), whether or not the restart passes one.

A run that does not converge warns and returns the packing with `converged = false`
(`failure_action = :error` throws instead).

```julia
packing = pack()
packing = pack(particles_number = 1024, target = Pressure(1e-5), seed = 7)
packing = pack(friction_model = CundallStrack(coefficient_friction = 0.3),
               algorithm = DampedDynamics())
packing = pack(dimension = 3, particles_number = 512, law_contact = Hertzian(),
               friction_model = Mindlin())
packing = pack(boundary = Walls())
```
"""
function pack(; keywords...)
    restart_path = get(keywords, :restart_packing, nothing)
    restart_path === nothing && return pack(PackParameters(; keywords...))
    return resume_packing(keywords)
end

"""
    resume_packing(keywords) -> Packing

Continue a run from a restart file (design §6). Only run-control settings may differ from
the stored ones.
"""
function resume_packing(keywords)
    time_started = time()
    path = keywords[:restart_packing]
    isfile(path) || throw(ArgumentError("restart_packing = $(repr(path)) does not exist"))
    parameters_stored, system, control_previous, results_previous, provenance =
        read_state(path)
    parameters = merge_restart_settings(parameters_stored, keywords)
    # `steps_number_max` is a budget counted from the step the call starts at (design §6),
    # so an omitted one keeps the stored value and the resumed call gets that many steps
    # from the step its interrupted trial began: the budget is never raised by the steps
    # already spent.
    validate_pack_parameters(parameters)
    timestep = results_previous.timestep
    control = RunControl(copy(system.positions), system.length_box_side, parameters;
                         index_step = control_previous.index_step, timestep = timestep)
    control.compression_state = control_previous.compression_state
    context = build_convergence_context(parameters, system, timestep)
    # The file says whether its run had finished. With the same tolerances that answer still
    # holds, and evaluating the forces here would change the friction springs.
    is_tolerance_kept =
        parameters.convergence_criteria == parameters_stored.convergence_criteria &&
        parameters.tolerance_pressure == parameters_stored.tolerance_pressure
    if is_tolerance_kept && !results_previous.converged
        outcome = compress_to_target!(system, parameters, control, timestep, context)
        return finish_packing(system, parameters, control, outcome, timestep, time_started)
    end
    evaluate_forces!(system)
    pressure = compute_pressure_contact(system.contacts_table, system.length_box_side,
                                        parameters.dimension)
    pressure_band = parameters.tolerance_pressure * parameters.target.pressure_target
    state = build_run_state(system, pressure, control.index_step, parameters)
    outcome = if abs(pressure - parameters.target.pressure_target) <= pressure_band &&
                 is_converged(parameters.convergence_criteria, state, context)
        CompressionOutcome(:converged, 0,
                           control.compression_state.compressions_number_accepted,
                           control.compression_state.compressions_number_rejected,
                           control.compression_state.strain_step)
    else
        compress_to_target!(system, parameters, control, timestep, context)
    end
    return finish_packing(system, parameters, control, outcome, timestep, time_started)
end

const RESTART_CHANGEABLE_SETTINGS = (:steps_number_max, :failure_action,
                                     :convergence_criteria, :restart_file, :snapshots,
                                     :movie, :tolerance_pressure)

"""
    merge_restart_settings(parameters_stored, keywords) -> PackParameters

Start from the stored settings and apply the keywords the design lets a restart change;
any other keyword that differs from the file raises an error (design §6).
"""
function merge_restart_settings(parameters_stored::PackParameters, keywords)
    settings = Dict{Symbol,Any}(setting_name => getfield(parameters_stored, setting_name)
                                for setting_name in SETTING_NAMES)
    for (setting_name, setting_value) in pairs(keywords)
        setting_name === :restart_packing && continue
        setting_name in SETTING_NAMES ||
            throw(ArgumentError("unknown setting $(repr(setting_name))"))
        if setting_name in RESTART_CHANGEABLE_SETTINGS
            settings[setting_name] = setting_value
        else
            # A setting outside the run-control list is an error even when it equals the
            # stored value, because naming it says something about intent. The message
            # gives both values, so the caller sees what the file holds.
            throw(ArgumentError(
                      "You requested a restart with $(setting_name) = " *
                      "$(repr(setting_value)), but the restart_packing " *
                      "you passed stores $(setting_name) = " *
                      "$(repr(getfield(parameters_stored, setting_name))). A restart may " *
                      "change only $(join(RESTART_CHANGEABLE_SETTINGS, ", ")) (design " *
                      "§6)."))
        end
    end
    return remove_keywords_given(PackParameters(; settings...))
end

"""
    collect_restart_keywords(parameters::PackParameters) -> NamedTuple

The keywords a restart is given for `parameters`: `restart_packing`, and each keyword
`parameters` was built with (`parameters.keywords_given`). `merge_restart_settings` checks
them as it checks keywords, so a `PackParameters` and the matching keywords behave the same
(design §6).
"""
function collect_restart_keywords(parameters::PackParameters)
    keywords = Pair{Symbol,Any}[:restart_packing => parameters.restart_packing]
    for setting_name in parameters.keywords_given
        setting_name === :restart_packing && continue
        push!(keywords, setting_name => getfield(parameters, setting_name))
    end
    return NamedTuple(keywords)
end

function pack(parameters::PackParameters)
    validate_pack_parameters(parameters)
    parameters.restart_packing === nothing ||
        return resume_packing(collect_restart_keywords(parameters))
    time_started = time()
    random_number_generator = StableRNG(parameters.seed)
    dimension = parameters.dimension
    diameters = parameters.particles_diameters === nothing ?
                draw_diameters(parameters.particles_size_distribution,
                               parameters.particles_number, random_number_generator) :
                copy(parameters.particles_diameters)
    particles_number = length(diameters)
    diameter_reference = compute_diameter_reference(parameters, diameters)
    masses = compute_particle_masses(parameters.mass_rule, diameters, dimension)
    mass_reference = compute_mass_reference(parameters.mass_rule, masses)
    warn_tolerance_below_float64_floor(parameters, diameters, diameter_reference)
    positions, length_box_side, _, _ = place_particles_dilute(
        Val(dimension), diameters, parameters.initial_state.fraction_packing,
        random_number_generator, parameters.boundary)
    timestep = compute_timestep_start(
        parameters.timestep, masses, parameters.law_contact.stiffness, mass_reference;
        friction_model = parameters.friction_model, dimension = dimension,
        law_contact = parameters.law_contact,
        pressure_target = parameters.target.pressure_target,
        diameter_reference = diameter_reference,
        fraction_packing = dimension == 2 ? 0.84 : 0.64)
    system = ParticleSystem(positions, diameters, masses, length_box_side,
                            parameters.law_contact, parameters.friction_model,
                            parameters.boundary;
                            threads_number = count_effective_threads(parameters.threads))
    control = RunControl(positions, length_box_side, parameters; index_step = 0,
                         timestep = timestep)
    context = build_convergence_context(parameters, system, timestep)
    outcome = compress_to_target!(system, parameters, control, timestep, context)
    return finish_packing(system, parameters, control, outcome, timestep, time_started;
                          diameter_reference = diameter_reference,
                          mass_reference = mass_reference)
end

"""
    build_convergence_context(parameters, system, timestep) -> ConvergenceContext

The scales the convergence tests use, from the system's diameters and masses.
"""
function build_convergence_context(parameters::PackParameters,
                                   system::ParticleSystem{Dimension},
                                   timestep::Float64) where {Dimension}
    diameter_reference = compute_diameter_reference(parameters, system.diameters)
    diameter_mean = sum_in_order(system.diameters) / length(system.diameters)
    floor_force = compute_floor_force_compression(parameters.target.pressure_target,
                                                  diameter_reference, Dimension)
    stiffness = parameters.law_contact.stiffness
    if parameters.law_contact isa Hertzian
        overlap = estimate_overlap(parameters.law_contact, stiffness,
                                   parameters.target.pressure_target, diameter_reference,
                                   Dimension, Dimension == 2 ? 0.84 : 0.64)
        stiffness = compute_stiffness_contact(parameters.law_contact, overlap)
    end
    return ConvergenceContext(floor_force, diameter_mean, parameters.target.pressure_target,
                              diameter_reference, stiffness,
                              compute_mass_mean(system.masses), Dimension)
end

compute_mass_mean(masses) = sum_in_order(masses) / length(masses)

"""
    finish_packing(system, parameters, control, outcome, timestep, time_started;
                   diameter_reference, mass_reference)

Assemble the `Packing`: copy the analysis arrays and the contact table, apply the rattler
rule, write the final restart file, finish the movie and warn when the run did not
converge.
"""
function finish_packing(
    system::ParticleSystem{Dimension,RotationComponents}, parameters::PackParameters,
    control::RunControl{Dimension}, outcome::CompressionOutcome, timestep::Float64,
    time_started::Float64; diameter_reference::Union{Nothing,Float64} = nothing,
    mass_reference::Union{Nothing,Float64} = nothing) where {Dimension,RotationComponents}
    finish_trace!(control, system)
    contacts_table = copy(system.contacts_table)
    particles_number = length(system.diameters)
    diameter_reference = diameter_reference === nothing ?
                         compute_diameter_reference(parameters, system.diameters) :
                         diameter_reference
    mass_reference = mass_reference === nothing ? compute_mass_mean(system.masses) :
                     mass_reference
    volume_particles = compute_volume_total(system.diameters, Dimension)
    floor_force = compute_floor_force_compression(parameters.target.pressure_target,
                                                  diameter_reference, Dimension)
    force_residual =
        find_force_max(system.forces) / compute_scale_force(contacts_table, floor_force)
    converged = outcome.status === :converged
    packing = Packing{Dimension, RotationComponents, typeof(system), typeof(control),
                      typeof(control.trace)}(
        build_matrix_from_vectors(system.positions), copy(system.diameters),
        copy(system.masses), build_matrix_from_vectors(system.forces),
        build_matrix_from_vectors(system.torques), falses(particles_number), contacts_table,
        system.length_box_side,
        compute_pressure_contact(contacts_table, system.length_box_side, Dimension),
        volume_particles / system.length_box_side^Dimension,
        compute_contacts_number_per_particle(contacts_table, falses(particles_number)),
        force_residual, converged, outcome.status, control.index_step,
        outcome.compressions_number_accepted, outcome.compressions_number_rejected,
        outcome.strain_step, timestep, time() - time_started, diameter_reference,
        sum_in_order(system.diameters) / particles_number, mass_reference, parameters,
        parameters.seed, "StableRNGs.LehmerRNG", read_softpack_version(),
        read_softpack_commit(), string(VERSION), system, control, control.trace)
    is_rattler = find_rattlers(packing, parameters.rattlers_criteria)
    packing = Packing{Dimension, RotationComponents, typeof(system), typeof(control),
                      typeof(control.trace)}(
        packing.positions, packing.diameters, packing.masses, packing.forces,
        packing.torques, is_rattler, contacts_table, packing.length_box_side,
        packing.pressure, packing.fraction_packing,
        compute_contacts_number_per_particle(contacts_table, is_rattler), force_residual,
        converged, outcome.status, packing.steps_number,
        outcome.compressions_number_accepted, outcome.compressions_number_rejected,
        packing.strain_step_final, timestep, packing.runtime_seconds,
        packing.diameter_reference, packing.diameter_mean, mass_reference, parameters,
        parameters.seed, packing.random_number_generator, packing.softpack_version,
        packing.softpack_commit, packing.julia_version, system, control, control.trace)
    if parameters.restart_file !== nothing
        write_state(parameters.restart_file.path, system, control, collect_results(packing))
    end
    particles_number_remaining = particles_number - sum(is_rattler)
    contacts_number_isostatic = parameters.friction_model === nothing ?
                                2 * (Dimension * (particles_number_remaining - 1) + 1) /
                                max(particles_number_remaining, 1) :
                                Dimension + 1
    if packing.contacts_number_per_particle < contacts_number_isostatic - 1e-6
        push!(control.warnings,
              "the remaining backbone is hypostatic: z = " *
              "$(round(packing.contacts_number_per_particle, digits = 4)) against z_iso " *
              "= " *
              "$(round(contacts_number_isostatic, digits = 4))")
    end
    warn_timestep_unstable(system, timestep, parameters)
    finish_movie!(control)
    if outcome.status === :fraction_packing_max
        fraction_packing = compute_volume_total(system.diameters, Dimension) /
                           system.length_box_side^Dimension
        push!(control.warnings,
              "the target pressure $(parameters.target.pressure_target) is out of reach " *
              "below packing fraction 1: reaching it would make the particles overlap " *
              "more " *
              "than their diameter. Stopped at the last accepted packing, phi = " *
              "$(round(fraction_packing, digits = 4)); lower the target or stiffen the " *
              "contact law.")
    end
    for message in control.warnings
        @warn message
    end
    if !converged
        message =
            "pack() did not converge ($(outcome.status)) after $(packing.steps_number) " *
            "steps: P = $(@sprintf "%.4g" packing.pressure), force residual " *
            "$(@sprintf "%.2e" force_residual). The packing is returned with " *
            "converged = false."
        parameters.failure_action === :error && throw(PackingError(message, packing))
        @warn message
    end
    return packing
end

"""
    warn_timestep_unstable(system, timestep, parameters)

Warn when a contact became stiffer than the chosen step resolves (design §12): compare
the highest contact frequency with the stable step of the algorithm's integrator.
"""
function warn_timestep_unstable(system::ParticleSystem, timestep::Float64,
                                parameters::PackParameters)
    frequency_max, timestep_stable =
        compute_frequency_and_timestep_stable(system, timestep, parameters.algorithm)
    if timestep > timestep_stable
        @warn "the time step $(round(timestep; sigdigits = 3)) exceeds the stable step " *
              "$(round(timestep_stable; sigdigits = 3)) of the algorithm at the highest " *
              "contact " *
              "frequency $(round(frequency_max; sigdigits = 3)); a smaller timestep is " *
              "safer " *
              "(design §12)"
    end
    return nothing
end

read_softpack_version() = string(pkgversion(@__MODULE__))

const SOFTPACK_COMMIT_CACHED = Ref{String}("")

"""
    read_softpack_commit()

The git commit of the SoftPack source tree (with `-dirty` when it has uncommitted
changes), or `"unknown"` when it is not a git checkout.
"""
function read_softpack_commit()
    isempty(SOFTPACK_COMMIT_CACHED[]) || return SOFTPACK_COMMIT_CACHED[]
    repository_root = dirname(@__DIR__)
    commit = try
        commit_hash = readchomp(pipeline(`git -C $repository_root rev-parse HEAD`;
                                         stderr = devnull))
        status = `git -C $repository_root status --porcelain --untracked-files=no`
        is_dirty = !isempty(readchomp(pipeline(status; stderr = devnull)))
        is_dirty ? commit_hash * "-dirty" : commit_hash
    catch
        "unknown"
    end
    SOFTPACK_COMMIT_CACHED[] = commit
    return commit
end

const DESIGN_REVISION_CACHED = Ref{String}("")

"""
    read_design_revision()

The content hash of `DECISIONS.md`, the design document every default is
justified in, or `"unknown"` when it is not a git checkout.

The hash is of the document's bytes, not of a commit, so it can be compared with
`git hash-object DECISIONS.md` in any checkout: a packing made under a
different revision of the design says so in its file, even when the code and the
document were edited in different commits.
"""
function read_design_revision()
    isempty(DESIGN_REVISION_CACHED[]) || return DESIGN_REVISION_CACHED[]
    repository_root = dirname(@__DIR__)
    document_path = joinpath(repository_root, "DECISIONS.md")
    revision = try
        isfile(document_path) ||
            throw(ArgumentError("no design document in this checkout"))
        readchomp(pipeline(`git -C $repository_root hash-object $document_path`;
                           stderr = devnull))
    catch
        "unknown"
    end
    DESIGN_REVISION_CACHED[] = revision
    return revision
end