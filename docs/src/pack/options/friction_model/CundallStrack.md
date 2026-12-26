# `CundallStrack()`

*Up:* [`friction_model`](index.md)

A linear tangential spring with a Coulomb cap [Somfai2005], [Silbert2001]. The tangential force is

$$f_t = -k_t \xi,$$

with $\xi$ the tangential displacement stored since the contact was made, and the force
is clipped at $\mu f_n$: once $|f_t|$ reaches the cap the contact is sliding, the stored
displacement stops growing in the direction of the cap, and the flag is reported in the
contact table.

The tangential stiffness is a fixed fraction of the normal one,
$k_t = r\,k_n$. The default, `ratio_stiffness = :matched`, gives $r = 1/3$ in 2D and
$r = 2/7$ in 3D. Those are the values that make the tangential contact time equal the
normal one when the tangential effective mass includes the particle's rotation, which is
the mass the tangential spring actually moves; with them, the normal and tangential
springs are equally stiff in time and neither sets a shorter time step than the other.

The tangential force exerts a torque on each particle, $\tau = -R \times f_t$, so rotation
and spin are part of the dynamics. Friction applies during the minimization and during
damped dynamics alike.

```@raw html
<!-- Absolute URLs on purpose: Documenter does not rewrite the src of raw HTML, and the
     live site serves this page one directory deeper than the default local build. -->
<video autoplay loop muted playsinline width="100%"
       poster="https://coltonkawamura.github.io/SoftPack/pack/options/friction_model/CundallStrack/rolling_packing_poster.png">
  <source src="https://coltonkawamura.github.io/SoftPack/pack/options/friction_model/CundallStrack/rolling_packing.mp4" type="video/mp4">
  The movie needs a browser that plays MP4.
</video>
```

*A 256-disk packing with `CundallStrack()` through the whole compression. The dark line on every particle is its rotation marker: the particles turn as the contact network builds, and a sliding contact is one whose marker keeps turning while its neighbor does not follow. The final state is looser than the frictionless default: $\varphi = 0.7825$ and $z = 3.18$ against $0.8387$ and $4.02$.*

## Call

```julia
pack(                                 # run the packing
    friction_model = CundallStrack()  # tangential spring with a Coulomb cap
)                                     # end of pack call
```

This is the same as calling:

```julia
pack(                                     # run the packing
    friction_model = CundallStrack(       # tangential spring with a Coulomb cap
        coefficient_friction = 0.5,       # mu in the Coulomb cap
        ratio_stiffness      = :matched,  # kt/kn, matched to the normal spring
    )                                     # end of CundallStrack call
)                                         # end of pack call
```

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `coefficient_friction` | `0.5` | $\mu$ in the Coulomb cap |
| `ratio_stiffness` | `:matched` | $k_t/k_n$; `:matched` is $1/3$ in 2D and $2/7$ in 3D, or give a number |

## Parameter combinations

```julia
pack(                                # run the packing
    friction_model = CundallStrack(  # tangential spring with a Coulomb cap
        coefficient_friction = 0.1,  # a low friction coefficient
    )                                # end of CundallStrack call
)                                    # end of pack call
```

- `coefficient_friction = 0.1` — a weak cap, so contacts slide easily and the packing stays closer to the frictionless one.
- `ratio_stiffness` is not given, so it keeps its default of `:matched`.

```julia
pack(                                # run the packing
    friction_model = CundallStrack(  # tangential spring with a Coulomb cap
        ratio_stiffness = 0.5,       # a tangential spring half as stiff
    )                                # end of CundallStrack call
)                                    # end of pack call
```

- `ratio_stiffness = 0.5` — $k_t = k_n/2$ instead of the matched $1/3$ in 2D or $2/7$ in 3D.
- `coefficient_friction` is not given, so it keeps its default of 0.5.

## Example

```julia
using SoftPack                        # load the package

packing = pack(                       # run the packing
    friction_model = CundallStrack(   # linear tangential spring, Coulomb cap
        coefficient_friction = 0.3,   # mu in the Coulomb cap
        ratio_stiffness = :matched,   # k_t/k_n = 1/3 in 2D
    ),                                # end of CundallStrack call
    particles_number = 256,           # number of particles
    seed = 1,                         # fixed random seed
)                                     # end of pack call
packing.contacts_number_per_particle  # mean contacts per particle
```

## References

- **[Somfai2005]** Ellák Somfai, Jean-Noël Roux, Jacco H. Snoeijer, Martin van Hecke, Wim van Saarloos (2005). *Elastic wave propagation in confined granular systems*. Physical Review E **72**, 021301. [doi:10.1103/physreve.72.021301](https://doi.org/10.1103/physreve.72.021301).
- **[Silbert2001]** Leonardo E. Silbert, Deniz Ertaş, Gary S. Grest, Thomas C. Halsey, Dov Levine, Steven J. Plimpton (2001). *Granular flow down an inclined plane: Bagnold scaling and rheology*. Physical Review E **64**, 051302. [doi:10.1103/physreve.64.051302](https://doi.org/10.1103/physreve.64.051302).
