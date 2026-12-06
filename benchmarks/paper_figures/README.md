# SoftPack benchmarks against O'Hern 2002, O'Hern 2003 and Silbert 2010

**Build:** SoftPack `0.1.0-DEV`, Julia 1.12.7, one thread, default `FIRE()` and
`RelativeForce(1e-8)`. **720 runs**: 480 in `paper_benchmarks.csv` and 240 in
`paper_benchmarks_lambda1.csv`, all converged. The per-run `seconds` sum to 347 minutes, but the
111 runs added in this revision were timed while 10 to 16 processes shared the machine, so the
sum overstates the single-core cost.

**Question.** Does SoftPack produce the packing statistics and scaling of the standard jamming
papers closely enough to show it on the figure, not only in a table?

**Short answer.** Partly. The pressure exponents agree with O'Hern's Table I within their
errors, and the 2D jamming density agrees with $0.842$ once finite size is taken into account.
Five results do not agree at the stated errors (the scorecard calls them *tension*): the 2D
Hertzian coordination exponent ($0.57$ against $0.48$), the 2D Hookean zero-pressure intercept
($0.8408$ against $0.842$), both 3D zero-pressure intercepts ($0.6440$ Hookean and $0.6456$
Hertzian, against $0.648$), and the 3D Hertzian isostatic $z_c$ ($5.84$ against $5.98$). The 3D
jamming density is the largest gap, and the finite-size data cannot settle it at $N \le 4096$.
Friction agrees with Silbert's Table I at every resolved $\mu$ in 2D and at $\mu \le 0.1$ in 3D.
At 3D $\mu = 0.2$ the isostatic $z_c$ is $5.2$ percent high, and the 3D points at $\mu = 0.5$ and
$\mu = 1$ do not resolve, so they are not reported.

**What changed in this revision.** The first version compared each value against a fixed tolerance
chosen after the first look at the results, and it called the pressure exponents "within 6 percent"
on errors of $\pm 0.01$. Both are retired. Every check now carries a $z$-score: the difference over
the combined standard error of SoftPack (a seed bootstrap) and the published one. Every exponent case
now has eight seeds at every pressure at $N = 1024$; the first version had two, three or four
seeds in some cases. The fitted values moved with the extra seeds: 2D Hertzian $\varphi_c$ from
$0.8418$ to $0.8411$, 2D Hookean $c$ from $1.01$ to $1.03$, 3D Hookean $c$ from $1.09$ to $1.07$, and
3D Hookean $z_c$ from $5.88$ to $5.93$. The 3D Hookean exponent, which the first version reported as
$1.09 \pm 0.09$ from three seeds, is stable across fit windows at $1.02$ to $1.07$ with eight.

## Headline: the jamming density

![Jamming density versus system size](fig0_jamming_density_finite_size.svg)

Hookean bidisperse packings at $P = 10^-4$, with 8 seeds up to $N = 1024$, 4 at $N = 2048$ and
2 at $N = 4096$. The dashed line is the published value, $\varphi_J = 0.842$ in 2D and $0.648$ in 3D
[OHern2002]. That paper prints these two numbers without an error; the $\pm 0.001$ in the 2003 paper
belongs to the 3D monodisperse value $0.639$.

At $N = 4096$ SoftPack gives $0.8415 \pm 0.0001$ in 2D, $0.0005$ below the line, and
$0.6459 \pm 0.0005$ in 3D, $0.0021$ below. The 4096 values come from two seeds, so their error bars
are not reliable on their own.

Extrapolating $\varphi(N)$ to $N \to \infty$ with $\varphi = \varphi_\infty - A N^{-x}$ and the
exponent $x$ held fixed gives:

- 2D: $\varphi_\infty = 0.8423$, $0.8417$, $0.8414$ and $0.8413$ for $x = 0.5, 1, 1.5, 2$. Every
  value is within the published $0.842$ to rounding.
- 3D: $\varphi_\infty = 0.6475$, $0.6462$, $0.6458$ and $0.6456$ for the same $x$. Letting $x$ float
  gives $0.6486$ at $x = 0.36$, but that fit has the lowest exponent and a four-point window; it is not
  a stable result.

