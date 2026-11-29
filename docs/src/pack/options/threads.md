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

Measured on one M-series Mac, cost per step against the serial run: 2.26x at 1024 disks,
1.07x at 4096, 1.22x at 16384, 1.57x at 512 spheres, 1.23x at 4096 spheres (mean 1.5x on
four threads). The pair loop moves more data than it computes, so it runs out of memory
bandwidth before it runs out of cores. Details and the extrapolation to larger systems:
[Benchmarks](../../benchmarks/index.md).
