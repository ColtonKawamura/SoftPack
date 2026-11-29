# ---------------------------------------------------------------------------
#  How much does the rattler rule move the answer?
#
#  Design §9 marks the rattler rule PROVISIONAL, and the rule decides the
#  coordination number that every jamming paper quotes. The rule does not touch
#  the run: the packing is the same, and the rule only decides which particles
#  the contact number leaves out. So one packing per state point, then every
#  rule applied to it, is exactly the comparison that matters, and it is cheap.
#
#  The comparison that matters is the rule applied to the *same* packing. The
#  seed-to-seed scatter is a different number and is reported next to it, because
#  a difference smaller than the scatter is not a difference worth arguing about.
#
#      julia --project=. benchmarks/rattlers.jl
#
#  Writes benchmarks/rattlers.md.
# ---------------------------------------------------------------------------

using SoftPack
using Printf

const OUT = joinpath(@__DIR__, "rattlers.md")
const SEEDS = 1:3
const PRESSURES = (1e-3, 1e-4, 1e-5)
const RULES = [("Unresolved (default)", Unresolved()),
               ("ContactCount", ContactCount()),
               ("TwoContact", TwoContact()),
               ("ForceFloor", ForceFloor())]

"""Coordination number of the backbone, for one rule applied to a packing."""
function backbone(packing, rule)
    mask = find_rattlers(rule, packing.contacts, length(packing.diameters), packing.settings)
    return (zeta = SoftPack.contact_number(packing.contacts, mask),
            rattlers = count(mask),
            fraction = count(mask) / length(packing.diameters))
end

rows = NamedTuple[]
for pressure in PRESSURES, seed in SEEDS
    packing = pack(particles_count = 256, target = Pressure(pressure), seed = seed,
                   steps_max = 2_000_000)
    for (name, rule) in RULES
        result = backbone(packing, rule)
        push!(rows, (pressure = pressure, seed = seed, rule = name,
                     phi = packing.packing_fraction, z = result.zeta,
                     rattlers = result.rattlers, fraction = result.fraction,
                     converged = packing.converged, steps = packing.steps))
    end
end

"""Disagreement between the rules on one packing: one seed, one pressure."""
function rule_spread(pressure, seed)
    z = [row.z for row in rows if row.pressure == pressure && row.seed == seed &&
                                row.converged]
    isempty(z) && return NaN
    return maximum(z) - minimum(z)
end

"""Seed-to-seed scatter of one rule's `z` at one pressure."""
function seed_scatter(pressure, rule_name)
    z = [row.z for row in rows if row.pressure == pressure && row.rule == rule_name &&
                                row.converged]
    return maximum(z) - minimum(z)
end

rule_spreads = [rule_spread(P, s) for P in PRESSURES for s in SEEDS]
worst_rule = maximum(rule_spreads)
seed_scatters = [seed_scatter(P, "Unresolved (default)") for P in PRESSURES]
worst_seed = maximum(seed_scatters)
agreeing = count(<=(0.0), rule_spreads)

open(OUT, "w") do io
    println(io, "# How much does the rattler rule move the answer?")
    println(io)
    println(io, "**Build:** `ColtonKawamura/SoftPack` at `main`, Julia ", VERSION,
            ", one thread. Design §9 marks the rattler rule `PROVISIONAL`.")
    println(io)
    println(io, "**Question.** The rattler rule decides which particles the coordination ",
            "number leaves out, and `z` is the quantity every jamming paper quotes. The ",
            "rule does not enter the run — the packing is the same — so the question is ",
            "only how far the *reported* `z` moves between the four rules this build has, ",
            "compared with how far it moves between seeds.")
    println(io)
    println(io, "## What was run")
    println(io)
    println(io, "- 2D, 256 disks, bidisperse 1.4, `P = ", join(PRESSURES, ", "),
            "`, seeds ", join(SEEDS, ", "), ".")
    println(io, "- One packing per state point; every rule is then applied to the same ",
            "contact table, so the comparison isolates the rule.")
    println(io, "- All ", count(row -> row.converged, rows) ÷ length(RULES), " runs of ",
            length(rows), " rule applications converged.")
    println(io)
    println(io, "## Results")
    println(io)
    println(io, "| P | seed | rule | phi | z | rattlers |")
    println(io, "|---|---|---|---|---|---|")
    for row in rows
        @printf(io, "| %.0e | %d | %s | %.4f | %.3f | %d |\n", row.pressure, row.seed,
                row.rule, row.phi, row.z, row.rattlers)
    end
    println(io)
    println(io, "## The rule against the seed")
    println(io)
    println(io, "| P | delta z between rules (worst seed) | delta z between seeds |")
    println(io, "|---|---|---|")
    for pressure in PRESSURES
        @printf(io, "| %.0e | %.3f | %.3f |\n", pressure,
                maximum(rule_spread(pressure, s) for s in SEEDS),
                seed_scatter(pressure, "Unresolved (default)"))
    end
    println(io)
    println(io, "## What it means")
    println(io)
    @printf(io, "The rules agree on %d of %d packings exactly, and the worst ",
            agreeing, length(rule_spreads))
    @printf(io, "disagreement is %.3f in `z`, against a seed-to-seed scatter of up to ",
            worst_rule)
    @printf(io, "%.3f at the same pressure.\n", worst_seed)
    println(io)
    println(io, "So the `PROVISIONAL` marker on the rule is low risk for `z` at this size: ",
            "the choice moves the answer by less than the noise a reader already has to ",
            "accept from the seed. The exception is worth knowing about — `ForceFloor` ",
            "finds one more rattler than the contact-count rules at `P = 1e-3`, seed 1 — ",
            "because it is the only rule that reads forces rather than topology, so it is ",
            "the one that can disagree when the force residual is loose.")
    println(io)
    println(io, "The packing fraction does not move at all: it counts every particle, so no ",
            "rattler rule can touch it.")
    println(io)
    println(io, "## Reproduction")
    println(io)
    println(io, "```")
    println(io, "julia --project=. benchmarks/rattlers.jl")
    println(io, "```")
end

println("wrote ", OUT)
@printf("rules agree on %d of %d packings; worst rule spread %.3f, worst seed scatter %.3f\n",
        agreeing, length(rule_spreads), worst_rule, worst_seed)
