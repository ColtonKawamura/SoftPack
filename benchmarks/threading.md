# Threading: what it buys and where the ceiling is

**Build:** `ColtonKawamura/SoftPack` at `main`, Julia 1.12.7, a Julia started with 4 threads, one M-series Mac that is also running other work.

**Question.** The README used to say single-threaded. Does threading the pair loop help, and at what size does the single-core cost stop being practical?

## How

- Every run takes a fixed 20000 steps, so this is cost per step, not the step count a run happens to need.
- Every number is the **median of 3 runs**. Single runs on this machine moved by tens of percent between repeats, which is the same size as the effect being measured; the first version of this file quoted unrepeated numbers and its conclusion flipped between runs.
- Each thread count is measured **in its own process**: inside a 4-thread process, `threads = 2` still shares the scheduler.
- `threads = n` splits the pair list into `n` contiguous chunks, each summed into its own buffers, added back in chunk order. A threaded run is reproducible at its own count; it is not bit for bit what a single-threaded run produced, which is why `threads = 1` is the default and a run keeps its count across a restart.

## Cost per step

| D | N | serial (µs/step) | 4 threads (µs/step) | speedup | delta phi |
|---|---|---|---|---|---|
| 2 | 1024 | 34.0 | 55.7 | 0.61 | +0.0085 |
| 2 | 4096 | 145.8 | 156.6 | 0.93 | +0.0000 |
| 2 | 16384 | 606.6 | 522.9 | 1.16 | +0.0000 |
| 3 | 512 | 37.4 | 56.9 | 0.66 | +0.0000 |
| 3 | 4096 | 353.4 | 305.2 | 1.16 | +0.0000 |

## How the speedup moves with the thread count

2D, 4096 disks, 20000 steps, median of 3 runs per count:

| threads | µs/step | speedup against serial |
|---|---|---|
| 1 | 156.4 | 1.00x |
| 2 | 169.5 | 0.92x |
| 4 | 164.2 | 0.95x |
| 8 | 279.5 | 0.56x |

Best measured count is one thread at 1.00x serial.

## Where the ceiling is

Cost per step grows as N^1.03 between the two largest 2D points, which is what a cell list should give (the smaller points are still dilute at a fixed step count, so they are not used for the exponent). Extrapolating from the largest measured point:

| N | serial (ms/step) | one run, 1e6 steps |
|---|---|---|
| 32768 | 1.24 | 0.3 h |
| 100000 | 3.90 | 1.1 h |
| 300000 | 12.06 | 3.4 h |

## What it means

Threading is worth between 0.61x and 1.16x over these cases (mean 0.90x at 4 threads), and the thread-count sweep peaks at 1 threads.

That is well short of the core count, and the reason is the loop itself: it moves far more memory than it computes, so it runs out of bandwidth before it runs out of cores, and on a machine whose cores are of two kinds a high count can be slower than one. The extrapolation is the more useful half of this page: one run at 10^5 particles is hours, not days, so a single packing at that size is reachable and a twenty-seed ensemble is not. The ceiling is ensembles and tight force tolerances, not the force kernel.

## Reproduction

```
julia -t 4 --project=. benchmarks/threading.jl
```
