# Handing a packing to LAMMPS

*Up:* [SoftPack](index.md)

`pack()` gives you a packing in memory and [SoftPack's own file](write_packing/index.md)
keeps everything about it. This page is about the step after that: starting a *dynamics*
study from the packing, in LAMMPS, without retyping anything.

```julia
packing = pack(dimension = 3, particles_number = 512)
write_lammps("packing.lammps", packing)
```

## The file LAMMPS reads

`write_lammps()` writes a LAMMPS data file for `atom_style sphere`:

- One atom type per distinct diameter, smallest first. A bidisperse packing gets two
  types, so every pair combination can be given coefficients.
- The box, with a unit-thickness slab in `z` for a two-dimensional packing, which is what
  a 2D LAMMPS run wants.
- The particles as `id type diameter density x y z ix iy iz`; the density is the one that
  reproduces the particle's mass, so `EqualMass` and `Density` packings both arrive with
  the masses SoftPack used.
- A `Velocities` section at zero: a packing is handed over at the start of a study, not
  in the middle of one.

The header of the file records the SoftPack version, commit and design revision, the
packing's own results, and the `pair_style`/`pair_coeff` lines that reproduce its contact
law, so the receiving input script cannot quietly use a different one:

```
# SoftPack 0.1.0-DEV e1caa76..., design a182e1f...
# diameter_reference 1.0 fraction_packing 0.6354 pressure 0.0001 contacts_number_per_particle 6.1 seed 1
# pair_style granular
# pair_coeff 1 1 hooke 1.0 0.0 tangential linear_nohistory 0.0 0.0
```

## The input script

```lammps
units lj
atom_style sphere
comm_modify vel yes
boundary p p p
read_data packing.lammps
pair_style granular
pair_coeff * * hooke 1.0 0.0 tangential linear_nohistory 0.0 0.0
run 0                # the forces here are the packing's own forces
```

Add the damping, friction, gravity or integration you want from there. Set up this way the
`run 0` forces are the packing's forces, which is what the cross-code check below relies
on.

## The one convention that needs translating

LAMMPS's `hertz` model carries the contact curvature,
$F = k\sqrt{R_i R_j/(R_i + R_j)}\,\delta^{3/2}$. SoftPack's Hertzian law is one stiffness
for every pair, $F = k\,\delta^{3/2}$ (design §2, next to O'Hern's size-scaled stiffness).
`write_lammps` divides the stiffness by that factor for each type combination and prints
the resulting numbers, so a Hertzian packing reproduces SoftPack's forces rather than
LAMMPS's default reading of the same number. Hookean needs no translation.

## Is it the same physics? Yes, and here is the check

[Benchmarks](benchmarks/index.md) has the cross-code comparison: three packings, the
same contact laws in both codes, every force compared. The per-atom forces and the virial
pressure agree to about $10^{-11}$ of the mean contact force and $10^{-14}$ relative in
the pressure.

Friction is not exported: the file carries the normal law, and says so in its header when
the packing has a friction model. Reproducing the tangential spring in LAMMPS needs the
`linear_history` model with the match stiffness and the same history convention, which is
a larger piece of work than a data file.