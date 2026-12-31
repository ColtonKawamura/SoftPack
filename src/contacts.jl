# ---------------------------------------------------------------------------
#  The force model (design §7): it owns the contact list and the contact history,
#  and hands out, after every force evaluation, one table with a row per contact.
#  The algorithm, the pressure, the convergence test and the rattler rules all
#  read that table. Velocities never enter the force model; damping stays a
#  setting of the algorithm (§7, §8).
# ---------------------------------------------------------------------------

"""
    ContactTable{Dimension}

One row per contact (design §7), as plain columns:

- `particles_first`, `particles_second`: the two particles
  (`particles_first < particles_second`); for a wall contact `particles_second` is 0 and
  `index_wall` says which wall.
- `index_wall`: 0 for a pair contact, `2 (axis - 1) + 1` for the lower wall of an axis and
  `2 (axis - 1) + 2` for the upper one.
- `normals`: unit normal, pointing from `particles_second` to `particles_first` (from the
  wall inward).
- `vectors_branch`: branch vector `r_first - r_second` (nearest image); for a wall contact
  the vector from the particle's center to the wall, of length `h`.
- `overlaps`: positive overlap of the contact.
- `stiffnesses_normal`: `dF/d(overlap)` of the normal law at this overlap.
- `stiffnesses_tangential`: `k_t` of the friction model (0 without friction).
- `forces_normal`: the elastic normal force (repulsive, positive).
- `forces_tangential`: the elastic tangential force vector on `particles_first` (0 without
  friction).
- `levers_first`, `levers_second`: the lever arms `R_i`, `R_j` (0 for a wall).
- `is_sliding`: the sliding flag stored at the end of the previous step (§7), so the
  centered integrator can assemble its damping matrix before the solve.
"""
struct ContactTable{Dimension}
    particles_first::Vector{Int}
    particles_second::Vector{Int}
    index_wall::Vector{Int}
    normals::Vector{SVector{Dimension,Float64}}
    vectors_branch::Vector{SVector{Dimension,Float64}}
    overlaps::Vector{Float64}
    stiffnesses_normal::Vector{Float64}
    stiffnesses_tangential::Vector{Float64}
    forces_normal::Vector{Float64}
    forces_tangential::Vector{SVector{Dimension,Float64}}
    levers_first::Vector{Float64}
    levers_second::Vector{Float64}
    is_sliding::Vector{Bool}
end

ContactTable{Dimension}() where {Dimension} = ContactTable{Dimension}(
    Int[], Int[], Int[], SVector{Dimension,Float64}[], SVector{Dimension,Float64}[],
    Float64[], Float64[], Float64[], Float64[], SVector{Dimension,Float64}[], Float64[],
    Float64[], Bool[])

Base.length(contacts_table::ContactTable) = length(contacts_table.particles_first)

function Base.empty!(contacts_table::ContactTable)
    for column in (contacts_table.particles_first, contacts_table.particles_second,
                   contacts_table.index_wall, contacts_table.normals,
                   contacts_table.vectors_branch, contacts_table.overlaps,
                   contacts_table.stiffnesses_normal, contacts_table.stiffnesses_tangential,
                   contacts_table.forces_normal, contacts_table.forces_tangential,
                   contacts_table.levers_first, contacts_table.levers_second,
                   contacts_table.is_sliding)
        empty!(column)
    end
    return contacts_table
end

Base.copy(contacts_table::ContactTable{Dimension}) where {Dimension} =
    ContactTable{Dimension}(
        copy(contacts_table.particles_first), copy(contacts_table.particles_second),
        copy(contacts_table.index_wall), copy(contacts_table.normals),
        copy(contacts_table.vectors_branch), copy(contacts_table.overlaps),
        copy(contacts_table.stiffnesses_normal),
        copy(contacts_table.stiffnesses_tangential), copy(contacts_table.forces_normal),
        copy(contacts_table.forces_tangential), copy(contacts_table.levers_first),
        copy(contacts_table.levers_second), copy(contacts_table.is_sliding))

