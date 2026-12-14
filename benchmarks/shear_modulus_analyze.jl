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

const HERE = @__DIR__
const CSV = length(ARGS) >= 1 ? ARGS[1] : joinpath(HERE, "shear_modulus.csv")
const OUTDIR = length(ARGS) >= 2 ? ARGS[2] : HERE
const DOCS_DIR = get(ENV, "SOFTPACK_DOCS_DIR",
                     normpath(joinpath(HERE, "..", "docs", "src", "benchmarks")))

function save_figure(fig, name)
    save(fig, joinpath(OUTDIR, name))
    isdir(DOCS_DIR) && save(fig, joinpath(DOCS_DIR, name))
    return println("wrote ", name)
end

struct Row
    block::String
    id::Int
    name::String
    status::String
    D::Int
    N::Int
    rattlers::Int
    P::Float64        # the pressure the packing reached
    Ptarget::Float64  # the pressure that was asked for (NaN on the grid block)
    phi::Float64
    z::Float64
    dz::Float64
    ndz::Float64
    dof::Int
    lam::Float64
    gmin::Float64
    gmax::Float64
    gdc::Float64
    contact::String
    friction::String
    boundary::String
    type::String
end

parse_or_nan(s) = (x = tryparse(Float64, s); x === nothing ? NaN : x)

target_pressure(name) = (m = match(r"P=([0-9.eE+\-]+)", name);
                         m === nothing ? NaN : parse(Float64, m.captures[1]))

function load_rows(path)
    rows = Row[]
    for (i, line) in enumerate(eachline(path))
        i == 1 && continue
        isempty(strip(line)) && continue
        f = split(line, ',')
        length(f) >= 24 || continue
        type = strip(f[24])
        name = f[3]
        # refused/error rows carry no numbers: they are counted by status, not here
        (tryparse(Int, f[9]) === nothing || tryparse(Int, f[8]) === nothing) && continue
        push!(rows, Row(f[1], parse(Int, f[2]), name, f[4], parse(Int, f[8]),
                        parse(Int, f[9]), parse(Int, f[10]), parse_or_nan(f[11]),
                        f[1] == "paper" ? target_pressure(name) : NaN,
                        parse_or_nan(f[12]), parse_or_nan(f[13]), parse_or_nan(f[14]),
                        parse_or_nan(f[15]), parse(Int, f[16]), parse_or_nan(f[17]),
                        parse_or_nan(f[18]), parse_or_nan(f[19]), parse_or_nan(f[20]),
                        f[21], f[22], f[23], type))
    end
    return rows
end

has_verdict(r) = r.type in ("I", "II", "III")
improper(r) = r.type == "II" || r.type == "III"
marginal(r) = has_verdict(r) && abs(r.lam) < 1e-9

paper_groups(rows) = Dict((N, P) => [r for r in rows
                                     if r.block == "paper" && r.N == N && r.Ptarget == P]
                          for N in (16, 32, 64, 128, 256, 512, 1024)
                          for P in (1e-6, 1e-5, 1e-4, 1e-3, 1e-2))

# --- the paper's collapse --------------------------------------------------

function figure_fraction(rows)
    pts = Tuple{Int,Float64,Float64,Int}[]   # N, mean ndz, fraction improper, n
    for ((N, P), sub) in paper_groups(rows)
        conv = [r for r in sub if r.status == "ok" && has_verdict(r)]
        isempty(conv) && continue
        push!(pts, (N, mean(r.ndz for r in conv), count(improper, conv) / length(conv),
                    length(conv)))
    end
    isempty(pts) && (println("no converged paper rows; skipping the fraction figure"); return)
    xs = [p[2] for p in pts]
    fig = figure(width = 880, height = 480)
    ax = axis!(fig, 0.11, 0.17, 0.63, 0.74;
               xlim = (max(minimum(xs) / 1.6, 0.8), maximum(xs) * 1.6),
               ylim = (-0.03, 1.06), xscale = :log,
               xlabel = "N dz^CO", ylabel = "fraction with G < 0",
               title = "CO packings unstable to shear, 2D (PRL 109, 095703)")
    colors = Dict(16 => :blue, 32 => :orange, 64 => :green, 128 => :red,
                  256 => :purple, 512 => :brown, 1024 => :gray)
    for N in sort(unique(p[1] for p in pts))
        sub = [p for p in pts if p[1] == N]
        scatter!(ax, [p[2] for p in sub], [p[3] for p in sub];
                 color = colors[N], size = 3.0, label = "N = $N")
    end
    threshold!(ax, 1.0; color = :black, width = 0.9, dash = [6.0, 4.0])
    legend!(ax; size = 9.0, anchor = "east")
    save_figure(fig, "fig5_shear_fraction.svg")
end

# --- lambda-min against G --------------------------------------------------

