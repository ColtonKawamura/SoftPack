# ---------------------------------------------------------------------------
#  Settings types (design §0 and §1). Every setting with sub-settings is a small
#  type, so algorithms, laws and rules are swapped by dispatch. Defaults are the
#  design's defaults; the section that gives the reason is named on each type.
# ---------------------------------------------------------------------------

using Dates: Period

# --- Particle sizes (§3) ----------------------------------------------------

abstract type SizeDistribution end

"""
    Bidisperse(; diameter_small = 1.0, diameter_ratio = 1.4, fraction_small = 0.5)

Two diameters, `diameter_small` and `diameter_ratio * diameter_small`, with
`fraction_small` the number fraction of small particles (design §3). The small diameter
is the reference diameter (the length unit).
"""
Base.@kwdef struct Bidisperse <: SizeDistribution
    diameter_small::Float64 = 1.0
    diameter_ratio::Float64 = 1.4
    fraction_small::Float64 = 0.5
end

"""
    UniformPolydisperse(; diameter_mean = 1.0, spread = 0.2)

Diameters uniform between `diameter_mean * (1 - spread)` and
`diameter_mean * (1 + spread)` (design §3). The mean diameter is the reference diameter.
"""
Base.@kwdef struct UniformPolydisperse <: SizeDistribution
    diameter_mean::Float64 = 1.0
    spread::Float64 = 0.2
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
    CundallStrack(; friction_coefficient = 0.5, stiffness_ratio = :matched)

A linear tangential spring with Coulomb slip (design §13). `stiffness_ratio` is the
tangential over the normal stiffness: `:matched` gives 1/3 in 2D and 2/7 in 3D, which makes
the tangential contact vibration as fast as the normal one; give a number instead for a
fixed ratio. With `Hertzian` contacts the ratio multiplies the current normal stiffness.
"""
Base.@kwdef struct CundallStrack <: FrictionModel
    friction_coefficient::Float64 = 0.5
    stiffness_ratio::Union{Symbol,Float64} = :matched
end

"""
    Mindlin(; friction_coefficient = 0.5, poisson_ratio = 0.0)

The Hertz-Mindlin tangential force, whose stiffness grows with the overlap (design §13):
`k_t = eta * k_n` with `eta = 2 (1 - nu) / (2 - nu)` and `nu` the `poisson_ratio`. Needs
`Hertzian` contacts.
"""
Base.@kwdef struct Mindlin <: FrictionModel
    friction_coefficient::Float64 = 0.5
    poisson_ratio::Float64 = 0.0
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
    Pressure(value = 1e-4)

Compress until the elastic contact (virial) pressure is `value` (design §2), in units of
the stiffness (2D) or stiffness per length (3D).
"""
struct Pressure <: Target
    value::Float64
end
Pressure() = Pressure(1e-4)

abstract type Boundary end

"""
    Periodic()

A periodic square (2D) or cube (3D) box (design §2).
"""
struct Periodic <: Boundary end

"""
    Walls(; friction = true)

A flat, rigid wall on every side of the box (design §2), using the particle `contact` law
and stiffness. With `friction = true` and a `friction` model set, a wall contact carries
the same model and its own tangential spring; `friction = false` keeps wall contacts
normal-only. Without a friction model the walls are frictionless either way.
"""
struct Walls <: Boundary
    friction::Bool
    function Walls(friction)
        friction isa Bool ||
            throw(ArgumentError("Walls friction must be true or false, got $(repr(friction))"))
        return new(friction)
    end
end

Walls(; friction = true) = Walls(friction)

abstract type InitialState end

"""
    Dilute(; packing_fraction = 0.25)

Random sequential addition of non-touching particles at rest, largest first, at
`packing_fraction` (design §2).
"""
Base.@kwdef struct Dilute <: InitialState
    packing_fraction::Float64 = 0.25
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

abstract type ConvergenceTest end

"""
    RelativeForce(; tolerance = 1e-8)

A minimization has converged when every particle's net elastic force is below
`tolerance` times the mean normal contact force, and with friction every net torque below
`tolerance` times the mean force times the mean diameter (design §5). The default 1e-8 is
provisional until it has been timed on frictional packings (a release timing gate).
"""
Base.@kwdef struct RelativeForce <: ConvergenceTest
    tolerance::Float64 = 1e-8   # PROVISIONAL: kept until the frictional timing is measured
