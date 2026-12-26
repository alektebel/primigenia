# Zanco: centre of gravity and a better beak (SP-1b)

Owner 2026-12-22, looking at Zanco's evolution in Blender: "pls fix the center of gravity of zanco, important. otherwise really cool. perhaps give it a better beak? or other mouth. I like it". Tracker test SP-1. Pillar: creatures that look alive. Keep everything else about Zanco (two long legs, tall neck, stalk eyes, tail tuft, no ears, height).

## 1. Balance (the important one)
Today the body is a small ball with the tall neck rising in front and the legs under the body's middle: the mass (body + long neck + head) sits ahead of the feet, so it looks about to tip forward. A real two-legged runner (ostrich, emu, moa, theropod) stands with its centre of mass over its feet.
- Write a small tool `tools/eval/eval_balance.py` (+ a Godot probe if needed) that computes, for any creature at rest and through its walk and run cycles, the centre of mass from the skin volume (uniform density; note head/neck lighter if you cite a source) and the support polygon from the planted feet, and reports the horizontal margin (centre of mass to the polygon edge, as a fraction of leg length). Rule `balance`: at rest the projection lies inside the support polygon with a margin (starting value, cite measured ratite/theropod posture: hip over the foot, trunk near horizontal, the tail side counterbalancing the neck side); in the cycles it stays within the dynamic range the gait allows. Run it on EVERY creature and list the ones that fail (the owner will want this for others too); fix only Zanco here.
- Fix Zanco's body so it passes with margin and LOOKS balanced: move the hip attachment forward under the mass and/or shift the trunk back over the legs, a more horizontal bird-like trunk with real volume behind the hips, a heavier tail/rump as counterweight, the neck's S-curve carrying the head back over the body rather than ahead of it; feet under the centre of mass. Keep its height and silhouette family.
- Sim: `godot/game/data/zanco.json` is the species body. Find out exactly what the sim reads from it (radius, mass, reach, speed law): the fix must keep the sim-relevant numbers identical (same radius and mass class) so `godot-first-quest-e2e` stays at tick 7398, hash 842cb0e89089d1c4. If that is impossible, stop and say what would move.
- Animation: check the walk and run with the new posture (cpore-motion skill scorecard, foot slip, and the self-collision check `make eval-collide` for zanco: no worse than `tools/eval/collide-baseline.json`).

## 2. Beak / mouth (a proposal, three options to pick from)
Today the head is tiny and the beak is a small cone: no face. Offer three heads on the same body, side by side, original designs from real animals as subject matter:
 A. a longer, deeper wading/grazing bird beak with a visible gape line and nostrils (stork/shoebill family feel), head enlarged to carry it;
 B. a broad flat cropping bill (goose/duck-billed grazer), since Zanco is a tall browser;
 C. a short hooked beak with a casque or crest on a larger head.
The beak's edges stay inside the head (owner, earlier: "take care that the beak makes sense with the size of the head; internal borders should stay inside the body, not out"). It must open and close with the jaw action. The skull-first mouth work (branch art/mouth-teeth, another agent) does not cover beaks: do not touch fauces.gd/craneo.gd; work in the beak part.

## Proof and page
`eval_balance` before → after for Zanco plus the table for all creatures; suites exit 0 (godot-test, godot-creature-test, godot-studio-test, godot-play-test, godot-actions-test, godot-first-quest-e2e unchanged hash); mesh fixtures re-recorded for Zanco only. Owner page (Spanish, plain): `build/parts-review/zanco-equilibrio/index.html`: antes | ahora from the side with the centre of mass and the feet marked, a walk and a run clip, and the three beaks side by side closed and open.

## A254.7 Corredor: a sprinter's head (added 2026-12-22, from the lead; to be recorded in DESIGN.md)
Owner, on the Corredor (`starters/b_runner.json`) in Blender: "face of corredor should be more pointy, like a jet. perhaps a bigger better beak? Idk think about it. other than that great. no ears or aerodynamic ears". Design the head as one streamlined shape (skull tapering into a long, sharp, slightly down-curved beak, low forehead, eyes under a brow, no step, neck flowing into the head). Ears: (a) none, (b) small swept-back fins. Three options on the same body, closed and open, side / three-quarter / front / game distance, plus a running clip of the favourite. Body, legs, feet and pattern stay.

## Added references and requests (2026-12-22)
- Grey heron scan (Pigcraft, CC BY 4.0) as a measured reference only; credit in `tools/ship/CREDITS.txt`; the mesh is never copied into the repo.
- Part symmetry (owner, on the Merodeador: "fix the thorns so that they are symmetrical"): check `tools/eval/eval_symmetry.py` for every creature, fix accidents, list intended cases.
