# Analyze the SoftPack paper-benchmark CSV against O'Hern 2003 and Silbert 2010.
#
# Method (unchanged from the Python script this replaces)
# ------------------------------------------------------
# phi_c is the zero-pressure intercept of phi(P) with the published exponent held fixed
# (c = 1 for Hookean, 3/2 for Hertzian), fitted on the low-pressure points P <= 1e-3.
# The exponent c is then fitted freely on the asymptotic window 0.002 <= phi - phi_c <= 0.03,
# where the overlaps are small and the seed scatter is negligible.  The z exponent is
# fitted on the same window with z_c = 2D (frictionless).
#
# Run:
#     julia --project=. benchmarks/paper_figures/analyze.jl [csv] [outdir]
#
# Writes the three figures (SVG, drawn by the package's own writer), fit_table.md and
# silbert_table.md next to the CSV.

using SoftPack
using Printf: @sprintf

const HERE = @__DIR__
const CSV = length(ARGS) >= 1 ? ARGS[1] : joinpath(HERE, "paper_benchmarks.csv")
const OUTDIR = length(ARGS) >= 2 ? ARGS[2] : dirname(abspath(CSV))
# The site shows the same three SVGs from docs/src/benchmarks; the README has always said this
# script writes both copies, so it now does, and they cannot drift apart by hand again.
const DOCS_DIR = normpath(joinpath(HERE, "..", "..", "docs", "src", "benchmarks"))

"""Write one figure next to the CSV and into the docs tree the site builds from."""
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

"""One benchmark row with the fields this analysis uses, parsed."""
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
end

"""Read the benchmark CSV, skipping any row without a pressure (an unfinished run)."""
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
        push!(rows, Row(fields[index["benchmark"]], parse(Int, fields[index["dimension"]]),
                        fields[index["contact"]],
                        fields[index["mu"]] == "none" ? nothing :
                        parse(Float64, fields[index["mu"]]),
                        parse(Int, fields[index["N"]]), parse(Int, fields[index["seed"]]),
                        parse(Float64, fields[index["P"]]),
                        parse(Float64, fields[index["phi"]]),
                        parse(Float64, fields[index["z"]])))
    end
    return rows
end

"""Group the O'Hern rows by (dimension, contact) and by pressure, taking means and sds."""
function group_ohern(rows::Vector{Row})
    groups = Dict{Tuple{Int,String},Dict{Float64,Vector{Row}}}()
    for r in rows
        r.benchmark == "ohern" || continue
        byP = get!(groups, (r.dimension, r.contact), Dict{Float64,Vector{Row}}())
        push!(get!(byP, r.pressure, Row[]), r)
    end
    out = Dict{Tuple{Int,String},NamedTuple}()
    for (key, byP) in groups
        pressures = sort(collect(keys(byP)))
        out[key] = (P = pressures,
                    phi = [mean(r.phi for r in byP[p]) for p in pressures],
                    phi_sd = [std(r.phi for r in byP[p]) for p in pressures],
                    z = [mean(r.z for r in byP[p]) for p in pressures],
                    z_sd = [std(r.z for r in byP[p]) for p in pressures],
                    n = [length(byP[p]) for p in pressures],
                    N = byP[pressures[1]][1].N)
    end
    return out
end

mean(xs) = sum(xs) / length(xs)
std(xs) = length(xs) < 2 ? 0.0 : sqrt(sum((x - mean(xs))^2 for x in xs) / length(xs))

"""Least-squares slope and intercept of `y` on `x`, the same fit `numpy.linalg.lstsq` gives."""
function line_fit(x::Vector{Float64}, y::Vector{Float64})
    n = length(x)
    xbar = sum(x) / n
    ybar = sum(y) / n
    sxx = sum((xi - xbar)^2 for xi in x)
    sxy = sum((x[i] - xbar) * (y[i] - ybar) for i in 1:n)
    slope = sxy / sxx
    return slope, ybar - slope * xbar
end

