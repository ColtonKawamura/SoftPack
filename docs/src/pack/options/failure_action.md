# `failure_action`

*Up:* [Available options](index.md)

What a run does when it stops without converging. The default is a **SoftPack choice**.

| Choice | Default | Behavior |
|:---|:---|:---|
| `:warn` | **default** | log a warning and return the packing with `converged = false` |
| `:error` |  | throw an error instead |

The default returns the packing because a run that stopped at `steps_number_max` or `:uphill_steps_number_max`
still holds a physically meaningful state, and because a batch of seeds should not die on
one bad one: the results say which runs failed and the caller decides what to do.

`:error` is the choice for a production run where a failed packing must not enter an
ensemble silently.

## Call

```julia
pack(                       # run the packing
    failure_action = :warn  # warn and return (default)
)                           # end of pack call
```

**Default:** `:warn`

## Options

| Choice | Default |
|:---|:---|
| `:warn` | **default** |
| `:error` |  |

## Parameter combinations

```julia
pack(                        # run the packing
    failure_action = :error  # throw instead of returning
)                            # end of pack call
```

- `failure_action = :error` — a run that does not converge throws instead of returning a packing with `converged = false`.
- That is what a batch job wants: a failed run should not be written to disk as if it were a packing.

## Example

```julia
using SoftPack                # load the package

packing = pack(               # run the packing
    failure_action = :error,  # throw PackingError instead of warning
    particles_number = 256,   # number of particles
    seed = 1,                 # fixed random seed
)                             # end of pack call
```
