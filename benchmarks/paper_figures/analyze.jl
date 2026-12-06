# Analyze the SoftPack paper-benchmark CSV against O'Hern 2003 and Silbert 2010.
#
# Method
# ------
# phi_c is the zero-pressure intercept of phi(P) with the published exponent held fixed
# (c = 1 for Hookean, 3/2 for Hertzian), fitted on the low-pressure points P <= 1e-3.
# The exponent c is then fitted freely on the window 0.002 <= phi - phi_c <= 0.03 with P >= 1e-4
# (fallbacks in analyze_case; fit_table.md states them). zeta uses 0.002 <= phi - phi_c <= 0.10,
# P >= 1e-4 and z - z_c > 0.01. Every +/- is a seed-bootstrap standard deviation (bootstrap_case).
# The coordination exponent uses z_c = 2D fixed; a free-z_c fit is reported as the
# isostaticity check. The friction sweep is extrapolated to P = 0, as Silbert does, so the
# comparison is like for like: phi_c from a linear phi(P) fit and z_c from z against sqrt(P)
# (Delta phi proportional to P for Hookean contacts).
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

const HERE = @__DIR__
const CSV = length(ARGS) >= 1 ? ARGS[1] : joinpath(HERE, "paper_benchmarks.csv")
const OUTDIR = length(ARGS) >= 2 ? ARGS[2] : dirname(abspath(CSV))
const DOCS_DIR = get(ENV, "SOFTPACK_DOCS_DIR",
                     normpath(joinpath(HERE, "..", "..", "docs", "src", "benchmarks")))

"Write one figure next to the CSV and into the docs tree the site builds from."
function save_figure(fig, name)
    save(fig, joinpath(OUTDIR, name))
    isdir(DOCS_DIR) && save(fig, joinpath(DOCS_DIR, name))
    return println("wrote ", name)
end

# O'Hern 2003, Phys. Rev. E 68, 011306, Table I
const OHERN = Dict(
    (2, "Hookean") => (p0 = 0.34, c = 1.01, Z0 = 3.6, zexp = 0.49, Zc = 3.98),
    (2, "Hertzian") => (p0 = 0.27, c = 1.50, Z0 = 3.3, zexp = 0.48, Zc = 3.98),
    (3, "Hookean") => (p0 = 0.28, c = 1.03, Z0 = 8.4, zexp = 0.47, Zc = 5.98),
    (3, "Hertzian") => (p0 = 0.18, c = 1.51, Z0 = 7.4, zexp = 0.49, Zc = 5.98),
)
# The bidisperse values: O'Hern, Langer, Liu, Nagel, Phys. Rev. Lett. 88, 075507 (2002), p. 3,
# which prints f* ~ 0.842 (2D) and f* ~ 0.648 (3D) with no error. The 2003 paper's only error
# (+/-0.001) is for 3D monodisperse spheres, 0.639.
const OHERN_PHIC = Dict((2, "Hookean") => 0.842, (2, "Hertzian") => 0.842,
                        (3, "Hookean") => 0.648, (3, "Hertzian") => 0.648)

# Silbert 2010, Soft Matter 6, 2918, Table I
const SILBERT = Dict(
    2 => (mu = [0.0, 0.001, 0.01, 0.1, 0.2, 0.5, 1.0, 10.0],
          phi = [0.843, 0.843, 0.842, 0.836, 0.827, 0.801, 0.779, 0.767],
          z = [3.96, 3.86, 3.85, 3.73, 3.59, 3.15, 2.91, 2.97]),
    3 => (mu = [0.0, 0.001, 0.01, 0.1, 0.2, 0.5, 1.0, 10.0],
          phi = [0.639, 0.638, 0.634, 0.614, 0.595, 0.574, 0.556, 0.544],
          z = [5.96, 5.93, 5.76, 5.17, 4.60, 4.22, 3.98, 3.88]),
)

# Silbert's Table I caption gives one range for his errors: "less than 1% for small mu to 4%
# at larger values of mu". The split by mu below is ours, not his, so the tables label these
# as assumed errors.
silbert_error(mu) = mu < 0.05 ? 0.01 : mu < 0.5 ? 0.02 : 0.04

"One check: the difference over the combined standard error, and its verdict."
function verdict(diff::Float64, sigma_softpack::Float64, sigma_literature::Float64)
    z = diff / sqrt(sigma_softpack^2 + sigma_literature^2)
    word = abs(z) <= CONSISTENT_Z ? "consistent" : "tension"
    return (z = z, text = word * @sprintf(" (z = %+.1f)", z))
end

# Published uncertainties. O'Hern 2003 Table I prints +/-0.03 on c, +/-0.04 on the z exponent
# and +/-0.03 on z_c. The phi_J values (0.842 and 0.648) have no printed error, so the rounding
# of the printed value (+/-0.0005) stands in for one. A check is "consistent" when its difference
# from the published value is within CONSISTENT_Z combined standard errors: SoftPack's own
# (bootstrap or fit) and the published one. These constants were chosen in December 2026, after
# the first look at these results; the fixed tolerances of the first version are retired
# (DECISIONS, section 16).
const LIT_C = 0.03
const LIT_ZETA = 0.04
const LIT_ZC = 0.03
const LIT_PHIC = 0.0005
const CONSISTENT_Z = 2.0

"One benchmark row with the fields this analysis uses, parsed."
struct Row
    benchmark::String
    dimension::Int
    contact::String
    mu::Union{Nothing,Float64}
    N::Int
    seed::Int
    pressure::Float64
    phi::Float64
    z::Float64
    converged::Bool
end

"Read the benchmark CSV, skipping any row without a pressure (an unfinished run)."
function load_rows(path::AbstractString)
    rows = Row[]
    lines = readlines(path)
    isempty(lines) && return rows
    header = split(lines[1], ',')
    index = Dict(String(name) => k for (k, name) in enumerate(header))
    for line in lines[2:end]
        isempty(strip(line)) && continue
        fields = split(line, ',')
        length(fields) >= length(header) || continue
        get(fields, index["P"], "") == "" && continue
        try
            push!(rows, Row(fields[index["benchmark"]], parse(Int, fields[index["dimension"]]),
                            fields[index["contact"]],
                            fields[index["mu"]] == "none" ? nothing :
                            parse(Float64, fields[index["mu"]]),
                            parse(Int, fields[index["N"]]), parse(Int, fields[index["seed"]]),
                            parse(Float64, fields[index["P"]]),
                            parse(Float64, fields[index["phi"]]),
                            parse(Float64, fields[index["z"]]),
                            lowercase(fields[index["converged"]]) == "true"))
        catch
            # a line being appended by a concurrent run; the next pass will read it whole
            continue
        end
    end
    return rows