# Contact laws: force, energy and stiffness as functions of the overlap (design §2).
@inline compute_force_contact(law_contact::Hookean, overlap::Float64) =
    law_contact.stiffness * overlap
@inline compute_energy_contact(law_contact::Hookean, overlap::Float64) =
    law_contact.stiffness * overlap^2 / 2
@inline compute_stiffness_contact(law_contact::Hookean, overlap::Float64) =
    law_contact.stiffness

@inline compute_force_contact(law_contact::Hertzian, overlap::Float64) =
    law_contact.stiffness * overlap * sqrt(overlap)
@inline compute_energy_contact(law_contact::Hertzian, overlap::Float64) =
    0.4 * law_contact.stiffness * overlap^2 * sqrt(overlap)
@inline compute_stiffness_contact(law_contact::Hertzian, overlap::Float64) =
    1.5 * law_contact.stiffness * sqrt(overlap)

"""
    compute_stiffness_tangential(friction_model, stiffness_normal, dimension)

`CundallStrack`: `ratio_stiffness * k_n`, with `:matched` giving `1/(1 + mR^2/I)` (1/3 in
2D, 2/7 in 3D, design §13). `Mindlin`: `eta * k_n` with
`eta = 2 (1 - nu)/(2 - nu)` (design §13).
"""
function compute_stiffness_tangential(friction_model::CundallStrack,
                                      stiffness_normal::Float64, dimension::Int)
    ratio_stiffness = friction_model.ratio_stiffness === :matched ?
        1 / (1 + compute_ratio_inertia(dimension)) : friction_model.ratio_stiffness
    return ratio_stiffness * stiffness_normal
end

function compute_stiffness_tangential(friction_model::Mindlin, stiffness_normal::Float64,
                                      dimension::Int)
    ratio_stiffness =
        2 * (1 - friction_model.ratio_poisson) / (2 - friction_model.ratio_poisson)
    return ratio_stiffness * stiffness_normal
end

"""
    ThreadBuffers{Dimension,RotationComponents}

One chunk's share of the pair loop (see `add_pair_contacts_threaded!`): a force and torque
array, a contact table, and the energy of the chunk. Allocated once per system and refilled,
so a threaded run does not allocate per force evaluation.
"""
mutable struct ThreadBuffers{Dimension,RotationComponents}
    forces::Vector{Vector{SVector{Dimension,Float64}}}
    torques::Vector{Vector{SVector{RotationComponents,Float64}}}
    contacts_tables::Vector{ContactTable{Dimension}}
    energies::Vector{Float64}
end

"""
    ParticleSystem{Dimension,RotationComponents}

Everything a run changes or reads: positions, velocities, rotations and spins, the net
elastic forces and torques, the total accelerations of the last step (the velocity Verlet
half-step state), the box side, the force model (contact law, friction model, boundary),
the neighbor list with its contact history, and the contact table of the last evaluation.
"""
mutable struct ParticleSystem{Dimension, RotationComponents, ContactLawType<:ContactLaw,
                              FrictionModelType, BoundaryType}
    positions::Vector{SVector{Dimension,Float64}}
    velocities::Vector{SVector{Dimension,Float64}}
    rotations::Vector{SVector{RotationComponents,Float64}}
    spins::Vector{SVector{RotationComponents,Float64}}
    forces::Vector{SVector{Dimension,Float64}}
    torques::Vector{SVector{RotationComponents,Float64}}
    accelerations::Vector{SVector{Dimension,Float64}}
    accelerations_angular::Vector{SVector{RotationComponents,Float64}}
    diameters::Vector{Float64}
    masses::Vector{Float64}
    moments_inertia::Vector{Float64}
    length_box_side::Float64
    law_contact::ContactLawType
    friction_model::FrictionModelType
    boundary::BoundaryType
    neighbors_list::NeighborList{Dimension}
    contacts_table::ContactTable{Dimension}
    springs_wall_tangential::Matrix{SVector{Dimension,Float64}}
    is_wall_sliding::Matrix{Bool}
    positions_last::Vector{SVector{Dimension,Float64}}
    rotations_last::Vector{SVector{RotationComponents,Float64}}
    displacements_since_last::Vector{SVector{Dimension,Float64}}
    rotations_since_last::Vector{SVector{RotationComponents,Float64}}
    energy_elastic::Float64
    force_evaluations_number::Int
    threads_number::Int
    thread_buffers::Any
