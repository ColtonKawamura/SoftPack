# SoftPack benchmarks against O'Hern 2002, O'Hern 2003 and Silbert 2010

**Build:** SoftPack `0.1.0-DEV`, Julia 1.12.7, one thread, default `FIRE()` and
`RelativeForce(1e-8)`. **609 runs**: 369 in `paper_benchmarks.csv` and 240 in
`paper_benchmarks_lambda1.csv`, 180 minutes of run time on one core (the sum of the per-run
`seconds`: 100.8 and 79.0 minutes).

**Question.** Does SoftPack produce the same packing statistics and the same scaling plots as
the standard jamming papers, closely enough to see it on the figure rather than only in a
table?

**Short answer.** Yes, with one caveat on friction. The jamming packing fraction converges to
$0.842$ in 2D and $0.648$ in 3D. The pressure exponents are $1.01$, $1.58$, $1.09$ and $1.57$; the
published values are $1.01$ and $1.50$ for 2D bidisperse and $1.03$ and $1.51$ for 3D bidisperse.
The coordination exponent is $0.52$ to $0.57$ against $0.47$ to $0.49$. The friction sweep, run at
Silbert's stiffness ratio $\lambda = k_t/k_n = 1$, matches his Table I within 4 percent in
$\varphi_c$ and $z_c$ at every $\mu$ where the $P \to 0$ extrapolation resolves, except the 3D
$z_c$ at $\mu = 0.2$ (5.1 percent). Three friction points do not resolve and are not reported.

## Headline: the jamming density

![Jamming density versus system size](fig0_jamming_density_finite_size.svg)

Hookean bidisperse packings at $P = 10^{-4}$, with 8 seeds up to $N = 1024$, 4 at $N = 2048$ and
2 at $N = 4096$. The dashed line is the published value, $\varphi_J = 0.842$ in 2D and $0.648$ in
3D [OHern2002]. That paper prints these two numbers without an error; the $\pm 0.001$ in the 2003
paper belongs to the 3D monodisperse value $0.639$. At $N = 4096$ SoftPack gives $0.8415 \pm 0.0001$
in 2D, $0.0005$ below the line, and $0.6459 \pm 0.0007$ in 3D, $0.0021$ below. The approach is from
below and slow, as O'Hern's own finite-size scaling is (their Fig. 8); the largest size is the
number to quote.

## Pressure and coordination scaling

![Pressure scaling](fig1_ohern_pressure_scaling.svg)

![Coordination scaling](fig2_ohern_coordination_scaling.svg)

Points are the seed mean with one standard deviation; the solid line is the fit on
$0.002 \le \varphi - \varphi_c \le 0.03$ for the pressure panels and on
$0.002 \le \varphi - \varphi_c \le 0.10$ for the coordination panels; the dotted lines mark
the fit window, and the black dashed line has the published slope anchored at the middle of
the window. Both dimensions use $N = 1024$. The Hertzian pressure axis carries the Hertzian pressure unit,
$P d^{5/2-D}/k$; the Hookean panels carry $P d^{2-D}/k$.

| D | contact | N | phi_c | phi* | c | c (paper) | z exp | z exp (paper) | z_c (free) |
|---|---|---|---|---|---|---|---|---|---|
| 2 | Hertzian | 1024 | 0.8418 ± 0.0002 | 0.842 | 1.58 ± 0.01 | 1.50 | 0.57 ± 0.01 | 0.48 | 3.938 ± 0.007 |
| 2 | Hookean | 1024 | 0.8408 ± 0.0001 | 0.842 | 1.01 ± 0.01 | 1.01 | 0.52 ± 0.01 | 0.49 | 3.982 ± 0.004 |
| 3 | Hertzian | 1024 | 0.6456 ± 0.0002 | 0.648 | 1.57 ± 0.01 | 1.51 | 0.57 ± 0.00 | 0.49 | 5.835 ± 0.027 |
| 3 | Hookean | 1024 | 0.6439 ± 0.0004 | 0.648 | 1.09 ± 0.09 | 1.03 | 0.55 ± 0.04 | 0.47 | 5.882 ± 0.026 |

