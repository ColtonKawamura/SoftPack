# `steps_number_max`

*Up:* [Available options](index.md)

The cap on the number of integration steps in one call is a **SoftPack choice**. A run that
reaches it stops with `stop_reason = :steps_number_max` and `converged = false`, and the
packing it has reached is returned; `failure_action` decides whether that is a warning or an
error.

The count starts at the step the call begins, not at step 0 of the run, so on a restart
`steps_number_max` is that many further steps counted from the step the restart resumes at
(the start of an interrupted compression trial, or the stop step for a file written between
trials): a new budget, not a running total. A run resumed with `steps_number_max = 10^7` may
take $10^7$ more steps whatever it already spent. Left out of a restart, `steps_number_max`
keeps the value stored in the file, which is still a fresh budget counted from the step the
restart resumes at.

The cap exists so a run that cannot converge ends instead of running forever. It is not a
target: a run that converges uses whatever it needs, and the default $10^7$ is high enough
that a normal run never reaches it. The default packing needs 87,757 steps (seed 1).

If a run does reach the cap, the useful next steps are to look at the pressure and the
residual in the result, loosen the tolerance, or continue from a restart file with a higher
cap.

![A run stopped by the step cap](steps-number-max.svg)

*A 128-disk run with `steps_number_max = 5000`, stopped by the cap: the pressure is still
$1.2 \times 10^{-5}$, an order of magnitude below the target, and the force residual has not
reached $10^{-8}$. The run returns `converged = false` with
`stop_reason = :steps_number_max`; `failure_action` decides whether that is a warning or an
error.*

## Call

```julia
pack(                        # run the packing
    steps_number_max = 10^7  # step budget per call (default)
)                            # end of pack call
```

**Default:** `10^7`

## Options

| Value | Meaning |
|:---|:---|
| any integer | the maximum number of steps |

## Parameter combinations

```julia
pack(                        # run the packing
    steps_number_max = 10^5  # a tighter step budget
)                            # end of pack call
```

- `steps_number_max = 10^5` — a tighter budget, so a hard run stops early with
  `converged = false` and `stop_reason = :steps_number_max`.
- With `failure_action = :warn` that returns the packing and a warning instead of throwing.
- On a restart the same value counts from the step the restart resumes at, so the number
  stored in the file is a fresh budget for every call that continues from it.

## Example

```julia
using SoftPack              # load the package

packing = pack(               # run the packing
    steps_number_max = 10^7,  # cap per call
    particles_number = 256,   # number of particles
    seed = 1,                 # fixed random seed
)                             # end of pack call
packing.steps_number          # steps the call took
```
