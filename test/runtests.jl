using Aqua
using SoftPack
using SoftPack: SVector, StableRNG, RunControl, ConvergenceContext, build_run_state
import SoftPack: figure, axis!, lines!, legend!, save
using LinearAlgebra: dot, norm
using Test
using HDF5
using StaticArrays
using TOML
using Dates: Millisecond

# A brute-force copy of the probe that made the design's worked example
# (probe-compression-protocol branch, probes/compression/init_state.jl), so the
# cell-grid placement can be checked against it particle by particle.
function build_initial_state_reference(seed, diameters, fraction_packing, dimension)
    random_number_generator = StableRNG(seed)
    radii = diameters ./ 2
    length_box_side = SoftPack.compute_length_box_side(
        SoftPack.compute_volume_total(diameters, dimension), fraction_packing, dimension)
    placement_order = sortperm(diameters; rev = true, alg = MergeSort)
    positions = zeros(length(diameters), dimension)
    particles_placed = Int[]
    draws_number = 0
    for index_particle in placement_order
        while true
            draws_number += 1
            position_trial = [rand(random_number_generator) * length_box_side
                              for _ in 1:dimension]
            is_clear = true
            for index_placed in particles_placed
                displacement = positions[index_placed, :] .- position_trial
                displacement .-= length_box_side .* round.(displacement ./ length_box_side)
                if sqrt(sum(abs2, displacement)) -
                   (radii[index_placed] + radii[index_particle]) <= 0
                    is_clear = false
                    break
                end
            end
            if is_clear
                positions[index_particle, :] = position_trial
                push!(particles_placed, index_particle)
                break
            end
        end
    end
    return positions, length_box_side, draws_number
end

# Elastic energy of a configuration, every pair checked (for finite differences).
function compute_energy_all_pairs(positions, diameters, length_box_side, stiffness)
    energy_elastic = 0.0
    for index_first in 1:length(positions)-1,
        index_second in index_first+1:length(positions)
        displacement = SoftPack.find_minimum_image(
            positions[index_first] - positions[index_second], length_box_side)
        overlap =
            (diameters[index_first] + diameters[index_second]) / 2 - norm(displacement)
        overlap > 0 && (energy_elastic += stiffness * overlap^2 / 2)
    end
    return energy_elastic
end

# A random overlapping configuration (no compression, just positions).
function build_system_random(dimension; particles_number = 60, fraction_packing = 0.9,
                             seed = 3)
    random_number_generator = StableRNG(seed)
    diameters = [isodd(index_particle) ? 1.0 : 1.4 for index_particle in 1:particles_number]
    volume_particles = sum(SoftPack.compute_particle_volume(diameter, dimension)
                           for diameter in diameters)
    length_box_side = (volume_particles / fraction_packing)^(1 / dimension)
    positions = [SVector{dimension,Float64}(
        ntuple(_ -> rand(random_number_generator) * length_box_side, dimension))
                 for _ in 1:particles_number]
    return SoftPack.ParticleSystem(positions, diameters, ones(particles_number),
                                   length_box_side, Hookean())
end

@testset "SoftPack" begin

@testset "defaults are the design's (§0)" begin
    parameters = PackParameters()
    @test parameters.dimension == 2
    @test parameters.particles_number == 256
    @test parameters.particles_size_distribution == Bidisperse(1.0, 1.4, 0.5)
    @test parameters.law_contact == Hookean(1.0)
    @test parameters.friction_model === nothing
    @test parameters.mass_rule == EqualMass(1.0)
    @test parameters.target == Pressure(1e-4)
    @test parameters.boundary == Periodic()
    @test parameters.initial_state == Dilute(0.25)
    @test parameters.protocol == IsotropicCompression(1e-2)
    @test parameters.convergence_criteria == RelativeForce(1e-8)
    @test parameters.tolerance_pressure == 1e-4
    @test parameters.steps_number_max == 10^7
    @test parameters.failure_action === :warn
    @test parameters.timestep == CollisionTime(1 / 50)
    @test parameters.rattlers_criteria == ContactCount(true)
    @test parameters.seed == 1
    @test parameters.algorithm isa FIRE
    @test parameters.snapshots === nothing && parameters.movie === nothing &&
          parameters.restart_file === nothing
    @test DampedDynamics().integrator === :centered_velocity_verlet
    @test DampedDynamics().damping_model == ContactDamping()
    @test ContactDamping().ratio_damping_normal == 0.98 &&
          ContactDamping().ratio_damping_tangential == 0.98
    @test CundallStrack().coefficient_friction == 0.5
    @test CundallStrack().ratio_stiffness === :matched
    @test Mindlin().ratio_poisson == 0.0
    fire = FIRE()
    @test (fire.timestep_max, fire.timestep_min, fire.steps_number_delay,
           fire.factor_timestep_grow, fire.factor_timestep_shrink, fire.coefficient_mixing,
           fire.factor_mixing_shrink, fire.uphill_steps_number_max) ==
          (10.0, 0.02, 20, 1.1, 0.5, 0.25, 0.99, 2000)
end

@testset "diameters, masses and scales (§3, §4)" begin
    diameters = SoftPack.draw_diameters(Bidisperse(), 256, StableRNG(1))
    @test count(==(1.0), diameters) == 128 && count(==(1.4), diameters) == 128
    @test sum(SoftPack.compute_particle_volume(
        diameter, 2) for diameter in diameters) ≈ 297.5716561 atol =
        1e-6
    diameters_uniform = SoftPack.draw_diameters(UniformPolydisperse(), 1000, StableRNG(2))
    @test all(0.8 .<= diameters_uniform .<= 1.2)
    @test abs(sum(diameters_uniform) / 1000 - 1) < 0.02
    @test SoftPack.draw_diameters(Monodisperse(diameter = 2.0), 3, nothing) ==
          [2.0, 2.0, 2.0]
    @test SoftPack.compute_diameter_reference(PackParameters(), diameters) == 1.0
    @test SoftPack.compute_diameter_reference(
              PackParameters(particles_diameters = [1.0, 3.0]), [1.0, 3.0]) == 2.0
    masses = SoftPack.compute_particle_masses(Density(1.0), diameters, 2)
    @test masses[1] ≈ pi / 4 && masses[end] ≈ pi * 1.4^2 / 4
    @test SoftPack.compute_mass_reference(Density(1.0), masses) ≈ sum(masses) / 256
    @test SoftPack.compute_moment_inertia(1.0, 1.0, 2) ≈ 1 / 8   # disk: m d^2 / 8
    @test SoftPack.compute_moment_inertia(1.0, 1.0, 3) ≈ 1 / 10  # sphere: m d^2 / 10
    @test SoftPack.compute_ratio_inertia(2) == 2.0 &&
          SoftPack.compute_ratio_inertia(3) == 2.5
    @test SoftPack.compute_stiffness_tangential(CundallStrack(), 1.0, 2) ≈ 1 / 3
    @test SoftPack.compute_stiffness_tangential(CundallStrack(), 1.0, 3) ≈ 2 / 7
    @test SoftPack.compute_stiffness_tangential(Mindlin(ratio_poisson = 0.0), 1.0, 2) ≈
          1.0
    @test SoftPack.compute_stiffness_tangential(Mindlin(ratio_poisson = 0.3), 1.0, 2) ≈
          (2 * 0.7) / 1.7
end

@testset "box and rotation helpers" begin
    length_box_side = 10.0
    @test SoftPack.find_minimum_image(SVector(6.0, -6.0), length_box_side) ==
          SVector(-4.0, 4.0)
    @test SoftPack.find_minimum_image(SVector(1.25, -2.5), length_box_side) ==
          SVector(1.25, -2.5)
    @test SoftPack.wrap_into_box(SVector(-1.0, 12.5), length_box_side) == SVector(9.0, 2.5)
    @test SoftPack.cross_spin_with_position(SVector(2.0), SVector(1.0, 0.0)) ==
          SVector(0.0, 2.0)
    @test SoftPack.cross_position_with_force(SVector(0.0, 1.0), SVector(1.0, 0.0)) ==
          SVector(-1.0)
    @test SoftPack.compute_tangent(SVector(1.0, 0.0)) == SVector(0.0, 1.0)
    @test norm(SoftPack.compute_tangent(SVector(0.0, 0.0, 1.0))) ≈ 1
    @test SoftPack.project_onto_plane(SVector(1.0, 2.0), SVector(1.0, 0.0)) ==
          SVector(0.0, 2.0)
end

@testset "initial state reproduces the design's worked example (§2)" begin
    diameters = SoftPack.draw_diameters(Bidisperse(), 256, StableRNG(1))
    positions, length_box_side, trials_number, trials_number_most =
        SoftPack.place_particles_dilute(Val(2), diameters, 0.25, StableRNG(1))
    @test length_box_side ≈ 34.50 atol = 0.005
    @test trials_number == 493
    @test trials_number_most == 19
    @test length_box_side == 34.50053078710678
    @test positions[1] == SVector(10.822840694660744, 25.047196478189626)
    gaps = [norm(SoftPack.find_minimum_image(
                     positions[index_first] - positions[index_second], length_box_side)) -
            (diameters[index_first] + diameters[index_second]) / 2
            for index_first in 1:255 for index_second in index_first+1:256]
    @test minimum(gaps) > 0
    @test minimum(gaps) ≈ 1.8e-3 atol = 1e-4
    positions_reference, length_box_side_reference, draws_number =
        build_initial_state_reference(1, diameters, 0.25, 2)
    @test length_box_side == length_box_side_reference && trials_number == draws_number
    @test all(positions[index_particle] == SVector(positions_reference[index_particle, 1],
                                                   positions_reference[index_particle, 2])
              for index_particle in 1:256)
    diameters_3d = SoftPack.draw_diameters(Bidisperse(), 100, nothing)
    positions_3d, _, trials_number_3d, _ =
        SoftPack.place_particles_dilute(Val(3), diameters_3d, 0.2, StableRNG(5))
    positions_reference_3d, _, draws_number_3d =
        build_initial_state_reference(5, diameters_3d, 0.2, 3)
    @test trials_number_3d == draws_number_3d
    @test all(positions_3d[index_particle] ==
              SVector(positions_reference_3d[index_particle, 1],
                      positions_reference_3d[index_particle, 2],
                      positions_reference_3d[index_particle, 3])
              for index_particle in 1:100)
    # walls: the centers stay a radius inside
    positions_walls, length_box_side_walls, _, _ =
        SoftPack.place_particles_dilute(Val(2), diameters, 0.25, StableRNG(1), Walls())
    @test all(all(
        positions_walls[index_particle] .>= diameters[index_particle] / 2 .- 1e-12)
              for index_particle in 1:256)
    @test all(all(positions_walls[index_particle] .<=
                  length_box_side_walls .- diameters[index_particle] / 2 .+ 1e-12)
              for index_particle in 1:256)
    @test_throws ArgumentError SoftPack.place_particles_dilute(
        Val(2), diameters, 0.9, StableRNG(1); trials_number_max = 100)
end

@testset "neighbor list finds every contact" begin
    for dimension in (2, 3)
        system = build_system_random(dimension; particles_number = 300,
                                     fraction_packing = 0.8)
        SoftPack.evaluate_forces!(system)
        pairs_found = Set(zip(system.contacts_table.particles_first,
                              system.contacts_table.particles_second))
        pairs_expected = Set{Tuple{Int,Int}}()
        for index_first in 1:299, index_second in index_first+1:300
            displacement = SoftPack.find_minimum_image(system.positions[index_first] -
                                                       system.positions[index_second],
                                                       system.length_box_side)
            norm(displacement) <
            (system.diameters[index_first] + system.diameters[index_second]) / 2 &&
                push!(pairs_expected, (index_first, index_second))
        end
        @test pairs_found == pairs_expected
        @test length(pairs_found) > 100
    end
end

@testset "forces are minus the energy gradient; pressure is -dU/dV (§2)" begin
    for dimension in (2, 3)
        system = build_system_random(dimension)
        SoftPack.evaluate_forces!(system)
        @test system.energy_elastic ≈
              compute_energy_all_pairs(system.positions, system.diameters,
                                       system.length_box_side, 1.0)
        @test norm(sum(system.forces)) < 1e-12                     # Newton's third law
        @test norm(sum(system.torques)) < 1e-12
        step_difference = 1e-6
        difference_max = 0.0
        for index_particle in (1, 7, 30), index_axis in 1:dimension
            displacement = SVector{dimension,Float64}(
                ntuple(index_component -> index_component == index_axis ? step_difference :
                                          0.0,
                       dimension))
            positions_plus = copy(system.positions)
            positions_plus[index_particle] += displacement
            positions_minus = copy(system.positions)
            positions_minus[index_particle] -= displacement
            energy_gradient = (compute_energy_all_pairs(positions_plus, system.diameters,
                                                        system.length_box_side, 1.0) -
                               compute_energy_all_pairs(positions_minus, system.diameters,
                                                        system.length_box_side, 1.0)) /
                              (2step_difference)
            difference_max =
                max(difference_max,
                    abs(system.forces[index_particle][index_axis] + energy_gradient))
        end
        @test difference_max < 1e-7
        compute_energy_scaled = factor_scale -> compute_energy_all_pairs(
            factor_scale .* system.positions, system.diameters,
            factor_scale * system.length_box_side, 1.0)
        energy_derivative = (compute_energy_scaled(1 + step_difference) -
                             compute_energy_scaled(1 - step_difference)) /
                            (2step_difference)
        pressure = SoftPack.compute_pressure_contact(system.contacts_table,
                                                     system.length_box_side, dimension)
        @test pressure ≈ -energy_derivative / (
            dimension * system.length_box_side^dimension) rtol =
            1e-6
    end
