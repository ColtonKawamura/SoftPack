using Aqua
using SoftPack
using SoftPack: SVector, StableRNG, RunControl, ConvergenceContext, run_state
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
function reference_initial_state(seed, diameters, packing_fraction, dimension)
    rng = StableRNG(seed)
    radii = diameters ./ 2
    side = SoftPack.box_side_for(SoftPack.total_volume(diameters, dimension),
                                 packing_fraction, dimension)
    order = sortperm(diameters; rev = true, alg = MergeSort)
    x = zeros(length(diameters), dimension)
    placed = Int[]
    draws = 0
    for i in order
        while true
            draws += 1
            trial = [rand(rng) * side for _ in 1:dimension]
            clear = true
            for j in placed
                dx = x[j, :] .- trial
                dx .-= side .* round.(dx ./ side)
                if sqrt(sum(abs2, dx)) - (radii[j] + radii[i]) <= 0
                    clear = false
                    break
                end
            end
            if clear
                x[i, :] = trial
                push!(placed, i)
                break
            end
        end
    end
    return x, side, draws
end

# Elastic energy of a configuration, every pair checked (for finite differences).
function brute_energy(positions, diameters, side, stiffness)
    energy = 0.0
    for i in 1:length(positions)-1, j in i+1:length(positions)
        dx = SoftPack.minimum_image(positions[i] - positions[j], side)
        overlap = (diameters[i] + diameters[j]) / 2 - norm(dx)
        overlap > 0 && (energy += stiffness * overlap^2 / 2)
    end
    return energy
end

# A random overlapping configuration (no compression, just positions).
function random_system(dimension; count = 60, packing_fraction = 0.9, seed = 3)
    rng = StableRNG(seed)
    diameters = [isodd(i) ? 1.0 : 1.4 for i in 1:count]
    volume = sum(SoftPack.particle_volume(d, dimension) for d in diameters)
    side = (volume / packing_fraction)^(1 / dimension)
    positions = [SVector{dimension,Float64}(ntuple(_ -> rand(rng) * side, dimension))
                 for _ in 1:count]
    return SoftPack.System(positions, diameters, ones(count), side, Hookean())
end

@testset "SoftPack" begin

@testset "defaults are the design's (§0)" begin
    p = PackParams()
    @test p.dimension == 2
    @test p.particles_count == 256
    @test p.particles_size_distribution == Bidisperse(1.0, 1.4, 0.5)
    @test p.contact == Hookean(1.0)
    @test p.friction === nothing
    @test p.mass == EqualMass(1.0)
    @test p.target == Pressure(1e-4)
    @test p.boundary == Periodic()
    @test p.initial_state == Dilute(0.25)
    @test p.protocol == IsotropicCompression(1e-2)
    @test p.convergence == RelativeForce(1e-8)
    @test p.pressure_tolerance == 1e-4
    @test p.steps_max == 10^7
    @test p.failure_action === :warn
    @test p.timestep == CollisionTime(1 / 50)
    @test p.rattlers == ContactCount(true)
    @test p.seed == 1
    @test p.algorithm isa FIRE
    @test p.snapshots === nothing && p.movie === nothing && p.restart_file === nothing
    @test DampedDynamics().integrator === :centered_velocity_verlet
    @test DampedDynamics().damping == ContactDamping()
    @test ContactDamping().normal == 0.98 && ContactDamping().tangential == 0.98
    @test CundallStrack().friction_coefficient == 0.5
    @test CundallStrack().stiffness_ratio === :matched
    @test Mindlin().poisson_ratio == 0.0
    f = FIRE()
    @test (f.timestep_max, f.timestep_min, f.delay, f.timestep_grow, f.timestep_shrink,
           f.mixing_coefficient, f.mixing_shrink, f.uphill_max) ==
          (10.0, 0.02, 20, 1.1, 0.5, 0.25, 0.99, 2000)
end

@testset "diameters, masses and scales (§3, §4)" begin
    d = SoftPack.draw_diameters(Bidisperse(), 256, StableRNG(1))
    @test count(==(1.0), d) == 128 && count(==(1.4), d) == 128
    @test sum(SoftPack.particle_volume(x, 2) for x in d) ≈ 297.5716561 atol = 1e-6
    u = SoftPack.draw_diameters(UniformPolydisperse(), 1000, StableRNG(2))
    @test all(0.8 .<= u .<= 1.2)
    @test abs(sum(u) / 1000 - 1) < 0.02
    @test SoftPack.draw_diameters(Monodisperse(diameter = 2.0), 3, nothing) ==
          [2.0, 2.0, 2.0]
    @test SoftPack.diameter_reference(PackParams(), d) == 1.0
    @test SoftPack.diameter_reference(PackParams(particles_diameters = [1.0, 3.0]),
                                      [1.0, 3.0]) == 2.0
    masses = SoftPack.particle_masses(Density(1.0), d, 2)
    @test masses[1] ≈ pi / 4 && masses[end] ≈ pi * 1.4^2 / 4
    @test SoftPack.mass_reference(Density(1.0), masses) ≈ sum(masses) / 256
    @test SoftPack.moment_of_inertia(1.0, 1.0, 2) ≈ 1 / 8      # disk: m d^2 / 8
    @test SoftPack.moment_of_inertia(1.0, 1.0, 3) ≈ 1 / 10     # sphere: m d^2 / 10
    @test SoftPack.inertia_ratio(2) == 2.0 && SoftPack.inertia_ratio(3) == 2.5
    @test SoftPack.tangential_stiffness(CundallStrack(), 1.0, 2) ≈ 1 / 3
    @test SoftPack.tangential_stiffness(CundallStrack(), 1.0, 3) ≈ 2 / 7
    @test SoftPack.tangential_stiffness(Mindlin(poisson_ratio = 0.0), 1.0, 2) ≈ 1.0
    @test SoftPack.tangential_stiffness(Mindlin(poisson_ratio = 0.3), 1.0, 2) ≈
          (2 * 0.7) / 1.7
end

@testset "box and rotation helpers" begin
    side = 10.0
    @test SoftPack.minimum_image(SVector(6.0, -6.0), side) == SVector(-4.0, 4.0)
    @test SoftPack.minimum_image(SVector(1.25, -2.5), side) == SVector(1.25, -2.5)
    @test SoftPack.wrap(SVector(-1.0, 12.5), side) == SVector(9.0, 2.5)
    @test SoftPack.spin_cross(SVector(2.0), SVector(1.0, 0.0)) == SVector(0.0, 2.0)
    @test SoftPack.position_cross(SVector(0.0, 1.0), SVector(1.0, 0.0)) == SVector(-1.0)
    @test SoftPack.tangent(SVector(1.0, 0.0)) == SVector(0.0, 1.0)
    @test norm(SoftPack.tangent(SVector(0.0, 0.0, 1.0))) ≈ 1
    @test SoftPack.project_onto_plane(SVector(1.0, 2.0), SVector(1.0, 0.0)) ==
          SVector(0.0, 2.0)
end

@testset "initial state reproduces the design's worked example (§2)" begin
    d = SoftPack.draw_diameters(Bidisperse(), 256, StableRNG(1))
    positions, side, trials, most = SoftPack.place_dilute(Val(2), d, 0.25, StableRNG(1))
    @test side ≈ 34.50 atol = 0.005
    @test trials == 493
    @test most == 19
    @test side == 34.50053078710678
    @test positions[1] == SVector(10.822840694660744, 25.047196478189626)
    gaps = [norm(SoftPack.minimum_image(positions[i] - positions[j], side)) -
            (d[i] + d[j]) / 2 for i in 1:255 for j in i+1:256]
    @test minimum(gaps) > 0
    @test minimum(gaps) ≈ 1.8e-3 atol = 1e-4
    x, side_reference, draws = reference_initial_state(1, d, 0.25, 2)
    @test side == side_reference && trials == draws
    @test all(positions[i] == SVector(x[i, 1], x[i, 2]) for i in 1:256)
    d3 = SoftPack.draw_diameters(Bidisperse(), 100, nothing)
    positions3, _, trials3, _ = SoftPack.place_dilute(Val(3), d3, 0.2, StableRNG(5))
    x3, _, draws3 = reference_initial_state(5, d3, 0.2, 3)
    @test trials3 == draws3
    @test all(positions3[i] == SVector(x3[i, 1], x3[i, 2], x3[i, 3]) for i in 1:100)
    # walls: the centers stay a radius inside
    wall_positions, wall_side, _, _ = SoftPack.place_dilute(Val(2), d, 0.25, StableRNG(1),
                                                            Walls())
    @test all(all(wall_positions[i] .>= d[i] / 2 .- 1e-12) for i in 1:256)
    @test all(all(wall_positions[i] .<= wall_side .- d[i] / 2 .+ 1e-12) for i in 1:256)
    @test_throws ArgumentError SoftPack.place_dilute(Val(2), d, 0.9, StableRNG(1);
                                                     trials_max = 100)
end

@testset "neighbor list finds every contact" begin
    for dimension in (2, 3)
        s = random_system(dimension; count = 300, packing_fraction = 0.8)
        SoftPack.evaluate_forces!(s)
        found = Set(zip(s.table.first, s.table.second))
        expected = Set{Tuple{Int,Int}}()
        for i in 1:299, j in i+1:300
            dx = SoftPack.minimum_image(s.positions[i] - s.positions[j], s.side)
            norm(dx) < (s.diameters[i] + s.diameters[j]) / 2 && push!(expected, (i, j))
        end
        @test found == expected
        @test length(found) > 100
    end
end

@testset "forces are minus the energy gradient; pressure is -dU/dV (§2)" begin
    for dimension in (2, 3)
        s = random_system(dimension)
        SoftPack.evaluate_forces!(s)
        @test s.energy ≈ brute_energy(s.positions, s.diameters, s.side, 1.0)
        @test norm(sum(s.forces)) < 1e-12                     # Newton's third law
        @test norm(sum(s.torques)) < 1e-12
        h = 1e-6
        worst = 0.0
        for i in (1, 7, 30), a in 1:dimension
            shift = SVector{dimension,Float64}(ntuple(b -> b == a ? h : 0.0, dimension))
            plus = copy(s.positions); plus[i] += shift
            minus = copy(s.positions); minus[i] -= shift
            gradient = (brute_energy(plus, s.diameters, s.side, 1.0) -
                        brute_energy(minus, s.diameters, s.side, 1.0)) / (2h)
            worst = max(worst, abs(s.forces[i][a] + gradient))
        end
        @test worst < 1e-7
        energy_at = lambda -> brute_energy(lambda .* s.positions, s.diameters,
                                           lambda * s.side, 1.0)
        dU = (energy_at(1 + h) - energy_at(1 - h)) / (2h)
        pressure = SoftPack.contact_pressure(s.table, s.side, dimension)
        @test pressure ≈ -dU / (dimension * s.side^dimension) rtol = 1e-6
    end
