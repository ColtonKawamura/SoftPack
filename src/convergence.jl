# ---------------------------------------------------------------------------
#  Convergence (design §5). The option decides rest at the current box; the
#  pressure band is checked by the compression protocol after every minimization.
# ---------------------------------------------------------------------------

"""
    RunState{Dimension,RotationComponents}

A read-only view of the run handed to a user convergence or rattler function
(design §11): per particle `positions`, `velocities`, `rotations`, `spins`, `diameters`,
`masses`, `forces` and `torques` (elastic only); per contact `particles_first`,
`particles_second` (0 for a wall), `overlaps`, `forces_normal` and `forces_tangential`; the
box `length_box_side` and `boundary`; the run `pressure`, `index_step` and `settings`.

PROVISIONAL: the design says a write to a `RunState` throws (design §5); this build hands
out the arrays themselves, so changing them is possible but unsupported.
"""
struct RunState{Dimension,RotationComponents,BoundaryType,SettingsType}
    positions::Vector{SVector{Dimension,Float64}}
    velocities::Vector{SVector{Dimension,Float64}}
    rotations::Vector{SVector{RotationComponents,Float64}}
    spins::Vector{SVector{RotationComponents,Float64}}
    diameters::Vector{Float64}
    masses::Vector{Float64}
    moments_inertia::Vector{Float64}
    forces::Vector{SVector{Dimension,Float64}}
    torques::Vector{SVector{RotationComponents,Float64}}
    particles_first::Vector{Int}
    particles_second::Vector{Int}
    overlaps::Vector{Float64}
    forces_normal::Vector{Float64}
    forces_tangential::Vector{SVector{Dimension,Float64}}
    length_box_side::Float64
    boundary::BoundaryType
    pressure::Float64
    index_step::Int
    settings::SettingsType
end

"""
    build_run_state(system, pressure, index_step, settings)

A `RunState` on the system's live arrays.
"""
build_run_state(system::ParticleSystem{Dimension,RotationComponents}, pressure::Float64,
                index_step::Int, settings) where {Dimension,RotationComponents} =
    RunState{Dimension,RotationComponents,typeof(system.boundary),typeof(settings)}(
        system.positions, system.velocities, system.rotations, system.spins,
        system.diameters, system.masses, system.moments_inertia, system.forces,
        system.torques, system.contacts_table.particles_first,
        system.contacts_table.particles_second, system.contacts_table.overlaps,
        system.contacts_table.forces_normal, system.contacts_table.forces_tangential,
        system.length_box_side, system.boundary, pressure, index_step, settings)

"""
    ConvergenceContext

The scales the convergence tests use: the force floor, the mean diameter (torque scale),
the target pressure and the reference diameter (`KineticEnergy`), and the stiffness,
mass reference and dimension (`LeidenAcceleration`).
"""
struct ConvergenceContext
    floor_force::Float64
    diameter_mean::Float64
    pressure_target::Float64
    diameter_reference::Float64
    stiffness::Float64
    mass_reference::Float64
    dimension::Int
end

"""
    compute_scale_force(state, floor_force)

The force scale of `RelativeForce`: the mean normal contact force, but never below
`floor_force = P_target * d_ref^(D-1) / 10`, so that a minimization with no or few
contacts can end (design §2, "Force floor").
"""
compute_scale_force(state::RunState, floor_force::Float64) =
    isempty(state.forces_normal) ? floor_force :
    max(sum_in_order(state.forces_normal) / length(state.forces_normal), floor_force)

"""
    compute_floor_force_compression(pressure_target, diameter_reference, dimension)

`P_target d_ref^(D-1) / 10`, the floor of the force scale during the compression (design
§2).
"""
compute_floor_force_compression(pressure_target::Float64, diameter_reference::Float64,
                                dimension::Int) =
    pressure_target *
    (dimension == 2 ? diameter_reference : diameter_reference * diameter_reference) / 10

"""
    find_force_max(forces)

`max_i |F_i|` over all particles.
"""
find_force_max(forces::Vector{<:SVector}) =
    isempty(forces) ? 0.0 : sqrt(maximum(force -> dot_in_order(force, force), forces))

"""
    find_torque_max(torques)

`max_i |T_i|` over all particles.
"""
find_torque_max(torques::Vector{<:SVector}) =
    isempty(torques) ? 0.0 : sqrt(maximum(torque -> dot_in_order(torque, torque), torques))

