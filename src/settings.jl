# ---------------------------------------------------------------------------
#  Settings types (design §0 and §1). Every setting with sub-settings is a small
#  type, so algorithms, laws and rules are swapped by dispatch. Defaults are the
#  design's defaults; the section that gives the reason is named on each type.
# ---------------------------------------------------------------------------

using Dates: Period

# --- Particle sizes (§3) ----------------------------------------------------

abstract type SizeDistribution end

"""
    Bidisperse(; diameter_small = 1.0, ratio_diameter = 1.4, fraction_small = 0.5)

Two diameters, `diameter_small` and `ratio_diameter * diameter_small`, with
`fraction_small` the number fraction of small particles (design §3). The small diameter
is the reference diameter (the length unit).
"""
Base.@kwdef struct Bidisperse <: SizeDistribution
    diameter_small::Float64 = 1.0
    ratio_diameter::Float64 = 1.4
    fraction_small::Float64 = 0.5
end

"""
    UniformPolydisperse(; diameter_mean = 1.0, spread_diameter = 0.2)

Diameters uniform between `diameter_mean * (1 - spread_diameter)` and
`diameter_mean * (1 + spread_diameter)` (design §3). The mean diameter is the reference
diameter.
"""
Base.@kwdef struct UniformPolydisperse <: SizeDistribution
    diameter_mean::Float64 = 1.0
    spread_diameter::Float64 = 0.2
end

"""
    Monodisperse(; diameter = 1.0)

One diameter for every particle (design §3).
"""
Base.@kwdef struct Monodisperse <: SizeDistribution
    diameter::Float64 = 1.0
end

# --- Contacts (§2) ----------------------------------------------------------

abstract type ContactLaw end

"""
    Hookean(; stiffness = 1.0)

Harmonic repulsion: with overlap `delta > 0` the energy is `stiffness * delta^2 / 2` and
the normal force `stiffness * delta` (design §2). One stiffness for every pair.
"""
Base.@kwdef struct Hookean <: ContactLaw
    stiffness::Float64 = 1.0
end

"""
    Hertzian(; stiffness = 1.0)

Hertzian repulsion: with overlap `delta > 0` the energy is `(2/5) stiffness * delta^(5/2)`
and the normal force `stiffness * delta^(3/2)` (design §2: O'Hern's alpha = 5/2 with one
stiffness for every pair).
"""
Base.@kwdef struct Hertzian <: ContactLaw
    stiffness::Float64 = 1.0
end

# --- Friction (§13) ---------------------------------------------------------

abstract type FrictionModel end

"""
    CundallStrack(; coefficient_friction = 0.5, ratio_stiffness = :matched)

A linear tangential spring with Coulomb slip (design §13). `ratio_stiffness` is the
tangential over the normal stiffness: `:matched` gives 1/3 in 2D and 2/7 in 3D, which makes
the tangential contact vibration as fast as the normal one; give a number instead for a
fixed ratio. With `Hertzian` contacts the ratio multiplies the current normal stiffness.
"""
Base.@kwdef struct CundallStrack <: FrictionModel
    coefficient_friction::Float64 = 0.5
    ratio_stiffness::Union{Symbol,Float64} = :matched
end

"""
    Mindlin(; coefficient_friction = 0.5, ratio_poisson = 0.0)

The Hertz-Mindlin tangential force, whose stiffness grows with the overlap (design §13):
`k_t = eta * k_n` with `eta = 2 (1 - nu) / (2 - nu)` and `nu` the `ratio_poisson`. Needs
`Hertzian` contacts.
"""
Base.@kwdef struct Mindlin <: FrictionModel
    coefficient_friction::Float64 = 0.5
    ratio_poisson::Float64 = 0.0
end

# --- Mass (§4) --------------------------------------------------------------

abstract type MassRule end

"""
    EqualMass(mass = 1.0)

Every particle has the same mass (design §4).
"""
struct EqualMass <: MassRule
    mass::Float64
end
EqualMass(; mass::Float64 = 1.0) = EqualMass(mass)

"""
    Density(density = 1.0)

Mass from a material density times the particle's area (a disk, 2D) or volume (a sphere,
3D) (design §4).
"""
struct Density <: MassRule
    density::Float64
end
Density(; density::Float64 = 1.0) = Density(density)

# --- Target, box, start and protocol (§2) -----------------------------------

abstract type Target end

"""
    Pressure(pressure_target = 1e-4)

Compress until the elastic contact (virial) pressure is `pressure_target` (design §2), in
units of the stiffness (2D) or stiffness per length (3D).
"""
struct Pressure <: Target
    pressure_target::Float64
end
Pressure() = Pressure(1e-4)

abstract type Boundary end

