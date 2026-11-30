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
const TRACE_COLUMNS = ("step", "pressure", "fraction", "residual", "acceleration", "energy")

"""
    write_trace(path, packing) -> path

Write the run's sampled trace as CSV: one row per sample, the columns `TRACE_COLUMNS`.
"""
function write_trace(path::AbstractString, packing)
    t = packing.trace
    isdir(dirname(path)) || mkpath(dirname(path))
    open(path, "w") do io
        println(io, join(TRACE_COLUMNS, ","))
        for i in eachindex(t.steps)
            # six significant digits: enough for a figure, and it keeps the CSV small
            println(io, join((t.steps[i], @sprintf("%.6g", t.pressure[i]),
                              @sprintf("%.6g", t.fraction[i]),
                              @sprintf("%.6g", t.residual[i]),
                              @sprintf("%.6g", t.acceleration[i]),
                              @sprintf("%.6g", t.energy[i])), ","))
        end
    end
    return path
end

"""
    read_trace(path) -> NamedTuple

Read a trace CSV into `(step = [...], pressure = [...], ...)`.
"""
function read_trace(path::AbstractString)
    columns = [Float64[] for _ in TRACE_COLUMNS]
    open(path) do io
        readline(io)
        for line in eachline(io)
            isempty(strip(line)) && continue
            for (k, field) in enumerate(split(line, ','))
                push!(columns[k], parse(Float64, field))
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
        for i in 1:length(last(first(columns)))
            println(io, join((last(c)[i] for c in columns), ","))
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
    names = Symbol.(split(lines[1], ','))
    values = [Float64[] for _ in names]
    for line in lines[2:end]
        isempty(strip(line)) && continue
        for (k, field) in enumerate(split(line, ','))
            push!(values[k], parse(Float64, field))
        end
    end
    return NamedTuple{Tuple(names)}(Tuple(values))
end

"""Where a page's figure file lives."""
figure_path(name::AbstractString) = joinpath(SOURCE_ROOT, name)