end

@testset "Hertzian contact law (§2)" begin
    s0 = random_system(2; count = 20, packing_fraction = 0.9)
    s = SoftPack.System(s0.positions, s0.diameters, s0.masses, s0.side,
                        Hertzian(stiffness = 2.0))
    SoftPack.evaluate_forces!(s)
    c = 1
    δ = s.table.overlaps[c]
    @test s.table.normal_forces[c] ≈ 2.0 * δ * sqrt(δ)
    @test s.table.normal_stiffnesses[c] ≈ 1.5 * 2.0 * sqrt(δ)
end

@testset "friction: a slid pair (§13, §7)" begin
    friction = CundallStrack(friction_coefficient = 0.5)
    s = SoftPack.System([SVector(0.0, 0.0), SVector(0.9, 0.0)], [1.0, 1.0], [1.0, 1.0],
                        10.0, Hookean(), friction, Periodic())
    SoftPack.evaluate_forces!(s)
    @test norm(s.table.tangential_forces[1]) == 0
    s.positions[2] = SVector(0.9, -0.02)          # slide the second disk along y
    SoftPack.evaluate_forces!(s)
    @test s.table.normals[1] ≈ SVector(-1.0, 0.0) atol = 0.03
    @test s.table.tangential_forces[1][2] < 0     # the spring pulls particle 1 along -y
    @test s.forces[2][2] > 0
    @test s.torques[1][1] < 0 && s.torques[2][1] < 0
    @test !s.table.sliding[1]                     # the stored flag lags one evaluation
    s.positions[2] = SVector(0.9, -0.25)          # a large slide reaches the Coulomb cap
    SoftPack.evaluate_forces!(s)
    cap = 0.5 * s.table.normal_forces[1]
    @test norm(s.table.tangential_forces[1]) ≈ cap rtol = 1e-6
    SoftPack.evaluate_forces!(s)                  # the flag is read on the next evaluation
    @test s.table.sliding[1]
    s.positions[2] = SVector(3.0, 0.0)            # breaking the contact resets the spring
    SoftPack.evaluate_forces!(s)
    @test isempty(s.table.first)
end

@testset "relative-velocity dashpots: explicit force equals -Gamma v, walls included (§8)" begin
    # a disk on a wall and a disk on the first: the explicit dashpot force must equal the
    # implicit damping matrix applied to the velocities, with the non-attraction clamp inactive
    s = SoftPack.System([SVector(0.4, 5.0), SVector(1.3, 5.0)], [1.0, 1.0], [1.0, 1.0],
                        10.0, Hookean(), nothing, Walls())
    SoftPack.evaluate_forces!(s)
    @test length(s.table) == 2
    damping = RelativeVelocityDamping(rate = 0.5)
    v = [SVector(1e-3, -2e-3), SVector(-5e-4, 3e-3)]
    w = zero.(s.spins)
    forces = [zero(SVector{2,Float64}) for _ in 1:2]
    torques = zero.(s.spins)
    SoftPack.add_relative_velocity_dashpots!(forces, torques, s, damping, v, w)
    Gamma = SoftPack.damping_matrix(s, damping, nothing, false)
    x = reduce(vcat, [vcat(Vector(v[i]), Vector(w[i])) for i in 1:2])
    y = Gamma * x
    @test y[1:2] ≈ -Vector(forces[1]) atol = 1e-12
    @test y[4:5] ≈ -Vector(forces[2]) atol = 1e-12
    @test norm(forces[1]) > 0                     # the wall dashpot is present
    @test all(abs.(y[[3, 6]]) .< 1e-12)           # no torque from this model
end

@testset "walls (§2)" begin
    s = SoftPack.System([SVector(0.4, 5.0)], [1.0], [1.0], 10.0, Hookean(), nothing,
                        Walls())
    SoftPack.evaluate_forces!(s)
    @test length(s.table) == 1
    @test s.table.normal_forces[1] ≈ 0.1          # overlap d/2 - h = 0.5 - 0.4
    @test s.forces[1] ≈ SVector(0.1, 0.0)
    @test s.table.branches[1] ≈ SVector(-0.4, 0.0)
    @test SoftPack.contact_pressure(s.table, 10.0, 2) ≈ 0.1 * 0.4 / (2 * 100)
    s2 = SoftPack.System([SVector(9.7, 5.0)], [1.0], [1.0], 10.0, Hookean(), nothing,
                         Walls())
    SoftPack.evaluate_forces!(s2)
    @test s2.forces[1] ≈ SVector(-0.2, 0.0)
    @test SoftPack.contact_pressure(s2.table, 10.0, 2) ≈ 0.2 * 0.3 / (2 * 100)
end

@testset "FIRE step rules match LAMMPS min_fire.cpp (§14)" begin
    fire = FIRE()
    st = SoftPack.FireState(fire, 1.0)
    for _ in 1:20
        SoftPack.downhill!(st, fire)
    end
    @test st.timestep == 1.0 && st.mixing == 0.25            # no growth through step 20
    SoftPack.downhill!(st, fire)
    @test st.timestep ≈ 1.1 && st.mixing ≈ 0.25 * 0.99       # the 21st grows
    for _ in 1:100
        SoftPack.downhill!(st, fire)
    end
    @test st.timestep == 10.0                                # capped at timestep_max
    @test st.mixing ≈ 0.25 * 0.99^101                        # mixing keeps shrinking
    st = SoftPack.FireState(fire, 1.0)
    steps = Float64[]
    for k in 1:8
        @test !SoftPack.uphill!(st, fire, 100 + k)
        push!(steps, st.timestep)
    end
    @test steps ≈ [0.5, 0.25, 0.125, 0.0625, 0.03125, 0.03125, 0.03125, 0.03125]
    @test st.mixing == 0.25
    st = SoftPack.FireState(fire, 1.0)
    st.mixing = 0.1
    for k in 1:19
        SoftPack.uphill!(st, fire, k)
    end
    @test st.timestep == 1.0 && st.mixing == 0.1
    SoftPack.uphill!(st, fire, 20)
    @test st.timestep == 0.5 && st.mixing == 0.25
    st = SoftPack.FireState(fire, 1.0)
    @test !any(SoftPack.uphill!(st, fire, 100) for _ in 1:2000)
    @test SoftPack.uphill!(st, fire, 100)
end

@testset "FIRE minimizes a random overlapping configuration" begin
    s = random_system(2; count = 64, packing_fraction = 0.9)
    ctx = ConvergenceContext(1e-6, 1.0, 1e-4, 1.0, 1.0, 1.0, 2)
    control = RunControl(collect(s.positions), s.side, PackParams())
    status, steps = SoftPack.minimize!(s, FIRE(), 0.05, RelativeForce(1e-10), ctx,
                                       control, false, 10^6)
    @test status === :converged
    @test SoftPack.largest_force(s.forces) < 1e-9
end

@testset "time step (§12)" begin
    @test SoftPack.timestep_start(CollisionTime(), ones(4), 1.0, 1.0) ≈ pi * sqrt(0.5) / 50
    @test SoftPack.timestep_start(0.01, fill(4.0, 2), 1.0, 4.0) ≈ 0.02
    # the expected Hertzian overlap uses f = P pi d/(z phi) in 2D and P pi d^2/(z phi)
    # in 3D; a non-unit diameter exposes the difference
    @test SoftPack.expected_overlap(Hertzian(), 1.0, 1e-4, 0.1, 2, 0.84) ≈
          (3 * (1e-4 * pi * 0.1 / (4 * 0.84)))^(2 / 3)
    @test SoftPack.expected_overlap(Hertzian(), 1.0, 1e-4, 0.1, 3, 0.64) ≈
          (3 * (1e-4 * pi * 0.01 / (6 * 0.64)))^(2 / 3)
    # friction shortens it: Mindlin at nu = 0 makes the tangential vibration faster
    with = SoftPack.timestep_start(CollisionTime(), ones(2), 1.0, 1.0;
                                   friction = Mindlin(poisson_ratio = 0.0), dimension = 2,
                                   law = Hertzian(), target = 1e-4)
    without = SoftPack.timestep_start(CollisionTime(), ones(2), 1.0, 1.0;
                                      dimension = 2, law = Hertzian(), target = 1e-4)
    @test with < without
    # the sliding mass includes R^2/I: M_t = M_n/(1 + inertia_ratio) = m/6 in 2D
    # and m/7 in 3D, so the matched Cundall-Strack ratio gives equal collision times
    for dimension in (2, 3)
        matched = SoftPack.timestep_start(CollisionTime(), ones(2), 1.0, 1.0;
                                          friction = CundallStrack(), dimension = dimension)
        plain = SoftPack.timestep_start(CollisionTime(), ones(2), 1.0, 1.0;
                                        dimension = dimension)
        @test matched ≈ plain
        # a stiff tangential spring must set the step; M_t = m/6 with ratio 10 in 2D
        stiff = SoftPack.timestep_start(CollisionTime(), ones(2), 1.0, 1.0;
                                        friction = CundallStrack(stiffness_ratio = 10.0),
                                        dimension = 2)
        @test stiff ≈ (1 / 50) * pi * sqrt((1 / 6) / 10)
    end
end

