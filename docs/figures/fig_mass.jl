# docs/src/pack/options/mass/mass.svg — mass against diameter for the two rules.
#
#   julia --project=. docs/figures/runs/mass.jl
#   julia --project=. docs/figures/fig_mass.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack

curve = read_table(joinpath(DATA_ROOT, "mass.csv"))
dots = read_table(joinpath(DATA_ROOT, "mass_mixture.csv"))

fig = figure(width = 700, height = 440)
ax = axis!(fig, 0.13, 0.16, 0.82, 0.76;
           xlim = (0.5, 1.7), ylim = (0.0, 2.1),
           xlabel = raw"$d\,/\,d_{\mathrm{ref}}$", ylabel = raw"$m\,/\,m_{\mathrm{ref}}$")
lines!(ax, curve.diameter, curve.equal; color = :blue, label = raw"$\mathtt{EqualMass}(1)$")
lines!(ax, curve.diameter, curve.density; color = :orange,
       label = raw"$\mathtt{Density}(1)$")
scatter!(ax, dots.diameter, dots.equal; color = :blue, size = 3.6)
scatter!(ax, dots.diameter, dots.density; color = :orange, size = 3.6)
legend!(ax)

save(fig, figure_path("pack/options/mass/mass.svg"))
println("wrote ", figure_path("pack/options/mass/mass.svg"))
