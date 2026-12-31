# ---------------------------------------------------------------------------
#  The restart file (design §6): one HDF5 file that holds every particle, the
#  full dynamic state, the contact history, the compression state, every setting
#  and the provenance, so `restart_packing` can continue a run exactly.
# ---------------------------------------------------------------------------

"""
    RunResults

The scalar results written next to the state: the pressure and packing fraction, the
contact number and force residual, whether the run converged and why it stopped, the
scales and the time step.
"""
struct RunResults
    pressure::Float64
    fraction_packing::Float64
    contacts_number_per_particle::Float64
    force_residual::Float64
    converged::Bool
    stop_reason::Symbol
    diameter_reference::Float64
    diameter_mean::Float64
    mass_reference::Float64
    timestep::Float64
end

"The format tag every restart file carries; a file with another tag is refused."
const RESTART_FORMAT = "softpack-3"

# --- Settings serialization --------------------------------------------------

convert_setting_to_dictionary(setting::Union{Number,String,Bool}) = setting
convert_setting_to_dictionary(setting::Symbol) = string(setting)
convert_setting_to_dictionary(::Nothing) = "nothing"
convert_setting_to_dictionary(setting::AbstractVector) = collect(setting)
convert_setting_to_dictionary(setting::Dates.Period) =
    Dict("seconds" => Dates.Millisecond(setting).value / 1000)
function convert_setting_to_dictionary(setting)
    dictionary = Dict{String,Any}()
    for name in fieldnames(typeof(setting))
        dictionary[string(name)] = convert_setting_to_dictionary(getfield(setting, name))
    end
    return dictionary
end

parse_symbol_or_number(value) = value isa Number ? value : Symbol(value)
is_stored_nothing(dictionary) = dictionary == "nothing"

function parse_law_contact(dictionary)
    return dictionary["type"] == "Hookean" ? Hookean(stiffness = dictionary["stiffness"]) :
           Hertzian(stiffness = dictionary["stiffness"])
end

function parse_friction_model(dictionary)
    is_stored_nothing(dictionary) && return nothing
    if haskey(dictionary, "ratio_stiffness")
        return CundallStrack(coefficient_friction = dictionary["coefficient_friction"],
                             ratio_stiffness =
                                 parse_symbol_or_number(dictionary["ratio_stiffness"]))
    end
    return Mindlin(coefficient_friction = dictionary["coefficient_friction"],
                   ratio_poisson = dictionary["ratio_poisson"])
end

function parse_mass_rule(dictionary)
    haskey(dictionary, "density") && return Density(density = dictionary["density"])
    return EqualMass(dictionary["mass"])
end

function parse_particles_size_distribution(dictionary)
    haskey(dictionary, "diameter_small") &&
        return Bidisperse(diameter_small = dictionary["diameter_small"],
                          ratio_diameter = dictionary["ratio_diameter"],
                          fraction_small = dictionary["fraction_small"])
    haskey(dictionary, "diameter_mean") &&
        return UniformPolydisperse(diameter_mean = dictionary["diameter_mean"],
                                   spread_diameter = dictionary["spread_diameter"])
    return Monodisperse(diameter = dictionary["diameter"])
end

function parse_boundary(dictionary)
    haskey(dictionary, "has_friction") &&
        return Walls(has_friction = dictionary["has_friction"])
    return Periodic()
end

function parse_convergence_criteria(dictionary)
    dictionary == "custom" &&
        throw(ArgumentError("a user convergence function cannot be restarted"))
    type_name = dictionary["type"]
    type_name == "LeidenAcceleration" &&
        return LeidenAcceleration(tolerance_acceleration =
                                      dictionary["tolerance_acceleration"])
    type_name == "KineticEnergy" &&
        return KineticEnergy(tolerance_energy = dictionary["tolerance_energy"])
    type_name == "RestartTest" &&
        return RestartTest(steps_number_watched = Int(dictionary["steps_number_watched"]),
                           growth_force_max = Float64(dictionary["growth_force_max"]),
                           tolerance_energy = Float64(dictionary["tolerance_energy"]))
    return RelativeForce(tolerance_force = dictionary["tolerance_force"])
end

