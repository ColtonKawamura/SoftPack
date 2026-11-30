# docs/src/pack/options/convergence/criterion-relative-force.svg — the force residual
# through the default run, against its threshold.
#
#   julia --project=. docs/figures/runs/default_run.jl
#   julia --project=. docs/figures/fig_relative_force.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack

data = read_trace(joinpath(DATA_ROOT, "default_run.csv"))
last_step = maximum(data.step)

fig = figure(width = 760, height = 400)
ax = axis!(fig, 0.135, 0.16, 0.82, 0.76;
           xlim = (0, last_step), ylim = (1e-16, 1e2), yscale = :log,
           xlabel = raw"step", ylabel = raw"$\mathrm{max}\,|F_i|/\langle f_n\rangle$")
lines!(ax, data.step, data.residual; color = :blue)
lines!(ax, (0, last_step), (1e-8, 1e-8); color = :orange, width = 1.2, dash = [6.0, 4.0])

save(fig, figure_path("pack/options/convergence/criterion-relative-force.svg"))
println("wrote ", figure_path("pack/options/convergence/criterion-relative-force.svg"))
