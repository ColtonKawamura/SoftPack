# `restart_file`

*Up:* [Available options](../index.md)

Write the full run state to a file during the run [LAMMPSrestart], so a job that is killed can be
continued from its last save instead of from the start with
[`restart_packing`](../restart_packing.md). The file holds everything the
restart needs: positions, velocities, rotations and spins, the contact history, the
compression state, the FIRE counters, the settings and the provenance.

Nothing is saved by default; a restart file has to be asked for.

## Call

```julia
pack(                       # run the packing
    restart_file = nothing  # no periodic restart saves (default)
)                           # end of pack call
```

**Default:** `nothing`

## Choices

| Choice | Default |
|:---|:---|
| `nothing` | **default** |
| [`RestartFile()`](RestartFile.md) |  |

## Parameter combinations

```julia
pack(                                                          # run the packing
    restart_file = RestartFile(path = "run.h5", every = 1000)  # state every 1000 steps
)                                                              # end of pack call
```

- `restart_file = RestartFile(path = "run.h5", every = 1000)` — a restartable state every 1000 steps; see [`RestartFile()`](RestartFile.md).

## Example

```julia
using SoftPack                   # load the package

packing = pack(                  # run the packing
    restart_file = RestartFile(  # save the run state during the run
        "run.h5",                # the restart file to write
        every = 25_000,          # steps between saves
    ),                           # end of RestartFile call
    particles_count = 256,       # number of particles
    seed = 1,                    # fixed random seed
)                                # end of pack call
```

## References

- **[LAMMPSrestart]** LAMMPS developers. *LAMMPS documentation: restart command*. <https://docs.lammps.org/restart.html>. Accessed 2026-11-19.
