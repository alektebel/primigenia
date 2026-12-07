# B1 result: the body leads in starts and stops

Branch `anim/body-first-b1`. Tracker test M7.1. Visual only (nothing under `core/` changed). Default stays **off**; with **off** all 35 scorecard JSON files are byte-identical to the unmodified code (`cmp`, run before the change was committed).

## What changed
- `godot/locomotion/loco_gait.gd`: `Gait.body_first` ("off" | "soft" | "medium" | "firm"), `BODY_C` = c 2 / 3 / 4.
- `godot/locomotion/loco_controller.gd` (`_bf_step`, constants `BF_*`):
  - Per girdle (station): lag behind the C root along the heading, critically damped in the root's moving frame, omega = c sqrt(g_eff / h), g_eff = 9.81 game_k^2 (read live). No lag at a steady speed (a / omega^2 under acceleration a). Clamp 0.25 body length, counted (`bf_clamped`). A brace dip of the girdle height (underdamped, zeta 0.5).
  - The pitch spring (the existing acceleration lean) in a transient: omega = c sqrt(g_eff / h_mean), zeta 0.25 (BF_PITCH_ZETA, starting value), driven by a quicker acceleration filter (0.06 s instead of 0.18 s) so it is released when the root stops. g_eff replaces g in the lean law.
  - Foot targets: in a transient the touchdown aims at the capture point of the foot's girdle, x_girdle + v / omega0, measured from where the visible girdle is (it lags the root: behind in a start, ahead in a stop); weight = smoothstep(0.12, 0.25 g_eff) of the fore-aft acceleration, held 0.25 s. Starting values (BF_A_LO, BF_A_HI, BF_HOLD); the checks are the numbers below. The reach clip stays.
  - Small accelerations (steady gaits) are cut off by the same smoothstep, so steady motion is today's.
- `godot/devtools/tuning/option_defs.gd`: F10 option "body first" (movement), applied at once.
- `godot/devtools/zoo/`: course `startstop` (run, stop, run, sprint, stop, back to start; `zoo_course.gd`; a step may carry `sprint`, `zoo.gd`), scenario `startstop` in `loco_score_core.gd` (not in the default list, so `make godot-loco-score` is unchanged) with new metrics `brake_steps`, `lag_frac`, `lag_clamp`, `foot_slip_transient_cm`, `settle_s`, `settle_loose_s`, `feet_settle_s`, `rock_back_deg`; env `LOCO_BODY=soft|medium|firm` for `loco_score.gd`.
- `docs/research/b1_stop_sheet.gd`: the contact-sheet maker.
- Not applied (today's behaviour kept): legless bodies (plan 2.7); the bf state is also off while a body has no legs. Radial, wings, flight, pivot: not specially handled (the model runs for any body with stations; only the mite (biped), hero, giant, trotter (quadrupeds) and hexapod were measured).
- The girdle states are tracked per station, but only their mean moves the (rigid) trunk, so the two girdles do not separate; they differ only through their own height h. Not built: an early lift-off from a support check (plan 2.3 "when"), push-off behind for the hind feet other than through the lag.

## Numbers, course `startstop` (3 stops per body; table also in `docs/evidence/loco/b1/startstop-table.md`)
| body | variant | brake_steps per stop (min) | lag_frac visible | lag model max | clamp binds | slip transient p95 cm | settle tight s | settle loose s | feet settle s | knee flip |
|---|---|---|---|---|---|---|---|---|---|---|
| mite | off | [2, 1, 2] (1) | 0.0786 | 0.0 | 0 | 2.21 | 1.911 | 1.578 | 1.656 | 0.0 |
| mite | soft | [2, 1, 2] (1) | 0.0789 | 0.0221 | 0 | 0.32 | 2.189 | 1.578 | 1.767 | 0.0 |
| mite | medium | [2, 1, 2] (1) | 0.0788 | 0.011 | 0 | 0.4 | 2.189 | 1.578 | 1.767 | 0.0 |
| mite | firm | [2, 1, 2] (1) | 0.0788 | 0.0072 | 0 | 0.42 | 2.189 | 1.578 | 1.767 | 0.0 |
| hero | off | [3, 4, 2] (2) | 0.1336 | 0.0 | 0 | 0.0 | 2.522 | 2.2 | 2.489 | 0.0014 |
| hero | soft | [2, 4, 2] (2) | 0.1353 | 0.0298 | 0 | 0.0 | 2.445 | 1.767 | 2.489 | 0.0 |
| hero | medium | [3, 4, 2] (2) | 0.1335 | 0.0146 | 0 | 0.0 | 2.445 | 1.778 | 2.489 | 0.0 |
| hero | firm | [3, 4, 2] (2) | 0.1331 | 0.0086 | 0 | 0.0 | 2.456 | 1.778 | 2.489 | 0.0 |
| giant | off | [3, 3, 2] (2) | 0.1229 | 0.0 | 0 | 0.0 | 2.211 | 1.245 | 1.533 | 0.0 |
| giant | soft | [3, 3, 2] (2) | 0.125 | 0.0294 | 0 | 0.0 | 2.067 | 0.722 | 2.056 | 0.0 |
| giant | medium | [3, 3, 2] (2) | 0.1222 | 0.0142 | 0 | 0.0 | 2.078 | 1.233 | 2.056 | 0.0 |
| giant | firm | [3, 3, 2] (2) | 0.1217 | 0.0083 | 0 | 0.0 | 2.067 | 1.211 | 2.056 | 0.0 |
| trotter | off | [0, 2, 0] (0) | 0.161 | 0.0 | 0 | 0.42 | 2.267 | 1.533 | 1.144 | 0.0 |
| trotter | soft | [0, 2, 0] (0) | 0.1635 | 0.03 | 0 | 0.1 | 2.278 | 1.533 | 1.144 | 0.0 |
| trotter | medium | [0, 2, 0] (0) | 0.1683 | 0.0149 | 0 | 0.2 | 2.278 | 1.533 | 1.144 | 0.0 |
| trotter | firm | [0, 2, 0] (0) | 0.17 | 0.0088 | 0 | 0.19 | 2.278 | 1.544 | 1.144 | 0.0 |
| hexapod | off | [3, 4, 3] (3) | 0.0462 | 0.0 | 0 | 13.78 | 0.967 | 0.733 | 0.522 | 0.0 |
| hexapod | soft | [3, 4, 3] (3) | 0.0642 | 0.0285 | 0 | 15.04 | 0.933 | 0.656 | 0.522 | 0.0 |
| hexapod | medium | [3, 3, 3] (3) | 0.0562 | 0.0143 | 0 | 13.04 | 0.933 | 0.656 | 0.522 | 0.0027 |
| hexapod | firm | [3, 4, 3] (3) | 0.0524 | 0.0089 | 0 | 15.19 | 0.933 | 0.656 | 0.522 | 0.0 |


Definitions: brake_steps = touchdowns within 0.6 s after the brake begins (speed under half its peak) that land ahead of the mean front hip; lag_frac = max distance of the visible centre of mass from the C root's, over body length (so it includes today's balance shift: that is the whole "off" value); "lag model max" is the link's own lag; settle = time from the C root at rest until pitch and height stay within 0.3 deg / 0.4 % (tight) or 1 deg / 1 % (loose) of where they end; feet settle = last swinging foot after the C stop; slip transient = foot slip of stances that touch down from 0.2 s before to 0.6 s after a stop or start. Link period 2 pi / omega at c = 3: mite 0.37 s, trotter 0.62 s, hexapod 0.55 s, hero 0.87 s, giant 1.00 s (soft x1.5, firm x0.75).