function parse_rattlers_criteria(dictionary)
    dictionary == "custom" &&
        throw(ArgumentError("a user rattlers criteria function cannot be restarted; " *
                            "pass rattlers_criteria explicitly"))
    is_stored_nothing(dictionary) && return nothing
    type_name = dictionary["type"]
    type_name == "TwoContact" && return TwoContact()
    type_name == "ContactCount" &&
        return ContactCount(use_cone_test = dictionary["use_cone_test"])
    type_name == "ForceFloor" &&
        return ForceFloor(floor_force = dictionary["floor_force"],
                          use_cone_test = dictionary["use_cone_test"])
    return Unresolved(floor_force = parse_symbol_or_number(dictionary["floor_force"]),
                      use_cone_test = dictionary["use_cone_test"])
end

function parse_damping_model(dictionary)
    is_stored_nothing(dictionary) && return nothing
    allow_attraction = dictionary["allow_attraction"]
    limit_coulomb = Symbol(dictionary["limit_coulomb"])
    haskey(dictionary, "rate_damping") &&
        return RelativeVelocityDamping(rate_damping = dictionary["rate_damping"],
                                       allow_attraction = allow_attraction,
                                       limit_coulomb = limit_coulomb)
    haskey(dictionary, "mass_tangential") &&
        return ContactDamping(ratio_damping_normal = dictionary["ratio_damping_normal"],
                              ratio_damping_tangential =
                                  dictionary["ratio_damping_tangential"],
                              mass_tangential = Symbol(dictionary["mass_tangential"]),
                              allow_attraction = allow_attraction,
                              limit_coulomb = limit_coulomb)
    return ViscousRate(rate_damping_normal = dictionary["rate_damping_normal"],
                       rate_damping_tangential = dictionary["rate_damping_tangential"],
                       allow_attraction = allow_attraction, limit_coulomb = limit_coulomb)
end

function parse_drag_model(dictionary)
    is_stored_nothing(dictionary) && return nothing
    return StokesDrag(rate_drag_velocity = dictionary["rate_drag_velocity"],
                      rate_drag_spin = dictionary["rate_drag_spin"],
                      active_during = Symbol(dictionary["active_during"]))
end

function parse_algorithm(dictionary)
    integrator = Symbol(dictionary["integrator"])
    damping_model = parse_damping_model(dictionary["damping_model"])
    drag_model = parse_drag_model(dictionary["drag_model"])
    haskey(dictionary, "timestep_max") ||
        return DampedDynamics(integrator = integrator, damping_model = damping_model,
                              drag_model = drag_model)
    return FIRE(timestep_max = dictionary["timestep_max"],
                timestep_min = dictionary["timestep_min"],
                steps_number_delay = Int(dictionary["steps_number_delay"]),
                factor_timestep_grow = dictionary["factor_timestep_grow"],
                factor_timestep_shrink = dictionary["factor_timestep_shrink"],
                coefficient_mixing = dictionary["coefficient_mixing"],
                factor_mixing_shrink = dictionary["factor_mixing_shrink"],
                uphill_steps_number_max = Int(dictionary["uphill_steps_number_max"]),
                use_inertia_correction = dictionary["use_inertia_correction"],
                use_initial_delay = dictionary["use_initial_delay"],
                integrator = integrator,
                displacement_max = Float64(dictionary["displacement_max"]),
                damping_model = damping_model, drag_model = drag_model)
end

parse_timestep_rule(dictionary) =
    dictionary isa Number ? dictionary :
    CollisionTime(fraction_collision_time = dictionary["fraction_collision_time"])

parse_restart_file(dictionary) =
    is_stored_nothing(dictionary) ? nothing :
    RestartFile(path = dictionary["path"], every = parse_interval(dictionary["every"]))

parse_snapshots(dictionary) =
    is_stored_nothing(dictionary) ? nothing :
    Snapshots(every = parse_interval(dictionary["every"]))

parse_movie(dictionary) =
    is_stored_nothing(dictionary) ? nothing :
    Movie(path = dictionary["path"], every = parse_interval(dictionary["every"]),
          size_pixels = Int(dictionary["size_pixels"]),
          frames_per_second = Int(dictionary["frames_per_second"]),
          shading = Symbol(dictionary["shading"]),
          particles_color = Symbol(dictionary["particles_color"]))

parse_interval(value) =
    value isa Dict ? Dates.Millisecond(round(Int, 1000 * value["seconds"])) : Int(value)

