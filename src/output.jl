# ---------------------------------------------------------------------------
#  write_packing (design §11): HDF5 by default, CSV as an option. One 1-D dataset
#  per column, gzip compression on request, safe writes (a temporary file renamed
#  over the path), and a second file with every particle and its rattler flag.
# ---------------------------------------------------------------------------

"""
    build_path_rattlers_file(path)

`packing.h5` -> `packing_rattlers.h5`; a path without an extension gets `_rattlers` at
the end (design §11).
"""
function build_path_rattlers_file(path::AbstractString)
    path_stem, extension = splitext(path)
    return isempty(extension) ? path * "_rattlers" : path_stem * "_rattlers" * extension
end

"""
    write_packing(path, packing; rattlers_file = false, compression = nothing,
                  overwrite = false, format = :hdf5)

Write a `Packing` to `path` (design §11).

- The main `particles` group holds the remaining particles with their original `id`
  (0-based); `contacts` holds the contacts between them. The `state` group holds every
  particle and the full dynamic state, so `restart_packing = path` continues the run.
- `rattlers_file = true` also writes a second file, named as `build_path_rattlers_file`
  says, with every particle and an `is_rattler` flag.
- `compression = :gzip` uses gzip level 4, or give `(:gzip, level)`.
- `overwrite = false` refuses to replace an existing file.
- The format follows the extension: `.h5` or `.hdf5` is HDF5, `.csv` is CSV, anything
  else is an error unless `format` says otherwise. `format = :csv` writes
  `<path>_particles.csv` and `<path>_contacts.csv` with the same columns (design §11).
  A CSV export cannot restart a run; use HDF5 for that.

Files are written to a temporary file in the same directory and renamed into place, so a
job killed during a write leaves any existing file intact.
"""
function write_packing(path::AbstractString, packing::Packing;
                       rattlers_file::Bool = false,
                       compression = nothing,
                       overwrite::Bool = false,
                       format::Union{Nothing,Symbol} = nothing)
    if format === nothing
        extension = lowercase(splitext(path)[2])
        format = extension in (".h5", ".hdf5") ? :hdf5 :
                 extension == ".csv" ? :csv :
                 throw(ArgumentError("cannot tell the format from $(repr(path)): use a " *
                                     ".h5 or .csv extension, or pass format = :hdf5 " *
                                     "or :csv"))
    end
    format in (:hdf5, :csv) ||
        throw(ArgumentError("format must be :hdf5 or :csv, got $(repr(format))"))
    output_paths = [path]
    rattlers_file && push!(output_paths, build_path_rattlers_file(path))
    if format === :csv
        output_paths = [build_path_particles_csv(path), build_path_contacts_csv(path)]
        rattlers_file &&
            append!(output_paths, [build_path_particles_csv(build_path_rattlers_file(path)),
                                   build_path_contacts_csv(build_path_rattlers_file(path))])
    end
    if !overwrite
        for output_path in output_paths
            isfile(output_path) &&
                throw(ArgumentError("$output_path already exists; pass overwrite = true " *
                                    "to replace it (design §11)"))
        end
    end
    if format === :csv
        write_packing_csv(path, packing; is_every_particle = false,
                          is_rattler_flag_written = false)
        rattlers_file &&
            write_packing_csv(build_path_rattlers_file(path), packing;
                              is_every_particle = true, is_rattler_flag_written = true)
        return nothing
    end
    if compression isa Tuple
        compression[1] === :gzip ||
            throw(ArgumentError("compression must be :gzip or (:gzip, level)"))
        compression_level = Int(compression[2])
    elseif compression === nothing
        compression_level = nothing
    elseif compression === :gzip
        compression_level = 4
    else
        throw(ArgumentError("compression must be :gzip or (:gzip, level)"))
    end
    write_state(path, packing.system, packing.control, collect_results(packing);
                compression = compression_level)
    add_analysis_groups!(path, packing; is_every_particle = false,
                         is_rattler_flag_written = false,
                         compression_level = compression_level)
    if rattlers_file
        write_state(build_path_rattlers_file(path), packing.system, packing.control,
                    collect_results(packing); compression = compression_level)
        add_analysis_groups!(build_path_rattlers_file(path), packing;
                             is_every_particle = true, is_rattler_flag_written = true,
                             compression_level = compression_level)
    end
    return nothing
