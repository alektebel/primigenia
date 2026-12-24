# Locomotion scorecard `alpha-candidate-4`

Rows: body x scenario. PASS/FAIL against `docs/research/loco-reference.json`; `-` = not measurable (reason in the case JSON). Verdict = failed/checked.

| body | scenario | head pitch mean/p95 | shoulder/hip | back slope | roll deg | roll lag | bob % | slip p95 cm | duty | airborne | leg ext | foot spacing | pivot | stall | turn R m | knee flip | pen p95 cm | symmetry | limp index | verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| mite | walk | 0.1 / 3.1 | - | - | 2.6 | 0.04 | - | 0.0 | 0.57 | 0.00 | 0.85 | - | 0.00 | 0.00 | 0.8 | 0.00 | 0.00 | 0.98 | 1.01 | **FAIL** 2/9 |
| mite | gallop | -4.6 / 2.5 | - | - | 5.2 | 0.04 | - | 0.1 | 0.16 | 0.68 | 0.70 | - | 0.00 | 0.00 | 2.0 | 0.00 | 0.00 | 1.04 | 1.07 | **FAIL** 1/8 |
| mite | turn | -0.7 / 2.5 | - | - | 2.2 | 0.04 | - | 0.0 | 0.57 | 0.00 | 0.85 | - | 0.00 | 0.00 | - | 0.00 | 0.00 | 1.00 | 1.00 | **FAIL** 2/7 |
| mite | climb | -0.6 / 5.0 | - | - | 2.2 | 0.08 | - | 0.0 | 0.56 | 0.00 | 0.83 | - | 0.02 | 0.00 | 0.4 | 0.00 | 0.04 | 0.99 | 1.01 | **FAIL** 1/5 |
| mite | steps | 0.1 / 4.1 | - | - | 2.2 | 0.03 | - | 0.0 | 0.57 | 0.00 | 0.85 | - | 0.00 | 0.00 | 0.5 | 0.00 | 0.00 | 0.99 | 1.00 | **FAIL** 2/9 |
| trotter | walk | 0.6 / 3.3 | 1.15 | 4.8 | 5.1 | 0.20 | 5.8 | 0.0 | 0.69 | 0.00 | 0.68 | 0.88 | 0.00 | 0.00 | 1.6 | 0.00 | 0.00 | 1.00 | 1.65 | **FAIL** 2/9 |
| trotter | gallop | -0.8 / 10.7 | 0.97 | -1.1 | 3.7 | 0.26 | 20.0 | 1.6 | 0.28 | 0.13 | 0.78 | 0.73 | 0.00 | 0.00 | 2.6 | 0.00 | 0.00 | 0.31 | 1.39 | **FAIL** 1/8 |
| trotter | turn | 0.7 / 4.8 | 1.16 | 5.1 | 3.8 | 0.20 | 3.8 | 0.0 | 0.69 | 0.00 | 0.69 | 0.86 | 0.01 | 0.00 | 0.5 | 0.00 | 0.00 | 0.99 | 1.69 | **FAIL** 3/8 |
| trotter | climb | 0.8 / 7.2 | 1.15 | 4.9 | 3.6 | 0.19 | 5.4 | 0.0 | 0.68 | 0.00 | 0.68 | 0.89 | 0.03 | 0.00 | 0.5 | 0.00 | 0.10 | 1.04 | 1.75 | **FAIL** 1/6 |
| trotter | steps | 1.3 / 6.5 | 1.14 | 4.7 | 4.0 | 0.20 | 5.4 | 0.0 | 0.68 | 0.00 | 0.69 | 0.87 | 0.02 | 0.00 | 0.5 | 0.00 | 0.00 | 0.98 | 1.76 | **FAIL** 3/9 |
| hero | walk | -0.6 / 3.5 | 1.08 | 3.7 | 4.2 | 0.20 | 5.7 | 0.0 | 0.68 | 0.00 | 0.87 | 0.93 | 0.00 | 0.00 | 3.0 | 0.00 | 0.00 | 1.01 | 1.34 | **FAIL** 6/16 |
| hero | gallop | -1.4 / 3.4 | 1.03 | 1.3 | 3.1 | 0.06 | 14.6 | 0.6 | 0.62 | 0.00 | 0.83 | 0.93 | 0.00 | 0.00 | 3.8 | 0.00 | 0.00 | 0.98 | 1.07 | **FAIL** 2/8 |
| hero | turn | 0.6 / 5.5 | 1.10 | 4.4 | 3.8 | 0.21 | 4.9 | 0.0 | 0.69 | 0.00 | 0.88 | 0.81 | 0.03 | 0.00 | 0.5 | 0.00 | 0.00 | 1.00 | 1.87 | **FAIL** 3/8 |
| hero | climb | 0.5 / 8.6 | 1.14 | 5.4 | 4.0 | 0.20 | 11.7 | 0.0 | 0.69 | 0.00 | 0.83 | 0.83 | 0.04 | 0.00 | 0.6 | 0.00 | 7.75 | 0.94 | 2.38 | **FAIL** 2/6 |
| hero | steps | 4.3 / 16.4 | 1.07 | 2.9 | 4.7 | 0.23 | 15.6 | 0.0 | 0.68 | 0.00 | 0.85 | 0.84 | 0.09 | 0.21 | 0.6 | 0.00 | 12.30 | 1.13 | 1.16 | **FAIL** 5/9 |
| giant | walk | -1.4 / 3.6 | 1.07 | 3.0 | 3.7 | 0.22 | 6.9 | 0.0 | 0.68 | 0.00 | 0.87 | 0.98 | 0.00 | 0.00 | 3.4 | 0.00 | 0.00 | 0.99 | 1.09 | **FAIL** 6/16 |
| giant | gallop | -1.6 / 4.5 | 1.02 | 0.7 | 3.0 | 0.23 | 8.3 | 0.2 | 0.67 | 0.00 | 0.85 | 0.97 | 0.00 | 0.00 | 3.9 | 0.00 | 0.00 | 1.00 | 1.17 | **FAIL** 3/8 |
| giant | turn | 0.8 / 8.2 | 1.08 | 3.5 | 4.2 | 0.24 | 5.2 | 0.0 | 0.69 | 0.00 | 0.88 | 0.85 | 0.00 | 0.00 | 0.7 | 0.00 | 0.00 | 1.00 | 1.72 | **FAIL** 2/8 |
| giant | climb | 2.0 / 22.3 | 0.99 | 0.0 | 6.0 | 0.19 | 79.3 | 0.0 | 0.68 | 0.00 | 0.79 | 0.86 | 0.00 | 0.08 | 0.7 | 0.18 | 110.56 | 1.12 | 2.32 | **FAIL** 3/6 |
| giant | steps | 1.2 / 7.6 | 1.04 | 1.7 | 5.0 | 0.27 | 9.1 | 0.0 | 0.68 | 0.00 | 0.86 | 0.88 | 0.00 | 0.14 | 0.7 | 0.00 | 0.75 | 1.03 | 1.61 | **FAIL** 2/9 |
| longneck | walk | -3.9 / 0.8 | 1.51 | 17.7 | 4.6 | 0.19 | 3.4 | 0.0 | 0.69 | 0.00 | 0.87 | 0.91 | 0.00 | 0.00 | 2.2 | 0.00 | 0.00 | 0.99 | 1.22 | **FAIL** 3/9 |
| longneck | gallop | -4.8 / -0.1 | 1.41 | 14.2 | 2.0 | 0.04 | 6.7 | 0.0 | 0.60 | 0.00 | 0.86 | 0.96 | 0.00 | 0.00 | 3.0 | 0.00 | 0.00 | 0.99 | 1.08 | **FAIL** 3/8 |
| longneck | turn | -3.9 / 1.7 | 1.53 | 18.3 | 4.1 | 0.21 | 1.9 | 0.0 | 0.70 | 0.00 | 0.88 | 0.88 | 0.01 | 0.00 | 0.6 | 0.00 | 0.00 | 0.99 | 1.52 | **FAIL** 3/8 |
| longneck | climb | 0.5 / 3.4 | 1.55 | 18.5 | 4.0 | 0.18 | 6.4 | 0.0 | 0.70 | 0.00 | 0.85 | 0.89 | 0.03 | 0.00 | 0.6 | 0.00 | 0.12 | 1.04 | 1.53 | **FAIL** 1/6 |
| longneck | steps | -2.9 / 10.9 | 1.52 | 17.5 | 5.0 | 0.18 | 9.1 | 0.0 | 0.69 | 0.00 | 0.86 | 0.89 | 0.02 | 0.20 | 0.6 | 0.01 | 4.67 | 1.03 | 1.43 | **FAIL** 6/9 |
| centipede | walk | 0.3 / 3.2 | 1.21 | 7.6 | 2.5 | 0.15 | 1.2 | 0.0 | 0.65 | 0.00 | 0.82 | 0.30 | 0.00 | 0.00 | 1.4 | 0.00 | 0.00 | 0.99 | 1.36 | **FAIL** 3/10 |
| centipede | gallop | -1.6 / 1.9 | 1.12 | 4.5 | 1.9 | 0.05 | 2.0 | 0.0 | 0.54 | 0.00 | 0.82 | 0.29 | 0.00 | 0.00 | 2.2 | 0.00 | 0.00 | 0.94 | 1.05 | **FAIL** 2/8 |
| centipede | turn | -0.1 / 2.5 | 1.22 | 8.1 | 1.9 | 0.15 | 0.9 | 0.0 | 0.66 | 0.00 | 0.82 | 0.32 | 0.00 | 0.00 | - | 0.00 | 0.00 | 1.00 | 1.50 | **FAIL** 1/8 |
| centipede | climb | 0.0 / 5.0 | 1.22 | 7.9 | 1.9 | 0.14 | 1.4 | 0.0 | 0.66 | 0.00 | 0.81 | 0.36 | 0.03 | 0.00 | 0.5 | 0.00 | 0.09 | 1.02 | 1.05 | **FAIL** 1/6 |
| centipede | steps | 1.0 / 5.5 | 1.26 | 7.3 | 2.5 | 0.14 | 8.9 | 0.3 | 0.66 | 0.00 | 0.74 | 0.33 | 0.03 | 0.00 | 0.5 | 0.09 | 6.39 | 1.00 | 1.43 | **FAIL** 4/10 |
| hexapod | walk | 0.9 / 3.2 | 1.19 | 8.2 | 4.8 | 0.20 | 5.1 | 0.0 | 0.68 | 0.00 | 0.69 | 0.57 | 0.00 | 0.00 | 1.3 | 0.00 | 0.00 | 1.00 | 1.35 | **FAIL** 2/10 |
| hexapod | gallop | -1.1 / 9.8 | 1.02 | 1.0 | 4.2 | 0.10 | 19.6 | 1.3 | 0.28 | 0.14 | 0.78 | 0.67 | 0.00 | 0.00 | 2.2 | 0.00 | 0.00 | 0.34 | 1.43 | **FAIL** 1/8 |
| hexapod | turn | 0.4 / 2.7 | 1.21 | 9.1 | 3.5 | 0.19 | 3.7 | 0.0 | 0.69 | 0.00 | 0.69 | 0.55 | 0.00 | 0.00 | - | 0.00 | 0.00 | 1.01 | 1.44 | **FAIL** 2/8 |
| hexapod | climb | 0.5 / 6.2 | 1.20 | 8.7 | 3.2 | 0.18 | 4.8 | 0.0 | 0.68 | 0.00 | 0.68 | 0.57 | 0.03 | 0.00 | 0.4 | 0.00 | 0.09 | 1.06 | 1.71 | **FAIL** 1/6 |
| hexapod | steps | 1.0 / 6.7 | 1.19 | 8.1 | 3.6 | 0.20 | 5.8 | 0.0 | 0.68 | 0.00 | 0.69 | 0.56 | 0.02 | 0.00 | 0.4 | 0.00 | 0.00 | 1.00 | 1.35 | **FAIL** 3/10 |

