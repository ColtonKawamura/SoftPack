# docs/src/pack/options/target/pressure.svg — the compression staircase of the default run.
#
#   julia --project=. docs/figures/runs/default_run.jl
#   julia --project=. docs/figures/fig_target_pressure.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, scatter!, band!, text!, arrow!, save
data = read_trace(joinpath(DATA_ROOT, "default_run.csv"))

plot_figure = figure(width = 780, height = 430)
plot_axis = axis!(plot_figure, 0.125, 0.15, 0.845, 0.79;
                  x_limits = (0.25, 0.85), y_limits = (1e-7, 1e-2), y_scale = :log,
                  x_label = raw"$\varphi$", y_label = raw"$P\,d^{2-D}/k$")
band!(plot_axis; limit_lower = 1e-4 * (1 - 1e-4), limit_upper = 1e-4 * (1 + 1e-4),
      color = :orange, opacity = 0.35)
lines!(plot_axis, data.fraction_packing, data.pressure; color = :blue, width = 1.3)
scatter!(plot_axis, [last(data.fraction_packing)], [last(data.pressure)]; color = :red,
         size = 4.2)

# The staircase is the protocol: compress, let the packing come to rest, compress again. The
# band at the top is where the run is allowed to stop, and the dot is the step that landed
# in it.
arrow!(plot_axis, (0.36, 2e-4), (0.42, 1.3e-6); color = :black)
text!(plot_axis, 0.345, 2.4e-4, "each drop: one compression trial"; size = 9.5)
arrow!(plot_axis, (0.45, 3e-4), (0.70, 1.05e-4), color = :orange)
text!(plot_axis, 0.44, 3.6e-4,
      raw"target band, $|P-P_\mathrm{target}|\le 10^{-4}P_\mathrm{target}$"; size = 9.5,
      color = :orange)
arrow!(plot_axis, (0.62, 2e-6), (last(data.fraction_packing), last(data.pressure));
       color = :red)
text!(plot_axis, 0.60, 2.6e-6, "final step: inside the band"; color = :red, size = 9.5)

save(plot_figure, build_path_figure("pack/options/target/pressure.svg"))
println("wrote target/pressure.svg: ends at ", last(data.fraction_packing), ", ",
        last(data.pressure))
