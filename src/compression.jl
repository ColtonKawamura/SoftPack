# ---------------------------------------------------------------------------
#  Isotropic compression to the target pressure (design §2).
# ---------------------------------------------------------------------------

"""
    CompressionOutcome

How the compression ended. `status` is `:converged`, `:steps_number_max`,
`:uphill_steps_number_max`, `:strain_step_min`, `:pressure_left_band`, `:restart_test` or
`:fraction_packing_max`.
"""
struct CompressionOutcome
    status::Symbol
    steps_number::Int
    compressions_number_accepted::Int
    compressions_number_rejected::Int
    strain_step::Float64
end

"""
    run_minimization!(system, algorithm, timestep, convergence_criteria, context, control,
                      is_drag_on, steps_number_left) ->
        (status, steps_number)

Dispatch one minimization or relaxation to the algorithm. The algorithm counts its steps
in the control and records restart files, snapshots and movie frames after every step.
"""
function run_minimization!(system::ParticleSystem{Dimension}, algorithm::FIRE,
                           timestep::Float64, convergence_criteria, context,
                           control::RunControl{Dimension}, is_drag_on::Bool,
                           steps_number_left::Int) where {Dimension}
    return minimize_energy!(system, algorithm, timestep, convergence_criteria, context,
                            control, is_drag_on, steps_number_left)
end

function run_minimization!(system::ParticleSystem{Dimension}, algorithm::DampedDynamics,
                           timestep::Float64, convergence_criteria, context,
                           control::RunControl{Dimension}, is_drag_on::Bool,
                           steps_number_left::Int) where {Dimension}
    return relax_damped!(system, algorithm, timestep, convergence_criteria, context,
                         control, is_drag_on, steps_number_left)
end