"""
    compute_energy_kinetic_mean(state)

The mean kinetic energy per particle, translation and rotation together.
"""
function compute_energy_kinetic_mean(state::RunState)
    energy_total = 0.0
    @inbounds for index_particle in eachindex(state.positions)
        energy_total += 0.5 * state.masses[index_particle] *
                        dot_in_order(state.velocities[index_particle],
                                     state.velocities[index_particle])
        energy_total += 0.5 * state.moments_inertia[index_particle] *
                        dot_in_order(state.spins[index_particle],
                                     state.spins[index_particle])
    end
    return energy_total / length(state.positions)
end

"""
    are_forces_at_rest(state, tolerance_force, floor_force, diameter_mean) -> Bool

The `RelativeForce` test (design §5): `max_i |F_i| < tolerance_force * scale`, and with a
frictional packing the same for the torques with `scale * <d>`.
"""
function are_forces_at_rest(state::RunState, tolerance_force::Float64, floor_force::Float64,
                            diameter_mean::Float64)
    force_allowed_max = tolerance_force * compute_scale_force(state, floor_force)
    find_force_max(state.forces) < force_allowed_max || return false
    if !isempty(state.torques) && any(!iszero, state.torques)
        find_torque_max(state.torques) < force_allowed_max * diameter_mean || return false
    end
    return true
end

"""
    is_converged(convergence_criteria, state, context) -> Bool

The option's rest test at the current box (design §5). A `true` ends the current
minimization; the pressure band is checked by the protocol afterward.
"""
is_converged(convergence_criteria::RelativeForce, state::RunState,
             context::ConvergenceContext) =
    are_forces_at_rest(state, convergence_criteria.tolerance_force, context.floor_force,
                       context.diameter_mean)

# The Leiden rule: every particle's acceleration below the tolerance, in reduced units
# (a unit = stiffness * d_ref / m_ref). PROVISIONAL: the design fixes the number
# 1e-10 for Leiden units; this conversion is my reading.
function is_converged(convergence_criteria::LeidenAcceleration, state::RunState,
                      context::ConvergenceContext)
    unit_acceleration =
        context.stiffness * context.diameter_reference / context.mass_reference
    acceleration_allowed_max =
        convergence_criteria.tolerance_acceleration * unit_acceleration
    @inbounds for index_particle in eachindex(state.forces)
        sqrt(dot_in_order(state.forces[index_particle], state.forces[index_particle])) /
        state.masses[index_particle] < acceleration_allowed_max ||
            return false
        if !iszero(state.torques[index_particle])
            # a rotational acceleration times d_ref, in the same units
            sqrt(dot_in_order(state.torques[index_particle],
                              state.torques[index_particle])) /
            state.moments_inertia[index_particle] * context.diameter_reference <
            acceleration_allowed_max ||
                return false
        end
    end
    return true
end

"""
    TOLERANCE_FORCE_AT_REST

The relative force tolerance of the force-balance part of `KineticEnergy` and
`RestartTest`: `RelativeForce` at its default (design §5). One constant, so the tests and
[`warn_tolerance_below_float64_floor`](@ref) cannot read different numbers.
"""
const TOLERANCE_FORCE_AT_REST = RelativeForce().tolerance_force

function is_converged(convergence_criteria::KineticEnergy, state::RunState,
                      context::ConvergenceContext)
    are_forces_at_rest(state, TOLERANCE_FORCE_AT_REST, context.floor_force,
                       context.diameter_mean) ||
        return false
    scale_energy = context.pressure_target * context.diameter_reference^context.dimension
    return compute_energy_kinetic_mean(state) <
           convergence_criteria.tolerance_energy * scale_energy
end

is_converged(convergence_criteria::RestartTest, state::RunState,
             context::ConvergenceContext) =
    are_forces_at_rest(state, TOLERANCE_FORCE_AT_REST, context.floor_force,
                       context.diameter_mean)

is_converged(convergence_criteria::Function, state::RunState, context::ConvergenceContext) =
    convergence_criteria(state) === true

"""
    find_tolerance_force(convergence_criteria) -> Float64 or nothing

The relative force tolerance of the force-balance test that `convergence_criteria` applies:
the number [`warn_tolerance_below_float64_floor`](@ref) compares with the `Float64` floor.
`KineticEnergy` and `RestartTest` have no such setting of their own; both run
`RelativeForce` at its default, so they give `TOLERANCE_FORCE_AT_REST`. `LeidenAcceleration`
has no relative force tolerance (its threshold is an absolute acceleration, see the warning)
and a user function has none to read: both give `nothing`.
"""
find_tolerance_force(convergence_criteria::RelativeForce) =
    convergence_criteria.tolerance_force
