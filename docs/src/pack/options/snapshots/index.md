# `snapshots`

*Up:* [Available options](../index.md)

Store the particle positions at intervals during the run, so the path to the final packing
can be inspected or redrawn later. A snapshot is data, not a picture: it holds the
positions, and any frame can be rendered at any size afterward with `render_frame!`.

Snapshots live in memory during the run and are written by `write_packing` into the
`snapshots` group of the HDF5 file. Nothing is stored by default (**SoftPack choice**).

## Call

```julia
pack(                    # run the packing
    snapshots = nothing  # no snapshots (default)
)                        # end of pack call
```

**Default:** `nothing`

## Choices

| Choice | Default |
|:---|:---|
| `nothing` | **default** |
| [`Snapshots()`](Snapshots.md) |  |

## Parameter combinations

```julia
pack(                                    # run the packing
    snapshots = Snapshots(every = 1000)  # a snapshot every 1000 steps
)                                        # end of pack call
```

- `snapshots = Snapshots(every = 1000)` — the positions and diameters every 1000 steps in the packing file; see [`Snapshots()`](Snapshots.md).

## Example

```julia
using SoftPack                        # load the package

packing = pack(                       # run the packing
    snapshots = Snapshots(            # store positions during the run
        every = 10_000,               # steps between snapshots
    ),                                # end of Snapshots call
    particles_count = 256,            # number of particles
    seed = 1,                         # fixed random seed
)                                     # end of pack call
write_packing("packing.h5", packing)  # write the snapshots into the file
```
