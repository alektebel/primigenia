# SPINE-V: short vertebrae, drag-to-bend, no rotation handle (continues ED-2)

Tracker test: **ED-2** (editor, second pass). Pillar: your body, your rules: the creature editor is pleasant and never traps the player.
Branch `fix/spine-vertebrae`, worktree `/home/diego/Desarrollo/cpore-wt/spine-vertebrae`. Continues `docs/briefs/editor-pass-2.md`. A first Codex run (gpt-6.3-astra) was cut off by its usage limit; its WIP is the first commit on this branch.

## The owner's words (2026-12-21)
1. "each column segment should have a small length, these are larger" -> many short vertebrae.
2. "we shouldnt be able to change the direction of the spine with a circle cursor. more like dragging around the spine should move that part and drag the others modifying their angle with it" -> no circular rotation handle; dragging a vertebra moves it and the neighbours follow as a chain; contiguous always (`_close_chain`, ED-2).
3. "the thickness control is scrolling in or out of a vertebra, but it doesnt increase vertebra size" -> reading (UNCONFIRMED by the owner): scrolling over a vertebra changes body thickness there; drawn vertebrae keep a constant size and spacing, they do not grow or stretch with thickness.

## Rules still in force
Parts (eyes, mouth, limbs) win over the spine under the pointer (>= 24 px hit area); never stuck (proof stages 11-13, monkey); no adding without budget; eyes removable; UI motion per AGENTS.md. The C sim does not change; first-quest e2e hash at tick 7398 stays `842cb0e89089d1c4`. Old saves open and look the same.

## Checks
Contiguity over 600+ random drag sequences; drag changes neighbour angles, total length within tolerance; no rotation handle exists or responds; scroll changes thickness only (vertebra size and count constant); picking priority with the larger vertebra count; old saves round-trip (outline difference under a stated tolerance, every `godot/game/data/*.json`); frame-build time before/after; suites studio, nest-edit, editor-exit, play, godot-test, first-quest-e2e, proof.
Evidence: `build/parts-review/columna/index.html` (Spanish, videos, software GL, scripted input) and JPG stills in `docs/evidence/editor/spine-vertebrae/`. Result: `docs/briefs/spine-vertebrae-result.md`.
