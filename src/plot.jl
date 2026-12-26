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
#  Layout is explicit: `axis!(figure, left, bottom, width, height)` takes fractions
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

const PLOT_FONTS = "STIX Two Text, Nimbus Roman, Times New Roman, Times, serif"
const PLOT_FONT_MONOSPACE = "DejaVu Sans Mono, Menlo, Consolas, monospace"

# Greek letters and the symbols the pages need, by command name. Lowercase Greek
# is italic in a math setting, capitals upright; `var` forms are italic too.
const TEX_SYMBOLS = Dict{String,Tuple{Char,Bool}}(
    "alpha" => ('\u03b1', true), "beta" => ('\u03b2', true), "gamma" => ('\u03b3', true),
    "delta" => ('\u03b4', true), "epsilon" => ('\u03f5', true),
    "varepsilon" => ('\u03b5', true), "zeta" => ('\u03b6', true), "eta" => ('\u03b7', true),
    "theta" => ('\u03b8', true), "iota" => ('\u03b9', true), "kappa" => ('\u03ba', true),
    "lambda" => ('\u03bb', true), "mu" => ('\u03bc', true), "nu" => ('\u03bd', true),
    "xi" => ('\u03be', true), "pi" => ('\u03c0', true), "rho" => ('\u03c1', true),
    "sigma" => ('\u03c3', true), "tau" => ('\u03c4', true), "upsilon" => ('\u03c5', true),
    "phi" => ('\u03d5', true), "varphi" => ('\u03c6', true), "chi" => ('\u03c7', true),
    "psi" => ('\u03c8', true), "omega" => ('\u03c9', true), "Gamma" => ('\u0393', false),
    "Delta" => ('\u0394', false), "Theta" => ('\u0398', false),
    "Lambda" => ('\u039b', false), "Xi" => ('\u039e', false), "Pi" => ('\u03a0', false),
    "Sigma" => ('\u03a3', false), "Upsilon" => ('\u03a5', false),
    "Phi" => ('\u03a6', false), "Psi" => ('\u03a8', false), "Omega" => ('\u03a9', false),
    "partial" => ('\u2202', true), "nabla" => ('\u2207', false),
    "infty" => ('\u221e', false), "pm" => ('\u00b1', false), "mp" => ('\u2213', false),
    "times" => ('\u00d7', false), "cdot" => ('\u00b7', false), "circ" => ('\u2218', false),
    "approx" => ('\u2248', false), "propto" => ('\u221d', false),
    "sim" => ('\u223c', false), "leq" => ('\u2264', false), "geq" => ('\u2265', false),
    "neq" => ('\u2260', false), "to" => ('\u2192', false),
    "rightarrow" => ('\u2192', false), "leftarrow" => ('\u2190', false),
    "langle" => ('\u27e8', false), "rangle" => ('\u27e9', false),
    "ldots" => ('\u2026', false), "cdots" => ('\u22ef', false), "dots" => ('\u2026', false),
    "prime" => ('\u2032', false), "degree" => ('\u00b0', false), "sum" => ('\u2211', false),
    "int" => ('\u222b', false), "prod" => ('\u220f', false))

# thin and medium spaces, in em
find_tex_space_width(space_name::AbstractString) = space_name == "," ? 0.167 :
                                                   space_name == ";" ? 0.278 :
                                                   space_name == ":" ? 0.222 :
                                                   space_name == "!" ? -0.167 :
                                                   space_name == "quad" ? 1.0 :
                                                   space_name == "qquad" ? 2.0 : 0.25

escape_xml_markup(text::AbstractString) = replace(text, '&' => "&amp;", '<' => "&lt;",
                                                  '>' => "&gt;")

# an XML-safe spelling of one character: ASCII stays, everything else becomes a
# numeric entity, so no literal Unicode math is written into a file
function escape_xml_character(character::Char)
    if character == '&'
        return "&amp;"
    elseif character == '<'
        return "&lt;"
    elseif character == '>'
        return "&gt;"
    elseif character == '"'
        return "&quot;"
    elseif Int(character) < 0x80
        return string(character)
    else
        return "&#x" * uppercase(string(Int(character), base = 16)) * ";"
    end
end

escape_xml_text(text::AbstractString) = join(escape_xml_character(character)
                                             for character in text)

# ---------------------------------------------------------------------------
#  Typesetting: one label -> runs of text with a style, a shift and a size
# ---------------------------------------------------------------------------

"""One run of typeset glyphs: the text, its style, its baseline shift and its size."""
struct TypesetRun
    text::String
    style::Symbol      # :roman, :italic, :mono
    script_level::Int  # 0 baseline, 1 superscript, -1 subscript
    scale::Float64     # 1 for the body, 0.72 for scripts
end

