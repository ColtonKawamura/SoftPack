# ---------------------------------------------------------------------------
#  Figures (design §11): line plots drawn straight to SVG, in the spirit of
#  movie.jl — no plotting library, no external tool, only the standard library.
#
#  A label is written the way the docs write math, `raw"$P\,d^{2-D}/k$"`, and is
#  typeset into runs: variables italic, numbers and words upright, sub- and
#  superscripts raised and shrunk, Greek by command name, a math minus for `-`.
#  Axes get ticks at 1-2-5 (linear) or whole decades (log), and the tick label
#  of a large or small number is a power of ten, `$1.2\times10^{4}$`, never
#  `1.2e4`.
#
#  Layout is explicit: `axis!(fig, left, bottom, width, height)` takes fractions
#  of the canvas, so a figure is a handful of numbers and a few series.
# ---------------------------------------------------------------------------

const PLOT_COLORS = Dict{Symbol,NTuple{3,Int}}(
    :blue   => (70, 130, 180),
    :orange => (235, 145, 60),
    :green  => (90, 160, 110),
    :red    => (200, 90, 80),
    :purple => (140, 115, 175),
    :brown  => (150, 120, 90),
    :gray   => (120, 120, 120),
    :black  => (30, 30, 30),
)

const PLOT_FONT_STACK = "STIX Two Text, Nimbus Roman, Times New Roman, Times, serif"
const PLOT_FONT_MONO = "DejaVu Sans Mono, Menlo, Consolas, monospace"

# Greek letters and the symbols the pages need, by command name. Lowercase Greek
# is italic in a math setting, capitals upright; `var` forms are italic too.
const TEX_SYMBOLS = Dict{String,Tuple{Char,Bool}}(
    "alpha" => ('\u03b1', true), "beta" => ('\u03b2', true), "gamma" => ('\u03b3', true),
    "delta" => ('\u03b4', true), "epsilon" => ('\u03f5', true), "varepsilon" => ('\u03b5', true),
    "zeta" => ('\u03b6', true), "eta" => ('\u03b7', true), "theta" => ('\u03b8', true),
    "iota" => ('\u03b9', true), "kappa" => ('\u03ba', true), "lambda" => ('\u03bb', true),
    "mu" => ('\u03bc', true), "nu" => ('\u03bd', true), "xi" => ('\u03be', true),
    "pi" => ('\u03c0', true), "rho" => ('\u03c1', true), "sigma" => ('\u03c3', true),
    "tau" => ('\u03c4', true), "upsilon" => ('\u03c5', true), "phi" => ('\u03d5', true),
    "varphi" => ('\u03c6', true), "chi" => ('\u03c7', true), "psi" => ('\u03c8', true),
    "omega" => ('\u03c9', true),
    "Gamma" => ('\u0393', false), "Delta" => ('\u0394', false), "Theta" => ('\u0398', false),
    "Lambda" => ('\u039b', false), "Xi" => ('\u039e', false), "Pi" => ('\u03a0', false),
    "Sigma" => ('\u03a3', false), "Upsilon" => ('\u03a5', false), "Phi" => ('\u03a6', false),
    "Psi" => ('\u03a8', false), "Omega" => ('\u03a9', false),
    "partial" => ('\u2202', true), "nabla" => ('\u2207', false),
    "infty" => ('\u221e', false), "pm" => ('\u00b1', false), "mp" => ('\u2213', false),
    "times" => ('\u00d7', false), "cdot" => ('\u00b7', false), "circ" => ('\u2218', false),
    "approx" => ('\u2248', false), "propto" => ('\u221d', false), "sim" => ('\u223c', false),
    "leq" => ('\u2264', false), "geq" => ('\u2265', false), "neq" => ('\u2260', false),
    "to" => ('\u2192', false), "rightarrow" => ('\u2192', false), "leftarrow" => ('\u2190', false),
    "langle" => ('\u27e8', false), "rangle" => ('\u27e9', false),
    "ldots" => ('\u2026', false), "cdots" => ('\u22ef', false), "dots" => ('\u2026', false),
    "prime" => ('\u2032', false), "degree" => ('\u00b0', false),
    "sum" => ('\u2211', false), "int" => ('\u222b', false), "prod" => ('\u220f', false),
)