## Known problems and the checks that catch them

| known problem | checks | failing rows / checked rows |
|---|---|---|
| uneven left/right footfall drops or roll | limp | 5 / 7 |
| head pitched to the sky | head_pitch | 0 / 28 |
| crouched legs | leg_extension | 28 / 28 |
| gallop is a fast walk | air_gallop | 3 / 5 |
| pivot turns, periscope neck | pivot, pivot_turns, head_periscope | 25 / 74 |
| centipede legs bunched | foot_spacing | 2 / 8 |
| climbing barely changes posture | climb_posture, climb_follow | 7 / 13 |
| steps course stalls | stall_steps | 3 / 7 |
| legs bend the wrong way | knee_flip | 3 / 35 |
| legs through the ground | foot_penetration | 5 / 35 |
| rigid torso (no roll, no bob) | gorilla:torso_roll_deg, gorilla:roll_plant_lag, gorilla:torso_bob_frac | 3 / 6 |

## Failing checks

- **mite walk**: leg_extension 0.846 vs >=0.9 (leg_extension); head_periscope 37.200 vs <30 (head_yaw_vs_body_deg.p95)
- **mite gallop**: leg_extension 0.704 vs >=0.9 (leg_extension)
- **mite turn**: leg_extension 0.846 vs >=0.9 (leg_extension); head_periscope 56.700 vs <30 (head_yaw_vs_body_deg.p95)
- **mite climb**: climb_follow 0.534 vs >=0.6 (pitch_follow)
- **mite steps**: leg_extension 0.846 vs >=0.9 (leg_extension); head_periscope 43.230 vs <30 (head_yaw_vs_body_deg.p95)
- **trotter walk**: limp 1.650 vs <=1.15 (limp_index); leg_extension 0.685 vs >=0.9 (leg_extension)
- **trotter gallop**: leg_extension 0.777 vs >=0.9 (leg_extension)
- **trotter turn**: pivot_turns 0.385 vs <0.15 (pivot_frac_of_turns); leg_extension 0.687 vs >=0.9 (leg_extension); head_periscope 30.850 vs <30 (head_yaw_vs_body_deg.p95)
- **trotter climb**: climb_posture 0.090 vs >=5 (climb_posture_shift_deg)
- **trotter steps**: pivot_turns 0.200 vs <0.15 (pivot_frac_of_turns); leg_extension 0.687 vs >=0.9 (leg_extension); head_periscope 36.310 vs <30 (head_yaw_vs_body_deg.p95)
- **hero walk**: limp 1.342 vs <=1.15 (limp_index); leg_extension 0.871 vs >=0.9 (leg_extension); head_periscope 38.010 vs <30 (head_yaw_vs_body_deg.p95); gorilla:shoulder_hip_ratio 1.083 vs 1.35+-0.15 (shoulder_hip_ratio); gorilla:back_slope_deg 3.690 vs 22+-8 (back_slope_deg); gorilla:roll_plant_lag 0.203 vs 0+-0.15 (roll_plant_lag)
- **hero gallop**: air_gallop 0.000 vs >0.05 (airborne_frac); leg_extension 0.829 vs >=0.9 (leg_extension)
- **hero turn**: pivot_turns 0.433 vs <0.15 (pivot_frac_of_turns); leg_extension 0.876 vs >=0.9 (leg_extension); head_periscope 36.440 vs <30 (head_yaw_vs_body_deg.p95)
- **hero climb**: foot_penetration 7.748 vs <1 (foot_penetration_cm.p95); climb_posture 1.750 vs >=5 (climb_posture_shift_deg)
- **hero steps**: foot_penetration 12.298 vs <1 (foot_penetration_cm.p95); pivot 0.087 vs <0.05 (pivot_frac); pivot_turns 0.455 vs <0.15 (pivot_frac_of_turns); stall_steps 0.213 vs ==0 (stall_frac); leg_extension 0.854 vs >=0.9 (leg_extension)
- **giant walk**: leg_extension 0.871 vs >=0.9 (leg_extension); head_periscope 37.420 vs <30 (head_yaw_vs_body_deg.p95); gorilla:shoulder_hip_ratio 1.066 vs 1.35+-0.15 (shoulder_hip_ratio); gorilla:back_slope_deg 2.960 vs 22+-8 (back_slope_deg); gorilla:torso_roll_deg 3.700 vs 7+-3 (torso_roll_deg); gorilla:roll_plant_lag 0.218 vs 0+-0.15 (roll_plant_lag)
- **giant gallop**: air_gallop 0.000 vs >0.05 (airborne_frac); leg_extension 0.854 vs >=0.9 (leg_extension); head_periscope 37.900 vs <30 (head_yaw_vs_body_deg.p95)
- **giant turn**: leg_extension 0.876 vs >=0.9 (leg_extension); head_periscope 37.230 vs <30 (head_yaw_vs_body_deg.p95)
- **giant climb**: knee_flip 0.183 vs ==0 (knee_flip_frac); foot_penetration 110.557 vs <1 (foot_penetration_cm.p95); climb_posture 2.920 vs >=5 (climb_posture_shift_deg)
- **giant steps**: stall_steps 0.139 vs ==0 (stall_frac); leg_extension 0.862 vs >=0.9 (leg_extension)
- **longneck walk**: limp 1.219 vs <=1.15 (limp_index); leg_extension 0.875 vs >=0.9 (leg_extension); head_periscope 75.260 vs <30 (head_yaw_vs_body_deg.p95)
- **longneck gallop**: air_gallop 0.000 vs >0.05 (airborne_frac); leg_extension 0.856 vs >=0.9 (leg_extension); head_periscope 49.460 vs <30 (head_yaw_vs_body_deg.p95)
- **longneck turn**: pivot_turns 0.462 vs <0.15 (pivot_frac_of_turns); leg_extension 0.876 vs >=0.9 (leg_extension); head_periscope 129.800 vs <30 (head_yaw_vs_body_deg.p95)
- **longneck climb**: climb_posture 0.730 vs >=5 (climb_posture_shift_deg)
- **longneck steps**: knee_flip 0.007 vs ==0 (knee_flip_frac); foot_penetration 4.675 vs <1 (foot_penetration_cm.p95); pivot_turns 0.263 vs <0.15 (pivot_frac_of_turns); stall_steps 0.196 vs ==0 (stall_frac); leg_extension 0.857 vs >=0.9 (leg_extension); head_periscope 123.970 vs <30 (head_yaw_vs_body_deg.p95)
- **centipede walk**: limp 1.363 vs <=1.15 (limp_index); leg_extension 0.821 vs >=0.9 (leg_extension); foot_spacing 0.299 vs >=0.3 (foot_spacing_ratio)
- **centipede gallop**: leg_extension 0.817 vs >=0.9 (leg_extension); foot_spacing 0.294 vs >=0.3 (foot_spacing_ratio)
- **centipede turn**: leg_extension 0.823 vs >=0.9 (leg_extension)
- **centipede climb**: climb_posture 0.270 vs >=5 (climb_posture_shift_deg)
- **centipede steps**: knee_flip 0.094 vs ==0 (knee_flip_frac); foot_penetration 6.386 vs <1 (foot_penetration_cm.p95); pivot_turns 0.429 vs <0.15 (pivot_frac_of_turns); leg_extension 0.743 vs >=0.9 (leg_extension)
- **hexapod walk**: limp 1.354 vs <=1.15 (limp_index); leg_extension 0.688 vs >=0.9 (leg_extension)
- **hexapod gallop**: leg_extension 0.778 vs >=0.9 (leg_extension)
- **hexapod turn**: leg_extension 0.690 vs >=0.9 (leg_extension); head_periscope 31.550 vs <30 (head_yaw_vs_body_deg.p95)
- **hexapod climb**: climb_posture 0.400 vs >=5 (climb_posture_shift_deg)
- **hexapod steps**: pivot_turns 0.174 vs <0.15 (pivot_frac_of_turns); leg_extension 0.688 vs >=0.9 (leg_extension); head_periscope 37.510 vs <30 (head_yaw_vs_body_deg.p95)
