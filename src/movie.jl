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

const PARTICLE_SMALL_COLOR = (UInt8(70), UInt8(130), UInt8(180))
const PARTICLE_LARGE_COLOR = (UInt8(235), UInt8(145), UInt8(60))
const MARKER_COLOR = (UInt8(30), UInt8(30), UInt8(30))
const FRAME_COLOR = (UInt8(60), UInt8(60), UInt8(60))
const RING_COLOR = (UInt8(200), UInt8(40), UInt8(40))
const BACKGROUND_COLOR = (UInt8(255), UInt8(255), UInt8(255))

# the two colors above split a two-size packing at this fraction of the largest
# diameter, which is what makes a bidisperse packing read as two populations
const FRACTION_DIAMETER_SPECIES_SPLIT = 0.9

# light from the upper left and in front of the page, unit length
const LIGHT_DIRECTION = (-0.42, 0.55, 0.72)
# the half vector between LIGHT_DIRECTION and the view direction (0, 0, 1)
const HALFWAY_DIRECTION = (-0.226, 0.297, 0.928)

"""
    render_frame!(path, system, size_pixels; markers = nothing, margin = 0.0,
                  shading = :ball, background = (255, 255, 255),
                  particles_color = :auto)

Draw the current state as a `size_pixels` by `size_pixels` PPM image: disks (2D) or spheres
seen from above (3D), colored by diameter, with a frame for walls. No axes, no labels.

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
`nothing` draws them exactly when `system.friction_model !== nothing`.

`margin` widens the frame beyond the box by that many length units on every side, which
is how a rotated view of a periodic packing is drawn without cutting its corners off.
With a margin the periodic copies are not drawn, because the frame no longer ends at the
box edge.

The geometry comes from the rotation itself: in 2D the angle of the line is the rotation
angle, and in 3D the line is the body-fixed diameter along `x`, rotated by the rotation
vector with Rodrigues' formula and then projected on the image plane.
"""
function render_frame!(
    path::AbstractString, system::ParticleSystem{Dimension}, size_pixels::Int;
    markers::Union{Bool,Nothing} = nothing, margin::Float64 = 0.0, shading::Symbol = :ball,
    background::NTuple{3,<:Integer} = BACKGROUND_COLOR, particles_color::Symbol = :auto,
    rings::AbstractVector{<:Integer} = Int[]) where {Dimension}
    is_marker_drawn = markers === nothing ? system.friction_model !== nothing : markers
    shading in (:ball, :flat) ||
        throw(ArgumentError("shading must be :ball or :flat, got :$shading"))
    validate_particles_color(particles_color)
    image = Array{Float32}(undef, 3, size_pixels, size_pixels)
    image[1, :, :] .= Float32(background[1])
    image[2, :, :] .= Float32(background[2])
    image[3, :, :] .= Float32(background[3])
    pixels_per_length = size_pixels / (system.length_box_side + 2 * margin)
    drawing_order = collect(eachindex(system.positions))
    if Dimension == 3
        sort!(drawing_order; by = index_particle -> system.positions[index_particle][3])
    end
    colors = choose_particle_colors(system.diameters, particles_color)
    for index_particle in drawing_order
        x_center = (system.positions[index_particle][1] + margin) * pixels_per_length
        y_center = (system.positions[index_particle][2] + margin) * pixels_per_length
        radius_pixels = 0.5 * system.diameters[index_particle] * pixels_per_length
        color = colors[index_particle]
        # in 3D the far spheres fade a little toward the background; the fade is
        # small, because the shading already carries the depth
        fraction_fade = Dimension == 3 ?
            0.12 * (1 - system.positions[index_particle][3] / system.length_box_side) :
            0.0
        # a periodic box wraps particles that cross the frame, so draw the copies too;
        # with a margin the frame is wider than the box, so the copies would be dishonest
        x_centers = Float64[x_center]
        y_centers = Float64[y_center]
        if margin == 0 && system.boundary isa Periodic
            x_center - radius_pixels < 1 && push!(x_centers, x_center + size_pixels)
            x_center + radius_pixels > size_pixels &&
                push!(x_centers, x_center - size_pixels)
            y_center - radius_pixels < 1 && push!(y_centers, y_center + size_pixels)
            y_center + radius_pixels > size_pixels &&
                push!(y_centers, y_center - size_pixels)
        end
        x_direction, y_direction, visibility = is_marker_drawn ?
            compute_direction_marker(system, index_particle) :
            (1.0, 0.0, 0.0)
        line_thickness = max(1, round(Int, radius_pixels / 12))
        for x_copy in x_centers, y_copy in y_centers
            draw_ball!(image, x_copy, y_copy, radius_pixels, color, size_pixels, shading,
                       fraction_fade, background)
            is_marker_drawn || continue
            if visibility < 1 / 6
                draw_ball!(image, x_copy, y_copy, max(1.0, 0.18 * radius_pixels),
                           MARKER_COLOR, size_pixels, :flat, fraction_fade, background)
            else
                length_half = radius_pixels * min(visibility, 1.0)
                draw_segment!(image, x_copy - length_half * x_direction,
                              y_copy - length_half * y_direction,
                              x_copy + length_half * x_direction,
                              y_copy + length_half * y_direction, MARKER_COLOR,
                              line_thickness, size_pixels, fraction_fade, background)
            end
        end
    end
    if system.boundary isa Walls
        pixel_low = round(Int, margin * pixels_per_length) + 1
        pixel_high = round(Int, (margin + system.length_box_side) * pixels_per_length)
        draw_rectangle!(image, pixel_low, pixel_low, pixel_high, pixel_high, FRAME_COLOR,
                        max(1, round(Int, size_pixels / 480)), size_pixels)
    end
    # a ring marks one particle for the reader, the way the boundary pages mark the disk
    # that crosses an edge; it is drawn on the wrapped copies too
    for index_particle in rings
        x_center = (system.positions[index_particle][1] + margin) * pixels_per_length
        y_center = (system.positions[index_particle][2] + margin) * pixels_per_length
        radius_pixels = 0.5 * system.diameters[index_particle] * pixels_per_length + 4
        x_centers = Float64[x_center]
        y_centers = Float64[y_center]
        if margin == 0 && system.boundary isa Periodic
            x_center - radius_pixels < 1 && push!(x_centers, x_center + size_pixels)
            x_center + radius_pixels > size_pixels &&
                push!(x_centers, x_center - size_pixels)
            y_center - radius_pixels < 1 && push!(y_centers, y_center + size_pixels)
            y_center + radius_pixels > size_pixels &&
                push!(y_centers, y_center - size_pixels)
        end
        for x_copy in x_centers, y_copy in y_centers
            draw_ring!(image, x_copy, y_copy, radius_pixels, RING_COLOR,
                       max(2, round(Int, size_pixels / 320)), size_pixels, 0.0, background)
        end
    end
    open(path, "w") do io
        write(io, "P6\n", string(size_pixels), " ", string(size_pixels), "\n255\n")
        bytes = Vector{UInt8}(undef, 3 * size_pixels * size_pixels)
        index_byte = 1
        @inbounds for row in 1:size_pixels, column in 1:size_pixels
            # `blend_pixel!` already stores row 1 (the bottom of the box) at the last
            # image row, so the file is written in that order: the first row of the
            # file is the top of the box. Flipping again here would mirror the image
            # and turn the light upside down.
            pixel_row = row
            for channel in 1:3
                byte_value = round(Int, image[channel, pixel_row, column])
                bytes[index_byte] = UInt8(clamp(byte_value, 0, 255))
                index_byte += 1
            end
        end
        write(io, bytes)                            # row-major, red-green-blue
    end
    return nothing
