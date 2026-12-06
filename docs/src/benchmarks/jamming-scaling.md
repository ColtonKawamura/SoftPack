# Jamming scaling at zero temperature

*Up:* [Benchmarks](index.md)

[OHern2003] measured how the pressure and the coordination number approach the jamming point for
frictionless disks and spheres, with harmonic and Hertzian contacts. The paper's fits are

$$P = p_0\,(\varphi-\varphi_c)^{c}, \qquad z-z_c = Z_0\,(\varphi-\varphi_c)^{1/2},$$

with $c = \alpha - 1$ (their Eq. 10). Their Table I gives $c = 1.01$ for harmonic and $c = 1.50$ for
Hertzian contacts in 2D bidisperse and 3D monodisperse packings, $c = 1.03$ and $1.51$ in 3D bidisperse,
and $Z_c = 2d$ ($3.98$ in 2D and $5.98$ in 3D). Table I also gives the bidisperse coordination exponents
$0.49$ and $0.48$ (2D) and $0.47$ and $0.49$ (3D), and the errors $\pm 0.03$ on $c$, $\pm 0.04$ on the
coordination exponent and $\pm 0.03$ on $Z_c$. The jamming packing fraction for the bidisperse mixture is
$\varphi_J \approx 0.842$ in 2D and $0.648$ in 3D [OHern2002].

The paper does not print the pressure normalization used on the figures. The figures plot
$P\,d^{2-D}/k$ for Hookean contacts and $P\,d^{5/2-D}/k$ for Hertzian ones; that is SoftPack's choice of
units, and the exponents do not depend on it.

## Pressure

![Pressure versus distance to jamming](fig1_ohern_pressure_scaling.svg)

*Pressure against $\varphi-\varphi_c$, for 2D and 3D bidisperse packings at $N = 1024$, eight seeds each.
Points are the seed mean with one standard deviation (horizontal, in $\varphi$). The solid line is the
fit on $0.002 \le \varphi-\varphi_c \le 0.03$, the dotted vertical lines mark that window, and the black
dashed line has the published slope anchored at the middle of the window.*

## Coordination

![Coordination versus distance to jamming](fig2_ohern_coordination_scaling.svg)

*Excess contact number against $\varphi-\varphi_c$. The fit window is $0.002 \le \varphi-\varphi_c \le 0.10$.
O'Hern's Fig. 9 plots only about $10^{-6}$ to $10^{-2}$ in $\varphi-\varphi_c$ (read off the figure, low
resolution), so the top of this window may go beyond it. The black dashed line has the published slope
$1/2$.*

## Numbers

| $D$ | contact | $N$ | seeds | $\varphi_c$ | $\varphi^*$ | $c$ | $c$ (paper) | $\zeta$ | $\zeta$ (paper) | $z_c$ (free) | $p_0$ |
|---|---|---|---|---|---|---|---|---|---|---|---|
| D | contact | N | seeds | phi_c | phi* | c | c (paper) | zeta | zeta (paper) | z_c (free) | p0 |
| 2 | Hertzian | 1024 | 8 | 0.8411 ± 0.0003 | 0.842 | 1.60 ± 0.09 [1.43, 1.78] | 1.50 | 0.57 ± 0.01 | 0.48 | 3.94 ± 0.01 | 0.508 |
| 2 | Hookean | 1024 | 8 | 0.8408 ± 0.0002 | 0.842 | 1.03 ± 0.06 [0.95, 1.16] | 1.01 | 0.54 ± 0.03 | 0.49 | 3.99 ± 0.01 | 0.463 |
| 3 | Hertzian | 1024 | 8 | 0.6456 ± 0.0003 | 0.648 | 1.57 ± 0.13 [1.32, 1.84] | 1.51 | 0.56 ± 0.02 | 0.49 | 5.84 ± 0.02 | 0.352 |
| 3 | Hookean | 1024 | 8 | 0.6440 ± 0.0004 | 0.648 | 1.07 ± 0.11 [0.87, 1.33] | 1.03 | 0.55 ± 0.04 | 0.47 | 5.93 ± 0.03 | 0.403 |

The $\pm$ values are seed-bootstrap standard deviations, 2000 resamples of the eight seeds. The brackets
on $c$ are the 95 percent interval of the resamples. The first version of this table had least-squares
errors with one degree of freedom, which were about five times too small.

