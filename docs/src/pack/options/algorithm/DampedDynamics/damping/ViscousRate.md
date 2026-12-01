# `ViscousRate()`

*Up:* [`damping`](index.md)

The dashpot is a fixed rate per unit mass [Santos2024]:

$$\gamma_n = M_n r_n, \qquad \gamma_t = M_t r_t,$$

with $r$ in inverse time. Because the coefficient does not depend on the stiffness, it does
not change when the contact law or the stiffness changes, which makes it the right choice
when you want a relaxation time you control rather than one the contact sets.

The default rate is 0.5 for both directions, a damping time of two in reduced units.

![ViscousRate() highlighted against the other two](damping-orange.svg)

*The same run with ViscousRate() in color and the other two models gray, at their defaults. The model's own decay rate is what sets how fast the packing comes to rest; the others are there only for comparison.*

## Call

```julia
pack(                            # run the packing
    algorithm = DampedDynamics(  # velocity Verlet with contact dashpots
        damping = ViscousRate()  # a fixed damping rate per unit mass
    )                            # end of DampedDynamics call
)                                # end of pack call
```

This is the same as calling:

```julia
pack(                                  # run the packing
    algorithm = DampedDynamics(        # velocity Verlet with contact dashpots
        damping = ViscousRate(         # a fixed damping rate per unit mass
            normal        = 0.5,       # normal rate r_n
            tangential    = 0.5,       # tangential rate r_t
            attractive    = false,     # the dashpot cannot pull
            coulomb_limit = :elastic,  # caps the tangential dashpot
        )                              # end of ViscousRate call
    )                                  # end of DampedDynamics call
)                                      # end of pack call
```

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `normal` | `0.5` | $r_n$, the normal rate |
| `tangential` | `0.5` | $r_t$, the tangential rate |
| `attractive` | `false` | whether the dashpot can pull |
| `coulomb_limit` | `:elastic` | which normal force caps the tangential dashpot |

## Parameter combinations

```julia
pack(                            # run the packing
    algorithm = DampedDynamics(  # velocity Verlet with contact dashpots
        damping = ViscousRate(   # a fixed damping rate
            normal = 0.2,        # a weaker normal rate
        )                        # end of ViscousRate call
    )                            # end of DampedDynamics call
)                                # end of pack call
```

- `normal = 0.2` — a weaker normal dashpot, so the packing relaxes more slowly and keeps more kinetic energy.
- `tangential`, `attractive` and `coulomb_limit` are not given, so they keep their defaults.

## Example

```julia
using SoftPack                   # load the package

packing = pack(                  # run the packing
    algorithm = DampedDynamics(  # damped dynamics
        damping = ViscousRate(   # dashpot at a fixed rate per mass
            normal = 0.5,        # normal rate, inverse time
            tangential = 0.5,    # tangential rate, inverse time
        ),                       # end of ViscousRate call
    ),                           # end of DampedDynamics call
    particles_count = 64,        # small, fast example
    seed = 1,                    # fixed random seed
)                                # end of pack call
packing.converged                # true if the run met the stopping test
```

## References

- **[Santos2024]** A. P. Santos, Ishan Srivastava, Leonardo E. Silbert, Jeremy B. Lechman, Gary S. Grest (2024). *Protocol-dependent frictional granular jamming simulations: cyclical, compression, and expansion*. Frontiers in Soft Matter **3**, 1326756. [doi:10.3389/frsfm.2023.1326756](https://doi.org/10.3389/frsfm.2023.1326756).
