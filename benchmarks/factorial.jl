# Full-factorial sweep of every legal combination of the pack() settings.
#
# Usage: julia --project=. benchmarks/factorial.jl [block ...]
# Blocks: physics algorithm convergence protocol timestep targets recording restart
#         sizes small stiffness friction determinism all
#
# Each block is a complete Cartesian product of its axes, at a small packing
# (N = 32 in 2D, 64 in 3D) and a loose stopping rule that finishes in seconds.
# The point is to exercise interactions, not to produce production packings.
#
# One CSV row per attempt, appended as soon as the attempt ends:
#   block,id,name,status,detail,seconds,phi,z,pressure,residual,steps,converged,stop_reason
# status: ok, nonconverged, invalid, error, refused, unexpected-ok.
# "invalid" means pack() returned a value that breaks a physical or internal
# consistency check; "error" means it threw when it should not have.

using SoftPack, Printf, Logging, Random, TOML

Logging.disable_logging(Logging.Warn)

const DIR = @__DIR__
const OUT = get(ENV, "FACTORIAL_CSV", joinpath(DIR, "factorial.csv"))
const FAILURES = String[]
const REFUSALS = String[]
const ROWS = Ref(0)

# Structural equality for the settings round-trip; functions are not serializable.
function same_setting(a, b)
    typeof(a) === typeof(b) || return false
    (a === nothing || a isa Number || a isa String || a isa Symbol || a isa Bool) &&
        return a == b
    a isa AbstractVector && return length(a) == length(b) &&
        all(same_setting(a[i], b[i]) for i in eachindex(a))
    return all(same_setting(getfield(a, f), getfield(b, f))
               for f in fieldnames(typeof(a)))
end

if !isfile(OUT)
    open(io -> println(io, "block,id,name,status,detail,seconds,phi,z,pressure,residual,steps,converged,stop_reason"),
         OUT, "w")
end

function write_row(block, id, name, status, detail, seconds; p = nothing)
    if p === nothing
        extra = ",,,,,"
    else
        extra = @sprintf("%.8g,%.8g,%.8g,%.3g,%d,%s,%s",
                         p.packing_fraction, p.contact_number, p.pressure,
                         p.force_residual, p.steps, p.converged, p.stop_reason)
    end
    line = join((block, string(id), replace(name, "," => ";"), status,
                 replace(detail, "," => ";"), @sprintf("%.2f", seconds), extra), ",")
    open(io -> println(io, line), OUT, "a")
    ROWS[] += 1
    return nothing
end

"""
    sanity(p, options, expected_count) -> Vector{String}

Every check a returned packing must pass. Empty means clean.
"""
function sanity(p, options, expected_count)
    issues = String[]
    all(isfinite, p.positions) || push!(issues, "non-finite positions")
    all(isfinite, p.forces) || push!(issues, "non-finite forces")
    all(isfinite, p.torques) || push!(issues, "non-finite torques")
    all(isfinite, p.diameters) || push!(issues, "non-finite diameters")
    all(isfinite, p.masses) || push!(issues, "non-finite masses")
    all(>(0), p.diameters) || push!(issues, "non-positive diameter")
    all(>(0), p.masses) || push!(issues, "non-positive mass")
    isfinite(p.pressure) || push!(issues, "non-finite pressure")
    isfinite(p.packing_fraction) || push!(issues, "non-finite packing fraction")
    isfinite(p.contact_number) || push!(issues, "non-finite contact number")
    isfinite(p.box_side) && p.box_side > 0 || push!(issues, "bad box side")
    isfinite(p.strain_step_final) && p.strain_step_final > 0 ||
        push!(issues, "bad final strain step")
    isfinite(p.timestep_start) && p.timestep_start > 0 || push!(issues, "bad start step")
    isfinite(p.diameter_reference) && p.diameter_reference > 0 ||
        push!(issues, "bad diameter reference")
    isfinite(p.diameter_mean) && p.diameter_mean > 0 || push!(issues, "bad diameter mean")
    isfinite(p.mass_reference) && p.mass_reference > 0 || push!(issues, "bad mass reference")
    (isfinite(p.force_residual) || isempty(p.contacts.first)) ||
        push!(issues, "non-finite force residual with contacts")
    if isfinite(p.packing_fraction) && !(0 < p.packing_fraction < 1.5)
        push!(issues, "packing fraction $(p.packing_fraction)")
    end
    if isfinite(p.pressure) && p.pressure < 0
        push!(issues, "negative pressure")
    end
    p.steps >= 0 || push!(issues, "negative steps")
    # On a restart, steps_max is a new budget counted from the restart (design §6),
    # so the absolute step count may exceed it.
    haskey(options, :restart_packing) ||
        (p.steps <= p.settings.steps_max || push!(issues, "steps above steps_max"))
    p.contact_number >= 0 || push!(issues, "negative contact number")
    length(p.diameters) == expected_count ||
        push!(issues, "expected $expected_count particles, got $(length(p.diameters))")
    size(p.positions, 2) == expected_count ||
        push!(issues, "positions have $(size(p.positions, 2)) columns")
    size(p.forces, 2) == expected_count ||
        push!(issues, "forces have $(size(p.forces, 2)) columns")
    size(p.torques, 2) == expected_count ||
        push!(issues, "torques have $(size(p.torques, 2)) columns")
    D = p.settings.dimension
    size(p.positions, 1) == D || push!(issues, "positions have $(size(p.positions, 1)) rows")
    size(p.forces, 1) == D || push!(issues, "forces have $(size(p.forces, 1)) rows")
    size(p.torques, 1) == SoftPack.rotation_ndims(p) ||
        push!(issues, "torques have $(size(p.torques, 1)) rows")
    # packing fraction must agree with the geometry it reports
    volume = D == 2 ? sum(pi * d^2 / 4 for d in p.diameters) :
                      sum(pi * d^3 / 6 for d in p.diameters)
    phi = volume / p.box_side^D
    if isfinite(phi) && isfinite(p.packing_fraction) &&
       abs(phi - p.packing_fraction) > 1e-10 * max(1.0, abs(phi))
        push!(issues, "packing fraction $(p.packing_fraction) != volume/box $(phi)")
    end
    # a converged run must satisfy its own pressure band
    target = p.settings.target.value
    band = p.settings.pressure_tolerance * target
    if p.converged && abs(p.pressure - target) > band * (1 + 1e-9)
        push!(issues, "converged but P = $(p.pressure) outside the band")
    end
    p.seed == p.settings.seed || push!(issues, "seed not echoed")
    p.julia_version == string(VERSION) || push!(issues, "Julia version not echoed")
    occursin("StableRNGs", p.random_number_generator) ||
        push!(issues, "RNG provenance missing")
    isempty(p.softpack_commit) && push!(issues, "empty SoftPack commit")
    return issues