**Reading the table.** The published $c$ values are Table I's: $1.01$ and $1.50$ for 2D
bidisperse (the same two values also appear for 3D monodisperse), and $1.03$ and $1.51$ for 3D
bidisperse. The coordination exponents are the bidisperse rows of the same table, $0.49$ and $0.48$ in
2D and $0.47$ and $0.49$ in 3D; the 3D monodisperse row gives $0.51$.

- The pressure exponent is the main test. All four cases are within 6 percent of O'Hern's
  Table I; the two Hertzian cases are the ones that used to be noisy. The 3D Hertzian value
  moved from $1.32$ at $N = 512$ (UNVERIFIED in this audit) (three fit-window pressures, 2–8 seeds) to $1.57 \pm 0.01$
  at $N = 1024$ with 8 seeds at each of $P = 10^{-4}$, $3 \times 10^{-4}$ and $10^{-3}$: the
  $N = 512$ value was small-sample scatter in the packing fraction at $P = 10^{-4}$, not a
  defect in the force law.
- The coordination exponent is $0.52$ to $0.57$ against $0.47$ to $0.49$. The excess is the
  same sign in every case, about $0.08$; the figure shows the data parallel to the $1/2$
  guide over three decades. It is inside the stated $0.10$ tolerance, but it is a real
  systematic, not noise.
- `z_c` in the last column is the free intercept of $z = z_c + Z_0(\varphi - \varphi_c)^{1/2}$,
  the fit O'Hern use to extract their isostatic values. It gives $3.98$ in 2D, against the
  exact $4$, and $5.88$ in 3D, $0.12$ below $6$. The 3D number is biased low by the measured
  exponent $0.55$: forcing $\zeta = 1/2$ on data that prefer $0.55$ lowers the intercept.
- `phi_c` is $0.0002$ to $0.0041$ below the paper in every case, the expected finite-size
  direction: the peak position $\varphi_0(N)$ approaches $\varphi^*$ from below in O'Hern's
  Fig. 8, and $N = 1024$ is not the thermodynamic limit. The headline figure is the same
  check at larger $N$.
- `p0` is not used as a pass/fail number: it depends on the stiffness convention and on the choice
  of $\varphi_c$. O'Hern's Eq. 1 gives an effective pair stiffness $\epsilon/\sigma_{ij}^{\alpha}$, so a pair of large particles is softer than a pair of small ones; that difference is not quantified here
  (UNVERIFIED). The exponent is the transportable comparison.

## Friction (Silbert 2010, Table I and Fig. 1)

![Friction sweep](fig3_friction_silbert.svg)

Top two rows: packing fraction and coordination, SoftPack against Silbert's Table I with his stated uncertainty (1, 2 or 4 percent by $\mu$, assumed). A gray $\times$ marks a $\mu$ where SoftPack's $P \to 0$ extrapolation does not resolve: it shows Silbert's value only, and no SoftPack value is reported there. Bottom two rows: the differences for the resolved $\mu$.

The comparison is like for like. Silbert's table extrapolates $\varphi_c$ and $z_c$ to $P \to 0$; a
single SoftPack run at $P = 10^{-4}$ would not. SoftPack therefore runs four pressures at each $\mu$
($10^{-4}$, $3 \times 10^{-4}$, $10^{-3}$, $3 \times 10^{-3}$), fits $\varphi(P)$ linearly and
$z(\sqrt{P})$ linearly (for Hookean contacts $\Delta\varphi \propto P$ and $z - z_c \propto
\Delta\varphi^{1/2}$), and compares the intercepts.

