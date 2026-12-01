# `target`

*Up:* [Available options](../index.md)

The target is what the compression runs to [Agnolin2007]. SoftPack stops when the pressure measured from
the contacts is inside a band around the target and the convergence test holds, so the
target is the pressure at which the packing is defined, not a packing fraction: the
packing fraction that comes out is the answer, not the input.

The pressure is the elastic virial of the contact forces divided by the volume; it counts
the pair contacts and, for a `Walls` box, the wall contacts.

## Call

```julia
pack(                        # run the packing
    target = Pressure(1e-4)  # compress to a pressure (default)
)                            # end of pack call
```

**Default:** `Pressure(1e-4)`

## Choices

| Choice | Default |
|:---|:---|
| [`Pressure()`](Pressure.md) | **default** |

## Parameter combinations

```julia
pack(                        # run the packing
    target = Pressure(1e-2)  # compress to a higher pressure
)                            # end of pack call
```

- `target = Pressure(1e-2)` — two decades past jamming, where the packing fraction reaches about 0.86 and the coordination number sits well above isostatic.
- The pressure band is relative, so `pressure_tolerance = 1e-4` is a wider absolute band at this pressure.

## Example

```julia
using SoftPack                # load the package

packing = pack(               # run the packing
    target = Pressure(1e-3),  # a looser, faster packing
    particles_count = 256,    # number of particles
    seed = 1,                 # fixed random seed
)                             # end of pack call
packing.packing_fraction      # measured packing fraction
```

## References

- **[Agnolin2007]** Ivana Agnolin, Jean-Noël Roux (2007). *Internal states of model isotropic granular packings. I. Assembling process, geometry, and contact networks*. Physical Review E **76**, 061302. [doi:10.1103/physreve.76.061302](https://doi.org/10.1103/physreve.76.061302).
