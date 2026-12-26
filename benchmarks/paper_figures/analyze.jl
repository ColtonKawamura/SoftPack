# Analyze the SoftPack paper-benchmark CSV against O'Hern 2003 and Silbert 2010.
#
# Method
# ------
# phi_c is the zero-pressure intercept of phi(P) with the published exponent held fixed (c =
# 1 for Hookean, 3/2 for Hertzian), fitted on the low-pressure points P <= 1e-3. The
# exponent c is then fitted freely on the window 0.002 <= phi - phi_c <= 0.03 with P >= 1e-4
# (fallbacks in analyze_case; fit_table.md states them). zeta uses 0.002 <= phi - phi_c <=
# 0.10, P >= 1e-4 and z - z_c > 0.01. Every +/- is a seed-bootstrap standard deviation
# (bootstrap_case). The coordination exponent uses z_c = 2D fixed; a free-z_c fit is
# reported as the isostaticity check. The friction sweep is extrapolated to P = 0, as
# Silbert does, so the comparison is like for like: phi_c from a linear phi(P) fit and z_c
# from z against sqrt(P) (Delta phi proportional to P for Hookean contacts).
#
# Run:
#     julia --project=. benchmarks/paper_figures/analyze.jl [csv] [outdir]
#
# Writes the figures (SVG, drawn by the package's own writer), the fit tables and the
# scorecard next to the CSV, and copies the figures and scorecard into docs/src/benchmarks.

using SoftPack
import SoftPack: figure, axis!, lines!, scatter!, text!, threshold!, legend!, save
using Printf: @sprintf
using Random: Xoshiro
using Statistics: quantile

const SCRIPT_DIRECTORY = @__DIR__
const CSV_PATH = length(ARGS) >= 1 ? ARGS[1] :
                 joinpath(SCRIPT_DIRECTORY, "paper_benchmarks.csv")
const OUTPUT_DIRECTORY = length(ARGS) >= 2 ? ARGS[2] : dirname(abspath(CSV_PATH))
const DOCS_DIRECTORY = get(ENV, "SOFTPACK_DOCS_DIR",
                           normpath(joinpath(SCRIPT_DIRECTORY, "..", "..", "docs", "src",
                                             "benchmarks")))

"Write one figure next to the CSV and into the docs tree the site builds from."
function save_figure(plot_figure, name)
    save(plot_figure, joinpath(OUTPUT_DIRECTORY, name))
    isdir(DOCS_DIRECTORY) && save(plot_figure, joinpath(DOCS_DIRECTORY, name))
    return println("wrote ", name)
end

# O'Hern 2003, Phys. Rev. E 68, 011306, Table I
const OHERN_TABLE =
    Dict((2, "Hookean") =>
         (prefactor_pressure = 0.34, exponent_pressure = 1.01, prefactor_coordination = 3.6,
          exponent_coordination = 0.49, contacts_number_jamming = 3.98),
         (2, "Hertzian") =>
         (prefactor_pressure = 0.27, exponent_pressure = 1.50, prefactor_coordination = 3.3,
          exponent_coordination = 0.48, contacts_number_jamming = 3.98),
         (3, "Hookean") =>
         (prefactor_pressure = 0.28, exponent_pressure = 1.03, prefactor_coordination = 8.4,
          exponent_coordination = 0.47, contacts_number_jamming = 5.98),
         (3, "Hertzian") =>
         (prefactor_pressure = 0.18, exponent_pressure = 1.51, prefactor_coordination = 7.4,
          exponent_coordination = 0.49, contacts_number_jamming = 5.98))
# The bidisperse values: O'Hern, Langer, Liu, Nagel, Phys. Rev. Lett. 88, 075507 (2002), p.
# 3, which prints f* ~ 0.842 (2D) and f* ~ 0.648 (3D) with no error. The 2003 paper's only
# error (+/-0.001) is for 3D monodisperse spheres, 0.639.
const OHERN_FRACTION_PACKING_JAMMING =
    Dict((2, "Hookean") => 0.842, (2, "Hertzian") => 0.842, (3, "Hookean") => 0.648,
         (3, "Hertzian") => 0.648)

# Silbert 2010, Soft Matter 6, 2918, Table I
const SILBERT_TABLE = Dict(
    2 => (coefficient_friction = [0.0, 0.001, 0.01, 0.1, 0.2, 0.5, 1.0, 10.0],
          fraction_packing = [0.843, 0.843, 0.842, 0.836, 0.827, 0.801, 0.779, 0.767],
          contacts_number_per_particle = [3.96, 3.86, 3.85, 3.73, 3.59, 3.15, 2.91, 2.97]),
    3 => (coefficient_friction = [0.0, 0.001, 0.01, 0.1, 0.2, 0.5, 1.0, 10.0],
          fraction_packing = [0.639, 0.638, 0.634, 0.614, 0.595, 0.574, 0.556, 0.544],
          contacts_number_per_particle = [5.96, 5.93, 5.76, 5.17, 4.60, 4.22, 3.98, 3.88]),
)

# Silbert's Table I caption gives one range for his errors: "less than 1% for small mu to 4%
# at larger values of mu". The split by mu below is ours, not his, so the tables label these
# as assumed errors.
estimate_error_silbert(coefficient_friction) = coefficient_friction < 0.05 ? 0.01 :
                                               coefficient_friction < 0.5 ? 0.02 : 0.04

"One check: the difference over the combined standard error, and its verdict."
function judge_agreement(difference::Float64, error_softpack::Float64,
                         error_literature::Float64)
    score = difference / sqrt(error_softpack^2 + error_literature^2)
    agreement_word = abs(score) <= SCORE_CONSISTENT_MAX ? "consistent" : "tension"
    return (score = score, text = agreement_word * @sprintf(" (z = %+.1f)", score))
end

# Published uncertainties. O'Hern 2003 Table I prints +/-0.03 on c, +/-0.04 on the z
# exponent and +/-0.03 on z_c. The phi_J values (0.842 and 0.648) have no printed error, so
# the rounding of the printed value (+/-0.0005) stands in for one. A check is "consistent"
# when its difference from the published value is within SCORE_CONSISTENT_MAX combined
# standard errors: SoftPack's own (bootstrap or fit) and the published one. These constants
# were chosen in December 2026, after the first look at these results; the fixed tolerances
# of the first version are retired (DECISIONS, section 16).
const LITERATURE_ERROR_EXPONENT_PRESSURE = 0.03
const LITERATURE_ERROR_EXPONENT_COORDINATION = 0.04
const LITERATURE_ERROR_CONTACTS_NUMBER_JAMMING = 0.03
const LITERATURE_ERROR_FRACTION_PACKING = 0.0005
const SCORE_CONSISTENT_MAX = 2.0

"One benchmark row with the fields this analysis uses, parsed."
struct BenchmarkRow
    benchmark::String
    dimension::Int
    law_contact::String
    coefficient_friction::Union{Nothing,Float64}
    particles_number::Int
    seed::Int
    pressure::Float64
    fraction_packing::Float64
    contacts_number_per_particle::Float64
    converged::Bool
end

"Read the benchmark CSV, skipping any row without a pressure (an unfinished run)."
function load_rows(path::AbstractString)
    rows = BenchmarkRow[]
    lines = readlines(path)
    isempty(lines) && return rows
    header = split(lines[1], ',')
    index_by_column_name = Dict(String(column_name) => index_column
                                for (index_column, column_name) in enumerate(header))
    for csv_line in lines[2:end]
        isempty(strip(csv_line)) && continue
        row_fields = split(csv_line, ',')
        length(row_fields) >= length(header) || continue
        get(row_fields, index_by_column_name["pressure_target"], "") == "" && continue
        try
            push!(rows,
                  BenchmarkRow(
                      row_fields[index_by_column_name["benchmark"]],
                      parse(Int, row_fields[index_by_column_name["dimension"]]),
                      row_fields[index_by_column_name["law_contact"]],
                      row_fields[index_by_column_name["coefficient_friction"]] == "none" ?
                      nothing :
                      parse(Float64,
                            row_fields[index_by_column_name["coefficient_friction"]]),
                      parse(Int, row_fields[index_by_column_name["particles_number"]]),
                      parse(Int, row_fields[index_by_column_name["seed"]]),
                      parse(Float64, row_fields[index_by_column_name["pressure_target"]]),
                      parse(Float64, row_fields[index_by_column_name["fraction_packing"]]),
                      parse(Float64, row_fields[
                          index_by_column_name["contacts_number_per_particle"]]),
                      lowercase(row_fields[index_by_column_name["converged"]]) == "true"))
        catch
            # a line being appended by a concurrent run; the next pass will read it whole
            continue
        end
    end
    return rows
end

compute_mean(values) = sum(values) / length(values)
compute_standard_deviation(values) = length(values) < 2 ?
    0.0 :
    sqrt(sum((value - compute_mean(values))^2 for value in values) / (length(values) - 1))

