# `Bidisperse()`

*Up:* [`particles_size_distribution`](index.md)

A mixture of two diameters: a fixed fraction of the particles are small, and the rest are larger by a fixed ratio.
It is the default `particles_size_distribution`, and its small diameter is SoftPack's unit of length.

## Call

```julia
pack(                                           # run the packing
    particles_size_distribution = Bidisperse()  # two-diameter mix (default)
)                                               # end of pack call
```

This is the same as calling:

```julia
pack(                                          # run the packing
    particles_size_distribution = Bidisperse(  # two-diameter mix (default)
        diameter_small = 1.0,                  # small diameter (default)
        diameter_ratio = 1.4,                  # large/small ratio (default)
        fraction_small = 0.5,                  # small fraction (default)
    )                                          # end of the call
)                                              # end of pack call
```

- `pack(...)` — [runs the packing](../../index.md).
- `particles_size_distribution = Bidisperse(...)` **(default)** — a mixture of two diameters in a fixed ratio, with $N_s = f\,N$ particles small and $f$ = `fraction_small`.
  - The two-size mixture prevents crystallization in 2D [OHern2003].
- `diameter_small = 1.0` **(default)** — the small diameter, which also sets the length unit.

$$d_i \in \{d_s,\; r\,d_s\}, \qquad d_s = \texttt{diameter\_small}.$$

[OHern2003] "The diameter of the smaller particle is denoted by σ" … "lengths are measured in units of σ."

- `diameter_ratio = 1.4` **(default)** — the ratio $r = d_l/d_s$ of the large to the small diameter.
  - [OHern2003] 50-50 mixtures "with a size ratio of 1.4 in order to prevent crystallization."
- `fraction_small = 0.5` **(default)** — the number fraction of small particles.

$$N_s = f\,N \text{ small}, \qquad N_l = (1-f)\,N \text{ large}, \qquad f = \texttt{fraction\_small}.$$

The polydispersity (standard deviation over mean) of the default is $\sqrt{f(1-f)}\,(r-1)/(f+(1-f)r) = 1/6 = 0.167$ (**SoftPack note**, from the two-diameter moments).

## Why these defaults

- Why a mixture at all: equal disks crystallize in 2D, and a crystal is not the disordered packing jamming studies need.
  - A second size frustrates the hexagonal order (**SoftPack note**).
- `diameter_small = 1.0` — the small diameter as the length unit.
  - [OHern2003] "The diameter of the smaller particle is denoted by σ." ... "lengths are measured in units of σ"
- `diameter_ratio = 1.4` and `fraction_small = 0.5` — the [OHern2003] mixture.
  - [OHern2003] "In our two-dimensional (2D) simulations, we have used 50-50 mixtures of particles with a size ratio of 1.4 in order to prevent crystallization".

![A bidisperse packing](bidisperse.png)

*256 disks of the default 50:50 mixture with ratio 1.4, at $P = 10^{-4}$. The two diameters frustrate the hexagonal order that equal disks fall into, and the packing reaches $\varphi = 0.8387$.*

## Theory

For now these sections are on the wiki.

- [Bidisperse law](https://github.com/ColtonKawamura/SoftPack/wiki/Particle-size-distribution-and-length-unit#bidisperse-law)
- [Bidisperse moments](https://github.com/ColtonKawamura/SoftPack/wiki/Particle-size-distribution-and-length-unit#bidisperse-moments)
- [Changing the length unit](https://github.com/ColtonKawamura/SoftPack/wiki/Particle-size-distribution-and-length-unit#changing-the-length-unit)
- [Bidisperse default](https://github.com/ColtonKawamura/SoftPack/wiki/Particle-size-distribution-and-length-unit#bidisperse-default)
- [Worked numbers](https://github.com/ColtonKawamura/SoftPack/wiki/Particle-size-distribution-and-length-unit#worked-numbers)

## Parameter combinations

```julia
pack(                                          # run the packing
    particles_size_distribution = Bidisperse(  # two-diameter mix
        diameter_ratio = 1.2,                  # weaker contrast
    )                                          # end of the call
)                                              # end of pack call
```

- `diameter_ratio = 1.2` — the large diameter is 1.2, and the polydispersity drops to $0.5 \times 0.2/1.1 = 0.091$.
- A weaker contrast frustrates 2D crystallization less well than 1.4, so expect hexagonal patches.
- `diameter_small` and `fraction_small` are not given, so they keep their defaults of 1.0 and 0.5.

```julia
pack(                                          # run the packing
    particles_size_distribution = Bidisperse(  # two-diameter mix
        fraction_small = 0.2,                  # a fifth are small
    )                                          # end of the call
)                                              # end of pack call
```

- `fraction_small = 0.2` — one particle in five is small, and the polydispersity falls to $0.4 \times 0.4/1.32 = 0.121$.
- The mixture is no longer 50:50, so it frustrates crystallization less well than the default.
- `diameter_small` and `diameter_ratio` are not given, so they keep their defaults of 1.0 and 1.4.

```julia
pack(                                          # run the packing
    particles_size_distribution = Bidisperse(  # two-diameter mix
        diameter_small = 0.5,                  # small diameter 0.5
    )                                          # end of the call
)                                              # end of pack call
```

- `diameter_small = 0.5` — the two diameters are 0.5 and 0.7, and the length unit is $d_\text{ref} = 0.5$.
- Nothing else changes, so this packing is the default one measured in units of 0.5.
- `diameter_ratio` and `fraction_small` are not given, so they keep their defaults of 1.4 and 0.5.

## Example

```julia
using SoftPack                                 # load the package

packing = pack(                                # run the packing
    particles_size_distribution = Bidisperse(  # the default two-diameter mixture
        diameter_small = 1.0,                  # small diameter, the unit
        diameter_ratio = 1.4,                  # large diameter divided by small
        fraction_small = 0.5,                  # half the particles are small
    ),                                         # end of the call
    seed = 1,                                  # fixed random seed
)                                              # end of pack call
packing.diameters                              # the drawn diameters
```

## References

- **[OHern2003]** Corey S. O’Hern, Leonardo E. Silbert, Andrea J. Liu, Sidney R. Nagel (2003). *Jamming at zero temperature and zero applied stress: The epitome of disorder*. Physical Review E **68**, 011306. [doi:10.1103/physreve.68.011306](https://doi.org/10.1103/physreve.68.011306).
