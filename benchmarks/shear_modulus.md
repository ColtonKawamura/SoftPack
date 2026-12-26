# Shear stability check

`shear_modulus.jl` asks, of every packing `pack()` makes, the question of Dagois-Bohy,
Tighe, Simon, Henkes and van Hecke, *Soft-sphere packings at finite pressure but unstable to
shear*, PRL **109**, 095703 (2012): is the packing stable against shear in **every**
direction? A compression-only packing sits at a minimum of the energy with respect to the
particle positions, but the box shape was never allowed to relax, so it can be unstable to
shear along some directions while its pressure and bulk modulus stay positive.

## What it computes

For each packing, the extended Hessian of the paper's Supplemental Material is assembled
from the `ContactTable` that `pack()` already returns: the particle block (and the spins,
when friction carries them), the coupling to the two (2D) or five (3D) independent
traceless symmetric strains of the box, and the strain block. The shear modulus along a
unit strain direction $e$ is the Schur complement

$$G(e) = \frac{1}{V}\,e^T K_\text{red}\,e,
\qquad K_\text{red} = K_{ss} - K_{us}^T K_{uu}^{-1} K_{us},$$

the affine answer minus the non-affine relaxation, with the translations projected out of
$K_{uu}$. The smallest eigenvalue of the full extended matrix is $\lambda_\text{min}$; $G$
is positive definite in every direction exactly when $\lambda_\text{min} > 0$. In 2D the
strain directions cover the whole unit circle of strain space and in 3D all unit strain
tensors, so the extremes of $G$ are eigenvalues of $K_\text{red}$, not sampled angles.
Each packing gets one of the paper's three verdicts:

| type | meaning |
|:--|:--|
| I | $G > 0$ in every direction: truly jammed in the paper's sense |
| II | $G < 0$ in every direction |
| III | $G$ changes sign with direction: improperly jammed |
| na | `Walls` boundary: the box shape is not a degree of freedom of `pack()`, so only $z$ is recorded |

The normal contact blocks carry $k_n\,n n^T$ and the prestress term $(f_n/r)(I - n n^T)$,
the exact second derivative of the soft-sphere energy. The tangential blocks carry
$k_t\,J^T J$ with the lever arms of the contact table; a sliding contact contributes no
tangential stiffness. The frictionless rows, which are the paper's case, are exact: the
`selftest` mode checks the particle block against finite differences of the forces in
`src/contacts.jl` ($10^{-10}$ in 2D and 3D) and the strain coupling and strain block
against finite differences of the same forces on a 2D Hookean lattice and the 3D Mindlin
lattice (below $2\times10^{-10}$), and asserts the production options identical to the
fully checked ones wherever nothing slides. Frictional rows are an extension beyond the paper:
Cundall-Strack/Mindlin springs are not conservative (the code projects the stored
tangential stretch onto the turning contact plane), so those verdicts describe the
conservative spring part of the frictional model.

Conventions: $N$ is the number of particles after the rattlers are removed, as the paper's
footnote has it, so one excess contact is $z = z_\text{iso} + 2/N$ and
$N\Delta z^\text{CO} = 2$; $G$ is the Supplement's $G = q^T K q/(\gamma^2 V)$, twice the
engineering-shear modulus; verdicts at $|\lambda_\text{min}| < 10^{-9}$ are marginal.

## The two blocks

| block | packings | what it runs |
|:--|--:|:--|
| `grid` | 2470 | every packing-producing attempt of `factorial.jl` (the 2480 attempts less the ten `write_packing` rows), through its `ATTEMPT_OBSERVER` hook: the same grid, not a copy of it |
| `paper` | 515 | the paper's own 2D grid: $N \in \lbrace 16 \dots 1024 \rbrace$, $P \in \lbrace 10^{-6} \dots 10^{-2} \rbrace$, 20/20/20/20/10/8/5 seeds |

The `grid` block includes the 18 documented geometric refusals and 1281 nonconverged rows
of the factorial sweep: a refused attempt has no packing and contributes a row with no
numbers, a nonconverged one still gets a verdict.

## Running it

```
julia --project=. benchmarks/shear_modulus.jl selftest   # the Hessian against the forces
julia --project=. benchmarks/shear_modulus.jl all        # grid, then paper
julia --project=. benchmarks/shear_modulus_analyze.jl    # figures and the tables below
```

One CSV row per packing, appended as soon as the row ends: `block`, `index_attempt`, `name`,
`status`, `detail`, `seconds_pack`, `seconds_check`, `dimension`, `particles_number`,
`rattlers_number`, `pressure`, `fraction_packing`, `contacts_number_per_particle`,
`contacts_number_excess_per_particle`, `contacts_number_excess`, `components_number_free`,
`eigenvalue_min`, `modulus_shear_min`, `modulus_shear_max`, `modulus_shear_mean`,
`law_contact`, `friction_model`, `boundary`, `shear_type`.

## What the run found