find_tolerance_force(::Union{KineticEnergy,RestartTest}) = TOLERANCE_FORCE_AT_REST
find_tolerance_force(convergence_criteria) = nothing

"""
    warn_tolerance_below_float64_floor(parameters, diameters, diameter_reference)

Warn at run start when `Float64` positions cannot reach the force test (design §5). Near a
coordinate `x` positions move in steps of `eps(x)`, so the residual force cannot fall much
below `2 k eps(L)`, with `L` the box side (wiki, Convergence criterion, "Floating-point
floor"). The force tolerance is the one the test applies ([`find_tolerance_force`](@ref)).
Two thresholds are checked:

- at the target, `tolerance_force * <f_n>`, with the side and the mean force estimated from
  `phi = 0.84` (2D) or `0.64` (3D) and `z = 2D` contacts per particle;
- during the compression, `tolerance_force * f_floor` with
  `f_floor = P_target d_ref^(D-1) / 10` (design §2). A compression step can leave contacts
  whose overlaps are pure round-off, at any packing fraction; only this floor then sets the
  test, and when it is out of reach the minimization stalls until `steps_number_max` (seen
  at `P_target = 1e-6`, `N = 256`: 5 of 5 seeds, some at packing fraction 0.67).

`LeidenAcceleration` has an absolute threshold instead: every net force below
`tolerance_acceleration * k * d_ref` (equal masses), compared with the floor at the target
only.
"""
function warn_tolerance_below_float64_floor(
    parameters::PackParameters, diameters::Vector{Float64}, diameter_reference::Float64)
    tolerance_force = find_tolerance_force(parameters.convergence_criteria)
    is_leiden = parameters.convergence_criteria isa LeidenAcceleration
    (tolerance_force === nothing && !is_leiden) && return nothing
    dimension = parameters.dimension
    particles_number = length(diameters)
    fraction_packing_jamming = dimension == 2 ? 0.84 : 0.64
    volume_box = compute_volume_total(diameters, dimension) / fraction_packing_jamming
    length_box_side = compute_length_box_side(volume_box, 1.0, dimension)
    diameter_mean = sum_in_order(diameters) / particles_number
    contacts_number_per_particle = 2 * dimension
    # P = sum_c f l / (D V) with N z / 2 contacts of length <d> => <f> = 2 D V P / (N z <d>)
    force_mean = 2 * dimension * volume_box * parameters.target.pressure_target /
                 (particles_number * contacts_number_per_particle * diameter_mean)
    floor_force = compute_floor_force_compression(parameters.target.pressure_target,
                                                  diameter_reference, dimension)
    stiffness = parameters.law_contact.stiffness
    if parameters.law_contact isa Hertzian
        overlap = estimate_overlap(parameters.law_contact, stiffness,
                                   parameters.target.pressure_target, diameter_reference,
                                   dimension, fraction_packing_jamming)
        stiffness = compute_stiffness_contact(parameters.law_contact, overlap)
    end
    force_float64_floor = 2 * stiffness * eps(length_box_side)
    if is_leiden
        # every |F_i| / m_i below tolerance * k d_ref / m_ref, an absolute force for equal
        # masses
        force_allowed_max = parameters.convergence_criteria.tolerance_acceleration *
                            stiffness * diameter_reference
        force_allowed_max < force_float64_floor &&
        @warn "The acceleration tolerance is probably out of reach of Float64 positions: " *
              "it asks for net forces below " * (@sprintf "%.1e" force_allowed_max) *
              " (tolerance times k d_ref), and positions near the box side " *
              "$(round(length_box_side; sigdigits = 3)) can only reach about " *
              (@sprintf "%.1e" force_float64_floor) * ". Expect the run to stop at " *
              "steps_number_max with converged = false; a looser tolerance avoids it."
    elseif tolerance_force * force_mean < force_float64_floor
        @warn "The force tolerance is probably out of reach of Float64 positions: at the " *
              "target it asks for net forces below " *
              (@sprintf "%.1e" tolerance_force * force_mean) *
              ", and positions near the box side " *
              "$(round(length_box_side; sigdigits = 3)) can only " *
              "reach about " * (@sprintf "%.1e" force_float64_floor) *
              ". Expect the run to stop " *
              "at steps_number_max with converged = false; a looser tolerance or a " *
              "higher " *
              "target pressure avoids it."
    elseif tolerance_force * floor_force < force_float64_floor
        @warn "The compression's force floor is probably out of reach of Float64 " *
              "positions: " *
              "a compression step that leaves contacts with round-off overlaps must " *
              "bring " *
              "every net force below " * (@sprintf "%.1e" tolerance_force * floor_force) *
              " (tolerance times P_target d_ref^(D-1)/10), and positions near the box " *
              "side " *
              "$(round(length_box_side; sigdigits = 3)) can only reach about " *
              (@sprintf "%.1e" force_float64_floor) *
              ". Such a step stalls until steps_number_max " *
              "and the run returns converged = false; a looser tolerance or a higher " *
              "target pressure avoids it."
    end
    return nothing
