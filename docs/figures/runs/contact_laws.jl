# Data for the two contact laws: the normal force against overlap, from the package's own
# force functions at the same stiffness.
#
#   julia --project=. docs/figures/runs/contact_laws.jl

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

overlaps = collect(range(0.0, 0.05; length = 101))
forces_hookean = [SoftPack.compute_force_contact(Hookean(), overlap)
                  for overlap in overlaps]
forces_hertzian = [SoftPack.compute_force_contact(Hertzian(), overlap)
                   for overlap in overlaps]

path = write_table(joinpath(DATA_ROOT, "contact_laws.csv"), "overlap" => overlaps,
                   "force_hookean" => forces_hookean,
                   "force_hertzian" => forces_hertzian)
println("wrote ", path)