So the 2D jamming density agrees with the literature. In 3D the data sit at $0.646$ for $N$ between
$1024$ and $4096$, and whether the limit is $0.648$ depends on the form of the finite-size correction.
The two-dimensional points approach from below, as O'Hern's peak position does in their Fig. 8. The
3D points do too, but more slowly, and they are not monotonic between $N = 2048$ and $N = 4096$.

## Pressure and coordination scaling

![Pressure scaling](fig1_ohern_pressure_scaling.svg)

![Coordination scaling](fig2_ohern_coordination_scaling.svg)

Points are the seed mean with one standard deviation. The solid line is the pressure fit on
$0.002 \le \varphi - \varphi_c \le 0.03$ and the coordination fit on $0.002 \le \varphi - \varphi_c \le 0.10$;
the dotted lines mark the window, and the dashed line is the published slope anchored at the middle of
the window. Both dimensions use $N = 1024$. The pressure axes use the normalization of the figure,
$P\, d^{2-D}/k$ for Hookean and $P\, d^{5/2-D}/k$ for Hertzian. This normalization is SoftPack's
choice; O'Hern's paper gives its units as $\epsilon/\sigma^{d}$ and does not print these forms.

| D | contact | N | seeds | phi_c | phi* | c | c (paper) | zeta | zeta (paper) | z_c (free) | p0 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 2 | Hertzian | 1024 | 8 | 0.8411 ± 0.0003 | 0.842 | 1.60 ± 0.09 [1.43, 1.78] | 1.50 | 0.57 ± 0.01 | 0.48 | 3.94 ± 0.01 | 0.508 |
| 2 | Hookean | 1024 | 8 | 0.8408 ± 0.0002 | 0.842 | 1.03 ± 0.06 [0.95, 1.16] | 1.01 | 0.54 ± 0.03 | 0.49 | 3.99 ± 0.01 | 0.463 |
| 3 | Hertzian | 1024 | 8 | 0.6456 ± 0.0003 | 0.648 | 1.57 ± 0.13 [1.32, 1.84] | 1.51 | 0.56 ± 0.02 | 0.49 | 5.84 ± 0.02 | 0.352 |
| 3 | Hookean | 1024 | 8 | 0.6440 ± 0.0004 | 0.648 | 1.07 ± 0.11 [0.87, 1.33] | 1.03 | 0.55 ± 0.04 | 0.47 | 5.93 ± 0.03 | 0.403 |

The "$\pm$" values are seed-bootstrap standard deviations, with the 95 percent brackets for $c$:
2000 resamples of the eight seeds. The earlier least-squares errors had one degree of freedom
(three pressure points) and were about five times too small.

**Reading the table.** The published values are Table I's. The pressure exponents are $1.01$ and
$1.50$ for 2D bidisperse and 3D monodisperse, and $1.03$ and $1.51$ for 3D bidisperse. The coordination
exponents are the bidisperse rows, $0.49$ and $0.48$ in 2D and $0.47$ and $0.49$ in 3D; the 3D
monodisperse row gives $0.51$ and $0.47$. The published errors are $\pm 0.03$ on $c$, $\pm 0.04$ on
the coordination exponent and $\pm 0.03$ on $z_c$.

- **Pressure exponent.** All four cases are consistent with Table I ($|z| \le 1.0$). The errors are
  wide: $\pm 0.06$ to $\pm 0.13$. The 2D Hertzian window scan gives $1.60$ to $1.63$, the 3D Hertzian
  $1.57$ to $1.61$, the 2D Hookean $1.03$ and the 3D Hookean $1.02$ to $1.07$ across the windows in
  `window_scan.md`. The windows were chosen for their point counts (three to five pressures per fit).
- **Coordination exponent.** The 2D Hertzian value $0.57 \pm 0.01$ is in tension with $0.48 \pm 0.04$
  ($z = +2.2$). The other three are consistent, with $z$ between $+0.9$ and $+1.7$.
- **Zero-pressure intercept $\varphi_c$** (the $P \le 10^{-3}$ fit with the published exponent fixed).
  2D Hertzian $0.8411$ is consistent with $0.842$. 2D Hookean $0.8408$ is in tension ($z = -2.3$), a
  $0.0012$ difference, three times the finite-size shift at $P = 10^{-4}$ between $N = 1024$ and
  $N = 2048$ ($0.0004$ in 2D), so that shift does not explain it. The 3D intercepts $0.6440$ and $0.6456$ are in tension at $z = -6.3$ and
  $z = -4.1$. At $P = 10^{-4}$ the 3D finite-size shift between $N = 1024$ and $N = 2048$ is $0.0014$, so
  part of the 3D gap is finite size, which the $z$-scores do not include.
