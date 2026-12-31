# SoftPack specification

What `pack()` must do and what it is not for. Drafted from claims the repo already makes
and checks ([README](README.md), [DECISIONS.md](DECISIONS.md), the CI matrix); each
requirement names its source and the check that guards it. Values and reasons for every
default are in [DECISIONS.md](DECISIONS.md) §0 and its sections, not repeated here.

**Status: draft, to be confirmed.** Requirements are the maintainer's to set. Where this
file goes beyond what the sources state, the line says so.

## Purpose

Make jammed packings of soft particles in one call: Hookean or Hertzian contacts, optional
friction and rotation, disks or spheres, periodic box or walls, compressed to a target
pressure with a documented stopping rule, rattlers found and flagged, and every setting
stored in the output file. A packing is describable by the arguments that made it. [README]

## Requirements

| # | Requirement | Source | Checked by |
|---|---|---|---|
| R1 | One entry point, `pack(; keywords...) -> Packing`, returning arrays and numbers in memory; no input script, no log to parse. | README | `test/runtests.jl` |
| R2 | `pack()` with no arguments gives a converged packing; every setting has a default and a stated reason. | README, DECISIONS §0 | "defaults are the design's (§0)", "pack() with every default (regression)" |
| R3 | Settings are typed and validated before the first step; an error names the setting. | README | "refused settings are named" |
| R4 | Failure is a value: a run that stops short returns `converged = false` and a `stop_reason`; `failure_action = :error` makes it throw. | README, DECISIONS §6 | "failure handling (§6)", "unreachable target pressure (§2)" |
| R5 | Compress isotropically to a target pressure, stop by a named convergence test, find and flag rattlers by a named rule. | README, DECISIONS §2, §5, §9 | "convergence tests (§5)", "rattler rules (§9)" |
| R6 | A seed gives the same packing on every supported Julia version. A threaded run is reproducible at its own thread count, not across counts. | README, DECISIONS §10, §7 | "threads (§7)"; `sum_in_order` ([ARCHITECTURE.md](ARCHITECTURE.md)) |
| R7 | `restart_packing` continues a run exactly (bit for bit), frictional runs included. | README, DECISIONS §6 | "a restart repeats a frictional run exactly (§6)", "a restart is exact with each integrator, and twice in a row (§6, §8)" |
| R8 | An output file carries its settings, seed, random-number generator, code version, git commit and design revision; HDF5 by default, CSV as an option. | README, DECISIONS §11 | "write_packing and restart (§6, §11)" |
| R9 | The benchmarks reproduce the published jamming and friction results of O'Hern et al. (2003) and Silbert et al. (2010). README states 720 runs. | README | `benchmarks/paper_figures/` |
| R10 | `write_lammps` writes a LAMMPS data file from which LAMMPS computes the same forces, to about $10^{-11}$ of the mean contact force. | README | `benchmarks/cross_code.jl`, "write_lammps (§11)" |
| R11 | Every discrete axis of `pack()` and every legal combination of options runs. | README | `benchmarks/factorial.jl`, `benchmarks/coverage.jl` |
| R12 | Runs on Linux, macOS and Windows, on Julia 1.10 and the current release. | CI matrix, `Project.toml` | CI on every pull request that touches `src/` or `test/` |
| R13 | Every packing the factorial grid makes is tested for stability against shear in every direction (the extended Hessian), and the fraction of improperly jammed packings follows the collapse of Dagois-Bohy et al. (2012). | Benchmarks page | `benchmarks/shear_modulus.jl` |

## Not goals

From the README; none of it is promised for `0.1.0`.

- A flow or shear solver. SoftPack makes the packing; a simulator takes it from there.
- Particle shapes beyond disks and spheres. Cylinders and user-defined shapes are designed
  against a shape interface that keeps today's calls unchanged (DECISIONS §15).
- Cohesive contacts and rolling friction.
- Rough walls made of glued particles.
- Protocols other than isotropic compression.

## Done means

*Proposed here; not stated in any source. Confirm or replace.*

A change is done when:

1. `Pkg.test()` passes on the CI matrix (R12).
2. `benchmarks/factorial.jl` and `benchmarks/coverage.jl` still run for the settings the
   change touches (R11).
3. `DECISIONS.md` carries the new or changed decision with its reason (R2), and
   `ARCHITECTURE.md` still matches `src/`.
4. The docs site builds: `julia --project=docs docs/make.jl`.

## Not yet specified

- A performance target or a particle-count ceiling. The README gives measured timings
  ([benchmarks/results.md](benchmarks/results.md)) but no requirement.
- A fixed tolerance for R9. Verdicts are z-scores against the combined standard error (DECISIONS, section 16).
