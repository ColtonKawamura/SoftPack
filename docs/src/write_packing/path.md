# `path` and `format`

*Up:* [`write_packing()`](index.md)

The path is where the file goes; `format` picks what is written [HDF5jl], [h5py], [MATLABh5read].

| Choice | Default | What is written |
|:---|:---|:---|
| `format = :hdf5` | from `.h5` or `.hdf5` | one HDF5 file, read natively by Julia, Python and MATLAB |
| `format = :csv` | from `.csv` | two text files, `<base>_particles.csv` and `<base>_contacts.csv` |

The format follows the extension: `.h5` and `.hdf5` are HDF5, `.csv` is
CSV, and any other extension is an error. An explicit `format = :hdf5` or `format = :csv`
overrides the extension, for a path whose extension says nothing.

Later formats (XYZ, LAMMPS data) are on the [Roadmap](../roadmap.md).

## Call

```julia
write_packing("my_packing.h5", my_packing)  # HDF5, chosen by the .h5 extension
```

- `write_packing("my_packing.h5", my_packing)` — writes one HDF5 file; the extension picks the format.
- `.h5` and `.hdf5` write HDF5, `.csv` writes two text files, and any other extension is an error unless `format` is given.
- HDF5 is the default format, read natively by Julia, Python and MATLAB.

## HDF5 layout

| Group | Contents |
|:---|:---|
| `particles` | one 1-D dataset per column: `id` (0-based), `diameter`, `mass`, `position_x` …, `force_x` … |
| `contacts` | `particle_first`, `particle_second` (0-based; `particle_second = -1` marks a wall), `index_wall`, `overlap`, `force_normal`, `force_tangential`, `is_sliding` |
| `state` | every particle and the full dynamic state, enough for `restart_packing` |
| `snapshots` | `positions`, one column per snapshot, when `snapshots` was set |

The `particles` group holds the remaining particles after the rattler rule; with
`rattlers_file = true` the second file holds every particle and its flag.

## Parameter combinations

```julia
write_packing("my_packing.csv", my_packing)  # two CSV text files
```

- `.csv` writes `<base>_particles.csv` and `<base>_contacts.csv` instead of one HDF5 file.
- CSV loses the restart state, so a CSV run cannot be continued with `restart_packing`.

```julia
write_packing("out.dat", my_packing; format = :csv)  # format given explicitly
```

- `format = :csv` overrides an extension that says nothing, here `.dat`.
- Without it, `.dat` is an error rather than a guess.

## Example

```julia
using SoftPack                                   # load the package

packing = pack(particles_number = 64, seed = 1)  # a small packing to write
write_packing("packing.csv", packing)            # CSV from the extension
```

## References

- **[HDF5jl]** JuliaIO. *HDF5.jl documentation*. <https://juliaio.github.io/HDF5.jl/stable/>. Accessed 2026-11-18.
- **[h5py]** The h5py developers. *Datasets, h5py documentation*. <https://docs.h5py.org/en/stable/high/dataset.html>. Accessed 2026-11-18.
- **[MATLABh5read]** The MathWorks. *h5read: Read data from HDF5 dataset, MATLAB documentation*. <https://www.mathworks.com/help/matlab/ref/h5read.html>. Accessed 2026-11-18.