end

mean(xs) = sum(xs) / length(xs)
std(xs) = length(xs) < 2 ? 0.0 : sqrt(sum((x - mean(xs))^2 for x in xs) / (length(xs) - 1))

"Least-squares slope, intercept and their standard errors."
function line_fit(x::Vector{Float64}, y::Vector{Float64})
    n = length(x)
    n >= 2 || return (slope = NaN, intercept = NaN, se_slope = NaN,
                      se_intercept = NaN, n = n)
    xbar = sum(x) / n
    ybar = sum(y) / n
    sxx = sum((xi - xbar)^2 for xi in x)
    sxy = sum((x[i] - xbar) * (y[i] - ybar) for i in 1:n)
    slope = sxy / sxx
    intercept = ybar - slope * xbar
    yhat = [intercept + slope * x[i] for i in 1:n]
    rss = sum((y[i] - yhat[i])^2 for i in 1:n)
    dof = n - 2
    s2 = dof > 0 ? rss / dof : NaN
    se_slope = dof > 0 ? sqrt(s2 / sxx) : NaN
    se_intercept = dof > 0 ? sqrt(s2 * (1 / n + xbar^2 / sxx)) : NaN
    return (slope = slope, intercept = intercept, se_slope = se_slope,
            se_intercept = se_intercept, n = n)
end

"Slope, prefactor and slope error of a power law through points on log-log axes."
function loglog_fit(x, y)
    f = line_fit(log.(x), log.(y))
    return (exponent = f.slope, prefactor = exp(f.intercept), se = f.se_slope, n = f.n)
end

"Zero-pressure intercept with the published exponent; fitted on P <= 1e-3."
function phic_fit(P, phi, exponent)
    mask = [p <= 1e-3 for p in P]
    f = line_fit([p^(1 / exponent) for (p, m) in zip(P, mask) if m],
                 [ph for (ph, m) in zip(phi, mask) if m])
    return (phic = f.intercept, se = f.se_intercept, n = f.n)
end

"Group O'Hern rows by (dimension, contact, N) and by pressure."
function group_ohern(rows::Vector{Row})
    groups = Dict{Tuple{Int,String,Int},Dict{Float64,Vector{Row}}}()
    for r in rows
        r.benchmark == "ohern" && r.converged || continue
        byP = get!(groups, (r.dimension, r.contact, r.N), Dict{Float64,Vector{Row}}())
        push!(get!(byP, r.pressure, Row[]), r)
    end
    out = Dict{Tuple{Int,String,Int},NamedTuple}()
    for (key, byP) in groups
        pressures = sort(collect(keys(byP)))
        out[key] = (P = pressures,
                    phi = [mean([r.phi for r in byP[p]]) for p in pressures],
                    phi_sd = [std([r.phi for r in byP[p]]) for p in pressures],
                    z = [mean([r.z for r in byP[p]]) for p in pressures],
                    z_sd = [std([r.z for r in byP[p]]) for p in pressures],
                    n = [length(byP[p]) for p in pressures], N = key[3])
    end
    return out
end

"Group finite-size rows by (dimension, N)."
function group_finiteness(rows::Vector{Row})
    groups = Dict{Tuple{Int,Int},Vector{Row}}()
    for r in rows
        r.benchmark == "finiteness" && r.converged || continue
        push!(get!(groups, (r.dimension, r.N), Row[]), r)
    end
    out = Dict{Tuple{Int,Int},NamedTuple}()
    for (key, rs) in groups
        out[key] = (phi = mean([r.phi for r in rs]), phi_sd = std([r.phi for r in rs]),
                    z = mean([r.z for r in rs]), z_sd = std([r.z for r in rs]),
                    n = length(rs))
    end
    return out
end

"Group friction rows by (dimension, mu) and by pressure."
function group_silbert(rows::Vector{Row}, ohern)
    groups = Dict{Tuple{Int,Float64},Dict{Float64,Vector{Row}}}()
    for r in rows
        r.benchmark == "silbert" && r.converged || continue
        mu = r.mu === nothing ? 0.0 : r.mu
        byP = get!(groups, (r.dimension, mu), Dict{Float64,Vector{Row}}())
        push!(get!(byP, r.pressure, Row[]), r)
    end
    # 2D frictionless anchors are the N = 1024 O'Hern points (the same bidisperse system),
    # taken only at the pressures the friction sweep uses.
    for r in rows
        r.benchmark == "ohern" && r.converged && r.dimension == 2 &&
            r.contact == "Hookean" && r.N == 1024 || continue
        r.pressure in (1e-4, 3e-4, 1e-3, 3e-3) || continue
        byP = get!(groups, (2, 0.0), Dict{Float64,Vector{Row}}())
        haskey(byP, r.pressure) && continue
        byP[r.pressure] = [r]
    end
    out = Dict{Tuple{Int,Float64},NamedTuple}()
    for (key, byP) in groups
        pressures = sort(collect(keys(byP)))
        out[key] = (P = pressures,
                    phi = [mean([r.phi for r in byP[p]]) for p in pressures],
                    phi_sd = [std([r.phi for r in byP[p]]) for p in pressures],
                    z = [mean([r.z for r in byP[p]]) for p in pressures],
                    z_sd = [std([r.z for r in byP[p]]) for p in pressures],
                    n = [length(byP[p]) for p in pressures])
    end
    return out
end