"""
    parse_tex_label(label; italic_math = true) -> Vector{TypesetRun}

Split a label into runs of typeset text. Outside `\$...\$` the label is upright prose;
inside, a single Latin letter is an italic variable, digits and words are upright, `^` and
`_` raise and shrink the next group, `\\delta`-style commands give their symbol, and `-`
becomes a math minus.
"""
function parse_tex_label(label::AbstractString; italic_math::Bool = true)
    runs = TypesetRun[]
    add_run!(style, script_level, scale, text) =
        isempty(text) || push!(runs, TypesetRun(String(text), style, script_level, scale))
    buffer = IOBuffer()
    flush_buffer!(style, script_level, scale) =
        (add_run!(style, script_level, scale, String(take!(buffer))); nothing)

    position = 1
    position_last = lastindex(label)
    # state
    is_math = false
    style = :roman
    script_level = 0
    scale = 1.0

    # the group after a `^` or `_`: {...} or the single character there
    function parse_group(position)
        position > position_last && return ("", position_last + 1)
        if label[position] != '{'
            return (string(label[position]), nextind(label, position))
        end
        position_next = nextind(label, position)
        body_start = position_next
        brace_depth = 1
        while position_next <= position_last
            character = label[position_next]
            if character == '{'
                brace_depth += 1
            elseif character == '}'
                brace_depth -= 1
                brace_depth == 0 &&
                    return (String(label[body_start:prevind(label, position_next)]),
                            nextind(label, position_next))
            end
            position_next = nextind(label, position_next)
        end
        return (String(label[body_start:position_last]), position_last + 1)
    end

    while position <= position_last
        character = label[position]
        if character == '$'
            flush_buffer!(style, script_level, scale)
            is_math = !is_math
            style = is_math && italic_math ? :italic : :roman
            position = nextind(label, position)
            continue
        elseif character == '\\' && position < position_last
            command_start = nextind(label, position)
            position_next = command_start
            while position_next <= position_last && isletter(label[position_next])
                position_next = nextind(label, position_next)
            end
            command_name = String(label[command_start:prevind(label, position_next)])
            if isempty(command_name)                          # \, \; \! \  and friends
                symbol_text =
                    position_next <= position_last ? string(label[position_next]) : ""
                flush_buffer!(style, script_level, scale)
                push!(runs,
                      TypesetRun(find_tex_space_width(symbol_text) < 0 ? "" : "\u2009",
                                 :roman, 0, 1.0))
                position = position_next <= position_last ? nextind(label, position_next) :
                           position_last + 1
                continue
            elseif command_name in ("mathrm", "textrm", "text", "operatorname")
                body, position = parse_group(position_next)
                flush_buffer!(style, script_level, scale)
                push!(runs, TypesetRun(body == "" ? "" : replace_thin_spaces(body), :roman,
                                       script_level, scale))
                continue
            elseif command_name in ("mathtt", "texttt", "verb")
                body, position = parse_group(position_next)
                flush_buffer!(style, script_level, scale)
                push!(runs,
                      TypesetRun(unescape_underscores(body), :mono, script_level, scale))
                continue
            elseif command_name in ("mathit",)
                body, position = parse_group(position_next)
                flush_buffer!(style, script_level, scale)
                push!(runs, TypesetRun(body, :italic, script_level, scale))
                continue
            elseif command_name == "mathbf" || command_name == "boldsymbol"
                body, position = parse_group(position_next)
                flush_buffer!(style, script_level, scale)
                push!(runs, TypesetRun(body, :italic, script_level, scale))
                continue
            end
            if haskey(TEX_SYMBOLS, command_name)
                symbol_text, is_italic = TEX_SYMBOLS[command_name]
                flush_buffer!(style, script_level, scale)
                push!(runs, TypesetRun(string(symbol_text),
                                       is_italic && is_math ? :italic : :roman,
                                       script_level, scale))
                position = position_next
                continue
            end
            # unknown command: print its name upright, so a typo shows in the figure
            flush_buffer!(style, script_level, scale)
            push!(runs, TypesetRun(command_name, :roman, script_level, scale))
            position = position_next
            continue
        elseif character == '^' || character == '_'
            flush_buffer!(style, script_level, scale)
            body, position = parse_group(nextind(label, position))
            script_level_new = character == '^' ? (script_level == 0 ? 1 : script_level) :
                               (script_level == 0 ? -1 : script_level)
            runs_nested = parse_script_group(body, style, script_level_new, scale * 0.72,
                                             is_math)
            append!(runs, runs_nested)
            continue
        elseif character == '{' || character == '}'
            position = nextind(label, position)
            continue
        elseif is_math && (character == ' ' || character == '\n')
            flush_buffer!(style, script_level, scale)
            position = nextind(label, position)
            continue
        elseif is_math && (character == '-' )
            flush_buffer!(style, script_level, scale)
            push!(runs, TypesetRun("\u2212", :roman, script_level, scale))
            position = nextind(label, position)
            continue
        elseif is_math && (character == '=' || character == '+' || character == '<' ||
                           character == '>')
            flush_buffer!(style, script_level, scale)
            push!(runs, TypesetRun(" ", :roman, script_level, scale))
            push!(runs, TypesetRun(string(character), :roman, script_level, scale))
            push!(runs, TypesetRun(" ", :roman, script_level, scale))
            position = nextind(label, position)
            continue
        elseif is_math && (isdigit(character) || !isletter(character))
            # digits, punctuation and operators are upright in math; a letter (any case)
            # is a variable and stays italic, which is how a word about numbers is written
            flush_buffer!(style, script_level, scale)
            push!(runs, TypesetRun(string(character), :roman, script_level, scale))
            position = nextind(label, position)
            continue
        else
            print(buffer, character)
            position = nextind(label, position)
            continue
        end
    end
    flush_buffer!(style, script_level, scale)
    filter!(run -> !isempty(run.text), runs)
    return runs
end

# a script group is parsed on its own and then shrunk and shifted as a whole
function parse_script_group(body::AbstractString, style::Symbol, script_level::Int,
                            scale::Float64, is_math::Bool)
    isempty(body) && return TypesetRun[]
    runs_inner = parse_tex_label(is_math ? "\$" * body * "\$" : body)
    return [TypesetRun(run.text, run.style, script_level + run.script_level,
                       scale * run.scale) for run in runs_inner]
end

replace_thin_spaces(body::AbstractString) = replace(body, "\\," => " ")
unescape_underscores(body::AbstractString) = replace(body, "\\_" => "_")

"""The `font-style` of one run."""
choose_font_style(run::TypesetRun) = run.style === :italic ? "italic" : "normal"

"""
    estimate_glyph_width(character, style) -> Float64

The advance width of one glyph, in em, in the face the figure is set in. A glyph from
`TEX_SYMBOLS` lands in the last branch: the Greek letters and the math symbols are wide in
every face, so they take the widest of the estimates rather than a letter's.
"""
function estimate_glyph_width(character::Char, style::Symbol = :roman)
    style === :mono && return 0.60
    character == '\u2009' && return 0.167
    character == ' ' && return 0.26
    isdigit(character) && return 0.50
    character in ('.', '$', ',', ':', ';', '\'', '|', '!') && return 0.28
    character in "()[]{}/" && return 0.33
    character == '-' && return 0.33
    character in "+=<>~" && return 0.56
    isuppercase(character) && return 0.66
    islowercase(character) && return 0.50
    return 0.58                     # Greek, math symbols, anything else non-ASCII
end

"""
    estimate_text_width(label; size = 10.0) -> Float64

The width in px a typeset label occupies, from the same runs `render_tex_label` draws and a
per-glyph advance table. It is an estimate, not a measurement: the browser sets the final
glyphs, so the number is used for a box that must contain the text, never to place a glyph.
"""
function estimate_text_width(label::AbstractString; size::Real = 10.0,
                             italic_math::Bool = true)
    width_em = 0.0
    for run in parse_tex_label(label; italic_math = italic_math)
        # the italic face sets a touch narrow
        factor_advance = run.style === :italic ? 0.97 : 1.0
        for character in run.text
            width_em +=
                estimate_glyph_width(character, run.style) * run.scale * factor_advance
        end
    end
    return width_em * size
