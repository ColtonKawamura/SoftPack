# docs/src/pack/options/algorithm/DampedDynamics/drag/StokesDrag.svg — packing fraction
# against step for the three drag settings.
#
#   julia --project=. docs/figures/runs/drag.jl
#   julia --project=. docs/figures/fig_drag.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack

none = read_trace(joinpath(DATA_ROOT, "default_run.csv"))
always = read_trace(joinpath(DATA_ROOT, "drag_always.csv"))
compression = read_trace(joinpath(DATA_ROOT, "drag_compression.csv"))
last_step = maximum((maximum(none.step), maximum(always.step), maximum(compression.step)))

fig = figure(width = 760, height = 400)
ax = axis!(fig, 0.13, 0.16, 0.82, 0.76;
           xlim = (0, last_step), ylim = (0.2, 0.9),
           xlabel = raw"step", ylabel = raw"$\varphi$")
lines!(ax, none.step, none.fraction; color = :gray, label = "no drag")
lines!(ax, compression.step, compression.fraction; color = :blue,
       label = raw"$\mathtt{during} = \mathtt{:compression}$")
lines!(ax, always.step, always.fraction; color = :red,
       label = raw"$\mathtt{during} = \mathtt{:always}$")
legend!(ax)

save(fig, figure_path("pack/options/algorithm/DampedDynamics/drag/drag.svg"))
println("wrote drag.svg")