"""
    Periodic()

A periodic square (2D) or cube (3D) box (design §2).
"""
struct Periodic <: Boundary end

"""
    Walls(; has_friction = true)

A flat, rigid wall on every side of the box (design §2), using the particles' `law_contact`
and its stiffness. With `has_friction = true` and a `friction_model` set, a wall contact
carries the same model and its own tangential spring; `has_friction = false` keeps wall
contacts normal-only. Without a friction model the walls are frictionless either way.
"""
struct Walls <: Boundary
    has_friction::Bool
    function Walls(has_friction)
        has_friction isa Bool ||
            throw(ArgumentError("Walls has_friction must be true or false, got " *
                                "$(repr(has_friction))"))
        return new(has_friction)
    end
end

Walls(; has_friction = true) = Walls(has_friction)

abstract type InitialState end

"""
    Dilute(; fraction_packing = 0.25)

Random sequential addition of non-touching particles at rest, largest first, at
`fraction_packing` (design §2).
"""
Base.@kwdef struct Dilute <: InitialState
    fraction_packing::Float64 = 0.25
end

abstract type Protocol end

"""
    IsotropicCompression(; strain_step = 1e-2)

Shrink every side of the box by the factor `1 - strain_step`, minimize, read the pressure;
accept below the pressure band, halve the step and retry above it (design §2). With
`Walls` the walls move with the box.
"""
Base.@kwdef struct IsotropicCompression <: Protocol
    strain_step::Float64 = 1e-2
end

# --- Convergence (§5) -------------------------------------------------------

abstract type ConvergenceCriteria end

"""
    RelativeForce(; tolerance_force = 1e-8)

A minimization has converged when every particle's net elastic force is below
`tolerance_force` times the mean normal contact force, and with friction every net torque
below `tolerance_force` times the mean force times the mean diameter (design §5). The
default 1e-8 is provisional until it has been timed on frictional packings (a release timing
gate).
"""
Base.@kwdef struct RelativeForce <: ConvergenceCriteria
    # PROVISIONAL: kept until the frictional timing is measured
    tolerance_force::Float64 = 1e-8
end

"""
    LeidenAcceleration(; tolerance_acceleration = 1e-10)

The Leiden rule: every particle's acceleration below `tolerance_acceleration`, in reduced
units (design §5). It replaces the `RelativeForce` test; the pressure band still applies.
"""
Base.@kwdef struct LeidenAcceleration <: ConvergenceCriteria
    tolerance_acceleration::Float64 = 1e-10
end

"""
    KineticEnergy(; tolerance_energy = 1e-8)

The `RelativeForce` test at its default tolerance and a mean kinetic energy per particle
below `tolerance_energy * P_target * d_ref^D` (design §5).
"""
Base.@kwdef struct KineticEnergy <: ConvergenceCriteria
    tolerance_energy::Float64 = 1e-8
end

"""
    RestartTest()

The `RelativeForce` test at its default tolerance, then once on the final packing zero the
velocities and check that the kinetic energy and the unbalanced forces do not grow back
(design §5). It is the check for saddles.

`steps_number_watched` is the number of steps the check relaxes for, `growth_force_max` is
the factor by which the unbalanced force may rise, and `tolerance_energy` is the
kinetic-energy scale (the design fixes the check but not its length or thresholds, so they
are keywords with the values the first implementation hard-coded; design §5).
"""
Base.@kwdef struct RestartTest <: ConvergenceCriteria
    steps_number_watched::Int = 2000
    growth_force_max::Float64 = 2.0
    tolerance_energy::Float64 = 1e-8
end

# --- Algorithms (§7, §8, §14) -----------------------------------------------

abstract type Algorithm end

"""
    FIRE(; timestep_max = 10, timestep_min = 0.02, steps_number_delay = 20,
         factor_timestep_grow = 1.1, factor_timestep_shrink = 0.5,
         coefficient_mixing = 0.25, factor_mixing_shrink = 0.99,
         uphill_steps_number_max = 2000, use_inertia_correction = true,
         use_initial_delay = true, integrator = :semi_implicit_euler,
         displacement_max = 0.1, damping_model = nothing, drag_model = nothing)

FIRE 2.0 with the LAMMPS `min_style fire` defaults (design §14). `timestep_max` and
`timestep_min` are multiples of the starting step. The step rules follow Algorithm 2 of the
wiki's FIRE settings page, which matches LAMMPS `min_fire.cpp` (design §14). With friction
FIRE also integrates the spins; the design allows the combination and records it as
non-standard (§7). `damping_model` and `drag_model` are accepted but off by default, since
FIRE's own velocity rules remove energy. `displacement_max` caps how far a particle may move
in one step, in units of the reference diameter (design §7); the cap only bites in a violent
step, and 0.1 is the LAMMPS `dmin` default.
"""
Base.@kwdef struct FIRE <: Algorithm
    timestep_max::Float64 = 10.0
    timestep_min::Float64 = 0.02
    steps_number_delay::Int = 20
    factor_timestep_grow::Float64 = 1.1
    factor_timestep_shrink::Float64 = 0.5
    coefficient_mixing::Float64 = 0.25
    factor_mixing_shrink::Float64 = 0.99
    uphill_steps_number_max::Int = 2000
    use_inertia_correction::Bool = true
    use_initial_delay::Bool = true
    integrator::Symbol = :semi_implicit_euler
    displacement_max::Float64 = 0.1
    damping_model::Any = nothing
    drag_model::Any = nothing
