# docs/src/pack/options/algorithm/fire.svg — FIRE on the default 256-disk run.
#
#   julia --project=. docs/figures/runs/default_run.jl
#   julia --project=. docs/figures/fig_fire.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, arrow!, save
data = read_trace(joinpath(DATA_ROOT, "default_run.csv"))

fig = figure(width = 780, height = 410)
ax = axis!(fig, 0.14, 0.15, 0.835, 0.79;
           xlim = (0, maximum(data.step)), ylim = (1e-24, 1e-3), yscale = :log,
           xlabel = raw"step", ylabel = raw"$K$")
lines!(ax, data.step, data.energy; color = :blue, width = 1.3)

# FIRE never settles on a floor inside a trial: the step keeps growing while the power stays
# positive, so the curve drops straight through the decades until the trial ends.
step_max = maximum(data.step)
arrow!(ax, (step_max * 0.22, 1.2e-4), (step_max * 0.20, 2e-20); color = :blue)
text!(ax, step_max * 0.23, 1.6e-4,
      raw"the step grows while $F\cdot v > 0$"; size = 9.5)
arrow!(ax, (step_max * 0.72, 1.2e-4), (last(data.step), 4e-23); color = :blue)
text!(ax, step_max * 0.71, 1.6e-4, "run stops at the end"; color = :blue, size = 9.5)

save(fig, figure_path("pack/options/algorithm/fire.svg"))
println("wrote fire.svg: last step $(Int(step_max)), K $(last(data.energy))")