"Friction rows of one stiffness setting: the sweep from `bench` and the no-friction anchor from
`anchor` (mu = 0), grouped by (dimension, mu) and by pressure."
function group_friction(rows::Vector{Row}, bench::String, anchor::String)
    groups = Dict{Tuple{Int,Float64},Dict{Float64,Vector{Row}}}()
    for r in rows
        r.converged || continue
        if r.benchmark == bench
            mu = r.mu
        elseif r.benchmark == anchor
            mu = 0.0
        else
            continue
        end
        byP = get!(groups, (r.dimension, mu), Dict{Float64,Vector{Row}}())
        push!(get!(byP, r.pressure, Row[]), r)
    end
    out = Dict{Tuple{Int,Float64},NamedTuple}()
    for (key, byP) in groups
        pressures = sort(collect(keys(byP)))
        out[key] = (P = pressures,
                    phi = [mean([r.phi for r in byP[p]]) for p in pressures],
                    phi_sd = [std([r.phi for r in byP[p]]) for p in pressures],
                    z = [mean([r.z for r in byP[p]]) for p in pressures],
                    z_sd = [std([r.z for r in byP[p]]) for p in pressures],
                    n = [length(byP[p]) for p in pressures])
    end
    return out
end

"One O'Hern case analyzed: phi_c, c, z exponent and the free-z_c isostaticity fit."
function analyze_case(d; dimension::Int, contact::String)
    exponent = contact == "Hookean" ? 1.0 : 1.5
    pf = phic_fit(d.P, d.phi, exponent)
    delta = d.phi .- pf.phic
    win = [i for i in eachindex(d.P) if delta[i] >= 0.002 && delta[i] <= 0.03 &&
                                         d.P[i] >= 1e-4]
    if length(win) < 2
        win = [i for i in eachindex(d.P) if delta[i] >= 0.002 && d.P[i] >= 1e-4]
    end
    cf = length(win) >= 2 ? loglog_fit(delta[win], d.P[win]) :
         (exponent = NaN, prefactor = NaN, se = NaN, n = 0)
    zc = dimension == 2 ? 4.0 : 6.0
    # The windows were chosen in December 2026 for their point counts: a window ending at 0.03
    # keeps three pressures per case, and zeta uses 0.10 for more points. Neither was read off
    # O'Hern's Fig. 9, whose range is not printed; window_scan.md shows how far c and zeta move.
    zw = [i for i in eachindex(d.P) if delta[i] >= 0.002 && delta[i] <= 0.10 &&
                                      d.P[i] >= 1e-4 && d.z[i] - zc > 0.01]
    zf = length(zw) >= 2 ? loglog_fit(delta[zw], [d.z[i] - zc for i in zw]) :
         (exponent = NaN, prefactor = NaN, se = NaN, n = 0)
    kk = [i for i in eachindex(d.P) if delta[i] > 0 && d.P[i] >= 1e-4]
    zfree = length(kk) >= 3 ? line_fit([sqrt(delta[i]) for i in kk], d.z[kk]) :
            (slope = NaN, intercept = NaN, se_slope = NaN, se_intercept = NaN, n = 0)
    return (phic = pf.phic, phic_se = pf.se, c = cf.exponent, c_se = cf.se,
            p0 = cf.prefactor, zexp = zf.exponent, zexp_se = zf.se, Z0 = zf.prefactor,
            Zc_free = zfree.intercept, Zc_free_se = zfree.se_intercept,
            n_pressure = length(win), n_z = length(zw))
end

"Pick the largest N that has at least four pressures for each (dimension, contact)."
function primary_cases(ohern)
    out = Dict{Tuple{Int,String},NamedTuple}()
    for D in (2, 3), contact in ("Hookean", "Hertzian")
        candidates = [k for k in keys(ohern) if k[1] == D && k[2] == contact &&
                                                  length(ohern[k].P) >= 4]
        isempty(candidates) && continue
        N = maximum(k[3] for k in candidates)
        out[(D, contact)] = (N = N, data = ohern[(D, contact, N)])
    end
    return out
end

"Extrapolate one friction case to P = 0: phi_c linear in P, z_c linear in sqrt(P)."
function silbert_extrapolate(d)
    fphi = line_fit(d.P, d.phi)
    fz = line_fit(sqrt.(d.P), d.z)
    # A P -> 0 intercept is only meaningful when phi(P) rises with P, as a Hookean packing does
    # (phi - phi_c = P / p0). Otherwise the intercept is reported as unresolved.
    resolved = fphi.slope > 0 && fphi.slope >= 3 * fphi.se_slope
    return (phic = fphi.intercept, phic_se = fphi.se_intercept,
            zc = fz.intercept, zc_se = fz.se_intercept, n = length(d.P),
            slope = fphi.slope, slope_se = fphi.se_slope, resolved = resolved)
end

# --- drawing helpers --------------------------------------------------------
const HOOK_COLOR = :blue
const HERTZ_COLOR = :red
law_color(contact) = contact == "Hookean" ? HOOK_COLOR : HERTZ_COLOR

"A vertical error bar with caps; `cap` is the half-width in x data units."
function errbar_y!(ax, x, y, e; color = :blue, width = 1.0, cap = 0.0, logy = false)
    (isfinite(y) && isfinite(e) && e > 0) || return ax
    lo, hi = y - e, y + e
    if logy && lo <= 0
        lines!(ax, [x, x], [y, hi]; color = color, width = width)
        cap > 0 && lines!(ax, [x - cap, x + cap], [hi, hi]; color = color, width = width)
        return ax
    end
    lines!(ax, [x, x], [lo, hi]; color = color, width = width)
    cap > 0 || return ax
    lines!(ax, [x - cap, x + cap], [lo, lo]; color = color, width = width)
    lines!(ax, [x - cap, x + cap], [hi, hi]; color = color, width = width)
    return ax
end

"A horizontal error bar with caps; `cap` is the half-height in y data units."
function errbar_x!(ax, x, y, e; color = :blue, width = 1.0, cap = 0.0, logx = false)
    (isfinite(x) && isfinite(e) && e > 0) || return ax
    lo, hi = x - e, x + e
    if logx && lo <= 0
        lines!(ax, [x, hi], [y, y]; color = color, width = width)
        cap > 0 && lines!(ax, [hi, hi], [y - cap, y + cap]; color = color, width = width)
        return ax
    end
    lines!(ax, [lo, hi], [y, y]; color = color, width = width)
    cap > 0 || return ax
    lines!(ax, [lo, lo], [y - cap, y + cap]; color = color, width = width)
    lines!(ax, [hi, hi], [y - cap, y + cap]; color = color, width = width)
    return ax
