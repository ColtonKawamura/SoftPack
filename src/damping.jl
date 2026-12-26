# ---------------------------------------------------------------------------
#  Damping (design §8): the algorithm forms the dashpot coefficients from its
#  damping setting, the contact table's stiffnesses and the masses and moments of
#  inertia it holds. The force model never sees a velocity (§7).
# ---------------------------------------------------------------------------

"""
    compute_dashpot_coefficients(damping_model, contacts_table, index_contact, masses,
                                 moments_inertia, dimension) ->
        (coefficient_dashpot_normal, coefficient_dashpot_tangential)

The normal and tangential dashpot coefficients of contact `index_contact`.

- `ContactDamping`: each direction is its fraction of its own critical value,
  `gamma_n = 2 zeta_n sqrt(k_n M_n)` and `gamma_t = 2 zeta_t sqrt(k_t M_t)`, with `M_n` the
  reduced mass of the pair (the particle's mass at a wall) and `M_t` the sliding mass that
  includes the rotation (`mass_tangential = :with_rotation`) or `M_n` (`:pair`).
- `ViscousRate`: `gamma = M_n * rate` in both directions, the LAMMPS convention.
"""
function compute_dashpot_coefficients(
    damping_model::ContactDamping, contacts_table::ContactTable{Dimension},
    index_contact::Int, masses, moments_inertia, dimension::Int) where {Dimension}
    index_first = contacts_table.particles_first[index_contact]
    index_second = contacts_table.particles_second[index_contact]
    mass_normal = index_second == 0 ? masses[index_first] :
                  1 / (1 / masses[index_first] + 1 / masses[index_second])
    if index_second == 0
        mass_tangential_inverse =
            1 / masses[index_first] +
            contacts_table.levers_first[index_contact]^2 / moments_inertia[index_first]
    else
        mass_tangential_inverse =
            1 / masses[index_first] + 1 / masses[index_second] +
            contacts_table.levers_first[index_contact]^2 / moments_inertia[index_first] +
            contacts_table.levers_second[index_contact]^2 / moments_inertia[index_second]
    end
    mass_tangential = damping_model.mass_tangential === :pair ?
        mass_normal : 1 / mass_tangential_inverse
    coefficient_dashpot_normal =
        2 * damping_model.ratio_damping_normal *
        sqrt(contacts_table.stiffnesses_normal[index_contact] * mass_normal)
    coefficient_dashpot_tangential =
        contacts_table.stiffnesses_tangential[index_contact] > 0 ?
        2 * damping_model.ratio_damping_tangential *
        sqrt(contacts_table.stiffnesses_tangential[index_contact] * mass_tangential) :
        0.0
    return coefficient_dashpot_normal, coefficient_dashpot_tangential
end

function compute_dashpot_coefficients(
    damping_model::ViscousRate, contacts_table::ContactTable{Dimension}, index_contact::Int,
    masses, moments_inertia, dimension::Int) where {Dimension}
    index_first = contacts_table.particles_first[index_contact]
    index_second = contacts_table.particles_second[index_contact]
    mass_normal = index_second == 0 ? masses[index_first] :
                  1 / (1 / masses[index_first] + 1 / masses[index_second])
    coefficient_dashpot_normal = mass_normal * damping_model.rate_damping_normal
    coefficient_dashpot_tangential =
        contacts_table.stiffnesses_tangential[index_contact] > 0 ?
        mass_normal * damping_model.rate_damping_tangential :
        0.0
    return coefficient_dashpot_normal, coefficient_dashpot_tangential
end

"""
    compute_velocity_contact(contacts_table, index_contact, velocities, spins)

The relative velocity of the two contact points, `u_i - u_j`, with the lever arms of the
table (the wall does not move).
"""
@inline function compute_velocity_contact(contacts_table::ContactTable{Dimension},
                                          index_contact::Int, velocities,
                                          spins) where {Dimension}
    index_first = contacts_table.particles_first[index_contact]
    index_second = contacts_table.particles_second[index_contact]
    normal = contacts_table.normals[index_contact]
    vector_arm_first = -contacts_table.levers_first[index_contact] * normal
    velocity_relative = velocities[index_first] +
                        cross_spin_with_position(spins[index_first], vector_arm_first)
    if index_second != 0
        vector_arm_second = contacts_table.levers_second[index_contact] * normal
        velocity_relative -= velocities[index_second] +
                             cross_spin_with_position(spins[index_second],
                                                      vector_arm_second)
    end
    return velocity_relative