end

"""
    render_tex_label(label, x_pixel, y_pixel; size = 11.0, anchor = "middle",
                     color = (30,30,30), angle_rotation = nothing) ->
        String

One SVG `<text>` element for a typeset label: the runs become `<tspan>` children, scripts
are raised or lowered by 0.4 em and shrunk, and the text is anchored as a whole, so no
font metrics are needed to center or right-align it.
"""
function render_tex_label(label::AbstractString, x_pixel::Real, y_pixel::Real;
                          size::Real = 11.0, anchor::AbstractString = "middle",
                          color::NTuple{3,Int} = (30, 30, 30),
                          angle_rotation::Union{Nothing,Real} = nothing,
                          italic_math::Bool = true, weight::AbstractString = "normal")
    runs = parse_tex_label(label; italic_math = italic_math)
    isempty(runs) && return ""
    # single quotes inside the style attribute: a double quote would end the XML attribute
    style_attribute =
        "font-family:'$(PLOT_FONTS)';font-weight:$(weight);font-style:normal;" *
        "font-size:$(size)px"
    tspans = String[]
    # SVG's dy accumulates, so each run carries the change from the previous baseline
    compute_baseline_shift(script_level) =
        script_level > 0 ? -0.42 : script_level < 0 ? 0.22 : 0.0
    script_level_previous = 0
    for run in runs
        baseline_change = compute_baseline_shift(run.script_level) -
                          compute_baseline_shift(script_level_previous)
        script_level_previous = run.script_level
        baseline_attribute = abs(baseline_change) < 1e-9 ? "" :
                             " dy=\"$(round(baseline_change, digits = 3))em\""
        size_attribute = run.scale == 1.0 ? "" :
                         " font-size=\"$(round(size * run.scale, digits = 2))px\""
        font_style_attribute = run.style === :italic ? " font-style=\"italic\"" : ""
        font_family_attribute =
            run.style === :mono ? " font-family='$(PLOT_FONT_MONOSPACE)'" : ""
        push!(tspans,
              "<tspan$(baseline_attribute)$(size_attribute)" *
              "$(font_style_attribute)$(font_family_attribute)>" *
              escape_xml_text(run.text) * "</tspan>")
    end
    color_attribute = "fill=\"rgb($(color[1]),$(color[2]),$(color[3]))\""
    rotation_attribute = angle_rotation === nothing ?
        "" :
        " transform=\"rotate($(angle_rotation) $(round(x_pixel, digits = 2)) " *
        "$(round(y_pixel, digits = 2)))\""
    return "<text x=\"$(round(x_pixel, digits = 2))\" " *
           "y=\"$(round(y_pixel, digits = 2))\" style=\"$(style_attribute)\" " *
           "$(color_attribute) text-anchor=\"$(anchor)\"$(rotation_attribute)>" *
           join(tspans) * "</text>"
end

# ---------------------------------------------------------------------------
#  Canvas, axes, series
# ---------------------------------------------------------------------------

"""
A figure on its way to an SVG file: a width and height in px and the elements drawn so far.
"""
mutable struct Figure
    width::Float64
    height::Float64
    elements::Vector{String}
    definitions::Vector{String}
    clip_paths_number::Int
end

"""    figure(; width = 820, height = 460) -> Figure

An empty canvas. All lengths inside are px at this size; the SVG scales, so the numbers
set the aspect ratio and the type size relative to it.
"""
figure(; width::Real = 820, height::Real = 460) =
    Figure(Float64(width), Float64(height), String[], String[], 0)

"""One drawn series: its name, its stroke, and where it went, so the legend can avoid it."""
struct PlotSeries
    label::String
    color::NTuple{3,Int}
    dash_pattern::Vector{Float64}
    has_markers::Bool
    pixel_points::Vector{Tuple{Float64,Float64}}   # px positions, thinned to a few hundred
end

"""
One label already placed in the panel, as a px rectangle the legend has to keep clear of.
"""
const LabelBox = NTuple{4,Float64}           # left, top, right, bottom

"""A panel: a pixel box, the two scales and the series drawn in it."""
mutable struct Axis
    figure::Figure
    left::Float64  # px from the left edge
    top::Float64   # px from the top edge
    width::Float64
    height::Float64
    x_limits::NTuple{2,Float64}
    y_limits::NTuple{2,Float64}
    x_scale::Symbol
    y_scale::Symbol
    series::Vector{PlotSeries}
    label_boxes::Vector{LabelBox}
    # arrow shafts, which a legend must not sit on
    arrow_points::Vector{Tuple{Float64,Float64}}
    clip_path_name::String
end

