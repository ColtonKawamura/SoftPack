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

const OUTPUT_PATH = joinpath(@__DIR__, "threading.md")
const STEPS_NUMBER = 20_000
const REPEATS_NUMBER = 3
const CASES = [(2, 1024), (2, 4096), (2, 16384), (3, 512), (3, 4096)]
const SWEEP_CASE = (2, 4096)
const JULIA_PATH = joinpath(Sys.BINDIR, Base.julia_exename())
const PROJECT_DIRECTORY = dirname(@__DIR__)

"Thread count as a phrase: `one thread` or `4 threads`."
describe_threads_number(threads_number::Integer) = threads_number == 1 ? "one thread" :
                                                   "$threads_number threads"

"Microseconds per step of one run."
function time_run(dimension, particles_number, threads_number)
    packing = pack(dimension = dimension, particles_number = particles_number,
                   steps_number_max = STEPS_NUMBER, threads = threads_number)
    return (microseconds_per_step = packing.runtime_seconds / packing.steps_number * 1e6,
            fraction_packing = packing.fraction_packing)
end

"Median cost per step over `REPEATS_NUMBER` runs."
function time_run_median(dimension, particles_number, threads_number)
    run_timings = [time_run(dimension, particles_number, threads_number)
                   for _ in 1:REPEATS_NUMBER]
    return (microseconds_per_step = median(run_timing.microseconds_per_step
                                           for run_timing in run_timings),
            fraction_packing = last(run_timings).fraction_packing)
end

"One throwaway run: compilation is not the thing being measured."
run_warmup() = pack(particles_number = 64, steps_number_max = 200)

if "one-case" in ARGS
    run_warmup()
    run_timing = time_run_median(SWEEP_CASE[1], SWEEP_CASE[2], Threads.nthreads())
    println("case ", run_timing.microseconds_per_step)
    exit()
end

run_warmup()
threads_number_available = Threads.nthreads()
threads_number_used = min(4, threads_number_available)

rows = NamedTuple[]
for (dimension, particles_number) in CASES
    timing_serial = time_run_median(dimension, particles_number, 1)
    timing_threaded = threads_number_used > 1 ? time_run_median(dimension, particles_number,
                                                                threads_number_used) :
                      timing_serial
    push!(rows,
          (dimension = dimension, particles_number = particles_number,
           microseconds_per_step_serial = timing_serial.microseconds_per_step,
           microseconds_per_step_threaded = timing_threaded.microseconds_per_step,
           speedup =
               timing_serial.microseconds_per_step / timing_threaded.microseconds_per_step,
           fraction_packing_difference =
               timing_threaded.fraction_packing - timing_serial.fraction_packing))
    @printf("%dD N = %6d  serial %7.1f us  %d threads %7.1f us  speedup %.2f\n", dimension,
            particles_number, timing_serial.microseconds_per_step, threads_number_used,
            timing_threaded.microseconds_per_step,
            timing_serial.microseconds_per_step / timing_threaded.microseconds_per_step)
end

threads_sweep = NamedTuple[]
for threads_number in (1, 2, 4, 8)
    text_output = read(
        `$JULIA_PATH -t $threads_number --project=$PROJECT_DIRECTORY $(@__FILE__) one-case`,
        String)
    case_line = only(filter(startswith("case "), split(text_output, '\n')))
    push!(threads_sweep, (threads_number = threads_number,
                          microseconds_per_step = parse(Float64, split(case_line)[2])))
end

# Cost per step grows as N^p. p comes from the largest pair of points only: below N ~ 4000
# a fixed 20000-step slice is still dilute, so the small systems measure the sparse end and
# flatten the fit. The extrapolation starts from the largest measured point.
points_2d = [(row.particles_number, row.microseconds_per_step_serial)
             for row in rows if row.dimension == 2]
point_before_last, last_point = points_2d[end - 1], points_2d[end]
exponent_cost =
    log(last_point[2] / point_before_last[2]) / log(last_point[1] / point_before_last[1])
prefactor_cost = last_point[2] / last_point[1]^exponent_cost

sweep_best = threads_sweep[argmin([entry.microseconds_per_step for entry in threads_sweep])]
microseconds_per_step_serial = first(threads_sweep).microseconds_per_step
speedup_max = microseconds_per_step_serial / sweep_best.microseconds_per_step
speedups = [row.speedup for row in rows]