end

"One figure: the jamming packing fraction against N, with the published value as a line."
function figure_finiteness(finite)
    isempty(finite) && return nothing
    fig = figure(width = 1000, height = 430)
    for (k, D) in enumerate((2, 3))
        Ns = sort([key[2] for key in keys(finite) if key[1] == D])
        isempty(Ns) && continue
        phistar = D == 2 ? 0.842 : 0.648
        left = k == 1 ? 0.075 : 0.565
        ax = axis!(fig, left, 0.18, 0.40, 0.70;
                   xlim = (50.0, 5000.0),
                   ylim = D == 2 ? (0.824, 0.847) : (0.624, 0.652),
                   xscale = :log, xlabel = "\$N\$", ylabel = "\$\\varphi\$",
                   title = D == 2 ? "2D bidisperse, Hookean" : "3D bidisperse, Hookean",
                   ticklabel_size = 12.5, label_size = 14.5, title_size = 14.5)
        threshold!(ax, phistar; color = :gray, width = 1.0, dash = [5.0, 3.0])
        text!(ax, 70.0, phistar, @sprintf("published %.3f", phistar); size = 9.5,
              anchor = "start", dy = 9)
        phi = [finite[(D, N)].phi for N in Ns]
        sd = [finite[(D, N)].phi_sd for N in Ns]
        for (N, p, s) in zip(Ns, phi, sd)
            errbar_y!(ax, float(N), p, s; color = :blue, width = 1.0, cap = N * 0.035)
        end
        scatter!(ax, float.(Ns), phi; color = :blue, size = 3.2)
        text!(ax, last(Ns), phi[end], @sprintf("%.4f", phi[end]); size = 10.5,
              anchor = "end", dx = -8, dy = -13)
        text!(ax, 70.0, D == 2 ? 0.8255 : 0.6255, "\$P = 10^{-4}\$"; size = 9.5)
    end
    return fig
end

"One figure: pressure against distance to jamming, 2 x 2, with the published slope."
function figure_pressure(cases, fits)
    isempty(cases) && return nothing
    fig = figure(width = 1050, height = 760)
    for (k, (D, contact)) in enumerate(((2, "Hookean"), (2, "Hertzian"),
                                        (3, "Hookean"), (3, "Hertzian")))
        haskey(cases, (D, contact)) || continue
        row = k <= 2 ? 1 : 2
        col = isodd(k) ? 1 : 2
        left = col == 1 ? 0.075 : 0.565
        bottom = row == 1 ? 0.56 : 0.09
        ax = axis!(fig, left, bottom, 0.40, 0.37;
                   xlim = (3e-5, 0.15), ylim = (5e-6, 3e-2), xscale = :log, yscale = :log,
                   xlabel = "\$\\varphi - \\varphi_c\$",
                   ylabel = contact == "Hookean" ? "\$P\\,d^{2-D}/k\$" :
                            "\$P\\,d^{5/2-D}/k\$",
                   title = @sprintf("%dD, %s, \$N = %d\$", D, contact, cases[(D, contact)].N),
                   ticklabel_size = 12.5, label_size = 14.5, title_size = 14.5)
        d = cases[(D, contact)].data
        f = fits[(D, contact)]
        delta = d.phi .- f.phic
        keep = [i for i in eachindex(delta) if delta[i] > 0]
        for i in keep
            errbar_x!(ax, delta[i], d.P[i], d.phi_sd[i]; color = law_color(contact),
                      width = 0.9, cap = d.P[i] * 0.04, logx = true)
        end
        scatter!(ax, delta[keep], d.P[keep]; color = law_color(contact), size = 2.8)
        xs = [0.002, 0.03]
        lines!(ax, xs, [f.p0 * x^f.c for x in xs]; color = law_color(contact), width = 1.8)
        x0 = sqrt(0.002 * 0.03)
        y0 = f.p0 * x0^f.c
        cpaper = OHERN[(D, contact)].c
        lines!(ax, xs, [y0 * (x / x0)^cpaper for x in xs]; color = :black, width = 1.0,
               dash = [4.0, 3.0])
        for x in (0.002, 0.03)
            lines!(ax, [x, x], [5e-6, 3e-2]; color = :gray, width = 0.7,
                   dash = [1.0, 3.0])
        end
        text!(ax, 0.12, 1.4e-5,
              @sprintf("\$c\$ = %.2f \$\\pm\$ %.2f (paper %.2f)", f.c, f.c_se, cpaper);
              size = 11.5, anchor = "end")
        text!(ax, 0.12, 6.5e-6, "dotted: fit window"; size = 9.5, anchor = "end")
    end
    return fig
end

"One figure: coordination against distance to jamming, 2 x 2, with the 1/2 guide."
function figure_coordination(cases, fits)
    isempty(cases) && return nothing
    fig = figure(width = 1050, height = 760)
    for (k, (D, contact)) in enumerate(((2, "Hookean"), (2, "Hertzian"),
                                        (3, "Hookean"), (3, "Hertzian")))
        haskey(cases, (D, contact)) || continue
        row = k <= 2 ? 1 : 2
        col = isodd(k) ? 1 : 2
        left = col == 1 ? 0.075 : 0.565
        bottom = row == 1 ? 0.56 : 0.09
        zc = D == 2 ? 4.0 : 6.0
        ax = axis!(fig, left, bottom, 0.40, 0.37;
                   xlim = (3e-5, 0.15), ylim = (5e-3, 5e0), xscale = :log, yscale = :log,
                   xlabel = "\$\\varphi - \\varphi_c\$", ylabel = "\$z - z_c\$",
                   title = @sprintf("%dD, %s, \$N = %d\$", D, contact, cases[(D, contact)].N),
                   ticklabel_size = 12.5, label_size = 14.5, title_size = 14.5)
        d = cases[(D, contact)].data
        f = fits[(D, contact)]
        delta = d.phi .- f.phic
        keep = [i for i in eachindex(delta) if delta[i] > 0 && d.z[i] - zc > 0]
        for i in keep
            errbar_x!(ax, delta[i], d.z[i] - zc, d.phi_sd[i]; color = law_color(contact),
                      width = 0.9, cap = (d.z[i] - zc) * 0.04, logx = true)
            errbar_y!(ax, delta[i], d.z[i] - zc, d.z_sd[i]; color = law_color(contact),
                      width = 0.9, cap = delta[i] * 0.04, logy = true)
        end
        scatter!(ax, delta[keep], [d.z[i] - zc for i in keep]; color = law_color(contact),
                 size = 2.8)
        xs = [0.002, 0.1]
        isfinite(f.Z0) || continue
        lines!(ax, xs, [f.Z0 * x^f.zexp for x in xs]; color = law_color(contact), width = 1.8)
        x0 = sqrt(0.002 * 0.1)
        y0 = f.Z0 * x0^f.zexp
        lines!(ax, xs, [y0 * (x / x0)^0.5 for x in xs]; color = :black, width = 1.0,
               dash = [4.0, 3.0])
        for x in (0.002, 0.1)
            lines!(ax, [x, x], [5e-3, 5e0]; color = :gray, width = 0.7,
                   dash = [1.0, 3.0])
        end
        text!(ax, 0.12, 1.8e-2,
              @sprintf("\$\\zeta\$ = %.2f \$\\pm\$ %.2f (paper %.2f)", f.zexp, f.zexp_se,
                       OHERN[(D, contact)].zexp); size = 11.5, anchor = "end")
    end
    return fig
