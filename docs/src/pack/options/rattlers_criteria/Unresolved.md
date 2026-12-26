# `Unresolved()`

*Up:* [`rattlers_criteria`](index.md)

A contact whose normal force is below the run's force tolerance, times the mean
contact force, does not count as a contact [Agnolin2007]. The particle then needs two
effective contacts and the removal cascades.

Two contacts, not the $D + 1$ of `ContactCount()` and `ForceFloor()`, is [Agnolin2007]'s
rule: they remove a particle held by fewer than two contacts, and the cascade repeats.
It is stricter than the isostatic count for a frictionless packing in 2D, so run this
rule alongside `ContactCount()` if the isostatic count is the number you need.

The idea is that a contact below the tolerance is one the minimization did not resolve: it
may be an artifact of the final numbers rather than a physical contact, so a particle held
only by such contacts is not really held. Because the threshold follows the convergence
tolerance, a loose run removes more particles than a tight one, which is the honest
behavior: a loose run cannot tell a weak contact from a resolved one.

`floor_force = :tolerance_force` (the default) uses the force tolerance of the run's
convergence test: the `tolerance_force` of `RelativeForce()`, and the `RelativeForce()`
default $10^{-8}$ for `KineticEnergy()` and `RestartTest()`, which hold a
`tolerance_energy` instead. `LeidenAcceleration()` and a function of your own have no force
tolerance, so with them give a number; a number always overrides it.

## Call

```julia
pack(                                 # run the packing
    rattlers_criteria = Unresolved()  # unresolved contacts do not count
)                                     # end of pack call
```

This is the same as calling:

```julia
pack(                                # run the packing
    rattlers_criteria = Unresolved(  # unresolved contacts do not count
        floor_force   = :tolerance_force,  # threshold: the convergence tolerance, or a number
        use_cone_test = true,        # accepted, but runs only for ContactCount
    )                                # end of Unresolved call
)                                    # end of pack call
```

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `floor_force` | `:tolerance_force` | the threshold relative to the mean force, or `:tolerance_force` |
| `use_cone_test` | `true` | accepted; the cone test currently runs only for `ContactCount()` |

## Parameter combinations

```julia
pack(                                # run the packing
    rattlers_criteria = Unresolved(  # unresolved contacts do not count
        floor_force = 1e-6,          # a fixed force floor
    )                                # end of Unresolved call
)                                    # end of pack call
```

- `floor_force = 1e-6` — a contact counts only if its force exceeds 1e-6 of the mean,
  instead of the run's own convergence tolerance.
- `use_cone_test` is not given, so it keeps its default of `true`.

## Example

```julia
using SoftPack               # load the package

packing = pack(                      # run the packing
    rattlers_criteria = Unresolved(  # drop contacts below the tolerance
        floor_force = :tolerance_force,    # use the convergence tolerance
        use_cone_test = true,        # accepted; only ContactCount uses it
    ),                               # end of Unresolved call
    particles_number = 256,          # number of particles
    seed = 1,                        # fixed random seed
)                                    # end of pack call
count(packing.is_rattler)            # number of rattlers
```

## References

- **[Agnolin2007]** Ivana Agnolin, Jean-Noël Roux (2007). *Internal states of model
  isotropic granular packings. I. Assembling process, geometry, and contact networks*.
  Physical Review E **76**, 061302.
  [doi:10.1103/physreve.76.061302](https://doi.org/10.1103/physreve.76.061302).
