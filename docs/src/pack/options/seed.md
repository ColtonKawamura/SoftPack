# `seed`

*Up:* [Available options](index.md)

The seed of the random number generator [StableRNGs], [JuliaRandom]. SoftPack draws the initial placement from one
`StableRNG` stream, and nothing else in the run is random: the compression is
deterministic once the start is fixed. The same seed therefore gives the same packing to
the last bit, on Julia 1.10, 1.12 and 1.13, because every reduction in the trajectory runs
in a fixed order.

A seed must lie between 0 and `typemax(Int)`; anything outside raises an error rather
than wrapping, because a silent modulo would map two seeds to the same packing. Use a different seed to get an independent member of the ensemble; use the same
seed to reproduce a run or to compare two settings on the same start.

![Two packings from two seeds](seeds.png)

*The same settings with `seed = 1` (left) and `seed = 2` (right), both at $P = 10^{-4}$. The two arrangements are independent members of the ensemble and their packing fractions are $0.8387$ and $0.8370$: a difference in the third decimal, which is the seed scatter a single run carries.*

## Call

```julia
pack(         # run the packing
    seed = 1  # the seed of the run (default)
)             # end of pack call
```

**Default:** `1`

## Options

| Value | Meaning |
|:---|:---|
| any integer | the seed of the single `StableRNG` stream |

The result records the seed and the generator, so a packing file says how to reproduce it.

## Parameter combinations

```julia
pack(         # run the packing
    seed = 2  # a different member of the ensemble
)             # end of pack call
```

- `seed = 2` — an independent member of the ensemble: same settings, different start, and a packing fraction that differs in the third decimal.
- The same seed on the same Julia version reproduces a run bit for bit.

## Example

```julia
using SoftPack               # load the package

packing = pack(              # run the packing
    seed = 7,                # independent member of the ensemble
    particles_number = 256,  # number of particles
)                            # end of pack call
packing.fraction_packing     # measured packing fraction
```

## References

- **[StableRNGs]** JuliaRandom. *StableRNGs.jl*. <https://github.com/JuliaRandom/StableRNGs.jl>. Accessed 2026-11-18.
- **[JuliaRandom]** The Julia Project. *Random Numbers, The Julia Language manual (Reproducibility section)*. <https://docs.julialang.org/en/v1/stdlib/Random/>. Accessed 2026-11-18.