- **Isostatic $z_c$.** The $z_c$ column is the intercept of $z = z_c + Z_0 \sqrt{\varphi - \varphi_c}$, the
  fit O'Hern use. The 2D values $3.94$ and $3.99$ and the 3D Hookean value $5.93$ are consistent with
  $3.98$ and $5.98$. The 3D Hertzian value $5.84$ is in tension ($z = -3.8$). Fixing $\zeta = 1/2$ is what
  makes these intercepts low. With the exponent free, the intercepts are $4.01$ (2D Hookean, $\zeta = 0.56$),
  $3.95$ (2D Hertzian, $0.51$), $6.03$ (3D Hookean, $0.61$) and $6.03$ (3D Hertzian, $0.58$). The
  comparison with Table I is like for like only with $\zeta = 1/2$, because that is how Table I was
  made; the isostatic value itself is recovered when the exponent is free.
- **$p_0$** is not a pass/fail number. It depends on the stiffness convention and on the choice of
  $\varphi_c$, and O'Hern's pair stiffness $\epsilon/\sigma_{ij}^{\alpha}$ is not what SoftPack uses. The
  exponent is the transportable comparison.

## Friction (Silbert 2010, Table I and Fig. 1)

![Friction sweep](fig3_friction_silbert.svg)

Top two rows: packing fraction and coordination, SoftPack against Silbert's Table I, with his stated
uncertainty (1, 2 or 4 percent by $\mu$, assumed). A gray $\times$ marks a $\mu$ where SoftPack's
$P \to 0$ extrapolation does not resolve: it shows Silbert's value alone.

The comparison is like for like. Silbert extrapolates $\varphi_c$ and $z_c$ to $P \to 0$; a single
SoftPack run at $P = 10^{-4}$ would not. SoftPack therefore runs four pressures at each $\mu$
($10^{-4}$, $3 \times 10^{-4}$, $10^{-3}$, $3 \times 10^{-3}$), fits $\varphi(P)$ linearly and $z(\sqrt{P})$
linearly (for Hookean contacts $\Delta\varphi \propto P$ and $z - z_c \propto \Delta\varphi^{1/2}$), and
compares the intercepts. The stiffness ratio is Silbert's: his arXiv v1 gives $\lambda \equiv k_t/k_n = 1$
"for this study" (p. 2), so the friction runs use $\lambda = 1$ and five seeds. The SoftPack default,
`stiffness_ratio = :matched`, is $1/3$ in 2D and $2/7$ in 3D. The matched sweep (two seeds) is a
sensitivity check in `silbert_lambda_sensitivity.md`: it moves 2D $\varphi_c$ by at most $0.006$ (at
$\mu = 0.2$) and 2D $z_c$ by at most $0.020$.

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

Unresolved: 2D $\mu = 1$ (slope $-0.27 \pm 0.36$), 3D $\mu = 0.5$ (slope $0.88 \pm 0.63$) and 3D
$\mu = 1$ (slope $-2.33 \pm 1.00$). A $P \to 0$ intercept needs a positive $\varphi$ slope at three
standard errors, so these are listed as unresolved, not as results. These are the high-friction
points, which is where Silbert's random-loose-packing result lives, so SoftPack's friction comparison
covers only the low-to-moderate end of his sweep. The finite-pressure run at $P = 10^{-4}$ does not
substitute for them.

- **Agrees.** 2D: every resolved $\mu$ has $|z| \le 2.0$ for $\varphi_c$ and $z_c$; the largest
  differences are $0.018$ in $\varphi_c$ (2.2 percent, at $\mu = 0.2$) and $0.135$ in $z_c$ (3.8 percent, at
  $\mu = 0.2$). 3D: every resolved $\varphi_c$ is consistent, with the largest $0.013$ at $\mu = 0.1$.
- **Does not agree.** 3D $z_c$ at $\mu = 0.2$ is $0.237$ above Silbert ($4.84$ against $4.60$, 5.2
  percent, $z = +2.6$). The cause is not identified here.
