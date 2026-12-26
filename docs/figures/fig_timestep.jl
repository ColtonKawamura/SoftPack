# docs/src/pack/options/timestep/timestep.svg — two fixed steps on the same run.
#
#   julia --project=. docs/figures/runs/timestep.jl
#   julia --project=. docs/figures/fig_timestep.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, legend!, save
trace_fine = read_trace(joinpath(DATA_ROOT, "timestep_0.05.csv"))
trace_coarse = read_trace(joinpath(DATA_ROOT, "timestep_0.5.csv"))
index_step_last = maximum((maximum(trace_fine.index_step),
                           maximum(trace_coarse.index_step)))

# Both traces fill the panel, so the top two decades are headroom: the key and the two
# labels name the runs there, in the color of the run each one describes.
plot_figure = figure(width = 780, height = 430)
plot_axis = axis!(plot_figure, 0.14, 0.15, 0.835, 0.79;
                  x_limits = (0, index_step_last), y_limits = (1e-24, 1e2), y_scale = :log,
                  x_label = raw"step", y_label = raw"$K$")
lines!(plot_axis, trace_fine.index_step, trace_fine.energy_kinetic_mean; color = :blue,
       width = 1.3, label = raw"$0.05\,\tau$")
lines!(plot_axis, trace_coarse.index_step, trace_coarse.energy_kinetic_mean; color = :red,
       width = 1.3, label = raw"$0.5\,\tau$")

# The coarse step cannot resolve the collision, so its run never meets the force test: it
# spends six times as many steps and ends at the cap, still unconverged.
text!(plot_axis, index_step_last * 0.30, 3e-1,
      raw"fine step: converges at $4.9\times10^{4}$ steps"; color = :blue, size = 9.5)
text!(plot_axis, index_step_last * 0.99, 3e-1,
      raw"coarse step: $3\times10^{5}$ steps, not converged"; color = :red, size = 9.5,
      anchor = "end")
legend!(plot_axis; position = (0.02, 0.04))

save(plot_figure, build_path_figure("pack/options/timestep/timestep.svg"))
println("wrote timestep.svg: fine ends at $(Int(last(trace_fine.index_step))), coarse at ",
        "$(Int(last(trace_coarse.index_step))), K " *
        "$(last(trace_coarse.energy_kinetic_mean))")
