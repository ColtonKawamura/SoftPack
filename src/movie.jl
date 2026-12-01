# ---------------------------------------------------------------------------
#  Movie frames (design §11): each frame is a PPM image drawn straight from the
#  positions; ffmpeg turns the frames into the movie at the end of the run.
#  A PPM needs no library, and ffmpeg is the only external tool.
#
#  The frame is anti-aliased (analytic one-pixel coverage, no supersampling) and,
#  by default, every particle is shaded as a lit ball: a light from the upper
#  left, a diffuse term, a specular highlight and a thin darker rim. Contacts and
#  overlaps then read without transparency, which a flat fill cannot show.
#  `shading = :flat` restores the plain fill for print figures that want it.
#
#  Two particles are drawn in two named colors; a packing whose diameters take
#  more than two values draws one continuous size scale instead, so a
#  polydisperse packing shows its size distribution (see `particles_color`).
# ---------------------------------------------------------------------------

const SMALL_COLOR = (UInt8(70), UInt8(130), UInt8(180))
const LARGE_COLOR = (UInt8(235), UInt8(145), UInt8(60))
const MARKER_COLOR = (UInt8(30), UInt8(30), UInt8(30))
const FRAME_COLOR = (UInt8(60), UInt8(60), UInt8(60))
const RING_COLOR = (UInt8(200), UInt8(40), UInt8(40))
const BACKGROUND_COLOR = (UInt8(255), UInt8(255), UInt8(255))

# the two colors above split a two-size packing at this fraction of the largest
# diameter, which is what makes a bidisperse packing read as two populations
const SPECIES_SPLIT = 0.9

# light from the upper left and in front of the page, unit length
const LIGHT = (-0.42, 0.55, 0.72)
# the half vector between LIGHT and the view direction (0, 0, 1)
const HALF = (-0.226, 0.297, 0.928)