"Least-squares slope, intercept and their standard errors."
function fit_line(x_values::Vector{Float64}, y_values::Vector{Float64})
    points_number = length(x_values)
    points_number >= 2 || return (slope = NaN, intercept = NaN, slope_error = NaN,
                                  intercept_error = NaN, points_number = points_number)
    x_mean = sum(x_values) / points_number
    y_mean = sum(y_values) / points_number
    sum_squares_x = sum((x_value - x_mean)^2 for x_value in x_values)
    sum_products_xy =
        sum((x_values[index_point] - x_mean) * (y_values[index_point] - y_mean)
            for index_point in 1:points_number)
    slope = sum_products_xy / sum_squares_x
    intercept = y_mean - slope * x_mean
    y_fitted = [intercept + slope * x_values[index_point]
                for index_point in 1:points_number]
    sum_squares_residual = sum((y_values[index_point] - y_fitted[index_point])^2
                               for index_point in 1:points_number)
    points_number_spare = points_number - 2
    variance_residual =
        points_number_spare > 0 ? sum_squares_residual / points_number_spare : NaN
    slope_error =
        points_number_spare > 0 ? sqrt(variance_residual / sum_squares_x) : NaN
    intercept_error =
        points_number_spare > 0 ?
        sqrt(variance_residual * (1 / points_number + x_mean^2 / sum_squares_x)) : NaN
    return (slope = slope, intercept = intercept, slope_error = slope_error,
            intercept_error = intercept_error, points_number = points_number)
end

"Slope, prefactor and slope error of a power law through points on log-log axes."
function fit_power_law(x_values, y_values)
    fitted_line = fit_line(log.(x_values), log.(y_values))
    return (exponent = fitted_line.slope, prefactor = exp(fitted_line.intercept),
            exponent_error = fitted_line.slope_error,
            points_number = fitted_line.points_number)
end

"Zero-pressure intercept with the published exponent; fitted on P <= 1e-3."
function fit_fraction_packing_jamming(pressures, fractions_packing, exponent)
    is_pressure_low = [pressure <= 1e-3 for pressure in pressures]
    fitted_line =
        fit_line([pressure^(1 / exponent)
                  for (pressure, is_used) in zip(pressures, is_pressure_low) if is_used],
                 [fraction_packing
                  for (fraction_packing, is_used) in zip(fractions_packing, is_pressure_low)
                  if is_used])
    return (fraction_packing_jamming = fitted_line.intercept,
            fraction_packing_jamming_error = fitted_line.intercept_error,
            points_number = fitted_line.points_number)
end

"Group O'Hern rows by (dimension, contact, N) and by pressure."
function group_rows_ohern(rows::Vector{BenchmarkRow})
    groups = Dict{Tuple{Int,String,Int},Dict{Float64,Vector{BenchmarkRow}}}()
    for row in rows
        row.benchmark == "ohern" && row.converged || continue
        rows_by_pressure = get!(groups,
                                (row.dimension, row.law_contact, row.particles_number),
                                Dict{Float64,Vector{BenchmarkRow}}())
        push!(get!(rows_by_pressure, row.pressure, BenchmarkRow[]), row)
    end
    groups_averaged = Dict{Tuple{Int,String,Int},NamedTuple}()
    for (group_key, rows_by_pressure) in groups
        pressures = sort(collect(keys(rows_by_pressure)))
        groups_averaged[group_key] =
            (pressure = pressures,
             fraction_packing =
                [compute_mean([row.fraction_packing
                               for row in rows_by_pressure[pressure]])
                 for pressure in pressures],
             fraction_packing_deviation =
                 [compute_standard_deviation([row.fraction_packing
                                              for row in rows_by_pressure[pressure]])
                  for pressure in pressures],
             contacts_number_per_particle =
                 [compute_mean([row.contacts_number_per_particle
                                for row in rows_by_pressure[pressure]])
                  for pressure in pressures],
             contacts_number_per_particle_deviation =
                 [compute_standard_deviation([row.contacts_number_per_particle
                                              for row in rows_by_pressure[pressure]])
                  for pressure in pressures],
             seeds_number = [length(rows_by_pressure[pressure]) for pressure in pressures],
             particles_number = group_key[3])
    end
    return groups_averaged
end

"Group finite-size rows by (dimension, N)."
function group_rows_finite_size(rows::Vector{BenchmarkRow})
    groups = Dict{Tuple{Int,Int},Vector{BenchmarkRow}}()
    for row in rows
        row.benchmark == "finiteness" && row.converged || continue
        push!(get!(groups, (row.dimension, row.particles_number), BenchmarkRow[]), row)
    end
    groups_averaged = Dict{Tuple{Int,Int},NamedTuple}()
    for (group_key, group_rows) in groups
        groups_averaged[group_key] =
            (fraction_packing = compute_mean([row.fraction_packing for row in group_rows]),
             fraction_packing_deviation =
                 compute_standard_deviation([row.fraction_packing for row in group_rows]),
             contacts_number_per_particle = compute_mean([row.contacts_number_per_particle
                                                          for row in group_rows]),
             contacts_number_per_particle_deviation = compute_standard_deviation(
                 [row.contacts_number_per_particle for row in group_rows]),
             seeds_number = length(group_rows))
    end
    return groups_averaged
end

"Group friction rows by (dimension, mu) and by pressure."
function group_rows_silbert(rows::Vector{BenchmarkRow}, groups_ohern)
    groups = Dict{Tuple{Int,Float64},Dict{Float64,Vector{BenchmarkRow}}}()
    for row in rows
        row.benchmark == "silbert" && row.converged || continue
        coefficient_friction = row.coefficient_friction === nothing ? 0.0 :
                               row.coefficient_friction
        rows_by_pressure = get!(groups, (row.dimension, coefficient_friction),
                                Dict{Float64,Vector{BenchmarkRow}}())
        push!(get!(rows_by_pressure, row.pressure, BenchmarkRow[]), row)
    end
    # 2D frictionless anchors are the N = 1024 O'Hern points (the same bidisperse system),
    # taken only at the pressures the friction sweep uses.
    for row in rows
        row.benchmark == "ohern" && row.converged && row.dimension == 2 &&
            row.law_contact == "Hookean" && row.particles_number == 1024 || continue
        row.pressure in (1e-4, 3e-4, 1e-3, 3e-3) || continue
        rows_by_pressure = get!(groups, (2, 0.0), Dict{Float64,Vector{BenchmarkRow}}())
        haskey(rows_by_pressure, row.pressure) && continue
        rows_by_pressure[row.pressure] = [row]
    end
    groups_averaged = Dict{Tuple{Int,Float64},NamedTuple}()
    for (group_key, rows_by_pressure) in groups
        pressures = sort(collect(keys(rows_by_pressure)))
        groups_averaged[group_key] =
            (pressure = pressures,
             fraction_packing =
                [compute_mean([row.fraction_packing
                               for row in rows_by_pressure[pressure]])
                 for pressure in pressures],
             fraction_packing_deviation =
                 [compute_standard_deviation([row.fraction_packing
                                              for row in rows_by_pressure[pressure]])
                  for pressure in pressures],
             contacts_number_per_particle =
                 [compute_mean([row.contacts_number_per_particle
                                for row in rows_by_pressure[pressure]])
                  for pressure in pressures],
             contacts_number_per_particle_deviation =
                 [compute_standard_deviation([row.contacts_number_per_particle
                                              for row in rows_by_pressure[pressure]])
                  for pressure in pressures],
             seeds_number = [length(rows_by_pressure[pressure]) for pressure in pressures])
    end
    return groups_averaged
end

"""
Friction rows of one stiffness setting: the sweep from `benchmark_friction` and the
no-friction anchor from `benchmark_anchor` (coefficient 0), grouped by dimension and friction
coefficient and by pressure.
"""
function group_rows_friction(rows::Vector{BenchmarkRow}, benchmark_friction::String,
                             benchmark_anchor::String)
    groups = Dict{Tuple{Int,Float64},Dict{Float64,Vector{BenchmarkRow}}}()
    for row in rows
        row.converged || continue
        if row.benchmark == benchmark_friction
            coefficient_friction = row.coefficient_friction
        elseif row.benchmark == benchmark_anchor
            coefficient_friction = 0.0
        else
            continue
        end
        rows_by_pressure = get!(groups, (row.dimension, coefficient_friction),
                                Dict{Float64,Vector{BenchmarkRow}}())
        push!(get!(rows_by_pressure, row.pressure, BenchmarkRow[]), row)
    end
    groups_averaged = Dict{Tuple{Int,Float64},NamedTuple}()
    for (group_key, rows_by_pressure) in groups
        pressures = sort(collect(keys(rows_by_pressure)))
        groups_averaged[group_key] =
            (pressure = pressures,
             fraction_packing =
                [compute_mean([row.fraction_packing
                               for row in rows_by_pressure[pressure]])
                 for pressure in pressures],
             fraction_packing_deviation =
                 [compute_standard_deviation([row.fraction_packing
                                              for row in rows_by_pressure[pressure]])
                  for pressure in pressures],
             contacts_number_per_particle =
                 [compute_mean([row.contacts_number_per_particle
                                for row in rows_by_pressure[pressure]])
                  for pressure in pressures],
             contacts_number_per_particle_deviation =
                 [compute_standard_deviation([row.contacts_number_per_particle
                                              for row in rows_by_pressure[pressure]])
                  for pressure in pressures],
             seeds_number = [length(rows_by_pressure[pressure]) for pressure in pressures])
    end
    return groups_averaged
