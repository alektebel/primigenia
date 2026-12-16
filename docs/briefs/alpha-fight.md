# ALPHA-1: the pointer fight on in the prologue, checked by bots (T7)

Pillar: core loop playable. Decisions A232, A238, A240. Plan `docs/plans/pointer-fight.md` (T7). Tracker test PF-1 / AL-1. Branch `game/alpha-fight`, from main. **Must finish Wednesday/Thursday; content closes Friday 18.** Keep it lean: no new mechanics, no refactors.

1. **Switch on:** the pointer fight is the default for a new game (`Game.pointer_mode`, read by `island.gd` through `StageSetup.apply_pointer`). Add `-- --duel` to get the old duel back in one launch, and keep one constant that flips the default, so Friday's no-go is a one-line change. The stage's C default stays off.
2. **Tests that assumed the duel:** run the first-quest e2e and the six first-loop routes with the pointer fight on. If a scripted player only knows duel orders, teach it the pointer orders (click foe = LOCK + repeating ATTACK, DASH out of a wind-up). Keep a duel variant of the first-quest e2e so the fallback stays proven.
3. **Bots in C** (`tests/test_pointer.c` or a tool beside it): careful (bites, dashes out of wind-ups), masher (only bites), runner (leaves). 20 seeds each, against what the prologue really throws at the player: the egg scout alone, the raid alone, the raid with one and two friends. Table: win %, time, hp left.
4. **Targets (starting values, the owner's play decides):** careful beats the egg scout ≥ 85 %, masher ≥ 60 %; raid with two friends: careful ≥ 75 %, masher ≥ 40 %; raid alone: careful ≤ 50 %; runner escapes ≥ 80 %; a won scout fight lasts 8–25 s. If numbers miss, one tuning round on pointer-mode constants only (never the duel's); report before and after.
5. **Pacing:** the routes had three known pacing failures (seed 7 both orders, seed 42 nest_first). Report each route's numbers with the pointer fight on. Do not edit the bands; propose new ones in the result note.
6. Fix the stale comment at `core/include/cpore/world.h:508`: cite A238.1 and A232.2 instead of A231.2. `python3 tools/decisions/check.py check` must pass.

**Proof:** `make -k test` (only `tests/test_routes.c:79` may fail), `make godot-test`, `godot-play-test`, `godot-first-quest-e2e` (both variants), `tools/movement-eval` quick gate as earlier pointer tasks ran it. Duel behaviour with the flag off stays bit-identical. Result note `docs/briefs/alpha-fight-result.md`: tables, changed assertions with reasons, what is unverified.

Another agent works at the same time on `game/alpha-release` (menu, settings, end card, saves). Do not edit `main_menu.gd` or settings UI.
