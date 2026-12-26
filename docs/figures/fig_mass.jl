# docs/src/pack/options/mass_rule/mass.svg — mass against diameter for the two rules.
#
#   julia --project=. docs/figures/runs/mass.jl
#   julia --project=. docs/figures/fig_mass.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, scatter!, text!, arrow!, legend!, save
masses_curve = read_table(joinpath(DATA_ROOT, "mass.csv"))
masses_mixture = read_table(joinpath(DATA_ROOT, "mass_mixture.csv"))

plot_figure = figure(width = 700, height = 440)
plot_axis = axis!(plot_figure, 0.13, 0.15, 0.835, 0.79; x_limits = (0.5, 1.75),
                  y_limits = (0.0, 2.15), x_label = raw"$d\,/\,d_{\mathrm{ref}}$",
                  y_label = raw"$m\,/\,m_{\mathrm{ref}}$")
lines!(plot_axis, masses_curve.diameter, masses_curve.mass_equal; color = :blue,
       width = 1.5, label = raw"$\mathtt{EqualMass}(1)$")
lines!(plot_axis, masses_curve.diameter, masses_curve.mass_density; color = :orange,
       width = 1.5, label = raw"$\mathtt{Density}(1)$")
scatter!(plot_axis, masses_mixture.diameter, masses_mixture.mass_equal; color = :blue,
         size = 3.6)
scatter!(plot_axis, masses_mixture.diameter, masses_mixture.mass_density; color = :orange,
         size = 3.6)

# What each rule does, said where the curve is: one flat mass for every diameter, or a mass
# that follows the area. The dots are the two diameters of the default mixture.
arrow!(plot_axis, (0.62, 1.42), (0.70, 1.02); color = :blue)
text!(plot_axis, 0.60, 1.48, "same mass for every disk"; size = 9.5)
arrow!(plot_axis, (0.95, 1.42), (0.86, 1.16); color = :orange)
text!(plot_axis, 0.97, 1.48, raw"$m\propto d^{2}$ in 2D"; size = 9.5)
text!(plot_axis, 1.05, 1.80, raw"dots: $d = 1$ and $1.4$, the default mixture"; size = 9.0,
      anchor = "start")
legend!(plot_axis; anchor = "north west")

save(plot_figure, build_path_figure("pack/options/mass_rule/mass.svg"))
println("wrote ", build_path_figure("pack/options/mass_rule/mass.svg"))
