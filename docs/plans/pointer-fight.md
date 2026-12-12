# Pointer fight in the game (A232)

Planned 2026-12-11 by an Opus agent from reading main bdd005b7, `sim/first-loop-5` f185d75f and `lab/blobs` b190d3b4; nothing was run. Spec: the lab (`godot/lab/blobs/styles/pointer.gd`, `core/chase.gd`, `core/impact.gd`, `data/tunables/pointer.json`, `impact.json`, `friend.json`). Freeze 19 Dec (A227).

## Two facts that shape it
- **The C fight runs at 10 Hz** (`CB_HZ 10`, `CP_STAGE_DT .1f`); the lab ran at 60 Hz. Times under 100 ms (hit-stop, flash, wedge flash) are GDScript only; the rest is rounded to ticks.
- **Click-to-move does not work inside a fight today:** under face-off rules (`fo_move()` in `core/src/combat.c`) backing away stands still. Biggest gap.

## Base
Built on the `sim/first-loop-5` line (multi-foe fights, `CP_STAGE_LOCK` 24, `friend_pick`, quest bar, raid, A230). Pointer mode is **opt-in** (a setup flag): with it off every existing golden, band and eval course is unchanged, and the fallback (ship the face-off duel) is one flag away. T1 takes **snapshot 25, `CP_STAGE_VERSION` 9, verb 25 DASH, events 42 OPENED and 43 GAVE_UP** (40 and 41 were already CR-1's), and reserves every later field once. Old saves will not load (clear message is on the must-fix list).

## Tasks
C lane is serial (T1 → T2 → T4 → T6 → T7; all touch `combat.c`, `stage_world.c`); Godot lane (T3 → T5) runs beside it.

| Task | Day | What | Proof | Cut if late |
|---|---|---|---|---|
| **T1** C | 11–12 | Pointer flag; reserved fields; free movement in a fight (1.1 × the chaser outside 2.5 m reach); kept target, auto-bite every 8 ticks; heavy bite by hold level (×2, recovery 3 → 5 ticks) | `tests/test_pointer.c`; flag off = all suites bit-identical | — |
| **T2** C | 13 | Dash: verb 25 toward a heading, 2 ticks × 2.5 m (charged 3 ticks, 8 m, 18 dmg), passes through bodies, hits each crossed foe once, 2 charges, refill 16 ticks, unhittable 2 ticks, no stamina | `test_pointer.c` | charged dash |
| **T3** Godot | 13–14 | Slice: click a foe = LOCK + repeating ATTACK with no verb armed; hold = heavy; ground click/hold = move; right click = DASH; middle drag camera in fights; target ring, dash pips, naive lunge | `pointer_fight_test.gd`; 30 s software-GL fight | — |
| — | 14 | **Owner plays the slice** (tracker PF-1) | | |
| **T4** C | 14–15 | Chase give-up (40 ticks → circle at 6 m for 20); soft push 0.1; foes step back 6–12 ticks; knockback on every hit; heavy hit cancels a wind-up; opening (12 ticks, next hit ×2) | `test_pointer.c` incl. runner escapes ≥ 80 % | foe repositioning, bump stagger |
| **T5** Godot | 15–16 | Wedge decal, OPEN ring and chime, hit-stop 60/110/140 ms, trauma shake, kill slow motion, bar drain, vignette, sounds | number checks, stills | slow motion, zoom punch, vignette |
| **T6** C | 16 | Friends: attack the clicked foe, else spread; back off at 25 %, heal 1.5 hp/tick, return at 50 %; bite every 9 ticks; target lines | `test_pointer.c`: friend share 30–50 % | rest-and-return |
| **T7** both | 17 | Port the lab bots to C tests, new starting-value bands, turn pointer mode on in `stage_setup.gd`, route bot plays it; report pacing and raid bands | owner plays the prologue; go / no-go | — |
| | 18 | Fixes from the owner's play only | | |

## Lab → core conversions
Times ÷ 0.1 s; distances are the same metres. Unhittable 0.15 s → 2 ticks (owner may choose 1). Knockback distance d → start speed 6d m/s with the 4.5 m/s cap lifted in pointer mode. Escape: 1.1 × the chasing foe's sprint (C speeds grow with body size, so a fixed number would not beat big foes). **Do not copy the lab's foe damage factors** (lab player had 225 hp); re-measure with T7's bots against A223 ×1.55 and A230 ×1.0.

## Risks
1. **10 Hz may not feel like the lab** (dash 2.5 m per tick, up to 100 ms input delay). Only the owner's play on the 14th tells. Cut: spread the dash over 3 ticks; auto-bite gap 7 ticks.
2. **`sim/first-loop-5` is not merged** (3 pacing checks fail; owner OK needed). The pointer branches are cut from it, so the whole line merges together or not at all.
3. **No tuned numbers at freeze.** Old bands measure the face-off style; new pointer bands are starting values; re-banding is the owner's call. If T7 is not green on the 17th, the alpha ships the face-off duel.
The bonding style also needs agent slots on 15–18 Dec; there is no spare day.

## Not determined by the planner (T1 measures)
Wild chase speeds in a stage fight; whether the setup struct is in the snapshot; whether the input log needs a version gate; where `stage_ui.gd` (1373 lines, verb-first) must branch (T3's first job). Owner rule needed for T3: a click attacks a creature that is hostile or already in the fight; any other click selects it.

## Movement-eval
Run the gate on T1, T2, T4, T7. It should pass: the rules are inert with the flag off and the zoo does not read `stage_setup.gd`. Pointer fight courses would change the protected ruler and need a baseline re-take: after the alpha.