function figure_lambda(rows)
    sub = [r for r in rows if r.block == "paper" && r.status == "ok" && has_verdict(r) &&
                             r.Ptarget <= 1e-4]
    isempty(sub) && (sub = [r for r in rows if r.block == "paper" && r.status == "ok" &&
                                              has_verdict(r)])
    isempty(sub) && (sub = rows)
    isempty(sub) && (println("no rows; skipping the lambda figure"); return)
    xs = getfield.(sub, :lam)
    ys = getfield.(sub, :gmin)
    xlo, xhi = minimum(xs), maximum(xs)
    ylo, yhi = minimum(ys), maximum(ys)
    xpad = 0.08 * max(xhi - xlo, 1e-9)
    ypad = 0.08 * max(yhi - ylo, 1e-9)
    fig = figure(width = 880, height = 480)
    ax = axis!(fig, 0.11, 0.17, 0.63, 0.74;
               xlim = (xlo - xpad, xhi + xpad), ylim = (ylo - ypad, yhi + ypad),
               xlabel = "lambda_min", ylabel = "G_min",
               title = "Smallest extended-Hessian eigenvalue against G_min")
    for (typ, color, label) in (("I", :blue, "type I"), ("II", :red, "type II"),
                                ("III", :orange, "type III"))
        ss = [r for r in sub if r.type == typ]
        isempty(ss) && continue
        scatter!(ax, getfield.(ss, :lam), getfield.(ss, :gmin); color = color, size = 2.4,
                 label = label)
    end
    threshold!(ax, 0.0; color = :black, width = 0.8, dash = [5.0, 4.0], label = "G = 0")
    legend!(ax; size = 9.0, anchor = "north west")
    save_figure(fig, "fig6_shear_lambda.svg")
end

# --- tables ----------------------------------------------------------------

function print_paper_table(rows)
    println("\n## Paper block: fraction with G < 0 (converged rows)")
    println("\n| N | " * join(("P = " * @sprintf("%.0e", P) for P in
                                   (1e-6, 1e-5, 1e-4, 1e-3, 1e-2)), " | ") * " |")
    println("|---:|" * repeat("---:|", 5))
    for N in (16, 32, 64, 128, 256, 512, 1024)
        cells = String[]
        for P in (1e-6, 1e-5, 1e-4, 1e-3, 1e-2)
            conv = [r for r in paper_groups(rows)[(N, P)] if r.status == "ok" && has_verdict(r)]
            push!(cells, isempty(conv) ? "—" :
                  @sprintf("%.2f", count(improper, conv) / length(conv)))
        end
        println("| $N | " * join(cells, " | ") * " |")
    end
    println("\n| N | P | converged | stalled | mean N dz | median lambda |")
    println("|---|---:|---:|---:|---:|---:|")
    for N in (16, 32, 64, 128, 256, 512, 1024), P in (1e-6, 1e-5, 1e-4, 1e-3, 1e-2)
        sub = paper_groups(rows)[(N, P)]
        isempty(sub) && continue
        conv = [r for r in sub if r.status == "ok" && has_verdict(r)]
        println(@sprintf("| %d | %.0e | %d | %d | %s | %s |", N, P, length(conv),
                         length(sub) - length(conv),
                         isempty(conv) ? "—" : @sprintf("%.1f", mean(r.ndz for r in conv)),
                         isempty(conv) ? "—" : @sprintf("%.2e", median(r.lam for r in conv))))
    end
end

function print_family_table(rows)
    println("\n## Grid block: every combination family")
    println("\n| family | rows | verdicts | I | II | III | fraction G < 0 | marginal |")
    println("|---|---:|---:|---:|---:|---:|---:|---:|")
    fams = Dict{String,Vector{Row}}()
    for r in rows
        r.block == "paper" && continue
        key = @sprintf("%dD %s %s %s", r.D, r.boundary, r.contact,
                       r.friction == "none" ? "frictionless" : r.friction)
        push!(get!(fams, key, Row[]), r)
    end
    for key in sort(collect(keys(fams)))
        sub = fams[key]
        verd = [r for r in sub if has_verdict(r)]
        println(@sprintf("| %s | %d | %d | %d | %d | %d | %s | %d |", key, length(sub),
                         length(verd), count(r -> r.type == "I", verd),
                         count(r -> r.type == "II", verd), count(r -> r.type == "III", verd),
                         isempty(verd) ? "—" : @sprintf("%.2f", count(improper, verd) / length(verd)),
                         count(marginal, verd)))
    end
end

function print_totals(rows)
    allrows = [r for r in rows if has_verdict(r) && r.boundary == "Periodic" && !marginal(r)]
    println("\n## Totals (periodic rows with a resolved verdict)")
    println(@sprintf("- rows: %d, type I %d, II %d, III %d, fraction G < 0 %.2f",
                     length(allrows), count(r -> r.type == "I", allrows),
                     count(r -> r.type == "II", allrows), count(r -> r.type == "III", allrows),
                     count(improper, allrows) / max(length(allrows), 1)))
    println(@sprintf("- violations of the paper's rule (lambda > 0 and G < 0): %d",
                     count(r -> r.lam > 0 && r.gmin < 0, allrows)))
    println(@sprintf("- type I with lambda <= 0: %d", count(r -> r.type == "I" &&
                                                              r.lam <= 0, allrows)))
    println(@sprintf("- rows without a verdict (Walls, or under D+1 non-rattler particles): %d",
                     count(r -> r.type == "na", [r for r in rows])))
end

rows = load_rows(CSV)
println("rows with numbers: ", length(rows), "  (from ", CSV, ")")
figure_fraction(rows)
figure_lambda(rows)
print_paper_table(rows)
print_family_table(rows)
print_totals(rows)
