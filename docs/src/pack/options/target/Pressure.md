# `Pressure()`

*Up:* [`target`](index.md)

Run the compression until the measured pressure reaches `pressure` [Agnolin2007]. The
pressure of a configuration is

$$P = \frac{1}{D V}\left(\sum_\text{pairs} f_n \, l + \sum_\text{walls} f_n \, h\right),$$

with $l$ the branch vector of a pair contact, $h$ the distance from a particle's center to
the wall it touches, $V = L^D$ the box volume and $D$ the dimension. The sum runs in index
order, so the same configuration always gives the same pressure to the last bit.

The run accepts a compression step when $|P - P_\text{target}| \le$ `pressure_tolerance`
times $P_\text{target}$; the default tolerance is $10^{-4}$, so the pressure lands within
one part in ten thousand.

Because a soft packing is compressed, the packing fraction depends on the pressure you ask
for. In 2D at $N = 256$ (mean of three seeds, with $z_\text{iso} = 3.992$ the finite-size
isostatic value used in `benchmarks/results.md`):

| $P$ | $\phi$ | $z - z_\text{iso}$ |
|:---|---:|---:|
| $10^{-2}$ | 0.8626 | 0.5249 |
| $10^{-3}$ | 0.8423 | 0.1419 |
| $10^{-4}$ | 0.8383 | 0.0325 |
| $10^{-5}$ | 0.8380 | 0.0027 |

![The compression staircase](pressure.svg)

*Pressure against packing fraction over the whole default run. Each vertical stroke is one trial: the box is fixed and the pressure relaxes at constant $\varphi$; each step right is an accepted compression step. The orange band is the stopping band, $|P - 10^{-4}| \le 10^{-8}$, and the red point is where the run stops, at $\varphi = 0.8387$.*

## Call

```julia
pack(                        # run the packing
    target = Pressure(1e-4)  # compress to this pressure
)                            # end of pack call
```

This is the same as calling:

```julia
pack(                     # run the packing
    target = Pressure(    # compress to this pressure
        pressure = 1e-4,  # target pressure, in reduced units
    )                     # end of Pressure call
)                         # end of pack call
```

## Why it is the default

The default $P = 10^{-4}$ sits where the backbone is almost isostatic and the packing is
still cheap to reach: the default run takes 0.8 s on the Mac this audit ran on (one timing).

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `pressure` | `1e-4` | the target pressure, in reduced units |

Both `Pressure()` and `Pressure(1e-3)` work.

## Parameter combinations

```julia
pack(                     # run the packing
    target = Pressure(    # a lower target pressure
        pressure = 1e-5,  # one decade lower
    )                     # end of Pressure call
)                         # end of pack call
```

- `pressure = 1e-5` — one decade closer to jamming: $\varphi$ falls from 0.8383 to 0.8380, and the coordination excess over isostatic from 0.0325 to 0.0027.
- The run costs more, because the last decade of pressure is where most of the steps go.

## Example

```julia
using SoftPack                # load the package

packing = pack(               # run the packing
    target = Pressure(1e-4),  # compress until the contact pressure is 1e-4
    particles_count = 256,    # number of particles
    seed = 1,                 # fixed random seed
)                             # end of pack call
packing.pressure              # final contact pressure
```

## References

- **[Agnolin2007]** Ivana Agnolin, Jean-Noël Roux (2007). *Internal states of model isotropic granular packings. I. Assembling process, geometry, and contact networks*. Physical Review E **76**, 061302. [doi:10.1103/physreve.76.061302](https://doi.org/10.1103/physreve.76.061302).
