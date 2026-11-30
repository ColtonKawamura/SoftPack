# Data for the drag figure: the same 128-disk run with no drag, with drag during the
# compression, and with drag always on, at `velocity = 2.0`. The no-drag case is the
# default run, `data/default_run.csv`.
#
#   julia --project=. docs/figures/runs/drag.jl

include(joinpath(@__DIR__, "..", "common.jl"))
using SoftPack

for during in (:compression, :always)
    packing = pack(particles_count = 128, seed = 1,
                   algorithm = DampedDynamics(drag = StokesDrag(velocity = 2.0, during = during)),
                   steps_max = 300_000, failure_action = :warn)
    path = write_trace(joinpath(DATA_ROOT, "drag_$(during).csv"), packing)
    println(rpad(String(during), 14), " steps = ", packing.steps,
            "  fraction = ", packing.packing_fraction,
            "  converged = ", packing.converged, "  -> ", path)
end