end

"One O'Hern case analyzed: phi_c, c, z exponent and the free-z_c isostaticity fit."
function analyze_case(group_data; dimension::Int, law_contact::String)
    exponent = law_contact == "Hookean" ? 1.0 : 1.5
    jamming_fit = fit_fraction_packing_jamming(group_data.pressure,
                                               group_data.fraction_packing, exponent)
    distance_jamming = group_data.fraction_packing .- jamming_fit.fraction_packing_jamming
    points_pressure = [index_point
                       for index_point in eachindex(group_data.pressure)
                       if distance_jamming[index_point] >= 0.002 &&
                          distance_jamming[index_point] <= 0.03 &&
                          group_data.pressure[index_point] >= 1e-4]
    if length(points_pressure) < 2
        points_pressure = [index_point
                           for index_point in eachindex(group_data.pressure)
                           if distance_jamming[index_point] >= 0.002 &&
                              group_data.pressure[index_point] >= 1e-4]
    end
    pressure_fit = length(points_pressure) >= 2 ?
        fit_power_law(distance_jamming[points_pressure],
                      group_data.pressure[points_pressure]) :
        (exponent = NaN, prefactor = NaN, exponent_error = NaN, points_number = 0)
    contacts_number_jamming = dimension == 2 ? 4.0 : 6.0
    # The windows were chosen in December 2026 for their point counts: a window ending at
    # 0.03 keeps three pressures per case, and zeta uses 0.10 for more points. Neither was
    # read off O'Hern's Fig. 9, whose range is not printed; window_scan.md shows how far c
    # and zeta move.
    points_coordination = [index_point
                           for index_point in eachindex(group_data.pressure)
                           if distance_jamming[index_point] >= 0.002 &&
                              distance_jamming[index_point] <= 0.10 &&
                              group_data.pressure[index_point] >= 1e-4 &&
                              group_data.contacts_number_per_particle[index_point] -
                              contacts_number_jamming > 0.01]
    coordination_fit = length(points_coordination) >= 2 ?
        fit_power_law(distance_jamming[points_coordination],
                      [group_data.contacts_number_per_particle[index_point] -
                       contacts_number_jamming for index_point in points_coordination]) :
        (exponent = NaN, prefactor = NaN, exponent_error = NaN, points_number = 0)
    points_free = [index_point
                   for index_point in eachindex(group_data.pressure)
                   if distance_jamming[index_point] > 0 &&
                      group_data.pressure[index_point] >= 1e-4]
    coordination_fit_free = length(points_free) >= 3 ?
        fit_line([sqrt(distance_jamming[index_point]) for index_point in points_free],
                 group_data.contacts_number_per_particle[points_free]) :
        (slope = NaN, intercept = NaN, slope_error = NaN, intercept_error = NaN,
         points_number = 0)
    return (fraction_packing_jamming = jamming_fit.fraction_packing_jamming,
            fraction_packing_jamming_error = jamming_fit.fraction_packing_jamming_error,
            exponent_pressure = pressure_fit.exponent,
            exponent_pressure_error = pressure_fit.exponent_error,
            prefactor_pressure = pressure_fit.prefactor,
            exponent_coordination = coordination_fit.exponent,
            exponent_coordination_error = coordination_fit.exponent_error,
            prefactor_coordination = coordination_fit.prefactor,
            contacts_number_jamming_free = coordination_fit_free.intercept,
            contacts_number_jamming_free_error = coordination_fit_free.intercept_error,
            points_number_pressure = length(points_pressure),
            points_number_coordination = length(points_coordination))
end

"Pick the largest N that has at least four pressures for each (dimension, contact)."
function choose_primary_cases(groups_ohern)
    cases = Dict{Tuple{Int,String},NamedTuple}()
    for dimension in (2, 3), law_contact in ("Hookean", "Hertzian")
        candidates = [group_key
                      for group_key in keys(groups_ohern)
                      if group_key[1] == dimension && group_key[2] == law_contact &&
                         length(groups_ohern[group_key].pressure) >= 4]
        isempty(candidates) && continue
        particles_number = maximum(group_key[3] for group_key in candidates)
        cases[(dimension, law_contact)] =
            (particles_number = particles_number,
             data = groups_ohern[(dimension, law_contact, particles_number)])
    end
    return cases
end

"Extrapolate one friction case to P = 0: phi_c linear in P, z_c linear in sqrt(P)."
function extrapolate_to_zero_pressure(group_data)
    fraction_fit = fit_line(group_data.pressure, group_data.fraction_packing)
    coordination_fit = fit_line(sqrt.(group_data.pressure),
                                group_data.contacts_number_per_particle)
    # A P -> 0 intercept is only meaningful when phi(P) rises with P, as a Hookean packing
    # does (phi - phi_c = P / p0). Otherwise the intercept is reported as unresolved.
    is_resolved = fraction_fit.slope > 0 &&
                  fraction_fit.slope >= 3 * fraction_fit.slope_error
    return (fraction_packing_jamming = fraction_fit.intercept,
            fraction_packing_jamming_error = fraction_fit.intercept_error,
            contacts_number_jamming = coordination_fit.intercept,
            contacts_number_jamming_error = coordination_fit.intercept_error,
            points_number = length(group_data.pressure), slope = fraction_fit.slope,
            slope_error = fraction_fit.slope_error, is_resolved = is_resolved)
end

# --- drawing helpers --------------------------------------------------------
const HOOKEAN_COLOR = :blue
const HERTZIAN_COLOR = :red
choose_law_color(law_contact) = law_contact == "Hookean" ? HOOKEAN_COLOR : HERTZIAN_COLOR

"A vertical error bar with caps; `cap_half_width` is the half-width in x data units."
function draw_error_bar_y!(plot_axis, x_value, y_value, error_value; color = :blue,
                           width = 1.0, cap_half_width = 0.0, is_log_y = false)
    (isfinite(y_value) && isfinite(error_value) && error_value > 0) || return plot_axis
    limit_lower, limit_upper = y_value - error_value, y_value + error_value
    if is_log_y && limit_lower <= 0
        lines!(plot_axis, [x_value, x_value], [y_value, limit_upper]; color = color,
               width = width)
        cap_half_width > 0 &&
            lines!(plot_axis, [x_value - cap_half_width, x_value + cap_half_width],
                   [limit_upper, limit_upper]; color = color, width = width)
        return plot_axis
    end
    lines!(plot_axis, [x_value, x_value], [limit_lower, limit_upper]; color = color,
           width = width)
    cap_half_width > 0 || return plot_axis
    lines!(plot_axis, [x_value - cap_half_width, x_value + cap_half_width],
           [limit_lower, limit_lower]; color = color, width = width)
    lines!(plot_axis, [x_value - cap_half_width, x_value + cap_half_width],
           [limit_upper, limit_upper]; color = color, width = width)
    return plot_axis
end

"A horizontal error bar with caps; `cap_half_width` is the half-height in y data units."
function draw_error_bar_x!(plot_axis, x_value, y_value, error_value; color = :blue,
                           width = 1.0, cap_half_width = 0.0, is_log_x = false)
    (isfinite(x_value) && isfinite(error_value) && error_value > 0) || return plot_axis
    limit_lower, limit_upper = x_value - error_value, x_value + error_value
    if is_log_x && limit_lower <= 0
        lines!(plot_axis, [x_value, limit_upper], [y_value, y_value]; color = color,
               width = width)
        cap_half_width > 0 &&
            lines!(plot_axis, [limit_upper, limit_upper],
                   [y_value - cap_half_width, y_value + cap_half_width]; color = color,
                   width = width)
        return plot_axis
    end
    lines!(plot_axis, [limit_lower, limit_upper], [y_value, y_value]; color = color,
           width = width)
    cap_half_width > 0 || return plot_axis
    lines!(plot_axis, [limit_lower, limit_lower],
           [y_value - cap_half_width, y_value + cap_half_width]; color = color,
           width = width)
    lines!(plot_axis, [limit_upper, limit_upper],
           [y_value - cap_half_width, y_value + cap_half_width]; color = color,
           width = width)
    return plot_axis
end