end

"""
    DampedDynamics(; integrator = :centered_velocity_verlet,
                     damping_model = ContactDamping(), drag_model = nothing)

Damped molecular dynamics (design §8). The `integrator` is `:centered_velocity_verlet`
(default), `:lagged_velocity_verlet` or `:semi_implicit_euler`; they differ in which
velocity the dashpot uses. `damping_model` is `ContactDamping`, `ViscousRate`,
`RelativeVelocityDamping` or `nothing`; `drag_model` is `StokesDrag(...)` or `nothing`.
"""
Base.@kwdef struct DampedDynamics <: Algorithm
    integrator::Symbol = :centered_velocity_verlet
    damping_model::Any = ContactDamping()
    drag_model::Any = nothing
end

# --- Damping (§8) -----------------------------------------------------------

abstract type DampingModel end

"""
    ContactDamping(; ratio_damping_normal = 0.98, ratio_damping_tangential = 0.98,
                   mass_tangential = :with_rotation, allow_attraction = false,
                   limit_coulomb = :elastic)

Contact dashpots, each a `ratio_damping_normal` or `ratio_damping_tangential` fraction of
its own critical value (design §8). `mass_tangential = :with_rotation` measures the
tangential critical value on the true sliding mass (the particle rotation included), `:pair`
on the pair's reduced mass. `allow_attraction = false` never lets the normal dashpot pull.
`limit_coulomb = :elastic` caps the friction at the elastic normal force.
"""
Base.@kwdef struct ContactDamping <: DampingModel
    ratio_damping_normal::Float64 = 0.98
    ratio_damping_tangential::Float64 = 0.98
    mass_tangential::Symbol = :with_rotation
    allow_attraction::Bool = false
    limit_coulomb::Symbol = :elastic
end

"""
    ViscousRate(; rate_damping_normal = 0.5, rate_damping_tangential = 0.5,
                allow_attraction = false, limit_coulomb = :elastic)

Raw contact damping rates: dashpot force `-gamma * v` with `gamma = m_eff * rate`, in units
of `1/tau` with `tau = sqrt(m_ref / k)` (design §8). `m_eff` is the pair's reduced mass in
both directions, the LAMMPS convention.
"""
Base.@kwdef struct ViscousRate <: DampingModel
    rate_damping_normal::Float64 = 0.5
    rate_damping_tangential::Float64 = 0.5
    allow_attraction::Bool = false
    limit_coulomb::Symbol = :elastic
end

"""
    RelativeVelocityDamping(; rate_damping = 0.5, allow_attraction = false,
                            limit_coulomb = :elastic)

One dashpot on the full relative velocity of the two centers,
`F = -gamma (v_i - v_j)` with `gamma = m_eff * rate` (design §8). It applies no torque.
"""
Base.@kwdef struct RelativeVelocityDamping <: DampingModel
    rate_damping::Float64 = 0.5
    allow_attraction::Bool = false
    limit_coulomb::Symbol = :elastic
end

# --- Drag (§8) --------------------------------------------------------------

abstract type DragModel end

"""
    StokesDrag(; rate_drag_velocity, rate_drag_spin = rate_drag_velocity,
               active_during = :always)

Stokes drag on each particle: force `-rate_drag_velocity * m * v` and torque
`-rate_drag_spin * I * omega`, with the rates in units of `1/tau` (design §8).
`rate_drag_velocity` has no default. `active_during` is `:always` or `:compression` (on
until the pressure first lies in the band).
"""
struct StokesDrag <: DragModel
    rate_drag_velocity::Float64
    rate_drag_spin::Float64
    active_during::Symbol
end
StokesDrag(; rate_drag_velocity, rate_drag_spin = rate_drag_velocity,
           active_during = :always) =
    StokesDrag(rate_drag_velocity, rate_drag_spin, active_during)

# --- Time step (§12) --------------------------------------------------------

abstract type TimestepRule end