"""    axis!(figure, left, bottom, width, height; x_limits, y_limits, x_scale = :linear,
            y_scale = :linear, x_label = "", y_label = "", title = "",
            x_ticks = :auto, y_ticks = :auto, show_grid = true) -> Axis

Add a panel at the fractions `left`, `bottom`, `width`, `height` of the canvas, draw its
frame, ticks and labels, and return it for `lines!`, `scatter!` and `legend!`.
"""
function axis!(figure::Figure, left::Real, bottom::Real, width::Real, height::Real;
               x_limits::Tuple{Real,Real}, y_limits::Tuple{Real,Real},
               x_scale::Symbol = :linear, y_scale::Symbol = :linear,
               x_label::AbstractString = "", y_label::AbstractString = "",
               title::AbstractString = "",
               x_ticks = :auto, y_ticks = :auto, show_grid::Bool = true,
               tick_label_size::Real = 11.0, label_size::Real = 12.5,
               title_size::Real = 13.0)
    x_scale in (:linear, :log) || throw(ArgumentError("x_scale must be :linear or :log"))
    y_scale in (:linear, :log) || throw(ArgumentError("y_scale must be :linear or :log"))
    width > 0 && height > 0 ||
        throw(ArgumentError("an axis needs a positive width and height"))

    left_pixels = left * figure.width
    top_pixels = (1 - bottom - height) * figure.height
    width_pixels = width * figure.width
    height_pixels = height * figure.height
    figure.clip_paths_number += 1
    clip_path_name = "clip$(figure.clip_paths_number)"
    push!(figure.definitions,
          "<clipPath id=\"$(clip_path_name)\"><rect " *
          "x=\"$(round(left_pixels, digits = 2))\" " *
          "y=\"$(round(top_pixels, digits = 2))\" " *
          "width=\"$(round(width_pixels, digits = 2))\" " *
          "height=\"$(round(height_pixels, digits = 2))\"/></clipPath>")
    axis = Axis(figure, left_pixels, top_pixels, width_pixels, height_pixels,
                (Float64(x_limits[1]), Float64(x_limits[2])),
                (Float64(y_limits[1]), Float64(y_limits[2])), x_scale, y_scale,
                PlotSeries[], LabelBox[], Tuple{Float64,Float64}[], clip_path_name)

    x_start, x_end = x_scale === :log ? log10.(x_limits) :
                     (Float64(x_limits[1]), Float64(x_limits[2]))
    y_start, y_end = y_scale === :log ? log10.(y_limits) :
                     (Float64(y_limits[1]), Float64(y_limits[2]))

    # panel background and frame
    push!(figure.elements,
          "<rect x=\"$(format_number(left_pixels))\" y=\"$(format_number(top_pixels))\" " *
          "width=\"$(format_number(width_pixels))\" " *
          "height=\"$(format_number(height_pixels))\" fill=\"rgb(252,252,250)\"/>")

    # ticks
    x_tick_values = x_ticks === :auto ? choose_ticks(x_scale, axis.x_limits, 6) :
                    collect(x_ticks)
    y_tick_values = y_ticks === :auto ? choose_ticks(y_scale, axis.y_limits, 6) :
                    collect(y_ticks)
    for tick_value in x_tick_values
        x_pixel = compute_pixel_x(axis, tick_value)
        (x_pixel < left_pixels - 0.5 || x_pixel > left_pixels + width_pixels + 0.5) &&
            continue
        push!(figure.elements,
              "<line x1=\"$(format_number(x_pixel))\" " *
              "y1=\"$(format_number(top_pixels + height_pixels))\" " *
              "x2=\"$(format_number(x_pixel))\" " *
              "y2=\"$(format_number(top_pixels + height_pixels + 4))\" " *
              "stroke=\"rgb(60,60,60)\" stroke-width=\"0.8\"/>")
        if show_grid && tick_value != first(x_tick_values)
            push!(figure.elements,
                  "<line x1=\"$(format_number(x_pixel))\" " *
                  "y1=\"$(format_number(top_pixels))\" x2=\"$(format_number(x_pixel))\" " *
                  "y2=\"$(format_number(top_pixels + height_pixels))\" " *
                  "stroke=\"rgb(225,225,220)\" stroke-width=\"0.7\"/>")
        end
        push!(figure.elements, render_tex_label(format_tick_label(tick_value, x_scale),
                                                x_pixel, top_pixels + height_pixels + 15;
                                                size = tick_label_size, anchor = "middle"))
    end
    for tick_value in y_tick_values
        y_pixel = compute_pixel_y(axis, tick_value)
        (y_pixel < top_pixels - 0.5 || y_pixel > top_pixels + height_pixels + 0.5) &&
            continue
        push!(figure.elements,
              "<line x1=\"$(format_number(left_pixels - 4))\" " *
              "y1=\"$(format_number(y_pixel))\" x2=\"$(format_number(left_pixels))\" " *
              "y2=\"$(format_number(y_pixel))\" stroke=\"rgb(60,60,60)\" " *
              "stroke-width=\"0.8\"/>")
        if show_grid && tick_value != first(y_tick_values)
            push!(figure.elements,
                  "<line x1=\"$(format_number(left_pixels))\" " *
                  "y1=\"$(format_number(y_pixel))\" " *
                  "x2=\"$(format_number(left_pixels + width_pixels))\" " *
                  "y2=\"$(format_number(y_pixel))\" stroke=\"rgb(225,225,220)\" " *
                  "stroke-width=\"0.7\"/>")
        end
        push!(figure.elements,
              render_tex_label(format_tick_label(tick_value, y_scale), left_pixels - 6,
                               y_pixel + 3.5; size = tick_label_size, anchor = "end"))
    end
    push!(figure.elements,
          "<rect x=\"$(format_number(left_pixels))\" y=\"$(format_number(top_pixels))\" " *
          "width=\"$(format_number(width_pixels))\" " *
          "height=\"$(format_number(height_pixels))\" fill=\"none\" " *
          "stroke=\"rgb(60,60,60)\" stroke-width=\"1\"/>")

    # labels
    isempty(x_label) ||
        push!(figure.elements, render_tex_label(x_label, left_pixels + width_pixels / 2,
                                                top_pixels + height_pixels + 33;
                                                size = label_size, anchor = "middle"))
    # the label sits just left of its own panel, so a two-panel figure gets two labels
    isempty(y_label) ||
        push!(figure.elements,
              render_tex_label(y_label, max(14.0, left_pixels - 46),
                               top_pixels + height_pixels / 2; size = label_size,
                               anchor = "middle", angle_rotation = -90))
    isempty(title) ||
        push!(figure.elements,
              render_tex_label(title, left_pixels + width_pixels / 2, top_pixels - 8;
                               size = title_size, anchor = "middle"))
    return axis
end

format_number(value::Real) = string(round(Float64(value), digits = 2))

compute_pixel_x(axis::Axis, x_value::Real) =
    axis.left + (compute_axis_fraction(axis, :x, Float64(x_value))) * axis.width
compute_pixel_y(axis::Axis, y_value::Real) =
    axis.top + (1 - compute_axis_fraction(axis, :y, Float64(y_value))) * axis.height

function compute_axis_fraction(axis::Axis, direction::Symbol, value::Float64)
    limits = direction === :x ? axis.x_limits : axis.y_limits
    scale = direction === :x ? axis.x_scale : axis.y_scale
    value_start, value_end = scale === :log ? (log10(limits[1]), log10(limits[2])) : limits
    value_scaled = scale === :log ? log10(value) : value
    return (value_scaled - value_start) / (value_end - value_start)
end

