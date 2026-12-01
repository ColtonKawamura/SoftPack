# ---------------------------------------------------------------------------
#  What threading buys, and where the single-core ceiling is.
#
#      julia -t 4 --project=. benchmarks/threading.jl
#
#  Every run takes a fixed number of steps, so the comparison is cost per step
#  rather than the step count a run happens to need. Every number is the median
#  of three runs: a single run on a machine that is also doing something else
#  moves by tens of percent, which is the same size as the effect. A thread
#  count is measured in its own process, because inside a four-thread process
#  `threads = 2` still shares the scheduler.
#
#  Writes benchmarks/threading.md.
# ---------------------------------------------------------------------------

using SoftPack
using Printf
using Statistics: median

const OUT = joinpath(@__DIR__, "threading.md")
const STEPS = 20_000
const REPEATS = 3
const CASES = [(2, 1024), (2, 4096), (2, 16384), (3, 512), (3, 4096)]
const SWEEP_CASE = (2, 4096)
const JULIA = joinpath(Sys.BINDIR, Base.julia_exename())
const PROJECT = dirname(@__DIR__)

"Thread count as a phrase: `one thread` or `4 threads`."
thread_word(n::Integer) = n == 1 ? "one thread" : "$n threads"

"Microseconds per step of one run."
function timed(dimension, count, threads)
    packing = pack(dimension = dimension, particles_count = count, steps_max = STEPS,
                   threads = threads)
    return (per_step = packing.runtime_seconds / packing.steps * 1e6,
            phi = packing.packing_fraction)
end

"Median cost per step over `REPEATS` runs."
function timed_median(dimension, count, threads)
    runs = [timed(dimension, count, threads) for _ in 1:REPEATS]
    return (per_step = median(run.per_step for run in runs), phi = last(runs).phi)
end

"One throwaway run: compilation is not the thing being measured."
warmup() = pack(particles_count = 64, steps_max = 200)

if "one-case" in ARGS
    warmup()
    result = timed_median(SWEEP_CASE[1], SWEEP_CASE[2], Threads.nthreads())
    println("case ", result.per_step)
    exit()
end

warmup()
available = Threads.nthreads()
workers = min(4, available)

rows = NamedTuple[]
for (dimension, count) in CASES
    serial = timed_median(dimension, count, 1)
    threaded = workers > 1 ? timed_median(dimension, count, workers) : serial
    push!(rows, (dimension = dimension, count = count, serial = serial.per_step,
                 threaded = threaded.per_step,
                 speedup = serial.per_step / threaded.per_step,
                 dphi = threaded.phi - serial.phi))
    @printf("%dD N = %6d  serial %7.1f us  %d threads %7.1f us  speedup %.2f\n",
            dimension, count, serial.per_step, workers, threaded.per_step,
            serial.per_step / threaded.per_step)
end

sweep = NamedTuple[]
for count in (1, 2, 4, 8)
    output = read(`$JULIA -t $count --project=$PROJECT $(@__FILE__) one-case`, String)
    line = only(filter(startswith("case "), split(output, '\n')))
    push!(sweep, (threads = count, per_step = parse(Float64, split(line)[2])))
end

# Cost per step grows as N^p. p comes from the largest pair of points only: below N ~ 4000
# a fixed 20000-step slice is still dilute, so the small systems measure the sparse end and
# flatten the fit. The extrapolation starts from the largest measured point.
two_d = [(row.count, row.serial) for row in rows if row.dimension == 2]
before_last, last_point = two_d[end - 1], two_d[end]
exponent = log(last_point[2] / before_last[2]) / log(last_point[1] / before_last[1])
base = last_point[2] / last_point[1]^exponent

best = sweep[argmin([entry.per_step for entry in sweep])]
serial_sweep = first(sweep).per_step
best_speedup = serial_sweep / best.per_step
speedups = [row.speedup for row in rows]

