# docs/src/pack/options/timestep/timestep.svg — two fixed steps on the same run.
#
#   julia --project=. docs/figures/runs/timestep.jl
#   julia --project=. docs/figures/fig_timestep.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, legend!, save
fine = read_trace(joinpath(DATA_ROOT, "timestep_0.05.csv"))
coarse = read_trace(joinpath(DATA_ROOT, "timestep_0.5.csv"))
last_step = maximum((maximum(fine.step), maximum(coarse.step)))

# Both traces fill the panel, so the top two decades are headroom: the key and the two labels
# name the runs there, in the color of the run each one describes.
fig = figure(width = 780, height = 430)
ax = axis!(fig, 0.14, 0.15, 0.835, 0.79;
           xlim = (0, last_step), ylim = (1e-24, 1e2), yscale = :log,
           xlabel = raw"step", ylabel = raw"$K$")
lines!(ax, fine.step, fine.energy; color = :blue, width = 1.3, label = raw"$0.05\,\tau$")
lines!(ax, coarse.step, coarse.energy; color = :red, width = 1.3, label = raw"$0.5\,\tau$")

# The coarse step cannot resolve the collision, so its run never meets the force test: it
# spends six times as many steps and ends at the cap, still unconverged.
text!(ax, last_step * 0.30, 3e-1, raw"fine step: converges at $4.9\times10^{4}$ steps";
      color = :blue, size = 9.5)
text!(ax, last_step * 0.99, 3e-1, raw"coarse step: $3\times10^{5}$ steps, not converged";
      color = :red, size = 9.5, anchor = "end")
legend!(ax; at = (0.02, 0.04))

save(fig, figure_path("pack/options/timestep/timestep.svg"))
println("wrote timestep.svg: fine ends at $(Int(last(fine.step))), coarse at ",
        "$(Int(last(coarse.step))), K $(last(coarse.energy))")
