# `FIRE()`

*Up:* [`algorithm`](index.md)

FIRE (fast inertial relaxation engine) is a minimization that behaves like a damped
oscillator with a memory [Bitzek2006], [Guenole2020]. Each step moves the particles with a semi-implicit
Euler step, then mixes the velocity toward the direction of the force:

$$v \leftarrow (1 - \alpha) v + \alpha \, |v| \, \frac{F}{|F|},$$

with $\alpha$ starting at the mixing coefficient. When the power $W = F \cdot v$ (the FIRE papers write $P$, which SoftPack uses for the
pressure) is
positive the algorithm is going downhill, so the step is allowed to grow and $\alpha$ is
shrunk; when the power is negative it is going uphill, so the step is cut and $\alpha$ is
reset.

![FIRE on the default run](fire.svg)

*The mean kinetic energy through the default 256-disk run with FIRE. The step grows while the power $F \cdot v$ stays positive and shrinks on an uphill step, which is why the curve keeps dropping in the same trial instead of settling on a floor.*

## Call

```julia
pack(                   # run the packing
    algorithm = FIRE()  # FIRE minimization (default)
)                       # end of pack call
```

This is the same as calling:

```julia
pack(                                                    # run the packing
    algorithm = FIRE(                                    # FIRE minimization (default)
        timestep_max            = 10.0,                  # largest step, in multiples
        timestep_min            = 0.02,                  # smallest step allowed
        steps_number_delay      = 20,                    # downhill steps before growth
        factor_timestep_grow    = 1.1,                   # growth factor per downhill step
        factor_timestep_shrink  = 0.5,                   # cut factor per uphill step
        coefficient_mixing      = 0.25,                  # starting mixing weight alpha
        factor_mixing_shrink    = 0.99,                  # alpha factor per downhill step
        uphill_steps_number_max = 2000,                  # uphill steps tolerated
        use_inertia_correction  = true,                  # half step back uphill
        use_initial_delay       = true,                  # delay on the first trial
        integrator              = :semi_implicit_euler,  # the only scheme FIRE has
        displacement_max        = 0.1,                   # largest step displacement
        damping_model           = nothing,               # no contact dashpots
        drag_model              = nothing,               # no Stokes drag
    )                                                    # end of FIRE call
)                                                        # end of pack call
```

## Flow

Each compression trial shrinks the box and runs `minimize_energy!()` until the convergence test holds; the pressure then decides whether the trial is accepted, rejected (the shrink factor halves) or the run stops. The `:uphill_steps_number_max` exit belongs to FIRE alone.

```mermaid
flowchart TD
    PK(["<code>pack()</code> → <code>compress_to_target!()</code><br>start: accepted state"]) --> S["shrink box and positions by 1 − ε<br>zero velocities"]
    S --> RM["<code>run_minimization!()</code><br><code>algorithm = FIRE()</code>"]
    RM --> FI["<code>minimize_energy!()</code><br>FIRE: semi-implicit Euler step,<br>velocity mixed toward the force"]
    FI --> ST["one step = one time step Δt<br>(FIRE adapts Δt)<br>update velocities and positions,<br>recompute forces"]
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
    FI -.-> UP[":uphill_steps_number_max<br>2000 uphill steps in a row<br>converged = false"]

    classDef success fill:#14532d,stroke:#4ade80,color:#ffffff
    classDef failure fill:#7f1d1d,stroke:#f87171,color:#ffffff
    class OK success
    class SMAX,SMIN,RF,UP failure
```

## Why it is the default

FIRE therefore needs no tuning of its time step for a new packing, which is why it
is the default.

The first ten parameters are the standard FIRE 2.0 scheme, with the LAMMPS values;
`integrator`, `displacement_max`, `damping_model` and `drag_model` are SoftPack additions. You
rarely need to touch them.

