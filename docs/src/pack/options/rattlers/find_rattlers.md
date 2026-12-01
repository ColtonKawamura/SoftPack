# `find_rattlers()`

*Up:* [`rattlers`](index.md)

Apply a rattler rule to a finished packing, without running it again:

The first argument is a `Packing`, the second any rule: `ContactCount()`, `TwoContact()`,
`ForceFloor()`, `Unresolved()`, `nothing`, or a function of the packing. The result is a
`BitVector` with one entry per particle, `true` for a rattler, in particle order.

It is the same code the packer runs when it applies the rule at the end of a run, so it is
the way to ask "what would a different rule say about this packing?" without repacking. The
packing's own rule is in `packing.settings.rattlers`, and its result is
`packing.rattlers`.

## Call

```julia
find_rattlers(packing, ContactCount())  # one Bool per particle, true for a rattler
```

- `find_rattlers(packing, rule)` — applies a rule to a finished packing and returns a `BitVector` of length $N$.
- `rule` is any rule: `ContactCount()`, `TwoContact()`, `ForceFloor()`, `Unresolved()`, `nothing`, or a function of the packing.
- The packer runs this same code at the end of a run, so the answer matches `packing.rattlers` when the rule matches the run's own.

## Example

```julia
using SoftPack                                 # load the package

packing = pack(                                # run the packing
    particles_count = 64,                      # small, fast example
    seed = 1,                                  # fixed random seed
)                                              # end of pack call
mask = find_rattlers(packing, ContactCount())  # apply a rule to the finished packing
count(mask)                                    # number of rattlers
```
