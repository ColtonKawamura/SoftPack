# Jamming scaling at zero temperature

*Up:* [Benchmarks](index.md)

[OHern2003] measured how the pressure and the coordination number approach the jamming
point for frictionless disks and spheres, with both harmonic and Hertzian contacts. The
paper fits

$$\frac{P\,d^{2-D}}{k} = p_0\,(\varphi-\varphi_c)^{c}, \qquad z-z_c = Z_0\,(\varphi-\varphi_c)^{1/2},$$

for Hookean contacts, and the same pressure law with the Hertzian pressure unit
$P\,d^{5/2-D}/k$ for Hertzian ones. Their Table I gives $c = 1.01$ for harmonic and
$c = 1.50$ for Hertzian contacts (2D bidisperse; the same values also hold for 3D monodisperse), and $Z_c = 4$ in 2D and $6$ in 3D. For 3D bidisperse Table I gives $c = 1.03$ and $1.51$. The packing fraction
at jamming is $\varphi_J \approx 0.842$ in 2D and $0.648$ in 3D for the bidisperse mixture
[OHern2002].

## Pressure

![Pressure versus distance to jamming](fig1_ohern_pressure_scaling.svg)

*Pressure against $\varphi-\varphi_c$, for 2D and 3D bidisperse packings. Points are the
seed mean with one standard deviation (horizontal, in $\varphi$); the solid line is the fit
on $0.002 \le \varphi-\varphi_c \le 0.03$, the dotted vertical lines mark that window, and
the black dashed line has the published slope anchored at the middle of the window. The 3D
runs are $N = 1024$; the 2D runs are $N = 1024$.*

## Coordination

![Coordination versus distance to jamming](fig2_ohern_coordination_scaling.svg)

*Excess contact number against $\varphi-\varphi_c$. The fit window is $0.002 \le
\varphi-\varphi_c \le 0.10$, O'Hern's Fig. 9 plots only about $10^{-6}$ to $10^{-2}$ (read off the figure, log axes), so the top of this window goes beyond it. The black dashed line has
the published slope $1/2$.*

## Numbers

| $D$ | contact | $N$ | $\varphi_c$ | $\varphi_J$ (paper) | $c$ | $c$ (paper) | $z$ exponent | $z$ exponent (paper) | $z_c$ (free) |
|:---|:---|:---|:---|:---|:---|:---|:---|:---|:---|
| 2 | Hertzian | 1024 | 0.8418 ± 0.0002 | 0.842 | 1.58 ± 0.01 | 1.50 | 0.57 ± 0.01 | 0.48 | 3.938 ± 0.007 |
| 2 | Hookean | 1024 | 0.8408 ± 0.0001 | 0.842 | 1.01 ± 0.01 | 1.01 | 0.52 ± 0.01 | 0.49 | 3.982 ± 0.004 |
| 3 | Hertzian | 1024 | 0.6456 ± 0.0002 | 0.648 | 1.57 ± 0.01 | 1.51 | 0.57 ± 0.00 | 0.49 | 5.835 ± 0.027 |
| 3 | Hookean | 1024 | 0.6439 ± 0.0004 | 0.648 | 1.09 ± 0.09 | 1.03 | 0.55 ± 0.04 | 0.47 | 5.882 ± 0.026 |

The 3D Hookean $c$ depends on the fit window: 1.09 at the reported window, and 1.21 for windows that start at $\varphi-\varphi_c = 0.001$ (`benchmarks/paper_figures/window_scan.md`).

The pressure exponent is the main test. All four cases are within 6 percent of the paper.
The 3D Hertzian case used to be the weak point: at $N = 512$ the three-point fit gave
$1.32$, because the packing fraction at $P = 10^{-4}$ scatters by $0.002$ between seeds and
the fit window then had only three pressures. The table now uses $N = 1024$ with eight
seeds at each of $P = 10^{-4}$, $3 \times 10^{-4}$ and $10^{-3}$, which gives
$1.57 \pm 0.01$. The $N = 512$ value was small-sample scatter, not a defect in the force
law.

The coordination exponent is $0.52$ to $0.57$ against $0.47$ to $0.49$. The excess is the
same sign in every case, about $0.08$. The figure shows the data running parallel to the
$1/2$ guide over three decades; the number is inside the stated $0.10$ tolerance, but it is
a real systematic, not noise.

The last column is the free intercept of $z = z_c + Z_0(\varphi-\varphi_c)^{1/2}$, the fit
O'Hern use to extract the isostatic values. It gives $3.98$ in 2D, against the exact $4$,
and $5.88$ in 3D, $0.12$ below $6$. The 3D number is biased low by the measured exponent
$0.55$: forcing $\zeta = 1/2$ on data that prefer $0.55$ lowers the intercept. The direct
check at the lowest pressure, $z = 6.03$ at $P = 10^{-5}$ (3D Hookean), is $0.034$ above
$6$ (mean of three seeds; individual seeds $6.030$ to $6.039$).

The pressure coefficient $p_0$ is not compared directly. SoftPack uses one stiffness for every pair. O'Hern's Eq. 1 writes the pair potential with the overlap divided by $\sigma_{ij}$, so the effective pair stiffness is $\epsilon/\sigma_{ij}^{\alpha}$: a pair of large particles is softer than a pair of small ones. The effect of that on $p_0$ is not quantified here. The exponent is the transportable comparison.

## Reproduce

The run script, the raw CSV and the analysis script are in
[`benchmarks/paper_figures`](https://github.com/ColtonKawamura/SoftPack/tree/main/benchmarks/paper_figures).

## References

- **[OHern2002]** Corey S. O'Hern, Stephen A. Langer, Andrea J. Liu, Sidney R. Nagel (2002).
  *Random packings of frictionless particles*. Physical Review Letters **88**, 075507. The
  bidisperse values 0.842 (2D) and 0.648 (3D) are printed on p. 3.
- **[OHern2003]** Corey S. O’Hern, Leonardo E. Silbert, Andrea J. Liu, Sidney R. Nagel (2003). *Jamming at zero temperature and zero applied stress: The epitome of disorder*. Physical Review E **68**, 011306. [doi:10.1103/physreve.68.011306](https://doi.org/10.1103/physreve.68.011306).
