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
saved at the end of a run can be continued too; the difference is only when the file is
written.

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `path` | required | where to write the state |
| `every` | required | steps (an integer) or a wall-clock period between saves |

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
