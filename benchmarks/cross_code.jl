# ---------------------------------------------------------------------------
#  Cross-code check against LAMMPS: does SoftPack compute the same contact
#  forces as the code most granular groups already run?
#
#  The statistical benchmarks (paper_figures.jl) show that the *packings* match
#  the published ones. They cannot show that the force law matches: two codes
#  could agree on phi_c and disagree on every contact. This script fixes one
#  configuration, hands it to LAMMPS as a data file, has LAMMPS evaluate the
#  forces at zero steps, and compares every pair and every particle.
#
#  Usage (needs a LAMMPS executable, e.g. the `lmp` of a conda-forge `lammps`):
#
#      julia --project=. benchmarks/cross_code.jl [outdir]
#
#      SOFTPACK_LMP=/path/to/lmp julia --project=. benchmarks/cross_code.jl
#
#  Without SOFTPACK_LMP the data files are written and LAMMPS is skipped, so
#  the exporter can still be inspected on a machine that has no LAMMPS.
# ---------------------------------------------------------------------------

using SoftPack
using Printf

const HERE = @__DIR__
const LAMMPS = get(ENV, "SOFTPACK_LMP", "")
const OUT = isempty(ARGS) ? mktempdir() : ARGS[1]

cases = [
    ("3d-hooke-monodisperse",
     (dimension = 3, particles_count = 512, particles_size_distribution = Monodisperse(),
      contact = Hookean())),
    ("2d-hooke-bidisperse",
     (dimension = 2, particles_count = 256, contact = Hookean())),
    ("3d-hertz-monodisperse",
     (dimension = 3, particles_count = 512, particles_size_distribution = Monodisperse(),
      contact = Hertzian())),
]

"""Write the packing, the forces and the contact list that LAMMPS has to reproduce."""
function write_case(directory, tag, packing)
    write_lammps(joinpath(directory, tag * ".lammps"), packing; overwrite = true)
    open(joinpath(directory, tag * "_particles.csv"), "w") do io
        println(io, "id,x,y,z,fx,fy,fz")
        for i in eachindex(packing.diameters)
            println(io, join((i, packing.positions[1, i], packing.positions[2, i],
                              size(packing.positions, 1) == 3 ? packing.positions[3, i] : 0.0,
                              packing.forces[1, i], packing.forces[2, i],
                              size(packing.forces, 1) == 3 ? packing.forces[3, i] : 0.0),
                             ","))
        end
    end
    open(joinpath(directory, tag * "_contacts.csv"), "w") do io
        println(io, "first,second,overlap,normal_force")
        table = packing.contacts
        for c in eachindex(table.first)
            table.second[c] == 0 && continue          # walls are not compared
            println(io, join((table.first[c], table.second[c], table.overlaps[c],
                              table.normal_forces[c]), ","))
        end
    end
    return length(packing.contacts)
end

mkpath(OUT)
rows = Tuple{String,Int,Float64,Float64}[]
for (tag, settings) in cases
    packing = pack(; settings...)
    count = write_case(OUT, tag, packing)
    @printf("%-24s N = %4d  contacts = %5d\n", tag, length(packing.diameters), count)
    if isempty(LAMMPS)
        continue
    end
    report = joinpath(OUT, tag * "_comparison.txt")
    run(pipeline(`$(Base.julia_cmd()) --project=$(dirname(HERE)) $(joinpath(HERE, "cross_code", "compare.jl")) $OUT $tag`;
                 stdout = report))
    lines = readlines(report)
    atom = parse(Float64, split(lines[end - 1])[end])
    pressure = parse(Float64, split(lines[end])[end])
    push!(rows, (tag, count, atom, pressure))
    println(join(lines, "\n"))
end

if !isempty(LAMMPS) && !isempty(rows)
    isempty(ARGS) || mkpath(OUT)
    print("\n")
    @printf("%-24s %8s %16s %16s\n", "case", "contacts", "max |datom|/<f_n>",
            "pressure relative")
    for (tag, count, atom, pressure) in rows
        @printf("%-24s %8d %16.3e %16.3e\n", tag, count, atom, pressure)
    end
end
println("\nfiles in ", OUT)