"""
    render_frame!(path, system, size; markers = nothing, margin = 0.0,
                  shading = :ball, background = (255, 255, 255),
                  particles_color = :auto)

Draw the current state as a `size` by `size` PPM image: disks (2D) or spheres seen from
above (3D), colored by diameter, with a frame for walls. No axes, no labels.

`particles_color` decides how a diameter becomes a color. `:auto` (the default) keeps the
two named colors while the packing has at most two distinct diameters, and switches to a
continuous size scale once it has more, which is what a polydisperse packing needs: every
particle then gets its own color, ordered from the smallest diameter to the largest along
a perceptually uniform, colorblind-safe scale (viridis). `:species` always uses the two
colors of a two-size packing, and `:diameter` always uses the scale. The scale maps the
diameters actually present in this frame, so the darkest particle is the smallest one and
the brightest the largest; a packing whose diameters are all equal draws one mid-scale
color.

Edges are anti-aliased by covering each boundary pixel in proportion to the area of the
particle inside it, so a still or a movie frame has no stair-stepped rim at any size.

`shading = :ball` (the default) lights every particle as a ball from the upper left: a
diffuse term, a specular highlight and a thin darker rim. The silhouette is exactly the
particle's diameter, so the size stays readable, and a contact or a small gap reads from
the shading instead of from a color change. `shading = :flat` fills each particle with
one color, the way a print figure often does; it is cheaper, and it hides nothing behind
a gradient. `background` sets the color behind the particles.

In 3D the particles are drawn in orthographic projection, far ones first, so a sphere
behind another is occluded by it, and the far ones are faded slightly toward the
background to give the depth a cue. Their drawn diameter is the true diameter: the depth
does not shrink them, because the view has no perspective.

When the system carries friction, every particle also gets a thin dark line through its
diameter, at the particle's own rotation angle, so the rotation is visible in a movie or
a still. A sphere whose diameter line points at the camera is foreshortened; when it is
shorter than a sixth of the diameter the frame draws a small dot instead, because the
line would vanish. `markers = true` or `false` forces the lines on or off; the default
`nothing` draws them exactly when `system.friction !== nothing`.

`margin` widens the frame beyond the box by that many length units on every side, which
is how a rotated view of a periodic packing is drawn without cutting its corners off.
With a margin the periodic copies are not drawn, because the frame no longer ends at the
box edge.

The geometry comes from the rotation itself: in 2D the angle of the line is the rotation
angle, and in 3D the line is the body-fixed diameter along `x`, rotated by the rotation
vector with Rodrigues' formula and then projected on the image plane.
"""
function render_frame!(path::AbstractString, s::System{D}, size::Int;
                       markers::Union{Bool,Nothing} = nothing,
                       margin::Float64 = 0.0,
                       shading::Symbol = :ball,
                       background::NTuple{3,<:Integer} = BACKGROUND_COLOR,
                       particles_color::Symbol = :auto,
                       rings::AbstractVector{<:Integer} = Int[]) where {D}
    draw_markers = markers === nothing ? s.friction !== nothing : markers
    shading in (:ball, :flat) ||
        throw(ArgumentError("shading must be :ball or :flat, got :$shading"))
    validate_particles_color(particles_color)
    image = Array{Float32}(undef, 3, size, size)
    image[1, :, :] .= Float32(background[1])
    image[2, :, :] .= Float32(background[2])
    image[3, :, :] .= Float32(background[3])
    scale = size / (s.side + 2 * margin)
    order = collect(eachindex(s.positions))
    if D == 3
        sort!(order; by = i -> s.positions[i][3])
    end
    colors = particle_colors(s.diameters, particles_color)
    for i in order
        x = (s.positions[i][1] + margin) * scale
        y = (s.positions[i][2] + margin) * scale
        radius = 0.5 * s.diameters[i] * scale
        color = colors[i]
        # in 3D the far spheres fade a little toward the background; the fade is
        # small, because the shading already carries the depth
        fade = D == 3 ? 0.12 * (1 - s.positions[i][3] / s.side) : 0.0
        # a periodic box wraps particles that cross the frame, so draw the copies too;
        # with a margin the frame is wider than the box, so the copies would be dishonest
        xs = Float64[x]
        ys = Float64[y]
        if margin == 0 && s.boundary isa Periodic
            x - radius < 1 && push!(xs, x + size)
            x + radius > size && push!(xs, x - size)
            y - radius < 1 && push!(ys, y + size)
            y + radius > size && push!(ys, y - size)
        end
        ux, uy, visibility = draw_markers ? marker_direction(s, i) : (1.0, 0.0, 0.0)
        thickness = max(1, round(Int, radius / 12))
        for dx in xs, dy in ys
            draw_ball!(image, dx, dy, radius, color, size, shading, fade, background)
            draw_markers || continue
            if visibility < 1 / 6
                draw_ball!(image, dx, dy, max(1.0, 0.18 * radius), MARKER_COLOR, size,
                           :flat, fade, background)
            else
                half = radius * min(visibility, 1.0)
                draw_segment!(image, dx - half * ux, dy - half * uy,
                              dx + half * ux, dy + half * uy, MARKER_COLOR,
                              thickness, size, fade, background)
            end
        end
    end
    if s.boundary isa Walls
        low = round(Int, margin * scale) + 1
        high = round(Int, (margin + s.side) * scale)
        draw_rectangle!(image, low, low, high, high, FRAME_COLOR,
                        max(1, round(Int, size / 480)), size)
    end
    # a ring marks one particle for the reader, the way the boundary pages mark the disk
    # that crosses an edge; it is drawn on the wrapped copies too
    for i in rings
        x = (s.positions[i][1] + margin) * scale
        y = (s.positions[i][2] + margin) * scale
        radius = 0.5 * s.diameters[i] * scale + 4
        xs = Float64[x]
        ys = Float64[y]
        if margin == 0 && s.boundary isa Periodic
            x - radius < 1 && push!(xs, x + size)
            x + radius > size && push!(xs, x - size)
            y - radius < 1 && push!(ys, y + size)
            y + radius > size && push!(ys, y - size)
        end
        for dx in xs, dy in ys
            draw_ring!(image, dx, dy, radius, RING_COLOR, max(2, round(Int, size / 320)), size,
                       0.0, background)
        end
    end
    open(path, "w") do io
        write(io, "P6\n", string(size), " ", string(size), "\n255\n")
        bytes = Vector{UInt8}(undef, 3 * size * size)
        k = 1
        @inbounds for row in 1:size, column in 1:size
            # `blend_pixel!` already stores row 1 (the bottom of the box) at the last
            # image row, so the file is written in that order: the first row of the
            # file is the top of the box. Flipping again here would mirror the image
            # and turn the light upside down.
            pixel_row = row
            for channel in 1:3
                value = round(Int, image[channel, pixel_row, column])
                bytes[k] = UInt8(clamp(value, 0, 255))
                k += 1
            end
        end
        write(io, bytes)                            # row-major, red-green-blue
    end
    return nothing
