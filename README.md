# SoftPack

[![CI](https://github.com/ColtonKawamura/SoftPack/actions/workflows/CI.yml/badge.svg)](https://github.com/ColtonKawamura/SoftPack/actions/workflows/CI.yml)
[![Documentation](https://github.com/ColtonKawamura/SoftPack/actions/workflows/docs.yml/badge.svg)](https://coltonkawamura.github.io/SoftPack/)

SoftPack generates jammed packings of soft particles in one call, from a Julia script, a
notebook or another language's driver:

```julia
using SoftPack
packing = pack()          # 256 frictionless Hookean disks, 50:50 bidisperse (1 : 1.4), P = 1e-4

packing.converged         # true
packing.packing_fraction  # 0.8387
packing.contact_number    # 4.0164, after removing 12 rattlers
```

A `Packing` is a jammed state at a target pressure with a documented stopping rule:
Hertzian or Hookean contacts, optional friction with particle rotation, 2D disks or 3D
spheres, a periodic box or walls, rattlers found and flagged, and every setting plus the
seed, code version and git commit stored inside the output file.

## Why SoftPack exists

A jammed packing is the starting point of almost every granular and soft-matter
simulation, and it is almost always made as the end state of an input script somebody
wrote: compress a box, stop when the pressure looks flat, decide afterwards which
particles count as rattlers, and keep the details in a notebook. Two packings from two
studies then differ in ways neither paper records. Does the contact number remove rattlers
by contact count, by the friction cone, or not at all? Was the box driven to $10^{-4}$ and
stopped, or to $10^{-4}$ and held until the force residual fell? Change one of those and
the packing fraction moves in the third decimal, which is the size of the effect many of
these studies measure.

SoftPack makes each of those choices a named, documented setting with a stated default, so
a packing can be described by the arguments that made it and rebuilt from them. The
choices are not ours to invent quietly: `docs/design-references.md` gives every default
with the literature behind it, and `benchmarks/paper_figures/` shows the packings
reproducing the jamming results of O'Hern et al. (2003) and the friction sweep of Silbert
et al. (2010).

## How it differs from a general DEM or MD engine

LAMMPS (with the GRANULAR package), LIGGGHTS, YADE, MercuryDPM and Aspherix are
simulators: you describe a system and a schedule, and they integrate it. SoftPack is a
packing generator: you state the packing you want, and it returns that packing or a
flagged failure. That difference is the whole design.

| What a packing needs | In a simulator's input script | In SoftPack |
|---|---|---|
| Reach a pressure | `fix deform` or `fix press/berendsen`, stop when the pressure looks stable | `target = Pressure(1e-4)` |
| Decide the state is jammed | your own criterion, applied to the log afterwards | `convergence = RelativeForce(1e-8)`, evaluated in the run |
| Say what a rattler is | `compute coord/atom`, threshold, post-processing | `rattlers = Unresolved()`, a named rule, stored in the file |
| Record what made the packing | the input script and log, kept beside the data | settings, seed, RNG, versions inside the HDF5 file |
| Resume an interrupted relaxation | restart file, documented as incomplete | `restart_packing = path`, continuation identical bit for bit |
| Check it against the literature | your job | 118 runs reproducing the published exponents, in `benchmarks/` |

The other half of the difference is what you get back. `pack()` returns a struct with
`positions`, `forces`, `torques`, `diameters`, `masses`, `contacts`, `pressure`,
`packing_fraction`, `contact_number` and `force_residual` as plain arrays and numbers in
memory. There is no log file to parse and no dump file to reload before you can plot a
coordination number.

What SoftPack deliberately is not: a flow, shear or long-time dynamics solver, a
polydisperse-shape library (cylinders and user shapes are on the roadmap), or a parallel
code (one thread, one machine). When a study needs those, the packing moves to a simulator
that has them; SoftPack's job is to make the packing reproducible and describable before
that hand-off.

## Quick start

Julia 1.10 or newer. SoftPack is not in the General registry yet, so add it by URL:

```julia
using Pkg
Pkg.add(url = "https://github.com/ColtonKawamura/SoftPack")
```

Make a packing. With no arguments this is the default of the docs: 256 frictionless
Hookean disks, bidisperse 1 : 1.4, compressed from $\varphi = 0.25$ to $P = 10^{-4}$, in
seconds on a laptop.

```julia
using SoftPack
packing = pack()

packing.converged               # true
packing.packing_fraction        # 0.8387
packing.contact_number          # 4.016
count(packing.rattlers)         # 12
packing.steps                   # 87757
```

Change the physics, keep every other default:

```julia
pack(dimension = 3, particles_count = 512, contact = Hertzian())
pack(particles_count = 1024, target = Pressure(1e-5), seed = 7)
pack(friction = CundallStrack(friction_coefficient = 0.3))
pack(dimension = 3, contact = Hertzian(), friction = Mindlin(friction_coefficient = 0.3))
pack(boundary = Walls())                       # walls instead of a periodic box
pack(algorithm = DampedDynamics())             # damped dynamics; slower, see Limits
```

Save the packing, and continue a run that stopped early:

```julia
write_packing("packing.h5", packing)           # .h5 or .csv, gzip on request
packing = pack(restart_packing = "packing.h5")
```

A run that hits its step budget returns with `converged = false` and a `stop_reason`
instead of throwing, so an ensemble can count its failures; `failure_action = :error`
throws a `PackingError` that still carries the unfinished packing. Seeds are stable across
Julia versions, so a seed gives the same packing everywhere:

```julia
packings = [pack(seed = s) for s in 1:10]
```

Then read the file with either language your analysis is in — HDF5 stores one 1-D dataset
per column, so `h5read` in MATLAB, `h5py` in Python and `HDF5.jl` in Julia see the same
rows.

## Built for agents and automation

The package is shaped so that an agent can drive it without parsing anything, and so that
a wrong call fails before it wastes a run:

- **One entry point, one return type.** `pack(; kwargs...) -> Packing`. No input script, no
  config file dialect, no output to scrape. The exported names are the whole surface.
- **Complete defaults.** `pack()` with no arguments is a converged, documented packing, so
  a first call always succeeds and every later argument is a deliberate change.
- **Every setting is a typed object with a docstring.** `CundallStrack(0.3)`,
  `RelativeForce(1e-8)`, `Pressure(1e-4)`, `Walls()`. Names follow one rule
  ([naming](https://coltonkawamura.github.io/SoftPack/reference/naming/)): CamelCase types,
  snake_case keywords, no abbreviations, no units in names. A setting can be guessed
  instead of searched.
- **Validation before the first step.** Illegal combinations throw an `ArgumentError`
  naming the setting and the design section, for example Mindlin friction without Hertzian
  contacts. Nothing silently falls back.
- **Failure is a value, not a stack trace.** A non-converged run returns the packing with
  `converged = false` and `stop_reason`, so a batch job logs failures and keeps going.
- **Deterministic by default.** Seed 1, StableRNGs, one generator, a fixed order of draws
  (diameters, then positions), and nothing random after that. Reruns are comparable.
- **Self-describing output.** Every file carries the full settings block, the seed, the RNG
  name, the SoftPack version and git commit, and the Julia version. A packing found on disk
  two years later can be continued or audited without the script that made it.
- **The reasoning is in the repo, not in a paper.** Each default in
  [`docs/design-references.md`](docs/design-references.md) quotes its source, so an agent
  can justify a choice instead of guessing one, and the wiki derives the formulas behind
  it.
- **A machine-checkable spec.** `benchmarks/factorial.jl` crosses every discrete axis of
  `pack()` in factorial blocks (about 2,700 attempts), writes one CSV row per attempt as it
  finishes so a killed sweep keeps its work, and exits with a status per attempt. A change
  that breaks an interaction shows up as a row, not as a review comment.
- **Plain dependencies.** Julia's standard library plus HDF5, StaticArrays and StableRNGs,
  and a test suite and a docs build on CI.

## What is implemented

The engine implements every setting of the design
([`docs/design-references.md`](docs/design-references.md)):

- Contacts: `Hookean` and `Hertzian`; `CundallStrack` and `Mindlin` friction with
  particle rotation; `EqualMass` or `Density` masses.
- Boundaries: periodic squares and cubes, or `Walls(friction = true/false)`.
- Algorithms: FIRE 2.0 with the LAMMPS defaults, and `DampedDynamics` with the centered
  velocity Verlet (default), lagged velocity Verlet or semi-implicit Euler, with
  `ContactDamping`, `ViscousRate`, `RelativeVelocityDamping` and `StokesDrag`.
- Particle sizes: `Bidisperse`, `UniformPolydisperse`, `Monodisperse`, or an explicit
  `particles_diameters` list; 2D disks and 3D spheres.
- Convergence: `RelativeForce`, `LeidenAcceleration`, `KineticEnergy`, `RestartTest`, or
  any function of a read-only `RunState`.
- Rattlers: `ContactCount`, `TwoContact`, `ForceFloor`, `Unresolved`, the friction-cone
  test, or any function of the packing.
- Restarts and output: `restart_packing`, `RestartFile`, `write_packing` (HDF5 or CSV,
  gzip, a second rattler file, safe writes), `Snapshots`, and `Movie` (MP4 or GIF through
  ffmpeg).

Settings still open in the design are coded provisionally and marked in the source;
`grep -rn PROVISIONAL src` lists them.

## Limits worth knowing

- Damped dynamics is correct but slow to reach a tight force tolerance: contact dashpots
  die out slowest on the soft modes, so `DampedDynamics` at the default settings does not
  reach the default `RelativeForce(1e-8)` within its step budget (measured here: 20000
  steps in 5 s at N = 256 and still compressing). A production run wants
  `StokesDrag(during = :compression)` and a looser tolerance, and FIRE is the default for
  that reason. [`benchmarks/results.md`](benchmarks/results.md) has the measurements.
- Pre-release, `0.1.0-DEV`, unregistered. The API can still move between minor versions;
  `docs/design-references.md` records the decisions behind each name.
- Single-threaded, spherical particles only, no shear or flow protocols.

## Documentation

- [Design decisions](docs/design-references.md): every setting of `pack()`, its default,
  and the sources behind it ([BibTeX](docs/references.bib)).
- [Docs site](https://coltonkawamura.github.io/SoftPack/): one page per keyword and per
  choice, opening with the defaults written out.
- [Wiki](https://github.com/ColtonKawamura/SoftPack/wiki): one page per design section,
  with the symbols defined, the formulas derived and the numbers worked out.
- [Paper benchmarks](benchmarks/paper_figures/README.md): the O'Hern 2003 and Silbert 2010
  reproduction figures, with the run script and the raw data.
- [Timings and scaling](benchmarks/results.md): wall-clock seconds and step counts for the
  main setting combinations.

## Development

```julia
julia --project -e 'using Pkg; Pkg.test()'          # the test suite
julia --project=. benchmarks/factorial.jl all       # the full combination sweep
julia --project=. benchmarks/coverage.jl            # one run per setting and per choice
```

The sweep's blocks and last results are in
[`benchmarks/factorial.md`](benchmarks/factorial.md).

## License

MIT, see [`LICENSE`](LICENSE).
