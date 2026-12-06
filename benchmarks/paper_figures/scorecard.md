# SoftPack benchmark scorecard

Each check: the SoftPack value with its own standard error, the published value with its
published error (O'Hern 2003 Table I: c +/-0.03, z exponent +/-0.04, z_c +/-0.03; phi_J
rounding +/-0.0005; Silbert 2010: the assumed 1, 2 or 4 percent by mu). z is the difference
over the combined standard error. "consistent" means |z| <= 2; "tension" means the
difference is too large for the stated errors, so agreement does not hold at those errors.
Friction rows exist only where the P -> 0 slope resolves.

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
