# `movie`

*Up:* [Available options](../index.md)

Render a movie of the run: a frame every `every` steps, drawn straight from the positions,
encoded with ffmpeg at the end. A movie shows how the packing gets there, which a snapshot
cannot; the price is one image per frame and an ffmpeg run at the end.

Nothing is recorded by default (**SoftPack choice**).

```@raw html
<!-- Absolute URLs on purpose: Documenter does not rewrite the src of raw HTML, and the
     live site serves this page one directory deeper than the default local build. -->
<video autoplay loop muted playsinline width="100%"
       poster="https://coltonkawamura.github.io/SoftPack/pack/options/movie/short_movie_poster.png">
  <source src="https://coltonkawamura.github.io/SoftPack/pack/options/movie/short_movie.mp4" type="video/mp4">
  The movie needs a browser that plays MP4.
</video>
```

*A 64-disk run recorded with `Movie()` at 560 pixels, one frame every 200 steps. The frame is the periodic box, the two diameters are the two colors, and the shading makes a contact read as a contact. The full-size version of the same run is on the benchmarks page.*

## Call

```julia
pack(                # run the packing
    movie = nothing  # no movie (default)
)                    # end of pack call
```

**Default:** `nothing`

## Choices

| Choice | Default |
|:---|:---|
| `nothing` | **default** |
| [`Movie()`](Movie.md) |  |

## Parameter combinations

```julia
pack(                                                 # run the packing
    movie = Movie(path = "packing.mp4", every = 500)  # render a movie during the run
)                                                     # end of pack call
```

- `movie = Movie(path = "packing.mp4", every = 500)` — a frame every 500 steps; see [`Movie()`](Movie.md).
- `size_pixels`, `frames_per_second`, `shading` and `particles_color` are not given, so they keep their defaults.

## Example

```julia
using SoftPack               # load the package

packing = pack(              # run the packing
    movie = Movie(           # render a movie of the run
        "packing.mp4",       # the movie file to write
        every = 1_000,       # steps between frames
    ),                       # end of Movie call
    particles_number = 256,  # number of particles
    seed = 1,                # fixed random seed
)                            # end of pack call
```
