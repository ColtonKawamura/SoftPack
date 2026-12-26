# `Density()`

*Up:* [`mass_rule`](index.md)

The mass follows from a material density and the particle's size [LAMMPSset]:

$$m_i = \rho \frac{\pi d_i^2}{4} \quad \text{(2D)}, \qquad m_i = \rho \frac{\pi d_i^3}{6} \quad \text{(3D)}.$$

The mass reference $m_\text{ref}$ is the mean of the masses, so a polydisperse mixture
keeps the same average inertia as an equal-mass run and the time step stays comparable.
With $\rho = 1$ the small particle ($d = 1$) has mass 0.785 and the large one
($d = 1.4$) mass 1.539 in 2D.

`Density()` is the physical choice when the mixture has more than one size and the
dynamics of the two species should follow their volume, for example when comparing with a
granular experiment made of one material.

![Mass against diameter, Density highlighted](mass.svg)

*`Density(1)` gives each particle the mass of its own area in 2D (orange): the large of the default mixture is twice as heavy as the small one. Choose it when the mass distribution should follow the size distribution, as in a real granular material.*

## Call

```julia
pack(                      # run the packing
    mass_rule = Density()  # mass from a material density
)                          # end of pack call
```

This is the same as calling:

```julia
pack(                     # run the packing
    mass_rule = Density(  # mass from a material density
        density = 1.0,    # material density rho
    )                     # end of Density call
)                         # end of pack call
```

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `density` | `1.0` | the material density $\rho$, in reduced units |

Both `Density()` and `Density(density = 2.0)` work.

There is no `shape` keyword: the particle shape follows the dimension, disks in 2D and
spheres in 3D. Other shapes are on the [Roadmap](../../../roadmap.md).

## Parameter combinations

```julia
pack(                     # run the packing
    mass_rule = Density(  # mass from a material density
        density = 2.0,    # twice the material density
    )                     # end of Density call
)                         # end of pack call
```

- `density = 2.0` — every mass doubles, and the mass unit is the mean mass, which doubles with them, so the packing is unchanged.
- The density sets the mass contrast between sizes; its value only sets the unit.

## Example

```julia
using SoftPack               # load the package

packing = pack(              # run the packing
    mass_rule = Density(     # mass from a material density
        density = 1.0,       # m_i = rho pi d_i^2/4 in 2D
    ),                       # end of Density call
    particles_number = 256,  # number of particles
    seed = 1,                # fixed random seed
)                            # end of pack call
packing.masses               # the particle masses
```

## References

- **[LAMMPSset]** LAMMPS developers. *LAMMPS documentation: set command*. <https://docs.lammps.org/set.html>. Accessed 2026-11-18.
