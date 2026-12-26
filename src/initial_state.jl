# ---------------------------------------------------------------------------
#  The initial state (design §2): random sequential addition of non-touching
#  particles at rest, in a periodic box or inside walls.
# ---------------------------------------------------------------------------

"""
    place_particles_dilute(Val(Dimension), diameters, fraction_packing,
                           random_number_generator, boundary; trials_number_max = 10^4) ->
        (positions, length_box_side, trials_number, trials_number_most)

Place the particles one by one, largest first (equal diameters in index order). A trial
draws one `uniform_draw = rand(random_number_generator)` per axis, `x` then `y` then `z`,
puts the center at `uniform_draw * length_box_side` (periodic) or at
`diameter / 2 + uniform_draw * (length_box_side - diameter)` (walls), and is kept only if
the gap to every placed particle is positive. The box side gives the packing fraction
`fraction_packing`. After `trials_number_max` failed trials for one particle an
`ArgumentError` asks for a lower packing fraction. Returns the positions (in index order),
the side, the total number of trials and the most trials one particle needed.
"""
function place_particles_dilute(::Val{Dimension}, diameters::Vector{Float64},
                                fraction_packing::Float64, random_number_generator,
                                boundary::Boundary = Periodic();
                                trials_number_max::Int = 10^4) where {Dimension}
    particles_number = length(diameters)
    radii = diameters ./ 2
    volume_particles = compute_volume_total(diameters, Dimension)
    length_box_side = compute_length_box_side(volume_particles, fraction_packing, Dimension)
    is_periodic = boundary isa Periodic
    placement_order = sortperm(diameters; rev = true, alg = Base.Sort.MergeSort)  # stable
    positions = fill(zero(SVector{Dimension,Float64}), particles_number)
    cell_grid = CellGrid(SVector{Dimension,Float64}[], length_box_side, maximum(diameters),
                         particles_number)
    is_grid_used = cell_grid.cells_number_per_side >= 3
    particles_placed = Int[]
    trials_number = 0
    trials_number_most = 0
    for index_particle in placement_order
        trials_number_particle = 0
        while true
            trials_number_particle += 1
            trials_number += 1
            position_trial = SVector{Dimension,Float64}(ntuple(Val(Dimension)) do _
                uniform_draw = rand(random_number_generator)
                is_periodic ? uniform_draw * length_box_side :
                radii[index_particle] +
                uniform_draw * (length_box_side - diameters[index_particle])
            end)
            if is_gap_positive(position_trial, radii[index_particle], positions, radii,
                               particles_placed, cell_grid, is_grid_used, length_box_side,
                               is_periodic)
                positions[index_particle] = position_trial
                push!(particles_placed, index_particle)
                is_grid_used &&
                    insert!(cell_grid, index_particle, position_trial, length_box_side)
                break
            end
            trials_number_particle >= trials_number_max &&
                throw(ArgumentError("could not place particle $index_particle after " *
                                    "$trials_number_particle trials at fraction_packing " *
                                    "= $fraction_packing; use a lower fraction_packing"))
        end
        trials_number_most = max(trials_number_most, trials_number_particle)
    end
    return positions, length_box_side, trials_number, trials_number_most
end

function is_gap_positive(position_trial::SVector{Dimension,Float64}, radius::Float64,
                         positions, radii, particles_placed, cell_grid::CellGrid{Dimension},
                         is_grid_used::Bool, length_box_side::Float64,
                         is_periodic::Bool) where {Dimension}
    is_clear = true
    check_particle = index_placed -> begin
        displacement = compute_separation(position_trial, positions[index_placed],
                                          length_box_side, is_periodic)
        if sqrt(dot_in_order(displacement, displacement)) -
           (radii[index_placed] + radius) <= 0
            is_clear = false
        end
    end
    if is_grid_used
        visit_nearby_particles(check_particle, cell_grid,
                               find_cell_index(cell_grid, position_trial, length_box_side))
    else
        foreach(check_particle, particles_placed)
    end
    return is_clear
end
