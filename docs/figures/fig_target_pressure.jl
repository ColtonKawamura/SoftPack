# docs/src/pack/options/target/pressure.svg — the compression staircase of the default run.
#
#   julia --project=. docs/figures/runs/default_run.jl
#   julia --project=. docs/figures/fig_target_pressure.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, scatter!, band!, text!, arrow!, save
data = read_trace(joinpath(DATA_ROOT, "default_run.csv"))

fig = figure(width = 780, height = 430)
ax = axis!(fig, 0.125, 0.15, 0.845, 0.79;
           xlim = (0.25, 0.85), ylim = (1e-7, 1e-2), yscale = :log,
           xlabel = raw"$\varphi$", ylabel = raw"$P\,d^{2-D}/k$")
band!(ax; y0 = 1e-4 * (1 - 1e-4), y1 = 1e-4 * (1 + 1e-4), color = :orange, alpha = 0.35)
lines!(ax, data.fraction, data.pressure; color = :blue, width = 1.3)
scatter!(ax, [last(data.fraction)], [last(data.pressure)]; color = :red, size = 4.2)

# The staircase is the protocol: compress, let the packing come to rest, compress again. The
# band at the top is where the run is allowed to stop, and the dot is the step that landed in
# it.
arrow!(ax, (0.36, 2e-4), (0.42, 1.3e-6); color = :black)
text!(ax, 0.345, 2.4e-4, "each drop: one compression trial"; size = 9.5)
arrow!(ax, (0.45, 3e-4), (0.70, 1.05e-4), color = :orange)
text!(ax, 0.44, 3.6e-4, raw"target band, $|P-P_\mathrm{target}|\le 10^{-4}P_\mathrm{target}$";
      size = 9.5, color = :orange)
arrow!(ax, (0.62, 2e-6), (last(data.fraction), last(data.pressure)); color = :red)
text!(ax, 0.60, 2.6e-6, "final step: inside the band"; color = :red, size = 9.5)

save(fig, figure_path("pack/options/target/pressure.svg"))
println("wrote target/pressure.svg: ends at ", last(data.fraction), ", ",
        last(data.pressure))
