# Data for the two mass rules: the mass of one particle against its diameter, from the
# package's own mass rule, plus the two diameters of the default bidisperse mixture.
#
#   julia --project=. docs/figures/runs/mass.jl

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

diameters = collect(range(0.6, 1.6; length = 101))
masses_equal = SoftPack.compute_particle_masses(EqualMass(1.0), diameters, 2)
masses_density = SoftPack.compute_particle_masses(Density(1.0), diameters, 2)

write_table(joinpath(DATA_ROOT, "mass.csv"), "diameter" => diameters,
            "mass_equal" => masses_equal, "mass_density" => masses_density)

# the two diameters of the default 1.4 bidisperse mixture, with unit diameter reference
diameters_mixture = [1.0, 1.4]
write_table(joinpath(DATA_ROOT, "mass_mixture.csv"), "diameter" => diameters_mixture,
            "mass_equal" =>
            SoftPack.compute_particle_masses(EqualMass(1.0), diameters_mixture, 2),
            "mass_density" =>
            SoftPack.compute_particle_masses(Density(1.0), diameters_mixture, 2))
println("wrote mass.csv and mass_mixture.csv")
