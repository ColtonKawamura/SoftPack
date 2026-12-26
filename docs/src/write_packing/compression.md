# `compression`

*Up:* [`write_packing()`](index.md)

Compress the HDF5 datasets to make the file smaller [HDF5jl], [h5py]. Nothing is compressed by
default, so the datasets stay memory-mappable and a reader can open a large file without
decompressing all of it.

| Choice | Default | Meaning |
|:---|:---|:---|
| `nothing` | **default** | uncompressed |
| `:gzip` |  | gzip at level 4 |
| `(:gzip, level)` |  | gzip at the given level, 1 to 9 |

gzip is lossless and is applied per dataset, so a compressed file reads exactly like an
uncompressed one. The price is that a dataset must be read as a whole: a compressed file
cannot be memory-mapped.

`compression` applies to HDF5 only. With `format = :csv` it is ignored, because the CSV
path writes text.

## Call

```julia
write_packing("my_packing.h5", my_packing; compression = :gzip)  # gzip every dataset
```

- `compression = :gzip` — every HDF5 dataset is gzipped at level 4, which is lossless.
- A compressed file cannot be memory-mapped, so a reader must decompress a dataset to touch it.
- `compression` applies to HDF5 only; with `format = :csv` it is ignored.

## Parameter combinations

```julia
write_packing("my_packing.h5", my_packing; compression = (:gzip, 9))  # gzip at level 9
```

- `(:gzip, 9)` — the strongest gzip level: a smaller file, and a slower write and read.
- Level 4, the bare `:gzip`, is the default because it is most of the size for a fraction of the time.

## Example

```julia
using SoftPack                                   # load the package

packing = pack(particles_number = 64, seed = 1)  # a small packing to write
write_packing(                                   # write one Packing to disk
    "packing.h5",                                # output path; HDF5 from the extension
    packing;                                     # the Packing; the ; starts the keywords
    compression = :gzip,                         # gzip every dataset
)                                                # end of write_packing call
```

## References

- **[HDF5jl]** JuliaIO. *HDF5.jl documentation*. <https://juliaio.github.io/HDF5.jl/stable/>. Accessed 2026-11-18.
- **[h5py]** The h5py developers. *Datasets, h5py documentation*. <https://docs.h5py.org/en/stable/high/dataset.html>. Accessed 2026-11-18.
