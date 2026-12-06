# SoftPack paper-benchmark fits

`phi_c` is the zero-pressure intercept with the published exponent held fixed, fitted on
P <= 1e-3. `c` is fitted on 0.002 <= dphi <= 0.03 with P >= 1e-4; if fewer than two points
lie there, the window is widened to any dphi >= 0.002 with P >= 1e-4. `zeta` (the z
exponent, z_c = 2D) is fitted on 0.002 <= dphi <= 0.10 with P >= 1e-4 and z - z_c > 0.01.
The free-z_c fit uses P >= 1e-4 and dphi > 0. The +/- values and the brackets are seed
bootstrap spreads (2000 resamples of the seeds, fixed RNG). The least-squares errors of the
first version had one degree of freedom and were about five times too small.

| D | contact | N | seeds | phi_c | phi* | c | c (paper) | zeta | zeta (paper) | z_c (free) | p0 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 2 | Hertzian | 1024 | 8 | 0.8411 ± 0.0003 | 0.842 | 1.60 ± 0.09 [1.43, 1.78] | 1.50 | 0.57 ± 0.01 | 0.48 | 3.94 ± 0.01 | 0.508 |
| 2 | Hookean | 1024 | 8 | 0.8408 ± 0.0002 | 0.842 | 1.03 ± 0.06 [0.95, 1.16] | 1.01 | 0.54 ± 0.03 | 0.49 | 3.99 ± 0.01 | 0.463 |
| 3 | Hertzian | 1024 | 8 | 0.6456 ± 0.0003 | 0.648 | 1.57 ± 0.13 [1.32, 1.84] | 1.51 | 0.56 ± 0.02 | 0.49 | 5.84 ± 0.02 | 0.352 |
| 3 | Hookean | 1024 | 8 | 0.6440 ± 0.0004 | 0.648 | 1.07 ± 0.11 [0.87, 1.33] | 1.03 | 0.55 ± 0.04 | 0.47 | 5.93 ± 0.03 | 0.403 |
