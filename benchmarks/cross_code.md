# Cross-code check: does LAMMPS compute the same forces as SoftPack?

**Build:** `ColtonKawamura/SoftPack` at `main`, Julia 1.12.7, LAMMPS 22 Jul 2025
(conda-forge), one thread.

**Question.** The jamming and friction benchmarks show that SoftPack's *packings* match
the published statistics. They cannot show that the *force law* matches: two codes can
agree on the packing fraction and the coordination number while disagreeing on every
contact. So: fixed configurations, same contact law, every force compared.

## How

`benchmarks/cross_code.jl` makes three packings, writes each as a LAMMPS data file
(`write_lammps`), writes the contact forces SoftPack computed, and hands the file to
LAMMPS, which evaluates the forces at zero steps with the pair coefficients the file's
own header names. `benchmarks/cross_code/compare.py` then compares LAMMPS's per-atom
forces with SoftPack's, and its virial pressure with the one recorded in the file.

Two checks, not one: every contact force acts on two particles, so a wrong one shows up
in both net forces; and the pressure sums positive contact contributions, so it cannot
hide behind a cancellation. That mattered — the first run of the Hertzian case had the
stiffness conversion inverted, and the per-atom forces still agreed to 5.6e-9 of the mean
contact force while the pressure was off by a factor four, because a minimized packing's
net forces are themselves nearly zero. The pressure caught it.

## Results

| Case | $N$ | contacts | max $|\Delta f|/\langle f_n\rangle$ | pressure, relative |
|---|---|---|---|
| 3D, Hookean, monodisperse | 512 | 1538 | 1.4e-11 | 3.1e-14 |
| 2D, Hookean, bidisperse, actual packing | 256 | 490 | 8.9e-12 | 6.0e-14 |
| 3D, Hertzian, monodisperse | 512 | 1657 | 1.2e-12 | 6.8e-16 |

All three cases are the *default* SoftPack protocol stopped at $P = 10^{-4}$: a real
jammed configuration, not a hand-built overlap.

## The one convention that needs translating

LAMMPS's `hertz` model carries the contact curvature: $F = k \sqrt{R_i R_j/(R_i+R_j)}\,\delta^{3/2}$.
SoftPack's Hertzian law is one stiffness for every pair, $F = k\,\delta^{3/2}$, which is
the choice design §2 records next to O'Hern's size-scaled stiffness. `write_lammps`
therefore divides the stiffness by that factor for each type combination, and says so in
the file header. Hookean needs no translation: both codes compute $F = k\delta$.

## Reproduction

```
# a Python with the LAMMPS module, e.g. conda-forge `lammps`
SOFTPACK_LAMMPS=$(which python) julia --project=. benchmarks/cross_code.jl /tmp/cross
```

Without `SOFTPACK_LAMMPS` the script still writes the data files, so the exporter can be
inspected on a machine with no LAMMPS.