@testset "damped dynamics: one damped oscillator (§8)" begin
    s = SoftPack.System([SVector(0.0, 0.0), SVector(0.9, 0.0)], [1.0, 1.0], [1.0, 1.0],
                        10.0, Hookean(), nothing, Periodic())
    ctx = ConvergenceContext(1e-6, 1.0, 1e-4, 1.0, 1.0, 1.0, 2)
    control = RunControl(collect(s.positions), 10.0, PackParams())
    status, steps = SoftPack.relax!(s, DampedDynamics(), 0.02, RelativeForce(1e-8), ctx,
                                    control, false, 5000)
    @test status === :converged
    @test steps < 400
    for integrator in (:lagged_velocity_verlet, :semi_implicit_euler)
        s2 = SoftPack.System([SVector(0.0, 0.0), SVector(0.9, 0.0)], [1.0, 1.0],
                             [1.0, 1.0], 10.0, Hookean(), nothing, Periodic())
        control2 = RunControl(collect(s2.positions), 10.0, PackParams())
        st, n = SoftPack.relax!(s2, DampedDynamics(integrator = integrator), 0.02,
                                RelativeForce(1e-8), ctx, control2, false, 20000)
        @test st === :converged
        @test n < 5000
    end
    # Stokes drag decays a free particle at exp(-rate t)
    s3 = SoftPack.System([SVector(0.0, 0.0), SVector(9.0, 0.0)], [1.0, 1.0], [1.0, 1.0],
                         10.0, Hookean(), nothing, Periodic())
    s3.velocities[1] = SVector(1.0, 0.0)
    control3 = RunControl(collect(s3.positions), 10.0, PackParams())
    SoftPack.relax!(s3, DampedDynamics(damping = nothing,
                                       drag = StokesDrag(velocity = 1.0)), 0.01,
                    _ -> false, ctx, control3, true, 500)
    @test norm(s3.velocities[1]) ≈ exp(-5) atol = 1e-3
end

@testset "convergence tests (§5)" begin
    params = PackParams()
    s = SoftPack.System([SVector(0.0, 0.0), SVector(3.0, 0.0)], [1.0, 1.0], [1.0, 1.0],
                        10.0, Hookean(), nothing, Periodic())
    SoftPack.evaluate_forces!(s)
    ctx = ConvergenceContext(1e-6, 1.0, 1e-4, 1.0, 1.0, 1.0, 2)
    state = run_state(s, 0.0, 0, params)
    @test is_converged(RelativeForce(1e-8), state, ctx)
    s.velocities[1] = SVector(0.1, 0.0)
    state = run_state(s, 0.0, 0, params)
    @test !is_converged(KineticEnergy(1e-8), state, ctx)
    @test is_converged(LeidenAcceleration(1e10), state, ctx)
    @test is_converged(state -> true, state, ctx)
    @test !is_converged(state -> false, state, ctx)
end

@testset "rattler rules (§9)" begin
    table = SoftPack.ContactTable{2}()
    for (i, j) in ((1, 2), (1, 3), (1, 4), (2, 3), (2, 4), (3, 4), (1, 5), (2, 5),
                   (5, 6), (6, 7))
        push!(table.first, i); push!(table.second, j)
        push!(table.wall_id, 0)
        push!(table.normals, SVector(1.0, 0.0)); push!(table.branches, SVector(0.5, 0.0))
        push!(table.overlaps, 0.01); push!(table.normal_stiffnesses, 1.0)
        push!(table.tangential_stiffnesses, 0.0); push!(table.normal_forces, 1.0)
        push!(table.tangential_forces, SVector(0.0, 0.0))
        push!(table.levers_first, 0.5); push!(table.levers_second, 0.5)
        push!(table.sliding, false)
    end
    settings = PackParams()
    rattlers = find_rattlers(ContactCount(), table, 7, settings)
    @test findall(rattlers) == [5, 6, 7]
    @test SoftPack.contact_number(table, rattlers) == 3.0
    @test find_rattlers(nothing, table, 7, settings) == falses(7)
    @test findall(find_rattlers(TwoContact(), table, 7, settings)) == [5, 6, 7]
    # ForceFloor needs D + 1 contacts without friction, like ContactCount (design §9),
    # so particle 5 (kept at two contacts before) is now a rattler too
    @test findall(find_rattlers(ForceFloor(floor = 0.5), table, 7, settings)) == [5, 6, 7]
    @test all(find_rattlers(ForceFloor(floor = 2.0), table, 7, settings))
    # the cone test: particle 1 has exactly two contacts; its neighbors 2 and 3 keep
    # three each, so only the geometry of particle 1 decides
    function cone_table(n1, n2)
        t = SoftPack.ContactTable{2}()
        for (i, j, n) in ((1, 2, n1), (1, 3, n2), (2, 3, SVector(0.0, 1.0)),
                          (2, 4, SVector(0.0, -1.0)), (3, 4, SVector(0.0, 1.0)))
            push!(t.first, i); push!(t.second, j); push!(t.wall_id, 0)
            push!(t.normals, n); push!(t.branches, SVector(0.5, 0.0))
            push!(t.overlaps, 0.01); push!(t.normal_stiffnesses, 1.0)
            push!(t.tangential_stiffnesses, 0.0); push!(t.normal_forces, 1.0)
            push!(t.tangential_forces, SVector(0.0, 0.0))
            push!(t.levers_first, 0.5); push!(t.levers_second, 0.5)
            push!(t.sliding, false)
        end
        return t
    end
    frictional = PackParams(friction = CundallStrack(friction_coefficient = 0.5))
    opposite = cone_table(SVector(1.0, 0.0), SVector(-1.0, 0.0))
    @test !find_rattlers(ContactCount(), opposite, 4, frictional)[1]
    nearly = 0.3
    parallel = cone_table(SVector(1.0, 0.0), SVector(cos(nearly), sin(nearly)))
    @test find_rattlers(ContactCount(), parallel, 4, frictional)[1]
end

@testset "contact number counts a wall contact once (§9)" begin
    # One pair contact between particles 1 and 2 and one wall contact on particle 1.
    # Each pair contact adds 2 to the sum of the coordinations, each wall contact adds 1:
    # (2 * 1 + 1) / 2 = 1.5. Counting the wall as a pair would give 2.0.
    table = SoftPack.ContactTable{2}()
    push!(table.first, 1); push!(table.second, 2); push!(table.wall_id, 0)
    push!(table.first, 1); push!(table.second, 0); push!(table.wall_id, 1)
    for _ in 1:2
        push!(table.normals, SVector(1.0, 0.0)); push!(table.branches, SVector(0.5, 0.0))
        push!(table.overlaps, 0.01); push!(table.normal_stiffnesses, 1.0)
        push!(table.tangential_stiffnesses, 0.0); push!(table.normal_forces, 1.0)
        push!(table.tangential_forces, SVector(0.0, 0.0))
        push!(table.levers_first, 0.5); push!(table.levers_second, 0.5)
        push!(table.sliding, false)
    end
    @test SoftPack.contact_number(table, falses(2)) == 1.5
    # A contact with a rattler is not counted: particle 2 is a rattler, so the pair drops
    # out and only the wall on particle 1 remains: 1 / 1 = 1.0.
    @test SoftPack.contact_number(table, BitVector([false, true])) == 1.0
end

@testset "Unresolved(floor = :tolerance) uses the force tolerance the test applies (§5, §9)" begin
    # Particles 1, 2 and 4 form a triangle at force 1; particle 3 hangs on two contacts at
    # 1e-12, below the 1e-8 force test that RelativeForce, KineticEnergy and RestartTest
    # all apply, so each of them makes particle 3 the one rattler.
    table = SoftPack.ContactTable{2}()
    for (i, j, f) in ((1, 2, 1.0), (1, 4, 1.0), (2, 4, 1.0), (1, 3, 1e-12), (2, 3, 1e-12))
        push!(table.first, i); push!(table.second, j); push!(table.wall_id, 0)
        push!(table.normals, SVector(1.0, 0.0)); push!(table.branches, SVector(0.5, 0.0))
        push!(table.overlaps, 0.01); push!(table.normal_stiffnesses, 1.0)
        push!(table.tangential_stiffnesses, 0.0); push!(table.normal_forces, f)
        push!(table.tangential_forces, SVector(0.0, 0.0))
        push!(table.levers_first, 0.5); push!(table.levers_second, 0.5)
        push!(table.sliding, false)
    end
    # KineticEnergy's own tolerance is a kinetic energy, and RestartTest has none: the
    # floor is RelativeForce's default, the force test both of them apply
    for test in (RelativeForce(), KineticEnergy(tolerance = 2.5e-20), RestartTest())
        settings = PackParams(convergence = test, rattlers = Unresolved())
        @test SoftPack.validate(settings) === settings
        @test SoftPack.effective_floor(Unresolved(), 1.0, settings) ==
              SoftPack.REST_FORCE_TOLERANCE
        @test findall(find_rattlers(Unresolved(), table, 4, settings)) == [3]
    end
    @test SoftPack.effective_floor(Unresolved(), 2.0,
                                   PackParams(convergence = RelativeForce(tolerance = 1e-6))) == 2e-6
    # LeidenAcceleration's tolerance is an acceleration and a user function has none: both
    # replace the force test, so the rule needs an explicit floor with them
    for test in (LeidenAcceleration(), state -> true)
        @test_throws ArgumentError SoftPack.validate(PackParams(convergence = test,
                                                                rattlers = Unresolved()))
        @test_throws ArgumentError find_rattlers(Unresolved(), table, 4,
                                                 PackParams(convergence = test))
        explicit = PackParams(convergence = test, rattlers = Unresolved(floor = 1e-6))
        @test SoftPack.validate(explicit) === explicit
    end
end

@testset "pack() with every default (regression)" begin
    p = pack()
    @test p.converged && p.stop_reason === :converged
    @test abs(p.pressure - 1e-4) <= 1e-4 * 1e-4
    @test p.force_residual < 1e-8
    @test 0.83 < p.packing_fraction < 0.85
    @test size(p.positions) == (2, 256)
    @test all(0 .<= p.positions .< p.box_side)
    remaining = findall(!, p.rattlers)
    counts = zeros(Int, 256)
    kept = 0
    for c in eachindex(p.contacts.first)
        i, j = p.contacts.first[c], p.contacts.second[c]
        if !p.rattlers[i] && !p.rattlers[j]
            counts[i] += 1; counts[j] += 1; kept += 1
        end
    end
    @test all(counts[remaining] .>= 3)
    @test kept >= 2 * (length(remaining) - 1) + 1          # at least isostatic
    @test p.contact_number ≈ 2 * kept / length(remaining)
    @test 4.0 <= p.contact_number < 4.2
    # The same bits on every Julia version (design §10): checked by hand on 1.10, 1.12 and
    # 1.13. Update these two numbers only when a change to the trajectory is intended.
    bits = foldl((h, v) -> xor(h * 0x100000001b3, reinterpret(UInt64, v)), vec(p.positions);
                 init = 0xcbf29ce484222325)
    # displacement_max = 0.1 d changed the default trajectory; these numbers
    # were re-baselined with it (was 86860 and 0x1cf7db36917d17d6)
    @test p.steps == 87757
    @test bits == 0xe29d35fa9fdf0463
    q = pack()
    @test q.positions == p.positions && q.steps == p.steps
    r = pack(seed = 2)
    @test r.converged && r.positions != p.positions
    @test p.julia_version == string(VERSION)
    @test p.diameter_reference == 1.0 && p.diameter_mean ≈ 1.2
    @test find_rattlers(p, ContactCount()) == p.rattlers
    @test count(find_rattlers(p, nothing)) == 0
    @test count(find_rattlers(p, packing -> packing.diameters .> 1.2)) == 128
