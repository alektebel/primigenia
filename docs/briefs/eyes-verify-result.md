# Eyes: verification under a real (software GL) render · PART-1

Branch `art/eyes` (Codex's 28a506f7 + merge of integrate/all-fixes 768bf9a4 + my commits). Pillar: creatures that look alive. Page: `build/parts-review/ojos/index.html` (not committed; 35 MB; stills and sheets are in `docs/evidence/parts-all/ojos/`).

## Suites (after the final change, `make -o godot`, extension copied from all-fixes, core identical)
All exit 0, switch off and `CPORE_NEW_MOUTH=1`: godot-test 4718 / 4750 checks, 0 failures; godot-studio-test 944 + 300 + 807 weld + 54000 spine + 43 + 425 + 58 + 45 web files, 0 failures; godot-nest-edit-test 20 + 16; godot-play-test 251; godot-actions-test 555; godot-first-quest-e2e 27 checks x2, tick 7398 hash 842cb0e89089d1c4 both runs and replay equal. The play test failed once while other agents ran suites (shared user:// save: "player is the genome Play resolves"); alone it passes 251/0.

## Guards (tools: `godot/devtools/tools/eye_guard.gd`, base = integrate/all-fixes)
- Mesh hashes: body and every non-eye part are identical on all 15 creatures, both tiers, both switches. Changed: eye geometry and eye materials only (all 13 creatures with eyes). Brujula, Corona, Inicial E (no eyes) unchanged.
- Draw calls (surfaces after merge) never rise: 5 fewer on 11 creatures, Babosa equal (e.g. Rondo 50 -> 45).
- Triangles per eye: 1672 (high) / 544 (low) ordinary, 1896 / 608 with stalk; limit 2500 / 800. Total per creature falls by 8 to 512 (Zanco 1872, low 4448; Babosa low 2984).
- Eye size / head diameter (globe diameter over twice the head ring radius; code range .17-.34 x species multiplier): Rondo .29, Zanco .53 (stalk multiplier), Espinodo .26, Garfio .29, Acechalunas .44, Babosa .16, Merodeador .32, Cria .30, A .33, B .34, C .34, D .32. The brief's 0.34-0.46 does not match the code's definition; Zanco and Acechalunas are the two over .34. Unchanged by Codex (formula untouched).

## Fixed by me
1. `eye_iris.gdshader` SPECULAR .82 -> .40. The sky mirrored in the cornea turned the pupil blue-grey and washed half the iris (seen in the family strip). .40 is near a real cornea's reflectance (~2.5-3 %, specular ~.31-.4 in Godot) and keeps the sun glint. Pupils are black again. This is a look value I chose, not measured on a GPU.
2. Nothing else touched in game code. Added tools only: `devtools/tools/ojos.gd`, `eye_guard.gd`, `tools/media/ojos.py`.

## One line per creature (details on the page)
- Rondo: in socket, lids close fully, pupil (bar) mostly hidden by the lid; reads sleepy.
- Zanco: stalk eyes attached, symmetric, bar pupil; globe looks smaller than before.
- Espinodo: best case; vertical slit centred, clean blink.
- Garfio: in socket under the horn, a little lower and further forward than before.
- Acechalunas: slit correct; big eye (.44) but fits.
- Babosa: W pupil on stalk, attached, symmetric; tiny, W unreadable at game distance. Two huge white balls on the long antennas exist before and after (not the eyes; maybe software-GL artefact).
- Merodeador: seated, slit fine; lower and by the mouth corner compared with before.
- Cria: round, lively, proportionate.
- Inicial A: bar correct; heavy socket ring and drooping lids look tired.
- Inicial B: round, open, fine.
- Inicial C: W legible; faceted patch of skin with different shading behind the eye (socket/skin seam, thin head, tangent fallback). Not fixed.
- Inicial D: round, well seated, big and lively.
- Inicial E: no eyes in the data; review pair low and back on the head, no defects.
- Brujula, Corona: radial, no eyes.
Blinks (frames checked on Rondo, Zanco, Espinodo, C, D, Babosa): fully closed, no gap, nothing poking through; alert frames open wide.

## Left, for the owner / lead
- Rest coverage 50 % (rule 43-60 %) gives serious or tired faces. Variant at 63 % open (`edge` constants `.54 * top - .45 * bottom` -> `.72 * top - .56 * bottom` in `eye_looks.gd`) in `docs/evidence/parts-all/ojos/parpados-abiertos.jpg`. Would fail the `cover` rule; not applied.
- Inicial C skirt facets; Merodeador low position; Babosa small eyes.

## Rules (`tools/eval/eye_probe.py`, after re-running `tools/media/eyes.py stats` on the final code)
Passes out of 52 before -> after: sink 0->52, brow 0->52, cover 0->52, seam 0->52, leaks 0->52, alert 0->52, clean 0->52, kind 32->52, iris 48->52, pupil 48->52, symmetry 47->52, front 29->52, side 48->52, clearance 36->52, tris 46->52, draws 52->52. Exit 0. Caveat: "before 0" on sink/brow/cover/seam/leaks/alert/clean mostly means the old eye had no such feature to measure ("missing fails"), not that it was bad. The numeric windows (cover .43-.60, alert .62-.85, iris .68-.92, sink .12-.55, brow .15-.50) are Codex's starting values, cited to no source; they bracket the values its own build produces (50.5 %, 68.5 %, .84, .38), so they pass by construction. Only the triangle limit (A246) and the draws rule are derived from something. Do not read the 52/52 as evidence the eye is right; the images are.
Also: the extra fit suite still flags the pre-existing skull-mouth tooth issues (not rerun by me).

## Gecko eye (A249), not built
`eye_looks.gd` can give the vertical slit with no code change (part `pupil: "slit"`). Missing: (1) lidless: `orbit()` always builds lids and the rest coverage; needs a per-look flag to skip them (and ideally a clear spectacle); (2) large: size is clamped by `EYE_MAX .34 x look multiplier` and the gene clamp .9-1.2, so it needs a species multiplier or a new look entry; (3) the kind list is fixed (`KINDS`) and chosen by creature name (`BY_NAME`), so a gecko needs a name entry or a genome-driven look; (4) genome validation only allows auto/round/slit/bar (W is not settable). A gecko pupil's scalloped edge would be a new shader kind.

## Not verified
GPU rendering (software GL only); motion beyond the page videos; editor play by hand; low tier visually (counted, not looked at); Windows/web; the old 13 CPU sheets from Codex are left in place and are superseded by `docs/evidence/parts-all/ojos/<creature>.jpg`.

## Handoff
State: all committed on `art/eyes` (git status clean after the final commit). `eyes-base` worktree removed. Nothing merged or pushed. Next: owner opens the page; decide on the eyelid opening; optional Inicial C seam fix. Tracker PART-1 stays open until the owner marks it Passed. Note the shared scratchpad: use `build/verify/run-suites.sh` in the worktree, not `/tmp/.../scratchpad/suites.sh`.
