# Threading: what it buys and where the ceiling is

**Build:** `ColtonKawamura/SoftPack` at `main`, Julia 1.12.7, 4 threads available to Julia, one M-series Mac.

**Question.** The README says single-threaded. Does threading the pair loop help, and at what system size does the single-core cost stop being practical?

## How

- Every run takes a fixed 20000 steps, so the comparison is cost per step rather than the step count a run happens to need.
- `threads = n` splits the pair list into `n` contiguous chunks, each summed into its own buffers, and adds the buffers back in chunk order. A threaded run is reproducible at its own thread count; it is not bit for bit what a single-threaded run produced, which is why `threads = 1` is the default and why a run keeps its thread count across a restart.

## Results

| D | N | serial (us/step) | 4 threads (us/step) | speedup | delta phi |
|---|---|---|---|---|---|
| 2 | 1024 | 114.9 | 50.9 | 2.26 | +0.0085 |
| 2 | 4096 | 145.1 | 136.0 | 1.07 | +0.0000 |
| 2 | 16384 | 596.7 | 490.3 | 1.22 | +0.0000 |
| 3 | 512 | 76.3 | 48.6 | 1.57 | +0.0000 |
| 3 | 4096 | 353.6 | 287.6 | 1.23 | +0.0000 |

Speedup ranges from 1.07x to 2.26x over these cases (mean 1.47x).

## Where the ceiling is

Cost per step grows as N^1.02 between the two largest 2D points, which is what a cell list should give (the smaller points are still dilute at a fixed step count, so they are not used for the exponent). Extrapolating from the largest measured point:

| N | serial (ms/step) | one run, ~1e6 steps |
|---|---|---|
| 32768 | 1.21 | 0.3 h |
| 100000 | 3.77 | 1.0 h |
| 300000 | 11.57 | 3.2 h |

## What it means

Threading buys less than the core count: the pair loop moves far more memory than it computes, so it saturates bandwidth before it saturates cores, and on this machine four threads is already past the useful point. What the extrapolation says is the more useful half: one run at 10^5 particles is hours, not days, so a single packing at that size is reachable and a twenty-seed ensemble is not. The ceiling is ensembles and tight force tolerances, not the force kernel.

## Reproduction

```
julia -t 4 --project=. benchmarks/threading.jl
```
