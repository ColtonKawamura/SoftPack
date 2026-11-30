# Data for the two mass rules: the mass of one particle against its diameter, from the
# package's own mass rule, plus the two diameters of the default bidisperse mixture.
#
#   julia --project=. docs/figures/runs/mass.jl

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

diameters = collect(range(0.6, 1.6; length = 101))
equal = SoftPack.particle_masses(EqualMass(1.0), diameters, 2)
density = SoftPack.particle_masses(Density(1.0), diameters, 2)

write_table(joinpath(DATA_ROOT, "mass.csv"), "diameter" => diameters,
            "equal" => equal, "density" => density)

# the two diameters of the default 1.4 bidisperse mixture, with unit diameter reference
mixture = [1.0, 1.4]
write_table(joinpath(DATA_ROOT, "mass_mixture.csv"), "diameter" => mixture,
            "equal" => SoftPack.particle_masses(EqualMass(1.0), mixture, 2),
            "density" => SoftPack.particle_masses(Density(1.0), mixture, 2))
println("wrote mass.csv and mass_mixture.csv")
