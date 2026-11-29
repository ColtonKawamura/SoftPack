# ---------------------------------------------------------------------------
#  write_packing (design §11): HDF5 by default, CSV as an option. One 1-D dataset
#  per column, gzip compression on request, safe writes (a temporary file renamed
#  over the path), and a second file with every particle and its rattler flag.
# ---------------------------------------------------------------------------

"""
    second_path(path)

`packing.h5` -> `packing_rattlers.h5`; a path without an extension gets `_rattlers` at
the end (design §11).
"""
function second_path(path::AbstractString)
    base, extension = splitext(path)
    return isempty(extension) ? path * "_rattlers" : base * "_rattlers" * extension
end

"""
    write_packing(path, packing; rattlers_file = false, compression = nothing,
                  overwrite = false, format = :hdf5)

Write a `Packing` to `path` (design §11).

- The main `particles` group holds the remaining particles with their original `id`
  (0-based); `contacts` holds the contacts between them. The `state` group holds every
  particle and the full dynamic state, so `restart_packing = path` continues the run.
- `rattlers_file = true` also writes `second_path(path)` with every particle and a
  `rattler` flag.
- `compression = :gzip` uses gzip level 4, or give `(:gzip, level)`.
- `overwrite = false` refuses to replace an existing file.
- The format follows the extension: `.h5` or `.hdf5` is HDF5, `.csv` is CSV, anything
  else is an error unless `format` says otherwise. `format = :csv` writes
  `<path>_particles.csv` and `<path>_contacts.csv` with the same columns (design §11).
  A CSV export cannot restart a run; use HDF5 for that.

Files are written to a temporary file in the same directory and renamed into place, so a
job killed during a write leaves any existing file intact.
"""
function write_packing(path::AbstractString, p::Packing;
                       rattlers_file::Bool = false,
                       compression = nothing,
                       overwrite::Bool = false,
                       format::Union{Nothing,Symbol} = nothing)
    if format === nothing
        extension = lowercase(splitext(path)[2])
        format = extension in (".h5", ".hdf5") ? :hdf5 :
                 extension == ".csv" ? :csv :
                 throw(ArgumentError("cannot tell the format from $(repr(path)): use a .h5 " *
                                     "or .csv extension, or pass format = :hdf5 or :csv"))
    end
    format in (:hdf5, :csv) ||
        throw(ArgumentError("format must be :hdf5 or :csv, got $(repr(format))"))
    targets = [path]
    rattlers_file && push!(targets, second_path(path))
    if format === :csv
        targets = [csv_particles_path(path), csv_contacts_path(path)]
        rattlers_file && append!(targets, [csv_particles_path(second_path(path)),
                                           csv_contacts_path(second_path(path))])
    end
    if !overwrite
        for target in targets
            isfile(target) && throw(ArgumentError(
                "$target already exists; pass overwrite = true to replace it (design §11)"))
        end
    end
    if format === :csv
        write_csv(path, p; all = false, rattlers = false)
        rattlers_file && write_csv(second_path(path), p; all = true, rattlers = true)
        return nothing
    end
    if compression isa Tuple
        compression[1] === :gzip ||
            throw(ArgumentError("compression must be :gzip or (:gzip, level)"))
        level = Int(compression[2])
    elseif compression === nothing
        level = nothing
    elseif compression === :gzip
        level = 4
    else
        throw(ArgumentError("compression must be :gzip or (:gzip, level)"))
    end
    write_state(path, p.system, p.control, results(p); compression = level)
    edit_hdf5(path, p; all = false, rattlers = false, level = level)
    if rattlers_file
        write_state(second_path(path), p.system, p.control, results(p);
                    compression = level)
        edit_hdf5(second_path(path), p; all = true, rattlers = true, level = level)
    end
    return nothing
end

