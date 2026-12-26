# Silbert 2010 friction sweep with the paper's tangential stiffness, k_t/k_n = 1 (lambda =
# 1). Companion to paper_figures.jl: the same packing settings, but five seeds per point, 3D
# at N = 1024 (Silbert's system size) and the no-friction anchors at every pressure, so the
# comparison is like for like. The default CundallStrack uses the matched ratio 1/(1 + m
# R^2/I) (1/3 in 2D, 2/7 in 3D), which the paper does not use.
#
#   julia --project=. benchmarks/paper_figures_lambda1.jl [output.csv] [shard/nshard]
#
# The default output is benchmarks/paper_figures/paper_benchmarks_lambda1.csv. The runs
# split across shards so several processes can share the work: each shard writes its own
# file (the header is written once per file), and the files are concatenated afterward.

using SoftPack

const OUTPUT_PATH = length(ARGS) >= 1 ? ARGS[1] :
                    joinpath(@__DIR__, "paper_figures", "paper_benchmarks_lambda1.csv")
const INDEX_SHARD, SHARDS_NUMBER = length(ARGS) >= 2 ? parse.(Int, split(ARGS[2], "/")) :
                                   (0, 1)
const CSV_HEADER =
    "benchmark,dimension,law_contact,coefficient_friction,particles_number,seed," *
    "pressure_target,fraction_packing,contacts_number_per_particle,rattlers_number," *
    "steps_number,converged,seconds"

function load_finished_runs(path)
    finished_runs = Set{String}()
    isfile(path) || return finished_runs
    for (index_line, csv_line) in enumerate(eachline(path))
        index_line == 1 && continue
        isempty(strip(csv_line)) && continue
        push!(finished_runs, join(split(csv_line, ',')[1:7], ','))
    end
    return finished_runs
end

function append_finished_run!(path, finished_runs, csv_row)
    run_key = join(csv_row[1:7], ',')
    run_key in finished_runs && return
    open(path, "a") do io
        println(io, join(csv_row, ','))
        flush(io)
    end
    push!(finished_runs, run_key)
end

isdir(dirname(OUTPUT_PATH)) || mkpath(dirname(OUTPUT_PATH))
if !isfile(OUTPUT_PATH)
    open(OUTPUT_PATH, "w") do io
        println(io, CSV_HEADER)
    end
end
finished_runs = load_finished_runs(OUTPUT_PATH)

function run_benchmark(; benchmark::String, dimension::Int, coefficient_friction,
                       particles_number::Int, seed::Int, pressure_target::Float64)
    run_key = join([benchmark, string(dimension), "Hookean",
                    coefficient_friction === nothing ? "none" :
                    string(coefficient_friction),
                    string(particles_number), string(seed), string(pressure_target)],
                   ",")
    run_key in finished_runs && return
    options = Dict{Symbol,Any}(
        :dimension => dimension,
        :particles_number => particles_number,
        :law_contact => Hookean(),
        :target => Pressure(pressure_target),
        :seed => seed,
    )
    # Silbert's 3D system is monodisperse; the 2D system is the 1:1.4 bidisperse mixture.
    dimension == 3 && (options[:particles_size_distribution] = Monodisperse())
    coefficient_friction !== nothing &&
        (options[:friction_model] = CundallStrack(
            coefficient_friction = coefficient_friction, ratio_stiffness = 1.0))
    time_started = time()
    packing = pack(; options...)
    seconds_elapsed = time() - time_started
    csv_row = [benchmark, string(dimension), "Hookean",
               coefficient_friction === nothing ? "none" : string(coefficient_friction),
               string(particles_number), string(seed), string(pressure_target),
               string(packing.fraction_packing),
               string(packing.contacts_number_per_particle),
               string(count(packing.is_rattler)), string(packing.steps_number),
               string(packing.converged), string(round(seconds_elapsed, digits = 2))]
    append_finished_run!(OUTPUT_PATH, finished_runs, csv_row)
    println(join(csv_row, ','), "  (", round(seconds_elapsed, digits = 1), " s)")
    flush(stdout)
end

# The task list is fixed, so every shard sees the same numbering.
const PRESSURES = (1e-4, 3e-4, 1e-3, 3e-3)
const COEFFICIENTS_FRICTION = (0.01, 0.1, 0.2, 0.5, 1.0)
tasks = Tuple{Int,Any,Int,Float64}[]
for dimension in (2, 3), seed in 1:5, pressure_target in PRESSURES
    push!(tasks, (dimension, nothing, seed, pressure_target))
    for coefficient_friction in COEFFICIENTS_FRICTION
        push!(tasks, (dimension, coefficient_friction, seed, pressure_target))
    end
end

for (index_task, (dimension, coefficient_friction, seed, pressure_target)) in enumerate(
    tasks)
    (index_task - 1) % SHARDS_NUMBER == INDEX_SHARD || continue
    if coefficient_friction === nothing
        run_benchmark(; benchmark = "anchor_l1", dimension, coefficient_friction = nothing,
                      particles_number = 1024, seed, pressure_target)
    else
        run_benchmark(; benchmark = "silbert_l1", dimension, coefficient_friction,
                      particles_number = 1024, seed, pressure_target)
    end
end

println("done: ", OUTPUT_PATH, " shard ", INDEX_SHARD, "/", SHARDS_NUMBER)