- **Context, not a test.** Xiong et al. (2019) report $\varphi_J$ from about $0.835$ at small $\mu$ to
  $0.765$ at large $\mu$ with isotropic compression (their Sec. 3.1). SoftPack's 2D $\varphi_c$ is
  $0.006$ and $0.003$ above $0.835$ at $\mu = 0$ and $0.01$, and inside the range at larger $\mu$. This is the
  protocol dependence, not a test of agreement.

## Force networks

![Force networks at mu = 0, 0.1 and 1](fig4_force_network.svg)

2D bidisperse packings, $N = 1024$, $P = 10^{-4}$, seed 1; each contact is a line between particle
centers, with the width proportional to the normal force. The network thins and the force chains become
more pronounced as friction increases, and the numbers under each panel are the same state point as the
friction table. The object is the one in O'Hern's Fig. 20 and Silbert's Fig. 2: a jammed force network,
not a rendering of the input configuration.

## Scorecard

Every check, the SoftPack value with its own standard error, the published value with its published
error, and the verdict. "Consistent" means $|z| \le 2$; "tension" means the difference is too large for
the stated errors. The published errors are O'Hern's Table I values ($\pm 0.03$, $\pm 0.04$, $\pm 0.03$), the
rounding of $0.842$ and $0.648$ ($\pm 0.0005$, since the papers print no error), and Silbert's assumed
errors. These constants were chosen in December 2026, after the first look at these results, so the
verdicts should be read as a summary, not as a pre-registered test.

