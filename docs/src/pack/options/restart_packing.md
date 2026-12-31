# `restart_packing`

*Up:* [Available options](index.md)

Continue a run from a file written by [`write_packing()`](../../write_packing/index.md), or
from a [`restart_file`](restart_file/index.md) saved during the run with
[`RestartFile()`](restart_file/RestartFile.md) [LAMMPSreadrestart]: the stored state is
loaded and the run continues from it: the compression state, the contact
history and the settings all come back, so the continuation is the same run, not a new one.
A restart redoes the compression trial that was in progress from the start of that trial, with the
friction springs that contacts and walls had then. An interrupted run continued with the same
tolerances therefore reaches the same packing, bit for bit, in the same number of steps as the
uninterrupted one, on the same machine and with the same SoftPack and Julia versions. A finished packing restarted with the same settings
stops at once, with every particle where it was; with friction its forces are evaluated once more,
so they can change by rounding error, and a contact at the Coulomb limit can change its sliding
flag.

Only run-control settings may differ from the stored ones: `steps_number_max`, `failure_action`,
`convergence_criteria`, `restart_file`, `snapshots`, `movie` and `tolerance_pressure`. Any other
keyword raises an error even when it equals the stored value, because passing it says you
expect it to do something. `steps_number_max` counts steps from the step a call starts at, never
from step 0 of the run, so a restart gets a fresh budget of `steps_number_max` steps counted from
the step its interrupted trial began (the step the file stopped at, when it was written between
trials), whether or not the restart passes one; a recording schedule counts `every` from that same step.

The file carries a format tag, `softpack-3`. A file with any other tag was written by a version
with other names or entries, and is refused; read it with the version that wrote it, or rerun the
packing.

A resumed run keeps the stored `restart_file` unless the call passes another one, so its checkpoints
go on being written to the same file, and a copy taken before the restart is the only way to keep the
earlier state.

A restart is also the clean way to tighten a tolerance: run to $10^{-4}$, then continue to
$10^{-8}$ without paying for the first part twice.

## Call

```julia
pack(                           # run the packing
    restart_packing = "run.h5"  # continue the run stored in this file
)                               # end of pack call
```

**Default:** `nothing`

## Choices

| Choice | Default |
|:---|:---|
| `nothing` | **default** |
| `path to a file` |  |

## Parameter combinations

```julia
pack(                                                             # run the packing
    restart_packing = "run.h5",                                   # continue the run from this file
    convergence_criteria = RelativeForce(tolerance_force = 1e-8)  # and tighten the force test
)                                                                 # end of pack call
```

- `convergence_criteria = RelativeForce(tolerance_force = 1e-8)` — the strict force test, so a first submission can stop at a loose $10^{-4}$ and the continuation pays only for the part it needs.
- Nothing else changes: `restart_packing` keeps the file above, and every other setting comes from that file.

## Example

### A run that saves a restart file

```julia
using SoftPack                   # load the package

packing = pack(                  # run the packing the queue starts
    particles_number = 2000,     # number of particles
    restart_file = RestartFile(  # save the run state during the run
        "run.h5",                # the restart file to write
        every = 25_000,          # steps between saves
    ),                           # end of RestartFile call
    steps_number_max = 10^7,     # step budget for this submission
)                                # end of pack call

# The HPC job hits its wall clock and is killed before it converges.
# run.h5 holds the last save, 25 000 steps back, so the run continues
# from there in the next submission instead of starting over.
```

### Continuing that run

```julia
using SoftPack                   # load the package

packing = pack(                  # resume the same run
    restart_packing = "run.h5",  # the file the killed job left behind
    steps_number_max = 10^7,     # a fresh 10^7 steps from the restart
)                                # end of pack call
packing.converged                # true if the continuation met the stopping test
```

- The stored settings come back with the file, so `particles_number`, `target` and the rest are not passed again; passing one raises an error.
- A file written by [`write_packing()`](../../write_packing/index.md) is the same format, so it continues the same way; the difference is only when the file is written.

## References

- **[LAMMPSreadrestart]** LAMMPS developers. *LAMMPS documentation: read_restart command*. <https://docs.lammps.org/read_restart.html>. Accessed 2026-11-19.
