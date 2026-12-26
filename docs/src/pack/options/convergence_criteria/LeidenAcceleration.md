# `LeidenAcceleration()`

*Up:* [`convergence_criteria`](index.md)

The test used by the Leiden group [Somfai2005], [Shundyak2007]: every particle's
acceleration must be below a tolerance in reduced units,

$$\max_i |a_i| < \varepsilon \, \frac{k \, d_\text{ref}}{m_\text{ref}},$$

with $k$ the contact stiffness and $d_\text{ref}$, $m_\text{ref}$ the reference diameter
and mass. The right-hand side is the acceleration a contact force of $k d_\text{ref}$
would give the reference mass, so $\varepsilon$ is again relative.

With friction the rotational part counts too: the angular acceleration
$|\mathbf T_i|/I_i$, times $d_\text{ref}$ so that it carries the same units, must be below
the same threshold. The paper states the translational rule only; including the rotation
is a SoftPack choice, since a particle spinning in place is not at rest.

`LeidenAcceleration()` replaces the `RelativeForce` test for the force balance; the
pressure band is asked separately, as for every test.

![The Leiden acceleration criterion during a run](criterion-leiden.svg)

*The same 256-disk run with `LeidenAcceleration(1e-10)`: the largest reduced acceleration $\max_i |F_i| / m_i$ in units of $k d_\text{ref} / m_\text{ref}$, against its $10^{-10}$ threshold. The sawtooth is the compression protocol: every trial restarts the particles from rest, and the test is met inside a trial well before the pressure reaches its band.*

## Call

```julia
pack(                                            # run the packing
    convergence_criteria = LeidenAcceleration()  # accelerations below a tolerance
)                                                # end of pack call
```

This is the same as calling:

```julia
pack(                                           # run the packing
    convergence_criteria = LeidenAcceleration(  # accelerations below a tolerance
        tolerance_acceleration = 1e-10,         # tolerance relative to the contact acceleration
    )                                           # end of LeidenAcceleration call
)                                               # end of pack call
```

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `tolerance_acceleration` | `1e-10` | $\varepsilon$, relative to the contact acceleration |

## Parameter combinations

```julia
pack(                                           # run the packing
    convergence_criteria = LeidenAcceleration(  # accelerations below a tolerance
        tolerance_acceleration = 1e-8,          # two decades looser
    )                                           # end of LeidenAcceleration call
)                                               # end of pack call
```

- `tolerance_acceleration = 1e-8` — a much looser acceleration test, so the run stops sooner.
- The test is on the acceleration, so it tightens implicitly when you raise the stiffness.

## Example

```julia
using SoftPack                                  # load the package

packing = pack(                                 # run the packing
    convergence_criteria = LeidenAcceleration(  # the Leiden acceleration test
        tolerance_acceleration = 1e-10,         # acceleration in reduced units
    ),                                          # end of LeidenAcceleration call
    particles_number = 256,                     # number of particles
    seed = 1,                                   # fixed random seed
)                                               # end of pack call
packing.converged                               # true if the run met the stopping test
```

## References

- **[Somfai2005]** Ellák Somfai, Jean-Noël Roux, Jacco H. Snoeijer, Martin van Hecke, Wim van Saarloos (2005). *Elastic wave propagation in confined granular systems*. Physical Review E **72**, 021301. [doi:10.1103/physreve.72.021301](https://doi.org/10.1103/physreve.72.021301).
- **[Shundyak2007]** Kostya Shundyak, Martin van Hecke, Wim van Saarloos (2007). *Force mobilization and generalized isostaticity in jammed packings of frictional grains*. Physical Review E **75**, 010301. [doi:10.1103/physreve.75.010301](https://doi.org/10.1103/physreve.75.010301).