end

function expected_particles(options, p)
    haskey(options, :particles_diameters) &&
        options.particles_diameters !== nothing &&
        return length(options.particles_diameters)
    haskey(options, :particles_count) && return options.particles_count
    return length(p.diameters)
end

function attempt(block, id, name, options; expect_refusal::Bool = false)
    t = time()
    status, detail, packing = "ok", "", nothing
    try
        packing = pack(; options...)
        issues = sanity(packing, options, expected_particles(options, packing))
        if !isempty(issues)
            status, detail = "invalid", join(issues, "; ")
            push!(FAILURES, "$block | $name | $detail")
        elseif !packing.converged
            status = "nonconverged"
            detail = @sprintf("stop=%s P=%.3g steps=%d", packing.stop_reason,
                              packing.pressure, packing.steps)
        end
        if expect_refusal
            status, detail = "unexpected-ok", @sprintf("phi=%.4f z=%.4f",
                                                       packing.packing_fraction,
                                                       packing.contact_number)
            push!(FAILURES, "$block | $name | unexpected success")
        end
    catch e
        message = replace(sprint(showerror, e), "\n" => " ")
        message = message[1:min(end, 240)]
        if expect_refusal && (e isa SoftPack.PackingError || e isa ArgumentError)
            status, detail = "refused", message
        elseif e isa ArgumentError && (occursin("nearest-image rule", message) ||
                                       occursin("could not place particle", message))
            # geometric limits of a tiny box, not a code failure: the message names
            # the remedy (more particles or a lower initial packing fraction)
            status, detail = "refused", message
            push!(REFUSALS, "$block | $name | $message")
        else
            status, detail = "error", message
            push!(FAILURES, "$block | $name | $message")
        end
    end
    seconds = time() - t
    write_row(block, id, name, status, detail, seconds; p = packing)
    ROWS[] % 100 == 0 && (println("  ... ", ROWS[], " attempts"); flush(stdout))
    if status in ("error", "invalid", "unexpected-ok")
        println("  FAIL ", block, " / ", name, ": ", status, " ", detail)
        flush(stdout)
    end
    return status
end

const BASE = (target = Pressure(1e-3), convergence = RelativeForce(tolerance = 1e-3),
              pressure_tolerance = 0.05, steps_max = 60_000, failure_action = :warn)

opts(; extra...) = (; BASE..., extra...)
count_for(D) = D == 2 ? 32 : 64