**What the numbers say.**

- **Pressure exponent.** All four cases are consistent with Table I: $|z| \le 1.0$ for $c$, with errors of
  $\pm 0.06$ to $\pm 0.13$. The window scan (`window_scan.md`) gives $1.60$ to $1.63$ for 2D Hertzian,
  $1.57$ to $1.61$ for 3D Hertzian, $1.03$ for 2D Hookean and $1.02$ to $1.07$ for 3D Hookean. The windows
  were chosen for their point counts, three to five pressures each.
- **Coordination exponent.** The 2D Hertzian value $0.57 \pm 0.01$ is in tension with $0.48 \pm 0.04$
  ($z = +2.2$). The 2D Hookean value $0.54$, the 3D Hookean $0.55$ and the 3D Hertzian $0.56$ are
  consistent ($z$ from $+0.9$ to $+1.7$).
- **Zero-pressure intercept.** The $\varphi_c$ of the fit is the $P \le 10^{-3}$ intercept with the published
  exponent fixed. 2D Hertzian $0.8411$ is consistent with $0.842$; 2D Hookean $0.8408$ is in tension
  ($z = -2.3$), a difference three times the finite-size shift between $N = 1024$ and $N = 2048$. The two 3D
  intercepts $0.6440$ and $0.6456$ are in tension with $0.648$ ($z = -6.3$ and $-4.1$). Part of the 3D gap is
  finite size: at $P = 10^{-4}$ the value rises by $0.0014$ from $N = 1024$ to $N = 2048$.
- **Isostatic $z_c$.** The free intercept of $z = z_c + Z_0\sqrt{\varphi-\varphi_c}$, the fit O'Hern use, gives $3.94$
  and $3.99$ in 2D and $5.93$ and $5.84$ in 3D. The 3D Hertzian value is in tension ($z = -3.8$). With the
  exponent free, the intercepts are $4.01$ and $3.95$ in 2D and $6.03$ and $6.03$ in 3D (the Hookean and
  Hertzian exponents being $0.56$ and $0.51$ in 2D and $0.61$ and $0.58$ in 3D). The comparison with Table I is
  like for like only with $\zeta = 1/2$, because that is how Table I was made; with the exponent free the
  isostatic value $6$ is recovered in 3D.
- **$p_0$** is not a pass/fail number. It depends on the stiffness convention and on the choice of
  $\varphi_c$. O'Hern's pair stiffness $\epsilon/\sigma_{ij}^{\alpha}$ does not appear in the 2003 paper or its
  preprint as far as checked, so SoftPack's stiffness is not compared with it.

## Method

- $\varphi_c$: the zero-pressure intercept with the published exponent held fixed ($c = 1$ Hookean, $3/2$
  Hertzian), fitted on $P \le 10^{-3}$ by linear regression.
- $c$: a log-log fit of $P$ against $\varphi-\varphi_c$ on $0.002 \le \varphi-\varphi_c \le 0.03$ with $P \ge 10^{-4}$; if
  fewer than two points lie there, the window is widened to any $\varphi-\varphi_c \ge 0.002$ with $P \ge 10^{-4}$.
- $\zeta$: a log-log fit of $z - z_c$ on $0.002 \le \varphi-\varphi_c \le 0.10$ with $P \ge 10^{-4}$ and $z-z_c > 0.01$.
- Errors: seed bootstrap, 2000 resamples, fixed generator. Fit windows were chosen for point counts (see the
  window scan). The reproducible code is `benchmarks/paper_figures/analyze.jl`.

## References

- **[OHern2002]** Corey S. O'Hern, Stephen A. Langer, Andrea J. Liu, Sidney R. Nagel (2002).
  *Random packings of frictionless particles*. Physical Review Letters **88**, 075507. The
  bidisperse values 0.842 (2D) and 0.648 (3D) are printed on p. 3.
- **[OHern2003]** Corey S. O’Hern, Leonardo E. Silbert, Andrea J. Liu, Sidney R. Nagel (2003). *Jamming at zero temperature and zero applied stress: The epitome of disorder*. Physical Review E **68**, 011306. [doi:10.1103/physreve.68.011306](https://doi.org/10.1103/physreve.68.011306).
