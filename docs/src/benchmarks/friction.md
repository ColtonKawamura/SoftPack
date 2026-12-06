# Friction (Silbert 2010)

*Up:* [Benchmarks](index.md)

[Silbert2010] compressed soft spheres toward jamming for a range of friction coefficients
and extrapolated the jamming packing fraction $\varphi_c^{\mu}$ and coordination
$z_c^{\mu}$ at $P \to 0$. The packing fraction falls from random close packing,
$\varphi_{\text{rcp}} \approx 0.64$, to random loose packing,
$\varphi_{\text{rlp}} \approx 0.55$, as friction grows; the coordination falls from about
6 to 4. The 2D bidisperse row of the same table runs from $0.843$ at $\mu = 0$ to $0.767$ at $\mu = 10$, with $z$
from $3.96$ to $2.97$.

## Figure

![Friction sweep against Silbert 2010](fig3_friction_silbert.svg)

*Top: packing fraction; middle: coordination; bottom two rows: the differences. SoftPack is extrapolated to $P \to 0$ at each $\mu$ (four pressures, five seeds, the stiffness ratio $\lambda = k_t/k_n = 1$ that Silbert uses). The gray points are his Table I with the 1, 2 or 4 percent uncertainty assumed by $\mu$; his caption gives only the range "less than 1% for small $\mu$ to 4% at larger values". A gray $\times$ marks a $\mu$ where SoftPack's $P \to 0$ extrapolation does not resolve: it shows Silbert's value only, and no SoftPack value is reported there. 3D monodisperse is on the left, 2D bidisperse on the right. The dotted lines in the 2D coordination panel are the isostatic values $4$ and $3$.*

The default `stiffness_ratio = :matched` is $1/3$ in 2D and $2/7$ in 3D. The matched sweep (two seeds) is a sensitivity check: it moves 2D $\varphi_c$ by at most $0.006$ (at $\mu = 0.2$), by $0.004$ or less at the other $\mu$, and 2D $z_c$ by at most $0.020$ (`silbert_lambda_sensitivity.md`).

## Numbers

| $D$ | $\mu$ | $\varphi_c$ SoftPack | $\varphi_c$ Silbert | $\Delta\varphi$ | $z_c$ SoftPack | $z_c$ Silbert | $\Delta z$ |
|:---|:---|:---|:---|:---|:---|:---|:---|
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

## What agrees and what does not

**What agrees.** Every resolved value is compared as a $z$-score against Silbert's table (see the
[Scorecard](scorecard.md) for each one).

- 2D bidisperse: every resolved $\mu$ is consistent for $\varphi_c$ and $z_c$ ($|z| \le 2.0$). The largest
  differences are $0.018$ in $\varphi_c$ (2.2 percent, at $\mu = 0.2$) and $0.135$ in $z_c$ (3.8 percent, at
  $\mu = 0.2$).
- 3D monodisperse: every resolved $\varphi_c$ is consistent, the largest $0.013$ (2.1 percent) at $\mu = 0.1$.
  The $z_c$ values are consistent at $\mu = 0$, $0.01$ and $0.1$.
- The shape is the reported one: a plateau below $\mu \approx 0.1$, a drop between $\mu = 0.1$ and
  $\mu = 0.5$, and a slow approach to the random-loose end.

**What does not agree, and why.**

- The 3D isostatic $z_c$ at $\mu = 0.2$ is $0.237$ above Silbert's table ($4.84$ against $4.60$, 5.2 percent,
  $z = +2.6$). At $\mu \le 0.1$ the 3D $z_c$ is $0.03$ to $0.09$ above his table, with the same sign as the
  frictionless anchors ($+0.023$ in 2D and $+0.030$ in 3D). The cause of the $\mu = 0.2$ value is not tested.
- Three points do not resolve: 2D $\mu = 1$ (slope $-0.27 \pm 0.36$), 3D $\mu = 0.5$ (slope $0.88 \pm 0.63$) and
  3D $\mu = 1$ (slope $-2.33 \pm 1.00$). A $P \to 0$ intercept needs a positive $\varphi$ slope at three standard
  errors, so these are listed as unresolved. These are the high-friction points, where Silbert's
  random-loose-packing result lives, so this comparison does not cover that end of his sweep. The
  finite-pressure run at $P = 10^{-4}$ does not substitute for them.
- Xiong et al. (2019) use isotropic compression and report $\varphi_J$ from about $0.835$ at small $\mu$ to
  $0.765$ in the large-$\mu$ limit (their Sec. 3.1; their conclusion rounds the large-$\mu$ value to $0.76$).
  SoftPack's 2D $\varphi_c$ is $0.006$ and $0.003$ above $0.835$ at $\mu = 0$ and $0.01$, and inside the range at
  larger $\mu$. This is the protocol dependence, not a test of agreement.

## Force networks

![Force networks at mu = 0, 0.1 and 1](fig4_force_network.svg)

*2D bidisperse packings at $N = 1024$, $P = 10^{-4}$, seed 1; each contact is a line
between particle centers, with the width proportional to the normal force. The network
thins and the force chains become more pronounced as friction increases. The numbers under
each panel are the finite-pressure state point that the table extrapolates from: compare
$z = 4.04$, $3.69$ and $3.10$ with the table's $3.98$, $3.65$ and $3.06$.*

The object is the one in O'Hern's Fig. 20 and Silbert's Fig. 2: a real jammed force
network, not a rendering of the input configuration. The visual is the qualitative
counterpart of the contact numbers in the table.

## Reproduce

The run script, the raw CSV and the analysis script are in
[`benchmarks/paper_figures`](https://github.com/ColtonKawamura/SoftPack/tree/main/benchmarks/paper_figures).

## References

- **[Silbert2010]** Leonardo E. Silbert (2010). *Jamming of frictional spheres and random loose packing*. Soft Matter **6**, 2918–2924. [doi:10.1039/c001973a](https://doi.org/10.1039/c001973a).
- **[Xiong2019]** Fansheng Xiong, Philip Wang, Abram H. Clark, Thibault Bertrand, Nicholas T. Ouellette, Mark D. Shattuck, Corey S. O’Hern (2019). *Comparison of shear and compression jammed packings of frictional disks*. Granular Matter **21**, 109. [doi:10.1007/s10035-019-0964-9](https://doi.org/10.1007/s10035-019-0964-9).