end

"""
    LeidenAcceleration(; tolerance = 1e-10)

The Leiden rule: every particle's acceleration below `tolerance`, in reduced units
(design §5). It replaces the `RelativeForce` test; the pressure band still applies.
"""
Base.@kwdef struct LeidenAcceleration <: ConvergenceTest
    tolerance::Float64 = 1e-10
end

"""
    KineticEnergy(; tolerance = 1e-8)

The `RelativeForce` test at its default tolerance and a mean kinetic energy per particle
below `tolerance * P_target * d_ref^D` (design §5).
"""
Base.@kwdef struct KineticEnergy <: ConvergenceTest
    tolerance::Float64 = 1e-8
end

"""
    RestartTest()

The `RelativeForce` test at its default tolerance, then once on the final packing zero the
velocities and check that the kinetic energy and the unbalanced forces do not grow back
(design §5). It is the check for saddles.

`watch` is the number of steps the check relaxes for, `growth` is the factor by which the
unbalanced force may rise, and `energy_tolerance` is the kinetic-energy scale (the design
fixes the check but not its length or thresholds, so they are keywords with the values the
first implementation hard-coded; design §5).
"""
Base.@kwdef struct RestartTest <: ConvergenceTest
    watch::Int = 2000
    growth::Float64 = 2.0
    energy_tolerance::Float64 = 1e-8
end

# --- Algorithms (§7, §8, §14) -----------------------------------------------

abstract type Algorithm end

"""
    FIRE(; timestep_max = 10, timestep_min = 0.02, delay = 20, timestep_grow = 1.1,
           timestep_shrink = 0.5, mixing_coefficient = 0.25, mixing_shrink = 0.99,
           uphill_max = 2000, inertia_correction = true, delay_initial = true,
           integrator = :semi_implicit_euler, displacement_max = 0.1,
           damping = nothing, drag = nothing)

FIRE 2.0 with the LAMMPS `min_style fire` defaults (design §14). `timestep_max` and
`timestep_min` are multiples of the starting step. The step rules follow Algorithm 2 of
the wiki's FIRE settings page, which matches LAMMPS `min_fire.cpp` (design §14). With
friction FIRE also integrates the spins; the design allows the combination and records it
as non-standard (§7). `damping` and `drag` are accepted but off by default, since FIRE's
own velocity rules remove energy. `displacement_max` caps how far a particle may move in
one step, in units of the reference diameter (design §7); the cap only bites in a violent
step, and 0.1 is the LAMMPS `dmin` default.
"""
Base.@kwdef struct FIRE <: Algorithm
    timestep_max::Float64 = 10.0
    timestep_min::Float64 = 0.02
    delay::Int = 20
    timestep_grow::Float64 = 1.1
    timestep_shrink::Float64 = 0.5
    mixing_coefficient::Float64 = 0.25
    mixing_shrink::Float64 = 0.99
    uphill_max::Int = 2000
    inertia_correction::Bool = true
    delay_initial::Bool = true
    integrator::Symbol = :semi_implicit_euler
    displacement_max::Float64 = 0.1
    damping::Any = nothing
    drag::Any = nothing
end

"""
    DampedDynamics(; integrator = :centered_velocity_verlet,
                     damping = ContactDamping(), drag = nothing)

Damped molecular dynamics (design §8). The `integrator` is `:centered_velocity_verlet`
(default), `:lagged_velocity_verlet` or `:semi_implicit_euler`; they differ in which
velocity the dashpot uses. `damping` is `ContactDamping`, `ViscousRate`,
`RelativeVelocityDamping` or `nothing`; `drag` is `StokesDrag(...)` or `nothing`.
"""
Base.@kwdef struct DampedDynamics <: Algorithm
    integrator::Symbol = :centered_velocity_verlet
    damping::Any = ContactDamping()
    drag::Any = nothing
end

# --- Damping (§8) -----------------------------------------------------------

abstract type DampingModel end