2985 packings were judged: 2470 from the grid block (the 2480 attempts minus the ten
`write_packing` rows of the recording block, which make no packing) and 515 from the paper
block. 834 grid rows carry a verdict (388 type I, 109 type II, 337 type III); the other
1220 grid rows are `Walls` packings, where the box shape is not a degree of freedom and
only $z$ is recorded, and 398 have no contact network to test. 50 of the 834 verdicts sit
at $|\lambda_\text{min}| < 10^{-9}$ (a mechanism, not a modulus) and are counted as
marginal.

### The paper's collapse reproduces

![Fraction of packings with G < 0 against N dz](fig5_shear_fraction.svg)

*One point per system size $N$ and target pressure $P$, converged packings only: the
fraction of packings with a direction in which $G < 0$, against the excess number of
contacts $N\Delta z^\text{CO}$. The fraction reaches one as $N\Delta z \to 2$ and falls as
the packing gains excess contacts, with larger $N$ needing lower $P$ — the paper's
Fig. 4, reproduced.*

| $N$ | $P = 10^{-6}$ | $10^{-5}$ | $10^{-4}$ | $10^{-3}$ | $10^{-2}$ |
|---:|---:|---:|---:|---:|---:|
| 16 | 1.00 | 1.00 | 1.00 | 0.95 | 0.70 |
| 32 | 1.00 | 1.00 | 0.95 | 0.70 | 0.50 |
| 64 | 1.00 | 0.95 | 0.80 | 0.30 | 0.55 |
| 128 | 1.00 | 0.90 | 0.65 | 0.55 | 0.15 |
| 256 | — | 0.33 | 0.70 | 0.60 | 0.00 |
| 512 | — | 0.00 | 0.50 | 0.00 | 0.00 |
| 1024 | — | — | 0.00 | 0.20 | 0.00 |

*Fraction of converged packings with $G < 0$ along some direction. The low-pressure corner
of the paper's grid is out of reach of this run: 57 of the 515 runs stall at the Float64
force floor before reaching the target pressure (every one at $P \le 10^{-4}$ with
$N \ge 64$, a $2\times10^5$-step budget). Counted in, those stalled runs push the
low-pressure large-$N$ cells up ($N = 512$, $P = 10^{-5}$: $0.00 \to 0.75$; $N = 1024$,
$P = 10^{-4}$: $0.00 \to 0.40$); the table quotes the converged population, which is the
one comparable to the paper's ensemble.*

At low pressure the contact number lands on the paper's isostatic count with one excess
contact, $z \to 4 - 2/N$: the mean $N\Delta z$ is $2.0$ at $P = 10^{-6}$ to $10^{-4}$ for
every $N$ with converged data, whose error is the seed spread round to two contacts.

### Every periodic combination family contains improper packings

| family | rows | verdicts | I | II | III | fraction $G < 0$ | marginal |
|---|---:|---:|---:|---:|---:|---:|---:|
| 2D Periodic Hertzian CundallStrack | 33 | 30 | 29 | 0 | 1 | 0.03 | 0 |
| 2D Periodic Hertzian Mindlin | 17 | 14 | 12 | 1 | 1 | 0.14 | 0 |
| 2D Periodic Hertzian frictionless | 16 | 15 | 7 | 0 | 8 | 0.53 | 0 |
| 2D Periodic Hookean CundallStrack | 243 | 158 | 105 | 22 | 31 | 0.34 | 22 |
| 2D Periodic Hookean frictionless | 314 | 238 | 116 | 47 | 75 | 0.51 | 12 |
| 3D Periodic Hertzian CundallStrack | 30 | 28 | 24 | 0 | 4 | 0.14 | 0 |
| 3D Periodic Hertzian Mindlin | 18 | 16 | 13 | 1 | 2 | 0.19 | 0 |
| 3D Periodic Hertzian frictionless | 14 | 11 | 3 | 0 | 8 | 0.73 | 0 |
| 3D Periodic Hookean CundallStrack | 240 | 139 | 68 | 29 | 42 | 0.51 | 8 |
| 3D Periodic Hookean frictionless | 307 | 185 | 11 | 9 | 165 | 0.94 | 8 |

*Every family with a box-shape degree of freedom (Periodic) contains improperly jammed
packings. The `Walls` families (1220 rows) cannot be tested: the box shape is not a degree
of freedom of `pack()`. Friction moves the verdict the other way (the frictional rows are
the conservative spring model, an extension beyond the paper). These fractions include
every row with a verdict, nonconverged rows included — the grid rows are deliberate
interaction tests — unlike the converged-only paper table above.*

### The paper's rule holds

![lambda_min against G_min](fig6_shear_lambda.svg)

*Smallest extended-Hessian eigenvalue against the smallest $G$ over directions, converged
paper-block rows with $P \le 10^{-4}$. The right-bottom quadrant — $\lambda_\text{min} > 0$
with $G < 0$ — is empty, as the paper requires. 112 type I packings sit at
$\lambda_\text{min} \le 0$; that is allowed, since a positive $\lambda_\text{min}$ guarantees
$G > 0$ but a negative one does not forbid it.*

Across the 1260 resolved periodic rows, no packing has $\lambda_\text{min} > 0$ and
$G < 0$; the paper's sufficient condition holds in every case.