"One figure: the jamming packing fraction against N, with the published value as a line."
function draw_figure_finite_size(groups_finite_size)
    isempty(groups_finite_size) && return nothing
    plot_figure = figure(width = 1000, height = 430)
    for (index_panel, dimension) in enumerate((2, 3))
        particles_numbers = sort([group_key[2]
                                  for group_key in keys(groups_finite_size)
                                  if group_key[1] == dimension])
        isempty(particles_numbers) && continue
        fraction_packing_published = dimension == 2 ? 0.842 : 0.648
        panel_left = index_panel == 1 ? 0.075 : 0.565
        plot_axis = axis!(
            plot_figure, panel_left, 0.18, 0.40, 0.70; x_limits = (50.0, 5000.0),
            y_limits = dimension == 2 ? (0.824, 0.847) : (0.624, 0.652), x_scale = :log,
            x_label = "\$N\$", y_label = "\$\\varphi\$",
            title = dimension == 2 ? "2D bidisperse, Hookean" : "3D bidisperse, Hookean",
            tick_label_size = 12.5, label_size = 14.5, title_size = 14.5)
        threshold!(plot_axis, fraction_packing_published; color = :gray, width = 1.0,
                   dash_pattern = [5.0, 3.0])
        text!(plot_axis, 70.0, fraction_packing_published,
              @sprintf("published %.3f", fraction_packing_published); size = 9.5,
              anchor = "start", y_offset = 9)
        fractions_packing =
            [groups_finite_size[(dimension, particles_number)].fraction_packing
             for particles_number in particles_numbers]
        deviations =
            [groups_finite_size[(dimension, particles_number)].fraction_packing_deviation
             for particles_number in particles_numbers]
        for (particles_number, fraction_packing, deviation) in zip(
            particles_numbers, fractions_packing, deviations)
            draw_error_bar_y!(plot_axis, float(particles_number), fraction_packing,
                              deviation; color = :blue, width = 1.0,
                              cap_half_width = particles_number * 0.035)
        end
        scatter!(plot_axis, float.(particles_numbers), fractions_packing; color = :blue,
                 size = 3.2)
        text!(plot_axis, last(particles_numbers), fractions_packing[end],
              @sprintf("%.4f", fractions_packing[end]); size = 10.5, anchor = "end",
              x_offset = -8, y_offset = -13)
        text!(plot_axis, 70.0, dimension == 2 ? 0.8255 : 0.6255, "\$P = 10^{-4}\$";
              size = 9.5)
    end
    return plot_figure
end

"One figure: pressure against distance to jamming, 2 x 2, with the published slope."
function draw_figure_pressure(cases, fits)
    isempty(cases) && return nothing
    plot_figure = figure(width = 1050, height = 760)
    for (index_panel, (dimension, law_contact)) in enumerate(
        ((2, "Hookean"), (2, "Hertzian"), (3, "Hookean"), (3, "Hertzian")))
        haskey(cases, (dimension, law_contact)) || continue
        panel_row = index_panel <= 2 ? 1 : 2
        panel_column = isodd(index_panel) ? 1 : 2
        panel_left = panel_column == 1 ? 0.075 : 0.565
        panel_bottom = panel_row == 1 ? 0.56 : 0.09
        plot_axis = axis!(
            plot_figure, panel_left, panel_bottom, 0.40, 0.37; x_limits = (3e-5, 0.15),
            y_limits = (5e-6, 3e-2), x_scale = :log, y_scale = :log,
            x_label = "\$\\varphi - \\varphi_c\$",
            y_label = law_contact == "Hookean" ? "\$P\\,d^{2-D}/k\$" :
                      "\$P\\,d^{5/2-D}/k\$",
            title =
                @sprintf("%dD, %s, \$N = %d\$", dimension, law_contact,
                         cases[(dimension, law_contact)].particles_number),
            tick_label_size = 12.5, label_size = 14.5, title_size = 14.5)
        group_data = cases[(dimension, law_contact)].data
        case_fit = fits[(dimension, law_contact)]
        distance_jamming = group_data.fraction_packing .- case_fit.fraction_packing_jamming
        points_kept = [index_point
                       for index_point in eachindex(distance_jamming)
                       if distance_jamming[index_point] > 0]
        for index_point in points_kept
            draw_error_bar_x!(
                plot_axis, distance_jamming[index_point], group_data.pressure[index_point],
                group_data.fraction_packing_deviation[index_point];
                color = choose_law_color(law_contact), width = 0.9,
                cap_half_width = group_data.pressure[index_point] * 0.04, is_log_x = true)
        end
        scatter!(plot_axis, distance_jamming[points_kept], group_data.pressure[points_kept];
                 color = choose_law_color(law_contact), size = 2.8)
        x_line = [0.002, 0.03]
        lines!(plot_axis, x_line,
               [case_fit.prefactor_pressure * x_value^case_fit.exponent_pressure
                for x_value in x_line];
               color = choose_law_color(law_contact), width = 1.8)
        x_middle = sqrt(0.002 * 0.03)
        y_middle = case_fit.prefactor_pressure * x_middle^case_fit.exponent_pressure
        exponent_published = OHERN_TABLE[(dimension, law_contact)].exponent_pressure
        lines!(plot_axis, x_line,
               [y_middle * (x_value / x_middle)^exponent_published for x_value in x_line];
               color = :black, width = 1.0, dash_pattern = [4.0, 3.0])
        for x_value in (0.002, 0.03)
            lines!(plot_axis, [x_value, x_value], [5e-6, 3e-2]; color = :gray, width = 0.7,
                   dash_pattern = [1.0, 3.0])
        end
        text!(plot_axis, 0.12, 1.4e-5,
              @sprintf("\$c\$ = %.2f \$\\pm\$ %.2f (paper %.2f)",
                       case_fit.exponent_pressure, case_fit.exponent_pressure_error,
                       exponent_published);
              size = 11.5, anchor = "end")
        text!(plot_axis, 0.12, 6.5e-6, "dotted: fit window"; size = 9.5, anchor = "end")
    end
    return plot_figure
end

"One figure: coordination against distance to jamming, 2 x 2, with the 1/2 guide."
function draw_figure_coordination(cases, fits)
    isempty(cases) && return nothing
    plot_figure = figure(width = 1050, height = 760)
    for (index_panel, (dimension, law_contact)) in enumerate(
        ((2, "Hookean"), (2, "Hertzian"), (3, "Hookean"), (3, "Hertzian")))
        haskey(cases, (dimension, law_contact)) || continue
        panel_row = index_panel <= 2 ? 1 : 2
        panel_column = isodd(index_panel) ? 1 : 2
        panel_left = panel_column == 1 ? 0.075 : 0.565
        panel_bottom = panel_row == 1 ? 0.56 : 0.09
        contacts_number_jamming = dimension == 2 ? 4.0 : 6.0
        plot_axis = axis!(
            plot_figure, panel_left, panel_bottom, 0.40, 0.37; x_limits = (3e-5, 0.15),
            y_limits = (5e-3, 5e0), x_scale = :log, y_scale = :log,
            x_label = "\$\\varphi - \\varphi_c\$", y_label = "\$z - z_c\$",
            title =
                @sprintf("%dD, %s, \$N = %d\$", dimension, law_contact,
                         cases[(dimension, law_contact)].particles_number),
            tick_label_size = 12.5, label_size = 14.5, title_size = 14.5)
        group_data = cases[(dimension, law_contact)].data
        case_fit = fits[(dimension, law_contact)]
        distance_jamming = group_data.fraction_packing .- case_fit.fraction_packing_jamming
        points_kept = [index_point
                       for index_point in eachindex(distance_jamming)
                       if distance_jamming[index_point] > 0 &&
                          group_data.contacts_number_per_particle[index_point] -
                          contacts_number_jamming > 0]
        for index_point in points_kept
            draw_error_bar_x!(plot_axis, distance_jamming[index_point],
                              group_data.contacts_number_per_particle[index_point] -
                              contacts_number_jamming,
                              group_data.fraction_packing_deviation[index_point];
                              color = choose_law_color(law_contact), width = 0.9,
                              cap_half_width =
                                  (group_data.contacts_number_per_particle[index_point] -
                                   contacts_number_jamming) * 0.04,
                              is_log_x = true)
            draw_error_bar_y!(
                plot_axis, distance_jamming[index_point],
                group_data.contacts_number_per_particle[index_point] -
                contacts_number_jamming,
                group_data.contacts_number_per_particle_deviation[index_point];
                color = choose_law_color(law_contact), width = 0.9,
                cap_half_width = distance_jamming[index_point] * 0.04, is_log_y = true)
        end
        scatter!(plot_axis, distance_jamming[points_kept],
                 [group_data.contacts_number_per_particle[index_point] -
                  contacts_number_jamming for index_point in points_kept];
                 color = choose_law_color(law_contact), size = 2.8)
        x_line = [0.002, 0.1]
        isfinite(case_fit.prefactor_coordination) || continue
        lines!(plot_axis, x_line,
               [case_fit.prefactor_coordination * x_value^case_fit.exponent_coordination
                for x_value in x_line];
               color = choose_law_color(law_contact), width = 1.8)
        x_middle = sqrt(0.002 * 0.1)
        y_middle = case_fit.prefactor_coordination * x_middle^case_fit.exponent_coordination
        lines!(plot_axis, x_line,
               [y_middle * (x_value / x_middle)^0.5 for x_value in x_line]; color = :black,
               width = 1.0, dash_pattern = [4.0, 3.0])
        for x_value in (0.002, 0.1)
            lines!(plot_axis, [x_value, x_value], [5e-3, 5e0]; color = :gray, width = 0.7,
                   dash_pattern = [1.0, 3.0])
        end
        text!(plot_axis, 0.12, 1.8e-2,
              @sprintf("\$\\zeta\$ = %.2f \$\\pm\$ %.2f (paper %.2f)",
                       case_fit.exponent_coordination, case_fit.exponent_coordination_error,
                       OHERN_TABLE[(dimension, law_contact)].exponent_coordination);
              size = 11.5, anchor = "end")
    end
    return plot_figure
