# docs/src/pack/options/convergence/criterion-kinetic.svg and criterion-leiden.svg — the two
# alternative criteria through the default 256-disk run, against their thresholds.
#
#   julia --project=. docs/figures/runs/criteria.jl
#   julia --project=. docs/figures/fig_criteria.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, arrow!, threshold!, legend!, save
kinetic = read_trace(joinpath(DATA_ROOT, "criterion_kinetic.csv"))
leiden = read_trace(joinpath(DATA_ROOT, "criterion_leiden.csv"))

# KineticEnergy compares the mean kinetic energy with `tolerance * P_target * d_ref^D`, and
# LeidenAcceleration the largest reduced acceleration with `tolerance * k d_ref / m_ref`; with
# this run's units (k = d_ref = m_ref = 1, P_target = 1e-4) the plotted quantity is the
# measured one divided by that scale.
energy_scale = 1e-4

# --- the kinetic-energy test -------------------------------------------------
fig = figure(width = 780, height = 410)
ax = axis!(fig, 0.135, 0.15, 0.845, 0.79;
           xlim = (0, maximum(kinetic.step)), ylim = (1e-24, 1e-2), yscale = :log,
           xlabel = raw"step",
           ylabel = raw"$K\,/\,(P_{\mathrm{target}}\,d_{\mathrm{ref}}^{D})$")
lines!(ax, kinetic.step, kinetic.energy ./ energy_scale; color = :blue, width = 1.3)
threshold!(ax, 1e-8; color = :orange, label = raw"$\varepsilon = 10^{-8}$", note = "threshold")
arrow!(ax, (maximum(kinetic.step) * 0.72, 1.2e-3), (last(kinetic.step), 2.4e-17); color = :blue)
text!(ax, maximum(kinetic.step) * 0.71, 1.6e-3, "run stops at the end"; color = :blue, size = 9.5)
legend!(ax; anchor = "north west")
save(fig, figure_path("pack/options/convergence/criterion-kinetic.svg"))
println("wrote criterion-kinetic.svg: last step $(Int(last(kinetic.step)))")

# --- the Leiden test ---------------------------------------------------------
fig = figure(width = 780, height = 410)
ax = axis!(fig, 0.145, 0.15, 0.835, 0.79;
           xlim = (0, maximum(leiden.step)), ylim = (1e-13, 1e4), yscale = :log,
           xlabel = raw"step",
           ylabel = raw"$\mathrm{max}_i\,|F_i|\,m_i^{-1}\,/\,(k\,d_{\mathrm{ref}}/m_{\mathrm{ref}})$")
lines!(ax, leiden.step, leiden.acceleration; color = :blue, width = 1.3)
threshold!(ax, 1e-10; color = :orange, label = raw"$\varepsilon = 10^{-10}$", note = "threshold",
           note_beside = :below)
# The sawtooth is the protocol itself: each trial restarts every particle from rest, so the
# acceleration drops out of the threshold and climbs back as the box is compressed again.
arrow!(ax, (maximum(leiden.step) * 0.30, 3e1), (maximum(leiden.step) * 0.34, 2e-10);
       color = :black)
text!(ax, maximum(leiden.step) * 0.31, 6e1,
      "each drop: a trial comes to rest inside the threshold"; size = 9.5)
arrow!(ax, (maximum(leiden.step) * 0.80, 3e1), (last(leiden.step), 2.3e-10); color = :blue)
text!(ax, maximum(leiden.step) * 0.79, 6e1, "run stops at the end"; color = :blue, size = 9.5)
legend!(ax; anchor = "north west")
save(fig, figure_path("pack/options/convergence/criterion-leiden.svg"))
println("wrote criterion-leiden.svg: last step $(Int(last(leiden.step)))")
