# docs/src/pack/options/algorithm/DampedDynamics/drag/StokesDrag.svg — packing fraction
# against step for the three drag settings.
#
#   julia --project=. docs/figures/runs/drag.jl
#   julia --project=. docs/figures/fig_drag.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, arrow!, legend!, save
none = read_trace(joinpath(DATA_ROOT, "default_run.csv"))
always = read_trace(joinpath(DATA_ROOT, "drag_always.csv"))
compression = read_trace(joinpath(DATA_ROOT, "drag_compression.csv"))
last_step = maximum((maximum(none.step), maximum(always.step), maximum(compression.step)))

fig = figure(width = 780, height = 420)
ax = axis!(fig, 0.13, 0.15, 0.845, 0.79;
           xlim = (0, last_step), ylim = (0.2, 0.9),
           xlabel = raw"step", ylabel = raw"$\varphi$")
lines!(ax, none.step, none.fraction; color = :gray, width = 1.6, label = "no drag")
# The two drag settings land on the same stalled fraction, so the blue one is drawn wide and
# underneath; a thin blue line on top of the red would be invisible.
lines!(ax, compression.step, compression.fraction; color = :blue, width = 3.0,
       label = raw"$\mathtt{during} = \mathtt{:compression}$")
lines!(ax, always.step, always.fraction; color = :red, width = 1.4,
       label = raw"$\mathtt{during} = \mathtt{:always}$")

# The figure's point: with drag at this rate the particles barely move, so the pressure never
# reaches the band and the run never compresses. Only the no-drag run fills the box.
arrow!(ax, (last_step * 0.30, 0.42), (last_step * 0.22, 0.27); color = :red)
text!(ax, last_step * 0.31, 0.44,
      raw"drag holds the disks still: $\varphi$ stalls at $0.26$ until the step cap"; size = 9.5)
arrow!(ax, (last_step * 0.30, 0.73), (maximum(none.step) * 0.94, 0.845); color = :gray)
text!(ax, last_step * 0.31, 0.71, raw"no drag: the box compresses to $0.84$"; size = 9.5)

legend!(ax; anchor = "north west")

save(fig, figure_path("pack/options/algorithm/DampedDynamics/drag/drag.svg"))
println("wrote drag.svg: no drag $(last(none.fraction)), drag $(last(always.fraction))")