## Against the criteria
- lag_frac <= 0.25: met (max 0.17); the clamp never bound.
- brake_steps >= 1 for quadrupeds: met for hero and giant (also with off: 2 and 2); **not met for the trotter: 0 in two of three stops, all variants including off** (cause not investigated). The metric does not separate the variants from off.
- foot_slip_transient p95 < 3 cm: met for the mite, hero, giant, trotter; **not met for the hexapod (13-15 cm; 13.8 already with off)**.
- knee flips 0: mostly 0; hexapod medium 0.0027 and hero off 0.0014 on this course; see the scorecard regression below.
- Settle after a stop, giant > hero > mite: **not met**. Tight: mite 1.9-2.2, hero 2.4-2.5, giant 2.1-2.2 (giant under hero in every variant). Loose: mite 1.58, hero 1.77-1.78, giant 0.72-1.23. The link period does order them (0.37 / 0.87 / 1.00 s) but the measured settling is dominated by the feet re-homing after a stop and by the smaller pitch amplitude of the giant; I did not retune the metric or the constants to change that.
- The visible effect is small at the plan's constants: the link lag is 1-3 % of the body length; the pitch released after the stop overshoots by about 0.5-1 deg for hero and giant (`rock_back_deg`; its value for the mite and trotter, 6-8 deg, is noise from feet re-homing, I do not trust that metric). "Rocks back once" is therefore weak; the contact sheets are in `docs/evidence/loco/b1/sheets/` (hero and giant, side view, 8 frames of 0.13 s from just before the brake, one sheet per variant). Judge by eye; the main difference between off and on is that the nose-down pitch (about -19 deg at 7 m/s in off, -13 deg on) is released as soon as the root stops instead of 0.2-0.3 s later.

## Full scorecard (`docs/evidence/loco/score/b1-{off,soft,medium,firm}/`, 7 bodies x 5 scenarios)
- `tools/loco/compare.py b1-off b1-<v>` (files `docs/evidence/loco/b1/compare-off-<v>.md`), improved/regressed of 618 metric comparisons: soft 125/84, medium 129/87, firm 129/88, the rest unchanged. Most changes are small and come from the starts, stops and turn ends inside these courses; I did not separate them from steady frames. Regressions are listed in those files; none is hidden or retuned.
- Pass/fail verdicts of the canon checks (`docs/evidence/loco/b1/verdict-flips.md`): soft and medium flip none (86 failing checks, same as off). **firm: one regression, hero_steps knee_flip PASS -> FAIL (0.0014).**

## Suites
- `make godot-loco-test`: `449 checks, 0 failures, 42.9 s`.
- devtools suite (`run_devtools_tests.gd`): `devtools tests: 3982 checks, 0 failures` (after `make build/world_cli`; before it, 3 failures in test_feedback, exit 127, because the binary was missing).
- `make test` not run (no C change).

## Not verified
- Live F10 switching in the running game (the option is read every step and the options suite passes, but I did not drive F10 in a real session, and not at the game's game_k = 2.16; the zoo and scorecard run at game_k 1, where g_eff = g).
- Hind feet pushing off behind at a start: there is no measurement of it; only the lag/capture-point mechanism is there.
- Many-legged and radial bodies other than the hexapod; legless bodies are unchanged by design.
- Hero and giant in the zoo look like the same body model at different sizes.

## Try it
`cd godot && godot --path . -- --zoo=hero,giant,mite,trotter --course=startstop`, then F10 > movement > "body first" (off / soft / medium / firm). Headless numbers: `LOCO_BODY=medium godot --headless --fixed-fps 30 --path godot --script res://devtools/zoo/loco_score.gd -- /tmp/out hero,giant startstop`.
