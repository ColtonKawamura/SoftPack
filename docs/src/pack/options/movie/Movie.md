# `Movie()`

*Up:* [`movie`](index.md)

## Call

```julia
using SoftPack          # load the package

packing = pack(         # run the packing
    movie = Movie(      # render a movie of the run
        "packing.mp4",  # required, the movie file to write
        every = 500,    # required, steps between frames
    ),                  # end of Movie call
)                       # end of pack call
```

Creates a movie of the packing: a frame every 500 steps, drawn from the positions as the
run goes, and encoded into `packing.mp4` when it ends. Two settings are required and every
other one has a default, so the call above already writes a complete movie — 640 pixels
square, 25 frames per second, every particle lit as a ball:

```@raw html
<!-- Absolute URLs on purpose: Documenter does not rewrite the src of raw HTML, and
     the live site uses pretty URLs, so a relative path would resolve one directory
     too deep (pack/options/movie/Movie/...). -->
<video autoplay loop muted playsinline width="100%"
       poster="https://coltonkawamura.github.io/SoftPack/pack/options/movie/default_movie_poster.png">
  <source src="https://coltonkawamura.github.io/SoftPack/pack/options/movie/default_movie.mp4"
          type="video/mp4">
  The movie needs a browser that plays MP4.
</video>
```

*The default packing, 256 disks in a periodic box, recorded by those two settings and
nothing else: 640 pixels, one frame every 500 steps, 25 frames per second.*

The frames come from [`render_frame!`](../../../reference/rendering.md): anti-aliased
disks, wrapped at the edges of a periodic box, and a thin diameter line on every particle
when the packing has friction, so the rotation is visible in the movie.

- `path`: required, the movie file to write; the extension picks the container ffmpeg
  writes.
- `every`: required, the steps between frames, as an integer, or a wall-clock period.

## Adding shading

```julia
using SoftPack            # load the package

packing = pack(           # run the packing
    movie = Movie(        # render a movie of the run
        "packing.mp4",    # required, the movie file to write
        every = 500,      # required, steps between frames
        shading = :ball,  # lit particles, the default
    ),                    # end of Movie call
)                         # end of pack call
```

`shading` picks how every frame is drawn, and `:ball` above is the default, so writing it
out changes nothing by itself; it is the value to compare against. `:ball` lights each
particle as a ball and `:flat` fills it with one color. Flat is the cheaper render, and the
price is the contact cue: in a shaded frame a contact or a small gap reads from the
shading, and in a flat one it has to be read from the background alone. Over the 351-frame
movie of the default packing at 800 pixels, `:ball` takes 4.0 s and `:flat` 2.5 s, of which
the packing itself is 0.8 s; the encoded MP4 is 4.3 MB against 3.4 MB. Choose `:flat` for a
long run at small frames, or when a flat fill is what a figure wants; keep `:ball` when the
movie is the page-sized picture, because the contacts are what a reader looks for.

```@raw html
<!-- Absolute URLs on purpose: Documenter does not rewrite the src of raw HTML, and
     the live site uses pretty URLs, so a relative path would resolve one directory
     too deep (pack/options/movie/Movie/...). -->
<video autoplay loop muted playsinline width="100%"
       poster="https://coltonkawamura.github.io/SoftPack/pack/options/movie/shading_poster.png">
  <source src="https://coltonkawamura.github.io/SoftPack/pack/options/movie/shading_side_by_side.mp4"
          type="video/mp4">
  The poster frame shows both shadings side by side; the movie needs a browser that plays MP4.
</video>
```

*The same run and the same 351 frames, left with `shading = :ball` and right with
`shading = :flat`; both are 800 pixels square at 20 frames per second.*

## Adding the frame size

```julia
using SoftPack              # load the package

packing = pack(             # run the packing
    movie = Movie(          # render a movie of the run
        "packing.mp4",      # required, the movie file to write
        every = 500,        # required, steps between frames
        shading = :ball,    # lit particles, the default
        size_pixels = 640,  # pixels square, the default
    ),                      # end of Movie call
)                           # end of pack call
```

`size_pixels` is the frame's width and height in pixels. It changes nothing about the run — the
frame is drawn from the same positions at any size — so it only sets how many pixels each
frame carries, and with that the cost of drawing and encoding one. A 720-pixel frame of 256
disks takes about 5 ms, so a frame every 250 steps over 87,757 steps costs about 2.5 s,
against 0.8 s for the packing itself; doubling `size_pixels` quadruples the pixels and the frame
cost. The frames are large (about 1 MB each as PPM at 640 pixels) but they live in the
temporary directory and only the encoded movie is kept. 640 is the default; the benchmarks
page records the same run at 800.

## Adding the frame rate

