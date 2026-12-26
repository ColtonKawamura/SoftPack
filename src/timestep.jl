# ---------------------------------------------------------------------------
#  The starting time step (design §12). FIRE starts here and adapts (§14);
#  DampedDynamics keeps it fixed.
# ---------------------------------------------------------------------------

"""
    estimate_overlap(law_contact, stiffness, pressure_target, diameter_reference, dimension,
                     fraction_packing)

The largest overlap a run is expected to reach, used to evaluate a Hertzian stiffness
before any contact exists (design §12: "the stiffness at the largest overlap expected").
With the mean normal force from the pressure, `f = P pi d / (z phi)`, the typical overlap
follows from the contact law, and the largest is taken as three times that force.

PROVISIONAL: the factor three is a SoftPack choice; the design fixes only that the
largest overlap is used (design §12).
"""
function estimate_overlap(law_contact::Hookean, stiffness::Float64,
                          pressure_target::Float64, diameter_reference::Float64,
                          dimension::Int, fraction_packing::Float64)
    return 0.0
end

function estimate_overlap(law_contact::Hertzian, stiffness::Float64,
                          pressure_target::Float64, diameter_reference::Float64,
                          dimension::Int, fraction_packing::Float64)
    # z near jamming: 4 in 2D, 6 in 3D
    contacts_number_per_particle = 2 * dimension
    # P = z f d phi / (2 D v1) with v1 the particle area or volume, so the typical
    # force is P pi d/(z phi) in 2D and P pi d^2/(z phi) in 3D.
    force_normal_typical = dimension == 2 ?
                           pressure_target * pi * diameter_reference /
                           (contacts_number_per_particle * fraction_packing) :
                           pressure_target * pi * diameter_reference * diameter_reference /
                           (contacts_number_per_particle * fraction_packing)
    return (3 * force_normal_typical / stiffness)^(2 / 3)
end

"""
    compute_stiffness_max(law_contact, stiffness, overlap, friction_model, dimension)

The largest stiffness a contact can present: the normal one, or the tangential one when
friction is on (design §12). The tangential stiffness of `CundallStrack` is a fixed
multiple of the normal one; `Mindlin` scales the same way at this overlap.
"""
function compute_stiffness_max(law_contact::ContactLaw, stiffness::Float64,
                               overlap::Float64, friction_model, dimension::Int)
    stiffness_normal = compute_stiffness_contact(law_contact, overlap)
    friction_model === nothing && return stiffness_normal
    return max(stiffness_normal,
               compute_stiffness_tangential(friction_model, stiffness_normal, dimension))
end

"""
    compute_timestep_start(timestep_rule, masses, stiffness, mass_reference; friction_model,
                           dimension, law_contact, pressure_target, diameter_reference,
                           fraction_packing) ->
        Float64

A `CollisionTime`: `fraction_collision_time` times the shortest binary collision time
`t_col = pi sqrt(M / k)` over the two contact directions, with `M` the reduced mass of the
lightest pair for the normal direction and the rotation-included sliding mass for the
tangential one (design §12). A number: that many time units
`tau = sqrt(m_min / stiffness)`.
"""
function compute_timestep_start(
    timestep_rule::CollisionTime, masses::Vector{Float64}, stiffness::Float64,
    mass_reference::Float64; friction_model = nothing, dimension::Int = 2,
    law_contact::ContactLaw = Hookean(), pressure_target::Float64 = 1e-4,
    diameter_reference::Float64 = 1.0, fraction_packing::Float64 = 0.84)
    mass_min = minimum(masses)
    mass_normal = mass_min / 2                      # reduced mass of the lightest pair
    overlap = estimate_overlap(law_contact, stiffness, pressure_target, diameter_reference,
                               dimension, fraction_packing)
    stiffness_normal = compute_stiffness_contact(law_contact, overlap)
    if friction_model === nothing
        return timestep_rule.fraction_collision_time * pi *
               sqrt(mass_normal / stiffness_normal)
    end
    stiffness_tangential = compute_stiffness_tangential(friction_model, stiffness_normal,
                                                        dimension)
    # 1/M_t = (1 + 1/kappa)/M_n = (1 + compute_ratio_inertia)/M_n for a pair of one shape
    # (design §8), so M_t = M_n/(1 + compute_ratio_inertia).
    mass_tangential = mass_normal / (1 + compute_ratio_inertia(dimension))
    time_normal = sqrt(mass_normal / max(stiffness_normal, eps()))
    time_tangential = sqrt(mass_tangential / max(stiffness_tangential, eps()))
    return timestep_rule.fraction_collision_time * pi * min(time_normal, time_tangential)
end

# A fixed step is in units of tau = sqrt(m_min / k), the elastic
# time of the lightest particle, so the same number is the same physical step for any
# mass distribution. With EqualMass it equals the old sqrt(m_ref / k).
compute_timestep_start(timestep_number::Real, masses::Vector{Float64}, stiffness::Float64,
                       mass_reference::Float64; keywords...) =
    Float64(timestep_number) * sqrt(minimum(masses) / stiffness)

