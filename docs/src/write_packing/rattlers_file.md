# `rattlers_file`

*Up:* [`write_packing()`](index.md)

The main file holds the particles that remain after the rattler rule. The second file is a **SoftPack choice**. `rattlers_file = true`
writes a second file with *every* particle and an `is_rattler` flag, so the removed ones are
not lost:

The second path is derived from the first: `packing.h5` gives `packing_rattlers.h5` in the
same directory, and a path without an extension gets `_rattlers` at the end. With
`format = :csv` the second file follows the same rule.

## Call

```julia
write_packing(              # write one Packing to disk
    "my_packing.h5",        # output path
    my_packing;             # the Packing to write
    rattlers_file = false,  # write only the remaining particles (default)
)                           # end of write_packing call
```

**Default:** `false`

## Choices

| Choice | Default |
|:---|:---|
| `false` | **default** |
| `true` |  |

## Parameter combinations

```julia
write_packing("my_packing.h5", my_packing; rattlers_file = true)
```

- `rattlers_file = true` — a second file, `my_packing_rattlers.h5`, holds every particle with an `is_rattler` flag.
- With `format = :csv` the second file follows the same naming rule, so the removed particles are never lost.

## Example

```julia
using SoftPack                                   # load the package

packing = pack(particles_number = 64, seed = 1)  # a small packing to write
write_packing(                                   # write one Packing to disk
    "packing.h5",                                # output path; HDF5 from the extension
    packing;                                     # the Packing; the ; starts the keywords
    rattlers_file = true,                        # also write every particle with a flag
)                                                # end of write_packing call
```