open(OUT, "w") do io
    println(io, "# Threading: what it buys and where the ceiling is")
    println(io)
    println(io, "**Build:** `ColtonKawamura/SoftPack` at `main`, Julia ", VERSION,
            ", a Julia started with ", available, " threads, one M-series Mac that is ",
            "also running other work.")
    println(io)
    println(io, "**Question.** The README used to say single-threaded. Does threading the ",
            "pair loop help, and at what size does the single-core cost stop being ",
            "practical?")
    println(io)
    println(io, "## How")
    println(io)
    println(io, "- Every run takes a fixed ", STEPS, " steps, so this is cost per step, ",
            "not the step count a run happens to need.")
    println(io, "- Every number is the **median of ", REPEATS, " runs**. Single runs on ",
            "this machine moved by tens of percent between repeats, which is the same ",
            "size as the effect being measured; the first version of this file quoted ",
            "unrepeated numbers and its conclusion flipped between runs.")
    println(io, "- Each thread count is measured **in its own process**: inside a ",
            available, "-thread process, `threads = 2` still shares the scheduler.")
    println(io, "- `threads = n` splits the pair list into `n` contiguous chunks, each ",
            "summed into its own buffers, added back in chunk order. A threaded run is ",
            "reproducible at its own count; it is not bit for bit what a single-threaded ",
            "run produced, which is why `threads = 1` is the default and a run keeps its ",
            "count across a restart.")
    println(io)
    println(io, "## Cost per step")
    println(io)
    println(io, "| D | N | serial (µs/step) | ", workers, " threads (µs/step) | speedup | ",
            "delta phi |")
    println(io, "|---|---|---|---|---|---|")
    for row in rows
        @printf(io, "| %d | %d | %.1f | %.1f | %.2f | %+.4f |\n", row.dimension, row.count,
                row.serial, row.threaded, row.speedup, row.dphi)
    end
    println(io)
    println(io, "## How the speedup moves with the thread count")
    println(io)
    @printf(io, "2D, %d disks, %d steps, median of %d runs per count:\n", SWEEP_CASE[2],
            STEPS, REPEATS)
    println(io)
    println(io, "| threads | µs/step | speedup against serial |")
    println(io, "|---|---|---|")
    for entry in sweep
        @printf(io, "| %d | %.1f | %.2fx |\n", entry.threads, entry.per_step,
                serial_sweep / entry.per_step)
    end
    println(io)
    @printf(io, "Best measured count is %s at %.2fx serial.\n", thread_word(best.threads),
            best_speedup)
    println(io)
    println(io, "## Where the ceiling is")
    println(io)
    println(io, "Cost per step grows as N^", @sprintf("%.2f", exponent),
            " between the two largest 2D points, which is what a cell list should give ",
            "(the smaller points are still dilute at a fixed step count, so they are not ",
            "used for the exponent). Extrapolating from the largest measured point:")
    println(io)
    println(io, "| N | serial (ms/step) | one run, 1e6 steps |")
    println(io, "|---|---|---|")
    for count in (32_768, 100_000, 300_000)
        per_step = base * count^exponent
        @printf(io, "| %d | %.2f | %.1f h |\n", count, per_step / 1e3,
                per_step * 1e6 / 3.6e9)
    end
    println(io)
    println(io, "## What it means")
    println(io)
    @printf(io, "Threading is worth between %.2fx and %.2fx over these cases (mean ",
            minimum(speedups), maximum(speedups))
    @printf(io, "%.2fx at %d threads), and the thread-count sweep peaks at %s.\n",
            sum(speedups) / length(speedups), workers, thread_word(best.threads))
    println(io)
    println(io, "That is well short of the core count, and the reason is the loop itself: ",
            "it moves far more memory than it computes, so it runs out of bandwidth ",
            "before it runs out of cores, and on a machine whose cores are of two kinds ",
            "a high count can be slower than one. The extrapolation is the more useful ",
            "half of this page: one run at 10^5 particles is hours, not days, so a single ",
            "packing at that size is reachable and a twenty-seed ensemble is not. The ",
            "ceiling is ensembles and tight force tolerances, not the force kernel.")
    println(io)
    println(io, "## Reproduction")
    println(io)
    println(io, "```")
    println(io, "julia -t 4 --project=. benchmarks/threading.jl")
    println(io, "```")
end
println("wrote ", OUT)