end

"""
    validate_particles_color(color_scheme)

Reject a `particles_color` other than `:auto`, `:species` or `:diameter`.
"""
function validate_particles_color(color_scheme::Symbol)
    color_scheme in (:auto, :species, :diameter) ||
    throw(ArgumentError(
              "particles_color must be :auto, :species or :diameter, got :$color_scheme"))
    return nothing
end

"""
    count_distinct_diameters(diameters) -> Int

How many distinct diameters the packing holds: 1 for a monodisperse packing, 2 for a
bidisperse one, more once the size distribution is continuous.
"""
count_distinct_diameters(diameters) = length(unique(diameters))

"""
    choose_particle_colors(diameters, color_scheme) -> Vector{NTuple{3,UInt8}}

The color of every particle, in particle order. `:species` uses the two named colors of a
two-size packing, `:diameter` runs the continuous size scale, and `:auto` picks the two
colors while the packing has at most two distinct diameters and the scale once it has more.
"""
function choose_particle_colors(diameters, color_scheme::Symbol)
    isempty(diameters) && return NTuple{3,UInt8}[]
    diameter_min, diameter_max = extrema(diameters)
    is_by_species = color_scheme === :species ||
                    (color_scheme === :auto && count_distinct_diameters(diameters) <= 2)
    colors = Vector{NTuple{3,UInt8}}(undef, length(diameters))
    for index_particle in eachindex(diameters)
        diameter = diameters[index_particle]
        colors[index_particle] = is_by_species ?
            (diameter >= FRACTION_DIAMETER_SPECIES_SPLIT * diameter_max ?
             PARTICLE_LARGE_COLOR :
             PARTICLE_SMALL_COLOR) :
            choose_size_color(diameter, diameter_min, diameter_max)
    end
    return colors
