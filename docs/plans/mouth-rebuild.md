# Mouth rebuild: skull first (plan, 2026-12-21)

Planned by Opus from reading `art/mouth-teeth` (code and evidence images); nothing was run. Tracker test **PART-2**. Why: four rounds of patches and a trial with scanned skulls left the same defects (owner: "merodeador teeth canines still are perforing the skin"; "lower jaw needs a little work still"); the rule "no tooth through skin at 12 jaw angles" fails on every look and moving teeth changes it by under 5 %.

## Diagnosis (five structural causes, `godot/creature/fauces.gd`, `Creature._weld_mouth`)
- **C1 no cavity, no bone:** each jaw is a closed sausage; a tooth taller than the gap must enter the other jaw.
- **C2 teeth sit on the skin margin**, not on bone (`margin_at(..., bone=false)`), with absolute lengths that ignore lip height and jaw width: the cat's fang must cross its wider lower jaw.
- **C3 two heads in one:** only the top 13 columns of the body's end cap are welded (`WELD_COLS`); below the lip line the old rounded cap remains, the mandible hides inside it (`WELD_TUCK`), the canine exits through that cap, and the pierce rule does not even test that mesh. The jaw is a rigid node: the cheek never stretches. This is the "plank".
- **C4 the skull is fitted to the body:** `part_proportions.mouth_r` takes the unit from the head ring; caps `MAND_CAP_COR`/`MAND_CAP_CON` hold ramus and coronoid below real ratios (wolf coronoid .25 of jaw length vs hyena .41). There is no cranium, only the body tube.
- **C5 the lip is a rod** laid on the skin (`rim()`), reads as a dark wire and hides no root.
Underneath: `ring_t` stacks about 25 warps with no anatomical landmark, so measured ratios cannot be applied.

## Options
(a) **Skull first (chosen):** landmark lofts for cranium and mandible from `jaw-measured.json` / cranium measures, never drawn; teeth rooted on the alveolar edge; gum, lip and skin as offsets of the bone in one continuous strip; an open cavity; ALL head-ring columns morphed onto the hull (the head grows to fit the skull); a jaw bone in `Skeleton3D` with blended cheek weights; canines leave the lips only through declared windows. 11–13 agent-days for every look. Risks: code that assumes every bone is a spine bone; eye/horn/ear anchors move; tuner sliders remapped.
(b) Signed-distance head re-meshed: rejected for the game (too slow in GDScript, unstable triangle counts and hashes, jaw cannot simply rotate).
(c) Fit our skull to the CC BY skulls: a data source for (a), about 2 days.
(d) Patch the current builder: fallback only.
`jaw_nipper`, `romo` and `pico` keep their paths ("como estaba"); Rondo's bear cheek teeth become the herbivore/omnivore template.

## Stages (new file `godot/creature/craneo.gd`, behind `CPORE_NEW_MOUTH=1` plus `MOUTH_V3=1`; `fauces.gd` untouched until stage 3; switch off = unchanged build)
| Stage | Scope | Proof | Kill criterion | Days |
|---|---|---|---|---|
| 0 | Throwaway prototype: cat on Merodeador | Extended pierce rule P1 = 0 at 12 jaw angles, both tiers, INCLUDING the body's head triangles and own-jaw exits, the upper canine's declared window the only exception; jaw rules J3–J6 inside the carnivore range measured on the bone, no caps; L1 = 0 teeth outside the lips when closed except the window; S1 = 0 open edges between body and mouth skin; ≤ 2,500 / 800 triangles; draws ≤ today | After 3 days P1 ≠ 0, or the jaw bone breaks suites, or low tier cannot fit 800, or the owner says worse than now → fall back to (d) | 3–4 |
| 1 | Bear (Rondo template), rodent, wolf, hyena for Garfio (crest, zygomatic flare) | same per look, thick and thin heads | a look needs more than 2 special cases in code | 3 |
| 2 | Horse, boar (tusk windows), croc (row visible), starter omnivore | same; herbivore ranges; gape windows | horse low tier cannot hold depth in 800 | 3 |
| 3 | Tuner and old PARAMS mapping | tuner tests; old-mouth hash total 1480494132; first-quest hash 842cb0e89089d1c4 | slider meaning cannot be kept → landmark sliders only | 2 |
Triangle allocation high / low: head-skin delta 700 / 250, gum and interior 400 / 120, teeth 1,000 / 300, nose 150 / 60, tongue 100 / 40.

## Validators
Sound: J1–J12 on the bone (ranges, two specimens per type, none felid or rodent), P1 extended to the body, A4, A5, A9, A10, B4, B5, B7, D3, budgets, hashes. Tuned to pass or true by construction (do not trust): C1, C2, C5, A6, A7, A8, A1–A3, D2, B1–B3, C3, C4, C6. Minimal set: extended P1, L1, S1, S2 (pattern jump across the join), J on the bone, A9, A10, D3, budgets, hashes, and the owner's video.

## Unverified
That a jaw bone can be added without breaking bone-indexed code; that morphing all columns does not push eyes into the skin; build time. The notes disagree on whether the low-poly skulls have mandibles (none vs 23 of 35 fused): check before stage 1.

## Owner questions (recommended answer)
1. May heads change shape to fit a real skull, e.g. fuller cheeks, up to about a fifth bigger? (Yes.)
2. With the mouth closed, which teeth show? (Only big canines and tusks, and the crocodile's row.)
3. Garfio: a hyena skull with a tall crest and wide cheekbones? (Yes.)