# thin and medium spaces, in em
tex_space(name::AbstractString) =
    name == "," ? 0.167 : name == ";" ? 0.278 : name == ":" ? 0.222 :
    name == "!" ? -0.167 : name == "quad" ? 1.0 : name == "qquad" ? 2.0 : 0.25

xml_escape(s::AbstractString) = replace(s, '&' => "&amp;", '<' => "&lt;", '>' => "&gt;")

# an XML-safe spelling of one character: ASCII stays, everything else becomes a
# numeric entity, so no literal Unicode math is written into a file
function xml_char(c::Char)
    if c == '&'
        return "&amp;"
    elseif c == '<'
        return "&lt;"
    elseif c == '>'
        return "&gt;"
    elseif c == '"'
        return "&quot;"
    elseif Int(c) < 0x80
        return string(c)
    else
        return "&#x" * uppercase(string(Int(c), base = 16)) * ";"
    end
end

xml_text(s::AbstractString) = join(xml_char(c) for c in s)

# ---------------------------------------------------------------------------
#  Typesetting: one label -> runs of text with a style, a shift and a size
# ---------------------------------------------------------------------------

"""One run of typeset glyphs: the text, its style, its baseline shift and its size."""
struct TexRun
    text::String
    style::Symbol          # :roman, :italic, :mono
    shift::Int             # 0 baseline, 1 superscript, -1 subscript
    scale::Float64         # 1 for the body, 0.72 for scripts
end

