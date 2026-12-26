# Analyze benchmarks/shear_modulus.csv: the paper's collapse P(G<0) against the
# excess contact number, the lambda-min against G map, and the tables the pages
# quote. Figures are drawn by the package's own SVG writer and copied into the
# docs tree.
#
# Run: julia --project=. benchmarks/shear_modulus_analyze.jl [csv] [outdir]
#
# The paper block is the 2D grid: N = 16..1024, P = 1e-6..1e-2, seeds per N.
# Only converged rows enter its rates: a run that stalls at the Float64 force
# floor before reaching the target pressure is not a packing at that pressure,
# and its verdict (often a marginal one, lambda ~ 1e-13) is not a state of the
# paper's ensemble.
#
# The grid block is the factorial sweep: every combination of the discrete
# pack() axes at N = 32 (2D) or 64 (3D), with Walls rows carrying z only. Its
# rows are deliberate interaction tests, so a nonconverged row still carries a
# verdict; rows whose verdict sits at |lambda| < 1e-9 (a mechanism, not a
# modulus) are counted in the "marginal" column instead of being trusted.

using SoftPack
import SoftPack: figure, axis!, lines!, scatter!, text!, threshold!, legend!, save
using Printf: @sprintf
using Statistics: mean, median

const SCRIPT_DIRECTORY = @__DIR__
const CSV_PATH = length(ARGS) >= 1 ? ARGS[1] :
                 joinpath(SCRIPT_DIRECTORY, "shear_modulus.csv")
const OUTPUT_DIRECTORY = length(ARGS) >= 2 ? ARGS[2] : SCRIPT_DIRECTORY
const DOCS_DIRECTORY = get(ENV, "SOFTPACK_DOCS_DIR",
                           normpath(joinpath(SCRIPT_DIRECTORY, "..", "docs", "src",
                                             "benchmarks")))

function save_figure(plot_figure, name)
    save(plot_figure, joinpath(OUTPUT_DIRECTORY, name))
    isdir(DOCS_DIRECTORY) && save(plot_figure, joinpath(DOCS_DIRECTORY, name))
    return println("wrote ", name)
end

struct ShearRow
    block::String
    index_attempt::Int
    name::String
    status::String
    dimension::Int
    particles_number::Int
    rattlers_number::Int
    pressure::Float64         # the pressure the packing reached
    pressure_target::Float64  # the pressure that was asked for (NaN on the grid block)
    fraction_packing::Float64
    contacts_number_per_particle::Float64
    contacts_number_excess_per_particle::Float64
    contacts_number_excess::Float64
    components_number_free::Int
    eigenvalue_min::Float64
    modulus_shear_min::Float64
    modulus_shear_max::Float64
    modulus_shear_mean::Float64
    law_contact::String
    friction_model::String
    boundary::String
    shear_type::String
end

parse_number_or_nan(text) = (value = tryparse(Float64, text);
                             value === nothing ? NaN : value)

parse_pressure_target(name) = (pressure_match = match(r"P=([0-9.eE+\-]+)", name);
                               pressure_match === nothing ? NaN :
                               parse(Float64, pressure_match.captures[1]))

function load_rows(path)
    rows = ShearRow[]
    for (index_line, csv_line) in enumerate(eachline(path))
        index_line == 1 && continue
        isempty(strip(csv_line)) && continue
        row_fields = split(csv_line, ',')
        length(row_fields) >= 24 || continue
        shear_type = strip(row_fields[24])
        name = row_fields[3]
        # refused/error rows carry no numbers: they are counted by status, not here
        (tryparse(Int, row_fields[9]) === nothing ||
            tryparse(Int, row_fields[8]) === nothing) &&
        continue
        push!(rows,
              ShearRow(row_fields[1], parse(Int, row_fields[2]), name, row_fields[4],
                       parse(Int, row_fields[8]), parse(Int, row_fields[9]),
                       parse(Int, row_fields[10]), parse_number_or_nan(row_fields[11]),
                       row_fields[1] == "paper" ? parse_pressure_target(name) : NaN,
                       parse_number_or_nan(row_fields[12]),
                       parse_number_or_nan(row_fields[13]),
                       parse_number_or_nan(row_fields[14]),
                       parse_number_or_nan(row_fields[15]), parse(Int, row_fields[16]),
                       parse_number_or_nan(row_fields[17]),
                       parse_number_or_nan(row_fields[18]),
                       parse_number_or_nan(row_fields[19]),
                       parse_number_or_nan(row_fields[20]), row_fields[21], row_fields[22],
                       row_fields[23], shear_type))
    end
    return rows
end

has_verdict(row) = row.shear_type in ("I", "II", "III")
is_improperly_jammed(row) = row.shear_type == "II" || row.shear_type == "III"
is_marginal(row) = has_verdict(row) && abs(row.eigenvalue_min) < 1e-9

