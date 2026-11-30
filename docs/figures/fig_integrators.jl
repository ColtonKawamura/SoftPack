# docs/src/pack/options/algorithm/DampedDynamics/integrator/integrators.svg — the three
# integrators on the same run.
#
#   julia --project=. docs/figures/runs/integrators.jl
#   julia --project=. docs/figures/fig_integrators.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack

const INTEGRATORS = [
    ("centered_velocity_verlet", :blue, raw"$\mathtt{centered}$ $\mathtt{velocity}$ $\mathtt{Verlet}$"),
    ("lagged_velocity_verlet", :orange, raw"$\mathtt{lagged}$ $\mathtt{velocity}$ $\mathtt{Verlet}$"),
    ("semi_implicit_euler", :purple, raw"$\mathtt{semi}$-$\mathtt{implicit}$ $\mathtt{Euler}$"),
]

series = [read_trace(joinpath(DATA_ROOT, "integrator_$(name).csv")) for (name, _, _) in INTEGRATORS]
last_step = maximum(maximum(s.step) for s in series)

fig = figure(width = 760, height = 400)
ax = axis!(fig, 0.13, 0.16, 0.82, 0.76;
           xlim = (0, last_step), ylim = (1e-24, 1e-5), yscale = :log,
           xlabel = raw"step", ylabel = raw"$K$")
for (k, (_, color, label)) in enumerate(INTEGRATORS)
    lines!(ax, series[k].step, series[k].energy; color = color, label = label)
end
legend!(ax)

save(fig, figure_path("pack/options/algorithm/DampedDynamics/integrator/integrators.svg"))
println("wrote integrators.svg")