end

"""
    choose_size_color(diameter, diameter_min, diameter_max) -> NTuple{3,UInt8}

The color of one diameter on the continuous size scale: `diameter_min` is the darkest end of
the scale and `diameter_max` the brightest. A packing whose diameters are all equal gets the
middle of the scale, so it still reads as one population.
"""
function choose_size_color(diameter::Real, diameter_min::Real, diameter_max::Real)
    fraction_diameter = diameter_max > diameter_min ?
                        (diameter - diameter_min) / (diameter_max - diameter_min) :
                        0.5
    return compute_viridis_color(fraction_diameter)
end

"""
    compute_viridis_color(fraction) -> NTuple{3,UInt8}

The viridis color at `fraction` in `[0, 1]`, as the published sixth-order polynomial fit
(the table-free approximation of the matplotlib colormap). Viridis is perceptually uniform
and safe for the common forms of color blindness, so a continuous size scale stays readable
as a rank order and not only as a bright-to-dark gradient.
"""
function compute_viridis_color(fraction::Real)
    fraction_clamped = clamp(Float64(fraction), 0.0, 1.0)
    red = 0.2777273272234177 +
          fraction_clamped *
          (0.1050930431085774 +
           fraction_clamped *
           (-0.3308618287255563 +
            fraction_clamped *
            (-4.634230498983486 +
             fraction_clamped *
             (6.228269936347081 +
              fraction_clamped *
              (4.776384997670288 + fraction_clamped * -5.435455855934631)))))
    green = 0.005407344544966578 +
            fraction_clamped *
            (1.404613529898575 +
             fraction_clamped *
             (0.214847559468213 +
              fraction_clamped *
              (-5.799100973351585 +
               fraction_clamped *
               (14.17993336680509 +
                fraction_clamped *
                (-13.74514537774601 + fraction_clamped * 4.645852612178535)))))
    blue = 0.3340998053353061 +
           fraction_clamped *
           (1.384590162594685 +
            fraction_clamped *
            (0.09509516302823659 +
             fraction_clamped *
             (-19.33244095627987 +
              fraction_clamped *
              (56.69055260068105 +
               fraction_clamped *
               (-65.35303263337234 + fraction_clamped * 26.3124352495832)))))
    return (convert_color_to_byte(red), convert_color_to_byte(green),
            convert_color_to_byte(blue))
end

convert_color_to_byte(value::Float64) = UInt8(round(Int, clamp(255 * value, 0.0, 255.0)))

"""
    compute_direction_marker(system, index_particle)

Unit image-plane direction of the diameter line drawn on particle `index_particle`, and how
much of it the projection keeps (1 in 2D, the length of the projected unit vector in 3D).
The line is body-fixed: in 2D it turns with the rotation angle, and in 3D it is the
particle's `x` diameter rotated by the rotation vector, then projected on the image plane.
"""
function compute_direction_marker(system::ParticleSystem, index_particle::Int)
    rotation = system.rotations[index_particle]
    if length(rotation) == 1
        angle = rotation[1]
        return (cos(angle), sin(angle), 1.0)
    end
    angle = sqrt(rotation[1]^2 + rotation[2]^2 + rotation[3]^2)
    if angle < 1e-12
        return (1.0, 0.0, 1.0)
    end
    axis_x, axis_y, axis_z = rotation[1] / angle, rotation[2] / angle, rotation[3] / angle
    cosine, sine = cos(angle), sin(angle)
    # Rodrigues: rotate the x axis about k by the rotation angle
    x_direction = cosine + axis_x * axis_x * (1 - cosine)
    y_direction = axis_z * sine + axis_x * axis_y * (1 - cosine)
    visibility = sqrt(x_direction * x_direction + y_direction * y_direction)
    visibility < 1e-12 && return (1.0, 0.0, 0.0)
    return (x_direction / visibility, y_direction / visibility, visibility)
