# docs/src/pack/options/algorithm/algorithm.svg — FIRE and damped dynamics on the same run,
# and the two single-algorithm pages damped.svg and (with fig_fire.jl) fire.svg.
#
#   julia --project=. docs/figures/runs/default_run.jl
#   julia --project=. docs/figures/runs/damped_default.jl
#   julia --project=. docs/figures/fig_algorithm.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, arrow!, legend!, save
fire = read_trace(joinpath(DATA_ROOT, "default_run.csv"))
damped = read_trace(joinpath(DATA_ROOT, "damped_default.csv"))

function energy_figure(series, name; width = 780, annotations = true)
    last_step = maximum(maximum(s[1].step) for s in series)
    fig = figure(width = width, height = 410)
    ax = axis!(fig, 0.14, 0.15, 0.835, 0.79;
               xlim = (0, last_step), ylim = (1e-24, 1e-2), yscale = :log,
               xlabel = raw"step", ylabel = raw"$K$")
    for (data, color, label) in series
        lines!(ax, data.step, data.energy; color = color, width = 1.3, label = label)
    end
    if annotations
        # Two algorithms, two behaviors: the adaptive step of FIRE drives the energy to
        # machine level, while the contact dashpots leave a finite floor.
        if length(series) > 1
            arrow!(ax, (last_step * 0.06, 1.2e-6), (maximum(fire.step) * 0.70, 3e-22);
                   color = :blue)
            text!(ax, last_step * 0.07, 1.8e-6, "FIRE: the adaptive step reaches machine level";
                  size = 9.5)
            arrow!(ax, (last_step * 0.50, 6e-5), (last_step * 0.66, 3e-14); color = :green)
            text!(ax, last_step * 0.51, 1e-4,
                  raw"dashpots leave a floor: $2\times10^{6}$ steps"; size = 9.5)
        else
            arrow!(ax, (last_step * 0.28, 6e-5), (last_step * 0.55, 3e-16); color = :green)
            text!(ax, last_step * 0.29, 1e-4,
                  raw"each plateau is one trial: the dashpots leave a floor at $10^{-14}$";
                  size = 9.5)
        end
    end
    legend!(ax; anchor = "north west")
    path = figure_path(name)
    save(fig, path)
    println("wrote ", name)
end

energy_figure([(fire, :blue, "FIRE"), (damped, :green, raw"$\mathtt{DampedDynamics}()$")],
              "pack/options/algorithm/algorithm.svg")
energy_figure([(damped, :green, raw"$\mathtt{DampedDynamics}()$")],
              "pack/options/algorithm/DampedDynamics/damped.svg")
