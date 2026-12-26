# The singing organ: its look (branch `art/singing-organ`)

Pillar 1. Rules, discovery and quest are not here: `docs/briefs/voice-organ.md` on main, after D-54 and D-55. Nothing in this branch changes a fight or a song.

## Owner's exact words, 2026-12-25
- Asked "Spikes for the alpha and the spitting gland after it: is that OK?" (D-53): "ok".
- "take care of the art as well."
- Shown looks A (chain), B (balloon), C (pair) and asked which (D-56): "yeah they look good enough. maybe a or c". So not B; A or C is still open.

## What there is
- `throat_sac.gd` + `shaders/throat_sac.gdshader`: pleated bags that leave the throat in the owner's own skin colours and turn red as they fill. `look` 0 = A (default), 1 = B, 2 = C.
- `action_rig.gd`: the channel `sacs` fills them all alike; an optional `parts.sac_each` fills each one by itself (a song can then give each note its sac). Nothing in play sends it yet.
- `tools/sac_proof.gd`: stills, and `film` for a short song on A and C. Evidence: `docs/evidence/singing-organ/`. All sizes and colours are STARTING VALUES by eye.
- Not done: seen in the game's own light and camera; `web/studio` does not have the part; colliding with a low head.
