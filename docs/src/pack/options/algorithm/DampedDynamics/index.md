# `DampedDynamics()`

*Up:* [`algorithm`](index.md)

Damped dynamics relaxes a packing with a physical trajectory [Agnolin2007], [Samiei2013]. Every contact
carries a dashpot, the box may also carry a Stokes drag, and the equations of motion are
integrated with one of three integrators. The packing comes to rest when the dissipation
has removed the energy, so the algorithm stops on a force or energy test like FIRE does,
but the path it took is a real trajectory that can be analyzed.

The motion is

$$M \ddot{x} = F - \Gamma \dot{x} - a_v M \dot{x},$$

with $F$ the elastic contact forces, $\Gamma$ the damping matrix assembled from the
contact dashpots, and $a_v$ the Stokes drag rate. Rotation gets the same treatment with
the moment of inertia in place of the mass.

Damped dynamics is the right tool when the damping model itself is the question, for
example when comparing a contact-damping run with an experiment. It is not the quickest way
to a jammed packing: the dashpots die out slowest on the soft modes of the packing, and
after the compression band is reached the few free particles keep drifting, so the tail is
long. In the benchmarks it did not reach $10^{-4}$ (frictionless, $N = 32$) in
$5\times10^5$ steps, while FIRE does in about $10^5$. Use a looser tolerance or
`StokesDrag(active_during = :always)` for production frictional runs.

![Damped dynamics on the default run](damped.svg)

*The mean kinetic energy through the same 256-disk run with `DampedDynamics()`. Every contact carries a dashpot, so the energy decays between the contact events instead of being driven to zero; with the default restitution of 0.98 the decay is slow, and the plot is the reason FIRE, not damped dynamics, is the default minimizer. This run reached the 2,000,000-step cap without converging.*

## Call

```julia
pack(                             # run the packing
    algorithm = DampedDynamics()  # velocity Verlet with contact dashpots
)                                 # end of pack call
```

This is the same as calling:

```julia
pack(                                               # run the packing
    algorithm = DampedDynamics(                     # velocity Verlet with contact dashpots
        integrator    = :centered_velocity_verlet,  # implicit damping, one solve
        damping_model = ContactDamping(),           # contact dashpots, restitution 0.98
        drag_model    = nothing,                    # no Stokes drag
    )                                               # end of DampedDynamics call
)                                                   # end of pack call
```

## Flow

Each compression trial shrinks the box and runs `relax_damped!()` until the convergence test holds; the pressure then decides whether the trial is accepted, rejected (the shrink factor halves) or the run stops.

```mermaid
flowchart TD
    PK(["<code>pack()</code> → <code>compress_to_target!()</code><br>start: accepted state"]) --> S["shrink box and positions by 1 − ε<br>zero velocities"]
    S --> RM["<code>run_minimization!()</code><br><code>algorithm = DampedDynamics()</code>"]
    RM --> DD["<code>relax_damped!()</code><br><code>relax_centered_velocity_verlet!()</code> (default)<br><code>relax_lagged_velocity_verlet!()</code>, <code>relax_semi_implicit_euler!()</code>"]
    DD --> ST["one step = one time step Δt<br>add dashpots and drag,<br>update velocities and positions,<br>recompute forces"]
    ST --> T{"convergence test passed?<br>default <code>RelativeForce()</code><br>or <code>LeidenAcceleration()</code>,<br><code>KineticEnergy()</code>, <code>RestartTest()</code>,<br>own function"}
    T -- "No" --> B{"steps left in<br><code>steps_number_max</code>?"}
    B -- "Yes" --> ST
    B -- "No" --> SMAX[":steps_number_max<br>converged = false"]
    T -- "Yes: settled" --> K{"P in band?<br>|P − P_target| ≤ 10⁻⁴ P_target"}
    K -- "Yes" --> RT{"convergence_criteria isa<br><code>RestartTest()</code>?"}
    RT -- "No" --> OK["converged = true<br>return the packing"]
    RT -- "Yes" --> W{"<code>run_restart_test!()</code><br>zero velocities, 2000-step watch:<br>kinetic energy and force<br>do not grow back?"}
    W -- "Yes" --> OK
    W -- "No" --> RF[":restart_test<br>converged = false"]
    K -- "Below band" --> ACC["accept trial<br>this becomes the accepted state<br>ε unchanged"]
    ACC --> S
    K -- "Above band" --> REJ["reject trial<br>restore accepted state<br>halve the shrink factor: ε ← ε/2"]
    REJ --> SMALL{"ε < 10⁻¹⁴ ?"}
    SMALL -- "No" --> S
    SMALL -- "Yes" --> SMIN[":strain_step_min<br>converged = false"]

    classDef success fill:#14532d,stroke:#4ade80,color:#ffffff
    classDef failure fill:#7f1d1d,stroke:#f87171,color:#ffffff
    class OK success
    class SMAX,SMIN,RF failure
```

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `integrator` | `:centered_velocity_verlet` | how the equations are stepped; see [integrator](integrator/index.md) |
| `damping_model` | `ContactDamping()` | the contact dashpots; see [damping_model](damping_model/index.md) |
| `drag_model` | `nothing` | optional Stokes drag; see [drag_model](drag_model/index.md) |

