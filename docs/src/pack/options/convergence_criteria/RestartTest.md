# `RestartTest()`

*Up:* [`convergence_criteria`](index.md)

The check for saddles [Agnolin2007]. It first requires the `RelativeForce` test at its
default tolerance, then zeroes the velocities on the final packing, relaxes once more, and
asks whether the kinetic energy and the unbalanced forces stay down. A packing that passes
the force test but drifts as soon as it is nudged was sitting on a saddle or on a
marginal contact, and the restart test catches it.

It has three options:

| Option | Default | Meaning |
|:---|:---|:---|
| `steps_number_watched` | `2000` | steps of relaxation after the velocities are zeroed |
| `growth_force_max` | `2.0` | how much the largest unbalanced force may grow |
| `tolerance_energy` | `1e-8` | the kinetic-energy scale, as in `KineticEnergy` |

The first part of the test is the force balance at the `RelativeForce` default,
$10^{-8}$.

This is the most expensive test of the five, because it runs a second short minimization
for every acceptance.

## Call

```julia
pack(                                     # run the packing
    convergence_criteria = RestartTest()  # force balance, then a restart check
)                                         # end of pack call
```

This is the same as calling:

```julia
pack(                                    # run the packing
    convergence_criteria = RestartTest(  # force balance, then a restart check
        steps_number_watched = 2000,     # steps of relaxation after zeroing the velocities
        growth_force_max     = 2.0,      # how much the largest unbalanced force may grow
        tolerance_energy     = 1e-8,     # kinetic-energy scale, as in KineticEnergy
    )                                    # end of RestartTest call
)                                        # end of pack call
```

## Parameter combinations

```julia
pack(                                    # run the packing
    convergence_criteria = RestartTest(  # force balance, then a restart check
        steps_number_watched = 500,      # a shorter second relaxation
    )                                    # end of RestartTest call
)                                        # end of pack call
```

- `steps_number_watched = 500` — a shorter second relaxation, so the test is cheaper but
  catches only saddles that show up quickly.
- `growth_force_max` and `tolerance_energy` are not given, so they keep their defaults of
  2.0 and 1e-8.

## Example

```julia
using SoftPack                    # load the package

packing = pack(                          # run the packing
    convergence_criteria = RestartTest(  # force test, then a restart check
        steps_number_watched = 2000,     # steps after zeroing the velocities
        growth_force_max = 2.0,          # allowed force growth
        tolerance_energy = 1e-8,         # kinetic energy scale
    ),                                   # end of RestartTest call
    particles_number = 256,              # number of particles
    seed = 1,                            # fixed random seed
)                                        # end of pack call
packing.converged                        # true if the run met the stopping test
```

## References

- **[Agnolin2007]** Ivana Agnolin, Jean-Noël Roux (2007). *Internal states of model
  isotropic granular packings. I. Assembling process, geometry, and contact networks*.
  Physical Review E **76**, 061302.
  [doi:10.1103/physreve.76.061302](https://doi.org/10.1103/physreve.76.061302).