function parse_pack_parameters(dictionary)
    particles_diameters = dictionary["particles_diameters"]
    restart_packing = dictionary["restart_packing"]
    return remove_keywords_given(PackParameters(
        dimension = Int(dictionary["dimension"]),
        particles_number = Int(dictionary["particles_number"]),
        particles_size_distribution =
            parse_particles_size_distribution(dictionary["particles_size_distribution"]),
        particles_diameters = is_stored_nothing(particles_diameters) ? nothing :
                              Float64.(particles_diameters),
        law_contact = parse_law_contact(dictionary["law_contact"]),
        friction_model = parse_friction_model(dictionary["friction_model"]),
        mass_rule = parse_mass_rule(dictionary["mass_rule"]),
        target = Pressure(dictionary["target"]["pressure_target"]),
        boundary = parse_boundary(dictionary["boundary"]),
        initial_state =
            Dilute(fraction_packing = dictionary["initial_state"]["fraction_packing"]),
        protocol =
            IsotropicCompression(strain_step = dictionary["protocol"]["strain_step"]),
        convergence_criteria =
            parse_convergence_criteria(dictionary["convergence_criteria"]),
        tolerance_pressure = dictionary["tolerance_pressure"],
        steps_number_max = Int(dictionary["steps_number_max"]),
        failure_action = Symbol(dictionary["failure_action"]),
        restart_packing = is_stored_nothing(restart_packing) ? nothing : restart_packing,
        restart_file = parse_restart_file(dictionary["restart_file"]),
        algorithm = parse_algorithm(dictionary["algorithm"]),
        timestep = parse_timestep_rule(dictionary["timestep"]),
        rattlers_criteria = parse_rattlers_criteria(dictionary["rattlers_criteria"]),
        seed = Int(dictionary["seed"]), threads = dictionary["threads"],
        snapshots = parse_snapshots(dictionary["snapshots"]),
        movie = parse_movie(dictionary["movie"])))
end

function format_settings_toml(parameters::PackParameters)
    dictionary = convert_setting_to_dictionary(parameters)
    delete!(dictionary, "keywords_given")   # what a call was given is not a setting
    dictionary["law_contact"] = convert_typed_setting_to_dictionary(parameters.law_contact)
    dictionary["convergence_criteria"] =
        parameters.convergence_criteria isa ConvergenceCriteria ?
        convert_typed_setting_to_dictionary(parameters.convergence_criteria) : "custom"
    # A user function cannot be serialized; say so on restart instead of silently
    # dropping it and returning a packing with a different rattler treatment.
    dictionary["rattlers_criteria"] =
        parameters.rattlers_criteria === nothing ? "nothing" :
        parameters.rattlers_criteria isa RattlersCriteria ?
        convert_typed_setting_to_dictionary(parameters.rattlers_criteria) : "custom"
    io = IOBuffer()
    TOML.print(io, dictionary)
    return String(take!(io))
end

"The dictionary of a setting plus its type, for settings that share their field names."
function convert_typed_setting_to_dictionary(setting)
    dictionary = Dict{String,Any}(convert_setting_to_dictionary(setting))
    dictionary["type"] = string(nameof(typeof(setting)))
    return dictionary
end

# --- Writing -----------------------------------------------------------------

"""
    write_dataset!(file, name, data, compression_level)

Write one dataset, gzip-compressed at `compression_level` when it is not `nothing` (design
§11: compression only with gzip/deflate, the filter every HDF5 installation has).
"""
function write_dataset!(file, name::AbstractString, data, compression_level)
    if compression_level === nothing
        file[name] = data
    else
        path_parts = split(name, '/')
        group = file
        for path_part in path_parts[1:end-1]
            group = haskey(group, path_part) ? group[path_part] :
                    create_group(group, path_part)
        end
        if isempty(data)
            group[path_parts[end]] = data
        else
            HDF5.write_dataset(group, path_parts[end], data; deflate = compression_level,
                               chunk = size(data))
        end
    end
    return nothing
end

