# Status

Updated 2026-12-22 (session in progress). Rewritten at the end of every session; keep it to one page. **Not pushed since 2026-12-20 morning** (main and every branch below are local only; pushing needs the owner's yes).

**Focus (owner 2026-12-22): "lets center on the alpha now. lets finish it".** The alpha is private, the valley alone (A241); it ships when the owner has finished the prologue in the package and says go. The creature review in Blender is paused at 26 of 33 (A255.2); its queue is `docs/briefs/review-followups.md`. Agent cap: 6 Claude implementation agents; Opus may write code where the task is hard (`CLAUDE.md`).

## Main (`claude/v0.1-restore`)
- DESIGN up to **A255**.
- Merged 2026-12-22 on the owner's word: self-collision fixes, water look D (`art/water`, merge c5d510f4).
- Known on main: `godot-creature-test` exits 2 (two stored radial fixtures, Babosa and Zancuda seeds); the camera suite fails one check (camera snaps); `tools/eval/collide-baseline.json` is stale for garfio (4661 vs 4068) and `a_grazer:horse` (1534 vs 1465); the first-loop pacing check is red (evolution slightly before tick 5400 in about half the runs).
- First-quest e2e: tick 7398, hash `842cb0e89089d1c4`.

## Finished, waiting for the owner's yes to merge
| Worktree `cpore-wt/…` (branch, head) | What | Owner page (`build/parts-review/…`) | Notes |
|---|---|---|---|
| `game-check` (`fix/game-shows-changes`) | Stale studio starter no longer hides changes | `en-el-juego/` | Old package at `build/ship/primigenia-linux` |
| `zanco` (`art/zanco-balance`, 8fd2e47c) | Zanco's weight over its feet; symmetrical thorns/horns; `eval_balance.py`, `eval_symmetry.py` | `zanco-equilibrio/` | Beak A/B/C not applied (owner to pick); head curls nose-down when moving |
| `followups` (`art/review-followups`, 62026963) | Espinodo tail 1.0× body; lure at forehead, 65 %; Nudillos colour and knuckle hands | `repaso/` | Nudillos's hind legs do not step (old bug) |
| `legs-std` (`art/legs-standard`, f87396d4) | Properly shaped standard leg | `patas/` | Taper rule fails on stout legs; Flyer +25 collisions |
| `mouth-teeth` (`art/mouth-teeth`, 4272e933) | Mouth v3, one skull each: starter (bear), Merodeador (lion), Garfio (brown hyena), Rondo (young elk); on by default for those four in the last commit | `boca-v3/` | `MOUTH_V3=0` restores old mouths; renamed creature loses the new mouth (being fixed in the candidate); look tuner cannot adjust v3 |
| `rule-1` (`rules/espinodo-starter`, 5bf7dcbf) | Starter 80 % size, Espinodo 60 % speed, guard and leader 80 % (A255.7); bot range gap and stalemate fixed (`tests/test_bot_reach.c`); camera pin only on the opening shot | `reglas-a251/` | CP_STAGE_VERSION 10; first-quest tick 8371, hash `70589d78ff8dd7a9`; Windows library stale |

## In flight
| Worktree (branch) | Who | Task |
|---|---|---|
| `alpha-candidate` (`integration/alpha-candidate`) | Opus | Trial merge of the six branches above in that order, rename-loses-mouth fix, all suites, real-valley stills, one Linux package. Nothing goes to main. Result: `docs/briefs/alpha-candidate-result.md`, page `alfa-candidata/` |

## Parked (after the alpha, or do not merge)
- `wings` (`art/wings`, a85edb17): Planeador rework, Aceitera flippers; after the alpha.
- `eyes-2` (`art/eyes-sunk`), `skull-heads`, `isl-c`: do not merge as they are.
- `tools/blender-cast`: review files (`.blend` not committed).

## Next
1. Owner approves; merge in the candidate's order; rebuild the package from main; owner plays it on their GPU.
2. Alpha follow-ups: cheap valley look (painted mountains, crags, more plants: VAL-1..3, not started, needs the owner's yes); distant marsh reads as sand; refresh the collide baseline; taper-rule exception for stout legs; editor hover shows no part name; Zanco head curl then beak; fight stamina cap (a fighter cannot recover past the stamina it entered with: old bug, changes balance); evolution window lower edge (5400).
3. Windows build and the private itch page only after the owner's go.
4. After the alpha: `docs/briefs/review-followups.md` (resume the review at 27 Odrero).

## Waiting on the owner
- Merge approvals for the six branches; Zanco's beak (A heron / B broad / C casque); start of the valley look.
- Two credit names to confirm: bat (file says Dzimge, owner pasted "ice9"); Shadow Fin (file says Greeble3d, owner pasted "HighPolyDensity").
- Skulls still missing from the library: gorilla, frog/toad, crocodile, boar, heron/eagle first.
- Older: push/repo public or private, itch, Windows tester, CBMC and rcedit installs, whether the game is free.

## Next free ids
Decision **A256**. Events 44. Snapshot 27. CP_STAGE_VERSION 9 on main (10 on `rules/espinodo-starter`).
