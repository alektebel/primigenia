# SP-1 result (stage 1: Rondo, Zanco, Espinodo, Garfio)

Branch `art/species-variety-1` (worktree `cpore-wt/species-1`), from main 3cd235cd. **Not merged.** Look only: no change under `core/`, `locomotion/`, `actions/`, `stage_setup.gd`, `island.gd`, `parts.json`, no new part id. Garfio **stayed** (one body iteration needed, see below).

## Handoff
- Done: four bodies, `SPECIES_LOOK` entries, a look-only beak-fit rule for Zanco, silhouette lineup, turntables, walk and run clips, game-distance stills, review page, mesh-hash keys, suites.
- Review page: `build/parts-review/especies-nuevas/index.html` (every `src`/`data-src` checked to exist by `tools/media/sp1_page.py`). Local only (build/ is not committed); stills are committed in `docs/evidence/species/sp1/`.
- Not done: merge main into the branch (main moved two commits, docs only: `git diff 3cd235cd claude/v0.1-restore` is STATUS.md and a species-serpent brief). No tracker row added (owner clicks; tracker test SP-1 text is in the brief).
- Engine: no scons run. `godot/bin` was copied from `cpore-wt/mouth-teeth` (its `core/` is identical to main). Worktree `cpore-wt/species-1-base` (detached at 3cd235cd, has a copy of `godot/bin`) is the "before" renderer: remove with `git worktree remove --force ../species-1-base`.
- Tools: `godot/creature/tools/{silhouette_lineup,sp1_views,sp1_valley,sp1_walk,garfio_profile_diff}.gd`, `tools/media/{sp1_lineup,sp1_media,sp1_page}.py`.

