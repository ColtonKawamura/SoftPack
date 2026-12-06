# Paper benchmark runs for SoftPack: O'Hern 2003 scaling and Silbert 2010 friction.
# Resumable: each finished run is appended to the CSV and skipped on a rerun.
#
#   julia --project=. benchmarks/paper_figures.jl [output.csv [shard/nshard]]
#
# The default output is benchmarks/paper_figures/paper_benchmarks.csv. The full set is
# 480 runs (about 4.5 hours of CPU on one core, all on one thread, measured with other runs
# sharing the machine for some of them); analyze.jl makes the
# figures and the tables. A shard k/n runs every n-th call of the list below, so several
# processes can share the work. Each shard needs its own output file, started as a copy
# of the main CSV so that the finished rows are skipped; the new rows are then appended.

using SoftPack

const OUT = length(ARGS) >= 1 ? ARGS[1] :
            joinpath(@__DIR__, "paper_figures", "paper_benchmarks.csv")
const SHARD, NSHARD = length(ARGS) >= 2 ? parse.(Int, split(ARGS[2], "/")) : (0, 1)
const CALLS = Ref(0)
const HEADER = "benchmark,dimension,contact,mu,N,seed,P,phi,z,rattlers,steps,converged,seconds"

function load_done(path)
    done = Set{String}()
    isfile(path) || return done
    for (i, line) in enumerate(eachline(path))
        i == 1 && continue
        isempty(strip(line)) && continue
        push!(done, join(split(line, ',')[1:7], ','))
    end
    return done
end

function emit!(path, done, row)
    key = join(row[1:7], ',')
    key in done && return
    open(path, "a") do io
        println(io, join(row, ','))
        flush(io)
    end
    push!(done, key)
end

isdir(dirname(OUT)) || mkpath(dirname(OUT))
if !isfile(OUT)
    open(OUT, "w") do io
        println(io, HEADER)
    end
end
done = load_done(OUT)

contact_name(c) = c isa Hookean ? "Hookean" : c isa Hertzian ? "Hertzian" : string(typeof(c))

function run_one(; benchmark::String, dimension::Int, contact, mu, N::Int, seed::Int, P::Float64)
    # every call is numbered, finished or not, so that every shard sees the same numbering
    CALLS[] += 1
    (CALLS[] - 1) % NSHARD == SHARD || return
    key = join([benchmark, string(dimension), contact_name(contact),
                mu === nothing ? "none" : string(mu), string(N), string(seed), string(P)], ",")
    key in done && return
    kw = Dict{Symbol,Any}(
        :dimension => dimension,
        :particles_count => N,
        :contact => contact,
        :target => Pressure(P),
        :seed => seed,
    )
    if dimension == 3 && benchmark == "silbert"
        kw[:particles_size_distribution] = Monodisperse()
    end
    if mu !== nothing
        kw[:friction] = CundallStrack(friction_coefficient = mu)
    end
    t = time()
    p = pack(; kw...)
    elapsed = time() - t
    row = [benchmark, string(dimension), contact_name(contact),
           mu === nothing ? "none" : string(mu), string(N), string(seed), string(P),
           string(p.packing_fraction), string(p.contact_number), string(count(p.rattlers)),
           string(p.steps), string(p.converged), string(round(elapsed, digits = 2))]
    emit!(OUT, done, row)
    println(join(row, ','), "  (", round(elapsed, digits = 1), " s)")
    flush(stdout)
end

# --- O'Hern 2003: pressure sweeps, 2D/3D, Hookean/Hertzian -----------------
const PRESSURES = [1e-2, 3e-3, 1e-3, 3e-4, 1e-4, 3e-5, 1e-5]

for dimension in (2, 3), contact in (Hookean(), Hertzian())
    N = dimension == 2 ? 1024 : 512
    for seed in (1, 2), P in PRESSURES
        run_one(; benchmark = "ohern", dimension, contact, mu = nothing, N, seed, P)
    end
end

# --- extra 3D seeds: the 512-sphere packing fraction scatters by ~0.005 between
# seeds, so the scaling fit needs more than two members per pressure.
for contact in (Hookean(), Hertzian()), seed in 3:8, P in (1e-2, 1e-3, 3e-4, 1e-4)
    run_one(; benchmark = "ohern", dimension = 3, contact, mu = nothing,
              N = 512, seed, P)
end