end

"Draw an x at (x, y) from two segments: half widths in data units."
function draw_cross_mark!(plot_axis, x_value, y_value, half_width, half_height;
                          color = :gray, width = 1.4)
    lines!(plot_axis, [x_value - half_width, x_value + half_width],
           [y_value - half_height, y_value + half_height]; color = color, width = width)
    lines!(plot_axis, [x_value - half_width, x_value + half_width],
           [y_value + half_height, y_value - half_height]; color = color, width = width)
end

"One figure: friction sweep extrapolated to P = 0, compared with Silbert's table."
function draw_figure_friction(groups_friction, fits)
    isempty(groups_friction) && return nothing
    plot_figure = figure(width = 1050, height = 1150)
    panel_columns = ((3, "3D monodisperse"), (2, "2D bidisperse"))
    for (panel_column, (dimension, label)) in enumerate(panel_columns)
        coefficients_all = sort([group_key[2]
                                 for group_key in keys(groups_friction)
                                 if group_key[1] == dimension])
        isempty(coefficients_all) && continue
        # SoftPack points only where the P -> 0 slope resolves; the others are marked with x
        coefficients_resolved = [coefficient_friction
                                 for coefficient_friction in coefficients_all
                                 if fits[(dimension, coefficient_friction)].is_resolved]
        coefficients_unresolved = [coefficient_friction
                                   for coefficient_friction in coefficients_all
                                   if !fits[(dimension, coefficient_friction)].is_resolved]
        panel_left = panel_column == 1 ? 0.08 : 0.565
        fractions_packing =
            [fits[(dimension, coefficient_friction)].fraction_packing_jamming
             for coefficient_friction in coefficients_resolved]
        fractions_packing_error =
            [fits[(dimension, coefficient_friction)].fraction_packing_jamming_error
             for coefficient_friction in coefficients_resolved]
        contacts_numbers = [fits[(dimension, coefficient_friction)].contacts_number_jamming
                            for coefficient_friction in coefficients_resolved]
        contacts_numbers_error =
            [fits[(dimension, coefficient_friction)].contacts_number_jamming_error
             for coefficient_friction in coefficients_resolved]
        # Silbert's full table up to mu = 1, so the published curve is shown in full
        silbert_case = SILBERT_TABLE[dimension]
        points_kept = [index_point
                       for index_point in eachindex(silbert_case.coefficient_friction)
                       if silbert_case.coefficient_friction[index_point] <= 1.0]
        coefficients_silbert = silbert_case.coefficient_friction[points_kept]
        fractions_packing_silbert = silbert_case.fraction_packing[points_kept]
        contacts_numbers_silbert = silbert_case.contacts_number_per_particle[points_kept]
        fractions_packing_silbert_error =
            [estimate_error_silbert(coefficient_friction) * value
             for (coefficient_friction, value) in zip(coefficients_silbert,
                                                      fractions_packing_silbert)]
        contacts_numbers_silbert_error =
            [estimate_error_silbert(coefficient_friction) * value
             for (coefficient_friction, value) in zip(coefficients_silbert,
                                                      contacts_numbers_silbert)]
        fractions_packing_unresolved = [silbert_case.fraction_packing[
            findfirst(==(coefficient_friction), silbert_case.coefficient_friction)]
                                        for coefficient_friction in coefficients_unresolved]
        contacts_numbers_unresolved = [silbert_case.contacts_number_per_particle[
            findfirst(==(coefficient_friction), silbert_case.coefficient_friction)]
                                       for coefficient_friction in coefficients_unresolved]

        # packing fraction
        plot_axis = axis!(plot_figure, panel_left, 0.78, 0.36, 0.18; x_limits = (0.0, 1.05),
                          y_limits = dimension == 3 ? (0.53, 0.65) : (0.75, 0.855),
                          x_label = "", y_label = "\$\\varphi_c\$", title = label,
                          x_ticks = [0.0, 0.2, 0.5, 1.0], tick_label_size = 12.5,
                          label_size = 14.5, title_size = 14.5)
        for (coefficient_friction, value, error_value) in zip(
            coefficients_resolved, fractions_packing, fractions_packing_error)
            draw_error_bar_y!(plot_axis, coefficient_friction, value, error_value;
                              color = :blue, width = 1.1, cap_half_width = 0.012)
        end
        lines!(plot_axis, coefficients_resolved, fractions_packing; color = :blue,
               width = 1.3, has_markers = true, marker_size = 3.0,
               label = "SoftPack, \$P \\to 0\$")
        for (coefficient_friction, value, error_value) in zip(
            coefficients_silbert, fractions_packing_silbert,
            fractions_packing_silbert_error)
            draw_error_bar_y!(plot_axis, coefficient_friction, value, error_value;
                              color = :gray, width = 1.0, cap_half_width = 0.012)
        end
        lines!(plot_axis, coefficients_silbert, fractions_packing_silbert; color = :gray,
               width = 1.0, has_markers = true, marker_size = 2.6, label = "Silbert 2010")
        fraction_span = dimension == 3 ? 0.12 : 0.105
        for (coefficient_friction, value) in zip(coefficients_unresolved,
                                                 fractions_packing_unresolved)
            draw_cross_mark!(plot_axis, coefficient_friction, value, 0.018,
                             0.035 * fraction_span)
        end
        panel_column == 1 && legend!(plot_axis; size = 9.0, anchor = "south west")
        panel_column == 1 &&
            text!(plot_axis, 0.55, 0.585, "x: unresolved, not reported"; size = 9.0,
                  color = :gray)

        # coordination
        plot_axis = axis!(plot_figure, panel_left, 0.54, 0.36, 0.16; x_limits = (0.0, 1.05),
                          y_limits = dimension == 3 ? (3.7, 6.15) : (2.8, 4.15),
                          x_label = "", y_label = "\$z_c\$", x_ticks = [0.0, 0.2, 0.5, 1.0],
                          tick_label_size = 12.5, label_size = 14.5, title_size = 14.5)
        for (coefficient_friction, value, error_value) in zip(
            coefficients_resolved, contacts_numbers, contacts_numbers_error)
            draw_error_bar_y!(plot_axis, coefficient_friction, value, error_value;
                              color = :blue, width = 1.1, cap_half_width = 0.012)
        end
        lines!(plot_axis, coefficients_resolved, contacts_numbers; color = :blue,
               width = 1.3, has_markers = true, marker_size = 3.0)
        for (coefficient_friction, value, error_value) in zip(
            coefficients_silbert, contacts_numbers_silbert, contacts_numbers_silbert_error)
            draw_error_bar_y!(plot_axis, coefficient_friction, value, error_value;
                              color = :gray, width = 1.0, cap_half_width = 0.012)
        end
        lines!(plot_axis, coefficients_silbert, contacts_numbers_silbert; color = :gray,
               width = 1.0, has_markers = true, marker_size = 2.6)
        contacts_number_span = dimension == 3 ? 2.45 : 1.35
        for (coefficient_friction, value) in zip(coefficients_unresolved,
                                                 contacts_numbers_unresolved)
            draw_cross_mark!(plot_axis, coefficient_friction, value, 0.018,
                             0.035 * contacts_number_span)
        end
        if dimension == 2
            threshold!(plot_axis, 4.0; color = :gray, width = 0.8,
                       dash_pattern = [2.0, 2.0], note = "isostatic 4 / 3", note_size = 8.0,
                       note_side = :below, note_position = 0.20)
            threshold!(plot_axis, 3.0; color = :gray, width = 0.8,
                       dash_pattern = [2.0, 2.0])
        end

        # residual in phi (resolved mu only)
        plot_axis = axis!(plot_figure, panel_left, 0.30, 0.36, 0.18; x_limits = (0.0, 1.05),
                          y_limits = dimension == 3 ? (-0.015, 0.015) : (-0.05, 0.05),
                          x_label = "", y_label = "\$\\Delta\\varphi\$",
                          x_ticks = [0.0, 0.2, 0.5, 1.0], tick_label_size = 12.5,
                          label_size = 14.5, title_size = 14.5)
        threshold!(plot_axis, 0.0; color = :black, width = 0.8, dash_pattern = [4.0, 3.0])
        fractions_packing_matched = [fractions_packing_silbert[
            findfirst(==(coefficient_friction), coefficients_silbert)]
                                     for coefficient_friction in coefficients_resolved]
        fractions_packing_matched_error =
            [fractions_packing_silbert_error[findfirst(==(coefficient_friction),
                                                       coefficients_silbert)]
             for coefficient_friction in coefficients_resolved]
        fractions_packing_difference = fractions_packing .- fractions_packing_matched
        fractions_packing_difference_error =
            sqrt.(fractions_packing_error .^ 2 .+ fractions_packing_matched_error .^ 2)
        for (coefficient_friction, value, error_value) in zip(
            coefficients_resolved, fractions_packing_difference,
            fractions_packing_difference_error)
            draw_error_bar_y!(plot_axis, coefficient_friction, value, error_value;
                              color = :blue, width = 1.0, cap_half_width = 0.012)
        end
        lines!(plot_axis, coefficients_resolved, fractions_packing_difference;
               color = :blue, width = 1.2, has_markers = true, marker_size = 2.8)

        # residual in z (resolved mu only)
        plot_axis = axis!(plot_figure, panel_left, 0.06, 0.36, 0.18; x_limits = (0.0, 1.05),
                          y_limits = dimension == 3 ? (-0.10, 0.35) : (-0.15, 0.25),
                          x_label = "\$\\mu\$", y_label = "\$\\Delta z\$",
                          x_ticks = [0.0, 0.2, 0.5, 1.0], tick_label_size = 12.5,
                          label_size = 14.5, title_size = 14.5)
        threshold!(plot_axis, 0.0; color = :black, width = 0.8, dash_pattern = [4.0, 3.0])
        contacts_numbers_matched = [contacts_numbers_silbert[
            findfirst(==(coefficient_friction), coefficients_silbert)]
                                    for coefficient_friction in coefficients_resolved]
        contacts_numbers_matched_error = [contacts_numbers_silbert_error[
            findfirst(==(coefficient_friction), coefficients_silbert)]
                                          for coefficient_friction in coefficients_resolved]
        contacts_numbers_difference = contacts_numbers .- contacts_numbers_matched
        contacts_numbers_difference_error =
            sqrt.(contacts_numbers_error .^ 2 .+ contacts_numbers_matched_error .^ 2)
        for (coefficient_friction, value, error_value) in zip(
            coefficients_resolved, contacts_numbers_difference,
            contacts_numbers_difference_error)
            draw_error_bar_y!(plot_axis, coefficient_friction, value, error_value;
                              color = :blue, width = 1.0, cap_half_width = 0.012)
        end
        lines!(plot_axis, coefficients_resolved, contacts_numbers_difference; color = :blue,
               width = 1.2, has_markers = true, marker_size = 2.8)
    end
    return plot_figure
