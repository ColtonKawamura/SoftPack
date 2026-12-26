# docs/src/pack/options/law_contact/*.svg — the two contact laws against overlap.
#
# One figure satisfies three pages: the contact index draws both laws, and the Hookean and
# Hertzian pages draw their own law in color with the other in gray.
#
#   julia --project=. docs/figures/runs/contact_laws.jl
#   julia --project=. docs/figures/fig_contact_laws.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack
import SoftPack: figure, axis!, lines!, text!, arrow!, legend!, save
data = read_table(joinpath(DATA_ROOT, "contact_laws.csv"))

function draw_contact_figure(curves, name)
    plot_figure = figure(width = 700, height = 430)
    plot_axis = axis!(plot_figure, 0.14, 0.15, 0.835, 0.79;
                      x_limits = (0.0, maximum(data.overlap)),
                      y_limits = (0.0, maximum(data.force_hookean) * 1.05),
                      x_label = raw"$\delta\,/\,d$", y_label = raw"$F\,/\,(k\,d)$")
    for (column_name, color, label) in curves
        lines!(plot_axis, data.overlap, getproperty(data, column_name); color = color,
               width = 1.6, label = label)
    end
    # The point is the exponent, so each law is named at the curve with it: the force is
    # linear in the overlap for a spring, and grows as delta^(3/2) for the elastic contact.
    arrow!(plot_axis, (0.030, 0.040), (0.022, 0.021); color = :black)
    text!(plot_axis, 0.031, 0.0415, raw"linear: $F \propto \delta$"; size = 9.5)
    arrow!(plot_axis, (0.012, 0.018), (0.030, 0.0018); color = :black)
    text!(plot_axis, 0.0115, 0.019, raw"Hertzian: $F \propto \delta^{3/2}$"; size = 9.5)
    legend!(plot_axis; anchor = "north west")
    save(plot_figure, build_path_figure("pack/options/law_contact/" * name))
    println("wrote ", build_path_figure("pack/options/law_contact/" * name))
end

draw_contact_figure([(:force_hookean, :blue, "Hookean"),
                     (:force_hertzian, :orange, "Hertzian")],
                    "contact-laws.svg")
draw_contact_figure([(:force_hertzian, :gray, "Hertzian"),
                     (:force_hookean, :blue, "Hookean")],
                    "hookean.svg")
draw_contact_figure([(:force_hookean, :gray, "Hookean"),
                     (:force_hertzian, :orange, "Hertzian")],
                    "hertzian.svg")
