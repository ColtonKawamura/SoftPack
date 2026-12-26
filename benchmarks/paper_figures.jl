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

const OUTPUT_PATH = length(ARGS) >= 1 ? ARGS[1] :
                    joinpath(@__DIR__, "paper_figures", "paper_benchmarks.csv")
const INDEX_SHARD, SHARDS_NUMBER = length(ARGS) >= 2 ? parse.(Int, split(ARGS[2], "/")) :
                                   (0, 1)
const CALLS_NUMBER = Ref(0)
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

find_law_name(law_contact) = law_contact isa Hookean ? "Hookean" :
                             law_contact isa Hertzian ? "Hertzian" :
                             string(typeof(law_contact))

function run_benchmark(; benchmark::String, dimension::Int, law_contact,
                       coefficient_friction, particles_number::Int, seed::Int,
                       pressure_target::Float64)
    # every call is numbered, finished or not, so that every shard sees the same numbering
    CALLS_NUMBER[] += 1
    (CALLS_NUMBER[] - 1) % SHARDS_NUMBER == INDEX_SHARD || return
    run_key = join([benchmark, string(dimension), find_law_name(law_contact),
                    coefficient_friction === nothing ? "none" :
                    string(coefficient_friction),
                    string(particles_number), string(seed), string(pressure_target)],
                   ",")
    run_key in finished_runs && return
    options = Dict{Symbol,Any}(
        :dimension => dimension,
        :particles_number => particles_number,
        :law_contact => law_contact,
        :target => Pressure(pressure_target),
        :seed => seed,
    )
    if dimension == 3 && benchmark == "silbert"
        options[:particles_size_distribution] = Monodisperse()
    end
    if coefficient_friction !== nothing
        options[:friction_model] = CundallStrack(coefficient_friction =
                                                     coefficient_friction)
    end
    time_started = time()
    packing = pack(; options...)
    seconds_elapsed = time() - time_started
    csv_row = [benchmark, string(dimension), find_law_name(law_contact),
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

# --- O'Hern 2003: pressure sweeps, 2D/3D, Hookean/Hertzian -----------------
const PRESSURES = [1e-2, 3e-3, 1e-3, 3e-4, 1e-4, 3e-5, 1e-5]

for dimension in (2, 3), law_contact in (Hookean(), Hertzian())
    particles_number = dimension == 2 ? 1024 : 512
    for seed in (1, 2), pressure_target in PRESSURES
        run_benchmark(; benchmark = "ohern", dimension, law_contact,
                      coefficient_friction = nothing, particles_number, seed,
                      pressure_target)
    end
end

# --- extra 3D seeds: the 512-sphere packing fraction scatters by ~0.005 between
# seeds, so the scaling fit needs more than two members per pressure.
for law_contact in (Hookean(), Hertzian()), seed in 3:8,
    pressure_target in (1e-2, 1e-3, 3e-4, 1e-4)
    run_benchmark(; benchmark = "ohern", dimension = 3, law_contact,
                  coefficient_friction = nothing, particles_number = 512, seed,
                  pressure_target)
end

# --- Silbert 2010: friction sweep at P = 1e-4 ----------------------------
for coefficient_friction in (0.01, 0.1, 0.2, 0.5, 1.0), seed in (1, 2)
    run_benchmark(; benchmark = "silbert", dimension = 2, law_contact = Hookean(),
                  coefficient_friction, particles_number = 1024, seed,
                  pressure_target = 1e-4)
end
for coefficient_friction in (0.01, 0.1, 0.2, 0.5, 1.0), seed in (1, 2)
    run_benchmark(; benchmark = "silbert", dimension = 3, law_contact = Hookean(),
                  coefficient_friction, particles_number = 512, seed,
                  pressure_target = 1e-4)
end
# frictionless anchor for the 3D monodisperse Silbert row (2D uses the O'Hern run)
for seed in (1, 2)
    run_benchmark(; benchmark = "silbert", dimension = 3, law_contact = Hookean(),
                  coefficient_friction = nothing, particles_number = 512, seed,
                  pressure_target = 1e-4)
end

# --- finite size: phi(N) at P = 1e-4, Hookean bidisperse -------------------
# The headline check: the jamming packing fraction against N, with the published
# infinite-size value as the target. Eight seeds where the runs are cheap, fewer at
# N = 2048 and 4096 where the run time grows steeply with N.
const PARTICLES_NUMBERS_FINITE_SIZE = [64, 128, 256, 512, 1024, 2048, 4096]
for dimension in (2, 3), particles_number in PARTICLES_NUMBERS_FINITE_SIZE
    seeds = particles_number <= 1024 ? (1:8) : particles_number == 2048 ? (1:4) : (1:2)
    for seed in seeds
        run_benchmark(; benchmark = "finiteness", dimension = dimension,
                      law_contact = Hookean(), coefficient_friction = nothing,
                      particles_number, seed, pressure_target = 1e-4)
    end
end

# --- extra O'Hern seeds: 2D at the fit window, 3D at N = 1024 --------------
# The 3D N = 512 packing fraction scatters by 0.002-0.004 between seeds; the N = 1024
# repeats are the finite-size check on the 3D exponents, especially the Hertzian one.
for law_contact in (Hookean(), Hertzian()), seed in 3:4, pressure_target in PRESSURES
    run_benchmark(; benchmark = "ohern", dimension = 2, law_contact,
                  coefficient_friction = nothing, particles_number = 1024, seed,
                  pressure_target)
end
for law_contact in (Hookean(), Hertzian()), seed in 1:3, pressure_target in PRESSURES
    run_benchmark(; benchmark = "ohern", dimension = 3, law_contact,
                  coefficient_friction = nothing, particles_number = 1024, seed,
                  pressure_target)
end
# The 3D Hertzian N = 1024 packing fraction at P = 1e-4 scatters by 0.002 between seeds;
# eight seeds at the three fit-window pressures settle the exponent.
for seed in 4:8, pressure_target in (1e-4, 3e-4, 1e-3)
    run_benchmark(; benchmark = "ohern", dimension = 3, law_contact = Hertzian(),
                  coefficient_friction = nothing, particles_number = 1024, seed,
                  pressure_target)
end

# --- seed balance at N = 1024 (audit round 4) -------------------------------
# Each exponent fit used three pressure points, and the seed count behind them was uneven:
# 2D had four seeds, 3D Hookean three, 3D Hertzian eight at three pressures and three at the
# rest. Every contact law now has eight seeds at every pressure, so the fits compare on
# equal footing.
for law_contact in (Hookean(), Hertzian()), seed in 5:8, pressure_target in PRESSURES
    run_benchmark(; benchmark = "ohern", dimension = 2, law_contact,
                  coefficient_friction = nothing, particles_number = 1024, seed,
                  pressure_target)
end
for seed in 4:8, pressure_target in PRESSURES
    run_benchmark(; benchmark = "ohern", dimension = 3, law_contact = Hookean(),
                  coefficient_friction = nothing, particles_number = 1024, seed,
                  pressure_target)
end
for seed in 4:8, pressure_target in (1e-5, 3e-5, 3e-3, 1e-2)
    run_benchmark(; benchmark = "ohern", dimension = 3, law_contact = Hertzian(),
                  coefficient_friction = nothing, particles_number = 1024, seed,
                  pressure_target)
end

# --- Silbert 2010: pressure sweeps at each mu ------------------------------
# The paper extrapolates phi_c and z_c to P = 0; a single run at P = 1e-4 is not
# like for like. Three additional pressures per mu (four with the existing P = 1e-4)
# give the linear phi(P) and the sqrt(P) z fit.
const PRESSURES_SILBERT = [3e-4, 1e-3, 3e-3]
for dimension in (2, 3), coefficient_friction in (0.01, 0.1, 0.2, 0.5, 1.0), seed in (1, 2),
    pressure_target in PRESSURES_SILBERT
    particles_number = dimension == 2 ? 1024 : 512
    run_benchmark(; benchmark = "silbert", dimension = dimension, law_contact = Hookean(),
                    coefficient_friction, particles_number, seed, pressure_target)
end
# 3D monodisperse frictionless anchors at the same pressures (2D uses the O'Hern runs)
for seed in (1, 2), pressure_target in PRESSURES_SILBERT
    run_benchmark(; benchmark = "silbert", dimension = 3, law_contact = Hookean(),
                  coefficient_friction = nothing, particles_number = 512, seed,
                  pressure_target)
end

println("done: ", OUTPUT_PATH)
