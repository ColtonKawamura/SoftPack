# `rattlers_criteria`

*Up:* [Available options](../index.md)

A rattler is a particle that carries no load [Xiong2019], [Gilabert2007]: it touches too few neighbors, or its
contacts are arranged so that no combination of forces inside the friction cones can hold
it. Rattlers are part of the packing but not part of its backbone, and leaving them in
distorts the coordination number, so SoftPack marks them and reports the packing fraction
and coordination of the remaining particles.

![The default packing with its rattlers ringed](rattlers.png)

*The default 256-disk packing at $P = 10^{-4}$ with the twelve rattlers of `ContactCount()` ringed. A rattler is not a particle without neighbors: it is one whose contacts cannot carry a load, so it drops out of the coordination number. The packing fraction is reported for all particles and the coordination number for the remaining backbone, $z = 4.016$ here.*

Every rule in this section works the same way: build the effective contact network, remove
the particles that do not have enough contacts, rebuild without them, and repeat until
nothing changes. Removing a particle takes a contact away from its neighbors, which can
push them below the threshold in turn, so the removal cascades. The flags of every particle
are written to the file even when the remaining ones are what the main datasets hold.

`nothing` removes no particle at all, which is useful for debugging a rule or for keeping a
dilute packing intact.

## Call

```julia
pack(                                   # run the packing
    rattlers_criteria = ContactCount()  # remove particles with too few contacts (default)
)                                       # end of pack call
```

**Default:** `ContactCount()`

## Choices

| Choice | Default | Rule |
|:---|:---|:---|
| [`ContactCount()`](ContactCount.md) | **default** | fewer than $D+1$ contacts frictionless, fewer than 2 with friction |
| [`TwoContact()`](TwoContact.md) |  | two or fewer contacts |
| [`ForceFloor()`](ForceFloor.md) |  | contacts below a fraction of the mean force do not count |
| [`Unresolved()`](Unresolved.md) |  | contacts below the convergence tolerance do not count |
| [Your own rule function](custom_rule.md) |  | any function of the packing |
| `nothing` |  | remove none |
| [`find_rattlers()`](find_rattlers.md) |  | apply any rule to a finished packing |

## Parameter combinations

```julia
pack(                                 # run the packing
    rattlers_criteria = TwoContact()  # remove two-contact particles
)                                     # end of pack call
```

- `rattlers_criteria = TwoContact()` — every particle with two or fewer contacts is removed, whether or not its friction cones could hold it; see [`TwoContact()`](TwoContact.md).

```julia
pack(                                 # run the packing
    rattlers_criteria = ForceFloor()  # a force threshold instead of a count
)                                     # end of pack call
```

- `rattlers_criteria = ForceFloor()` — a contact carries the particle only if its force exceeds a fraction of the mean; see [`ForceFloor()`](ForceFloor.md).

```julia
pack(                                 # run the packing
    rattlers_criteria = Unresolved()  # unresolved contacts do not count
)                                     # end of pack call
```

- `rattlers_criteria = Unresolved()` — contacts below the convergence tolerance do not count toward the degree; see [`Unresolved()`](Unresolved.md).

```julia
pack(                            # run the packing
    rattlers_criteria = nothing  # remove no rattlers
)                                # end of pack call
```

- `rattlers_criteria = nothing` — no particle is removed, so `packing.is_rattler` is empty.

## Example

```julia
using SoftPack                         # load the package

packing = pack(                        # run the packing
    rattlers_criteria = ContactCount(  # remove particles with too few contacts
        use_cone_test = true,          # also apply the friction-cone test
    ),                                 # end of ContactCount call
    particles_number = 256,            # number of particles
    seed = 1,                          # fixed random seed
)                                      # end of pack call
count(packing.is_rattler)              # number of rattlers
```

## References

- **[Xiong2019]** Fansheng Xiong, Philip Wang, Abram H. Clark, Thibault Bertrand, Nicholas T. Ouellette, Mark D. Shattuck, Corey S. O’Hern (2019). *Comparison of shear and compression jammed packings of frictional disks*. Granular Matter **21**, 109. [doi:10.1007/s10035-019-0964-9](https://doi.org/10.1007/s10035-019-0964-9).
- **[Gilabert2007]** F. A. Gilabert, J.-N. Roux, A. Castellanos (2007). *Computer simulation of model cohesive powders: Influence of assembling procedure and contact laws on low consolidation states*. Physical Review E **75**, 011303. [doi:10.1103/physreve.75.011303](https://doi.org/10.1103/physreve.75.011303).