## What changed per species (genomes in `godot/game/data/`)
- **Rondo** "humming boulder": 8 nodes, barrel 1.62 long x 1.48 tall (unscaled), head half sunk (last nodes r .36/.27, no neck), `romo` kept, eyes high on the head, tiny ears (.18), no crest, two thick stump `pata` pairs (w .14, f.y -.34), countershading `cs` .8 and cream `cC`. Scale 0.8 kept; footprint 1.3 m.
- **Zanco** "stilt with a periscope neck": 9 nodes, egg body at y 2.0 and a near-vertical neck to a 2.85 m head top (after scale .75), ONE `zanca` pair at t .5 (biped: the rig walked and ran it as a biped, see the clips), `pico` kept, stalk eyes `tallo` size .6, `aleta` tail fan size .5 at t .04, ears removed. **Beak (owner feedback):** new look-only rule `PartProportions.beak_hr` (base half-height <= .8 x the head's ring radius, length <= 1.25 head diameters), switched on only by `SPECIES_LOOK["Zanco"]["pico"]["fit"]`; the old beak was a cone twice the head's length with its base wider than the head. First I sank the root behind the tip, but its rear then poked out under the chin; the root now starts at the head surface (`z0 .05`) and the lower jaw is smaller. Before/after: `docs/evidence/species/sp1/zanco-pico-antes-despues.jpg`. It is NOT global because `pico` is also on the starter `b_runner`, `hatchling` and `flyer` and on seed Zancuda: a global rule would move their mesh hashes. Making it default is an owner call (re-record those keys).
- **Espinodo** "spiny doormat": 7 nodes, flatter (y .38-.45, r up to .43), legs sprawled (`f` (.55, -.40)), `jaw_nipper` size .6 at the head tip with `SPECIES_LOOK["Espinodo"]["jaw_nipper"].scale` 1.6 (instead of `fauces`), two short brow horns, quills as a fringe: 4 pairs at t .25/.38/.5/.62 (ang ~1.0, len .7-.8) plus 2 on the spine = 6 `pua` entries (were 8), `tail_hammer` kept. Unscaled rest height > .5 (test_creature passes). Drawn at 0.7/1.0/1.4: all three in the lineup and the raid still.
- **Garfio** "hunchbacked bone-cracker": 7 nodes, shoulders node y 1.28 (r .34) over a rump at .93 (r .26), long front legs (f.y -1.08) and shorter hind legs (-.88), head forward and low, `fauces` kept, `arm_grasper` removed, `tail_spike` size .35, `cuerno` kept, mane = 4 small `cresta` (size .3) and `SPECIES_LOOK` cresta scale 2.1 -> 0.8 (a ridge of short bristles instead of a fan). `web/stage/species/garfio.json` copied byte-equal (`cmp` ok).
  - **Why the slope is shallow:** the first drafts had a tail root at y .55-.78. `make godot-actions-test` then failed (4 then 2 checks: "no chain joint under the ground", tail bones `spine_06/07` dipping to -0.08..-0.16 m during bite and charge). Raising the tail root to .93 fixed it (555/0). So the actions test limits how far the rump can drop. The SAFE rule itself (radius 50, 2 `pata`, no sprawl, no plates) did not block anything; the 1.0 m body length did (so Garfio gained height, not length).
- Acechalunas, Babosa, Brújula, Corona, Merodeador untouched.

## Garfio profile, before and after (`Profile.from_studio` + `garfio-combat.json`, `creature/tools/garfio_profile_diff.gd`): EQUAL key by key
```
before: {"charge":0.0,"fire":0,"grip_deg":51.5999984741211,"grip_legs":4,"grip_traits":0,"guard":0,"hp":90.0,"mouth":2.0,"radius_cm":50,"speed":5.5,"spit":2.0,"stamina":20.0,"tail":2.0}
after:  {"charge":0.0,"fire":0,"grip_deg":51.5999984741211,"grip_legs":4,"grip_traits":0,"guard":0,"hp":90.0,"mouth":2.0,"radius_cm":50,"speed":5.5,"spit":2.0,"stamina":20.0,"tail":2.0}
```

## Mesh-hash fixture (`creature/tests/fixtures/bilateral_mesh_hashes.json`), only the four keys
| key | old | new |
|---|---|---|
| species:rondo | ffce9dfc8a92a74e7abe7e8cda655d9332d72c281418bf1bf586cd232cfb14b5 | 460a30e84f652cf30eadc8c61109a43e7743fb54606c4cca35fbe27d496b6dca |
| species:zanco | 925392da04d409cdd57aaa82a02b71484c2bfc06332620df8bfc73ebbec6a17a | 8904bb4cf85fc3114305207d22592421fe564eb96219a06e4d2ad44430eb97af |
| species:espinodo | 2e43d8ebcf2733e135bf569462be01541f3546384f6f4f850120ab528b681280 | 34040bc0a3ba223a6e19d1c218b0610c050323724e88de876e74457eaff6bfda |
| species:garfio | 47433587d3e7f6514cbfe7ba9bde301f3653c956ec52180e045063b173242c88 | 9197b22ea925b42fadc4ccd464d0470b84e0280fd207e6139df1b8aa3fb16fc6 |
The other six keys are byte-identical. `seed:Babosa` and `seed:Zancuda` already FAIL on main's tip (`test_radial.gd`: 2 failures, same on `cpore-wt/species-1-base`): their fixture values are stale from the parts merge; not touched.

## Suites (this branch, final bodies; logs in `build/sp1-suites/`)
Exit codes are of `make -o godot <target>` (the engine .so is the copied one; C core built by make). Each "checks, failures" line from the log.
| target | exit | result |
|---|---|---|
| `godot-first-quest-e2e` (two runs) | 0 | 27 checks, 0 failures; **tick 7398, hash 842cb0e89089d1c4 both runs**, replay equal |
| `godot-actions-test` | 0 | 555 checks, 0 failures (after the Garfio tail fix; before it: 4 failures, see Garfio) |
| `godot-play-test` | 0 | 251 checks, 0 failures (one earlier run showed 11 failures while other agents ran the game at the same time; alone and on main it is 251/0; main on `species-1-base`: 251/0) |
| `godot-test` | 0 | M0 tests: 4848 checks, 0 failures (after copying garfio.json byte-equal; the first run had that 1 failure) |
| `godot-studio-test` | 2 | editor pass 300/0, spine chain 54000/0, **picking order 22 checks, 4 failures**: the same 4 ("zoom 4: 10 px from an eye's centre") fail on main (`species-1-base`), not mine |
| `godot-creature-test` | 2 | creature 1600/0, realism 64/0, **radial 286 checks, 2 failures**: `seed:Babosa`, `seed:Zancuda` mesh fixture; same 2 on main, not mine; my four species keys pass |
| `godot-alpha-release-test` | 0 | 32 checks, 0 failures |
| `godot-first-loop-e2e` | stopped | seed 1 friend_first: 79/0, hash 216b5a005d5a84f4 (main: identical); seed 1 nest_first: 65 checks, 3 failures, hash 4e5363124a3a525a (main: identical hash and the same 3 failures: FL5 pacing/mound); seed 7 friend_first still running after 24 min in both main and this branch (main's too), so I stopped the run: **seeds 7 and 42 not measured** |
| `godot-first-loop-valley-check` | 0 | M0 tests (test_first_loop): 388 checks, 0 failures |
| `make proof` | 0 | PROOF OK |
(`make godot-first-loop-valley-check` rewrites tracked `docs/evidence/first-loop/fl6a-map-*.jpg` and `scenarios/creature/after_first_loop.json`: I reverted them with `git checkout`.)

## What I did not verify
- Colour and gloss only under software GL; nothing on a GPU or in the owner's window.
- The valley stills are the preview stage (flat grass, 11.8 m camera), not the greybox terrain with flora; the real first loop was only run headless (hashes).
- Walk clips use the zoo's flat course with the real rig and the host scaled by the species scale; no slopes (a biped Zanco on slopes: unchecked), no fight, no raid at 1.4 in a fight.
- Page not opened in a browser (links and media files checked by script, clips play with ffprobe).
- Zanco's walk is short-stepped; Rondo's thighs show as flat plates under the belly in the walk; Garfio walks as a crouched long-legged beast. No motion code was touched.
- Species not in the first loop (Acechalunas, Babosa...) unchanged by design.