"""
    tex_runs(label; italic_math = true) -> Vector{TexRun}

Split a label into runs of typeset text. Outside `\$...\$` the label is upright prose;
inside, a single Latin letter is an italic variable, digits and words are upright, `^` and
`_` raise and shrink the next group, `\\delta`-style commands give their symbol, and `-`
becomes a math minus.
"""
function tex_runs(label::AbstractString; italic_math::Bool = true)
    runs = TexRun[]
    emit!(style, shift, scale, text) =
        isempty(text) || push!(runs, TexRun(String(text), style, shift, scale))
    buf = IOBuffer()
    flush!(style, shift, scale) = (emit!(style, shift, scale, String(take!(buf))); nothing)

    i = 1
    n = lastindex(label)
    # state
    math = false
    style = :roman
    shift = 0
    scale = 1.0

    # the group after a `^` or `_`: {...} or the single character there
    function group(i)
        i > n && return ("", n + 1)
        if label[i] != '{'
            return (string(label[i]), nextind(label, i))
        end
        j = nextind(label, i)
        start = j
        depth = 1
        while j <= n
            c = label[j]
            if c == '{'
                depth += 1
            elseif c == '}'
                depth -= 1
                depth == 0 && return (String(label[start:prevind(label, j)]), nextind(label, j))
            end
            j = nextind(label, j)
        end
        return (String(label[start:n]), n + 1)
    end

    while i <= n
        c = label[i]
        if c == '$'
            flush!(style, shift, scale)
            math = !math
            style = math && italic_math ? :italic : :roman
            i = nextind(label, i)
            continue
        elseif c == '\\' && i < n
            cmd_start = nextind(label, i)
            j = cmd_start
            while j <= n && isletter(label[j])
                j = nextind(label, j)
            end
            name = String(label[cmd_start:prevind(label, j)])
            if isempty(name)                          # \, \; \! \  and friends
                sym = j <= n ? string(label[j]) : ""
                flush!(style, shift, scale)
                push!(runs, TexRun(tex_space(sym) < 0 ? "" : "\u2009", :roman, 0, 1.0))
                i = j <= n ? nextind(label, j) : n + 1
                continue
            elseif name in ("mathrm", "textrm", "text", "operatorname")
                body, i = group(j)
                flush!(style, shift, scale)
                push!(runs, TexRun(body == "" ? "" : _plain(body), :roman, shift, scale))
                continue
            elseif name in ("mathtt", "texttt", "verb")
                body, i = group(j)
                flush!(style, shift, scale)
                push!(runs, TexRun(_unescape_underscores(body), :mono, shift, scale))
                continue
            elseif name in ("mathit",)
                body, i = group(j)
                flush!(style, shift, scale)
                push!(runs, TexRun(body, :italic, shift, scale))
                continue
            elseif name == "mathbf" || name == "boldsymbol"
                body, i = group(j)
                flush!(style, shift, scale)
                push!(runs, TexRun(body, :italic, shift, scale))
                continue
            end
            if haskey(TEX_SYMBOLS, name)
                sym, italic = TEX_SYMBOLS[name]
                flush!(style, shift, scale)
                push!(runs, TexRun(string(sym), italic && math ? :italic : :roman, shift, scale))
                i = j
                continue
            end
            # unknown command: print its name upright, so a typo shows in the figure
            flush!(style, shift, scale)
            push!(runs, TexRun(name, :roman, shift, scale))
            i = j
            continue
        elseif c == '^' || c == '_'
            flush!(style, shift, scale)
            body, i = group(nextind(label, i))
            new_shift = c == '^' ? (shift == 0 ? 1 : shift) : (shift == 0 ? -1 : shift)
            nested = _tex_sub(body, style, new_shift, scale * 0.72, math)
            append!(runs, nested)
            continue
        elseif c == '{' || c == '}'
            i = nextind(label, i)
            continue
        elseif math && (c == ' ' || c == '\n')
            flush!(style, shift, scale)
            i = nextind(label, i)
            continue
        elseif math && (c == '-' )
            flush!(style, shift, scale)
            push!(runs, TexRun("\u2212", :roman, shift, scale))
            i = nextind(label, i)
            continue
        elseif math && (c == '=' || c == '+' || c == '<' || c == '>')
            flush!(style, shift, scale)
            push!(runs, TexRun(" ", :roman, shift, scale))
            push!(runs, TexRun(string(c), :roman, shift, scale))
            push!(runs, TexRun(" ", :roman, shift, scale))
            i = nextind(label, i)
            continue
        elseif math && (isdigit(c) || !isletter(c))
            # digits, punctuation and operators are upright in math; a letter (any case)
            # is a variable and stays italic, which is how a word about numbers is written
            flush!(style, shift, scale)
            push!(runs, TexRun(string(c), :roman, shift, scale))
            i = nextind(label, i)
            continue
        else
            print(buf, c)
            i = nextind(label, i)
            continue
        end
    end
    flush!(style, shift, scale)
    filter!(r -> !isempty(r.text), runs)
    return runs
end

# a script group is parsed on its own and then shrunk and shifted as a whole
function _tex_sub(body::AbstractString, style::Symbol, shift::Int, size::Float64, math::Bool)
    isempty(body) && return TexRun[]
    inner = tex_runs(math ? "\$" * body * "\$" : body)
    return [TexRun(r.text, r.style, shift + r.shift, size * r.scale) for r in inner]
end

_plain(body::AbstractString) = replace(body, "\\," => " ")
_unescape_underscores(body::AbstractString) = replace(body, "\\_" => "_")

"""The `font-style` of one run."""
run_italic(r::TexRun) = r.style === :italic ? "italic" : "normal"