"""Zero-pressure intercept with the published exponent; fitted on P <= 1e-3."""
function phic_from_low_pressure(P, phi, exponent)
    mask = [p <= 1e-3 for p in P]
    x = [P[i]^(1 / exponent) for i in eachindex(P) if mask[i]]
    y = [phi[i] for i in eachindex(P) if mask[i]]
    slope, intercept = line_fit(x, y)
    return intercept
end

"""Slope and prefactor of a power law through points on log-log axes."""
function loglog_fit(x, y)
    lx = log.(x)
    ly = log.(y)
    slope, intercept = line_fit(lx, ly)
    return slope, exp(intercept)
end

function analyze_ohern(data)
    fits = Dict{Tuple{Int,String},NamedTuple}()
    for (key, d) in data
        (D, contact) = key
        exponent = contact == "Hookean" ? 1.0 : 1.5
        phic = phic_from_low_pressure(d.P, d.phi, exponent)
        delta = d.phi .- phic
        zc = D == 2 ? 4.0 : 6.0
        win = [delta[i] >= 0.002 && delta[i] <= 0.03 && d.P[i] >= 1e-4 for i in eachindex(delta)]
        if count(win) < 2
            win = [delta[i] >= 0.002 && d.P[i] >= 1e-4 for i in eachindex(delta)]
        end
        c, p0 = loglog_fit(delta[win], d.P[win])
        zw = [win[i] && d.z[i] - zc > 0.01 for i in eachindex(win)]
        if count(zw) >= 2
            zexp, Z0 = loglog_fit(delta[zw], [d.z[i] - zc for i in eachindex(d.z) if zw[i]])
        else
            zexp, Z0 = NaN, NaN
        end
        fits[key] = (phic = phic, c = c, p0 = p0, zexp = zexp, Z0 = Z0,
                     n_pressure = count(win), n_z = count(zw))
    end
    return fits
end

const HOOK_COLOR = :blue
const HERTZ_COLOR = :red
law_color(contact) = contact == "Hookean" ? HOOK_COLOR : HERTZ_COLOR

