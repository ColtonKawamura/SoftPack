# `drag_model`

*Up:* [`DampedDynamics`](../index.md)

Stokes drag is a body force on every particle, proportional to its velocity, as if the
packing sat in a viscous fluid. The drag model is a **SoftPack choice**; it is
the standard Stokes drag. It is separate from the contact dashpots: the
dashpots act only where two particles touch, while drag acts on every particle, including
one that touches nothing.

Drag is the tool that fixes the long tail of damped dynamics: a free particle that the
contact dashpots cannot slow down is brought to rest by the drag.

## Call

```julia
pack(                            # run the packing
    algorithm = DampedDynamics(  # velocity Verlet with contact dashpots
        drag_model = nothing     # no body drag (default)
    )                            # end of DampedDynamics call
)                                # end of pack call
```

## Choices

| Choice | Default |
|:---|:---|
| `nothing` | **default** |
| [`StokesDrag()`](StokesDrag.md) |  |

## Parameter combinations

```julia
pack(                                                      # run the packing
    algorithm = DampedDynamics(                            # velocity Verlet with contact dashpots
        drag_model = StokesDrag(rate_drag_velocity = 1.0)  # body drag on every particle
    )                                                      # end of DampedDynamics call
)                                                          # end of pack call
```

- `drag_model = StokesDrag(rate_drag_velocity = 1.0)` — a force on every particle
  proportional to its velocity, including particles that touch nothing.
- `rate_drag_spin` and `active_during` are not given, so the spin uses the same rate and the
  drag acts during the whole run.

## Example

```julia
using SoftPack                   # load the package

packing = pack(                        # run the packing
    algorithm = DampedDynamics(        # damped dynamics
        drag_model = StokesDrag(       # Stokes drag on every particle
            rate_drag_velocity = 1.0,  # drag rate on the velocity
        ),                             # end of StokesDrag call
    ),                                 # end of DampedDynamics call
    particles_number = 64,             # small, fast example
    seed = 1,                          # fixed random seed
)                                      # end of pack call
packing.converged                      # true if the run met the stopping test
```