# --- block: physics ---------------------------------------------------------
function block_physics()
    println("== physics: dimension x size rule x contact/friction x mass x boundary ==")
    id = 0
    friction_pairs = [
        ("frictionless", Hookean(), nothing),
        ("Hookean-CS-matched", Hookean(), CundallStrack(friction_coefficient = 0.5)),
        ("Hookean-CS-ratio0.5", Hookean(), CundallStrack(friction_coefficient = 0.5,
                                                         stiffness_ratio = 0.5)),
        ("Hertzian-frictionless", Hertzian(), nothing),
        ("Hertzian-CS-matched", Hertzian(), CundallStrack(friction_coefficient = 0.5)),
        ("Hertzian-CS-ratio0.5", Hertzian(), CundallStrack(friction_coefficient = 0.5,
                                                           stiffness_ratio = 0.5)),
        ("Hertzian-Mindlin", Hertzian(), Mindlin(friction_coefficient = 0.5)),
    ]
    for D in (2, 3), size_rule in (("bidisperse", Bidisperse()),
                                   ("polydisperse", UniformPolydisperse()),
                                   ("monodisperse", Monodisperse()),
                                   ("custom", nothing)),
        (fname, contact, friction) in friction_pairs,
        mass in (("EqualMass", EqualMass()), ("Density", Density())),
        boundary in (("Periodic", Periodic()), ("Walls", Walls()),
                     ("Walls-no-friction", Walls(friction = false)))
        id += 1
        extra = Dict{Symbol,Any}(:dimension => D, :particles_count => count_for(D),
                                 :contact => contact, :friction => friction,
                                 :mass => mass[2], :boundary => boundary[2])
        if size_rule[1] == "custom"
            n = count_for(D)
            extra[:particles_diameters] = [isodd(i) ? 1.0 : 1.4 for i in 1:n]
        else
            extra[:particles_size_distribution] = size_rule[2]
        end
        name = "D$D|$(size_rule[1])|$fname|$(mass[1])|$(boundary[1])"
        attempt("physics", id, name, opts(; extra...))
    end
end

# --- block: algorithm -------------------------------------------------------
function block_algorithm()
    println("== algorithm: algorithm x damping x drag x friction x D x boundary ==")
    id = 0
    algos = [("FIRE", :fire), ("DD-centered", :centered_velocity_verlet),
             ("DD-lagged", :lagged_velocity_verlet), ("DD-euler", :semi_implicit_euler)]
    dampings = [("none", nothing), ("ContactDamping", ContactDamping()),
                ("ViscousRate", ViscousRate()),
                ("RelativeVelocityDamping", RelativeVelocityDamping())]
    drags = [("none", nothing),
             ("Stokes-always", StokesDrag(velocity = 1.0, during = :always)),
             ("Stokes-compression", StokesDrag(velocity = 1.0, during = :compression))]
    for (aname, kind) in algos, (dname, damping) in dampings, (gname, drag) in drags,
        friction in (("off", nothing), ("on", CundallStrack(friction_coefficient = 0.5))),
        D in (2, 3), boundary in (("Periodic", Periodic()), ("Walls", Walls()))
        id += 1
        algorithm = kind === :fire ? FIRE(damping = damping, drag = drag) :
            DampedDynamics(integrator = kind, damping = damping, drag = drag)
        name = "$aname|damping=$dname|drag=$gname|friction=$(friction[1])|D$D|$(boundary[1])"
        attempt("algorithm", id, name,
                opts(dimension = D, particles_count = count_for(D),
                     algorithm = algorithm, friction = friction[2],
                     boundary = boundary[2],
                     convergence = RelativeForce(tolerance = 1e-2),
                     steps_max = 20_000))
    end
end

# --- block: convergence x rattlers x algorithm ------------------------------
function block_convergence()
    println("== convergence: convergence x rattlers x algorithm x friction x D x boundary ==")
    id = 0
    tests = [("RelativeForce", RelativeForce(tolerance = 1e-2)),
             ("Leiden", LeidenAcceleration(tolerance = 1e-8)),
             ("KineticEnergy", KineticEnergy(tolerance = 1e-6)),
             ("RestartTest", RestartTest()),
             ("custom", state -> state.step >= 5000)]
    rules = [("ContactCount", ContactCount()),
             ("ContactCount-no-cone", ContactCount(cone_test = false)),
             ("TwoContact", TwoContact()),
             ("ForceFloor", ForceFloor(floor = 1e-3)),
             ("Unresolved", Unresolved(floor = 1e-6)),
             ("nothing", nothing),
             ("custom", pk -> falses(length(pk.diameters)))]
    algos = [("FIRE", FIRE()), ("DD-centered", DampedDynamics()),
             ("DD-lagged", DampedDynamics(integrator = :lagged_velocity_verlet)),
             ("DD-euler", DampedDynamics(integrator = :semi_implicit_euler))]
    for (tname, test) in tests, (rname, rule) in rules, (aname, algorithm) in algos,
        friction in (("off", nothing), ("on", CundallStrack(friction_coefficient = 0.5))),
        D in (2, 3), boundary in (("Periodic", Periodic()), ("Walls", Walls()))
        id += 1
        name = "$tname|$rname|$aname|friction=$(friction[1])|D$D|$(boundary[1])"
        attempt("convergence", id, name,
                opts(dimension = D, particles_count = count_for(D),
                     convergence = test, rattlers = rule, algorithm = algorithm,
                     friction = friction[2], boundary = boundary[2],
                     steps_max = 20_000))
    end
end

# --- block: protocol --------------------------------------------------------
function block_protocol()
    println("== protocol: initial fraction x strain step x D x boundary ==")
    id = 0
    for fraction in (0.05, 0.15, 0.25, 0.30), strain in (1e-3, 5e-3, 1e-2, 5e-2),
        D in (2, 3), boundary in (("Periodic", Periodic()), ("Walls", Walls()))
        id += 1
        name = "phi0=$fraction|strain=$strain|D$D|$(boundary[1])"
        attempt("protocol", id, name,
                opts(dimension = D, particles_count = count_for(D),
                     initial_state = Dilute(packing_fraction = fraction),
                     protocol = IsotropicCompression(strain_step = strain),
                     boundary = boundary[2]))
    end