"""
    CollisionTime(; fraction_collision_time = 1/50)

The starting step is `fraction_collision_time` of the shortest binary collision time
`pi * sqrt(m_eff / k)`, with `m_eff` the reduced mass of the lightest pair and `k` the
stiffest contact, tangential with rotation included when friction is on (design §12).
"""
Base.@kwdef struct CollisionTime <: TimestepRule
    fraction_collision_time::Float64 = 1 / 50
end

# --- Rattlers (§9) ----------------------------------------------------------

abstract type RattlersCriteria end

"""
    ContactCount(; use_cone_test = true)

Repeatedly remove particles with fewer than `D + 1` contacts when frictionless (`D` the
dimension) or fewer than 2 when frictional, until no particle changes (design §9). With
`use_cone_test`, a two-contact particle is also removed when no
forces inside its friction cones can hold it.
"""
Base.@kwdef struct ContactCount <: RattlersCriteria
    use_cone_test::Bool = true
end

"""
    TwoContact()

Repeatedly remove particles with two or fewer contacts (design §9). It has no
`use_cone_test`: a particle with two contacts is removed whether or not its cones could
hold it, so the test would never be reached.
"""
struct TwoContact <: RattlersCriteria end

"""
    ForceFloor(; floor_force = 1e-3, use_cone_test = true)

Contacts with force below `floor_force` times the mean contact force count as broken, then
particles with fewer than two contacts are removed (design §9).
"""
Base.@kwdef struct ForceFloor <: RattlersCriteria
    floor_force::Float64 = 1e-3
    use_cone_test::Bool = true
end

"""
    Unresolved(; floor_force = :tolerance_force, use_cone_test = true)

Remove particles whose contacts all carry less than the packing's force tolerance (design
§9). `floor_force = :tolerance_force` ties the floor to the packing's own stopping rule;
give a number for a fixed force.
"""
Base.@kwdef struct Unresolved <: RattlersCriteria
    floor_force::Union{Symbol,Float64} = :tolerance_force
    use_cone_test::Bool = true
end

# --- Recording (§6, §11) ----------------------------------------------------

"""
    RecordingInterval

A recording interval: a number of steps, or a `Dates.Period` of wall-clock time.
"""
const RecordingInterval = Union{Integer,Period}

"""
    Snapshots(; every)

Record the particle positions every `every` steps (or wall-clock `every`, which must be
positive) during the run (design §11). `write_packing` stores them.
"""
Base.@kwdef struct Snapshots
    every::RecordingInterval
end

"""
    Movie(path; every, size_pixels = 640, frames_per_second = 25, shading = :ball,
          particles_color = :auto)

Render a frame every `every` steps (or wall-clock `every`, which must be positive) during
the run and encode them into `path` with ffmpeg at the end (design §11). The image is
`size_pixels` pixels wide and `size_pixels` and `frames_per_second` must be positive; `.gif`
and `.mp4` are understood.

`shading` is the shading of every frame, with the same meaning as in
[`render_frame!`](@ref): `:ball` (the default) lights each particle as a ball, and `:flat`
fills it with one color, which renders in about half the time and is the cheaper choice
for a long movie with small frames.

`particles_color` decides how a diameter becomes a color, with the same meaning as in
[`render_frame!`](@ref): `:auto` (the default) keeps the two colors of a two-size packing
and switches to a continuous size scale once the packing has more than two distinct
diameters, so a polydisperse packing shows one color per diameter, ordered by size.
"""
Base.@kwdef struct Movie
    path::String
    every::RecordingInterval
    size_pixels::Int = 640
    frames_per_second::Int = 25
    shading::Symbol = :ball
    particles_color::Symbol = :auto
end
Movie(path::AbstractString; every, size_pixels::Int = 640, frames_per_second::Int = 25,
      shading::Symbol = :ball, particles_color::Symbol = :auto) =
    Movie(path, every, size_pixels, frames_per_second, shading, particles_color)
# positional forms without the last options
Movie(path::AbstractString, every, size_pixels::Int, frames_per_second::Int) =
    Movie(path, every, size_pixels, frames_per_second, :ball, :auto)
Movie(path::AbstractString, every, size_pixels::Int, frames_per_second::Int,
      shading::Symbol) =
    Movie(path, every, size_pixels, frames_per_second, shading, :auto)

"""
    RestartFile(path; every)

Save the run's full state to `path` every `every` steps (or wall-clock `every`, which must
be positive), and again when the run stops (design §6). `restart_packing = path` continues
from such a file.
"""
Base.@kwdef struct RestartFile
    path::String
    every::RecordingInterval
end
RestartFile(path::AbstractString; every) = RestartFile(path, every)

# --- All settings ------------------------------------------------------------

