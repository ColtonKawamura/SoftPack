# `RelativeForce()`

*Up:* [`convergence_criteria`](index.md)

A minimization has converged when no particle feels a net force [Agnolin2007], [Gilabert2007]:

$$\max_i |F_i| < \varepsilon \, \langle f_n \rangle,$$

with $\langle f_n \rangle$ the mean normal contact force of the configuration and
$\varepsilon$ the tolerance. With friction on, each particle must also carry no net
torque:

$$\frac{\sqrt{T_i \cdot T_i}}{I_i} \, d_\text{ref} < \varepsilon \, \langle f_n \rangle,$$

where $I_i$ is the moment of inertia and $d_\text{ref}$ the small diameter of the mixture.
Dividing by $I_i$ and multiplying by a diameter turns the torque into the force scale it
would produce, so the same $\varepsilon$ means the same thing for translation and rotation.

![The force residual during the default run](criterion-relative-force.svg)

*The residual $\max_i |F_i| / \max(\langle f_n \rangle, f_\text{floor})$ of the default run (at the target pressure the floor does not act), sampled every 40 steps near the end, on a logarithmic axis, against the $10^{-8}$ threshold. Each drop is one compression trial coming to rest; the run ends only when a trial is at rest and its pressure is inside the target band. That happens at step 87,757, where the residual is $9.7\times10^{-9}$, below the threshold. The trace ends at the stop step, so the last point is the state the run returns (DECISIONS §11).*

## Call

```julia
pack(                                       # run the packing
    convergence_criteria = RelativeForce()  # net forces below a tolerance
)                                           # end of pack call
```

This is the same as calling:

```julia
pack(                                      # run the packing
    convergence_criteria = RelativeForce(  # net forces below a tolerance
        tolerance_force = 1e-8,            # tolerance relative to the mean contact force
    )                                      # end of RelativeForce call
)                                          # end of pack call
```

## Why it is the default

This is the default test because it is the one that describes jamming directly: a jammed
packing is one where every particle can be balanced by its contacts.

The default $\varepsilon = 10^{-8}$ is provisional: it is kept until
frictional runs have been timed, because the tail of a frictional minimization is much
longer than a frictionless one.

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `tolerance_force` | `1e-8` | $\varepsilon$, relative to the mean contact force |

## Cost

2D, $N = 256$, $P = 10^{-4}$, mean of two seeds: $10^{-4}$ takes 55,000 steps,
$10^{-6}$ 71,000 and $10^{-8}$ 87,000.

## Parameter combinations

```julia
pack(                                      # run the packing
    convergence_criteria = RelativeForce(  # net forces below a tolerance
        tolerance_force = 1e-6,            # a looser tolerance
    )                                      # end of RelativeForce call
)                                          # end of pack call
```

- `tolerance_force = 1e-6` — a looser test, so the run stops two decades earlier and costs fewer steps.
- The force residual it leaves is larger, which shows up as a larger `force_residual` in the output.

## Example

```julia
using SoftPack                             # load the package

packing = pack(                            # run the packing
    convergence_criteria = RelativeForce(  # force-balance test (default)
        tolerance_force = 1e-8,            # max force divided by the mean contact force
    ),                                     # end of RelativeForce call
    particles_number = 256,                # number of particles
    seed = 1,                              # fixed random seed
)                                          # end of pack call
packing.force_residual                     # final relative force residual
```

## References

- **[Agnolin2007]** Ivana Agnolin, Jean-Noël Roux (2007). *Internal states of model isotropic granular packings. I. Assembling process, geometry, and contact networks*. Physical Review E **76**, 061302. [doi:10.1103/physreve.76.061302](https://doi.org/10.1103/physreve.76.061302).
- **[Gilabert2007]** F. A. Gilabert, J.-N. Roux, A. Castellanos (2007). *Computer simulation of model cohesive powders: Influence of assembling procedure and contact laws on low consolidation states*. Physical Review E **75**, 011303. [doi:10.1103/physreve.75.011303](https://doi.org/10.1103/physreve.75.011303).
