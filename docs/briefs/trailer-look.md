# Trailer look: the downloaded trees, the cliff, the approved giant

Pillar 5 (the look) and 4 (exploration pulls), `docs/VISION.md`. Tracker: AL-20, D-49 (the trailer). Plan of record: `docs/plans/trailer.md` on main; this file only holds the look test for its third storyboard.

Owner, 2026-12-25, to the cinematics agent, exact words:
- "make sure to make trailer epic. this is the old story board still, giants face is not the current and you have not updated trees or art to suit the ones we have downloaded"
- "yes" (to going on with it)
- ""Peak, cliff, mountain, rock" (https://skfb.ly/pPoE8) by Metazeon is licensed under Creative Commons Attribution [...] see other rocks and art Ive just downloaded, incase we can get inspiered from it or use it"

## What this branch has
- `godot/game/tests/trailer_boards.gd` + `trailer_boards.json`: stills of the real valley dressed in the downloads, read from outside the repo at run time. Nothing is imported or shipped, no play code changes.
- The page is built by `~/Desarrollo/cpore-refs/trailer/make_board3.py <out dir>` (it reuses the page of `make_board2.py`).

Page: http://127.0.0.1:8765/cinematics/build/trailer-3/index.html (local, not published). Sheet: `docs/evidence/cinematics/trailer-3.jpg`.

The bare "yes" of 01:57 on 25 December no longer needs asking about: the organ rules and the scenery were answered later that day (A275).

Sound, music and the changed cut: `docs/briefs/trailer-animatic-result.md`, which also has the present list of what is rough.

## The downloads (licence read from inside each file, `asset.extras` of the .glb)

| File | Author | Licence | Triangles | Use |
|---|---|---|---|---|
| low_poly_big_old_tree_3d_model_free | iGauravRajput | CC BY 4.0 | 31,532 | The orange landmark tree: the song, the fight, the new bodies |
| big_banyan_tree_3d_model_free | iGauravRajput | CC BY 4.0 | 261,687 | The tree over the nest. Too heavy for play as it is |
| tree_low_poly_lowpoly (two trees) | 00amza | CC BY 4.0 | 816 and 813 | The leafy forest |
| gravel_rally_tree_pack_27_trees_3_seasons | deni_spa | CC BY 4.0 | 1,900 to 24,000 a tree | The pines, hazel and bushes. Its colour is in the points (COLOR_0) with alpha 0, and drawn as instances those points came out wrong: the stills use the mean colour of each part |
| peak_cliff_mountain_rock | Metazeon | CC BY 4.0 | 991,160 | The crag beyond the pass, over the plain stone needle. Needs reducing for play |
| free_pack_-_stylized_grass | PolyOne Studio | CC BY 4.0 | 182 for nine tufts | Not used yet; the owner approved the present grass (A189) |
| desert_rocks (WeSVa), river_rocks (eb78), low_poly_rock_pack (assetfactory) | see left | Sketchfab Standard | 180,000 / 10,244 / 38,920 | **Not used.** Not in the accepted licences (CC0, public domain, CC BY): needs the owner's decision (D-43). Shapes to look at only |
| lowpoly_rocks_-_free_download | Loïc Norgeot | CC BY 4.0 | 12,599 for the set | The rocks to use instead |

## To put them in the game (not done here; needs a task of its own)
1. The owner's yes that the game's trees change: given 2026-12-25 (A275).
2. Import with levels of detail. The painted trees use three; these files have one.
3. Collisions, the leaf fade in front of the camera and the wind live in `paint_foliage.gdshader`; the new trees have none of the three.
4. A frame-time check on the owner's machine by the owner's usual test.
5. Credit lines for each CC BY author used.
