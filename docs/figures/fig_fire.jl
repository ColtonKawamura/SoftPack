# docs/src/pack/options/algorithm/fire.svg — FIRE on the default 128-disk run.
#
#   julia --project=. docs/figures/runs/default_run.jl
#   julia --project=. docs/figures/fig_fire.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack

data = read_trace(joinpath(DATA_ROOT, "default_run.csv"))

fig = figure(width = 760, height = 400)
ax = axis!(fig, 0.13, 0.16, 0.83, 0.76;
           xlim = (0, maximum(data.step)), ylim = (1e-24, 1e-5), yscale = :log,
           xlabel = raw"step", ylabel = raw"$K$")
lines!(ax, data.step, data.energy; color = :blue)

save(fig, figure_path("pack/options/algorithm/fire.svg"))
println("wrote ", figure_path("pack/options/algorithm/fire.svg"))
