# `initial_state`

*Up:* [Available options](../index.md)

Where the compression starts. The start has to be below the jamming packing fraction, so
that the particles do not overlap and the first minimization has something to do; a dilute
random placement at rest is the simplest such state [Agnolin2007] and is the one the design specifies.

## Call

```julia
pack(                         # run the packing
    initial_state = Dilute()  # random non-touching start (default)
)                             # end of pack call
```

**Default:** `Dilute(fraction_packing = 0.25)`

## Choices

| Choice | Default |
|:---|:---|
| [`Dilute()`](Dilute.md) | **default** |

## Example

```julia
using SoftPack                    # load the package

packing = pack(                   # run the packing
    initial_state = Dilute(       # start from a dilute random placement
        fraction_packing = 0.20,  # a looser start than the default
    ),                            # end of Dilute call
    particles_number = 256,       # number of particles
    seed = 1,                     # fixed random seed
)                                 # end of pack call
packing.fraction_packing          # measured packing fraction
```

## References

- **[Agnolin2007]** Ivana Agnolin, Jean-Noël Roux (2007). *Internal states of model isotropic granular packings. I. Assembling process, geometry, and contact networks*. Physical Review E **76**, 061302. [doi:10.1103/physreve.76.061302](https://doi.org/10.1103/physreve.76.061302).
