# ---------------------------------------------------------------------------
#  FIRE 2.0 (design §14), one minimization at a fixed box.
#
#  The step rules are Algorithm 2 of the wiki's FIRE settings page (design §14). They match
#  LAMMPS `min_fire.cpp` (develop, read 2026-11-26): the step grows only after MORE than
#  `steps_number_delay` downhill steps; the mixing coefficient shrinks on every such step,
#  also once the step sits at its maximum; every counted uphill step resets the mixing
#  coefficient and shrinks the step, unless the shrink would go below the minimum, in which
#  case it is skipped (not clamped); uphill steps inside the initial delay change neither;
#  the run stops after MORE than `uphill_steps_number_max` consecutive uphill steps. The
#  three LAMMPS details: the mixing acts on the kicked velocity, its magnitude is |v| from
#  before the kick, and the forces are evaluated again after the half step back.
#
#  With friction FIRE also integrates the spins and it accepts the damping and
#  drag settings of §8; the design allows both combinations and records FIRE with
#  friction as non-standard (§7). PROVISIONAL: the rotational part of the
#  mixing uses |omega| and the torque direction.
# ---------------------------------------------------------------------------

"""
    FireState

FIRE's adaptive state: the current step, its limits, the mixing coefficient and the
downhill and uphill counters.
"""
mutable struct FireState
    timestep::Float64
    timestep_max::Float64
    timestep_min::Float64
    coefficient_mixing::Float64
    downhill_steps_number::Int
    uphill_steps_number::Int
end

FireState(fire::FIRE, timestep_start::Float64) = FireState(timestep_start,
    fire.timestep_max * timestep_start, fire.timestep_min * timestep_start,
    fire.coefficient_mixing, 0, 0)

"""
    take_downhill_step!(fire_state, fire)

Power `F . v > 0`: count it, and after more than `steps_number_delay` of them in a row grow
the step (up to its maximum) and shrink the mixing coefficient.
"""
function take_downhill_step!(fire_state::FireState, fire::FIRE)
    fire_state.downhill_steps_number += 1
    fire_state.uphill_steps_number = 0
    if fire_state.downhill_steps_number > fire.steps_number_delay
        fire_state.timestep = min(fire.factor_timestep_grow * fire_state.timestep,
                                  fire_state.timestep_max)
        fire_state.coefficient_mixing *= fire.factor_mixing_shrink
    end
    return fire_state
end

"""
    take_uphill_step!(fire_state, fire, steps_number) -> Bool

Power `F . v <= 0`: count it and, outside the initial delay, shrink the step (skipped if
it would go below the minimum) and reset the mixing coefficient. Returns `true` when more
than `uphill_steps_number_max` uphill steps have come in a row, which ends the run.
"""
function take_uphill_step!(fire_state::FireState, fire::FIRE, steps_number::Int)
    fire_state.downhill_steps_number = 0
    fire_state.uphill_steps_number += 1
    fire_state.uphill_steps_number > fire.uphill_steps_number_max && return true
    if !(fire.use_initial_delay && steps_number < fire.steps_number_delay)
        timestep_shrunk = fire.factor_timestep_shrink * fire_state.timestep
        if timestep_shrunk >= fire_state.timestep_min
            fire_state.timestep = timestep_shrunk
        end
        fire_state.coefficient_mixing = fire.coefficient_mixing
    end
    return false
end

