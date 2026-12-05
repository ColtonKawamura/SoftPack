# docs/src/pack/options/mass/mass.svg — mass against diameter for the two rules.
#
#   julia --project=. docs/figures/runs/mass.jl
#   julia --project=. docs/figures/fig_mass.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, scatter!, text!, arrow!, legend!, save
curve = read_table(joinpath(DATA_ROOT, "mass.csv"))
dots = read_table(joinpath(DATA_ROOT, "mass_mixture.csv"))

fig = figure(width = 700, height = 440)
ax = axis!(fig, 0.13, 0.15, 0.835, 0.79;
           xlim = (0.5, 1.75), ylim = (0.0, 2.15),
           xlabel = raw"$d\,/\,d_{\mathrm{ref}}$", ylabel = raw"$m\,/\,m_{\mathrm{ref}}$")
lines!(ax, curve.diameter, curve.equal; color = :blue, width = 1.5, label = raw"$\mathtt{EqualMass}(1)$")
lines!(ax, curve.diameter, curve.density; color = :orange, width = 1.5,
       label = raw"$\mathtt{Density}(1)$")
scatter!(ax, dots.diameter, dots.equal; color = :blue, size = 3.6)
scatter!(ax, dots.diameter, dots.density; color = :orange, size = 3.6)

# What each rule does, said where the curve is: one flat mass for every diameter, or a mass
# that follows the area. The dots are the two diameters of the default mixture.
arrow!(ax, (0.62, 1.42), (0.70, 1.02); color = :blue)
text!(ax, 0.60, 1.48, "same mass for every disk"; size = 9.5)
arrow!(ax, (0.95, 1.42), (0.86, 1.16); color = :orange)
text!(ax, 0.97, 1.48, raw"$m\propto d^{2}$ in 2D"; size = 9.5)
text!(ax, 1.05, 1.80, raw"dots: $d = 1$ and $1.4$, the default mixture"; size = 9.0,
      anchor = "start")
legend!(ax; anchor = "north west")

save(fig, figure_path("pack/options/mass/mass.svg"))
println("wrote ", figure_path("pack/options/mass/mass.svg"))