end

function ParticleSystem(
    positions::Vector{SVector{Dimension,Float64}}, diameters::Vector{Float64},
    masses::Vector{Float64}, length_box_side::Float64, law_contact::ContactLaw,
    friction_model, boundary::Boundary; thickness_skin = 0.4 * minimum(diameters),
    moments_inertia = nothing, threads_number::Int = 1) where {Dimension}
    particles_number = length(positions)
    RotationComponents = count_rotation_components(Dimension)
    masses = masses
    moments_inertia = moments_inertia === nothing ?
        [compute_moment_inertia(masses[index_particle], diameters[index_particle],
                                Dimension) for index_particle in 1:particles_number] :
        moments_inertia
    translations_zero = fill(zero(SVector{Dimension,Float64}), particles_number)
    rotations_zero = fill(zero(SVector{RotationComponents,Float64}), particles_number)
    walls_number = boundary isa Periodic ? 0 : 2 * Dimension
    return ParticleSystem{Dimension, RotationComponents, typeof(law_contact),
                          typeof(friction_model), typeof(boundary)}(
        copy(positions), copy(translations_zero), copy(rotations_zero),
        copy(rotations_zero), copy(translations_zero), copy(rotations_zero),
        copy(translations_zero), copy(rotations_zero), diameters, masses, moments_inertia,
        length_box_side, law_contact, friction_model, boundary,
        NeighborList{Dimension}(thickness_skin), ContactTable{Dimension}(),
        zeros(SVector{Dimension,Float64}, walls_number, particles_number),
        falses(walls_number, particles_number), copy(positions), copy(rotations_zero),
        copy(translations_zero), copy(rotations_zero), 0.0, 0, threads_number, nothing)
end

ParticleSystem(positions::Vector{SVector{Dimension,Float64}}, diameters::Vector{Float64},
               masses::Vector{Float64}, length_box_side::Float64, law_contact::ContactLaw;
               keywords...) where {Dimension} =
    ParticleSystem(positions, diameters, masses, length_box_side, law_contact, nothing,
                   Periodic(); keywords...)

is_box_periodic(system::ParticleSystem) = system.boundary isa Periodic
has_wall_friction(system::ParticleSystem) = system.friction_model !== nothing &&
                                            system.boundary isa Walls &&
                                            system.boundary.has_friction

"""
    evaluate_forces!(system)

Refresh the neighbor list if needed, then compute every net elastic force and torque, the
elastic energy, and the contact table at the current positions. Friction springs advance
from the displacement and rotation since the last evaluation (design §7).

With `ParticleSystem(...; threads_number = n > 1)` the pair loop runs as `n` contiguous
chunks, each summed into its own force, torque and contact buffers, and the buffers are
added back in chunk order. A threaded run is reproducible at a fixed thread count — same
chunks, same order of additions, same bits — and says nothing about another count:
`threads = 1` is the default and the only setting under which a packing is bit for bit what
a single-threaded run produced.
"""
function evaluate_forces!(system::ParticleSystem{Dimension,RotationComponents}) where
    {Dimension,RotationComponents}
    # A position that is not finite means the integrator has gone unstable: the step is
    # above the stable step of some contact (design §12). The neighbor grid cannot place
    # such a particle, so stop here with the cause instead of an InexactError inside the
    # grid.
    all(position -> all(isfinite, position), system.positions) ||
    error("the run became unstable: a particle position is not finite. The time step is " *
          "above the stable step of a contact (design §12); use a smaller timestep or " *
          "less damping")
    is_periodic = is_box_periodic(system)
    needs_rebuild(system.neighbors_list, system.positions, system.length_box_side) &&
        build_neighbors_list!(system.neighbors_list, system.positions, system.diameters,
                              system.length_box_side, is_periodic)
    contacts_table = empty!(system.contacts_table)
    forces, torques = system.forces, system.torques
    fill!(forces, zero(SVector{Dimension,Float64}))
    fill!(torques, zero(SVector{RotationComponents,Float64}))
    displacements_since_last, rotations_since_last = system.displacements_since_last,
                                                     system.rotations_since_last
    @inbounds for index_particle in eachindex(system.positions)
        displacements_since_last[index_particle] = compute_separation(
            system.positions[index_particle], system.positions_last[index_particle],
            system.length_box_side, is_periodic)
        rotations_since_last[index_particle] =
            system.rotations[index_particle] - system.rotations_last[index_particle]
    end
    neighbors_list = system.neighbors_list
    energy_elastic = if system.threads_number > 1
        add_pair_contacts_threaded!(system, neighbors_list, displacements_since_last,
                                    rotations_since_last, forces, torques, contacts_table)
    else
        add_pair_contacts!(system, neighbors_list, displacements_since_last,
                           rotations_since_last, 1, length(neighbors_list.particles_first),
                           forces, torques, contacts_table)
    end
    if system.boundary isa Walls
        energy_elastic += add_wall_contacts!(system, contacts_table,
                                             displacements_since_last, rotations_since_last)
    end
    copyto!(system.positions_last, system.positions)
    copyto!(system.rotations_last, system.rotations)
    system.energy_elastic = energy_elastic
    system.force_evaluations_number += 1
    return system
