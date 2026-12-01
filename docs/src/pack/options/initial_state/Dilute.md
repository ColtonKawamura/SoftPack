# `Dilute()`

*Up:* [`initial_state`](index.md)

Random sequential addition at rest [Agnolin2007]. The particles are placed one at a time,
largest first, at uniformly random positions; a trial that overlaps a particle already
placed is rejected and a new one is drawn. The placement stops at the requested packing
fraction, and the box is sized to hold it:

$$L_0 = \left(\frac{\sum_i \pi d_i^2/4}{\phi_0}\right)^{1/2} \quad \text{(2D)}, \qquad L_0 = \left(\frac{\sum_i \pi d_i^3/6}{\phi_0}\right)^{1/3} \quad \text{(3D)}.$$

No particle moves during the placement, so the state has no contacts and zero energy, and
the compression starts from a well-defined dilute configuration.

![The dilute start of the default run](dilute.png)

*The start of the default 256-disk run: random sequential addition at $\varphi_0 = 0.25$, with no contact and no energy. The box is drawn at the size that holds this configuration, and the compression shrinks it from here.*

## Call

```julia
pack(                         # run the packing
    initial_state = Dilute()  # random non-touching start
)                             # end of pack call
```

This is the same as calling:

```julia
pack(                             # run the packing
    initial_state = Dilute(       # random non-touching start
        packing_fraction = 0.25,  # packing fraction of the placement
    )                             # end of Dilute call
)                                 # end of pack call
```

## Why it is the default

The default $\phi_0 = 0.25$ is low enough that the placement never jams for the default
mixture: the largest particle is the one that limits the trials, and at a quarter packing
fraction there is room for it.

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `packing_fraction` | `0.25` | $\phi_0$ of the placement, between 0 and 1 |

## Parameter combinations

```julia
pack(                            # run the packing
    initial_state = Dilute(      # random non-touching start
        packing_fraction = 0.5,  # a denser start
    )                            # end of Dilute call
)                                # end of pack call
```

- `packing_fraction = 0.5` — a denser random start, so the compression has less shrinking to do and reaches the target in fewer steps.
- Near the random-close-packing fraction the placement cannot avoid overlaps, and the run then starts with contacts.

## Example

```julia
using SoftPack                    # load the package

packing = pack(                   # run the packing
    initial_state = Dilute(       # random placement at rest
        packing_fraction = 0.25,  # random start below jamming
    ),                            # end of Dilute call
    particles_count = 256,        # number of particles
    seed = 1,                     # fixed random seed
)                                 # end of pack call
packing.packing_fraction          # measured packing fraction
```

## References

- **[Agnolin2007]** Ivana Agnolin, Jean-Noël Roux (2007). *Internal states of model isotropic granular packings. I. Assembling process, geometry, and contact networks*. Physical Review E **76**, 061302. [doi:10.1103/physreve.76.061302](https://doi.org/10.1103/physreve.76.061302).
