# docs/src/pack/options/contact/*.svg — the two contact laws against overlap.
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

function contact_figure(order, name)
    fig = figure(width = 700, height = 430)
    ax = axis!(fig, 0.14, 0.15, 0.835, 0.79;
               xlim = (0.0, maximum(data.overlap)), ylim = (0.0, maximum(data.hookean) * 1.05),
               xlabel = raw"$\delta\,/\,d$", ylabel = raw"$F\,/\,(k\,d)$")
    for (column, color, label) in order
        lines!(ax, data.overlap, getproperty(data, column); color = color, width = 1.6,
               label = label)
    end
    # The point is the exponent, so each law is named at the curve with it: the force is
    # linear in the overlap for a spring, and grows as delta^(3/2) for the elastic contact.
    arrow!(ax, (0.030, 0.040), (0.022, 0.021); color = :black)
    text!(ax, 0.031, 0.0415, raw"linear: $F \propto \delta$"; size = 9.5)
    arrow!(ax, (0.012, 0.018), (0.030, 0.0018); color = :black)
    text!(ax, 0.0115, 0.019, raw"Hertzian: $F \propto \delta^{3/2}$"; size = 9.5)
    legend!(ax; anchor = "north west")
    save(fig, figure_path("pack/options/contact/" * name))
    println("wrote ", figure_path("pack/options/contact/" * name))
end

contact_figure([(:hookean, :blue, "Hookean"), (:hertzian, :orange, "Hertzian")],
               "contact-laws.svg")
contact_figure([(:hertzian, :gray, "Hertzian"), (:hookean, :blue, "Hookean")],
               "hookean.svg")
contact_figure([(:hookean, :gray, "Hookean"), (:hertzian, :orange, "Hertzian")],
               "hertzian.svg")