```julia
using SoftPack                   # load the package

packing = pack(                  # run the packing
    movie = Movie(               # render a movie of the run
        "packing.mp4",           # required, the movie file to write
        every = 500,             # required, steps between frames
        shading = :ball,         # lit particles, the default
        size_pixels = 640,       # pixels square, the default
        frames_per_second = 25,  # frames per second, the default
    ),                           # end of Movie call
)                                # end of pack call
```

`frames_per_second` sets how many of the recorded frames are shown each second, so it sets
how long the film plays, not how many frames exist: a frame is drawn every `every` steps,
and `frames_per_second` only re-times the ones already there. That is why raising
`frames_per_second` alone does not make a film smoother: it plays the same frames faster.
The same 87 frames of one run, written at 5, 25 and 60 frames per second, run 17.4 s, 3.5 s
and 1.4 s, and come out at 1.56 MB, 0.91 MB and 0.66 MB — the slow film is the largest,
because each frame sits on the screen longer and the encoder spends more bits on it. The
file-size knob is the frame count, which `every` sets: the same run at 560 pixels is 0.91 MB
with 87 frames (`every = 1000`) and 2.51 MB with 351 (`every = 250`). So choose `every` for
the motion you want to show and `frames_per_second` for the time it takes to show it: 25 to
30 frames per second plays smoothly at page size, and below about 15 a film reads as a
slideshow.

```@raw html
<!-- Absolute URL on purpose, for the reason given above. -->
<video autoplay loop muted playsinline width="100%"
       poster="https://coltonkawamura.github.io/SoftPack/pack/options/movie/frame_rate_poster.png">
  <source src="https://coltonkawamura.github.io/SoftPack/pack/options/movie/frame_rate.mp4"
          type="video/mp4">
  The movie needs a browser that plays MP4.
</video>
```

*The same 87 frames of one run at 560 pixels, left at 5 frames per second (17.4 s) and right
at 60 (1.4 s, held on its last frame so that both columns end together). The left jumps from
frame to frame; the right runs, and then it is over.*

## Adding the particle colors

```julia
using SoftPack                    # load the package

packing = pack(                   # run the packing
    movie = Movie(                # render a movie of the run
        "packing.mp4",            # required, the movie file to write
        every = 500,              # required, steps between frames
        shading = :ball,          # lit particles, the default
        size_pixels = 640,        # pixels square, the default
        frames_per_second = 25,   # frames per second, the default
        particles_color = :auto,  # color from the diameter, the default
    ),                            # end of Movie call
)                                 # end of pack call
```

`particles_color` picks the colors of every frame, with the same three choices as
`render_frame!`: `:auto` (the default) keeps the two colors of a two-size packing and gives
every particle its own color on a continuous size scale once the packing has more than two
distinct diameters, so the movie of a polydisperse packing shows its size distribution
frame after frame. A particle keeps its color for the whole movie, so it stays
recognizable while it moves. `:diameter` forces the scale, and `:species` forces the two
colors: every diameter at or above $0.9\,d_\mathrm{max}$ takes the second color.

```@raw html
<!-- Absolute URL on purpose, for the reason given above. -->
<img width="100%"
     src="https://coltonkawamura.github.io/SoftPack/pack/options/movie/colors.png"
     alt="A polydisperse packing colored by particle size, left with :auto and right with :species">
```

*A polydisperse packing at 560 pixels, left with `particles_color = :auto`, which runs the
continuous size scale, and right with `:species`, which puts every diameter at or above
$0.9\,d_\mathrm{max}$ in the second color.*

## Encoding

Encoding needs `ffmpeg` on the `PATH`. Without it the run still packs and the movie is
skipped with a warning in `packing.control.warnings`; if encoding fails, the frame
directory is kept and its path is reported, so the frames are not lost. MP4 is the
container to choose: the encoder builds the GIF palette from every frame, but a GIF still
stores each frame on its own, so a shaded movie is about ten times smaller as MP4.

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `path` | required | the movie file; the extension picks the container ffmpeg writes |
| `every` | required | steps (an integer) or a period between frames |
| `size_pixels` | `640` | the frame's width and height in pixels |
| `frames_per_second` | `25` | frames per second of the movie |
| `shading` | `:ball` | the shading of every frame: `:ball` (lit) or `:flat` (one color) |
| `particles_color` | `:auto` | how a diameter becomes a color: `:auto`, `:diameter` (one color per size) or `:species` (two colors) |

## Example

```julia
using SoftPack                    # load the package

packing = pack(                   # run the packing
    movie = Movie(                # render a movie of the run
        "packing.mp4",            # the movie file to write
        every = 500,              # steps between frames
        shading = :ball,          # lit particles, the default
        size_pixels = 720,        # frames 720 pixels wide
        frames_per_second = 30,   # 30 frames per second
        particles_color = :auto,  # one color per size when polydisperse
    ),                            # end of Movie call
    particles_number = 256,       # number of particles
    seed = 1,                     # fixed random seed
)                                 # end of pack call

packing.fraction_packing          # measured packing fraction
```
