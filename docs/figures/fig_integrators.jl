# docs/src/pack/options/algorithm/DampedDynamics/integrator/integrators.svg — the three
# integrators on the same run.
#
#   julia --project=. docs/figures/runs/integrators.jl
#   julia --project=. docs/figures/fig_integrators.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, arrow!, legend!, save
const INTEGRATORS = [
    ("centered_velocity_verlet", :blue, raw"$\mathtt{centered}$ $\mathtt{velocity}$ $\mathtt{Verlet}$"),
    ("lagged_velocity_verlet", :orange, raw"$\mathtt{lagged}$ $\mathtt{velocity}$ $\mathtt{Verlet}$"),
    ("semi_implicit_euler", :purple, raw"$\mathtt{semi}$-$\mathtt{implicit}$ $\mathtt{Euler}$"),
]

series = [read_trace(joinpath(DATA_ROOT, "integrator_$(name).csv")) for (name, _, _) in INTEGRATORS]
last_step = maximum(maximum(s.step) for s in series)

fig = figure(width = 780, height = 430)
ax = axis!(fig, 0.14, 0.15, 0.835, 0.79;
           xlim = (0, last_step), ylim = (1e-24, 1e-3), yscale = :log,
           xlabel = raw"step", ylabel = raw"$K$")
for (k, (_, color, label)) in enumerate(INTEGRATORS)
    lines!(ax, series[k].step, series[k].energy; color = color, width = 1.3, label = label)
end

# The figure's point is the gap at a given step: the two cheaper forms reach the same step
# with the energy up to a decade or more higher. The top of the panel is headroom for it.
arrow!(ax, (last_step * 0.46, 1.2e-4), (last_step * 0.52, 1e-11); color = :black)
text!(ax, last_step * 0.38, 1.6e-4,
      raw"at the same step the cheaper forms sit a decade or more higher"; size = 9.5)
legend!(ax; anchor = "north west")

save(fig, figure_path("pack/options/algorithm/DampedDynamics/integrator/integrators.svg"))
println("wrote integrators.svg")
