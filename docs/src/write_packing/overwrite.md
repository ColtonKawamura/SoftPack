# `overwrite`

*Up:* [`write_packing()`](index.md)

Whether an existing file may be replaced. The default is a **SoftPack choice**.

| Choice | Default | Behavior |
|:---|:---|:---|
| `false` | **default** | stop with an `ArgumentError` if any file it would write exists |
| `true` |  | replace the existing file |

The default refuses, because a packing can take minutes and a typo that overwrites it
costs the whole run. The check covers every file the call would write: the main file, the
rattlers file, and both CSV files.

Every write is atomic. The file is written to a temporary file in the same directory and
renamed over the target, so a job killed during a write leaves the previous file intact;
with `overwrite = true` that means an interrupted write never leaves a half-written
packing in place of a good one.

## Call

```julia
write_packing("my_packing.h5", my_packing; overwrite = true)  # replace an existing file
```

- `overwrite = true` — an existing file is replaced instead of raising an `ArgumentError`.
- The write is still atomic: the new file is written beside the old one and renamed over it, so an interrupted write leaves the good file in place.
- The check covers every file the call writes: the main file, the rattlers file, and both CSV files.

## Example

```julia
using SoftPack                                   # load the package

packing = pack(particles_number = 64, seed = 1)  # a small packing to write
write_packing(                                   # write one Packing to disk
    "packing.h5",                                # output path; HDF5 from the extension
    packing;                                     # the Packing; the ; starts the keywords
    overwrite = true,                            # replace an existing file
)                                                # end of write_packing call
```
