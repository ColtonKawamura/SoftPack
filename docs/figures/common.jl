# Shared helpers for the docs figures: the CSV the run scripts write and the
# figure scripts read, one row per trace sample.
#
#   julia --project=. docs/figures/fig_<name>.jl      redraws one figure
#   julia --project=. docs/figures/runs/<name>.jl     remeasures its data
#
# See docs/figures/README.md for the table of figures and their commands.

using Printf: @sprintf

const FIGURE_ROOT = normpath(joinpath(@__DIR__))
const DATA_ROOT = joinpath(FIGURE_ROOT, "data")
const SOURCE_ROOT = normpath(joinpath(FIGURE_ROOT, "..", "src"))

"""The columns of a trace CSV, in order."""
const TRACE_COLUMNS = ("index_step", "pressure", "fraction_packing", "force_residual",
                       "acceleration_max", "energy_kinetic_mean")

"""
    write_trace(path, packing) -> path

Write the run's sampled trace as CSV: one row per sample, the columns `TRACE_COLUMNS`.
"""
function write_trace(path::AbstractString, packing)
    trace = packing.trace
    isdir(dirname(path)) || mkpath(dirname(path))
    open(path, "w") do io
        println(io, join(TRACE_COLUMNS, ","))
        for index_sample in eachindex(trace.indices_step)
            # six significant digits: enough for a figure, and it keeps the CSV small
            println(io, join((trace.indices_step[index_sample],
                              @sprintf("%.6g", trace.pressures[index_sample]),
                              @sprintf("%.6g", trace.fractions_packing[index_sample]),
                              @sprintf("%.6g", trace.forces_residual[index_sample]),
                              @sprintf("%.6g", trace.accelerations_max[index_sample]),
                              @sprintf("%.6g", trace.energies_kinetic_mean[index_sample])),
                             ","))
        end
    end
    return path
end

"""
    read_trace(path) -> NamedTuple

Read a trace CSV into `(index_step = [...], pressure = [...], ...)`.
"""
function read_trace(path::AbstractString)
    columns = [Float64[] for _ in TRACE_COLUMNS]
    open(path) do io
        readline(io)
        for csv_line in eachline(io)
            isempty(strip(csv_line)) && continue
            for (index_column, field_text) in enumerate(split(csv_line, ','))
                push!(columns[index_column], parse(Float64, field_text))
            end
        end
    end
    return NamedTuple{Tuple(Symbol.(TRACE_COLUMNS))}(Tuple(columns))
end

"""
    write_table(path, columns::Pair...) -> path

Write a small table as CSV, the first of each pair its column name.
"""
function write_table(path::AbstractString, columns::Pair...)
    isdir(dirname(path)) || mkpath(dirname(path))
    open(path, "w") do io
        println(io, join(first.(columns), ","))
        for index_row in 1:length(last(first(columns)))
            println(io, join((last(column)[index_row] for column in columns), ","))
        end
    end
    return path
end

"""
    read_table(path) -> NamedTuple

Read a table written by `write_table`.
"""
function read_table(path::AbstractString)
    lines = readlines(path)
    column_names = Symbol.(split(lines[1], ','))
    column_values = [Float64[] for _ in column_names]
    for csv_line in lines[2:end]
        isempty(strip(csv_line)) && continue
        for (index_column, field_text) in enumerate(split(csv_line, ','))
            push!(column_values[index_column], parse(Float64, field_text))
        end
    end
    return NamedTuple{Tuple(column_names)}(Tuple(column_values))
end

"""Where a page's figure file lives."""
build_path_figure(name::AbstractString) = joinpath(SOURCE_ROOT, name)
