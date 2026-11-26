# Brief FL1: starter body, two nests in view, bite only (tracker test FL1; plan `docs/plans/first-loop.md` §2–3, §6)

**Critical C: no** (GDScript placement, data, one call to an existing C API). Builder: Sonnet 5.5. Worktree `/home/diego/Desarrollo/cpore-wt/first-loop-1`, branch `game/first-loop-1`, from main `claude/v0.1-restore`. Playable by the owner on its own.

## Tracker test FL1 (add to the tracker at merge)
- **How:** new game on Star massif, seeds 1, 7 and 42. Look around from the nest, walk to each nest, bite a raider, befriend a grazer with today's skills.
- **Pass if:** the bottom bar shows **one** attack (bite); the body has 4 legs and a mouth; from the nest both nest mounds are visible without moving the camera far; each is 60–90 m away and sits lower than its surroundings; raiders fight you when you enter their nest, grazers flee only if you run.

## Steps (tests first; one commit each)
1. **Starter genome** `godot/game/data/starters/e_first.json` (schema `cpore.creature/4`): body like `b_runner` in size (keep its radius ±10% so A39 speeds hold), 2 `pata` entries (mirrored pairs = 4 legs), `fauces` mouth, `ojo` eyes, no `zanca` (pounce), no `pico` (peck), no `oreja`/`cresta` needed. `game.gd`: `STARTER := "e_first"` and add it to `STARTER_FILES`.
   *Test first* (`godot/game/tests/test_first_loop.gd`, in `make godot-test`): the profile from `Profile.from_studio` + `CporeWorld` gives `loadout.known == 1 << CB_BITE` (bite only) and exactly 4 legs; fails before the file exists.
2. **The mouth in the shop:** on a new game call `CporeWorld.apply_legacy(-1, "fauces")` (binds `cp_stage_legacy_apply`, `cpore_world.cpp:455`) so the editor shows the jaws as owned (today's starters are pico/pata/ojo). Test: `state.parts.discovered` has `fauces` owned at level 1. Do not change `cp_stage_parts_reset` (that would move the parts hash).
3. **Setting** `Game.settings.first_loop` (default true for new games; profiles saved before keep false). Tests and e2e that need the old valley set it false; `first_quest_e2e.gd` sets it false.
4. **Nest sites** in `stage_setup.gd`: `find_nest_site(data, nest, taken, probe)` returns a point 60–90 m from the player nest where (a) the centre is ≥ 1.5 m below the mean ground of 16 samples on its 25–35 m ring, (b) a marker top 2.5 m above ground is visible from the nest eye 1.5 m up (extend `in_sight` with a tip height argument), (c) the straight line is dry and gentle and the probe can walk it (as `find_spot`), (d) `shore_ok`. Grazer site first, raider site ≥ 100° around the nest from it and ≥ 80 m from it. Fallback ring 50–110 m; print `first_loop sites seed=N grazer=(x,z,d,depth) raider=(…) fallback=0|1`.
   *Test first:* on seeds 1/7/42 both sites exist, satisfy (a)–(d), and the fallback is used on at most one seed (report which).
5. **Spawns** (only when `first_loop`): Garfio stays entity 1 but its home moves to ≥ 150 m (reuse `find_home` with a distance argument); the Rondo herd (4: one tagged leader, the nearest to the centre) spawns at the grazer site; the Espinodo group spawns at the raider site as 2 scouts (hp 45, radius ×0.7), 2 guards (hp 100), 1 big (hp 160, radius ×1.4), profiles scaled from `CporeWorld.species()` in GDScript; Zanco unchanged; roster stays ≤ `CP_STAGE_ROSTER_CAP` (24), test it. All numbers are starting values tuned in FL3.
6. **Nest markers** (visual only, `godot/game/island/`): a 2.5 m mound at each site, grazer = reed ring, raider = bone and spine pile, from existing prop meshes (no new art); minimap icon for each.
7. **E2E skeleton** `godot/game/tests/first_loop_e2e.gd` (plan §6), `make godot-first-loop-e2e`: boots like `first_quest_e2e.gd`, prints the per-run line, and checks the rows that exist now: both markers project inside the 1280×720 spawn view (`sight=0`); a first fight starts when the bot walks into the raider site (`fight` tick printed, no band yet); a grazer bonds with today's skill/gift rules within 12000 ticks. Seeds 1/7/42, replay gives the same hash.

## Gates
`make test`, `make godot-test`, `make godot-play-test`, e2e first quest (with `first_loop=false`) and first loop on 1/7/42, routes unchanged. Snapshot, events, `CP_STAGE_VERSION`: unchanged (no C edits). Godot runs: `timeout`, `nice -n 10`, `--headless` or `xvfb-run -a` with `LIBGL_ALWAYS_SOFTWARE=1 --rendering-driver opengl3`, always `--audio-driver Dummy`; kill only pids you started.

## Evidence
`docs/evidence/first-loop/fl1-seed{1,7,42}.jpg`: spawn view with both mounds, plus a top map with the rings and sites. Numbers table in the commit message. Commit WIP before stopping.
