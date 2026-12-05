# docs/src/pack/options/steps-max.svg — a run stopped by the step cap.
#
#   julia --project=. docs/figures/runs/steps_max.jl     remeasure the data
#   julia --project=. docs/figures/fig_steps_max.jl      redraw the figure

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, threshold!, legend!, save
data = read_trace(joinpath(DATA_ROOT, "steps_max.csv"))
step = data.step
last_step = maximum(step)
cap_text = raw"cap: $5\times10^{3}$ steps"

fig = figure(width = 900, height = 420)

ax1 = axis!(fig, 0.105, 0.15, 0.40, 0.75;
            xlim = (0, last_step), ylim = (1e-9, 1e0), yscale = :log,
            xlabel = raw"step", ylabel = raw"$P\,d^{2-D}/k$")
lines!(ax1, step, data.pressure; color = :blue, width = 1.3)
threshold!(ax1, 1e-4; color = :orange, label = "target pressure", note = raw"$10^{-4}$",
           note_at = 0.30)
# The cap is what ended the run: a vertical rule where the trace stops, named above it in the
# headroom. The pressure is under the target there, so the cap alone is why it did not pass.
lines!(ax1, (last_step, last_step), ax1.ylim; color = :red, width = 1.4, dash = [4.0, 3.0])
text!(ax1, last_step * 0.03, 3e-1, cap_text; color = :red, size = 9.5)
text!(ax1, last_step * 0.20, 2e-8, "under the target, still not accepted"; color = :gray,
      size = 8.5)
legend!(ax1; size = 9.0, anchor = "north east")

ax2 = axis!(fig, 0.585, 0.15, 0.40, 0.75;
            xlim = (0, last_step), ylim = (1e-17, 1e2), yscale = :log,
            xlabel = raw"step", ylabel = raw"$\mathrm{max}\,|F_i|/\langle f_n\rangle$")
lines!(ax2, step, data.residual; color = :blue, width = 1.3)
threshold!(ax2, 1e-8; color = :orange, label = "threshold", note = raw"$10^{-8}$",
           note_at = 0.30, note_beside = :below)
lines!(ax2, (last_step, last_step), ax2.ylim; color = :red, width = 1.4, dash = [4.0, 3.0])
text!(ax2, last_step * 0.03, 3e1, cap_text; color = :red, size = 9.5)
text!(ax2, last_step * 0.16, 1e-13, "the residual never gets near it"; color = :gray,
      size = 8.5)
legend!(ax2; size = 9.0, anchor = "north east")

save(fig, figure_path("pack/options/steps-max.svg"))
println("wrote ", figure_path("pack/options/steps-max.svg"), ": ends at step $(Int(last_step)), ",
        "pressure $(last(data.pressure)), residual $(last(data.residual))")
