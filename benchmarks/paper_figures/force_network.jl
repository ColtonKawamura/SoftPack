# Force-network figure: 2D bidisperse packings at P = 1e-4 for mu = 0, 0.1 and 1.
# Each contact is drawn as a line between the particle centers, with the line width
# proportional to the normal force. The figure is the visual counterpart of the
# packing-fraction and coordination numbers in the friction table.
#
# Run:
#     julia --project=. benchmarks/paper_figures/force_network.jl

using SoftPack
import SoftPack: figure, axis!, lines!, text!, save
using Printf: @sprintf, @printf

const SCRIPT_DIRECTORY = @__DIR__
const DOCS_DIRECTORY = get(ENV, "SOFTPACK_DOCS_DIR",
                           normpath(joinpath(SCRIPT_DIRECTORY, "..", "..", "docs", "src",
                                             "benchmarks")))

"""Draw one packing's contact network; line width grows with the normal force."""
function draw_network_panel!(plot_axis, packing)
    length_box_side = packing.length_box_side
    force_normal_max = maximum(packing.contacts_table.forces_normal)
    for index_contact in eachindex(packing.contacts_table.particles_first)
        index_first = packing.contacts_table.particles_first[index_contact]
        index_second = packing.contacts_table.particles_second[index_contact]
        # walls are not in these packings
        packing.contacts_table.particles_second[index_contact] == 0 && continue
        displacement =
            packing.positions[:, index_first] - packing.positions[:, index_second]
        displacement[1] -= length_box_side * round(displacement[1] / length_box_side)
        displacement[2] -= length_box_side * round(displacement[2] / length_box_side)
        # the nearest image of j as seen from i, so a contact does not cross the box
        x_second = packing.positions[1, index_first] - displacement[1]
        y_second = packing.positions[2, index_first] - displacement[2]
        fraction_force =
            packing.contacts_table.forces_normal[index_contact] / force_normal_max
        lines!(plot_axis, [packing.positions[1, index_first], x_second],
               [packing.positions[2, index_first], y_second]; color = :black,
               width = 0.15 + 2.6 * fraction_force)
    end
    return plot_axis
end

"One packing at the benchmark state point."
function build_packing_at_friction(coefficient_friction)
    options = Dict{Symbol,Any}(:dimension => 2, :particles_number => 1024,
                               :law_contact => Hookean(), :target => Pressure(1e-4),
                               :seed => 1)
    coefficient_friction > 0 &&
        (options[:friction_model] = CundallStrack(coefficient_friction =
                                                      coefficient_friction))
    return pack(; options...)
end

function main()
    coefficients_friction = (0.0, 0.1, 1.0)
    plot_figure = figure(width = 1200, height = 450)
    for (index_panel, coefficient_friction) in enumerate(coefficients_friction)
        packing = build_packing_at_friction(coefficient_friction)
        length_box_side = packing.length_box_side
        panel_left = 0.03 + (index_panel - 1) * 0.325
        plot_axis = axis!(plot_figure, panel_left, 0.10, 0.30, 0.78;
                          x_limits = (0, length_box_side), y_limits = (0, length_box_side),
                          show_grid = false, x_ticks = Float64[], y_ticks = Float64[])
        draw_network_panel!(plot_axis, packing)
        label = coefficient_friction == 0 ? "\$\\mu = 0\$" :
                "\$\\mu = $(coefficient_friction)\$"
        text!(plot_axis, length_box_side / 2, length_box_side * 1.04, label; size = 20.0,
              anchor = "middle")
        text!(plot_axis, length_box_side / 2, -length_box_side * 0.05,
              @sprintf("\$\\varphi = %.3f,\\ z = %.2f\$",
                       packing.fraction_packing, packing.contacts_number_per_particle);
              size = 17.0, anchor = "middle")
        @printf("mu=%g phi=%.4f z=%.3f contacts=%d\n", coefficient_friction,
                packing.fraction_packing, packing.contacts_number_per_particle,
                length(packing.contacts_table))
    end
    save(plot_figure, joinpath(SCRIPT_DIRECTORY, "fig4_force_network.svg"))
    isdir(DOCS_DIRECTORY) &&
        save(plot_figure, joinpath(DOCS_DIRECTORY, "fig4_force_network.svg"))
    println("wrote fig4_force_network.svg")
end

main()
