# `RelativeVelocityDamping()`

*Up:* [`damping`](index.md)

One dashpot on the full relative velocity, normal and tangential at once [Vagberg2014]:

$$f_\text{damp} = -M r \, v_\text{rel},$$

with a single rate $r$ (default 0.5). Because the force follows the velocity vector rather
than the contact normal, it damps sliding and approach together and needs no separate
tangential spring.

It is the simplest model to reason about and the one that most resembles a viscous fluid;
it is not the model of a contact, so its damping does not scale with the stiffness.

## What it looks like

![RelativeVelocityDamping() highlighted against the other two](damping-purple.png)

*The same run with RelativeVelocityDamping() in color and the other two models grey, at their defaults. The model's own decay rate is what sets how fast the packing comes to rest; the others are there only for comparison.*

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `rate` | `0.5` | $r$, the damping rate |
| `attractive` | `false` | whether the dashpot can pull |
| `coulomb_limit` | `:elastic` | which normal force caps the tangential part |

## Example

```julia
using SoftPack                              # load the package

packing = pack(                             # run the packing
    algorithm = DampedDynamics(             # damped dynamics
        damping = RelativeVelocityDamping(  # one dashpot on the relative velocity
            rate = 0.5,                     # dashpot rate, inverse time
        ),                                  # end of RelativeVelocityDamping call
    ),                                      # end of DampedDynamics call
    particles_count = 64,                   # small, fast example
    seed = 1,                               # fixed random seed
)                                           # end of pack call
packing.converged                           # true if the run met the stopping test
```

## References

- **[Vagberg2014]** Daniel Vågberg, Peter Olsson, S. Teitel (2014). *Dissipation and Rheology of Sheared Soft-Core Frictionless Disks Below Jamming*. Physical Review Letters **112**, 208303. [doi:10.1103/PhysRevLett.112.208303](https://doi.org/10.1103/PhysRevLett.112.208303). arXiv:1311.4902.