"""
    compute_timestep_stable(integrator, frequency, ratio_damping)

The largest step a damped oscillator tolerates under the given integrator (design §8),
with omega its angular `frequency` and zeta its `ratio_damping`: `2/omega` for the centered
velocity Verlet, `2 (sqrt(1 + zeta^2) - zeta)/omega` for the lagged form and the
semi-implicit Euler.
"""
function compute_timestep_stable(integrator::Symbol, frequency::Float64,
                                 ratio_damping::Float64)
    frequency <= 0 && return Inf
    if integrator === :centered_velocity_verlet
        return 2 / frequency
    end
    return 2 * (sqrt(1 + ratio_damping^2) - ratio_damping) / frequency
end

"""
    compute_frequency_and_timestep_stable(system, timestep, algorithm) ->
        (frequency_max, timestep_stable)

The highest contact frequency in the packing and the smallest stable step over its contacts
against the chosen step. Each contact's step is the algorithm's integrator step at that
contact's own damping ratio, `zeta = gamma / (2 M omega)`, with `gamma` the dashpot
coefficient the force model uses (`compute_contact_dashpots`). The caller warns when
`timestep` exceeds it; the step itself is never changed (design §8, §12).
"""
function compute_frequency_and_timestep_stable(
    system::ParticleSystem{Dimension}, timestep::Float64, algorithm) where {Dimension}
    integrator = algorithm isa DampedDynamics ? algorithm.integrator : :semi_implicit_euler
    damping_model = hasproperty(algorithm, :damping_model) ? algorithm.damping_model :
                    nothing
    frequency_max = 0.0
    timestep_stable = Inf
    @inbounds for index_contact in eachindex(system.contacts_table.forces_normal)
        index_first = system.contacts_table.particles_first[index_contact]
        index_second = system.contacts_table.particles_second[index_contact]
        mass_normal = index_second == 0 ? system.masses[index_first] :
                      1 / (1 / system.masses[index_first] + 1 / system.masses[index_second])
        frequency_normal =
            sqrt(system.contacts_table.stiffnesses_normal[index_contact] / mass_normal)
        frequency_max = max(frequency_max, frequency_normal)
        coefficient_dashpot_normal, coefficient_dashpot_tangential =
            compute_contact_dashpots(damping_model, system, index_contact, Dimension)
        ratio_damping_normal =
            coefficient_dashpot_normal /
            (2 *
             sqrt(system.contacts_table.stiffnesses_normal[index_contact] * mass_normal))
        timestep_stable = min(timestep_stable,
                              compute_timestep_stable(integrator, frequency_normal,
                                                      ratio_damping_normal))
        if system.contacts_table.stiffnesses_tangential[index_contact] > 0
            mass_tangential_inverse = index_second == 0 ?
                1 / system.masses[index_first] +
                system.contacts_table.levers_first[index_contact]^2 /
                system.moments_inertia[index_first] :
                1 / system.masses[index_first] + 1 / system.masses[index_second] +
                system.contacts_table.levers_first[index_contact]^2 /
                system.moments_inertia[index_first] +
                system.contacts_table.levers_second[index_contact]^2 /
                system.moments_inertia[index_second]
            frequency_tangential =
                sqrt(system.contacts_table.stiffnesses_tangential[index_contact] *
                     mass_tangential_inverse)
            frequency_max = max(frequency_max, frequency_tangential)
            mass_tangential = damping_model isa ContactDamping &&
                              damping_model.mass_tangential === :pair ? mass_normal :
                              1 / mass_tangential_inverse
            ratio_damping_tangential =
                coefficient_dashpot_tangential /
                (2 * sqrt(system.contacts_table.stiffnesses_tangential[index_contact] *
                          mass_tangential))
            timestep_stable = min(timestep_stable,
                                  compute_timestep_stable(integrator, frequency_tangential,
                                                          ratio_damping_tangential))
        end
    end
    return frequency_max, timestep_stable
end

"""
    compute_contact_dashpots(damping_model, system, index_contact, dimension) ->
        (coefficient_dashpot_normal, coefficient_dashpot_tangential)

The dashpot coefficients of contact `index_contact` for the damping setting, or zeros with
no damping. `RelativeVelocityDamping` applies `gamma = M_n * rate` in both directions
(design §8).
"""
function compute_contact_dashpots(damping_model, system::ParticleSystem, index_contact::Int,
                                  dimension::Int)
    damping_model === nothing && return (0.0, 0.0)
    if damping_model isa RelativeVelocityDamping
        index_first = system.contacts_table.particles_first[index_contact]
        index_second = system.contacts_table.particles_second[index_contact]
        mass_normal = index_second == 0 ? system.masses[index_first] :
                      1 / (1 / system.masses[index_first] + 1 / system.masses[index_second])
        coefficient_dashpot = mass_normal * damping_model.rate_damping
        return coefficient_dashpot,
               (system.contacts_table.stiffnesses_tangential[index_contact] > 0 ?
                coefficient_dashpot :
                0.0)
    end
    return compute_dashpot_coefficients(damping_model, system.contacts_table, index_contact,
                                        system.masses, system.moments_inertia, dimension)
end
