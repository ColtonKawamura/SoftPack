# `IsotropicCompression()`

*Up:* [`protocol`](index.md)

Shrink every side of the box by the same factor, relax, look at the pressure, and repeat
[Agnolin2007]. One step is:

1. scale the side length, and every position with it, by $1 - \varepsilon$;
2. run the algorithm until the convergence test holds at the new box;
3. read the pressure.

If the pressure is still below the target band, the step is accepted and the next one uses
the same $\varepsilon$. If the step overshoots the band, it is rejected: the state and the
box are restored, $\varepsilon$ is halved, and the step is tried again. The halving stops
at `strain_step_min`, below which the run reports `:strain_step_min` and stops.

```@raw html
<!-- Absolute URLs on purpose: Documenter does not rewrite the src of raw HTML, and the
     live site serves this page one directory deeper than the default local build. -->
<video autoplay loop muted playsinline width="100%"
       poster="https://coltonkawamura.github.io/SoftPack/pack/options/protocol/compression_poster.png">
  <source src="https://coltonkawamura.github.io/SoftPack/pack/options/protocol/compression.mp4" type="video/mp4">
  The movie needs a browser that plays MP4.
</video>
```

*A 128-disk run in a box with walls, so the dark frame is the box itself: every accepted step shrinks it by the same factor and the packing fraction climbs from 0.25 to the target. Rejected steps are not visible, because a rejected step is undone before the minimization that follows.*

## Call

```julia
pack(                                  # run the packing
    protocol = IsotropicCompression()  # shrink the box isotropically
)                                      # end of pack call
```

This is the same as calling:

```julia
pack(                                 # run the packing
    protocol = IsotropicCompression(  # shrink the box isotropically
        strain_step = 1e-2,           # first relative shrink epsilon
    )                                 # end of IsotropicCompression call
)                                     # end of pack call
```

## Why it is the default

Isotropic compression is the standard assembling protocol for model granular packings [Agnolin2007]: it has no shear, so the contact network is built by the same strain path in every direction. The record is kept on the result: the default 2D run does 69 accepted and 15 rejected
compression steps before it lands inside the band. Rejections are cheap, because a
rejected step is undone before the expensive minimization.

With `Walls` the walls move with the box, so the container shrinks with the packing.

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `strain_step` | `1e-2` | the first relative shrink $\varepsilon$, between 0 and 1 |

## Parameter combinations

```julia
pack(                                 # run the packing
    protocol = IsotropicCompression(  # shrink the box isotropically
        strain_step = 1e-3,           # a smaller first step
    )                                 # end of IsotropicCompression call
)                                     # end of pack call
```

- `strain_step = 1e-3` — a gentler first shrink, so each accepted step is safer but the run needs many more of them.
- The step adapts either way, so this mainly sets how aggressive the first attempts are.

## Example

```julia
using SoftPack                        # load the package

packing = pack(                       # run the packing
    protocol = IsotropicCompression(  # shrink every side by the same factor
        strain_step = 1e-2,           # first box shrink, one percent
    ),                                # end of IsotropicCompression call
    particles_count = 256,            # number of particles
    seed = 1,                         # fixed random seed
)                                     # end of pack call
packing.strain_step_final             # box strain at the end
```

## References

- **[Agnolin2007]** Ivana Agnolin, Jean-Noël Roux (2007). *Internal states of model isotropic granular packings. I. Assembling process, geometry, and contact networks*. Physical Review E **76**, 061302. [doi:10.1103/physreve.76.061302](https://doi.org/10.1103/physreve.76.061302).