end

"""
    add_pair_contacts!(system, neighbors_list, displacements_since_last,
                       rotations_since_last, index_pair_first, index_pair_last, forces,
                       torques, contacts_table) ->
        energy_elastic

The pair loop over neighbor-list entries `index_pair_first:index_pair_last`: adds into the
`forces`, `torques` and `contacts_table` it is handed and returns the elastic energy of
those contacts. A pair updates only its own contact history and the two particles it
touches, so disjoint ranges of the list can run at the same time.
"""
function add_pair_contacts!(system::ParticleSystem{Dimension}, neighbors_list,
                            displacements_since_last, rotations_since_last,
                            index_pair_first::Int, index_pair_last::Int, forces, torques,
                            contacts_table::ContactTable{Dimension}) where {Dimension}
    energy_elastic = 0.0
    length_box_side = system.length_box_side
    is_periodic = is_box_periodic(system)
    @inbounds for index_pair in index_pair_first:index_pair_last
        index_first = neighbors_list.particles_first[index_pair]
        index_second = neighbors_list.particles_second[index_pair]
        vector_branch = compute_separation(system.positions[index_first],
                                           system.positions[index_second], length_box_side,
                                           is_periodic)
        distance_contact =
            (system.diameters[index_first] + system.diameters[index_second]) / 2
        distance_squared = dot_in_order(vector_branch, vector_branch)
        if distance_squared >= distance_contact^2
            neighbors_list.springs_tangential[index_pair] = zero(SVector{Dimension,Float64})
            neighbors_list.is_sliding[index_pair] = false
            continue
        end
        distance = sqrt(distance_squared)
        overlap = distance_contact - distance
        normal = vector_branch / distance
        force_normal = compute_force_contact(system.law_contact, overlap)
        stiffness_normal = compute_stiffness_contact(system.law_contact, overlap)
        lever_first = system.diameters[index_first] / 2
        lever_second = system.diameters[index_second] / 2
        vector_arm_first = -lever_first * normal          # center to contact point
        vector_arm_second = lever_second * normal
        force_tangential = zero(SVector{Dimension,Float64})
        stiffness_tangential = 0.0
        # the previous step's flag (§7)
        was_sliding = neighbors_list.is_sliding[index_pair]
        if system.friction_model !== nothing
            stiffness_tangential = compute_stiffness_tangential(system.friction_model,
                                                                stiffness_normal, Dimension)
            displacement_spring_tangential =
                project_onto_plane(neighbors_list.springs_tangential[index_pair], normal)
            displacement_relative = displacements_since_last[index_first] -
                                    displacements_since_last[index_second]
            displacement_tangential_since_last =
                project_onto_plane(displacement_relative, normal) +
                cross_spin_with_position(rotations_since_last[index_first],
                                         vector_arm_first) -
                cross_spin_with_position(rotations_since_last[index_second],
                                         vector_arm_second)
            displacement_spring_tangential += displacement_tangential_since_last
            length_spring_tangential =
                sqrt(dot_in_order(displacement_spring_tangential,
                                  displacement_spring_tangential))
            force_tangential_max = system.friction_model.coefficient_friction * force_normal
            if stiffness_tangential * length_spring_tangential >
               force_tangential_max &&
               length_spring_tangential > 0
                displacement_spring_tangential *=
                    force_tangential_max /
                    (stiffness_tangential * length_spring_tangential)
                neighbors_list.is_sliding[index_pair] = true
            else
                neighbors_list.is_sliding[index_pair] = false
            end
            neighbors_list.springs_tangential[index_pair] = displacement_spring_tangential
            force_tangential = -stiffness_tangential * displacement_spring_tangential
            forces[index_first] += force_tangential
            forces[index_second] -= force_tangential
            torques[index_first] += cross_position_with_force(vector_arm_first,
                                                              force_tangential)
            torques[index_second] += cross_position_with_force(vector_arm_second,
                                                               -force_tangential)
        end
        forces[index_first] += force_normal * normal
        forces[index_second] -= force_normal * normal
        energy_elastic += compute_energy_contact(system.law_contact, overlap)
        push!(contacts_table.particles_first, index_first)
        push!(contacts_table.particles_second, index_second)
        push!(contacts_table.index_wall, 0)
        push!(contacts_table.normals, normal)
        push!(contacts_table.vectors_branch, vector_branch)
        push!(contacts_table.overlaps, overlap)
        push!(contacts_table.stiffnesses_normal, stiffness_normal)
        push!(contacts_table.stiffnesses_tangential, stiffness_tangential)
        push!(contacts_table.forces_normal, force_normal)
        push!(contacts_table.forces_tangential, force_tangential)
        push!(contacts_table.levers_first, lever_first)
        push!(contacts_table.levers_second, lever_second)
        push!(contacts_table.is_sliding, was_sliding)
    end
    return energy_elastic
