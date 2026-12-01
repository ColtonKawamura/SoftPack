# `RestartFile()`

*Up:* [`restart_file`](index.md)

Write the run state to `path` every `every` steps [LAMMPSrestart]. `every` can also be a
`Dates` period, in which case the save happens on wall-clock time.

The write is atomic: the state goes to a temporary file in the same directory and is
renamed over the path, so a job killed during a save leaves the previous file intact. A
save costs one HDF5 write of the state arrays, which for the default run is a few
milliseconds; a schedule is therefore given as a step interval rather than a save on every
step.

A restart file is the same format as the main file `write_packing` writes, so a packing
saved at the end of a run can be continued too, with
[`restart_packing`](../restart_packing.md); the difference is only when the file is
written.

## Call

```julia
pack(                            # run the packing
    restart_file = RestartFile(  # save the state during the run
        path  = "run.h5",        # where the state is written
        every = 1000,            # one save every 1000 steps
    )                            # end of RestartFile call
)                                # end of pack call
```

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `path` | required | where to write the state |
| `every` | required | steps (an integer) or a wall-clock period between saves |

## Parameter combinations

```julia
pack(                              # run the packing
    restart_file = RestartFile(    # save the state during the run
        path  = "run.h5",          # where the state is written
        every = Dates.Minute(10),  # a save every ten minutes of wall time
    )                              # end of RestartFile call
)                                  # end of pack call
```

- `every = Dates.Minute(10)` — a save every ten minutes of wall clock instead of every 1000 steps, which is what a long job on a queue wants.
- `path` is not given, so it keeps the file name above.

## Example

```julia
using SoftPack                   # load the package

packing = pack(                  # run the packing
    restart_file = RestartFile(  # save the run state during the run
        "run.h5",                # the restart file to write
        every = 10_000,          # steps between saves
    ),                           # end of RestartFile call
    particles_count = 256,       # number of particles
    seed = 1,                    # fixed random seed
)                                # end of pack call
```

## References

- **[LAMMPSrestart]** LAMMPS developers. *LAMMPS documentation: restart command*. <https://docs.lammps.org/restart.html>. Accessed 2026-11-19.
