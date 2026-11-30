# Data for the two contact laws: the normal force against overlap, from the package's own
# force functions at the same stiffness.
#
#   julia --project=. docs/figures/runs/contact_laws.jl

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

overlaps = collect(range(0.0, 0.05; length = 101))
hookean = [SoftPack.contact_force(Hookean(), δ) for δ in overlaps]
hertzian = [SoftPack.contact_force(Hertzian(), δ) for δ in overlaps]

path = write_table(joinpath(DATA_ROOT, "contact_laws.csv"),
                   "overlap" => overlaps, "hookean" => hookean, "hertzian" => hertzian)
println("wrote ", path)
