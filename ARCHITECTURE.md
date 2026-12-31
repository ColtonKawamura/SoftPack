# SoftPack architecture

Where the code is. Why it is that way is in [DECISIONS.md](DECISIONS.md): every file
header in `src/` names the section (`§N`) that governs it. Section numbers are stable, so
`grep -rn "§8" src` finds the code a decision touches.

## What `pack()` does

```
pack(; keywords...)                            pack.jl
  PackParameters(; keywords...), validate      settings.jl
  restart_packing given?  ->  resume_packing   pack.jl, restart.jl
      reads the file, lets only the run-control keywords change,
      continues compress_to_target!
  draw diameters, reference scales, masses     particles.jl
  place_particles_dilute: random start         initial_state.jl, box.jl
  compute_timestep_start                       timestep.jl
  ParticleSystem (positions, state, forces)    contacts.jl, neighbors.jl
  RunControl (step counter, schedules)         control.jl
  compress_to_target!                          compression.jl
    loop:  shrink the box by the strain from the last accepted state
           run_minimization!
             FIRE            minimize_energy!  fire.jl
             DampedDynamics  relax_damped!     damped.jl, damping.jl
             every step:     evaluate_forces!  contacts.jl
                             is_system_converged  convergence.jl
           pressure in the band      -> done
           pressure below the target -> accept, compress again
           pressure above the target -> reject, halve the strain
           write_checkpoint!: restart file when its schedule is due   control.jl
  finish_packing                               pack.jl
    find_rattlers                              rattlers.jl
    Packing                                    packing.jl
    restart file, movie                        restart.jl, movie.jl
write_packing, write_lammps                    output.jl
```

A run that stops short (step budget, strain step too small, target out of reach) returns a
`Packing` with `converged = false` and a `stop_reason`; it does not throw.

## Files

`src/SoftPack.jl` includes them in this order, which is also the dependency order.

| File | § | Owns |
|---|---|---|
| `settings.jl` | 0, 1 | every setting type (`ContactLaw`, `FrictionModel`, `Algorithm`, ...), `PackParameters` (its defaults, and `keywords_given`, the keywords the caller set), `validate_*`, `throw_not_implemented` |
| `particles.jl` | 3, 4 | diameters, reference scales, masses, moments of inertia |
| `box.jl` | 2 | periodic square or cube box, rotation and vector helpers, `sum_in_order` |
| `neighbors.jl` | 7 | Verlet list on a cell grid; carries the contact history (tangential spring, sliding flag) |
| `contacts.jl` | 7 | `ParticleSystem` (all particle state), the force model, `ContactTable`, `evaluate_forces!`, `compute_pressure_contact`, the threaded pair loop |
| `initial_state.jl` | 2 | `place_particles_dilute`, random sequential addition |
| `timestep.jl` | 12 | starting time step, stability check |
| `convergence.jl` | 5 | `RunState`, `ConvergenceContext`, one `is_system_converged` method per test |
| `control.jl` | 2, 6, 11 | `RunControl`, `CompressionState` (what a restart needs), recording schedules, `write_checkpoint!` |
| `damping.jl` | 8 | dashpot coefficients, Stokes drag, the damping matrix |
| `fire.jl` | 14 | FIRE 2.0, one minimization at a fixed box |
| `damped.jl` | 8 | `DampedDynamics`, the three integrators |
| `compression.jl` | 2 | `compress_to_target!`, the outer loop to the target pressure |
| `packing.jl` | 11 | `Packing`, the value `pack()` returns, and `PackingError` |
| `rattlers.jl` | 9 | `find_rattlers`, `contacts_number_per_particle` |
| `restart.jl` | 6 | the HDF5 restart file, `write_state` and `read_state`, the settings round trip |
| `output.jl` | 11 | `write_packing` (HDF5 or CSV), `write_lammps` |
| `movie.jl` | 11 | PPM frames, the colors of a frame, the rotation marker, `rings`, ffmpeg |
| `plot.jl` | 11 | figures as SVG: `figure`, `axis!`, `lines!`, `scatter!`, `band!`, `text!`, `arrow!`, `threshold!`, `legend!`, `save`, `estimate_text_width`, and the label typesetter |
| `pack.jl` | 1, 2, 6 | `pack`, `resume_packing`, `finish_packing`, `read_softpack_commit`, `read_design_revision` |