end

"Write the fit table, the finite-size table, the Silbert table and the scorecard."
function write_tables(cases, fits, bootstraps, groups_finite_size, groups_friction,
                      fits_friction)
    lines = ["# SoftPack paper-benchmark fits", "",
             "`phi_c` is the zero-pressure intercept with the published exponent held fixed, fitted on",
             "P <= 1e-3. `c` is fitted on 0.002 <= dphi <= 0.03 with P >= 1e-4; if fewer than two points",
             "lie there, the window is widened to any dphi >= 0.002 with P >= 1e-4. `zeta` (the z",
             "exponent, z_c = 2D) is fitted on 0.002 <= dphi <= 0.10 with P >= 1e-4 and z - z_c > 0.01.",
             "The free-z_c fit uses P >= 1e-4 and dphi > 0. The +/- values and the brackets are seed",
             "bootstrap spreads (2000 resamples of the seeds, fixed RNG). The least-squares errors of the",
             "first version had one degree of freedom and were about five times too small.", "",
             "| D | contact | N | seeds | phi_c | phi* | c | c (paper) | zeta | zeta (paper) | z_c (free) | p0 |",
             "|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for group_key in sort(collect(keys(cases)),
                          by = group_key -> (group_key[1], group_key[2]))
        (dimension, law_contact) = group_key
        case_fit = fits[group_key]
        bootstrap = bootstraps[group_key]
        ohern_case = OHERN_TABLE[group_key]
        push!(lines,
              @sprintf("| %d | %s | %d | %d | %.4f ± %.4f | %.3f |", dimension, law_contact,
                       cases[group_key].particles_number, bootstrap.seeds_number,
                       case_fit.fraction_packing_jamming,
                       bootstrap.fraction_packing_jamming_deviation,
                       OHERN_FRACTION_PACKING_JAMMING[group_key]) *
              @sprintf(" %.2f ± %.2f [%.2f, %.2f] | %.2f |", case_fit.exponent_pressure,
                       bootstrap.exponent_pressure_deviation,
                       bootstrap.exponent_pressure_interval[1],
                       bootstrap.exponent_pressure_interval[2],
                       ohern_case.exponent_pressure) *
              @sprintf(" %.2f ± %.2f | %.2f |", case_fit.exponent_coordination,
                       bootstrap.exponent_coordination_deviation,
                       ohern_case.exponent_coordination) *
              @sprintf(" %.2f ± %.2f | %.3f |", case_fit.contacts_number_jamming_free,
                       bootstrap.contacts_number_jamming_deviation,
                       case_fit.prefactor_pressure))
    end
    write(joinpath(OUTPUT_DIRECTORY, "fit_table.md"), join(lines, "\n") * "\n")
    println(join(lines, "\n"))

    lines = ["# SoftPack finite-size table", "",
             "Hookean bidisperse at P = 1e-4; mean and sample standard deviation over seeds.", "",
             "| D | N | seeds | phi | phi sd | z | z sd |", "|---|---|---|---|---|---|---|"]
    for group_key in sort(collect(keys(groups_finite_size)),
                          by = group_key -> (group_key[1], group_key[2]))
        (dimension, particles_number) = group_key
        group_data = groups_finite_size[group_key]
        push!(lines,
              @sprintf("| %d | %d | %d | %.4f | %.4f | %.3f | %.3f |", dimension,
                       particles_number, group_data.seeds_number,
                       group_data.fraction_packing, group_data.fraction_packing_deviation,
                       group_data.contacts_number_per_particle,
                       group_data.contacts_number_per_particle_deviation))
    end
    write(joinpath(OUTPUT_DIRECTORY, "finiteness_table.md"), join(lines, "\n") * "\n")

    lines = ["# Silbert 2010 comparison", "",
             "SoftPack values extrapolate `phi(P)` linearly and `z(sqrt(P))` to P = 0, with the",
             "stiffness ratio k_t/k_n = 1 that Silbert uses (arXiv v1, p. 2: 'lambda = 1, for this",
             "study'), five seeds per mu. The published values are his Table I. The +/- on the Silbert values is",
             "assumed (1, 2 or 4 percent by mu), not his: his caption gives only 'less than 1% to 4%'.", "",
             "| D | mu | phi SoftPack | phi Silbert | delta phi | z SoftPack | z Silbert | delta z |",
             "|---|---|---|---|---|---|---|---|"]
    for group_key in sort(collect(keys(groups_friction)),
                          by = group_key -> (group_key[1], group_key[2]))
        (dimension, coefficient_friction) = group_key
        case_fit = fits_friction[group_key]
        index_silbert = findfirst(==(coefficient_friction),
                                  SILBERT_TABLE[dimension].coefficient_friction)
        index_silbert === nothing && continue
        fraction_packing_silbert = SILBERT_TABLE[dimension].fraction_packing[index_silbert]
        contacts_number_silbert =
            SILBERT_TABLE[dimension].contacts_number_per_particle[index_silbert]
        error_silbert = estimate_error_silbert(coefficient_friction)
        if !case_fit.is_resolved
            push!(lines,
                  @sprintf("| %d | %g | unresolved | %.3f ± %.3f | - | - | - | - | - |",
                           dimension, coefficient_friction, fraction_packing_silbert,
                           error_silbert * fraction_packing_silbert))
            continue
        end
        push!(lines,
              @sprintf("| %d | %g | %.4f ± %.4f | %.3f ± %.3f | %+.4f |", dimension,
                       coefficient_friction, case_fit.fraction_packing_jamming,
                       case_fit.fraction_packing_jamming_error, fraction_packing_silbert,
                       error_silbert * fraction_packing_silbert,
                       case_fit.fraction_packing_jamming - fraction_packing_silbert) *
              @sprintf(" %.3f ± %.3f | %.2f ± %.2f | %+.3f |",
                       case_fit.contacts_number_jamming,
                       case_fit.contacts_number_jamming_error, contacts_number_silbert,
                       error_silbert * contacts_number_silbert,
                       case_fit.contacts_number_jamming - contacts_number_silbert))
    end
    for group_key in sort(collect(keys(groups_friction)),
                          by = group_key -> (group_key[1], group_key[2]))
        case_fit = fits_friction[group_key]
        case_fit.is_resolved && continue
        push!(lines,
              @sprintf("\nUnresolved: D = %d, mu = %g. The P -> 0 slope of phi is ",
                       group_key[1], group_key[2]) *
              @sprintf("%.2f +/- %.2f, not clearly positive, so this phi_c and z_c ",
                       case_fit.slope, case_fit.slope_error) *
              "are not reported as a result.")
    end
    write(joinpath(OUTPUT_DIRECTORY, "silbert_table.md"), join(lines, "\n") * "\n")
    println(join(lines, "\n"))

    write_scorecard(cases, fits, bootstraps, groups_finite_size, groups_friction,
                    fits_friction)
