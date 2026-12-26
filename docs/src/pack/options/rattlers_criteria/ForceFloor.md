# `ForceFloor()`

*Up:* [`rattlers_criteria`](index.md)

A contact whose normal force is below a fraction of the mean contact force does not count
as a contact [Shundyak2007]:

$$f_n < \text{floor} \times \langle f_n \rangle.$$

The particle then needs $D + 1$ effective contacts without friction, or two with
friction, exactly like `ContactCount()`, and the removal cascades as usual.
With the default floor $10^{-3}$, contacts that carry a thousandth of the mean force are
treated as broken, so a particle held only by such contacts is removed.

The rule is a compromise: `ContactCount()` ignores forces and can keep a particle that is
barely touching, while `Unresolved()` uses the convergence tolerance and can be too strict
at a loose tolerance. `ForceFloor()` puts the threshold where you set it.

## Call

```julia
pack(                                 # run the packing
    rattlers_criteria = ForceFloor()  # a force threshold instead of a count
)                                     # end of pack call
```

This is the same as calling:

```julia
pack(                                # run the packing
    rattlers_criteria = ForceFloor(  # a force threshold instead of a count
        floor_force   = 1e-3,        # force threshold over the mean contact force
        use_cone_test = true,        # friction-cone test on two-contact particles
    )                                # end of ForceFloor call
)                                    # end of pack call
```

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `floor_force` | `1e-3` | the force threshold, relative to the mean contact force |
| `use_cone_test` | `true` | apply the friction-cone test to two-contact particles |

## Parameter combinations

```julia
pack(                                # run the packing
    rattlers_criteria = ForceFloor(  # a force threshold instead of a count
        floor_force = 1e-2,          # a higher force threshold
    )                                # end of ForceFloor call
)                                    # end of pack call
```

- `floor_force = 1e-2` — a contact counts only if its force is above 1% of the mean, so more
  particles qualify as rattlers.
- `use_cone_test` is not given, so it keeps its default of `true`.

## Example

```julia
using SoftPack              # load the package

packing = pack(                      # run the packing
    rattlers_criteria = ForceFloor(  # drop contacts below a force floor
        floor_force = 1e-3,          # a thousandth of the mean force
        use_cone_test = true,        # test the friction cones too
    ),                               # end of ForceFloor call
    particles_number = 256,          # number of particles
    seed = 1,                        # fixed random seed
)                                    # end of pack call
count(packing.is_rattler)            # number of rattlers
```

## References

- **[Shundyak2007]** Kostya Shundyak, Martin van Hecke, Wim van Saarloos (2007). *Force
  mobilization and generalized isostaticity in jammed packings of frictional grains*.
  Physical Review E **75**, 010301.
  [doi:10.1103/physreve.75.010301](https://doi.org/10.1103/physreve.75.010301).