end

# --- block: timestep --------------------------------------------------------
function block_timestep()
    println("== timestep: rule x friction x D x boundary ==")
    id = 0
    rules = [("CollisionTime-1/20", CollisionTime(fraction = 1 / 20)),
             ("CollisionTime-1/50", CollisionTime(fraction = 1 / 50)),
             ("CollisionTime-1/100", CollisionTime(fraction = 1 / 100)),
             ("CollisionTime-1/200", CollisionTime(fraction = 1 / 200)),
             ("fixed-1e-3", 1e-3), ("fixed-1e-2", 1e-2), ("fixed-1e-1", 1e-1)]
    for (rname, rule) in rules,
        friction in (("off", nothing), ("on", CundallStrack(friction_coefficient = 0.5))),
        D in (2, 3), boundary in (("Periodic", Periodic()), ("Walls", Walls()))
        id += 1
        name = "$rname|friction=$(friction[1])|D$D|$(boundary[1])"
        attempt("timestep", id, name,
                opts(dimension = D, particles_count = count_for(D), timestep = rule,
                     friction = friction[2], boundary = boundary[2],
                     steps_max = 20_000))
    end
end

# --- block: targets ---------------------------------------------------------
function block_targets()
    println("== targets: target pressure x band x tolerance x D ==")
    id = 0
    for target in (1e-2, 1e-3, 1e-4, 1e-5), band in (1e-1, 1e-2, 1e-4),
        tolerance in (1e-3, 1e-5), D in (2, 3)
        id += 1
        name = "P=$target|band=$band|tol=$tolerance|D$D"
        attempt("targets", id, name,
                opts(dimension = D, particles_count = count_for(D),
                     target = Pressure(target), pressure_tolerance = band,
                     convergence = RelativeForce(tolerance = tolerance),
                     steps_max = 200_000))
    end
end

# --- block: recording and output -------------------------------------------
function block_recording()
    println("== recording: mode x boundary x friction x D ==")
    id = 0
    mktempdir() do directory
        for mode in ("snapshots", "restart", "movie", "all-three"),
            boundary in (("Periodic", Periodic()), ("Walls", Walls())),
            friction in (("off", nothing), ("on", CundallStrack(friction_coefficient = 0.5))),
            D in (2, 3)
            id += 1
            extra = Dict{Symbol,Any}()
            restart_path = joinpath(directory, "restart-$(id).h5")
            movie_path = joinpath(directory, "movie-$(id).mp4")
            mode in ("snapshots", "all-three") &&
                (extra[:snapshots] = Snapshots(every = 2000))
            mode in ("restart", "all-three") &&
                (extra[:restart_file] = RestartFile(restart_path; every = 2000))
            mode in ("movie", "all-three") &&
                (extra[:movie] = Movie(movie_path; every = 4000, size = 160))
            name = "$mode|$(boundary[1])|friction=$(friction[1])|D$D"
            status = attempt("recording", id, name,
                             opts(dimension = D, particles_count = count_for(D),
                                  boundary = boundary[2], friction = friction[2],
                                  steps_max = 60_000; extra...))
            if status == "ok" && mode in ("restart", "all-three") && isfile(restart_path)
                attempt("recording", id, "continue|$mode|$(boundary[1])|friction=$(friction[1])|D$D",
                        (restart_packing = restart_path, steps_max = 20_000))
            end
            mode in ("movie", "all-three") && status == "ok" && !isfile(movie_path) &&
                push!(FAILURES, "recording | $name | movie file missing")
        end
        # write_packing matrix on one small packing
        base = pack(; opts(particles_count = 32)...)
        n = 0
        for format in (:hdf5, :csv),
            compression in (nothing, :gzip, (:gzip, 1), (:gzip, 9)),
            rattlers_file in (false, true)
            format === :csv && compression !== nothing && continue
            n += 1
            path = joinpath(directory, "out$(n).$(format === :csv ? "csv" : "h5")")
            name = "write|$format|compression=$compression|rattlers=$rattlers_file"
            t = time()
            status, detail = "ok", ""
            try
                write_packing(path, base; format = format, compression = compression,
                              rattlers_file = rattlers_file, overwrite = true)
                if format === :hdf5 && rattlers_file
                    isfile(SoftPack.second_path(path)) ||
                        error("the rattlers file was not written")
                end
                overwrite_path = joinpath(directory, "overwrite$(n).$(format === :csv ? "csv" : "h5")")
                write_packing(overwrite_path, base; format = format,
                              compression = compression, rattlers_file = rattlers_file)
                write_packing(overwrite_path, base; format = format,
                              compression = compression, rattlers_file = rattlers_file,
                              overwrite = true)
            catch e
                status = "error"
                detail = replace(sprint(showerror, e), "\n" => " ")[1:min(end, 240)]
                push!(FAILURES, "recording | $name | $detail")
            end
            write_row("recording", id + n, name, status, detail, time() - t)
        end
    end
