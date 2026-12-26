# Shear stability at finite pressure

*Up:* [Benchmarks](index.md)

A packing can sit in mechanical equilibrium with a positive pressure and still be unstable
to shear. [DagoisBohy2012] showed that compression-only protocols — packings made by
inflating particles or shrinking a fixed box, which is what `pack()` does — produce such
"improperly jammed" states, and that the fraction of them reaches one near jamming. This
page checks every packing `pack()` makes against that test.

## The test

For each packing the extended Hessian of the paper's Supplemental Material is assembled
from the `ContactTable` that `pack()` returns: the particle displacements (plus the spins,
when friction carries them), the two (2D) or five (3D) independent traceless symmetric
strains of the box, and their couplings. The shear modulus along a unit strain direction
$e$ is the Schur complement over the particle degrees of freedom,

$$G(e) = \frac{1}{V}\,e^T K_\text{red}\,e,
\qquad K_\text{red} = K_{ss} - K_{us}^T K_{uu}^{-1} K_{us},$$

the affine answer minus the non-affine relaxation, with the translations projected out of
$K_{uu}$. The smallest eigenvalue of the full extended matrix is $\lambda_\text{min}$, and
$G$ is positive definite in every direction exactly when $\lambda_\text{min} > 0$. Each
packing gets one of the paper's three verdicts: **I**, $G > 0$ everywhere; **II**,
$G < 0$ everywhere; **III**, $G$ changes sign with direction. `Walls` packings cannot be
tested — the box shape is not a degree of freedom of `pack()` — and are recorded with $z$
only.

Two conventions matter for reading the numbers. $N$ is the number of particles after the
rattlers are removed, as the paper's own footnote defines it, so $z_\text{iso} = 4 - 4/N$
uses that $N$ and the paper's "one excess contact" is $z = z_\text{iso} + 2/N$, that is
$N\Delta z^\text{CO} = 2$. And $G$ is the Supplemental Material's
$G = q^T K q/(\gamma^2 V)$ with $\gamma$ the amplitude along a unit strain tensor: with the
orthonormal strain basis used here that is twice the engineering-shear modulus, and the
paper's own axes use the same definition. Verdicts at
$|\lambda_\text{min}| < 10^{-9}$ (a mechanism, not a modulus) are counted as marginal.

The frictionless rows, which are the paper's case, are exact: the particle block matches
finite differences of the forces in `src/contacts.jl` to $10^{-10}$ in 2D and 3D, and the
strain coupling and strain block — which set every $G$ — below $2\times10^{-10}$ on a 2D
Hookean lattice and the 3D Mindlin lattice (the `selftest` mode of the run script). The production
options are asserted identical to the fully checked ones wherever nothing slides and no
rattler is present. The frictional rows are an extension beyond the paper: Cundall-Strack
and Mindlin springs are not conservative, so those verdicts describe the conservative
spring part of the frictional model.

## Flow

`shear_modulus.jl` makes the packings and asks each one the question above;
`shear_modulus_analyze.jl` turns the rows into the figures and tables below.

```mermaid
flowchart TD
    CMD(["<code>shear_modulus.jl</code><br>the benchmark: make packings with <code>pack()</code>,<br>then ask each one whether it resists shear"]) --> MODE{"which mode?"}

    MODE -- "selftest" --> STX["<code>run_selftest()</code><br>check that the Hessian blocks the check uses<br>are the Hessian of the code's own contact forces"]
    STX --> OK0(["blocks match the forces to 1e-10:<br>the check measures the right thing"])

    MODE -- "paper" --> PAP["<code>run_block_paper()</code><br>the paper's grid: 2D periodic Hookean<br>frictionless packings, sizes 16 to 1024,<br>pressures 1e-6 to 1e-2, several seeds each"]
    MODE -- "grid" --> GRD["<code>run_block_grid()</code><br>the factorial sweep: every combination of<br>the pack() axes, 2470 packings"]
    MODE -- "all" --> GRD
    PAP --> PACK["<code>pack()</code><br>one packing: compress the box and<br>relax the particles at a fixed shape"]
    GRD --> OBS["<code>observe_grid_attempt()</code><br>hang the check on every packing<br>the sweep produces"]

    PACK --> CHK
    OBS --> CHK["<code>check_shear_stability(packing)</code><br>does this packing resist shear?"]

    CHK --> HB["<code>assemble_hessian_blocks(packing)</code><br>contact by contact: the normal spring and its<br>prestress, the columns that tie a particle to<br>a strain, and the strain block"]
    HB --> PROJ["project out the translations<br>drop the D rigid motions of the box, so the<br>particle block can be inverted"]
    PROJ --> LAM["lambda_min<br>the smallest curvature of the whole energy<br>surface, particles and box shape together"]
    LAM --> KRED["<code>stiffness_strain_relaxed</code>, the Schur complement K_red<br>for one shear direction, let the particles<br>relax: affine stiffness minus the<br>non-affine relaxation"]
    KRED --> GE["<code>eigvals(stiffness_strain_relaxed)</code><br>the extreme shear moduli over all<br>directions: the smallest and the largest"]
    GE --> VER{"what sign pattern?"}
    VER -- "smallest above zero" --> T1(["type I: resists shear in every direction"])
    VER -- "largest below zero" --> T2(["type II: fails in every direction"])
    VER -- "changes sign" --> T3(["type III: fails in some directions"])
    CHK -.-> NA(["type na: a Walls box has no shape<br>degree of freedom, so only the contact<br>number is recorded"])

    T1 --> ROW["<code>write_shear_row()</code><br>one row per packing: the moduli, the contact<br>number, lambda_min and the type"]
    T2 --> ROW
    T3 --> ROW
    ROW --> CSV(["shear_modulus.csv"])
    CSV --> AN["<code>shear_modulus_analyze.jl</code><br>read the rows and build the page"]
    AN --> F1["<code>draw_figure_fraction()</code><br>the fraction of packings with a negative<br>modulus against the excess contact number"]
    AN --> F2["<code>draw_figure_eigenvalue()</code><br>lambda_min against the smallest modulus:<br>the right-bottom quadrant stays empty"]
    AN --> TB["<code>print_paper_table()</code>, <code>print_family_table()</code><br>the numbers the page quotes"]

    classDef success fill:#14532d,stroke:#4ade80,color:#ffffff
    classDef failure fill:#7f1d1d,stroke:#f87171,color:#ffffff
    classDef skip fill:#111827,stroke:#9ca3af,color:#ffffff,stroke-dasharray:6 3
    class OK0,T1 success
    class T2,T3 failure
    class NA skip
```

