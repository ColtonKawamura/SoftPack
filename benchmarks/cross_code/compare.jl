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
Base.showerror(io::IO, compare_error::CompareError) = print(io, compare_error.message)

throw_compare_error(message_parts...) = throw(CompareError(string(message_parts...)))

# Format like Python's "%.<digits>e": nan, inf and -inf spelled the Python way.
function format_scientific(value::Real, digits_number::Int)
    isnan(value) && return "nan"
    isinf(value) && return value > 0 ? "inf" : "-inf"
    return Printf.format(Printf.Format("%.$(digits_number)e"), value)
end

function parse_float(token::AbstractString, source_name::AbstractString)
    value = tryparse(Float64, token)
    value === nothing &&
        throw_compare_error("cannot read '", token, "' as a number in ", source_name)
    return value
end

# What the reader of a data file header needs
struct DataHeader
    pair_coefficients::Vector{String}
    is_two_dimensional::Bool
    pressure::Float64
end

function read_header(lines::Vector{String}, path_data::AbstractString)
    pair_coefficients = String[strip(chopprefix(line, "#")) for line in lines
                               if startswith(line, "# pair_coeff")]
    z_min_lines = [line for line in lines if occursin("zlo zhi", line)]
    isempty(z_min_lines) && throw_compare_error("no 'zlo zhi' line in ", path_data)
    z_min = parse_float(first(split(first(z_min_lines))), path_data)
    is_two_dimensional = z_min < 0.0

    diameter_lines = [line for line in lines if startswith(line, "# diameter_reference")]
    isempty(diameter_lines) &&
        throw_compare_error("no '# diameter_reference' line in ", path_data)
    text_pieces = split(first(diameter_lines), "pressure ")
    if length(text_pieces) < 2 || isempty(split(text_pieces[2]))
        throw_compare_error(
            "no pressure value after 'pressure ' in the '# diameter_reference' line of ",
            path_data)
    end
    pressure = parse_float(first(split(text_pieces[2])), path_data)
    return DataHeader(pair_coefficients, is_two_dimensional, pressure)
end

# Rows of a comma-separated file after its one header line, like numpy.loadtxt(skiprows =
# 1).
function read_table(path::AbstractString, columns_number::Int)
    isfile(path) || throw_compare_error("no such file: ", path)
    lines = readlines(path)
    rows = Vector{Float64}[]
    for csv_line in Iterators.drop(lines, 1)
        isempty(strip(csv_line)) && continue
        fields = split(csv_line, ',')
        length(fields) == columns_number ||
            throw_compare_error(path, ": expected ", columns_number, " columns, found ",
                                length(fields), " in '", csv_line, "'")
        push!(rows, [parse_float(strip(field), path) for field in fields])
    end
    values_table = Matrix{Float64}(undef, length(rows), columns_number)
    for (index_row, row_values) in enumerate(rows)
        values_table[index_row, :] = row_values
    end
    return values_table
end

# Atom ids and forces from a LAMMPS custom dump written with `id fx fy fz`.
function read_lammps_dump(path::AbstractString)
    lines = readlines(path)
    index_header = findfirst(line -> startswith(line, "ITEM: ATOMS"), lines)
    index_header === nothing && throw_compare_error("no ATOMS section in ", path)
    columns = split(lines[index_header])[3:end]
    find_column(name) = (index_column = findfirst(==(name), columns);
                         index_column === nothing ?
                         throw_compare_error("no '", name, "' column in ", path) :
                         index_column)
    column_id, column_force_x, column_force_y, column_force_z =
        find_column("id"), find_column("fx"), find_column("fy"), find_column("fz")
    rows = [split(line) for line in lines[index_header + 1:end] if !isempty(strip(line))]
    particles_ids = Float64[]
    forces = Matrix{Float64}(undef, length(rows), 3)
    for (index_row, row_values) in enumerate(rows)
        length(row_values) == length(columns) ||
            throw_compare_error("dump line has ", length(row_values), " fields, expected ",
                                length(columns), " in ", path)
        push!(particles_ids, parse_float(row_values[column_id], path))
        forces[index_row, 1] = parse_float(row_values[column_force_x], path)
        forces[index_row, 2] = parse_float(row_values[column_force_y], path)
        forces[index_row, 3] = parse_float(row_values[column_force_z], path)
    end
    return particles_ids, forces
end

const LAMMPS_NAMES = ("lmp", "lmp_serial", "lmp_mpi", "lammps")

function find_lammps_executable()
    chosen = get(ENV, "SOFTPACK_LMP", "")
    if !isempty(chosen)
        Sys.isexecutable(chosen) ||
            throw_compare_error("SOFTPACK_LMP is set to '", chosen,
                                "', which is not an executable file")
        return chosen
    end
    for name in LAMMPS_NAMES
        found = Sys.which(name)
        found === nothing || return found
    end
    throw_compare_error(
        "LAMMPS not found: set SOFTPACK_LMP to the lmp executable, or put lmp, ",
        "lmp_serial, lmp_mpi or lammps on PATH")
end

function read_last_lines(path::AbstractString; lines_number::Int = 20)
    text_lines = split(read(path, String), '\n')
    return join(text_lines[max(1, end - lines_number + 1):end], "\n")
end