end

"Draw an x at (x, y) from two segments: half widths in data units."
function cross_mark!(ax, x, y, half_x, half_y; color = :gray, width = 1.4)
    lines!(ax, [x - half_x, x + half_x], [y - half_y, y + half_y]; color = color, width = width)
    lines!(ax, [x - half_x, x + half_x], [y + half_y, y - half_y]; color = color, width = width)
end

"One figure: friction sweep extrapolated to P = 0, compared with Silbert's table."
function figure_friction(sil, fits)
    isempty(sil) && return nothing
    fig = figure(width = 1050, height = 1150)
    columns = ((3, "3D monodisperse"), (2, "2D bidisperse"))
    for (col, (D, label)) in enumerate(columns)
        all_mus = sort([key[2] for key in keys(sil) if key[1] == D])
        isempty(all_mus) && continue
        # SoftPack points only where the P -> 0 slope resolves; the others are marked with x
        mus = [mu for mu in all_mus if fits[(D, mu)].resolved]
        open_mus = [mu for mu in all_mus if !fits[(D, mu)].resolved]
        left = col == 1 ? 0.08 : 0.565
        phi = [fits[(D, mu)].phic for mu in mus]
        phi_se = [fits[(D, mu)].phic_se for mu in mus]
        z = [fits[(D, mu)].zc for mu in mus]
        z_se = [fits[(D, mu)].zc_se for mu in mus]
        # Silbert's full table up to mu = 1, so the published curve is shown in full
        ref = SILBERT[D]
        keep = [i for i in eachindex(ref.mu) if ref.mu[i] <= 1.0]
        ref_mus = ref.mu[keep]
        ref_phi = ref.phi[keep]
        ref_z = ref.z[keep]
        ref_phi_err = [silbert_error(mu) * v for (mu, v) in zip(ref_mus, ref_phi)]
        ref_z_err = [silbert_error(mu) * v for (mu, v) in zip(ref_mus, ref_z)]
        open_phi = [ref.phi[findfirst(==(mu), ref.mu)] for mu in open_mus]
        open_z = [ref.z[findfirst(==(mu), ref.mu)] for mu in open_mus]

        # packing fraction
        ax = axis!(fig, left, 0.78, 0.36, 0.18;
                   xlim = (0.0, 1.05), ylim = D == 3 ? (0.53, 0.65) : (0.75, 0.855),
                   xlabel = "", ylabel = "\$\\varphi_c\$", title = label,
                   xticks = [0.0, 0.2, 0.5, 1.0], ticklabel_size = 12.5,
                   label_size = 14.5, title_size = 14.5)
        for (mu, p, e) in zip(mus, phi, phi_se)
            errbar_y!(ax, mu, p, e; color = :blue, width = 1.1, cap = 0.012)
        end
        lines!(ax, mus, phi; color = :blue, width = 1.3, marker = true, markersize = 3.0,
               label = "SoftPack, \$P \\to 0\$")
        for (mu, p, e) in zip(ref_mus, ref_phi, ref_phi_err)
            errbar_y!(ax, mu, p, e; color = :gray, width = 1.0, cap = 0.012)
        end
        lines!(ax, ref_mus, ref_phi; color = :gray, width = 1.0, marker = true, markersize = 2.6,
               label = "Silbert 2010")
        span_phi = D == 3 ? 0.12 : 0.105
        for (mu, v) in zip(open_mus, open_phi)
            cross_mark!(ax, mu, v, 0.018, 0.035 * span_phi)
        end
        col == 1 && legend!(ax; size = 9.0, anchor = "south west")
        col == 1 && text!(ax, 0.55, 0.585, "x: unresolved, not reported"; size = 9.0, color = :gray)

        # coordination
        ax = axis!(fig, left, 0.54, 0.36, 0.16;
                   xlim = (0.0, 1.05), ylim = D == 3 ? (3.7, 6.15) : (2.8, 4.15),
                   xlabel = "", ylabel = "\$z_c\$", xticks = [0.0, 0.2, 0.5, 1.0],
                   ticklabel_size = 12.5, label_size = 14.5, title_size = 14.5)
        for (mu, p, e) in zip(mus, z, z_se)
            errbar_y!(ax, mu, p, e; color = :blue, width = 1.1, cap = 0.012)
        end
        lines!(ax, mus, z; color = :blue, width = 1.3, marker = true, markersize = 3.0)
        for (mu, p, e) in zip(ref_mus, ref_z, ref_z_err)
            errbar_y!(ax, mu, p, e; color = :gray, width = 1.0, cap = 0.012)
        end
        lines!(ax, ref_mus, ref_z; color = :gray, width = 1.0, marker = true, markersize = 2.6)
        span_z = D == 3 ? 2.45 : 1.35
        for (mu, v) in zip(open_mus, open_z)
            cross_mark!(ax, mu, v, 0.018, 0.035 * span_z)
        end
        if D == 2
            threshold!(ax, 4.0; color = :gray, width = 0.8, dash = [2.0, 2.0],
                       note = "isostatic 4 / 3", note_size = 8.0,
                       note_beside = :below, note_at = 0.20)
            threshold!(ax, 3.0; color = :gray, width = 0.8, dash = [2.0, 2.0])
        end

        # residual in phi (resolved mu only)
        ax = axis!(fig, left, 0.30, 0.36, 0.18;
                   xlim = (0.0, 1.05), ylim = D == 3 ? (-0.015, 0.015) : (-0.05, 0.05),
                   xlabel = "", ylabel = "\$\\Delta\\varphi\$", xticks = [0.0, 0.2, 0.5, 1.0],
                   ticklabel_size = 12.5, label_size = 14.5, title_size = 14.5)
        threshold!(ax, 0.0; color = :black, width = 0.8, dash = [4.0, 3.0])
        ref_at = [ref_phi[findfirst(==(mu), ref_mus)] for mu in mus]
        ref_at_err = [ref_phi_err[findfirst(==(mu), ref_mus)] for mu in mus]
        dphi = phi .- ref_at
        dphi_err = sqrt.(phi_se .^ 2 .+ ref_at_err .^ 2)
        for (mu, p, e) in zip(mus, dphi, dphi_err)
            errbar_y!(ax, mu, p, e; color = :blue, width = 1.0, cap = 0.012)
        end
        lines!(ax, mus, dphi; color = :blue, width = 1.2, marker = true, markersize = 2.8)

        # residual in z (resolved mu only)
        ax = axis!(fig, left, 0.06, 0.36, 0.18;
                   xlim = (0.0, 1.05), ylim = D == 3 ? (-0.10, 0.35) : (-0.15, 0.25),
                   xlabel = "\$\\mu\$", ylabel = "\$\\Delta z\$", xticks = [0.0, 0.2, 0.5, 1.0],
                   ticklabel_size = 12.5, label_size = 14.5, title_size = 14.5)
        threshold!(ax, 0.0; color = :black, width = 0.8, dash = [4.0, 3.0])
        ref_z_at = [ref_z[findfirst(==(mu), ref_mus)] for mu in mus]
        ref_z_at_err = [ref_z_err[findfirst(==(mu), ref_mus)] for mu in mus]
        dz = z .- ref_z_at
        dz_err = sqrt.(z_se .^ 2 .+ ref_z_at_err .^ 2)
        for (mu, p, e) in zip(mus, dz, dz_err)
            errbar_y!(ax, mu, p, e; color = :blue, width = 1.0, cap = 0.012)
        end
        lines!(ax, mus, dz; color = :blue, width = 1.2, marker = true, markersize = 2.8)
    end
    return fig
