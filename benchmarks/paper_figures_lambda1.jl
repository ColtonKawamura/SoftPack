# Silbert 2010 friction sweep with the paper's tangential stiffness, k_t/k_n = 1 (lambda = 1).
# Companion to paper_figures.jl: the same packing settings, but five seeds per point, 3D at
# N = 1024 (Silbert's system size) and the no-friction anchors at every pressure, so the
# comparison is like for like. The default CundallStrack uses the matched ratio
# 1/(1 + m R^2/I) (1/3 in 2D, 2/7 in 3D), which the paper does not use.
#
#   julia --project=. benchmarks/paper_figures_lambda1.jl [output.csv] [shard/nshard]
#
# The default output is benchmarks/paper_figures/paper_benchmarks_lambda1.csv. The runs split
# across shards so several processes can share the work: each shard writes its own file (the
# header is written once per file), and the files are concatenated afterward.

using SoftPack

const OUT = length(ARGS) >= 1 ? ARGS[1] :
            joinpath(@__DIR__, "paper_figures", "paper_benchmarks_lambda1.csv")
const SHARD, NSHARD = length(ARGS) >= 2 ? parse.(Int, split(ARGS[2], "/")) : (0, 1)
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

function run_one(; benchmark::String, dimension::Int, mu, N::Int, seed::Int, P::Float64)
    key = join([benchmark, string(dimension), "Hookean",
                mu === nothing ? "none" : string(mu), string(N), string(seed), string(P)], ",")
    key in done && return
    kw = Dict{Symbol,Any}(
        :dimension => dimension,
        :particles_count => N,
        :contact => Hookean(),
        :target => Pressure(P),
        :seed => seed,
    )
    # Silbert's 3D system is monodisperse; the 2D system is the 1:1.4 bidisperse mixture.
    dimension == 3 && (kw[:particles_size_distribution] = Monodisperse())
    mu !== nothing && (kw[:friction] = CundallStrack(friction_coefficient = mu, stiffness_ratio = 1.0))
    t = time()
    p = pack(; kw...)
    elapsed = time() - t
    row = [benchmark, string(dimension), "Hookean", mu === nothing ? "none" : string(mu),
           string(N), string(seed), string(P), string(p.packing_fraction),
           string(p.contact_number), string(count(p.rattlers)), string(p.steps),
           string(p.converged), string(round(elapsed, digits = 2))]
    emit!(OUT, done, row)
    println(join(row, ','), "  (", round(elapsed, digits = 1), " s)")
    flush(stdout)
end

# The task list is fixed, so every shard sees the same numbering.
const PRESSURES = (1e-4, 3e-4, 1e-3, 3e-3)
const MUS = (0.01, 0.1, 0.2, 0.5, 1.0)
tasks = Tuple{Int,Any,Int,Float64}[]
for dimension in (2, 3), seed in 1:5, P in PRESSURES
    push!(tasks, (dimension, nothing, seed, P))
    for mu in MUS
        push!(tasks, (dimension, mu, seed, P))
    end
end

for (i, (dimension, mu, seed, P)) in enumerate(tasks)
    (i - 1) % NSHARD == SHARD || continue
    if mu === nothing
        run_one(; benchmark = "anchor_l1", dimension, mu = nothing, N = 1024, seed, P)
    else
        run_one(; benchmark = "silbert_l1", dimension, mu, N = 1024, seed, P)
    end
end

println("done: ", OUT, " shard ", SHARD, "/", NSHARD)