"""
    tex_svg(label, x, y; size = 11.0, anchor = "middle", color = (30,30,30),
            rotate = nothing) -> String

One SVG `<text>` element for a typeset label: the runs become `<tspan>` children, scripts
are raised or lowered by 0.4 em and shrunk, and the text is anchored as a whole, so no
font metrics are needed to center or right-align it.
"""
function tex_svg(label::AbstractString, x::Real, y::Real;
                 size::Real = 11.0, anchor::AbstractString = "middle",
                 color::NTuple{3,Int} = (30, 30, 30),
                 rotate::Union{Nothing,Real} = nothing,
                 italic_math::Bool = true, weight::AbstractString = "normal")
    runs = tex_runs(label; italic_math = italic_math)
    isempty(runs) && return ""
    # single quotes inside the style attribute: a double quote would end the XML attribute
    style = "font-family:'$(PLOT_FONT_STACK)';font-weight:$(weight);font-style:normal;font-size:$(size)px"
    parts = String[]
    # SVG's dy accumulates, so each run carries the change from the previous baseline
    em_shift(s) = s > 0 ? -0.42 : s < 0 ? 0.22 : 0.0
    prev = 0
    for r in runs
        dy = em_shift(r.shift) - em_shift(prev)
        prev = r.shift
        bas = abs(dy) < 1e-9 ? "" : " dy=\"$(round(dy, digits = 3))em\""
        sz = r.scale == 1.0 ? "" : " font-size=\"$(round(size * r.scale, digits = 2))px\""
        it = r.style === :italic ? " font-style=\"italic\"" : ""
        fam = r.style === :mono ? " font-family='$(PLOT_FONT_MONO)'" : ""
        push!(parts, "<tspan$(bas)$(sz)$(it)$(fam)>" * xml_text(r.text) * "</tspan>")
    end
    color_attr = "fill=\"rgb($(color[1]),$(color[2]),$(color[3]))\""
    transform = rotate === nothing ? "" : " transform=\"rotate($(rotate) $(round(x, digits = 2)) $(round(y, digits = 2)))\""
    return "<text x=\"$(round(x, digits = 2))\" y=\"$(round(y, digits = 2))\" style=\"$(style)\" " *
           "$(color_attr) text-anchor=\"$(anchor)\"$(transform)>" * join(parts) * "</text>"
end

# ---------------------------------------------------------------------------
#  Canvas, axes, series
# ---------------------------------------------------------------------------

"""A figure on its way to an SVG file: a width and height in px and the elements drawn so far."""
mutable struct Figure
    width::Float64
    height::Float64
    elements::Vector{String}
    defs::Vector{String}
    clips::Int
end

"""    figure(; width = 820, height = 460) -> Figure

An empty canvas. All lengths inside are px at this size; the SVG scales, so the numbers
set the aspect ratio and the type size relative to it.
"""
figure(; width::Real = 820, height::Real = 460) =
    Figure(Float64(width), Float64(height), String[], String[], 0)

"""One drawn series, kept so the legend can name it."""
struct PlotSeries
    label::String
    color::NTuple{3,Int}
    dash::Vector{Float64}
    marker::Bool
end

"""A panel: a pixel box, the two scales and the series drawn in it."""
mutable struct Axis
    fig::Figure
    left::Float64          # px from the left edge
    top::Float64           # px from the top edge
    width::Float64
    height::Float64
    xlim::NTuple{2,Float64}
    ylim::NTuple{2,Float64}
    xscale::Symbol
    yscale::Symbol
    series::Vector{PlotSeries}
    clip::String
end

