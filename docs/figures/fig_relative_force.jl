# docs/src/pack/options/convergence_criteria/criterion-relative-force.svg — the force residual
# through the default run, against its threshold.
#
#   julia --project=. docs/figures/runs/default_run.jl
#   julia --project=. docs/figures/fig_relative_force.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, arrow!, threshold!, legend!, save
data = read_trace(joinpath(DATA_ROOT, "default_run.csv"))
index_step_last = maximum(data.index_step)

plot_figure = figure(width = 780, height = 410)
plot_axis = axis!(plot_figure, 0.135, 0.15, 0.845, 0.79; x_limits = (0, index_step_last),
                  y_limits = (1e-17, 1e4), y_scale = :log, x_label = raw"step",
                  y_label = raw"$\mathrm{max}\,|F_i|/\langle f_n\rangle$")
lines!(plot_axis, data.index_step, data.force_residual; color = :blue, width = 1.3)
threshold!(plot_axis, 1e-8; color = :orange, label = raw"$\varepsilon = 10^{-8}$",
           note = "threshold", note_side = :below)

# Each plunge is one compression trial coming to rest; the run ends only at the trial that
# is at rest inside the pressure band, which is the last one here.
arrow!(plot_axis, (index_step_last * 0.30, 3e1), (index_step_last * 0.28, 2e-5);
       color = :black)
text!(plot_axis, index_step_last * 0.31, 6e1, "each plunge: one trial comes to rest";
      size = 9.5)
arrow!(plot_axis, (index_step_last * 0.78, 3e1), (index_step_last, 1.3e-8); color = :blue)
text!(plot_axis, index_step_last * 0.77, 6e1, "run stops at the end"; color = :blue,
      size = 9.5)
legend!(plot_axis; anchor = "north west")

save(plot_figure,
     build_path_figure("pack/options/convergence_criteria/criterion-relative-force.svg"))
println("wrote criterion-relative-force.svg: last step $(Int(index_step_last)), ",
        "residual $(last(data.force_residual))")