"""
    write_state(path, system, control, results)

Write the full run state to `path` in the restart format, atomically: a temporary file in
the same directory is renamed over `path` (design §6, "Safe writes"). With
`snapshots = false` the collected snapshot frames are not written; mid-run restart files
use that, since snapshots are output (§11) rather than run state.
"""
function write_state(
    path::AbstractString, system::ParticleSystem{Dimension,RotationComponents},
    control::RunControl{Dimension}, results::RunResults; compression = nothing,
    snapshots::Bool = true) where {Dimension,RotationComponents}
    compression_level = compression === nothing ? nothing :
        (compression isa Tuple ? Int(compression[2]) : 4)
    directory = dirname(abspath(path))
    isdir(directory) || mkpath(directory)
    temporary_path, io = mktemp(directory; cleanup = false)
    close(io)
    try
        h5open(temporary_path, "w") do file
            attributes(file)["format"] = RESTART_FORMAT
            attributes(file)["softpack_version"] = read_softpack_version()
            attributes(file)["softpack_commit"] = read_softpack_commit()
            attributes(file)["design_revision"] = read_design_revision()
            attributes(file)["julia_version"] = string(VERSION)
            attributes(file)["seed"] = control.parameters.seed
            # the resolved count, not what was asked: `threads = 0.5` means something
            # different on a 4-core and a 48-core machine, and a resumed run has to use
            # the count the trajectory was made with
            attributes(file)["threads_number"] = system.threads_number
            attributes(file)["random_number_generator"] = "StableRNGs.LehmerRNG"
            attributes(file)["random_number_generator_version"] =
                read_random_number_generator_version()
            attributes(file)["dimension"] = Dimension
            attributes(file)["settings"] = format_settings_toml(control.parameters)
            attributes(file)["converged"] = results.converged
            attributes(file)["stop_reason"] = string(results.stop_reason)
            attributes(file)["index_step"] = control.index_step
            attributes(file)["length_box_side"] = system.length_box_side
            attributes(file)["pressure"] = results.pressure
            attributes(file)["fraction_packing"] = results.fraction_packing
            attributes(file)["contacts_number_per_particle"] =
                results.contacts_number_per_particle
            attributes(file)["force_residual"] = results.force_residual
            attributes(file)["diameter_reference"] = results.diameter_reference
            attributes(file)["diameter_mean"] = results.diameter_mean
            attributes(file)["mass_reference"] = results.mass_reference
            attributes(file)["timestep"] = results.timestep
            write_dataset!(file, "state/particles/diameters", system.diameters,
                           compression_level)
            write_dataset!(file, "state/particles/masses", system.masses, compression_level)
            write_dataset!(file, "state/particles/moments_inertia", system.moments_inertia,
                           compression_level)
            write_dataset!(file, "state/positions",
                           build_matrix_from_vectors(system.positions), compression_level)
            write_dataset!(file, "state/velocities",
                           build_matrix_from_vectors(system.velocities), compression_level)
            write_dataset!(file, "state/rotations",
                           build_matrix_from_vectors(system.rotations), compression_level)
            write_dataset!(file, "state/spins", build_matrix_from_vectors(system.spins),
                           compression_level)
            write_dataset!(file, "state/accelerations",
                           build_matrix_from_vectors(system.accelerations),
                           compression_level)
            write_dataset!(file, "state/accelerations_angular",
                           build_matrix_from_vectors(system.accelerations_angular),
                           compression_level)
            contacts_table = system.contacts_table
            write_dataset!(file, "state/contacts_table/particles_first",
                           collect(Int64.(contacts_table.particles_first)),
                           compression_level)
            write_dataset!(file, "state/contacts_table/particles_second",
                           collect(Int64.(contacts_table.particles_second)),
                           compression_level)
            write_dataset!(file, "state/contacts_table/index_wall",
                           collect(Int64.(contacts_table.index_wall)), compression_level)
            write_dataset!(file, "state/contacts_table/is_sliding",
                           collect(UInt8.(contacts_table.is_sliding)), compression_level)
            write_dataset!(file, "state/contacts_table/forces_tangential",
                           isempty(contacts_table.forces_tangential) ? zeros(Dimension, 0) :
                           build_matrix_from_vectors(contacts_table.forces_tangential),
                           compression_level)
            # The contact history of design §7 and the rebuild schedule both live in the
            # neighbor list, so the list itself is what a restart needs. Its pair order
            # decides the order the forces are summed in, and its reference positions decide
            # when it is rebuilt next; a list rebuilt from scratch would give the same
            # physics but not the same trajectory, and the trajectory is chaotic. Note the
            # contact table stores the tangential *force*; only the list holds the spring's
            # stretch, which is what seeds the next step.
            write_neighbors_list!(file, "state/neighbors_list", system.neighbors_list,
                                  compression_level)
            compression_state = control.compression_state
            if compression_state.is_mid_trial &&
               compression_state.neighbors_list_trial_start !== nothing
                # a mid-trial file is read back as the state the trial started from
                write_dataset!(file, "state/compression_state/positions_trial_start",
                               build_matrix_from_vectors(
                                   compression_state.positions_trial_start),
                               compression_level)
                write_dataset!(file, "state/compression_state/rotations_trial_start",
                               build_matrix_from_vectors(
                                   compression_state.rotations_trial_start),
                               compression_level)
                attributes(file)["compression_length_box_side_trial_start"] =
                    compression_state.length_box_side_trial_start
                write_neighbors_list!(file,
                                      "state/compression_state/neighbors_list_trial_start",
                                      compression_state.neighbors_list_trial_start,
                                      compression_level)
                write_wall_springs!(
                    file, "state/compression_state/walls_trial_start",
                    compression_state.walls_trial_start.springs_tangential,
                    compression_state.walls_trial_start.is_sliding, compression_level)
            end
            write_wall_springs!(file, "state/walls", system.springs_wall_tangential,
                                system.is_wall_sliding, compression_level)
            attributes(file)["compression_length_box_side_accepted"] =
                compression_state.length_box_side_accepted
            attributes(file)["compression_strain_step"] = compression_state.strain_step
            attributes(file)["compressions_number_accepted"] =
                compression_state.compressions_number_accepted
            attributes(file)["compressions_number_rejected"] =
                compression_state.compressions_number_rejected
            attributes(file)["compression_is_drag_on"] = compression_state.is_drag_on
            attributes(file)["compression_is_mid_trial"] = compression_state.is_mid_trial
            attributes(file)["compression_index_step_trial_start"] =
                compression_state.index_step_trial_start
            file["state/compression_state/positions_accepted"] =
                build_matrix_from_vectors(compression_state.positions_accepted)
            if snapshots && !isempty(control.snapshot_frames)
                frames = Array{Float64}(undef, Dimension,
                                        size(control.snapshot_frames[1], 2),
                                        length(control.snapshot_frames))
                for (index_frame, frame) in enumerate(control.snapshot_frames)
                    frames[:, :, index_frame] = frame
                end
                write_dataset!(file, "snapshots/positions", frames, compression_level)
                attributes(file["snapshots/positions"])["array_order"] = "column-major"
            end
        end
        mv(temporary_path, path; force = true)
    catch
        rm(temporary_path; force = true)
        rethrow()
    end
    return nothing