end

"""
    add_pair_contacts_threaded!(system, neighbors_list, displacements_since_last,
                                rotations_since_last, forces, torques, contacts_table) ->
        energy_elastic

One contiguous chunk of the pair loop per thread, then the chunks are added back in chunk
order: chunk `index_chunk` touches the particles and contacts of its own range only, and the
order of the additions is what makes a threaded run reproducible at a fixed thread count.
"""
function add_pair_contacts_threaded!(
    system::ParticleSystem{Dimension,RotationComponents}, neighbors_list,
    displacements_since_last, rotations_since_last, forces, torques,
    contacts_table::ContactTable{Dimension}) where {Dimension,RotationComponents}
    pairs_number = length(neighbors_list.particles_first)
    chunks_number = min(system.threads_number, Threads.nthreads())
    pairs_number == 0 && return 0.0
    chunks_number <= 1 &&
        return add_pair_contacts!(system, neighbors_list, displacements_since_last,
                                  rotations_since_last, 1, pairs_number, forces, torques,
                                  contacts_table)
    index_pair_first_by_chunk =
        [div(pairs_number * (index_chunk - 1), chunks_number) + 1
         for index_chunk in 1:chunks_number]
    # The buffers live in the system and are reused: allocating one force array per thread
    # per force evaluation costs more than the threading saves at these sizes.
    thread_buffers = system.thread_buffers
    if thread_buffers === nothing || length(thread_buffers.forces) != chunks_number
        thread_buffers = ThreadBuffers{Dimension,RotationComponents}(
            [fill(zero(SVector{Dimension,Float64}), length(forces))
             for _ in 1:chunks_number],
            [fill(zero(SVector{RotationComponents,Float64}), length(torques))
             for _ in 1:chunks_number],
            [ContactTable{Dimension}() for _ in 1:chunks_number], zeros(chunks_number))
        system.thread_buffers = thread_buffers
    end
    # the field is Any (a system with one thread has none), so pin the type here: without
    # this assertion every access below is dynamically dispatched and the pair loop runs
    # untyped, which was measured at ten times slower than serial
    thread_buffers = thread_buffers::ThreadBuffers{Dimension,RotationComponents}
    forces_by_chunk, torques_by_chunk, contacts_tables_by_chunk, energies_by_chunk =
        thread_buffers.forces, thread_buffers.torques, thread_buffers.contacts_tables,
        thread_buffers.energies
    for index_chunk in 1:chunks_number
        fill!(forces_by_chunk[index_chunk], zero(SVector{Dimension,Float64}))
        fill!(torques_by_chunk[index_chunk], zero(SVector{RotationComponents,Float64}))
        empty!(contacts_tables_by_chunk[index_chunk])
    end
    @sync for index_chunk in 1:chunks_number
        Threads.@spawn begin
            energies_by_chunk[index_chunk] =
                add_pair_contacts!(system, neighbors_list, displacements_since_last,
                                   rotations_since_last,
                                   index_pair_first_by_chunk[index_chunk],
                                   index_chunk == chunks_number ? pairs_number :
                                   index_pair_first_by_chunk[index_chunk + 1] - 1,
                                   forces_by_chunk[index_chunk],
                                   torques_by_chunk[index_chunk],
                                   contacts_tables_by_chunk[index_chunk])
        end
    end
    energy_elastic = 0.0
    for index_chunk in 1:chunks_number
        @inbounds for index_particle in eachindex(forces)
            forces[index_particle] += forces_by_chunk[index_chunk][index_particle]
            torques[index_particle] += torques_by_chunk[index_chunk][index_particle]
        end
        contacts_table_chunk = contacts_tables_by_chunk[index_chunk]
        append!(contacts_table.particles_first, contacts_table_chunk.particles_first)
        append!(contacts_table.particles_second, contacts_table_chunk.particles_second)
        append!(contacts_table.index_wall, contacts_table_chunk.index_wall)
        append!(contacts_table.normals, contacts_table_chunk.normals)
        append!(contacts_table.vectors_branch, contacts_table_chunk.vectors_branch)
        append!(contacts_table.overlaps, contacts_table_chunk.overlaps)
        append!(contacts_table.stiffnesses_normal, contacts_table_chunk.stiffnesses_normal)
        append!(contacts_table.stiffnesses_tangential,
                contacts_table_chunk.stiffnesses_tangential)
        append!(contacts_table.forces_normal, contacts_table_chunk.forces_normal)
        append!(contacts_table.forces_tangential, contacts_table_chunk.forces_tangential)
        append!(contacts_table.levers_first, contacts_table_chunk.levers_first)
        append!(contacts_table.levers_second, contacts_table_chunk.levers_second)
        append!(contacts_table.is_sliding, contacts_table_chunk.is_sliding)
        energy_elastic += energies_by_chunk[index_chunk]
    end
    return energy_elastic
