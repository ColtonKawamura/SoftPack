# docs/src/pack/options/algorithm/algorithm.svg — FIRE and damped dynamics on the same run,
# and the two single-algorithm pages damped.svg and (with fig_fire.jl) fire.svg.
#
#   julia --project=. docs/figures/runs/default_run.jl
#   julia --project=. docs/figures/runs/damped_default.jl
#   julia --project=. docs/figures/fig_algorithm.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack

fire = read_trace(joinpath(DATA_ROOT, "default_run.csv"))
damped = read_trace(joinpath(DATA_ROOT, "damped_default.csv"))

function energy_figure(series, name; width = 760)
    fig = figure(width = width, height = 400)
    ax = axis!(fig, 0.13, 0.16, 0.82, 0.76;
               xlim = (0, maximum(maximum(s[1].step) for s in series)),
               ylim = (1e-24, 1e-5), yscale = :log,
               xlabel = raw"step", ylabel = raw"$K$")
    for (data, color, label) in series
        lines!(ax, data.step, data.energy; color = color, label = label)
    end
    legend!(ax)
    path = figure_path(name)
    save(fig, path)
    println("wrote ", name)
end

energy_figure([(fire, :blue, "FIRE"), (damped, :green, raw"$\mathtt{DampedDynamics}()$")],
              "pack/options/algorithm/algorithm.svg")
energy_figure([(damped, :green, raw"$\mathtt{DampedDynamics}()$")],
              "pack/options/algorithm/DampedDynamics/damped.svg")
