# `restart_packing`

*Up:* [Available options](index.md)

Continue a run from a file written by `write_packing` or by a `RestartFile` [LAMMPSreadrestart]:
The stored state is loaded and the run continues from it: the compression state, the FIRE
counters, the contact history and the settings all come back, so the continuation is the
same run, not a new one. A restart redoes the compression trial that was in progress from
the accepted state, which is why continuing a finished packing leaves it unchanged and why
an interrupted run resumes exactly where it stopped.

Only run-control settings may differ from the stored ones: `steps_max`, `failure_action`,
`convergence`, `restart_file`, `snapshots`, `movie` and `pressure_tolerance`. Any other
keyword raises an error even when it equals the stored value, because passing it says you
expect it to do something. An omitted `steps_max` starts a fresh budget
counted from the restart, and a recording schedule counts `every` from the step the job
resumed at.

A restart is also the clean way to tighten a tolerance: run to $10^{-4}$, then continue to
$10^{-8}$ without paying for the first part twice.

## Call

```julia
pack(                          # run the packing
    restart_packing = nothing  # start a fresh run (default)
)                              # end of pack call
```

**Default:** `nothing`

## Choices

| Choice | Default |
|:---|:---|
| `nothing` | **default** |
| `path to a file` |  |

## Parameter combinations

```julia
pack(                           # run the packing
    restart_packing = "run.h5"  # continue a run from a file
)                               # end of pack call
```

- `restart_packing = "run.h5"` — continue the run stored in that file, taking every setting from it.
- Only the run-control keywords may then change: `steps_max`, `failure_action`, `convergence`, `restart_file`, `snapshots`, `movie` and `pressure_tolerance`.
- Any other keyword that differs from the file raises an error.

## Example

```julia
using SoftPack                   # load the package

packing = pack(                  # run the packing
    restart_packing = "run.h5",  # continue the run from this file
    steps_max = 10^7,            # fresh step budget
)                                # end of pack call
packing.converged                # true if the run met the stopping test
```

## References

- **[LAMMPSreadrestart]** LAMMPS developers. *LAMMPS documentation: read_restart command*. <https://docs.lammps.org/read_restart.html>. Accessed 2026-11-19.
