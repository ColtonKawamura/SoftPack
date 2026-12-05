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

const HERE = @__DIR__
const DOCS_DIR = get(ENV, "SOFTPACK_DOCS_DIR",
                     normpath(joinpath(HERE, "..", "..", "docs", "src", "benchmarks")))

"""Draw one packing's contact network; line width grows with the normal force."""
function network_panel!(ax, p)
    L = p.box_side
    fmax = maximum(p.contacts.normal_forces)
    for k in eachindex(p.contacts.first)
        i = p.contacts.first[k]
        j = p.contacts.second[k]
        p.contacts.second[k] == 0 && continue          # walls are not in these packings
        dx = p.positions[:, i] - p.positions[:, j]
        dx[1] -= L * round(dx[1] / L)
        dx[2] -= L * round(dx[2] / L)
        # the nearest image of j as seen from i, so a contact does not cross the box
        xj = p.positions[1, i] - dx[1]
        yj = p.positions[2, i] - dx[2]
        f = p.contacts.normal_forces[k] / fmax
        lines!(ax, [p.positions[1, i], xj], [p.positions[2, i], yj];
               color = :black, width = 0.15 + 2.6 * f)
    end
    return ax
end

"One packing at the benchmark state point."
function packing_at(mu)
    kw = Dict{Symbol,Any}(:dimension => 2, :particles_count => 1024,
                          :contact => Hookean(), :target => Pressure(1e-4), :seed => 1)
    mu > 0 && (kw[:friction] = CundallStrack(friction_coefficient = mu))
    return pack(; kw...)
end

function main()
    mus = (0.0, 0.1, 1.0)
    fig = figure(width = 1200, height = 450)
    for (k, mu) in enumerate(mus)
        p = packing_at(mu)
        L = p.box_side
        left = 0.03 + (k - 1) * 0.325
        ax = axis!(fig, left, 0.10, 0.30, 0.78;
                   xlim = (0, L), ylim = (0, L), grid = false,
                   xticks = Float64[], yticks = Float64[])
        network_panel!(ax, p)
        label = mu == 0 ? "\$\\mu = 0\$" : "\$\\mu = $(mu)\$"
        text!(ax, L / 2, L * 1.04, label; size = 20.0, anchor = "middle")
        text!(ax, L / 2, -L * 0.05,
              @sprintf("\$\\varphi = %.3f,\\ z = %.2f\$",
                       p.packing_fraction, p.contact_number);
              size = 17.0, anchor = "middle")
        @printf("mu=%g phi=%.4f z=%.3f contacts=%d\n", mu, p.packing_fraction,
                p.contact_number, length(p.contacts))
    end
    save(fig, joinpath(HERE, "fig4_force_network.svg"))
    isdir(DOCS_DIR) && save(fig, joinpath(DOCS_DIR, "fig4_force_network.svg"))
    println("wrote fig4_force_network.svg")
end

main()
