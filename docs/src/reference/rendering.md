# Images and movies

*Up:* [Reference](naming.md)

Every image SoftPack writes comes from the same renderer, `SoftPack.render_frame!`, which
draws the current state into a PPM file with no plotting library. A movie is a directory
of such frames encoded by ffmpeg at the end of the run; a snapshot stores positions rather
than pixels, so it can be redrawn later at any size.

![A frictionless 2D packing of 256 disks](rendering_2d.png)

*256 frictionless Hookean disks at the default packing fraction, 800 pixels square. Blue
and orange mark the two diameters; the shading is the default `shading = :ball`.*

## What a frame shows

- Disks in 2D and spheres seen from above in 3D, colored by diameter: a two-size packing
  puts the small population in one color and the large one in another, and a packing with
  more than two diameters runs one continuous size scale (see [Colors](#Colors)).
- Edges are anti-aliased. Each boundary pixel holds the particle in proportion to the
  area of the particle that falls inside the pixel, so a rim is a smooth curve at any
  size instead of a staircase, and a movie frame does not shimmer as particles move.
- In 3D the particles are drawn far ones first in orthographic projection: a sphere is
  hidden by the sphere in front of it, and its drawn diameter is its true diameter. The
  far ones fade slightly toward the background, which gives the depth a cue without
  shrinking them, because the view has no perspective.
- In a periodic box a particle that crosses the frame is drawn again on the opposite
  side, so the packing looks continuous at the edges. A `Walls` system gets a frame
  instead.
- No axes, no labels, no scale bar: the frame is the box, and its width is the box side.
  `margin` widens the frame beyond the box on every side, which is how a rotated view of
  a periodic packing is drawn without cutting its corners off; with a margin the wrapped
  copies are not drawn, because the frame no longer ends at the box edge.

![A 3D packing of 2000 spheres](rendering_3d.png)

*2000 bidisperse spheres at $P = 10^{-4}$, 800 pixels square: the spheres are drawn in
orthographic projection, far ones first, under the same light.*

## Colors

`particles_color` decides how a diameter becomes a color.

| `particles_color` | What it draws |
|:---|:---|
| `:auto` (the default) | the two colors while the packing has at most two distinct diameters, the size scale once it has more |
| `:species` | always the two colors of a two-size packing: blue below $0.9\,d_\text{max}$, orange above |
| `:diameter` | always the size scale |

The scale is viridis: perceptually uniform and safe for the common forms of color
blindness, so the ordering stays readable and not only the brightness. Dark is the smallest
diameter in the frame and yellow the largest, and the scale spans the diameters actually
drawn, so a narrow spread uses the whole range. A packing whose diameters are all equal
gets the middle of the scale, one color for one population. Two diameters that sit closer
together than one step of the scale share a color: the scale has 8 bits per channel.

![A polydisperse packing with the size scale](rendering_2d_polydisperse.png)

*256 disks drawn uniformly with `spread_diameter = 0.2` at $P = 10^{-4}$, 800 pixels square, the
default `:auto` with `shading = :ball`. Every particle carries its own color, from the
smallest (dark purple) to the largest (yellow), so the size distribution is legible in the
frame instead of being collapsed into two populations.*

The same option is a field of [`Movie()`](../pack/options/movie/Movie.md), so the frames of
a movie are colored the same way as a still.

```julia
render_packing("packing.ppm", packing)                        # :auto, the default
render_packing("sizes.ppm", packing; particles_color = :diameter)  # the size scale
render_packing("two.ppm", packing; particles_color = :species)     # two populations
```

## Shading

`shading = :ball` is the default. Every particle is lit as a ball from the upper left: a
diffuse term, a specular highlight and a thin darker rim. The silhouette is exactly the
particle's diameter, so the size stays readable, and a contact or a small gap reads from
the shading rather than from a color change, which is what makes a dense packing look
like particles in contact instead of a pattern of flat dots.

![The same packing with flat shading](rendering_2d_flat.png)

*The same frame with `shading = :flat`: one fill color per particle, and nothing else.*

`shading = :flat` fills each particle with one color, the way a print figure often does.
It is the cheaper of the two (about half the render time) and it makes the color-to-
diameter mapping unambiguous at a glance, but contacts and gaps have to be read from the
white background alone, and the flat fill shows the aliasing no better than the shading
does.

`Movie()` carries the same choice as its `shading` field, so a movie can be drawn flat
without going through `render_frame!`; the per-frame cost it saves is the same as in the
table below.

`background` sets the color behind the particles, in the same 8-bit RGB triple form; the
default is white.

```julia
render_packing("packing.ppm", packing; size_pixels = 720)  # one 720 px frame
render_packing("flat.ppm", packing; shading = :flat)       # print-style flat fill
render_packing("dark.ppm", packing; background = (20, 22, 28))   # a dark page
render_packing("plain.ppm", packing, markers = false)      # no rotation lines
```

## The rotation marker

`render_frame!` reads `system.friction`: when the system carries friction it draws a thin
dark line through every particle's diameter, at that particle's own rotation angle, so
rotation and rolling are visible in a still as well as in a movie. The line is body-fixed:
in 2D its angle is the rotation angle, and in 3D it is the particle's $x$ diameter turned
by the rotation vector with Rodrigues' formula and then projected on the image plane. A
sphere whose diameter points at the camera shows a foreshortened line, and below a sixth
of the diameter the frame draws a small dot instead, because the line would vanish. The
line is anti-aliased with the same coverage rule as the particle edge, so it stays a
smooth one-pixel stroke rather than a dashed one.

![A 2D packing with the rotation markers](rendering_2d_friction.png)

*256 disks with `CundallStrack(coefficient_friction = 0.3)`: the diameter lines are drawn
on every particle, at its own rotation angle, and the packing is looser than the
frictionless one above.*

Pass `markers = true` or `markers = false` to `render_frame!` or to `render_packing` to
force the lines on or off; the default `nothing` follows the friction setting.

## Movies

```julia
options = (; every = 250, size_pixels = 800, frames_per_second = 20)  # what the movies share
shaded = Movie("packing.mp4"; options...)                             # lit frames, the default
flat = Movie("flat.mp4"; options..., shading = :flat)                 # flat, about half the cost
sized = Movie("sizes.mp4"; options..., particles_color = :diameter)   # one color per size
pack(movie = shaded)                                                  # frames during the run
```

A `Movie` renders a frame every `every` steps (or every elapsed interval) into a
temporary directory and encodes them into `path` when the run ends. The PPM frames are
deleted afterward unless encoding failed, in which case the directory is kept and its
path is reported in `packing.control.warnings`. Encoding needs `ffmpeg` on the `PATH`; a
run without it still packs, and the movie is skipped with a warning.

MP4 is the container to choose for shaded frames. The encoder builds the palette from
every frame, so the gradients in the shading survive, but a GIF still stores each frame on
its own: the default packing at 800 pixels and 20 frames per second is about 4 MB as MP4
and about 50 MB as GIF.

## Cost

Rendering is a per-pixel loop in Julia and costs milliseconds per frame:

| Frame | `:flat` | `:ball` |
|:---|:---|:---|
| 256 disks, 720 pixels | 2 ms | 5 ms |
| 256 disks, 1024 pixels | 6 ms | 12 ms |
| 512 spheres, 720 pixels | 12 ms | 39 ms |
| 512 spheres, 1024 pixels | 26 ms | 79 ms |

A movie every 250 steps over the 87,757 step default run is 351 frames. End to end, the
packing takes 0.76 s and the frames plus the encode take 4.0 s with `:ball` at 800 pixels
and 2.5 s with `:flat`; the PPM frames are 3 bytes per pixel before encoding (1.9 MB at
800 pixels), they live in the temporary directory, and only the encoded movie is kept.
