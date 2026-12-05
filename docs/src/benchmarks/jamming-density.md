# Jamming density

*Up:* [Benchmarks](index.md)

The most basic number in the field is the jamming packing fraction: $\varphi_J \approx
0.842$ for bidisperse disks and $0.648$ for bidisperse spheres [OHern2002]. It is an
infinite-size value. The check is therefore not one run at one size but the trend with
$N$: does SoftPack's $\varphi(N)$ converge to the published number?

## Figure

![Jamming density versus system size](fig0_jamming_density_finite_size.svg)

*Hookean bidisperse packings at $P = 10^{-4}$. Points are the mean over seeds with one
sample standard deviation; the dashed line is the published value $\varphi_J$ from [OHern2002], which prints no error for these two values.*

## Numbers

| $D$ | $N$ | seeds | $\varphi$ | sd | $z$ | sd |
|:---|:---|:---|:---|:---|:---|:---|
| 2 | 64 | 8 | 0.8297 | 0.0057 | 3.992 | 0.015 |
| 2 | 128 | 8 | 0.8368 | 0.0035 | 4.022 | 0.020 |
| 2 | 256 | 8 | 0.8387 | 0.0021 | 4.025 | 0.010 |
| 2 | 512 | 8 | 0.8394 | 0.0031 | 4.039 | 0.006 |
| 2 | 1024 | 8 | 0.8409 | 0.0005 | 4.043 | 0.004 |
| 2 | 2048 | 4 | 0.8413 | 0.0010 | 4.046 | 0.003 |
| 2 | 4096 | 2 | 0.8415 | 0.0001 | 4.044 | 0.002 |
| 3 | 64 | 8 | 0.6336 | 0.0055 | 6.020 | 0.024 |
| 3 | 128 | 8 | 0.6412 | 0.0025 | 6.059 | 0.017 |
| 3 | 256 | 8 | 0.6424 | 0.0025 | 6.099 | 0.014 |
| 3 | 512 | 8 | 0.6423 | 0.0028 | 6.110 | 0.011 |
| 3 | 1024 | 8 | 0.6446 | 0.0021 | 6.123 | 0.006 |
| 3 | 2048 | 4 | 0.6460 | 0.0010 | 6.126 | 0.007 |
| 3 | 4096 | 2 | 0.6459 | 0.0007 | 6.132 | 0.000 |

## Reading

- At $N = 4096$, $\varphi = 0.8415 \pm 0.0001$ in 2D, $0.0005$ below the published
  $0.842$; in 3D, $0.6459 \pm 0.0007$, $0.0021$ below $0.648$.
- The approach is from below, as O'Hern's peak position $\varphi_0(N)$ is: their Fig. 8
  fits $\varphi_0 - \varphi^* = \delta_0 L^{-1/\nu}$ with $L = N^{1/d}$, $\delta_0 = 0.12$
  and $1/\nu = 1.40$. The 2D points follow that trend closely; the 3D points approach more
  slowly and are not monotonic between $N = 2048$ and $N = 4096$ at the $0.0001$ level.
- The seed scatter falls with $N$ in 2D from $0.0057$ at $N = 64$ to $0.0005$ at
  $N = 1024$. The 3D scatter is $0.002$–$0.003$ at $N = 256$–$512$, the reason the
  original 3D exponents were noisy; the larger runs are what settle them.
- At $P = 10^{-4}$, a Hookean packing is already within $\Delta\varphi = (P/p_0) \approx
  2 \times 10^{-4}$ of its zero-pressure intercept, so this figure is effectively
  $\varphi_c(N)$. The Hertzian case is not shown here because its finite-pressure offset is
  larger: $(P/p_0)^{2/3} \approx 0.004$. Its $\varphi_c$ is in the scaling table.

## Method

Eight seeds at $N \le 1024$, four at $N = 2048$ and two at $N = 4096$; the default
`FIRE()` and `RelativeForce(1e-8)`, one thread. The error bar is the sample standard
deviation over seeds. The published values carry no error: the $\pm 0.001$ in the 2003 paper belongs to the 3D
monodisperse value $0.639$. The dashed line is drawn at the value alone.

## What it does not claim

O'Hern's $\varphi^*$ is the peak of a distribution of jamming thresholds obtained by
quenching fixed-density configurations; SoftPack compresses to a target pressure from a
dilute start. The comparison is to the limiting value, not to the protocol. The 3D
$N = 4096$ point has two seeds; its error bar is the seed spread, not a converged ensemble.

## Reproduce

```
julia --project=. benchmarks/paper_figures.jl
julia --project=. benchmarks/paper_figures/analyze.jl
```

The finite-size rows are the `finiteness` block of `benchmarks/paper_figures.jl`.

## References

- **[OHern2002]** Corey S. O'Hern, Stephen A. Langer, Andrea J. Liu, Sidney R. Nagel (2002).
  *Random packings of frictionless particles*. Physical Review Letters **88**, 075507. The
  bidisperse values 0.842 (2D) and 0.648 (3D) are printed on p. 3.
- **[OHern2003]** Corey S. O’Hern, Leonardo E. Silbert, Andrea J. Liu, Sidney R. Nagel (2003). *Jamming at zero temperature and zero applied stress: The epitome of disorder*. Physical Review E **68**, 011306. [doi:10.1103/physreve.68.011306](https://doi.org/10.1103/physreve.68.011306).
