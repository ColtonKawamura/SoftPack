# docs/src/pack/options/algorithm/DampedDynamics/damping/*.svg — the three damping models
# on the same run, once with all three and once per model highlighted.
#
#   julia --project=. docs/figures/runs/damping_models.jl
#   julia --project=. docs/figures/fig_damping.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack

const MODELS = [
    ("contact", "damping_contact_damping.csv", :blue, raw"$\mathtt{ContactDamping}()$"),
    ("viscous", "damping_viscous_rate.csv", :orange, raw"$\mathtt{ViscousRate}()$"),
    ("relative", "damping_relative_velocity.csv", :purple,
     raw"$\mathtt{RelativeVelocityDamping}()$"),
]

series = [read_trace(joinpath(DATA_ROOT, file)) for (_, file, _, _) in MODELS]
last_step = maximum(maximum(s.step) for s in series)

function damping_figure(highlight, name)
    fig = figure(width = 760, height = 400)
    ax = axis!(fig, 0.13, 0.16, 0.82, 0.76;
               xlim = (0, last_step), ylim = (1e-24, 1e-5), yscale = :log,
               xlabel = raw"step", ylabel = raw"$K$")
    for (k, (_, _, color, label)) in enumerate(MODELS)
        shade = highlight === nothing || highlight == k ? color : :gray
        lines!(ax, series[k].step, series[k].energy; color = shade, label = label)
    end
    legend!(ax)
    save(fig, figure_path("pack/options/algorithm/DampedDynamics/damping/" * name))
    println("wrote ", name)
end

damping_figure(nothing, "damping.svg")
damping_figure(1, "damping-blue.svg")
damping_figure(2, "damping-orange.svg")
damping_figure(3, "damping-purple.svg")
