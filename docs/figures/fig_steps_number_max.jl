# docs/src/pack/options/steps-number-max.svg — a run stopped by the step cap.
#
#   julia --project=. docs/figures/runs/steps_number_max.jl     remeasure the data
#   julia --project=. docs/figures/fig_steps_number_max.jl      redraw the figure

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, threshold!, legend!, save
data = read_trace(joinpath(DATA_ROOT, "steps_number_max.csv"))
indices_step = data.index_step
index_step_last = maximum(indices_step)
limit_text = raw"cap: $5\times10^{3}$ steps"

plot_figure = figure(width = 900, height = 420)

plot_axis_pressure = axis!(plot_figure, 0.105, 0.15, 0.40, 0.75;
                           x_limits = (0, index_step_last), y_limits = (1e-9, 1e0),
                           y_scale = :log, x_label = raw"step",
                           y_label = raw"$P\,d^{2-D}/k$")
lines!(plot_axis_pressure, indices_step, data.pressure; color = :blue, width = 1.3)
threshold!(plot_axis_pressure, 1e-4; color = :orange, label = "target pressure",
           note = raw"$10^{-4}$", note_position = 0.30)
# The cap is what ended the run: a vertical rule where the trace stops, named above it in
# the headroom. The pressure is under the target there, so the cap alone is why it did not
# pass.
lines!(plot_axis_pressure, (index_step_last, index_step_last), plot_axis_pressure.y_limits;
       color = :red, width = 1.4, dash_pattern = [4.0, 3.0])
text!(plot_axis_pressure, index_step_last * 0.03, 3e-1, limit_text; color = :red,
      size = 9.5)
text!(plot_axis_pressure, index_step_last * 0.20, 2e-8,
      "under the target, still not accepted"; color = :gray, size = 8.5)
legend!(plot_axis_pressure; size = 9.0, anchor = "north east")

plot_axis_residual = axis!(plot_figure, 0.585, 0.15, 0.40, 0.75;
                           x_limits = (0, index_step_last), y_limits = (1e-17, 1e2),
                           y_scale = :log, x_label = raw"step",
                           y_label = raw"$\mathrm{max}\,|F_i|/\langle f_n\rangle$")
lines!(plot_axis_residual, indices_step, data.force_residual; color = :blue, width = 1.3)
threshold!(plot_axis_residual, 1e-8; color = :orange, label = "threshold",
           note = raw"$10^{-8}$", note_position = 0.30, note_side = :below)
lines!(plot_axis_residual, (index_step_last, index_step_last), plot_axis_residual.y_limits;
       color = :red, width = 1.4, dash_pattern = [4.0, 3.0])
text!(plot_axis_residual, index_step_last * 0.03, 3e1, limit_text; color = :red, size = 9.5)
text!(plot_axis_residual, index_step_last * 0.16, 1e-13, "the residual never gets near it";
      color = :gray, size = 8.5)
legend!(plot_axis_residual; size = 9.0, anchor = "north east")

save(plot_figure, build_path_figure("pack/options/steps-number-max.svg"))
println("wrote ", build_path_figure("pack/options/steps-number-max.svg"),
        ": ends at step $(Int(index_step_last)), ",
        "pressure $(last(data.pressure)), residual $(last(data.force_residual))")