"""
    ContactDamping(; normal = 0.98, tangential = 0.98, tangential_mass = :with_rotation,
                     attractive = false, coulomb_limit = :elastic)

Contact dashpots, each a `normal` or `tangential` fraction of its own critical value
(design §8). `tangential_mass = :with_rotation` measures the tangential critical value on
the true sliding mass (the particle rotation included), `:pair` on the pair's reduced
mass. `attractive = false` never lets the normal dashpot pull. `coulomb_limit = :elastic`
caps the friction at the elastic normal force.
"""
Base.@kwdef struct ContactDamping <: DampingModel
    normal::Float64 = 0.98
    tangential::Float64 = 0.98
    tangential_mass::Symbol = :with_rotation
    attractive::Bool = false
    coulomb_limit::Symbol = :elastic
end

"""
    ViscousRate(; normal = 0.5, tangential = 0.5, attractive = false,
                  coulomb_limit = :elastic)

Raw contact damping rates: dashpot force `-gamma * v` with `gamma = m_eff * rate`, in units
of `1/tau` with `tau = sqrt(m_ref / k)` (design §8). `m_eff` is the pair's reduced mass in
both directions, the LAMMPS convention.
"""
Base.@kwdef struct ViscousRate <: DampingModel
    normal::Float64 = 0.5
    tangential::Float64 = 0.5
    attractive::Bool = false
    coulomb_limit::Symbol = :elastic
end

"""
    RelativeVelocityDamping(; rate = 0.5, attractive = false, coulomb_limit = :elastic)

One dashpot on the full relative velocity of the two centers,
`F = -gamma (v_i - v_j)` with `gamma = m_eff * rate` (design §8). It applies no torque.
"""
Base.@kwdef struct RelativeVelocityDamping <: DampingModel
    rate::Float64 = 0.5
    attractive::Bool = false
    coulomb_limit::Symbol = :elastic
end

# --- Drag (§8) --------------------------------------------------------------

abstract type DragModel end

"""
    StokesDrag(; velocity, spin = velocity, during = :always)

Stokes drag on each particle: force `-velocity * m * v` and torque `-spin * I * omega`,
with the rates in units of `1/tau` (design §8). `velocity` has no default. `during` is
`:always` or `:compression` (on until the pressure first lies in the band).
"""
struct StokesDrag <: DragModel
    velocity::Float64
    spin::Float64
    during::Symbol
end
StokesDrag(; velocity, spin = velocity, during = :always) =
    StokesDrag(velocity, spin, during)

# --- Time step (§12) --------------------------------------------------------

abstract type TimestepRule end

"""
    CollisionTime(; fraction = 1/50)

The starting step is `fraction` of the shortest binary collision time
`pi * sqrt(m_eff / k)`, with `m_eff` the reduced mass of the lightest pair and `k` the
stiffest contact, tangential with rotation included when friction is on (design §12).
"""
Base.@kwdef struct CollisionTime <: TimestepRule
    fraction::Float64 = 1 / 50
end

# --- Rattlers (§9) ----------------------------------------------------------

abstract type RattlerRule end

"""
    ContactCount(; cone_test = true)

Repeatedly remove particles with fewer than `D + 1` contacts when frictionless (`D` the
dimension) or fewer than 2 when frictional, until no particle changes (design §9). With
`cone_test`, a two-contact particle is also removed when no
forces inside its friction cones can hold it.
"""
Base.@kwdef struct ContactCount <: RattlerRule
    cone_test::Bool = true
end

"""
    TwoContact()

Repeatedly remove particles with two or fewer contacts (design §9). It has no
`cone_test`: a particle with two contacts is removed whether or not its cones could
hold it, so the test would never be reached.
"""
struct TwoContact <: RattlerRule end

"""
    ForceFloor(; floor = 1e-3, cone_test = true)

Contacts with force below `floor` times the mean contact force count as broken, then
particles with fewer than two contacts are removed (design §9).
"""
Base.@kwdef struct ForceFloor <: RattlerRule
    floor::Float64 = 1e-3
    cone_test::Bool = true
end

"""
    Unresolved(; floor = :tolerance, cone_test = true)

Remove particles whose contacts all carry less than the packing's force tolerance
(design §9). `floor = :tolerance` ties the floor to the packing's own stopping rule; give a
number for a fixed force.
"""
Base.@kwdef struct Unresolved <: RattlerRule
    floor::Union{Symbol,Float64} = :tolerance
    cone_test::Bool = true
end

# --- Recording (§6, §11) ----------------------------------------------------

"""
    Interval

A recording interval: a number of steps, or a `Dates.Period` of wall-clock time.
"""
const Interval = Union{Integer,Period}