end

"""
    blend_pixel!(image, column, row, color, opacity, size_pixels)

Blend one pixel with `opacity` in `[0, 1]`; `row` counts up from the bottom.
"""
@inline function blend_pixel!(image, column::Int, row::Int, color, opacity::Float64,
                              size_pixels::Int)
    if 1 <= column <= size_pixels && 1 <= row <= size_pixels
        pixel_row = size_pixels - row + 1
        opacity_behind = 1 - opacity
        @inbounds image[1, pixel_row, column] =
            opacity * color[1] + opacity_behind * image[1, pixel_row, column]
        @inbounds image[2, pixel_row, column] =
            opacity * color[2] + opacity_behind * image[2, pixel_row, column]
        @inbounds image[3, pixel_row, column] =
            opacity * color[3] + opacity_behind * image[3, pixel_row, column]
    end
    return nothing
end

"""
    draw_ring!(image, x_center, y_center, radius_pixels, color, thickness, size_pixels,
               fraction_fade, background)

Draw a circle outline of `radius_pixels` pixels, `thickness` pixels wide, as a run of short
segments so it anti-aliases through the same coverage rule as the marker lines.
"""
function draw_ring!(image, x_center::Float64, y_center::Float64, radius_pixels::Float64,
                    color, thickness::Int, size_pixels::Int, fraction_fade::Float64,
                    background)
    segments_number = max(32, round(Int, 3 * radius_pixels))
    for index_segment in 0:(segments_number - 1)
        angle_start = 2π * index_segment / segments_number
        angle_end = 2π * (index_segment + 1) / segments_number
        draw_segment!(image, x_center + radius_pixels * cos(angle_start),
                      y_center + radius_pixels * sin(angle_start),
                      x_center + radius_pixels * cos(angle_end),
                      y_center + radius_pixels * sin(angle_end), color, thickness,
                      size_pixels, fraction_fade, background)
    end
    return nothing
end

"""
    draw_ball!(image, x_center, y_center, radius_pixels, color, size_pixels, shading,
               fraction_fade, background)

Fill one particle, anti-aliased at the rim. With `shading = :ball` the fill is the light on
a sphere whose silhouette is the disc: the surface normal is recovered from the distance to
the center, a diffuse term follows `LIGHT_DIRECTION`, a specular highlight follows
`HALFWAY_DIRECTION`, and a thin darker rim separates the particle from its neighbors.
"""
function draw_ball!(image, x_center::Float64, y_center::Float64, radius_pixels::Float64,
                    color, size_pixels::Int, shading::Symbol, fraction_fade::Float64,
                    background)
    x_min = max(1, floor(Int, x_center - radius_pixels - 1))
    x_max = min(size_pixels, ceil(Int, x_center + radius_pixels + 1))
    y_min = max(1, floor(Int, y_center - radius_pixels - 1))
    y_max = min(size_pixels, ceil(Int, y_center + radius_pixels + 1))
    x_min > x_max && return nothing
    y_min > y_max && return nothing
    is_ball = shading === :ball && radius_pixels >= 2.0
    @inbounds for row in y_min:y_max, column in x_min:x_max
        x_offset = column - x_center
        y_offset = row - y_center
        distance = sqrt(x_offset * x_offset + y_offset * y_offset)
        # one-pixel coverage ramp at the rim
        opacity = radius_pixels + 0.5 - distance
        opacity <= 0 && continue
        opacity > 1 && (opacity = 1.0)
        red = Float32(color[1])
        green = Float32(color[2])
        blue = Float32(color[3])
        if is_ball
            normal_x = x_offset / radius_pixels
            normal_y = y_offset / radius_pixels
            normal_z_squared = 1 - (normal_x * normal_x + normal_y * normal_y)
            normal_z = normal_z_squared > 0 ? sqrt(normal_z_squared) : 0.0
            light_diffuse = normal_x * LIGHT_DIRECTION[1] + normal_y * LIGHT_DIRECTION[2] +
                            normal_z * LIGHT_DIRECTION[3]
            light_diffuse > 0 || (light_diffuse = 0.0)
            alignment_halfway = normal_x * HALFWAY_DIRECTION[1] +
                                normal_y * HALFWAY_DIRECTION[2] +
                                normal_z * HALFWAY_DIRECTION[3]
            light_specular = alignment_halfway > 0 ? 0.30 * alignment_halfway^22 : 0.0
            brightness = (0.30 + 0.70 * light_diffuse) * (0.80 + 0.20 * normal_z)
            red = red * Float32(brightness) + Float32(255 * light_specular)
            green = green * Float32(brightness) + Float32(255 * light_specular)
            blue = blue * Float32(brightness) + Float32(255 * light_specular)
        end
        if fraction_fade > 0
            red = Float32((1 - fraction_fade) * red + fraction_fade * background[1])
            green = Float32((1 - fraction_fade) * green + fraction_fade * background[2])
            blue = Float32((1 - fraction_fade) * blue + fraction_fade * background[3])
        end
        blend_pixel!(image, column, row, (red, green, blue), opacity, size_pixels)
    end
    return nothing
