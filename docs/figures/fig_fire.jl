# docs/src/pack/options/algorithm/fire.svg — FIRE on the default 256-disk run.
#
#   julia --project=. docs/figures/runs/default_run.jl
#   julia --project=. docs/figures/fig_fire.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, arrow!, save
data = read_trace(joinpath(DATA_ROOT, "default_run.csv"))

plot_figure = figure(width = 780, height = 410)
plot_axis = axis!(plot_figure, 0.14, 0.15, 0.835, 0.79;
                  x_limits = (0, maximum(data.index_step)), y_limits = (1e-24, 1e-3),
                  y_scale = :log, x_label = raw"step", y_label = raw"$K$")
lines!(plot_axis, data.index_step, data.energy_kinetic_mean; color = :blue, width = 1.3)

# FIRE never settles on a floor inside a trial: the step keeps growing while the power stays
# positive, so the curve drops straight through the decades until the trial ends.
index_step_last = maximum(data.index_step)
arrow!(plot_axis, (index_step_last * 0.22, 1.2e-4), (index_step_last * 0.20, 2e-20);
       color = :blue)
text!(plot_axis, index_step_last * 0.23, 1.6e-4,
      raw"the step grows while $F\cdot v > 0$"; size = 9.5)
arrow!(plot_axis, (index_step_last * 0.72, 1.2e-4), (last(data.index_step), 4e-23);
       color = :blue)
text!(plot_axis, index_step_last * 0.71, 1.6e-4, "run stops at the end"; color = :blue,
      size = 9.5)

save(plot_figure, build_path_figure("pack/options/algorithm/fire.svg"))
println("wrote fire.svg: last step $(Int(index_step_last)), K " *
        "$(last(data.energy_kinetic_mean))")