"""
    Snapshots(; every)

Record the particle positions every `every` steps (or wall-clock `every`, which must be
positive) during the run (design §11). `write_packing` stores them.
"""
Base.@kwdef struct Snapshots
    every::Interval
end

"""
    Movie(path; every, size = 640, fps = 25, shading = :ball, particles_color = :auto)

Render a frame every `every` steps (or wall-clock `every`, which must be positive) during
the run and encode them into `path` with ffmpeg at the end (design §11). The image is
`size` pixels wide and `size` and `fps` must be positive; `.gif` and `.mp4` are
understood.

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
    every::Interval
    size::Int = 640
    fps::Int = 25
    shading::Symbol = :ball
    particles_color::Symbol = :auto
end
Movie(path::AbstractString; every, size::Int = 640, fps::Int = 25,
      shading::Symbol = :ball, particles_color::Symbol = :auto) =
    Movie(path, every, size, fps, shading, particles_color)
# positional forms without the newer options, so older calls and restart files keep working
Movie(path::AbstractString, every, size::Int, fps::Int) =
    Movie(path, every, size, fps, :ball, :auto)
Movie(path::AbstractString, every, size::Int, fps::Int, shading::Symbol) =
    Movie(path, every, size, fps, shading, :auto)

"""
    RestartFile(path; every)

Save the run's full state to `path` every `every` steps (or wall-clock `every`, which must
be positive), and again when the run stops (design §6). `restart_packing = path` continues
from such a file.
"""
Base.@kwdef struct RestartFile
    path::String
    every::Interval
end
RestartFile(path::AbstractString; every) = RestartFile(path, every)

# --- All settings ------------------------------------------------------------

# The defaults of every setting (design §0). They sit apart from the struct so that the
# keyword constructor can record which keywords the caller gave (`given`).
const PACK_PARAMS_DEFAULTS = (
    dimension = 2,
    particles_count = 256,
    particles_size_distribution = Bidisperse(),
    particles_diameters = nothing,
    contact = Hookean(),
    friction = nothing,
    mass = EqualMass(1.0),
    target = Pressure(1e-4),
    boundary = Periodic(),
    initial_state = Dilute(),
    protocol = IsotropicCompression(),
    convergence = RelativeForce(),
    pressure_tolerance = 1e-4,
    steps_max = 10^7,
    failure_action = :warn,
    restart_packing = nothing,
    restart_file = nothing,
    algorithm = FIRE(),
    timestep = CollisionTime(),
    rattlers = ContactCount(),
    seed = 1,
    snapshots = nothing,
    movie = nothing,
    threads = 1,
)

"""
    PackParams(; kwargs...)

Every setting of `pack()`, with the design's defaults (design §0). `pack(params)` runs it;
`pack(; kwargs...)` builds one from keywords. `given` lists the keywords the caller set, in
the order given. A restart from a `PackParams` checks those keywords (design §6).
"""
struct PackParams
    dimension::Int
    particles_count::Int
    particles_size_distribution::SizeDistribution
    particles_diameters::Union{Nothing,Vector{Float64}}
    contact::Any
    friction::Any
    mass::Any
    target::Any
    boundary::Any
    initial_state::Any
    protocol::Any
    convergence::Any
    pressure_tolerance::Float64
    steps_max::Int
    failure_action::Symbol
    restart_packing::Any
    restart_file::Any
    algorithm::Any
    timestep::Any
    rattlers::Any
    seed::Int
    snapshots::Any
    movie::Any
    threads::Union{Int,Float64}
    given::Tuple{Vararg{Symbol}}
end

"The names of the settings of a `PackParams`: every field except `given`."
const SETTING_NAMES = Tuple(name for name in fieldnames(PackParams) if name !== :given)

function PackParams(; kwargs...)
    names = keys(kwargs)
    for name in names
        name in SETTING_NAMES || throw(ArgumentError("unknown setting $(repr(name))"))
    end
    values = merge(PACK_PARAMS_DEFAULTS, NamedTuple(kwargs))
    return PackParams(values..., Tuple(names))
end

"A copy of `p` with no keywords recorded, for settings read back from a file."
settings_without_given(p::PackParams) =
    PackParams((getfield(p, name) for name in SETTING_NAMES)..., ())

"""
    available_threads() -> Int

