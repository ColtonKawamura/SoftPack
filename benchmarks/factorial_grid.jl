# The grid shared by the full-factorial sweep and the shear check.
# factorial.jl runs it; shear_modulus.jl hooks its linear-response check onto
# the same 2480 packing attempts, so the two scripts cannot drift apart.

using SoftPack, Random

const OPTIONS_BASE =
    (target = Pressure(1e-3), convergence_criteria = RelativeForce(tolerance_force = 1e-3),
     tolerance_pressure = 0.05, steps_number_max = 60_000, failure_action = :warn)

build_options(; options_extra...) = (; OPTIONS_BASE..., options_extra...)
choose_particles_number(dimension) = dimension == 2 ? 32 : 64

# --- random settings for the deep and serialization blocks ------------------
function build_pack_parameters_random(random_number_generator;
                                      dimension = rand(random_number_generator, (2, 3)))
    particles_number = choose_particles_number(dimension)
    law_contact = rand(random_number_generator) < 0.5 ?
                  Hookean(stiffness = rand(random_number_generator, (0.1, 1.0, 10.0))) :
                  Hertzian(stiffness = rand(random_number_generator, (0.1, 1.0, 10.0)))
    friction_model = if law_contact isa Hertzian
        rand(random_number_generator,
             (nothing, CundallStrack(coefficient_friction = rand(random_number_generator,
                                                                 (0.0, 0.1, 0.5, 1.0)),
                                     ratio_stiffness = rand(random_number_generator,
                                                            (:matched, 0.5, 1.0))),
              Mindlin(coefficient_friction = rand(random_number_generator,
                                                  (0.0, 0.1, 0.5, 1.0)),
                      ratio_poisson = rand(random_number_generator, (0.0, 0.3, -0.5)))))
    else
        rand(random_number_generator,
             (nothing, CundallStrack(coefficient_friction = rand(random_number_generator,
                                                                 (0.0, 0.1, 0.5, 1.0)),
                                     ratio_stiffness = rand(random_number_generator,
                                                            (:matched, 0.5, 1.0)))))
    end
    index_size_rule = rand(random_number_generator, 1:4)
    if index_size_rule == 1
        particles_size_distribution = Bidisperse(
            diameter_small = rand(random_number_generator, (0.5, 1.0, 2.0)),
            ratio_diameter = rand(random_number_generator, (1.0, 1.4, 2.0, 3.0)),
            fraction_small = rand(random_number_generator, (0.0, 0.25, 0.5, 1.0)))
        particles_diameters = nothing
    elseif index_size_rule == 2
        particles_size_distribution = UniformPolydisperse(
            diameter_mean = rand(random_number_generator, (0.5, 1.0, 2.0)),
            spread_diameter = rand(random_number_generator, (0.0, 0.2, 0.5, 0.9)))
        particles_diameters = nothing
    elseif index_size_rule == 3
        particles_size_distribution = Monodisperse(diameter = rand(random_number_generator,
                                                                   (0.5, 1.0, 2.0)))
        particles_diameters = nothing
    else
        particles_size_distribution = Bidisperse()
        pattern_number = rand(random_number_generator, 1:4)
        particles_diameters = pattern_number == 1 ? ones(particles_number) :
                              pattern_number == 2 ?
            [isodd(index_particle) ? 1.0 : 1.4 for index_particle in 1:particles_number] :
            pattern_number == 3 ? [index_particle <= particles_number ÷ 2 ? 0.5 : 1.0
                                   for index_particle in 1:particles_number] :
            [1.4; fill(1.0, particles_number - 1)]
    end
    mass_rule = rand(random_number_generator,
                     (EqualMass(mass = rand(random_number_generator, (0.1, 1.0, 10.0))),
                      Density(density = rand(random_number_generator, (0.1, 1.0, 10.0)))))
    boundary = rand(random_number_generator,
                    (Periodic(), Walls(has_friction = true), Walls(has_friction = false)))
    convergence_criteria = rand(random_number_generator,
                                (RelativeForce(tolerance_force = 1e-2),
                                 LeidenAcceleration(tolerance_acceleration = 1e-8),
                                 KineticEnergy(tolerance_energy = 1e-6), RestartTest()))
    rattlers_criteria = rand(
        random_number_generator,
        (ContactCount(), ContactCount(use_cone_test = false), TwoContact(),
         ForceFloor(floor_force = rand(random_number_generator, (1e-3, 1e-2))),
         Unresolved(floor_force = rand(random_number_generator, (1e-5, 1e-3))), nothing))
    damping_model = rand(
        random_number_generator,
        (nothing,
         ContactDamping(
             ratio_damping_normal = rand(random_number_generator, (0.0, 0.5, 0.98, 1.5)),
             ratio_damping_tangential = rand(random_number_generator,
                                             (0.0, 0.5, 0.98, 1.5)),
             mass_tangential = rand(random_number_generator, (:with_rotation, :pair)),
             allow_attraction = rand(random_number_generator, (false, true))),
         ViscousRate(rate_damping_normal = rand(random_number_generator, (0.0, 0.5, 1.5)),
                     rate_damping_tangential = rand(random_number_generator,
                                                    (0.0, 0.5, 1.5))),
         RelativeVelocityDamping(rate_damping = rand(random_number_generator,
                                                     (0.0, 0.5, 1.5)))))
    drag_model = rand(
        random_number_generator,
        (nothing,
         StokesDrag(rate_drag_velocity = rand(random_number_generator, (0.0, 0.5, 1.0)),
                    rate_drag_spin = rand(random_number_generator, (0.0, 0.5, 1.0)),
                    active_during = rand(random_number_generator,
                                         (:always, :compression)))))
    algorithm = if rand(random_number_generator) < 0.5
        FIRE(timestep_max = rand(random_number_generator, (1.0, 10.0)),
             timestep_min = rand(random_number_generator, (0.01, 0.02)),
             steps_number_delay = rand(random_number_generator, (0, 20)),
             factor_timestep_grow = rand(random_number_generator, (1.0, 1.1)),
             factor_timestep_shrink = rand(random_number_generator, (0.25, 0.5)),
             coefficient_mixing = rand(random_number_generator, (0.05, 0.25)),
             factor_mixing_shrink = rand(random_number_generator, (0.9, 0.99)),
             uphill_steps_number_max = rand(random_number_generator, (10, 2000)),
             use_inertia_correction = rand(random_number_generator, (true, false)),
             use_initial_delay = rand(random_number_generator, (true, false)),
             displacement_max = rand(random_number_generator, (0.05, 0.1, 0.5)),
             damping_model = damping_model, drag_model = drag_model)
    else
        DampedDynamics(integrator = rand(random_number_generator,
                                         (:centered_velocity_verlet,
                                          :lagged_velocity_verlet, :semi_implicit_euler)),
                       damping_model = damping_model, drag_model = drag_model)
    end
    timestep = rand(random_number_generator) < 0.75 ? CollisionTime(
        fraction_collision_time = 1 / rand(random_number_generator, (20, 50, 100, 200))) :
               rand(random_number_generator, (1e-3, 1e-2))
    snapshots = rand(random_number_generator) < 0.15 ?
                Snapshots(every = rand(random_number_generator, (1000, 5000))) :
                nothing
    movie = rand(random_number_generator) < 0.08 ?
        Movie(joinpath(mktempdir(), "factorial.mp4"); every = 5000, size_pixels = 80,
              shading = rand(random_number_generator, (:ball, :flat))) : nothing
    restart_file = rand(random_number_generator) < 0.15 ?
                   RestartFile(joinpath(mktempdir(), "factorial.h5");
                               every = rand(random_number_generator, (1000, 5000))) :
                   nothing
    return PackParameters(
        dimension = dimension, particles_number = particles_number,
        particles_size_distribution = particles_size_distribution,
        particles_diameters = particles_diameters, law_contact = law_contact,
        friction_model = friction_model, mass_rule = mass_rule,
        target = Pressure(rand(random_number_generator, (1e-2, 1e-3, 1e-4))),
        boundary = boundary,
        initial_state = Dilute(fraction_packing = rand(random_number_generator,
                                                       (0.08, 0.15, 0.2, 0.25))),
        protocol = IsotropicCompression(strain_step = rand(random_number_generator,
                                                           (2e-3, 1e-2, 5e-2))),
        convergence_criteria = convergence_criteria,
        tolerance_pressure = rand(random_number_generator, (0.02, 0.05, 0.1)),
        steps_number_max = 20_000, failure_action = :warn, restart_packing = nothing,
        restart_file = restart_file, algorithm = algorithm, timestep = timestep,
        rattlers_criteria = rattlers_criteria, seed = rand(random_number_generator, 0:10),
        snapshots = snapshots, movie = movie)
end

function collect_options(parameters::PackParameters)
    return NamedTuple(setting_name => getfield(parameters, setting_name)
                      for setting_name in SoftPack.SETTING_NAMES)
end