function main()
    rows = load_rows(CSV)
    data = group_ohern(rows)
    fits = analyze_ohern(data)

    # --- fig1: pressure scaling -------------------------------------------
    fig = figure(width = 900, height = 470)
    for (k, D) in enumerate((2, 3))
        left = k == 1 ? 0.075 : 0.555
        ax = axis!(fig, left, 0.26, 0.40, 0.64;
                   xlim = (1e-4, 0.12), ylim = (1e-6, 1e-1), xscale = :log, yscale = :log,
                   xlabel = raw"$\varphi-\varphi_c$", ylabel = raw"$P\,d^{2-D}/k$",
                   title = string(D, "D bidisperse, \$N = ", data[(D, "Hookean")].N, "\$"))
        for contact in ("Hookean", "Hertzian")
            key = (D, contact)
            haskey(data, key) || continue
            d, f = data[key], fits[key]
            delta = d.phi .- f.phic
            keep = [i for i in eachindex(delta) if delta[i] > 0]
            scatter!(ax, delta[keep], d.P[keep]; color = law_color(contact), size = 2.6, label = contact * " data")
            xs = [0.002, 0.03]
            lines!(ax, xs, [f.p0 * x^f.c for x in xs]; color = law_color(contact), width = 1.2, label = contact * " fit")
        end
        # The dotted guides fix the slope the data should follow. They are named in the legend
        # with their own dash pattern rather than inside the panel, where the fits they are
        # compared against run through the same space.
        for (contact, slope) in (("Hookean", 1.0), ("Hertzian", 1.5))
            xs = [0.002, 0.03]
            lines!(ax, xs, [0.3 * x^slope for x in xs]; color = law_color(contact), width = 0.9,
                   dash = [2.0, 2.0],
                   label = slope == 1.0 ? raw"$c = 1$ guide" : raw"$c = 3/2$ guide")
        end
        text!(ax, 0.11, 2.2e-6,
              @sprintf("\$c\$ = %.2f (Hook),\n%.2f (Hertz)", fits[(D, "Hookean")].c,
                       fits[(D, "Hertzian")].c); size = 9.5, anchor = "end")
        legend!(ax; size = 8.5, anchor = "north west")
    end

    save_figure(fig, "fig1_ohern_pressure_scaling.svg")

    # --- fig2: coordination scaling ---------------------------------------
    fig = figure(width = 900, height = 470)
    for (k, D) in enumerate((2, 3))
        left = k == 1 ? 0.085 : 0.565
        zc = D == 2 ? 4.0 : 6.0
        ax = axis!(fig, left, 0.26, 0.39, 0.64;
                   xlim = (1e-4, 0.12), ylim = (1e-2, 1e1), xscale = :log, yscale = :log,
                   xlabel = raw"$\varphi-\varphi_c$", ylabel = raw"$z-z_c$",
                   title = string(D, "D, \$z_c = ", Int(zc), "\$"))
        for contact in ("Hookean", "Hertzian")
            key = (D, contact)
            haskey(data, key) || continue
            d, f = data[key], fits[key]
            delta = d.phi .- f.phic
            keep = [i for i in eachindex(delta) if delta[i] > 0 && d.z[i] - zc > 0]
            scatter!(ax, delta[keep], [d.z[i] - zc for i in keep]; color = law_color(contact),
                     size = 2.6, label = contact * " data")
            xs = [0.002, 0.03]
            isfinite(f.Z0) || continue
            lines!(ax, xs, [f.Z0 * x^f.zexp for x in xs]; color = law_color(contact), width = 1.2,
                   label = contact * " fit")
        end
        xs = [0.002, 0.03]
        lines!(ax, xs, [3.5 * x^0.5 for x in xs]; color = :black, width = 0.9, dash = [2.0, 2.0],
               label = raw"$z - z_c \propto (\varphi-\varphi_c)^{1/2}$")
        text!(ax, 0.11, 1.2e-2,
              @sprintf("\$z\$ = %.2f (Hook),\n%.2f (Hertz)", fits[(D, "Hookean")].zexp,
                       fits[(D, "Hertzian")].zexp); size = 9.5, anchor = "end")
        legend!(ax; size = 8.5, anchor = "north west")
    end
    save_figure(fig, "fig2_ohern_coordination_scaling.svg")

    # --- fig3: Silbert friction comparison --------------------------------
    sil = Dict{Tuple{Int,Float64},Vector{Row}}()
    for r in rows
        r.benchmark == "silbert" || continue
        mu = r.mu === nothing ? 0.0 : r.mu
        push!(get!(sil, (r.dimension, mu), Row[]), r)
    end
    anchor = [r for r in rows if r.benchmark == "ohern" && r.dimension == 2 &&
              r.contact == "Hookean" && abs(r.pressure - 1e-4) < 1e-12]
    isempty(anchor) || (sil[(2, 0.0)] = anchor)

    fig = figure(width = 900, height = 700)
    sil_rows = Tuple{Int,Vector{Float64},Vector{Float64},Vector{Float64}}[]
    for (col, D) in enumerate((2, 3))
        mus = sort(unique(m for (d, m) in keys(sil) if d == D))
        phi_s = [mean(r.phi for r in sil[(D, m)]) for m in mus]
        z_s = [mean(r.z for r in sil[(D, m)]) for m in mus]
        phi_e = [std(r.phi for r in sil[(D, m)]) for m in mus]
        z_e = [std(r.z for r in sil[(D, m)]) for m in mus]
        left = col == 1 ? 0.09 : 0.575

        ax = axis!(fig, left, 0.585, 0.36, 0.33;
                   xlim = (3e-4, 20.0), ylim = (0.52, 0.88), xscale = :log,
                   xlabel = "", ylabel = raw"$\varphi$", title = string(D, "D, \$P = 10^{-4}\$"))
        lines!(ax, SILBERT[D].mu, SILBERT[D].phi; color = :gray, width = 1.0, marker = true,
               markersize = 2.4, label = "Silbert 2010")
        lines!(ax, mus, phi_s; color = :blue, width = 1.3, marker = true, markersize = 2.4,
               label = raw"SoftPack, $P = 10^{-4}$")
        if D == 2
            # The two levels the published data reaches at its ends: frictionless where the
            # curve meets the plot, and the large-friction plateau where it flattens.
            threshold!(ax, 0.835; color = :gray, width = 0.8, dash = [2.0, 2.0],
                       note = "frictionless", note_size = 8.0, note_beside = :below,
                       note_at = 0.22)
            threshold!(ax, 0.765; color = :gray, width = 0.8, dash = [2.0, 2.0],
                       note = "large friction", note_size = 8.0, note_beside = :below,
                       note_at = 0.22)
        end
        legend!(ax; size = 9.0, anchor = "south west")

        ax = axis!(fig, left, 0.10, 0.36, 0.33;
                   xlim = (3e-4, 20.0), ylim = (2.6, 6.4), xscale = :log,
                   xlabel = raw"$\mu$", ylabel = raw"$z$")
        lines!(ax, SILBERT[D].mu, SILBERT[D].z; color = :gray, width = 1.0, marker = true,
               markersize = 2.4, label = "Silbert 2010")
        lines!(ax, mus, z_s; color = :blue, width = 1.3, marker = true, markersize = 2.4,
               label = "SoftPack")
        if D == 2
            # The isostatic coordination numbers in 2D: 4 without friction, 3 with it. Above
            # each, the packing has more contacts than it needs to be rigid.
            threshold!(ax, 4.0; color = :gray, width = 0.8, dash = [2.0, 2.0],
                       note = raw"isostatic, no friction: $z = 4$", note_size = 8.0,
                       note_beside = :below, note_at = 0.30)
            threshold!(ax, 3.0; color = :gray, width = 0.8, dash = [2.0, 2.0],
                       note = raw"isostatic, friction: $z = 3$", note_size = 8.0,
                       note_beside = :below, note_at = 0.30)
        end
        legend!(ax; size = 9.0)
        push!(sil_rows, (D, mus, phi_s, z_s))
    end
    save_figure(fig, "fig3_friction_silbert.svg")

    # --- tables -----------------------------------------------------------
    lines = ["# SoftPack paper-benchmark fits", "",
             "`phi_c` is the zero-pressure intercept with the published exponent held fixed,",
             "fitted on P <= 1e-3; `c` is then fitted on 0.002 <= dphi <= 0.03.", "",
             "| D | contact | N | phi_c (fit) | phi* (paper) | c (fit) | c (paper) | p0 (fit) | p0 (paper) | z exp (fit) | z exp (paper) | Z0 (fit) |",
             "|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for key in sort(collect(keys(fits)), by = k -> (k[1], k[2]))
        f = fits[key]
        ref = OHERN[key]
        (D, contact) = key
        push!(lines, @sprintf("| %d | %s | %d | %.4f | %.3f | %.3f | %.2f | %.3f | %.2f | %.3f | %.2f | %.2f |",
                              D, contact, data[key].N, f.phic, OHERN_PHIC[key], f.c, ref.c,
                              f.p0, ref.p0, f.zexp, ref.zexp, f.Z0))
    end
    write(joinpath(OUTDIR, "fit_table.md"), join(lines, "\n") * "\n")
    println(join(lines, "\n"))

    lines2 = ["", "## Silbert 2010 comparison", "",
              "| D | mu | phi SoftPack | phi Silbert | delta phi | z SoftPack | z Silbert | delta z |",
              "|---|---|---|---|---|---|---|---|"]
    for (D, mus, phi_s, z_s) in sil_rows
        for (i, mu) in enumerate(mus)
            ref = SILBERT[D]
            j = findfirst(==(mu), ref.mu)
            j === nothing && continue
            push!(lines2, @sprintf("| %d | %g | %.4f | %.3f | %+.4f | %.3f | %.2f | %+.3f |",
                                   D, mu, phi_s[i], ref.phi[j], phi_s[i] - ref.phi[j],
                                   z_s[i], ref.z[j], z_s[i] - ref.z[j]))
        end
    end
    write(joinpath(OUTDIR, "silbert_table.md"), join(lines2, "\n") * "\n")
    println(join(lines2, "\n"))
end

main()
