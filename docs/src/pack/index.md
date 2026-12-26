# Creating a packing with `pack()`

Status: the engine implements every setting of the design; pre-release.

## Summary

`pack()` with no arguments makes a 2D packing of 256 frictionless Hookean disks, a
50:50 bidisperse mixture with diameter ratio 1.4, compressed with FIRE to the pressure
$P = 10^{-4}$, with rattlers removed. It starts from random, non-touching particles at
packing fraction 0.25 in a periodic box and shrinks the box isotropically until the
pressure reaches the target. Every setting below has a default and a reason.
This page lists them all in one place: the default, what it means as an equation, the
other choices, the main source, and the wiki section that explains it. Sources are
cited by key and listed in full at the end; **SoftPack choice** marks a default with no
literature source.

Units throughout: reference diameter $d_\text{ref} = 1$ (the small diameter of the default mixture), contact stiffness $k = 1$, reference mass
$m_\text{ref} = 1$, so lengths are in $d$, forces in $k\,d$ (Hookean), pressures in $k\,d^{2-D}$
and times in $\tau = \sqrt{m_\text{ref}/k}$ ([Units and length unit](../reference/units.md)). Symbols are defined in
[Notation](../reference/notation.md).

## Call

```julia
pack()  # run the packing with every setting at its default
```

This is the same as calling:

```julia
pack(                                                                             # run the packing with every default written out
    dimension                   = 2,                                              # 2D packing of disks (use 3 for spheres)
    particles_number            = 256,                                            # number of particles
    particles_size_distribution = Bidisperse(                                     # two-diameter mixture
        diameter_small = 1.0,                                                     # small diameter; the length unit
        ratio_diameter = 1.4,                                                     # large diameter divided by small diameter
        fraction_small = 0.5                                                      # number fraction of small particles (50:50)
    ),                                                                            # end of Bidisperse call
    particles_diameters         = nothing,                                        # draw diameters from the distribution, not an explicit list
    law_contact                 = Hookean(stiffness = 1.0),                       # Hookean contact law, stiffness k = 1
    friction_model              = nothing,                                        # frictionless contacts
    mass_rule                   = EqualMass(1.0),                                 # every particle has mass 1
    target                      = Pressure(1e-4),                                 # compress until the contact pressure reaches 1e-4
    boundary                    = Periodic(),                                     # periodic square (2D) or cube (3D) box
    initial_state               = Dilute(fraction_packing = 0.25),                # random start at packing fraction 0.25, no particles touching
    protocol                    = IsotropicCompression(                           # shrink the box in isotropic steps
        strain_step = 1e-2                                                        # the box side shrinks by 1% in the first step
    ),                                                                            # end of IsotropicCompression call
    convergence_criteria        = RelativeForce(tolerance_force = 1e-8),          # stop when net forces are below 1e-8 of the mean contact force
    tolerance_pressure          = 1e-4,                                           # relative pressure tolerance
    steps_number_max            = 10^7,                                           # maximum number of steps per call
    failure_action              = :warn,                                          # warn and return the packing if not converged
    restart_packing             = nothing,                                        # start a fresh run, no restart
    restart_file                = nothing,                                        # no periodic saves during the run
    algorithm                   = FIRE(),                                         # FIRE with LAMMPS FIRE 2.0 defaults, no damping, no drag
    timestep                    = CollisionTime(fraction_collision_time = 1/50),  # time step is 1/50 of the collision time
    rattlers_criteria           = ContactCount(use_cone_test = true),             # remove particles with too few contacts, cone test on
    seed                        = 1,                                              # random seed
    snapshots                   = nothing,                                        # no snapshots recorded
    movie                       = nothing,                                        # no movie rendered
)                                                                                 # end of pack call
```

and, for files, `write_packing(path, packing; rattlers_file = false, compression = nothing, overwrite = false)`,
which writes HDF5 ([file format](../write_packing/path.md)).