end

@testset "pack() with friction and the other settings" begin
    for (name, kwargs) in [
        ("friction FIRE", (friction = CundallStrack(friction_coefficient = 0.3),)),
        ("hertzian", (contact = Hertzian(),)),
        ("walls", (boundary = Walls(),)),
        ("walls frictionless", (boundary = Walls(friction = false),)),
        ("density masses", (mass = Density(1.0),)),
        ("monodisperse", (particles_size_distribution = Monodisperse(diameter = 1.0),)),
        ("leiden", (convergence = LeidenAcceleration(),)),
        ("restart test", (convergence = RestartTest(),)),
    ]
        p = pack(; kwargs..., particles_count = 128, steps_max = 3_000_000)
        @test p.converged
        @test p.packing_fraction > 0.5
    end
    diameters = [isodd(i) ? 1.0 : 1.4 for i in 1:64]
    p = pack(particles_diameters = diameters, particles_count = 999)
    @test p.diameters == diameters
    q = pack(dimension = 3, particles_count = 128, contact = Hertzian(),
             friction = Mindlin(poisson_ratio = 0.0))
    @test q.packing_fraction > 0.5
    # DampedDynamics runs (it is much slower to converge than FIRE, design §8)
    d = pack(friction = CundallStrack(friction_coefficient = 0.3),
             algorithm = DampedDynamics(drag = StokesDrag(velocity = 1.0,
                                                          during = :compression)),
             convergence = RelativeForce(tolerance = 1e-4), particles_count = 32,
             steps_max = 20_000)
    @test d isa Packing
end

@testset "write_packing and restart (§6, §11)" begin
    mktempdir() do directory
        path = joinpath(directory, "packing.h5")
        p = pack(particles_count = 64, steps_max = 2_000_000)
        write_packing(path, p)
        @test isfile(path)
        h5open(path, "r") do f
            @test read(attributes(f)["format"]) == "softpack-1"
            @test read(attributes(f)["design_revision"]) == design_revision()
            @test design_revision() == "unknown" || occursin(r"^[0-9a-f]{40}$",
                                                             design_revision())
            @test length(read(f["particles/diameter"])) == 64 - sum(p.rattlers)
            @test length(read(f["state/particles/diameter"])) == 64
            @test 0 < length(read(f["contacts/first"])) <= length(p.contacts)
        end
        @test_throws ArgumentError write_packing(path, p)
        write_packing(path, p; overwrite = true, rattlers_file = true, compression = :gzip)
        second = joinpath(directory, "packing_rattlers.h5")
        @test isfile(second)
        h5open(second, "r") do f
            @test length(read(f["particles/diameter"])) == 64
            @test length(read(f["particles/rattler"])) == 64
        end
        p2 = pack(particles_count = 64, steps_max = 5000)
        @test !p2.converged
        write_packing(path, p2; overwrite = true)
        p3 = pack(restart_packing = path, steps_max = 2_000_000)
        @test p3.converged
        @test p3.packing_fraction ≈ p.packing_fraction
        @test p3.positions ≈ p.positions rtol = 1e-9
        csv = joinpath(directory, "packing.csv")
        write_packing(csv, p; format = :csv)
        @test isfile(joinpath(directory, "packing_particles.csv"))
        @test isfile(joinpath(directory, "packing_contacts.csv"))
        # a periodic restart file written during the run, and a continuation from it
        for boundary in (Periodic(), Walls())
            path = joinpath(directory, "midrun-$(nameof(typeof(boundary))).h5")
            first_run = pack(particles_count = 32, boundary = boundary, steps_max = 20_000,
                             restart_file = RestartFile(path; every = 2000))
            @test isfile(path)
            continued = pack(restart_packing = path)
            @test continued.converged || continued.stop_reason === :steps_max
            @test continued.positions isa Matrix{Float64}
        end
        # `steps_max` counts from the step the call starts at, so an omitted one is a fresh
        # budget on the resumed call, not a cap on the whole run: a run that spent its budget
        # gets the same budget again and no more (design §6).
        budget = joinpath(directory, "budget.h5")
        capped = pack(particles_count = 32, steps_max = 300,
                      restart_file = RestartFile(budget; every = 300))
        @test capped.steps == 300
        @test !capped.converged
        resumed = pack(restart_packing = budget)
        @test 0 < resumed.steps - capped.steps <= 300
        # a restart continues the same run, bit for bit (design §6): every field the
        # packing carries has to come back identical, not merely close. The frictional
        # case is the demanding one, because the tangential springs and the sliding
        # flags live in the neighbor list and have to survive the round trip too.
        function bitwise_restart(tag; kwargs...)
            fresh = pack(particles_count = 64; kwargs...)
            checkpoint = joinpath(directory, "bitwise_" * tag * ".h5")
            pack(particles_count = 64; steps_max = 10_000, kwargs...,
                 restart_file = RestartFile(checkpoint; every = 10_000))
            # the budget is explicit here because the test is about the state, not the cap:
            # a 10 000-step checkpoint needs more than that to reach the converged packing
            resumed = pack(restart_packing = checkpoint, steps_max = 2_000_000)
            @test resumed.converged == fresh.converged
            @test resumed.steps == fresh.steps
            @test resumed.positions == fresh.positions
            @test resumed.diameters == fresh.diameters
            @test resumed.masses == fresh.masses
            @test resumed.forces == fresh.forces
            @test resumed.torques == fresh.torques
            @test resumed.rattlers == fresh.rattlers
            @test resumed.pressure == fresh.pressure
            @test resumed.packing_fraction == fresh.packing_fraction
            @test resumed.contact_number == fresh.contact_number
            @test resumed.strain_step_final == fresh.strain_step_final
            @test resumed.contacts.overlaps == fresh.contacts.overlaps
            @test resumed.contacts.normal_forces == fresh.contacts.normal_forces
            @test resumed.contacts.tangential_forces == fresh.contacts.tangential_forces
            @test resumed.contacts.sliding == fresh.contacts.sliding
            return fresh, resumed
        end
        bitwise_restart("frictionless")
        bitwise_restart("friction"; friction = CundallStrack(friction_coefficient = 0.3))
        # saving does not change the trajectory (design §6): a run that writes restart
        # files lands on the same packing as one that does not
        plain = pack(particles_count = 64)
        saved = mktempdir() do directory
            pack(particles_count = 64,
                 restart_file = RestartFile(joinpath(directory, "saved.h5"); every = 3000))
        end
        @test saved.positions == plain.positions
        @test saved.pressure == plain.pressure
        # the rattlers file and gzip compression
        marked = joinpath(directory, "marked.h5")
        write_packing(marked, p; rattlers_file = true, compression = (:gzip, 4))
        @test isfile(SoftPack.second_path(marked))
        # wall-clock intervals are Dates.Periods (§6, §11)
        clock = SoftPack.Schedule(Millisecond(100), time(), 0)
        @test clock.next_step == typemax(Int) && isfinite(clock.next_time)
        clocked = pack(particles_count = 32, steps_max = 200_000,
                       snapshots = Snapshots(every = Millisecond(20)),
                       restart_file = RestartFile(joinpath(directory, "clock.h5");
                                                  every = Millisecond(20)))
        @test !isempty(clocked.control.snapshot_frames)
        @test isfile(joinpath(directory, "clock.h5"))
        snap = joinpath(directory, "snapshots.h5")
        p4 = pack(particles_count = 32, snapshots = Snapshots(every = 2000),
                  steps_max = 200_000)
        write_packing(snap, p4)
        h5open(snap, "r") do f
            @test haskey(f, "snapshots/positions")
            @test size(read(f["snapshots/positions"]), 2) == 32
        end
        if Sys.which("ffmpeg") !== nothing
            movie = joinpath(directory, "movie.mp4")
            pack(particles_count = 32, movie = Movie(movie; every = 2000, size = 200),
                 steps_max = 200_000)
            @test isfile(movie) && filesize(movie) > 1000
            # the flat shading is a per-movie option, and it reaches the encoder
            flat_movie = joinpath(directory, "flat.mp4")
            pack(particles_count = 32,
                 movie = Movie(flat_movie; every = 2000, size = 200, shading = :flat),
                 steps_max = 200_000)
            @test isfile(flat_movie) && filesize(flat_movie) > 1000
            @test filesize(flat_movie) != filesize(movie)
        end
    end
end

