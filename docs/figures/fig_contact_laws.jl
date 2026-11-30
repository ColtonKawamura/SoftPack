# docs/src/pack/options/contact/*.svg — the two contact laws against overlap.
#
# One figure satisfies three pages: the contact index draws both laws, and the Hookean and
# Hertzian pages draw their own law in color with the other in gray.
#
#   julia --project=. docs/figures/runs/contact_laws.jl
#   julia --project=. docs/figures/fig_contact_laws.jl

include(joinpath(@__DIR__, "common.jl"))
using SoftPack

data = read_table(joinpath(DATA_ROOT, "contact_laws.csv"))

function contact_figure(order, colors, name)
    fig = figure(width = 700, height = 420)
    ax = axis!(fig, 0.14, 0.16, 0.82, 0.76;
               xlim = (0.0, maximum(data.overlap)), ylim = (0.0, maximum(data.hookean) * 1.05),
               xlabel = raw"$\delta\,/\,d$", ylabel = raw"$F\,/\,(k\,d)$")
    for (column, color, label) in order
        lines!(ax, data.overlap, getproperty(data, column); color = color, label = label)
    end
    legend!(ax)
    save(fig, figure_path("pack/options/contact/" * name))
    println("wrote ", figure_path("pack/options/contact/" * name))
end

contact_figure([(:hookean, :blue, "Hookean"), (:hertzian, :orange, "Hertzian")],
               (:blue, :orange), "contact-laws.svg")
contact_figure([(:hertzian, :gray, "Hertzian"), (:hookean, :blue, "Hookean")],
               (:blue, :gray), "hookean.svg")
contact_figure([(:hookean, :gray, "Hookean"), (:hertzian, :orange, "Hertzian")],
               (:orange, :gray), "hertzian.svg")