end

@testset "Hertzian contact law (§2)" begin
    system_hookean = build_system_random(2; particles_number = 20, fraction_packing = 0.9)
    system_hertzian = SoftPack.ParticleSystem(
        system_hookean.positions, system_hookean.diameters, system_hookean.masses,
        system_hookean.length_box_side, Hertzian(stiffness = 2.0))
    SoftPack.evaluate_forces!(system_hertzian)
    index_contact = 1
    overlap = system_hertzian.contacts_table.overlaps[index_contact]
    @test system_hertzian.contacts_table.forces_normal[index_contact] ≈
          2.0 * overlap * sqrt(overlap)
    @test system_hertzian.contacts_table.stiffnesses_normal[index_contact] ≈
          1.5 * 2.0 * sqrt(overlap)
end

@testset "friction: a slid pair (§13, §7)" begin
    friction_model = CundallStrack(coefficient_friction = 0.5)
    system = SoftPack.ParticleSystem([SVector(0.0, 0.0), SVector(0.9, 0.0)], [1.0, 1.0],
                                     [1.0, 1.0], 10.0, Hookean(), friction_model,
                                     Periodic())
    SoftPack.evaluate_forces!(system)
    @test norm(system.contacts_table.forces_tangential[1]) == 0
    system.positions[2] = SVector(0.9, -0.02)          # slide the second disk along y
    SoftPack.evaluate_forces!(system)
    @test system.contacts_table.normals[1] ≈ SVector(-1.0, 0.0) atol = 0.03
    # the spring pulls particle 1 along -y
    @test system.contacts_table.forces_tangential[1][2] < 0
    @test system.forces[2][2] > 0
    @test system.torques[1][1] < 0 && system.torques[2][1] < 0
    @test !system.contacts_table.is_sliding[1]  # the stored flag lags one evaluation
    system.positions[2] = SVector(0.9, -0.25)   # a large slide reaches the Coulomb cap
    SoftPack.evaluate_forces!(system)
    force_tangential_max = 0.5 * system.contacts_table.forces_normal[1]
    @test norm(system.contacts_table.forces_tangential[1]) ≈ force_tangential_max rtol =
        1e-6
    # the flag is read on the next evaluation
    SoftPack.evaluate_forces!(system)
    @test system.contacts_table.is_sliding[1]
    # breaking the contact resets the spring
    system.positions[2] = SVector(3.0, 0.0)
    SoftPack.evaluate_forces!(system)
    @test isempty(system.contacts_table.particles_first)
end

@testset "relative-velocity dashpots: explicit force equals -Gamma v, walls included (§8)" begin
    # a disk on a wall and a disk on the first: the explicit dashpot force must equal the
    # implicit damping matrix applied to the velocities, with the non-attraction clamp
    # inactive
    system = SoftPack.ParticleSystem([SVector(0.4, 5.0), SVector(1.3, 5.0)], [1.0, 1.0],
                                     [1.0, 1.0], 10.0, Hookean(), nothing, Walls())
    SoftPack.evaluate_forces!(system)
    @test length(system.contacts_table) == 2
    damping_model = RelativeVelocityDamping(rate_damping = 0.5)
    velocities = [SVector(1e-3, -2e-3), SVector(-5e-4, 3e-3)]
    spins = zero.(system.spins)
    forces = [zero(SVector{2,Float64}) for _ in 1:2]
    torques = zero.(system.spins)
    SoftPack.add_relative_velocity_dashpots!(forces, torques, system, damping_model,
                                             velocities, spins)
    damping_matrix = SoftPack.build_damping_matrix(system, damping_model, nothing, false)
    velocities_all = reduce(vcat,
                            [vcat(Vector(velocities[index_particle]),
                                  Vector(spins[index_particle])) for index_particle in 1:2])
    forces_dashpot = damping_matrix * velocities_all
    @test forces_dashpot[1:2] ≈ -Vector(forces[1]) atol = 1e-12
    @test forces_dashpot[4:5] ≈ -Vector(forces[2]) atol = 1e-12
    @test norm(forces[1]) > 0                         # the wall dashpot is present
    @test all(abs.(forces_dashpot[[3, 6]]) .< 1e-12)  # no torque from this model
end

@testset "walls (§2)" begin
    system = SoftPack.ParticleSystem([SVector(0.4, 5.0)], [1.0], [1.0], 10.0, Hookean(),
                                     nothing, Walls())
    SoftPack.evaluate_forces!(system)
    @test length(system.contacts_table) == 1
    # overlap d/2 - h = 0.5 - 0.4
    @test system.contacts_table.forces_normal[1] ≈ 0.1
    @test system.forces[1] ≈ SVector(0.1, 0.0)
    @test system.contacts_table.vectors_branch[1] ≈ SVector(-0.4, 0.0)
    @test SoftPack.compute_pressure_contact(system.contacts_table, 10.0, 2) ≈
          0.1 * 0.4 / (2 * 100)
    system_upper_wall = SoftPack.ParticleSystem([SVector(9.7, 5.0)], [1.0], [1.0], 10.0,
                                                Hookean(), nothing, Walls())
    SoftPack.evaluate_forces!(system_upper_wall)
    @test system_upper_wall.forces[1] ≈ SVector(-0.2, 0.0)
    @test SoftPack.compute_pressure_contact(system_upper_wall.contacts_table, 10.0, 2) ≈
          0.2 * 0.3 / (2 * 100)
end

@testset "FIRE step rules match LAMMPS min_fire.cpp (§14)" begin
    fire = FIRE()
    fire_state = SoftPack.FireState(fire, 1.0)
    for _ in 1:20
        SoftPack.take_downhill_step!(fire_state, fire)
    end
    # no growth through step 20
    @test fire_state.timestep == 1.0 && fire_state.coefficient_mixing == 0.25
    SoftPack.take_downhill_step!(fire_state, fire)
    # the 21st grows
    @test fire_state.timestep ≈ 1.1 && fire_state.coefficient_mixing ≈ 0.25 * 0.99
    for _ in 1:100
        SoftPack.take_downhill_step!(fire_state, fire)
    end
    @test fire_state.timestep == 10.0                      # capped at timestep_max
    @test fire_state.coefficient_mixing ≈ 0.25 * 0.99^101  # mixing keeps shrinking
    fire_state = SoftPack.FireState(fire, 1.0)
    timesteps = Float64[]
    for index_step in 1:8
        @test !SoftPack.take_uphill_step!(fire_state, fire, 100 + index_step)
        push!(timesteps, fire_state.timestep)
    end
    @test timesteps ≈ [0.5, 0.25, 0.125, 0.0625, 0.03125, 0.03125, 0.03125, 0.03125]
    @test fire_state.coefficient_mixing == 0.25
    fire_state = SoftPack.FireState(fire, 1.0)
    fire_state.coefficient_mixing = 0.1
    for index_step in 1:19
        SoftPack.take_uphill_step!(fire_state, fire, index_step)
    end
    @test fire_state.timestep == 1.0 && fire_state.coefficient_mixing == 0.1
    SoftPack.take_uphill_step!(fire_state, fire, 20)
    @test fire_state.timestep == 0.5 && fire_state.coefficient_mixing == 0.25
    fire_state = SoftPack.FireState(fire, 1.0)
    @test !any(SoftPack.take_uphill_step!(fire_state, fire, 100) for _ in 1:2000)
    @test SoftPack.take_uphill_step!(fire_state, fire, 100)
end

@testset "FIRE minimizes a random overlapping configuration" begin
    system = build_system_random(2; particles_number = 64, fraction_packing = 0.9)
    context = ConvergenceContext(1e-6, 1.0, 1e-4, 1.0, 1.0, 1.0, 2)
    control = RunControl(collect(system.positions), system.length_box_side,
                         PackParameters())
    status, steps_number = SoftPack.minimize_energy!(
        system, FIRE(), 0.05, RelativeForce(1e-10), context, control, false, 10^6)
    @test status === :converged
    @test SoftPack.find_force_max(system.forces) < 1e-9
end

@testset "time step (§12)" begin
    @test SoftPack.compute_timestep_start(CollisionTime(), ones(4), 1.0, 1.0) ≈
          pi * sqrt(0.5) / 50
    @test SoftPack.compute_timestep_start(0.01, fill(4.0, 2), 1.0, 4.0) ≈ 0.02
    # the expected Hertzian overlap uses f = P pi d/(z phi) in 2D and P pi d^2/(z phi)
    # in 3D; a non-unit diameter exposes the difference
    @test SoftPack.estimate_overlap(Hertzian(), 1.0, 1e-4, 0.1, 2, 0.84) ≈
          (3 * (1e-4 * pi * 0.1 / (4 * 0.84)))^(2 / 3)
    @test SoftPack.estimate_overlap(Hertzian(), 1.0, 1e-4, 0.1, 3, 0.64) ≈
          (3 * (1e-4 * pi * 0.01 / (6 * 0.64)))^(2 / 3)
    # friction shortens it: Mindlin at nu = 0 makes the tangential vibration faster
    timestep_with_friction = SoftPack.compute_timestep_start(
        CollisionTime(), ones(2), 1.0, 1.0; friction_model = Mindlin(ratio_poisson = 0.0),
        dimension = 2, law_contact = Hertzian(), pressure_target = 1e-4)
    timestep_without_friction =
        SoftPack.compute_timestep_start(CollisionTime(), ones(2), 1.0, 1.0; dimension = 2,
                                        law_contact = Hertzian(), pressure_target = 1e-4)
    @test timestep_with_friction < timestep_without_friction
    # the sliding mass includes R^2/I: M_t = M_n/(1 + compute_ratio_inertia) = m/6 in 2D
    # and m/7 in 3D, so the matched Cundall-Strack ratio gives equal collision times
    for dimension in (2, 3)
        timestep_ratio_matched = SoftPack.compute_timestep_start(
            CollisionTime(), ones(2), 1.0, 1.0; friction_model = CundallStrack(),
            dimension = dimension)
        timestep_frictionless = SoftPack.compute_timestep_start(
            CollisionTime(), ones(2), 1.0, 1.0; dimension = dimension)
        @test timestep_ratio_matched ≈ timestep_frictionless
        # a stiff tangential spring must set the step; M_t = m/6 with ratio 10 in 2D
        timestep_spring_stiff = SoftPack.compute_timestep_start(
            CollisionTime(), ones(2), 1.0, 1.0;
            friction_model = CundallStrack(ratio_stiffness = 10.0), dimension = 2)
        @test timestep_spring_stiff ≈ (1 / 50) * pi * sqrt((1 / 6) / 10)
    end
end

@testset "damped dynamics: one damped oscillator (§8)" begin
    system = SoftPack.ParticleSystem([SVector(0.0, 0.0), SVector(0.9, 0.0)], [1.0, 1.0],
                                     [1.0, 1.0], 10.0, Hookean(), nothing, Periodic())
    context = ConvergenceContext(1e-6, 1.0, 1e-4, 1.0, 1.0, 1.0, 2)
    control = RunControl(collect(system.positions), 10.0, PackParameters())
    status, steps_number = SoftPack.relax_damped!(
        system, DampedDynamics(), 0.02, RelativeForce(1e-8), context, control, false, 5000)
    @test status === :converged
    @test steps_number < 400
    for integrator in (:lagged_velocity_verlet, :semi_implicit_euler)
        system_integrator = SoftPack.ParticleSystem([SVector(0.0, 0.0), SVector(0.9, 0.0)],
                                                    [1.0, 1.0], [1.0, 1.0], 10.0, Hookean(),
                                                    nothing, Periodic())
        control_integrator = RunControl(collect(system_integrator.positions), 10.0,
                                        PackParameters())
        status_integrator, steps_number_integrator = SoftPack.relax_damped!(
            system_integrator, DampedDynamics(integrator = integrator), 0.02,
            RelativeForce(1e-8), context, control_integrator, false, 20000)
        @test status_integrator === :converged
        @test steps_number_integrator < 5000
    end
    # Stokes drag decays a free particle at exp(-rate t)
    system_drag = SoftPack.ParticleSystem([SVector(0.0, 0.0), SVector(9.0, 0.0)],
                                          [1.0, 1.0], [1.0, 1.0], 10.0, Hookean(), nothing,
                                          Periodic())
    system_drag.velocities[1] = SVector(1.0, 0.0)
    control_drag = RunControl(collect(system_drag.positions), 10.0, PackParameters())
    SoftPack.relax_damped!(system_drag,
                           DampedDynamics(damping_model = nothing,
                                          drag_model = StokesDrag(rate_drag_velocity =
                                                                      1.0)),
                           0.01, _ -> false, context, control_drag, true, 500)
    @test norm(system_drag.velocities[1]) ≈ exp(-5) atol = 1e-3