end

"""
    add_analysis_groups!(path, packing; is_every_particle, is_rattler_flag_written,
                         compression_level)

Add the analysis groups to a file already holding the state: `particles` (remaining
particles, or every one with `is_every_particle`) and `contacts` (between those particles).
"""
function add_analysis_groups!(path::AbstractString, packing::Packing{Dimension};
                              is_every_particle::Bool, is_rattler_flag_written::Bool,
                              compression_level) where {Dimension}
    h5open(path, "r+") do file
        particles_kept = is_every_particle ? collect(1:length(packing.diameters)) :
                         findall(!, packing.is_rattler)
        write_dataset!(file, "particles/id", collect(Int64.(particles_kept .- 1)),
                       compression_level)
        write_dataset!(file, "particles/diameter", packing.diameters[particles_kept],
                       compression_level)
        write_dataset!(file, "particles/mass", packing.masses[particles_kept],
                       compression_level)
        for index_axis in 1:Dimension
            write_dataset!(file, "particles/position_$(("x", "y", "z")[index_axis])",
                           packing.positions[index_axis, particles_kept], compression_level)
            write_dataset!(file, "particles/force_$(("x", "y", "z")[index_axis])",
                           packing.forces[index_axis, particles_kept], compression_level)
        end
        if is_rattler_flag_written
            write_dataset!(file, "particles/is_rattler",
                           collect(UInt8.(packing.is_rattler)), compression_level)
        end
        is_kept = falses(length(packing.diameters))
        is_kept[particles_kept] .= true
        contacts_table = packing.contacts_table
        contacts_kept = [index_contact
                         for index_contact in eachindex(contacts_table.particles_first)
                         if is_kept[contacts_table.particles_first[index_contact]] &&
                            (contacts_table.particles_second[index_contact] == 0 ||
                             is_kept[contacts_table.particles_second[index_contact]])]
        write_dataset!(file, "contacts/particle_first",
                       collect(Int64.(contacts_table.particles_first[contacts_kept] .- 1)),
                       compression_level)
        write_dataset!(file, "contacts/particle_second",
                       collect(Int64.(contacts_table.particles_second[contacts_kept] .- 1)),
                       compression_level)
        write_dataset!(file, "contacts/index_wall",
                       collect(Int64.(contacts_table.index_wall[contacts_kept])),
                       compression_level)
        write_dataset!(file, "contacts/overlap", contacts_table.overlaps[contacts_kept],
                       compression_level)
        write_dataset!(file, "contacts/force_normal",
                       contacts_table.forces_normal[contacts_kept], compression_level)
        forces_tangential =
            [sqrt(dot_in_order(contacts_table.forces_tangential[index_contact],
                               contacts_table.forces_tangential[index_contact]))
             for index_contact in contacts_kept]
        write_dataset!(file, "contacts/force_tangential", forces_tangential,
                       compression_level)
        write_dataset!(file, "contacts/is_sliding",
                       collect(UInt8.(contacts_table.is_sliding[contacts_kept])),
                       compression_level)
        attributes(file)["particles_id_base"] = 0
    end
    return nothing
end

# --- CSV ---------------------------------------------------------------------

build_path_particles_csv(path::AbstractString) = begin
    path_stem, extension = splitext(path)
    (isempty(extension) ? path : path_stem) * "_particles.csv"
end
build_path_contacts_csv(path::AbstractString) = begin
    path_stem, extension = splitext(path)
    (isempty(extension) ? path : path_stem) * "_contacts.csv"
end

"""
    write_file_atomically(write_contents, path)

Run `write_contents(io)` on a temporary file in the target's directory and rename it over
`path`, so a killed write leaves any existing file intact (design §11, "Safe writes").
"""
function write_file_atomically(write_contents::WriteFunction,
                               path::AbstractString) where {WriteFunction}
    directory = dirname(abspath(path))
    isdir(directory) || mkpath(directory)
    temporary_path, io = mktemp(directory; cleanup = false)
    close(io)
    try
        open(write_contents, temporary_path, "w")
        mv(temporary_path, path; force = true)
    catch
        rm(temporary_path; force = true)
        rethrow()
    end
    return nothing
end