"""
    minimize_energy!(system, fire, timestep_start, convergence_criteria, context, control,
                     is_drag_on, steps_number_left) ->
        (status, steps_number)

Minimize the energy at the current box with FIRE, from rest with every counter reset, until
`convergence_criteria` holds (`status = :converged`), more than `uphill_steps_number_max`
uphill steps come in a row (`:uphill_steps_number_max`), or `steps_number_left` steps have
been taken (`:steps_number_max`). The integrator is the semi-implicit Euler scheme; the
convergence test runs after every step.
"""
function minimize_energy!(system::ParticleSystem{Dimension,RotationComponents}, fire::FIRE,
                          timestep_start::Float64, convergence_criteria,
                          context::ConvergenceContext, control::RunControl{Dimension},
                          is_drag_on::Bool,
                          steps_number_left::Int) where {Dimension,RotationComponents}
    fire_state = FireState(fire, timestep_start)
    positions, velocities, spins = system.positions, system.velocities, system.spins
    fill!(velocities, zero(SVector{Dimension,Float64}))
    fill!(spins, zero(SVector{RotationComponents,Float64}))
    evaluate_forces!(system)
    # The step ceiling is clamped to the stable step of the packing's contacts, with each
    # contact's dashpot damping included (timestep.jl; DECISIONS §12).
    if fire.damping_model !== nothing
        frequency_max, timestep_stable =
            compute_frequency_and_timestep_stable(system, timestep_start, fire)
        if frequency_max > 0 && timestep_stable < fire_state.timestep_max
            fire_state.timestep_max = timestep_stable
            message =
                "FIRE: with damping the step is capped at " *
                "$(@sprintf("%.4g", timestep_stable)) " *
                "s (the stable step of the packing's contacts, dashpots included)"
            message in control.warnings || push!(control.warnings, message)
        end
    end
    # FIRE with friction is allowed but non-standard (design §7).
    if system.friction_model !== nothing
        message = "FIRE with friction is a non-standard combination (design §7); the " *
                  "rotational mixing is provisional (design §7)"
        message in control.warnings || push!(control.warnings, message)
    end
    forces_total = similar(system.forces)
    torques_total = similar(system.torques)
    steps_number = 0
    while steps_number < steps_number_left
        steps_number += 1
        control.index_step += 1
        compute_total_forces!(forces_total, torques_total, system, fire, velocities, spins,
                              is_drag_on)
        # The power and the mixing direction come from the elastic forces, so a dashpot or
        # drag cannot steer the minimization; the kick below still uses the total.
        power = 0.0
        @inbounds for index_particle in eachindex(system.forces)
            power += dot_in_order(system.forces[index_particle], velocities[index_particle])
            power += dot_in_order(system.torques[index_particle], spins[index_particle])
        end
        if power > 0
            take_downhill_step!(fire_state, fire)
            is_mixing = true
            # the mass-weighted speed, sqrt(2K): |sqrt(m) v|^2 + |sqrt(I) omega|^2
            speed_squared = 0.0
            @inbounds for index_particle in eachindex(velocities)
                speed_squared += system.masses[index_particle] *
                                 dot_in_order(velocities[index_particle],
                                              velocities[index_particle])
                speed_squared += system.moments_inertia[index_particle] *
                                 dot_in_order(spins[index_particle], spins[index_particle])
            end
        else
            take_uphill_step!(fire_state, fire, steps_number) &&
                return (:uphill_steps_number_max, steps_number)
            # half step back, new step size
            if fire.use_inertia_correction
                timestep_half = fire_state.timestep / 2
                @inbounds for index_particle in eachindex(positions)
                    positions[index_particle] -= timestep_half * velocities[index_particle]
                end
            end
            fill!(velocities, zero(SVector{Dimension,Float64}))
            fill!(spins, zero(SVector{RotationComponents,Float64}))
            evaluate_forces!(system)
            compute_total_forces!(forces_total, torques_total, system, fire, velocities,
                                  spins, is_drag_on)
            is_mixing = false
            speed_squared = 0.0
        end
        timestep = fire_state.timestep
        @inbounds for index_particle in eachindex(velocities)             # kick
            velocities[index_particle] +=
                (timestep / system.masses[index_particle]) * forces_total[index_particle]
            spins[index_particle] += (timestep / system.moments_inertia[index_particle]) *
                                     torques_total[index_particle]
        end
        if is_mixing
            # mass-weighted force norm squared: sum_i |F_i|^2 / m_i + |tau_i|^2 / I_i
            force_squared = 0.0
            @inbounds for index_particle in eachindex(system.forces)
                force_squared += dot_in_order(system.forces[index_particle],
                                              system.forces[index_particle]) /
                                 system.masses[index_particle]
                force_squared += dot_in_order(system.torques[index_particle],
                                              system.torques[index_particle]) /
                                 system.moments_inertia[index_particle]
            end
            fraction_velocity_kept = 1 - fire_state.coefficient_mixing
            # PROVISIONAL (F = 0 case): a term is dropped only when the net force or torque
            # is exactly zero. LAMMPS drops it below |F|^2 = 1e-20, a cutoff in its own
            # units that at SoftPack's pressures would act near convergence.
            factor_steering = force_squared > 0 ?
                fire_state.coefficient_mixing * sqrt(speed_squared / force_squared) : 0.0
            @inbounds for index_particle in eachindex(velocities)
                velocities[index_particle] =
                    fraction_velocity_kept * velocities[index_particle] +
                    factor_steering * system.forces[index_particle] /
                    system.masses[index_particle]
                spins[index_particle] = fraction_velocity_kept * spins[index_particle] +
                                        factor_steering * system.torques[index_particle] /
                                        system.moments_inertia[index_particle]
            end
        end
        # Cap the displacement of one step at displacement_max diameters (design §7).
        if fire.displacement_max > 0
            displacement_max = fire.displacement_max * context.diameter_reference
            speed_max = 0.0
            @inbounds for index_particle in eachindex(velocities)
                speed_max = max(speed_max, sqrt(dot_in_order(velocities[index_particle],
                                                             velocities[index_particle])))
            end
            speed_max > 0 && (timestep = min(timestep, displacement_max / speed_max))
        end
        @inbounds for index_particle in eachindex(positions)               # drift
            positions[index_particle] += timestep * velocities[index_particle]
            system.rotations[index_particle] += timestep * spins[index_particle]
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