"""    axis!(fig, left, bottom, width, height; xlim, ylim, xscale = :linear,
            yscale = :linear, xlabel = "", ylabel = "", title = "",
            xticks = :auto, yticks = :auto, grid = true) -> Axis

Add a panel at the fractions `left`, `bottom`, `width`, `height` of the canvas, draw its
frame, ticks and labels, and return it for `lines!`, `scatter!` and `legend!`.
"""
function axis!(fig::Figure, left::Real, bottom::Real, width::Real, height::Real;
               xlim::Tuple{Real,Real}, ylim::Tuple{Real,Real},
               xscale::Symbol = :linear, yscale::Symbol = :linear,
               xlabel::AbstractString = "", ylabel::AbstractString = "",
               title::AbstractString = "",
               xticks = :auto, yticks = :auto, grid::Bool = true,
               ticklabel_size::Real = 11.0, label_size::Real = 12.5,
               title_size::Real = 13.0)
    xscale in (:linear, :log) || throw(ArgumentError("xscale must be :linear or :log"))
    yscale in (:linear, :log) || throw(ArgumentError("yscale must be :linear or :log"))
    width > 0 && height > 0 || throw(ArgumentError("an axis needs a positive width and height"))

    L = left * fig.width
    T = (1 - bottom - height) * fig.height
    W = width * fig.width
    H = height * fig.height
    fig.clips += 1
    clip = "clip$(fig.clips)"
    push!(fig.defs, "<clipPath id=\"$(clip)\"><rect x=\"$(round(L, digits = 2))\" y=\"$(round(T, digits = 2))\" " *
                     "width=\"$(round(W, digits = 2))\" height=\"$(round(H, digits = 2))\"/></clipPath>")
    ax = Axis(fig, L, T, W, H, (Float64(xlim[1]), Float64(xlim[2])),
              (Float64(ylim[1]), Float64(ylim[2])), xscale, yscale, PlotSeries[], clip)

    fx0, fx1 = xscale === :log ? log10.(xlim) : (Float64(xlim[1]), Float64(xlim[2]))
    fy0, fy1 = yscale === :log ? log10.(ylim) : (Float64(ylim[1]), Float64(ylim[2]))

    # panel background and frame
    push!(fig.elements, "<rect x=\"$(fmt(L))\" y=\"$(fmt(T))\" width=\"$(fmt(W))\" height=\"$(fmt(H))\" fill=\"rgb(252,252,250)\"/>")

    # ticks
    xt = xticks === :auto ? ticks_for(xscale, ax.xlim, 6) : collect(xticks)
    yt = yticks === :auto ? ticks_for(yscale, ax.ylim, 6) : collect(yticks)
    for v in xt
        X = px_x(ax, v)
        (X < L - 0.5 || X > L + W + 0.5) && continue
        push!(fig.elements, "<line x1=\"$(fmt(X))\" y1=\"$(fmt(T + H))\" x2=\"$(fmt(X))\" y2=\"$(fmt(T + H + 4))\" stroke=\"rgb(60,60,60)\" stroke-width=\"0.8\"/>")
        if grid && v != first(xt)
            push!(fig.elements, "<line x1=\"$(fmt(X))\" y1=\"$(fmt(T))\" x2=\"$(fmt(X))\" y2=\"$(fmt(T + H))\" stroke=\"rgb(225,225,220)\" stroke-width=\"0.7\"/>")
        end
        push!(fig.elements, tex_svg(tick_label(v, xscale), X, T + H + 15; size = ticklabel_size, anchor = "middle"))
    end
    for v in yt
        Y = px_y(ax, v)
        (Y < T - 0.5 || Y > T + H + 0.5) && continue
        push!(fig.elements, "<line x1=\"$(fmt(L - 4))\" y1=\"$(fmt(Y))\" x2=\"$(fmt(L))\" y2=\"$(fmt(Y))\" stroke=\"rgb(60,60,60)\" stroke-width=\"0.8\"/>")
        if grid && v != first(yt)
            push!(fig.elements, "<line x1=\"$(fmt(L))\" y1=\"$(fmt(Y))\" x2=\"$(fmt(L + W))\" y2=\"$(fmt(Y))\" stroke=\"rgb(225,225,220)\" stroke-width=\"0.7\"/>")
        end
        push!(fig.elements, tex_svg(tick_label(v, yscale), L - 6, Y + 3.5; size = ticklabel_size, anchor = "end"))
    end
    push!(fig.elements, "<rect x=\"$(fmt(L))\" y=\"$(fmt(T))\" width=\"$(fmt(W))\" height=\"$(fmt(H))\" fill=\"none\" stroke=\"rgb(60,60,60)\" stroke-width=\"1\"/>")

    # labels
    isempty(xlabel) || push!(fig.elements, tex_svg(xlabel, L + W / 2, T + H + 33; size = label_size, anchor = "middle"))
    # the label sits just left of its own panel, so a two-panel figure gets two labels
    isempty(ylabel) || push!(fig.elements, tex_svg(ylabel, max(14.0, L - 46), T + H / 2;
                                                   size = label_size, anchor = "middle",
                                                   rotate = -90))
    isempty(title) || push!(fig.elements, tex_svg(title, L + W / 2, T - 8; size = title_size, anchor = "middle"))
    return ax
