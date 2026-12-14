# Benchmarks

SoftPack is checked against the packing literature, not only against its own tests. This
section collects the comparisons, the figures and the numbers behind them.

## Headline: the jamming density

![Jamming density versus system size](fig0_jamming_density_finite_size.svg)

*Hookean bidisperse packings at $P = 10^{-4}$, with 8 seeds up to $N = 1024$, 4 at $N = 2048$ and 2 at $N = 4096$. The dashed line is the published value, $\varphi_J = 0.842$ in 2D and $0.648$ in 3D [OHern2002]; that paper gives no error for these two numbers. At $N = 4096$ SoftPack gives $0.8415$ in 2D and $0.6459$ in 3D, $0.0005$ and $0.0021$ below the line.*

In 2D the finite-size trend extrapolates to $0.8413$ to $0.8423$ across the forms tried, which contains the published $0.842$. In 3D the data sit near $0.646$ for $N$ between $1024$ and $4096$, and the extrapolated limit runs from $0.6456$ to $0.6475$ depending on the form of the finite-size correction. The 3D data neither confirm nor exclude $0.648$. The full table, method and caveats are on the [Jamming density](jamming-density.md) page.

## Scorecard

Each check is a $z$-score: the difference from the published value, over the combined standard error of SoftPack (a seed bootstrap) and of the published value (Table I errors, the rounding of $0.842$ and $0.648$, and Silbert's assumed errors). "Consistent" means $|z| \le 2$. The constants were chosen after the first look at these results, so read the table as a summary.

| Check | SoftPack | Paper | Result |
| --- | --- | --- | --- |
| $\varphi_J$, 2D, $N = 4096$ (2 seeds) | 0.8415 | 0.842 | consistent ($z = -1.1$) |
| $\varphi_J$, 3D, $N = 4096$ (2 seeds) | 0.6459 | 0.648 | tension ($z = -3.0$) |
| Pressure exponent $c$, 2D Hookean / Hertzian | 1.03 ± 0.06 / 1.60 ± 0.09 | 1.01 / 1.50 | consistent ($|z| \le 1.0$) |
| Pressure exponent $c$, 3D Hookean / Hertzian | 1.07 ± 0.11 / 1.57 ± 0.13 | 1.03 / 1.51 | consistent ($|z| \le 0.5$) |
| Coordination exponent $\zeta$, 2D Hookean / Hertzian | 0.54 ± 0.03 / 0.57 ± 0.01 | 0.49 / 0.48 | Hertzian tension ($z = +2.2$) |
| Coordination exponent $\zeta$, 3D Hookean / Hertzian | 0.55 ± 0.04 / 0.56 ± 0.02 | 0.47 / 0.49 | consistent ($z \le 1.7$) |
| $\varphi_c$ at $N = 1024$, 2D Hookean / Hertzian | 0.8408 / 0.8411 | 0.842 | Hookean tension ($z = -2.3$) |
| $\varphi_c$ at $N = 1024$, 3D Hookean / Hertzian | 0.6440 / 0.6456 | 0.648 | tension ($z = -6.3$ / $-4.1$) |
| Isostatic $z_c$ (fixed $\zeta = 1/2$), 2D / 3D Hookean | 3.99 / 5.93 | 3.98 / 5.98 | consistent |
| Isostatic $z_c$ (fixed $\zeta = 1/2$), 3D Hertzian | 5.84 | 5.98 | tension ($z = -3.8$) |
| Friction $\varphi_c$ and $z_c$, 2D, resolved $\mu$ | max 2.2 / 3.8 percent | Silbert Table I | consistent ($|z| \le 2.0$) |
| Friction $z_c$, 3D, $\mu = 0.2$ | 4.84 ± 0.01 | 4.60 ± 0.09 | tension ($z = +2.6$) |
| Friction, 3D $\mu = 0.5$ and $\mu = 1$; 2D $\mu = 1$ | unresolved | - | not reported |

Every check, its standard errors and the friction rows are on the [Scorecard](scorecard.md) page. The 3D $z_c$ entries depend on fixing $\zeta = 1/2$, as O'Hern's Table I does; with the exponent free, the 3D intercepts are $6.03$ (Hookean and Hertzian), which is the isostatic value.

## What is compared

Three questions a reader should ask before trusting a packing:

- Does SoftPack reach the same jamming packing fraction as the standard frictionless
  packings, at the sizes where the published value is defined? See [Jamming density](jamming-density.md).
- Does it show the same pressure and contact-number scaling as the jamming point is
  approached? The pressure should vanish as $\Delta\varphi$ for Hookean contacts and as
  $\Delta\varphi^{3/2}$ for Hertzian ones; the excess coordination should grow as
  $\Delta\varphi^{1/2}$. See [Jamming scaling (O'Hern 2003)](jamming-scaling.md).
- Does friction move the packing to the same loose states, and does it produce the same
  contact network? The reference is [Silbert2010], with [Xiong2019] as context for the 2D values. See [Friction (Silbert 2010)](friction.md).
- Is a packing made by compression alone stable against shear in every direction?
  [DagoisBohy2012] showed compression-only packings can be unstable to shear near
  jamming; the same test runs on every packing `pack()` makes. See
  [Shear stability (PRL 2012)](shear-modulus.md).

## The default packing

```@raw html
<video autoplay loop muted playsinline poster="packing_poster.png" width="100%">
  <source src="packing.mp4" type="video/mp4">
  The poster frame shows the finished packing; the movie needs a browser that plays MP4.
</video>
```

*The default `pack()` run: 256 frictionless Hookean disks, 50:50 bidisperse with diameter
ratio 1.4, compressed from $\varphi = 0.25$ to $P = 10^{-4}$. The frame is the periodic
box; blue and orange mark the two diameters, and every particle is shaded as a ball, so
the contacts read as contacts. The movie is 800 pixels square at 20 frames per second,
one frame every 250 steps. The packing takes under a second; rendering the 351 frames and
encoding them adds about seven seconds.*

The run ends at $\varphi = 0.8387$ and $z = 4.016$ after 12 rattlers are removed, against
the literature values $\varphi_J \approx 0.84$ [OHern2002] and $z_J = 4$ [OHern2003].

## What the checks do not claim

A packing is a protocol-dependent object. The comparisons use the same protocol family as
the papers where the paper defines it; where it does not, the difference is stated on the
page. Finite-size scatter at $N = 512$ is $0.002$ to $0.004$ in $\varphi$, which is why the
3D exponents are quoted with a standard error and not as exact numbers. The section reports
where SoftPack agrees with the papers and where it does not, at the stated errors. It does not claim
that SoftPack's protocol is the papers' protocol.

## References

- **[OHern2002]** Corey S. O'Hern, Stephen A. Langer, Andrea J. Liu, Sidney R. Nagel (2002).
  *Random packings of frictionless particles*. Physical Review Letters **88**, 075507. The
  bidisperse values 0.842 (2D) and 0.648 (3D) are printed on p. 3.
- **[OHern2003]** Corey S. O’Hern, Leonardo E. Silbert, Andrea J. Liu, Sidney R. Nagel (2003). *Jamming at zero temperature and zero applied stress: The epitome of disorder*. Physical Review E **68**, 011306. [doi:10.1103/physreve.68.011306](https://doi.org/10.1103/physreve.68.011306).
- **[Silbert2010]** Leonardo E. Silbert (2010). *Jamming of frictional spheres and random loose packing*. Soft Matter **6**, 2918–2924. [doi:10.1039/c001973a](https://doi.org/10.1039/c001973a).
- **[Xiong2019]** Fansheng Xiong, Philip Wang, Abram H. Clark, Thibault Bertrand, Nicholas T. Ouellette, Mark D. Shattuck, Corey S. O’Hern (2019). *Comparison of shear and compression jammed packings of frictional disks*. Granular Matter **21**, 109. [doi:10.1007/s10035-019-0964-9](https://doi.org/10.1007/s10035-019-0964-9).
- **[DagoisBohy2012]** Simon Dagois-Bohy, Brian P. Tighe, Johannes Simon, Silke Henkes, Martin van Hecke (2012). *Soft-sphere packings at finite pressure but unstable to shear*. Physical Review Letters **109**, 095703. [doi:10.1103/PhysRevLett.109.095703](https://doi.org/10.1103/PhysRevLett.109.095703).