end

"""
    draw_segment!(image, x_start, y_start, x_end, y_end, color, thickness, size_pixels,
                  fraction_fade, background)

Draw a straight segment `thickness` pixels wide between two points, anti-aliased by
covering each pixel in proportion to its distance from the segment.
"""
function draw_segment!(image, x_start::Float64, y_start::Float64, x_end::Float64,
                       y_end::Float64, color, thickness::Int, size_pixels::Int,
                       fraction_fade::Float64, background)
    half_width = max(0.5, thickness / 2)
    half_width_outer = half_width + 1
    x_min = max(1, floor(Int, min(x_start, x_end) - half_width_outer))
    x_max = min(size_pixels, ceil(Int, max(x_start, x_end) + half_width_outer))
    y_min = max(1, floor(Int, min(y_start, y_end) - half_width_outer))
    y_max = min(size_pixels, ceil(Int, max(y_start, y_end) + half_width_outer))
    x_extent = x_end - x_start
    y_extent = y_end - y_start
    length_squared = x_extent * x_extent + y_extent * y_extent
    color_faded = (Float32((1 - fraction_fade) * color[1] + fraction_fade * background[1]),
                   Float32((1 - fraction_fade) * color[2] + fraction_fade * background[2]),
                   Float32((1 - fraction_fade) * color[3] + fraction_fade * background[3]))
    @inbounds for row in y_min:y_max, column in x_min:x_max
        x_offset = column - x_start
        y_offset = row - y_start
        fraction_along = length_squared > 0 ?
            clamp((x_offset * x_extent + y_offset * y_extent) / length_squared, 0.0, 1.0) :
            0.0
        distance = hypot(x_offset - fraction_along * x_extent,
                         y_offset - fraction_along * y_extent)
        opacity = half_width + 0.5 - distance
        opacity <= 0 && continue
        opacity > 1 && (opacity = 1.0)
        blend_pixel!(image, column, row, color_faded, opacity, size_pixels)
    end
    return nothing
end

"""
    draw_rectangle!(image, x_min, y_min, x_max, y_max, color, thickness, size_pixels)

A `thickness` pixel rectangle at the image border.
"""
function draw_rectangle!(image, x_min::Int, y_min::Int, x_max::Int, y_max::Int, color,
                         thickness::Int, size_pixels::Int)
    for index_line in 0:(thickness - 1)
        for column in x_min:x_max, row in (y_min + index_line, y_max - index_line)
            blend_pixel!(image, column, row, color, 1.0, size_pixels)
        end
        for row in y_min:y_max, column in (x_min + index_line, x_max - index_line)
            blend_pixel!(image, column, row, color, 1.0, size_pixels)
        end
    end
    return nothing
end

"""
    render_packing(path, packing; size_pixels = 1024, markers = nothing, margin = 0.0,
                   shading = :ball, background = (255, 255, 255),
                   particles_color = :auto)

Draw a finished packing to a PPM image `path`. The marker, `shading`, `background` and
`particles_color` rules are the ones of [`render_frame!`](@ref), so a still and a movie
frame of the same packing are colored the same way.
"""
function render_packing(path::AbstractString, packing::Packing; size_pixels::Int = 1024,
                        markers::Union{Bool,Nothing} = nothing,
                        margin::Float64 = 0.0,
                        shading::Symbol = :ball,
                        background::NTuple{3,<:Integer} = BACKGROUND_COLOR,
                        particles_color::Symbol = :auto,
                        rings::AbstractVector{<:Integer} = Int[])
    render_frame!(path, packing.system, size_pixels; markers = markers, margin = margin,
                  shading = shading, background = background,
                  particles_color = particles_color, rings = rings)
    return nothing
end