## Parameter combinations

```julia
pack(                                          # run the packing
    algorithm = DampedDynamics(                # velocity Verlet with dashpots
        integrator = :lagged_velocity_verlet,  # explicit damping, lagged
    )                                          # end of DampedDynamics call
)                                              # end of pack call
```

- `integrator = :lagged_velocity_verlet` — explicit damping from the previous step's relative velocities; cheaper per step, stable only up to a shorter time step.
- `damping_model` and `drag_model` are not given, so they keep their defaults of `ContactDamping()` and `nothing`.

```julia
pack(                                   # run the packing
    algorithm = DampedDynamics(         # velocity Verlet with dashpots
        damping_model = ViscousRate(),  # damping as a fixed rate per unit mass
    )                                   # end of DampedDynamics call
)                                       # end of pack call
```

- `damping_model = ViscousRate()` — a fixed damping rate per unit mass instead of a restitution, so a stiffer contact damps harder.
- `integrator` and `drag_model` are not given, so they keep their defaults.

```julia
pack(                                                       # run the packing
    algorithm = DampedDynamics(                             # velocity Verlet with dashpots
        drag_model = StokesDrag(rate_drag_velocity = 1.0),  # body drag, as if in a viscous fluid
    )                                                       # end of DampedDynamics call
)                                                           # end of pack call
```

- `drag_model = StokesDrag(rate_drag_velocity = 1.0)` — a body force on every particle proportional to its velocity, including particles that touch nothing.
- `integrator` and `damping_model` are not given, so they keep their defaults.

## Example

```julia
using SoftPack                                   # load the package

packing = pack(                                  # run the packing
    algorithm = DampedDynamics(                  # damped dynamics, a real trajectory
        damping_model = ContactDamping(          # one dashpot per contact
            ratio_damping_normal = 0.98,         # normal damping ratio
            ratio_damping_tangential = 0.98,     # tangential damping ratio
        ),                                       # end of ContactDamping call
        drag_model = StokesDrag(                 # add Stokes drag
            rate_drag_velocity = 1.0,            # drag rate on the velocity
            active_during = :compression,        # drag only while compressing
        ),                                       # end of StokesDrag call
        integrator = :centered_velocity_verlet,  # damping treated implicitly
    ),                                           # end of DampedDynamics call
    particles_number = 64,                       # small, fast example
    seed = 1,                                    # fixed random seed
)                                                # end of pack call
packing.converged                                # true if the run met the stopping test
```

## References

- **[Agnolin2007]** Ivana Agnolin, Jean-Noël Roux (2007). *Internal states of model isotropic granular packings. I. Assembling process, geometry, and contact networks*. Physical Review E **76**, 061302. [doi:10.1103/physreve.76.061302](https://doi.org/10.1103/physreve.76.061302).
- **[Samiei2013]** K. Samiei, B. Peters, M. Bolten, A. Frommer (2013). *Assessment of the potentials of implicit integration method in discrete element modelling of granular matter*. Computers & Chemical Engineering **49**, 183--193. [doi:10.1016/j.compchemeng.2012.10.009](https://doi.org/10.1016/j.compchemeng.2012.10.009).
