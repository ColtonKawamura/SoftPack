# `ContactCount()`

*Up:* [`rattlers_criteria`](index.md)

Remove every particle that does not have enough contacts to be held [Xiong2019], [Gilabert2007]. Without
friction a particle needs $D + 1$ contacts: three in 2D and four in 3D. With friction two
are enough, because a pair of contacts inside the friction cones can hold it.

The rule is applied repeatedly. Each round rebuilds the network without the particles
already removed; a neighbor that drops below the threshold goes too, and the rounds stop
when a round changes nothing. Removing a particle takes contacts away from its neighbors,
so a packing just above its rigidity threshold can lose a chain of particles from one seed.

## Call

```julia
pack(                                   # run the packing
    rattlers_criteria = ContactCount()  # a floor on the contact count
)                                       # end of pack call
```

This is the same as calling:

```julia
pack(                                  # run the packing
    rattlers_criteria = ContactCount(  # a floor on the contact count
        use_cone_test = true,          # friction-cone test on two-contact particles
    )                                  # end of ContactCount call
)                                      # end of pack call
```

## Why it is the default

This is the default rule because it is the one that matches the isostatic argument: at low
pressure the backbone should have exactly the number of contacts that rigidity requires.

![Rattlers found by the contact-count rule](rattlers.png)

*The twelve particles `ContactCount()` removes from the default packing, ringed. On this packing the four built-in rules agree on the set; they separate on looser, frictional packings, where the contact count alone is not enough to decide whether a particle is held.*

## The cone test

With friction, a particle with exactly two contacts can only be held if its two contact
forces can point into the friction cones. The two contact directions enclose an angle
$\theta$, and a pair of forces inside the cones can only balance when

$$\theta \ge \pi - 2\arctan \mu.$$

With $\mu = 0.3$ that is $\theta \ge 146^\circ$: the two contacts must be nearly opposite.
A two-contact particle that fails the test is removed, because no force it can transmit
would hold it. `use_cone_test = true` (the default) applies it.

The cone test runs under every rule except `TwoContact()`, which removes two-contact
particles before the test could matter. It sees only contacts above the
rule's force floor, so a contact the rule has already declared broken cannot keep a
particle.

The cone test is also where a bug in an earlier version emptied whole frictional packings:
the direction from a particle to its contact point is $-n$ when the particle is the first
member of the pair and $+n$ when it is the second, and using $n$ for both mixed the angle
with its complement.

## Options

| Option | Default | Meaning |
|:---|:---|:---|
| `use_cone_test` | `true` | apply the friction-cone test to two-contact particles |

## Parameter combinations

```julia
pack(                                  # run the packing
    rattlers_criteria = ContactCount(  # a floor on the contact count
        use_cone_test = false,         # no friction-cone test
    )                                  # end of ContactCount call
)                                      # end of pack call
```

- `use_cone_test = false` — a two-contact particle is a rattler even when its friction cones could hold it.
- With friction that removes particles that are mechanically stable, so the default keeps the test on.

## Example

```julia
using SoftPack                         # load the package

packing = pack(                        # run the packing
    rattlers_criteria = ContactCount(  # the default contact-count rule
        use_cone_test = true,          # test the friction cones too
    ),                                 # end of ContactCount call
    particles_number = 256,            # number of particles
    seed = 1,                          # fixed random seed
)                                      # end of pack call
count(packing.is_rattler)              # number of rattlers
```

## References

- **[Xiong2019]** Fansheng Xiong, Philip Wang, Abram H. Clark, Thibault Bertrand, Nicholas T. Ouellette, Mark D. Shattuck, Corey S. O’Hern (2019). *Comparison of shear and compression jammed packings of frictional disks*. Granular Matter **21**, 109. [doi:10.1007/s10035-019-0964-9](https://doi.org/10.1007/s10035-019-0964-9).
- **[Gilabert2007]** F. A. Gilabert, J.-N. Roux, A. Castellanos (2007). *Computer simulation of model cohesive powders: Influence of assembling procedure and contact laws on low consolidation states*. Physical Review E **75**, 011303. [doi:10.1103/physreve.75.011303](https://doi.org/10.1103/physreve.75.011303).
