# ---------------------------------------------------------------------------
#  Damped molecular dynamics (design §8): the three integrators differ in which
#  velocity the dashpot uses. Centered velocity Verlet (default) solves for the
#  end-of-step velocity, the lagged form uses the half-step velocity, the
#  semi-implicit Euler the previous one.
# ---------------------------------------------------------------------------

"""
    compute_total_forces!(forces_total, torques_total, system, algorithm, velocities, spins,
                          is_drag_on)

Copy the elastic forces and torques and add every dissipative channel that is on.
"""
function compute_total_forces!(forces_total, torques_total, system::ParticleSystem,
                               algorithm::Algorithm, velocities, spins, is_drag_on::Bool)
    copyto!(forces_total, system.forces)
    copyto!(torques_total, system.torques)
    add_dissipation!(forces_total, torques_total, system, algorithm.damping_model,
                     algorithm.drag_model, velocities, spins, is_drag_on)
    return nothing
end

"""
    relax_damped!(system, algorithm, timestep, convergence_criteria, context, control,
                  is_drag_on, steps_number_left) ->
        (status, steps_number)

Relax the packing with `DampedDynamics` at the current box until `convergence_criteria`
holds (`status = :converged`) or `steps_number_left` steps are taken (`:steps_number_max`).
The convergence test runs after every step (design §5).
"""
function relax_damped!(system::ParticleSystem{Dimension,RotationComponents},
                       algorithm::DampedDynamics, timestep::Float64, convergence_criteria,
                       context::ConvergenceContext, control::RunControl{Dimension},
                       is_drag_on::Bool,
                       steps_number_left::Int) where {Dimension,RotationComponents}
    evaluate_forces!(system)
    forces_total = similar(system.forces)
    torques_total = similar(system.torques)
    if algorithm.integrator === :semi_implicit_euler
        return relax_semi_implicit_euler!(system, algorithm, timestep, convergence_criteria,
                                          context, control, steps_number_left, is_drag_on,
                                          forces_total, torques_total)
    elseif algorithm.integrator === :lagged_velocity_verlet
        return relax_lagged_velocity_verlet!(
            system, algorithm, timestep, convergence_criteria, context, control,
            steps_number_left, is_drag_on, forces_total, torques_total)
    end
    return relax_centered_velocity_verlet!(
        system, algorithm, timestep, convergence_criteria, context, control,
        steps_number_left, is_drag_on, forces_total, torques_total)
end

function relax_semi_implicit_euler!(
    system::ParticleSystem{Dimension,RotationComponents}, algorithm::DampedDynamics,
    timestep::Float64, convergence_criteria, context::ConvergenceContext,
    control::RunControl{Dimension}, steps_number_left::Int, is_drag_on::Bool, forces_total,
    torques_total) where {Dimension,RotationComponents}
    steps_number = 0
    while steps_number < steps_number_left
        steps_number += 1
        control.index_step += 1
        compute_total_forces!(forces_total, torques_total, system, algorithm,
                              system.velocities, system.spins, is_drag_on)
        @inbounds for index_particle in eachindex(system.positions)
            system.velocities[index_particle] +=
                (timestep / system.masses[index_particle]) * forces_total[index_particle]
            system.spins[index_particle] +=
                (timestep / system.moments_inertia[index_particle]) *
                torques_total[index_particle]
            system.positions[index_particle] += timestep * system.velocities[index_particle]
            system.rotations[index_particle] += timestep * system.spins[index_particle]
        end
        evaluate_forces!(system)
        record_step!(control, system)
        is_system_converged(convergence_criteria, system, context,
                            compute_pressure_contact(system.contacts_table,
                                                     system.length_box_side, Dimension),
                            control.index_step, control.parameters) &&
            return (:converged, steps_number)
    end
    return (:steps_number_max, steps_number)
end

