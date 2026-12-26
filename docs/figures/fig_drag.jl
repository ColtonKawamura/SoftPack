# docs/src/pack/options/algorithm/DampedDynamics/drag_model/StokesDrag.svg — packing fraction
# against step for the three drag settings.
#
#   julia --project=. docs/figures/runs/drag.jl
#   julia --project=. docs/figures/fig_drag.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, arrow!, legend!, save
trace_no_drag = read_trace(joinpath(DATA_ROOT, "default_run.csv"))
trace_drag_always = read_trace(joinpath(DATA_ROOT, "drag_always.csv"))
trace_drag_compression = read_trace(joinpath(DATA_ROOT, "drag_compression.csv"))
index_step_last = maximum((maximum(trace_no_drag.index_step),
                           maximum(trace_drag_always.index_step),
                           maximum(trace_drag_compression.index_step)))

plot_figure = figure(width = 780, height = 420)
plot_axis = axis!(plot_figure, 0.13, 0.15, 0.845, 0.79;
                  x_limits = (0, index_step_last), y_limits = (0.2, 0.9),
                  x_label = raw"step", y_label = raw"$\varphi$")
lines!(plot_axis, trace_no_drag.index_step, trace_no_drag.fraction_packing; color = :gray,
       width = 1.6, label = "no drag")
# The two drag settings land on the same stalled fraction, so the blue one is drawn wide and
# underneath; a thin blue line on top of the red would be invisible.
lines!(plot_axis, trace_drag_compression.index_step,
       trace_drag_compression.fraction_packing; color = :blue, width = 3.0,
       label = raw"$\mathtt{active\_during} = \mathtt{:compression}$")
lines!(plot_axis, trace_drag_always.index_step, trace_drag_always.fraction_packing;
       color = :red, width = 1.4, label = raw"$\mathtt{active\_during} = \mathtt{:always}$")

# The figure's point: with drag at this rate the particles barely move, so the pressure
# never reaches the band and the run never compresses. Only the no-drag run fills the box.
arrow!(plot_axis, (index_step_last * 0.30, 0.42), (index_step_last * 0.22, 0.27);
       color = :red)
text!(plot_axis, index_step_last * 0.31, 0.44,
      raw"drag holds the disks still: $\varphi$ stalls at $0.26$ until the step cap";
      size = 9.5)
arrow!(plot_axis, (index_step_last * 0.30, 0.73),
       (maximum(trace_no_drag.index_step) * 0.94, 0.845); color = :gray)
text!(plot_axis, index_step_last * 0.31, 0.71, raw"no drag: the box compresses to $0.84$";
      size = 9.5)

legend!(plot_axis; anchor = "north west")

save(plot_figure,
     build_path_figure("pack/options/algorithm/DampedDynamics/drag_model/drag.svg"))
println("wrote drag.svg: no drag $(last(trace_no_drag.fraction_packing)), drag " *
        "$(last(trace_drag_always.fraction_packing))")