# The defaults of every setting (design §0). They sit apart from the struct so that the
# keyword constructor can record which keywords the caller gave (`keywords_given`).
const PACK_PARAMETERS_DEFAULTS = (
    dimension = 2,
    particles_number = 256,
    particles_size_distribution = Bidisperse(),
    particles_diameters = nothing,
    law_contact = Hookean(),
    friction_model = nothing,
    mass_rule = EqualMass(1.0),
    target = Pressure(1e-4),
    boundary = Periodic(),
    initial_state = Dilute(),
    protocol = IsotropicCompression(),
    convergence_criteria = RelativeForce(),
    tolerance_pressure = 1e-4,
    steps_number_max = 10^7,
    failure_action = :warn,
    restart_packing = nothing,
    restart_file = nothing,
    algorithm = FIRE(),
    timestep = CollisionTime(),
    rattlers_criteria = ContactCount(),
    seed = 1,
    snapshots = nothing,
    movie = nothing,
    threads = 1,
)

"""
    PackParameters(; keywords...)

Every setting of `pack()`, with the design's defaults (design §0). `pack(parameters)` runs
it; `pack(; keywords...)` builds one from keywords. `keywords_given` lists the keywords the
caller set, in the order given. A restart from a `PackParameters` checks those keywords
(design §6).
"""
struct PackParameters
    dimension::Int
    particles_number::Int
    particles_size_distribution::SizeDistribution
    particles_diameters::Union{Nothing,Vector{Float64}}
    law_contact::Any
    friction_model::Any
    mass_rule::Any
    target::Any
    boundary::Any
    initial_state::Any
    protocol::Any
    convergence_criteria::Any
    tolerance_pressure::Float64
    steps_number_max::Int
    failure_action::Symbol
    restart_packing::Any
    restart_file::Any
    algorithm::Any
    timestep::Any
    rattlers_criteria::Any
    seed::Int
    snapshots::Any
    movie::Any
    threads::Union{Int,Float64}
    keywords_given::Tuple{Vararg{Symbol}}
end

"The names of the settings of a `PackParameters`: every field except `keywords_given`."
const SETTING_NAMES = Tuple(setting_name
                            for setting_name in fieldnames(PackParameters)
                            if setting_name !== :keywords_given)

function PackParameters(; keywords...)
    setting_names = keys(keywords)
    for setting_name in setting_names
        setting_name in SETTING_NAMES ||
            throw(ArgumentError("unknown setting $(repr(setting_name))"))
    end
    setting_values = merge(PACK_PARAMETERS_DEFAULTS, NamedTuple(keywords))
    return PackParameters(setting_values..., Tuple(setting_names))
end

"A copy of `parameters` with no keywords recorded, for settings read back from a file."
remove_keywords_given(parameters::PackParameters) = PackParameters(
    (getfield(parameters, setting_name) for setting_name in SETTING_NAMES)..., ())

"""
    count_available_threads() -> Int

How many threads this Julia was started with (`julia -t N`, or `JULIA_NUM_THREADS`). A
`pack` run cannot use more than this, whatever `threads` asks for: the pool is fixed when
the process starts.
"""
count_available_threads() = Threads.nthreads()

"""
    count_effective_threads(threads_setting) -> Int

What a `threads` setting comes to on this machine. The reading follows the *value*, not
its type. Zero means every thread Julia has. A value below one is that share of the pool.
One or more is a count of threads, rounded to the nearest whole number when it has a
fractional part (`1.5` is two). So `1` and `1.0` both mean one thread, and a count larger
than the pool is clamped to it, since the pool cannot grow at run time.
"""
function count_effective_threads(threads_setting::Real)
    threads_setting >= 0 || throw(ArgumentError(
        "threads must be 0 (every thread Julia has) or more, got $(threads_setting)"))
    threads_number_available = Threads.nthreads()
    if threads_setting < 1
        # 0 is every thread Julia has
        isinteger(threads_setting) && return threads_number_available
        # a share of the pool
        return clamp(round(Int, threads_setting * threads_number_available), 1,
                     threads_number_available)
    end
    # a count, rounded if fractional
    return min(max(round(Int, threads_setting), 1), threads_number_available)
end

function throw_not_implemented(setting_name::AbstractString, value)
    throw(ArgumentError(
              "$setting_name = $(repr(value)) is designed but not implemented yet; " *
              "see DECISIONS.md for the list of settings."))
end