end

"""
    is_system_converged(convergence_criteria, system, context, pressure, index_step,
                        settings) ->
        Bool

The same rest test as [`is_converged`](@ref), read straight from the system: the built-in
tests avoid building a `RunState` every step, and only a user function gets one.
"""
function is_system_converged(convergence_criteria, system::ParticleSystem,
                             context::ConvergenceContext, pressure::Float64,
                             index_step::Int, settings)
    return is_converged(convergence_criteria,
                        build_run_state(system, pressure, index_step, settings), context)
end

function is_system_converged(convergence_criteria::RelativeForce, system::ParticleSystem,
                             context::ConvergenceContext, pressure::Float64,
                             index_step::Int, settings)
    return are_forces_at_rest(system, convergence_criteria.tolerance_force,
                              context.floor_force, context.diameter_mean)
end

function is_system_converged(convergence_criteria::LeidenAcceleration,
                             system::ParticleSystem, context::ConvergenceContext,
                             pressure::Float64, index_step::Int, settings)
    unit_acceleration =
        context.stiffness * context.diameter_reference / context.mass_reference
    acceleration_allowed_max =
        convergence_criteria.tolerance_acceleration * unit_acceleration
    @inbounds for index_particle in eachindex(system.forces)
        sqrt(dot_in_order(system.forces[index_particle], system.forces[index_particle])) /
        system.masses[index_particle] < acceleration_allowed_max ||
            return false
        if !iszero(system.torques[index_particle])
            sqrt(dot_in_order(system.torques[index_particle],
                              system.torques[index_particle])) /
            system.moments_inertia[index_particle] * context.diameter_reference <
            acceleration_allowed_max ||
                return false
        end
    end
    return true
end

function is_system_converged(convergence_criteria::KineticEnergy, system::ParticleSystem,
                             context::ConvergenceContext, pressure::Float64,
                             index_step::Int, settings)
    are_forces_at_rest(system, TOLERANCE_FORCE_AT_REST, context.floor_force,
                       context.diameter_mean) ||
        return false
    scale_energy = context.pressure_target * context.diameter_reference^context.dimension
    return compute_energy_kinetic_mean(system) <
           convergence_criteria.tolerance_energy * scale_energy
end

function is_system_converged(convergence_criteria::RestartTest, system::ParticleSystem,
                             context::ConvergenceContext, pressure::Float64,
                             index_step::Int, settings)
    return are_forces_at_rest(system, TOLERANCE_FORCE_AT_REST, context.floor_force,
                              context.diameter_mean)
end

"""
    are_forces_at_rest(system, tolerance_force, floor_force, diameter_mean)

The `RelativeForce` test on the live system (design §5).
"""
function are_forces_at_rest(system::ParticleSystem, tolerance_force::Float64,
                            floor_force::Float64, diameter_mean::Float64)
    force_allowed_max =
        tolerance_force * compute_scale_force(system.contacts_table, floor_force)
    find_force_max(system.forces) < force_allowed_max || return false
    if any(!iszero, system.torques)
        find_torque_max(system.torques) < force_allowed_max * diameter_mean || return false
    end
    return true
end

"""
    compute_scale_force(contacts_table, floor_force)

The mean normal contact force, never below the floor (design §2).
"""
compute_scale_force(contacts_table::ContactTable, floor_force::Float64) =
    isempty(contacts_table.forces_normal) ? floor_force :
    max(sum_in_order(contacts_table.forces_normal) / length(contacts_table.forces_normal),
        floor_force)

"""
    compute_energy_kinetic_mean(system)

The mean kinetic energy per particle of the live system, translation and rotation.
"""
function compute_energy_kinetic_mean(system::ParticleSystem)
    energy_total = 0.0
    @inbounds for index_particle in eachindex(system.positions)
        energy_total += 0.5 * system.masses[index_particle] *
                        dot_in_order(system.velocities[index_particle],
                                     system.velocities[index_particle])
        energy_total += 0.5 * system.moments_inertia[index_particle] *
                        dot_in_order(system.spins[index_particle],
                                     system.spins[index_particle])
    end
    return energy_total / length(system.positions)
end
