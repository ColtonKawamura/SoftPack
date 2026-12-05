# Tangential stiffness sensitivity (2D, N = 1024)

The same friction sweep at the default matched stiffness ratio (k_t/k_n = 1/3 in 2D,
two seeds) and at the paper's k_t/k_n = 1 (five seeds). Only 2D is compared, because
the 3D matched runs were at N = 512 and the 3D paper runs at N = 1024.

| mu | phi_c matched | phi_c lambda = 1 | difference | z_c matched | z_c lambda = 1 | difference |
|---|---|---|---|---|---|---|
| 0 | 0.8409 | 0.8408 | -0.0001 | 3.978 | 3.983 | +0.005 |
| 0.01 | 0.8361 | 0.8379 | +0.0019 | 3.928 | 3.926 | -0.002 |
| 0.1 | 0.8229 | 0.8227 | -0.0002 | 3.649 | 3.651 | +0.002 |
| 0.2 | 0.8030 | 0.8092 | +0.0062 | 3.434 | 3.455 | +0.020 |
| 0.5 | 0.7926 | 0.7924 | -0.0002 | 3.148 | 3.152 | +0.004 |
| 1 | 0.7777 | 0.7812 | +0.0035 | 3.056 | 3.061 | +0.006 |