## The paper's collapse

![Fraction of packings with G < 0 against N dz](fig5_shear_fraction.svg)

*One point per system size $N$ and target pressure $P$ (2D, periodic, Hookean, frictionless,
bidisperse; 20 seeds below $N = 256$, 10/8/5 above), converged packings only. The fraction
of packings with a direction in which $G < 0$ reaches one as the excess contact number
$N\Delta z^\text{CO}$ approaches its jamming value of two (one excess contact) and falls as
excess contacts are added, with larger $N$ needing lower pressure.*

At low pressure the contact number lands on the paper's isostatic count with one excess
contact, $z = 4 - 2/N$: the mean $N\Delta z$ is $2.0$ at $P = 10^{-6}$ to $10^{-4}$ for
every $N$ with converged data. The paper's own low-pressure corner is out of reach of this
run: 57 of the 515 runs stall at the Float64 force floor before reaching the target
pressure (every one at $P \le 10^{-4}$ with $N \ge 64$). Counted in, those stalled runs
push the low-pressure large-$N$ cells up ($N = 512$, $P = 10^{-5}$: $0.00 \to 0.75$;
$N = 1024$, $P = 10^{-4}$: $0.00 \to 0.40$); the table quotes the converged population,
which is the one comparable to the paper's ensemble.

## Every periodic combination

The factorial sweep ([Tested combinations](../reference/coverage.md)) was rerun with this
check attached to every packing it makes: every discrete combination of the `pack()` axes
at $N = 32$ (2D) and $N = 64$ (3D), 2470 packings.

| family | verdicts | I | II | III | fraction $G < 0$ |
|---|---:|---:|---:|---:|---:|
| 2D Periodic Hertzian CundallStrack | 30 | 29 | 0 | 1 | 0.03 |
| 2D Periodic Hertzian Mindlin | 14 | 12 | 1 | 1 | 0.14 |
| 2D Periodic Hertzian frictionless | 15 | 7 | 0 | 8 | 0.53 |
| 2D Periodic Hookean CundallStrack | 158 | 105 | 22 | 31 | 0.34 |
| 2D Periodic Hookean frictionless | 238 | 116 | 47 | 75 | 0.51 |
| 3D Periodic Hertzian CundallStrack | 28 | 24 | 0 | 4 | 0.14 |
| 3D Periodic Hertzian Mindlin | 16 | 13 | 1 | 2 | 0.19 |
| 3D Periodic Hertzian frictionless | 11 | 3 | 0 | 8 | 0.73 |
| 3D Periodic Hookean CundallStrack | 139 | 68 | 29 | 42 | 0.51 |
| 3D Periodic Hookean frictionless | 185 | 11 | 9 | 165 | 0.94 |

*Every periodic family contains improperly jammed packings; the frictionless ones, which
are the paper's ensemble, are the worst, and friction reduces the fraction in every
dimension. The `Walls` families (1220 packings) cannot be tested. These fractions include
every row with a verdict, nonconverged rows included — the grid rows are deliberate
interaction tests — unlike the converged-only paper table above.*

## The paper's rule holds

![lambda_min against G_min](fig6_shear_lambda.svg)

*Smallest extended-Hessian eigenvalue against the smallest $G$ over directions, converged
paper-block rows with $P \le 10^{-4}$. The right-bottom quadrant — $\lambda_\text{min} > 0$
with $G < 0$ — is empty.*

Across the 1260 resolved periodic rows no packing has $\lambda_\text{min} > 0$ and
$G < 0$, so the paper's sufficient condition holds in every case. 112 type I packings sit
at $\lambda_\text{min} \le 0$; that is allowed, since a positive $\lambda_\text{min}$
guarantees $G > 0$ but a negative one does not forbid it.

## Reproduce

The run script, the analysis script and the raw CSV are in
[`benchmarks`](https://github.com/ColtonKawamura/SoftPack/tree/main/benchmarks):

```
julia --project=. benchmarks/shear_modulus.jl selftest   # the Hessian against the forces
julia --project=. benchmarks/shear_modulus.jl all        # grid, then paper
julia --project=. benchmarks/shear_modulus_analyze.jl    # figures and tables
```

## References

- **[DagoisBohy2012]** Simon Dagois-Bohy, Brian P. Tighe, Johannes Simon, Silke Henkes, Martin van Hecke (2012). *Soft-sphere packings at finite pressure but unstable to shear*. Physical Review Letters **109**, 095703. [doi:10.1103/PhysRevLett.109.095703](https://doi.org/10.1103/PhysRevLett.109.095703).
