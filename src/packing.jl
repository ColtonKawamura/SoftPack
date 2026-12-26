# ---------------------------------------------------------------------------
#  What pack() returns (design §11). It carries the analysis data, the results
#  and the full run state (system and control) that write_packing and a restart
#  need.
# ---------------------------------------------------------------------------

"""
    Packing{Dimension}

The result of `pack()`.

Per particle (index = particle id): `positions` (`D` x `N`, inside `[0, length_box_side)`),
`diameters`, `masses`, `forces` and `torques` (net elastic), `is_rattler`.

Contacts: `contacts_table`, the contact table of the final state (see `ContactTable`).

Results: `length_box_side`, `pressure` (elastic virial pressure), `fraction_packing` (all
particles), `contacts_number_per_particle` (mean contacts per particle after rattler
removal: a pair contact between two remaining particles adds 2, a wall contact adds 1),
`force_residual` (`max_i |F_i|` over `max(<f_n>, f_floor)`, the scale the convergence test
uses; design §5).

Run: `converged`, `stop_reason` (`:converged`, `:steps_number_max`,
`:uphill_steps_number_max`, `:strain_step_min`, `:pressure_left_band`, `:restart_test` or
`:fraction_packing_max`), `steps_number`, `compressions_number_accepted`,
`compressions_number_rejected`, `strain_step_final`, `timestep_start`, `runtime_seconds`.

Scales and provenance: `diameter_reference`, `diameter_mean`, `mass_reference`,
`settings` (the `PackParameters` of the run), `seed`, `random_number_generator`,
`softpack_version`, `softpack_commit`, `julia_version`.

History: `trace`, the sampled diagnostics of the run (`indices_step`, `pressures`,
`fractions_packing`, `forces_residual`, `accelerations_max`, `energies_kinetic_mean`), one
sample every `trace.steps_number_between_samples` steps.

The full dynamic state (velocities, spins, accelerations, the contact history and the
compression state) lives in `system` and `control`; `write_packing` and a restart read
them.
"""
struct Packing{Dimension,RotationComponents,SystemType,ControlType,TraceType}
    positions::Matrix{Float64}
    diameters::Vector{Float64}
    masses::Vector{Float64}
    forces::Matrix{Float64}
    torques::Matrix{Float64}
    is_rattler::BitVector
    contacts_table::ContactTable{Dimension}
    length_box_side::Float64
    pressure::Float64
    fraction_packing::Float64
    contacts_number_per_particle::Float64
    force_residual::Float64
    converged::Bool
    stop_reason::Symbol
    steps_number::Int
    compressions_number_accepted::Int
    compressions_number_rejected::Int
    strain_step_final::Float64
    timestep_start::Float64
    runtime_seconds::Float64
    diameter_reference::Float64
    diameter_mean::Float64
    mass_reference::Float64
    settings::PackParameters
    seed::Int
    random_number_generator::String
    softpack_version::String
    softpack_commit::String
    julia_version::String
    system::SystemType
    control::ControlType
    trace::TraceType
end

"""
    PackingError

Thrown by `pack()` when `failure_action = :error` and the run does not converge. The
error carries the unfinished `Packing` in `err.packing`, so nothing is lost when the
error is caught.
"""
struct PackingError <: Exception
    message::String
    packing::Any
end
Base.showerror(io::IO, packing_error::PackingError) = print(io, packing_error.message)

Base.ndims(::Packing{Dimension}) where {Dimension} = Dimension
count_packing_rotation_components(
    ::Packing{Dimension,RotationComponents}) where {Dimension,RotationComponents} =
    RotationComponents

"""
    collect_results(packing) -> RunResults

The scalar results of a packing, in the form the writers use.
"""
collect_results(packing::Packing) =
    RunResults(packing.pressure, packing.fraction_packing,
               packing.contacts_number_per_particle, packing.force_residual,
               packing.converged, packing.stop_reason, packing.diameter_reference,
               packing.diameter_mean, packing.mass_reference, packing.timestep_start)

"""
    compute_pressure_contact(packing) -> Float64

The pressure measured at the end of the run: the virial of the final contact table.
"""
compute_pressure_contact(packing::Packing{Dimension}) where {Dimension} =
    compute_pressure_contact(packing.contacts_table, packing.length_box_side, Dimension)

"""
    compute_force_normal_mean(packing) -> Float64

The mean normal force over the contacts of the final state.
"""
compute_force_normal_mean(packing::Packing) =
    compute_force_normal_mean(packing.contacts_table)

"""
    is_converged(packing) -> Bool

Whether the run met its convergence test; the same value as `packing.converged`.
"""
is_converged(packing::Packing) = packing.converged

"""
    build_run_state(packing) -> RunState

A `RunState` of the final state, the view a user convergence or rattler function gets.
"""
build_run_state(packing::Packing) = build_run_state(packing.system, packing.pressure,
                                                    packing.steps_number, packing.settings)

function Base.show(io::IO, packing::Packing{Dimension}) where {Dimension}
    print(io, "Packing{$Dimension}(", length(packing.diameters), " particles, P = ",
          @sprintf("%.4g", packing.pressure), ", converged = ", packing.converged, ")")
end

function Base.show(io::IO, ::MIME"text/plain",
                   packing::Packing{Dimension}) where {Dimension}
    particles_number = length(packing.diameters)
    particles_number_remaining = particles_number - sum(packing.is_rattler)
    println(io, "Packing{$Dimension}: ", particles_number, " particles (",
            particles_number - particles_number_remaining, " rattlers removed)")
    println(io, "  converged        ", packing.converged,
            packing.converged ? "" : " ($(packing.stop_reason))")
    println(io, "  pressure         ", @sprintf("%.6g", packing.pressure),
            " (target ", packing.settings.target.pressure_target, ")")
    println(io, "  packing fraction ", @sprintf("%.4f", packing.fraction_packing))
    println(io, "  contact number   ",
            @sprintf("%.4f", packing.contacts_number_per_particle), " (",
            length(packing.contacts_table), " contacts)")
    println(io, "  force residual   ", @sprintf("%.2e", packing.force_residual),
            " (max |F_i| / max(<f_n>, floor))")
    println(io, "  box side         ", @sprintf("%.6g", packing.length_box_side))
    print(io, "  steps            ", packing.steps_number, " steps, ",
          packing.compressions_number_accepted, " accepted + ",
          packing.compressions_number_rejected, " rejected compression steps, ",
          @sprintf("%.2f", packing.runtime_seconds), " s")
end
