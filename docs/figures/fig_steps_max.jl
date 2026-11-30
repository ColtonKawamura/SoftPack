# docs/src/pack/options/steps-max.svg — a run stopped by the step cap.
#
#   julia --project=. docs/figures/runs/steps_max.jl     remeasure the data
#   julia --project=. docs/figures/fig_steps_max.jl      redraw the figure

include(joinpath(@__DIR__, "common.jl"))
using SoftPack

data = read_trace(joinpath(DATA_ROOT, "steps_max.csv"))
step = data.step
last_step = maximum(step)

fig = figure(width = 900, height = 380)

ax1 = axis!(fig, 0.105, 0.17, 0.40, 0.72;
            xlim = (0, last_step), ylim = (1e-9, 1e-2), yscale = :log,
            xlabel = raw"step", ylabel = raw"$P\,d^{2-D}/k$")
lines!(ax1, step, data.pressure; color = :blue)
lines!(ax1, (0, last_step), (1e-4, 1e-4); color = :orange, width = 1.2, dash = [6.0, 4.0])

ax2 = axis!(fig, 0.585, 0.17, 0.40, 0.72;
            xlim = (0, last_step), ylim = (1e-16, 1e0), yscale = :log,
            xlabel = raw"step", ylabel = raw"$\mathrm{max}\,|F_i|/\langle f_n\rangle$")
lines!(ax2, step, data.residual; color = :blue)
lines!(ax2, (0, last_step), (1e-8, 1e-8); color = :orange, width = 1.2, dash = [6.0, 4.0])

save(fig, figure_path("pack/options/steps-max.svg"))
println("wrote ", figure_path("pack/options/steps-max.svg"))
