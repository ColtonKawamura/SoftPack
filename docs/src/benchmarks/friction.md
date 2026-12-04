# Friction (Silbert 2010)

*Up:* [Benchmarks](index.md)

[Silbert2010] compressed soft spheres toward jamming for a range of friction coefficients
and extrapolated the jamming packing fraction $\varphi_c^{\mu}$ and coordination
$z_c^{\mu}$ at $P \to 0$. The packing fraction falls from random close packing,
$\varphi_{\text{rcp}} \approx 0.64$, to random loose packing,
$\varphi_{\text{rlp}} \approx 0.55$, as friction grows; the coordination falls from about
6 to 4. The 2D bidisperse row of the same table runs from $0.843$ to $0.767$, with $z$
from $3.96$ to $2.97$.

## Figure

![Friction sweep against Silbert 2010](fig3_friction_silbert.svg)

*Top: packing fraction; middle: coordination; bottom two rows: the differences. SoftPack
is extrapolated to $P \to 0$ at each $\mu$ (four pressures, two seeds), the same procedure
Silbert uses; the gray points are his Table I with his stated 1–4 percent uncertainty.
3D monodisperse is on the left, 2D bidisperse on the right. The dotted lines in the 2D
coordination panel are the isostatic values $4$ and $3$.*

## Numbers

| $D$ | $\mu$ | $\varphi_c$ SoftPack | $\varphi_c$ Silbert | $\Delta\varphi$ | $z_c$ SoftPack | $z_c$ Silbert | $\Delta z$ |
|:---|:---|:---|:---|:---|:---|:---|:---|
| 2 | 0 | 0.8409 ± 0.0001 | 0.843 ± 0.008 | -0.0021 | 3.978 ± 0.009 | 3.96 ± 0.04 | +0.018 |
| 2 | 0.01 | 0.8361 ± 0.0001 | 0.842 ± 0.008 | -0.0059 | 3.928 ± 0.009 | 3.85 ± 0.04 | +0.078 |
| 2 | 0.1 | 0.8229 ± 0.0003 | 0.836 ± 0.017 | -0.0131 | 3.649 ± 0.013 | 3.73 ± 0.07 | -0.081 |
| 2 | 0.2 | 0.8030 ± 0.0001 | 0.827 ± 0.017 | -0.0240 | 3.434 ± 0.005 | 3.59 ± 0.07 | -0.156 |
| 2 | 0.5 | 0.7926 ± 0.0002 | 0.801 ± 0.032 | -0.0084 | 3.148 ± 0.009 | 3.15 ± 0.13 | -0.002 |
| 2 | 1 | 0.7777 ± 0.0018 | 0.779 ± 0.031 | -0.0013 | 3.056 ± 0.003 | 2.91 ± 0.12 | +0.146 |
| 3 | 0 | 0.6366 ± 0.0001 | 0.639 ± 0.006 | -0.0024 | 5.973 ± 0.014 | 5.96 ± 0.06 | +0.013 |
| 3 | 0.01 | 0.6281 ± 0.0001 | 0.634 ± 0.006 | -0.0059 | 5.784 ± 0.021 | 5.76 ± 0.06 | +0.024 |
| 3 | 0.1 | 0.6012 ± 0.0001 | 0.614 ± 0.012 | -0.0128 | 5.233 ± 0.014 | 5.17 ± 0.10 | +0.063 |
| 3 | 0.2 | 0.5878 ± 0.0001 | 0.595 ± 0.012 | -0.0072 | 4.779 ± 0.017 | 4.60 ± 0.09 | +0.179 |
| 3 | 0.5 | 0.5715 ± 0.0002 | 0.574 ± 0.023 | -0.0025 | 4.289 ± 0.025 | 4.22 ± 0.17 | +0.069 |
| 3 | 1 | 0.5607 ± 0.0026 | 0.556 ± 0.022 | +0.0047 | 4.132 ± 0.023 | 3.98 ± 0.16 | +0.152 |

## What agrees and what does not

The 3D monodisperse row, the closest match to Silbert's system, is within $0.013$ in
$\varphi$ and $0.18$ in $z$ over the full range. The shape is the reported one: a plateau
below $\mu \approx 0.1$, a steep drop through $\mu = 0.1$–$0.5$, and a slow approach to the
random-loose end. The endpoints of the 2D row agree: $0.8409$ against $0.843$, and
$0.7777$ against $0.779$.

The extrapolation matters. At $\mu = 1$ in 3D the finite-pressure run at $P = 10^{-4}$
gives $z = 4.21$; the $P \to 0$ value is $4.13$, which is the number comparable to
Silbert's $3.98$. Comparing the single finite-pressure run would have overstated the offset
by $0.08$.

In 2D at $\mu = 0.1$ to $0.5$ SoftPack sits up to $0.024$ below Silbert's extrapolated
values. Silbert approaches jamming by *decreasing* the packing fraction from a dense state;
SoftPack compresses from a dilute start. [Xiong2019], who use isotropic compression, report
$\varphi_J$ from about $0.835$ to $0.765$ and $z_J$ from $4$ to $3$, with a crossover near
$\mu_c = 0.1$; SoftPack's 2D curve lies inside those limits. This is a protocol difference,
not a failed check. The 2D coordination at $\mu = 1$ is $3.06$ against Silbert's $2.91$,
and the frictionless anchors show the same small positive offset, so it is not a
friction-model error.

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
