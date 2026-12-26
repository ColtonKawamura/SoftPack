# `UniformPolydisperse()`

*Up:* [`particles_size_distribution`](index.md)

Diameters drawn uniformly around a mean, with the mean diameter as the unit of length.
It is not the default: use it to match the Leiden frictional packings [Somfai2005], [Shundyak2007].

## Call

```julia
pack(                                                    # run the packing
    particles_size_distribution = UniformPolydisperse()  # diameters around a mean
)                                                        # end of pack call
```

This is the same as calling:

```julia
pack(                                                   # run the packing
    particles_size_distribution = UniformPolydisperse(  # diameters around a mean
        diameter_mean   = 1.0,                          # mean diameter (default)
        spread_diameter = 0.2,                          # half-width (default)
    )                                                   # end of the call
)                                                       # end of pack call
```

- `pack(...)` — [runs the packing](../../index.md).
- `particles_size_distribution = UniformPolydisperse(...)` — diameters drawn uniformly between $d_\text{mean}(1-s)$ and $d_\text{mean}(1+s)$.

$$p(d) = \frac{1}{2s\,d_\text{mean}} \quad \text{for } d_\text{mean}(1-s) \le d \le d_\text{mean}(1+s).$$

- `diameter_mean = 1.0` **(default)** — the mean diameter, which also sets the length unit: $d_\text{ref} = d_\text{mean}$.
  - [Somfai2005] "Our unit of length is the average grain diameter."
  - The drawn diameters are not rescaled to make their sample mean exactly $d_\text{mean}$ (**SoftPack choice**), so the output stores the realized mean $\langle d\rangle$.
  - [Shundyak2007] "our units are such that the mass density, the average particle diameter, and the Young's modulus of the grains are 1."
- `spread_diameter = 0.2` **(default)** — the half-width over the mean, $s = \texttt{spread}$.
  - The polydispersity (standard deviation over mean) is $s/\sqrt{3}$.
  - The diameters stay positive for $s < 1$ (**SoftPack note**).
  - [Somfai2005] "For the 2D simulations the spheres have polydispersity to avoid crystallization: the diameters are uniformly distributed between 0.8 and 1.2 times their average."

## Why this option

- It matches the Leiden frictional packings ([Somfai2005], [Shundyak2007]).
  - Their 2D particles are spheres for the mass (see [`mass_rule`](../mass_rule/index.md)).

![A polydisperse packing](polydisperse.png)

*256 disks drawn uniformly with spread 0.2, at $P = 10^{-4}$, `seed = 1`. Because the diameters take more than two values, the renderer colors each particle by its own diameter on a continuous scale (dark is small, yellow is large; see [images and movies](../../../reference/rendering.md)), so the size distribution is visible in the frame itself. The spread keeps the packing amorphous at $\varphi = 0.8374$, within scatter of the default.*

```@raw html
<!-- Absolute URLs on purpose: Documenter does not rewrite the src of raw HTML, and the
     live site uses pretty URLs, so a relative path would resolve one directory too deep. -->
<video autoplay loop muted playsinline width="100%"
       poster="https://coltonkawamura.github.io/SoftPack/pack/options/particles_size_distribution/polydisperse_poster.png">
  <source src="https://coltonkawamura.github.io/SoftPack/pack/options/particles_size_distribution/polydisperse.mp4"
          type="video/mp4">
  The poster frame is the still above; the movie needs a browser that plays MP4.
</video>
```

*The same run recorded with `Movie(..., every = 250, size_pixels = 560, frames_per_second = 20)`: 335 frames, every particle keeping its own color from frame to frame, so a particle stays recognizable as it moves and its size stays readable when it is pressed against its neighbors.*

## Theory

For now these sections are on the wiki.

- [Uniform polydisperse law](https://github.com/ColtonKawamura/SoftPack/wiki/Particle-size-distribution-and-length-unit#uniform-polydisperse-law)
- [Uniform moments](https://github.com/ColtonKawamura/SoftPack/wiki/Particle-size-distribution-and-length-unit#uniform-moments)
- [Changing the length unit](https://github.com/ColtonKawamura/SoftPack/wiki/Particle-size-distribution-and-length-unit#changing-the-length-unit)

## Parameter combinations

```julia
pack(                                                   # run the packing
    particles_size_distribution = UniformPolydisperse(  # diameters around a mean
        diameter_mean = 0.2,                            # mean diameter 0.2
    )                                                   # end of the call
)                                                       # end of pack call
```

- `diameter_mean = 0.2` — the mean diameter is 0.2, so diameters lie in [0.16, 0.24] and the length unit is $d_\text{ref} = 0.2$, which rescales every other unit.
- `spread_diameter` is not given, so it keeps its default of 0.2, and the polydispersity stays $s/\sqrt{3} = 0.115$.

```julia
pack(                                                   # run the packing
    particles_size_distribution = UniformPolydisperse(  # diameters around a mean
        spread_diameter = 0.3,                          # half-width 0.3
    )                                                   # end of the call
)                                                       # end of pack call
```

- `spread_diameter = 0.3` — diameters lie in [0.7, 1.3] and the polydispersity rises to $0.3/\sqrt{3} = 0.173$.
- `diameter_mean` is not given, so it keeps its default of 1.0, which is also the length unit.

```julia
pack(                                                   # run the packing
    particles_size_distribution = UniformPolydisperse(  # diameters around a mean
        diameter_mean   = 1.0,                          # mean diameter, the unit
        spread_diameter = 0.1,                          # a 10% spread
    )                                                   # end of the call
)                                                       # end of pack call
```

- Both arguments given: diameters lie in [1.6, 2.4], and the length unit is 2.0.
- The law is scale free, so this is the default packing measured in units of 2.0: same structure, same packing fraction.

## Example

```julia
using SoftPack                                          # load the package

packing = pack(                                         # run the packing
    particles_size_distribution = UniformPolydisperse(  # diameters about a mean
        diameter_mean = 1.0,                            # mean diameter, the unit
        spread_diameter = 0.2,                          # diameters in [0.8, 1.2]
    ),                                                  # end of the call
    seed = 1,                                           # fixed random seed
)                                                       # end of pack call
packing.diameters                                       # the drawn diameters
```

## References

- **[Somfai2005]** Ellák Somfai, Jean-Noël Roux, Jacco H. Snoeijer, Martin van Hecke, Wim van Saarloos (2005). *Elastic wave propagation in confined granular systems*. Physical Review E **72**, 021301. [doi:10.1103/physreve.72.021301](https://doi.org/10.1103/physreve.72.021301).
- **[Shundyak2007]** Kostya Shundyak, Martin van Hecke, Wim van Saarloos (2007). *Force mobilization and generalized isostaticity in jammed packings of frictional grains*. Physical Review E **75**, 010301. [doi:10.1103/physreve.75.010301](https://doi.org/10.1103/physreve.75.010301).
