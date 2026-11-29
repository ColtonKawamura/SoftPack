# `threads`

*Up:* [Available options](index.md)

How many threads the pair loop runs on.

```julia
pack(threads = 1)     # default: one thread
pack(threads = 8)     # the pair list split eight ways
```

- `threads = 1` **(default)** — the pair loop runs serially, and a packing is bit for bit
  what any earlier single-threaded run produced.
- `threads = 0` — every thread this Julia was started with.
- `threads = 0.25` — that fraction of them (rounded, at least one). A fraction is how you
  ask for "half this machine" without knowing how many cores it has.
- `threads = n` — the neighbor list is split into `n` contiguous chunks, each summed into
  its own force, torque and contact buffers, and the buffers are added back in chunk
  order. That order is what makes a threaded run reproduce itself at a fixed count; a
  different count differs in the last bits, and in a chaotic trajectory the last bits
  become a different packing.

## How the number is chosen

Julia fixes its thread pool when the process starts, so nothing at run time can create
threads. The pool is set by `julia -t N`, by `julia -t auto` (one per core), or by the
`JULIA_NUM_THREADS` environment variable; `available_threads()` reports it, and

```julia
pack(threads = round(Int, 0.5 * available_threads()))
```

is the same thing as `threads = 0.5` spelled out. A count larger than the pool is clamped
to the pool rather than refused, because it is a request about the machine rather than
about the physics.

Because the *resolved* count is part of the run, it is what the file records, and a restart
reuses it: `threads = 0.5` on a 48-core machine and a restart on a 4-core one still resume
with the count the trajectory was made under.

## What it is worth

Medians of three runs, each thread count measured in its own process, on one M-series Mac
that was also running other work:

| case | serial | 4 threads | speedup |
|---|---|---|---|
| 2D, 1024 disks | 34.0 us/step | 55.7 | 0.61 |
| 2D, 4096 | 145.8 | 156.6 | 0.93 |
| 2D, 16384 | 606.6 | 522.9 | 1.16 |
| 3D, 512 spheres | 37.4 | 56.9 | 0.66 |
| 3D, 4096 | 353.4 | 305.2 | 1.16 |

Threading is not free either way, and it is worth stating on wall time rather than as a
ratio: at 1024 disks four threads take **64 per cent longer**, and at 16384 disks and 4096
spheres they take **14 per cent less**. Small systems lose because the pair list is short
and the per-evaluation bookkeeping dominates; large ones gain slowly because the loop runs
out of memory bandwidth before it runs out of cores. The sweep over thread counts at 4096 disks peaks at one thread; eight
is half speed, because this machine's cores are of two kinds. It is a switch for large
systems, not a default.

What does not depend on the thread count is the cost per step, which grows as $N^{1.03}$:
one $10^5$-particle run is about an hour of force evaluation per $10^6$ steps, so a single
packing at that size is reachable and a twenty-seed ensemble is not.

Details: [Benchmarks](../../benchmarks/index.md), with the raw table in
`benchmarks/threading.md`.