end

"""
    add_contact_dashpots!(forces, torques, system, damping_model, velocities, spins)

Add the contact dashpots of `damping_model` to `forces` and `torques`, evaluated on the
given velocities and spins. `allow_attraction = false` clips the normal dashpot so the total
normal force never pulls, and a sliding contact has its tangential dashpot off (design §8).
"""
function add_contact_dashpots!(
    forces, torques, system::ParticleSystem{Dimension,RotationComponents},
    damping_model::DampingModel, velocities, spins) where {Dimension,RotationComponents}
    contacts_table = system.contacts_table
    @inbounds for index_contact in eachindex(contacts_table.particles_first)
        index_first = contacts_table.particles_first[index_contact]
        index_second = contacts_table.particles_second[index_contact]
        normal = contacts_table.normals[index_contact]
        velocity_relative = compute_velocity_contact(contacts_table, index_contact,
                                                     velocities, spins)
        speed_normal = dot_in_order(velocity_relative, normal)
        velocity_tangential = velocity_relative - speed_normal * normal
        coefficient_dashpot_normal, coefficient_dashpot_tangential =
            compute_dashpot_coefficients(damping_model, contacts_table, index_contact,
                                         system.masses, system.moments_inertia, Dimension)
        force_dashpot_normal = -coefficient_dashpot_normal * speed_normal
        if !damping_model.allow_attraction &&
           contacts_table.forces_normal[index_contact] + force_dashpot_normal < 0
            force_dashpot_normal = -contacts_table.forces_normal[index_contact]
        end
        force_dashpot_tangential = (contacts_table.is_sliding[index_contact] ||
                                    coefficient_dashpot_tangential == 0) ?
                                   zero(SVector{Dimension,Float64}) :
                                   -coefficient_dashpot_tangential * velocity_tangential
        force_dashpot = force_dashpot_normal * normal + force_dashpot_tangential
        forces[index_first] += force_dashpot
        torques[index_first] += cross_position_with_force(
            -contacts_table.levers_first[index_contact] * normal, force_dashpot_tangential)
        if index_second != 0
            forces[index_second] -= force_dashpot
            torques[index_second] += cross_position_with_force(
                contacts_table.levers_second[index_contact] * normal,
                -force_dashpot_tangential)
        end
    end
    return nothing
end

"""
    add_relative_velocity_dashpots!(forces, torques, system, damping_model, velocities,
                                    spins)

The `RelativeVelocityDamping` model: one dashpot `-gamma (v_i - v_j)` on the centers'
relative velocity, with `gamma = M_n rate`. It applies no torque (design §8).
"""
function add_relative_velocity_dashpots!(forces, torques, system::ParticleSystem{Dimension},
                                         damping_model::RelativeVelocityDamping, velocities,
                                         spins) where {Dimension}
    contacts_table = system.contacts_table
    @inbounds for index_contact in eachindex(contacts_table.particles_first)
        index_first = contacts_table.particles_first[index_contact]
        index_second = contacts_table.particles_second[index_contact]
        # A wall is at rest, so a wall contact damps the particle's own velocity, as the
        # other models and the implicit damping matrix do (DECISIONS, December 2026).
        velocity_relative = index_second == 0 ? velocities[index_first] :
                            velocities[index_first] - velocities[index_second]
        mass_normal = index_second == 0 ? system.masses[index_first] :
                      1 / (1 / system.masses[index_first] + 1 / system.masses[index_second])
        force_dashpot = -mass_normal * damping_model.rate_damping * velocity_relative
        if !damping_model.allow_attraction
            normal = contacts_table.normals[index_contact]
            force_dashpot_normal = dot_in_order(force_dashpot, normal)
            if contacts_table.forces_normal[index_contact] + force_dashpot_normal < 0
                force_dashpot += (-contacts_table.forces_normal[index_contact] -
                                  force_dashpot_normal) * normal
            end
        end
        forces[index_first] += force_dashpot
        index_second != 0 && (forces[index_second] -= force_dashpot)
    end
    return nothing
end