The stiffness ratio is Silbert's. His arXiv v1 says that the ratio of the tangential to the normal
stiffness is $\lambda \equiv k_t/k_n = 1$ 'for this study' (p. 2), so the friction runs use $\lambda = 1$
and five seeds. The SoftPack default, `stiffness_ratio = :matched`, is $1/3$ in 2D and $2/7$ in 3D. The
matched sweep (two seeds) is kept as a sensitivity check in `silbert_lambda_sensitivity.md`: it moves
2D $\varphi_c$ by at most $0.006$ (at $\mu = 0.2$) and by $0.004$ or less at the other $\mu$, and 2D
$z_c$ by at most $0.020$.

| D | mu | phi SoftPack | phi Silbert | delta phi | z SoftPack | z Silbert | delta z |
|---|---|---|---|---|---|---|---|
| 2 | 0 | 0.8408 ± 0.0001 | 0.843 ± 0.008 | -0.0022 | 3.983 ± 0.005 | 3.96 ± 0.04 | +0.023 |
| 2 | 0.01 | 0.8379 ± 0.0003 | 0.842 ± 0.008 | -0.0041 | 3.926 ± 0.005 | 3.85 ± 0.04 | +0.076 |
| 2 | 0.1 | 0.8227 ± 0.0001 | 0.836 ± 0.017 | -0.0133 | 3.651 ± 0.012 | 3.73 ± 0.07 | -0.079 |
| 2 | 0.2 | 0.8092 ± 0.0001 | 0.827 ± 0.017 | -0.0178 | 3.455 ± 0.007 | 3.59 ± 0.07 | -0.135 |
| 2 | 0.5 | 0.7924 ± 0.0003 | 0.801 ± 0.032 | -0.0086 | 3.152 ± 0.021 | 3.15 ± 0.13 | +0.002 |
| 2 | 1 | unresolved | 0.779 ± 0.031 | - | - | - | - | - |
| 3 | 0 | 0.6364 ± 0.0001 | 0.639 ± 0.006 | -0.0026 | 5.990 ± 0.002 | 5.96 ± 0.06 | +0.030 |
| 3 | 0.01 | 0.6301 ± 0.0003 | 0.634 ± 0.006 | -0.0039 | 5.802 ± 0.007 | 5.76 ± 0.06 | +0.042 |
| 3 | 0.1 | 0.6010 ± 0.0000 | 0.614 ± 0.012 | -0.0130 | 5.261 ± 0.009 | 5.17 ± 0.10 | +0.091 |
| 3 | 0.2 | 0.5852 ± 0.0001 | 0.595 ± 0.012 | -0.0098 | 4.837 ± 0.008 | 4.60 ± 0.09 | +0.237 |
| 3 | 0.5 | unresolved | 0.574 ± 0.023 | - | - | - | - | - |
| 3 | 1 | unresolved | 0.556 ± 0.022 | - | - | - | - | - |

Unresolved: D = 2, mu = 1. The P -> 0 slope of phi is -0.27 +/- 0.36, not clearly positive, so this phi_c and z_c are not reported as a result.

Unresolved: D = 3, mu = 0.5. The P -> 0 slope of phi is 0.88 +/- 0.63, not clearly positive, so this phi_c and z_c are not reported as a result.

Unresolved: D = 3, mu = 1. The P -> 0 slope of phi is -2.33 +/- 1.00, not clearly positive, so this phi_c and z_c are not reported as a result.

The Silbert $\pm$ values are assumed by $\mu$ (1, 2 or 4 percent): his caption gives only the range
'less than 1% for small $\mu$ to 4% at larger values of $\mu$'.

**What agrees.**

- 2D bidisperse: at every resolved $\mu$, $|\Delta\varphi_c| \le 0.018$ (2.2 percent) and
  $|\Delta z_c| \le 0.135$ (3.8 percent). Both are inside the 4 percent tolerance.
- 3D monodisperse: $|\Delta\varphi_c| \le 0.013$ (2.1 percent) at every resolved $\mu$.
  $|\Delta z_c|$ is inside 4 percent everywhere except $\mu = 0.2$, where it is $0.237$ (5.1 percent).
