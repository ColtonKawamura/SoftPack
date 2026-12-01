# `pressure_tolerance`

*Up:* [Available options](index.md)

The width of the pressure band [Agnolin2007]. A compression step is accepted only when the measured
pressure is within this relative band of the target,

$$|P - P_\text{target}| \le \text{pressure\_tolerance} \times P_\text{target},$$

on top of whatever the `convergence` test says. The default $10^{-4}$ lands the pressure
within one part in ten thousand, which is tighter than the run-to-run scatter of the
packing fraction.

The band is what makes the compression protocol finite: without it the box would shrink
until the pressure matched the target exactly, which no finite number of steps can do. A
tighter band costs steps; a looser band saves them and lets the packing fraction wander in
the fourth decimal.

![How close a run gets to the target pressure](pressure-tolerance.svg)

*The distance of the measured pressure from the target, relative to the target, over two runs. With `pressure_tolerance = 1e-2` (blue) the run stops as soon as it is within one part in a hundred, after about 10,000 steps; the default $10^{-4}$ (orange) keeps compressing until it is within one part in ten thousand, about 67,000 steps. The dashed lines are the two tolerances.*

## Call

```julia
pack(                          # run the packing
    pressure_tolerance = 1e-4  # relative half-width of the pressure band (default)
)                              # end of pack call
```

**Default:** `1e-4`

## Options

| Value | Meaning |
|:---|:---|
| any positive number | the relative half-width of the accepted pressure band |

## Parameter combinations

```julia
pack(                          # run the packing
    pressure_tolerance = 1e-5  # a narrower pressure band
)                              # end of pack call
```

- `pressure_tolerance = 1e-5` — a narrower band, so the compression keeps stepping until the pressure sits closer to the target and the run costs more.
- The band is relative, so at $P = 10^{-4}$ it is an absolute width of $10^{-9}$.

## Example

```julia
using SoftPack                  # load the package

packing = pack(                 # run the packing
    pressure_tolerance = 1e-4,  # relative band around the target
    particles_count = 256,      # number of particles
    seed = 1,                   # fixed random seed
)                               # end of pack call
packing.pressure                # final contact pressure
```

## References

- **[Agnolin2007]** Ivana Agnolin, Jean-Noël Roux (2007). *Internal states of model isotropic granular packings. I. Assembling process, geometry, and contact networks*. Physical Review E **76**, 061302. [doi:10.1103/physreve.76.061302](https://doi.org/10.1103/physreve.76.061302).
