# ---------------------------------------------------------------------------
#  Neighbor search: a Verlet list built with a cell grid.
#
#  The list holds every pair whose distance is below the contact distance plus a
#  skin. It stays valid until some particle has moved more than half the skin, or
#  the box side has changed. Forces always recompute the distance, so wrapping
#  positions between builds is harmless. Each pair also carries the contact
#  history of design §7: the tangential spring and its sliding flag.
# ---------------------------------------------------------------------------

mutable struct NeighborList{Dimension}
    thickness_skin::Float64
    particles_first::Vector{Int}
    particles_second::Vector{Int}
    positions_reference::Vector{SVector{Dimension,Float64}}
    length_box_side::Float64
    is_periodic::Bool
    springs_tangential::Vector{SVector{Dimension,Float64}}
    is_sliding::BitVector
end

NeighborList{Dimension}(thickness_skin::Float64) where {Dimension} =
    NeighborList{Dimension}(thickness_skin, Int[], Int[], SVector{Dimension,Float64}[], NaN,
                            true, SVector{Dimension,Float64}[], falses(0))

"""
    compute_separation(position_first, position_second, length_box_side, is_periodic)

The vector from `position_second` to `position_first`: the nearest periodic image when
`is_periodic`, the plain difference at walls.
"""
@inline compute_separation(position_first::SVector{Dimension,Float64},
                           position_second::SVector{Dimension,Float64},
                           length_box_side::Float64, is_periodic::Bool) where {Dimension} =
    is_periodic ? find_minimum_image(position_first - position_second, length_box_side) :
    position_first - position_second

"""
    CellGrid

Particles binned into `cells_number_per_side^D` cells of side at least `length_cell_min`,
stored as linked lists (`first_particle_in_cell` per cell, `next_particle_in_cell` per
particle). Two particles closer than `length_cell_min` are in the same or adjacent cells.
With fewer than 3 cells per side the grid is not used.
"""
struct CellGrid{Dimension}
    cells_number_per_side::Int
    first_particle_in_cell::Vector{Int}
    next_particle_in_cell::Vector{Int}
    particle_cell::Vector{CartesianIndex{Dimension}}
end

function CellGrid(positions::Vector{SVector{Dimension,Float64}}, length_box_side::Float64,
                  length_cell_min::Float64,
                  particles_number_max::Int = length(positions)) where {Dimension}
    cells_number_per_side = max(1, floor(Int, length_box_side / length_cell_min))
    first_particle_in_cell = zeros(Int, cells_number_per_side^Dimension)
    cell_grid = CellGrid{Dimension}(
        cells_number_per_side, first_particle_in_cell, zeros(Int, particles_number_max),
        Vector{CartesianIndex{Dimension}}(undef, particles_number_max))
    for index_particle in eachindex(positions)
        insert!(cell_grid, index_particle, positions[index_particle], length_box_side)
    end
    return cell_grid
end

@inline function find_cell_index(cell_grid::CellGrid{Dimension},
                                 position::SVector{Dimension,Float64},
                                 length_box_side::Float64) where {Dimension}
    cells_number_per_side = cell_grid.cells_number_per_side
    return CartesianIndex(ntuple(index_axis -> clamp(floor(Int, position[index_axis] /
                                                                length_box_side *
                                                                cells_number_per_side) + 1,
                                                     1, cells_number_per_side),
                                 Val(Dimension)))
end

@inline find_linear_index(cell_grid::CellGrid{Dimension},
                          cell::CartesianIndex{Dimension}) where {Dimension} =
    LinearIndices(ntuple(_ -> cell_grid.cells_number_per_side, Val(Dimension)))[cell]

function Base.insert!(cell_grid::CellGrid{Dimension}, index_particle::Int,
                      position::SVector{Dimension,Float64},
                      length_box_side::Float64) where {Dimension}
    cell = find_cell_index(cell_grid, position, length_box_side)
    cell_grid.particle_cell[index_particle] = cell
    index_cell = find_linear_index(cell_grid, cell)
    cell_grid.next_particle_in_cell[index_particle] =
        cell_grid.first_particle_in_cell[index_cell]
    cell_grid.first_particle_in_cell[index_cell] = index_particle
    return cell_grid
end

