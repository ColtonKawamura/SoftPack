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

A movie adds little to the run time: a 720-pixel frame of 256 disks takes about 5 ms, so
a frame every 250 steps over 87,757 steps costs about 2.5 s. The frames are large (about
1 MB each as PPM at 640 pixels) but they live in the temporary directory and only the
encoded movie is kept.

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `path` | required | the movie file; the extension picks the container ffmpeg writes |
| `every` | required | steps (an integer) or a period between frames |
| `size` | `640` | the image width in pixels |
| `fps` | `25` | frames per second of the movie |

## Example

```julia
using SoftPack              # load the package

packing = pack(             # run the packing
    movie = Movie(          # render a movie of the run
        "packing.mp4",      # the movie file to write
        every = 500,        # steps between frames
        size = 720,         # frames 720 pixels wide
        fps = 30,           # 30 frames per second
    ),                      # end of Movie call
    particles_count = 256,  # number of particles
    seed = 1,               # fixed random seed
)                           # end of pack call
```