@testset "rotation markers" begin
    p = pack(particles_count = 32)
    mktempdir() do directory
        plain = joinpath(directory, "plain.ppm")
        SoftPack.render_packing(plain, p; size = 120)
        auto = joinpath(directory, "auto.ppm")
        SoftPack.render_packing(auto, p; size = 120)
        @test read(plain) == read(auto)       # frictionless: the default draws no markers
        marked = joinpath(directory, "marked.ppm")
        SoftPack.render_packing(marked, p; size = 120, markers = true)
        @test read(marked) != read(plain)
        f = pack(particles_count = 32,
                 friction = CundallStrack(friction_coefficient = 0.3))
        on = joinpath(directory, "friction.ppm")
        SoftPack.render_packing(on, f; size = 120)
        off = joinpath(directory, "friction_off.ppm")
        SoftPack.render_packing(off, f; size = 120, markers = false)
        @test read(on) != read(off)           # friction: the default draws them
    end
    # the movie setting carries the shading, and an old restart file without the key
    # still reads back the default
    @test Movie("m.mp4"; every = 10).shading == :ball
    @test Movie("m.mp4"; every = 10, shading = :flat).shading == :flat
    @test SoftPack.movie_from_dict(
        Dict("path" => "m.mp4", "every" => 10, "size" => 640, "fps" => 25)).shading == :ball
    @test SoftPack.movie_from_dict(
        Dict("path" => "m.mp4", "every" => 10, "size" => 640, "fps" => 25,
             "shading" => "flat")).shading == :flat
    p.system.rotations[1] = SVector(0.0)
    @test SoftPack.marker_direction(p.system, 1) == (1.0, 0.0, 1.0)
    p.system.rotations[1] = SVector(pi / 2)
    d = SoftPack.marker_direction(p.system, 1)
    @test abs(d[1]) < 1e-12 && d[2] ≈ 1.0 && d[3] == 1.0
    q = pack(dimension = 3, particles_count = 64)
    q.system.rotations[1] = SVector(0.0, 0.0, pi / 2)   # turn about the view axis
    d = SoftPack.marker_direction(q.system, 1)
    @test abs(d[1]) < 1e-12 && d[2] ≈ 1.0 && d[3] ≈ 1.0
    q.system.rotations[1] = SVector(0.0, pi / 2, 0.0)   # x diameter points at the camera
    @test SoftPack.marker_direction(q.system, 1)[3] < 0.1
    # a margin widens the frame (for a rotated view) and turns the wrap off
    mktempdir() do directory
        tight = joinpath(directory, "tight.ppm")
        wide = joinpath(directory, "wide.ppm")
        SoftPack.render_packing(tight, p; size = 80)
        SoftPack.render_packing(wide, p; size = 80, margin = 0.5)
        @test read(tight) != read(wide)
        walled = pack(particles_count = 32, boundary = Walls())
        SoftPack.render_packing(joinpath(directory, "walled.ppm"), walled; size = 80,
                                margin = 0.3)   # the border follows the box, not the frame
        @test isfile(joinpath(directory, "walled.ppm"))
        # the shading and the background are part of the image, and both are keyword-set
        flat = joinpath(directory, "flat.ppm")
        SoftPack.render_packing(flat, p; size = 80, shading = :flat)
        @test read(flat) != read(tight)
        dark = joinpath(directory, "dark.ppm")
        SoftPack.render_packing(dark, p; size = 80, background = (0, 0, 0))
        @test read(dark) != read(tight)
        @test_throws ArgumentError SoftPack.render_packing(
            joinpath(directory, "bad.ppm"), p; size = 80, shading = :glossy)
        # the rim is anti-aliased: the flat frame holds intermediate colors the fill
        # and the background alone cannot produce
        header = length("P6\n80 80\n255\n")
        bytes = read(flat)[(header + 1):end]
        colors = Set(Tuple(bytes[3i - 2:3i]) for i in 1:div(length(bytes), 3))
        @test length(colors) > 8             # far more than the two fills plus white
    end
end

@testset "particle colors by diameter" begin
    species(d) = SoftPack.particle_colors(d, :species)
    luminance(c) = 0.299 * c[1] + 0.587 * c[2] + 0.114 * c[3]

    # :species keeps exactly the old rule, the split at 0.9 of the largest diameter,
    # including a diameter that sits on the split
    d = [1.0, 0.9, 0.89, 0.5, 1.4, 1.26, 1.2599]
    @test species(d) == [x >= 0.9 * maximum(d) ? SoftPack.LARGE_COLOR : SoftPack.SMALL_COLOR
                         for x in d]
    @test SoftPack.diameter_classes(d) == 7
    @test SoftPack.diameter_classes([1.0, 1.4, 1.0]) == 2
    @test SoftPack.diameter_classes([1.0, 1.0]) == 1

    # :auto is the two colors while there are at most two distinct diameters
    two = [1.0, 1.4, 1.0, 1.4]
    @test SoftPack.particle_colors(two, :auto) == species(two)
    mixed = [0.8, 1.0, 1.2, 1.0]                       # three diameters: the scale
    @test SoftPack.particle_colors(mixed, :auto) == SoftPack.particle_colors(mixed, :diameter)
    @test length(unique(SoftPack.particle_colors(mixed, :diameter))) == 3

    # one diameter: one color, the middle of the scale, and no division by zero
    one = fill(1.0, 4)
    @test length(unique(SoftPack.particle_colors(one, :auto))) == 1
    @test length(unique(SoftPack.particle_colors(one, :diameter))) == 1
    @test SoftPack.particle_colors(one, :diameter)[1] == SoftPack.viridis_color(0.5)
    @test length(SoftPack.particle_colors([1.0], :diameter)) == 1      # one particle
    @test isempty(SoftPack.particle_colors(Float64[], :auto))

    # the scale is ordered by diameter: a larger particle is never darker
    spread = [1.0 - 0.2 + 0.4 * k / 63 for k in 0:63]
    gain = SoftPack.particle_colors(spread, :diameter)
    @test length(unique(gain)) == length(unique(spread))
    # brighter means larger: the scale is ordered, and 8-bit rounding moves a step by
    # less than one unit of luminance
    @test all(diff([luminance(c) for c in gain]) .>= -1)
    @test luminance(gain[end]) - luminance(gain[1]) > 100
    # a tiny spread still resolves, and the widest legal spread stays in range
    tiny = [1.0, 1.0 + 1e-6, 1.0 + 2e-6]
    @test length(unique(SoftPack.particle_colors(tiny, :diameter))) >= 2
    wide = [0.01, 1.0, 1.99]
    @test all(c -> all(v -> 0 <= v <= 255, c), SoftPack.particle_colors(wide, :diameter))
    @test SoftPack.viridis_color(-1.0) == SoftPack.viridis_color(0.0)
    @test SoftPack.viridis_color(2.0) == SoftPack.viridis_color(1.0)

    # a real polydisperse packing: one color per diameter, ordered by size, and the
    # rendered frame holds far more than two fills
    poly = pack(particles_count = 64, steps_max = 200_000,
                particles_size_distribution = UniformPolydisperse(spread = 0.2))
    diameters = poly.system.diameters
    colors = SoftPack.particle_colors(diameters, :auto)
    @test length(unique(diameters)) > 8
    # the scale is 8 bits per channel, so diameters closer than one step of the scale can
    # share a color; the ordering below is what has to hold exactly
    @test length(unique(colors)) > 0.9 * length(unique(diameters))
    order = sortperm(diameters)
    ranked = [luminance(colors[i]) for i in order]
    position = (diameters[order] .- minimum(diameters)) ./
               (maximum(diameters) - minimum(diameters))
    @test colors[order] == [SoftPack.viridis_color(x) for x in position]   # ordered by size
    @test all(diff(ranked) .>= -1)
    @test ranked[end] - ranked[1] > 100
    mktempdir() do directory
        flat = joinpath(directory, "poly.ppm")
        SoftPack.render_packing(flat, poly; size = 160, shading = :flat)
        header = length("P6\n160 160\n255\n")
        bytes = read(flat)[(header + 1):end]
        fills = Set(Tuple(bytes[3i - 2:3i]) for i in 1:div(length(bytes), 3))
        @test length(fills) > 30

        # a still and a movie frame of the same state are colored the same way
        frame = joinpath(directory, "frame.ppm")
        SoftPack.render_frame!(frame, poly.system, 160; shading = :flat)
        @test read(frame) == read(flat)
        forced = joinpath(directory, "poly_species.ppm")
        SoftPack.render_packing(forced, poly; size = 160, shading = :flat,
                                particles_color = :species)
        @test read(forced) != read(flat)
        # a bidisperse packing is unchanged by the new option
        bi = pack(particles_count = 32)
        plain = joinpath(directory, "bi.ppm")
        auto = joinpath(directory, "bi_auto.ppm")
        SoftPack.render_packing(plain, bi; size = 120, particles_color = :species)
        SoftPack.render_packing(auto, bi; size = 120)
        @test read(plain) == read(auto)
        # 3D with the depth fade, walls and a dark background all still render
        three_d = pack(dimension = 3, particles_count = 64, steps_max = 200_000,
                       particles_size_distribution = UniformPolydisperse(spread = 0.2))
        @test isfile(joinpath(directory, "3d.ppm")) == false
        SoftPack.render_packing(joinpath(directory, "3d.ppm"), three_d; size = 80)
        @test isfile(joinpath(directory, "3d.ppm"))
        walled = pack(particles_count = 32, boundary = Walls(), steps_max = 200_000,
                      particles_size_distribution = UniformPolydisperse(spread = 0.05))
        SoftPack.render_packing(joinpath(directory, "walled.ppm"), walled; size = 80,
                                background = (0, 0, 0))
        @test isfile(joinpath(directory, "walled.ppm"))
        # a bad value is rejected at the frame and at the movie setting
        @test_throws ArgumentError SoftPack.render_packing(
            joinpath(directory, "bad.ppm"), poly; size = 80, particles_color = :rainbow)
        @test_throws ArgumentError pack(
            particles_count = 8, steps_max = 1000,
            movie = Movie("m.mp4"; every = 10, particles_color = :rainbow))
    end

    # the Movie field carries the choice, and a restart file without the key reads back
    # the default the way the shading key does
    @test Movie("m.mp4"; every = 10).particles_color == :auto
    @test Movie("m.mp4"; every = 10, particles_color = :diameter).particles_color == :diameter
    @test Movie("m.mp4", 10, 640, 25, :flat).particles_color == :auto
    @test SoftPack.movie_from_dict(
        Dict("path" => "m.mp4", "every" => 10, "size" => 640, "fps" => 25)).particles_color == :auto
    @test SoftPack.movie_from_dict(
        Dict("path" => "m.mp4", "every" => 10, "size" => 640, "fps" => 25,
             "particles_color" => "diameter")).particles_color == :diameter
    round_trip = SoftPack.setting_dict(
        PackParams(movie = Movie("m.mp4"; every = 10, particles_color = :diameter)))
    @test SoftPack.movie_from_dict(round_trip["movie"]).particles_color == :diameter

    # the option reaches the encoder, so the frames of a movie are colored by size
    if Sys.which("ffmpeg") !== nothing
        mktempdir() do directory
            path = joinpath(directory, "poly.mp4")
            pack(particles_count = 24, steps_max = 60_000,
                 particles_size_distribution = UniformPolydisperse(spread = 0.2),
                 movie = Movie(path; every = 3000, size = 120, particles_color = :diameter))
            @test isfile(path) && filesize(path) > 1000
        end
    end