"""
    compress_to_target!(system, parameters, control, timestep, context) ->
        CompressionOutcome

From the accepted state (initially the start), repeat: shrink the box and every position by
`1 - strain_step`, minimize from rest, read the pressure. Within the band
`|P - P_target| <= tolerance_pressure * P_target` the trial is the packing. Below it the
trial is accepted; above it the trial is rejected and the strain step halves (it never grows
back). Every step counts toward `steps_number_max`. With
`StokesDrag(active_during = :compression)` the trial runs with drag on until the pressure
first lies in the band, then once more with drag off (design §2); `RestartTest` runs its
watch once, on the trial that lies in the band (design §5).
"""
function compress_to_target!(system::ParticleSystem{Dimension}, parameters::PackParameters,
                             control::RunControl{Dimension}, timestep::Float64,
                             context::ConvergenceContext) where {Dimension}
    pressure_target = parameters.target.pressure_target
    pressure_band = parameters.tolerance_pressure * pressure_target
    compression_state = control.compression_state
    drag_model = parameters.algorithm isa FIRE ? parameters.algorithm.drag_model :
                 parameters.algorithm.drag_model
    drag_active_during = drag_model === nothing ? :none : drag_model.active_during
    translation_zero = zero(SVector{Dimension,Float64})
    rotation_zero = zero(eltype(system.spins))
    steps_number_total = 0
    while true
        if compression_state.is_trial_resumed
            # The file held the state this trial started from, so the trial continues
            # rather than being started again (see write_checkpoint! and read_state).
            compression_state.is_trial_resumed = false
        else
            factor_shrink = 1 - compression_state.strain_step
            system.length_box_side =
                factor_shrink * compression_state.length_box_side_accepted
            @inbounds for index_particle in eachindex(system.positions)
                system.positions[index_particle] =
                    factor_shrink * compression_state.positions_accepted[index_particle]
                system.velocities[index_particle] = translation_zero
                system.spins[index_particle] = rotation_zero
                system.accelerations[index_particle] = translation_zero
                system.accelerations_angular[index_particle] = rotation_zero
            end
            copyto!(system.positions_last, system.positions)
            copyto!(system.rotations_last, system.rotations)
        end
        # A packing fraction of 1 puts more particle volume in the box than the box holds;
        # past it the overlaps exceed the particle diameter and the contact model no longer
        # describes a packing. Treat such a trial like an over-pressure one: reject it and
        # halve the strain, so a large strain_step still works. Only when the step can no
        # longer shrink does the run end with converged = false, on the last accepted state
        # (this also keeps the neighbor list's nearest-image guard from firing with a
        # misleading "use more particles" error).
        if compute_volume_total(system.diameters, Dimension) /
           system.length_box_side^Dimension >= 1
            compression_state.compressions_number_rejected += 1
            compression_state.strain_step /= 2
            if compression_state.strain_step < 1e-14
                system.length_box_side = compression_state.length_box_side_accepted
                @inbounds for index_particle in eachindex(system.positions)
                    system.positions[index_particle] =
                        compression_state.positions_accepted[index_particle]
                end
                copyto!(system.positions_last, system.positions)
                evaluate_forces!(system)
                return CompressionOutcome(:fraction_packing_max, steps_number_total,
                                          compression_state.compressions_number_accepted,
                                          compression_state.compressions_number_rejected,
                                          compression_state.strain_step)
            end
            continue
        end
        compression_state.is_mid_trial = true
        # The state this trial starts from, kept so that a checkpoint written in the middle
        # of the trial can be read back as the trial's own start (see write_checkpoint!):
        # the reset above moves the positions but not the rotation angles, and the pair
        # order and reference positions of the neighbor list and the friction springs of
        # pairs and walls are part of the state a chaotic trajectory needs.
        compression_state.index_step_trial_start = control.index_step
        compression_state.positions_trial_start = copy(system.positions)
        compression_state.rotations_trial_start = copy(system.rotations)
        compression_state.length_box_side_trial_start = system.length_box_side
        compression_state.neighbors_list_trial_start =
            (particles_first = copy(system.neighbors_list.particles_first),
             particles_second = copy(system.neighbors_list.particles_second),
             springs_tangential = copy(system.neighbors_list.springs_tangential),
             is_sliding = copy(system.neighbors_list.is_sliding),
             positions_reference = copy(system.neighbors_list.positions_reference),
             thickness_skin = system.neighbors_list.thickness_skin,
             length_box_side = system.neighbors_list.length_box_side,
             is_periodic = system.neighbors_list.is_periodic)
        compression_state.walls_trial_start =
            (springs_tangential = copy(system.springs_wall_tangential),
             is_sliding = copy(system.is_wall_sliding))
        steps_number_left =
            control.steps_number_max - (control.index_step - control.index_step_at_start)
        steps_number_left <= 0 &&
            return CompressionOutcome(:steps_number_max, steps_number_total,
                                      compression_state.compressions_number_accepted,
                                      compression_state.compressions_number_rejected,
                                      compression_state.strain_step)
        status, steps_number_taken = run_minimization!(
            system, parameters.algorithm, timestep, parameters.convergence_criteria,
            context, control, drag_active_during !== :none, steps_number_left)
        steps_number_total += steps_number_taken
        status === :converged ||
            return CompressionOutcome(status, steps_number_total,
                                      compression_state.compressions_number_accepted,
                                      compression_state.compressions_number_rejected,
                                      compression_state.strain_step)
        pressure = compute_pressure_contact(system.contacts_table, system.length_box_side,
                                            Dimension)
        if drag_active_during === :compression &&
           abs(pressure - pressure_target) <= pressure_band
            steps_number_left = control.steps_number_max -
                                (control.index_step - control.index_step_at_start)
            status, steps_number_extra = run_minimization!(
                system, parameters.algorithm, timestep, parameters.convergence_criteria,
                context, control, false, steps_number_left)
            steps_number_total += steps_number_extra
            status === :converged ||
                return CompressionOutcome(status, steps_number_total,
                                          compression_state.compressions_number_accepted,
                                          compression_state.compressions_number_rejected,
                                          compression_state.strain_step)
            pressure = compute_pressure_contact(system.contacts_table,
                                                system.length_box_side, Dimension)
            if abs(pressure - pressure_target) > pressure_band
                return CompressionOutcome(:pressure_left_band, steps_number_total,
                                          compression_state.compressions_number_accepted,
                                          compression_state.compressions_number_rejected,
                                          compression_state.strain_step)
            end
        end
        if abs(pressure - pressure_target) <= pressure_band
            if parameters.convergence_criteria isa RestartTest
                has_passed, steps_number_watched =
                    run_restart_test!(system, parameters, control, timestep, context)
                steps_number_total += steps_number_watched
                has_passed ||
                    return CompressionOutcome(
                        :restart_test, steps_number_total,
                        compression_state.compressions_number_accepted,
                        compression_state.compressions_number_rejected,
                        compression_state.strain_step)
            end
            compression_state.is_mid_trial = false
            return CompressionOutcome(:converged, steps_number_total,
                                      compression_state.compressions_number_accepted,
                                      compression_state.compressions_number_rejected,
                                      compression_state.strain_step)
        elseif pressure < pressure_target
            compression_state.compressions_number_accepted += 1
            copyto!(compression_state.positions_accepted, system.positions)
            compression_state.length_box_side_accepted = system.length_box_side
        else
            compression_state.compressions_number_rejected += 1
            compression_state.strain_step /= 2
            compression_state.strain_step < 1e-14 &&
                return CompressionOutcome(:strain_step_min, steps_number_total,
                                          compression_state.compressions_number_accepted,
                                          compression_state.compressions_number_rejected,
                                          compression_state.strain_step)
        end
        compression_state.is_mid_trial = false
        # a trial boundary is the only point a restart can reproduce the trajectory
        # from: the next trial re-runs from the accepted state, so the accepted state,
        # the rotations written here are exactly what the run uses next; each trial's FIRE
        # minimizer starts fresh, so no FIRE state is written
        write_checkpoint!(control, system)
    end
    return CompressionOutcome(:steps_number_max, steps_number_total,
                              compression_state.compressions_number_accepted,
                              compression_state.compressions_number_rejected,
                              compression_state.strain_step)