| Option | Default | Meaning |
|:---|:---|:---|
| `timestep_max` | `10.0` | upper bound of the adaptive step, in multiples of the starting step |
| `timestep_min` | `0.02` | lower bound; a run that reaches it is stuck |
| `steps_number_delay` | `20` | steps of downhill before the step is allowed to grow |
| `factor_timestep_grow` | `1.1` | factor applied to the step on a downhill step |
| `factor_timestep_shrink` | `0.5` | factor applied on an uphill step |
| `coefficient_mixing` | `0.25` | the starting $\alpha$ |
| `factor_mixing_shrink` | `0.99` | factor applied to $\alpha$ on each downhill step |
| `uphill_steps_number_max` | `2000` | uphill steps tolerated before the run stops with `:uphill_steps_number_max` |
| `use_inertia_correction` | `true` | whether an uphill move steps back half a step (LAMMPS `halfstepback`) |
| `use_initial_delay` | `true` | whether the first `steps_number_delay` steps are taken before growth |
| `integrator` | `:semi_implicit_euler` | the only integrator FIRE implements |
| `displacement_max` | `0.1` | the largest step displacement, in reference diameters |
| `damping_model` | `nothing` | optional contact dashpots, see [damping_model](DampedDynamics/damping_model/index.md) |
| `drag_model` | `nothing` | optional Stokes drag, see [drag_model](DampedDynamics/drag_model/index.md) |

## Checks

The mixing is mass-weighted: the speed is
$\sqrt{\sum_i m_i|v_i|^2 + \sum_i I_i|\omega_i|^2}$, the force direction is
$F_i/m_i$ and $\tau_i/I_i$, and the power that decides downhill is taken from the elastic
forces alone, so a dashpot or drag cannot steer the minimization. With equal masses and no
rotation this reduces to the unweighted rule, bit for bit.

FIRE validates its own parameters at the call: `timestep_min` must not
exceed `timestep_max`, `factor_timestep_grow` must be at least 1, `factor_timestep_shrink` must lie in
$(0, 1]$, `steps_number_delay` must be non-negative, `uphill_steps_number_max` must be at least 1, and `displacement_max` must be positive. With `damping_model` set, the step ceiling is clamped to the stable step of the packing's contacts, with each contact's dashpot damping included (DECISIONS §12). The warning names the step the clamp used. FIRE with friction runs but warns that the combination is
non-standard; the rotational mixing is provisional.

## Stopping

FIRE stops when the convergence test holds, when `steps_number_max` is reached, or when it has
spent `uphill_steps_number_max` steps without finding a downhill direction. The last case is reported
as `stop_reason = :uphill_steps_number_max`; it usually means the packing is stuck on a saddle and a
restart with a different seed or a looser tolerance is the way forward.

## Parameter combinations

```julia
pack(                                      # run the packing
    algorithm = FIRE(                      # FIRE minimization
        damping_model = ContactDamping(),  # contact dashpots on top of the mixing
    )                                      # end of FIRE call
)                                          # end of pack call
```

- `damping_model = ContactDamping()` — contact dashpots on top of the velocity mixing, so the packing loses kinetic energy faster between downhill steps.
- The power that decides downhill still comes from the elastic forces alone, so the dashpots cannot steer the minimization.
- Every other FIRE parameter is not given, so it keeps the default in the table above.

## Example

```julia
using SoftPack                       # load the package

packing = pack(                      # run the packing
    algorithm = FIRE(                # FIRE minimization
        steps_number_delay = 20,     # downhill steps before growth
        factor_timestep_grow = 1.1,  # step grows by 10% downhill
        coefficient_mixing = 0.25,   # starting mixing weight alpha
    ),                               # end of FIRE call
    particles_number = 256,          # number of particles
    seed = 1,                        # fixed random seed
)                                    # end of pack call
packing.converged                    # true if the run met the stopping test
```

## References

- **[Bitzek2006]** Erik Bitzek, Pekka Koskinen, Franz Gähler, Michael Moseler, Peter Gumbsch (2006). *Structural Relaxation Made Simple*. Physical Review Letters **97**, 170201. [doi:10.1103/physrevlett.97.170201](https://doi.org/10.1103/physrevlett.97.170201).
- **[Guenole2020]** Julien Guénolé, Wolfram G. Nöhring, Aviral Vaid, Frédéric Houllé, Zhuocheng Xie, Aruna Prakash, Erik Bitzek (2020). *Assessment and optimization of the fast inertial relaxation engine (fire) for energy minimization in atomistic simulations and its implementation in lammps*. Computational Materials Science **175**, 109584. [doi:10.1016/j.commatsci.2020.109584](https://doi.org/10.1016/j.commatsci.2020.109584).