end

fmt(x::Real) = string(round(Float64(x), digits = 2))

px_x(ax::Axis, x::Real) = ax.left + (data_fraction(ax, :x, Float64(x))) * ax.width
px_y(ax::Axis, y::Real) = ax.top + (1 - data_fraction(ax, :y, Float64(y))) * ax.height

function data_fraction(ax::Axis, dim::Symbol, v::Float64)
    lim = dim === :x ? ax.xlim : ax.ylim
    scale = dim === :x ? ax.xscale : ax.yscale
    a, b = scale === :log ? (log10(lim[1]), log10(lim[2])) : lim
    u = scale === :log ? log10(v) : v
    return (u - a) / (b - a)
end

"""Ticks for one axis: 1-2-5 steps on a linear scale, whole decades on a log scale."""
function ticks_for(scale::Symbol, lim::NTuple{2,Float64}, n::Int)
    lo, hi = lim
    hi > lo || throw(ArgumentError("an axis limit must increase (got $(lim))"))
    if scale === :log
        lo > 0 && hi > 0 || throw(ArgumentError("a log axis needs positive limits (got $(lim))"))
        # the epsilon keeps an exact power of ten from gaining a decade
        d0 = ceil(Int, log10(lo) - 1e-9)
        d1 = floor(Int, log10(hi) + 1e-9)
        ticks = Float64[10.0^k for k in d0:d1]
        if length(ticks) == 2                      # a narrow span: years 2 and 5 inside it
            mid = [m * 10.0^d0 for m in (2, 5) if lo <= m * 10.0^d0 <= hi]
            append!(ticks, mid)
            sort!(ticks)
        end
        return ticks
    end
    span = hi - lo
    raw = span / n
    mag = 10.0^floor(log10(raw))
    step = mag
    for m in (1.0, 2.0, 2.5, 5.0, 10.0)
        if raw <= m * mag
            step = m * mag
            break
        end
    end
    first_tick = ceil(lo / step - 1e-9) * step
    return collect(first_tick:step:hi)
end

"""The typeset label of one tick value."""
function tick_label(v::Float64, scale::Symbol)
    scale === :log && return log_tick_label(v)
    return decimal_label(v)
end

function log_tick_label(v::Float64)
    e = log10(v)
    if abs(e - round(e)) < 1e-9
        return "\$10^{$(round(Int, e))}\$"
    end
    m = v / 10.0^floor(e)
    return "\$$(round(m, digits = 2))\\times10^{$(floor(Int, e))}\$"
end

function decimal_label(v::Float64)
    av = abs(v)
    if v == 0
        return "0"
    elseif av >= 1e4 || av < 1e-3
        e = floor(Int, log10(av))
        m = v / 10.0^e
        m ≈ round(m, digits = 2) && (m = round(m, digits = 2))
        return "\$$(m)\\times10^{$(e)}\$"
    else
        s = @sprintf("%.10g", v)
        return s
    end
end

