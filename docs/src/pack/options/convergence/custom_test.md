# Your own test function

*Up:* [`convergence`](index.md)

`convergence` also accepts a function. It is called with a `RunState` after each step and
must return `true` when the packing counts as converged:

The `RunState` carries the live arrays of the run: `positions`, `velocities`, `rotations`,
`spins`, `diameters`, `masses`, `moments_of_inertia`, `forces`, `torques`, the contact arrays
(`contact_first`, `contact_second`, `overlaps`, `normal_forces`, `tangential_forces`), `box_side`,
`boundary`, `pressure`, `step` and `settings`. The arrays are the system's own, so a
function can read them freely; writing to them is possible but unsupported.

The pressure band is still applied on top of your test: a compression step is accepted
only when your function returns `true` and the pressure is inside the band.

## Call

```julia
pack(                      # run the packing
    convergence = my_test  # your own function of the RunState
)                          # end of pack call
```

- `convergence = my_test` — any function of a `RunState` that returns `true` when the packing counts as converged.
- It is called after every step, and the pressure band is still applied on top of it.
- A test that never returns `true` runs until `steps_max`.

## Example

```julia
using SoftPack                                    # load the package

packing = pack(                                   # run the packing
    convergence = state -> state.step >= 10_000,  # your own rule of the RunState
    particles_count = 64,                         # small, fast example
    seed = 1,                                     # fixed random seed
)                                                 # end of pack call
packing.converged                                 # true if the run met the stopping test
```