- `pack(...)` — runs the packing with every default written out.
- Each keyword is explained in the tables below: its default, meaning, other choices, main source and a link to the section with the reasons.
  - Particles, contacts, mass and target: [Particles and contacts](#Particles-and-contacts).
  - Box, start and compression: [Box, start and compression](#Box,-start-and-compression).
  - Convergence, failure and restarts: [Stopping, failure and restarts](#Stopping,-failure-and-restarts).
  - Algorithm and time step: [Algorithm and time step](#Algorithm-and-time-step).
  - Damped dynamics: [Damping (damped dynamics)](#Damping-(damped-dynamics)).
  - Rattlers: [Rattlers](#Rattlers).
  - Seed and outputs: [Reproducibility and outputs](#Reproducibility-and-outputs).
- `write_packing(path, packing; rattlers_file = false, compression = nothing, overwrite = false)` — the file call, written with its defaults ([file format](../write_packing/path.md)).
  - `rattlers_file = false` — write only the remaining particles ([rattlers_file](../write_packing/rattlers_file.md)).
  - `compression = nothing` — leave the datasets uncompressed ([compression](../write_packing/compression.md)).
  - `overwrite = false` — stop with an error if a file already exists ([overwrite](../write_packing/overwrite.md)).

## Three ways to call `pack()`

```julia
pack()                                                  # every default
pack(particles_number = 2000, target = Pressure(1e-4))  # keywords
pack(parameters)                                        # a reusable PackParameters value
```

- `pack()` — runs with every default.
- `pack(particles_number = 2000, target = Pressure(1e-4))` — runs with the keywords you pass, and every keyword you leave out keeps its default.
- `pack(parameters)` — runs with a reusable settings value, described on [the PackParameters page](PackParameters.md).
- `pack()` returns a `Packing`, described on [the Packing page](Packing.md).

## Where next

- [Available options](options/index.md): every keyword of `pack()` in one place, one link each, with the choices of each keyword.
- [`write_packing()`](../write_packing/index.md): saving the packing that `pack()` returns.
- [Theory pages](../reference/theory.md): the models, derivations and worked numbers behind the defaults.

## Particles and contacts

| Setting | Default | Meaning | Other choices | Main source | Details |
|:---|:---|:---|:---|:---|:---|
| [`dimension`](options/dimension.md) | `2` | disks, $D = 2$ | `3` (spheres) | **SoftPack choice** | [`dimension`](options/dimension.md) |
| [`particles_number`](options/particles_number.md) | `256` | $N = 256$ | any $N \ge 2$ | **SoftPack choice** | [`particles_number`](options/particles_number.md) |
| [`particles_size_distribution`](options/particles_size_distribution/index.md) | [`Bidisperse(diameter_small = 1.0, ratio_diameter = 1.4, fraction_small = 0.5)`](options/particles_size_distribution/Bidisperse.md) | half the particles have $d = 1$, half $1.4\,d$ | [`UniformPolydisperse(diameter_mean = 1.0, spread_diameter = 0.2)`](options/particles_size_distribution/UniformPolydisperse.md): $d_i$ uniform on $[0.8, 1.2]$; [`Monodisperse(diameter = 1.0)`](options/particles_size_distribution/Monodisperse.md) | [OHern2003]; [Somfai2005] for the uniform law | [`particles_size_distribution`](options/particles_size_distribution/index.md) |
| [`particles_diameters`](options/particles_diameters.md) | `nothing` | diameters drawn from the distribution | a vector, one diameter per particle | **SoftPack choice** | [`particles_diameters`](options/particles_diameters.md) |
| [`law_contact`](options/law_contact/index.md) | [`Hookean(stiffness = 1.0)`](options/law_contact/Hookean.md) | $U(\delta) = \tfrac12 k\delta^2$, $f = k\delta$ while the overlap $\delta > 0$ | [`Hertzian(stiffness = 1.0)`](options/law_contact/Hertzian.md): $U = \tfrac25 k\delta^{5/2}$, $f = k\delta^{3/2}$ | [OHern2003] | [`law_contact`](options/law_contact/index.md) |
| [`friction_model`](options/friction_model/index.md) | `nothing` | frictionless: normal forces only | [`CundallStrack`](options/friction_model/CundallStrack.md), [`Mindlin`](options/friction_model/Mindlin.md) (next table) | **SoftPack choice** | [`friction_model`](options/friction_model/index.md) |
| [`mass_rule`](options/mass_rule/index.md) | [`EqualMass(1.0)`](options/mass_rule/EqualMass.md) | $m_i = 1$ for every particle | [`Density(1.0)`](options/mass_rule/Density.md): $m_i = \rho\,\pi d_i^2/4$ in 2D, $\rho\,\pi d_i^3/6$ in 3D | **SoftPack choice**; [LAMMPSset] for density masses | [`mass_rule`](options/mass_rule/index.md) |
| [`target`](options/target/index.md) | [`Pressure(1e-4)`](options/target/Pressure.md) | $P = \dfrac{1}{D\,\Omega}\sum_{c} \mathbf f^{c}\cdot\boldsymbol\ell^{c} = 10^{-4}$ ($\boldsymbol\ell^c$ the branch vector, $\Omega$ the box area or volume), elastic forces only | any pressure | [Agnolin2007] (stress formula) | [`target`](options/target/index.md) |

With friction on, the friction models' own defaults:

| Setting | Default | Meaning | Main source | Details |
|:---|:---|:---|:---|:---|
| [`CundallStrack(coefficient_friction = 0.5, ratio_stiffness = :matched)`](options/friction_model/CundallStrack.md) | $\mu = 0.5$, $k_t/k_n = 1/(1 + mR^2/I)$ | linear tangential spring capped at $\lvert F_t^\text{el}\rvert \le \mu F_n^\text{el}$; $k_t/k_n = 1/3$ for disks, $2/7$ for spheres | [Somfai2005], [Silbert2001]; [Santos2024] for the model | [`CundallStrack()`](options/friction_model/CundallStrack.md) |
| [`Mindlin(coefficient_friction = 0.5, ratio_poisson = 0.0)`](options/friction_model/Mindlin.md) | $\mu = 0.5$, $\nu = 0$ | Hertz–Mindlin tangential force (needs [`Hertzian`](options/law_contact/Hertzian.md)); $\nu = 0$ gives $k_t = k_n$ | [Somfai2005], [Shundyak2007] | [`Mindlin()`](options/friction_model/Mindlin.md) |

## Box, start and compression

| Setting | Default | Meaning | Other choices | Main source | Details |
|:---|:---|:---|:---|:---|:---|
| [`boundary`](options/boundary/index.md) | [`Periodic()`](options/boundary/Periodic.md) | periodic square (2D) or cube (3D) box of side $L$, every side scaled by the same factor | [`Walls(has_friction = true)`](options/boundary/Walls.md): rigid flat walls, with the `law_contact` law and, when `friction_model` is set, its friction model; [`Walls(has_friction = false)`](options/boundary/Walls.md) for normal forces only | [Agnolin2007] (periodic cell); **SoftPack choice** (square or cube, walls) | [`boundary`](options/boundary/index.md) |
| [`initial_state`](options/initial_state/index.md) | [`Dilute(fraction_packing = 0.25)`](options/initial_state/Dilute.md) | random particles at $\varphi_0 = 0.25$, at rest, placed by random sequential addition so that none touches | any $\varphi_0$ at which the particles fit | [Agnolin2007] (loose start); **SoftPack choice** (value) | [`initial_state`](options/initial_state/index.md) |
| [`protocol`](options/protocol/index.md) | [`IsotropicCompression(strain_step = 1e-2)`](options/protocol/IsotropicCompression.md) | shrink the box by 1% per step and minimize; accept a step below the pressure band, reject and halve the step above it | any `strain_step` | **SoftPack choice** | [`protocol`](options/protocol/index.md) |

## Stopping, failure and restarts

| Setting | Default | Meaning | Other choices | Main source | Details |
|:---|:---|:---|:---|:---|:---|
| [`convergence_criteria`](options/convergence_criteria/index.md) | [`RelativeForce(tolerance_force = 1e-8)`](options/convergence_criteria/RelativeForce.md) | $\max_i \lvert\mathbf F_i\rvert < \epsilon_F\langle f_n\rangle$ and, with friction, $\max_i \lvert\mathbf T_i\rvert < \epsilon_F\langle f_n\rangle\langle d\rangle$, with $\epsilon_F = 10^{-8}$ (the rest test only; the pressure row below applies to every option) | [`LeidenAcceleration(tolerance_acceleration = 1e-10)`](options/convergence_criteria/LeidenAcceleration.md), [`KineticEnergy(tolerance_energy = 1e-8)`](options/convergence_criteria/KineticEnergy.md), [`RestartTest()`](options/convergence_criteria/RestartTest.md), any function | [Agnolin2007], [Gilabert2007] | [`convergence_criteria`](options/convergence_criteria/index.md) |
| [`tolerance_pressure`](options/tolerance_pressure.md) | `1e-4` | $\lvert P - P_\text{target}\rvert \le \epsilon_P P_\text{target}$, $\epsilon_P = 10^{-4}$, checked after any `convergence_criteria` option | any value | [Agnolin2007] | [`tolerance_pressure`](options/tolerance_pressure.md) |
| [`steps_number_max`](options/steps_number_max.md) | `10^7` | at most $10^7$ steps per call | any value | **SoftPack choice** | [`steps_number_max`](options/steps_number_max.md) |
| [`failure_action`](options/failure_action.md) | `:warn` | warn and return the packing with `converged = false` | `:error` | **SoftPack choice** | [`failure_action`](options/failure_action.md) |
| [`restart_packing`](options/restart_packing.md) | `nothing` | start from scratch | path to a file written by `write_packing` | [LAMMPSreadrestart] (precedent) | [`restart_packing`](options/restart_packing.md) |
| [`restart_file`](options/restart_file/index.md) | `nothing` | no state saved during the run | [`RestartFile(path; every = interval)`](options/restart_file/RestartFile.md), `every` required | [LAMMPSrestart] (precedent) | [`restart_file`](options/restart_file/index.md) |

The options' own defaults: `LeidenAcceleration` from [Somfai2005], `KineticEnergy`
(mean kinetic energy per particle below $\epsilon_K P d^D$) from [Agnolin2007] and
[Xiong2019], `RestartTest` (zero the velocities, check the forces do not grow back)
from [Agnolin2007] ([§5](https://github.com/ColtonKawamura/SoftPack/wiki/Convergence-criterion#options)).

## Algorithm and time step

| Setting | Default | Meaning | Other choices | Main source | Details |
|:---|:---|:---|:---|:---|:---|
| [`algorithm`](options/algorithm/index.md) | [`FIRE()`](options/algorithm/FIRE.md) | FIRE 2.0 minimization with the LAMMPS defaults (next table) | [`DampedDynamics()`](options/algorithm/DampedDynamics/index.md): $\mathbf M\ddot{\mathbf r} = \mathbf F(\mathbf r) - \boldsymbol\Gamma\dot{\mathbf r}$ | [Bitzek2006], [Guenole2020] | [`algorithm`](options/algorithm/index.md) |
| [`timestep`](options/timestep/index.md) | [`CollisionTime(fraction_collision_time = 1/50)`](options/timestep/CollisionTime.md) | $\Delta t = t_\text{col}/50$, with $t_\text{col} = \pi\sqrt{M_n/k_n}$ for the lightest pair and stiffest contact (undamped Hooke) | any fraction, or a fixed number | [Silbert2001] | [`timestep`](options/timestep/index.md) |

FIRE's parameters ([§14](https://github.com/ColtonKawamura/SoftPack/wiki/FIRE-settings)). The first ten are the LAMMPS FIRE 2.0 defaults
in [Guenole2020] (Table 1); `integrator`, `displacement_max`, `damping_model` and `drag_model` are SoftPack additions. $\Delta t_\text{start}$ is the step from `timestep`:

| `FIRE` setting | Default | Meaning | Details |
|:---|:---|:---|:---|
| [`timestep_max`](options/algorithm/FIRE.md) | `10` | $\Delta t_\text{max} = 10\,\Delta t_\text{start}$ | [`FIRE()`](options/algorithm/FIRE.md) |
| [`timestep_min`](options/algorithm/FIRE.md) | `0.02` | $\Delta t_\text{min} = 0.02\,\Delta t_\text{start}$ | [`FIRE()`](options/algorithm/FIRE.md) |
| [`steps_number_delay`](options/algorithm/FIRE.md) | `20` | $N_\text{delay} = 20$ downhill steps before the step may grow | [`FIRE()`](options/algorithm/FIRE.md) |
| [`factor_timestep_grow`](options/algorithm/FIRE.md) | `1.1` | $\Delta t \leftarrow \mathrm{min}(1.1\,\Delta t, \Delta t_\text{max})$ | [`FIRE()`](options/algorithm/FIRE.md) |
| [`factor_timestep_shrink`](options/algorithm/FIRE.md) | `0.5` | $\Delta t \leftarrow 0.5\,\Delta t$ after an uphill move, if that stays $\ge \Delta t_\text{min}$ | [`FIRE()`](options/algorithm/FIRE.md) |
| [`coefficient_mixing`](options/algorithm/FIRE.md) | `0.25` | $\alpha_\text{start} = 0.25$ in $\mathbf v \leftarrow (1-\alpha)\mathbf v + \alpha\lvert\mathbf v\rvert\hat{\mathbf F}$ | [`FIRE()`](options/algorithm/FIRE.md) |
| [`factor_mixing_shrink`](options/algorithm/FIRE.md) | `0.99` | $\alpha \leftarrow 0.99\,\alpha$ on each growth step | [`FIRE()`](options/algorithm/FIRE.md) |
| [`uphill_steps_number_max`](options/algorithm/FIRE.md) | `2000` | stop, unconverged, after 2000 consecutive uphill moves | [`FIRE()`](options/algorithm/FIRE.md) |
| [`use_inertia_correction`](options/algorithm/FIRE.md) | `true` | move back half a step after an uphill move (LAMMPS `halfstepback`) | [`FIRE()`](options/algorithm/FIRE.md) |
| [`use_initial_delay`](options/algorithm/FIRE.md) | `true` | apply the delay at the start of the run too | [`FIRE()`](options/algorithm/FIRE.md) |
| [`displacement_max`](options/algorithm/FIRE.md) | `0.1` | cap one step's displacement, in reference diameters | [`FIRE()`](options/algorithm/FIRE.md) |
| [`integrator`](options/algorithm/FIRE.md) | `:semi_implicit_euler` | semi-implicit (symplectic) Euler; `:velocity_verlet` is the option | [`FIRE()`](options/algorithm/FIRE.md) |
| [`damping_model`](options/algorithm/FIRE.md), [`drag_model`](options/algorithm/FIRE.md) | `nothing`, `nothing` | FIRE removes energy by its own velocity rules | [`FIRE()`](options/algorithm/FIRE.md) |

## Damping (damped dynamics)

| Setting | Default | Meaning | Main source | Details |
|:---|:---|:---|:---|:---|
| [`damping_model`](options/algorithm/DampedDynamics/damping_model/index.md) | [`ContactDamping(ratio_damping_normal = 0.98, ratio_damping_tangential = 0.98)`](options/algorithm/DampedDynamics/damping_model/ContactDamping.md) | $\gamma_n = 0.98 \cdot 2\sqrt{k_n M_n}$, $\gamma_t = 0.98 \cdot 2\sqrt{k_t M_t}$ | [Agnolin2007] (0.98), [Gilabert2007] (ratio form), [Somfai2005] (both directions) | [`ContactDamping()`](options/algorithm/DampedDynamics/damping_model/ContactDamping.md) |
| [`mass_tangential`](options/algorithm/DampedDynamics/damping_model/index.md) | `:with_rotation` | $1/M_t = 1/m_i + 1/m_j + R_i^2/I_i + R_j^2/I_j$ ($M_t = M_n/3$ for equal disks) | **SoftPack choice** | [`ContactDamping()`](options/algorithm/DampedDynamics/damping_model/ContactDamping.md) |
| [`allow_attraction`](options/algorithm/DampedDynamics/damping_model/index.md) | `false` | $F_n = \max(0,\, k_n\delta - \gamma_n v_n)$ | [Somfai2005], [LAMMPSgran] | [`ContactDamping()`](options/algorithm/DampedDynamics/damping_model/ContactDamping.md) |
| [`limit_coulomb`](options/algorithm/DampedDynamics/damping_model/index.md) | `:elastic` | $\lvert F_t^\text{el}\rvert \le \mu F_n^\text{el}$; tangential dashpot off while sliding | [Agnolin2007] | [`ContactDamping()`](options/algorithm/DampedDynamics/damping_model/ContactDamping.md) |
| [`drag_model`](options/algorithm/DampedDynamics/drag_model/index.md) | `nothing` | no Stokes drag ($a = 0$ in $\boldsymbol\Gamma = a\mathbf M + b\mathbf K_0$) | **SoftPack choice** | [`drag_model`](options/algorithm/DampedDynamics/drag_model/index.md) |
| [`integrator`](options/algorithm/DampedDynamics/integrator/index.md) | `:centered_velocity_verlet` | the dashpot uses the end-of-step velocity $\mathbf v_{n+1}$ (implicit); the options are `:lagged_velocity_verlet` ($\mathbf v_{n+1/2}$) and `:semi_implicit_euler` ($\mathbf v_n$) | **SoftPack choice** | [`integrator`](options/algorithm/DampedDynamics/integrator/index.md) |

With these defaults and Hookean contacts the damping is exactly stiffness-proportional,
$\boldsymbol\Gamma = b\,\mathbf K_0$ with $b = 2\zeta/\omega_c$, so every underdamped mode
decays at $\beta_\ell = b\,\omega_\ell^2/2$
([§8](https://github.com/ColtonKawamura/SoftPack/wiki/Damping#6-when-contactdamping-is-exactly-stiffness-proportional)).

The options' own defaults: `ViscousRate(rate_damping_normal = 0.5, rate_damping_tangential = 0.5)`, rates
$r = 0.5/\tau$ with $\gamma = m_\text{eff}\,r$ [Santos2024];
`RelativeVelocityDamping(rate_damping = 0.5)`, $\mathbf F_{ij} = -\gamma(\mathbf v_i - \mathbf v_j)$
(the CD model of [Vagberg2014]); `StokesDrag(rate_drag_velocity = rate)`, $\mathbf F = -a_v m\mathbf v$,
with no default rate ([§8](https://github.com/ColtonKawamura/SoftPack/wiki/Damping#options)).

## Rattlers

| Setting | Default | Meaning | Other choices | Main source | Details |
|:---|:---|:---|:---|:---|:---|
| [`rattlers_criteria`](options/rattlers_criteria/index.md) | [`ContactCount(use_cone_test = true)`](options/rattlers_criteria/ContactCount.md) | repeatedly remove particles with fewer than $D + 1$ contacts (frictionless) or fewer than 2 (frictional); with the cone test, also remove two-contact particles that cannot be in balance | [`TwoContact()`](options/rattlers_criteria/TwoContact.md), [`ForceFloor(floor_force = 1e-3)`](options/rattlers_criteria/ForceFloor.md), [`Unresolved(floor_force = :tolerance_force)`](options/rattlers_criteria/Unresolved.md), `nothing`, any function | [Xiong2019], [Gilabert2007] | [`rattlers_criteria`](options/rattlers_criteria/index.md) |

The options' sources: `TwoContact` [Ishima2023], `ForceFloor` [Shundyak2007],
`Unresolved` [Agnolin2007] ([§9](https://github.com/ColtonKawamura/SoftPack/wiki/Rattler-rules#options)).

## Reproducibility and outputs

| Setting | Default | Meaning | Other choices | Main source | Details |
|:---|:---|:---|:---|:---|:---|
| [`seed`](options/seed.md) | `1` | random numbers from `StableRNG(1)`, the same stream on every machine and Julia version | any integer $0 \le \text{seed} \le 2^{63} - 1$ (`typemax(Int)`) | **SoftPack choice** (value); [StableRNGs], [JuliaRandom] (generator) | [`seed`](options/seed.md) |
| file format ([`write_packing`](../write_packing/index.md)) | HDF5 | one binary file, read natively by Julia, Python and MATLAB | CSV | [HDF5jl], [h5py], [MATLABh5read] | [`path`](../write_packing/path.md) |
| `write_packing` [`rattlers_file`](../write_packing/rattlers_file.md) | `false` | the file holds the packing without rattlers only | `true`: a second file with every particle | **SoftPack choice** | [`rattlers_file`](../write_packing/rattlers_file.md) |
| `write_packing` [`compression`](../write_packing/compression.md) | `nothing` | uncompressed, so datasets can be memory-mapped | `:gzip` (level 4) | [HDF5jl], [h5py] | [`compression`](../write_packing/compression.md) |
| `write_packing` [`overwrite`](../write_packing/overwrite.md) | `false` | an existing file stops the write with an error | `true`: replace the existing file | **SoftPack choice** | [`overwrite`](../write_packing/overwrite.md) |
| [`snapshots`](options/snapshots/index.md), [`movie`](options/movie/index.md) | `nothing`, `nothing` | nothing recorded during the run | `Snapshots(every = interval)`, `Movie(path; every = interval)` | **SoftPack choice** | [`snapshots`](options/snapshots/index.md), [`movie`](options/movie/index.md) |

## References

- **[OHern2003]** Corey S. O’Hern, Leonardo E. Silbert, Andrea J. Liu, Sidney R. Nagel (2003). *Jamming at zero temperature and zero applied stress: The epitome of disorder*. Physical Review E **68**, 011306. [doi:10.1103/physreve.68.011306](https://doi.org/10.1103/physreve.68.011306).
- **[Somfai2005]** Ellák Somfai, Jean-Noël Roux, Jacco H. Snoeijer, Martin van Hecke, Wim van Saarloos (2005). *Elastic wave propagation in confined granular systems*. Physical Review E **72**, 021301. [doi:10.1103/physreve.72.021301](https://doi.org/10.1103/physreve.72.021301).
- **[LAMMPSset]** LAMMPS developers. *LAMMPS documentation: set command*. <https://docs.lammps.org/set.html>. Accessed 2026-11-18.
- **[Agnolin2007]** Ivana Agnolin, Jean-Noël Roux (2007). *Internal states of model isotropic granular packings. I. Assembling process, geometry, and contact networks*. Physical Review E **76**, 061302. [doi:10.1103/physreve.76.061302](https://doi.org/10.1103/physreve.76.061302).
- **[Silbert2001]** Leonardo E. Silbert, Deniz Ertaş, Gary S. Grest, Thomas C. Halsey, Dov Levine, Steven J. Plimpton (2001). *Granular flow down an inclined plane: Bagnold scaling and rheology*. Physical Review E **64**, 051302. [doi:10.1103/physreve.64.051302](https://doi.org/10.1103/physreve.64.051302).
- **[Santos2024]** A. P. Santos, Ishan Srivastava, Leonardo E. Silbert, Jeremy B. Lechman, Gary S. Grest (2024). *Protocol-dependent frictional granular jamming simulations: cyclical, compression, and expansion*. Frontiers in Soft Matter **3**, 1326756. [doi:10.3389/frsfm.2023.1326756](https://doi.org/10.3389/frsfm.2023.1326756).
- **[Shundyak2007]** Kostya Shundyak, Martin van Hecke, Wim van Saarloos (2007). *Force mobilization and generalized isostaticity in jammed packings of frictional grains*. Physical Review E **75**, 010301. [doi:10.1103/physreve.75.010301](https://doi.org/10.1103/physreve.75.010301).
- **[Gilabert2007]** F. A. Gilabert, J.-N. Roux, A. Castellanos (2007). *Computer simulation of model cohesive powders: Influence of assembling procedure and contact laws on low consolidation states*. Physical Review E **75**, 011303. [doi:10.1103/physreve.75.011303](https://doi.org/10.1103/physreve.75.011303).
- **[LAMMPSreadrestart]** LAMMPS developers. *LAMMPS documentation: read_restart command*. <https://docs.lammps.org/read_restart.html>. Accessed 2026-11-19.
- **[LAMMPSrestart]** LAMMPS developers. *LAMMPS documentation: restart command*. <https://docs.lammps.org/restart.html>. Accessed 2026-11-19.
- **[Xiong2019]** Fansheng Xiong, Philip Wang, Abram H. Clark, Thibault Bertrand, Nicholas T. Ouellette, Mark D. Shattuck, Corey S. O’Hern (2019). *Comparison of shear and compression jammed packings of frictional disks*. Granular Matter **21**, 109. [doi:10.1007/s10035-019-0964-9](https://doi.org/10.1007/s10035-019-0964-9).
- **[Bitzek2006]** Erik Bitzek, Pekka Koskinen, Franz Gähler, Michael Moseler, Peter Gumbsch (2006). *Structural Relaxation Made Simple*. Physical Review Letters **97**, 170201. [doi:10.1103/physrevlett.97.170201](https://doi.org/10.1103/physrevlett.97.170201).
- **[Guenole2020]** Julien Guénolé, Wolfram G. Nöhring, Aviral Vaid, Frédéric Houllé, Zhuocheng Xie, Aruna Prakash, Erik Bitzek (2020). *Assessment and optimization of the fast inertial relaxation engine (fire) for energy minimization in atomistic simulations and its implementation in lammps*. Computational Materials Science **175**, 109584. [doi:10.1016/j.commatsci.2020.109584](https://doi.org/10.1016/j.commatsci.2020.109584).
- **[LAMMPSgran]** LAMMPS developers. *LAMMPS documentation: pair_style gran/hooke, gran/hooke/history, gran/hertz/history*. <https://docs.lammps.org/pair_gran.html>. Accessed 2026-11-18.
- **[Vagberg2014]** Daniel Vågberg, Peter Olsson, S. Teitel (2014). *Dissipation and Rheology of Sheared Soft-Core Frictionless Disks Below Jamming*. Physical Review Letters **112**, 208303. [doi:10.1103/PhysRevLett.112.208303](https://doi.org/10.1103/PhysRevLett.112.208303). arXiv:1311.4902.
- **[Ishima2023]** Daisuke Ishima, Kuniyasu Saitoh, Michio Otsuki, Hisao Hayakawa (2023). *Theory of rigidity and numerical analysis of density of states of two-dimensional amorphous solids with dispersed frictional grains in the linear response regime*. Physical Review E **107**, 054902. [doi:10.1103/physreve.107.054902](https://doi.org/10.1103/physreve.107.054902).
- **[StableRNGs]** JuliaRandom. *StableRNGs.jl*. <https://github.com/JuliaRandom/StableRNGs.jl>. Accessed 2026-11-18.
- **[JuliaRandom]** The Julia Project. *Random Numbers, The Julia Language manual (Reproducibility section)*. <https://docs.julialang.org/en/v1/stdlib/Random/>. Accessed 2026-11-18.
- **[HDF5jl]** JuliaIO. *HDF5.jl documentation*. <https://juliaio.github.io/HDF5.jl/stable/>. Accessed 2026-11-18.
- **[h5py]** The h5py developers. *Datasets, h5py documentation*. <https://docs.h5py.org/en/stable/high/dataset.html>. Accessed 2026-11-18.
- **[MATLABh5read]** The MathWorks. *h5read: Read data from HDF5 dataset, MATLAB documentation*. <https://www.mathworks.com/help/matlab/ref/h5read.html>. Accessed 2026-11-18.