end

@testset "convergence tests (§5)" begin
    parameters = PackParameters()
    system = SoftPack.ParticleSystem([SVector(0.0, 0.0), SVector(3.0, 0.0)], [1.0, 1.0],
                                     [1.0, 1.0], 10.0, Hookean(), nothing, Periodic())
    SoftPack.evaluate_forces!(system)
    context = ConvergenceContext(1e-6, 1.0, 1e-4, 1.0, 1.0, 1.0, 2)
    state = build_run_state(system, 0.0, 0, parameters)
    @test is_converged(RelativeForce(1e-8), state, context)
    system.velocities[1] = SVector(0.1, 0.0)
    state = build_run_state(system, 0.0, 0, parameters)
    @test !is_converged(KineticEnergy(1e-8), state, context)
    @test is_converged(LeidenAcceleration(1e10), state, context)
    @test is_converged(state -> true, state, context)
    @test !is_converged(state -> false, state, context)
end

@testset "rattler rules (§9)" begin
    contacts_table = SoftPack.ContactTable{2}()
    for (index_first, index_second) in ((1, 2), (1, 3), (1, 4), (2, 3), (2, 4), (3, 4),
                                        (1, 5), (2, 5), (5, 6), (6, 7))
        push!(contacts_table.particles_first, index_first)
        push!(contacts_table.particles_second, index_second)
        push!(contacts_table.index_wall, 0)
        push!(contacts_table.normals, SVector(1.0, 0.0))
        push!(contacts_table.vectors_branch, SVector(0.5, 0.0))
        push!(contacts_table.overlaps, 0.01); push!(contacts_table.stiffnesses_normal, 1.0)
        push!(contacts_table.stiffnesses_tangential, 0.0)
        push!(contacts_table.forces_normal, 1.0)
        push!(contacts_table.forces_tangential, SVector(0.0, 0.0))
        push!(contacts_table.levers_first, 0.5); push!(contacts_table.levers_second, 0.5)
        push!(contacts_table.is_sliding, false)
    end
    settings = PackParameters()
    is_rattler = find_rattlers(ContactCount(), contacts_table, 7, settings)
    @test findall(is_rattler) == [5, 6, 7]
    @test SoftPack.compute_contacts_number_per_particle(contacts_table, is_rattler) == 3.0
    @test find_rattlers(nothing, contacts_table, 7, settings) == falses(7)
    @test findall(find_rattlers(TwoContact(), contacts_table, 7, settings)) == [5, 6, 7]
    # ForceFloor needs D + 1 contacts without friction, like ContactCount (design §9),
    # so particle 5 (kept at two contacts before) is now a rattler too
    @test findall(find_rattlers(ForceFloor(floor_force = 0.5), contacts_table, 7,
                                settings)) == [5, 6, 7]
    @test all(find_rattlers(ForceFloor(floor_force = 2.0), contacts_table, 7, settings))
    # the cone test: particle 1 has exactly two contacts; its neighbors 2 and 3 keep
    # three each, so only the geometry of particle 1 decides
    function build_contacts_table_cone(normal_first, normal_second)
        contacts_table_cone = SoftPack.ContactTable{2}()
        for (index_first, index_second, normal) in (
            (1, 2, normal_first), (1, 3, normal_second), (2, 3, SVector(0.0, 1.0)),
            (2, 4, SVector(0.0, -1.0)), (3, 4, SVector(0.0, 1.0)))
            push!(contacts_table_cone.particles_first, index_first)
            push!(contacts_table_cone.particles_second, index_second)
            push!(contacts_table_cone.index_wall, 0)
            push!(contacts_table_cone.normals, normal)
            push!(contacts_table_cone.vectors_branch, SVector(0.5, 0.0))
            push!(contacts_table_cone.overlaps, 0.01)
            push!(contacts_table_cone.stiffnesses_normal, 1.0)
            push!(contacts_table_cone.stiffnesses_tangential, 0.0)
            push!(contacts_table_cone.forces_normal, 1.0)
            push!(contacts_table_cone.forces_tangential, SVector(0.0, 0.0))
            push!(contacts_table_cone.levers_first, 0.5)
            push!(contacts_table_cone.levers_second, 0.5)
            push!(contacts_table_cone.is_sliding, false)
        end
        return contacts_table_cone
    end
    parameters_frictional = PackParameters(friction_model =
                                               CundallStrack(coefficient_friction = 0.5))
    contacts_table_opposite = build_contacts_table_cone(SVector(1.0, 0.0),
                                                        SVector(-1.0, 0.0))
    @test !find_rattlers(ContactCount(), contacts_table_opposite, 4, parameters_frictional)[
        1]
    angle_small = 0.3
    contacts_table_parallel = build_contacts_table_cone(
        SVector(1.0, 0.0), SVector(cos(angle_small), sin(angle_small)))
    @test find_rattlers(ContactCount(), contacts_table_parallel, 4, parameters_frictional)[
        1]
end

@testset "contact number counts a wall contact once (§9)" begin
    # One pair contact between particles 1 and 2 and one wall contact on particle 1.
    # Each pair contact adds 2 to the sum of the coordinations, each wall contact adds 1:
    # (2 * 1 + 1) / 2 = 1.5. Counting the wall as a pair would give 2.0.
    contacts_table = SoftPack.ContactTable{2}()
    push!(contacts_table.particles_first, 1)
    push!(contacts_table.particles_second, 2)
    push!(contacts_table.index_wall, 0)
    push!(contacts_table.particles_first, 1)
    push!(contacts_table.particles_second, 0)
    push!(contacts_table.index_wall, 1)
    for _ in 1:2
        push!(contacts_table.normals, SVector(1.0, 0.0))
        push!(contacts_table.vectors_branch, SVector(0.5, 0.0))
        push!(contacts_table.overlaps, 0.01); push!(contacts_table.stiffnesses_normal, 1.0)
        push!(contacts_table.stiffnesses_tangential, 0.0)
        push!(contacts_table.forces_normal, 1.0)
        push!(contacts_table.forces_tangential, SVector(0.0, 0.0))
        push!(contacts_table.levers_first, 0.5); push!(contacts_table.levers_second, 0.5)
        push!(contacts_table.is_sliding, false)
    end
    @test SoftPack.compute_contacts_number_per_particle(contacts_table, falses(2)) == 1.5
    # A contact with a rattler is not counted: particle 2 is a rattler, so the pair drops
    # out and only the wall on particle 1 remains: 1 / 1 = 1.0.
    @test SoftPack.compute_contacts_number_per_particle(contacts_table,
                                                        BitVector([false, true])) == 1.0
end

@testset "Unresolved(floor_force = :tolerance_force) uses the criteria's tolerance (§5, §9)" begin
    # Particles 1, 2 and 4 form a triangle at force 1; particle 3 hangs on two contacts at
    # 1e-12, below the 1e-8 force test that RelativeForce, KineticEnergy and RestartTest
    # all apply, so each of them makes particle 3 the one rattler.
    contacts_table = SoftPack.ContactTable{2}()
    for (index_first, index_second, force_normal) in ((1, 2, 1.0), (1, 4, 1.0), (2, 4, 1.0),
                                                      (1, 3, 1e-12), (2, 3, 1e-12))
        push!(contacts_table.particles_first, index_first)
        push!(contacts_table.particles_second, index_second)
        push!(contacts_table.index_wall, 0)
        push!(contacts_table.normals, SVector(1.0, 0.0))
        push!(contacts_table.vectors_branch, SVector(0.5, 0.0))
        push!(contacts_table.overlaps, 0.01); push!(contacts_table.stiffnesses_normal, 1.0)
        push!(contacts_table.stiffnesses_tangential, 0.0)
        push!(contacts_table.forces_normal, force_normal)
        push!(contacts_table.forces_tangential, SVector(0.0, 0.0))
        push!(contacts_table.levers_first, 0.5); push!(contacts_table.levers_second, 0.5)
        push!(contacts_table.is_sliding, false)
    end
    # KineticEnergy's own tolerance is a kinetic energy, and RestartTest has none: the
    # floor is RelativeForce's default, the force test both of them apply
    for convergence_criteria in (RelativeForce(), KineticEnergy(tolerance_energy = 2.5e-20),
                                 RestartTest())
        settings = PackParameters(convergence_criteria = convergence_criteria,
                                  rattlers_criteria = Unresolved())
        @test SoftPack.validate_pack_parameters(settings) === settings
        @test SoftPack.compute_floor_force_rattlers(Unresolved(), 1.0, settings) ==
              SoftPack.TOLERANCE_FORCE_AT_REST
        @test findall(find_rattlers(Unresolved(), contacts_table, 4, settings)) == [3]
    end
    @test SoftPack.compute_floor_force_rattlers(
              Unresolved(), 2.0,
              PackParameters(convergence_criteria = RelativeForce(tolerance_force =
                                                                      1e-6))) == 2e-6
    # LeidenAcceleration's tolerance is an acceleration and a user function has none: both
    # replace the force test, so the rule needs an explicit floor with them
    for convergence_criteria in (LeidenAcceleration(), state -> true)
        @test_throws ArgumentError SoftPack.validate_pack_parameters(
            PackParameters(convergence_criteria = convergence_criteria,
                           rattlers_criteria = Unresolved()))
        @test_throws ArgumentError find_rattlers(Unresolved(), contacts_table, 4,
                                                 PackParameters(convergence_criteria =
                                                                    convergence_criteria))
        parameters_floor_explicit =
            PackParameters(convergence_criteria = convergence_criteria,
                           rattlers_criteria = Unresolved(floor_force = 1e-6))
        @test SoftPack.validate_pack_parameters(parameters_floor_explicit) ===
              parameters_floor_explicit
    end
end

@testset "pack() with every default (regression)" begin
    packing = pack()
    @test packing.converged && packing.stop_reason === :converged
    @test abs(packing.pressure - 1e-4) <= 1e-4 * 1e-4
    @test packing.force_residual < 1e-8
    @test 0.83 < packing.fraction_packing < 0.85
    @test size(packing.positions) == (2, 256)
    @test all(0 .<= packing.positions .< packing.length_box_side)
    particles_remaining = findall(!, packing.is_rattler)
    contacts_number_by_particle = zeros(Int, 256)
    contacts_number_kept = 0
    for index_contact in eachindex(packing.contacts_table.particles_first)
        index_first, index_second = packing.contacts_table.particles_first[index_contact],
                                    packing.contacts_table.particles_second[index_contact]
        if !packing.is_rattler[index_first] && !packing.is_rattler[index_second]
            contacts_number_by_particle[index_first] += 1
            contacts_number_by_particle[index_second] += 1
            contacts_number_kept += 1
        end
    end
    @test all(contacts_number_by_particle[particles_remaining] .>= 3)
    # at least isostatic
    @test contacts_number_kept >= 2 * (length(particles_remaining) - 1) + 1
    @test packing.contacts_number_per_particle ≈
          2 * contacts_number_kept / length(particles_remaining)
    @test 4.0 <= packing.contacts_number_per_particle < 4.2
    # The same bits on every Julia version (design §10): checked by hand on 1.10, 1.12 and
    # 1.13. Update these two numbers only when a change to the trajectory is intended.
    positions_hash = foldl((hash_value, coordinate) -> xor(hash_value * 0x100000001b3,
                                                           reinterpret(UInt64, coordinate)),
                           vec(packing.positions); init = 0xcbf29ce484222325)
    # displacement_max = 0.1 d changed the default trajectory; these numbers
    # were re-baselined with it (was 86860 and 0x1cf7db36917d17d6)
    @test packing.steps_number == 87757
    @test positions_hash == 0xe29d35fa9fdf0463
    packing_repeat = pack()
    @test packing_repeat.positions == packing.positions &&
          packing_repeat.steps_number == packing.steps_number
    packing_seed_two = pack(seed = 2)
    @test packing_seed_two.converged && packing_seed_two.positions != packing.positions
    @test packing.julia_version == string(VERSION)
    @test packing.diameter_reference == 1.0 && packing.diameter_mean ≈ 1.2
    @test find_rattlers(packing, ContactCount()) == packing.is_rattler
    @test count(find_rattlers(packing, nothing)) == 0
    @test count(find_rattlers(packing, packing -> packing.diameters .> 1.2)) == 128