# Zero-step run on the data file: per-atom forces (sorted by id) and the pressure.
function run_lammps(path_executable::AbstractString, path_data::AbstractString,
                    header::DataHeader)
    mktempdir() do directory_work
        path_script = joinpath(directory_work, "compare.in")
        path_dump = joinpath(directory_work, "forces.dump")
        path_pressure = joinpath(directory_work, "pressure.txt")
        path_log = joinpath(directory_work, "lammps.out")
        commands = String["units lj"]
        header.is_two_dimensional && push!(commands, "dimension 2")
        append!(commands, ["atom_style sphere", "comm_modify vel yes", "boundary p p p",
                           "read_data \"$(abspath(path_data))\"", "pair_style granular"])
        append!(commands, header.pair_coefficients)
        append!(commands,
                ["run 0 post no",
                 "write_dump all custom \"$path_dump\" id fx fy fz modify sort id " *
                 "format float \"%.17g\"",
                 "variable press_value equal press",
                 "variable press_text format press_value \"%.17g\"",
                 "print \"\${press_text}\" file \"$path_pressure\" screen no"])
        write(path_script, join(commands, "\n") * "\n")

        process =
            run(pipeline(ignorestatus(Cmd(`$path_executable -log none -in $path_script`;
                                          dir = directory_work));
                         stdout = path_log, stderr = path_log))
        success(process) ||
            throw_compare_error("LAMMPS exited with status ", process.exitcode,
                                "; end of its output:\n", read_last_lines(path_log))
        (isfile(path_dump) && isfile(path_pressure)) ||
            throw_compare_error("LAMMPS ran but wrote no dump or pressure file")

        particles_ids, forces = read_lammps_dump(path_dump)
        pressure = parse_float(strip(read(path_pressure, String)), path_pressure)
        return particles_ids, forces, pressure
    end
end

function compare_case(directory::AbstractString, case_name::AbstractString)
    path_data = joinpath(directory, case_name * ".lammps")
    particles_path = joinpath(directory, case_name * "_particles.csv")
    contacts_path = joinpath(directory, case_name * "_contacts.csv")
    isfile(path_data) || throw_compare_error("no such file: ", path_data)
    header = read_header(readlines(path_data), path_data)

    particles_softpack = read_table(particles_path, 7)     # id, x, y, z, fx, fy, fz
    # first, second, overlap, normal_force
    contacts_softpack = read_table(contacts_path, 4)
    size(contacts_softpack, 1) > 0 ||
        throw_compare_error("no contacts in ", contacts_path, ": <f_n> is undefined")
    size(particles_softpack, 1) > 0 ||
        throw_compare_error("no particles in ", particles_path)
    force_normal_mean = sum(view(contacts_softpack, :, 4)) / size(contacts_softpack, 1)

    particles_ids, forces, pressure_lammps = run_lammps(find_lammps_executable(), path_data,
                                                        header)
    order_lammps = sortperm(particles_ids)
    forces_lammps = forces[order_lammps, :]
    ids_lammps = particles_ids[order_lammps]
    particles_number = size(forces_lammps, 1)

    particles_softpack = particles_softpack[sortperm(particles_softpack[:, 1]), :]
    particles_number == size(particles_softpack, 1) ||
        throw_compare_error("LAMMPS has ", particles_number, " atoms but ", particles_path,
                            " has ", size(particles_softpack, 1))
    ids_lammps == particles_softpack[:, 1] ||
        throw_compare_error("atom ids in LAMMPS and in ", particles_path,
                            " differ; the atoms cannot be paired")

    forces_softpack = view(particles_softpack, :, 5:7)
    force_difference_max = maximum(abs.(forces_lammps .- forces_softpack))
    force_mean = sum(abs, forces_softpack) / length(forces_softpack)

    pressure_softpack = header.pressure
    pressure_softpack == 0 &&
        throw_compare_error("SoftPack pressure in ", path_data,
                            " is zero, so the relative pressure gap is undefined")
    pressure_gap = abs(pressure_lammps - pressure_softpack) / pressure_softpack

    println("atoms: $particles_number, contacts: $(size(contacts_softpack, 1)), <f_n>: " *
            "$(format_scientific(force_normal_mean, 6))")
    println("atom forces: max |datom| = $(format_scientific(force_difference_max, 3)), " *
            "mean |f| = $(format_scientific(force_mean, 3))")
    println("pressure: softpack $(format_scientific(pressure_softpack, 6)), lammps " *
            "$(format_scientific(pressure_lammps, 6))")
    println("max |datom| / <f_n> = " *
            "$(format_scientific(force_difference_max / force_normal_mean, 3))")
    println("pressure relative = $(format_scientific(pressure_gap, 3))")
    return nothing
end

function main(arguments)
    length(arguments) >= 2 ||
        throw_compare_error("usage: julia --project=. benchmarks/cross_code/compare.jl ",
                            "<directory> <tag>")
    compare_case(arguments[1], arguments[2])
end

end # module CompareLAMMPS

if abspath(PROGRAM_FILE) == abspath(@__FILE__)
    try
        CompareLAMMPS.main(ARGS)
    catch compare_error
        compare_error isa CompareLAMMPS.CompareError || rethrow()
        println(stderr, "compare.jl: ", compare_error.message)
        exit(1)
    end
end
