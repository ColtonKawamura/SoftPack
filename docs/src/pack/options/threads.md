# `threads`

*Up:* [Available options](index.md)

How many threads the pair loop runs on.

```julia
pack(threads = 1)     # default: one thread
pack(threads = 8)     # the pair list split eight ways
```

- `threads = 1` **(default)** — the pair loop runs serially, and a packing is bit for bit
  what any earlier single-threaded run produced.
- `threads = n` — the neighbor list is split into `n` contiguous chunks, each summed into
  its own force, torque and contact buffers, and the buffers are added back in chunk
  order. That order is what makes a threaded run reproduce itself at a fixed count; a
  different count differs in the last bits, and in a chaotic trajectory the last bits
  become a different packing.

Because the count is part of the run, it is recorded in the file and cannot be changed by
a restart.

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

Threading is not free either way: it costs at small N, where the pair list is short and
the per-evaluation bookkeeping dominates, and gains about 16 per cent at the sizes where a
run takes minutes. The sweep over thread counts at 4096 disks peaks at one thread; eight
is half speed, because this machine's cores are of two kinds. It is a switch for large
systems, not a default.

What does not depend on the thread count is the cost per step, which grows as $N^{1.03}$:
one $10^5$-particle run is about an hour of force evaluation per $10^6$ steps, so a single
packing at that size is reachable and a twenty-seed ensemble is not.

Details: [Benchmarks](../../benchmarks/index.md), with the raw table in
`benchmarks/threading.md`.