end

"Exponents c and zeta over a grid of fit windows (seed means, N = 1024, P >= 1e-4), the same
fit as analyze_case: how far the reported values move with the window choice."
function build_window_scan_table(groups_ohern)
    lines = ["# Fit-window scan", "",
             "The pressure exponent c and the coordination exponent zeta, refit over a grid of",
             "windows in phi - phi_c (seed means, N = 1024, P >= 1e-4). The reported values use",
             "one window (see the tables); this shows how far they move with that choice.", "",
             "| D | contact | exponent | window in phi - phi_c | points | value |",
             "|---|---|---|---|---|---|"]
    for dimension in (2, 3), law_contact in ("Hookean", "Hertzian")
        haskey(groups_ohern, (dimension, law_contact, 1024)) || continue
        group_data = groups_ohern[(dimension, law_contact, 1024)]
        exponent = law_contact == "Hookean" ? 1.0 : 1.5
        jamming_fit = fit_fraction_packing_jamming(group_data.pressure,
                                                   group_data.fraction_packing, exponent)
        distance_jamming =
            group_data.fraction_packing .- jamming_fit.fraction_packing_jamming
        contacts_number_jamming = dimension == 2 ? 4.0 : 6.0
        for window_lower in (0.001, 0.002, 0.005),
            window_upper in (0.01, 0.02, 0.03, 0.05, 0.10)
            points_pressure = [index_point
                               for index_point in eachindex(group_data.pressure)
                               if window_lower <= distance_jamming[index_point] <=
                                  window_upper &&
                                  group_data.pressure[index_point] >= 1e-4]
            if length(points_pressure) >= 3
                window_fit = fit_power_law(distance_jamming[points_pressure],
                                           group_data.pressure[points_pressure])
                push!(lines,
                      @sprintf("| %d | %s | c | [%g, %g] | %d | %.3f |", dimension,
                               law_contact, window_lower, window_upper,
                               length(points_pressure), window_fit.exponent))
            end
            points_coordination = [index_point
                                   for index_point in eachindex(group_data.pressure)
                                   if window_lower <= distance_jamming[index_point] <=
                                      window_upper &&
                                      group_data.pressure[index_point] >= 1e-4 &&
                                      group_data.contacts_number_per_particle[index_point] -
                                      contacts_number_jamming > 0.01]
            if length(points_coordination) >= 3
                window_fit = fit_power_law(
                    distance_jamming[points_coordination],
                    [group_data.contacts_number_per_particle[index_point] -
                     contacts_number_jamming for index_point in points_coordination])
                push!(lines,
                      @sprintf("| %d | %s | zeta | [%g, %g] | %d | %.3f |", dimension,
                               law_contact, window_lower, window_upper,
                               length(points_coordination), window_fit.exponent))
            end
        end
    end
    return join(lines, "\n") * "\n"
end

"2D friction phi_c with the matched stiffness ratio against the paper's lambda = 1."
function write_ratio_stiffness_sensitivity(fits_matched, fits)
    lines = ["# Tangential stiffness sensitivity (2D, N = 1024)", "",
             "The same friction sweep at the default matched stiffness ratio (k_t/k_n = 1/3 in 2D,",
             "two seeds) and at the paper's k_t/k_n = 1 (five seeds). Only 2D is compared, because",
             "the 3D matched runs were at N = 512 and the 3D paper runs at N = 1024.", "",
             "| mu | phi_c matched | phi_c lambda = 1 | difference | z_c matched | z_c lambda = 1 | difference |",
             "|---|---|---|---|---|---|---|"]
    for coefficient_friction in sort([group_key[2]
                                      for group_key in keys(fits) if group_key[1] == 2])
        haskey(fits_matched, (2, coefficient_friction)) || continue
        fit_matched = fits_matched[(2, coefficient_friction)]
        fit_equal = fits[(2, coefficient_friction)]
        push!(lines,
              @sprintf(
                  "| %g | %.4f | %.4f | %+.4f | %.3f | %.3f | %+.3f |",
                  coefficient_friction, fit_matched.fraction_packing_jamming,
                  fit_equal.fraction_packing_jamming,
                  fit_equal.fraction_packing_jamming - fit_matched.fraction_packing_jamming,
                  fit_matched.contacts_number_jamming, fit_equal.contacts_number_jamming,
                  fit_equal.contacts_number_jamming - fit_matched.contacts_number_jamming))
    end
    write(joinpath(OUTPUT_DIRECTORY, "silbert_lambda_sensitivity.md"),
          join(lines, "\n") * "\n")
end

"""
Scorecard: each check against its published value, with the z-score of the difference over the
combined standard error.
"""
function write_scorecard(cases, fits, bootstraps, groups_finite_size, groups_friction,
                         fits_friction)
    checks = Tuple{String,String,String,String,String}[]
    for group_key in sort(collect(keys(cases)),
                          by = group_key -> (group_key[1], group_key[2]))
        (dimension, law_contact) = group_key
        case_fit = fits[group_key]
        bootstrap = bootstraps[group_key]
        ohern_case = OHERN_TABLE[group_key]
        fraction_packing_ohern = OHERN_FRACTION_PACKING_JAMMING[group_key]
        difference = case_fit.fraction_packing_jamming - fraction_packing_ohern
        agreement = judge_agreement(difference,
                                    bootstrap.fraction_packing_jamming_deviation,
                                    LITERATURE_ERROR_FRACTION_PACKING)
        push!(checks,
              (@sprintf("%dD %s phi_c", dimension, law_contact),
               @sprintf("%.4f ± %.4f", case_fit.fraction_packing_jamming,
                        bootstrap.fraction_packing_jamming_deviation),
               @sprintf("%.4f ± 0.0005 (rounding)", fraction_packing_ohern),
               @sprintf("%+.4f", difference), agreement.text))
        difference = case_fit.exponent_pressure - ohern_case.exponent_pressure
        agreement = judge_agreement(difference, bootstrap.exponent_pressure_deviation,
                                    LITERATURE_ERROR_EXPONENT_PRESSURE)
        push!(checks,
              (@sprintf("%dD %s c", dimension, law_contact),
               @sprintf("%.2f ± %.2f", case_fit.exponent_pressure,
                        bootstrap.exponent_pressure_deviation),
               @sprintf("%.2f ± 0.03", ohern_case.exponent_pressure),
               @sprintf("%+.2f (%+.0f%%)", difference,
                        100 * difference / ohern_case.exponent_pressure),
               agreement.text))
        difference = case_fit.exponent_coordination - ohern_case.exponent_coordination
        agreement = judge_agreement(difference, bootstrap.exponent_coordination_deviation,
                                    LITERATURE_ERROR_EXPONENT_COORDINATION)
        push!(checks,
              (@sprintf("%dD %s coordination exponent", dimension, law_contact),
               @sprintf("%.2f ± %.2f", case_fit.exponent_coordination,
                        bootstrap.exponent_coordination_deviation),
               @sprintf("%.2f ± 0.04", ohern_case.exponent_coordination),
               @sprintf("%+.2f", difference), agreement.text))
        difference =
            case_fit.contacts_number_jamming_free - ohern_case.contacts_number_jamming
        agreement = judge_agreement(difference, bootstrap.contacts_number_jamming_deviation,
                                    LITERATURE_ERROR_CONTACTS_NUMBER_JAMMING)
        push!(checks,
              (@sprintf("%dD %s z_c (free fit)", dimension, law_contact),
               @sprintf("%.2f ± %.2f", case_fit.contacts_number_jamming_free,
                        bootstrap.contacts_number_jamming_deviation),
               @sprintf("%.2f ± 0.03", ohern_case.contacts_number_jamming),
               @sprintf("%+.2f", difference), agreement.text))
    end
    if !isempty(groups_finite_size)
        for dimension in (2, 3)
            particles_numbers = [group_key[2]
                                 for group_key in keys(groups_finite_size)
                                 if group_key[1] == dimension]
            isempty(particles_numbers) && continue
            group_key = (dimension, maximum(particles_numbers))
            group_data = groups_finite_size[group_key]
            fraction_packing_published = dimension == 2 ? 0.842 : 0.648
            difference = group_data.fraction_packing - fraction_packing_published
            error_mean =
                group_data.fraction_packing_deviation / sqrt(group_data.seeds_number)
            agreement = judge_agreement(difference, error_mean,
                                        LITERATURE_ERROR_FRACTION_PACKING)
            push!(checks,
                  (@sprintf("%dD phi at N = %d (%d seeds)", dimension, group_key[2],
                            group_data.seeds_number),
                   @sprintf("%.4f ± %.4f", group_data.fraction_packing, error_mean),
                   @sprintf("%.3f ± 0.0005 (rounding)", fraction_packing_published),
                   @sprintf("%+.4f", difference), agreement.text))
        end
    end
    # friction: one row per resolved mu, with Silbert's assumed errors
    # (estimate_error_silbert)
    for dimension in (2, 3)
        for coefficient_friction in SILBERT_TABLE[dimension].coefficient_friction
            group_key = (dimension, coefficient_friction)
            haskey(fits_friction, group_key) || continue
            case_fit = fits_friction[group_key]
            index_silbert = findfirst(==(coefficient_friction),
                                      SILBERT_TABLE[dimension].coefficient_friction)
            fraction_packing_silbert =
                SILBERT_TABLE[dimension].fraction_packing[index_silbert]
            contacts_number_silbert =
                SILBERT_TABLE[dimension].contacts_number_per_particle[index_silbert]
            error_silbert = estimate_error_silbert(coefficient_friction)
            if !case_fit.is_resolved
                push!(checks,
                      (@sprintf("%dD friction mu = %g", dimension, coefficient_friction),
                       "unresolved", @sprintf("%.3f", fraction_packing_silbert), "-",
                       "not tested: the P -> 0 slope of phi is not clearly positive"))
                continue
            end
            difference = case_fit.fraction_packing_jamming - fraction_packing_silbert
            agreement = judge_agreement(difference, case_fit.fraction_packing_jamming_error,
                                        error_silbert * fraction_packing_silbert)
            push!(checks,
                  (@sprintf("%dD friction phi_c, mu = %g", dimension, coefficient_friction),
                   @sprintf("%.4f ± %.4f", case_fit.fraction_packing_jamming,
                            case_fit.fraction_packing_jamming_error),
                   @sprintf("%.3f ± %.3f (assumed)", fraction_packing_silbert,
                            error_silbert * fraction_packing_silbert),
                   @sprintf("%+.4f", difference), agreement.text))
            difference = case_fit.contacts_number_jamming - contacts_number_silbert
            agreement = judge_agreement(difference, case_fit.contacts_number_jamming_error,
                                        error_silbert * contacts_number_silbert)
            push!(checks,
                  (@sprintf("%dD friction z_c, mu = %g", dimension, coefficient_friction),
                   @sprintf("%.3f ± %.3f", case_fit.contacts_number_jamming,
                            case_fit.contacts_number_jamming_error),
                   @sprintf("%.2f ± %.2f (assumed)", contacts_number_silbert,
                            error_silbert * contacts_number_silbert),
                   @sprintf("%+.3f", difference), agreement.text))
        end
    end
    lines = ["# SoftPack benchmark scorecard", "",
             "Each check: the SoftPack value with its own standard error, the published value with its",
             "published error (O'Hern 2003 Table I: c +/-0.03, z exponent +/-0.04, z_c +/-0.03; phi_J",
             "rounding +/-0.0005; Silbert 2010: the assumed 1, 2 or 4 percent by mu). z is the difference",
             "over the combined standard error. \"consistent\" means |z| <= 2; \"tension\" means the",
             "difference is too large for the stated errors, so agreement does not hold at those errors.",
             "Friction rows exist only where the P -> 0 slope resolves.", "",
             "| Check | SoftPack | Literature | Difference | Status |",
             "|---|---|---|---|---|"]
    for (name, value, literature, difference, status) in checks
        push!(lines, "| $name | $value | $literature | $difference | $status |")
    end
    text = join(lines, "\n") * "\n"
    write(joinpath(OUTPUT_DIRECTORY, "scorecard.md"), text)
    isdir(DOCS_DIRECTORY) && write(joinpath(DOCS_DIRECTORY, "scorecard.md"), text)
    println(text)