end

"""
    write_wall_springs!(file, group_path, springs_tangential, is_sliding, compression_level)

Write the wall tangential springs and wall sliding flags under `group_path`: the springs as
a `Dimension` x walls x particles array and the flags as `UInt8`. Writes nothing when
there are no walls, as in a periodic box.
"""
function write_wall_springs!(file, group_path::AbstractString,
                             springs_tangential::Matrix{SVector{Dimension,Float64}},
                             is_sliding, compression_level) where {Dimension}
    size(springs_tangential, 1) > 0 || return nothing
    walls_number, particles_number = size(springs_tangential)
    springs_tangential_array = Array{Float64}(undef, Dimension, walls_number,
                                              particles_number)
    for index_wall in 1:walls_number, index_particle in 1:particles_number,
        index_axis in 1:Dimension
        springs_tangential_array[index_axis, index_wall, index_particle] =
            springs_tangential[index_wall, index_particle][index_axis]
    end
    write_dataset!(file, group_path * "/springs_tangential", springs_tangential_array,
                   compression_level)
    write_dataset!(file, group_path * "/is_sliding", collect(UInt8.(is_sliding)),
                   compression_level)
    return nothing
end

# --- Reading -----------------------------------------------------------------

"""
    restore_neighbors_list!(neighbors_list, split_columns, file, group_path)

Fill `neighbors_list` from the group written by `write_neighbors_list!`: the pairs, the
tangential stretch and sliding flag of each, and the reference positions, box side and skin
that `needs_rebuild` reads next.
"""
function restore_neighbors_list!(neighbors_list::NeighborList{Dimension}, split_columns,
                                 file, group_path::AbstractString) where {Dimension}
    empty!(neighbors_list.particles_first)
    empty!(neighbors_list.particles_second)
    empty!(neighbors_list.springs_tangential)
    empty!(neighbors_list.is_sliding)
    append!(neighbors_list.particles_first,
            Int.(read(file[group_path * "/particles_first"])))
    append!(neighbors_list.particles_second,
            Int.(read(file[group_path * "/particles_second"])))
    springs_tangential = read(file[group_path * "/springs_tangential"])
    for index_pair in eachindex(neighbors_list.particles_first)
        push!(neighbors_list.springs_tangential,
              SVector{Dimension,Float64}(
                  ntuple(index_axis -> springs_tangential[index_axis, index_pair],
                         Val(Dimension))))
    end
    append!(neighbors_list.is_sliding, Bool.(read(file[group_path * "/is_sliding"])))
    neighbors_list.positions_reference =
        split_columns(read(file[group_path * "/positions_reference"]))
    attribute_prefix = last(split(group_path, '/'))
    neighbors_list.thickness_skin =
        read(attributes(file)[attribute_prefix * "_thickness_skin"])
    neighbors_list.length_box_side =
        read(attributes(file)[attribute_prefix * "_length_box_side"])
    neighbors_list.is_periodic = read(attributes(file)[attribute_prefix * "_is_periodic"])
    return neighbors_list