end

"Write the fit table, the finite-size table, the Silbert table and the scorecard."
function write_tables(cases, fits, boots, finite, sil, sil_fits)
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
    for key in sort(collect(keys(cases)), by = k -> (k[1], k[2]))
        (D, contact) = key
        f = fits[key]
        b = boots[key]
        ref = OHERN[key]
        push!(lines, @sprintf("| %d | %s | %d | %d | %.4f ± %.4f | %.3f | %.2f ± %.2f [%.2f, %.2f] | %.2f | %.2f ± %.2f | %.2f | %.2f ± %.2f | %.3f |",
                              D, contact, cases[key].N, b.seeds, f.phic, b.phic_sd, OHERN_PHIC[key],
                              f.c, b.c_sd, b.c_ci[1], b.c_ci[2], ref.c,
                              f.zexp, b.zexp_sd, ref.zexp, f.Zc_free, b.Zc_sd, f.p0))
    end
    write(joinpath(OUTDIR, "fit_table.md"), join(lines, "\n") * "\n")
    println(join(lines, "\n"))

    lines = ["# SoftPack finite-size table", "",
             "Hookean bidisperse at P = 1e-4; mean and sample standard deviation over seeds.", "",
             "| D | N | seeds | phi | phi sd | z | z sd |", "|---|---|---|---|---|---|---|"]
    for key in sort(collect(keys(finite)), by = k -> (k[1], k[2]))
        (D, N) = key
        d = finite[key]
        push!(lines, @sprintf("| %d | %d | %d | %.4f | %.4f | %.3f | %.3f |",
                              D, N, d.n, d.phi, d.phi_sd, d.z, d.z_sd))
    end
    write(joinpath(OUTDIR, "finiteness_table.md"), join(lines, "\n") * "\n")

    lines = ["# Silbert 2010 comparison", "",
             "SoftPack values extrapolate `phi(P)` linearly and `z(sqrt(P))` to P = 0, with the",
             "stiffness ratio k_t/k_n = 1 that Silbert uses (arXiv v1, p. 2: 'lambda = 1, for this",
             "study'), five seeds per mu. The published values are his Table I. The +/- on the Silbert values is",
             "assumed (1, 2 or 4 percent by mu), not his: his caption gives only 'less than 1% to 4%'.", "",
             "| D | mu | phi SoftPack | phi Silbert | delta phi | z SoftPack | z Silbert | delta z |",
             "|---|---|---|---|---|---|---|---|"]
    for key in sort(collect(keys(sil)), by = k -> (k[1], k[2]))
        (D, mu) = key
        f = sil_fits[key]
        j = findfirst(==(mu), SILBERT[D].mu)
        j === nothing && continue
        if !f.resolved
            push!(lines, @sprintf("| %d | %g | unresolved | %.3f ± %.3f | - | - | - | - | - |",
                                  D, mu, SILBERT[D].phi[j], silbert_error(mu) * SILBERT[D].phi[j]))
            continue
        end
        push!(lines, @sprintf("| %d | %g | %.4f ± %.4f | %.3f ± %.3f | %+.4f | %.3f ± %.3f | %.2f ± %.2f | %+.3f |",
                              D, mu, f.phic, f.phic_se, SILBERT[D].phi[j],
                              silbert_error(mu) * SILBERT[D].phi[j], f.phic - SILBERT[D].phi[j],
                              f.zc, f.zc_se, SILBERT[D].z[j],
                              silbert_error(mu) * SILBERT[D].z[j], f.zc - SILBERT[D].z[j]))
    end
    for key in sort(collect(keys(sil)), by = k -> (k[1], k[2]))
        f = sil_fits[key]
        f.resolved || push!(lines, @sprintf("\nUnresolved: D = %d, mu = %g. The P -> 0 slope of phi is %.2f +/- %.2f, not clearly positive, so this phi_c and z_c are not reported as a result.", key[1], key[2], f.slope, f.slope_se))
    end
    write(joinpath(OUTDIR, "silbert_table.md"), join(lines, "\n") * "\n")
    println(join(lines, "\n"))

    write_scorecard(cases, fits, boots, finite, sil, sil_fits)
