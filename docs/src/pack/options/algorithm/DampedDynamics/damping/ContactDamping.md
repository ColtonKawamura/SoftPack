# `ContactDamping()`

*Up:* [`damping`](index.md)

The dashpot coefficient follows the contact time [Agnolin2007], [Gilabert2007]:

$$\gamma_n = 2 \zeta_n \sqrt{k_n M_n}, \qquad \gamma_t = 2 \zeta_t \sqrt{k_t M_t},$$

with $M_n$ the reduced mass of the pair and $M_t$ the tangential effective mass. The
default ratio is $\zeta = 0.98$ for both directions, close to critical damping: the
contact is almost critically damped, so it neither rings nor crawls.

The tangential mass includes the particle's rotation,
$M_t = M_n/(1 + 1/\kappa)$ with $\kappa = 1/2$ for a disk and $2/5$ for a sphere, because
the tangential spring turns the particles as well as translating them. With equal masses
the coefficient is proportional to $\sqrt{k}$ for both directions, so `ContactDamping` on a
single contact law gives a stiffness-proportional damping matrix, $\Gamma \propto K$, and
the dashpots scale with the stiffness when the stiffness changes.

With friction, a contact that is sliding drops its tangential dashpot: the tangential
force is on the Coulomb cap, so a tangential velocity cannot do work against it.

## What it looks like

![ContactDamping() highlighted against the other two](damping-blue.png)

*The same run with ContactDamping() in color and the other two models grey, at their defaults. The model's own decay rate is what sets how fast the packing comes to rest; the others are there only for comparison.*

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `normal` | `0.98` | $\zeta_n$, the normal damping ratio |
| `tangential` | `0.98` | $\zeta_t$, the tangential damping ratio |
| `tangential_mass` | `:with_rotation` | $M_t$ includes rotation; `:pair` uses the pair mass |
| `attractive` | `false` | whether the dashpot can pull |
| `coulomb_limit` | `:elastic` | which normal force caps the tangential dashpot |

## Example

```julia
using SoftPack                     # load the package

packing = pack(                    # run the packing
    algorithm = DampedDynamics(    # damped dynamics
        damping = ContactDamping(  # dashpot scaled by the contact time
            normal = 0.98,         # normal damping ratio
            tangential = 0.98,     # tangential damping ratio
        ),                         # end of ContactDamping call
    ),                             # end of DampedDynamics call
    particles_count = 64,          # small, fast example
    seed = 1,                      # fixed random seed
)                                  # end of pack call
packing.converged                  # true if the run met the stopping test
```

## References

- **[Agnolin2007]** Ivana Agnolin, Jean-Noël Roux (2007). *Internal states of model isotropic granular packings. I. Assembling process, geometry, and contact networks*. Physical Review E **76**, 061302. [doi:10.1103/physreve.76.061302](https://doi.org/10.1103/physreve.76.061302).
- **[Gilabert2007]** F. A. Gilabert, J.-N. Roux, A. Castellanos (2007). *Computer simulation of model cohesive powders: Influence of assembling procedure and contact laws on low consolidation states*. Physical Review E **75**, 011303. [doi:10.1103/physreve.75.011303](https://doi.org/10.1103/physreve.75.011303).
