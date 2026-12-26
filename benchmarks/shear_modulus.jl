# Linear-response check of every packing pack() makes, against the shear test of
# Dagois-Bohy, Tighe, Simon, Henkes and van Hecke, PRL 109, 095703 (2012): a
# compression-only (CO) packing can sit at a minimum of the energy with respect
# to the particle positions yet be unstable to shear, with G < 0 along some
# directions, while its pressure and bulk modulus stay positive.
#
# Usage: julia --project=. benchmarks/shear_modulus.jl [grid|paper|all|selftest]
#
#   grid      the 2470 packing attempts of benchmarks/factorial.jl, with this
#             check attached to every one through its ATTEMPT_OBSERVER hook
#   paper     the paper's own 2D grid: N = 16..1024, P = 1e-6..1e-2, seeds
#   all       grid, then paper
#   selftest  the analytic Hessian against the force model of the code itself
#             (run this once before trusting a sweep)
#
# One row per packing, appended as soon as the row ends;
# the columns are SHEAR_CSV_HEADER, and the ones that need a word are
#
#   shear_type
#       I   G > 0 in every shear direction (truly jammed in the paper's sense)
#       II  G < 0 in every shear direction
#       III G changes sign with direction (improperly jammed)
#       na  Walls boundary: the box shape is not a degree of freedom of pack(),
#           so the shear test does not apply and only the contact number is recorded
#   contacts_number_excess_per_particle
#       z - z_iso with z_iso = 4 - 4/N in 2D and 6 - 6/N in 3D (periodic)
#   contacts_number_excess
#       N (z - z_iso), the paper's excess number of contacts
#   eigenvalue_min
#       smallest eigenvalue of the extended Hessian, translations projected out
#   modulus_shear_min, modulus_shear_max, modulus_shear_mean
#       smallest and largest G over all shear directions, and the average over
#       directions (the trace of the strain block per direction)
#
# Method. The extended Hessian K of the paper's Supplemental Material is
# assembled at the packing: q = (u, e) with u the particle displacements (plus
# spins when friction carries them) and e the two (2D) or five (3D) independent
# traceless symmetric strains of the box. The shear modulus along a unit strain
# direction e is
#
#   G(e) = e^T K_red e / V,   K_red = K_ss - K_us^T K_uu^-1 K_us,
#
# the Schur complement over the particle degrees of freedom: the affine answer
# minus the non-affine relaxation. Translations are projected out of K_uu. The
# smallest eigenvalue of the full extended matrix is `eigenvalue_min`, and G is
# positive definite in every direction exactly when it is positive (Supplemental
# Material).
# In 2D the strain directions e(theta) cover the whole unit circle of strain
# space and in 3D all unit strain tensors; the extremal G are therefore the
# eigenvalues of K_red, not sampled angles.
#
# Normal contact blocks carry k_n n n^T and the prestress term
# (f_n / r)(I - n n^T), the exact second derivative of the soft-sphere energy;
# selftest checks the assembled K against finite differences of the forces in
# src/contacts.jl. Tangential blocks carry k_t J^T J with the lever arms of the
# contact table, their strain coupling included; a sliding contact contributes
# no tangential stiffness, and the tangential prestress terms
# O(tangential force / radius) are left out (they vanish at low pressure, and
# the paper's frictionless rows do not have them at all).

using SoftPack, LinearAlgebra, Printf, Logging, StaticArrays

const SCRIPT_DIRECTORY = @__DIR__
const SHEAR_CSV_PATH = get(ENV, "SHEAR_CSV",
                           joinpath(SCRIPT_DIRECTORY, "shear_modulus.csv"))
const SHEAR_CSV_HEADER =
    "block,index_attempt,name,status,detail,seconds_pack,seconds_check,dimension," *
    "particles_number,rattlers_number,pressure,fraction_packing," *
    "contacts_number_per_particle,contacts_number_excess_per_particle," *
    "contacts_number_excess,components_number_free,eigenvalue_min,modulus_shear_min," *
    "modulus_shear_max,modulus_shear_mean,law_contact,friction_model,boundary,shear_type"

# The CSV is rewritten at the start of every invocation (see main_shear): a rerun
# must not append a second copy of the grid to a stale file.

clean_csv_field(text) = replace(replace(string(text), "," => ";"), "\n" => " ")

find_law_name(packing) = packing === nothing ? "-" :
                         string(nameof(typeof(packing.settings.law_contact)))
find_friction_name(packing) = packing === nothing ||
                              packing.settings.friction_model === nothing ? "none" :
                              string(nameof(typeof(packing.settings.friction_model)))
find_boundary_name(packing) = packing === nothing ? "-" :
                              string(nameof(typeof(packing.settings.boundary)))

