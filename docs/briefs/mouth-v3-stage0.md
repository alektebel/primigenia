# Brief: mouth v3, stage 0 (skull first, one look)

Pillar: creatures that look alive and believable. Tracker test: PART-2. Plan of record: `docs/plans/mouth-rebuild.md`.

**What.** Build the CAT look on Merodeador only, in a new file `godot/creature/craneo.gd`, behind `CPORE_NEW_MOUTH=1` and `MOUTH_V3=1` (debug only). `fauces.gd` is not modified. Anyone who does not set both switches sees nothing change.

**Why.** Four rounds of patches left the same defects ("teeth canines still perforating the skin", "lower jaw needs a little work"). The plan's diagnosis is five structural causes: no cavity and no bone; teeth on the skin margin; two heads in one; a skull fitted to the body with caps; the lip as a rod.

**Done when (numbers, none loosened).**
- Pierce rule extended first (body head triangles, own-jaw exits): FAILS on v2, then P1 = 0 on v3 at 12 jaw angles, high and low (the canine window is the only exception).
- Jaw rules J3-J6 on the bone inside the carnivore range; L1; S1 = 0 open edges; S2 jump below a stated threshold.
- At most 2,500 triangles high / 800 low for the mouth including the head-skin delta; draw calls not above today's.
- Switches off: mesh hashes unchanged (old-mouth total 1480494132), first-quest tick 7398 hash 842cb0e89089d1c4, `godot-test`, `godot-studio-test`, `godot-nest-edit-test`, `godot-play-test`, `godot-actions-test` exit 0. Switches on: same suites, with what fails and why.
- Eyes, horn and ears do not move relative to the head. The head may grow up to about a fifth to fit the skull (owner, A251.1); report the growth per axis.

**Kill criteria.** P1 cannot reach 0; the jaw bone breaks suites beyond containment; the low tier cannot fit 800; the stills look worse than today's mouth.

**Evidence.** Page `build/parts-review/boca-v3/index.html` (current | v2 | v3 videos, stills, cheek strip, numbers); stills in `docs/evidence/parts-valley/C/v3/`; result in `mouth-v3-stage0-result.md`.
