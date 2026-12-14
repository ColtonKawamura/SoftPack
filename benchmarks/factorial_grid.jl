# The grid shared by the full-factorial sweep and the shear check.
# factorial.jl runs it; shear_modulus.jl hooks its linear-response check onto
# the same 2480 packing attempts, so the two scripts cannot drift apart.

using SoftPack, Random

const BASE = (target = Pressure(1e-3), convergence = RelativeForce(tolerance = 1e-3),
              pressure_tolerance = 0.05, steps_max = 60_000, failure_action = :warn)

opts(; extra...) = (; BASE..., extra...)
count_for(D) = D == 2 ? 32 : 64

# --- random settings for the deep and serialization blocks ------------------
function random_packparams(rng; D = rand(rng, (2, 3)))
    n = count_for(D)
    contact = rand(rng) < 0.5 ? Hookean(stiffness = rand(rng, (0.1, 1.0, 10.0))) :
                                Hertzian(stiffness = rand(rng, (0.1, 1.0, 10.0)))
    friction = if contact isa Hertzian
        rand(rng, (nothing,
                   CundallStrack(friction_coefficient = rand(rng, (0.0, 0.1, 0.5, 1.0)),
                                 stiffness_ratio = rand(rng, (:matched, 0.5, 1.0))),
                   Mindlin(friction_coefficient = rand(rng, (0.0, 0.1, 0.5, 1.0)),
                           poisson_ratio = rand(rng, (0.0, 0.3, -0.5)))))
    else
        rand(rng, (nothing,
                   CundallStrack(friction_coefficient = rand(rng, (0.0, 0.1, 0.5, 1.0)),
                                 stiffness_ratio = rand(rng, (:matched, 0.5, 1.0)))))
    end
    size_rule = rand(rng, 1:4)
    if size_rule == 1
        distribution = Bidisperse(diameter_small = rand(rng, (0.5, 1.0, 2.0)),
                                  diameter_ratio = rand(rng, (1.0, 1.4, 2.0, 3.0)),
                                  fraction_small = rand(rng, (0.0, 0.25, 0.5, 1.0)))
        diameters = nothing
    elseif size_rule == 2
        distribution = UniformPolydisperse(diameter_mean = rand(rng, (0.5, 1.0, 2.0)),
                                           spread = rand(rng, (0.0, 0.2, 0.5, 0.9)))
        diameters = nothing
    elseif size_rule == 3
        distribution = Monodisperse(diameter = rand(rng, (0.5, 1.0, 2.0)))
        diameters = nothing
    else
        distribution = Bidisperse()
        pattern = rand(rng, 1:4)
        diameters = pattern == 1 ? ones(n) :
                    pattern == 2 ? [isodd(i) ? 1.0 : 1.4 for i in 1:n] :
                    pattern == 3 ? [i <= n ÷ 2 ? 0.5 : 1.0 for i in 1:n] :
                                   [1.4; fill(1.0, n - 1)]
    end
    mass = rand(rng, (EqualMass(mass = rand(rng, (0.1, 1.0, 10.0))),
                      Density(density = rand(rng, (0.1, 1.0, 10.0)))))
    boundary = rand(rng, (Periodic(), Walls(friction = true), Walls(friction = false)))
    convergence = rand(rng, (RelativeForce(tolerance = 1e-2),
                             LeidenAcceleration(tolerance = 1e-8),
                             KineticEnergy(tolerance = 1e-6),
                             RestartTest()))
    rattlers = rand(rng, (ContactCount(), ContactCount(cone_test = false),
                          TwoContact(), ForceFloor(floor = rand(rng, (1e-3, 1e-2))),
                          Unresolved(floor = rand(rng, (1e-5, 1e-3))), nothing))
    damping = rand(rng, (nothing,
                         ContactDamping(normal = rand(rng, (0.0, 0.5, 0.98, 1.5)),
                                        tangential = rand(rng, (0.0, 0.5, 0.98, 1.5)),
                                        tangential_mass = rand(rng, (:with_rotation, :pair)),
                                        attractive = rand(rng, (false, true))),
                         ViscousRate(normal = rand(rng, (0.0, 0.5, 1.5)),
                                     tangential = rand(rng, (0.0, 0.5, 1.5))),
                         RelativeVelocityDamping(rate = rand(rng, (0.0, 0.5, 1.5)))))
    drag = rand(rng, (nothing,
                      StokesDrag(velocity = rand(rng, (0.0, 0.5, 1.0)),
                                 spin = rand(rng, (0.0, 0.5, 1.0)),
                                 during = rand(rng, (:always, :compression)))))
    algorithm = if rand(rng) < 0.5
        FIRE(timestep_max = rand(rng, (1.0, 10.0)), timestep_min = rand(rng, (0.01, 0.02)),
             delay = rand(rng, (0, 20)), timestep_grow = rand(rng, (1.0, 1.1)),
             timestep_shrink = rand(rng, (0.25, 0.5)),
             mixing_coefficient = rand(rng, (0.05, 0.25)),
             mixing_shrink = rand(rng, (0.9, 0.99)),
             uphill_max = rand(rng, (10, 2000)),
             inertia_correction = rand(rng, (true, false)),
             delay_initial = rand(rng, (true, false)),
             displacement_max = rand(rng, (0.05, 0.1, 0.5)),
             damping = damping, drag = drag)
    else
        DampedDynamics(integrator = rand(rng, (:centered_velocity_verlet,
                                               :lagged_velocity_verlet,
                                               :semi_implicit_euler)),
                       damping = damping, drag = drag)
    end
    timestep = rand(rng) < 0.75 ?
        CollisionTime(fraction = 1 / rand(rng, (20, 50, 100, 200))) :
        rand(rng, (1e-3, 1e-2))
    snapshots = rand(rng) < 0.15 ? Snapshots(every = rand(rng, (1000, 5000))) : nothing
    movie = rand(rng) < 0.08 ?
        Movie(joinpath(mktempdir(), "factorial.mp4"); every = 5000, size = 80,
              shading = rand(rng, (:ball, :flat))) : nothing
    restart_file = rand(rng) < 0.15 ?
        RestartFile(joinpath(mktempdir(), "factorial.h5"); every = rand(rng, (1000, 5000))) : nothing
    return PackParams(
        dimension = D, particles_count = n, particles_size_distribution = distribution,
        particles_diameters = diameters, contact = contact, friction = friction,
        mass = mass, target = Pressure(rand(rng, (1e-2, 1e-3, 1e-4))),
        boundary = boundary, initial_state = Dilute(packing_fraction = rand(rng, (0.08, 0.15, 0.2, 0.25))),
        protocol = IsotropicCompression(strain_step = rand(rng, (2e-3, 1e-2, 5e-2))),
        convergence = convergence, pressure_tolerance = rand(rng, (0.02, 0.05, 0.1)),
        steps_max = 20_000, failure_action = :warn, restart_packing = nothing,
        restart_file = restart_file, algorithm = algorithm, timestep = timestep,
        rattlers = rattlers, seed = rand(rng, 0:10), snapshots = snapshots, movie = movie)
end

function options_of(p::PackParams)
    return NamedTuple{fieldnames(PackParams)}(Tuple(getfield(p, f) for f in fieldnames(PackParams)))
end
