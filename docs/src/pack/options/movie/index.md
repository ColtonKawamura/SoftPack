# `movie`

*Up:* [Available options](../index.md)

Render a movie of the run: a frame every `every` steps, drawn straight from the positions,
encoded with ffmpeg at the end. A movie shows how the packing gets there, which a snapshot
cannot; the price is one image per frame and an ffmpeg run at the end.

Nothing is recorded by default (**SoftPack choice**).

**Default:** `nothing`

## Choices

| Choice | Default |
|:---|:---|
| `nothing` | **default** |
| [`Movie()`](Movie.md) |  |

## Example

```julia
using SoftPack              # load the package

packing = pack(             # run the packing
    movie = Movie(          # render a movie of the run
        "packing.mp4",      # the movie file to write
        every = 1_000,      # steps between frames
    ),                      # end of Movie call
    particles_count = 256,  # number of particles
    seed = 1,               # fixed random seed
)                           # end of pack call
```
