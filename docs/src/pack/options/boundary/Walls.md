# `Walls()`

*Up:* [`boundary`](index.md)

Rigid walls on every side of the box [LAMMPSgran]. A particle that reaches a wall is
pushed back by the same contact law, with the wall as an infinite-mass partner; the
contact's branch vector is the distance from the particle's center to the wall, and its
lever arm is the particle radius.

`Walls(has_friction = true)` is the default for the type: wall contacts then carry a
tangential spring and a Coulomb cap like particle contacts, using the same friction model.
`Walls(has_friction = false)` keeps the normal force only, which is the cleaner choice when
wall friction would confuse a measurement of the bulk.

The pressure includes the wall virial,

$$P = \frac{1}{D V}\left(\sum_\text{pairs} f_n \, l + \sum_\text{walls} f_n \, h\right),$$

and the walls move with the box during compression, so the container shrinks with the
packing.

```@raw html
<!-- Absolute URLs on purpose: Documenter does not rewrite the src of raw HTML, and the
     live site serves this page one directory deeper than the default local build. -->
<video autoplay loop muted playsinline width="100%"
       poster="https://coltonkawamura.github.io/SoftPack/pack/options/boundary/walls_bounce_poster.png">
  <source src="https://coltonkawamura.github.io/SoftPack/pack/options/boundary/walls_bounce.mp4" type="video/mp4">
  The movie needs a browser that plays MP4.
</video>
```

*The same twelve disks from the same start, in a box with walls. The dark frame is the wall: the ringed disk reaches it and is turned back instead of crossing it, and every particle stays inside. The contact is stiff ($k = 20000$, peak overlap 3.2% of a diameter), so an impact reads as a bounce rather than a squash; a wall is still a soft contact. The packing is frictionless, so no disk carries a rotation marker.*

In the coordination number a wall contact counts once and a pair contact twice, because a wall
touches one particle. The design leaves that open for `Walls`, so the rule is provisional.

## Call

```julia
pack(                   # run the packing
    boundary = Walls()  # rigid walls
)                       # end of pack call
```

This is the same as calling:

```julia
pack(                         # run the packing
    boundary = Walls(         # rigid walls
        has_friction = true,  # wall contacts carry the tangential model
    )                         # end of Walls call
)                             # end of pack call
```

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `has_friction` | `true` | whether wall contacts carry the tangential model |

## Parameter combinations

```julia
pack(                          # run the packing
    boundary = Walls(          # rigid walls
        has_friction = false,  # frictionless walls
    )                          # end of Walls call
)                              # end of pack call
```

- `has_friction = false` — the walls carry no tangential model, so a frictional packing slides freely along them.
- Particles then order in layers against a wall that cannot hold them.

## Example

```julia
using SoftPack                 # load the package

packing = pack(                # run the packing
    boundary = Walls(          # rigid walls on every side
        has_friction = false,  # normal wall contacts only
    ),                         # end of Walls call
    particles_number = 256,    # number of particles
    seed = 1,                  # fixed random seed
)                              # end of pack call
packing.fraction_packing       # measured packing fraction
```

## References

- **[LAMMPSgran]** LAMMPS developers. *LAMMPS documentation: pair_style gran/hooke, gran/hooke/history, gran/hertz/history*. <https://docs.lammps.org/pair_gran.html>. Accessed 2026-11-18.
