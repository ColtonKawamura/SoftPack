# `timestep`

*Up:* [Available options](../index.md)

The starting time step [Silbert2001], [OSullivan2004]. FIRE starts at it and adapts it as it goes; damped dynamics keeps
it fixed for the whole run. It is chosen from the shortest contact time of the lightest
pair, so that the fastest oscillation in the packing is resolved.

The default rule is `CollisionTime()`, which scales the elastic contact time. A number is
also accepted; it is interpreted in units of $\sqrt{m_{\mathrm{min}}/k}$.

![Two fixed time steps on the same run](timestep.svg)

*The mean kinetic energy through the same 128-disk run with a fixed step of $0.05\,\tau$ (blue) and $0.5\,\tau$ (red), where $\tau = \sqrt{m/k}$. The coarse step resolves the collision badly: the energy floors ten orders of magnitude higher and the run reaches `steps_number_max` without meeting the force test. The `CollisionTime()` default keeps the step at $1/50$ of the contact time for this reason.*

## Call

```julia
pack(                           # run the packing
    timestep = CollisionTime()  # time step from the collision time (default)
)                               # end of pack call
```

**Default:** `CollisionTime()`

## Choices

| Choice | Default |
|:---|:---|
| [`CollisionTime()`](CollisionTime.md) | **default** |
| a number |  |

## Parameter combinations

```julia
pack(                # run the packing
    timestep = 1e-3  # a fixed time step
)                    # end of pack call
```

- `timestep = 1e-3` — a fixed step instead of one derived from the stiffest contact, so it does not adapt when the stiffness or the mass changes.
- A step above the stability limit makes the run unstable rather than slow, so a fixed step needs its own check.

## Example

```julia
using SoftPack               # load the package

packing = pack(              # run the packing
    timestep = 0.02,         # a fixed step, in units of sqrt(m_min/k)
    particles_number = 256,  # number of particles
    seed = 1,                # fixed random seed
)                            # end of pack call
packing.timestep_start       # the initial time step
```

## References

- **[Silbert2001]** Leonardo E. Silbert, Deniz Ertaş, Gary S. Grest, Thomas C. Halsey, Dov Levine, Steven J. Plimpton (2001). *Granular flow down an inclined plane: Bagnold scaling and rheology*. Physical Review E **64**, 051302. [doi:10.1103/physreve.64.051302](https://doi.org/10.1103/physreve.64.051302).
- **[OSullivan2004]** Catherine O'Sullivan, Jonathan D. Bray (2004). *Selecting a suitable time step for discrete element simulations that use the central difference time integration scheme*. Engineering Computations **21**, 278--303. [doi:10.1108/02644400410519794](https://doi.org/10.1108/02644400410519794).