"""Ticks for one axis: 1-2-5 steps on a linear scale, whole decades on a log scale."""
function choose_ticks(scale::Symbol, limits::NTuple{2,Float64}, ticks_number::Int)
    limit_lower, limit_upper = limits
    limit_upper > limit_lower ||
        throw(ArgumentError("an axis limit must increase (got $(limits))"))
    if scale === :log
        limit_lower > 0 && limit_upper > 0 ||
            throw(ArgumentError("a log axis needs positive limits (got $(limits))"))
        # the epsilon keeps an exact power of ten from gaining a decade
        decade_first = ceil(Int, log10(limit_lower) - 1e-9)
        decade_last = floor(Int, log10(limit_upper) + 1e-9)
        ticks = Float64[10.0^decade for decade in decade_first:decade_last]
        if length(ticks) == 2                      # a narrow span: years 2 and 5 inside it
            ticks_between = [multiple * 10.0^decade_first
                             for multiple in (2, 5)
                             if limit_lower <= multiple * 10.0^decade_first <= limit_upper]
            append!(ticks, ticks_between)
            sort!(ticks)
        end
        return ticks
    end
    span = limit_upper - limit_lower
    step_raw = span / ticks_number
    magnitude = 10.0^floor(log10(step_raw))
    tick_step = magnitude
    for multiple in (1.0, 2.0, 2.5, 5.0, 10.0)
        if step_raw <= multiple * magnitude
            tick_step = multiple * magnitude
            break
        end
    end
    tick_first = ceil(limit_lower / tick_step - 1e-9) * tick_step
    return collect(tick_first:tick_step:limit_upper)
end

"""The typeset label of one tick value."""
function format_tick_label(value::Float64, scale::Symbol)
    scale === :log && return format_log_tick_label(value)
    return format_decimal_label(value)
end

function format_log_tick_label(value::Float64)
    exponent = log10(value)
    if abs(exponent - round(exponent)) < 1e-9
        return "\$10^{$(round(Int, exponent))}\$"
    end
    mantissa = value / 10.0^floor(exponent)
    return "\$$(round(mantissa, digits = 2))\\times10^{$(floor(Int, exponent))}\$"
end

function format_decimal_label(value::Float64)
    value_absolute = abs(value)
    if value == 0
        return "0"
    elseif value_absolute >= 1e4 || value_absolute < 1e-3
        exponent = floor(Int, log10(value_absolute))
        mantissa = value / 10.0^exponent
        mantissa ≈ round(mantissa, digits = 2) && (mantissa = round(mantissa, digits = 2))
        return "\$$(mantissa)\\times10^{$(exponent)}\$"
    else
        text = @sprintf("%.10g", value)
        return text
    end
end

"""
    lines!(axis, x_values, y_values; color = :blue, width = 1.6, dash_pattern = [],
           label = "") ->
        Axis

Draw one polyline in the panel's data coordinates.
"""
function lines!(axis::Axis, x_values, y_values; color = :blue, width::Real = 1.6,
                dash_pattern = Float64[], label::AbstractString = "",
                has_markers::Bool = false, marker_size::Real = 2.6)
    # a log axis cannot place a zero or a negative value, and one non-finite point makes
    # the whole SVG points attribute invalid, so the line is drawn as the runs of finite
    # points it contains
    segments = Vector{Vector{Tuple{Float64,Float64}}}()
    segment_current = Tuple{Float64,Float64}[]
    for (x_value, y_value) in zip(x_values, y_values)
        x_fraction = compute_axis_fraction(axis, :x, Float64(x_value))
        y_fraction = compute_axis_fraction(axis, :y, Float64(y_value))
        if isfinite(x_fraction) && isfinite(y_fraction)
            push!(segment_current, (x_fraction, y_fraction))
        elseif !isempty(segment_current)
            push!(segments, segment_current)
            segment_current = Tuple{Float64,Float64}[]
        end
    end
    isempty(segment_current) || push!(segments, segment_current)
    isempty(segments) && return axis
    color_rgb = PLOT_COLORS[color]
    dash_attribute = isempty(dash_pattern) ? "" :
                     " stroke-dasharray=\"" * join(format_number.(dash_pattern), ",") * "\""
    for segment in segments
        length(segment) < 2 && continue
        points_attribute = join(
            ("$(format_number(axis.left + x_fraction * axis.width)) " *
             "$(format_number(axis.top + (1 - y_fraction) * axis.height))"
             for (x_fraction, y_fraction) in segment),
            " ")
        push!(axis.figure.elements,
              "<polyline clip-path=\"url(#$(axis.clip_path_name))\" " *
              "points=\"$(points_attribute)\" fill=\"none\" " *
              "stroke=\"rgb($(color_rgb[1]),$(color_rgb[2]),$(color_rgb[3]))\" " *
              "stroke-width=\"$(width)\" " *
              "stroke-linejoin=\"round\" stroke-linecap=\"round\"$(dash_attribute)/>")
    end
    if has_markers
        for segment in segments, (x_fraction, y_fraction) in segment
            push!(axis.figure.elements,
                  "<circle clip-path=\"url(#$(axis.clip_path_name))\" " *
                  "cx=\"$(format_number(axis.left + x_fraction * axis.width))\" " *
                  "cy=\"$(format_number(axis.top + (1 - y_fraction) * axis.height))\" " *
                  "r=\"$(marker_size)\" " *
                  "fill=\"rgb($(color_rgb[1]),$(color_rgb[2]),$(color_rgb[3]))\"/>")
        end
    end
    push!(axis.series, PlotSeries(String(label), color_rgb, dash_pattern, has_markers,
                                  thin_points(axis, segments)))
    return axis
end

"""
    thin_points(axis, segments) -> Vector{Tuple{Float64,Float64}}

The px positions of one drawn series, so `legend!` can ask which part of the panel the ink
actually fills. A long trace is sampled on a stride, but a shallow one keeps every point: a
smooth stretch drawn with one sample per ten would let a legend sit on it.
"""
function thin_points(axis::Axis, segments)
    points = Tuple{Float64,Float64}[]
    points_number = sum(length, segments; init = 0)
    stride = max(1, points_number ÷ 8000)
    index_point = 0
    for segment in segments, (x_fraction, y_fraction) in segment
        index_point += 1
        index_point % stride == 0 || continue
        push!(points, (axis.left + x_fraction * axis.width,
                       axis.top + (1 - y_fraction) * axis.height))
    end
    return points
end

