# ---------------------------------------------------------------------------
#  Periodic square or cube box of side `length_box_side` (design §2), and the small
#  rotation/vector helpers every layer uses.
# ---------------------------------------------------------------------------

"""
    find_minimum_image(displacement, length_box_side)

The nearest periodic image of a displacement: every component folded into
`[-length_box_side/2, length_box_side/2]`. A displacement already inside is returned
unchanged, bit for bit.
"""
@inline find_minimum_image(displacement::SVector{Dimension,Float64},
                           length_box_side::Float64) where {Dimension} =
    displacement - length_box_side * round.(displacement / length_box_side)

"""
    sum_in_order(transform, values)

`transform(value)` summed over `values` with a plain loop, first to last. Base's `sum` may
reorder the additions (SIMD, pairwise blocks) and its order has changed between Julia
versions; a last-bit change in the box side or a force norm sends FIRE down another path, so
every sum that feeds the trajectory uses this one, keeping a seed's packing the same on
every Julia version (design §10).
"""
function sum_in_order(transform, values)
    total = 0.0
    for value in values
        total += transform(value)
    end
    return total
end
sum_in_order(values) = sum_in_order(identity, values)

"""
    dot_in_order(vector_first, vector_second)

The dot product added component by component, first to last. StaticArrays' `dot` uses a
`@simd` loop, which lets the compiler reorder and fuse the additions differently on
different Julia versions.
"""
@inline function dot_in_order(vector_first::SVector{Dimension,Float64},
                              vector_second::SVector{Dimension,Float64}) where {Dimension}
    total = vector_first[1] * vector_second[1]
    for index_axis in 2:Dimension
        total += vector_first[index_axis] * vector_second[index_axis]
    end
    return total
end

"""
    compute_length_box_side(volume_particles, fraction_packing, dimension)

The side of the square or cube that holds particles of total `volume_particles` at
`fraction_packing`, with `sqrt` and `cbrt` rather than `^(1/D)`, whose implementation has
changed between Julia versions.
"""
compute_length_box_side(volume_particles::Float64, fraction_packing::Float64,
                        dimension::Int) =
    dimension == 2 ? sqrt(volume_particles / fraction_packing) :
    cbrt(volume_particles / fraction_packing)

"""
    wrap_into_box(position, length_box_side)

The position folded into the box `[0, side)` on every axis.
"""
@inline function wrap_into_box(position::SVector{Dimension,Float64},
                               length_box_side::Float64) where {Dimension}
    return SVector{Dimension,Float64}(ntuple(Val(Dimension)) do index_axis
        coordinate = position[index_axis] -
                     length_box_side * floor(position[index_axis] / length_box_side)
        # floor can round a tiny negative value up to side
        coordinate >= length_box_side ? coordinate - length_box_side : coordinate
    end)
end

"""
    count_rotation_components(dimension)

Rotational degrees of freedom per particle: 1 in 2D (a spin about the third axis) and 3 in
3D (a spin vector).
"""
count_rotation_components(dimension::Int) = dimension == 2 ? 1 : 3

# --- Rotation helpers -------------------------------------------------------

"""
    cross_spin_with_position(spin, vector_arm)

`omega x r`: a 2D spin acts on a 2D vector through the third axis, a 3D spin vector by the
ordinary cross product.
"""
@inline cross_spin_with_position(spin::SVector{1,Float64}, vector_arm::SVector{2,Float64}) =
    SVector(-spin[1] * vector_arm[2], spin[1] * vector_arm[1])
@inline cross_spin_with_position(spin::SVector{3,Float64}, vector_arm::SVector{3,Float64}) =
    SVector(spin[2] * vector_arm[3] - spin[3] * vector_arm[2],
            spin[3] * vector_arm[1] - spin[1] * vector_arm[3],
            spin[1] * vector_arm[2] - spin[2] * vector_arm[1])

"""
    cross_position_with_force(vector_arm, force)

`r x f` as a rotation vector: the z component in 2D, the cross product in 3D.
"""
@inline cross_position_with_force(vector_arm::SVector{2,Float64},
                                  force::SVector{2,Float64}) =
    SVector(vector_arm[1] * force[2] - vector_arm[2] * force[1])
@inline cross_position_with_force(vector_arm::SVector{3,Float64},
                                  force::SVector{3,Float64}) =
    SVector(vector_arm[2] * force[3] - vector_arm[3] * force[2],
            vector_arm[3] * force[1] - vector_arm[1] * force[3],
            vector_arm[1] * force[2] - vector_arm[2] * force[1])

"""
    advance_rotation(rotation, rotation_increment)

The rotation vector advanced by `rotation_increment` (a scalar angle in 2D).
"""
@inline advance_rotation(rotation::SVector{1,Float64},
                         rotation_increment::SVector{1,Float64}) =
    SVector(rotation[1] + rotation_increment[1])
@inline advance_rotation(rotation::SVector{3,Float64},
                         rotation_increment::SVector{3,Float64}) =
    rotation + rotation_increment

"""
    compute_tangent(normal)

A unit vector in the contact plane: `normal` turned by +90 degrees in 2D, `e_z x n` in 3D
when `normal` is not parallel to `e_z`, and `e_x` otherwise.
"""
@inline compute_tangent(normal::SVector{2,Float64}) = SVector(-normal[2], normal[1])
@inline function compute_tangent(normal::SVector{3,Float64})
    vector_tangent = SVector(-normal[2], normal[1], 0.0)            # e_z x n
    length_squared = vector_tangent[1]^2 + vector_tangent[2]^2
    if length_squared < 1e-24                # n along z
        return SVector(1.0, 0.0, 0.0)
    end
    return vector_tangent / sqrt(length_squared)
end

"""
    project_onto_plane(vector, normal)

The component of `vector` perpendicular to the unit normal `normal`.
"""
@inline project_onto_plane(vector::SVector{Dimension,Float64},
                           normal::SVector{Dimension,Float64}) where {Dimension} =
    vector - dot_in_order(vector, normal) * normal