end

# --- block: restart round trips -------------------------------------------
function block_restart()
    println("== restart: source x D x boundary x friction x algorithm ==")
    id = 0
    mktempdir() do directory
        for source in ("mid-run", "final-h5"),
            D in (2, 3),
            boundary in (("Periodic", Periodic()), ("Walls", Walls())),
            friction in (("off", nothing), ("on", CundallStrack(friction_coefficient = 0.5))),
            algorithm in (("FIRE", FIRE()), ("DD", DampedDynamics()))
            source == "final-h5" && algorithm[1] == "DD" && continue
            id += 1
            path = joinpath(directory, "source-$(id).h5")
            base = opts(dimension = D, particles_count = count_for(D),
                        boundary = boundary[2], friction = friction[2])
            name = "$source|D$D|$(boundary[1])|friction=$(friction[1])|$(algorithm[1])"
            if source == "mid-run"
                status = attempt("restart", id, "first|$name",
                                 opts(; base..., algorithm = algorithm[2],
                                      restart_file = RestartFile(path; every = 50),
                                      steps_max = 300))
                isfile(path) || push!(FAILURES, "restart | $name | no restart file")
            else
                status = attempt("restart", id, "first|$name",
                                 opts(; base..., algorithm = algorithm[2],
                                      convergence = RelativeForce(tolerance = 1e-2),
                                      steps_max = 20_000))
                if status == "ok"
                    p = pack(; opts(; base..., algorithm = algorithm[2],
                                    convergence = RelativeForce(tolerance = 1e-2))...)
                    write_packing(path, p; overwrite = true)
                else
                    push!(FAILURES, "restart | $name | first run $status")
                end
            end
            if isfile(path)
                attempt("restart", id, "continue|$name",
                        (restart_packing = path, steps_max = 20_000))
            end
        end
    end
end

# --- block: size rules ------------------------------------------------------
function block_sizes()
    println("== sizes: distribution parameters x D ==")
    id = 0
    for D in (2, 3), ratio in (1.0, 1.4, 2.0, 5.0), fraction in (0.0, 0.25, 0.5, 1.0)
        id += 1
        name = "bidisperse|ratio=$ratio|fraction=$fraction|D$D"
        attempt("sizes", id, name,
                opts(dimension = D, particles_count = count_for(D),
                     particles_size_distribution = Bidisperse(diameter_ratio = ratio,
                                                               fraction_small = fraction)))
    end
    for D in (2, 3), spread in (0.0, 0.2, 0.5, 0.9), mean in (0.5, 1.0, 2.0)
        id += 1
        name = "polydisperse|spread=$spread|mean=$mean|D$D"
        attempt("sizes", id, name,
                opts(dimension = D, particles_count = count_for(D),
                     particles_size_distribution = UniformPolydisperse(diameter_mean = mean,
                                                                       spread = spread)))
    end
    for D in (2, 3), diameter in (0.5, 1.0, 2.0)
        id += 1
        name = "monodisperse|diameter=$diameter|D$D"
        attempt("sizes", id, name,
                opts(dimension = D, particles_count = count_for(D),
                     particles_size_distribution = Monodisperse(diameter = diameter)))
    end
    for D in (2, 3)
        n = count_for(D)
        patterns = [("ones", ones(n)),
                    ("alternating", [isodd(i) ? 1.0 : 1.4 for i in 1:n]),
                    ("half-small", [i <= n ÷ 2 ? 0.5 : 1.0 for i in 1:n]),
                    ("one-large", [1.4; fill(1.0, n - 1)])]
        for (pname, diameters) in patterns
            id += 1
            name = "custom-$pname|D$D"
            attempt("sizes", id, name,
                    opts(dimension = D, particles_count = n,
                         particles_diameters = diameters))
        end
    end
end

# --- block: small systems and seeds ---------------------------------------
function block_small()
    println("== small: N x D x boundary x friction, and seeds x D x boundary ==")
    id = 0
    for N in (2, 3, 4, 8, 16, 32), D in (2, 3),
        boundary in (("Periodic", Periodic()), ("Walls", Walls())),
        friction in (("off", nothing), ("on", CundallStrack(friction_coefficient = 0.5)))
        id += 1
        name = "N$N|D$D|$(boundary[1])|friction=$(friction[1])"
        # periodic boxes with N <= 4 are a documented refusal (nearest-image guard);
        # the default dilute fraction is also too dense for a two-sphere wall box.
        expect = boundary[1] == "Periodic" && N <= 4
        attempt("small", id, name,
                opts(dimension = D, particles_count = N, boundary = boundary[2],
                     friction = friction[2],
                     initial_state = Dilute(packing_fraction = N <= 4 ? 0.15 : 0.25),
                     steps_max = 60_000);
                expect_refusal = expect)
    end
    for seed in (0, 1, 2, 7, 2^31 - 1), D in (2, 3),
        boundary in (("Periodic", Periodic()), ("Walls", Walls()))
        id += 1
        name = "seed$seed|D$D|$(boundary[1])"
        attempt("small", id, name,
                opts(dimension = D, particles_count = count_for(D), seed = seed,
                     boundary = boundary[2]))
    end
    # particles_count is ignored when an explicit diameter list is given
    for D in (2, 3), boundary in (("Periodic", Periodic()), ("Walls", Walls()))
        id += 1
        n = count_for(D)
        name = "diameters-count-mismatch|D$D|$(boundary[1])"
        attempt("small", id, name,
                opts(dimension = D, particles_count = 2n,
                     particles_diameters = [isodd(i) ? 1.0 : 1.4 for i in 1:n],
                     boundary = boundary[2]))
    end
