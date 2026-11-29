# How much does the rattler rule move the answer?

**Build:** `ColtonKawamura/SoftPack` at `main`, Julia 1.12.7, one thread. Design §9 marks the rattler rule `PROVISIONAL`.

**Question.** The rattler rule decides which particles the coordination number leaves out, and `z` is the quantity every jamming paper quotes. The rule does not enter the run — the packing is the same — so the question is only how far the *reported* `z` moves between the four rules this build has, compared with how far it moves between seeds.

## What was run

- 2D, 256 disks, bidisperse 1.4, `P = 0.001, 0.0001, 1.0e-5`, seeds 1, 2, 3.
- One packing per state point; every rule is then applied to the same contact table, so the comparison isolates the rule.
- All 9 runs of 36 rule applications converged.

## Results

| P | seed | rule | phi | z | rattlers |
|---|---|---|---|---|---|
| 1e-03 | 1 | Unresolved (default) | 0.8405 | 4.139 | 12 |
| 1e-03 | 1 | ContactCount | 0.8405 | 4.139 | 12 |
| 1e-03 | 1 | TwoContact | 0.8405 | 4.139 | 12 |
| 1e-03 | 1 | ForceFloor | 0.8405 | 4.132 | 13 |
| 1e-03 | 2 | Unresolved (default) | 0.8448 | 4.142 | 3 |
| 1e-03 | 2 | ContactCount | 0.8448 | 4.142 | 3 |
| 1e-03 | 2 | TwoContact | 0.8448 | 4.142 | 3 |
| 1e-03 | 2 | ForceFloor | 0.8448 | 4.142 | 3 |
| 1e-03 | 3 | Unresolved (default) | 0.8415 | 4.120 | 6 |
| 1e-03 | 3 | ContactCount | 0.8415 | 4.120 | 6 |
| 1e-03 | 3 | TwoContact | 0.8415 | 4.120 | 6 |
| 1e-03 | 3 | ForceFloor | 0.8415 | 4.120 | 6 |
| 1e-04 | 1 | Unresolved (default) | 0.8387 | 4.016 | 12 |
| 1e-04 | 1 | ContactCount | 0.8387 | 4.016 | 12 |
| 1e-04 | 1 | TwoContact | 0.8387 | 4.016 | 12 |
| 1e-04 | 1 | ForceFloor | 0.8387 | 4.016 | 12 |
| 1e-04 | 2 | Unresolved (default) | 0.8370 | 4.024 | 10 |
| 1e-04 | 2 | ContactCount | 0.8370 | 4.024 | 10 |
| 1e-04 | 2 | TwoContact | 0.8370 | 4.024 | 10 |
| 1e-04 | 2 | ForceFloor | 0.8370 | 4.024 | 10 |
| 1e-04 | 3 | Unresolved (default) | 0.8394 | 4.032 | 9 |
| 1e-04 | 3 | ContactCount | 0.8394 | 4.032 | 9 |
| 1e-04 | 3 | TwoContact | 0.8394 | 4.032 | 9 |
| 1e-04 | 3 | ForceFloor | 0.8394 | 4.032 | 9 |
| 1e-05 | 1 | Unresolved (default) | 0.8384 | 3.992 | 14 |
| 1e-05 | 1 | ContactCount | 0.8384 | 3.992 | 14 |
| 1e-05 | 1 | TwoContact | 0.8384 | 3.992 | 14 |
| 1e-05 | 1 | ForceFloor | 0.8384 | 3.992 | 14 |
| 1e-05 | 2 | Unresolved (default) | 0.8367 | 3.992 | 10 |
| 1e-05 | 2 | ContactCount | 0.8367 | 3.992 | 10 |
| 1e-05 | 2 | TwoContact | 0.8367 | 3.992 | 10 |
| 1e-05 | 2 | ForceFloor | 0.8367 | 3.992 | 10 |
| 1e-05 | 3 | Unresolved (default) | 0.8390 | 4.000 | 7 |
| 1e-05 | 3 | ContactCount | 0.8390 | 4.000 | 7 |
| 1e-05 | 3 | TwoContact | 0.8390 | 4.000 | 7 |
| 1e-05 | 3 | ForceFloor | 0.8390 | 4.000 | 7 |

## The rule against the seed

| P | delta z between rules (worst seed) | delta z between seeds |
|---|---|---|
| 1e-03 | 0.008 | 0.022 |
| 1e-04 | 0.000 | 0.016 |
| 1e-05 | 0.000 | 0.008 |

## What it means

The rules agree on 8 of 9 packings exactly, and the worst disagreement is 0.008 in `z`, against a seed-to-seed scatter of up to 0.022 at the same pressure.

So the `PROVISIONAL` marker on the rule is low risk for `z` at this size: the choice moves the answer by less than the noise a reader already has to accept from the seed. The exception is worth knowing about — `ForceFloor` finds one more rattler than the contact-count rules at `P = 1e-3`, seed 1 — because it is the only rule that reads forces rather than topology, so it is the one that can disagree when the force residual is loose.

The packing fraction does not move at all: it counts every particle, so no rattler rule can touch it.

## Reproduction

```
julia --project=. benchmarks/rattlers.jl
```
