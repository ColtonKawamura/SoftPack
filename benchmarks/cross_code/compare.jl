"""Evaluate a SoftPack data file in LAMMPS and compare what it computes.

Usage: compare.jl <directory> <tag>

Reads <tag>.lammps, <tag>_particles.csv and <tag>_contacts.csv written by
benchmarks/cross_code.jl, runs LAMMPS with the pair coefficients the file's own
header asks for, and prints what the Julia driver reads back:

    max |datom| / <f_n> = ...
    pressure relative = ...

Per-atom forces and the virial pressure, not per-pair forces: every contact force
acts on two particles, so a wrong one shows up in both net forces, and the
pressure is a sum of positive contact contributions, so the pair of checks
together cannot hide behind a cancellation. LAMMPS's `compute pair/local` reports
zero for `pair_style granular` (its `single()` leaves the force empty on a
zero-step run), so the per-pair route is not available.

LAMMPS runs as an executable: set SOFTPACK_LMP
to its path, or put lmp, lmp_serial, lmp_mpi or lammps on PATH. The forces and the
pressure come back through a dump file and a print file at 17 significant digits,
so they are the doubles LAMMPS holds.
"""
module CompareLAMMPS

using Printf

# A failure the user should see as a message, not as a stack trace.
struct CompareError <: Exception
    message::String
end
Base.showerror(io::IO, err::CompareError) = print(io, err.message)

fail(parts...) = throw(CompareError(string(parts...)))

# Format like Python's "%.<digits>e": nan, inf and -inf spelled the Python way.
function sci(x::Real, digits::Int)
    isnan(x) && return "nan"
    isinf(x) && return x > 0 ? "inf" : "-inf"
    return Printf.format(Printf.Format("%.$(digits)e"), x)
end

function parse_float(token::AbstractString, where_::AbstractString)
    value = tryparse(Float64, token)
    value === nothing && fail("cannot read '", token, "' as a number in ", where_)
    return value
end

# What the reader of a data file header needs
struct DataHeader
    pair_coeffs::Vector{String}
    two_d::Bool
    pressure::Float64
end

function read_header(lines::Vector{String}, data::AbstractString)
    coeffs = String[strip(chopprefix(line, "#")) for line in lines
                    if startswith(line, "# pair_coeff")]
    zlo_lines = [line for line in lines if occursin("zlo zhi", line)]
    isempty(zlo_lines) && fail("no 'zlo zhi' line in ", data)
    zlo = parse_float(first(split(first(zlo_lines))), data)
    two_d = zlo < 0.0

    diameter_lines = [line for line in lines if startswith(line, "# diameter_reference")]
    isempty(diameter_lines) && fail("no '# diameter_reference' line in ", data)
    pieces = split(first(diameter_lines), "pressure ")
    if length(pieces) < 2 || isempty(split(pieces[2]))
        fail("no pressure value after 'pressure ' in the '# diameter_reference' line of ", data)
    end
    pressure = parse_float(first(split(pieces[2])), data)
    return DataHeader(coeffs, two_d, pressure)
end

# Rows of a comma-separated file after its one header line, like numpy.loadtxt(skiprows = 1).
function read_table(path::AbstractString, columns::Int)
    isfile(path) || fail("no such file: ", path)
    lines = readlines(path)
    rows = Vector{Float64}[]
    for line in Iterators.drop(lines, 1)
        isempty(strip(line)) && continue
        fields = split(line, ',')
        length(fields) == columns || fail(path, ": expected ", columns, " columns, found ",
                                          length(fields), " in '", line, "'")
        push!(rows, [parse_float(strip(field), path) for field in fields])
    end
    table = Matrix{Float64}(undef, length(rows), columns)
    for (r, row) in enumerate(rows)
        table[r, :] = row
    end
    return table
end

# Atom ids and forces from a LAMMPS custom dump written with `id fx fy fz`.
function read_dump(path::AbstractString)
    lines = readlines(path)
    start = findfirst(line -> startswith(line, "ITEM: ATOMS"), lines)
    start === nothing && fail("no ATOMS section in ", path)
    columns = split(lines[start])[3:end]
    column(name) = (k = findfirst(==(name), columns);
                    k === nothing ? fail("no '", name, "' column in ", path) : k)
    c_id, c_fx, c_fy, c_fz = column("id"), column("fx"), column("fy"), column("fz")
    rows = [split(line) for line in lines[start + 1:end] if !isempty(strip(line))]
    ids = Float64[]
    forces = Matrix{Float64}(undef, length(rows), 3)
    for (r, row) in enumerate(rows)
        length(row) == length(columns) || fail("dump line has ", length(row),
                                               " fields, expected ", length(columns), " in ", path)
        push!(ids, parse_float(row[c_id], path))
        forces[r, 1] = parse_float(row[c_fx], path)
        forces[r, 2] = parse_float(row[c_fy], path)
        forces[r, 3] = parse_float(row[c_fz], path)
    end
    return ids, forces
end

const LAMMPS_NAMES = ("lmp", "lmp_serial", "lmp_mpi", "lammps")