"""
    add_drag!(forces, torques, system, drag_model, velocities, spins)

Stokes drag: `-velocity m v` on the translation and `-spin I omega` on the rotation
(design §8).
"""
function add_drag!(forces, torques, system::ParticleSystem{Dimension},
                   drag_model::StokesDrag, velocities, spins) where {Dimension}
    @inbounds for index_particle in eachindex(forces)
        forces[index_particle] += -drag_model.rate_drag_velocity *
                                  system.masses[index_particle] * velocities[index_particle]
        torques[index_particle] += -drag_model.rate_drag_spin *
                                   system.moments_inertia[index_particle] *
                                   spins[index_particle]
    end
    return nothing
end

"""
    add_dissipation!(forces, torques, system, damping_model, drag_model, velocities, spins,
                     is_drag_on)

Elastic forces are already in `forces`/`torques`; add every dissipative channel that is on.
"""
function add_dissipation!(forces, torques, system::ParticleSystem, damping_model,
                          drag_model, velocities, spins, is_drag_on::Bool)
    if damping_model isa ContactDamping || damping_model isa ViscousRate
        add_contact_dashpots!(forces, torques, system, damping_model, velocities, spins)
    elseif damping_model isa RelativeVelocityDamping
        add_relative_velocity_dashpots!(forces, torques, system, damping_model, velocities,
                                        spins)
    end
    is_drag_on && drag_model !== nothing &&
        add_drag!(forces, torques, system, drag_model, velocities, spins)
    return nothing
end

# --- The damping matrix of the centered velocity Verlet (§8, "Integrator") ---

@inline compute_particle_offset(index_particle::Int, components_number_per_particle::Int) =
    (index_particle - 1) * components_number_per_particle

"""
    build_damping_matrix(system, damping_model, drag_model, is_drag_on)

The matrix `Gamma` of the centered velocity Verlet's solve,
`(M + dt/2 Gamma) v = M v_half + dt/2 F`. Each contact contributes
`gamma_n g_n g_n' + gamma_t (g_t1 g_t1' + g_t2 g_t2')`, with `g` the gradient of the
contact point's relative velocity with respect to the degrees of freedom; the drag adds
`a_v M` on translations and `a_s I` on rotations (design §8).
"""
function build_damping_matrix(system::ParticleSystem{Dimension,RotationComponents},
                              damping_model, drag_model,
                              is_drag_on::Bool) where {Dimension,RotationComponents}
    components_number_per_particle = Dimension + RotationComponents
    particles_number = length(system.positions)
    components_number = components_number_per_particle * particles_number
    indices_row = Int[]
    indices_column = Int[]
    matrix_values = Float64[]
    vector_arm_zero = zero(SVector{Dimension,Float64})
    @inbounds for index_contact in eachindex(system.contacts_table.particles_first)
        index_first = system.contacts_table.particles_first[index_contact]
        index_second = system.contacts_table.particles_second[index_contact]
        normal = system.contacts_table.normals[index_contact]
        coefficient_dashpot_normal = 0.0
        coefficient_dashpot_tangential = 0.0
        is_torque_applied = true
        if damping_model isa ContactDamping || damping_model isa ViscousRate
            coefficient_dashpot_normal, coefficient_dashpot_tangential =
                compute_dashpot_coefficients(damping_model, system.contacts_table,
                                             index_contact, system.masses,
                                             system.moments_inertia, Dimension)
            system.contacts_table.is_sliding[index_contact] &&
                (coefficient_dashpot_tangential = 0.0)
        elseif damping_model isa RelativeVelocityDamping
            mass_normal = index_second == 0 ? system.masses[index_first] :
                1 / (1 / system.masses[index_first] + 1 / system.masses[index_second])
            coefficient_dashpot_normal = mass_normal * damping_model.rate_damping
            coefficient_dashpot_tangential = coefficient_dashpot_normal
            is_torque_applied = false                          # no torque from this model
        end
        (coefficient_dashpot_normal == 0 && coefficient_dashpot_tangential == 0) && continue
        vector_arm_first = is_torque_applied ?
                           -system.contacts_table.levers_first[index_contact] * normal :
                           vector_arm_zero
        vector_arm_second = is_torque_applied && index_second != 0 ?
                            system.contacts_table.levers_second[index_contact] * normal :
                            vector_arm_zero
        indices_component = index_second == 0 ?
            collect(compute_particle_offset(index_first, components_number_per_particle) .+
                    (1:components_number_per_particle)) :
            vcat(collect(compute_particle_offset(index_first,
                                                 components_number_per_particle) .+
                         (1:components_number_per_particle)),
                 collect(compute_particle_offset(index_second,
                                                 components_number_per_particle) .+
                         (1:components_number_per_particle)))
        contact_components_number = length(indices_component)
        is_pair = index_second != 0
        add_gradient_product = (direction, coefficient_dashpot) -> begin
            coefficient_dashpot == 0 && return nothing
            gradient = compute_gradient_contact(indices_component, direction,
                                                vector_arm_first, vector_arm_second,
                                                RotationComponents, is_pair)
            for index_row in 1:contact_components_number
                gradient[index_row] == 0 && continue
                for index_column in 1:contact_components_number
                    matrix_value =
                        coefficient_dashpot * gradient[index_row] * gradient[index_column]
                    matrix_value == 0 && continue
                    push!(indices_row, indices_component[index_row])
                    push!(indices_column, indices_component[index_column])
                    push!(matrix_values, matrix_value)
                end
            end
            return nothing
        end
        add_gradient_product(normal, coefficient_dashpot_normal)
        for tangent in build_tangent_basis(normal)
            add_gradient_product(tangent, coefficient_dashpot_tangential)
        end
    end
    if is_drag_on && drag_model !== nothing
        for index_first in 1:particles_number
            particle_offset = compute_particle_offset(index_first,
                                                      components_number_per_particle)
            for index_row in 1:Dimension
                push!(indices_row, particle_offset + index_row)
                push!(indices_column, particle_offset + index_row)
                push!(matrix_values,
                      drag_model.rate_drag_velocity * system.masses[index_first])
            end
            for index_row in 1:RotationComponents
                push!(indices_row, particle_offset + Dimension + index_row)
                push!(indices_column, particle_offset + Dimension + index_row)
                push!(matrix_values,
                      drag_model.rate_drag_spin * system.moments_inertia[index_first])
            end
        end
    end
    return sparse(indices_row, indices_column, matrix_values, components_number,
                  components_number)
