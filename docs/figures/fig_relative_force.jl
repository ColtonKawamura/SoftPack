# docs/src/pack/options/convergence/criterion-relative-force.svg — the force residual
# through the default run, against its threshold.
#
#   julia --project=. docs/figures/runs/default_run.jl
#   julia --project=. docs/figures/fig_relative_force.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, arrow!, threshold!, legend!, save
data = read_trace(joinpath(DATA_ROOT, "default_run.csv"))
last_step = maximum(data.step)

fig = figure(width = 780, height = 410)
ax = axis!(fig, 0.135, 0.15, 0.845, 0.79;
           xlim = (0, last_step), ylim = (1e-17, 1e4), yscale = :log,
           xlabel = raw"step", ylabel = raw"$\mathrm{max}\,|F_i|/\langle f_n\rangle$")
lines!(ax, data.step, data.residual; color = :blue, width = 1.3)
threshold!(ax, 1e-8; color = :orange, label = raw"$\varepsilon = 10^{-8}$", note = "threshold",
           note_beside = :below)

# Each plunge is one compression trial coming to rest; the run ends only at the trial that is
# at rest inside the pressure band, which is the last one here.
arrow!(ax, (last_step * 0.30, 3e1), (last_step * 0.28, 2e-5); color = :black)
text!(ax, last_step * 0.31, 6e1, "each plunge: one trial comes to rest"; size = 9.5)
arrow!(ax, (last_step * 0.78, 3e1), (last_step, 1.3e-8); color = :blue)
text!(ax, last_step * 0.77, 6e1, "run stops at the end"; color = :blue, size = 9.5)
legend!(ax; anchor = "north west")

save(fig, figure_path("pack/options/convergence/criterion-relative-force.svg"))
println("wrote criterion-relative-force.svg: last step $(Int(last_step)), ",
        "residual $(last(data.residual))")