group_paper_rows(rows) = Dict((particles_number, pressure_target) =>
                              [row
                               for row in rows
                               if row.block == "paper" &&
                                  row.particles_number == particles_number &&
                                  row.pressure_target == pressure_target]
                              for particles_number in (16, 32, 64, 128, 256, 512, 1024)
                              for pressure_target in (1e-6, 1e-5, 1e-4, 1e-3, 1e-2))

# --- the paper's collapse --------------------------------------------------

function draw_figure_fraction(rows)
    points = Tuple{Int,Float64,Float64,Int}[]
    # each: particles, mean excess contacts, fraction improper, packings
    for ((particles_number, pressure_target), group_rows) in group_paper_rows(rows)
        rows_converged = [row
                          for row in group_rows if row.status == "ok" && has_verdict(row)]
        isempty(rows_converged) && continue
        push!(points,
              (particles_number, mean(row.contacts_number_excess for row in rows_converged),
               count(is_improperly_jammed, rows_converged) / length(rows_converged),
               length(rows_converged)))
    end
    isempty(points) &&
        (println("no converged paper rows; skipping the fraction figure"); return)
    contacts_numbers_excess = [point[2] for point in points]
    plot_figure = figure(width = 880, height = 480)
    plot_axis = axis!(plot_figure, 0.11, 0.17, 0.63, 0.74;
                      x_limits = (max(minimum(contacts_numbers_excess) / 1.6, 0.8),
                                  maximum(contacts_numbers_excess) * 1.6),
                      y_limits = (-0.03, 1.06), x_scale = :log, x_label = "N dz^CO",
                      y_label = "fraction with G < 0",
                      title = "CO packings unstable to shear, 2D (PRL 109, 095703)")
    colors = Dict(16 => :blue, 32 => :orange, 64 => :green, 128 => :red,
                  256 => :purple, 512 => :brown, 1024 => :gray)
    for particles_number in sort(unique(point[1] for point in points))
        points_same_size = [point for point in points if point[1] == particles_number]
        scatter!(plot_axis, [point[2] for point in points_same_size],
                 [point[3] for point in points_same_size]; color = colors[particles_number],
                 size = 3.0, label = "N = $particles_number")
    end
    threshold!(plot_axis, 1.0; color = :black, width = 0.9, dash_pattern = [6.0, 4.0])
    legend!(plot_axis; size = 9.0, anchor = "east")
    save_figure(plot_figure, "fig5_shear_fraction.svg")
end

# --- lambda-min against G --------------------------------------------------

function draw_figure_eigenvalue(rows)
    rows_shown = [row
                  for row in rows
                  if row.block == "paper" && row.status == "ok" && has_verdict(row) &&
                     row.pressure_target <= 1e-4]
    isempty(rows_shown) &&
    (rows_shown = [row
                   for row in rows
                   if row.block == "paper" && row.status == "ok" && has_verdict(row)])
    isempty(rows_shown) && (rows_shown = rows)
    isempty(rows_shown) && (println("no rows; skipping the lambda figure"); return)
    eigenvalues = getfield.(rows_shown, :eigenvalue_min)
    moduli_shear = getfield.(rows_shown, :modulus_shear_min)
    x_min, x_max = minimum(eigenvalues), maximum(eigenvalues)
    y_min, y_max = minimum(moduli_shear), maximum(moduli_shear)
    x_padding = 0.08 * max(x_max - x_min, 1e-9)
    y_padding = 0.08 * max(y_max - y_min, 1e-9)
    plot_figure = figure(width = 880, height = 480)
    plot_axis = axis!(plot_figure, 0.11, 0.17, 0.63, 0.74;
                      x_limits = (x_min - x_padding, x_max + x_padding),
                      y_limits = (y_min - y_padding, y_max + y_padding),
                      x_label = "lambda_min", y_label = "G_min",
                      title = "Smallest extended-Hessian eigenvalue against G_min")
    for (shear_type, color, label) in (("I", :blue, "type I"), ("II", :red, "type II"),
                                       ("III", :orange, "type III"))
        rows_same_type = [row for row in rows_shown if row.shear_type == shear_type]
        isempty(rows_same_type) && continue
        scatter!(plot_axis, getfield.(rows_same_type, :eigenvalue_min),
                 getfield.(rows_same_type, :modulus_shear_min); color = color, size = 2.4,
                 label = label)
    end
    threshold!(plot_axis, 0.0; color = :black, width = 0.8, dash_pattern = [5.0, 4.0],
               label = "G = 0")
    legend!(plot_axis; size = 9.0, anchor = "north west")
    save_figure(plot_figure, "fig6_shear_lambda.svg")
end

# --- tables ----------------------------------------------------------------

