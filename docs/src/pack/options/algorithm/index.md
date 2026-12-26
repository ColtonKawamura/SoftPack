# `algorithm`

*Up:* [Available options](../index.md)

The algorithm moves the particles [Bitzek2006], [Guenole2020], [Agnolin2007]. SoftPack has two: FIRE, a minimization that adapts its
own time step and steps back half a step on an uphill move, and damped dynamics, a physical
relaxation with contact dashpots and optional Stokes drag.

![FIRE and damped dynamics on the same run](algorithm.svg)

*The mean kinetic energy through the same 256-disk default run, FIRE (blue) and `DampedDynamics()` (green). FIRE's adaptive step drives the energy to machine level; the contact dashpots of damped dynamics at their default restitution leave a finite kinetic energy and need many more steps to reach the same force tolerance. Both curves restart at every compression trial.*

FIRE is the default because it reaches a tight force tolerance fastest on soft packings:
in the benchmarks it converges the default run in 87,757 steps, while damped dynamics had not reached
the same tolerance after 2,000,000 steps, about 23 times as many (this run, 256 disks, seed 1). Damped dynamics is the choice when the
path matters, not just the endpoint: it is a real trajectory, so its damping models,
integrators and drag can be compared with a physical experiment, and its velocity field
can be read at any step.

Both algorithms take the same optional `damping_model` and `drag_model`; FIRE uses them as extra
dissipation on top of its own velocity mixing. They are documented under the
damped-dynamics pages because that is where they are usually used.

## Call

```julia
pack(                   # run the packing
    algorithm = FIRE()  # adaptive-step minimization (default)
)                       # end of pack call
```

**Default:** `FIRE()`

## Choices

| Choice | Default | What it does |
|:---|:---|:---|
| [`FIRE()`](FIRE.md) | **default** | adaptive-step minimization with velocity mixing |
| [`DampedDynamics()`](DampedDynamics/index.md) |  | velocity Verlet with contact dashpots, optional drag, three integrators |

## Parameter combinations

```julia
pack(                             # run the packing
    algorithm = DampedDynamics()  # velocity Verlet with contact dashpots
)                                 # end of pack call
```

- `algorithm = DampedDynamics()` — velocity Verlet with contact dashpots, optional drag and three integrators; see [`DampedDynamics()`](DampedDynamics/index.md).
- A damped run relaxes rather than minimizes: it stops when the convergence test holds, not when the velocities reach zero.

## Example

```julia
using SoftPack                                   # load the package

packing = pack(                                  # run the packing
    algorithm = DampedDynamics(                  # damped dynamics instead of FIRE
        integrator = :centered_velocity_verlet,  # the default integrator
    ),                                           # end of DampedDynamics call
    particles_number = 64,                       # small, fast example
    seed = 1,                                    # fixed random seed
)                                                # end of pack call
packing.converged                                # true if the run met the stopping test
```

## References

- **[Bitzek2006]** Erik Bitzek, Pekka Koskinen, Franz Gähler, Michael Moseler, Peter Gumbsch (2006). *Structural Relaxation Made Simple*. Physical Review Letters **97**, 170201. [doi:10.1103/physrevlett.97.170201](https://doi.org/10.1103/physrevlett.97.170201).
- **[Guenole2020]** Julien Guénolé, Wolfram G. Nöhring, Aviral Vaid, Frédéric Houllé, Zhuocheng Xie, Aruna Prakash, Erik Bitzek (2020). *Assessment and optimization of the fast inertial relaxation engine (fire) for energy minimization in atomistic simulations and its implementation in lammps*. Computational Materials Science **175**, 109584. [doi:10.1016/j.commatsci.2020.109584](https://doi.org/10.1016/j.commatsci.2020.109584).
- **[Agnolin2007]** Ivana Agnolin, Jean-Noël Roux (2007). *Internal states of model isotropic granular packings. I. Assembling process, geometry, and contact networks*. Physical Review E **76**, 061302. [doi:10.1103/physreve.76.061302](https://doi.org/10.1103/physreve.76.061302).
