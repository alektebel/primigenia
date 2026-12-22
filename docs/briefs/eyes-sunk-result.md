# Eyes: sunk-eye rules and a conservative correction · PART-1 · result

Branch `art/eyes-sunk`. Brief: `eyes-sunk.md`. Page: `build/parts-review/ojos-hundidos/index.html`. Stills: `docs/evidence/parts-all/ojos-hundidos/`.

**Read first:** DESIGN A252 (3) on main ("eyes sit sunk in a socket... protrusion and eye-part width follow measured animals") was written from the "too bulbous" note. The owner's later note ("eyes look definitely better in this version, good job") reached this task only through the coordinator, which reduced the scope. A252 (3) is **not** delivered as a redesign, and its width half is not met.

## Reference measurements (partial)
Full data and sources: `tools/eval/looks/eyes-measured.json`; credits in `tools/ship/CREDITS.txt`.

| Model (CC BY) | cornea apex / globe radius | iris / globe diameter | protrusion |
|---|---|---|---|
| Eye Study, Julia Lemke | .12 | .48 | no head |
| Realistic Human Eye, Alexander Antipov | .098 | - | no head |
| Eye (Textured), kand8998 | .055 | - | no head |
| Eye, germydan | 0 (plain sphere) | - | no head |
| Bear, SDPM Esare (artist's model) | - | - | 0 (flush recess) |

The game's cornea bulge (.075 r) is inside the measured .055-.12.

**Not measured (the brief asked for 6+ animals):** orbit diameter over skull width, orbit axis, lid opening width:height, iris over opening, and protrusion on any skull, the pangolin, echidna or caiman. Skulls carry no eyeball; my point renders were too noisy to read an orbit rim; the caiman has no eye geometry, the echidna file imports 1.4 units wide, the pangolin eye is a flat ring in scales. So the `protrusion` and `part_width` windows are **starting values from literature quoted from memory and from the game's own earlier eyes**, not measured animals.

## What changed
- `godot/creature/eye_looks.gd`: `EXTRA_SINK` = .10 r for Merodeador only. Nothing else in the game's look.
- `eye_review.gd` / `eye_probe.py` / `eyes.json`: rules `protrusion` (signed distance from globe centre to the nearest body triangle), `part_width`, `stalk_tip`. Limits were not tuned to pass.
- `tools/media/eyes.py`: "before" is now main at `e6e5ca47`.
- New `eye_sunk_shots.gd` (stills and clip for the page).

**Tried and dropped:** narrowing Acechalunas's skin ring. It left patches of different skin beside the eye, worse than before.

## Current eyes against the new rules (high tier; before -> after where changed)
| Creature | protrusion | part width | stalk cup |
|---|---|---|---|
| Rondo | .39 | .78 | - |
| Zanco | - | .94 | 1.10 |
| Espinodo | .39 | .92 | - |
| Garfio | .33 | .64 | - |
| Acechalunas | .38 | 1.23 | - |
| Babosa | - | .87 | 1.10 |
| Merodeador | **.61 -> .56** | .77 -> .76 | - |
| Cria | .39 | .68 | - |
| Inicial A / B / C / D / E | .38 / .39 / .39 / .38 / .39 | .81 / .69 / .86 / .80 / .69 | - |

Windows: protrusion .15-.40 (slit, round), .25-.50 (bar, W); part width .34-.60; stalk cup .9-1.25.

Pass counts out of 52, before -> after: protrusion 48 -> 48, part_width 0 -> 0, stalk_tip 52 -> 52, clearance 32 -> 32, symmetry 51 -> 51, all other rules 52 -> 52. `eye_probe.py` exits 1.

- Merodeador still fails: the genome puts its eye .22 r outside the skin. The position guard allows .25 r of movement; it is at .22 r now. A real fix needs the eye moved or the head widened (owner's call).
- Part width fails on all 13 creatures (.64-1.23), including eyes the owner approved. Either the limit is wrong or the approval overrides it; I moved neither.
- The starter (Inicial E) does **not** show as a dome: same protrusion as the others, and it looked seated in the close-ups.
- Zanco's cup passes by number (1.10) and was left alone. The cup skin looks a little grainy.
- Horn clearance (radii), before -> after: Garfio .41 -> .41, Merodeador .10 -> .08 (slightly worse: the eye moved toward the horn), Inicial A .70 -> .70 (ear).

## Invariants
- `eye_guard.gd`, main vs branch, 15 creatures x 2 tiers x both mouth switches: body, other parts, eye materials, triangles and draws identical; only Merodeador's eye geometry differs.
- `eye_position_guard.py` unchanged and passing (13 creatures, both switches).

## The two oddities
1. **Atalaya's eye low on the neck:** not new. The genome has `ojo.t = .92` (head node is t = 1) and the eye is at the same height (y 7.75 m) as in `integrate/all-fixes`; only .06 m further in sideways. The head is very thin, so it reads as the neck. Not moved.
2. **White ball by Acechalunas's front leg:** the `lure_lantern` part under the belly (t = .5, emissive pale blue, white under software GL). Same position, size and material in `integrate/all-fixes`. Not an eye, not new. Babosa's two white balls (antenna tips) also predate this round.

## Suites
All run in this worktree, switches off (0) and `CPORE_NEW_MOUTH=1` (1). Machine load was 33-60 on 16 cores.

| Suite | 0 | 1 |
|---|---|---|
| godot-test | exit 0, 4824 checks, 0 failures | exit 0, 4856 checks, 0 failures (third run) |
| godot-studio-test | exit 0 (425 budget, 58 bar names, 0 failures) | exit 0 (same) |
| godot-nest-edit-test | exit 0, 20 + 16 checks, 0 failures | exit 0, same |
| godot-play-test | exit 0, 251 checks, 0 failures (second run) | exit 0, 251 checks, 0 failures |
| godot-actions-test | exit 0, 555 checks, 0 failures | exit 0, 555 checks, 0 failures |
| godot-look-tuner-test | exit 0, 718 checks, 0 failures | exit 0, 718 checks, 0 failures |
| godot-first-quest-e2e | exit 0, tick 7398, hash 842cb0e89089d1c4 | exit 0, same |

Reruns: godot-test (1) failed twice only on the timing check `W13 generation + maps <= 10s` (10.2 s, 14.1 s) and passed on the third run; godot-play-test (0) failed once at "Play opens the stage" (island load timing) and passed rerun; main's copy also passed it. No fixture was re-baselined.

## Not verified
GPU rendering; blink or clips for creatures other than Merodeador this round; low tier by eye; editor play by hand; Windows/web. No turning clips for the starter, Rondo or Zanco (unchanged).

## Handoff
State: committed on `art/eyes-sunk`, main merged in. Not pushed or merged. Next: the owner opens the page and keeps or drops the Merodeador sink (`EXTRA_SINK`); decides whether DESIGN A252 (3) still stands; if it does, the socket redesign and a real animal table are still to do. Scripts for the measurements are in `build/refs/` (ignored); the mesh dumps there are derived from the owner's library and can be deleted.