end

"""
    validate_particles_color(scheme)

Reject a `particles_color` other than `:auto`, `:species` or `:diameter`.
"""
function validate_particles_color(scheme::Symbol)
    scheme in (:auto, :species, :diameter) ||
        throw(ArgumentError("particles_color must be :auto, :species or :diameter, got :$scheme"))
    return nothing
end

"""
    diameter_classes(diameters) -> Int

How many distinct diameters the packing holds: 1 for a monodisperse packing, 2 for a
bidisperse one, more once the size distribution is continuous.
"""
diameter_classes(diameters) = length(unique(diameters))

"""
    particle_colors(diameters, scheme) -> Vector{NTuple{3,UInt8}}

The color of every particle, in particle order. `:species` uses the two named colors of a
two-size packing, `:diameter` runs the continuous size scale, and `:auto` picks the two
colors while the packing has at most two distinct diameters and the scale once it has more.
"""
function particle_colors(diameters, scheme::Symbol)
    isempty(diameters) && return NTuple{3,UInt8}[]
    d_min, d_max = extrema(diameters)
    species = scheme === :species ||
              (scheme === :auto && diameter_classes(diameters) <= 2)
    colors = Vector{NTuple{3,UInt8}}(undef, length(diameters))
    for i in eachindex(diameters)
        d = diameters[i]
        colors[i] = species ? (d >= SPECIES_SPLIT * d_max ? LARGE_COLOR : SMALL_COLOR) :
                              size_color(d, d_min, d_max)
    end
    return colors
end

"""
    size_color(diameter, d_min, d_max) -> NTuple{3,UInt8}

The color of one diameter on the continuous size scale: `d_min` is the darkest end of the
scale and `d_max` the brightest. A packing whose diameters are all equal gets the middle of
the scale, so it still reads as one population.
"""
function size_color(diameter::Real, d_min::Real, d_max::Real)
    t = d_max > d_min ? (diameter - d_min) / (d_max - d_min) : 0.5
    return viridis_color(t)
end

"""
    viridis_color(t) -> NTuple{3,UInt8}

The viridis color at `t` in `[0, 1]`, as the published sixth-order polynomial fit (the
table-free approximation of the matplotlib colormap). Viridis is perceptually uniform and
safe for the common forms of color blindness, so a continuous size scale stays readable as
a rank order and not only as a bright-to-dark gradient.
"""
function viridis_color(t::Real)
    x = clamp(Float64(t), 0.0, 1.0)
    r = 0.2777273272234177 + x * (0.1050930431085774 + x * (-0.3308618287255563 +
        x * (-4.634230498983486 + x * (6.228269936347081 + x * (4.776384997670288 +
        x * -5.435455855934631)))))
    g = 0.005407344544966578 + x * (1.404613529898575 + x * (0.214847559468213 +
        x * (-5.799100973351585 + x * (14.17993336680509 + x * (-13.74514537774601 +
        x * 4.645852612178535)))))
    b = 0.3340998053353061 + x * (1.384590162594685 + x * (0.09509516302823659 +
        x * (-19.33244095627987 + x * (56.69055260068105 + x * (-65.35303263337234 +
        x * 26.3124352495832)))))
    return (color_byte(r), color_byte(g), color_byte(b))
end

color_byte(value::Float64) = UInt8(round(Int, clamp(255 * value, 0.0, 255.0)))

