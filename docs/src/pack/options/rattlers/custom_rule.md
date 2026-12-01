# Your own rule function

*Up:* [`rattlers`](index.md)

`rattlers` also accepts a function. It is called with the finished `Packing` and must
return one value per particle, truthy for a rattler:

A `BitVector` or a `Vector{Bool}` of length `N` is the natural return; anything that
`BitVector(...)` accepts works. The function sees the packing's `contacts` table,
`positions`, `forces`, `diameters`, `masses`, `box_side`, `settings` and the rest of the
`Packing` fields, so it can use the contact network, the forces, or both.

The function is applied once, as you wrote it: it is your job to repeat or cascade if the
rule needs it. To test a rule on a finished packing without repacking, use
[`find_rattlers(packing, rule)`](find_rattlers.md).

## Call

```julia
pack(                   # run the packing
    rattlers = my_rule  # your own function of the Packing
)                       # end of pack call
```

- `rattlers = my_rule` — any function of the finished `Packing` that returns one truthy value per particle.
- A `BitVector` or `Vector{Bool}` of length $N$ is the natural return.
- It is applied once, as written: repeating or cascading the rule is up to the function.

## Example

```julia
using SoftPack                             # load the package

packing = pack(                            # run the packing
    rattlers = p -> p.forces[1, :] .== 0,  # x force per particle
    particles_count = 256,                 # number of particles
    seed = 1,                              # fixed random seed
)                                          # end of pack call
count(packing.rattlers)                    # number of rattlers
```