"""
    write_packing_csv(path, packing; is_every_particle, is_rattler_flag_written)

The CSV option (PROVISIONAL; design §11): one table per file, a `#` line of settings,
then the columns. `is_every_particle = false` writes the remaining particles only.
"""
function write_packing_csv(path::AbstractString, packing::Packing{Dimension};
                           is_every_particle::Bool,
                           is_rattler_flag_written::Bool) where {Dimension}
    particles_kept = is_every_particle ? collect(1:length(packing.diameters)) :
                     findall(!, packing.is_rattler)
    particles_path = build_path_particles_csv(path)
    contacts_path = build_path_contacts_csv(path)
    write_file_atomically(particles_path) do io
        println(io, "# SoftPack ", packing.softpack_version, " ", packing.softpack_commit,
                " design ", read_design_revision(), " seed ", packing.seed, " dimension ",
                Dimension, " length_box_side ", packing.length_box_side, " pressure ",
                packing.pressure, " fraction_packing ", packing.fraction_packing,
                " converged ", packing.converged)
        column_names = ["id", "diameter", "mass"]
        append!(column_names,
                [("position_" * axis) for axis in ("x", "y", "z")[1:Dimension]])
        is_rattler_flag_written && push!(column_names, "is_rattler")
        println(io, join(column_names, ","))
        for index_particle in particles_kept
            row_values = Any[index_particle - 1, packing.diameters[index_particle],
                             packing.masses[index_particle]]
            append!(row_values,
                    [packing.positions[axis, index_particle] for axis in 1:Dimension])
            is_rattler_flag_written &&
                push!(row_values, Int(packing.is_rattler[index_particle]))
            println(io, join(row_values, ","))
        end
    end
    is_kept = falses(length(packing.diameters))
    is_kept[particles_kept] .= true
    write_file_atomically(contacts_path) do io
        println(io, "# particle_first and particle_second are 0-based particle ids; ",
                "particle_second = -1 marks a wall")
        println(io, "particle_first,particle_second,index_wall,overlap,force_normal,",
                "force_tangential,is_sliding")
        contacts_table = packing.contacts_table
        for index_contact in eachindex(contacts_table.particles_first)
            is_kept[contacts_table.particles_first[index_contact]] || continue
            contacts_table.particles_second[index_contact] == 0 ||
                is_kept[contacts_table.particles_second[index_contact]] || continue
            force_tangential =
                sqrt(dot_in_order(contacts_table.forces_tangential[index_contact],
                                  contacts_table.forces_tangential[index_contact]))
            println(io,
                    join(Any[contacts_table.particles_first[index_contact] - 1,
                             contacts_table.particles_second[index_contact] == 0 ? -1 :
                             contacts_table.particles_second[index_contact] - 1,
                             contacts_table.index_wall[index_contact],
                             contacts_table.overlaps[index_contact],
                             contacts_table.forces_normal[index_contact], force_tangential,
                             Int(contacts_table.is_sliding[index_contact])],
                         ","))
        end
    end
    return nothing
end

# ---------------------------------------------------------------------------
#  write_lammps (design §11, "a packing is the start of a study"): the hand-off
#  to LAMMPS, which every granular group already has installed. A data file for
#  atom_style sphere, with the pair_coeff line the settings call for written into
#  the header, so the receiving input script cannot use the wrong one.
# ---------------------------------------------------------------------------