## Rules the code keeps

- **The force model never sees a velocity** (§7, §8). Damping belongs to the algorithm;
  `contacts.jl` hands out the `ContactTable` and nothing else.
- **One table, many readers.** The pressure, the convergence tests, the rattler rules and
  the dashpots all read `ContactTable`. None of them recompute contacts.
- **Sums that feed the trajectory use `sum_in_order`** (§10). Base's `sum` may reorder
  additions, and a last-bit change sends FIRE down another path, so a seed would stop
  giving the same packing across Julia versions.
- **A restart continues the same trajectory** (§6). The file holds the state the current
  compression trial started from, the step at which that trial began, and the contact
  history of that moment, for pairs and walls. Each trial's FIRE minimizer starts fresh, so
  no FIRE state is stored. A file whose run had not converged and whose
  `convergence_criteria` and `tolerance_pressure` are the stored ones repeats its trial
  without evaluating the forces first, because an evaluation updates the friction springs:
  `resume_packing` uses the stored `converged`. A changed tolerance or a finished packing
  evaluates the forces again. Any new piece of run state has to go into `write_state` and
  `read_state` too.
- **A threaded run is reproducible at its own thread count**, not across counts, so a run
  keeps the count it resolved (§7).
- **Open choices are marked `PROVISIONAL` in the source.** `grep -rn PROVISIONAL src`
  lists them; each one is a decision still open in `DECISIONS.md`.

## Adding or changing a setting

A setting is more than its type. Touch every place that applies:

1. `DECISIONS.md`: the call, the default, the reason and the source (§0 first).
2. `settings.jl`: the type and its `validate_*`; `throw_not_implemented` for values refused.
3. The file that uses it (the table above says which).
4. `restart.jl`: the `parse_*` function for its kind of setting, so it survives a restart
   (writing needs nothing: every field of the type is stored under its own name). The test
   "every serializable setting survives the restart round trip" covers this.
5. `test/runtests.jl`, with the section number in the test name.
6. `benchmarks/factorial.jl` (a new discrete axis) and `benchmarks/coverage.jl` (one run).
7. The docs-site page under `docs/src/pack/options/`, and the wiki page for the section.

## Tests, benchmarks, docs

- `test/runtests.jl`: the suite, run by CI on three operating systems and Julia 1.10 and
  current. `test/jet.jl` is a type-inference report, not a gate.
- `benchmarks/`: `factorial.jl` crosses every discrete axis (a machine-checkable spec for
  a change), `paper_figures/` reproduces the published O'Hern and Silbert results from
  `paper_benchmarks.csv` (the five figures, the fit, friction and finite-size tables,
  and the scorecard; `force_network.jl` draws the force-network triptych),
  `cross_code.jl` checks the forces against LAMMPS, and `shear_modulus.jl` attaches the
  shear-stability test of Dagois-Bohy et al. (2012) to every packing of the factorial
  grid through its `ATTEMPT_OBSERVER` hook (`factorial_grid.jl` holds the settings both
  scripts share; `shear_modulus_analyze.jl` makes its figures and tables).
- `docs/figures/`: one run script, one CSV and one figure script for every plot on the
  site. `julia --project=. docs/figures/fig_<name>.jl` redraws a figure from its committed
  CSV; `julia --project=. docs/figures/runs/<name>.jl` remeasures that CSV with a real
  `pack()` run. The figures themselves are SVG written by `src/plot.jl`.
- `docs/`: `make.jl` builds the Documenter site from `docs/src/`. `SPEC.md`,
  `ARCHITECTURE.md` and `DECISIONS.md` sit at the repository root and are read on GitHub,
  not built. The wiki is a separate repository (`SoftPack.wiki`) with one page per section
  of `DECISIONS.md`.
