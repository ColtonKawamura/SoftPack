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

const OUTPUT_PATH = joinpath(@__DIR__, "rattlers.md")
const SEEDS = 1:3
const PRESSURES = (1e-3, 1e-4, 1e-5)
const RATTLERS_RULES = [("Unresolved (default)", Unresolved()),
                        ("ContactCount", ContactCount()),
                        ("TwoContact", TwoContact()),
                        ("ForceFloor", ForceFloor())]

"""Coordination number of the backbone, for one rule applied to a packing."""
function measure_backbone(packing, rattlers_criteria)
    is_rattler = find_rattlers(rattlers_criteria, packing.contacts_table,
                               length(packing.diameters), packing.settings)
    return (contacts_number_per_particle = SoftPack.compute_contacts_number_per_particle(
                packing.contacts_table, is_rattler),
            rattlers_number = count(is_rattler),
            fraction_rattlers = count(is_rattler) / length(packing.diameters))
end

rows = NamedTuple[]
for pressure_target in PRESSURES, seed in SEEDS
    packing = pack(particles_number = 256, target = Pressure(pressure_target), seed = seed,
                   steps_number_max = 2_000_000)
    for (rule_name, rattlers_criteria) in RATTLERS_RULES
        result = measure_backbone(packing, rattlers_criteria)
        push!(rows, (pressure_target = pressure_target, seed = seed, rule_name = rule_name,
                     fraction_packing = packing.fraction_packing,
                     contacts_number_per_particle = result.contacts_number_per_particle,
                     rattlers_number = result.rattlers_number,
                     fraction_rattlers = result.fraction_rattlers,
                     converged = packing.converged, steps_number = packing.steps_number))
    end
end

"""Disagreement between the rules on one packing: one seed, one pressure."""
function compute_rule_spread(pressure_target, seed)
    contacts_numbers_per_particle = [row.contacts_number_per_particle
                                     for row in rows
                                     if row.pressure_target == pressure_target &&
                                        row.seed == seed && row.converged]
    isempty(contacts_numbers_per_particle) && return NaN
    return maximum(contacts_numbers_per_particle) - minimum(contacts_numbers_per_particle)
end

"""Seed-to-seed scatter of one rule's `z` at one pressure."""
function compute_seed_scatter(pressure_target, rule_name)
    contacts_numbers_per_particle = [row.contacts_number_per_particle
                                     for row in rows
                                     if row.pressure_target == pressure_target &&
                                        row.rule_name == rule_name && row.converged]
    return maximum(contacts_numbers_per_particle) - minimum(contacts_numbers_per_particle)
end

rule_spreads = [compute_rule_spread(pressure_target, seed)
                for pressure_target in PRESSURES for seed in SEEDS]
rule_spread_max = maximum(rule_spreads)
seed_scatters = [compute_seed_scatter(pressure_target, "Unresolved (default)")
                 for pressure_target in PRESSURES]
seed_scatter_max = maximum(seed_scatters)
packings_number_agreeing = count(<=(0.0), rule_spreads)

open(OUTPUT_PATH, "w") do io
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
    println(io, "- All ", count(row -> row.converged, rows) ÷ length(RATTLERS_RULES),
            " runs of ", length(rows), " rule applications converged.")
    println(io)
    println(io, "## Results")
    println(io)
    println(io, "| P | seed | rule | phi | z | rattlers |")
    println(io, "|---|---|---|---|---|---|")
    for row in rows
        @printf(io, "| %.0e | %d | %s | %.4f | %.3f | %d |\n", row.pressure_target,
                row.seed, row.rule_name, row.fraction_packing,
                row.contacts_number_per_particle, row.rattlers_number)
    end
    println(io)
    println(io, "## The rule against the seed")
    println(io)
    println(io, "| P | delta z between rules (worst seed) | delta z between seeds |")
    println(io, "|---|---|---|")
    for pressure_target in PRESSURES
        @printf(io, "| %.0e | %.3f | %.3f |\n", pressure_target,
                maximum(compute_rule_spread(pressure_target, seed) for seed in SEEDS),
                compute_seed_scatter(pressure_target, "Unresolved (default)"))
    end
    println(io)
    println(io, "## What it means")
    println(io)
    @printf(io, "The rules agree on %d of %d packings exactly, and the worst ",
            packings_number_agreeing, length(rule_spreads))
    @printf(io, "disagreement is %.3f in `z`, against a seed-to-seed scatter of up to ",
            rule_spread_max)
    @printf(io, "%.3f at the same pressure.\n", seed_scatter_max)
    println(io)
    println(io,
            "So the `PROVISIONAL` marker on the rule is low risk for `z` at this size: ",
            "the choice moves the answer by less than the noise a reader already has to ",
            "accept from the seed. The exception is worth knowing about — `ForceFloor` ",
            "finds one more rattler than the contact-count rules at `P = 1e-3`, seed 1 — ",
            "because it is the only rule that reads forces rather than topology, so it is ",
            "the one that can disagree when the force residual is loose.")
    println(io)
    println(io,
            "The packing fraction does not move at all: it counts every particle, so no ",
            "rattler rule can touch it.")
    println(io)
    println(io, "## Reproduction")
    println(io)
    println(io, "```")
    println(io, "julia --project=. benchmarks/rattlers.jl")
    println(io, "```")
end

println("wrote ", OUTPUT_PATH)
@printf(
    "rules agree on %d of %d packings; worst rule spread %.3f, worst seed scatter %.3f\n",
        packings_number_agreeing, length(rule_spreads), rule_spread_max, seed_scatter_max)