end

@testset "pack() with friction and the other settings" begin
    for (name, keywords) in [
        ("friction FIRE", (friction_model = CundallStrack(coefficient_friction = 0.3),)),
        ("hertzian", (law_contact = Hertzian(),)),
        ("walls", (boundary = Walls(),)),
        ("walls frictionless", (boundary = Walls(has_friction = false),)),
        ("density masses", (mass_rule = Density(1.0),)),
        ("monodisperse", (particles_size_distribution = Monodisperse(diameter = 1.0),)),
        ("leiden", (convergence_criteria = LeidenAcceleration(),)),
        ("restart test", (convergence_criteria = RestartTest(),)),
    ]
        packing = pack(; keywords..., particles_number = 128, steps_number_max = 3_000_000)
        @test packing.converged
        @test packing.fraction_packing > 0.5
    end
    diameters = [isodd(index_particle) ? 1.0 : 1.4 for index_particle in 1:64]
    packing = pack(particles_diameters = diameters, particles_number = 999)
    @test packing.diameters == diameters
    packing_3d = pack(dimension = 3, particles_number = 128, law_contact = Hertzian(),
                      friction_model = Mindlin(ratio_poisson = 0.0))
    @test packing_3d.fraction_packing > 0.5
    # DampedDynamics runs (it is much slower to converge than FIRE, design §8)
    packing_damped = pack(friction_model = CundallStrack(coefficient_friction = 0.3),
                          algorithm = DampedDynamics(drag_model = StokesDrag(
                                                         rate_drag_velocity = 1.0,
                                                         active_during = :compression)),
                          convergence_criteria = RelativeForce(tolerance_force = 1e-4),
                          particles_number = 32, steps_number_max = 20_000)
    @test packing_damped isa Packing
end

"""
    find_fields_different_nested(value, value_expected, field_path) -> Vector{String}

Return the paths of the fields where the two values are not `isequal`. A struct is compared
field by field, nested ones too, because `isequal` on a mutable struct only asks whether
both are the same object. An array is compared as a whole.
"""
function find_fields_different_nested(value, value_expected, field_path::String)
    isequal(value, value_expected) && return String[]
    is_compared_by_field = typeof(value) == typeof(value_expected) &&
                           !(value isa AbstractArray) && fieldcount(typeof(value)) > 0
    is_compared_by_field || return [field_path]
    return reduce(vcat, [find_fields_different_nested(getfield(value, field_name),
                                                      getfield(value_expected, field_name),
                                                      "$field_path.$field_name")
                         for field_name in fieldnames(typeof(value))])
end

"""
    find_fields_different(packing::Packing, packing_expected::Packing) -> Vector{String}

Return the paths of the fields where the two packings are not `isequal`, such as `"forces"`
or `"system.velocities"`. Compares `Packing` with everything inside `system`, and the
compression state in `control`, because a restart continues from both. Leaves out what
belongs to the call: `runtime_seconds`, `settings`, `trace`, the rest of `control`, and the
count of force evaluations in `system`, which starts over on a restart.
"""
function find_fields_different(packing::Packing, packing_expected::Packing)
    fields_left_out = (:runtime_seconds, :settings, :control, :trace)
    fields_different = String[]
    for field_name in fieldnames(Packing)
        field_name in fields_left_out && continue
        append!(fields_different,
                find_fields_different_nested(getfield(packing, field_name),
                                             getfield(packing_expected, field_name),
                                             string(field_name)))
    end
    append!(fields_different,
            find_fields_different_nested(packing.control.compression_state,
                                         packing_expected.control.compression_state,
                                         "control.compression_state"))
    return filter(!=("system.force_evaluations_number"), fields_different)
end

@testset "write_packing and restart (§6, §11)" begin
    mktempdir() do directory
        path = joinpath(directory, "packing.h5")
        packing = pack(particles_number = 64, steps_number_max = 2_000_000)
        write_packing(path, packing)
        @test isfile(path)
        h5open(path, "r") do file
            @test read(attributes(file)["format"]) == SoftPack.RESTART_FORMAT
            @test read(attributes(file)["design_revision"]) == read_design_revision()
            @test read_design_revision() == "unknown" || occursin(r"^[0-9a-f]{40}$",
                                                                  read_design_revision())
            @test length(read(file["particles/diameter"])) == 64 - sum(packing.is_rattler)
            @test length(read(file["state/particles/diameters"])) == 64
            @test 0 < length(read(file["contacts/particle_first"])) <=
                  length(packing.contacts_table)
        end
        @test_throws ArgumentError write_packing(path, packing)
        write_packing(path, packing; overwrite = true, rattlers_file = true,
                      compression = :gzip)
        path_rattlers_file = joinpath(directory, "packing_rattlers.h5")
        @test isfile(path_rattlers_file)
        h5open(path_rattlers_file, "r") do file
            @test length(read(file["particles/diameter"])) == 64
            @test length(read(file["particles/is_rattler"])) == 64
        end
        packing_unfinished = pack(particles_number = 64, steps_number_max = 5000)
        @test !packing_unfinished.converged
        write_packing(path, packing_unfinished; overwrite = true)
        packing_restarted = pack(restart_packing = path, steps_number_max = 2_000_000)
        @test packing_restarted.converged
        @test packing_restarted.fraction_packing ≈ packing.fraction_packing
        @test packing_restarted.positions ≈ packing.positions rtol = 1e-9
        path_csv = joinpath(directory, "packing.csv")
        write_packing(path_csv, packing; format = :csv)
        @test isfile(joinpath(directory, "packing_particles.csv"))
        @test isfile(joinpath(directory, "packing_contacts.csv"))
        # a periodic restart file written during the run, and a continuation from it
        for boundary in (Periodic(), Walls())
            path = joinpath(directory, "midrun-$(nameof(typeof(boundary))).h5")
            packing_first_run = pack(particles_number = 32, boundary = boundary,
                                     steps_number_max = 20_000,
                                     restart_file = RestartFile(path; every = 2000))
            @test isfile(path)
            packing_continued = pack(restart_packing = path)
            @test packing_continued.converged ||
                  packing_continued.stop_reason === :steps_number_max
            @test packing_continued.positions isa Matrix{Float64}
        end
        # `steps_number_max` counts from the step the call starts at, so an omitted one is a
        # fresh budget on the resumed call, not a cap on the whole run: a run that spent its
        # budget gets the same budget again and no more (design §6).
        path_budget = joinpath(directory, "budget.h5")
        packing_capped = pack(particles_number = 32, steps_number_max = 300,
                              restart_file = RestartFile(path_budget; every = 300))
        @test packing_capped.steps_number == 300
        @test !packing_capped.converged
        packing_resumed = pack(restart_packing = path_budget)
        @test 0 < packing_resumed.steps_number - packing_capped.steps_number <= 300
        # a restart continues the same run, bit for bit (design §6): every field the
        # packing carries has to come back identical, not merely close. The frictional
        # case is the demanding one, because the tangential springs and the sliding
        # flags live in the neighbor list and have to survive the round trip too.
        function compare_restart_bitwise(case_name; keywords...)
            packing_uninterrupted = pack(particles_number = 64; keywords...)
            path_checkpoint = joinpath(directory, "bitwise_" * case_name * ".h5")
            pack(particles_number = 64; steps_number_max = 10_000, keywords...,
                 restart_file = RestartFile(path_checkpoint; every = 10_000))
            # the budget is explicit here because the test is about the state, not the cap:
            # a 10 000-step checkpoint needs more than that to reach the converged packing
            packing_resumed = pack(restart_packing = path_checkpoint,
                                   steps_number_max = 2_000_000)
            @test isempty(find_fields_different(packing_resumed, packing_uninterrupted))
            return packing_uninterrupted, packing_resumed
        end
        compare_restart_bitwise("frictionless")
        compare_restart_bitwise("friction";
                                friction_model = CundallStrack(coefficient_friction = 0.3))
        # saving does not change the trajectory (design §6): a run that writes restart
        # files lands on the same packing as one that does not
        packing_plain = pack(particles_number = 64)
        packing_saved = mktempdir() do directory
            pack(particles_number = 64,
                 restart_file = RestartFile(joinpath(directory, "saved.h5"); every = 3000))
        end
        @test packing_saved.positions == packing_plain.positions
        @test packing_saved.pressure == packing_plain.pressure
        # the rattlers file and gzip compression
        path_marked = joinpath(directory, "marked.h5")
        write_packing(path_marked, packing; rattlers_file = true, compression = (:gzip, 4))
        @test isfile(SoftPack.build_path_rattlers_file(path_marked))
        # wall-clock intervals are Dates.Periods (§6, §11)
        schedule_clock = SoftPack.RecordingSchedule(Millisecond(100), time(), 0)
        @test schedule_clock.index_step_next == typemax(Int) &&
              isfinite(schedule_clock.time_next)
        packing_clocked = pack(particles_number = 32, steps_number_max = 200_000,
                               snapshots = Snapshots(every = Millisecond(20)),
                               restart_file = RestartFile(joinpath(directory, "clock.h5");
                                                          every = Millisecond(20)))
        @test !isempty(packing_clocked.control.snapshot_frames)
        @test isfile(joinpath(directory, "clock.h5"))
        path_snapshots = joinpath(directory, "snapshots.h5")
        packing_snapshots = pack(particles_number = 32, snapshots = Snapshots(every = 2000),
                                 steps_number_max = 200_000)
        write_packing(path_snapshots, packing_snapshots)
        h5open(path_snapshots, "r") do file
            @test haskey(file, "snapshots/positions")
            @test size(read(file["snapshots/positions"]), 2) == 32
        end
        if Sys.which("ffmpeg") !== nothing
            path_movie = joinpath(directory, "movie.mp4")
            pack(particles_number = 32,
                 movie = Movie(path_movie; every = 2000, size_pixels = 200),
                 steps_number_max = 200_000)
            @test isfile(path_movie) && filesize(path_movie) > 1000
            # the flat shading is a per-movie option, and it reaches the encoder
            path_movie_flat = joinpath(directory, "flat.mp4")
            pack(particles_number = 32, movie = Movie(path_movie_flat; every = 2000,
                                                      size_pixels = 200, shading = :flat),
                 steps_number_max = 200_000)
            @test isfile(path_movie_flat) && filesize(path_movie_flat) > 1000
            @test filesize(path_movie_flat) != filesize(path_movie)
        end
    end
end