"""
    marker_direction(system, i)

Unit image-plane direction of the diameter line drawn on particle `i`, and how much of it
the projection keeps (1 in 2D, the length of the projected unit vector in 3D). The line
is body-fixed: in 2D it turns with the rotation angle, and in 3D it is the particle's
`x` diameter rotated by the rotation vector, then projected on the image plane.
"""
function marker_direction(s::System, i::Int)
    w = s.rotations[i]
    if length(w) == 1
        angle = w[1]
        return (cos(angle), sin(angle), 1.0)
    end
    angle = sqrt(w[1]^2 + w[2]^2 + w[3]^2)
    if angle < 1e-12
        return (1.0, 0.0, 1.0)
    end
    kx, ky, kz = w[1] / angle, w[2] / angle, w[3] / angle
    c, sn = cos(angle), sin(angle)
    # Rodrigues: rotate the x axis about k by the rotation angle
    ux = c + kx * kx * (1 - c)
    uy = kz * sn + kx * ky * (1 - c)
    visibility = sqrt(ux * ux + uy * uy)
    visibility < 1e-12 && return (1.0, 0.0, 0.0)
    return (ux / visibility, uy / visibility, visibility)
end

"""
    blend_pixel!(image, column, row, color, alpha, size)

Blend one pixel with `alpha` in `[0, 1]`; `row` counts up from the bottom.
"""
@inline function blend_pixel!(image, column::Int, row::Int, color, alpha::Float64,
                              size::Int)
    if 1 <= column <= size && 1 <= row <= size
        pixel_row = size - row + 1
        stay = 1 - alpha
        @inbounds image[1, pixel_row, column] = alpha * color[1] + stay * image[1, pixel_row, column]
        @inbounds image[2, pixel_row, column] = alpha * color[2] + stay * image[2, pixel_row, column]
        @inbounds image[3, pixel_row, column] = alpha * color[3] + stay * image[3, pixel_row, column]
    end
    return nothing
end

"""
    draw_ring!(image, x, y, radius, color, thickness, size, fade, background)

Draw a circle outline of `radius` pixels, `thickness` pixels wide, as a run of short
segments so it anti-aliases through the same coverage rule as the marker lines.
"""
function draw_ring!(image, x::Float64, y::Float64, radius::Float64, color, thickness::Int,
                   size::Int, fade::Float64, background)
    segments = max(32, round(Int, 3 * radius))
    for k in 0:(segments - 1)
        a0 = 2π * k / segments
        a1 = 2π * (k + 1) / segments
        draw_segment!(image, x + radius * cos(a0), y + radius * sin(a0),
                      x + radius * cos(a1), y + radius * sin(a1), color, thickness, size,
                      fade, background)
    end
    return nothing
end

"""
    draw_ball!(image, x, y, radius, color, size, shading, fade, background)

Fill one particle, anti-aliased at the rim. With `shading = :ball` the fill is the light
on a sphere whose silhouette is the disc: the surface normal is recovered from the
distance to the center, a diffuse term follows `LIGHT`, a specular highlight follows
`HALF`, and a thin darker rim separates the particle from its neighbors.
"""
function draw_ball!(image, x::Float64, y::Float64, radius::Float64, color, size::Int,
                    shading::Symbol, fade::Float64, background)
    x_min = max(1, floor(Int, x - radius - 1))
    x_max = min(size, ceil(Int, x + radius + 1))
    y_min = max(1, floor(Int, y - radius - 1))
    y_max = min(size, ceil(Int, y + radius + 1))
    x_min > x_max && return nothing
    y_min > y_max && return nothing
    ball = shading === :ball && radius >= 2.0
    @inbounds for row in y_min:y_max, column in x_min:x_max
        dx = column - x
        dy = row - y
        distance = sqrt(dx * dx + dy * dy)
        alpha = radius + 0.5 - distance          # one-pixel coverage ramp at the rim
        alpha <= 0 && continue
        alpha > 1 && (alpha = 1.0)
        r = Float32(color[1])
        g = Float32(color[2])
        b = Float32(color[3])
        if ball
            u = dx / radius
            v = dy / radius
            inside = 1 - (u * u + v * v)
            nz = inside > 0 ? sqrt(inside) : 0.0
            diffuse = u * LIGHT[1] + v * LIGHT[2] + nz * LIGHT[3]
            diffuse > 0 || (diffuse = 0.0)
            half = u * HALF[1] + v * HALF[2] + nz * HALF[3]
            specular = half > 0 ? 0.30 * half^22 : 0.0
            lambert = (0.30 + 0.70 * diffuse) * (0.80 + 0.20 * nz)
            r = r * Float32(lambert) + Float32(255 * specular)
            g = g * Float32(lambert) + Float32(255 * specular)
            b = b * Float32(lambert) + Float32(255 * specular)
        end
        if fade > 0
            r = Float32((1 - fade) * r + fade * background[1])
            g = Float32((1 - fade) * g + fade * background[2])
            b = Float32((1 - fade) * b + fade * background[3])
        end
        blend_pixel!(image, column, row, (r, g, b), alpha, size)
    end
    return nothing
