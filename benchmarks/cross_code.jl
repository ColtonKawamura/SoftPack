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

const SCRIPT_DIRECTORY = @__DIR__
const LAMMPS_PATH = get(ENV, "SOFTPACK_LMP", "")
const OUTPUT_PATH = isempty(ARGS) ? mktempdir() : ARGS[1]

cases = [
    ("3d-hooke-monodisperse",
     (dimension = 3, particles_number = 512, particles_size_distribution = Monodisperse(),
      law_contact = Hookean())),
    ("2d-hooke-bidisperse",
     (dimension = 2, particles_number = 256, law_contact = Hookean())),
    ("3d-hertz-monodisperse",
     (dimension = 3, particles_number = 512, particles_size_distribution = Monodisperse(),
      law_contact = Hertzian())),
]

"""Write the packing, the forces and the contact list that LAMMPS has to reproduce."""
function write_comparison_case(directory, case_name, packing)
    write_lammps(joinpath(directory, case_name * ".lammps"), packing; overwrite = true)
    open(joinpath(directory, case_name * "_particles.csv"), "w") do io
        println(io, "id,position_x,position_y,position_z,force_x,force_y,force_z")
        for index_particle in eachindex(packing.diameters)
            println(io,
                    join((index_particle, packing.positions[1, index_particle],
                          packing.positions[2, index_particle],
                          size(packing.positions, 1) == 3 ?
                          packing.positions[3, index_particle] :
                          0.0,
                          packing.forces[1, index_particle],
                          packing.forces[2, index_particle],
                          size(packing.forces, 1) == 3 ? packing.forces[3, index_particle] :
                          0.0),
                         ","))
        end
    end
    open(joinpath(directory, case_name * "_contacts.csv"), "w") do io
        println(io, "particle_first,particle_second,overlap,force_normal")
        contacts_table = packing.contacts_table
        for index_contact in eachindex(contacts_table.particles_first)
            # walls are not compared
            contacts_table.particles_second[index_contact] == 0 && continue
            println(io, join((contacts_table.particles_first[index_contact],
                              contacts_table.particles_second[index_contact],
                              contacts_table.overlaps[index_contact],
                              contacts_table.forces_normal[index_contact]),
                             ","))
        end
    end
    return length(packing.contacts_table)
end

mkpath(OUTPUT_PATH)
rows = Tuple{String,Int,Float64,Float64}[]
for (case_name, options) in cases
    packing = pack(; options...)
    contacts_number = write_comparison_case(OUTPUT_PATH, case_name, packing)
    @printf("%-24s N = %4d  contacts = %5d\n", case_name, length(packing.diameters),
            contacts_number)
    if isempty(LAMMPS_PATH)
        continue
    end
    path_report = joinpath(OUTPUT_PATH, case_name * "_comparison.txt")
    path_compare = joinpath(SCRIPT_DIRECTORY, "cross_code", "compare.jl")
    run(pipeline(`$(Base.julia_cmd()) --project=$(dirname(SCRIPT_DIRECTORY))
                  $path_compare $OUTPUT_PATH $case_name`; stdout = path_report))
    lines = readlines(path_report)
    force_difference_max = parse(Float64, split(lines[end - 1])[end])
    pressure_difference = parse(Float64, split(lines[end])[end])
    push!(rows, (case_name, contacts_number, force_difference_max, pressure_difference))
    println(join(lines, "\n"))
end

if !isempty(LAMMPS_PATH) && !isempty(rows)
    isempty(ARGS) || mkpath(OUTPUT_PATH)
    print("\n")
    @printf("%-24s %8s %16s %16s\n", "case", "contacts", "max |datom|/<f_n>",
            "pressure relative")
    for (case_name, contacts_number, force_difference_max, pressure_difference) in rows
        @printf("%-24s %8d %16.3e %16.3e\n", case_name, contacts_number,
                force_difference_max, pressure_difference)
    end
end
println("\nfiles in ", OUTPUT_PATH)