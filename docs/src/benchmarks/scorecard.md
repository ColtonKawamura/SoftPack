# SoftPack benchmark scorecard

Every check, the SoftPack value, the published value and the difference. The last
column says whether the difference is inside its tolerance, fixed in analyze.jl before
the comparison: phi_c 0.006; phi at the largest N 0.003; c 10 percent relative; zeta and
free z_c 0.10 absolute (z_c against Table I); friction phi_c and z_c 4 percent relative
(Silbert's upper bound). "outside" marks a difference beyond its tolerance. Friction
rows use only the mu values whose P -> 0 slope resolves (see the friction page).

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
