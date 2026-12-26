# Your own rule function

*Up:* [`rattlers_criteria`](index.md)

`rattlers_criteria` also accepts a function. It is called with the finished `Packing` and must
return one value per particle, truthy for a rattler:

A `BitVector` or a `Vector{Bool}` of length `N` is the natural return; anything that
`BitVector(...)` accepts works. The function sees the packing's `contacts_table` table,
`positions`, `forces`, `diameters`, `masses`, `length_box_side`, `settings` and the rest of the
`Packing` fields, so it can use the contact network, the forces, or both.

The function is applied once, as you wrote it: it is your job to repeat or cascade if the
rule needs it. To test a rule on a finished packing without repacking, use
[`find_rattlers(packing, rattlers_criteria)`](find_rattlers.md).

## Call

```julia
pack(                            # run the packing
    rattlers_criteria = my_rule  # your own function of the Packing
)                                # end of pack call
```

- `rattlers_criteria = my_rule` — any function of the finished `Packing` that returns one
  truthy value per particle.
- A `BitVector` or `Vector{Bool}` of length $N$ is the natural return.
- It is applied once, as written: repeating or cascading the rule is up to the function.

## Example

```julia
using SoftPack                             # load the package

packing = pack(                                     # run the packing
    rattlers_criteria = p -> p.forces[1, :] .== 0,  # x force per particle
    particles_number = 256,                         # number of particles
    seed = 1,                                       # fixed random seed
)                                                   # end of pack call
count(packing.is_rattler)                           # number of rattlers
```