# --- Silbert 2010: friction sweep at P = 1e-4 ----------------------------
for mu in (0.01, 0.1, 0.2, 0.5, 1.0), seed in (1, 2)
    run_one(; benchmark = "silbert", dimension = 2, contact = Hookean(),
              mu, N = 1024, seed, P = 1e-4)
end
for mu in (0.01, 0.1, 0.2, 0.5, 1.0), seed in (1, 2)
    run_one(; benchmark = "silbert", dimension = 3, contact = Hookean(),
              mu, N = 512, seed, P = 1e-4)
end
# frictionless anchor for the 3D monodisperse Silbert row (2D uses the O'Hern run)
for seed in (1, 2)
    run_one(; benchmark = "silbert", dimension = 3, contact = Hookean(),
              mu = nothing, N = 512, seed, P = 1e-4)
end

# --- finite size: phi(N) at P = 1e-4, Hookean bidisperse -------------------
# The headline check: the jamming packing fraction against N, with the published
# infinite-size value as the target. Eight seeds where the runs are cheap, fewer at
# N = 2048 and 4096 where the run time grows steeply with N.
const FINITE_SIZES = [64, 128, 256, 512, 1024, 2048, 4096]
for D in (2, 3), N in FINITE_SIZES
    seeds = N <= 1024 ? (1:8) : N == 2048 ? (1:4) : (1:2)
    for seed in seeds
        run_one(; benchmark = "finiteness", dimension = D, contact = Hookean(),
                  mu = nothing, N, seed, P = 1e-4)
    end
end

# --- extra O'Hern seeds: 2D at the fit window, 3D at N = 1024 --------------
# The 3D N = 512 packing fraction scatters by 0.002-0.004 between seeds; the N = 1024
# repeats are the finite-size check on the 3D exponents, especially the Hertzian one.
for contact in (Hookean(), Hertzian()), seed in 3:4, P in PRESSURES
    run_one(; benchmark = "ohern", dimension = 2, contact, mu = nothing,
              N = 1024, seed, P)
end
for contact in (Hookean(), Hertzian()), seed in 1:3, P in PRESSURES
    run_one(; benchmark = "ohern", dimension = 3, contact, mu = nothing,
              N = 1024, seed, P)
end
# The 3D Hertzian N = 1024 packing fraction at P = 1e-4 scatters by 0.002 between seeds;
# eight seeds at the three fit-window pressures settle the exponent.
for seed in 4:8, P in (1e-4, 3e-4, 1e-3)
    run_one(; benchmark = "ohern", dimension = 3, contact = Hertzian(), mu = nothing,
              N = 1024, seed, P)
end

# --- seed balance at N = 1024 (audit round 4) -------------------------------
# Each exponent fit used three pressure points, and the seed count behind them was uneven:
# 2D had four seeds, 3D Hookean three, 3D Hertzian eight at three pressures and three at the
# rest. Every contact law now has eight seeds at every pressure, so the fits compare on equal footing.
for contact in (Hookean(), Hertzian()), seed in 5:8, P in PRESSURES
    run_one(; benchmark = "ohern", dimension = 2, contact, mu = nothing, N = 1024, seed, P)
end
for seed in 4:8, P in PRESSURES
    run_one(; benchmark = "ohern", dimension = 3, contact = Hookean(), mu = nothing,
              N = 1024, seed, P)
end
for seed in 4:8, P in (1e-5, 3e-5, 3e-3, 1e-2)
    run_one(; benchmark = "ohern", dimension = 3, contact = Hertzian(), mu = nothing,
              N = 1024, seed, P)
end

# --- Silbert 2010: pressure sweeps at each mu ------------------------------
# The paper extrapolates phi_c and z_c to P = 0; a single run at P = 1e-4 is not
# like for like. Three additional pressures per mu (four with the existing P = 1e-4)
# give the linear phi(P) and the sqrt(P) z fit.
const SILBERT_PRESSURES = [3e-4, 1e-3, 3e-3]
for D in (2, 3), mu in (0.01, 0.1, 0.2, 0.5, 1.0), seed in (1, 2), P in SILBERT_PRESSURES
    N = D == 2 ? 1024 : 512
    run_one(; benchmark = "silbert", dimension = D, contact = Hookean(),
              mu, N, seed, P)
end
# 3D monodisperse frictionless anchors at the same pressures (2D uses the O'Hern runs)
for seed in (1, 2), P in SILBERT_PRESSURES
    run_one(; benchmark = "silbert", dimension = 3, contact = Hookean(),
              mu = nothing, N = 512, seed, P)
end

println("done: ", OUT)
