# `mass_rule`

*Up:* [Available options](../index.md)

The mass sets the inertia of a particle and, with the stiffness, the elastic time scale of
the run. It does not change the jammed configuration at a given pressure, only how the run
gets there and how long it takes: heavier particles move more slowly under the same force [OHern2003], [LAMMPSset].

With friction the mass matters twice, because each particle also carries a moment of
inertia

$$I = \kappa m R^2,$$

with $\kappa = 1/2$ for a disk and $\kappa = 2/5$ for a sphere, and $R = d/2$. The spin
equation uses $I$, and the tangential effective mass that sets the tangential contact
time includes it.

![Mass against diameter for the two rules](mass.svg)

*Particle mass against diameter for the two rules, both with unit constant: `EqualMass(1)` gives every particle the same mass, `Density(1)` scales it with the area (2D). The dots are the two diameters of the default bidisperse mixture, $d = 1$ and $d = 1.4$, where density masses differ by a factor two.*

## Call

```julia
pack(                        # run the packing
    mass_rule = EqualMass()  # every particle has mass 1 (default)
)                            # end of pack call
```

**Default:** `EqualMass()`

## Choices

| Choice | Default | Mass of particle $i$ |
|:---|:---|:---|
| [`EqualMass()`](EqualMass.md) | **default** | $m$ for every particle |
| [`Density()`](Density.md) |  | $\rho$ times the area (2D) or volume (3D) |

## Parameter combinations

```julia
pack(                      # run the packing
    mass_rule = Density()  # mass from a material density
)                          # end of pack call
```

- `mass_rule = Density()` — $m_i = \rho \times$ area (2D) or volume (3D), so a large particle is heavier than a small one.
- The mass unit becomes the mean mass, so the time unit is the same for either model.

## Example

```julia
using SoftPack               # load the package

packing = pack(              # run the packing
    mass_rule = Density(     # mass from area or volume
        density = 1.0,       # material density rho
    ),                       # end of Density call
    particles_number = 256,  # number of particles
    seed = 1,                # fixed random seed
)                            # end of pack call
packing.masses               # the particle masses
```

## References

- **[OHern2003]** Corey S. O’Hern, Leonardo E. Silbert, Andrea J. Liu, Sidney R. Nagel (2003). *Jamming at zero temperature and zero applied stress: The epitome of disorder*. Physical Review E **68**, 011306. [doi:10.1103/physreve.68.011306](https://doi.org/10.1103/physreve.68.011306).
- **[LAMMPSset]** LAMMPS developers. *LAMMPS documentation: set command*. <https://docs.lammps.org/set.html>. Accessed 2026-11-18.