"""
    validate_pack_parameters(parameters) -> parameters

Check that every setting is one this build implements and that the numbers make sense.
"""
function validate_pack_parameters(parameters::PackParameters)
    parameters.dimension in (2, 3) ||
        throw(ArgumentError("dimension must be 2 or 3, got $(parameters.dimension)"))
    threads_setting = parameters.threads
    isfinite(threads_setting) ||
        throw(ArgumentError("threads must be finite, got $(threads_setting)"))
    threads_setting >= 0 || throw(ArgumentError(
        "threads must be 0 (every thread Julia has) or more, got $(threads_setting)"))
    if parameters.particles_diameters === nothing
        parameters.particles_number >= 2 ||
            throw(ArgumentError("particles_number must be at least 2, got " *
                                "$(parameters.particles_number)"))
    else
        length(parameters.particles_diameters) >= 2 ||
            throw(ArgumentError("particles_diameters needs at least 2 diameters"))
        all(>(0), parameters.particles_diameters) ||
            throw(ArgumentError("every diameter in particles_diameters must be positive"))
    end
    validate_distribution(parameters.particles_size_distribution)
    (parameters.law_contact isa Hookean || parameters.law_contact isa Hertzian) ||
        throw_not_implemented("law_contact", parameters.law_contact)
    parameters.law_contact.stiffness > 0 ||
        throw(ArgumentError("stiffness must be positive"))
    validate_friction_model(parameters.friction_model, parameters.law_contact)
    (parameters.mass_rule isa EqualMass || parameters.mass_rule isa Density) ||
        throw_not_implemented("mass_rule", parameters.mass_rule)
    parameters.mass_rule isa EqualMass && parameters.mass_rule.mass <= 0 &&
        throw(ArgumentError("EqualMass needs a positive mass"))
    parameters.mass_rule isa Density && parameters.mass_rule.density <= 0 &&
        throw(ArgumentError("Density needs a positive density"))
    parameters.target isa Pressure || throw_not_implemented("target", parameters.target)
    parameters.target.pressure_target > 0 ||
        throw(ArgumentError("the target pressure must be positive"))
    (parameters.boundary isa Periodic || parameters.boundary isa Walls) ||
        throw_not_implemented("boundary", parameters.boundary)
    parameters.initial_state isa Dilute ||
        throw_not_implemented("initial_state", parameters.initial_state)
    0 < parameters.initial_state.fraction_packing < 1 ||
        throw(ArgumentError("Dilute fraction_packing must lie between 0 and 1"))
    parameters.protocol isa IsotropicCompression ||
        throw_not_implemented("protocol", parameters.protocol)
    0 < parameters.protocol.strain_step < 1 ||
        throw(ArgumentError("strain_step must lie between 0 and 1"))
    validate_convergence_criteria(parameters.convergence_criteria)
    parameters.tolerance_pressure > 0 ||
        throw(ArgumentError("tolerance_pressure must be positive"))
    parameters.steps_number_max >= 1 ||
        throw(ArgumentError("steps_number_max must be at least 1"))
    parameters.failure_action in (:warn, :error) ||
        throw(ArgumentError("failure_action must be :warn or :error"))
    (parameters.restart_packing === nothing ||
     parameters.restart_packing isa AbstractString) ||
        throw_not_implemented("restart_packing", parameters.restart_packing)
    (parameters.restart_file === nothing || parameters.restart_file isa RestartFile) ||
        throw_not_implemented("restart_file", parameters.restart_file)
    validate_algorithm(parameters.algorithm)
    parameters.timestep isa CollisionTime || parameters.timestep isa Real ||
        throw(ArgumentError("timestep must be CollisionTime(...) or a number"))
    (parameters.timestep isa CollisionTime ? parameters.timestep.fraction_collision_time :
     parameters.timestep) > 0 ||
        throw(ArgumentError("the time step must be positive"))
    validate_rattlers_criteria(parameters.rattlers_criteria)
    (parameters.snapshots === nothing || parameters.snapshots isa Snapshots) ||
        throw_not_implemented("snapshots", parameters.snapshots)
    (parameters.movie === nothing || parameters.movie isa Movie) ||
        throw_not_implemented("movie", parameters.movie)
    parameters.snapshots === nothing ||
        validate_interval(parameters.snapshots.every, "snapshots")
    if parameters.movie !== nothing
        validate_interval(parameters.movie.every, "movie")
        parameters.movie.size_pixels > 0 ||
            throw(ArgumentError("movie size_pixels must be positive"))
        parameters.movie.frames_per_second > 0 ||
            throw(ArgumentError("movie frames_per_second must be positive"))
        parameters.movie.shading in (:ball, :flat) ||
            throw(ArgumentError("movie shading must be :ball or :flat, got " *
                                ":$(parameters.movie.shading)"))
        parameters.movie.particles_color in (:auto, :species, :diameter) ||
            throw(ArgumentError("movie particles_color must be :auto, :species or " *
                                ":diameter, got :$(parameters.movie.particles_color)"))
    end
    parameters.restart_file === nothing ||
        validate_interval(parameters.restart_file.every, "restart_file")
    0 <= parameters.seed <= typemax(Int) ||
        throw(ArgumentError(
                  "seed must lie between 0 and $(typemax(Int)), got $(parameters.seed)"))
    # the force tolerance the criteria apply (design §5): KineticEnergy holds a kinetic
    # energy and LeidenAcceleration an acceleration instead
    if parameters.rattlers_criteria isa Unresolved &&
       parameters.rattlers_criteria.floor_force === :tolerance_force &&
       find_tolerance_force(parameters.convergence_criteria) === nothing
        throw(ArgumentError(
            "Unresolved(floor_force = :tolerance_force) needs convergence criteria with " *
            "a force tolerance; pass floor_force as a number"))
    end
    return parameters
