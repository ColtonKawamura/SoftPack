# `StokesDrag()`

*Up:* [`drag_model`](index.md)

A drag force and torque proportional to the velocity and the spin (**SoftPack choice**):

$$F_\text{drag} = -a_v M \, v, \qquad \tau_\text{drag} = -a_s I \, \omega,$$

with $a_v$ and $a_s$ rates in inverse time. Both scale with the particle's own mass or
moment of inertia, so the drag does not change the relative motion of a large and a small
particle, only its overall decay.

`active_during = :always` applies the drag for the whole run. `active_during = :compression`
applies it while the box is being compressed and switches it off when the pressure first
lands inside the band; the final minimization then runs without drag, so the packing is
brought to rest by its contacts alone. That is the physically sensible choice when the drag
stands in for the fluid that carried the particles in, but it leaves free particles
drifting, which is why the benchmark runs use `:always` for a tight tolerance.

![Drag on, off, and always on](drag.svg)

*Packing fraction against step for three drag settings on the same 256-disk run, at
`rate_drag_velocity = 2.0`. With no drag (gray) the box compresses. With drag at this rate
the particles are held nearly still, the pressure never reaches the band, and the run stalls
at $\varphi = 0.255$ until `steps_number_max`: both `active_during = :always` (red) and
`active_during = :compression` (blue, hidden under the red) do, because `:compression` only
switches the drag off once the pressure first lies in the band, which this rate never
reaches. A drag run needs a rate weak enough that the compression can still move the
particles.*

## Call

```julia
pack(                                                      # run the packing
    algorithm = DampedDynamics(                            # velocity Verlet with contact dashpots
        drag_model = StokesDrag(rate_drag_velocity = 1.0)  # body drag on every particle
    )                                                      # end of DampedDynamics call
)                                                          # end of pack call
```

This is the same as calling:

```julia
pack(                                      # run the packing
    algorithm = DampedDynamics(            # velocity Verlet with contact dashpots
        drag_model = StokesDrag(           # body drag on every particle
            rate_drag_velocity = 1.0,      # rate on the velocity
            rate_drag_spin     = 1.0,      # rate on the spin
            active_during      = :always,  # drag acts at every step
        )                                  # end of StokesDrag call
    )                                      # end of DampedDynamics call
)                                          # end of pack call
```

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `rate_drag_velocity` | required | $a_v$, the rate on the velocity |
| `rate_drag_spin` | same as `rate_drag_velocity` | $a_s$, the rate on the spin |
| `active_during` | `:always` | `:always` or `:compression` |

## Parameter combinations

```julia
pack(                                      # run the packing
    algorithm = DampedDynamics(            # velocity Verlet with contact dashpots
        drag_model = StokesDrag(           # body drag on every particle
            active_during = :compression,  # drag only while the box is shrinking
        )                                  # end of StokesDrag call
    )                                      # end of DampedDynamics call
)                                          # end of pack call
```

- `active_during = :compression` — the drag acts only while the box is being compressed, so
  the relaxed packing keeps its own dynamics after the last accepted step.
- `rate_drag_velocity` and `rate_drag_spin` are not given, so they keep their defaults of 1.0.

## Example

```julia
using SoftPack                   # load the package

packing = pack(                        # run the packing
    algorithm = DampedDynamics(        # damped dynamics
        drag_model = StokesDrag(       # add Stokes drag
            rate_drag_velocity = 1.0,  # rate on the velocity
            rate_drag_spin = 0.5,      # rate on the spin
            active_during = :always,   # drag on for the whole run
        ),                             # end of StokesDrag call
    ),                                 # end of DampedDynamics call
    particles_number = 64,             # small, fast example
    seed = 1,                          # fixed random seed
)                                      # end of pack call
packing.converged                      # true if the run met the stopping test
```
