# `threads`

*Up:* [Available options](index.md)

How many threads the pair loop runs on. Julia fixes the size of its thread pool when the
process starts, so this setting is a request about the machine, not about the physics.

```julia
pack(threads = 1)    # default: one thread, the pair loop serial
pack(threads = 8)    # eight threads, if this Julia has at least eight
pack(threads = 0.5)  # half of whatever this Julia has
```

## Call

```julia
pack(            # run the packing
    threads = 1  # one thread (default)
)                # end of pack call
```

**Default:** `1`

## Options

The value decides what it means, whatever its type: below one is a share of the pool, one
or more is a count of threads, and a count with a fractional part is rounded to the nearest
whole number.

| Value | Meaning |
|:---|:---|
| `1` **(default)** | one thread: the pair loop runs serially, and a packing is bit for bit what any earlier single-threaded run produced |
| `0` | every thread the pool has, the same as `0.0` |
| one or more | that many threads, rounded to a whole number and clamped to the pool |
| between 0 and 1 | that share of the pool, rounded to a whole number of threads, never below one |
| a negative or non-finite value | an error, raised before the run starts |

`pack(threads = n)` with `n > 1` splits the neighbor list into `n` contiguous chunks,
gives each chunk its own force, torque and contact buffers, and adds the buffers back in
chunk order. That order is what makes a threaded run reproduce itself at a fixed count; a
different count differs in the last bits, and in a chaotic trajectory the last bits become
a different packing.

## Fraction or count

The value decides, not the type: `4` and `4.0` are four threads on every machine, while
`0.5` is half of whatever this machine has. The same setting, resolved on three machines:

| you write | it means | 1-thread Julia | 4-thread Julia | 48-thread Julia |
|:---|:---|:---|:---|:---|
| `threads = 0` or `0.0` | the whole pool | 1 | 4 | 48 |
| `threads = 1` or `1.0` | one thread | 1 | 1 | 1 |
| `threads = 4` or `4.0` | four threads | 1 | 4 | 4 |
| `threads = 8` or `8.0` | eight threads | 1 | 4 | 8 |
| `threads = 0.25` | a quarter of the pool | 1 | 1 | 12 |
| `threads = 0.5` | half the pool | 1 | 2 | 24 |
| `threads = 0.9` | nine tenths of the pool | 1 | 4 | 43 |
| `threads = 1.2` | one thread: a count rounds down | 1 | 1 | 1 |
| `threads = 1.5` | two threads | 1 | 2 | 2 |
| `threads = 2.7` | three threads: a count rounds up | 1 | 3 | 3 |
| `threads = -1` or `-0.5` | an error: a negative value is refused | — | — | — |

A count is what you want when the run must use a number you can name and the file must
record it; a fraction is how you ask for "half this machine" without knowing how many cores
it has. Both are resolved to a count before the run, and it is the resolved count that the
file records.

## How a value resolves

Both readings round to a whole number of threads, a tie going to the even number, so
`1.5` is two threads and `2.5` is two as well. A share has a floor of one: Julia's `round`
sends `0.5` of one thread to `0`, which the floor turns back into the only thread there is,
and it sends `0.5` of five to `2`. The shares in common use, on pools from one thread to
48:

| pool | `0.1` | `0.25` | `0.5` | `0.75` | `1.0` |
|:---|:---|:---|:---|:---|:---|
| 1 | 1 | 1 | 1 | 1 | 1 |
| 2 | 1 | 1 | 1 | 2 | 2 |
| 3 | 1 | 1 | 2 | 2 | 3 |
| 4 | 1 | 1 | 2 | 3 | 4 |
| 5 | 1 | 1 | 2 | 4 | 5 |
| 48 | 5 | 12 | 24 | 36 | 48 |

## Edge cases

- **A pool of one.** Every setting resolves to 1, so the run is serial; asking for `0.5` is
  not an error, it is rounded up to the only thread there is.
- **A count above the pool.** It is clamped to the pool rather than refused, because the
  pool cannot grow once the process has started: `threads = 8` on a 4-thread Julia runs 4.
- **The type never matters.** `1` and `1.0` both mean one thread, `4` and `4.0` both mean
  four, and `0` and `0.0` both mean the whole pool, so a computed share that lands on exactly
  `1.0` does not quietly become every thread.
- **A fractional count rounds.** `threads = 1.5` is two threads and `2.7` is three, never an
  error; a tie goes to the even number, so `2.5` is two.
- **A negative value raises.** `-1` and `-0.5` are refused before the run, as is a non-finite
  value: threads are subtracted from nobody's wall time.

## How the number is chosen

The pool is set by `julia -t N`, by `julia -t auto` (one per core), or by the
`JULIA_NUM_THREADS` environment variable; `count_available_threads()` reports it, and

```julia
pack(threads = round(Int, 0.5 * count_available_threads()))
```

is the same thing as `threads = 0.5` spelled out, and spells it out again on a machine you
do not know.

Because the *resolved* count is part of the run, it is what the file records, and a restart
reuses it: `threads = 0.5` on a 48-core machine and a restart on a 4-core one still resume
with the count the trajectory was made under.

## What it is worth

Medians of three runs, each thread count measured in its own process, on one M-series Mac
that was also running other work. Every run took a fixed 20000 steps, so the columns are
microseconds (µs) per step, the cost of one force evaluation:

| case | serial (µs/step) | 4 threads (µs/step) | speedup |
|:---|:---|:---|:---|
| 2D, 1024 disks | 34.0 | 55.7 | 0.61 |
| 2D, 4096 | 145.8 | 156.6 | 0.93 |
| 2D, 16384 | 606.6 | 522.9 | 1.16 |
| 3D, 512 spheres | 37.4 | 56.9 | 0.66 |
| 3D, 4096 | 353.4 | 305.2 | 1.16 |

Threading is not free either way, and it is worth stating on wall time rather than as a
ratio: at 1024 disks four threads take **64 percent longer**, and at 16384 disks and 4096
spheres they take **14 percent less**. Small systems lose because the pair list is short
and the per-evaluation bookkeeping dominates; large ones gain slowly because the loop runs
out of memory bandwidth before it runs out of cores. The sweep over thread counts at 4096
disks peaks at one thread; eight is half speed, because this machine's cores are of two
kinds. It is a switch for large systems, not a default.

What does not depend on the thread count is the cost per step, which grows as $N^{1.03}$:
one $10^5$-particle run is about an hour of force evaluation per $10^6$ steps, so a single
packing at that size is reachable and a twenty-seed ensemble is not.

Details: [Benchmarks](../../benchmarks/index.md), with the raw table in
`benchmarks/threading.md`.

## Parameter combinations

```julia
pack(            # run the packing
    threads = 4  # four threads on the pair loop
)                # end of pack call
```

- `threads = 4` — the pair loop is split over four workers, so a large pair list is cheaper per step.
- The reduction order changes with the split, so the packing is not bit for bit the single-threaded one.
  It can also settle in a different jammed state, not just a rounding-level variant: for 3D
  with $N = 512$, seed 1 and $P = 10^{-4}$, the packing fraction moved from 0.6404 at one thread
  to 0.6464 at two. A threaded run still reproduces itself at a fixed thread count.

## Example

```julia
using SoftPack                      # load the package
SoftPack.count_available_threads()  # threads this Julia has
packing = pack(                     # run the packing
    particles_number = 256,         # number of particles
    threads = 0.5,                  # half of the threads
)                                   # end of pack call
packing.fraction_packing            # measured packing fraction
```