| Check | SoftPack | Literature | Difference | Status |
|---|---|---|---|---|
| 2D Hertzian phi_c | 0.8411 ± 0.0003 | 0.8420 ± 0.0005 (rounding) | -0.0009 | consistent (z = -1.6) |
| 2D Hertzian c | 1.60 ± 0.09 | 1.50 ± 0.03 | +0.10 (+6%) | consistent (z = +1.0) |
| 2D Hertzian coordination exponent | 0.57 ± 0.01 | 0.48 ± 0.04 | +0.09 | tension (z = +2.2) |
| 2D Hertzian z_c (free fit) | 3.94 ± 0.01 | 3.98 ± 0.03 | -0.04 | consistent (z = -1.2) |
| 2D Hookean phi_c | 0.8408 ± 0.0002 | 0.8420 ± 0.0005 (rounding) | -0.0012 | tension (z = -2.3) |
| 2D Hookean c | 1.03 ± 0.06 | 1.01 ± 0.03 | +0.02 (+2%) | consistent (z = +0.3) |
| 2D Hookean coordination exponent | 0.54 ± 0.03 | 0.49 ± 0.04 | +0.05 | consistent (z = +0.9) |
| 2D Hookean z_c (free fit) | 3.99 ± 0.01 | 3.98 ± 0.03 | +0.01 | consistent (z = +0.4) |
| 3D Hertzian phi_c | 0.6456 ± 0.0003 | 0.6480 ± 0.0005 (rounding) | -0.0024 | tension (z = -4.1) |
| 3D Hertzian c | 1.57 ± 0.13 | 1.51 ± 0.03 | +0.06 (+4%) | consistent (z = +0.4) |
| 3D Hertzian coordination exponent | 0.56 ± 0.02 | 0.49 ± 0.04 | +0.07 | consistent (z = +1.7) |
| 3D Hertzian z_c (free fit) | 5.84 ± 0.02 | 5.98 ± 0.03 | -0.14 | tension (z = -3.8) |
| 3D Hookean phi_c | 0.6440 ± 0.0004 | 0.6480 ± 0.0005 (rounding) | -0.0040 | tension (z = -6.3) |
| 3D Hookean c | 1.07 ± 0.11 | 1.03 ± 0.03 | +0.04 (+4%) | consistent (z = +0.4) |
| 3D Hookean coordination exponent | 0.55 ± 0.04 | 0.47 ± 0.04 | +0.08 | consistent (z = +1.4) |
| 3D Hookean z_c (free fit) | 5.93 ± 0.03 | 5.98 ± 0.03 | -0.05 | consistent (z = -1.0) |
| 2D phi at N = 4096 (2 seeds) | 0.8415 ± 0.0001 | 0.842 ± 0.0005 (rounding) | -0.0005 | consistent (z = -1.1) |
| 3D phi at N = 4096 (2 seeds) | 0.6459 ± 0.0005 | 0.648 ± 0.0005 (rounding) | -0.0021 | tension (z = -3.0) |
| 2D friction phi_c, mu = 0 | 0.8408 ± 0.0001 | 0.843 ± 0.008 (assumed) | -0.0022 | consistent (z = -0.3) |
| 2D friction z_c, mu = 0 | 3.983 ± 0.005 | 3.96 ± 0.04 (assumed) | +0.023 | consistent (z = +0.6) |
| 2D friction phi_c, mu = 0.01 | 0.8379 ± 0.0003 | 0.842 ± 0.008 (assumed) | -0.0041 | consistent (z = -0.5) |
| 2D friction z_c, mu = 0.01 | 3.926 ± 0.005 | 3.85 ± 0.04 (assumed) | +0.076 | consistent (z = +2.0) |
| 2D friction phi_c, mu = 0.1 | 0.8227 ± 0.0001 | 0.836 ± 0.017 (assumed) | -0.0133 | consistent (z = -0.8) |
| 2D friction z_c, mu = 0.1 | 3.651 ± 0.012 | 3.73 ± 0.07 (assumed) | -0.079 | consistent (z = -1.0) |
| 2D friction phi_c, mu = 0.2 | 0.8092 ± 0.0001 | 0.827 ± 0.017 (assumed) | -0.0178 | consistent (z = -1.1) |
| 2D friction z_c, mu = 0.2 | 3.455 ± 0.007 | 3.59 ± 0.07 (assumed) | -0.135 | consistent (z = -1.9) |
| 2D friction phi_c, mu = 0.5 | 0.7924 ± 0.0003 | 0.801 ± 0.032 (assumed) | -0.0086 | consistent (z = -0.3) |
| 2D friction z_c, mu = 0.5 | 3.152 ± 0.021 | 3.15 ± 0.13 (assumed) | +0.002 | consistent (z = +0.0) |
| 2D friction mu = 1 | unresolved | 0.779 | - | not tested: the P -> 0 slope of phi is not clearly positive |
| 3D friction phi_c, mu = 0 | 0.6364 ± 0.0001 | 0.639 ± 0.006 (assumed) | -0.0026 | consistent (z = -0.4) |
| 3D friction z_c, mu = 0 | 5.990 ± 0.002 | 5.96 ± 0.06 (assumed) | +0.030 | consistent (z = +0.5) |
| 3D friction phi_c, mu = 0.01 | 0.6301 ± 0.0003 | 0.634 ± 0.006 (assumed) | -0.0039 | consistent (z = -0.6) |
| 3D friction z_c, mu = 0.01 | 5.802 ± 0.007 | 5.76 ± 0.06 (assumed) | +0.042 | consistent (z = +0.7) |
| 3D friction phi_c, mu = 0.1 | 0.6010 ± 0.0000 | 0.614 ± 0.012 (assumed) | -0.0130 | consistent (z = -1.1) |
| 3D friction z_c, mu = 0.1 | 5.261 ± 0.009 | 5.17 ± 0.10 (assumed) | +0.091 | consistent (z = +0.9) |
| 3D friction phi_c, mu = 0.2 | 0.5852 ± 0.0001 | 0.595 ± 0.012 (assumed) | -0.0098 | consistent (z = -0.8) |
| 3D friction z_c, mu = 0.2 | 4.837 ± 0.008 | 4.60 ± 0.09 (assumed) | +0.237 | tension (z = +2.6) |
| 3D friction mu = 0.5 | unresolved | 0.574 | - | not tested: the P -> 0 slope of phi is not clearly positive |
| 3D friction mu = 1 | unresolved | 0.556 | - | not tested: the P -> 0 slope of phi is not clearly positive |

## What was run

