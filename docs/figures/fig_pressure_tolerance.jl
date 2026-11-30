# docs/src/pack/options/pressure-tolerance.svg — how close a run gets to the target pressure.
#
#   julia --project=. docs/figures/runs/default_run.jl
#   julia --project=. docs/figures/runs/pressure_tolerance.jl
#   julia --project=. docs/figures/fig_pressure_tolerance.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack

const TARGET = 1e-4

loose = read_trace(joinpath(DATA_ROOT, "pressure_tolerance_1e-2.csv"))
tight = read_trace(joinpath(DATA_ROOT, "default_run.csv"))
last_step = maximum(tight.step)

distance(p) = abs.(p .- TARGET) ./ TARGET

fig = figure(width = 780, height = 420)
ax = axis!(fig, 0.135, 0.16, 0.82, 0.76;
           xlim = (0, last_step), ylim = (1e-6, 1e2), yscale = :log,
           xlabel = raw"step",
           ylabel = raw"$|P-P_{\mathrm{target}}|\,/\,P_{\mathrm{target}}$")
lines!(ax, loose.step, distance(loose.pressure); color = :blue,
       label = raw"$\mathtt{pressure\_tolerance} = 10^{-2}$")
lines!(ax, tight.step, distance(tight.pressure); color = :orange,
       label = raw"$10^{-4}$ (default)")
lines!(ax, (0, last_step), (1e-2, 1e-2); color = :blue, width = 1.1, dash = [5.0, 4.0])
lines!(ax, (0, last_step), (1e-4, 1e-4); color = :orange, width = 1.1, dash = [5.0, 4.0])
legend!(ax)

save(fig, figure_path("pack/options/pressure-tolerance.svg"))
println("wrote pressure-tolerance.svg")