"""    lines!(ax, xs, ys; color = :blue, width = 1.6, dash = [], label = "") -> Axis

Draw one polyline in the panel's data coordinates.
"""
function lines!(ax::Axis, xs, ys; color = :blue, width::Real = 1.6,
                dash = Float64[], label::AbstractString = "", marker::Bool = false,
                markersize::Real = 2.6)
    # a log axis cannot place a zero or a negative value, and one non-finite point makes
    # the whole SVG points attribute invalid, so the line is drawn as the runs of finite
    # points it contains
    segments = Vector{Vector{Tuple{Float64,Float64}}}()
    current = Tuple{Float64,Float64}[]
    for (x, y) in zip(xs, ys)
        u = data_fraction(ax, :x, Float64(x))
        v = data_fraction(ax, :y, Float64(y))
        if isfinite(u) && isfinite(v)
            push!(current, (u, v))
        elseif !isempty(current)
            push!(segments, current)
            current = Tuple{Float64,Float64}[]
        end
    end
    isempty(current) || push!(segments, current)
    isempty(segments) && return ax
    rgb = PLOT_COLORS[color]
    dash_attr = isempty(dash) ? "" : " stroke-dasharray=\"" * join(fmt.(dash), ",") * "\""
    for seg in segments
        length(seg) < 2 && continue
        pts = join(("$(fmt(ax.left + u * ax.width)) $(fmt(ax.top + (1 - v) * ax.height))" for (u, v) in seg), " ")
        push!(ax.fig.elements, "<polyline clip-path=\"url(#$(ax.clip))\" points=\"$(pts)\" fill=\"none\" " *
                               "stroke=\"rgb($(rgb[1]),$(rgb[2]),$(rgb[3]))\" stroke-width=\"$(width)\" " *
                               "stroke-linejoin=\"round\" stroke-linecap=\"round\"$(dash_attr)/>")
    end
    if marker
        for seg in segments, (u, v) in seg
            push!(ax.fig.elements, "<circle clip-path=\"url(#$(ax.clip))\" cx=\"$(fmt(ax.left + u * ax.width))\" " *
                                   "cy=\"$(fmt(ax.top + (1 - v) * ax.height))\" r=\"$(markersize)\" " *
                                   "fill=\"rgb($(rgb[1]),$(rgb[2]),$(rgb[3]))\"/>")
        end
    end
    push!(ax.series, PlotSeries(String(label), rgb, dash, marker))
    return ax
end

"""    scatter!(ax, xs, ys; color = :orange, size = 2.8, label = "") -> Axis

Draw filled circles at the data points.
"""
function scatter!(ax::Axis, xs, ys; color = :orange, size::Real = 2.8, label::AbstractString = "")
    rgb = PLOT_COLORS[color]
    n = 0
    for (x, y) in zip(xs, ys)
        (isnan(x) || isnan(y)) && continue
        X = ax.left + data_fraction(ax, :x, Float64(x)) * ax.width
        Y = ax.top + (1 - data_fraction(ax, :y, Float64(y))) * ax.height
        push!(ax.fig.elements, "<circle clip-path=\"url(#$(ax.clip))\" cx=\"$(fmt(X))\" cy=\"$(fmt(Y))\" " *
                               "r=\"$(size)\" fill=\"rgb($(rgb[1]),$(rgb[2]),$(rgb[3]))\"/>")
        n += 1
    end
    n > 0 && push!(ax.series, PlotSeries(String(label), rgb, Float64[], true))
    return ax
end

"""
    band!(ax; y0, y1, color = :orange, alpha = 0.18) -> Axis

Shade the horizontal band between `y0` and `y1` across the panel, for a tolerance or a
stopping band.
"""
function band!(ax::Axis; y0::Real, y1::Real, color = :orange, alpha::Real = 0.18)
    v0 = data_fraction(ax, :y, Float64(min(y0, y1)))
    v1 = data_fraction(ax, :y, Float64(max(y0, y1)))
    isfinite(v0) && isfinite(v1) || return ax
    top = ax.top + (1 - v1) * ax.height
    height = (v1 - v0) * ax.height
    rgb = PLOT_COLORS[color]
    push!(ax.fig.elements, "<rect clip-path=\"url(#$(ax.clip))\" x=\"$(fmt(ax.left))\" y=\"$(fmt(top))\" " *
                           "width=\"$(fmt(ax.width))\" height=\"$(fmt(height))\" " *
                           "fill=\"rgb($(rgb[1]),$(rgb[2]),$(rgb[3]))\" fill-opacity=\"$(alpha)\"/>")
    return ax