@testset "rotation markers" begin
    packing = pack(particles_number = 32)
    mktempdir() do directory
        path_plain = joinpath(directory, "plain.ppm")
        SoftPack.render_packing(path_plain, packing; size_pixels = 120)
        path_auto = joinpath(directory, "auto.ppm")
        SoftPack.render_packing(path_auto, packing; size_pixels = 120)
        # frictionless: the default draws no markers
        @test read(path_plain) == read(path_auto)
        path_marked = joinpath(directory, "marked.ppm")
        SoftPack.render_packing(path_marked, packing; size_pixels = 120, markers = true)
        @test read(path_marked) != read(path_plain)
        packing_frictional = pack(particles_number = 32,
                                  friction_model = CundallStrack(coefficient_friction =
                                                                     0.3))
        path_markers_on = joinpath(directory, "friction.ppm")
        SoftPack.render_packing(path_markers_on, packing_frictional; size_pixels = 120)
        path_markers_off = joinpath(directory, "friction_off.ppm")
        SoftPack.render_packing(path_markers_off, packing_frictional; size_pixels = 120,
                                markers = false)
        # friction: the default draws them
        @test read(path_markers_on) != read(path_markers_off)
    end
    # the movie setting carries the shading, and a restart file keeps it
    @test Movie("m.mp4"; every = 10).shading == :ball
    @test Movie("m.mp4"; every = 10, shading = :flat).shading == :flat
    for shading in (:ball, :flat)
        movie = Movie("m.mp4"; every = 10, shading = shading)
        @test SoftPack.parse_movie(SoftPack.convert_setting_to_dictionary(movie)) == movie
    end
    packing.system.rotations[1] = SVector(0.0)
    @test SoftPack.compute_direction_marker(packing.system, 1) == (1.0, 0.0, 1.0)
    packing.system.rotations[1] = SVector(pi / 2)
    direction = SoftPack.compute_direction_marker(packing.system, 1)
    @test abs(direction[1]) < 1e-12 && direction[2] ≈ 1.0 && direction[3] == 1.0
    packing_3d = pack(dimension = 3, particles_number = 64)
    packing_3d.system.rotations[1] = SVector(0.0, 0.0, pi / 2)   # turn about the view axis
    direction = SoftPack.compute_direction_marker(packing_3d.system, 1)
    @test abs(direction[1]) < 1e-12 && direction[2] ≈ 1.0 && direction[3] ≈ 1.0
    # x diameter points at the camera
    packing_3d.system.rotations[1] = SVector(0.0, pi / 2, 0.0)
    @test SoftPack.compute_direction_marker(packing_3d.system, 1)[3] < 0.1
    # a margin widens the frame (for a rotated view) and turns the wrap off
    mktempdir() do directory
        path_tight = joinpath(directory, "tight.ppm")
        path_wide = joinpath(directory, "wide.ppm")
        SoftPack.render_packing(path_tight, packing; size_pixels = 80)
        SoftPack.render_packing(path_wide, packing; size_pixels = 80, margin = 0.5)
        @test read(path_tight) != read(path_wide)
        packing_walls = pack(particles_number = 32, boundary = Walls())
        SoftPack.render_packing(joinpath(directory, "walled.ppm"), packing_walls;
                                size_pixels = 80,
                                margin = 0.3)   # the border follows the box, not the frame
        @test isfile(joinpath(directory, "walled.ppm"))
        # the shading and the background are part of the image, and both are keyword-set
        path_flat = joinpath(directory, "flat.ppm")
        SoftPack.render_packing(path_flat, packing; size_pixels = 80, shading = :flat)
        @test read(path_flat) != read(path_tight)
        path_dark = joinpath(directory, "dark.ppm")
        SoftPack.render_packing(path_dark, packing; size_pixels = 80,
                                background = (0, 0, 0))
        @test read(path_dark) != read(path_tight)
        @test_throws ArgumentError SoftPack.render_packing(
            joinpath(directory, "bad.ppm"), packing; size_pixels = 80, shading = :glossy)
        # the rim is anti-aliased: the flat frame holds intermediate colors the fill
        # and the background alone cannot produce
        header_length = length("P6\n80 80\n255\n")
        pixel_bytes = read(path_flat)[(header_length + 1):end]
        colors = Set(Tuple(pixel_bytes[3index_pixel - 2:3index_pixel])
                     for index_pixel in 1:div(length(pixel_bytes), 3))
        @test length(colors) > 8             # far more than the two fills plus white
    end
end

@testset "particle colors by diameter" begin
    find_species_colors(diameters) = SoftPack.choose_particle_colors(diameters, :species)
    compute_luminance(color) = 0.299 * color[1] + 0.587 * color[2] + 0.114 * color[3]

    # :species keeps exactly the old rule, the split at 0.9 of the largest diameter,
    # including a diameter that sits on the split
    diameters_near_split = [1.0, 0.9, 0.89, 0.5, 1.4, 1.26, 1.2599]
    @test find_species_colors(diameters_near_split) ==
          [diameter >= 0.9 * maximum(diameters_near_split) ? SoftPack.PARTICLE_LARGE_COLOR :
           SoftPack.PARTICLE_SMALL_COLOR for diameter in diameters_near_split]
    @test SoftPack.count_distinct_diameters(diameters_near_split) == 7
    @test SoftPack.count_distinct_diameters([1.0, 1.4, 1.0]) == 2
    @test SoftPack.count_distinct_diameters([1.0, 1.0]) == 1

    # :auto is the two colors while there are at most two distinct diameters
    diameters_two = [1.0, 1.4, 1.0, 1.4]
    @test SoftPack.choose_particle_colors(diameters_two, :auto) ==
          find_species_colors(diameters_two)
    # three diameters: the scale
    diameters_three = [0.8, 1.0, 1.2, 1.0]
    @test SoftPack.choose_particle_colors(diameters_three, :auto) ==
          SoftPack.choose_particle_colors(diameters_three, :diameter)
    @test length(unique(SoftPack.choose_particle_colors(diameters_three, :diameter))) == 3

    # one diameter: one color, the middle of the scale, and no division by zero
    diameters_one = fill(1.0, 4)
    @test length(unique(SoftPack.choose_particle_colors(diameters_one, :auto))) == 1
    @test length(unique(SoftPack.choose_particle_colors(diameters_one, :diameter))) == 1
    @test SoftPack.choose_particle_colors(diameters_one, :diameter)[1] ==
          SoftPack.compute_viridis_color(0.5)
    @test length(SoftPack.choose_particle_colors([1.0], :diameter)) == 1      # one particle
    @test isempty(SoftPack.choose_particle_colors(Float64[], :auto))

    # the scale is ordered by diameter: a larger particle is never darker
    diameters_spread = [1.0 - 0.2 + 0.4 * index_diameter / 63 for index_diameter in 0:63]
    colors_spread = SoftPack.choose_particle_colors(diameters_spread, :diameter)
    @test length(unique(colors_spread)) == length(unique(diameters_spread))
    # brighter means larger: the scale is ordered, and 8-bit rounding moves a step by
    # less than one unit of luminance
    @test all(diff([compute_luminance(color) for color in colors_spread]) .>= -1)
    @test compute_luminance(colors_spread[end]) - compute_luminance(colors_spread[1]) > 100
    # a tiny spread still resolves, and the widest legal spread stays in range
    diameters_close = [1.0, 1.0 + 1e-6, 1.0 + 2e-6]
    @test length(unique(SoftPack.choose_particle_colors(diameters_close, :diameter))) >= 2
    diameters_wide = [0.01, 1.0, 1.99]
    @test all(color -> all(channel -> 0 <= channel <= 255, color),
              SoftPack.choose_particle_colors(diameters_wide, :diameter))
    @test SoftPack.compute_viridis_color(-1.0) == SoftPack.compute_viridis_color(0.0)
    @test SoftPack.compute_viridis_color(2.0) == SoftPack.compute_viridis_color(1.0)

    # a real polydisperse packing: one color per diameter, ordered by size, and the
    # rendered frame holds far more than two fills
    packing_polydisperse = pack(particles_number = 64, steps_number_max = 200_000,
                                particles_size_distribution =
                                    UniformPolydisperse(spread_diameter = 0.2))
    diameters = packing_polydisperse.system.diameters
    colors = SoftPack.choose_particle_colors(diameters, :auto)
    @test length(unique(diameters)) > 8
    # the scale is 8 bits per channel, so diameters closer than one step of the scale can
    # share a color; the ordering below is what has to hold exactly
    @test length(unique(colors)) > 0.9 * length(unique(diameters))
    order_by_diameter = sortperm(diameters)
    luminances = [compute_luminance(colors[index_particle])
                  for index_particle in order_by_diameter]
    fractions_diameter = (diameters[order_by_diameter] .- minimum(diameters)) ./
                         (maximum(diameters) - minimum(diameters))
    # ordered by size
    @test colors[order_by_diameter] ==
          [SoftPack.compute_viridis_color(fraction) for fraction in fractions_diameter]
    @test all(diff(luminances) .>= -1)
    @test luminances[end] - luminances[1] > 100
    mktempdir() do directory
        path_flat = joinpath(directory, "poly.ppm")
        SoftPack.render_packing(path_flat, packing_polydisperse; size_pixels = 160,
                                shading = :flat)
        header_length = length("P6\n160 160\n255\n")
        pixel_bytes = read(path_flat)[(header_length + 1):end]
        colors_filled = Set(Tuple(pixel_bytes[3index_pixel - 2:3index_pixel])
                            for index_pixel in 1:div(length(pixel_bytes), 3))
        @test length(colors_filled) > 30

        # a still and a movie frame of the same state are colored the same way
        path_frame = joinpath(directory, "frame.ppm")
        SoftPack.render_frame!(path_frame, packing_polydisperse.system, 160;
                               shading = :flat)
        @test read(path_frame) == read(path_flat)
        path_species = joinpath(directory, "poly_species.ppm")
        SoftPack.render_packing(path_species, packing_polydisperse; size_pixels = 160,
                                shading = :flat, particles_color = :species)
        @test read(path_species) != read(path_flat)
        # a bidisperse packing is unchanged by the new option
        packing_bidisperse = pack(particles_number = 32)
        path_plain = joinpath(directory, "bi.ppm")
        path_auto = joinpath(directory, "bi_auto.ppm")
        SoftPack.render_packing(path_plain, packing_bidisperse; size_pixels = 120,
                                particles_color = :species)
        SoftPack.render_packing(path_auto, packing_bidisperse; size_pixels = 120)
        @test read(path_plain) == read(path_auto)
        # 3D with the depth fade, walls and a dark background all still render
        packing_3d = pack(dimension = 3, particles_number = 64, steps_number_max = 200_000,
                          particles_size_distribution =
                              UniformPolydisperse(spread_diameter = 0.2))
        @test isfile(joinpath(directory, "3d.ppm")) == false
        SoftPack.render_packing(joinpath(directory, "3d.ppm"), packing_3d; size_pixels = 80)
        @test isfile(joinpath(directory, "3d.ppm"))
        packing_walls =
            pack(particles_number = 32, boundary = Walls(), steps_number_max = 200_000,
                 particles_size_distribution = UniformPolydisperse(spread_diameter = 0.05))
        SoftPack.render_packing(joinpath(directory, "walled.ppm"), packing_walls;
                                size_pixels = 80, background = (0, 0, 0))
        @test isfile(joinpath(directory, "walled.ppm"))
        # a bad value is rejected at the frame and at the movie setting
        @test_throws ArgumentError SoftPack.render_packing(
            joinpath(directory, "bad.ppm"), packing_polydisperse; size_pixels = 80,
            particles_color = :rainbow)
        @test_throws ArgumentError pack(
            particles_number = 8, steps_number_max = 1000,
            movie = Movie("m.mp4"; every = 10, particles_color = :rainbow))
    end

    # the Movie field carries the choice, and a restart file keeps it
    @test Movie("m.mp4"; every = 10).particles_color == :auto
    @test Movie("m.mp4"; every = 10, particles_color = :diameter).particles_color ==
          :diameter
    @test Movie("m.mp4", 10, 640, 25, :flat).particles_color == :auto
    dictionary_round_trip = SoftPack.convert_setting_to_dictionary(
        PackParameters(movie = Movie("m.mp4"; every = 10, particles_color = :diameter)))
    @test SoftPack.parse_movie(dictionary_round_trip["movie"]).particles_color == :diameter

    # the option reaches the encoder, so the frames of a movie are colored by size
    if Sys.which("ffmpeg") !== nothing
        mktempdir() do directory
            path = joinpath(directory, "poly.mp4")
            pack(particles_number = 24, steps_number_max = 60_000,
                 particles_size_distribution = UniformPolydisperse(spread_diameter = 0.2),
                 movie = Movie(path; every = 3000, size_pixels = 120,
                               particles_color = :diameter))
            @test isfile(path) && filesize(path) > 1000
        end
    end
end

@testset "unreachable target pressure (§2)" begin
    # A packing fraction of 1 is the dense limit: a target that needs the particles to
    # overlap more than their diameter ends with converged = false on the last accepted
    # state, not with a phi > 1 packing and not with the neighbor list's guard error.
    packing =
        @test_logs (:warn,
                    r"more than their diameter") (
                        :warn, r"did not converge") match_mode = :any pack(
            particles_number = 32, target = Pressure(1.0), steps_number_max = 200_000,
            convergence_criteria = RelativeForce(tolerance_force = 1e-3))
    @test !packing.converged
    @test packing.stop_reason === :fraction_packing_max
    @test 0 < packing.fraction_packing < 1
    @test all(isfinite, packing.positions)
    # a large strain step must be rejected and halved, not end the run on the start state
    packing_strain_step_large =
        pack(particles_number = 32, target = Pressure(1e-3),
             convergence_criteria = RelativeForce(tolerance_force = 1e-3),
             tolerance_pressure = 0.05, protocol = IsotropicCompression(strain_step = 0.5),
             steps_number_max = 200_000)
    @test packing_strain_step_large.converged
    @test packing_strain_step_large.fraction_packing > 0.8
end

