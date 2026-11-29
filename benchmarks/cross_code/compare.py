"""Evaluate a SoftPack data file in LAMMPS and compare what it computes.

Usage: compare.py <directory> <tag>

Reads <tag>.lammps, <tag>_particles.csv and <tag>_contacts.csv written by
benchmarks/cross_code.jl, runs LAMMPS with the pair coefficients the file's own
header asks for, and prints what the Julia driver reads back:

    max |datom| / <f_n> = ...
    pressure relative = ...

Per-atom forces and the virial pressure, not per-pair forces: every contact force
acts on two particles, so a wrong one shows up in both net forces, and the
pressure is a sum of positive contact contributions, so the pair of checks
together cannot hide behind a cancellation. LAMMPS's `compute pair/local` reports
zero for `pair_style granular` (its `single()` leaves the force empty on a
zero-step run), so the per-pair route is not available.
"""
import sys

import numpy as np
from lammps import lammps

directory, tag = sys.argv[1], sys.argv[2]
data = f"{directory}/{tag}.lammps"

lines = open(data).read().splitlines()
coeffs = [line[1:].strip() for line in lines if line.startswith("# pair_coeff")]
zlo = [float(line.split()[0]) for line in lines if "zlo zhi" in line][0]
two_d = zlo < 0.0

lmp = lammps(cmdargs=["-log", "none", "-screen", "none"])
lmp.command("units lj")
if two_d:
    lmp.command("dimension 2")
lmp.command("atom_style sphere")
lmp.command("comm_modify vel yes")
lmp.command("boundary p p p")
lmp.command(f"read_data {data}")
lmp.command("pair_style granular")
for coeff in coeffs:
    lmp.command(coeff)
lmp.command("run 0 post no")

# the force array covers local and ghost atoms; only the owned ones are the packing
nlocal = lmp.extract_global("nlocal")
atoms = np.array(lmp.numpy.extract_atom("f"))[:nlocal]
ids = np.array(lmp.numpy.extract_atom("id"))[:nlocal]
order = np.argsort(ids)
atom_force = atoms[order]

reference = np.loadtxt(f"{directory}/{tag}_particles.csv", delimiter=",", skiprows=1)
reference = reference[np.argsort(reference[:, 0])]
atom_diff = np.abs(atom_force[:, :3] - reference[:, 4:7])

contacts = np.loadtxt(f"{directory}/{tag}_contacts.csv", delimiter=",", skiprows=1)
scale = contacts[:, 3].mean()

header = [line for line in lines if line.startswith("# diameter_reference")][0]
softpack_pressure = float(header.split("pressure ")[1].split()[0])
lmp_pressure = lmp.get_thermo("press")
pressure_gap = abs(lmp_pressure - softpack_pressure) / softpack_pressure

print(f"atoms: {nlocal}, contacts: {len(contacts)}, <f_n>: {scale:.6e}")
print(f"atom forces: max |datom| = {atom_diff.max():.3e}, "
      f"mean |f| = {np.abs(reference[:, 4:7]).mean():.3e}")
print(f"pressure: softpack {softpack_pressure:.6e}, lammps {lmp_pressure:.6e}")
print(f"max |datom| / <f_n> = {atom_diff.max() / scale:.3e}")
print(f"pressure relative = {pressure_gap:.3e}")
