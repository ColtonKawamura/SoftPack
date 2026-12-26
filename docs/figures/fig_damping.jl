# docs/src/pack/options/algorithm/DampedDynamics/damping_model/*.svg — the three damping models
# on the same run, once with all three and once per model highlighted.
#
#   julia --project=. docs/figures/runs/damping_models.jl
#   julia --project=. docs/figures/fig_damping.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, arrow!, legend!, save
const DAMPING_MODELS = [
    ("contact", "damping_contact_damping.csv", :blue, raw"$\mathtt{ContactDamping}()$",
     raw"restitution $0.98$"),
    ("viscous", "damping_viscous_rate.csv", :orange, raw"$\mathtt{ViscousRate}()$",
     raw"rate $0.5$ on the rate of strain"),
    ("relative", "damping_relative_velocity.csv", :purple,
     raw"$\mathtt{RelativeVelocityDamping}()$", raw"rate $0.5$ on the relative velocity"),
]

series = [read_trace(joinpath(DATA_ROOT, file)) for (_, file, _, _, _) in DAMPING_MODELS]
index_step_last = maximum(maximum(trace.index_step) for trace in series)

function draw_damping_figure(index_highlighted, name)
    plot_figure = figure(width = 780, height = 430)
    plot_axis = axis!(plot_figure, 0.14, 0.15, 0.835, 0.79; x_limits = (0, index_step_last),
                      y_limits = (1e-24, 1e-3), y_scale = :log, x_label = raw"step",
                      y_label = raw"$K$")
    for (index_series, (_, _, color, label, _)) in enumerate(DAMPING_MODELS)
        line_color = index_highlighted === nothing || index_highlighted == index_series ?
                     color :
                     :gray
        lines!(plot_axis, series[index_series].index_step,
               series[index_series].energy_kinetic_mean; color = line_color,
               width = index_highlighted === index_series ? 2.0 : 1.3, label = label)
    end
    # Each model is named with its own parameter, in the headroom above the curves: the page
    # is a choice between the three, and the legend alone leaves the reader matching colors.
    if index_highlighted === nothing
        arrow!(plot_axis, (index_step_last * 0.50, 1.2e-4), (index_step_last * 0.62, 2e-17);
               color = :purple)
        text!(plot_axis, index_step_last * 0.42, 1.6e-4, raw"relative velocity, rate $0.5$";
              size = 9.5)
        arrow!(plot_axis, (index_step_last * 0.20, 1.2e-4), (index_step_last * 0.26, 1e-11);
               color = :blue)
        text!(plot_axis, index_step_last * 0.12, 1.6e-4, raw"contact, restitution $0.98$";
              size = 9.5)
    else
        arrow!(plot_axis, (index_step_last * 0.42, 1.2e-4), (index_step_last * 0.52, 1e-13);
               color = DAMPING_MODELS[index_highlighted][3])
        text!(plot_axis, index_step_last * 0.34, 1.6e-4,
              DAMPING_MODELS[index_highlighted][5]; size = 9.5,
              color = DAMPING_MODELS[index_highlighted][3])
    end
    legend!(plot_axis; anchor = "north east")
    save(plot_figure,
         build_path_figure("pack/options/algorithm/DampedDynamics/damping_model/" * name))
    println("wrote ", name)
end

draw_damping_figure(nothing, "damping.svg")
draw_damping_figure(1, "damping-blue.svg")
draw_damping_figure(2, "damping-orange.svg")
draw_damping_figure(3, "damping-purple.svg")