"""
    visit_nearby_particles(visit_particle, cell_grid, cell)

Call `visit_particle(index_particle)` for every particle in `cell` and its `3^D - 1`
neighbor cells. Needs at least 3 cells per side, so that the neighbor cells are distinct.
"""
@inline function visit_nearby_particles(
    visit_particle::VisitFunction, cell_grid::CellGrid{Dimension},
    cell::CartesianIndex{Dimension}) where {VisitFunction,Dimension}
    cells_number_per_side = cell_grid.cells_number_per_side
    for cell_offset in CartesianIndices(ntuple(_ -> -1:1, Val(Dimension)))
        cell_neighbor = CartesianIndex(ntuple(index_axis -> mod1(cell[index_axis] +
                                                                 cell_offset[index_axis],
                                                                 cells_number_per_side),
                                              Val(Dimension)))
        index_particle =
            cell_grid.first_particle_in_cell[find_linear_index(cell_grid, cell_neighbor)]
        while index_particle != 0
            visit_particle(index_particle)
            index_particle = cell_grid.next_particle_in_cell[index_particle]
        end
    end
    return nothing
end

"""
    build_neighbors_list!(neighbors_list, positions, diameters, length_box_side,
                          is_periodic)

Wrap the positions into a periodic box (in place) and rebuild the pair list, carrying the
tangential spring and sliding flag of every pair that was already in the old list.
"""
function build_neighbors_list!(neighbors_list::NeighborList{Dimension},
                               positions::Vector{SVector{Dimension,Float64}},
                               diameters::Vector{Float64}, length_box_side::Float64,
                               is_periodic::Bool = true) where {Dimension}
    particles_number = length(positions)
    length_cell_min = maximum(diameters) + neighbors_list.thickness_skin
    # PROVISIONAL: tiny systems, where one pair could touch through two images, are refused
    # rather than handled; the design allows any particles_number >= 2 (design §2).
    if is_periodic
        length_box_side > 2 * length_cell_min ||
        throw(ArgumentError(
                  "the box side $(length_box_side) is too small for the nearest-image " *
                  "rule with the " *
                  "largest diameter $(maximum(diameters)); use more particles"))
        for index_first in 1:particles_number
            positions[index_first] = wrap_into_box(positions[index_first], length_box_side)
        end
    end
    index_pair_previous = Dict{Tuple{Int,Int},Int}()
    for index_pair in eachindex(neighbors_list.particles_first)
        index_pair_previous[(neighbors_list.particles_first[index_pair],
                             neighbors_list.particles_second[index_pair])] =
            index_pair
    end
    springs_tangential_previous = copy(neighbors_list.springs_tangential)
    is_sliding_previous = copy(neighbors_list.is_sliding)
    empty!(neighbors_list.particles_first)
    empty!(neighbors_list.particles_second)
    empty!(neighbors_list.springs_tangential)
    empty!(neighbors_list.is_sliding)
    add_pair_if_close = (index_first, index_second) -> begin
        distance_cutoff = (diameters[index_first] + diameters[index_second]) / 2 +
                          neighbors_list.thickness_skin
        displacement = compute_separation(positions[index_first], positions[index_second],
                                          length_box_side, is_periodic)
        if dot_in_order(displacement, displacement) < distance_cutoff^2
            push!(neighbors_list.particles_first, index_first)
            push!(neighbors_list.particles_second, index_second)
            index_pair = get(index_pair_previous, (index_first, index_second), 0)
            if index_pair == 0
                push!(neighbors_list.springs_tangential, zero(SVector{Dimension,Float64}))
                push!(neighbors_list.is_sliding, false)
            else
                push!(neighbors_list.springs_tangential,
                      springs_tangential_previous[index_pair])
                push!(neighbors_list.is_sliding, is_sliding_previous[index_pair])
            end
        end
    end
    cell_grid = CellGrid(positions, length_box_side, length_cell_min)
    if cell_grid.cells_number_per_side < 3
        for index_first in 1:particles_number-1,
            index_second in index_first+1:particles_number
            add_pair_if_close(index_first, index_second)
        end
    else
        for index_first in 1:particles_number
            visit_nearby_particles(index_second -> (index_second > index_first &&
                                                    add_pair_if_close(index_first,
                                                                      index_second)),
                                   cell_grid, cell_grid.particle_cell[index_first])
        end
    end
    neighbors_list.positions_reference = copy(positions)
    neighbors_list.length_box_side = length_box_side
    neighbors_list.is_periodic = is_periodic
    return neighbors_list
end

"""
    needs_rebuild(neighbors_list, positions, length_box_side) -> Bool

True when the box side has changed or some particle has moved more than half the skin
since the last build.
"""
function needs_rebuild(neighbors_list::NeighborList{Dimension},
                       positions::Vector{SVector{Dimension,Float64}},
                       length_box_side::Float64) where {Dimension}
    length_box_side == neighbors_list.length_box_side || return true
    distance_squared_max = (neighbors_list.thickness_skin / 2)^2
    @inbounds for index_particle in eachindex(positions)
        displacement = compute_separation(
            positions[index_particle], neighbors_list.positions_reference[index_particle],
            length_box_side, neighbors_list.is_periodic)
        dot_in_order(displacement, displacement) > distance_squared_max && return true
    end
    return false
end
