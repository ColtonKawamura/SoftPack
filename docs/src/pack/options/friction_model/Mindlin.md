# `Mindlin()`

*Up:* [`friction_model`](index.md)

The Hertz-Mindlin tangential force [Somfai2005], [Shundyak2007]. The tangential stiffness is proportional
to the normal one,

$$k_t = \eta k_n, \qquad \eta = \frac{2(1 - \nu)}{2 - \nu},$$

with $\nu$ the Poisson ratio, so the tangential stiffness grows with the overlap in the
same way the Hertzian normal stiffness does. The Coulomb cap and the sliding rule are the
same as for `CundallStrack()`.

`Mindlin()` needs `Hertzian()` contacts: with a linear normal law the ratio $\eta$ has
nothing to scale. The default Poisson ratio of 0.0 gives $\eta = 1$, equal normal and
tangential stiffness at every overlap.

## Call

```julia
pack(                           # run the packing
    friction_model = Mindlin()  # Hertz-Mindlin tangential contact
)                               # end of pack call
```

This is the same as calling:

```julia
pack(                                # run the packing
    friction_model = Mindlin(        # Hertz-Mindlin tangential contact
        coefficient_friction = 0.5,  # mu in the Coulomb cap
        ratio_poisson        = 0.0,  # nu in eta = 2(1-nu)/(2-nu)
    )                                # end of Mindlin call
)                                    # end of pack call
```

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `coefficient_friction` | `0.5` | $\mu$ in the Coulomb cap |
| `ratio_poisson` | `0.0` | $\nu$ in $\eta = 2(1-\nu)/(2-\nu)$; must lie between -1 and 0.5 |

## Parameter combinations

```julia
pack(                                # run the packing
    friction_model = Mindlin(        # Hertz-Mindlin tangential contact
        coefficient_friction = 0.3,  # a moderate friction coefficient
    )                                # end of Mindlin call
)                                    # end of pack call
```

- `coefficient_friction = 0.3` — a lower cap on the tangential force, so contacts slide sooner than at the default 0.5.
- `ratio_poisson` is not given, so it keeps its default of 0.0.

## Example

```julia
using SoftPack                        # load the package

packing = pack(                       # run the packing
    law_contact = Hertzian(),         # Mindlin needs a Hertzian normal law
    friction_model = Mindlin(         # Hertz-Mindlin tangential spring
        coefficient_friction = 0.3,   # mu = 0.3
        ratio_poisson = 0.0,          # eta = 1, so k_t = k_n
    ),                                # end of Mindlin call
    particles_number = 256,           # number of particles
    seed = 1,                         # fixed random seed
)                                     # end of pack call
packing.contacts_number_per_particle  # mean contacts per particle
```

## References

- **[Somfai2005]** Ellák Somfai, Jean-Noël Roux, Jacco H. Snoeijer, Martin van Hecke, Wim van Saarloos (2005). *Elastic wave propagation in confined granular systems*. Physical Review E **72**, 021301. [doi:10.1103/physreve.72.021301](https://doi.org/10.1103/physreve.72.021301).
- **[Shundyak2007]** Kostya Shundyak, Martin van Hecke, Wim van Saarloos (2007). *Force mobilization and generalized isostaticity in jammed packings of frictional grains*. Physical Review E **75**, 010301. [doi:10.1103/physreve.75.010301](https://doi.org/10.1103/physreve.75.010301).