end

"""
    add_wall_contacts!(system, contacts_table, displacements_since_last,
                       rotations_since_last) ->
        energy_elastic

Every particle's contacts with the `2D` walls (design §2). A wall is flat, rigid and does
not rotate, so its lever arm is `R_i` and only the particle's own motion advances the
friction spring. Returns the elastic wall energy.
"""
function add_wall_contacts!(
    system::ParticleSystem{Dimension}, contacts_table::ContactTable{Dimension},
    displacements_since_last, rotations_since_last) where {Dimension}
    energy_elastic = 0.0
    length_box_side = system.length_box_side
    for index_axis in 1:Dimension
        vector_axis = SVector{Dimension,Float64}(
            ntuple(index_component -> index_component == index_axis ? 1.0 : 0.0,
                   Val(Dimension)))
        for index_particle in eachindex(system.positions)
            for (wall_side, distance_wall, normal) in (
                (1, system.positions[index_particle][index_axis], vector_axis),
                (2, length_box_side - system.positions[index_particle][index_axis],
                 -vector_axis))
                index_wall = 2 * (index_axis - 1) + wall_side
                lever_first = system.diameters[index_particle] / 2
                overlap = lever_first - distance_wall
                if overlap <= 0
                    system.springs_wall_tangential[index_wall, index_particle] =
                        zero(SVector{Dimension,Float64})
                    system.is_wall_sliding[index_wall, index_particle] = false
                    continue
                end
                force_normal = compute_force_contact(system.law_contact, overlap)
                stiffness_normal = compute_stiffness_contact(system.law_contact, overlap)
                vector_arm = -lever_first * normal
                force_tangential = zero(SVector{Dimension,Float64})
                stiffness_tangential = 0.0
                was_sliding = system.is_wall_sliding[index_wall, index_particle]
                if has_wall_friction(system)
                    stiffness_tangential = compute_stiffness_tangential(
                        system.friction_model, stiffness_normal, Dimension)
                    displacement_spring_tangential = project_onto_plane(
                        system.springs_wall_tangential[index_wall, index_particle], normal)
                    displacement_tangential_since_last =
                        project_onto_plane(displacements_since_last[index_particle],
                                           normal) +
                        cross_spin_with_position(rotations_since_last[index_particle],
                                                 vector_arm)
                    displacement_spring_tangential += displacement_tangential_since_last
                    length_spring_tangential =
                        sqrt(dot_in_order(displacement_spring_tangential,
                                          displacement_spring_tangential))
                    force_tangential_max =
                        system.friction_model.coefficient_friction * force_normal
                    if stiffness_tangential * length_spring_tangential >
                       force_tangential_max &&
                       length_spring_tangential > 0
                        displacement_spring_tangential *=
                            force_tangential_max /
                            (stiffness_tangential * length_spring_tangential)
                        system.is_wall_sliding[index_wall, index_particle] = true
                    else
                        system.is_wall_sliding[index_wall, index_particle] = false
                    end
                    system.springs_wall_tangential[index_wall, index_particle] =
                        displacement_spring_tangential
                    force_tangential =
                        -stiffness_tangential * displacement_spring_tangential
                    system.forces[index_particle] += force_tangential
                    system.torques[index_particle] +=
                        cross_position_with_force(vector_arm, force_tangential)
                end
                system.forces[index_particle] += force_normal * normal
                energy_elastic += compute_energy_contact(system.law_contact, overlap)
                push!(contacts_table.particles_first, index_particle)
                push!(contacts_table.particles_second, 0)
                push!(contacts_table.index_wall, index_wall)
                push!(contacts_table.normals, normal)
                push!(contacts_table.vectors_branch, -distance_wall * normal)
                push!(contacts_table.overlaps, overlap)
                push!(contacts_table.stiffnesses_normal, stiffness_normal)
                push!(contacts_table.stiffnesses_tangential, stiffness_tangential)
                push!(contacts_table.forces_normal, force_normal)
                push!(contacts_table.forces_tangential, force_tangential)
                push!(contacts_table.levers_first, lever_first)
                push!(contacts_table.levers_second, 0.0)
                push!(contacts_table.is_sliding, was_sliding)
            end
        end
    end
    return energy_elastic
end

"""
    compute_pressure_contact(contacts_table, length_box_side, dimension)

The elastic contact (virial) pressure `P = sum_c f_n |l| / (D V)` (design §2), with
`V = length_box_side^D`; a wall contact counts like a pair contact with `|l| = h` (§2).
"""
function compute_pressure_contact(contacts_table::ContactTable, length_box_side::Float64,
                                  dimension::Int)
    virial = 0.0
    @inbounds for index_contact in eachindex(contacts_table.forces_normal)
        virial += contacts_table.forces_normal[index_contact] *
                  sqrt(dot_in_order(contacts_table.vectors_branch[index_contact],
                                    contacts_table.vectors_branch[index_contact]))
    end
    return virial / (dimension * length_box_side^dimension)
end

"""
    compute_force_normal_mean(contacts_table)

The mean elastic normal force over all contacts, read as 0 when there is no contact.
"""
compute_force_normal_mean(contacts_table::ContactTable) =
    isempty(contacts_table.forces_normal) ? 0.0 :
    sum_in_order(contacts_table.forces_normal) / length(contacts_table.forces_normal)