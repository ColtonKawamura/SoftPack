# `Periodic()`

*Up:* [`boundary`](index.md)

A periodic square (2D) or cube (3D) [Agnolin2007]. A particle's image re-enters the box on
the opposite side, distances are minimum-image, and a pair of particles can touch across
the boundary. There is no wall, so the packing has no surface layer and every particle sees
the same environment on average.

The pressure of a periodic packing is the pair virial alone,

$$P = \frac{1}{D V}\sum_\text{pairs} f_n \, l,$$

and the frame is the box, so a movie of a periodic run shows particles crossing the edge
and reappearing on the far side.

```@raw html
<!-- Absolute URLs on purpose: Documenter does not rewrite the src of raw HTML, and the
     live site serves this page one directory deeper than the default local build. -->
<video autoplay loop muted playsinline width="100%"
       poster="https://coltonkawamura.github.io/SoftPack/pack/options/boundary/periodic_wrap_poster.png">
  <source src="https://coltonkawamura.github.io/SoftPack/pack/options/boundary/periodic_wrap.mp4" type="video/mp4">
  The movie needs a browser that plays MP4.
</video>
```

*Twelve disks in the box, with a red ring on one of them. The ringed disk leaves the right edge and comes back in on the left; while it straddles the edge it is drawn on both sides, so the frame reads as a window on an infinite medium. Nothing bounces, because there is no wall. The ring is on the disk that crosses an edge most often in this run, not on the one thrown hardest. The packing is frictionless, so no disk carries a rotation marker, and the contact is stiff ($k = 20000$, peak overlap 2.6% of a diameter) so the disks read as hard disks.*

## Call

```julia
pack(                      # run the packing
    boundary = Periodic()  # periodic box
)                          # end of pack call
```

## Why it is the default

This is the default because it is the cleanest way to measure bulk jamming: the packing
fraction of the default run, $\phi = 0.8387$, is not depressed by a container.

## Example

```julia
using SoftPack               # load the package

packing = pack(              # run the packing
    boundary = Periodic(),   # periodic square (2D) or cube (3D)
    particles_number = 256,  # number of particles
    seed = 1,                # fixed random seed
)                            # end of pack call
packing.fraction_packing     # measured packing fraction
```

## References

- **[Agnolin2007]** Ivana Agnolin, Jean-Noël Roux (2007). *Internal states of model isotropic granular packings. I. Assembling process, geometry, and contact networks*. Physical Review E **76**, 061302. [doi:10.1103/physreve.76.061302](https://doi.org/10.1103/physreve.76.061302).
