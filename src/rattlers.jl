# ---------------------------------------------------------------------------
#  Rattler rules (design §9).
# ---------------------------------------------------------------------------

"""
    find_rattlers(packing, rattlers_criteria) -> BitVector

Apply a rattler rule to a finished packing; `true` marks a rattler. `rattlers_criteria` is
`ContactCount(...)`, `TwoContact()`, `ForceFloor(...)`, `Unresolved(...)`, `nothing`
(no rattlers) or any function that takes the `Packing` and returns one `Bool` per particle
(PROVISIONAL: the design says "a function of the contact network" (design §9) and has not
fixed its argument).
"""
find_rattlers(packing::Packing, rattlers_criteria) = find_rattlers(
    rattlers_criteria, packing.contacts_table, length(packing.diameters), packing.settings)

find_rattlers(packing::Packing, rattlers_criteria::Function) =
    BitVector(rattlers_criteria(packing))

find_rattlers(::Nothing, contacts_table::ContactTable, particles_number::Int, settings) =
    falses(particles_number)

"""
    find_coefficient_friction(settings) -> Union{Nothing,Float64}

The friction coefficient of a run, or `nothing` when frictionless.
"""
find_coefficient_friction(settings) = settings.friction_model === nothing ? nothing :
                                      settings.friction_model.coefficient_friction

"""
    find_contacts_number_min(rattlers_criteria, dimension, has_friction)

The fewest contacts a particle needs under the rule: `D + 1` frictionless or 2 with
friction for `ContactCount`, 3 for `TwoContact` (removes two or fewer), 2 for
`ForceFloor` and `Unresolved`.
"""
find_contacts_number_min(::ContactCount, dimension::Int, has_friction::Bool) =
    has_friction ? 2 : dimension + 1
find_contacts_number_min(::TwoContact, dimension::Int, has_friction::Bool) = 3
find_contacts_number_min(::ForceFloor, dimension::Int, has_friction::Bool) =
    has_friction ? 2 : dimension + 1
find_contacts_number_min(::Unresolved, dimension::Int, has_friction::Bool) = 2

"""
    compute_floor_force_rattlers(rattlers_criteria, force_normal_mean, settings)

The force below which a contact counts as broken: none for the count rules,
`floor_force * <f>` for `ForceFloor`, and the packing's own tolerance times `<f>` for
`Unresolved` (design §9).
"""
compute_floor_force_rattlers(::ContactCount, force_normal_mean::Float64, settings) = -Inf
compute_floor_force_rattlers(::TwoContact, force_normal_mean::Float64, settings) = -Inf
compute_floor_force_rattlers(rattlers_criteria::ForceFloor, force_normal_mean::Float64,
                             settings) =
    rattlers_criteria.floor_force * force_normal_mean
function compute_floor_force_rattlers(rattlers_criteria::Unresolved,
                                      force_normal_mean::Float64, settings)
    floor_force = rattlers_criteria.floor_force === :tolerance_force ?
                  require_tolerance_force(settings) * force_normal_mean :
                  Float64(rattlers_criteria.floor_force)
    return floor_force
end

"""
    find_rattlers(rattlers_criteria, contacts_table, particles_number, settings) ->
        BitVector

Every rule builds the effective contact network (contacts below its force floor count as
broken), removes particles with too few contacts, repeats until nothing changes, and then
runs the cone test on two-contact particles when `use_cone_test = true` (design §9).
"""
function find_rattlers(rattlers_criteria::RattlersCriteria, contacts_table::ContactTable,
                       particles_number::Int, settings)
    force_normal_mean = compute_force_normal_mean(contacts_table)
    floor_force = compute_floor_force_rattlers(rattlers_criteria, force_normal_mean,
                                               settings)
    contacts_number_min = find_contacts_number_min(rattlers_criteria, settings.dimension,
                                                   settings.friction_model !== nothing)
    coefficient_friction = find_coefficient_friction(settings)
    is_cone_test_used = !(rattlers_criteria isa TwoContact) &&
                        rattlers_criteria.use_cone_test && coefficient_friction !== nothing
    is_rattler = falses(particles_number)
    while true
        neighbors_by_particle = [Int[] for _ in 1:particles_number]
        directions_by_particle = [similar(contacts_table.normals, 0)
                                  for _ in 1:particles_number]
        for index_contact in eachindex(contacts_table.particles_first)
            contacts_table.forces_normal[index_contact] > floor_force || continue
            index_particle = contacts_table.particles_first[index_contact]
            index_second = contacts_table.particles_second[index_contact]
            is_rattler[index_particle] && continue
            (index_second != 0 && is_rattler[index_second]) && continue
            push!(neighbors_by_particle[index_particle], index_second)
            # center of i to the contact point
            push!(directions_by_particle[index_particle],
                  -contacts_table.normals[index_contact])
            if index_second != 0
                push!(neighbors_by_particle[index_second], index_particle)
                # center of j to the contact point
                push!(directions_by_particle[index_second],
                      contacts_table.normals[index_contact])
            end
        end
        has_changed = false
        for index_particle in 1:particles_number
            if !is_rattler[index_particle] &&
               length(neighbors_by_particle[index_particle]) < contacts_number_min
                is_rattler[index_particle] = true
                has_changed = true
            end
        end
        if is_cone_test_used
            angle_min = pi - 2 * atan(coefficient_friction)
            for index_particle in 1:particles_number
                is_rattler[index_particle] && continue
                length(neighbors_by_particle[index_particle]) == 2 || continue
                cosine_angle =
                    clamp(dot_in_order(directions_by_particle[index_particle][1],
                                       directions_by_particle[index_particle][2]),
                          -1.0, 1.0)
                if acos(cosine_angle) < angle_min
                    is_rattler[index_particle] = true
                    has_changed = true
                end
            end
        end
        has_changed || break
    end
    return is_rattler
end

"""
    require_tolerance_force(settings) -> Float64

The floor of `Unresolved(floor_force = :tolerance_force)` relative to `<f>`: the force
tolerance the run's convergence criteria apply ([`find_tolerance_force`](@ref), design §5,
§9). `LeidenAcceleration` and a user function replace the force test, so they have no force
tolerance and the rule needs an explicit `floor_force`.
"""
function require_tolerance_force(settings)
    tolerance_force = find_tolerance_force(settings.convergence_criteria)
    tolerance_force === nothing &&
        throw(ArgumentError(
            "Unresolved(floor_force = :tolerance_force) needs convergence criteria with " *
            "a force tolerance; pass floor_force as a number"))
    return tolerance_force
end

"""
    compute_contacts_number_per_particle(contacts_table, is_rattler) -> Float64

Mean number of contacts per remaining particle. A contact between two remaining particles
adds 2 to the sum of the coordinations, one to each particle. A contact of a remaining
particle with a wall adds 1, because the wall is not a particle. Contacts with a rattler are
not counted. (PROVISIONAL: design §2 leaves the wall rule open for `Walls`; this build
counts each wall contact once.)
"""
function compute_contacts_number_per_particle(contacts_table::ContactTable,
                                              is_rattler::BitVector)
    particles_number_remaining = count(!, is_rattler)
    particles_number_remaining == 0 && return 0.0
    contacts_number_total = 0
    for index_contact in eachindex(contacts_table.particles_first)
        is_rattler[contacts_table.particles_first[index_contact]] && continue
        if contacts_table.particles_second[index_contact] == 0
            contacts_number_total += 1
        elseif !is_rattler[contacts_table.particles_second[index_contact]]
            contacts_number_total += 2
        end
    end
    return contacts_number_total / particles_number_remaining
end
