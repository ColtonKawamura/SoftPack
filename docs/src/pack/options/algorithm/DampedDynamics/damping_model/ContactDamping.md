# `ContactDamping()`

*Up:* [`damping_model`](index.md)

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

![ContactDamping() highlighted against the other two](damping-blue.svg)

*The same run with ContactDamping() in color and the other two models gray, at their
defaults. The model's own decay rate is what sets how fast the packing comes to rest; the
others are there only for comparison.*

## Call

```julia
pack(                                     # run the packing
    algorithm = DampedDynamics(           # velocity Verlet with contact dashpots
        damping_model = ContactDamping()  # contact dashpots from a restitution
    )                                     # end of DampedDynamics call
)                                         # end of pack call
```

This is the same as calling:

```julia
pack(                                                   # run the packing
    algorithm = DampedDynamics(                         # velocity Verlet with contact dashpots
        damping_model = ContactDamping(                 # contact dashpots from a restitution
            ratio_damping_normal     = 0.98,            # normal damping ratio zeta_n
            ratio_damping_tangential = 0.98,            # tangential damping ratio zeta_t
            mass_tangential          = :with_rotation,  # the tangential mass includes rotation
            allow_attraction         = false,           # the dashpot cannot pull
            limit_coulomb            = :elastic,        # caps the tangential dashpot
        )                                               # end of ContactDamping call
    )                                                   # end of DampedDynamics call
)                                                       # end of pack call
```

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `ratio_damping_normal` | `0.98` | $\zeta_n$, the normal damping ratio |
| `ratio_damping_tangential` | `0.98` | $\zeta_t$, the tangential damping ratio |
| `mass_tangential` | `:with_rotation` | $M_t$ includes rotation; `:pair` uses the pair mass |
| `allow_attraction` | `false` | whether the dashpot can pull |
| `limit_coulomb` | `:elastic` | which normal force caps the tangential dashpot |

## Parameter combinations

```julia
pack(                                        # run the packing
    algorithm = DampedDynamics(              # velocity Verlet with contact dashpots
        damping_model = ContactDamping(      # contact dashpots from a restitution
            ratio_damping_normal     = 0.9,  # a more lossy normal contact
            ratio_damping_tangential = 0.9,  # a more lossy tangential contact
        )                                    # end of ContactDamping call
    )                                        # end of DampedDynamics call
)                                            # end of pack call
```

- `ratio_damping_normal = 0.9` and `ratio_damping_tangential = 0.9` — a restitution of 0.9
  in both directions removes energy faster than the default 0.98.
- `mass_tangential`, `allow_attraction` and `limit_coulomb` are not given, so they keep
  their defaults.

```julia
pack(                                    # run the packing
    algorithm = DampedDynamics(          # velocity Verlet with contact dashpots
        damping_model = ContactDamping(  # contact dashpots from a restitution
            allow_attraction = true,     # the dashpot may pull
        )                                # end of ContactDamping call
    )                                    # end of DampedDynamics call
)                                        # end of pack call
```

- `allow_attraction = true` — the dashpot acts on separation as well as approach, so it can
  hold two particles together.
- It is not an adhesion model: only the sign of the damping force changes.

## Example

```julia
using SoftPack                     # load the package

packing = pack(                               # run the packing
    algorithm = DampedDynamics(               # damped dynamics
        damping_model = ContactDamping(       # dashpot scaled by the contact time
            ratio_damping_normal = 0.98,      # normal damping ratio
            ratio_damping_tangential = 0.98,  # tangential damping ratio
        ),                                    # end of ContactDamping call
    ),                                        # end of DampedDynamics call
    particles_number = 64,                    # small, fast example
    seed = 1,                                 # fixed random seed
)                                             # end of pack call
packing.converged                             # true if the run met the stopping test
```

## References

- **[Agnolin2007]** Ivana Agnolin, Jean-Noël Roux (2007). *Internal states of model
  isotropic granular packings. I. Assembling process, geometry, and contact networks*.
  Physical Review E **76**, 061302.
  [doi:10.1103/physreve.76.061302](https://doi.org/10.1103/physreve.76.061302).
- **[Gilabert2007]** F. A. Gilabert, J.-N. Roux, A. Castellanos (2007). *Computer simulation
  of model cohesive powders: Influence of assembling procedure and contact laws on low
  consolidation states*. Physical Review E **75**, 011303.
  [doi:10.1103/physreve.75.011303](https://doi.org/10.1103/physreve.75.011303).