"""    scatter!(axis, x_values, y_values; color = :orange, size = 2.8, label = "") -> Axis

Draw filled circles at the data points.
"""
function scatter!(axis::Axis, x_values, y_values; color = :orange, size::Real = 2.8,
                  label::AbstractString = "")
    color_rgb = PLOT_COLORS[color]
    points = Tuple{Float64,Float64}[]
    for (x_value, y_value) in zip(x_values, y_values)
        (isnan(x_value) || isnan(y_value)) && continue
        x_pixel = axis.left + compute_axis_fraction(axis, :x, Float64(x_value)) * axis.width
        y_pixel =
            axis.top + (1 - compute_axis_fraction(axis, :y, Float64(y_value))) * axis.height
        push!(axis.figure.elements,
              "<circle clip-path=\"url(#$(axis.clip_path_name))\" " *
              "cx=\"$(format_number(x_pixel))\" cy=\"$(format_number(y_pixel))\" " *
              "r=\"$(size)\" " *
              "fill=\"rgb($(color_rgb[1]),$(color_rgb[2]),$(color_rgb[3]))\"/>")
        push!(points, (x_pixel, y_pixel))
    end
    isempty(points) ||
        push!(axis.series, PlotSeries(String(label), color_rgb, Float64[], true, points))
    return axis
end

"""
    band!(axis; limit_lower, limit_upper, color = :orange, opacity = 0.18) -> Axis

Shade the horizontal band between `limit_lower` and `limit_upper` across the panel, for a
tolerance or a stopping band.
"""
function band!(axis::Axis; limit_lower::Real, limit_upper::Real, color = :orange,
               opacity::Real = 0.18)
    fraction_lower = compute_axis_fraction(axis, :y, Float64(min(limit_lower, limit_upper)))
    fraction_upper = compute_axis_fraction(axis, :y, Float64(max(limit_lower, limit_upper)))
    isfinite(fraction_lower) && isfinite(fraction_upper) || return axis
    top_pixels = axis.top + (1 - fraction_upper) * axis.height
    height_pixels = (fraction_upper - fraction_lower) * axis.height
    color_rgb = PLOT_COLORS[color]
    push!(axis.figure.elements,
          "<rect clip-path=\"url(#$(axis.clip_path_name))\" " *
          "x=\"$(format_number(axis.left))\" y=\"$(format_number(top_pixels))\" " *
          "width=\"$(format_number(axis.width))\" " *
          "height=\"$(format_number(height_pixels))\" " *
          "fill=\"rgb($(color_rgb[1]),$(color_rgb[2]),$(color_rgb[3]))\" " *
          "fill-opacity=\"$(opacity)\"/>")
    return axis
end

"""
    text!(axis, x_value, y_value, label; color = :black, size = 10.5, anchor = "start",
          x_offset = 0, y_offset = 0) -> Axis

Place a typeset label at a data-space point, nudged by `x_offset` and `y_offset` px. The
nudge is what puts a label clear of the line it names without moving the point it is placed
at.
"""
function text!(axis::Axis, x_value::Real, y_value::Real, label::AbstractString;
               color = :black, size::Real = 10.5, anchor::AbstractString = "start",
               x_offset::Real = 0.0, y_offset::Real = 0.0, italic_math::Bool = true)
    x_pixel = axis.left + compute_axis_fraction(axis, :x, Float64(x_value)) * axis.width +
              x_offset
    y_pixel = axis.top +
              (1 - compute_axis_fraction(axis, :y, Float64(y_value))) * axis.height +
              y_offset
    push!(axis.figure.elements,
          render_tex_label(label, x_pixel, y_pixel; size = size, anchor = anchor,
                           color = PLOT_COLORS[color], italic_math = italic_math))
    push!(axis.label_boxes, compute_label_box(x_pixel, y_pixel, label, size, anchor))
    return axis
end

"""
    compute_label_box(x_pixel, y_pixel, label, size, anchor) -> LabelBox

The px rectangle a label occupies, from its anchor and the same width estimate the legend
uses. The legend keeps its box clear of these, so a callout and the key cannot fight.
"""
function compute_label_box(x_pixel::Real, y_pixel::Real, label::AbstractString, size::Real,
                           anchor::AbstractString)
    width = estimate_text_width(label; size = size)
    left = anchor == "middle" ? x_pixel - width / 2 :
           anchor == "end" ? x_pixel - width : Float64(x_pixel)
    return (left, Float64(y_pixel) - Float64(size) * 0.78, left + width,
            Float64(y_pixel) + Float64(size) * 0.28)
end

