# `PackParameters()`

*Up:* [`pack()`](index.md)

A `PackParameters` is one set of settings, built from the same keywords `pack()` takes. It
exists so a set of settings can be built once, inspected, reused, and passed to `pack`:

`pack(parameters)` validates the settings and runs exactly like `pack(; keywords...)` with the
same keywords. The result's `packing.settings` is the `PackParameters` of the run, and a
restart compares its stored copy with the new keywords. A restart given as a `PackParameters`
checks the settings you set the same way: a run-control setting is applied, and any other
setting raises an error, even when it is set to its default value.

The constructor stores the settings; `pack(parameters)` validates them before the run, so an
invalid setting raises an error at the call rather than after a minute of packing.

## The keywords

| Keyword | Default | Sets |
|:---|:---|:---|
| `dimension` | `2` | disks or spheres |
| `particles_number` | `256` | the number of particles |
| `particles_size_distribution` | `Bidisperse()` | how diameters are drawn |
| `particles_diameters` | `nothing` | an explicit list of diameters |
| `law_contact` | `Hookean()` | the normal force law |
| `friction_model` | `nothing` | the tangential model |
| `mass_rule` | `EqualMass()` | the masses |
| `target` | `Pressure(1e-4)` | the pressure to compress to |
| `boundary` | `Periodic()` | periodic box or walls |
| `initial_state` | `Dilute(0.25)` | where the run starts |
| `protocol` | `IsotropicCompression(1e-2)` | how the box shrinks |
| `convergence_criteria` | `RelativeForce(1e-8)` | when a minimization is done |
| `tolerance_pressure` | `1e-4` | the width of the pressure band |
| `steps_number_max` | `10^7` | the step cap |
| `failure_action` | `:warn` | what a failed run does |
| `restart_packing` | `nothing` | continue from a file |
| `restart_file` | `nothing` | save the state during the run |
| `algorithm` | `FIRE()` | the minimizer or dynamics |
| `timestep` | `CollisionTime()` | the starting step |
| `rattlers_criteria` | `ContactCount()` | which particles are rattlers |
| `seed` | `1` | the random seed |
| `snapshots` | `nothing` | store positions at intervals |
| `movie` | `nothing` | render a movie |

## Example

```julia
using SoftPack                # load the package

parameters = PackParameters(  # build one reusable set of settings
    dimension = 3,            # spheres in a cube
    particles_number = 512,   # number of particles
    seed = 7,                 # random seed of the run
)                             # end of PackParameters call
packing = pack(parameters)    # run the packing from those settings
packing.fraction_packing      # measured packing fraction
```