end

"""
    write_neighbors_list!(file, group_path, neighbors_list, compression_level)

Write `neighbors_list` under `group_path`, with its box side, skin and periodic flag as
attributes that start with the group's own name.
"""
function write_neighbors_list!(file, group_path::AbstractString, neighbors_list,
                               compression_level)
    dimension = length(first(neighbors_list.positions_reference))
    write_dataset!(file, group_path * "/particles_first",
                   collect(Int64.(neighbors_list.particles_first)), compression_level)
    write_dataset!(file, group_path * "/particles_second",
                   collect(Int64.(neighbors_list.particles_second)), compression_level)
    write_dataset!(file, group_path * "/springs_tangential",
                   isempty(neighbors_list.springs_tangential) ? zeros(dimension, 0) :
                   build_matrix_from_vectors(neighbors_list.springs_tangential),
                   compression_level)
    write_dataset!(file, group_path * "/is_sliding",
                   collect(UInt8.(neighbors_list.is_sliding)), compression_level)
    write_dataset!(file, group_path * "/positions_reference",
                   build_matrix_from_vectors(neighbors_list.positions_reference),
                   compression_level)
    attribute_prefix = last(split(group_path, '/'))
    attributes(file)[attribute_prefix * "_thickness_skin"] = neighbors_list.thickness_skin
    attributes(file)[attribute_prefix * "_length_box_side"] = neighbors_list.length_box_side
    attributes(file)[attribute_prefix * "_is_periodic"] = neighbors_list.is_periodic
    return nothing
end