end

function validate_distribution(distribution::Bidisperse)
    distribution.diameter_small > 0 ||
        throw(ArgumentError("diameter_small must be positive"))
    distribution.ratio_diameter > 0 ||
        throw(ArgumentError("ratio_diameter must be positive"))
    0 <= distribution.fraction_small <= 1 ||
        throw(ArgumentError("fraction_small must lie in [0, 1]"))
    return distribution
end
function validate_distribution(distribution::UniformPolydisperse)
    distribution.diameter_mean > 0 || throw(ArgumentError("diameter_mean must be positive"))
    0 <= distribution.spread_diameter < 1 ||
        throw(ArgumentError("spread_diameter must lie in [0, 1)"))
    return distribution
end
function validate_distribution(distribution::Monodisperse)
    distribution.diameter > 0 || throw(ArgumentError("diameter must be positive"))
    return distribution
end

function validate_friction_model(friction_model, law_contact)
    friction_model === nothing && return friction_model
    (friction_model isa CundallStrack || friction_model isa Mindlin) ||
        throw_not_implemented("friction_model", friction_model)
    friction_model.coefficient_friction >= 0 ||
        throw(ArgumentError("coefficient_friction must be non-negative"))
    if friction_model isa CundallStrack
        # :matched picks k_t/k_n from the moment of inertia; any other Symbol used to pass
        # validation and then fail inside the force loop on `ratio_stiffness * stiffness`
        ratio_stiffness = friction_model.ratio_stiffness
        ratio_stiffness === :matched ||
            (ratio_stiffness isa Real && ratio_stiffness > 0) ||
            throw(ArgumentError("ratio_stiffness must be :matched or a positive number, " *
                               "not $(repr(ratio_stiffness))"))
    end
    friction_model isa Mindlin && !(law_contact isa Hertzian) &&
        throw(ArgumentError("Mindlin friction needs Hertzian contacts (design §13)"))
    friction_model isa Mindlin && !(-1 < friction_model.ratio_poisson < 0.5) &&
        throw(ArgumentError("ratio_poisson must lie between -1 and 0.5"))
    return friction_model
end

function validate_convergence_criteria(convergence_criteria)
    (convergence_criteria isa RelativeForce ||
     convergence_criteria isa LeidenAcceleration ||
     convergence_criteria isa KineticEnergy || convergence_criteria isa RestartTest ||
     convergence_criteria isa Function) ||
        throw_not_implemented("convergence_criteria", convergence_criteria)
    if convergence_criteria isa RestartTest
        convergence_criteria.steps_number_watched >= 1 ||
            throw(ArgumentError("RestartTest steps_number_watched must be at least 1"))
        convergence_criteria.growth_force_max >= 1 ||
            throw(ArgumentError("RestartTest growth_force_max must be at least 1"))
        convergence_criteria.tolerance_energy > 0 ||
            throw(ArgumentError("RestartTest tolerance_energy must be positive"))
    end
    convergence_criteria isa RelativeForce && convergence_criteria.tolerance_force <= 0 &&
        throw(ArgumentError("RelativeForce tolerance_force must be positive"))
    convergence_criteria isa LeidenAcceleration &&
        convergence_criteria.tolerance_acceleration <= 0 &&
        throw(ArgumentError("LeidenAcceleration tolerance_acceleration must be positive"))
    convergence_criteria isa KineticEnergy && convergence_criteria.tolerance_energy <= 0 &&
        throw(ArgumentError("KineticEnergy tolerance_energy must be positive"))
    return convergence_criteria
end