end

"""
    build_tangent_basis(normal)

One unit tangent in 2D, two orthonormal tangents in 3D.
"""
function build_tangent_basis(normal::SVector{2,Float64})
    return (compute_tangent(normal),)
end

function build_tangent_basis(normal::SVector{3,Float64})
    tangent_first = compute_tangent(normal)
    tangent_second = SVector(normal[2] * tangent_first[3] - normal[3] * tangent_first[2],
                             normal[3] * tangent_first[1] - normal[1] * tangent_first[3],
                             normal[1] * tangent_first[2] - normal[2] * tangent_first[1])
    return (tangent_first, tangent_second)
end

"""
    compute_gradient_contact(indices_component, direction, vector_arm_first,
                             vector_arm_second, RotationComponents, is_pair)

The gradient of the contact point's relative velocity along `direction` with respect to
the local degrees of freedom `[v_i, omega_i]` (and `[v_j, omega_j]` when `is_pair`): the
direction on each translation, and `(omega x r) . direction` on each rotation.
"""
function compute_gradient_contact(indices_component, direction::SVector{Dimension,Float64},
                                  vector_arm_first::SVector{Dimension,Float64},
                                  vector_arm_second::SVector{Dimension,Float64},
                                  RotationComponents::Int, is_pair::Bool) where {Dimension}
    gradient = zeros(length(indices_component))
    @inbounds for index_axis in 1:Dimension
        gradient[index_axis] = direction[index_axis]
    end
    @inbounds for index_rotation in 1:RotationComponents
        spin_unit = SVector{RotationComponents,Float64}(
            ntuple(index_component -> index_component == index_rotation ? 1.0 : 0.0,
                   Val(RotationComponents)))
        gradient[Dimension + index_rotation] =
            dot_in_order(cross_spin_with_position(spin_unit, vector_arm_first), direction)
    end
    if is_pair
        @inbounds for index_axis in 1:Dimension
            gradient[Dimension + RotationComponents + index_axis] = -direction[index_axis]
        end
        @inbounds for index_rotation in 1:RotationComponents
            spin_unit = SVector{RotationComponents,Float64}(
                ntuple(index_component -> index_component == index_rotation ? 1.0 : 0.0,
                       Val(RotationComponents)))
            gradient[Dimension + RotationComponents + Dimension + index_rotation] =
                -dot_in_order(cross_spin_with_position(spin_unit, vector_arm_second),
                              direction)
        end
    end
    return gradient
end