end

"""
    run_restart_test!(system, parameters, control, timestep, context) ->
        (has_passed, steps_number)

The `RestartTest` (design §5): with the trial in the band and drag off, zero the
velocities and relax for up to 2000 steps; the packing passes when the mean kinetic energy
stays below the `KineticEnergy` scale and the unbalanced forces do not double.

The design fixes the watch (Agnolin's observation) but not its length or
thresholds, so they are keywords of `RestartTest` with the values the first implementation
hard-coded: 2000 steps, growth 2 and the `KineticEnergy` default 1e-8.
"""
function run_restart_test!(system::ParticleSystem{Dimension}, parameters::PackParameters,
                           control::RunControl{Dimension}, timestep::Float64,
                           context::ConvergenceContext) where {Dimension}
    convergence_criteria = parameters.convergence_criteria::RestartTest
    force_max_before = find_force_max(system.forces)
    fill!(system.velocities, zero(SVector{Dimension,Float64}))
    fill!(system.spins, zero(eltype(system.spins)))
    evaluate_forces!(system)
    steps_number_left =
        min(convergence_criteria.steps_number_watched,
            control.steps_number_max - (control.index_step - control.index_step_at_start))
    steps_number_left <= 0 && return true, 0
    _, steps_number = run_minimization!(system, parameters.algorithm, timestep, _ -> false,
                                        context, control, false, steps_number_left)
    state = build_run_state(system,
                            compute_pressure_contact(system.contacts_table,
                                                     system.length_box_side, Dimension),
                            control.index_step, parameters)
    energy_kinetic_max = convergence_criteria.tolerance_energy *
                         parameters.target.pressure_target *
                         context.diameter_reference^Dimension
    has_passed = compute_energy_kinetic_mean(state) <= energy_kinetic_max &&
                 find_force_max(system.forces) <=
                 max(convergence_criteria.growth_force_max * force_max_before,
                     context.floor_force)
    return has_passed, steps_number
end