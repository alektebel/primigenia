# L0 scorecard: foot slip and gait numbers, the world at M = 1 (legacy) against M = 1.87

From `make godot-loco-score` (7 zoo bodies; walk = the Alt gait, gallop = the default run); the first value is the run with LOCO_LEGACY=1 (accel, brake, grip and jog_k at their pre-A164 values, animation at M = 1). Gait from the physical Froude number (v/M); stride exponent GAME_STRIDE_EXP = 0 (cadence x M), see loco_controller.gd. Gate: foot slip p95 under 3 cm.

| body | scenario | speed m/s (M=1 -> M=1.87) | foot slip p95 cm | foot slip mean cm | cadence Hz | stride m | duty |
|---|---|---|---|---|---|---|---|
| mite | walk | 0.89 -> 1.66 | 0.00 -> 0.01 | 0.00 -> 0.00 | 3.68 -> 6.88 | 0.24 -> 0.24 | 0.55 -> 0.56 |
| mite | gallop | 2.68 -> 4.99 | 0.01 -> 0.23 | 0.00 -> 0.05 | 3.00 -> 5.70 | 0.89 -> 0.88 | 0.23 -> 0.23 |
| trotter | walk | 1.40 -> 2.62 | 0.00 -> 0.00 | 0.00 -> 0.00 | 1.33 -> 2.48 | 1.05 -> 1.06 | 0.70 -> 0.69 |
| trotter | gallop | 4.22 -> 6.27 | 1.63 -> 1.09 | 0.26 -> 0.18 | 1.38 -> 2.08 | 3.04 -> 3.01 | 0.25 -> 0.25 |
| hero | walk | 1.98 -> 3.69 | 0.05 -> 0.00 | 0.09 -> 0.00 | 1.04 -> 2.08 | 1.89 -> 1.78 | 0.70 -> 0.69 |
| hero | gallop | 5.79 -> 6.23 | 1.20 -> 0.81 | 0.15 -> 0.10 | 1.90 -> 2.32 | 3.10 -> 2.73 | 0.54 -> 0.60 |
| giant | walk | 2.28 -> 4.25 | 0.00 -> 0.00 | 0.02 -> 0.01 | 1.02 -> 2.10 | 2.23 -> 2.07 | 0.70 -> 0.69 |
| giant | gallop | 5.84 -> 6.19 | 2.77 -> 2.28 | 0.44 -> 0.31 | 1.49 -> 2.09 | 3.97 -> 3.03 | 0.55 -> 0.62 |
| longneck | walk | 1.55 -> 2.89 | 0.00 -> 0.00 | 0.00 -> 0.00 | 1.20 -> 2.20 | 1.29 -> 1.32 | 0.70 -> 0.70 |
| longneck | gallop | 4.67 -> 6.28 | 0.00 -> 0.00 | 0.00 -> 0.00 | 2.61 -> 4.04 | 1.81 -> 1.59 | 0.54 -> 0.60 |
| centipede | walk | 1.33 -> 2.48 | 0.02 -> 0.10 | 0.03 -> 0.05 | 1.90 -> 3.48 | 0.70 -> 0.71 | 0.68 -> 0.68 |
| centipede | gallop | 4.01 -> 6.23 | 0.12 -> 0.52 | 0.02 -> 0.10 | 4.61 -> 7.18 | 0.87 -> 0.88 | 0.56 -> 0.56 |
| hexapod | walk | 1.29 -> 2.40 | 0.01 -> 0.06 | 0.01 -> 0.03 | 1.53 -> 2.83 | 0.84 -> 0.85 | 0.66 -> 0.66 |
| hexapod | gallop | 3.88 -> 6.22 | 0.06 -> 0.31 | 0.01 -> 0.05 | 3.38 -> 5.41 | 1.15 -> 1.16 | 0.51 -> 0.52 |