"""
    arrow!(axis, point_start, point_end; color = :black, width = 1.1, head_length = 7.0,
           label = "", size = 9.5, x_offset = 0, y_offset = 0, anchor = "start") ->
        Axis

Draw an arrow from the data point `point_start` to the data point `point_end`, its head at
`point_end`, and optionally set a typeset `label` at the head, nudged by `x_offset` and
`y_offset` px. It is the callout that turns a curve into a sentence: the label says what the
reader is looking at, and the arrow says where.
"""
function arrow!(axis::Axis, point_start::Tuple{Real,Real}, point_end::Tuple{Real,Real};
                color = :black, width::Real = 1.1, head_length::Real = 7.0,
                label::AbstractString = "", size::Real = 9.5, x_offset::Real = 0.0,
                y_offset::Real = 0.0, anchor::AbstractString = "start",
                label_color = nothing)
    x_start =
        axis.left + compute_axis_fraction(axis, :x, Float64(point_start[1])) * axis.width
    y_start = axis.top +
              (1 - compute_axis_fraction(axis, :y, Float64(point_start[2]))) * axis.height
    x_end = axis.left + compute_axis_fraction(axis, :x, Float64(point_end[1])) * axis.width
    y_end = axis.top +
            (1 - compute_axis_fraction(axis, :y, Float64(point_end[2]))) * axis.height
    (isfinite(x_start) && isfinite(y_start) && isfinite(x_end) && isfinite(y_end)) ||
        return axis
    color_rgb = PLOT_COLORS[color]
    x_direction, y_direction = x_end - x_start, y_end - y_start
    length_arrow = hypot(x_direction, y_direction)
    length_arrow < 1e-6 && return axis
    x_direction, y_direction = x_direction / length_arrow, y_direction / length_arrow
    # the shaft stops short of the tip, so the line does not show through the head
    length_shaft = max(length_arrow - head_length * 0.85, 0.0)
    push!(axis.figure.elements,
          "<line x1=\"$(format_number(x_start))\" y1=\"$(format_number(y_start))\" " *
          "x2=\"$(format_number(x_start + x_direction * length_shaft))\" " *
          "y2=\"$(format_number(y_start + y_direction * length_shaft))\" " *
          "stroke=\"rgb($(color_rgb[1]),$(color_rgb[2]),$(color_rgb[3]))\" " *
          "stroke-width=\"$(width)\" " *
          "stroke-linecap=\"round\"/>")
    # the shaft is an obstacle too: a key on top of a callout arrow hides the very thing the
    # arrow was drawn to point at
    marks_number = max(2, round(Int, length_arrow / 18))
    for index_mark in 1:marks_number
        fraction_along = (index_mark - 1) / (marks_number - 1)
        push!(axis.arrow_points, (x_start + (x_end - x_start) * fraction_along,
                                  y_start + (y_end - y_start) * fraction_along))
    end
    # half width of the head, at its base
    head_half_width = head_length * 0.42
    x_head_base, y_head_base = x_end - x_direction * head_length,
                               y_end - y_direction * head_length
    push!(axis.figure.elements,
          "<polygon points=\"$(format_number(x_end)) $(format_number(y_end)) " *
          "$(format_number(x_head_base - y_direction * head_half_width)) " *
          "$(format_number(y_head_base + x_direction * head_half_width)) " *
          "$(format_number(x_head_base + y_direction * head_half_width)) " *
          "$(format_number(y_head_base - x_direction * head_half_width))\" " *
          "fill=\"rgb($(color_rgb[1]),$(color_rgb[2]),$(color_rgb[3]))\"/>")
    if !isempty(label)
        push!(axis.figure.elements,
              render_tex_label(
                  label, x_end + x_offset, y_end + y_offset; size = size, anchor = anchor,
                  color = PLOT_COLORS[label_color === nothing ? color : label_color]))
        push!(axis.label_boxes,
              compute_label_box(x_end + x_offset, y_end + y_offset, label, size, anchor))
    end
    return axis
end

"""
    threshold!(axis, y_value; color = :orange, width = 1.2, dash_pattern = [6.0, 4.0],
               label = "", note = "", note_side = :above, size = 9.5) ->
        Axis

Draw the horizontal reference line at `y_value` across the whole panel, and say what it is
twice over: `label` names it in the legend with its own dash pattern, and `note` sets a
short phrase at the line's right end, `note_side = :above` (or `:below`) the stroke. A
dashed line with no name is a reader's question, so a threshold carries both.
"""
function threshold!(axis::Axis, y_value::Real; color = :orange, width::Real = 1.2,
                    dash_pattern = [6.0, 4.0], label::AbstractString = "",
                    note::AbstractString = "", note_side::Symbol = :above,
                    note_position::Real = 0.98, size::Real = 9.5, note_size::Real = 9.5)
    y_level = Float64(y_value)
    lines!(axis, axis.x_limits, (y_level, y_level); color = color, width = width,
           dash_pattern = dash_pattern, label = label)
    if !isempty(note)
        y_offset = note_side === :below ? note_size * 1.15 : -note_size * 0.42
        x_start, x_end = axis.x_limits
        x_value =
            Float64(x_start) + Float64(note_position) * (Float64(x_end) - Float64(x_start))
        is_on_right = note_position > 0.5
        text!(axis, x_value, y_level, note; color = color, size = note_size,
              anchor = is_on_right ? "end" : "start", x_offset = is_on_right ? -6.0 : 6.0,
              y_offset = y_offset, italic_math = false)
    end
    return axis
end

"""
    find_emptiest_position(axis, box_width, box_height, horizontal, vertical) ->
        (x_left, y_top)

The top-left px position where a box of this size covers the least of what is already drawn.
It scans a grid across the panel and scores each position with `count_ink_under_box`; when
two positions are equally clear the nearer one to the `anchor` corner wins, so an empty
panel keeps its legend where the page expects it.
"""
function find_emptiest_position(axis::Axis, box_width::Real, box_height::Real,
                                horizontal::AbstractString, vertical::AbstractString)
    left_edge = axis.left + 6
    top_edge = axis.top + 6
    x_max = max(left_edge, axis.left + axis.width - 6 - box_width)
    y_max = max(top_edge, axis.top + axis.height - 6 - box_height)
    corner = (horizontal == "west" ? left_edge : x_max,
              vertical == "south" ? y_max : top_edge)
    best = (Inf, -Inf, Inf, corner[1], corner[2])
    grid_steps_number = 24
    for index_x in 0:grid_steps_number, index_y in 0:grid_steps_number
        x_left = left_edge + (x_max - left_edge) * index_x / grid_steps_number
        y_top = top_edge + (y_max - top_edge) * index_y / grid_steps_number
        score = count_ink_under_box(axis, x_left, y_top, box_width, box_height)
        if score > best[1] + 1e-9
            continue
        end
        # Among positions that cover nothing, the widest berth wins: a key in the middle of
        # the largest empty area reads as deliberate where one hugging a curve reads as a
        # mistake.
        clearance = compute_clearance_pixels(axis, x_left, y_top, box_width, box_height)
        distance = abs(x_left - corner[1]) + abs(y_top - corner[2])
        is_better = score < best[1] - 1e-9 ||
                    (abs(score - best[1]) <= 1e-9 &&
                     (clearance > best[2] + 1.0 ||
                      (abs(clearance - best[2]) <= 1.0 && distance < best[3])))
        is_better && (best = (score, clearance, distance, x_left, y_top))
    end
    return (best[4], best[5])
end

"""
    compute_clearance_pixels(axis, x_left, y_top, box_width, box_height) -> Float64

The distance in px from a box at this position to the nearest drawn sample, capped at 400 so
one absurdly empty corner cannot outvote a genuinely central gap. A position that covers
nothing is still better when it sits far from the ink, and this is the number that says so.
"""
function compute_clearance_pixels(axis::Axis, x_left::Real, y_top::Real, box_width::Real,
                                  box_height::Real)
    x_right = x_left + box_width
    y_bottom = y_top + box_height
    clearance = 400.0
    for series in axis.series, (x_pixel, y_pixel) in series.pixel_points
        x_gap = max(x_left - x_pixel, 0.0, x_pixel - x_right)
        y_gap = max(y_top - y_pixel, 0.0, y_pixel - y_bottom)
        distance = hypot(x_gap, y_gap)
        distance < clearance && (clearance = distance)
    end
    return clearance