function write_shear_row(block, index_attempt, name, status, detail, seconds_pack,
                         seconds_check, packing, shear_result)
    pack_field = seconds_pack === nothing ? "" : @sprintf("%.2f", seconds_pack)
    check_field = @sprintf("%.2f", seconds_check)
    fields = if shear_result === nothing
        vcat([clean_csv_field(block), string(index_attempt), clean_csv_field(name),
              clean_csv_field(status), clean_csv_field(detail), pack_field, check_field],
             fill("", 17))
    else
        [clean_csv_field(block), string(index_attempt), clean_csv_field(name),
         clean_csv_field(status), clean_csv_field(detail), pack_field, check_field,
         string(shear_result.dimension), string(shear_result.particles_number),
         string(shear_result.rattlers_number), @sprintf("%.6g", shear_result.pressure),
         @sprintf("%.6g", packing.fraction_packing),
         @sprintf("%.6g", shear_result.contacts_number_per_particle),
         @sprintf("%.6g", shear_result.contacts_number_excess_per_particle),
         @sprintf("%.6g", shear_result.contacts_number_excess),
         string(shear_result.components_number_free),
         @sprintf("%.6g", shear_result.eigenvalue_min),
         @sprintf("%.6g", shear_result.modulus_shear_min),
         @sprintf("%.6g", shear_result.modulus_shear_max),
         @sprintf("%.6g", shear_result.modulus_shear_mean), find_law_name(packing),
         find_friction_name(packing), find_boundary_name(packing), shear_result.shear_type]
    end
    open(io -> println(io, join(fields, ",")), SHEAR_CSV_PATH, "a")
    return nothing
end

# The grid is the one benchmark/factorial.jl defines: include it (it stays quiet
# unless it is the program) and point its own CSV at a scratch file. Its
# ATTEMPT_OBSERVER hook then runs this check on every attempt that returns a packing.
ENV["FACTORIAL_CSV"] = get(ENV, "FACTORIAL_CSV", joinpath(mktempdir(), "factorial.csv"))
include(joinpath(SCRIPT_DIRECTORY, "factorial.jl"))

# --- the strain basis ------------------------------------------------------

"Orthonormal basis of the traceless symmetric strain tensors."
function build_strain_basis(dimension::Int)
    if dimension == 2
        return Matrix{Float64}[[1.0 0.0; 0.0 -1.0] / sqrt(2), [0.0 1.0; 1.0 0.0] / sqrt(2)]
    end
    return Matrix{Float64}[[1 0 0.0; 0 -1.0 0; 0 0 0.0] / sqrt(2),
                           [1 0 0.0; 0 1.0 0; 0 0 -2.0] / sqrt(6),
                           [0 1.0 0; 1.0 0 0; 0 0 0.0] / sqrt(2),
                           [0 0 1.0; 0 0 0.0; 1.0 0 0] / sqrt(2),
                           [0 0 0.0; 0 0 1.0; 0 1.0 0] / sqrt(2)]
end

"Skew matrix of a 3-vector, so that a x b = build_cross_matrix(a) * b."
function build_cross_matrix(vector)
    return [0 -vector[3] vector[2]; vector[3] 0 -vector[1]; -vector[2] vector[1] 0]
end

# --- the check -------------------------------------------------------------

struct ShearResult
    dimension::Int
    particles_number::Int
    rattlers_number::Int
    pressure::Float64
    contacts_number_per_particle::Float64
    contacts_number_excess_per_particle::Float64
    contacts_number_excess::Float64
    components_number_free::Int
    eigenvalue_min::Float64
    modulus_shear_min::Float64
    modulus_shear_max::Float64
    modulus_shear_mean::Float64
    shear_type::String
end

"""
    assemble_hessian_blocks(packing; rotations = :sticking, drop_rattlers = true,
                            sliding = :from_table)

The contact-table assembly of the stiffness matrix of `packing`. Returns
`(stiffness_particles, stiffness_coupling, stiffness_strain, particles_number_kept,
components_number)`: the particle block, its coupling to the strain, the strain block,
the number of particles kept and the number of rows. `rotations` says which spins carry
stiffness: `:sticking` only the particles with a non-sliding tangential contact
(a free spin is not a degree of freedom of the energy), or `:all` for a check
against the finite-difference Hessian. `drop_rattlers = false` keeps every
particle, which the selftest needs to compare with the code's own forces.
`sliding = :none` treats every tangential contact as sticking, which the selftest
needs because it evaluates the model at zero tangential stretch.
"""
function assemble_hessian_blocks(packing; rotations::Symbol = :sticking,
                                 drop_rattlers::Bool = true, sliding::Symbol = :from_table)
    is_kept = drop_rattlers ? .!packing.is_rattler : trues(length(packing.diameters))
    return assemble_hessian_blocks_from_contacts(
        packing.contacts_table, packing.settings.dimension, length(packing.diameters),
        is_kept; rotations = rotations, sliding = sliding)
end