function relax_lagged_velocity_verlet!(
    system::ParticleSystem{Dimension,RotationComponents}, algorithm::DampedDynamics,
    timestep::Float64, convergence_criteria, context::ConvergenceContext,
    control::RunControl{Dimension}, steps_number_left::Int, is_drag_on::Bool, forces_total,
    torques_total) where {Dimension,RotationComponents}
    velocities_half_step = similar(system.velocities)
    spins_half_step = similar(system.spins)
    steps_number = 0
    while steps_number < steps_number_left
        steps_number += 1
        control.index_step += 1
        @inbounds for index_particle in eachindex(system.positions)
            system.positions[index_particle] +=
                timestep * system.velocities[index_particle] +
                0.5 * timestep^2 * system.accelerations[index_particle]
            system.rotations[index_particle] +=
                timestep * system.spins[index_particle] +
                0.5 * timestep^2 * system.accelerations_angular[index_particle]
            velocities_half_step[index_particle] =
                system.velocities[index_particle] +
                0.5 * timestep * system.accelerations[index_particle]
            spins_half_step[index_particle] =
                system.spins[index_particle] +
                0.5 * timestep * system.accelerations_angular[index_particle]
        end
        evaluate_forces!(system)
        compute_total_forces!(forces_total, torques_total, system, algorithm,
                              velocities_half_step, spins_half_step, is_drag_on)
        @inbounds for index_particle in eachindex(system.positions)
            acceleration_new = forces_total[index_particle] / system.masses[index_particle]
            acceleration_angular_new =
                torques_total[index_particle] / system.moments_inertia[index_particle]
            system.velocities[index_particle] +=
                0.5 * timestep * (system.accelerations[index_particle] + acceleration_new)
            system.spins[index_particle] +=
                0.5 * timestep *
                (system.accelerations_angular[index_particle] + acceleration_angular_new)
            system.accelerations[index_particle] = acceleration_new
            system.accelerations_angular[index_particle] = acceleration_angular_new
        end
        record_step!(control, system)
        is_system_converged(convergence_criteria, system, context,
                            compute_pressure_contact(system.contacts_table,
                                                     system.length_box_side, Dimension),
                            control.index_step, control.parameters) &&
            return (:converged, steps_number)
    end
    return (:steps_number_max, steps_number)
end

function relax_centered_velocity_verlet!(
    system::ParticleSystem{Dimension,RotationComponents}, algorithm::DampedDynamics,
    timestep::Float64, convergence_criteria, context::ConvergenceContext,
    control::RunControl{Dimension}, steps_number_left::Int, is_drag_on::Bool, forces_total,
    torques_total) where {Dimension,RotationComponents}
    components_number_per_particle = Dimension + RotationComponents
    velocities_half_step = similar(system.velocities)
    spins_half_step = similar(system.spins)
    steps_number = 0
    while steps_number < steps_number_left
        steps_number += 1
        control.index_step += 1
        @inbounds for index_particle in eachindex(system.positions)
            system.positions[index_particle] +=
                timestep * system.velocities[index_particle] +
                0.5 * timestep^2 * system.accelerations[index_particle]
            system.rotations[index_particle] +=
                timestep * system.spins[index_particle] +
                0.5 * timestep^2 * system.accelerations_angular[index_particle]
            velocities_half_step[index_particle] =
                system.velocities[index_particle] +
                0.5 * timestep * system.accelerations[index_particle]
            spins_half_step[index_particle] =
                system.spins[index_particle] +
                0.5 * timestep * system.accelerations_angular[index_particle]
        end
        evaluate_forces!(system)
        solve_centered_velocities!(system, algorithm, timestep, velocities_half_step,
                                   spins_half_step, is_drag_on)
        compute_total_forces!(forces_total, torques_total, system, algorithm,
                              system.velocities, system.spins, is_drag_on)
        @inbounds for index_particle in eachindex(system.positions)
            system.accelerations[index_particle] =
                forces_total[index_particle] / system.masses[index_particle]
            system.accelerations_angular[index_particle] =
                torques_total[index_particle] / system.moments_inertia[index_particle]
        end
        record_step!(control, system)
        is_system_converged(convergence_criteria, system, context,
                            compute_pressure_contact(system.contacts_table,
                                                     system.length_box_side, Dimension),
                            control.index_step, control.parameters) &&
            return (:converged, steps_number)
    end
    return (:steps_number_max, steps_number)