end

@testset "unreachable target pressure (§2)" begin
    # A packing fraction of 1 is the dense limit: a target that needs the particles to
    # overlap more than their diameter ends with converged = false on the last accepted
    # state, not with a phi > 1 packing and not with the neighbor list's guard error.
    p = @test_logs (:warn, r"more than their diameter") (:warn, r"did not converge") match_mode = :any pack(
        particles_count = 32, target = Pressure(1.0), steps_max = 200_000,
        convergence = RelativeForce(tolerance = 1e-3))
    @test !p.converged
    @test p.stop_reason === :packing_fraction_max
    @test 0 < p.packing_fraction < 1
    @test all(isfinite, p.positions)
    # a large strain step must be rejected and halved, not end the run on the start state
    q = pack(particles_count = 32, target = Pressure(1e-3),
             convergence = RelativeForce(tolerance = 1e-3), pressure_tolerance = 0.05,
             protocol = IsotropicCompression(strain_step = 0.5), steps_max = 200_000)
    @test q.converged
    @test q.packing_fraction > 0.8
end

@testset "rattler rule survives a restart file (§6, §9)" begin
    @test SoftPack.rattlers_from_dict(SoftPack.rattlers_dict(TwoContact())) isa TwoContact
    @test SoftPack.rattlers_from_dict(SoftPack.rattlers_dict(ContactCount())) == ContactCount()
    force_floor = SoftPack.rattlers_from_dict(SoftPack.rattlers_dict(ForceFloor(floor = 1e-3,
                                                                                cone_test = false)))
    @test force_floor isa ForceFloor && force_floor.floor == 1e-3 && !force_floor.cone_test
    unresolved = SoftPack.rattlers_from_dict(SoftPack.rattlers_dict(Unresolved(floor = 2e-4)))
    @test unresolved isa Unresolved && unresolved.floor == 2e-4
    # a user function is refused on restart, not silently dropped
    @test_throws ArgumentError SoftPack.rattlers_from_dict("custom")
    mktempdir() do directory
        path = joinpath(directory, "two-contact.h5")
        p = pack(particles_count = 32, rattlers = TwoContact(), steps_max = 2_000_000)
        write_packing(path, p)
        @test isfile(path)
        q = pack(restart_packing = path, steps_max = 200_000)
        @test q.settings.rattlers isa TwoContact
    end
    # every keyword of RestartTest survives the settings round trip
    restart_test = SoftPack.convergence_from_dict(SoftPack.convergence_dict(
        RestartTest(watch = 10, growth = 5.0, energy_tolerance = 1e-6)))
    @test restart_test isa RestartTest
    @test restart_test.watch == 10 && restart_test.growth == 5.0 &&
          restart_test.energy_tolerance == 1e-6
    # FIRE's displacement_max is part of the settings, not a build-time constant
    fire = SoftPack.algorithm_from_dict(SoftPack.setting_dict(FIRE(displacement_max = 0.7)))
    @test fire isa FIRE && fire.displacement_max == 0.7
    # ... and all three survive an actual restart file, not only the dict helper
    mktempdir() do directory
        path = joinpath(directory, "nondefault.h5")
        first_run = pack(particles_count = 32, steps_max = 500,
                         rattlers = ForceFloor(floor = 1e-3),
                         convergence = RestartTest(watch = 10, growth = 5.0,
                                                   energy_tolerance = 1e-6),
                         algorithm = FIRE(displacement_max = 0.5),
                         restart_file = RestartFile(path; every = 250))
        @test !first_run.converged
        continued = pack(restart_packing = path, steps_max = 1000)
        @test continued.settings.rattlers isa ForceFloor
        @test continued.settings.rattlers.floor == 1e-3
        @test continued.settings.convergence.watch == 10
        @test continued.settings.convergence.growth == 5.0
        @test continued.settings.convergence.energy_tolerance == 1e-6
        @test continued.settings.algorithm.displacement_max == 0.5
    end
end

@testset "a restart given as PackParams checks its settings as keywords do (§6)" begin
    mktempdir() do directory
        path = joinpath(directory, "saved.h5")
        p = pack(particles_count = 32, seed = 7, steps_max = 2_000_000)
        write_packing(path, p)
        # a run-control setting in the PackParams is applied, as a keyword is
        continued = pack(PackParams(restart_packing = path, steps_max = 200_000))
        @test continued.settings.steps_max == 200_000
        # a setting that may not change is refused, from keywords and from a PackParams alike
        @test_throws ArgumentError pack(restart_packing = path, seed = 3)
        @test_throws ArgumentError pack(PackParams(restart_packing = path, seed = 3))
        @test_throws ArgumentError pack(PackParams(restart_packing = path, particles_count = 64))
        # a value typed at its default is still refused, and the message names both values
        err = try
            pack(PackParams(restart_packing = path, seed = 1))
            nothing
        catch e
            e
        end
        @test err isa ArgumentError
        @test err isa ArgumentError && occursin("seed = 1", sprint(showerror, err)) &&
              occursin("seed = 7", sprint(showerror, err))
        # a run-control setting typed at its default is applied
        @test pack(PackParams(restart_packing = path, steps_max = 10^7)).settings.steps_max == 10^7
        # with only the path set, the file's own settings are used
        @test pack(PackParams(restart_packing = path)).settings.seed == p.settings.seed
        # the keyword form names the stored value too
        kw_err = try
            pack(restart_packing = path, seed = 1)
            nothing
        catch e
            e
        end
        @test kw_err isa ArgumentError && occursin("seed = 7", sprint(showerror, kw_err))
        # the record stays off the file and off a settings value read back from it
        @test !occursin("given", SoftPack.settings_toml(PackParams(seed = 3)))
        @test SoftPack.params_from_dict(TOML.parse(SoftPack.settings_toml(PackParams(seed = 3)))).given == ()
        # an unknown name is refused with an ArgumentError
        @test_throws ArgumentError PackParams(bogus = 1)
        # every setting typed at its default: run-control ones apply, the others are refused
        for name in SoftPack.SETTING_NAMES
            name === :restart_packing && continue
            kw = NamedTuple{(:restart_packing, name)}((path, SoftPack.PACK_PARAMS_DEFAULTS[name]))
            if name in SoftPack.RESTART_MUTABLE
                @test pack(PackParams(; kw...)) isa Packing
            else
                caught = try
                    pack(PackParams(; kw...))
                    nothing
                catch err
                    err
                end
                @test caught isa ArgumentError &&
                      occursin("You requested a restart with $(name) = ", sprint(showerror, caught))
            end
        end
    end
end

@testset "every serializable setting survives the restart round trip (§6)" begin
    # One value of every type, with non-default numbers, through settings_toml and back.
    original = PackParams(
        dimension = 3, particles_count = 37,
        particles_size_distribution = UniformPolydisperse(diameter_mean = 1.2, spread = 0.3),
        particles_diameters = nothing,
        contact = Hertzian(stiffness = 0.7),
        friction = Mindlin(friction_coefficient = 0.4, poisson_ratio = 0.2),
        mass = Density(density = 2.5), target = Pressure(2e-3),
        boundary = Walls(friction = false),
        initial_state = Dilute(packing_fraction = 0.17),
        protocol = IsotropicCompression(strain_step = 7e-3),
        convergence = RestartTest(watch = 13, growth = 4.2, energy_tolerance = 3e-7),
        pressure_tolerance = 0.03, steps_max = 12345, failure_action = :error,
        restart_packing = nothing,
        restart_file = RestartFile("restart.h5"; every = 17),
        algorithm = FIRE(timestep_max = 7.0, timestep_min = 0.03, delay = 9,
                         timestep_grow = 1.2, timestep_shrink = 0.4,
                         mixing_coefficient = 0.15, mixing_shrink = 0.97,
                         uphill_max = 40, inertia_correction = false,
                         delay_initial = false, displacement_max = 0.42,
                         damping = ViscousRate(normal = 0.3, tangential = 0.4),
                         drag = StokesDrag(velocity = 0.8, spin = 0.2,
                                           during = :compression)),
        timestep = CollisionTime(fraction = 0.03),
        rattlers = ForceFloor(floor = 2e-3, cone_test = false), seed = 99,
        snapshots = Snapshots(every = 23),
        movie = Movie("movie.gif"; every = 29, size = 120, fps = 7, shading = :flat))
    restored = SoftPack.params_from_dict(TOML.parse(SoftPack.settings_toml(original)))
    function same_setting(a, b)
        typeof(a) === typeof(b) || return false
        (a === nothing || a isa Number || a isa String || a isa Symbol || a isa Bool) &&
            return a == b
        a isa AbstractVector && return length(a) == length(b) &&
            all(same_setting(a[i], b[i]) for i in eachindex(a))
        return all(same_setting(getfield(a, f), getfield(b, f))
                   for f in fieldnames(typeof(a)))
    end
    for field in SoftPack.SETTING_NAMES
        @test same_setting(getfield(original, field), getfield(restored, field))
    end
end

@testset "failure handling (§6)" begin
    p = @test_logs (:warn, r"did not converge") pack(steps_max = 500)
    @test !p.converged && p.stop_reason === :steps_max && p.steps == 500
    error_thrown = try
        pack(steps_max = 500, failure_action = :error)
        nothing
    catch e
        e
    end
    @test error_thrown isa PackingError
    @test error_thrown.packing isa Packing && !error_thrown.packing.converged
end

@testset "refused settings are named" begin
    @test_throws ArgumentError pack(friction = 0.5)
    @test_throws ArgumentError pack(contact = Hookean(), friction = Mindlin())
    @test_throws ArgumentError pack(algorithm = DampedDynamics(integrator = :rk4))
    @test_throws ArgumentError pack(algorithm = DampedDynamics(
        damping = ContactDamping(coulomb_limit = :total)))
    @test_throws ArgumentError pack(convergence = :not_a_test)
    @test_throws ArgumentError pack(dimension = 4)
    @test_throws ArgumentError pack(particles_count = 1)
    @test_throws ArgumentError pack(failure_action = :ignore)
    @test_throws ArgumentError pack(restart_packing = joinpath(tempdir(), "missing.h5"))
    # a zero interval would record a frame every step and exhaust memory
    @test_throws ArgumentError pack(snapshots = Snapshots(every = 0))
    @test_throws ArgumentError pack(movie = Movie("m.mp4"; every = 0))
    @test_throws ArgumentError pack(movie = Movie("m.mp4"; every = 10, size = 0))
    @test_throws ArgumentError pack(movie = Movie("m.mp4"; every = 10, shading = :glossy))
    @test_throws ArgumentError pack(restart_file = RestartFile("r.h5"; every = Millisecond(0)))
