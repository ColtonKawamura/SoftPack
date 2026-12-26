# docs/src/pack/options/tolerance-pressure.svg — how close a run gets to the target
# pressure.
#
#   julia --project=. docs/figures/runs/default_run.jl
#   julia --project=. docs/figures/runs/tolerance_pressure.jl
#   julia --project=. docs/figures/fig_tolerance_pressure.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, arrow!, threshold!, legend!, save
const PRESSURE_TARGET = 1e-4

trace_loose = read_trace(joinpath(DATA_ROOT, "tolerance_pressure_1e-2.csv"))
trace_tight = read_trace(joinpath(DATA_ROOT, "default_run.csv"))
index_step_last = maximum(trace_tight.index_step)
index_step_last_loose = last(trace_loose.index_step)
index_step_last_tight = last(trace_tight.index_step)

compute_pressure_distance(pressures) = abs.(pressures .- PRESSURE_TARGET) ./ PRESSURE_TARGET

plot_figure = figure(width = 800, height = 430)
plot_axis = axis!(plot_figure, 0.115, 0.15, 0.855, 0.77;
                  x_limits = (0, index_step_last), y_limits = (1e-6, 1e2), y_scale = :log,
                  x_label = raw"step",
                  y_label = raw"$|P-P_{\mathrm{target}}|\,/\,P_{\mathrm{target}}$")
# The loose run is drawn wide and underneath: the two runs coincide step for step until the
# loose one stops, so a thin line on top would hide the shorter run completely.
lines!(plot_axis, trace_loose.index_step, compute_pressure_distance(trace_loose.pressure);
       color = :blue, width = 3.2, label = raw"$\mathtt{tolerance\_pressure} = 10^{-2}$")
lines!(plot_axis, trace_tight.index_step, compute_pressure_distance(trace_tight.pressure);
       color = :orange, width = 1.4, label = raw"$10^{-4}$ (default)")

# The two bands the runs accept, each named in the legend by its dash pattern and set at its
# own end by its value: a dashed line nobody can name is the reader's first question. The
# loose band is named at the right, where the curve stays below it; the tight one at the
# left, where the curve is two decades above it.
threshold!(plot_axis, 1e-2; color = :blue, label = raw"$10^{-2}$ band",
           note = raw"$10^{-2}$")
threshold!(plot_axis, 1e-4; color = :orange, label = raw"$10^{-4}$ band",
           note = raw"$10^{-4}$", note_side = :below, note_position = 0.66)

# Where each run stops: the loose run at the first compression trial that comes to rest
# inside its band, the default run a few trials later. Both step counts are read from the
# data, so a remeasured run relabels itself.
format_step(index_step) = replace(string(Int(index_step)), r"(?<=\d)(?=(\d{3})+$)" => ",")
for (trace, color) in ((trace_loose, :blue), (trace_tight, :orange))
    index_step_end = last(trace.index_step)
    distance_end = last(compute_pressure_distance(trace.pressure))
    text!(plot_axis, index_step_last * 0.80, distance_end,
          "stops at step " * format_step(index_step_end); color = color, size = 9.5,
          anchor = "end", y_offset = 3.0)
    arrow!(plot_axis, (index_step_last * 0.81, distance_end),
           (index_step_end * 0.986, distance_end); color = color)
end

# the empty band under the 1e-4 line, left of the arrow
legend!(plot_axis; position = (0.30, 0.76))

save(plot_figure, build_path_figure("pack/options/tolerance-pressure.svg"))
println("wrote tolerance-pressure.svg: loose run stops at step " *
        "$(Int(index_step_last_loose)), " *
        "default run at $(Int(index_step_last_tight))")