end

# --- block: stiffness and friction parameters -----------------------------
function block_stiffness()
    println("== stiffness: law x stiffness x D x friction ==")
    id = 0
    for law in (("Hookean", Hookean), ("Hertzian", Hertzian)), stiffness in (1e-2, 1.0, 1e2),
        D in (2, 3), friction in (("off", nothing), ("on", CundallStrack(friction_coefficient = 0.5)))
        id += 1
        name = "$(law[1])|k=$stiffness|D$D|friction=$(friction[1])"
        attempt("stiffness", id, name,
                opts(dimension = D, particles_count = count_for(D),
                     contact = law[2](stiffness = stiffness), friction = friction[2]))
    end
end

function block_friction()
    println("== friction: contact x model x coefficient x D ==")
    id = 0
    models = [("CS-matched", :matched), ("CS-ratio0.5", 0.5), ("Mindlin", :mindlin)]
    for contact in (("Hookean", Hookean()), ("Hertzian", Hertzian())),
        (mname, model) in models, mu in (0.0, 0.1, 0.5, 1.0), D in (2, 3)
        model === :mindlin && contact[1] == "Hookean" && continue
        id += 1
        friction = model === :mindlin ? Mindlin(friction_coefficient = mu) :
            CundallStrack(friction_coefficient = mu, stiffness_ratio = model)
        name = "$(contact[1])|$mname|mu=$mu|D$D"
        attempt("friction", id, name,
                opts(dimension = D, particles_count = count_for(D),
                     contact = contact[2], friction = friction))
    end
end

# --- block: determinism -----------------------------------------------------
function block_determinism()
    println("== determinism: every reported setting must reproduce bit for bit ==")
    cases = [
        ("default D2", opts()),
        ("default D3", opts(dimension = 3, particles_count = 64)),
        ("walls friction", opts(boundary = Walls(), friction = CundallStrack(friction_coefficient = 0.5))),
        ("Hertzian Mindlin", opts(contact = Hertzian(), friction = Mindlin(friction_coefficient = 0.5))),
        ("DD drag", opts(algorithm = DampedDynamics(drag = StokesDrag(velocity = 1.0)))),
        ("polydisperse", opts(particles_size_distribution = UniformPolydisperse(spread = 0.5))),
        ("Density 3D", opts(dimension = 3, particles_count = 64, mass = Density())),
        ("custom diameters", opts(particles_diameters = [isodd(i) ? 1.0 : 1.4 for i in 1:32])),
        ("seed 7", opts(seed = 7)),
        ("Leiden", opts(convergence = LeidenAcceleration(tolerance = 1e-10))),
    ]
    for (i, (name, case)) in enumerate(cases)
        t = time()
        status, detail = "ok", ""
        try
            a = pack(; case...)
            b = pack(; case...)
            isequal(a.positions, b.positions) || error("positions differ between runs")
            isequal(a.forces, b.forces) || error("forces differ between runs")
            isequal(a.pressure, b.pressure) || error("pressure differs between runs")
            isequal(a.packing_fraction, b.packing_fraction) ||
                error("packing fraction differs between runs")
            isequal(a.contact_number, b.contact_number) ||
                error("contact number differs between runs")
            isequal(a.rattlers, b.rattlers) || error("rattlers differ between runs")
            isequal(a.steps, b.steps) || error("step count differs between runs")
        catch e
            status = "invalid"
            detail = replace(sprint(showerror, e), "\n" => " ")[1:min(end, 240)]
            push!(FAILURES, "determinism | $name | $detail")
            println("  FAIL determinism / ", name, ": ", detail)
        end
        write_row("determinism", i, name, status, detail, time() - t)
    end
end