"""
    edit_hdf5(path, packing; all, rattlers, level)

Add the analysis groups to a file already holding the state: `particles` (remaining
particles, or every one with `all`) and `contacts` (between the remaining ones).
"""
function edit_hdf5(path::AbstractString, p::Packing{D}; all::Bool, rattlers::Bool,
                   level) where {D}
    h5open(path, "r+") do f
        keep = all ? collect(1:length(p.diameters)) : findall(!, p.rattlers)
        _put!(f, "particles/id", collect(Int64.(keep .- 1)), level)
        _put!(f, "particles/diameter", p.diameters[keep], level)
        _put!(f, "particles/mass", p.masses[keep], level)
        for axis in 1:D
            _put!(f, "particles/position_$(("x", "y", "z")[axis])",
                  p.positions[axis, keep], level)
            _put!(f, "particles/force_$(("x", "y", "z")[axis])",
                  p.forces[axis, keep], level)
        end
        if rattlers
            _put!(f, "particles/rattler", collect(UInt8.(p.rattlers)), level)
        end
        keep_set = falses(length(p.diameters))
        keep_set[keep] .= true
        table = p.contacts
        selected = [c for c in eachindex(table.first)
                    if keep_set[table.first[c]] &&
                       (table.second[c] == 0 || keep_set[table.second[c]])]
        _put!(f, "contacts/first", collect(Int64.(table.first[selected] .- 1)), level)
        _put!(f, "contacts/second", collect(Int64.(table.second[selected] .- 1)), level)
        _put!(f, "contacts/wall_id", collect(Int64.(table.wall_id[selected])), level)
        _put!(f, "contacts/overlap", table.overlaps[selected], level)
        _put!(f, "contacts/normal_force", table.normal_forces[selected], level)
        tangential = [sqrt(dot_in_order(table.tangential_forces[c],
                                        table.tangential_forces[c]))
                      for c in selected]
        _put!(f, "contacts/tangential_force", tangential, level)
        _put!(f, "contacts/sliding", collect(UInt8.(table.sliding[selected])), level)
        attributes(f)["particle_id_base"] = 0
    end
    return nothing
end

# --- CSV ---------------------------------------------------------------------

csv_particles_path(path::AbstractString) = begin
    base, extension = splitext(path)
    (isempty(extension) ? path : base) * "_particles.csv"
end
csv_contacts_path(path::AbstractString) = begin
    base, extension = splitext(path)
    (isempty(extension) ? path : base) * "_contacts.csv"
end

"""
    write_atomic(f, path)

Run `f(io)` on a temporary file in the target's directory and rename it over `path`, so a
killed write leaves any existing file intact (design §11, "Safe writes").
"""
function write_atomic(f::F, path::AbstractString) where {F}
    directory = dirname(abspath(path))
    isdir(directory) || mkpath(directory)
    temporary, io = mktemp(directory; cleanup = false)
    close(io)
    try
        open(f, temporary, "w")
        mv(temporary, path; force = true)
    catch
        rm(temporary; force = true)
        rethrow()
    end
    return nothing
end