How many threads this Julia was started with (`julia -t N`, or `JULIA_NUM_THREADS`). A
`pack` run cannot use more than this, whatever `threads` asks for: the pool is fixed when
the process starts.
"""
available_threads() = Threads.nthreads()

"""
    effective_threads(spec) -> Int

What a `threads` setting comes to on this machine. The reading follows the *value*, not
its type. Zero means every thread Julia has. A value below one is that share of the pool.
One or more is a count of threads, rounded to the nearest whole number when it has a
fractional part (`1.5` is two). So `1` and `1.0` both mean one thread, and a count larger
than the pool is clamped to it, since the pool cannot grow at run time.
"""
function effective_threads(spec::Real)
    spec >= 0 || throw(ArgumentError(
        "threads must be 0 (every thread Julia has) or more, got $(spec)"))
    pool = Threads.nthreads()
    if spec < 1
        isinteger(spec) && return pool                      # 0 is every thread Julia has
        return clamp(round(Int, spec * pool), 1, pool)      # a share of the pool
    end
    return min(max(round(Int, spec), 1), pool)              # a count, rounded if fractional
end

function not_implemented(setting::AbstractString, value)
    throw(ArgumentError("$setting = $(repr(value)) is designed but not implemented yet; " *
                        "see DECISIONS.md for the list of settings."))
end

"""
    validate(params) -> params

