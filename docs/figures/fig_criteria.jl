# docs/src/pack/options/convergence_criteria/criterion-kinetic.svg and criterion-leiden.svg — the two
# alternative criteria through the default 256-disk run, against their thresholds.
#
#   julia --project=. docs/figures/runs/criteria.jl
#   julia --project=. docs/figures/fig_criteria.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, arrow!, threshold!, legend!, save
trace_kinetic = read_trace(joinpath(DATA_ROOT, "criterion_kinetic.csv"))
trace_leiden = read_trace(joinpath(DATA_ROOT, "criterion_leiden.csv"))

# KineticEnergy compares the mean kinetic energy with
# `tolerance_energy * P_target * d_ref^D`, and LeidenAcceleration the largest reduced
# acceleration with `tolerance_acceleration * k d_ref / m_ref`;
# with this run's units (k = d_ref = m_ref = 1, P_target = 1e-4) the plotted quantity is the
# measured one divided by that scale.
scale_energy = 1e-4

# --- the kinetic-energy test -------------------------------------------------
plot_figure = figure(width = 780, height = 410)
plot_axis = axis!(plot_figure, 0.135, 0.15, 0.845, 0.79;
                  x_limits = (0, maximum(trace_kinetic.index_step)),
                  y_limits = (1e-24, 1e-2), y_scale = :log, x_label = raw"step",
                  y_label = raw"$K\,/\,(P_{\mathrm{target}}\,d_{\mathrm{ref}}^{D})$")
lines!(plot_axis, trace_kinetic.index_step,
       trace_kinetic.energy_kinetic_mean ./ scale_energy; color = :blue, width = 1.3)
threshold!(plot_axis, 1e-8; color = :orange, label = raw"$\varepsilon = 10^{-8}$",
           note = "threshold")
arrow!(plot_axis, (maximum(trace_kinetic.index_step) * 0.72, 1.2e-3),
       (last(trace_kinetic.index_step), 2.4e-17); color = :blue)
text!(plot_axis, maximum(trace_kinetic.index_step) * 0.71, 1.6e-3, "run stops at the end";
      color = :blue, size = 9.5)
legend!(plot_axis; anchor = "north west")
save(plot_figure,
     build_path_figure("pack/options/convergence_criteria/criterion-kinetic.svg"))
println("wrote criterion-kinetic.svg: last step $(Int(last(trace_kinetic.index_step)))")

# --- the Leiden test ---------------------------------------------------------
plot_figure = figure(width = 780, height = 410)
plot_axis = axis!(
    plot_figure, 0.145, 0.15, 0.835, 0.79; x_limits = (0, maximum(trace_leiden.index_step)),
    y_limits = (1e-13, 1e4), y_scale = :log, x_label = raw"step",
    y_label =
        raw"$\mathrm{max}_i\,|F_i|\,m_i^{-1}\,/\,(k\,d_{\mathrm{ref}}/m_{\mathrm{ref}})$")
lines!(plot_axis, trace_leiden.index_step, trace_leiden.acceleration_max; color = :blue,
       width = 1.3)
threshold!(plot_axis, 1e-10; color = :orange, label = raw"$\varepsilon = 10^{-10}$",
           note = "threshold", note_side = :below)
# The sawtooth is the protocol itself: each trial restarts every particle from rest, so the
# acceleration drops out of the threshold and climbs back as the box is compressed again.
arrow!(plot_axis, (maximum(trace_leiden.index_step) * 0.30, 3e1),
       (maximum(trace_leiden.index_step) * 0.34, 2e-10); color = :black)
text!(plot_axis, maximum(trace_leiden.index_step) * 0.31, 6e1,
      "each drop: a trial comes to rest inside the threshold"; size = 9.5)
arrow!(plot_axis, (maximum(trace_leiden.index_step) * 0.80, 3e1),
       (last(trace_leiden.index_step), 2.3e-10); color = :blue)
text!(plot_axis, maximum(trace_leiden.index_step) * 0.79, 6e1, "run stops at the end";
      color = :blue, size = 9.5)
legend!(plot_axis; anchor = "north west")
save(plot_figure,
     build_path_figure("pack/options/convergence_criteria/criterion-leiden.svg"))
println("wrote criterion-leiden.svg: last step $(Int(last(trace_leiden.index_step)))")