end

@testset "Float64 floor warning (design §5)" begin
    d = SoftPack.draw_diameters(Bidisperse(), 256, nothing)
    @test_logs (:warn, r"force tolerance is probably out of reach") SoftPack.float64_floor_warning(
        PackParams(target = Pressure(1e-7)), d, 1.0)
    @test_logs (:warn, r"force floor is probably out of reach") SoftPack.float64_floor_warning(
        PackParams(target = Pressure(1e-6)), d, 1.0)
    @test_logs SoftPack.float64_floor_warning(PackParams(), d, 1.0)
    @test_logs SoftPack.float64_floor_warning(PackParams(target = Pressure(1e-5)), d, 1.0)
    # the warning reads the force tolerance the test applies, not its `tolerance` field
    energy = KineticEnergy(tolerance = 1e-20)   # a kinetic energy, not a force
    @test SoftPack.force_tolerance(energy) == SoftPack.REST_FORCE_TOLERANCE == RelativeForce().tolerance
    @test SoftPack.force_tolerance(RestartTest()) == SoftPack.REST_FORCE_TOLERANCE
    @test SoftPack.force_tolerance(RelativeForce(tolerance = 1e-6)) == 1e-6
    @test SoftPack.force_tolerance(LeidenAcceleration()) === nothing
    @test SoftPack.force_tolerance(state -> true) === nothing
    @test_logs SoftPack.float64_floor_warning(PackParams(convergence = energy), d, 1.0)   # was a false warning
    @test_logs (:warn, r"force tolerance is probably out of reach") SoftPack.float64_floor_warning(
        PackParams(target = Pressure(1e-7), convergence = KineticEnergy()), d, 1.0)   # its 1e-8 force test is out of reach
    @test_logs (:warn, r"force tolerance is probably out of reach") SoftPack.float64_floor_warning(
        PackParams(target = Pressure(1e-7), convergence = RestartTest()), d, 1.0)     # was never checked
    # the Leiden threshold is absolute, tolerance * k * d_ref
    @test_logs SoftPack.float64_floor_warning(PackParams(convergence = LeidenAcceleration()), d, 1.0)
    @test_logs SoftPack.float64_floor_warning(
        PackParams(target = Pressure(1e-7), convergence = LeidenAcceleration()), d, 1.0)   # was a false warning
    @test_logs (:warn, r"acceleration tolerance is probably out of reach") SoftPack.float64_floor_warning(
        PackParams(convergence = LeidenAcceleration(tolerance = 1e-15)), d, 1.0)
end


@testset "write_lammps (§11)" begin
    p = pack(particles_count = 32, steps_max = 50_000)
    mktempdir() do directory
        path = joinpath(directory, "packing.lammps")
        write_lammps(path, p)
        lines = readlines(path)
        @test startswith(lines[1], "# SoftPack")
        @test any(startswith(l, "# pair_coeff 1 1 hooke") for l in lines)
        @test (" " * string(length(p.diameters)) * " atoms") in lines
        @test (" " * string(length(unique(p.diameters))) * " atom types") in lines
        header = findfirst(==("Atoms # sphere"), lines)
        @test header !== nothing
        # id, type, diameter, density, x, y, z and three integer image flags
        entry = split(lines[header + 2])
        @test length(entry) == 10
        @test parse(Int, entry[1]) == 1
        @test parse(Int, entry[2]) == 1
        @test parse(Float64, entry[3]) == p.diameters[1]
        @test_throws ArgumentError write_lammps(path, p)
        write_lammps(path, p; overwrite = true)
        # 2D: the box spans unit thickness in z and every particle sits at z = 0
        flat = pack(dimension = 2, particles_count = 16, steps_max = 20_000)
        write_lammps(path, flat; overwrite = true)
        flat_lines = readlines(path)
        @test any(contains(l, " -0.5 0.5 zlo zhi") for l in flat_lines)
    end
end

@testset "threads (§7)" begin
    pool = Threads.nthreads()
    serial = pack(particles_count = 64, threads = 1)
    @test serial.settings.threads == 1
    @test serial.positions == pack(particles_count = 64).positions   # serial is the default
    # how a setting turns into a count: the value decides, not its type -- a whole value
    # is a count (0 is every thread Julia has) and a fractional part is a share of the
    # pool, and a count above the pool is clamped to the pool
    @test available_threads() == pool
    @test effective_threads(0) == pool
    @test effective_threads(1) == 1
    @test effective_threads(10 * pool) == pool
    @test effective_threads(0.5) == clamp(round(Int, 0.5 * pool), 1, pool)
    # 1 and 1.0 mean the same thing, and so do 0 and 0.0: the type never picks the reading
    @test effective_threads(1.0) == 1
    @test effective_threads(0.0) == pool
    @test effective_threads(2.0) == min(2, pool)
    @test effective_threads(4.0) == min(4, pool)
    @test effective_threads(10.0 * pool) == pool
    @test_throws ArgumentError pack(threads = -1, particles_count = 8, steps_max = 1)
    @test_throws ArgumentError pack(threads = -1.0, particles_count = 8, steps_max = 1)
    # a share small enough to round to nothing still runs one thread
    @test effective_threads(0.5e-3) == 1
    @test_throws ArgumentError pack(threads = -0.5, particles_count = 8, steps_max = 1)
    # the resolver refuses a negative setting on its own, not only through pack()
    @test_throws ArgumentError effective_threads(-1)
    @test_throws ArgumentError effective_threads(-0.5)
    # one or more is a count, rounded to the nearest whole number, ties to even, and then
    # clamped to the pool (this test runs with --threads=2, so 2.7 resolves to 2 here)
    @test effective_threads(1.2) == 1
    @test effective_threads(1.5) == min(2, pool)
    @test effective_threads(2.5) == min(2, pool)
    @test effective_threads(2.7) == min(3, pool)
    @test effective_threads(10.4 * pool) == pool
    # 1.0 is one thread, so it is the same run as the default
    @test pack(particles_count = 64, threads = 1.0).positions == serial.positions
    # asking for everything is the same run as asking for the pool count
    @test pack(particles_count = 64, threads = 0).positions ==
          pack(particles_count = 64, threads = pool).positions
    if pool > 1
        threaded = pack(particles_count = 64, threads = 2)
        repeat = pack(particles_count = 64, threads = 2)
        # reproducible at a fixed thread count, and a real packing
        @test threaded.positions == repeat.positions
        @test threaded.converged
        @test threaded.packing_fraction > 0.7
        @test threaded.contact_number > 3.5
        # a restart reuses the count the run was made with, even when the setting was a
        # fraction that would resolve differently on another machine
        mktempdir() do directory
            path = joinpath(directory, "threads.h5")
            first_run = pack(particles_count = 64, threads = 0.5, steps_max = 10_000)
            write_packing(path, first_run)
            resumed = pack(restart_packing = path, steps_max = 2_000_000)
            @test resumed.converged == (pack(particles_count = 64,
                                             threads = effective_threads(0.5)).converged)
            @test first_run.settings.threads == 0.5
        end
    end
end

@testset "the figure writer (§11)" begin
    runs = SoftPack.tex_runs(raw"$P\,d^{2-D}/k$")
    @test first(runs).text == "P" && first(runs).style === :italic
    @test any(r -> r.shift == 1 && r.scale < 1, runs)              # the exponent
    @test any(r -> r.text == "\u2212", runs)                       # the math minus
    @test SoftPack.tick_label(1e-5, :log) == "\$10^{-5}\$"
    @test SoftPack.tick_label(12000.0, :linear) == "\$1.2\\times10^{4}\$"
    @test SoftPack.tick_label(4.0, :linear) == "4"
    linear_ticks = SoftPack.ticks_for(:linear, (0.0, 1.0), 5)
    @test length(linear_ticks) >= 4
    @test issorted(linear_ticks)
    @test first(linear_ticks) >= 0.0 && last(linear_ticks) <= 1.0 + 1e-12
    log_ticks = SoftPack.ticks_for(:log, (1e-3, 1e0), 4)
    @test length(log_ticks) == 4
    @test all(isapprox.(log_ticks, [1e-3, 1e-2, 1e-1, 1.0]; rtol = 1e-12))
    mktempdir() do directory
        fig = figure(width = 240, height = 140)
        ax = axis!(fig, 0.2, 0.2, 0.7, 0.6; xlim = (0.0, 1.0), ylim = (1e-6, 1.0),
                   yscale = :log, xlabel = raw"step", ylabel = raw"$P\,d^{2-D}/k$")
        lines!(ax, [0.0, 0.5, 1.0], [1e-6, 1e-3, 1.0]; color = :blue, label = raw"$P$")
        legend!(ax)
        path = joinpath(directory, "figure.svg")
        save(fig, path)
        text = read(path, String)
        @test startswith(text, "<?xml")
        @test occursin("<polyline", text)
        @test occursin("<tspan", text)
        # the file is ASCII: every symbol is a numeric entity, so no literal Unicode math
        @test all(c -> Int(c) < 0x80, text)
        # a zero on a log axis cannot be placed, and must not corrupt the polyline
        ax2 = axis!(fig, 0.2, 0.2, 0.7, 0.6; xlim = (0.0, 1.0), ylim = (1e-6, 1.0),
                    yscale = :log)
        lines!(ax2, [0.0, 0.5, 1.0], [1e-6, 0.0, 1.0])
        save(fig, path)
        @test !occursin("Inf", read(path, String))
    end
end

@testset "a renderer ring (§11)" begin
    packing = pack(particles_count = 32, steps_max = 400, seed = 1)
    mktempdir() do directory
        plain = joinpath(directory, "plain.ppm")
        ringed = joinpath(directory, "ringed.ppm")
        SoftPack.render_packing(plain, packing; size = 120)
        SoftPack.render_packing(ringed, packing; size = 120, rings = [1])
        @test read(plain) != read(ringed)
        header = String(read(plain)[1:15])
        @test startswith(header, "P6")
    end