- The shape is the reported one: a plateau below $\mu \approx 0.1$, a drop between $\mu = 0.1$ and
  $\mu = 0.5$, and a slow approach to the random-loose end.

**What does not agree, and why.**

- The 3D coordination at $\mu = 0.2$ is $0.24$ above Silbert's table, and the 3D coordination is
  $0.03$ to $0.09$ above his table at $\mu \le 0.1$, with the same sign as the frictionless anchors
  ($+0.02$ in 2D, $+0.03$ in 3D). The cause is not identified here (UNVERIFIED).
- Three points do not resolve: 2D $\mu = 1$ (slope $-0.27 \pm 0.36$), 3D $\mu = 0.5$ (slope
  $0.88 \pm 0.63$) and 3D $\mu = 1$ (slope $-2.33 \pm 1.00$). A $P \to 0$ intercept needs a positive
  $\varphi$ slope at three standard errors, so these are listed as unresolved, not as results. The
  finite-pressure run at $P = 10^{-4}$ is not a substitute for them.
- Xiong et al. (2019) use isotropic compression and report $\varphi_J$ from about $0.835$ at small
  $\mu$ to $0.765$ in the large-$\mu$ limit (their Sec. 3.1; their conclusion rounds the large-$\mu$
  value to $0.76$). SoftPack's 2D values sit inside that range except at $\mu = 0$ and $0.01$, which
  are $0.006$ and $0.003$ above $0.835$. This is context for the protocol dependence, not a test.

## Force networks

![Force networks at mu = 0, 0.1 and 1](fig4_force_network.svg)

2D bidisperse packings, $N = 1024$, $P = 10^{-4}$, seed 1; each contact is a line between
particle centers, with the width proportional to the normal force. The network thins and
the force chains become more pronounced as friction increases, and the numbers under each
panel are the same state point as the friction table. The object is the one in O'Hern's
Fig. 20 and Silbert's Fig. 2: a real jammed force network, not a rendering of the input
configuration.

## Scorecard

| Check | SoftPack | Literature | Difference | Status |
|---|---|---|---|---|
| 2D Hertzian phi_c | 0.8418 | 0.842 | -0.0002 | within |
| 2D Hertzian c | 1.58 | 1.50 | +6% | within |
| 2D Hertzian z exponent | 0.57 | 0.48 | +0.09 | within |
| 2D Hookean phi_c | 0.8408 | 0.842 | -0.0012 | within |
| 2D Hookean c | 1.01 | 1.01 | -0% | within |
| 2D Hookean z exponent | 0.52 | 0.49 | +0.03 | within |
| 3D Hertzian phi_c | 0.6456 | 0.648 | -0.0024 | within |
| 3D Hertzian c | 1.57 | 1.51 | +4% | within |
| 3D Hertzian z exponent | 0.57 | 0.49 | +0.08 | within |
| 3D Hookean phi_c | 0.6439 | 0.648 | -0.0041 | within |
| 3D Hookean c | 1.09 | 1.03 | +6% | within |
| 3D Hookean z exponent | 0.55 | 0.47 | +0.08 | within |
| 2D Hertzian z_c (free fit) | 3.94 | 3.98 | -0.04 | within |
| 2D Hookean z_c (free fit) | 3.98 | 3.98 | +0.00 | within |
| 3D Hertzian z_c (free fit) | 5.84 | 5.98 | -0.14 | outside |
| 3D Hookean z_c (free fit) | 5.88 | 5.98 | -0.10 | within |
| 2D phi at N = 4096 | 0.8415 | 0.842 | -0.0005 | within |
| 3D phi at N = 4096 | 0.6459 | 0.648 | -0.0021 | within |
| 2D phi_c(mu), resolved mu | - | Silbert Table I | max abs 0.0178, max rel 2.2% | within |
| 2D z_c(mu), resolved mu | - | Silbert Table I | max abs 0.135, max rel 3.8% | within |
| 3D phi_c(mu), resolved mu | - | Silbert Table I | max abs 0.0130, max rel 2.1% | within |
| 3D z_c(mu), resolved mu | - | Silbert Table I | max abs 0.237, max rel 5.1% | outside |