function validate_algorithm(algorithm)
    if algorithm isa FIRE
        algorithm.integrator === :semi_implicit_euler ||
            throw_not_implemented("FIRE integrator", algorithm.integrator)
        algorithm.timestep_max > 0 && algorithm.timestep_min > 0 ||
            throw(ArgumentError("FIRE timestep_max and timestep_min must be positive"))
        algorithm.timestep_min <= algorithm.timestep_max ||
            throw(ArgumentError("FIRE needs timestep_min <= timestep_max"))
        algorithm.factor_timestep_grow >= 1 ||
            throw(ArgumentError("FIRE factor_timestep_grow must be at least 1"))
        (0 < algorithm.factor_timestep_shrink <= 1) ||
            throw(ArgumentError("FIRE factor_timestep_shrink must lie in (0, 1]"))
        algorithm.steps_number_delay >= 0 ||
            throw(ArgumentError("FIRE steps_number_delay must be non-negative"))
        algorithm.uphill_steps_number_max >= 1 ||
            throw(ArgumentError("FIRE uphill_steps_number_max must be at least 1"))
        algorithm.displacement_max > 0 ||
            throw(ArgumentError("FIRE displacement_max must be positive"))
        validate_damping_model(algorithm.damping_model)
        validate_drag_model(algorithm.drag_model)
        return algorithm
    end
    algorithm isa DampedDynamics || throw_not_implemented("algorithm", algorithm)
    algorithm.integrator in (:centered_velocity_verlet, :lagged_velocity_verlet,
                             :semi_implicit_euler) ||
        throw(ArgumentError("integrator must be :centered_velocity_verlet, " *
                            ":lagged_velocity_verlet or :semi_implicit_euler, got " *
                            "$(algorithm.integrator)"))
    validate_damping_model(algorithm.damping_model)
    validate_drag_model(algorithm.drag_model)
    return algorithm
end

function validate_damping_model(damping_model)
    damping_model === nothing && return damping_model
    (damping_model isa ContactDamping || damping_model isa ViscousRate ||
     damping_model isa RelativeVelocityDamping) ||
        throw_not_implemented("damping_model", damping_model)
    if damping_model isa ContactDamping
        (damping_model.ratio_damping_normal >= 0 &&
         damping_model.ratio_damping_tangential >= 0) ||
            throw(ArgumentError("damping ratios must be non-negative"))
        damping_model.mass_tangential in (:with_rotation, :pair) ||
            throw(ArgumentError("mass_tangential must be :with_rotation or :pair"))
    elseif damping_model isa ViscousRate
        (damping_model.rate_damping_normal >= 0 &&
         damping_model.rate_damping_tangential >= 0) ||
            throw(ArgumentError("damping rates must be non-negative"))
    else
        damping_model.rate_damping >= 0 ||
            throw(ArgumentError("rate_damping must be non-negative"))
    end
    if getproperty(damping_model, :limit_coulomb) === :total
        throw(ArgumentError("limit_coulomb = :total is designed but not implemented yet: " *
                            "it needs the normal dashpot back from the algorithm (§7). " *
                            "Use the default :elastic."))
    end
    getproperty(damping_model, :limit_coulomb) === :elastic ||
        throw(ArgumentError("limit_coulomb must be :elastic (the only value implemented)"))
    return damping_model
end

function validate_drag_model(drag_model)
    drag_model === nothing && return drag_model
    drag_model isa StokesDrag || throw_not_implemented("drag_model", drag_model)
    (drag_model.rate_drag_velocity >= 0 && drag_model.rate_drag_spin >= 0) ||
        throw(ArgumentError("drag rates must be non-negative"))
    drag_model.active_during in (:always, :compression) ||
        throw(ArgumentError("active_during must be :always or :compression"))
    return drag_model
end

function validate_interval(every::Integer, setting_name)
    every > 0 ||
        throw(ArgumentError("$setting_name every must be a positive number of steps, " *
                            "got $every"))
    return every
end
function validate_interval(every::Period, setting_name)
    Dates.Millisecond(every).value > 0 ||
        throw(ArgumentError("$setting_name every must be a positive duration, got $every"))
    return every
end

function validate_rattlers_criteria(rattlers_criteria)
    rattlers_criteria === nothing && return rattlers_criteria
    (rattlers_criteria isa ContactCount || rattlers_criteria isa TwoContact ||
     rattlers_criteria isa ForceFloor || rattlers_criteria isa Unresolved ||
     rattlers_criteria isa Function) ||
        throw_not_implemented("rattlers_criteria", rattlers_criteria)
    if rattlers_criteria isa ForceFloor
        rattlers_criteria.floor_force >= 0 ||
            throw(ArgumentError("ForceFloor floor_force must be non-negative"))
    elseif rattlers_criteria isa Unresolved
        rattlers_criteria.floor_force isa Symbol &&
            rattlers_criteria.floor_force !== :tolerance_force &&
            throw(ArgumentError("Unresolved floor_force must be :tolerance_force or a " *
                                "number"))
    end
    return rattlers_criteria
end