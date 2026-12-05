# docs/src/pack/options/algorithm/DampedDynamics/damping/*.svg — the three damping models
# on the same run, once with all three and once per model highlighted.
#
#   julia --project=. docs/figures/runs/damping_models.jl
#   julia --project=. docs/figures/fig_damping.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, arrow!, legend!, save
const MODELS = [
    ("contact", "damping_contact_damping.csv", :blue, raw"$\mathtt{ContactDamping}()$",
     raw"restitution $0.98$"),
    ("viscous", "damping_viscous_rate.csv", :orange, raw"$\mathtt{ViscousRate}()$",
     raw"rate $0.5$ on the rate of strain"),
    ("relative", "damping_relative_velocity.csv", :purple,
     raw"$\mathtt{RelativeVelocityDamping}()$", raw"rate $0.5$ on the relative velocity"),
]

series = [read_trace(joinpath(DATA_ROOT, file)) for (_, file, _, _, _) in MODELS]
last_step = maximum(maximum(s.step) for s in series)

function damping_figure(highlight, name)
    fig = figure(width = 780, height = 430)
    ax = axis!(fig, 0.14, 0.15, 0.835, 0.79;
               xlim = (0, last_step), ylim = (1e-24, 1e-3), yscale = :log,
               xlabel = raw"step", ylabel = raw"$K$")
    for (k, (_, _, color, label, _)) in enumerate(MODELS)
        shade = highlight === nothing || highlight == k ? color : :gray
        lines!(ax, series[k].step, series[k].energy; color = shade,
               width = highlight === k ? 2.0 : 1.3, label = label)
    end
    # Each model is named with its own parameter, in the headroom above the curves: the page
    # is a choice between the three, and the legend alone leaves the reader matching colors.
    if highlight === nothing
        arrow!(ax, (last_step * 0.50, 1.2e-4), (last_step * 0.62, 2e-17); color = :purple)
        text!(ax, last_step * 0.42, 1.6e-4, raw"relative velocity, rate $0.5$"; size = 9.5)
        arrow!(ax, (last_step * 0.20, 1.2e-4), (last_step * 0.26, 1e-11); color = :blue)
        text!(ax, last_step * 0.12, 1.6e-4, raw"contact, restitution $0.98$"; size = 9.5)
    else
        arrow!(ax, (last_step * 0.42, 1.2e-4), (last_step * 0.52, 1e-13);
               color = MODELS[highlight][3])
        text!(ax, last_step * 0.34, 1.6e-4, MODELS[highlight][5]; size = 9.5,
              color = MODELS[highlight][3])
    end
    legend!(ax; anchor = "north east")
    save(fig, figure_path("pack/options/algorithm/DampedDynamics/damping/" * name))
    println("wrote ", name)
end

damping_figure(nothing, "damping.svg")
damping_figure(1, "damping-blue.svg")
damping_figure(2, "damping-orange.svg")
damping_figure(3, "damping-purple.svg")