end

"""
    count_ink_under_box(axis, x_left, y_top, box_width, box_height) -> Int

How much of the panel a box at this position would hide: one point per series sample under
it, and a heavy penalty per label it would cover, so the key never lands on a callout.
"""
function count_ink_under_box(axis::Axis, x_left::Real, y_top::Real, box_width::Real,
                             box_height::Real, margin::Real = 6.0)
    # the margin is a gap, not a fence: a line that merely touches the edge of the box still
    # reads as a line going behind the key, so the score keeps a few px clear of it
    x_right = x_left + box_width
    y_bottom = y_top + box_height
    x_left, y_top, x_right, y_bottom = x_left - margin, y_top - margin, x_right + margin,
                                       y_bottom + margin
    points_number_covered = 0
    for series in axis.series
        for (x_pixel, y_pixel) in series.pixel_points
            (x_left <= x_pixel <= x_right && y_top <= y_pixel <= y_bottom) &&
                (points_number_covered += 1)
        end
    end
    labels_number_covered = 0
    for (label_left, label_top, label_right, label_bottom) in axis.label_boxes
        (label_right <= x_left || label_left >= x_right || label_bottom <= y_top ||
            label_top >= y_bottom) &&
        continue
        labels_number_covered += 1
    end
    # one arrow mark outweighs a crowd of samples: a curve behind the key is a nuisance, an
    # arrow behind it is a broken promise
    marks_number_covered = 0
    for (x_pixel, y_pixel) in axis.arrow_points
        (x_left <= x_pixel <= x_right && y_top <= y_pixel <= y_bottom) &&
            (marks_number_covered += 1)
    end
    return points_number_covered + 400 * labels_number_covered + 300 * marks_number_covered
end

"""
    legend!(axis; anchor = "north east", size = 10.0, position = nothing) -> Axis

Name every labeled series of this panel, in a box sized to the labels themselves: the width
comes from `estimate_text_width` of the longest entry, so a long name or a `\\mathtt`
identifier grows the box instead of running out of it.

With no `position`, the box goes where the panel is emptiest. A legend is a key, not part of
the data, so it must not sit on a curve — the corner a script would guess is usually the
corner where every trace starts. `legend!` therefore scores a grid of positions against the
points each series left behind (`PlotSeries.points`) and the labels already placed
(`Axis.labels`), and takes the clearest one; ties go to the `anchor` corner, which is
`"north east"` unless the script asks otherwise.
"""
function legend!(axis::Axis; anchor::AbstractString = "north east", size::Real = 10.0,
                 inside::Bool = true, position::Union{Nothing,Tuple{Real,Real}} = nothing)
    entries = [(series.label, series.color, series.dash_pattern)
               for series in axis.series if !isempty(series.label)]
    isempty(entries) && return axis
    anchor_words = split(anchor)
    vertical = isempty(anchor_words) ? "north" : anchor_words[1]
    horizontal = length(anchor_words) < 2 ? "east" : anchor_words[end]
    padding = 6.0
    line_width = 18.0
    text_width = maximum(estimate_text_width(entry[1]; size = size) for entry in entries)
    # the estimate runs a little short
    box_width = line_width + 5 + text_width + 2 * padding + 8
    box_height = length(entries) * (size * 1.5) + 2 * padding - 3
    if position === nothing
        x_left, y_top = find_emptiest_position(axis, box_width, box_height, horizontal,
                                               vertical)
    else
        # an explicit corner, as fractions of the panel from its left and its top: a script
        # that knows something the score cannot (a band, a marker) pins the box there
        # instead
        x_left = axis.left + Float64(position[1]) * axis.width
        y_top = axis.top + Float64(position[2]) * axis.height
    end
    axis.figure.elements = filter(entry -> !occursin("legend-box", entry),
                                  axis.figure.elements)
    push!(axis.figure.elements,
          "<rect class=\"legend-box\" x=\"$(format_number(x_left))\" " *
          "y=\"$(format_number(y_top))\" width=\"$(format_number(box_width))\" " *
          "height=\"$(format_number(box_height))\" fill=\"rgb(252,252,250)\" " *
          "fill-opacity=\"0.92\" " *
          "stroke=\"rgb(210,210,205)\" stroke-width=\"0.6\"/>")
    for (index_entry, (label, color_rgb, dash_pattern)) in enumerate(entries)
        y_center = y_top + padding + (index_entry - 0.5) * size * 1.5
        dash_attribute = isempty(dash_pattern) ? "" :
                         " stroke-dasharray=\"" * join(format_number.(dash_pattern), ",") *
                         "\""
        push!(axis.figure.elements,
              "<line x1=\"$(format_number(x_left + padding))\" " *
              "y1=\"$(format_number(y_center))\" " *
              "x2=\"$(format_number(x_left + padding + line_width))\" " *
              "y2=\"$(format_number(y_center))\" " *
              "stroke=\"rgb($(color_rgb[1]),$(color_rgb[2]),$(color_rgb[3]))\" " *
              "stroke-width=\"1.8\"$(dash_attribute)/>")
        push!(axis.figure.elements,
              render_tex_label(label, x_left + padding + line_width + 5,
                               y_center + size * 0.35; size = size, anchor = "start"))
    end
    return axis
end

"""    save(figure, path) -> path

Write the figure as SVG.
"""
function save(figure::Figure, path::AbstractString)
    directory = dirname(path)
    isempty(directory) || isdir(directory) || mkpath(directory)
    open(path, "w") do io
        println(io, "<?xml version=\"1.0\" encoding=\"UTF-8\"?>")
        println(io,
                "<svg xmlns=\"http://www.w3.org/2000/svg\" " *
                "width=\"$(format_number(figure.width))\" " *
                "height=\"$(format_number(figure.height))\" " *
                "viewBox=\"0 0 $(format_number(figure.width)) " *
                "$(format_number(figure.height))\">")
        println(io, "<rect width=\"100%\" height=\"100%\" fill=\"rgb(255,255,255)\"/>")
        if !isempty(figure.definitions)
            println(io, "<defs>")
            for definition in figure.definitions
                println(io, definition)
            end
            println(io, "</defs>")
        end
        for element in figure.elements
            println(io, element)
        end
        println(io, "</svg>")
    end
    return path
end
