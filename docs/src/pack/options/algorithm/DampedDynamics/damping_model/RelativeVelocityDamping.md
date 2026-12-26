# `RelativeVelocityDamping()`

*Up:* [`damping_model`](index.md)

One dashpot on the full relative velocity, normal and tangential at once [Vagberg2014]:

$$f_\text{damp} = -M r \, v_\text{rel},$$

with a single rate $r$ (default 0.5). Because the force follows the velocity vector rather
than the contact normal, it damps sliding and approach together and needs no separate
tangential spring.

It is the simplest model to reason about and the one that most resembles a viscous fluid;
it is not the model of a contact, so its damping does not scale with the stiffness.

![RelativeVelocityDamping() highlighted against the other two](damping-purple.svg)

*The same run with RelativeVelocityDamping() in color and the other two models gray, at
their defaults. The model's own decay rate is what sets how fast the packing comes to rest;
the others are there only for comparison.*

## Call

```julia
pack(                                              # run the packing
    algorithm = DampedDynamics(                    # velocity Verlet with contact dashpots
        damping_model = RelativeVelocityDamping()  # one rate on the full relative velocity
    )                                              # end of DampedDynamics call
)                                                  # end of pack call
```

This is the same as calling:

```julia
pack(                                             # run the packing
    algorithm = DampedDynamics(                   # velocity Verlet with contact dashpots
        damping_model = RelativeVelocityDamping(  # one rate on the full relative velocity
            rate_damping     = 0.5,               # damping rate r
            allow_attraction = false,             # the dashpot cannot pull
            limit_coulomb    = :elastic,          # caps the tangential part
        )                                         # end of RelativeVelocityDamping call
    )                                             # end of DampedDynamics call
)                                                 # end of pack call
```

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `rate_damping` | `0.5` | $r$, the damping rate |
| `allow_attraction` | `false` | whether the dashpot can pull |
| `limit_coulomb` | `:elastic` | which normal force caps the tangential part |

## Parameter combinations

```julia
pack(                                             # run the packing
    algorithm = DampedDynamics(                   # velocity Verlet with contact dashpots
        damping_model = RelativeVelocityDamping(  # one rate on the full relative velocity
            rate_damping = 0.2,                   # a weaker damping rate
        )                                         # end of RelativeVelocityDamping call
    )                                             # end of DampedDynamics call
)                                                 # end of pack call
```

- `rate_damping = 0.2` — a weaker dashpot on the full relative velocity, so energy leaves
  more slowly.
- `allow_attraction` and `limit_coulomb` are not given, so they keep their defaults.

## Example

```julia
using SoftPack                              # load the package

packing = pack(                                   # run the packing
    algorithm = DampedDynamics(                   # damped dynamics
        damping_model = RelativeVelocityDamping(  # one dashpot on the relative velocity
            rate_damping = 0.5,                   # dashpot rate, inverse time
        ),                                        # end of RelativeVelocityDamping call
    ),                                            # end of DampedDynamics call
    particles_number = 64,                        # small, fast example
    seed = 1,                                     # fixed random seed
)                                                 # end of pack call
packing.converged                                 # true if the run met the stopping test
```

## References

- **[Vagberg2014]** Daniel Vågberg, Peter Olsson, S. Teitel (2014). *Dissipation and
  Rheology of Sheared Soft-Core Frictionless Disks Below Jamming*. Physical Review Letters
  **112**, 208303.
  [doi:10.1103/PhysRevLett.112.208303](https://doi.org/10.1103/PhysRevLett.112.208303).
  arXiv:1311.4902.