"""
    write_lammps(path, packing; overwrite = false)

Write a `Packing` as a LAMMPS data file, for `atom_style sphere` (design §11).

One atom type per distinct diameter, sorted smallest first, so a bidisperse packing gets
2 types and any pair combination can be given the same coefficients. The header records
the SoftPack provenance, the packing's results and the `pair_style`/`pair_coeff` lines
that reproduce its contact law:

```
pair_style granular
pair_coeff * * hooke 1.0 0.0 tangential linear_nohistory 0.0 0.0
```

LAMMPS's `hertz` model carries the contact curvature (`sqrt(R_i R_j / (R_i + R_j))`),
which SoftPack's single-stiffness Hertzian law does not, so for that law the header gives
the stiffness to use per pair combination instead of the packing's own value.

A two-dimensional packing is written with `dimension 2` in mind: the file spans a box of
unit thickness in `z` with every particle at `position_z = 0`, which is what
`atom_style sphere` wants in a 2D LAMMPS run. Velocities are not written: a packing is
handed over at the start of a study, not in the middle of one.
"""
function write_lammps(path::AbstractString, packing::Packing{Dimension};
                      overwrite::Bool = false) where {Dimension}
    isfile(path) && !overwrite && throw(ArgumentError(
        "$path already exists; pass overwrite = true to replace it"))
    particles_number = length(packing.diameters)
    diameters_distinct = sort(unique(packing.diameters))
    atom_type_by_diameter =
        Dict(diameter_distinct => index_type
             for (index_type, diameter_distinct) in enumerate(diameters_distinct))
    z_min = Dimension == 2 ? -0.5 : 0.0
    z_max = Dimension == 2 ? 0.5 : packing.length_box_side
    write_file_atomically(path) do io
        println(io, "# SoftPack ", packing.softpack_version, " ", packing.softpack_commit,
                ", design ", read_design_revision())
        println(io, "# diameter_reference ", packing.diameter_reference,
                " fraction_packing ", packing.fraction_packing, " pressure ",
                packing.pressure, " contacts_number_per_particle ",
                packing.contacts_number_per_particle, " seed ", packing.seed)
        println(io, "# pair_style granular")
        if packing.settings.friction_model !== nothing
            println(io, "# this packing sets friction; the file carries the normal law ",
                        "only, so a LAMMPS run started from it is frictionless")
        end
        for line in build_pair_coefficient_lines(packing.settings.law_contact,
                                                 diameters_distinct)
            println(io, "# ", line)
        end
        println(io)
        println(io, " ", particles_number, " atoms")
        println(io, " ", length(diameters_distinct), " atom types")
        println(io)
        println(io, " 0.0 ", packing.length_box_side, " xlo xhi")
        println(io, " 0.0 ", packing.length_box_side, " ylo yhi")
        println(io, " ", z_min, " ", z_max, " zlo zhi")
        println(io)
        println(io, "Atoms # sphere")
        println(io)
        for index_particle in 1:particles_number
            diameter = packing.diameters[index_particle]
            volume_particle = Dimension == 2 ? pi * diameter^2 / 4 : pi * diameter^3 / 6
            density = packing.masses[index_particle] / volume_particle
            position_x, position_y = packing.positions[1, index_particle],
                                     packing.positions[2, index_particle]
            position_z = Dimension == 2 ? 0.0 : packing.positions[3, index_particle]
            # the last three columns are the image flags, zero because the positions
            # written here are already inside the box
            println(io, " ", index_particle, " ", atom_type_by_diameter[diameter], " ",
                    diameter, " ", density, " ", position_x, " ", position_y, " ",
                    position_z, " 0 0 0")
        end
        # LAMMPS reads a Velocities section for atom_style sphere; a packing is handed
        # over at rest, so every particle starts at zero velocity and zero spin
        println(io)
        println(io, "Velocities")
        println(io)
        for index_particle in 1:particles_number
            println(io, " ", index_particle, " 0.0 0.0 0.0 0.0 0.0 0.0")
        end
    end
    return nothing
end

"One `pair_coeff` line per type combination, reproducing `law_contact` in LAMMPS."
function build_pair_coefficient_lines(law_contact, diameters_distinct)
    lammps_model = law_contact isa Hookean ? "hooke" : "hertz"
    stiffness = law_contact.stiffness
    lines = String[]
    for index_type_first in eachindex(diameters_distinct),
        index_type_second in index_type_first:length(diameters_distinct)
        stiffness_lammps = stiffness
        if law_contact isa Hertzian
            # LAMMPS multiplies the stiffness by sqrt(R_i R_j / (R_i + R_j)), the contact
            # curvature; SoftPack's law is one stiffness for every pair, so the LAMMPS
            # coefficient is the stiffness divided by that factor
            radius_first, radius_second = diameters_distinct[index_type_first] / 2,
                                          diameters_distinct[index_type_second] / 2
            stiffness_lammps =
                stiffness /
                sqrt(radius_first * radius_second / (radius_first + radius_second))
        end
        push!(lines, "pair_coeff $index_type_first $index_type_second $lammps_model " *
                     "$stiffness_lammps 0.0 tangential linear_nohistory 0.0 0.0")
    end
    return lines
end