# --- random settings for the deep and serialization blocks ------------------
function random_packparams(rng; D = rand(rng, (2, 3)))
    n = count_for(D)
    contact = rand(rng) < 0.5 ? Hookean(stiffness = rand(rng, (0.1, 1.0, 10.0))) :
                                Hertzian(stiffness = rand(rng, (0.1, 1.0, 10.0)))
    friction = if contact isa Hertzian
        rand(rng, (nothing,
                   CundallStrack(friction_coefficient = rand(rng, (0.0, 0.1, 0.5, 1.0)),
                                 stiffness_ratio = rand(rng, (:matched, 0.5, 1.0))),
                   Mindlin(friction_coefficient = rand(rng, (0.0, 0.1, 0.5, 1.0)),
                           poisson_ratio = rand(rng, (0.0, 0.3, -0.5)))))
    else
        rand(rng, (nothing,
                   CundallStrack(friction_coefficient = rand(rng, (0.0, 0.1, 0.5, 1.0)),
                                 stiffness_ratio = rand(rng, (:matched, 0.5, 1.0)))))
    end
    size_rule = rand(rng, 1:4)
    if size_rule == 1
        distribution = Bidisperse(diameter_small = rand(rng, (0.5, 1.0, 2.0)),
                                  diameter_ratio = rand(rng, (1.0, 1.4, 2.0, 3.0)),
                                  fraction_small = rand(rng, (0.0, 0.25, 0.5, 1.0)))
        diameters = nothing
    elseif size_rule == 2
        distribution = UniformPolydisperse(diameter_mean = rand(rng, (0.5, 1.0, 2.0)),
                                           spread = rand(rng, (0.0, 0.2, 0.5, 0.9)))
        diameters = nothing
    elseif size_rule == 3
        distribution = Monodisperse(diameter = rand(rng, (0.5, 1.0, 2.0)))
        diameters = nothing
    else
        distribution = Bidisperse()
        pattern = rand(rng, 1:4)
        diameters = pattern == 1 ? ones(n) :
                    pattern == 2 ? [isodd(i) ? 1.0 : 1.4 for i in 1:n] :
                    pattern == 3 ? [i <= n ÷ 2 ? 0.5 : 1.0 for i in 1:n] :
                                   [1.4; fill(1.0, n - 1)]
    end
    mass = rand(rng, (EqualMass(mass = rand(rng, (0.1, 1.0, 10.0))),
                      Density(density = rand(rng, (0.1, 1.0, 10.0)))))
    boundary = rand(rng, (Periodic(), Walls(friction = true), Walls(friction = false)))
    convergence = rand(rng, (RelativeForce(tolerance = 1e-2),
                             LeidenAcceleration(tolerance = 1e-8),
                             KineticEnergy(tolerance = 1e-6),
                             RestartTest()))
    rattlers = rand(rng, (ContactCount(), ContactCount(cone_test = false),
                          TwoContact(), ForceFloor(floor = rand(rng, (1e-3, 1e-2))),
                          Unresolved(floor = rand(rng, (1e-5, 1e-3))), nothing))
    damping = rand(rng, (nothing,
                         ContactDamping(normal = rand(rng, (0.0, 0.5, 0.98, 1.5)),
                                        tangential = rand(rng, (0.0, 0.5, 0.98, 1.5)),
                                        tangential_mass = rand(rng, (:with_rotation, :pair)),
                                        attractive = rand(rng, (false, true))),
                         ViscousRate(normal = rand(rng, (0.0, 0.5, 1.5)),
                                     tangential = rand(rng, (0.0, 0.5, 1.5))),
                         RelativeVelocityDamping(rate = rand(rng, (0.0, 0.5, 1.5)))))
    drag = rand(rng, (nothing,
                      StokesDrag(velocity = rand(rng, (0.0, 0.5, 1.0)),
                                 spin = rand(rng, (0.0, 0.5, 1.0)),
                                 during = rand(rng, (:always, :compression)))))
    algorithm = if rand(rng) < 0.5
        FIRE(timestep_max = rand(rng, (1.0, 10.0)), timestep_min = rand(rng, (0.01, 0.02)),
             delay = rand(rng, (0, 20)), timestep_grow = rand(rng, (1.0, 1.1)),
             timestep_shrink = rand(rng, (0.25, 0.5)),
             mixing_coefficient = rand(rng, (0.05, 0.25)),
             mixing_shrink = rand(rng, (0.9, 0.99)),
             uphill_max = rand(rng, (10, 2000)),
             inertia_correction = rand(rng, (true, false)),
             delay_initial = rand(rng, (true, false)),
             displacement_max = rand(rng, (0.05, 0.1, 0.5)),
             damping = damping, drag = drag)
    else
        DampedDynamics(integrator = rand(rng, (:centered_velocity_verlet,
                                               :lagged_velocity_verlet,
                                               :semi_implicit_euler)),
                       damping = damping, drag = drag)
    end
    timestep = rand(rng) < 0.75 ?
        CollisionTime(fraction = 1 / rand(rng, (20, 50, 100, 200))) :
        rand(rng, (1e-3, 1e-2))
    snapshots = rand(rng) < 0.15 ? Snapshots(every = rand(rng, (1000, 5000))) : nothing
    movie = rand(rng) < 0.08 ?
        Movie(joinpath(mktempdir(), "factorial.mp4"); every = 5000, size = 80,
              shading = rand(rng, (:ball, :flat))) : nothing
    restart_file = rand(rng) < 0.15 ?
        RestartFile(joinpath(mktempdir(), "factorial.h5"); every = rand(rng, (1000, 5000))) : nothing
    return PackParams(
        dimension = D, particles_count = n, particles_size_distribution = distribution,
        particles_diameters = diameters, contact = contact, friction = friction,
        mass = mass, target = Pressure(rand(rng, (1e-2, 1e-3, 1e-4))),
        boundary = boundary, initial_state = Dilute(packing_fraction = rand(rng, (0.08, 0.15, 0.2, 0.25))),
        protocol = IsotropicCompression(strain_step = rand(rng, (2e-3, 1e-2, 5e-2))),
        convergence = convergence, pressure_tolerance = rand(rng, (0.02, 0.05, 0.1)),
        steps_max = 20_000, failure_action = :warn, restart_packing = nothing,
        restart_file = restart_file, algorithm = algorithm, timestep = timestep,
        rattlers = rattlers, seed = rand(rng, 0:10), snapshots = snapshots, movie = movie)