end

"""
Seed bootstrap of one O'Hern case: resample its seeds with replacement, refit each resample
with `analyze_case`, and return the spread of c, zeta, phi_c and the free z_c. The RNG is
fixed, so the tables are reproducible.
"""
function bootstrap_case(rows::Vector{BenchmarkRow}, dimension::Int, law_contact::String,
                        particles_number::Int; resamples_number::Int = 2000)
    case_rows = [row
                 for row in rows
                 if row.benchmark == "ohern" && row.converged &&
                    row.dimension == dimension && row.law_contact == law_contact &&
                    row.particles_number == particles_number &&
                    row.coefficient_friction === nothing]
    seeds = sort(unique([row.seed for row in case_rows]))
    random_number_generator = Xoshiro(20261205)
    exponents_pressure = Float64[]
    exponents_coordination = Float64[]
    fractions_packing_jamming = Float64[]
    contacts_numbers_jamming = Float64[]
    for _ in 1:resamples_number
        seeds_picked = rand(random_number_generator, seeds, length(seeds))
        rows_by_pressure = Dict{Float64,Vector{BenchmarkRow}}()
        for seed in seeds_picked, row in case_rows
            row.seed == seed &&
                push!(get!(rows_by_pressure, row.pressure, BenchmarkRow[]), row)
        end
        pressures = sort(collect(keys(rows_by_pressure)))
        group_data = (pressure = pressures,
                      fraction_packing =
     [compute_mean([row.fraction_packing
                    for row in rows_by_pressure[pressure]])
      for pressure in pressures],
                      contacts_number_per_particle =
                          [compute_mean([row.contacts_number_per_particle
                                         for row in rows_by_pressure[pressure]])
                           for pressure in pressures])
        case_fit = analyze_case(group_data; dimension = dimension,
                                law_contact = law_contact)
        isfinite(case_fit.exponent_pressure) &&
            push!(exponents_pressure, case_fit.exponent_pressure)
        isfinite(case_fit.exponent_coordination) &&
            push!(exponents_coordination, case_fit.exponent_coordination)
        isfinite(case_fit.fraction_packing_jamming) &&
            push!(fractions_packing_jamming, case_fit.fraction_packing_jamming)
        isfinite(case_fit.contacts_number_jamming_free) &&
            push!(contacts_numbers_jamming, case_fit.contacts_number_jamming_free)
    end
    return (seeds_number = length(seeds), resamples_number = length(exponents_pressure),
            exponent_pressure_deviation = compute_standard_deviation(exponents_pressure),
            exponent_pressure_interval = (quantile(exponents_pressure, 0.025),
                                          quantile(exponents_pressure, 0.975)),
            exponent_coordination_deviation =
                compute_standard_deviation(exponents_coordination),
            exponent_coordination_interval = (quantile(exponents_coordination, 0.025),
                                              quantile(exponents_coordination, 0.975)),
            fraction_packing_jamming_deviation =
                compute_standard_deviation(fractions_packing_jamming),
            contacts_number_jamming_deviation =
                compute_standard_deviation(contacts_numbers_jamming))
end

function main()
    rows = load_rows(CSV_PATH)
    path_ratio_stiffness_one = joinpath(SCRIPT_DIRECTORY, "paper_benchmarks_lambda1.csv")
    isfile(path_ratio_stiffness_one) && append!(rows, load_rows(path_ratio_stiffness_one))
    groups_ohern = group_rows_ohern(rows)
    groups_finite_size = group_rows_finite_size(rows)
    cases = choose_primary_cases(groups_ohern)
    fits = Dict(group_key => analyze_case(cases[group_key].data; dimension = group_key[1],
                                          law_contact = group_key[2])
                for group_key in keys(cases))
    bootstraps = Dict(group_key => bootstrap_case(rows, group_key[1], group_key[2],
                                                  cases[group_key].particles_number)
                      for group_key in keys(cases))
    # Friction: the paper's stiffness ratio (lambda = 1, five seeds) is the reported sweep.
    # The matched-ratio runs (two seeds, the default) are kept for the sensitivity table.
    groups_friction = group_rows_friction(rows, "silbert_l1", "anchor_l1")
    fits_friction =
        Dict(group_key => extrapolate_to_zero_pressure(groups_friction[group_key])
             for group_key in keys(groups_friction))
    groups_friction_resolved = Dict(group_key => groups_friction[group_key]
                                    for group_key in keys(groups_friction)
                                    if fits_friction[group_key].is_resolved)
    groups_friction_matched = group_rows_silbert(rows, groups_ohern)
    fits_friction_matched =
        Dict(group_key => extrapolate_to_zero_pressure(groups_friction_matched[group_key])
             for group_key in keys(groups_friction_matched))

    plot_figure = draw_figure_finite_size(groups_finite_size)
    plot_figure === nothing ||
        save_figure(plot_figure, "fig0_jamming_density_finite_size.svg")
    plot_figure = draw_figure_pressure(cases, fits)
    plot_figure === nothing || save_figure(plot_figure, "fig1_ohern_pressure_scaling.svg")
    plot_figure = draw_figure_coordination(cases, fits)
    plot_figure === nothing ||
        save_figure(plot_figure, "fig2_ohern_coordination_scaling.svg")
    plot_figure = draw_figure_friction(groups_friction, fits_friction)
    plot_figure === nothing || save_figure(plot_figure, "fig3_friction_silbert.svg")

    write_tables(cases, fits, bootstraps, groups_finite_size, groups_friction,
                 fits_friction)
    write_ratio_stiffness_sensitivity(fits_friction_matched, fits_friction)
    write(joinpath(OUTPUT_DIRECTORY, "window_scan.md"),
          build_window_scan_table(groups_ohern))
end

main()
