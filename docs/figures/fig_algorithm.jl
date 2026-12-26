# docs/src/pack/options/algorithm/algorithm.svg — FIRE and damped dynamics on the same run,
# and the two single-algorithm pages damped.svg and (with fig_fire.jl) fire.svg.
#
#   julia --project=. docs/figures/runs/default_run.jl
#   julia --project=. docs/figures/runs/damped_default.jl
#   julia --project=. docs/figures/fig_algorithm.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, arrow!, legend!, save
trace_fire = read_trace(joinpath(DATA_ROOT, "default_run.csv"))
trace_damped = read_trace(joinpath(DATA_ROOT, "damped_default.csv"))

function draw_energy_figure(series, name; width = 780, annotations = true)
    index_step_last = maximum(maximum(curve[1].index_step) for curve in series)
    plot_figure = figure(width = width, height = 410)
    plot_axis = axis!(plot_figure, 0.14, 0.15, 0.835, 0.79; x_limits = (0, index_step_last),
                      y_limits = (1e-24, 1e-2), y_scale = :log, x_label = raw"step",
                      y_label = raw"$K$")
    for (data, color, label) in series
        lines!(plot_axis, data.index_step, data.energy_kinetic_mean; color = color,
               width = 1.3, label = label)
    end
    if annotations
        # Two algorithms, two behaviors: the adaptive step of FIRE drives the energy to
        # machine level, while the contact dashpots leave a finite floor.
        if length(series) > 1
            arrow!(plot_axis, (index_step_last * 0.06, 1.2e-6),
                   (maximum(trace_fire.index_step) * 0.70, 3e-22); color = :blue)
            text!(plot_axis, index_step_last * 0.07, 1.8e-6,
                  "FIRE: the adaptive step reaches machine level"; size = 9.5)
            arrow!(plot_axis, (index_step_last * 0.50, 6e-5),
                   (index_step_last * 0.66, 3e-14); color = :green)
            text!(plot_axis, index_step_last * 0.51, 1e-4,
                  raw"dashpots leave a floor: $2\times10^{6}$ steps"; size = 9.5)
        else
            arrow!(plot_axis, (index_step_last * 0.28, 6e-5),
                   (index_step_last * 0.55, 3e-16); color = :green)
            text!(plot_axis, index_step_last * 0.29, 1e-4,
                  raw"each plateau is one trial: the dashpots leave a floor at $10^{-14}$";
                  size = 9.5)
        end
    end
    legend!(plot_axis; anchor = "north west")
    path = build_path_figure(name)
    save(plot_figure, path)
    println("wrote ", name)
end

draw_energy_figure([(trace_fire, :blue, "FIRE"),
                    (trace_damped, :green, raw"$\mathtt{DampedDynamics}()$")],
                   "pack/options/algorithm/algorithm.svg")
draw_energy_figure([(trace_damped, :green, raw"$\mathtt{DampedDynamics}()$")],
                   "pack/options/algorithm/DampedDynamics/damped.svg")