"""
    read_state(path) -> (parameters, system, control, results, provenance)

Read a restart file written by `write_state` or `write_packing`. A file whose format tag is
not `RESTART_FORMAT` is refused.
"""
function read_state(path::AbstractString)
    h5open(path, "r") do file
        file_attributes = Dict(name => read(attributes(file)[name])
                               for name in keys(attributes(file)))
        format = get(file_attributes, "format", "none")
        format == RESTART_FORMAT || throw(ArgumentError(
            "$path has the file format $(repr(format)); this version of SoftPack reads " *
            "$(repr(RESTART_FORMAT)) only"))
        parameters = parse_pack_parameters(TOML.parse(file_attributes["settings"]))
        dimension = Int(file_attributes["dimension"])
        diameters = read(file["state/particles/diameters"])
        masses = read(file["state/particles/masses"])
        moments_inertia = read(file["state/particles/moments_inertia"])
        # A file written in the middle of a compression trial holds the state the *trial*
        # started from, because the trial is what the resumed run repeats (see
        # write_checkpoint!). Those are the positions, rotations, side, neighbor list and
        # wall springs read here; the mid-trial velocities and spins are dropped, since a
        # trial starts from rest.
        is_trial_resumed = file_attributes["compression_is_mid_trial"] &&
                           haskey(file, "state/compression_state/positions_trial_start")
        positions_matrix = read(file[is_trial_resumed ?
                                     "state/compression_state/positions_trial_start" :
                                     "state/positions"])
        rotations_matrix = read(file[is_trial_resumed ?
                                     "state/compression_state/rotations_trial_start" :
                                     "state/rotations"])
        particles_number = size(positions_matrix, 2)
        split_columns(matrix) = [SVector{size(matrix, 1),Float64}(matrix[:, index_particle])
                                 for index_particle in 1:particles_number]
        positions = split_columns(positions_matrix)
        length_box_side = is_trial_resumed ?
                          file_attributes["compression_length_box_side_trial_start"] :
                          file_attributes["length_box_side"]
        system = ParticleSystem(positions, diameters, masses, length_box_side,
                                parameters.law_contact, parameters.friction_model,
                                parameters.boundary; moments_inertia = moments_inertia,
                                threads_number = Int(file_attributes["threads_number"]))
        copyto!(system.rotations, split_columns(rotations_matrix))
        if !is_trial_resumed
            copyto!(system.velocities, split_columns(read(file["state/velocities"])))
            copyto!(system.spins, split_columns(read(file["state/spins"])))
            copyto!(system.accelerations, split_columns(read(file["state/accelerations"])))
            copyto!(system.accelerations_angular,
                    split_columns(read(file["state/accelerations_angular"])))
        end
        # Restore the neighbor list verbatim: its pair order and its reference positions are
        # part of the state a chaotic trajectory needs (see write_state).
        restore_neighbors_list!(system.neighbors_list, split_columns, file,
                                is_trial_resumed ?
                                "state/compression_state/neighbors_list_trial_start" :
                                "state/neighbors_list")
        group_path_walls = is_trial_resumed ?
                           "state/compression_state/walls_trial_start" : "state/walls"
        if size(system.springs_wall_tangential, 1) > 0
            springs_wall_tangential = read(file[group_path_walls * "/springs_tangential"])
            for index_wall in axes(system.springs_wall_tangential, 1),
                index_particle in axes(system.springs_wall_tangential, 2)
                system.springs_wall_tangential[index_wall, index_particle] =
                    SVector{dimension,Float64}(
                        springs_wall_tangential[:, index_wall, index_particle])
            end
            system.is_wall_sliding .= Bool.(read(file[group_path_walls * "/is_sliding"]))
        end
        copyto!(system.positions_last, system.positions)
        copyto!(system.rotations_last, system.rotations)
        # A file written in the middle of a trial counts from the trial's start step: the
        # trial is repeated from there, so the steps it took before the checkpoint are not
        # counted twice.
        index_step_start = Int(file_attributes[is_trial_resumed ?
                                               "compression_index_step_trial_start" :
                                               "index_step"])
        control = RunControl(positions, length_box_side, parameters;
                             index_step = index_step_start,
                             timestep = file_attributes["timestep"])
        compression_state = control.compression_state
        compression_state.index_step_trial_start = index_step_start
        compression_state.length_box_side_accepted =
            file_attributes["compression_length_box_side_accepted"]
        compression_state.strain_step = file_attributes["compression_strain_step"]
        compression_state.compressions_number_accepted =
            Int(file_attributes["compressions_number_accepted"])
        compression_state.compressions_number_rejected =
            Int(file_attributes["compressions_number_rejected"])
        compression_state.is_drag_on = file_attributes["compression_is_drag_on"]
        compression_state.is_mid_trial = file_attributes["compression_is_mid_trial"]
        compression_state.is_trial_resumed = is_trial_resumed
        compression_state.positions_accepted =
            split_columns(read(file["state/compression_state/positions_accepted"]))
        results = RunResults(
            file_attributes["pressure"], file_attributes["fraction_packing"],
            file_attributes["contacts_number_per_particle"],
            file_attributes["force_residual"], file_attributes["converged"],
            Symbol(file_attributes["stop_reason"]), file_attributes["diameter_reference"],
            file_attributes["diameter_mean"], file_attributes["mass_reference"],
            file_attributes["timestep"])
        provenance = (softpack_version = file_attributes["softpack_version"],
                      softpack_commit = file_attributes["softpack_commit"],
                      julia_version = file_attributes["julia_version"],
                      seed = Int(file_attributes["seed"]))
        return parameters, system, control, results, provenance
    end
end

"""
    read_random_number_generator_version()

The version of StableRNGs that drew the run; recorded so a packing file says which
generator produced it (design §10).
"""
read_random_number_generator_version() = string(Base.pkgversion(StableRNGs))