function print_paper_table(rows)
    println("\n## Paper block: fraction with G < 0 (converged rows)")
    println("\n| N | " * join(("P = " * @sprintf("%.0e", pressure_target)
                               for pressure_target in (1e-6, 1e-5, 1e-4, 1e-3, 1e-2)),
                              " | ") * " |")
    println("|---:|" * repeat("---:|", 5))
    for particles_number in (16, 32, 64, 128, 256, 512, 1024)
        table_cells = String[]
        for pressure_target in (1e-6, 1e-5, 1e-4, 1e-3, 1e-2)
            rows_converged =
                [row
                 for row in group_paper_rows(rows)[(particles_number, pressure_target)]
                 if row.status == "ok" && has_verdict(row)]
            push!(table_cells,
                  isempty(rows_converged) ? "—" :
                  @sprintf("%.2f", count(is_improperly_jammed,
                                         rows_converged) / length(rows_converged)))
        end
        println("| $particles_number | " * join(table_cells, " | ") * " |")
    end
    println("\n| N | P | converged | stalled | mean N dz | median lambda |")
    println("|---|---:|---:|---:|---:|---:|")
    for particles_number in (16, 32, 64, 128, 256, 512, 1024),
        pressure_target in (1e-6, 1e-5, 1e-4, 1e-3, 1e-2)
        group_rows = group_paper_rows(rows)[(particles_number, pressure_target)]
        isempty(group_rows) && continue
        rows_converged = [row
                          for row in group_rows if row.status == "ok" && has_verdict(row)]
        println(@sprintf("| %d | %.0e | %d | %d | %s | %s |", particles_number,
                         pressure_target, length(rows_converged),
                         length(group_rows) - length(rows_converged),
                         isempty(rows_converged) ? "—" : @sprintf("%.1f", mean(
                             row.contacts_number_excess for row in rows_converged)),
                         isempty(rows_converged) ? "—" : @sprintf(
                             "%.2e", median(row.eigenvalue_min for row in rows_converged))))
    end
end

function print_family_table(rows)
    println("\n## Grid block: every combination family")
    println("\n| family | rows | verdicts | I | II | III | fraction G < 0 | marginal |")
    println("|---|---:|---:|---:|---:|---:|---:|---:|")
    families = Dict{String,Vector{ShearRow}}()
    for row in rows
        row.block == "paper" && continue
        family_name =
            @sprintf("%dD %s %s %s", row.dimension, row.boundary, row.law_contact,
                     row.friction_model == "none" ? "frictionless" : row.friction_model)
        push!(get!(families, family_name, ShearRow[]), row)
    end
    for family_name in sort(collect(keys(families)))
        family_rows = families[family_name]
        rows_with_verdict = [row for row in family_rows if has_verdict(row)]
        println(@sprintf("| %s | %d | %d | %d | %d | %d | %s | %d |", family_name,
                         length(family_rows), length(rows_with_verdict),
                         count(row -> row.shear_type == "I", rows_with_verdict),
                         count(row -> row.shear_type == "II", rows_with_verdict),
                         count(row -> row.shear_type == "III", rows_with_verdict),
                         isempty(rows_with_verdict) ? "—" : @sprintf("%.2f", count(
                             is_improperly_jammed,
                             rows_with_verdict) / length(rows_with_verdict)),
                         count(is_marginal, rows_with_verdict)))
    end
end

function print_totals(rows)
    rows_resolved = [row
                     for row in rows
                     if has_verdict(row) && row.boundary == "Periodic" && !is_marginal(row)]
    println("\n## Totals (periodic rows with a resolved verdict)")
    println(@sprintf("- rows: %d, type I %d, II %d, III %d, fraction G < 0 %.2f", length(
        rows_resolved), count(row -> row.shear_type == "I", rows_resolved), count(
            row -> row.shear_type == "II",
            rows_resolved), count(row -> row.shear_type == "III", rows_resolved), count(
                is_improperly_jammed, rows_resolved) / max(length(rows_resolved), 1)))
    println(@sprintf("- violations of the paper's rule (lambda > 0 and G < 0): %d",
                     count(row -> row.eigenvalue_min > 0 && row.modulus_shear_min < 0,
                           rows_resolved)))
    println(@sprintf("- type I with lambda <= 0: %d",
                     count(row -> row.shear_type == "I" && row.eigenvalue_min <= 0,
                           rows_resolved)))
    println(
        @sprintf("- rows without a verdict (Walls, or under D+1 non-rattler particles): %d",
                     count(row -> row.shear_type == "na", [row for row in rows])))
end

rows = load_rows(CSV_PATH)
println("rows with numbers: ", length(rows), "  (from ", CSV_PATH, ")")
draw_figure_fraction(rows)
draw_figure_eigenvalue(rows)
print_paper_table(rows)
print_family_table(rows)
print_totals(rows)
