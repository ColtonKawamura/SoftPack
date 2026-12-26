# The figures on the docs site

Every plot on the site is drawn by SoftPack itself, from data a SoftPack run produced. There
is no plotting library and no Python anywhere in this repository: `src/plot.jl` writes the
figure as SVG, with labels typeset from the same `$...$` spelling the pages use.

Each figure is three pieces:

| Piece | What it is |
|:---|:---|
| `runs/<name>.jl` | the run script: calls `pack()` (or the force or mass rule), writes `data/<name>.csv`, prints the numbers the page quotes |
| `data/<name>.csv` | the measured data, committed, so a figure can be redrawn without a run |
| `fig_<name>.jl` | the figure script: reads the CSV, writes the SVG into `docs/src/` |

Redraw one figure from its committed data:

```bash
julia --project=. docs/figures/fig_steps_number_max.jl
```

Remeasure every figure's data:

```bash
julia --project=. docs/figures/run_all.jl      # every run that writes a data CSV, about 30 minutes
```

## The figures

| Figure | Page | Run script | Data | Figure script |
|:---|:---|:---|:---|:---|
| `pack/options/steps-number-max.svg` | `steps_number_max.md` | `runs/steps_number_max.jl` | `steps_number_max.csv` | `fig_steps_number_max.jl` |
| `pack/options/tolerance-pressure.svg` | `tolerance_pressure.md` | `runs/default_run.jl`, `runs/tolerance_pressure.jl` | `default_run.csv`, `tolerance_pressure_1e-2.csv` | `fig_tolerance_pressure.jl` |
| `pack/options/target/pressure.svg` | `target/Pressure.md` | `runs/default_run.jl` | `default_run.csv` | `fig_target_pressure.jl` |
| `pack/options/timestep/timestep.svg` | `timestep/CollisionTime.md`, `timestep/index.md` | `runs/timestep.jl` | `timestep_0.05.csv`, `timestep_0.5.csv` | `fig_timestep.jl` |
| `pack/options/algorithm/algorithm.svg` | `algorithm/index.md` | `runs/default_run.jl`, `runs/damped_default.jl` | `default_run.csv`, `damped_default.csv` | `fig_algorithm.jl` |
| `pack/options/algorithm/fire.svg` | `algorithm/FIRE.md` | `runs/default_run.jl` | `default_run.csv` | `fig_fire.jl` |
| `pack/options/algorithm/DampedDynamics/damped.svg` | `DampedDynamics/index.md` | `runs/damped_default.jl` | `damped_default.csv` | `fig_algorithm.jl` |
| `.../DampedDynamics/damping_model/damping.svg` | `damping_model/index.md` | `runs/damping_models.jl` | `damping_contact_damping.csv`, `damping_viscous_rate.csv`, `damping_relative_velocity.csv` | `fig_damping.jl` |
| `.../damping_model/damping-blue.svg` | `damping_model/ContactDamping.md` | `runs/damping_models.jl` | as above | `fig_damping.jl` |
| `.../damping_model/damping-orange.svg` | `damping_model/ViscousRate.md` | `runs/damping_models.jl` | as above | `fig_damping.jl` |
| `.../damping_model/damping-purple.svg` | `damping_model/RelativeVelocityDamping.md` | `runs/damping_models.jl` | as above | `fig_damping.jl` |
| `.../DampedDynamics/drag_model/drag.svg` | `drag_model/StokesDrag.md` | `runs/default_run.jl`, `runs/drag.jl` | `default_run.csv`, `drag_compression.csv`, `drag_always.csv` | `fig_drag.jl` |
| `.../DampedDynamics/integrator/integrators.svg` | `integrator/index.md` | `runs/integrators.jl` | `integrator_*.csv` | `fig_integrators.jl` |
| `pack/options/law_contact/contact-laws.svg` | `law_contact/index.md` | `runs/contact_laws.jl` | `contact_laws.csv` | `fig_contact_laws.jl` |
| `pack/options/law_contact/hookean.svg` | `law_contact/Hookean.md` | `runs/contact_laws.jl` | `contact_laws.csv` | `fig_contact_laws.jl` |
| `pack/options/law_contact/hertzian.svg` | `law_contact/Hertzian.md` | `runs/contact_laws.jl` | `contact_laws.csv` | `fig_contact_laws.jl` |
| `pack/options/convergence_criteria/criterion-relative-force.svg` | `convergence_criteria/RelativeForce.md` | `runs/default_run.jl` | `default_run.csv` | `fig_relative_force.jl` |
| `pack/options/convergence_criteria/criterion-kinetic.svg` | `convergence_criteria/KineticEnergy.md` | `runs/criteria.jl` | `criterion_kinetic.csv` | `fig_criteria.jl` |
| `pack/options/convergence_criteria/criterion-leiden.svg` | `convergence_criteria/LeidenAcceleration.md` | `runs/criteria.jl` | `criterion_leiden.csv` | `fig_criteria.jl` |
| `pack/options/mass_rule/mass.svg` | `mass_rule/index.md`, `mass_rule/EqualMass.md`, `mass_rule/Density.md` | `runs/mass.jl` | `mass.csv`, `mass_mixture.csv` | `fig_mass.jl` |

