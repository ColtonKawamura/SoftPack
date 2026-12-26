# docs/src/pack/options/algorithm/DampedDynamics/integrator/integrators.svg — the three
# integrators on the same run.
#
#   julia --project=. docs/figures/runs/integrators.jl
#   julia --project=. docs/figures/fig_integrators.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, arrow!, legend!, save
const INTEGRATORS = [("centered_velocity_verlet", :blue,
                      raw"$\mathtt{centered}$ $\mathtt{velocity}$ $\mathtt{Verlet}$"),
                     ("lagged_velocity_verlet", :orange,
                      raw"$\mathtt{lagged}$ $\mathtt{velocity}$ $\mathtt{Verlet}$"),
                     ("semi_implicit_euler", :purple,
                      raw"$\mathtt{semi}$-$\mathtt{implicit}$ $\mathtt{Euler}$"),]

series = [read_trace(joinpath(DATA_ROOT, "integrator_$(name).csv"))
          for (name, _, _) in INTEGRATORS]
index_step_last = maximum(maximum(trace.index_step) for trace in series)

plot_figure = figure(width = 780, height = 430)
plot_axis = axis!(plot_figure, 0.14, 0.15, 0.835, 0.79;
                  x_limits = (0, index_step_last), y_limits = (1e-24, 1e-3), y_scale = :log,
                  x_label = raw"step", y_label = raw"$K$")
for (index_series, (_, color, label)) in enumerate(INTEGRATORS)
    lines!(plot_axis, series[index_series].index_step,
           series[index_series].energy_kinetic_mean; color = color, width = 1.3,
           label = label)
end

# The figure's point is the gap at a given step: the two cheaper forms reach the same step
# with the energy up to a decade or more higher. The top of the panel is headroom for it.
arrow!(plot_axis, (index_step_last * 0.46, 1.2e-4), (index_step_last * 0.52, 1e-11);
       color = :black)
text!(plot_axis, index_step_last * 0.38, 1.6e-4,
      raw"at the same step the cheaper forms sit a decade or more higher"; size = 9.5)
legend!(plot_axis; anchor = "north west")

save(plot_figure,
     build_path_figure("pack/options/algorithm/DampedDynamics/integrator/integrators.svg"))
println("wrote integrators.svg")
