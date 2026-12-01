# `Movie()`

*Up:* [`movie`](index.md)

Recording is a **SoftPack choice**. Render a frame every `every` steps into a temporary directory and encode the frames into
`path` when the run ends. `every` can also be a wall-clock period. The frame
is `size` pixels square; `fps` is the frame rate of the encoded movie.

The renderer is the one of [`render_frame!`](../../../reference/rendering.md): anti-aliased
disks or spheres, shaded as balls, wrapped at the edges of a periodic box, and a thin
diameter line on every particle when the packing has friction, so the rotation is visible
in the movie.

Encoding needs `ffmpeg` on the `PATH`. Without it the run still packs and the movie is
skipped with a warning in `packing.control.warnings`; if encoding fails, the frame
directory is kept and its path is reported, so the frames are not lost. MP4 is the
container to choose: the encoder builds the GIF palette from every frame, but a GIF still
stores each frame on its own, so a shaded movie is about ten times smaller as MP4.

`shading` picks how every frame is drawn. `:ball` (the default) lights each particle as a
ball; `:flat` fills it with one color. Flat is the cheaper render, and the price is the
contact cue: in a shaded frame a contact or a small gap reads from the shading, and in a
flat one it has to be read from the background alone. Over the 351-frame movie of the
default packing at 800 pixels, `:ball` takes 4.0 s and `:flat` 2.5 s, of which the packing
itself is 0.8 s; the encoded MP4 is 4.3 MB against 3.4 MB. Choose `:flat` for a long run at
small frames, or when a flat fill is what a figure wants; keep `:ball` when the movie is
the page-sized picture, because the contacts are what a reader looks for.

`particles_color` picks the colors of every frame, with the same three choices as
`render_frame!`: `:auto` (the default) keeps the two colors of a two-size packing and gives
every particle its own color on a continuous size scale once the packing has more than two
distinct diameters, so the movie of a polydisperse packing shows its size distribution
frame after frame. A particle keeps its color for the whole movie, so it stays recognizable
while it moves. `:diameter` forces the scale and `:species` forces the two colors.

```@raw html
<!-- Absolute URLs on purpose: Documenter does not rewrite the src of raw HTML, and the
     live site uses pretty URLs, so a relative path would resolve one directory too deep
     (pack/options/movie/Movie/shading_side_by_side.mp4). -->
<video autoplay loop muted playsinline width="100%"
       poster="https://coltonkawamura.github.io/SoftPack/pack/options/movie/shading_poster.png">
  <source src="https://coltonkawamura.github.io/SoftPack/pack/options/movie/shading_side_by_side.mp4"
          type="video/mp4">
  The poster frame shows both shadings side by side; the movie needs a browser that plays
  MP4.
</video>
```

*The same run and the same 351 frames, left with `shading = :ball` and right with
`shading = :flat`; both are 800 pixels square at 20 frames per second.*

A movie adds little to the run time: a 720-pixel frame of 256 disks takes about 5 ms, so
a frame every 250 steps over 87,757 steps costs about 2.5 s. The frames are large (about
1 MB each as PPM at 640 pixels) but they live in the temporary directory and only the
encoded movie is kept.

## Call

```julia
pack(                                      # run the packing
    movie = Movie(                         # render frames during the run
        path             = "packing.mp4",  # the file ffmpeg writes
        every            = 500,            # one frame every 500 steps
        size             = 640,            # image width in pixels
        fps              = 25,             # frames per second
        shading          = :ball,          # lit shading
        particles_color  = :auto,          # color from the diameter
    )                                      # end of Movie call
)                                          # end of pack call
```

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `path` | required | the movie file; the extension picks the container ffmpeg writes |
| `every` | required | steps (an integer) or a period between frames |
| `size` | `640` | the image width in pixels |
| `fps` | `25` | frames per second of the movie |
| `shading` | `:ball` | the shading of every frame: `:ball` (lit) or `:flat` (one color) |
| `particles_color` | `:auto` | how a diameter becomes a color: `:auto`, `:diameter` (one color per size) or `:species` (two colors) |

## Parameter combinations

```julia
pack(                                      # run the packing
    movie = Movie(                         # render frames during the run
        path             = "packing.mp4",  # the file ffmpeg writes
        every            = 500,            # one frame every 500 steps
        shading          = :flat,          # one flat color per frame
        particles_color  = :species,       # two colors, one per species
    )                                      # end of Movie call
)                                          # end of pack call
```

- `shading = :flat` draws one flat color per frame, which is cheaper to encode but hides the shading that shows a particle's shape.
- `particles_color = :species` colors the two sizes of a bidisperse mixture separately; `:diameter` gives every distinct diameter its own color.
- `size`, `fps` and `every` are not given, so they keep their defaults.

## Example

```julia
using SoftPack              # load the package

packing = pack(             # run the packing
    movie = Movie(          # render a movie of the run
        "packing.mp4",      # the movie file to write
        every = 500,        # steps between frames
        size = 720,         # frames 720 pixels wide
        fps = 30,           # 30 frames per second
        shading = :ball,    # lit particles, the default
        particles_color = :auto,  # two colors, or one per size when polydisperse
    ),                      # end of Movie call
    particles_count = 256,  # number of particles
    seed = 1,               # fixed random seed
)                           # end of pack call
```