end

"Exponents c and zeta over a grid of fit windows (seed means, N = 1024, P >= 1e-4), the same
fit as analyze_case: how far the reported values move with the window choice."
function window_scan_table(ohern)
    lines = ["# Fit-window scan", "",
             "The pressure exponent c and the coordination exponent zeta, refit over a grid of",
             "windows in phi - phi_c (seed means, N = 1024, P >= 1e-4). The reported values use",
             "one window (see the tables); this shows how far they move with that choice.", "",
             "| D | contact | exponent | window in phi - phi_c | points | value |",
             "|---|---|---|---|---|---|"]
    for D in (2, 3), contact in ("Hookean", "Hertzian")
        haskey(ohern, (D, contact, 1024)) || continue
        d = ohern[(D, contact, 1024)]
        exponent = contact == "Hookean" ? 1.0 : 1.5
        pf = phic_fit(d.P, d.phi, exponent)
        delta = d.phi .- pf.phic
        zc = D == 2 ? 4.0 : 6.0
        for lo in (0.001, 0.002, 0.005), hi in (0.01, 0.02, 0.03, 0.05, 0.10)
            win = [i for i in eachindex(d.P) if lo <= delta[i] <= hi && d.P[i] >= 1e-4]
            if length(win) >= 3
                f = loglog_fit(delta[win], d.P[win])
                push!(lines, @sprintf("| %d | %s | c | [%g, %g] | %d | %.3f |",
                                      D, contact, lo, hi, length(win), f.exponent))
            end
            zwin = [i for i in eachindex(d.P) if lo <= delta[i] <= hi && d.P[i] >= 1e-4 &&
                                                 d.z[i] - zc > 0.01]
            if length(zwin) >= 3
                f = loglog_fit(delta[zwin], [d.z[i] - zc for i in zwin])
                push!(lines, @sprintf("| %d | %s | zeta | [%g, %g] | %d | %.3f |",
                                      D, contact, lo, hi, length(zwin), f.exponent))
            end
        end
    end
    return join(lines, "\n") * "\n"
end

"2D friction phi_c with the matched stiffness ratio against the paper's lambda = 1."
function write_lambda_sensitivity(matched_fits, fits)
    lines = ["# Tangential stiffness sensitivity (2D, N = 1024)", "",
             "The same friction sweep at the default matched stiffness ratio (k_t/k_n = 1/3 in 2D,",
             "two seeds) and at the paper's k_t/k_n = 1 (five seeds). Only 2D is compared, because",
             "the 3D matched runs were at N = 512 and the 3D paper runs at N = 1024.", "",
             "| mu | phi_c matched | phi_c lambda = 1 | difference | z_c matched | z_c lambda = 1 | difference |",
             "|---|---|---|---|---|---|---|"]
    for mu in sort([k[2] for k in keys(fits) if k[1] == 2])
        haskey(matched_fits, (2, mu)) || continue
        a = matched_fits[(2, mu)]
        b = fits[(2, mu)]
        push!(lines, @sprintf("| %g | %.4f | %.4f | %+.4f | %.3f | %.3f | %+.3f |",
                              mu, a.phic, b.phic, b.phic - a.phic, a.zc, b.zc, b.zc - a.zc))
    end
    write(joinpath(OUTDIR, "silbert_lambda_sensitivity.md"), join(lines, "\n") * "\n")
end

"Scorecard: each check against its published value, with the z-score of the difference over the combined standard error."
function write_scorecard(cases, fits, boots, finite, sil, sil_fits)
    checks = Tuple{String,String,String,String,String}[]
    for key in sort(collect(keys(cases)), by = k -> (k[1], k[2]))
        (D, contact) = key
        f = fits[key]
        b = boots[key]
        ref = OHERN[key]
        v = verdict(f.phic - OHERN_PHIC[key], b.phic_sd, LIT_PHIC)
        push!(checks, (@sprintf("%dD %s phi_c", D, contact), @sprintf("%.4f ± %.4f", f.phic, b.phic_sd),
                       @sprintf("%.4f ± 0.0005 (rounding)", OHERN_PHIC[key]),
                       @sprintf("%+.4f", f.phic - OHERN_PHIC[key]), v.text))
        v = verdict(f.c - ref.c, b.c_sd, LIT_C)
        push!(checks, (@sprintf("%dD %s c", D, contact), @sprintf("%.2f ± %.2f", f.c, b.c_sd),
                       @sprintf("%.2f ± 0.03", ref.c),
                       @sprintf("%+.2f (%+.0f%%)", f.c - ref.c, 100 * (f.c - ref.c) / ref.c), v.text))
        v = verdict(f.zexp - ref.zexp, b.zexp_sd, LIT_ZETA)
        push!(checks, (@sprintf("%dD %s coordination exponent", D, contact), @sprintf("%.2f ± %.2f", f.zexp, b.zexp_sd),
                       @sprintf("%.2f ± 0.04", ref.zexp), @sprintf("%+.2f", f.zexp - ref.zexp), v.text))
        v = verdict(f.Zc_free - ref.Zc, b.Zc_sd, LIT_ZC)
        push!(checks, (@sprintf("%dD %s z_c (free fit)", D, contact), @sprintf("%.2f ± %.2f", f.Zc_free, b.Zc_sd),
                       @sprintf("%.2f ± 0.03", ref.Zc), @sprintf("%+.2f", f.Zc_free - ref.Zc), v.text))
    end
    if !isempty(finite)
        for D in (2, 3)
            Ns = [k[2] for k in keys(finite) if k[1] == D]
            isempty(Ns) && continue
            key = (D, maximum(Ns))
            d = finite[key]
            phistar = D == 2 ? 0.842 : 0.648
            v = verdict(d.phi - phistar, d.phi_sd / sqrt(d.n), LIT_PHIC)
            push!(checks, (@sprintf("%dD phi at N = %d (%d seeds)", D, key[2], d.n), @sprintf("%.4f ± %.4f", d.phi, d.phi_sd / sqrt(d.n)),
                           @sprintf("%.3f ± 0.0005 (rounding)", phistar), @sprintf("%+.4f", d.phi - phistar), v.text))
        end
    end
    # friction: one row per resolved mu, with Silbert's assumed errors (silbert_error)
    for D in (2, 3)
        for mu in SILBERT[D].mu
            key = (D, mu)
            haskey(sil_fits, key) || continue
            f = sil_fits[key]
            j = findfirst(==(mu), SILBERT[D].mu)
            if !f.resolved
                push!(checks, (@sprintf("%dD friction mu = %g", D, mu), "unresolved", @sprintf("%.3f", SILBERT[D].phi[j]),
                               "-", "not tested: the P -> 0 slope of phi is not clearly positive"))
                continue
            end
            v = verdict(f.phic - SILBERT[D].phi[j], f.phic_se, silbert_error(mu) * SILBERT[D].phi[j])
            push!(checks, (@sprintf("%dD friction phi_c, mu = %g", D, mu), @sprintf("%.4f ± %.4f", f.phic, f.phic_se),
                           @sprintf("%.3f ± %.3f (assumed)", SILBERT[D].phi[j], silbert_error(mu) * SILBERT[D].phi[j]),
                           @sprintf("%+.4f", f.phic - SILBERT[D].phi[j]), v.text))
            v = verdict(f.zc - SILBERT[D].z[j], f.zc_se, silbert_error(mu) * SILBERT[D].z[j])
            push!(checks, (@sprintf("%dD friction z_c, mu = %g", D, mu), @sprintf("%.3f ± %.3f", f.zc, f.zc_se),
                           @sprintf("%.2f ± %.2f (assumed)", SILBERT[D].z[j], silbert_error(mu) * SILBERT[D].z[j]),
                           @sprintf("%+.3f", f.zc - SILBERT[D].z[j]), v.text))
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
    for (name, value, lit, diff, status) in checks
        push!(lines, "| $name | $value | $lit | $diff | $status |")
    end
    text = join(lines, "\n") * "\n"
    write(joinpath(OUTDIR, "scorecard.md"), text)
    isdir(DOCS_DIR) && write(joinpath(DOCS_DIR, "scorecard.md"), text)
    println(text)
