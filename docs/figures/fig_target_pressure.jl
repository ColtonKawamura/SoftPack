# docs/src/pack/options/target/pressure.svg — the compression staircase of the default run.
#
#   julia --project=. docs/figures/runs/default_run.jl
#   julia --project=. docs/figures/fig_target_pressure.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack

data = read_trace(joinpath(DATA_ROOT, "default_run.csv"))

fig = figure(width = 760, height = 420)
ax = axis!(fig, 0.13, 0.16, 0.83, 0.76;
           xlim = (0.25, 0.85), ylim = (1e-7, 1e-2), yscale = :log,
           xlabel = raw"$\varphi$", ylabel = raw"$P\,d^{2-D}/k$")
band!(ax; y0 = 1e-4 * (1 - 1e-4), y1 = 1e-4 * (1 + 1e-4), color = :orange, alpha = 0.35)
lines!(ax, data.fraction, data.pressure; color = :blue)
scatter!(ax, [last(data.fraction)], [last(data.pressure)]; color = :red, size = 3.6)

save(fig, figure_path("pack/options/target/pressure.svg"))
println("wrote ", figure_path("pack/options/target/pressure.svg"))