end

"""
    draw_segment!(image, x0, y0, x1, y1, color, thickness, size, fade, background)

Draw a straight segment `thickness` pixels wide between two points, anti-aliased by
covering each pixel in proportion to its distance from the segment.
"""
function draw_segment!(image, x0::Float64, y0::Float64, x1::Float64, y1::Float64,
                       color, thickness::Int, size::Int, fade::Float64, background)
    half_width = max(0.5, thickness / 2)
    reach = half_width + 1
    x_min = max(1, floor(Int, min(x0, x1) - reach))
    x_max = min(size, ceil(Int, max(x0, x1) + reach))
    y_min = max(1, floor(Int, min(y0, y1) - reach))
    y_max = min(size, ceil(Int, max(y0, y1) + reach))
    ex = x1 - x0
    ey = y1 - y0
    length_squared = ex * ex + ey * ey
    rgb = (Float32((1 - fade) * color[1] + fade * background[1]),
           Float32((1 - fade) * color[2] + fade * background[2]),
           Float32((1 - fade) * color[3] + fade * background[3]))
    @inbounds for row in y_min:y_max, column in x_min:x_max
        px = column - x0
        py = row - y0
        t = length_squared > 0 ? clamp((px * ex + py * ey) / length_squared, 0.0, 1.0) : 0.0
        distance = hypot(px - t * ex, py - t * ey)
        alpha = half_width + 0.5 - distance
        alpha <= 0 && continue
        alpha > 1 && (alpha = 1.0)
        blend_pixel!(image, column, row, rgb, alpha, size)
    end
    return nothing
end

"""
    draw_rectangle!(image, x_min, y_min, x_max, y_max, color, thickness, size)

A `thickness` pixel rectangle at the image border.
"""
function draw_rectangle!(image, x_min::Int, y_min::Int, x_max::Int, y_max::Int, color,
                         thickness::Int, size::Int)
    for k in 0:(thickness - 1)
        for column in x_min:x_max, row in (y_min + k, y_max - k)
            blend_pixel!(image, column, row, color, 1.0, size)
        end
        for row in y_min:y_max, column in (x_min + k, x_max - k)
            blend_pixel!(image, column, row, color, 1.0, size)
        end
    end
    return nothing
end

"""
    render_packing(path, packing; size = 1024, markers = nothing, margin = 0.0,
                   shading = :ball, background = (255, 255, 255),
                   particles_color = :auto)

Draw a finished packing to a PPM image `path`. The marker, `shading`, `background` and
`particles_color` rules are the ones of [`render_frame!`](@ref), so a still and a movie
frame of the same packing are colored the same way.
"""
function render_packing(path::AbstractString, p::Packing; size::Int = 1024,
                        markers::Union{Bool,Nothing} = nothing,
                        margin::Float64 = 0.0,
                        shading::Symbol = :ball,
                        background::NTuple{3,<:Integer} = BACKGROUND_COLOR,
                        particles_color::Symbol = :auto,
                        rings::AbstractVector{<:Integer} = Int[])
    render_frame!(path, p.system, size; markers = markers, margin = margin,
                  shading = shading, background = background,
                  particles_color = particles_color, rings = rings)
    return nothing
end
