# ALPHA-5: no dead ends left in the prologue (after EV-1)

Pillar: core loop playable. Decision A243. Tracker test: EV-1 (`make proof` passes with the herd harmed; `make eval-clumsy` 160 of 160 except what the owner leaves open). Branch `game/alpha-no-dead-ends`, cut from `game/alpha-fix-all` once that integration is finished and green. Read `docs/briefs/prologue-proof-result.md` first: it has the event paths.

## Findings to close (all confirmed on the real core by EV-1)
1. **The herd leader dies: the first friend can never be made.** 2. **Only two grazers can ever bond: if one dies or its bond breaks, "A second grazer" can never finish.**
   Rule (A243.1, starting values): any living grazer of the herd can be befriended, not two fixed ones; and when the valley has fewer living, unbonded grazers than the open tasks still need, one new grazer walks in from the herd's home at the next dawn, up to the herd's starting size. Killing grazers still costs the player time, never the game.
3. **Player health never comes back except by dying and respawning, which costs an egg.**
   Rule (A243.2, starting values, checked by the owner's play): out of a fight (no foe engaged for 10 s) health returns at 1 point per second up to 60 % of the maximum; eating returns health as well as food (state the amount you choose and why, as a starting value). No regeneration while a foe is engaged.
4. **A steep cell can refuse GO as unreachable after a bite moved the player there.** The player must always be able to walk off the cell they stand on: find the cause and fix it.

Not in this task (owner decides after playing): the raider mound for a player who never dashes (7 of 20 seeds lose the lineage).

## Do
- Change the model first (`tools/proof/prologue_model.py`): with the new rules, "no dead end" and "no stuck task" must hold **with the herd harmed too** (today they hold only when the herd is left alone). Keep a switch that restores each old rule and shows the run failing.
- Then the core, with tie-in cases in `tests/test_prologue_tie.c` for every new or changed rule. Snapshot or stage version: bump only if a layout changes; check `docs/STATUS.md` for the next free ids (snapshot 26, event 44) and say what you used.
- `make proof`, `make eval-clumsy` (wrong-targets must reach 20 of 20), `make eval-dna`, `make -k test`, `make godot-test`, `make godot-first-quest-e2e`, `make godot-play-test`. List every existing assertion changed. Result note with a Handoff section kept current. Commit; do not merge.
