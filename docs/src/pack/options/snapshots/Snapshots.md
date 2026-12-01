# `Snapshots()`

*Up:* [`snapshots`](index.md)

Snapshots are a **SoftPack choice**. Take a snapshot every `every` steps (or every wall-clock period). The file then holds a
`snapshots/positions` dataset with one column per snapshot, so the $k$-th frame is
`snapshots/positions[:, k]`.

Snapshots are cheap: each one is $D N$ numbers, so a run with 200 snapshots of 256 disks
stores 100,000 numbers, well under a megabyte. They are the right choice when the
intermediate states matter for analysis but a movie does not.

## Call

```julia
pack(                       # run the packing
    snapshots = Snapshots(  # record the state during the run
        every = 1000,       # one snapshot every 1000 steps
    )                       # end of Snapshots call
)                           # end of pack call
```

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `every` | required | steps (an integer) or a wall-clock period between snapshots |

## Example

```julia
using SoftPack                        # load the package

packing = pack(                       # run the packing
    snapshots = Snapshots(            # store positions during the run
        every = 5_000,                # steps between snapshots
    ),                                # end of Snapshots call
    particles_count = 256,            # number of particles
    seed = 1,                         # fixed random seed
)                                     # end of pack call
write_packing("packing.h5", packing)  # write the snapshots into the file
```