end

"""    text!(ax, x, y, label; color = :black, size = 10.5, anchor = "start") -> Axis

Place a typeset label at a data-space point.
"""
function text!(ax::Axis, x::Real, y::Real, label::AbstractString;
               color = :black, size::Real = 10.5, anchor::AbstractString = "start")
    X = ax.left + data_fraction(ax, :x, Float64(x)) * ax.width
    Y = ax.top + (1 - data_fraction(ax, :y, Float64(y))) * ax.height
    push!(ax.fig.elements, tex_svg(label, X, Y; size = size, anchor = anchor, color = PLOT_COLORS[color]))
    return ax
end

"""
    legend!(ax; anchor = "north east", size = 10.0) -> Axis

Name the series of this panel that carry a label, inside the panel's upper right by default.
"""
function legend!(ax::Axis; anchor::AbstractString = "north east", size::Real = 10.0,
                 inside::Bool = true)
    entries = [(s.label, s.color, s.dash) for s in ax.series if !isempty(s.label)]
    isempty(entries) && return ax
    pad = 6.0
    line_w = 18.0
    max_chars = maximum(length(e[1]) for e in entries)
    box_w = line_w + 6 + min(max_chars, 26) * size * 0.46 + 2 * pad
    box_h = length(entries) * (size * 1.5) + 2 * pad - 3
    x1 = ax.left + ax.width - 6
    y0 = ax.top + 6
    x0 = x1 - box_w
    ax.fig.elements = filter(e -> !occursin("legend-box", e), ax.fig.elements)
    push!(ax.fig.elements, "<rect class=\"legend-box\" x=\"$(fmt(x0))\" y=\"$(fmt(y0))\" width=\"$(fmt(box_w))\" " *
                           "height=\"$(fmt(box_h))\" fill=\"rgb(252,252,250)\" fill-opacity=\"0.92\" " *
                           "stroke=\"rgb(210,210,205)\" stroke-width=\"0.6\"/>")
    for (k, (label, rgb, dash)) in enumerate(entries)
        yc = y0 + pad + (k - 0.5) * size * 1.5
        dash_attr = isempty(dash) ? "" : " stroke-dasharray=\"" * join(fmt.(dash), ",") * "\""
        push!(ax.fig.elements, "<line x1=\"$(fmt(x0 + pad))\" y1=\"$(fmt(yc))\" x2=\"$(fmt(x0 + pad + line_w))\" y2=\"$(fmt(yc))\" " *
                               "stroke=\"rgb($(rgb[1]),$(rgb[2]),$(rgb[3]))\" stroke-width=\"1.8\"$(dash_attr)/>")
        push!(ax.fig.elements, tex_svg(label, x0 + pad + line_w + 5, yc + size * 0.35; size = size, anchor = "start"))
    end
    return ax
end

"""    save(fig, path) -> path

Write the figure as SVG.
"""
function save(fig::Figure, path::AbstractString)
    dir = dirname(path)
    isempty(dir) || isdir(dir) || mkpath(dir)
    open(path, "w") do io
        println(io, "<?xml version=\"1.0\" encoding=\"UTF-8\"?>")
        println(io, "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"$(fmt(fig.width))\" height=\"$(fmt(fig.height))\" " *
                    "viewBox=\"0 0 $(fmt(fig.width)) $(fmt(fig.height))\">")
        println(io, "<rect width=\"100%\" height=\"100%\" fill=\"rgb(255,255,255)\"/>")
        if !isempty(fig.defs)
            println(io, "<defs>")
            for d in fig.defs
                println(io, d)
            end
            println(io, "</defs>")
        end
        for e in fig.elements
            println(io, e)
        end
        println(io, "</svg>")
    end
    return path
end