end

@testset "the run trace (§11)" begin
    packing = pack(particles_count = 32, steps_max = 600, seed = 1)
    t = packing.trace
    @test !isempty(t)
    @test issorted(t.steps)
    @test last(t.steps) <= packing.steps
    @test all(isfinite, t.pressure)
    @test all(isfinite, t.fraction)
    @test length(t.pressure) == length(t.steps) == length(t.residual) ==
          length(t.energy) == length(t.fraction)
    # the sample interval halves the buffer in place, so the steps stay increasing
    @test t.every >= 1
end

@testset "the trace ends at the stop step, on the sampling interval or not (§11)" begin
    # 601 and 1003 are not multiples of the 20-step interval: before the fix the last sample was
    # 600 and 1000, so the trace did not show the state the run returned.
    for steps_max in (601, 1003)
        packing = pack(particles_count = 32, steps_max = steps_max, seed = 1)
        @test packing.steps == steps_max
        @test last(packing.trace.steps) == packing.steps
        @test issorted(packing.trace.steps)
        @test allunique(packing.trace.steps)
    end
end

@testset "walls with friction, and the damped FIRE paths (§7, §9)" begin
    # Wall friction runs only when the walls and the particles are both frictional; no other test
    # combines them, so the wall tangential spring was never executed.
    walls_frictional = pack(particles_count = 32, boundary = Walls(),
                            friction = CundallStrack(friction_coefficient = 0.3),
                            steps_max = 100_000, seed = 3)
    walls_smooth = pack(particles_count = 32, boundary = Walls(friction = false),
                        steps_max = 100_000, seed = 3)
    @test isfinite(walls_frictional.packing_fraction)
    @test walls_frictional.packing_fraction > 0.5
    @test walls_frictional.packing_fraction != walls_smooth.packing_fraction

    # Damped FIRE clamps its step to the stable step of the stiffest contact and records that in a
    # warning. The default timestep_max = 10 never reaches the limit, so the ceiling is raised here.
    capped = @test_logs (:warn, r"with damping the step is capped") match_mode = :any pack(
        particles_count = 32,
        algorithm = FIRE(timestep_max = 1000.0, damping = ViscousRate(normal = 0.3, tangential = 0.4)),
        steps_max = 3_000, seed = 3)
    @test isfinite(capped.packing_fraction)

    # RelativeVelocityDamping (one dashpot on the centers' relative velocity) runs end to end.
    relative = pack(particles_count = 32,
                    algorithm = FIRE(damping = RelativeVelocityDamping(rate = 0.5)),
                    steps_max = 50_000, seed = 3)
    @test isfinite(relative.packing_fraction)
    @test relative.packing_fraction > 0.5
end

@testset "the force residual, the Walls argument and the damped stable step (§5, §8, §11, §12)" begin
    # force_residual divides by the scale the convergence test uses, as the trace does (§11).
    dilute = @test_logs (:warn, r"did not converge") match_mode = :any pack(
        particles_count = 16, initial_state = Dilute(packing_fraction = 0.2), steps_max = 20, seed = 1)
    @test isfinite(dilute.force_residual)
    short = @test_logs (:warn, r"did not converge") match_mode = :any pack(
        particles_count = 32, steps_max = 2000, seed = 3)
    @test short.force_residual == last(short.trace.residual)

    @test_throws ArgumentError Walls(friction = "yes")
    @test Walls().friction && !Walls(friction = false).friction

    # The lagged integrator's stable step shrinks with a large viscous rate, so the time step is
    # above it and the run-time check warns. (The centered form does not shrink with damping.)
    lagged = @test_logs (:warn, r"exceeds the stable step") match_mode = :any pack(
        particles_count = 16,
        algorithm = DampedDynamics(integrator = :lagged_velocity_verlet,
                                   damping = ViscousRate(normal = 1.0e3, tangential = 1.0e3)),
        steps_max = 300, seed = 3)
    @test lagged.steps == 300
end

@testset "packing display and accessors (§9)" begin
    packing = pack(particles_count = 16, steps_max = 2000, seed = 2)
    @test ndims(packing) == 2
    @test SoftPack.rotation_ndims(packing) == 1
    @test is_converged(packing) == packing.converged
    @test run_state(packing) isa RunState
    @test mean_normal_force(packing) >= 0
    compact = sprint(show, packing)
    @test startswith(compact, "Packing{2}(16 particles")
    text = sprint(show, MIME"text/plain"(), packing)
    @test occursin("force residual", text) && occursin("contact number", text)
    @test occursin("max(<f_n>, floor)", text)
    @test sprint(showerror, PackingError("bad packing", packing)) == "bad packing"
end

@testset "every plot primitive draws and saves an SVG (reference/figures)" begin
    fig = figure(width = 400, height = 300)
    ax = axis!(fig, 0.15, 0.15, 0.8, 0.7; xlim = (0.0, 10.0), ylim = (1e-6, 1e2), yscale = :log,
               xlabel = raw"step", ylabel = raw"$\mathrm{max}\,|F_i|$", title = raw"$P\,d^{2-D}/k$")
    lines!(ax, 1.0:10.0, 10.0 .^ (-(1.0:10.0)); color = :blue, width = 1.3, label = "decay")
    scatter!(ax, [2.0, 4.0], [1e-3, 1e-1]; color = :orange, size = 3.0, label = "points")
    band!(ax; y0 = 1e-7, y1 = 1e-5)
    text!(ax, 5.0, 1e-2, raw"$\varphi$")
    arrow!(ax, (2.0, 1e-1), (4.0, 1e-3))
    threshold!(ax, 1e-4)
    legend!(ax)
    path = joinpath(mktempdir(), "figure.svg")
    save(fig, path)
    svg = read(path, String)
    @test occursin("<svg", svg)
    @test occursin("decay", svg) && occursin("points", svg)
    @test text_width("abc") > 0
end

@testset "a checkpoint in the middle of a compression trial resumes the same run (§6, §10)" begin
    # The trial is repeated from its start, and the step count starts there too, so the resumed
    # run reports the same steps, acceptances and rejections as the uninterrupted one.
    fresh = pack(particles_count = 64, seed = 5, threads = 1, steps_max = 2_000_000)
    checkpoint = joinpath(mktempdir(), "midtrial.h5")
    pack(particles_count = 64, seed = 5, threads = 1, steps_max = 4000,
         restart_file = RestartFile(checkpoint; every = 4000))
    @test h5open(checkpoint, "r") do f
        read(attributes(f)["compression_mid_trial"])
    end
    # A resumed run keeps writing its checkpoints to the file the settings name, so the copies that
    # later calls read are taken from the mid-trial file before the first resume runs.
    snapshot = joinpath(mktempdir(), "snapshot.h5")
    cp(checkpoint, snapshot)
    legacy = joinpath(mktempdir(), "legacy.h5")
    cp(checkpoint, legacy)
    resumed = pack(restart_packing = checkpoint, steps_max = 2_000_000)
    @test resumed.steps == fresh.steps
    @test resumed.positions == fresh.positions
    @test resumed.compression_steps_accepted == fresh.compression_steps_accepted
    @test resumed.compression_steps_rejected == fresh.compression_steps_rejected
    # steps_max on a resume is a fresh budget counted from the step the restart resumes at, which
    # for a mid-trial file is the start of the interrupted trial (steps_max.md, restart_packing.md):
    # the bounded resume stops where an uninterrupted run with budget trial_start + budget stops
    trial_start = h5open(snapshot, "r") do f
        read(attributes(f)["trial_step"])
    end
    budget = 5000
    bounded = pack(restart_packing = snapshot, steps_max = budget)
    reference = pack(particles_count = 64, seed = 5, threads = 1, steps_max = trial_start + budget)
    @test !bounded.converged
    @test bounded.steps == trial_start + budget == reference.steps
    @test bounded.positions == reference.positions
    # a file without the neighbor lists (written before they were stored) is rebuilt from the
    # positions and still runs to convergence
    h5open(legacy, "r+") do f
        for group in ("state/neighbors", "state/compression/trial_neighbors")
            haskey(f, group) && delete_object(f, group)
        end
    end
    rebuilt = pack(restart_packing = legacy, steps_max = 2_000_000)
    @test rebuilt.converged
    @test all(isfinite, rebuilt.positions)
end

@testset "wall friction, a movie with no frame and the damping cap run (§7, §12)" begin
    # wall friction: a frictional wall is a contact like any other, so the run converges and
    # the packing has contacts
    walls = pack(particles_count = 32, threads = 1, seed = 4, boundary = Walls(true),
                 friction = CundallStrack(friction_coefficient = 0.3), steps_max = 60_000)
    @test walls.converged
    @test walls.contact_number > 0
    @test all(isfinite, walls.positions)
    # a movie that is asked for but never sampled says so, and the run still returns
    logs, movie_run = Test.collect_test_logs(() -> pack(particles_count = 32, threads = 1,
        seed = 4, movie = Movie(joinpath(mktempdir(), "m.mp4"); every = 10^7), steps_max = 500))
    @test movie_run.steps == 500
    @test any(l -> occursin("movie: no frame was recorded", string(l.message)), logs)
    # with a strong dashpot the FIRE step is capped by the stable step of the packing, and the cap
    # is reported
    logs, capped = Test.collect_test_logs(() -> pack(particles_count = 32, threads = 1, seed = 3,
        algorithm = FIRE(damping = ViscousRate(normal = 10.0, tangential = 10.0)), steps_max = 500))
    @test any(l -> occursin("FIRE: with damping the step is capped at", string(l.message)), logs)
    @test all(isfinite, capped.positions)
end

@testset "package hygiene (Aqua)" begin
    # method ambiguities, unbound type parameters, undefined exports, stale or unpacked
    # dependencies, and a compat bound for every dependency and extra
    Aqua.test_all(SoftPack)
end

@testset "a stiffness ratio must be :matched or a positive number (§13)" begin
    @test_throws ArgumentError pack(friction = CundallStrack(stiffness_ratio = :matched2),
                                    particles_count = 16, steps_max = 1)
    @test_throws ArgumentError pack(friction = CundallStrack(stiffness_ratio = -1.0),
                                    particles_count = 16, steps_max = 1)
    @test CundallStrack(stiffness_ratio = 0.5).stiffness_ratio == 0.5
end


end