"""
    write_csv(path, packing; all, rattlers)

The CSV option (PROVISIONAL; design §11): one table per file, a `#` line of settings,
then the columns. `all = false` writes the remaining particles only.
"""
function write_csv(path::AbstractString, p::Packing{D}; all::Bool, rattlers::Bool) where {D}
    keep = all ? collect(1:length(p.diameters)) : findall(!, p.rattlers)
    particles_path = csv_particles_path(path)
    contacts_path = csv_contacts_path(path)
    write_atomic(particles_path) do io
        println(io, "# SoftPack ", p.softpack_version, " ", p.softpack_commit,
                " design ", design_revision(), " seed ", p.seed, " dimension ", D,
                " box_side ", p.box_side,
                " pressure ", p.pressure, " packing_fraction ", p.packing_fraction,
                " converged ", p.converged)
        columns = ["id", "diameter", "mass"]
        append!(columns, [("position_" * axis) for axis in ("x", "y", "z")[1:D]])
        rattlers && push!(columns, "rattler")
        println(io, join(columns, ","))
        for i in keep
            values = Any[i - 1, p.diameters[i], p.masses[i]]
            append!(values, [p.positions[axis, i] for axis in 1:D])
            rattlers && push!(values, Int(p.rattlers[i]))
            println(io, join(values, ","))
        end
    end
    keep_set = falses(length(p.diameters))
    keep_set[keep] .= true
    write_atomic(contacts_path) do io
        println(io, "# first and second are 0-based particle ids; second = -1 marks a wall")
        println(io, "first,second,wall_id,overlap,normal_force,tangential_force,sliding")
        table = p.contacts
        for c in eachindex(table.first)
            keep_set[table.first[c]] || continue
            table.second[c] == 0 || keep_set[table.second[c]] || continue
            tangential = sqrt(dot_in_order(table.tangential_forces[c],
                                           table.tangential_forces[c]))
            println(io, join(Any[table.first[c] - 1,
                                 table.second[c] == 0 ? -1 : table.second[c] - 1,
                                 table.wall_id[c], table.overlaps[c],
                                 table.normal_forces[c], tangential,
                                 Int(table.sliding[c])], ","))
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
unit thickness in `z` with every particle at `z = 0`, which is what `atom_style sphere`
wants in a 2D LAMMPS run. Velocities are not written: a packing is handed over at the
start of a study, not in the middle of one.
"""
function write_lammps(path::AbstractString, p::Packing{D};
                      overwrite::Bool = false) where {D}
    isfile(path) && !overwrite && throw(ArgumentError(
        "$path already exists; pass overwrite = true to replace it"))
    count = length(p.diameters)
    types = sort(unique(p.diameters))
    type_of = Dict(d => i for (i, d) in enumerate(types))
    low = D == 2 ? -0.5 : 0.0
    high = D == 2 ? 0.5 : p.box_side
    write_atomic(path) do io
        println(io, "# SoftPack ", p.softpack_version, " ", p.softpack_commit,
                ", design ", design_revision())
        println(io, "# diameter_reference ", p.diameter_reference,
                " packing_fraction ", p.packing_fraction, " pressure ", p.pressure,
                " contact_number ", p.contact_number, " seed ", p.seed)
        println(io, "# pair_style granular")
        if p.settings.friction !== nothing
            println(io, "# this packing sets friction; the file carries the normal law ",
                        "only, so a LAMMPS run started from it is frictionless")
        end
        for line in pair_coeff_lines(p.settings.contact, types)
            println(io, "# ", line)
        end
        println(io)
        println(io, " ", count, " atoms")
        println(io, " ", length(types), " atom types")
        println(io)
        println(io, " 0.0 ", p.box_side, " xlo xhi")
        println(io, " 0.0 ", p.box_side, " ylo yhi")
        println(io, " ", low, " ", high, " zlo zhi")
        println(io)
        println(io, "Atoms # sphere")
        println(io)
        for i in 1:count
            diameter = p.diameters[i]
            volume = D == 2 ? pi * diameter^2 / 4 : pi * diameter^3 / 6
            density = p.masses[i] / volume
            x, y = p.positions[1, i], p.positions[2, i]
            z = D == 2 ? 0.0 : p.positions[3, i]
            # the last three columns are the image flags, zero because the positions
            # written here are already inside the box
            println(io, " ", i, " ", type_of[diameter], " ", diameter, " ", density,
                    " ", x, " ", y, " ", z, " 0 0 0")
        end
        # LAMMPS reads a Velocities section for atom_style sphere; a packing is handed
        # over at rest, so every particle starts at zero velocity and zero spin
        println(io)
        println(io, "Velocities")
        println(io)
        for i in 1:count
            println(io, " ", i, " 0.0 0.0 0.0 0.0 0.0 0.0")
        end
    end
    return nothing
end

"One `pair_coeff` line per type combination, reproducing `contact` in LAMMPS."
function pair_coeff_lines(contact, types)
    model = contact isa Hookean ? "hooke" : "hertz"
    stiffness = contact.stiffness
    lines = String[]
    for a in eachindex(types), b in a:length(types)
        coefficient = stiffness
        if contact isa Hertzian
            # LAMMPS multiplies the stiffness by sqrt(R_i R_j / (R_i + R_j)), the contact
            # curvature; SoftPack's law is one stiffness for every pair, so the LAMMPS
            # coefficient is the stiffness divided by that factor
            radius_a, radius_b = types[a] / 2, types[b] / 2
            coefficient = stiffness / sqrt(radius_a * radius_b / (radius_a + radius_b))
        end
        push!(lines, "pair_coeff $a $b $model $coefficient 0.0 " *
                     "tangential linear_nohistory 0.0 0.0")
    end
    return lines
end