## What every figure has to say for itself

The caption is not the only place the point is allowed to live. A reader who looks at the
figure alone must be able to see what it shows, so a figure carries its own words:

- **A dashed line is never anonymous.** A threshold, a tolerance band or a reference level
  is drawn with `threshold!`, which names it twice: an entry in the legend with its own dash
  pattern, and a short label at the line's end, placed wherever (`note_position`) the curve
  is not.
- **A feature the caption explains gets an arrow and a phrase.** `arrow!` draws the callout
  and `text!` the words, in the color of the series it points at, and both are placed in
  panel space the data leaves empty. Every time series spends two decades of y on nothing but
  headroom for these, which is why its `y_limits` reaches above the largest sample.
- **The words are short and plain**: "run stops at the end", "no drag: the box compresses to
  $0.84$", "linear: $F \propto \delta$". Symbols stay in `$...$`; the page keeps the sentence.
- **A legend box is sized to its labels, and placed in the emptiest part of the panel.**
  `legend!` measures the typeset label with `estimate_text_width`, so a long name grows the
  box instead of running out of it, and it scores a grid of positions against the drawn
  samples, the labels already placed and the arrow shafts (each series keeps its points,
  which is what makes the score possible). The key lands where it covers nothing; among
  positions that cover nothing, the one with the widest berth wins. A corner is the
  fallback, not the rule — the corner a script would guess is usually where every trace
  starts. `position = (fx, fy)` pins the box for the rare panel where no position is clear. Test
  it in a browser: no `<text>` and no `polyline` point may fall under a `rect.legend-box`,
  and no text may leave the canvas.

The run scripts sample `packing.trace`, which a run records every 20 steps: the step, the
pressure, the packing fraction, the force residual, the largest reduced acceleration and the
mean kinetic energy, thinned to 4,000 rows (`DECISIONS.md` §11).

Damped dynamics is the slow case: at its default restitution of 0.98 the runs in
`damping_models.jl`, `integrators.jl` and `damped_default.jl` reach their step cap without
converging, which is what the damping pages explain, and `run_all.jl` therefore takes about
half an hour.

The 3D renders, the posters and the movies are not plots: they come from `render_frame!` in
`src/movie.jl` (the movies from `pack(movie = Movie(...))`), and they carry no axes or text.

## The benchmark figures

The three paper-benchmark figures (`pack/options/../../benchmarks/fig*`) are drawn by
`benchmarks/paper_figures/analyze.jl` from `paper_benchmarks.csv`, with the same writer and the
same kind of labels. It writes them next to the CSV and into `docs/src/benchmarks/`:

```bash
julia --project=. benchmarks/paper_figures/analyze.jl
```

## The particle pictures

The stills (`packing.png`, `counts.png`, `seeds.png`, `dimensions.png`,
`distributions.png`, the size-distribution pages, `dilute.png`, `rattlers.png` and the five
`reference/rendering_*`) are drawn by `render_packing`, not by the SVG writer, and come from
real runs:

```bash
julia --project=. docs/figures/runs/renders.jl            # every still, about 10 minutes
julia --project=. docs/figures/runs/renders.jl pack/packing.png   # just one
```

`rattlers.png` rings the twelve particles `ContactCount()` removes, which is the `rings`
keyword of `render_frame!`.

## The movies

Five movies are recorded by a `pack()` run and scripted in `runs/movies.jl`; each run also
writes its poster frame:

```bash
julia --project=. docs/figures/runs/movies.jl
```

The other five (`boundary/periodic_wrap`, `boundary/walls_bounce`,
`boundary/periodic_vs_walls`, `friction_model/rolling`, `movie/shading_side_by_side`) are
scenarios with a launched particle, a held pair or two shadings side by side. `pack()`
compresses from a random start and exposes no initial velocity, so those scripts need an
initial-state hook in the package first; their frames are the ones already in the repository.