| Set | System | N | Seeds | State points | Runs |
|---|---|---|---|---|---|
| Finite size | 2D and 3D bidisperse, Hookean | 64–4096 | 8 at $N \le 1024$; 4 at 2048; 2 at 4096 | $P = 10^{-4}$ | 92 |
| O'Hern sweep | 2D bidisperse, Hookean | 1024 | 8 | 7 pressures, $10^{-5}$ to $10^{-2}$ | 56 |
| O'Hern sweep | 2D bidisperse, Hertzian | 1024 | 8 | 7 pressures | 56 |
| O'Hern sweep | 3D bidisperse, Hookean | 1024 | 8 | 7 pressures | 56 |
| O'Hern sweep | 3D bidisperse, Hertzian | 1024 | 8 | 7 pressures | 56 |
| O'Hern sweep | 3D bidisperse, Hookean | 512 | 8 at four pressures, 2 at three | 7 pressures | 38 |
| O'Hern sweep | 3D bidisperse, Hertzian | 512 | 8 at four pressures, 2 at three | 7 pressures | 38 |
| Silbert sweep, matched ratio | 2D bidisperse, CundallStrack | 1024 | 2 | $\mu = 0.01$ to $1.0$, 4 pressures | 40 |
| Silbert sweep, matched ratio | 3D monodisperse, CundallStrack | 512 | 2 | same, plus the $\mu = 0$ anchors | 48 |
| Silbert sweep, $\lambda = 1$ | 2D bidisperse, CundallStrack | 1024 | 5 | $\mu = 0$ anchor, $0.01$ to $1.0$, 4 pressures | 120 |
| Silbert sweep, $\lambda = 1$ | 3D monodisperse, CundallStrack | 1024 | 5 | same | 120 |

The 3D O'Hern rows at $N = 512$ carry eight seeds at four pressures ($10^{-4}$, $3 \times 10^{-4}$, $10^{-3}$,
$10^{-2}$) and two at the other three. The
matched-ratio friction rows use two seeds, and the $\lambda = 1$ rows five. The raw rows are in
`paper_benchmarks.csv` (480) and `paper_benchmarks_lambda1.csv` (240). The run script for the first
set is `benchmarks/paper_figures.jl` (resumable, shardable); the $\lambda = 1$ set is
`benchmarks/paper_figures_lambda1.jl`. The force-network figure re-runs three state points with seed 1
to draw the contacts and adds no table rows.

## Method

- $\varphi_c$ is the zero-pressure intercept of $\varphi(P)$ with the published exponent held fixed
  ($c = 1$ for Hookean, $3/2$ for Hertzian), fitted on $P \le 10^{-3}$ with a linear regression.
- $c$ is fitted on $0.002 \le \varphi - \varphi_c \le 0.03$ with $P \ge 10^{-4}$. If fewer than two points lie
  in that window, the window is widened to any $\varphi - \varphi_c \ge 0.002$ with $P \ge 10^{-4}$. The
  pressure exponent is a log-log fit of $P$ against $\varphi - \varphi_c$.
- The coordination exponent $\zeta$ uses $z_c = 2D$ and $0.002 \le \varphi - \varphi_c \le 0.10$ with $P \ge 10^{-4}$
  and $z - z_c > 0.01$. The free $z_c$ is the intercept of $z$ against $\sqrt{\varphi - \varphi_c}$, which is
  the fit O'Hern use.
- The windows were chosen for their point counts, not read off O'Hern's Fig. 9, whose range is not
  printed (about $10^{-6}$ to $10^{-2}$ in $\varphi - \varphi_c$ by eye). `window_scan.md` shows how far $c$
  and $\zeta$ move across other windows.
- All $\pm$ values on the exponents and on $\varphi_c$ are seed bootstrap standard deviations: 2000
  resamples of the seeds, drawn with a fixed generator. The 3D $N = 512$ and $1024$ fits use all eight seeds.
- The friction values extrapolate $\varphi(P)$ linearly and $z(\sqrt{P})$ linearly to $P = 0$. A value is reported
  only when the $\varphi$ slope is positive at three standard errors; otherwise it is listed as unresolved.
- The friction $\pm$ values are the linear-fit standard errors on the intercepts, and the Silbert values
  carry the assumed errors described above.

## Caveats

- **Protocol.** The compression protocol is SoftPack's design, not the papers'. The 2D friction values are
  consistent in the scorecard, so the protocol is not offered as the cause of the 2D friction differences
  from the papers; it is still a difference from them.
- **Finite size.** The $N = 1024$ intercepts are biased relative to $N \to \infty$: at $P = 10^{-4}$ the value
  rises by $0.0004$ in 2D and $0.0014$ in 3D from $N = 1024$ to $N = 2048$. The $z$-scores do not include
  this shift, so the 3D tensions overstate the disagreement by up to that amount.
