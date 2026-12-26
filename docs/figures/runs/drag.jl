# Data for the drag figure: the default run (256 disks) with no drag, with drag during the
# compression, and with drag always on, at `velocity = 2.0`. The no-drag case is the
# default run, `data/default_run.csv`.
#
#   julia --project=. docs/figures/runs/drag.jl

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

for active_during in (:compression, :always)
    packing = pack(seed = 1, algorithm = DampedDynamics(drag_model = StokesDrag(
                                                            rate_drag_velocity = 2.0,
                                                            active_during = active_during)),
                   steps_number_max = 300_000, failure_action = :warn)
    path = write_trace(joinpath(DATA_ROOT, "drag_$(active_during).csv"), packing)
    println(rpad(String(active_during), 14), " steps = ", packing.steps_number,
            "  fraction = ", packing.fraction_packing,
            "  converged = ", packing.converged, "  -> ", path)
end