@testset "rattler rule survives a restart file (§6, §9)" begin
    round_trip_rattlers(rattlers_criteria) = SoftPack.parse_rattlers_criteria(
        SoftPack.convert_typed_setting_to_dictionary(rattlers_criteria))
    @test round_trip_rattlers(TwoContact()) isa TwoContact
    @test round_trip_rattlers(ContactCount()) == ContactCount()
    @test round_trip_rattlers(Unresolved()) == Unresolved()
    criteria_force_floor = round_trip_rattlers(ForceFloor(floor_force = 1e-3,
                                                          use_cone_test = false))
    @test criteria_force_floor isa ForceFloor && criteria_force_floor.floor_force == 1e-3 &&
          !criteria_force_floor.use_cone_test
    criteria_unresolved = round_trip_rattlers(Unresolved(floor_force = 2e-4))
    @test criteria_unresolved isa Unresolved && criteria_unresolved.floor_force == 2e-4
    # a user function is refused on restart, not silently dropped
    @test_throws ArgumentError SoftPack.parse_rattlers_criteria("custom")
    @test_throws ArgumentError SoftPack.parse_convergence_criteria("custom")
    mktempdir() do directory
        path = joinpath(directory, "two-contact.h5")
        packing = pack(particles_number = 32, rattlers_criteria = TwoContact(),
                       steps_number_max = 2_000_000)
        write_packing(path, packing)
        @test isfile(path)
        packing_resumed = pack(restart_packing = path, steps_number_max = 200_000)
        @test packing_resumed.settings.rattlers_criteria isa TwoContact
    end
    # every keyword of RestartTest survives the settings round trip
    criteria_restart_test = SoftPack.parse_convergence_criteria(
        SoftPack.convert_typed_setting_to_dictionary(
            RestartTest(steps_number_watched = 10, growth_force_max = 5.0,
                        tolerance_energy = 1e-6)))
    @test criteria_restart_test isa RestartTest
    @test criteria_restart_test.steps_number_watched == 10 &&
          criteria_restart_test.growth_force_max == 5.0 &&
          criteria_restart_test.tolerance_energy == 1e-6
    # FIRE's displacement_max is part of the settings, not a build-time constant
    fire = SoftPack.parse_algorithm(SoftPack.convert_setting_to_dictionary(
                                        FIRE(displacement_max = 0.7)))
    @test fire isa FIRE && fire.displacement_max == 0.7
    # ... and all three survive an actual restart file, not only the dict helper
    mktempdir() do directory
        path = joinpath(directory, "nondefault.h5")
        packing_first_run = pack(particles_number = 32, steps_number_max = 500,
                                 rattlers_criteria = ForceFloor(floor_force = 1e-3),
                                 convergence_criteria = RestartTest(
                                     steps_number_watched = 10, growth_force_max = 5.0,
                                     tolerance_energy = 1e-6),
                                 algorithm = FIRE(displacement_max = 0.5),
                                 restart_file = RestartFile(path; every = 250))
        @test !packing_first_run.converged
        packing_continued = pack(restart_packing = path, steps_number_max = 1000)
        @test packing_continued.settings.rattlers_criteria isa ForceFloor
        @test packing_continued.settings.rattlers_criteria.floor_force == 1e-3
        @test packing_continued.settings.convergence_criteria.steps_number_watched == 10
        @test packing_continued.settings.convergence_criteria.growth_force_max == 5.0
        @test packing_continued.settings.convergence_criteria.tolerance_energy == 1e-6
        @test packing_continued.settings.algorithm.displacement_max == 0.5
    end
end

@testset "a restart given as PackParameters checks its settings as keywords do (§6)" begin
    mktempdir() do directory
        path = joinpath(directory, "saved.h5")
        packing = pack(particles_number = 32, seed = 7, steps_number_max = 2_000_000)
        write_packing(path, packing)
        # a run-control setting in the PackParameters is applied, as a keyword is
        packing_continued = pack(PackParameters(restart_packing = path,
                                                steps_number_max = 200_000))
        @test packing_continued.settings.steps_number_max == 200_000
        # a setting that may not change is refused, from keywords and from a PackParameters
        # alike
        @test_throws ArgumentError pack(restart_packing = path, seed = 3)
        @test_throws ArgumentError pack(PackParameters(restart_packing = path, seed = 3))
        @test_throws ArgumentError pack(PackParameters(restart_packing = path,
                                                       particles_number = 64))
        # a value typed at its default is still refused, and the message names both values
        error_parameters_form = try
            pack(PackParameters(restart_packing = path, seed = 1))
            nothing
        catch exception
            exception
        end
        @test error_parameters_form isa ArgumentError
        @test error_parameters_form isa ArgumentError &&
              occursin("seed = 1", sprint(showerror, error_parameters_form)) &&
              occursin("seed = 7", sprint(showerror, error_parameters_form))
        # a run-control setting typed at its default is applied
        @test pack(PackParameters(restart_packing = path,
                                  steps_number_max = 10^7)).settings.steps_number_max ==
              10^7
        # with only the path set, the file's own settings are used
        @test pack(PackParameters(restart_packing = path)).settings.seed ==
              packing.settings.seed
        # the keyword form names the stored value too
        error_keywords_form = try
            pack(restart_packing = path, seed = 1)
            nothing
        catch exception
            exception
        end
        @test error_keywords_form isa ArgumentError &&
              occursin("seed = 7", sprint(showerror, error_keywords_form))
        # the record stays off the file and off a settings value read back from it
        @test !occursin("given", SoftPack.format_settings_toml(PackParameters(seed = 3)))
        @test SoftPack.parse_pack_parameters(
                  TOML.parse(SoftPack.format_settings_toml(
                                 PackParameters(seed = 3)))).keywords_given == ()
        # an unknown name is refused with an ArgumentError
        @test_throws ArgumentError PackParameters(bogus = 1)
        # every setting typed at its default: run-control ones apply, the others are refused
        for setting_name in SoftPack.SETTING_NAMES
            setting_name === :restart_packing && continue
            keywords = NamedTuple{(:restart_packing, setting_name)}(
                (path, SoftPack.PACK_PARAMETERS_DEFAULTS[setting_name]))
            if setting_name in SoftPack.RESTART_CHANGEABLE_SETTINGS
                @test pack(PackParameters(; keywords...)) isa Packing
            else
                error_caught = try
                    pack(PackParameters(; keywords...))
                    nothing
                catch exception
                    exception
                end
                @test error_caught isa ArgumentError &&
                      occursin("You requested a restart with $(setting_name) = ",
                               sprint(showerror, error_caught))
            end
        end
    end
end

@testset "every serializable setting survives the restart round trip (§6)" begin
    # One value of every type, with non-default numbers, through format_settings_toml and
    # back.
    parameters_original = PackParameters(
        dimension = 3, particles_number = 37,
        particles_size_distribution = UniformPolydisperse(diameter_mean = 1.2,
                                                          spread_diameter = 0.3),
        particles_diameters = nothing, law_contact = Hertzian(stiffness = 0.7),
        friction_model = Mindlin(coefficient_friction = 0.4, ratio_poisson = 0.2),
        mass_rule = Density(density = 2.5), target = Pressure(2e-3),
        boundary = Walls(has_friction = false),
        initial_state = Dilute(fraction_packing = 0.17),
        protocol = IsotropicCompression(strain_step = 7e-3),
        convergence_criteria = RestartTest(steps_number_watched = 13,
                                           growth_force_max = 4.2, tolerance_energy = 3e-7),
        tolerance_pressure = 0.03, steps_number_max = 12345, failure_action = :error,
        restart_packing = nothing, restart_file = RestartFile("restart.h5"; every = 17),
        algorithm = FIRE(timestep_max = 7.0, timestep_min = 0.03, steps_number_delay = 9,
                         factor_timestep_grow = 1.2, factor_timestep_shrink = 0.4,
                         coefficient_mixing = 0.15, factor_mixing_shrink = 0.97,
                         uphill_steps_number_max = 40, use_inertia_correction = false,
                         use_initial_delay = false, displacement_max = 0.42,
                         damping_model = ViscousRate(rate_damping_normal = 0.3,
                                                     rate_damping_tangential = 0.4),
                         drag_model = StokesDrag(rate_drag_velocity = 0.8,
                                                 rate_drag_spin = 0.2,
                                                 active_during = :compression)),
        timestep = CollisionTime(fraction_collision_time = 0.03),
        rattlers_criteria = ForceFloor(floor_force = 2e-3, use_cone_test = false),
        seed = 99, snapshots = Snapshots(every = 23),
        movie = Movie("movie.gif"; every = 29, size_pixels = 120, frames_per_second = 7,
                      shading = :flat))
    parameters_restored = SoftPack.parse_pack_parameters(
        TOML.parse(SoftPack.format_settings_toml(parameters_original)))
    function are_settings_equal(setting_first, setting_second)
        typeof(setting_first) === typeof(setting_second) || return false
        (setting_first === nothing || setting_first isa Number ||
         setting_first isa String || setting_first isa Symbol ||
            setting_first isa Bool) &&
        return setting_first == setting_second
        setting_first isa AbstractVector &&
        return length(setting_first) == length(setting_second) &&
            all(are_settings_equal(setting_first[index_element],
                                   setting_second[index_element])
                for index_element in eachindex(setting_first))
        return all(are_settings_equal(getfield(setting_first, field_name),
                                      getfield(setting_second, field_name))
                   for field_name in fieldnames(typeof(setting_first)))
    end
    for setting_name in SoftPack.SETTING_NAMES
        @test are_settings_equal(getfield(parameters_original, setting_name),
                                 getfield(parameters_restored, setting_name))
    end
end

@testset "failure handling (§6)" begin
    packing = @test_logs (:warn, r"did not converge") pack(steps_number_max = 500)
    @test !packing.converged && packing.stop_reason === :steps_number_max &&
          packing.steps_number == 500
    packing_error = try
        pack(steps_number_max = 500, failure_action = :error)
        nothing
    catch exception
        exception
    end
    @test packing_error isa PackingError
    @test packing_error.packing isa Packing && !packing_error.packing.converged
end

@testset "refused settings are named" begin
    @test_throws ArgumentError pack(friction_model = 0.5)
    @test_throws ArgumentError pack(law_contact = Hookean(), friction_model = Mindlin())
    @test_throws ArgumentError pack(algorithm = DampedDynamics(integrator = :rk4))
    @test_throws ArgumentError pack(algorithm = DampedDynamics(
        damping_model = ContactDamping(limit_coulomb = :total)))
    @test_throws ArgumentError pack(convergence_criteria = :not_a_test)
    # each criteria checks its own tolerance
    for convergence_criteria in (RelativeForce(tolerance_force = 0.0),
                                 LeidenAcceleration(tolerance_acceleration = -1.0),
                                 KineticEnergy(tolerance_energy = 0.0),
                                 RestartTest(tolerance_energy = 0.0))
        @test_throws ArgumentError pack(convergence_criteria = convergence_criteria)
    end
    @test_throws ArgumentError pack(dimension = 4)
    @test_throws ArgumentError pack(particles_number = 1)
    @test_throws ArgumentError pack(failure_action = :ignore)
    @test_throws ArgumentError pack(restart_packing = joinpath(tempdir(), "missing.h5"))
    # a zero interval would record a frame every step and exhaust memory
    @test_throws ArgumentError pack(snapshots = Snapshots(every = 0))
    @test_throws ArgumentError pack(movie = Movie("m.mp4"; every = 0))
    @test_throws ArgumentError pack(movie = Movie("m.mp4"; every = 10, size_pixels = 0))
    @test_throws ArgumentError pack(movie = Movie("m.mp4"; every = 10, shading = :glossy))
    @test_throws ArgumentError pack(restart_file = RestartFile("r.h5";
                                                               every = Millisecond(0)))
end

@testset "Float64 floor warning (design §5)" begin
    diameters = SoftPack.draw_diameters(Bidisperse(), 256, nothing)
    warn_tolerance(; keywords...) = SoftPack.warn_tolerance_below_float64_floor(
        PackParameters(; keywords...), diameters, 1.0)
    @test_logs (:warn, r"force tolerance is probably out of reach") warn_tolerance(
        target = Pressure(1e-7))
    @test_logs (:warn, r"force floor is probably out of reach") warn_tolerance(
        target = Pressure(1e-6))
    @test_logs warn_tolerance()
    @test_logs warn_tolerance(target = Pressure(1e-5))
    # the warning reads the force tolerance the criteria apply: `tolerance_energy` is a
    # kinetic energy, not a force
    criteria_kinetic_energy = KineticEnergy(tolerance_energy = 1e-20)
    @test SoftPack.find_tolerance_force(criteria_kinetic_energy) ==
          SoftPack.TOLERANCE_FORCE_AT_REST == RelativeForce().tolerance_force
    @test SoftPack.find_tolerance_force(RestartTest()) == SoftPack.TOLERANCE_FORCE_AT_REST
    @test SoftPack.find_tolerance_force(RelativeForce(tolerance_force = 1e-6)) == 1e-6
    @test SoftPack.find_tolerance_force(LeidenAcceleration()) === nothing
    @test SoftPack.find_tolerance_force(state -> true) === nothing
    # was a false warning
    @test_logs warn_tolerance(convergence_criteria = criteria_kinetic_energy)
    # its 1e-8 force test is out of reach
    @test_logs (:warn, r"force tolerance is probably out of reach") warn_tolerance(
        target = Pressure(1e-7), convergence_criteria = KineticEnergy())
    # was never checked
    @test_logs (:warn, r"force tolerance is probably out of reach") warn_tolerance(
        target = Pressure(1e-7), convergence_criteria = RestartTest())
    # the Leiden threshold is absolute, tolerance_acceleration * k * d_ref
    @test_logs warn_tolerance(convergence_criteria = LeidenAcceleration())
    # was a false warning
    @test_logs warn_tolerance(target = Pressure(1e-7),
                              convergence_criteria = LeidenAcceleration())
    @test_logs (:warn, r"acceleration tolerance is probably out of reach") warn_tolerance(
        convergence_criteria = LeidenAcceleration(tolerance_acceleration = 1e-15))
