# `KineticEnergy()`

*Up:* [`convergence_criteria`](index.md)

A test for dynamics rather than minimization [Agnolin2007], [Xiong2019]: the packing must be at rest,

$$\frac{1}{N}\sum_i \left(\tfrac{1}{2} m_i |v_i|^2 + \tfrac{1}{2} I_i |\omega_i|^2\right) < \varepsilon \, P_\text{target} \, d_\text{ref}^D,$$

and the ordinary `RelativeForce` test must hold at its default tolerance. The right-hand
side is the energy scale of the target pressure, so a run at a lower pressure is asked for
a correspondingly lower kinetic energy.

The rotational term was fixed for 3D. The test exists for damped
dynamics, where the velocities are physical and a packing can be mechanically balanced
while one particle still drifts. FIRE manages its velocities itself,
so with FIRE the plain force test is the natural one.

!!! warning "Needs drag on: a particle touching nothing is never damped"
    Contact dashpots enter through the stiffness matrix ($\boldsymbol\Gamma = b\,\mathbf K_0$,
    §8 of the design), so a particle with no contact is a zero mode of $\mathbf K_0$ and its
    velocity does not decay at all. With `drag_model = nothing` a single free particle therefore
    keeps drifting and this test never passes, however good the packing is. Add
    `drag_model = StokesDrag(...)`, which damps every particle, or use a force-based test, which
    does not see a uniform drift.

![The kinetic-energy criterion during a run](criterion-kinetic.svg)

*The mean kinetic energy in units of $P_\text{target} d_\text{ref}^D$ during a 256-disk run with `KineticEnergy(1e-8)`. The curve comes down through the threshold in the last trials, and the run stops where it first stays below it with the force test also met.*

## Call

```julia
pack(                                       # run the packing
    convergence_criteria = KineticEnergy()  # force balance plus kinetic energy
)                                           # end of pack call
```

This is the same as calling:

```julia
pack(                                      # run the packing
    convergence_criteria = KineticEnergy(  # force balance plus kinetic energy
        tolerance_energy = 1e-8,           # tolerance relative to the pressure energy scale
    )                                      # end of KineticEnergy call
)                                          # end of pack call
```

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `tolerance_energy` | `1e-8` | $\varepsilon$, relative to the pressure energy scale |

## Parameter combinations

```julia
pack(                                      # run the packing
    convergence_criteria = KineticEnergy(  # force balance plus kinetic energy
        tolerance_energy = 1e-6,           # a looser kinetic-energy test
    )                                      # end of KineticEnergy call
)                                          # end of pack call
```

- `tolerance_energy = 1e-6` — the kinetic-energy part of the test is two decades looser, so the run stops with more residual motion.
- The force test it also applies keeps its own `RelativeForce` default.

## Example

```julia
using SoftPack                             # load the package

packing = pack(                            # run the packing
    algorithm = DampedDynamics(),          # velocities are physical
    convergence_criteria = KineticEnergy(  # stop when the packing is at rest
        tolerance_energy = 1e-8,           # relative to the target-pressure energy
    ),                                     # end of KineticEnergy call
    particles_number = 64,                 # small, fast example
    seed = 1,                              # fixed random seed
)                                          # end of pack call
packing.converged                          # true if the run met the stopping test
```

## References

- **[Agnolin2007]** Ivana Agnolin, Jean-Noël Roux (2007). *Internal states of model isotropic granular packings. I. Assembling process, geometry, and contact networks*. Physical Review E **76**, 061302. [doi:10.1103/physreve.76.061302](https://doi.org/10.1103/physreve.76.061302).
- **[Xiong2019]** Fansheng Xiong, Philip Wang, Abram H. Clark, Thibault Bertrand, Nicholas T. Ouellette, Mark D. Shattuck, Corey S. O’Hern (2019). *Comparison of shear and compression jammed packings of frictional disks*. Granular Matter **21**, 109. [doi:10.1007/s10035-019-0964-9](https://doi.org/10.1007/s10035-019-0964-9).
