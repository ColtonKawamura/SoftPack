# docs/src/pack/options/convergence/criterion-kinetic.svg and criterion-leiden.svg — the two
# alternative criteria through the same 128-disk run, against their thresholds.
#
#   julia --project=. docs/figures/runs/criteria.jl
#   julia --project=. docs/figures/fig_criteria.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack

kinetic = read_trace(joinpath(DATA_ROOT, "criterion_kinetic.csv"))
leiden = read_trace(joinpath(DATA_ROOT, "criterion_leiden.csv"))

# KineticEnergy compares the mean kinetic energy with `tolerance * P_target * d_ref^D`, and
# LeidenAcceleration the largest reduced acceleration with `tolerance * k d_ref / m_ref`; with
# this run's units (k = d_ref = m_ref = 1, P_target = 1e-4) the plotted quantity is the
# measured one divided by that scale.
energy_scale = 1e-4
fig = figure(width = 760, height = 400)
ax = axis!(fig, 0.135, 0.16, 0.82, 0.76;
           xlim = (0, maximum(kinetic.step)), ylim = (1e-24, 1e-4), yscale = :log,
           xlabel = raw"step",
           ylabel = raw"$K\,/\,(P_{\mathrm{target}}\,d_{\mathrm{ref}}^{D})$")
lines!(ax, kinetic.step, kinetic.energy ./ energy_scale; color = :blue)
lines!(ax, (0, maximum(kinetic.step)), (1e-8, 1e-8); color = :orange, width = 1.2,
       dash = [6.0, 4.0])
save(fig, figure_path("pack/options/convergence/criterion-kinetic.svg"))
println("wrote criterion-kinetic.svg")

fig = figure(width = 760, height = 400)
ax = axis!(fig, 0.145, 0.16, 0.81, 0.76;
           xlim = (0, maximum(leiden.step)), ylim = (1e-12, 1e2), yscale = :log,
           xlabel = raw"step",
           ylabel = raw"$\mathrm{max}_i\,|F_i|\,m_i^{-1}\,/\,(k\,d_{\mathrm{ref}}/m_{\mathrm{ref}})$")
lines!(ax, leiden.step, leiden.acceleration; color = :blue)
lines!(ax, (0, maximum(leiden.step)), (1e-10, 1e-10); color = :orange, width = 1.2,
       dash = [6.0, 4.0])
save(fig, figure_path("pack/options/convergence/criterion-leiden.svg"))
println("wrote criterion-leiden.svg")