end

function options_of(p::PackParams)
    return NamedTuple{fieldnames(PackParams)}(Tuple(getfield(p, f) for f in fieldnames(PackParams)))
end

# --- block: deep random combinations --------------------------------------
function block_deep()
    println("== deep: 150 random full combinations of every axis ==")
    rng = MersenneTwister(20261128)
    for id in 1:150
        p = random_packparams(rng)
        name = "D$(p.dimension)|$(nameof(typeof(p.contact)))|friction=" *
               (p.friction === nothing ? "none" : string(nameof(typeof(p.friction)))) *
               "|$(nameof(typeof(p.mass)))|$(nameof(typeof(p.boundary)))|" *
               "$(nameof(typeof(p.algorithm)))|RelativeForce0.1|" *
               "$(p.rattlers === nothing ? "none" : string(nameof(typeof(p.rattlers))))|seed=$(p.seed)"
        # Hold convergence and step size fixed so a random sample still reaches the
        # compression, rattler and output paths; the other axes stay random.
        options = merge(options_of(p), (convergence = RelativeForce(tolerance = 0.1),
                                        timestep = CollisionTime(fraction = 1 / 50),
                                        steps_max = 30_000, snapshots = nothing,
                                        movie = nothing, restart_file = nothing))
        attempt("deep", id, name, options)
    end
end

# --- block: settings serialization matrix ---------------------------------
function block_serialization()
    println("== serialization: 250 random settings through settings_toml and back ==")
    rng = MersenneTwister(20261129)
    for id in 1:250
        t = time()
        status, detail = "ok", ""
        try
            original = random_packparams(rng)
            restored = SoftPack.params_from_dict(TOML.parse(SoftPack.settings_toml(original)))
            bad = String[]
            for field in fieldnames(PackParams)
                same_setting(getfield(original, field), getfield(restored, field)) ||
                    push!(bad, string(field))
            end
            if !isempty(bad)
                status, detail = "invalid", "fields changed: " * join(bad, ", ")
                push!(FAILURES, "serialization | $id | $detail")
                println("  FAIL serialization / ", id, ": ", detail)
            end
        catch e
            status = "error"
            detail = replace(sprint(showerror, e), "\n" => " ")[1:min(end, 240)]
            push!(FAILURES, "serialization | $id | $detail")
            println("  FAIL serialization / ", id, ": ", detail)
        end
        write_row("serialization", id, "random settings", status, detail, time() - t)
    end
end

const BLOCKS = Dict(
    "physics" => block_physics,
    "algorithm" => block_algorithm,
    "convergence" => block_convergence,
    "protocol" => block_protocol,
    "timestep" => block_timestep,
    "targets" => block_targets,
    "recording" => block_recording,
    "restart" => block_restart,
    "sizes" => block_sizes,
    "small" => block_small,
    "stiffness" => block_stiffness,
    "friction" => block_friction,
    "deep" => block_deep,
    "serialization" => block_serialization,
    "determinism" => block_determinism,
)

const ORDER = ["physics", "algorithm", "convergence", "protocol", "timestep",
               "targets", "sizes", "small", "stiffness", "friction", "deep",
               "serialization", "recording", "restart", "determinism"]

function main(args)
    requested = isempty(args) ? ["all"] : args
    if "all" in requested
        requested = ORDER
    end
    started = time()
    for name in requested
        haskey(BLOCKS, name) || error("unknown block $name; choose from $(join(ORDER, ", ")), all")
        before = ROWS[]
        t = time()
        try
            BLOCKS[name]()
        catch e
            message = replace(sprint(showerror, e), "\n" => " ")[1:min(end, 300)]
            push!(FAILURES, "harness | $name | $message")
            println("  HARNESS FAIL ", name, ": ", message)
        end
        println(@sprintf("  %s: %d attempts in %.1f s", name, ROWS[] - before, time() - t))
        flush(stdout)
    end
    println()
    println(@sprintf("attempts: %d in %.1f s", ROWS[], time() - started))
    println("failures: ", length(FAILURES))
    for f in FAILURES
        println("  ", f)
    end
    println("geometric refusals: ", length(REFUSALS))
    for r in REFUSALS
        println("  ", r)
    end
    return isempty(FAILURES) ? 0 : 1
end

exit(main(ARGS))
