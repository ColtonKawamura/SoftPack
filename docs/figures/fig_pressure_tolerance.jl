# docs/src/pack/options/pressure-tolerance.svg — how close a run gets to the target pressure.
#
#   julia --project=. docs/figures/runs/default_run.jl
#   julia --project=. docs/figures/runs/pressure_tolerance.jl
#   julia --project=. docs/figures/fig_pressure_tolerance.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, arrow!, threshold!, legend!, save
const TARGET = 1e-4

loose = read_trace(joinpath(DATA_ROOT, "pressure_tolerance_1e-2.csv"))
tight = read_trace(joinpath(DATA_ROOT, "default_run.csv"))
last_step = maximum(tight.step)
loose_step = last(loose.step)
tight_step = last(tight.step)

distance(p) = abs.(p .- TARGET) ./ TARGET

fig = figure(width = 800, height = 430)
ax = axis!(fig, 0.115, 0.15, 0.855, 0.77;
           xlim = (0, last_step), ylim = (1e-6, 1e2), yscale = :log,
           xlabel = raw"step",
           ylabel = raw"$|P-P_{\mathrm{target}}|\,/\,P_{\mathrm{target}}$")
# The loose run is drawn wide and underneath: the two runs coincide step for step until the
# loose one stops, so a thin line on top would hide the shorter run completely.
lines!(ax, loose.step, distance(loose.pressure); color = :blue, width = 3.2,
       label = raw"$\mathtt{pressure\_tolerance} = 10^{-2}$")
lines!(ax, tight.step, distance(tight.pressure); color = :orange, width = 1.4,
       label = raw"$10^{-4}$ (default)")

# The two bands the runs accept, each named in the legend by its dash pattern and set at its
# own end by its value: a dashed line nobody can name is the reader's first question. The
# loose band is named at the right, where the curve stays below it; the tight one at the
# left, where the curve is two decades above it.
threshold!(ax, 1e-2; color = :blue, label = raw"$10^{-2}$ band", note = raw"$10^{-2}$")
threshold!(ax, 1e-4; color = :orange, label = raw"$10^{-4}$ band", note = raw"$10^{-4}$",
           note_beside = :below, note_at = 0.66)

# Where each run stops, and why it stops there: the loose run enters its band early, the
# default run keeps compressing an order of magnitude longer.
arrow!(ax, (loose_step * 1.28, 3.0e-2), (loose_step, 1.15e-2); color = :blue)
text!(ax, loose_step * 1.30, 3.4e-2, raw"stops at $1.0\times10^{4}$ steps"; color = :blue,
      size = 9.5)
arrow!(ax, (tight_step * 0.68, 3.4e-4), (tight_step, 1.7e-5); color = :orange)
text!(ax, tight_step * 0.69, 4.0e-4, raw"stops at $6.8\times10^{4}$ steps"; color = :orange,
      size = 9.5)

legend!(ax; at = (0.30, 0.76))   # the empty band under the 1e-4 line, left of the arrow

save(fig, figure_path("pack/options/pressure-tolerance.svg"))
println("wrote pressure-tolerance.svg: loose run stops at step $(Int(loose_step)), " *
        "default run at $(Int(tight_step))")
