# `friction_model`

*Up:* [Available options](../index.md)

Friction is the tangential force at a contact. With friction on, two touching particles
also carry a tangential spring: the tangential displacement since the contact was made is
stored, the spring pulls back along it, and the force is capped by Coulomb's condition

$$|f_t| \le \mu f_n,$$

with $\mu$ the friction coefficient [Somfai2005], [Santos2024]. A contact whose tangential force sits
on the cap is sliding; the strain it has stored then stops growing. The stored
displacement is dropped when the contact breaks.

Friction is a model with history, so it needs the contact table to carry one tangential
spring per pair, and the particles to carry rotation: one angle per particle in 2D and a
rotation vector in 3D. It is also what makes packings marginal: at the same pressure a
frictional packing is looser and its coordination number falls toward the isostatic value
$z_\text{iso} = D + 1$, which is 3 for disks and 4 for spheres, instead of the
frictionless $2D$.

```@raw html
<!-- Absolute URLs on purpose: Documenter does not rewrite the src of raw HTML, and the
     live site serves this page one directory deeper than the default local build. -->
<video autoplay loop muted playsinline width="100%"
       poster="https://coltonkawamura.github.io/SoftPack/pack/options/friction_model/rolling_poster.png">
  <source src="https://coltonkawamura.github.io/SoftPack/pack/options/friction_model/rolling.mp4" type="video/mp4">
  The movie needs a browser that plays MP4.
</video>
```

*Two disks pressed together, the lower one held in place by its mass, the upper one pushed sideways, with the rotation marker on both. Left, no friction model: the upper disk slides along its neighbor and its marker keeps its angle. Right, `CundallStrack(coefficient_friction = 0.5)`: the contact grips, the marker turns, and the disk rolls around its neighbor instead of sliding past it.*

## Call

```julia
pack(                         # run the packing
    friction_model = nothing  # frictionless contacts (default)
)                             # end of pack call
```

**Default:** `nothing` (frictionless)

## Choices

| Choice | Default | Tangential stiffness |
|:---|:---|:---|
| `nothing` | **default** | no tangential force |
| [`CundallStrack()`](CundallStrack.md) |  | fixed ratio to the normal one |
| [`Mindlin()`](Mindlin.md) |  | Hertz-Mindlin, growing with the overlap; needs `Hertzian()` |

## Measured effect

At $P = 10^{-4}$, $N = 256$, 2D, FIRE: $\phi = 0.8160$ at $\mu = 0.1$, $0.7927$ at
$\mu = 0.3$ and $0.7825$ at $\mu = 0.5$, against $0.8387$ frictionless.

## Parameter combinations

```julia
pack(                                 # run the packing
    friction_model = CundallStrack()  # tangential spring with a Coulomb cap
)                                     # end of pack call
```

- `friction_model = CundallStrack()` — a tangential spring per contact, capped by $|f_t| \le \mu f_n$; see [`CundallStrack()`](CundallStrack.md).
- A frictional packing is looser at the same pressure, and its coordination number falls toward $z_\text{iso} = D+1$.

```julia
pack(                           # run the packing
    friction_model = Mindlin()  # Hertz-Mindlin tangential contact
)                               # end of pack call
```

- `friction_model = Mindlin()` — a tangential stiffness that grows with the overlap, the Hertz-Mindlin form; see [`Mindlin()`](Mindlin.md).
- It needs `law_contact = Hertzian()`.

## Example

```julia
using SoftPack                       # load the package

packing = pack(                      # run the packing
    friction_model = CundallStrack(  # tangential spring with a Coulomb cap
        coefficient_friction = 0.3,  # mu = 0.3
    ),                               # end of CundallStrack call
    particles_number = 256,          # number of particles
    seed = 1,                        # fixed random seed
)                                    # end of pack call
packing.fraction_packing             # measured packing fraction
```

## References

- **[Somfai2005]** Ellák Somfai, Jean-Noël Roux, Jacco H. Snoeijer, Martin van Hecke, Wim van Saarloos (2005). *Elastic wave propagation in confined granular systems*. Physical Review E **72**, 021301. [doi:10.1103/physreve.72.021301](https://doi.org/10.1103/physreve.72.021301).
- **[Santos2024]** A. P. Santos, Ishan Srivastava, Leonardo E. Silbert, Jeremy B. Lechman, Gary S. Grest (2024). *Protocol-dependent frictional granular jamming simulations: cyclical, compression, and expansion*. Frontiers in Soft Matter **3**, 1326756. [doi:10.3389/frsfm.2023.1326756](https://doi.org/10.3389/frsfm.2023.1326756).