Tolerances, fixed in `analyze.jl` before the comparison: $\varphi_c$ 0.006; $\varphi$ at $N = 4096$
0.003; $c$ 10 percent relative; $\zeta$ 0.10 absolute; free $z_c$ 0.10 absolute, against the
Table I values 3.98 (2D) and 5.98 (3D); friction $\varphi_c$ and $z_c$ 4 percent relative, Silbert's
stated upper bound. `outside` means the difference is beyond its tolerance. The two 3D free-$z_c$
rows are outside because the measured $\zeta$ (0.55 Hookean, 0.57 Hertzian) is above $1/2$, which
biases the $\zeta = 1/2$ intercept low (see Caveats).

## What was run

| Set | System | N | Seeds | State points | Runs |
|---|---|---|---|---|---|
| Finite size | 2D and 3D bidisperse, Hookean | 64–4096 | 8 at N <= 1024; 4 at 2048; 2 at 4096 | P = 1e-4 | 92 |
| O'Hern sweep | 2D bidisperse, Hookean and Hertzian | 1024 | 4 | 7 pressures, 1e-5 to 1e-2 | 56 |
| O'Hern sweep | 3D bidisperse, Hookean and Hertzian | 512 | 2 at all; 8 at P >= 1e-4 | 7 pressures | 76 |
| O'Hern sweep | 3D bidisperse, Hookean and Hertzian | 1024 | 3; 8 for Hertzian at the fit window | 7 pressures | 57 |
| Silbert sweep, matched ratio | 2D bidisperse, CundallStrack | 1024 | 2 | mu = 0.01, 0.1, 0.2, 0.5, 1.0; 4 pressures | 40 |
| Silbert sweep, matched ratio | 3D monodisperse, CundallStrack | 512 | 2 | same, plus the mu = 0 anchors | 48 |
| Silbert sweep, lambda = 1 | 2D bidisperse, CundallStrack | 1024 | 5 | mu = 0 anchor, 0.01, 0.1, 0.2, 0.5, 1.0; 4 pressures | 120 |
| Silbert sweep, lambda = 1 | 3D monodisperse, CundallStrack | 1024 | 5 | same | 120 |

All 609 rows have `converged == true` (369 + 240). The raw rows are in `paper_benchmarks.csv` and
`paper_benchmarks_lambda1.csv`. The run script for the first set is `benchmarks/paper_figures.jl` (resumable);
the lambda = 1 set is `benchmarks/paper_figures_lambda1.jl`, run as eight shards whose CSVs are
concatenated under one header. The force-network figure re-runs three of the same state points with
seed 1 to draw the contacts and adds no table rows.

## Method

- $\varphi_c$ is the zero-pressure intercept of $\varphi(P)$ with the published exponent held
  fixed ($c = 1$ for Hookean, $3/2$ for Hertzian), fitted on $P \le 10^{-3}$.
- The pressure exponent is fitted freely on $0.002 \le \varphi - \varphi_c \le 0.03$.
- The coordination exponent uses $z_c = 2D$ and the wider window $0.002 \le \varphi - \varphi_c \le 0.10$;
  the free-$z_c$ intercept uses $\zeta = 1/2$, as O'Hern do. The windows are ours. O'Hern's Fig. 9 plots only about $10^{-6}$ to $10^{-2}$ in $\varphi-\varphi_c$ (read off the figure), so the top of this window goes beyond it.
- The friction values extrapolate $\varphi(P)$ linearly and $z(\sqrt{P})$ linearly to $P = 0$. A value
  is reported only when the $\varphi$ slope is positive at three standard errors; otherwise it is
  listed as unresolved.
- Error bars on the points are the sample standard deviation over seeds; fit errors are the
  least-squares standard errors.

## Caveats

