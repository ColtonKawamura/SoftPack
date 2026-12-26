# `Packing`

*Up:* [`pack()`](index.md)

`pack()` returns a `Packing`: the result of one run, in memory. It holds the analysis
data, the scalar results, the full dynamic state and the provenance of the run, and it is
what `write_packing`, `find_rattlers` and a restart read.

![A finished packing](packing.png)

*A finished `Packing`: 256 disks at $P = 10^{-4}$, $\varphi = 0.8387$, $z = 4.016$ after the rattlers are removed. The arrays in this section are the same state: `positions` holds these centers, `diameters` these sizes, `forces` the net elastic force on each particle, and `is_rattler` marks the twelve disks that carry no load.*

## Per particle

Each field has one entry per particle, in particle order, and the index is the particle id.
`N_R` in the table is the number of rotational degrees of freedom: 1 in 2D and 3 in 3D.

| Field | Type | Meaning |
|:---|:---|:---|
| `positions` | $D \times N$ matrix | centers, inside the box |
| `diameters` | vector | the diameter of each particle |
| `masses` | vector | the mass of each particle |
| `forces` | $D \times N$ matrix | net elastic force |
| `torques` | $N_R \times N$ matrix | net elastic torque |
| `is_rattler` | `BitVector` | `true` for a particle the rule removed |

## Contacts and results

| Field | Meaning |
|:---|:---|
| `contacts_table` | the final `ContactTable`: pairs, walls, overlaps, forces, sliding flags |
| `length_box_side` | the side of the box at the end of the run |
| `pressure` | the elastic virial pressure |
| `fraction_packing` | $\sum_i \pi d_i^D / (2^D V)$, all particles |
| `contacts_number_per_particle` | $z$ after the rattler removal |
| `force_residual` | $\max_i \lVert F_i \rVert / \max(\langle f_n \rangle, f_\text{floor})$, the scale of the convergence test (§5) |

## Run and provenance

`converged`, `stop_reason` (`:converged`, `:steps_number_max`, `:uphill_steps_number_max`, `:strain_step_min`),
`steps_number`, `compressions_number_accepted`, `compressions_number_rejected`, `strain_step_final`,
`timestep_start`, `runtime_seconds`, `diameter_reference`, `diameter_mean`,
`mass_reference`, `settings`, `seed`, `random_number_generator`, `softpack_version`,
`softpack_commit`, `julia_version`.

`read_design_revision()` is the git hash of `DECISIONS.md` (the bytes of the document, as `git hash-object` reports them), so a packing file records the revision of the design it was made under. It returns `"unknown"` outside a git checkout.

## The state

`system` and `control` hold everything the run would need to continue: velocities,
rotations and spins, accelerations, the contact history, the compression state. They are not meant to be read by hand; `write_packing` and `restart_packing` use
them.

## Accessors

| Function | Returns |
|:---|:---|
| `compute_pressure_contact(packing)` | the measured pressure |
| `compute_force_normal_mean(packing)` | the mean normal force over the contacts |
| `is_converged(packing)` | whether the run met its test |
| `build_run_state(packing)` | a `RunState` of the final state, for a user test or rule |
| `find_rattlers(packing, rattlers_criteria)` | a `BitVector`, what another rule would say |

## Example

```julia
using SoftPack                                                    # load the package

packing = pack(                                                   # run the packing
    particles_number = 256,                                       # number of particles
    seed = 1,                                                     # fixed random seed
)                                                                 # end of pack call
(packing.fraction_packing, packing.contacts_number_per_particle)  # packing fraction and coordination number
```