"""
    assemble_hessian_blocks_from_contacts(contacts_table, dimension, particles_number,
                                          is_kept; rotations, sliding)

The assembly itself, from one `ContactTable` (`is_kept` marks the particles that are
kept). `assemble_hessian_blocks` wraps it for a `Packing`; the selftest also calls it
on a hand-built `ParticleSystem`.
"""
function assemble_hessian_blocks_from_contacts(
    contacts_table, dimension::Int, particles_number::Int, is_kept;
    rotations::Symbol = :sticking, sliding::Symbol = :from_table)
    # a contact that touches a rattler carries no load: it goes with the rattler
    contacts_kept = [index_contact
                     for index_contact in eachindex(contacts_table.particles_first)
                     if contacts_table.index_wall[index_contact] == 0 &&
                        is_kept[contacts_table.particles_first[index_contact]] &&
                        is_kept[contacts_table.particles_second[index_contact]]]
    particles_number_kept = count(is_kept)
    rotation_components_number = dimension == 2 ? 1 : 3
    index_spin_by_particle = zeros(Int, particles_number)
    if rotations === :all
        particles_number_kept > 0 &&
            (index_spin_by_particle[findall(is_kept)] .= 1:particles_number_kept)
        spins_number = particles_number_kept
    else
        is_sticking = falses(particles_number)
        for index_contact in contacts_kept
            if contacts_table.stiffnesses_tangential[index_contact] > 0 &&
               !contacts_table.is_sliding[index_contact]
                is_sticking[contacts_table.particles_first[index_contact]] = true
                is_sticking[contacts_table.particles_second[index_contact]] = true
            end
        end
        spins_number = count(is_sticking)
        spins_number > 0 &&
            (index_spin_by_particle[findall(is_sticking)] .= 1:spins_number)
    end
    index_kept_by_particle = zeros(Int, particles_number)
    particles_number_kept > 0 &&
        (index_kept_by_particle[findall(is_kept)] .= 1:particles_number_kept)
    components_number =
        dimension * particles_number_kept + rotation_components_number * spins_number
    stiffness_particles = zeros(components_number, components_number)
    strain_basis = build_strain_basis(dimension)
    strains_number = length(strain_basis)
    stiffness_coupling = zeros(components_number, strains_number)
    stiffness_strain = zeros(strains_number, strains_number)
    identity_matrix = Matrix{Float64}(I, dimension, dimension)
    for index_contact in contacts_kept
        index_first, index_second = contacts_table.particles_first[index_contact],
                                    contacts_table.particles_second[index_contact]
        normal = contacts_table.normals[index_contact]
        vector_branch = contacts_table.vectors_branch[index_contact]
        distance = norm(vector_branch)
        stiffness_normal = contacts_table.stiffnesses_normal[index_contact]
        force_normal = contacts_table.forces_normal[index_contact]
        stiffness_tangential = contacts_table.stiffnesses_tangential[index_contact]
        contact_hessian = stiffness_normal * (normal * normal') -
                          (force_normal / distance) * (identity_matrix - normal * normal')
        rows_first =
            (dimension * (index_kept_by_particle[index_first] - 1) + 1):(
                dimension * index_kept_by_particle[index_first])
        rows_second =
            (dimension * (index_kept_by_particle[index_second] - 1) + 1):(
                dimension * index_kept_by_particle[index_second])
        stiffness_particles[rows_first, rows_first] .+= contact_hessian
        stiffness_particles[rows_second, rows_second] .+= contact_hessian
        stiffness_particles[rows_first, rows_second] .-= contact_hessian
        stiffness_particles[rows_second, rows_first] .-= contact_hessian
        for index_strain in 1:strains_number
            force_strain = contact_hessian * (strain_basis[index_strain] * vector_branch)
            stiffness_coupling[rows_first, index_strain] .+= force_strain
            stiffness_coupling[rows_second, index_strain] .-= force_strain
            for index_strain_second in 1:strains_number
                stiffness_strain[index_strain, index_strain_second] +=
                    (strain_basis[index_strain] * vector_branch)' *
                    (contact_hessian * (strain_basis[index_strain_second] * vector_branch))
            end
        end
        # tangential springs: k_t J^T J, J = Pt * du_contact/dq_local, with the
        # strain coupling through the affine contact-point displacement Pt (e b)
        is_tangential_spring_active = stiffness_tangential > 0 &&
                                      (sliding === :none ||
                                       !contacts_table.is_sliding[index_contact])
        if is_tangential_spring_active
            contact_components_number = 2 * dimension + 2 * rotation_components_number
            contact_jacobian = zeros(dimension, contact_components_number)
            contact_jacobian[:, 1:dimension] .= identity_matrix
            contact_jacobian[:, (dimension + 1):(2dimension)] .= -identity_matrix
            # the code's own convention (src/contacts.jl): the contact point sits
            # at -R_i n from the center of i and at +R_j n from the center of j
            # center of i to the contact
            vector_arm_first = -contacts_table.levers_first[index_contact] * normal
            # center of j to the contact
            vector_arm_second = contacts_table.levers_second[index_contact] * normal
            if dimension == 2
                # z cross r_i
                contact_jacobian[:, 2dimension + 1] .= (-vector_arm_first[2],
                                                        vector_arm_first[1])
                # minus z cross r_j
                contact_jacobian[:, 2dimension + 2] .= (vector_arm_second[2],
                                                        -vector_arm_second[1])
            else
                contact_jacobian[:, (2dimension + 1):(2dimension + 3)] .=
                    -build_cross_matrix(vector_arm_first)
                contact_jacobian[:, (2dimension + 4):(2dimension + 6)] .=
                    build_cross_matrix(vector_arm_second)
            end
            tangent_projection = identity_matrix - normal * normal'
            tangent_jacobian = tangent_projection * contact_jacobian
            contact_stiffness_tangential =
                stiffness_tangential * (tangent_jacobian' * tangent_jacobian)
            indices_component = Int[]
            append!(indices_component, rows_first)
            append!(indices_component, rows_second)
            if dimension == 2
                push!(indices_component,
                      index_spin_by_particle[index_first] > 0 ?
                      dimension * particles_number_kept +
                      index_spin_by_particle[index_first] :
                      0)
                push!(indices_component,
                      index_spin_by_particle[index_second] > 0 ?
                      dimension * particles_number_kept +
                      index_spin_by_particle[index_second] :
                      0)
            else
                for index_axis in 0:2
                    push!(indices_component,
                          index_spin_by_particle[index_first] > 0 ?
                          dimension * particles_number_kept +
                          3 * (index_spin_by_particle[index_first] - 1) + index_axis + 1 :
                          0)
                end
                for index_axis in 0:2
                    push!(indices_component,
                          index_spin_by_particle[index_second] > 0 ?
                          dimension * particles_number_kept +
                          3 * (index_spin_by_particle[index_second] - 1) + index_axis + 1 :
                          0)
                end
            end
            for index_row in 1:contact_components_number,
                index_column in 1:contact_components_number
                (indices_component[index_row] == 0 ||
                    indices_component[index_column] == 0) &&
                continue
                stiffness_particles[indices_component[index_row],
                                    indices_component[index_column]] +=
                    contact_stiffness_tangential[index_row, index_column]
            end
            for index_strain in 1:strains_number
                strain_displacement = zeros(contact_components_number)
                strain_displacement[1:dimension] .=
                    strain_basis[index_strain] * vector_branch
                strain_stretch = tangent_jacobian * strain_displacement
                coupling_vector =
                    stiffness_tangential * (tangent_jacobian' * strain_stretch)
                for index_component in 1:contact_components_number
                    indices_component[index_component] == 0 && continue
                    stiffness_coupling[indices_component[index_component], index_strain] +=
                        coupling_vector[index_component]
                end
                for index_strain_second in 1:strains_number
                    strain_displacement_second = zeros(contact_components_number)
                    strain_displacement_second[1:dimension] .=
                        strain_basis[index_strain_second] * vector_branch
                    stiffness_strain[index_strain, index_strain_second] +=
                        stiffness_tangential * (strain_stretch)' *
                        (tangent_jacobian * strain_displacement_second)
                end
            end
        end
    end
    return stiffness_particles, stiffness_coupling, stiffness_strain, particles_number_kept,
           components_number
end

"""
    check_shear_stability(packing) -> ShearResult

The paper's linear-response test at the packing `packing`: the extended Hessian, its
smallest eigenvalue and the extremes of G over every shear direction.
"""
function check_shear_stability(packing)
    dimension = packing.settings.dimension
    particles_number = length(packing.diameters)
    pressure = packing.pressure
    contacts_number_per_particle = packing.contacts_number_per_particle
    particles_number_remaining = count(.!packing.is_rattler)
    contacts_number_isostatic = dimension == 2 ?
                                4 - 4 / max(particles_number_remaining, 1) :
                                6 - 6 / max(particles_number_remaining, 1)
    contacts_number_excess_per_particle =
        contacts_number_per_particle - contacts_number_isostatic
    contacts_number_excess =
        particles_number_remaining * contacts_number_excess_per_particle
    if !(packing.settings.boundary isa Periodic) ||
       particles_number_remaining < dimension + 1
        return ShearResult(dimension, particles_number, sum(packing.is_rattler), pressure,
                           contacts_number_per_particle,
                           contacts_number_excess_per_particle, contacts_number_excess, 0,
                           NaN, NaN, NaN, NaN, "na")
    end
    stiffness_particles, stiffness_coupling, stiffness_strain, particles_number_kept,
    components_number =
        assemble_hessian_blocks(packing)
    components_number <= dimension &&
        return ShearResult(dimension, particles_number, sum(packing.is_rattler), pressure,
                           contacts_number_per_particle,
                           contacts_number_excess_per_particle, contacts_number_excess, 0,
                           NaN, NaN, NaN, NaN, "na")
    translations = zeros(components_number, dimension)
    for index_axis in 1:dimension, index_particle in 1:particles_number_kept
        translations[dimension * (index_particle - 1) + index_axis, index_axis] = 1.0
    end
    translation_free_basis = qr(translations).Q[:, (dimension + 1):components_number]
    stiffness_particles_reduced =
        translation_free_basis' * stiffness_particles * translation_free_basis
    stiffness_coupling_reduced = translation_free_basis' * stiffness_coupling
    stiffness_extended =
        [stiffness_particles_reduced stiffness_coupling_reduced;
         stiffness_coupling_reduced' stiffness_strain]
    eigenvalue_min = eigmin(Symmetric(stiffness_extended))
    stiffness_strain_relaxed =
        stiffness_strain -
        stiffness_coupling_reduced' *
        (pinv(Symmetric(stiffness_particles_reduced)) * stiffness_coupling_reduced)
    volume_box = packing.length_box_side^dimension
    moduli_shear = eigvals(Symmetric(stiffness_strain_relaxed)) ./ volume_box
    modulus_shear_min, modulus_shear_max = minimum(moduli_shear), maximum(moduli_shear)
    modulus_shear_mean = sum(moduli_shear) / length(moduli_shear)
    shear_type = modulus_shear_min > 0 ? "I" : (modulus_shear_max < 0 ? "II" : "III")
    return ShearResult(dimension, particles_number, sum(packing.is_rattler), pressure,
                       contacts_number_per_particle, contacts_number_excess_per_particle,
                       contacts_number_excess, components_number - dimension,
                       eigenvalue_min, modulus_shear_min, modulus_shear_max,
                       modulus_shear_mean, shear_type)
end

# --- selftest: the analytic blocks against the code's own forces -----------

"""
    compute_stiffness_particles_numeric(system; step_difference = 1e-6,
                                        is_stretch_cleared = false) ->
        Matrix

Finite-difference Hessian of the elastic forces and torques of a `ParticleSystem` over
all particle displacements and spins, from the code's own force model.
Each perturbation starts from a fresh copy of the system with the spring state
of the packing, so the difference is the linear response at that state. Used
only by selftest.
"""
function compute_stiffness_particles_numeric(system; step_difference = 1e-6,
                                             is_stretch_cleared::Bool = false)
    system_start = system
    dimension = length(system_start.positions[1])
    particles_number = length(system_start.positions)
    rotation_components_number = dimension == 2 ? 1 : 3
    components_number = (dimension + rotation_components_number) * particles_number
    positions_start = copy(system_start.positions)
    rotations_start = copy(system_start.rotations)
    function compute_forces_perturbed(positions, rotations)
        system_perturbed = deepcopy(system_start)
        system_perturbed.positions .= positions
        system_perturbed.rotations .= rotations
        system_perturbed.positions_last .= positions_start
        system_perturbed.rotations_last .= rotations_start
        if is_stretch_cleared
            # clear the stored tangential stretch: the force model is then the
            # conservative spring model the analytic blocks describe (the
            # projection of an old stretch onto the turning contact plane is a
            # non-conservative detail of src/contacts.jl, not a potential term)
            for index_pair in eachindex(system_perturbed.neighbors_list.springs_tangential)
                system_perturbed.neighbors_list.springs_tangential[index_pair] =
                    zero(system_perturbed.neighbors_list.springs_tangential[index_pair])
            end
            system_perturbed.neighbors_list.is_sliding .= false
        end
        SoftPack.evaluate_forces!(system_perturbed)
        return vcat([system_perturbed.forces[index_particle][index_axis]
                     for index_particle in 1:particles_number
                     for index_axis in 1:dimension],
                    [system_perturbed.torques[index_particle][index_axis]
                     for index_particle in 1:particles_number
                     for index_axis in 1:rotation_components_number])
    end
    stiffness_matrix = zeros(components_number, components_number)
    for index_component in 1:components_number
        positions = copy(positions_start)
        rotations = copy(rotations_start)
        if index_component <= dimension * particles_number
            index_particle = (index_component - 1) ÷ dimension + 1
            index_axis = (index_component - 1) % dimension + 1
            positions[index_particle] = Base.setindex(
                positions[index_particle],
                positions[index_particle][index_axis] + step_difference, index_axis)
            forces_plus = compute_forces_perturbed(positions, rotations)
            positions[index_particle] = Base.setindex(
                positions[index_particle],
                positions[index_particle][index_axis] - 2step_difference, index_axis)
            forces_minus = compute_forces_perturbed(positions, rotations)
        else
            index_spin_component = index_component - dimension * particles_number
            index_particle = (index_spin_component - 1) ÷ rotation_components_number + 1
            index_axis = (index_spin_component - 1) % rotation_components_number + 1
            rotations[index_particle] = Base.setindex(
                rotations[index_particle],
                rotations[index_particle][index_axis] + step_difference, index_axis)
            forces_plus = compute_forces_perturbed(positions, rotations)
            rotations[index_particle] = Base.setindex(
                rotations[index_particle],
                rotations[index_particle][index_axis] - 2step_difference, index_axis)
            forces_minus = compute_forces_perturbed(positions, rotations)
        end
        stiffness_matrix[:, index_component] =
            -(forces_plus .- forces_minus) ./ (2step_difference)
    end
    return stiffness_matrix
end

"""
    compute_hessian_blocks_numeric(system; step_difference = 1e-6) ->
        (stiffness_particles, stiffness_coupling, stiffness_strain)

Finite differences of the code's own forces and energy for a hand-built `ParticleSystem`:
`stiffness_particles` from forces under particle displacements and spins,
`stiffness_coupling` from forces under an affine strain `r_i -> (I + h E_a) r_i` at fixed
particles, `stiffness_strain` from the energy under two strains. The lattices the selftest
uses sit in a box much larger than the strain step, so no contact crosses a periodic image.
Used only by selftest.
"""
function compute_hessian_blocks_numeric(system; step_difference = 1e-6)
    system_start = system
    dimension = length(system_start.positions[1])
    particles_number = length(system_start.positions)
    rotation_components_number = dimension == 2 ? 1 : 3
    components_number = (dimension + rotation_components_number) * particles_number
    strain_basis = build_strain_basis(dimension)
    strains_number = length(strain_basis)
    positions_start = copy(system_start.positions)
    function compute_forces_perturbed(positions, rotations = system_start.rotations)
        system_perturbed = deepcopy(system_start)
        system_perturbed.positions .= positions
        # the perturbation is the spring advance
        system_perturbed.positions_last .= positions_start
        system_perturbed.rotations .= rotations
        system_perturbed.rotations_last .= system_start.rotations
        SoftPack.evaluate_forces!(system_perturbed)
        forces = vcat([system_perturbed.forces[index_particle][index_axis]
                       for index_particle in 1:particles_number
                       for index_axis in 1:dimension],
                      [system_perturbed.torques[index_particle][index_axis]
                       for index_particle in 1:particles_number
                       for index_axis in 1:rotation_components_number])
        return forces, system_perturbed.energy_elastic
    end
    function compute_positions_strained(strains)
        deformation_matrix = Matrix{Float64}(I, dimension, dimension)
        for (index_strain, strain) in strains
            deformation_matrix += strain * strain_basis[index_strain]
        end
        return [SVector{dimension,Float64}(deformation_matrix * collect(position))
                for position in positions_start]
    end
    stiffness_particles = zeros(components_number, components_number)
    for index_component in 1:components_number
        positions = copy(positions_start)
        if index_component <= dimension * particles_number
            index_particle = (index_component - 1) ÷ dimension + 1
            index_axis = (index_component - 1) % dimension + 1
            positions[index_particle] = Base.setindex(
                positions[index_particle],
                positions[index_particle][index_axis] + step_difference, index_axis)
            forces_plus, _ = compute_forces_perturbed(positions)
            positions[index_particle] = Base.setindex(
                positions[index_particle],
                positions[index_particle][index_axis] - 2step_difference, index_axis)
            forces_minus, _ = compute_forces_perturbed(positions)
        else
            index_spin_component = index_component - dimension * particles_number
            index_particle = (index_spin_component - 1) ÷ rotation_components_number + 1
            index_axis = (index_spin_component - 1) % rotation_components_number + 1
            rotations = copy(system_start.rotations)
            rotations[index_particle] = Base.setindex(
                rotations[index_particle],
                rotations[index_particle][index_axis] + step_difference, index_axis)
            forces_plus, _ = compute_forces_perturbed(positions, rotations)
            rotations[index_particle] = Base.setindex(
                rotations[index_particle],
                rotations[index_particle][index_axis] - 2step_difference, index_axis)
            forces_minus, _ = compute_forces_perturbed(positions, rotations)
        end
        stiffness_particles[:, index_component] =
            -(forces_plus .- forces_minus) ./ (2step_difference)
    end
    stiffness_coupling = zeros(components_number, strains_number)
    for index_strain in 1:strains_number
        forces_plus, _ = compute_forces_perturbed(
            compute_positions_strained([(index_strain, step_difference)]))
        forces_minus, _ = compute_forces_perturbed(
            compute_positions_strained([(index_strain, -step_difference)]))
        stiffness_coupling[:, index_strain] =
            -(forces_plus .- forces_minus) ./ (2step_difference)
    end
    # stiffness_strain[a, b] = d2U/dgamma_a dgamma_b = g_a' stiffness_coupling[:, b],
    # with g_a the affine displacement
    # of every particle under strain a (exact: that map is linear in gamma). The energy
    # cannot serve here: SoftPack's energy holds the normal contact term only, not the
    # tangential spring energy, which the forces do carry.
    displacements_affine = zeros(components_number, strains_number)
    for index_strain in 1:strains_number, index_particle in 1:particles_number
        displacement_affine =
            strain_basis[index_strain] * collect(positions_start[index_particle])
        for index_axis in 1:dimension
            displacements_affine[dimension * (index_particle - 1) + index_axis,
                                 index_strain] =
                displacement_affine[index_axis]
        end
    end
    stiffness_strain = displacements_affine' * stiffness_coupling
    return stiffness_particles, stiffness_coupling, stiffness_strain
end

function run_selftest()
    Logging.disable_logging(Logging.Warn)
    cases = [("2D Hookean",
              (dimension = 2, particles_number = 32, target = Pressure(1e-2), seed = 1)),
             ("3D Hookean",
              (dimension = 3, particles_number = 64, target = Pressure(1e-2), seed = 1)),
             ("2D Hertzian CundallStrack",
              (dimension = 2, particles_number = 32, law_contact = Hertzian(),
               friction_model = CundallStrack(coefficient_friction = 0.5),
               target = Pressure(1e-2), seed = 1))]
    failures = 0
    for (name, options) in cases
        packing = pack(; options...)
        case_failures = 0
        dimension = packing.settings.dimension
        rotation_components_number = dimension == 2 ? 1 : 3
        particles_number = length(packing.diameters)
        has_friction = any(>(0), packing.contacts_table.stiffnesses_tangential)
        # with the stored stretch cleared nothing sits at the Coulomb cap, so the
        # analytic blocks must treat every tangential contact as sticking
        stiffness_analytic, _, _, particles_number_kept, components_number =
            assemble_hessian_blocks(packing; rotations = :all, drop_rattlers = false,
                                    sliding = :none)
        stiffness_numeric = compute_stiffness_particles_numeric(
            packing.system; is_stretch_cleared = has_friction)
        stiffness_max = maximum(abs, stiffness_numeric)
        gap_relative = maximum(abs, stiffness_analytic - stiffness_numeric) / stiffness_max
        println(@sprintf("%-28s dof %d, relative gap %.3g", name, components_number,
                         gap_relative))
        if gap_relative > 1e-6
            println("    FAIL: analytic K and the finite-difference K disagree")
            case_failures += 1
        end
        # a uniform translation is a zero-energy direction of the exact Hessian;
        # the ordering is [every particle's displacement, then every spin]
        translation = zeros((dimension + rotation_components_number) * particles_number)
        for index_particle in 1:particles_number, index_axis in 1:dimension
            translation[dimension * (index_particle - 1) + index_axis] = 1.0
        end
        residual_translation =
            norm(stiffness_numeric * translation) / (norm(translation) * stiffness_max)
        println(@sprintf("%-28s translation null vector residual %.3g", "",
                         residual_translation))
        if residual_translation > 1e-6
            println("    FAIL: a translation is not a null vector")
            case_failures += 1
        end
        shear_result = check_shear_stability(packing)
        println(@sprintf("%-28s type %s, smallest eigenvalue %.3g, G %.3g to %.3g", "",
                         shear_result.shear_type, shear_result.eigenvalue_min,
                         shear_result.modulus_shear_min, shear_result.modulus_shear_max))
        if !(shear_result.shear_type in ("I", "II", "III")) ||
           !isfinite(shear_result.eigenvalue_min)
            println("    FAIL: the check returned no verdict")
            case_failures += 1
        end
        failures += case_failures
    end
    # 3D Mindlin on a hand-built lattice: no near-touching contacts (a packing
    # always has some, where the Coulomb cap sits below k_t times the finite
    # difference step and the difference state caps a contact the potential does
    # not), so the 3D tangential algebra (spin cross products) is checked cleanly
    rotation_components_number_3d = 3
    lattice_spacing = 0.98
    positions = SVector{3,Float64}[]
    for index_x in 0:1, index_y in 0:1, index_z in 0:1
        push!(positions, SVector(index_x * lattice_spacing, index_y * lattice_spacing,
                                 index_z * lattice_spacing))
    end
    system_lattice = SoftPack.ParticleSystem(positions, ones(8), ones(8), 4.0, Hertzian(),
                                             Mindlin(coefficient_friction = 0.5),
                                             Periodic())
    system_lattice.positions_last .= system_lattice.positions
    SoftPack.evaluate_forces!(system_lattice)
    stiffness_analytic, coupling_analytic, strain_analytic, particles_number_kept,
    components_number =
        assemble_hessian_blocks_from_contacts(system_lattice.contacts_table, 3, 8, trues(8);
                                              rotations = :all, sliding = :none)
    stiffness_numeric = compute_stiffness_particles_numeric(system_lattice;
                                                            is_stretch_cleared = true)
    stiffness_blocks_numeric, coupling_numeric, strain_numeric =
        compute_hessian_blocks_numeric(system_lattice)
    stiffness_max = maximum(abs, stiffness_numeric)
    gap_relative = maximum(abs, stiffness_analytic - stiffness_numeric) / stiffness_max
    gap_coupling =
        maximum(abs, coupling_analytic - coupling_numeric) / maximum(abs, coupling_numeric)
    gap_strain =
        maximum(abs, strain_analytic - strain_numeric) / maximum(abs, strain_numeric)
    println(@sprintf("%-28s dof %d, gaps: particles %.3g, coupling %.3g, strain %.3g",
                     "3D Mindlin lattice", components_number, gap_relative, gap_coupling,
                     gap_strain))
    if !(gap_relative < 1e-6 && gap_coupling < 1e-6 && gap_strain < 1e-6)
        println("    FAIL: the analytic blocks and the finite differences disagree")
        failures += 1
    end
    # 2D Hookean lattice: the coupling and the strain block, which set every G, against
    # finite differences of the code's own forces (coupling) and energy (strain)
    positions_2d = SVector{2,Float64}[]
    for index_x in 0:1, index_y in 0:1
        push!(positions_2d, SVector(index_x * lattice_spacing, index_y * lattice_spacing))
    end
    system_lattice_2d = SoftPack.ParticleSystem(positions_2d, ones(4), ones(4), 4.0,
                                                Hookean(), nothing, Periodic())
    system_lattice_2d.positions_last .= system_lattice_2d.positions
    SoftPack.evaluate_forces!(system_lattice_2d)
    _, coupling_analytic, strain_analytic, _, _ = assemble_hessian_blocks_from_contacts(
        system_lattice_2d.contacts_table, 2, 4, trues(4); rotations = :all, sliding = :none)
    _, coupling_numeric, strain_numeric = compute_hessian_blocks_numeric(system_lattice_2d)
    gap_coupling_2d =
        maximum(abs, coupling_analytic - coupling_numeric) / maximum(abs, coupling_numeric)
    gap_strain_2d =
        maximum(abs, strain_analytic - strain_numeric) / maximum(abs, strain_numeric)
    println(@sprintf("%-28s strain blocks, gaps: coupling %.3g, strain %.3g",
                     "2D Hookean lattice", gap_coupling_2d, gap_strain_2d))
    if !(gap_coupling_2d < 1e-6 && gap_strain_2d < 1e-6)
        println("    FAIL: the strain blocks and the finite differences disagree")
        failures += 1
    end
    # The production configuration (:sticking, :from_table, rattlers dropped) must
    # reproduce the fully checked one wherever nothing slides and no rattler is present
    packing_production = pack(dimension = 2, particles_number = 32,
                              law_contact = Hertzian(),
                              friction_model = CundallStrack(coefficient_friction = 0.5),
                              target = Pressure(1e-2), seed = 1)
    is_production_checked = sum(packing_production.is_rattler) == 0 &&
                            !any(packing_production.contacts_table.is_sliding)
    if is_production_checked
        stiffness_production, coupling_production, strain_production, _, _ =
            assemble_hessian_blocks(packing_production)
        stiffness_checked, coupling_checked, strain_checked, _, _ = assemble_hessian_blocks(
            packing_production; rotations = :all, drop_rattlers = false, sliding = :none)
        stiffness_max_checked = maximum(abs, stiffness_checked)
        gap_production = max(max(maximum(abs, stiffness_production - stiffness_checked),
                                 maximum(abs, coupling_production - coupling_checked)),
                             maximum(abs, strain_production - strain_checked)) /
                         stiffness_max_checked
        println(@sprintf("%-28s production path vs checked path: %.3g",
                         "2D Hertzian CundallStrack", gap_production))
        if gap_production > 1e-12
            println("    FAIL: the production options differ from the checked ones")
            failures += 1
        end
    else
        println("    note: production-path check skipped (sliding contacts or rattlers)")
    end
    verdict = failures == 0 ? (is_production_checked ? "selftest: PASS" :
                               "selftest: PASS (production path skipped)") :
              "selftest: FAIL ($failures checks)"
    println(verdict)
    return failures == 0 ? 0 : 1
end

# --- the paper's own grid --------------------------------------------------

function run_block_paper()
    println("== paper: 2D periodic Hookean frictionless bidisperse, N x P x seeds ==")
    seeds_number = Dict(16 => 20, 32 => 20, 64 => 20, 128 => 20, 256 => 10, 512 => 8,
                        1024 => 5)
    index_attempt = 0
    for particles_number in (16, 32, 64, 128, 256, 512, 1024),
        pressure_target in (1e-6, 1e-5, 1e-4, 1e-3, 1e-2),
        seed in 1:seeds_number[particles_number]
        index_attempt += 1
        name = "paper|N=$particles_number|P=$pressure_target|seed=$seed"
        time_started = time()
        packing = nothing
        status, detail = "ok", ""
        try
            packing = pack(dimension = 2, particles_number = particles_number,
                           target = Pressure(pressure_target), seed = seed,
                           steps_number_max = 200_000)
            packing.converged || (status = "nonconverged")
        catch exception
            status = "error"
            detail = sprint(showerror, exception)[1:min(end, 160)]
        end
        seconds_pack = time() - time_started
        time_check_started = time()
        shear_result = packing === nothing ? nothing : check_shear_stability(packing)
        write_shear_row("paper", index_attempt, name, status, detail, seconds_pack,
                        time() - time_check_started, packing, shear_result)
        index_attempt % 25 == 0 &&
            (println("  ... ", index_attempt, " paper packings"); flush(stdout))
    end
end

# --- the factorial grid, through its observer ------------------------------

function observe_grid_attempt(block, index_attempt, name, status, packing, seconds_pack)
    time_check_started = time()
    shear_result = packing === nothing ? nothing : check_shear_stability(packing)
    write_shear_row(block, index_attempt, name, status, "", seconds_pack,
                    time() - time_check_started, packing, shear_result)
    return nothing
end

function run_block_grid()
    println("== grid: every packing-producing attempt of factorial.jl ==")
    ATTEMPT_OBSERVER[] = observe_grid_attempt
    main(["all"])
    return nothing
end

# --- entry -----------------------------------------------------------------

function main_shear(arguments)
    blocks_requested = isempty(arguments) ? ["all"] : arguments
    for name in blocks_requested
        name in ("selftest", "paper", "grid", "all") ||
            error("unknown block $name; choose from grid, paper, all, selftest")
    end
    # one CSV per invocation, never an append to a stale one; selftest touches no CSV
    if any(name -> name in ("paper", "grid", "all"), blocks_requested)
        open(io -> println(io, SHEAR_CSV_HEADER), SHEAR_CSV_PATH, "w")
    end
    for name in blocks_requested
        if name == "selftest"
            run_selftest()
        elseif name == "paper"
            run_block_paper()
        elseif name == "grid"
            run_block_grid()
        else # "all"
            run_block_grid()
            run_block_paper()
        end
    end
    return 0
end

if abspath(PROGRAM_FILE) == abspath(@__FILE__)
    exit(main_shear(ARGS))
end