Check that every setting is one this build implements and that the numbers make sense.
"""
function validate(p::PackParams)
    p.dimension in (2, 3) ||
        throw(ArgumentError("dimension must be 2 or 3, got $(p.dimension)"))
    t = p.threads
    isfinite(t) || throw(ArgumentError("threads must be finite, got $(t)"))
    t >= 0 || throw(ArgumentError(
        "threads must be 0 (every thread Julia has) or more, got $(t)"))
    if p.particles_diameters === nothing
        p.particles_count >= 2 ||
            throw(ArgumentError("particles_count must be at least 2, got $(p.particles_count)"))
    else
        length(p.particles_diameters) >= 2 ||
            throw(ArgumentError("particles_diameters needs at least 2 diameters"))
        all(>(0), p.particles_diameters) ||
            throw(ArgumentError("every diameter in particles_diameters must be positive"))
    end
    validate_distribution(p.particles_size_distribution)
    (p.contact isa Hookean || p.contact isa Hertzian) || not_implemented("contact", p.contact)
    p.contact.stiffness > 0 || throw(ArgumentError("stiffness must be positive"))
    validate_friction(p.friction, p.contact)
    (p.mass isa EqualMass || p.mass isa Density) || not_implemented("mass", p.mass)
    p.mass isa EqualMass && p.mass.mass <= 0 &&
        throw(ArgumentError("EqualMass needs a positive mass"))
    p.mass isa Density && p.mass.density <= 0 &&
        throw(ArgumentError("Density needs a positive density"))
    p.target isa Pressure || not_implemented("target", p.target)
    p.target.value > 0 || throw(ArgumentError("the target pressure must be positive"))
    (p.boundary isa Periodic || p.boundary isa Walls) ||
        not_implemented("boundary", p.boundary)
    p.initial_state isa Dilute || not_implemented("initial_state", p.initial_state)
    0 < p.initial_state.packing_fraction < 1 ||
        throw(ArgumentError("Dilute packing_fraction must lie between 0 and 1"))
    p.protocol isa IsotropicCompression || not_implemented("protocol", p.protocol)
    0 < p.protocol.strain_step < 1 ||
        throw(ArgumentError("strain_step must lie between 0 and 1"))
    validate_convergence(p.convergence)
    p.pressure_tolerance > 0 || throw(ArgumentError("pressure_tolerance must be positive"))
    p.steps_max >= 1 || throw(ArgumentError("steps_max must be at least 1"))
    p.failure_action in (:warn, :error) ||
        throw(ArgumentError("failure_action must be :warn or :error"))
    (p.restart_packing === nothing || p.restart_packing isa AbstractString) ||
        not_implemented("restart_packing", p.restart_packing)
    (p.restart_file === nothing || p.restart_file isa RestartFile) ||
        not_implemented("restart_file", p.restart_file)
    validate_algorithm(p.algorithm)
    p.timestep isa CollisionTime || p.timestep isa Real ||
        throw(ArgumentError("timestep must be CollisionTime(...) or a number"))
    (p.timestep isa CollisionTime ? p.timestep.fraction : p.timestep) > 0 ||
        throw(ArgumentError("the time step must be positive"))
    validate_rattlers(p.rattlers)
    (p.snapshots === nothing || p.snapshots isa Snapshots) ||
        not_implemented("snapshots", p.snapshots)
    (p.movie === nothing || p.movie isa Movie) || not_implemented("movie", p.movie)
    p.snapshots === nothing || validate_interval(p.snapshots.every, "snapshots")
    if p.movie !== nothing
        validate_interval(p.movie.every, "movie")
        p.movie.size > 0 || throw(ArgumentError("movie size must be positive"))
        p.movie.fps > 0 || throw(ArgumentError("movie fps must be positive"))
        p.movie.shading in (:ball, :flat) ||
            throw(ArgumentError("movie shading must be :ball or :flat, got " *
                                ":$(p.movie.shading)"))
        p.movie.particles_color in (:auto, :species, :diameter) ||
            throw(ArgumentError("movie particles_color must be :auto, :species or " *
                                ":diameter, got :$(p.movie.particles_color)"))
    end
    p.restart_file === nothing || validate_interval(p.restart_file.every, "restart_file")
    0 <= p.seed <= typemax(Int) ||
        throw(ArgumentError("seed must lie between 0 and $(typemax(Int)), got $(p.seed)"))
    # the force tolerance the test applies (design §5), not its `tolerance` field:
    # KineticEnergy's is a kinetic energy, LeidenAcceleration's an acceleration
    if p.rattlers isa Unresolved && p.rattlers.floor === :tolerance &&
       force_tolerance(p.convergence) === nothing
        throw(ArgumentError("Unresolved(floor = :tolerance) needs a convergence test with " *
                            "a force tolerance; pass an explicit floor"))
    end
    return p
end

function validate_distribution(d::Bidisperse)
    d.diameter_small > 0 || throw(ArgumentError("diameter_small must be positive"))
    d.diameter_ratio > 0 || throw(ArgumentError("diameter_ratio must be positive"))
    0 <= d.fraction_small <= 1 || throw(ArgumentError("fraction_small must lie in [0, 1]"))
    return d
end
function validate_distribution(d::UniformPolydisperse)
    d.diameter_mean > 0 || throw(ArgumentError("diameter_mean must be positive"))
    0 <= d.spread < 1 || throw(ArgumentError("spread must lie in [0, 1)"))
    return d
end
function validate_distribution(d::Monodisperse)
    d.diameter > 0 || throw(ArgumentError("diameter must be positive"))
    return d
end

function validate_friction(friction, contact)
    friction === nothing && return friction
    (friction isa CundallStrack || friction isa Mindlin) ||
        not_implemented("friction", friction)
    friction.friction_coefficient >= 0 ||
        throw(ArgumentError("friction_coefficient must be non-negative"))
    if friction isa CundallStrack
        # :matched picks k_t/k_n from the moment of inertia; any other Symbol used to
        # pass validation and then fail inside the force loop on `ratio * stiffness`
        ratio = friction.stiffness_ratio
        ratio === :matched ||
            (ratio isa Real && ratio > 0) ||
            throw(ArgumentError("stiffness_ratio must be :matched or a positive number, " *
                               "not $(repr(ratio))"))
    end
    friction isa Mindlin && !(contact isa Hertzian) &&
        throw(ArgumentError("Mindlin friction needs Hertzian contacts (design §13)"))
    friction isa Mindlin && !(-1 < friction.poisson_ratio < 0.5) &&
        throw(ArgumentError("poisson_ratio must lie between -1 and 0.5"))
    return friction
end

function validate_convergence(test)
    (test isa RelativeForce || test isa LeidenAcceleration || test isa KineticEnergy ||
     test isa RestartTest || test isa Function) || not_implemented("convergence", test)
    if test isa RestartTest
        test.watch >= 1 || throw(ArgumentError("RestartTest watch must be at least 1"))
        test.growth >= 1 || throw(ArgumentError("RestartTest growth must be at least 1"))
        test.energy_tolerance > 0 ||
            throw(ArgumentError("RestartTest energy_tolerance must be positive"))
    end
    hasproperty(test, :tolerance) && test.tolerance <= 0 &&
        throw(ArgumentError("tolerance must be positive"))
    return test
end

function validate_algorithm(algorithm)
    if algorithm isa FIRE
        algorithm.integrator === :semi_implicit_euler ||
            not_implemented("FIRE integrator", algorithm.integrator)
        algorithm.timestep_max > 0 && algorithm.timestep_min > 0 ||
            throw(ArgumentError("FIRE timestep_max and timestep_min must be positive"))
        algorithm.timestep_min <= algorithm.timestep_max ||
            throw(ArgumentError("FIRE needs timestep_min <= timestep_max"))
        algorithm.timestep_grow >= 1 ||
            throw(ArgumentError("FIRE timestep_grow must be at least 1"))
        (0 < algorithm.timestep_shrink <= 1) ||
            throw(ArgumentError("FIRE timestep_shrink must lie in (0, 1]"))
        algorithm.delay >= 0 ||
            throw(ArgumentError("FIRE delay must be non-negative"))
        algorithm.uphill_max >= 1 ||
            throw(ArgumentError("FIRE uphill_max must be at least 1"))
        algorithm.displacement_max > 0 ||
            throw(ArgumentError("FIRE displacement_max must be positive"))
        validate_damping(algorithm.damping)
        validate_drag(algorithm.drag)
        return algorithm
    end
    algorithm isa DampedDynamics || not_implemented("algorithm", algorithm)
    algorithm.integrator in (:centered_velocity_verlet, :lagged_velocity_verlet,
                             :semi_implicit_euler) ||
        throw(ArgumentError("integrator must be :centered_velocity_verlet, " *
                            ":lagged_velocity_verlet or :semi_implicit_euler, got " *
                            "$(algorithm.integrator)"))
    validate_damping(algorithm.damping)
    validate_drag(algorithm.drag)
    return algorithm
end

function validate_damping(damping)
    damping === nothing && return damping
    (damping isa ContactDamping || damping isa ViscousRate ||
     damping isa RelativeVelocityDamping) || not_implemented("damping", damping)
    if damping isa ContactDamping
        (damping.normal >= 0 && damping.tangential >= 0) ||
            throw(ArgumentError("damping ratios must be non-negative"))
        damping.tangential_mass in (:with_rotation, :pair) ||
            throw(ArgumentError("tangential_mass must be :with_rotation or :pair"))
    elseif damping isa ViscousRate
        (damping.normal >= 0 && damping.tangential >= 0) ||
            throw(ArgumentError("damping rates must be non-negative"))
    else
        damping.rate >= 0 || throw(ArgumentError("the damping rate must be non-negative"))
    end
    if getproperty(damping, :coulomb_limit) === :total
        throw(ArgumentError("coulomb_limit = :total is designed but not implemented yet: " *
                            "it needs the normal dashpot back from the algorithm (§7). " *
                            "Use the default :elastic."))
    end
    getproperty(damping, :coulomb_limit) === :elastic ||
        throw(ArgumentError("coulomb_limit must be :elastic (the only value implemented)"))
    return damping
end

function validate_drag(drag)
    drag === nothing && return drag
    drag isa StokesDrag || not_implemented("drag", drag)
    (drag.velocity >= 0 && drag.spin >= 0) ||
        throw(ArgumentError("drag rates must be non-negative"))
    drag.during in (:always, :compression) ||
        throw(ArgumentError("during must be :always or :compression"))
    return drag
end

function validate_interval(every::Integer, name)
    every > 0 || throw(ArgumentError("$name every must be a positive number of steps, " *
                                     "got $every"))
    return every
end
function validate_interval(every::Period, name)
    Dates.Millisecond(every).value > 0 ||
        throw(ArgumentError("$name every must be a positive duration, got $every"))
    return every
end

function validate_rattlers(rattlers)
    rattlers === nothing && return rattlers
    (rattlers isa ContactCount || rattlers isa TwoContact || rattlers isa ForceFloor ||
     rattlers isa Unresolved || rattlers isa Function) ||
        not_implemented("rattlers", rattlers)
    if rattlers isa ForceFloor
        rattlers.floor >= 0 || throw(ArgumentError("ForceFloor floor must be non-negative"))
    elseif rattlers isa Unresolved
        rattlers.floor isa Symbol && rattlers.floor !== :tolerance &&
            throw(ArgumentError("Unresolved floor must be :tolerance or a force"))
    end
    return rattlers
end