function lammps_executable()
    chosen = get(ENV, "SOFTPACK_LMP", "")
    if !isempty(chosen)
        Sys.isexecutable(chosen) || fail("SOFTPACK_LMP is set to '", chosen,
                                         "', which is not an executable file")
        return chosen
    end
    for name in LAMMPS_NAMES
        found = Sys.which(name)
        found === nothing || return found
    end
    fail("LAMMPS not found: set SOFTPACK_LMP to the lmp executable, or put lmp, ",
         "lmp_serial, lmp_mpi or lammps on PATH")
end

function last_lines(path::AbstractString; count::Int = 20)
    text = split(read(path, String), '\n')
    return join(text[max(1, end - count + 1):end], "\n")
end

# Zero-step run on the data file: per-atom forces (sorted by id) and the pressure.
function run_lammps(exe::AbstractString, data::AbstractString, header::DataHeader)
    mktempdir() do work
        script = joinpath(work, "compare.in")
        dump = joinpath(work, "forces.dump")
        pressure = joinpath(work, "pressure.txt")
        logfile = joinpath(work, "lammps.out")
        commands = String["units lj"]
        header.two_d && push!(commands, "dimension 2")
        append!(commands, ["atom_style sphere", "comm_modify vel yes", "boundary p p p",
                           "read_data \"$(abspath(data))\"", "pair_style granular"])
        append!(commands, header.pair_coeffs)
        append!(commands, ["run 0 post no",
                           "write_dump all custom \"$dump\" id fx fy fz modify sort id " *
                           "format float \"%.17g\"",
                           "variable press_value equal press",
                           "variable press_text format press_value \"%.17g\"",
                           "print \"\${press_text}\" file \"$pressure\" screen no"])
        write(script, join(commands, "\n") * "\n")

        process = run(pipeline(ignorestatus(Cmd(`$exe -log none -in $script`; dir = work));
                               stdout = logfile, stderr = logfile))
        success(process) || fail("LAMMPS exited with status ", process.exitcode,
                                 "; end of its output:\n", last_lines(logfile))
        (isfile(dump) && isfile(pressure)) || fail("LAMMPS ran but wrote no dump or pressure file")

        ids, forces = read_dump(dump)
        pressure_value = parse_float(strip(read(pressure, String)), pressure)
        return ids, forces, pressure_value
    end
end

function compare(directory::AbstractString, tag::AbstractString)
    data = joinpath(directory, tag * ".lammps")
    particles_path = joinpath(directory, tag * "_particles.csv")
    contacts_path = joinpath(directory, tag * "_contacts.csv")
    isfile(data) || fail("no such file: ", data)
    header = read_header(readlines(data), data)

    reference = read_table(particles_path, 7)     # id, x, y, z, fx, fy, fz
    contacts = read_table(contacts_path, 4)       # first, second, overlap, normal_force
    size(contacts, 1) > 0 || fail("no contacts in ", contacts_path, ": <f_n> is undefined")
    size(reference, 1) > 0 || fail("no particles in ", particles_path)
    scale = sum(view(contacts, :, 4)) / size(contacts, 1)

    ids, forces, lammps_pressure = run_lammps(lammps_executable(), data, header)
    lmp_order = sortperm(ids)
    atom_force = forces[lmp_order, :]
    lmp_ids = ids[lmp_order]
    nlocal = size(atom_force, 1)

    reference = reference[sortperm(reference[:, 1]), :]
    nlocal == size(reference, 1) || fail("LAMMPS has ", nlocal, " atoms but ",
                                         particles_path, " has ", size(reference, 1))
    lmp_ids == reference[:, 1] || fail("atom ids in LAMMPS and in ", particles_path,
                                       " differ; the atoms cannot be paired")

    forces_ref = view(reference, :, 5:7)
    atom_max = maximum(abs.(atom_force .- forces_ref))
    mean_force = sum(abs, forces_ref) / length(forces_ref)

    softpack_pressure = header.pressure
    softpack_pressure == 0 && fail("SoftPack pressure in ", data,
                                   " is zero, so the relative pressure gap is undefined")
    pressure_gap = abs(lammps_pressure - softpack_pressure) / softpack_pressure

    println("atoms: $nlocal, contacts: $(size(contacts, 1)), <f_n>: $(sci(scale, 6))")
    println("atom forces: max |datom| = $(sci(atom_max, 3)), mean |f| = $(sci(mean_force, 3))")
    println("pressure: softpack $(sci(softpack_pressure, 6)), lammps $(sci(lammps_pressure, 6))")
    println("max |datom| / <f_n> = $(sci(atom_max / scale, 3))")
    println("pressure relative = $(sci(pressure_gap, 3))")
    return nothing
end

function main(args)
    length(args) >= 2 || fail("usage: julia --project=. benchmarks/cross_code/compare.jl ",
                              "<directory> <tag>")
    compare(args[1], args[2])
end

end # module CompareLAMMPS

if abspath(PROGRAM_FILE) == abspath(@__FILE__)
    try
        CompareLAMMPS.main(ARGS)
    catch err
        err isa CompareLAMMPS.CompareError || rethrow()
        println(stderr, "compare.jl: ", err.message)
        exit(1)
    end
end
