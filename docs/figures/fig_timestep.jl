# docs/src/pack/options/timestep/timestep.svg — two fixed steps on the same run.
#
#   julia --project=. docs/figures/runs/timestep.jl
#   julia --project=. docs/figures/fig_timestep.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack

fine = read_trace(joinpath(DATA_ROOT, "timestep_0.05.csv"))
coarse = read_trace(joinpath(DATA_ROOT, "timestep_0.5.csv"))
last_step = maximum((maximum(fine.step), maximum(coarse.step)))

fig = figure(width = 760, height = 400)
ax = axis!(fig, 0.13, 0.16, 0.82, 0.76;
           xlim = (0, last_step), ylim = (1e-24, 1e-2), yscale = :log,
           xlabel = raw"step", ylabel = raw"$K$")
lines!(ax, fine.step, fine.energy; color = :blue, label = raw"$0.05\,\tau$")
lines!(ax, coarse.step, coarse.energy; color = :red, label = raw"$0.5\,\tau$")
legend!(ax)

save(fig, figure_path("pack/options/timestep/timestep.svg"))
println("wrote timestep.svg")
