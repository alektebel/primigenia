# B1 result (second pass): the body leads in starts and stops

Branch `anim/body-first-b1`. Tracker test M7.1. Visual only (nothing under `core/` changed). Default **off**; with "off" all 35 scorecard JSON files are byte-identical to the unmodified code (`cmp`, after every change, last run on the final code).

## What changed in this pass
- **Strengths replace stiffness** (`Gait.BODY_V`, `loco_gait.gd`): the link is underdamped, omega = 3 sqrt(g_eff / h) (g_eff = 9.81 game_k^2). Starting values, checked by the `startstop` scenario (table below): subtle zeta 0.6, lag gain 3, pitch gain 1; clear zeta 0.3, lag gain 6.5, pitch gain 2; bold zeta 0.18, lag gain 9, pitch gain 3. Aim at "clear": hero trunk lag 5-8 % of body length on a stop (measured 6.2 %), pitch overshoot 3-5 deg (3.0 deg); "bold" about double (9.6 %, 6.4 deg). The lag gain is large because at the game's g_eff the physical a / omega^2 is only about 1 % of a 6.8 m body.
- **Per-girdle states for real** (`_bf_step`): each station has its own lag and height offset (its own omega from its height). The trunk takes the mean lag, the height at the centre of mass and a pitch computed from the first and last station's height difference over their distance. Each station keeps its residual offset from that rigid fit in `_hip_loc` (so hips and shoulders do separate by their different heights; with two stations of similar height the residual is small, I did not measure it). A one-girdle body (the mite, a biped) has a pitch spring of its own, since it has no height difference. The old acceleration lean is handed over to the link while the acceleration is hard (gate), and is today's otherwise.
- **Early lift-off from the support check** (plan 2.3 "when"), built and **only for quadrupeds**, only in a transient: the rearmost grounded foot of a girdle lifts when the girdle's capture point is more than 0.15 h beyond the front edge of its support, subject to at least half the feet staying down, at most once per 0.2 s per leg. The target of every foot in a transient is the capture point (as in the first pass). Not applied to bipeds (it made the mite slip 5-7 cm) or to the hexapod/centipede (it made centipede_gallop flip a knee): there brake steps are still clock-driven, and the mite's and hexapod's are the same as with "off".
- Limits added because the first version flipped knees (hero steps): the lag is clamped to the smaller of 0.25 body length and 0.05 x lag gain x girdle height (counted as clamp binds, also in the table); each girdle's height offset to 0.125 x pitch gain x its height; the model fades out on slopes steeper than 0.08-0.18 (stairs, ramps keep today's motion).
- Measurements now read the trunk, not the feet: `trunk_settle_s` (time from the C root at rest until the link's pitch is within 0.5 deg and its fore-aft offset within 0.5 % of body length), `rock_back_deg` (pitch excursion to the other side of rest after the braking peak, from the link), `trunk_pitch_peak_deg`, `trunk_lag_peak_frac`; new for starts `start_lean_deg` (largest pitch change in the first 0.4 s) and `start_hind_foot_m` (most backward position of a hind foot against the hind hips in the first 0.4 s); the old visible settle metrics stay in the JSONs. The stop event is now where the brake begins (speed under 0.9 of its peak), not under 0.5: the first pass counted too late and so reported trotter brake steps 0.
- Options: F10 "body first": off / subtle / clear / bold. `LOCO_BODY=subtle|clear|bold` for the scorecard; `LOCO_LEGACY=1` runs at game_k 1.
- Contact sheets: `docs/evidence/loco/b1/sheets/hero_compare.jpg`, `giant_compare.jpg`: rows off / subtle / clear / bold, 8 columns at the same instants from 2 ticks before the brake begins, side view, camera fixed to the C root, a red post stands on the C root so the lag shows. I looked at the hero sheet: off keeps a level trunk over the post; clear and bold show the trunk drifting ahead of the post, the nose and shoulders dipping with bent forelegs, and the trunk rising again after; subtle is between. The difference between off and clear is visible.

## game_k
The zoo's own world sets `Gait.game_k` from the C motion parameter every tick, so the earlier tables (and the "game_k 1" claim in my first note) were already at **game_k 2.16**, the game's value; `game_k` is in every JSON. The second table is game_k 1 (LOCO_LEGACY=1).

## Numbers (3 stops per body; slip is the p95 of stances from 0.2 s before to 0.6 s after a stop or start)
### game_k 2.16 (the zoo default, the game value)

| body | variant | brake_steps per stop | trunk lag peak | trunk pitch peak deg | rock back deg | trunk settle s | visible lag_frac | slip transient p95 cm | start lean deg | hind foot min m | early lifts | knee flip |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| mite | off | [2, 2, 2] | 0.000 | 0.0 | 0.0 | 0.00 | 0.079 | 1.97 | 12.83 | -0.354 | 0 | 0.0 |
| mite | subtle | [2, 2, 2] | 0.027 | 10.2 | 0.1 | 0.00 | 0.079 | 0.3 | 15.34 | -0.323 | 0 | 0.0 |
| mite | clear | [2, 2, 2] | 0.068 | 14.7 | 1.2 | 0.00 | 0.088 | 0.22 | 24.77 | -0.326 | 0 | 0.0 |
| mite | bold | [1, 2, 2] | 0.100 | 16.3 | 2.3 | 0.07 | 0.112 | 4.34 | 27.67 | -0.373 | 0 | 0.0 |
| hero | off | [4, 5, 4] | 0.000 | 0.0 | 0.0 | 0.00 | 0.134 | 0.0 | 23.49 | -1.582 | 0 | 0.0014 |
| hero | subtle | [4, 5, 4] | 0.025 | 6.6 | 0.4 | 0.02 | 0.129 | 0.0 | 20.63 | -0.717 | 19 | 0.0 |
| hero | clear | [4, 4, 4] | 0.062 | 15.1 | 3.0 | 0.39 | 0.142 | 0.0 | 26.44 | -0.547 | 19 | 0.0 |
| hero | bold | [4, 5, 4] | 0.096 | 21.9 | 6.4 | 0.59 | 0.153 | 0.0 | 29.29 | -0.605 | 17 | 0.0027 |
| giant | off | [3, 5, 3] | 0.000 | 0.0 | 0.0 | 0.00 | 0.123 | 0.0 | 17.67 | -2.146 | 0 | 0.0 |
| giant | subtle | [3, 5, 3] | 0.024 | 6.5 | 0.4 | 0.04 | 0.125 | 0.0 | 11.02 | -1.343 | 16 | 0.0 |
| giant | clear | [3, 4, 3] | 0.063 | 15.2 | 3.1 | 0.44 | 0.147 | 0.0 | 17.81 | -0.577 | 18 | 0.0 |
| giant | bold | [3, 5, 4] | 0.093 | 21.6 | 6.7 | 0.89 | 0.167 | 0.0 | 22.28 | -0.538 | 20 | 0.0041 |
| trotter | off | [2, 2, 2] | 0.000 | 0.0 | 0.0 | 0.00 | 0.161 | 0.71 | 25.35 | -0.854 | 0 | 0.0 |
| trotter | subtle | [2, 2, 2] | 0.027 | 6.8 | 0.3 | 0.01 | 0.165 | 1.6 | 24.22 | -0.842 | 6 | 0.0 |
| trotter | clear | [2, 2, 2] | 0.068 | 15.3 | 2.4 | 0.23 | 0.166 | 9.62 | 28.03 | -0.892 | 2 | 0.0017 |
| trotter | bold | [2, 2, 2] | 0.095 | 21.1 | 5.4 | 0.40 | 0.167 | 8.86 | 31.22 | -0.889 | 2 | 0.0034 |
| hexapod | off | [5, 7, 5] | 0.000 | 0.0 | 0.0 | 0.00 | 0.046 | 14.25 | 18.93 | -0.748 | 0 | 0.0 |
| hexapod | subtle | [5, 7, 5] | 0.027 | 4.5 | 0.2 | 0.00 | 0.079 | 13.54 | 9.78 | -0.789 | 0 | 0.0054 |
| hexapod | clear | [5, 7, 5] | 0.064 | 9.9 | 1.4 | 0.03 | 0.106 | 18.49 | 13.9 | -0.732 | 0 | 0.0054 |
| hexapod | bold | [5, 5, 5] | 0.089 | 15.6 | 3.0 | 0.16 | 0.134 | 18.07 | 17.77 | -0.75 | 0 | 0.0014 |

### game_k 1 (LOCO_LEGACY=1: jog_k 1, accel 7, brake 7, grip 11.8)

| body | variant | brake_steps per stop | trunk lag peak | trunk pitch peak deg | rock back deg | trunk settle s | visible lag_frac | slip transient p95 cm | start lean deg | hind foot min m | early lifts | knee flip |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| mite | off | [2, 2, 2] | 0.000 | 0.0 | 0.0 | 0.00 | 0.074 | 0.58 | 12.12 | -0.295 | 0 | 0.0 |
| mite | subtle | [2, 2, 2] | 0.033 | 11.6 | 0.4 | 0.20 | 0.077 | 0.2 | 16.94 | -0.31 | 0 | 0.0 |
| mite | clear | [2, 2, 2] | 0.072 | 14.4 | 2.1 | 0.52 | 0.079 | 0.36 | 23.8 | -0.303 | 0 | 0.0 |
| mite | bold | [1, 2, 2] | 0.100 | 16.6 | 3.0 | 0.70 | 0.105 | 0.85 | 28.6 | -0.312 | 0 | 0.0 |
| hero | off | [2, 3, 2] | 0.000 | 0.0 | 0.0 | 0.00 | 0.095 | 0.0 | 16.03 | -1.232 | 0 | 0.0 |
| hero | subtle | [2, 2, 2] | 0.034 | 7.5 | 0.6 | 1.77 | 0.176 | 0.0 | 6.58 | -0.815 | 42 | 0.0014 |
| hero | clear | [2, 2, 2] | 0.074 | 17.6 | 4.5 | 2.15 | 0.190 | 0.0 | 19.01 | -0.524 | 40 | 0.0014 |
| hero | bold | [2, 2, 2] | 0.102 | 24.8 | 8.9 | 2.71 | 0.210 | 0.0 | 25.29 | -0.343 | 41 | 0.0109 |
| giant | off | [2, 2, 2] | 0.000 | 0.0 | 0.0 | 0.00 | 0.128 | 0.0 | 16.0 | -1.159 | 0 | 0.0 |
| giant | subtle | [1, 3, 1] | 0.034 | 7.4 | 0.6 | 1.78 | 0.162 | 0.0 | 6.81 | -0.935 | 35 | 0.0 |
| giant | clear | [1, 3, 1] | 0.074 | 17.6 | 4.7 | 2.25 | 0.186 | 0.0 | 17.68 | -0.608 | 35 | 0.0 |
| giant | bold | [1, 3, 1] | 0.102 | 25.3 | 9.3 | 2.91 | 0.209 | 0.0 | 24.17 | -0.482 | 34 | 0.011 |
| trotter | off | [0, 2, 2] | 0.000 | 0.0 | 0.0 | 0.00 | 0.187 | 0.07 | 18.7 | -0.929 | 0 | 0.0 |
| trotter | subtle | [0, 0, 2] | 0.034 | 7.5 | 0.4 | 1.56 | 0.149 | 2.73 | 13.17 | -0.917 | 8 | 0.0016 |
| trotter | clear | [0, 0, 2] | 0.074 | 17.5 | 3.8 | 1.93 | 0.178 | 1.75 | 22.75 | -0.898 | 7 | 0.0032 |
| trotter | bold | [0, 0, 2] | 0.102 | 24.9 | 6.8 | 2.31 | 0.169 | 7.58 | 30.5 | -0.854 | 7 | 0.0065 |
| hexapod | off | [2, 4, 2] | 0.000 | 0.0 | 0.0 | 0.00 | 0.043 | 1.29 | 12.47 | -0.658 | 0 | 0.0027 |
| hexapod | subtle | [2, 4, 2] | 0.034 | 5.0 | 0.2 | 1.57 | 0.076 | 0.08 | 6.26 | -0.655 | 0 | 0.0027 |
| hexapod | clear | [2, 4, 2] | 0.073 | 11.7 | 2.1 | 1.89 | 0.107 | 0.04 | 12.93 | -0.563 | 0 | 0.0027 |
| hexapod | bold | [2, 4, 2] | 0.101 | 19.1 | 4.4 | 2.09 | 0.135 | 0.38 | 21.16 | -0.495 | 0 | 0.0068 |

## Against the criteria
- Trunk settle order giant > hero > mite: **holds** for subtle, clear and bold at game_k 2.16 (clear 0.44 / 0.39 / 0.00 s, bold 0.89 / 0.59 / 0.07) and at game_k 1 (clear 2.2 / 2.2 / 0.5; hero and giant are within 0.1 s there: 2.155 against 2.245). The mite is 0 because its link is fast and its overshoot is under the band at rest.
- lag_frac (visible, includes today's balance shift) <= 0.25: met everywhere (max 0.21, giant bold at game_k 1). The link's own lag peaks at 2.5-3 % subtle, 6-7.5 % clear, 9-10 % bold.
- Rock back: clear 2.3-3.2 deg for the quadrupeds (hero 3.0; the mite 1.3, hexapod 1.4: under the 3-5 aim), bold 5-6.6.
- brake_steps >= 1: met for every body and variant at game_k 2.16. The metric still does not separate the variants from off: with early lifts hero is 4 / 4 / 4 against off 4 / 5 / 4. **Brake steps are still largely clock-driven**: only 17-20 early lifts occur in the hero's whole course.
- Trotter 0 brake steps (item 5), cause: in the first pass the window started when the speed fell under half its peak, after the feet had already landed; a trotter brakes in about 0.4 s. With the window from the brake start it has 2 per stop at game_k 2.16 (off included). At game_k 1 it is still 0 in the first stops, also for off: the front feet land just before the brake starts and stay planted for the whole stop (a trot has only two feet down, so the support check may not lift one either); the next front touchdown is 1.2 s later. That is the clock, not the metric. I changed the metric window; nothing in "off".
- foot slip in the transient window < 3 cm: met except **trotter clear 9.6 and bold 8.9 cm (off 0.7)** at game_k 2.16 (the early lift is not the cause: without it 14 cm, without the capture-point target 5 cm; I think the lag shift against planted feet, not isolated); mite bold 4.3; giant/hero 0.0-0.7. **Known problem, pre-existing: hexapod 14 cm with off (13.5-18.5 with the strengths): not fixed here, kept from getting clearly worse except clear/bold 18 cm.**
- Starts: the lean at the start is 20-29 deg for the hero (off 23), not clearly different; the hind foot's most backward position against the hips is 0.5-0.7 m for the hero against 1.6 m with off: the hind feet now land nearer the hips (less far behind), the opposite of "push off behind". The start is **not** convincingly improved; I did not work on it further.

## Scorecard (7 bodies x 5 scenarios)
- "off": byte-identical.
- Canon pass/fail flips (`docs/evidence/loco/b1/verdict-flips.md`): subtle none, clear none (86 failing checks, same as off); **bold: hero_steps and centipede_climb knee_flip PASS -> FAIL**.
- Metric comparisons (`compare-off-<v>.md`) improved/regressed: subtle 94/94, clear 81/97, bold 80/136; most are small changes at starts, stops and turn ends in those courses, not separated from steady frames.

## Suites
- `make godot-loco-test`: `449 checks, 0 failures, 44.5 s`.
- devtools suite: `devtools tests: 3982 checks, 0 failures`.

## Not verified
- Live F10 switching in a real game session. The visible-effect judgement is from the contact sheets only (software GL), not from the game camera.
- Bipeds, hexapod and radial bodies get the trunk link but not the early lift; flight, wings, legless untouched.
- Whether pitch of 15-22 deg at a stop reads as too much; the owner picks.

## Try it
`cd godot && godot --path . -- --zoo=hero,giant,mite,trotter --course=startstop`, then F10 > movement > "body first" (off / subtle / clear / bold). Numbers: `LOCO_BODY=clear godot --headless --fixed-fps 30 --path godot --script res://devtools/zoo/loco_score.gd -- /tmp/out hero,giant startstop`.