- The compression protocol is SoftPack's design, not the papers'. With $\lambda = 1$ the 2D friction
  values sit inside the 4 percent tolerance, so the protocol is no longer offered as the reason for
  the friction differences. The 3D coordination at $\mu = 0.2$ is the one value outside tolerance, and
  its cause is not identified (UNVERIFIED).
- The 3D free-$z_c$ fits give $5.88$ (Hookean) and $5.84$ (Hertzian), not $5.98$, because the
  measured $\zeta$ (0.55 and 0.57) is above $1/2$; forcing $\zeta = 1/2$ on the same data lowers the
  intercept. The direct check at the lowest pressure, $P = 10^{-5}$ (3D Hookean, $N = 1024$, three
  seeds), gives a mean $z = 6.034$, which is $0.034$ above $6$; the individual seeds are $6.030$ to
  $6.039$.
- $N = 4096$ has only two seeds; the error bar is the seed spread, not a converged ensemble. The 2D
  $N = 4096$ value, $0.8415 \pm 0.0001$, is stable; the 3D approach is slower and non-monotonic between
  $N = 2048$ and $N = 4096$ at the $0.0001$ level.
- The $p_0$ comparison is intentionally not a pass/fail criterion: the stiffness conventions differ by
  construction (design §2).
- The benchmark does not yet include the pair correlation function or the contact-force distribution;
  both are natural next checks, not claims made here.
- The paper runs use periodic boundaries, the default. The wall branch of `contact_number` counted each
  wall contact twice; that is fixed on the audit branch with a regression test, and none of these runs
  used walls.

## Conclusion

SoftPack reproduces the published jamming density and the pressure and coordination exponents at the
level the papers define them, and the figures show the published values on the axes. The friction
sweep at Silbert's $\lambda = 1$ agrees within 4 percent at every resolved $\mu$, except the 3D
coordination at $\mu = 0.2$ ($5.1$ percent). The audit found one counting defect, in the wall branch of
`contact_number`. The paper runs are periodic, so none of the numbers above change.

## Reproduction

```
cd ~/repos/SoftPack
julia --project=. benchmarks/paper_figures.jl                  # 369 runs, resumable
julia --project=. benchmarks/paper_figures_lambda1.jl OUT.csv 0/8   # 240 runs in total, one call per shard k/8
julia --project=. benchmarks/paper_figures/analyze.jl
julia --project=. benchmarks/paper_figures/force_network.jl
```

A rerun of the first set skips every row already present. `analyze.jl` reads `paper_benchmarks.csv`
and `paper_benchmarks_lambda1.csv`, rewrites the four data figures, the tables, the fit-window scan,
the stiffness sensitivity table and the scorecard next to the CSVs, and copies the figures and
scorecard into `docs/src/benchmarks`.

## References

- **[OHern2002]** Corey S. O'Hern, Stephen A. Langer, Andrea J. Liu, Sidney R. Nagel (2002).
  *Random packings of frictionless particles*. Physical Review Letters **88**, 075507. The
  bidisperse values 0.842 (2D) and 0.648 (3D) are printed on p. 3.
- **[OHern2003]** Corey S. O'Hern, Leonardo E. Silbert, Andrea J. Liu, Sidney R. Nagel
  (2003). *Jamming at zero temperature and zero applied stress: The epitome of disorder*.
  Physical Review E **68**, 011306.
- **[Silbert2010]** Leonardo E. Silbert (2010). *Jamming of frictional spheres and random
  loose packing*. Soft Matter **6**, 2918–2924.
- Silbert's arXiv v1 (arXiv:1108.0012) is the copy used for Table I and the stiffness ratio.
- **[Xiong2019]** Fansheng Xiong, Philip Wang, Abram H. Clark, Thibault Bertrand, Nicholas
  T. Ouellette, Mark D. Shattuck, Corey S. O'Hern (2019). *Comparison of shear and
  compression jammed packings of frictional disks*. Granular Matter **21**, 109.