end

"""
    solve_centered_velocities!(system, algorithm, timestep, velocities_half_step,
                               spins_half_step, is_drag_on)

The implicit half of the centered velocity Verlet (design §8):
`(M + dt/2 Gamma) v_{n+1} = M v_{n+1/2} + dt/2 F`, with `Gamma` from the contact table and,
with drag on, `a_v M` and `a_s I` on the diagonal. Without a damping model and drag the
matrix is diagonal and the solve is skipped.
"""
function solve_centered_velocities!(system::ParticleSystem{Dimension,RotationComponents},
                                    algorithm::DampedDynamics, timestep::Float64,
                                    velocities_half_step, spins_half_step,
                                    is_drag_on::Bool) where {Dimension,RotationComponents}
    components_number_per_particle = Dimension + RotationComponents
    particles_number = length(system.positions)
    damping_matrix = build_damping_matrix(system, algorithm.damping_model,
                                          algorithm.drag_model, is_drag_on)
    if nnz(damping_matrix) == 0
        @inbounds for index_particle in eachindex(system.positions)
            system.velocities[index_particle] = velocities_half_step[index_particle] +
                                                0.5 * timestep *
                                                system.forces[index_particle] /
                                                system.masses[index_particle]
            system.spins[index_particle] = spins_half_step[index_particle] +
                                           0.5 * timestep * system.torques[index_particle] /
                                           system.moments_inertia[index_particle]
        end
        return nothing
    end
    components_number = components_number_per_particle * particles_number
    inertia_diagonal = zeros(components_number)
    @inbounds for index_particle in 1:particles_number
        particle_offset = compute_particle_offset(index_particle,
                                                  components_number_per_particle)
        for index_axis in 1:Dimension
            inertia_diagonal[particle_offset + index_axis] = system.masses[index_particle]
        end
        for index_axis in 1:RotationComponents
            inertia_diagonal[particle_offset + Dimension + index_axis] =
                system.moments_inertia[index_particle]
        end
    end
    matrix_to_solve = (0.5 * timestep) * damping_matrix + Diagonal(inertia_diagonal)
    right_hand_side = zeros(components_number)
    @inbounds for index_particle in 1:particles_number
        particle_offset = compute_particle_offset(index_particle,
                                                  components_number_per_particle)
        for index_axis in 1:Dimension
            right_hand_side[particle_offset + index_axis] =
                system.masses[index_particle] *
                velocities_half_step[index_particle][index_axis] +
                0.5 * timestep * system.forces[index_particle][index_axis]
        end
        for index_axis in 1:RotationComponents
            right_hand_side[particle_offset + Dimension + index_axis] =
                system.moments_inertia[index_particle] *
                spins_half_step[index_particle][index_axis] +
                0.5 * timestep * system.torques[index_particle][index_axis]
        end
    end
    solution = cholesky(Symmetric(sparse(matrix_to_solve))) \ right_hand_side
    @inbounds for index_particle in 1:particles_number
        particle_offset = compute_particle_offset(index_particle,
                                                  components_number_per_particle)
        system.velocities[index_particle] = SVector{Dimension,Float64}(
            ntuple(index_axis -> solution[particle_offset + index_axis], Val(Dimension)))
        system.spins[index_particle] = SVector{RotationComponents,Float64}(
            ntuple(index_axis -> solution[particle_offset + Dimension + index_axis],
                   Val(RotationComponents)))
    end
    return nothing
end
