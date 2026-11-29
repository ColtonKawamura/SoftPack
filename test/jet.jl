# ---------------------------------------------------------------------------
#  Type inference, reported for a human to read.
#
#  JET lives in its own environment rather than in the package's test target:
#  JET 0.13 needs a newer Julia than the package supports, and putting it in
#  `[targets] test` made `Pkg.test()` unresolvable on Julia 1.10 — which is how
#  this was found, as a red CI job rather than a quiet "does not apply here".
#
#      julia test/jet.jl
#
#  The report is not a gate. Most findings at this stage are inside HDF5 and
#  StaticArrays, which the package does not control; what it found in SoftPack
#  itself (a `stiffness_ratio` that was neither `:matched` nor a number, and
#  died inside the force loop) is now fixed and tested in the suite.
# ---------------------------------------------------------------------------

using Pkg
environment = mktempdir()
Pkg.activate(environment)
Pkg.develop(path = dirname(@__DIR__); io = devnull)
Pkg.add("JET"; io = devnull)

using JET, SoftPack

report = JET.report_package(SoftPack)
reports = collect(JET.get_reports(report))
println("JET reports: ", length(reports))
for entry in reports
    println(first(split(string(entry), '\n')))
end
