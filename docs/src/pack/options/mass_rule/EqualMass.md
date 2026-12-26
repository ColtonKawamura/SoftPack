# `EqualMass()`

*Up:* [`mass_rule`](index.md)

Every particle has the same mass, $m = 1$ by default [OHern2003]. The mass reference
$m_\text{ref}$ is that mass, so the run's reduced units are the ones of a single
monodisperse species.

## Call

```julia
pack(                        # run the packing
    mass_rule = EqualMass()  # every particle has mass 1
)                            # end of pack call
```

This is the same as calling:

```julia
pack(                       # run the packing
    mass_rule = EqualMass(  # every particle has mass 1
        mass = 1.0,         # the mass of every particle
    )                       # end of EqualMass call
)                           # end of pack call
```

## Why it is the default

Equal masses are the usual choice for frictionless packings, where rotation does not
enter. They also make contact damping simpler: with the matched damping ratio
$\gamma_n = 2\zeta_n\sqrt{k_n M_n}$, the reduced mass $M_n$ is the same for every pair and
the dashpot constant is proportional to $\sqrt{k_n}$, so a run with equal masses and one
contact law has a stiffness-proportional damping, $\Gamma \propto K$.

![Mass against diameter, EqualMass highlighted](mass.svg)

*`EqualMass(1)` puts every diameter on the same mass (blue). It is the default because it keeps the elastic time scale identical for every particle, so the time step is set by one number instead of by the smallest particle.*

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `mass` | `1.0` | the mass of every particle, in reduced units |

Both `EqualMass()` and `EqualMass(mass = 2.0)` work.

## Parameter combinations

```julia
pack(                       # run the packing
    mass_rule = EqualMass(  # every particle has mass 2
        mass = 2.0,         # every particle has mass 2
    )                       # end of EqualMass call
)                           # end of pack call
```

- `mass = 2.0` — every particle is twice as heavy, and the mass unit is that same value, so the packing is unchanged.
- Only the unit statements move: a time is then in $\sqrt{2\,m_\text{ref}/k}$.

## Example

```julia
using SoftPack               # load the package

packing = pack(              # run the packing
    mass_rule = EqualMass(   # the same mass for every particle
        mass = 1.0,          # every particle has mass 1
    ),                       # end of EqualMass call
    particles_number = 256,  # number of particles
    seed = 1,                # fixed random seed
)                            # end of pack call
packing.masses[1]            # first particle's mass
```

## References

- **[OHern2003]** Corey S. O’Hern, Leonardo E. Silbert, Andrea J. Liu, Sidney R. Nagel (2003). *Jamming at zero temperature and zero applied stress: The epitome of disorder*. Physical Review E **68**, 011306. [doi:10.1103/physreve.68.011306](https://doi.org/10.1103/physreve.68.011306).
