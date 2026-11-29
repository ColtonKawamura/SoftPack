# Full-factorial sweep

`factorial.jl` is the exhaustive companion to `coverage.jl`. It crosses every discrete
axis of `pack()` in complete factorial blocks at a small packing size (N = 32 in 2D,
N = 64 in 3D), samples the full cross product at random, and round-trips the restart
settings through TOML. The point is to find interaction bugs, not to make production
packings.

```
julia --project=. benchmarks/factorial.jl all
```

Each attempt appends one CSV row as soon as it ends, so a killed process keeps every
finished row. `FACTORIAL_CSV=<path>` redirects the rows. Statuses are `ok`,
`nonconverged` (returned but did not meet the stopping rule in the step budget),
`refused` (a documented geometric limit or an input that must be rejected), `invalid`
(returned with a non-physical or internally inconsistent number), and `error` (threw
when it should not have).

## What each block varies

| Block | Attempts | Full cross product |
|---|---:|---|
| `physics` | 336 | dimension x size rule (bidisperse, polydisperse, monodisperse, explicit diameters) x contact/friction (7 legal pairs) x mass x boundary |
| `algorithm` | 384 | FIRE and the three damped-dynamics integrators x four damping models x three drag choices x friction on/off x dimension x boundary |
| `convergence` | 1120 | five convergence tests x seven rattler rules (including `nothing` and a user function) x four algorithms x friction on/off x dimension x boundary |
| `protocol` | 64 | initial packing fraction x strain step x dimension x boundary |
| `timestep` | 56 | four collision-time fractions plus three fixed steps x friction x dimension x boundary |
| `targets` | 48 | target pressure x pressure tolerance x force tolerance x dimension |
| `sizes` | 70 | bidisperse ratio and small fraction, polydisperse spread and mean, monodisperse diameter, and four explicit diameter patterns, x dimension |
| `small` | 72 | N = 2, 3, 4, 8, 16, 32 x dimension x boundary x friction, five seeds, and an explicit diameter list whose length differs from `particles_count` |
| `stiffness` | 24 | Hookean/Hertzian x three stiffnesses x dimension x friction |
| `friction` | 40 | contact law x CundallStrack matched/numeric ratio and Mindlin x friction coefficient x dimension |
| `deep` | 150 | a random sample of the full cross product, with convergence and the step rule held fixed so the sample reaches compression, rattlers and output |
| `serialization` | 250 | random `PackParams` values through `settings_toml` and back, every field compared structurally |
| `recording` | 58 | snapshots, restart file, movie and all three, x boundary x friction x dimension, plus the `write_packing` format/compression/rattlers/overwrite matrix |
| `restart` | 48 | mid-run restart files and final HDF5 files, x dimension x boundary x friction x FIRE/DD |
| `determinism` | 10 | every representative setting run twice and compared bit for bit |

The last full run made **2730 attempts: 1433 `ok`, 1279 `nonconverged`, 18 `refused`,
and no `invalid` or `error` rows**. The nonconverged rows are settings the sweep
deliberately drives past a short step budget: `DampedDynamics` at a 1e-2 force tolerance,
the strict convergence tests, fixed steps that are too large or too small, and the
300-step first runs that write a mid-run restart file. They are not failures of the
code.

The 18 refusals are periodic systems whose jamming box is too small for the
nearest-image guard: N <= 4 in every dimension, N = 8 in 2D/3D, and N = 16 in 3D with
the default bidisperse mixture. The guard is deliberate (design card T-c822); `Walls()`
or more particles works.

## What the sweep found and fixed

The full cross product itself came back clean: 336/336 physics combinations, all 48
target combinations, all 40 friction combinations, all 70 size combinations, all 58
recording combinations and all 10 determinism pairs passed. The bugs were in the
restart settings serializer, which the factorial's `serialization` block and the
targeted round-trip tests expose:

1. **`ForceFloor` came back as `Unresolved` after a restart.** Both rules serialize a
   `floor` and a `cone_test`, and the reader could not tell them apart, so a restart
   silently changed the rattler rule. The writer now stores a `type` tag for every
   rattler rule, and the reader dispatches on it while still reading old untagged files.
2. **`RestartTest` lost its keywords.** `watch`, `growth` and `energy_tolerance` were
   written as a bare `restart = true`, so a restart reset them to 2000, 2.0 and 1e-8.
   All three are now stored and restored.
3. **`FIRE` lost `displacement_max`.** The setting was written but the reader did not
   pass it, so a restart silently used the 0.1 default. The reader now restores it, with
   a fallback for old files.

Each fix has a regression test, including an end-to-end restart file that uses all
three non-default settings. `Pkg.test()` passes 299 tests.

## Limits

A literal cartesian product of every numeric setting is not finite: stiffnesses,
radii, damping ratios and step sizes are continuous. The blocks above cross every
discrete setting and a representative grid of each numeric one; the `deep` block
samples the full cross product at random, and `serialization` covers the settings
storage independently of any run. If a bug needs an untried numeric corner, add it to
the relevant block and rerun.

The raw rows are in `factorial.csv`; the failure list and geometric refusals are printed
at the end of the run.