- **Two-seed points.** The $N = 4096$ points have two seeds. Their error bars are the seed spread of two
  values, so they carry little information about the uncertainty.
- **Isostatic $z_c$.** The 3D Hertzian $z_c$ tension depends on fixing $\zeta = 1/2$ (see above).
- **Friction.** The Silbert $\pm$ values are assumed, since his caption gives only "less than 1% for small
  $\mu$ to 4% at larger values of $\mu$". The 3D $\mu = 0.5$ and $\mu = 1$ points are not reported. The
  3D $z_c$ at $\mu = 0.2$ is outside by $5.2$ percent, and its cause is not identified (not tested).
- **Not in the benchmark.** The pair correlation function and the contact-force distribution. Both are
  natural next checks, not claims made here. The O'Hern pair stiffness $\epsilon/\sigma_{ij}^{\alpha}$ was not
  found in the 2003 paper or its preprint, so no statement about it is made here.
- **Walls.** None of these runs used walls. The wall-contact counting defect in `contact_number` is fixed on
  branch `audit-round3-coverage` (PR 22), pending review.

## Conclusion

SoftPack reproduces the pressure exponents of O'Hern's Table I within their errors, and the 2D jamming
density within finite size. It does not reproduce the 3D jamming density at $N \le 4096$ at the published
$0.648$, and the finite-size data do not decide whether the 3D limit is $0.648$. The 2D Hertzian
coordination exponent and the 3D Hertzian isostatic $z_c$ are in tension at the stated errors. Friction
agrees with Silbert's Table I at every resolved $\mu$ in 2D and at $\mu \le 0.1$ in 3D, except the $z_c$ at
3D $\mu = 0.2$. The high-friction 3D points do not resolve with this protocol.

## Reproduction

```
cd ~/repos/SoftPack
julia --project=. benchmarks/paper_figures.jl                       # 480 runs; resumable; shard k/n optional
julia --project=. benchmarks/paper_figures_lambda1.jl OUT.csv 0/8   # 240 runs in total, one call per shard k/8
julia --project=. benchmarks/paper_figures/analyze.jl
julia --project=. benchmarks/paper_figures/force_network.jl
julia --project=. benchmarks/paper_figures/verify_rows.jl paper_benchmarks.csv out.csv 0 1 0   # rerun every row, compare
```

A rerun of the first set skips every row already present. `analyze.jl` reads `paper_benchmarks.csv`
and `paper_benchmarks_lambda1.csv`, rewrites the four data figures, the tables, the fit-window scan, the
stiffness sensitivity table and the scorecard next to the CSVs, and copies the figures and scorecard into
`docs/src/benchmarks`. The 609 rows of the first revision were rerun with the current code (`verify_rows.jl`) and
reproduce exactly, field by field (phi, z, rattlers, steps, convergence). The 111 rows added in this
revision were generated by the same code and were not rerun separately; `verify_rows.jl` checks any
set of rows.

## References

- **[OHern2002]** Corey S. O'Hern, Stephen A. Langer, Andrea J. Liu, Sidney R. Nagel (2002).
  *Random packings of frictionless particles*. Physical Review Letters **88**, 075507. The
  bidisperse values 0.842 (2D) and 0.648 (3D) are printed on p. 3.
- **[OHern2003]** Corey S. O'Hern, Leonardo E. Silbert, Andrea J. Liu, Sidney R. Nagel (2003).
  *Jamming at zero temperature and zero applied stress: The epitome of disorder*. Physical Review E
  **68**, 011306. Table I gives the exponents and their errors; Eq. 5 gives $0.639 \pm 0.001$ for 3D
  monodisperse spheres.
- **[Silbert2010]** Leonardo E. Silbert (2010). *Jamming of frictional spheres and random loose
  packing*. Soft Matter **6**, 2918–2924. Silbert's arXiv v1 (arXiv:1108.0012) is the copy used for Table I
  and the stiffness ratio; the published typeset text was not read.
- **[Xiong2019]** Fansheng Xiong, Philip Wang, Abram H. Clark, Thibault Bertrand, Nicholas T. Ouellette,
  Mark D. Shattuck, Corey S. O'Hern (2019). *Comparison of shear and compression jammed packings of
  frictional disks*. Granular Matter **21**, 109.
