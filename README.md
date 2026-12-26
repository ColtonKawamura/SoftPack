# SoftPack

**[Documentation](https://coltonkawamura.github.io/SoftPack/)** ·
[Design decisions](DECISIONS.md) ·
[Wiki](https://github.com/ColtonKawamura/SoftPack/wiki) ·
[Benchmarks](benchmarks/paper_figures/README.md) ·
[CI](https://github.com/ColtonKawamura/SoftPack/actions/workflows/CI.yml)

> **Development status:** SoftPack is in active development (`0.1.0-DEV`) and should not be
> used for production research yet. Calls, defaults and file formats may change without
> notice until the first stable release.

SoftPack makes jammed packings of soft particles in one call: Hertzian or Hookean
contacts, optional friction and rotation, disks or spheres, periodic box or walls,
compressed to a target pressure with a documented stopping rule, rattlers found and
flagged, and every setting stored in the output file.

![A Julia session making packings](assets/repl.gif)

## Quick start

Julia 1.10+, not yet in the General registry:

```julia
using Pkg; Pkg.add(url = "https://github.com/ColtonKawamura/SoftPack")

using SoftPack
packing = pack()                    # 256 Hookean disks, P = 1e-4: fraction 0.8387, z = 4.016
packing = pack(dimension = 3, particles_number = 512)  # 3D spheres: 0.6403, z = 6.109
packing = pack(friction_model = CundallStrack(coefficient_friction = 0.3))
packing = pack(particles_number = 1024, seed = 4)      # 1024 disks, seed 4: 0.8404
write_packing("packing.h5", packing)                   # HDF5 or CSV
packing = pack(restart_packing = "packing.h5")         # resumes the run
```

A run that hits its step budget returns with `converged = false` instead of throwing, so
an ensemble can count failures. Every option is on the
[docs site](https://coltonkawamura.github.io/SoftPack/pack/).

## Try it in the browser

An in-development, invite-only app runs `pack()` on SoftPack's side and draws the result in
the browser: choose the particle count, dimension, friction, diameter ratio and seed, and it
returns the packing, its diagnostics and a CSV file. Nothing to install, and every result
records its seed and the commit that made it.

[Open the packing studio](https://softpack-874ien.console.engicloud.ai) — access is by
invitation while the app is in development.

![The packing studio showing a 256-disk packing, its form and its diagnostics](assets/engicloud/packing-studio-2d.png)

*The 2D view: the default 256 disks at $\varphi = 0.8387$ and $z = 4.016$, with the run
trace and a CSV download.*

![The packing studio showing 256 spheres in a rotatable 3D view](assets/engicloud/packing-studio-3d.png)

*The 3D view: 256 Hookean spheres drawn as a rotatable projection.*

## What it gives you that an input script does not

A packing is the start of most granular studies, and it is usually made as the end state
of a script somebody wrote: compress, stop when the pressure looks flat, decide afterward
which particles are rattlers. Change the stopping rule or the rattler rule and the packing
fraction moves in the third decimal, which is the size of the effect many of these studies
measure. SoftPack makes each of those choices a named setting with a stated default and a
citation, so a packing is describable by the arguments that made it.

A DEM code has no opinion about the preparation step. LAMMPS, LIGGGHTS, YADE and
MercuryDPM can all be made to produce a packing, and all of them stop at a volume fraction
or a fill level rather than at a target pressure with a stated stopping rule; the rest of
the protocol lives in whatever script the group wrote, which is why it does not travel with
the data. That is the gap this fills: adopting it does not move anyone's numbers (the
benchmarks below are the field's published values), so two groups can make the same packing
or say exactly how theirs differ. And the choices are not cosmetic — on the default system,
tightening the force tolerance from $10^{-4}$ to $10^{-8}$ moves the packing fraction from
0.8378 to 0.8387, the size of the effect many of these studies measure.

| What a packing needs | In LAMMPS or a DEM engine | In SoftPack |
|---|---|---|
| Reach a pressure | `fix deform` or `fix press/berendsen`, stopped by eye | `target = Pressure(1e-4)` |
| Decide the state is jammed | your criterion, on the log afterward | `convergence_criteria = RelativeForce(1e-8)` |
| Say what a rattler is | `compute coord/atom`, then post-processing | `rattlers_criteria = Unresolved()` |
| Record what made it | the input script, kept beside the data | settings, seed, versions inside the file |
| Resume correctly | restart file, documented as incomplete | `restart_packing`, identical bit for bit |

![Making the default packing](assets/packing.gif)

900 disks compressed from a dilute start to $P = 10^{-4}$ with the default rules, recorded by `movie = Movie("packing.gif", every = 10000)`.

Reproducibility is checked, not assumed: 720 runs compare SoftPack with the jamming and friction
results of O'Hern et al. (2003) and Silbert et al. (2010). Some agree within their errors and some do
not ([benchmarks](benchmarks/paper_figures/README.md)), and seeds are stable across Julia
versions. The headline check is the jamming density itself:

![Jamming density versus system size](benchmarks/paper_figures/fig0_jamming_density_finite_size.svg)

Hookean bidisperse packings at $P = 10^{-4}$ against system size. At $N = 4096$ SoftPack
gives $\varphi = 0.8415$ in 2D and $0.6459$ in 3D, against the published $0.842$ and
$0.648$; the dashed lines are the published values.

SoftPack is not a flow or shear solver and has no shapes beyond disks and spheres. It makes the packing; a simulator takes it from there — `write_lammps` writes
the LAMMPS data file, and `benchmarks/cross_code.jl` checks that LAMMPS computes the same
forces from it, to about $10^{-11}$ of the mean contact force.

## Built for agents and automation

- One entry point, `pack(; keywords...) -> Packing`, returning arrays and numbers in memory:
  no input script to write, no log or dump file to parse.
- Complete defaults: `pack()` with no arguments is a converged, documented packing.
- Typed settings under one naming rule
  ([naming](https://coltonkawamura.github.io/SoftPack/reference/naming/)), validated before
  the first step, with errors that name the setting.
- Failure is a value (`converged = false` plus `stop_reason`), not a stack trace.
- Self-describing files: settings, seed, RNG, code version and git commit travel with the
  data.
- The reason for every default is quoted in the repo
  ([design document](DECISIONS.md)), so a choice can be justified instead of
  guessed.
- `benchmarks/factorial.jl` crosses every discrete axis of `pack()` (about 2,700 attempts,
  one CSV row per attempt, resumable): a machine-checkable spec for a change.

## Status

`0.1.0-DEV`, pre-release, in active development: not for production research yet.
`threads = 1` is the default; `threads = 0` uses every thread
Julia was started with, `threads = 0.25` uses that fraction of them, and a threaded run is
reproducible at its own count but not bit for bit across counts, so a run keeps its count. Damped dynamics is correct but slow to a tight
force tolerance (measured: 20000 steps in 5 s at N = 256, still compressing), so FIRE is
the default; `StokesDrag(active_during = :compression)` with a looser `RelativeForce` is the
production path. Settings still open in the design are marked `PROVISIONAL` in the source
(`grep -rn PROVISIONAL src`). Timings: [benchmarks/results.md](benchmarks/results.md).

## Development

```bash
julia --project -e 'using Pkg; Pkg.test()'          # test suite
julia --project=. benchmarks/factorial.jl all       # combination sweep
julia --project=. benchmarks/coverage.jl            # one run per setting
```

## Roadmap

Cylinders and user-defined shapes are designed against a shape interface that keeps today's
calls unchanged ([wiki §15](https://github.com/ColtonKawamura/SoftPack/wiki/Roadmap)). The
rest of what the model cannot do yet, none of it promised for `0.1.0`:

- Cohesive contacts (van der Waals, capillary bridges) and rolling friction, which real
  granular materials have and this contact model does not.
- Rough walls, made of glued particles, for boundary-sensitive packings and for shear.
- Protocols other than isotropic compression: decompression, settling under gravity,
  shear.
- Shared-memory threading, then MPI, to lift the single-core size ceiling.

## License

MIT, see [`LICENSE`](LICENSE).