end

@testset "write_lammps (§11)" begin
    packing = pack(particles_number = 32, steps_number_max = 50_000)
    mktempdir() do directory
        path = joinpath(directory, "packing.lammps")
        write_lammps(path, packing)
        lines = readlines(path)
        @test startswith(lines[1], "# SoftPack")
        @test any(startswith(line, "# pair_coeff 1 1 hooke") for line in lines)
        @test (" " * string(length(packing.diameters)) * " atoms") in lines
        @test (" " * string(length(unique(packing.diameters))) * " atom types") in lines
        header_line = findfirst(==("Atoms # sphere"), lines)
        @test header_line !== nothing
        # id, type, diameter, density, x, y, z and three integer image flags
        atom_entry = split(lines[header_line + 2])
        @test length(atom_entry) == 10
        @test parse(Int, atom_entry[1]) == 1
        @test parse(Int, atom_entry[2]) == 1
        @test parse(Float64, atom_entry[3]) == packing.diameters[1]
        @test_throws ArgumentError write_lammps(path, packing)
        write_lammps(path, packing; overwrite = true)
        # 2D: the box spans unit thickness in z and every particle sits at z = 0
        packing_2d = pack(dimension = 2, particles_number = 16, steps_number_max = 20_000)
        write_lammps(path, packing_2d; overwrite = true)
        lines_2d = readlines(path)
        @test any(contains(line, " -0.5 0.5 zlo zhi") for line in lines_2d)
    end
end

@testset "threads (§7)" begin
    threads_number_available = Threads.nthreads()
    packing_serial = pack(particles_number = 64, threads = 1)
    @test packing_serial.settings.threads == 1
    # serial is the default
    @test packing_serial.positions == pack(particles_number = 64).positions
    # how a setting turns into a count: the value decides, not its type -- a whole value
    # is a count (0 is every thread Julia has) and a fractional part is a share of the
    # pool, and a count above the pool is clamped to the pool
    @test count_available_threads() == threads_number_available
    @test count_effective_threads(0) == threads_number_available
    @test count_effective_threads(1) == 1
    @test count_effective_threads(10 * threads_number_available) == threads_number_available
    @test count_effective_threads(0.5) ==
          clamp(round(Int, 0.5 * threads_number_available), 1, threads_number_available)
    # 1 and 1.0 mean the same thing, and so do 0 and 0.0: the type never picks the reading
    @test count_effective_threads(1.0) == 1
    @test count_effective_threads(0.0) == threads_number_available
    @test count_effective_threads(2.0) == min(2, threads_number_available)
    @test count_effective_threads(4.0) == min(4, threads_number_available)
    @test count_effective_threads(10.0 * threads_number_available) ==
          threads_number_available
    @test_throws ArgumentError pack(threads = -1, particles_number = 8,
                                    steps_number_max = 1)
    @test_throws ArgumentError pack(threads = -1.0, particles_number = 8,
                                    steps_number_max = 1)
    # a share small enough to round to nothing still runs one thread
    @test count_effective_threads(0.5e-3) == 1
    @test_throws ArgumentError pack(threads = -0.5, particles_number = 8,
                                    steps_number_max = 1)
    # the resolver refuses a negative setting on its own, not only through pack()
    @test_throws ArgumentError count_effective_threads(-1)
    @test_throws ArgumentError count_effective_threads(-0.5)
    # one or more is a count, rounded to the nearest whole number, ties to even, and then
    # clamped to the pool (this test runs with --threads=2, so 2.7 resolves to 2 here)
    @test count_effective_threads(1.2) == 1
    @test count_effective_threads(1.5) == min(2, threads_number_available)
    @test count_effective_threads(2.5) == min(2, threads_number_available)
    @test count_effective_threads(2.7) == min(3, threads_number_available)
    @test count_effective_threads(10.4 * threads_number_available) ==
          threads_number_available
    # 1.0 is one thread, so it is the same run as the default
    @test pack(particles_number = 64, threads = 1.0).positions == packing_serial.positions
    # asking for everything is the same run as asking for the pool count
    @test pack(particles_number = 64, threads = 0).positions ==
          pack(particles_number = 64, threads = threads_number_available).positions
    if threads_number_available > 1
        packing_threaded = pack(particles_number = 64, threads = 2)
        packing_threaded_repeat = pack(particles_number = 64, threads = 2)
        # reproducible at a fixed thread count, and a real packing
        @test packing_threaded.positions == packing_threaded_repeat.positions
        @test packing_threaded.converged
        @test packing_threaded.fraction_packing > 0.7
        @test packing_threaded.contacts_number_per_particle > 3.5
        # a restart reuses the count the run was made with, even when the setting was a
        # fraction that would resolve differently on another machine
        mktempdir() do directory
            path = joinpath(directory, "threads.h5")
            packing_first_run = pack(particles_number = 64, threads = 0.5,
                                     steps_number_max = 10_000)
            write_packing(path, packing_first_run)
            packing_resumed = pack(restart_packing = path, steps_number_max = 2_000_000)
            @test packing_resumed.converged ==
                  (pack(particles_number = 64,
                        threads = count_effective_threads(0.5)).converged)
            @test packing_first_run.settings.threads == 0.5
        end
    end
end

@testset "the figure writer (§11)" begin
    typeset_runs = SoftPack.parse_tex_label(raw"$P\,d^{2-D}/k$")
    @test first(typeset_runs).text == "P" && first(typeset_runs).style === :italic
    # the exponent
    @test any(typeset_run -> typeset_run.script_level == 1 && typeset_run.scale < 1,
              typeset_runs)
    # the math minus
    @test any(typeset_run -> typeset_run.text == "\u2212", typeset_runs)
    @test SoftPack.format_tick_label(1e-5, :log) == "\$10^{-5}\$"
    @test SoftPack.format_tick_label(12000.0, :linear) == "\$1.2\\times10^{4}\$"
    @test SoftPack.format_tick_label(4.0, :linear) == "4"
    ticks_linear = SoftPack.choose_ticks(:linear, (0.0, 1.0), 5)
    @test length(ticks_linear) >= 4
    @test issorted(ticks_linear)
    @test first(ticks_linear) >= 0.0 && last(ticks_linear) <= 1.0 + 1e-12
    ticks_log = SoftPack.choose_ticks(:log, (1e-3, 1e0), 4)
    @test length(ticks_log) == 4
    @test all(isapprox.(ticks_log, [1e-3, 1e-2, 1e-1, 1.0]; rtol = 1e-12))
    mktempdir() do directory
        plot_figure = figure(width = 240, height = 140)
        plot_axis = axis!(plot_figure, 0.2, 0.2, 0.7, 0.6; x_limits = (0.0, 1.0),
                          y_limits = (1e-6, 1.0), y_scale = :log, x_label = raw"step",
                          y_label = raw"$P\,d^{2-D}/k$")
        lines!(plot_axis, [0.0, 0.5, 1.0], [1e-6, 1e-3, 1.0]; color = :blue,
               label = raw"$P$")
        legend!(plot_axis)
        path = joinpath(directory, "figure.svg")
        save(plot_figure, path)
        text = read(path, String)
        @test startswith(text, "<?xml")
        @test occursin("<polyline", text)
        @test occursin("<tspan", text)
        # the file is ASCII: every symbol is a numeric entity, so no literal Unicode math
        @test all(character -> Int(character) < 0x80, text)
        # a zero on a log axis cannot be placed, and must not corrupt the polyline
        plot_axis_with_zero = axis!(plot_figure, 0.2, 0.2, 0.7, 0.6; x_limits = (0.0, 1.0),
                                    y_limits = (1e-6, 1.0), y_scale = :log)
        lines!(plot_axis_with_zero, [0.0, 0.5, 1.0], [1e-6, 0.0, 1.0])
        save(plot_figure, path)
        @test !occursin("Inf", read(path, String))
    end
end

@testset "a renderer ring (§11)" begin
    packing = pack(particles_number = 32, steps_number_max = 400, seed = 1)
    mktempdir() do directory
        path_plain = joinpath(directory, "plain.ppm")
        path_ringed = joinpath(directory, "ringed.ppm")
        SoftPack.render_packing(path_plain, packing; size_pixels = 120)
        SoftPack.render_packing(path_ringed, packing; size_pixels = 120, rings = [1])
        @test read(path_plain) != read(path_ringed)
        header = String(read(path_plain)[1:15])
        @test startswith(header, "P6")
    end
end

@testset "the run trace (§11)" begin
    packing = pack(particles_number = 32, steps_number_max = 600, seed = 1)
    trace = packing.trace
    @test !isempty(trace)
    @test issorted(trace.indices_step)
    @test last(trace.indices_step) <= packing.steps_number
    @test all(isfinite, trace.pressures)
    @test all(isfinite, trace.fractions_packing)
    @test length(trace.pressures) == length(trace.indices_step) ==
          length(trace.forces_residual) == length(trace.energies_kinetic_mean) ==
          length(trace.fractions_packing)
    # the sample interval halves the buffer in place, so the steps stay increasing
    @test trace.steps_number_between_samples >= 1
end

@testset "the trace ends at the stop step, on the sampling interval or not (§11)" begin
    # 601 and 1003 are not multiples of the 20-step interval: before the fix the last sample
    # was 600 and 1000, so the trace did not show the state the run returned.
    for steps_number_max in (601, 1003)
        packing = pack(particles_number = 32, steps_number_max = steps_number_max, seed = 1)
        @test packing.steps_number == steps_number_max
        @test last(packing.trace.indices_step) == packing.steps_number
        @test issorted(packing.trace.indices_step)
        @test allunique(packing.trace.indices_step)
    end
end

@testset "walls with friction, and the damped FIRE paths (§7, §9)" begin
    # Wall friction runs only when the walls and the particles are both frictional; no other
    # test combines them, so the wall tangential spring was never executed.
    packing_walls_frictional = pack(particles_number = 32, boundary = Walls(),
                                    friction_model = CundallStrack(coefficient_friction =
                                                                       0.3),
                                    steps_number_max = 100_000, seed = 3)
    packing_walls_smooth = pack(particles_number = 32,
                                boundary = Walls(has_friction = false),
                                steps_number_max = 100_000, seed = 3)
    @test isfinite(packing_walls_frictional.fraction_packing)
    @test packing_walls_frictional.fraction_packing > 0.5
    @test packing_walls_frictional.fraction_packing != packing_walls_smooth.fraction_packing

    # Damped FIRE clamps its step to the stable step of the stiffest contact and records
    # that in a warning. The default timestep_max = 10 never reaches the limit, so the
    # ceiling is raised here.
    packing_capped =
        @test_logs (:warn, r"with damping the step is capped") match_mode = :any pack(
            particles_number = 32,
            algorithm = FIRE(timestep_max = 1000.0,
                             damping_model = ViscousRate(rate_damping_normal = 0.3,
                                                         rate_damping_tangential = 0.4)),
            steps_number_max = 3_000, seed = 3)
    @test isfinite(packing_capped.fraction_packing)

    # RelativeVelocityDamping (one dashpot on the centers' relative velocity) runs end to
    # end.
    packing_relative_damping =
        pack(particles_number = 32,
             algorithm = FIRE(damping_model = RelativeVelocityDamping(rate_damping = 0.5)),
             steps_number_max = 50_000, seed = 3)
    @test isfinite(packing_relative_damping.fraction_packing)
    @test packing_relative_damping.fraction_packing > 0.5
end

@testset "the force residual, the Walls argument and the damped stable step (§5, §8, §11, §12)" begin
    # force_residual divides by the scale the convergence test uses, as the trace does
    # (§11).
    packing_dilute = @test_logs (:warn, r"did not converge") match_mode = :any pack(
        particles_number = 16, initial_state = Dilute(fraction_packing = 0.2),
        steps_number_max = 20, seed = 1)
    @test isfinite(packing_dilute.force_residual)
    packing_short = @test_logs (:warn, r"did not converge") match_mode = :any pack(
        particles_number = 32, steps_number_max = 2000, seed = 3)
    @test packing_short.force_residual == last(packing_short.trace.forces_residual)

    @test_throws ArgumentError Walls(has_friction = "yes")
    @test Walls().has_friction && !Walls(has_friction = false).has_friction

    # The lagged integrator's stable step shrinks with a large viscous rate, so the time
    # step is above it and the run-time check warns. (The centered form does not shrink with
    # damping.)
    packing_lagged = @test_logs (:warn, r"exceeds the stable step") match_mode = :any pack(
        particles_number = 16,
        algorithm = DampedDynamics(integrator = :lagged_velocity_verlet,
                                   damping_model = ViscousRate(rate_damping_normal = 1.0e3,
                                                               rate_damping_tangential =
                                                                   1.0e3)),
        steps_number_max = 300, seed = 3)
    @test packing_lagged.steps_number == 300
