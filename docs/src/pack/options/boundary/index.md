# `boundary`

*Up:* [Available options](../index.md)

The box that holds the particles [Agnolin2007]. A periodic box has no walls: a particle that leaves one
side comes back on the opposite one, so the packing is a piece of an infinite medium and
has no boundary effects. A `Walls` box has rigid walls on every side, so the packing has a
container, a surface layer, and wall friction if the walls are frictional.

The choice changes the pressure bookkeeping (wall contacts add a term to the virial), the
initial placement (walls are filled rather than wrapped), and the coordination number near
the surface, but not the physics of the contact law.

```@raw html
<!-- Absolute URLs on purpose: Documenter does not rewrite the src of raw HTML, and the
     live site serves this page one directory deeper than the default local build. -->
<video autoplay loop muted playsinline width="100%"
       poster="https://coltonkawamura.github.io/SoftPack/pack/options/boundary/periodic_vs_walls_poster.png">
  <source src="https://coltonkawamura.github.io/SoftPack/pack/options/boundary/periodic_vs_walls.mp4" type="video/mp4">
  The movie needs a browser that plays MP4.
</video>
```

*The same twelve disks and the same start, left in a periodic box and right in a box with walls. In the periodic box the ringed disk leaves the right edge and re-enters on the left, drawn on both sides while it straddles the edge. In the walled box it hits the frame and turns back. The walls also draw the frame in every film, which is how a walled run is told apart at a glance.*

## Call

```julia
pack(                      # run the packing
    boundary = Periodic()  # periodic box (default)
)                          # end of pack call
```

**Default:** `Periodic()`

## Choices

| Choice | Default |
|:---|:---|
| [`Periodic()`](Periodic.md) | **default** |
| [`Walls()`](Walls.md) |  |

## Parameter combinations

```julia
pack(                   # run the packing
    boundary = Walls()  # rigid walls, not a periodic box
)                       # end of pack call
```

- `boundary = Walls()` — rigid walls, so the packing gains a surface layer and wall friction; see [`Walls()`](Walls.md).
- The pressure then includes the wall virial, not only the pair virial.

## Example

```julia
using SoftPack                # load the package

packing = pack(               # run the packing
    boundary = Walls(         # rigid walls instead of periodic
        has_friction = true,  # frictional wall contacts (default)
    ),                        # end of Walls call
    particles_number = 256,   # number of particles
    seed = 1,                 # fixed random seed
)                             # end of pack call
packing.fraction_packing      # measured packing fraction
```

## References

- **[Agnolin2007]** Ivana Agnolin, Jean-Noël Roux (2007). *Internal states of model isotropic granular packings. I. Assembling process, geometry, and contact networks*. Physical Review E **76**, 061302. [doi:10.1103/physreve.76.061302](https://doi.org/10.1103/physreve.76.061302).