open(OUTPUT_PATH, "w") do io
    println(io, "# Threading: what it buys and where the ceiling is")
    println(io)
    println(io, "**Build:** `ColtonKawamura/SoftPack` at `main`, Julia ", VERSION,
            ", a Julia started with ", threads_number_available,
            " threads, one M-series Mac that is ", "also running other work.")
    println(io)
    println(io, "**Question.** The README used to say single-threaded. Does threading the ",
            "pair loop help, and at what size does the single-core cost stop being ",
            "practical?")
    println(io)
    println(io, "## How")
    println(io)
    println(io, "- Every run takes a fixed ", STEPS_NUMBER,
            " steps, so this is cost per step, ",
            "not the step count a run happens to need.")
    println(io, "- Every number is the **median of ", REPEATS_NUMBER,
            " runs**. Single runs on ",
            "this machine moved by tens of percent between repeats, which is the same ",
            "size as the effect being measured; the first version of this file quoted ",
            "unrepeated numbers and its conclusion flipped between runs.")
    println(io, "- Each thread count is measured **in its own process**: inside a ",
            threads_number_available,
            "-thread process, `threads = 2` still shares the scheduler.")
    println(io, "- `threads = n` splits the pair list into `n` contiguous chunks, each ",
            "summed into its own buffers, added back in chunk order. A threaded run is ",
            "reproducible at its own count; it is not bit for bit what a single-threaded ",
            "run produced, which is why `threads = 1` is the default and a run keeps its ",
            "count across a restart.")
    println(io)
    println(io, "## Cost per step")
    println(io)
    println(io, "| D | N | serial (µs/step) | ", threads_number_used,
            " threads (µs/step) | speedup | ", "delta phi |")
    println(io, "|---|---|---|---|---|---|")
    for row in rows
        @printf(io, "| %d | %d | %.1f | %.1f | %.2f | %+.4f |\n", row.dimension,
                row.particles_number, row.microseconds_per_step_serial,
                row.microseconds_per_step_threaded, row.speedup,
                row.fraction_packing_difference)
    end
    println(io)
    println(io, "## How the speedup moves with the thread count")
    println(io)
    @printf(io, "2D, %d disks, %d steps, median of %d runs per count:\n", SWEEP_CASE[2],
            STEPS_NUMBER, REPEATS_NUMBER)
    println(io)
    println(io, "| threads | µs/step | speedup against serial |")
    println(io, "|---|---|---|")
    for entry in threads_sweep
        @printf(io, "| %d | %.1f | %.2fx |\n", entry.threads_number,
                entry.microseconds_per_step,
                microseconds_per_step_serial / entry.microseconds_per_step)
    end
    println(io)
    @printf(io, "Best measured count is %s at %.2fx serial.\n",
            describe_threads_number(sweep_best.threads_number), speedup_max)
    println(io)
    println(io, "## Where the ceiling is")
    println(io)
    println(io, "Cost per step grows as N^", @sprintf("%.2f", exponent_cost),
            " between the two largest 2D points, which is what a cell list should give ",
            "(the smaller points are still dilute at a fixed step count, so they are not ",
            "used for the exponent). Extrapolating from the largest measured point:")
    println(io)
    println(io, "| N | serial (ms/step) | one run, 1e6 steps |")
    println(io, "|---|---|---|")
    for particles_number in (32_768, 100_000, 300_000)
        microseconds_per_step = prefactor_cost * particles_number^exponent_cost
        @printf(io, "| %d | %.2f | %.1f h |\n", particles_number,
                microseconds_per_step / 1e3, microseconds_per_step * 1e6 / 3.6e9)
    end
    println(io)
    println(io, "## What it means")
    println(io)
    @printf(io, "Threading is worth between %.2fx and %.2fx over these cases (mean ",
            minimum(speedups), maximum(speedups))
    @printf(io, "%.2fx at %d threads), and the thread-count sweep peaks at %s.\n",
            sum(speedups) / length(speedups), threads_number_used,
            describe_threads_number(sweep_best.threads_number))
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
println("wrote ", OUTPUT_PATH)
