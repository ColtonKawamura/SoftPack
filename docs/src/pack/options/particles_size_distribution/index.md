# `particles_size_distribution`

*Up:* [Available options](../index.md)

`particles_size_distribution` chooses the law that the particle diameters are drawn from.
The default is a 50:50 mixture of two diameters in the ratio 1.4, the mixture that prevents crystallization in 2D jamming studies [OHern2003].
Each choice fixes the length unit through its own defaults: `Bidisperse()` makes the small diameter 1, `UniformPolydisperse()` makes the mean diameter 1 [Somfai2005], and `Monodisperse()` makes its one diameter 1.
Every output stores each particle's diameter.

![Monodisperse, bidisperse and polydisperse packings at the same pressure](distributions.png)

*The three laws at the same target pressure, $P = 10^{-4}$, 256 disks each. Left, `Monodisperse()`: equal disks crystallize into hexagonal domains. Middle, `Bidisperse()` (the default): the two diameters frustrate crystallization. Right, `UniformPolydisperse()`: a continuous spread does the same job with a softer size contrast.*

## Call

```julia
pack(                                           # run the packing
    particles_size_distribution = Bidisperse()  # two-diameter mix (default)
)                                               # end of pack call
```

- `pack(...)` — [runs the packing](../../index.md).
- `particles_size_distribution = Bidisperse()` **(default)** — a 50:50 mixture of two diameters in the ratio 1.4.
  - For details, see [`Bidisperse()`](Bidisperse.md).

## Choices

| Choice | Draws diameters from | Length unit | |
|:---|:---|:---|:---|
| [`Bidisperse()`](Bidisperse.md) | two diameters, large over small 1.4, half of each by number | the small diameter is 1 | **default** |
| [`UniformPolydisperse()`](UniformPolydisperse.md) | a uniform law between 0.8 and 1.2 times the mean | the mean diameter is 1 | |
| [`Monodisperse()`](Monodisperse.md) | one diameter for every particle | that diameter is 1 | |

## Related keywords

- [`particles_diameters`](../particles_diameters.md): give the diameters themselves instead of drawing them from a distribution.
- [`particles_number`](../particles_number.md): the number of particles $N$.
- [Units and length unit](../../../reference/units.md): how the length unit sets every other unit.

## Theory

For now these sections are on the wiki.

- [Particle size distribution and length unit](https://github.com/ColtonKawamura/SoftPack/wiki/Particle-size-distribution-and-length-unit): the whole wiki page for this keyword.
- [Model](https://github.com/ColtonKawamura/SoftPack/wiki/Particle-size-distribution-and-length-unit#model): the diameters, each law and the packing fraction of a mixture.
- [Derivations](https://github.com/ColtonKawamura/SoftPack/wiki/Particle-size-distribution-and-length-unit#derivations): the moments of each law and how a change of length unit changes the numbers.

## Parameter combinations

```julia
pack(                                                    # run the packing
    particles_size_distribution = UniformPolydisperse()  # diameters around a mean
)                                                        # end of pack call
```

- `particles_size_distribution = UniformPolydisperse()` — a continuous spread about a mean instead of two sizes.
  - For details, see [`UniformPolydisperse()`](UniformPolydisperse.md).
- `spread_diameter` and `diameter_mean` are not given, so they keep their defaults of 0.2 and 1.0.

```julia
pack(                                             # run the packing
    particles_size_distribution = Monodisperse()  # one diameter for every particle
)                                                 # end of pack call
```

- `particles_size_distribution = Monodisperse()` — every particle has the same diameter.
  - Equal disks crystallize in 2D, so this is for 3D runs or for comparing against a crystal.
  - For details, see [`Monodisperse()`](Monodisperse.md).

## Example

```julia
using SoftPack                                 # load the package

packing = pack(                                # run the packing
    particles_size_distribution = Bidisperse(  # the default two-diameter mixture
        diameter_small = 1.0,                  # small diameter, the unit
        ratio_diameter = 1.4,                  # large diameter divided by small
        fraction_small = 0.5,                  # half the particles are small
    ),                                         # end of the call
    seed = 1,                                  # fixed random seed
)                                              # end of pack call
packing.diameters                              # the drawn diameters
```

## References

- **[OHern2003]** Corey S. O’Hern, Leonardo E. Silbert, Andrea J. Liu, Sidney R. Nagel (2003). *Jamming at zero temperature and zero applied stress: The epitome of disorder*. Physical Review E **68**, 011306. [doi:10.1103/physreve.68.011306](https://doi.org/10.1103/physreve.68.011306).
- **[Somfai2005]** Ellák Somfai, Jean-Noël Roux, Jacco H. Snoeijer, Martin van Hecke, Wim van Saarloos (2005). *Elastic wave propagation in confined granular systems*. Physical Review E **72**, 021301. [doi:10.1103/physreve.72.021301](https://doi.org/10.1103/physreve.72.021301).