end

"""
Seed bootstrap of one O'Hern case: resample its seeds with replacement, refit each resample with
`analyze_case`, and return the spread of c, zeta, phi_c and the free z_c. The RNG is fixed, so the
tables are reproducible.
"""
function bootstrap_case(rows::Vector{Row}, dimension::Int, contact::String, N::Int; B::Int = 2000)
    case = [r for r in rows if r.benchmark == "ohern" && r.converged && r.dimension == dimension &&
                               r.contact == contact && r.N == N && r.mu === nothing]
    seeds = sort(unique([r.seed for r in case]))
    rng = Xoshiro(20261205)
    cs = Float64[]; zs = Float64[]; pcs = Float64[]; zcs = Float64[]
    for _ in 1:B
        picked = rand(rng, seeds, length(seeds))
        byP = Dict{Float64,Vector{Row}}()
        for s in picked, r in case
            r.seed == s && push!(get!(byP, r.pressure, Row[]), r)
        end
        Ps = sort(collect(keys(byP)))
        d = (P = Ps, phi = [mean([r.phi for r in byP[p]]) for p in Ps],
             z = [mean([r.z for r in byP[p]]) for p in Ps])
        f = analyze_case(d; dimension = dimension, contact = contact)
        isfinite(f.c) && push!(cs, f.c)
        isfinite(f.zexp) && push!(zs, f.zexp)
        isfinite(f.phic) && push!(pcs, f.phic)
        isfinite(f.Zc_free) && push!(zcs, f.Zc_free)
    end
    return (seeds = length(seeds), resamples = length(cs),
            c_sd = std(cs), c_ci = (quantile(cs, 0.025), quantile(cs, 0.975)),
            zexp_sd = std(zs), zexp_ci = (quantile(zs, 0.025), quantile(zs, 0.975)),
            phic_sd = std(pcs), Zc_sd = std(zcs))
end

function main()
    rows = load_rows(CSV)
    lambda1 = joinpath(HERE, "paper_benchmarks_lambda1.csv")
    isfile(lambda1) && append!(rows, load_rows(lambda1))
    ohern = group_ohern(rows)
    finite = group_finiteness(rows)
    cases = primary_cases(ohern)
    fits = Dict(key => analyze_case(cases[key].data; dimension = key[1], contact = key[2])
                for key in keys(cases))
    boots = Dict(key => bootstrap_case(rows, key[1], key[2], cases[key].N) for key in keys(cases))
    # Friction: the paper's stiffness ratio (lambda = 1, five seeds) is the reported sweep. The
    # matched-ratio runs (two seeds, the default) are kept for the sensitivity table.
    sil = group_friction(rows, "silbert_l1", "anchor_l1")
    sil_fits = Dict(key => silbert_extrapolate(sil[key]) for key in keys(sil))
    sil_plot = Dict(key => sil[key] for key in keys(sil) if sil_fits[key].resolved)
    sil_matched = group_silbert(rows, ohern)
    matched_fits = Dict(key => silbert_extrapolate(sil_matched[key]) for key in keys(sil_matched))

    fig = figure_finiteness(finite)
    fig === nothing || save_figure(fig, "fig0_jamming_density_finite_size.svg")
    fig = figure_pressure(cases, fits)
    fig === nothing || save_figure(fig, "fig1_ohern_pressure_scaling.svg")
    fig = figure_coordination(cases, fits)
    fig === nothing || save_figure(fig, "fig2_ohern_coordination_scaling.svg")
    fig = figure_friction(sil, sil_fits)
    fig === nothing || save_figure(fig, "fig3_friction_silbert.svg")

    write_tables(cases, fits, boots, finite, sil, sil_fits)
    write_lambda_sensitivity(matched_fits, sil_fits)
    write(joinpath(OUTDIR, "window_scan.md"), window_scan_table(ohern))
end

main()