end

@testset "packing display and accessors (§9)" begin
    packing = pack(particles_number = 16, steps_number_max = 2000, seed = 2)
    @test ndims(packing) == 2
    @test SoftPack.count_packing_rotation_components(packing) == 1
    @test is_converged(packing) == packing.converged
    @test build_run_state(packing) isa RunState
    @test compute_force_normal_mean(packing) >= 0
    text_compact = sprint(show, packing)
    @test startswith(text_compact, "Packing{2}(16 particles")
    text = sprint(show, MIME"text/plain"(), packing)
    @test occursin("force residual", text) && occursin("contact number", text)
    @test occursin("max(<f_n>, floor)", text)
    @test sprint(showerror, PackingError("bad packing", packing)) == "bad packing"
end

@testset "every plot primitive draws and saves an SVG (reference/figures)" begin
    plot_figure = figure(width = 400, height = 300)
    plot_axis = axis!(plot_figure, 0.15, 0.15, 0.8, 0.7; x_limits = (0.0, 10.0),
                      y_limits = (1e-6, 1e2), y_scale = :log, x_label = raw"step",
                      y_label = raw"$\mathrm{max}\,|F_i|$", title = raw"$P\,d^{2-D}/k$")
    lines!(plot_axis, 1.0:10.0, 10.0 .^ (-(1.0:10.0)); color = :blue, width = 1.3,
           label = "decay")
    scatter!(plot_axis, [2.0, 4.0], [1e-3, 1e-1]; color = :orange, size = 3.0,
             label = "points")
    band!(plot_axis; limit_lower = 1e-7, limit_upper = 1e-5)
    text!(plot_axis, 5.0, 1e-2, raw"$\varphi$")
    arrow!(plot_axis, (2.0, 1e-1), (4.0, 1e-3))
    threshold!(plot_axis, 1e-4)
    legend!(plot_axis)
    path = joinpath(mktempdir(), "figure.svg")
    save(plot_figure, path)
    svg_text = read(path, String)
    @test occursin("<svg", svg_text)
    @test occursin("decay", svg_text) && occursin("points", svg_text)
    @test estimate_text_width("abc") > 0
end

@testset "a checkpoint in the middle of a compression trial resumes the same run (§6, §10)" begin
    # The trial is repeated from its start, and the step count starts there too, so the
    # resumed run reports the same steps, acceptances and rejections as the uninterrupted
    # one.
    packing_uninterrupted = pack(particles_number = 64, seed = 5, threads = 1,
                                 steps_number_max = 2_000_000)
    path_checkpoint = joinpath(mktempdir(), "midtrial.h5")
    pack(particles_number = 64, seed = 5, threads = 1, steps_number_max = 4000,
         restart_file = RestartFile(path_checkpoint; every = 4000))
    @test h5open(path_checkpoint, "r") do file
        read(attributes(file)["compression_is_mid_trial"])
    end
    # A resumed run keeps writing its checkpoints to the file the settings name, so the
    # copies that later calls read are taken from the mid-trial file before the first resume
    # runs.
    path_snapshot = joinpath(mktempdir(), "snapshot.h5")
    cp(path_checkpoint, path_snapshot)
    path_other_format = joinpath(mktempdir(), "other_format.h5")
    cp(path_checkpoint, path_other_format)
    packing_resumed = pack(restart_packing = path_checkpoint, steps_number_max = 2_000_000)
    @test packing_resumed.steps_number == packing_uninterrupted.steps_number
    @test packing_resumed.positions == packing_uninterrupted.positions
    @test packing_resumed.compressions_number_accepted ==
          packing_uninterrupted.compressions_number_accepted
    @test packing_resumed.compressions_number_rejected ==
          packing_uninterrupted.compressions_number_rejected
    # steps_number_max on a resume is a fresh budget counted from the step the restart
    # resumes at, which for a mid-trial file is the start of the interrupted trial
    # (steps_number_max.md, restart_packing.md): the bounded resume stops where an
    # uninterrupted run with budget index_step_trial_start + steps_number_budget stops
    index_step_trial_start = h5open(path_snapshot, "r") do file
        read(attributes(file)["compression_index_step_trial_start"])
    end
    steps_number_budget = 5000
    packing_bounded = pack(restart_packing = path_snapshot,
                           steps_number_max = steps_number_budget)
    packing_reference = pack(particles_number = 64, seed = 5, threads = 1,
                             steps_number_max =
                                 index_step_trial_start + steps_number_budget)
    @test !packing_bounded.converged
    @test packing_bounded.steps_number == index_step_trial_start + steps_number_budget ==
          packing_reference.steps_number
    @test packing_bounded.positions == packing_reference.positions
    # a file of another format is refused, and the message names both formats
    h5open(path_other_format, "r+") do file
        delete_attribute(file, "format")
        attributes(file)["format"] = "softpack-1"
    end
    error_format = try
        pack(restart_packing = path_other_format)
        nothing
    catch exception
        exception
    end
    @test error_format isa ArgumentError &&
          occursin("softpack-1", sprint(showerror, error_format)) &&
          occursin(SoftPack.RESTART_FORMAT, sprint(showerror, error_format))
end

"""
    test_restarts_exact(; fractions_stop = (0.15, 0.35, 0.5, 0.65, 0.85), keywords...)

Run `pack` with `keywords` to convergence, then for each fraction stop a run of the same
settings at that fraction of the converged step count, continue it from the restart file
the stopped run wrote, and test that every field equals the uninterrupted packing.
"""
function test_restarts_exact(; fractions_stop = (0.15, 0.35, 0.5, 0.65, 0.85), keywords...)
    packing_uninterrupted = pack(; keywords..., steps_number_max = 400_000)
    @test packing_uninterrupted.converged
    for fraction_stop in fractions_stop
        steps_number_stop = floor(Int, fraction_stop * packing_uninterrupted.steps_number)
        path = joinpath(mktempdir(), "restart.h5")
        # the stopped run warns that it did not converge, which is expected here
        Test.collect_test_logs() do
            pack(; keywords..., steps_number_max = steps_number_stop,
                 restart_file = RestartFile(path; every = 10^6))
        end
        packing_resumed = pack(restart_packing = path, steps_number_max = 400_000)
        @test isempty(find_fields_different(packing_resumed, packing_uninterrupted))
    end
end

@testset "a restart repeats a frictional run exactly (§6)" begin
    # two runs of the same settings are compared, so the packings may be small and loose
    settings_common = (particles_number = 64, tolerance_pressure = 1e-2,
                       convergence_criteria = RelativeForce(tolerance_force = 1e-5))
    test_restarts_exact(; settings_common...,
                        friction_model = CundallStrack(coefficient_friction = 0.3),
                        seed = 2)
    test_restarts_exact(; settings_common...,
                        friction_model = CundallStrack(coefficient_friction = 0.3),
                        seed = 2, dimension = 3)
    test_restarts_exact(; settings_common..., law_contact = Hertzian(),
                        friction_model = Mindlin(), seed = 3, dimension = 3)
    # frictional walls carry springs and sliding flags of their own
    test_restarts_exact(; settings_common..., boundary = Walls(),
                        friction_model = CundallStrack(coefficient_friction = 0.3),
                        seed = 2)
    test_restarts_exact(; settings_common..., boundary = Walls(), law_contact = Hertzian(),
                        friction_model = Mindlin(), seed = 5)
    test_restarts_exact(; settings_common..., boundary = Walls(),
                        friction_model = CundallStrack(coefficient_friction = 0.3),
                        seed = 3, dimension = 3)
end

@testset "a restart is exact with each integrator, and twice in a row (§6, §8)" begin
    settings_common = (particles_number = 24, tolerance_pressure = 0.05,
                       convergence_criteria = RelativeForce(tolerance_force = 1e-3),
                       friction_model = CundallStrack(coefficient_friction = 0.3))
    test_restarts_exact(; settings_common...,
                        algorithm = DampedDynamics(integrator = :lagged_velocity_verlet),
                        seed = 1)
    test_restarts_exact(; settings_common...,
                        algorithm = DampedDynamics(integrator = :lagged_velocity_verlet),
                        boundary = Walls(), seed = 2)
    test_restarts_exact(; settings_common...,
                        algorithm = DampedDynamics(integrator = :semi_implicit_euler),
                        seed = 5)
    test_restarts_exact(; settings_common...,
                        algorithm = DampedDynamics(integrator = :semi_implicit_euler),
                        boundary = Walls(), seed = 2)
    # the centered form solves a linear system at every step, so it gets fewer particles
    # and stops
    test_restarts_exact(; settings_common...,
                        algorithm = DampedDynamics(
                            integrator = :centered_velocity_verlet),
                        seed = 3, particles_number = 12, fractions_stop = (0.5, 0.85))
    test_restarts_exact(; settings_common...,
                        algorithm = DampedDynamics(
                            integrator = :centered_velocity_verlet),
                        boundary = Walls(), seed = 4, particles_number = 12,
                        fractions_stop = (0.5, 0.85))
    # a run stopped twice, as a long cluster job is: the second restart file is written by
    # a run that already resumed from the first
    packing_uninterrupted = pack(; settings_common...,
                                 algorithm = DampedDynamics(
                                     integrator = :lagged_velocity_verlet),
                                 boundary = Walls(), seed = 2, steps_number_max = 400_000)
    steps_number_stop = packing_uninterrupted.steps_number ÷ 3
    path = joinpath(mktempdir(), "restart.h5")
    # both stopped runs warn that they did not converge, which is expected here
    Test.collect_test_logs() do
        pack(; settings_common...,
             algorithm = DampedDynamics(integrator = :lagged_velocity_verlet),
             boundary = Walls(), seed = 2, steps_number_max = steps_number_stop,
             restart_file = RestartFile(path; every = 10^6))
        pack(restart_packing = path, steps_number_max = steps_number_stop)
    end
    packing_resumed = pack(restart_packing = path, steps_number_max = 400_000)
    @test isempty(find_fields_different(packing_resumed, packing_uninterrupted))
end

@testset "wall friction, a movie with no frame and the damping cap run (§7, §12)" begin
    # wall friction: a frictional wall is a contact like any other, so the run converges and
    # the packing has contacts
    packing_walls = pack(particles_number = 32, threads = 1, seed = 4,
                         boundary = Walls(true),
                         friction_model = CundallStrack(coefficient_friction = 0.3),
                         steps_number_max = 60_000)
    @test packing_walls.converged
    @test packing_walls.contacts_number_per_particle > 0
    @test all(isfinite, packing_walls.positions)
    # a movie that is asked for but never sampled says so, and the run still returns
    logs, packing_movie = Test.collect_test_logs(
        () -> pack(particles_number = 32, threads = 1, seed = 4,
                   movie = Movie(joinpath(mktempdir(), "m.mp4"); every = 10^7),
                   steps_number_max = 500))
    @test packing_movie.steps_number == 500
    @test any(log_entry -> occursin("movie: no frame was recorded",
                                    string(log_entry.message)),
              logs)
    # with a strong dashpot the FIRE step is capped by the stable step of the packing, and
    # the cap is reported
    logs, packing_capped = Test.collect_test_logs(
        () -> pack(particles_number = 32, threads = 1, seed = 3,
                   algorithm = FIRE(damping_model = ViscousRate(rate_damping_normal = 10.0,
                                                                rate_damping_tangential =
                                                                    10.0)),
                   steps_number_max = 500))
    @test any(log_entry -> occursin("FIRE: with damping the step is capped at",
                                    string(log_entry.message)),
              logs)
    @test all(isfinite, packing_capped.positions)
end

@testset "package hygiene (Aqua)" begin
    # method ambiguities, unbound type parameters, undefined exports, stale or unpacked
    # dependencies, and a compat bound for every dependency and extra
    Aqua.test_all(SoftPack)
end

@testset "a stiffness ratio must be :matched or a positive number (§13)" begin
    @test_throws ArgumentError pack(friction_model = CundallStrack(ratio_stiffness =
                                                                       :matched2),
                                    particles_number = 16, steps_number_max = 1)
    @test_throws ArgumentError pack(friction_model = CundallStrack(ratio_stiffness = -1.0),
                                    particles_number = 16, steps_number_max = 1)
    @test CundallStrack(ratio_stiffness = 0.5).ratio_stiffness == 0.5
end


end