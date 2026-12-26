# ---------------------------------------------------------------------------
#  Diameters, the reference scales, masses and moments of inertia (design §3, §4).
# ---------------------------------------------------------------------------

"""
    draw_diameters(distribution, particles_number, random_number_generator) ->
        Vector{Float64}

The diameters of `particles_number` particles. Only `UniformPolydisperse` draws random
numbers (one `rand(random_number_generator)` per particle, in index order); the other laws
are deterministic, so the random stream starts with the positions of the initial state.
"""
function draw_diameters(distribution::Bidisperse, particles_number::Int,
                        random_number_generator)
    # PROVISIONAL: N_s = round(f N) small particles, which take the first indices; no
    # random draw, so the seed's stream starts with the positions (this is how the design's
    # worked example was made, §2; the rounding rule is §3).
    particles_number_small = round(Int, distribution.fraction_small * particles_number)
    diameter_large = distribution.diameter_small * distribution.ratio_diameter
    return [index_particle <= particles_number_small ? distribution.diameter_small :
            diameter_large for index_particle in 1:particles_number]
end

draw_diameters(distribution::Monodisperse, particles_number::Int, random_number_generator) =
    fill(distribution.diameter, particles_number)

function draw_diameters(distribution::UniformPolydisperse, particles_number::Int,
                        random_number_generator)
    diameter_min = distribution.diameter_mean * (1 - distribution.spread_diameter)
    diameter_range = 2 * distribution.diameter_mean * distribution.spread_diameter
    return [diameter_min + diameter_range * rand(random_number_generator)
            for _ in 1:particles_number]
end

"""
    compute_diameter_reference(parameters, diameters) -> Float64

The reference diameter `d_ref` (design §3): the small diameter for `Bidisperse`, the
mean or only diameter for the other laws, and the mean of the list for
`particles_diameters`.
"""
function compute_diameter_reference(parameters::PackParameters, diameters::Vector{Float64})
    parameters.particles_diameters === nothing ||
        return sum_in_order(diameters) / length(diameters)
    return compute_diameter_reference(parameters.particles_size_distribution)
end
compute_diameter_reference(distribution::Bidisperse) = distribution.diameter_small
compute_diameter_reference(distribution::UniformPolydisperse) = distribution.diameter_mean
compute_diameter_reference(distribution::Monodisperse) = distribution.diameter

"""
    compute_particle_volume(diameter, dimension)

Area of a disk (2D) or volume of a sphere (3D) of the given diameter.
"""
compute_particle_volume(diameter::Real, dimension::Int) =
    dimension == 2 ? pi * diameter^2 / 4 : pi * diameter^3 / 6

"""
    compute_volume_total(diameters, dimension)

The summed particle areas (2D) or volumes (3D), added in index order.
"""
compute_volume_total(diameters::Vector{Float64}, dimension::Int) =
    sum_in_order(diameter -> compute_particle_volume(diameter, dimension), diameters)

"""
    compute_particle_masses(mass_rule, diameters, dimension) -> Vector{Float64}

`EqualMass`: the same mass for every particle. `Density`: the density times each
particle's area (2D) or volume (3D) (design §4).
"""
compute_particle_masses(mass_rule::EqualMass, diameters::Vector{Float64}, dimension::Int) =
    fill(mass_rule.mass, length(diameters))

compute_particle_masses(mass_rule::Density, diameters::Vector{Float64}, dimension::Int) =
    [mass_rule.density * compute_particle_volume(diameter, dimension)
     for diameter in diameters]

"""
    compute_mass_reference(mass_rule, masses)

The mass scale `m_ref` (design §4): the `EqualMass` value, or the mean mass with
`Density`.
"""
compute_mass_reference(mass_rule::EqualMass, masses) = mass_rule.mass
compute_mass_reference(mass_rule::Density, masses) = sum_in_order(masses) / length(masses)

"""
    compute_moment_inertia(mass, diameter, dimension)

A uniform disk or sphere has `I = kappa m R^2` with `R = d/2`, `kappa = 1/2` in 2D and
`kappa = 2/5` in 3D (design §4).
"""
compute_moment_inertia(mass::Float64, diameter::Float64, dimension::Int) =
    dimension == 2 ? mass * diameter^2 / 8 : mass * diameter^2 / 10

"""
    compute_ratio_inertia(dimension)

`m R^2 / I = 1 / kappa`: 2 in 2D (disks) and 5/2 in 3D (spheres) (design §4).
"""
compute_ratio_inertia(dimension::Int) = dimension == 2 ? 2.0 : 2.5
