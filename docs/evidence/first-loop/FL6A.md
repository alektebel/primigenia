# FL6a implementation report — awaiting owner playtest

2026-11-26, `game/first-loop-6a`, brief `docs/briefs/first-loop-6a.md`, tracker FL6a. Implementation is present; the owner has not marked the tracker Passed. No merge or push.

## Steps

1. **Description and pack:** v1 closes the 210 m ring, cuts the northern slot and its valley approach, adds the ledge, RANGE goat-path spine and four named marks. Both old drains turn inside the valley and leave through the pass before continuing to the sea. `make island-pack-check` verifies both greybox and the unchanged frozen Star massif.
2. **Generated checks:** `test_first_loop_valley.gd` runs seeds 1/7/42 against the C simulation height grid. It checks the inner face, full-gradient walk flood, closure when the slot is sealed, C-probe routes in both directions, the goat path including its connection to the nest and ledge lip, guard/needle sight, and needle occlusion around the inner foot. FL1 still checks both 60–90 m sites without fallback; its Garfio check now also requires <=175 m.
3. **Visuals:** `valley_props.gd` reuses the existing prop mesher for a 5 m quadruped stand-in, eight loose boulder props, and a dark terrain-conforming 3.5 m sinkhole disc with a stone rim. These are visual-only nodes, without collision, C entities or gameplay. If natural placement leaves no Sweet Straw within 30 m, the greybox adds one existing Sweet Straw prop at 20 m; this preserves FL1 after seed 7 moved its nearest natural patch to 37.89 m. It adds no FL4 pickup. Marks are read directly from the validated shipped ISL1 blob by `greybox_landmarks.gd`; no duplicate authored map.
4. **E2E:** the existing real-verb first-loop bot additionally requires the stand-in's 5 m tip inside the 1280×720 spawn view (`giant_sight=0`). It continues to replay every recorded player input to an identical C hash. Spawn/overview captures now have FL6a filenames so they cannot overwrite FL1 evidence.

## Starting values tuned by the FL6a checks

The native RING includes fixed angular noise and channels include fixed centre-line wobble even with `warp_m=0`. ISL1 design scale is therefore **0.1**, with feature/mark coordinates rescaled to preserve world metres (RING/nest/island sizes are already world units; `core/include/cpore/island.h`). Forty overlapping existing PLATEAU buttresses reinforce the native ring and its crest shelf. The slot floor is **12 m wide**, tuned from the brief's 8 m because the 3.125 m grid and full gradient stencil blocked the narrower seed-7 route. Guard-to-out is 76.2 m, with a longer valley approach and an exterior drain. Its 32 m floor descends gently to the exterior, below the 39 m home and 35 m nest hollows, so closing the ring does not flood the nests. The crest is approximately 85 m over a roughly 45 m valley shelf (the planned 40 m rise).

A short additional CHANNEL connects the guard floor directly to the sinkhole: a review check caught the original mark above FL6's +4 m giant height leash. The final check requires both the leash and a straight C-probe lure route, so the future natural pit is usable.

The ledge's PLATEAU apron supports the **56.3 m** goat-path spine. Its cliff feather is 36 m; generated grade is checked, not inferred from authored point heights. The actual summit is used for needle sight because the cone's authored centre can lie on a grid flank and self-occlude. Its 200 m authored cone height is attenuated by the existing coast shaping to the measured summit. Guard `(5,-174)`, out `(0,-250)`, lip `(11,-174)`, sinkhole `(13,-149)` are world metres. The guard is at the foot of the ledge, 6 m horizontally from the lip; the sinkhole is 25 m inside and about 8.7 m off the nest-to-guard line. All these are starting values checked by FL6a, pending owner confirmation; no DESIGN decision is changed.

## Only way out is the pass

3.125 m walk grid, eight neighbours, each edge sampled at <=0.5 m with the C 0.5 m full-gradient stencil and the starter's 51.6° holding ceiling, plus `CporeWorld.can_walk` for water/segment checks. The flood begins at the actual home nest `(0,0)`. Exterior means radius >245 m; exterior cells are terminal, so outside ground cannot feed back onto the ridge. The sealed comparison blocks the slot at z=-210 m, |x|<20 m, in both directions. Ring crossings are printed at radius 210 m. Inner faces are sampled every degree at 1 m radial intervals; the table gives the minimum of each bearing's steepest inner-face segment, excluding the slot.

| Seed | Exterior cells open / sealed | Ring crossings x,z (m) | Min sampled inner face | Ledge above guard | Max goat grade | Needle hidden at inner foot |
|---|---|---|---|---|---|---|
| 1 | 3 / **0** | (-3.125,-212.5), (0,-212.5), (3.125,-212.5) | 77.60° | 19.12 m | 0.234 | 346/360 (96.1%) |
| 7 | 3 / **0** | (-6.25,-212.5), (-3.125,-212.5), (0,-212.5) | 74.39° | 19.96 m | 0.234 | 313/360 (86.9%) |
| 42 | 3 / **0** | (-3.125,-212.5), (0,-212.5), (3.125,-212.5) | 71.86° | 21.17 m | 0.304 | 299/360 (83.1%) |

Both nests are **75 m** away with no fallback on every seed. Garfio remains **160 m**, inside the <=175 m ring foot. Exact positions, unrounded metrics, island/terrain hashes and plot coordinates: `fl6a-metrics.json`. Annotated maps: `fl6a-map-seed1.jpg`, `fl6a-map-seed7.jpg`, `fl6a-map-seed42.jpg` (blue = nest flood; yellow = ring crossing).

Reproduce with `make godot-first-loop-valley-check` (Godot + existing Pillow; the label tool uses `/usr/bin/python3`). In this sandbox the shared godot-cpp is read-only: it was copied to `/tmp/fl6a-godot-cpp` and built with `GODOT_CPP` pointing there. Every Godot invocation used software GL, Dummy audio, headless or Xvfb, nice and timeout. No installs or other Godot processes touched.

## Gates and hashes

- **Final focused FL1 + FL6a: 223 checks, 0 failures.** Includes dry/reachable authored forage and preservation without duplicate patches. The final full M0 `godot-test` run passes **2700/0** on the final data revision. Existing unrelated `test_interp.gd:52` formatting diagnostic and teardown leak warnings remain in the full run.
- **`godot-play-test`: 247/0**, explicitly on Star massif with `first_loop=false`.
- **Final first-loop e2e: 20/0 per seed, 60/0 total**, every initial-snapshot input replay matches its final hash, no debug operations. Both nest markers and the guard silhouette project inside the spawn view. Food distances: 10.35 / 20.00 / 14.15 m.
- **Old first-quest e2e (`first_loop=false`): 31/0 per seed, 93/0 total.** Final tick/hash: seed 1 `4667 / 0c0487e5ca922b1a`; seed 7 `4304 / 2817b71b36f5ef96`; seed 42 `4107 / 734a563b42f53a0b`.
- **`make island-pack-check`: passed**, including Star massif frozen-copy checks. `git diff --check`: passed. No C or Star massif diff; current main is an ancestor of this branch.
- **`make test`: blocked by the sandbox's 32-bit senses executable.** Native/UBSan senses **973122/0** and matching native gcc O0/O2 hashes; climate **98178/0**, launch build/hash and UBSan checks pass. The remaining aggregate (`make -o senses-test test`) completed all other suites; it exits 2 only at the known Star route failure. Star routes: **294/294, 293/294, 294/294** on seeds 1/7/42; every trajectory replays identically. The only route failure is the existing seed-7 **2 legs / 4 m radius, shard-2 → nest** case (stops after 192 ticks), matching the prior handoff. Star terrain fixture hashes are unchanged.

| Seed | Friend tick | Fight tick | Final first-loop replay hash | Terrain hash |
|---|---:|---:|---|---|
| 1 | 840 | 1597 | `26992858144f7c32` | `a3cf584f632226f0` |
| 7 | 778 | 1576 | `e631d54a25b5be19` | `cb2e7fd26e1b8404` |
| 42 | 768 | 1496 | `127b977be25747c7` | `0dbccb25ef7809cc` |

Final packed desc: **4832 bytes**, CRC **def4f6e8**, island hash **5d50c615c489b42f**. These replace FL1's greybox hashes; no expected C golden or snapshot hash is edited. The e2e compares actual replay output rather than pinning these world hashes in code.

When a working display sandbox is available, capture from this worktree:

```sh
LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 180 xvfb-run -a godot \
  --rendering-driver opengl3 --audio-driver Dummy --max-fps 30 \
  --resolution 1280x720 --path godot --script res://game/tests/first_loop_e2e.gd \
  -- seed=1 spawn-only evidence="$PWD/docs/evidence/first-loop"
```

## Files changed

- `data/islands/greybox.island.json`, `godot/game/data/islands/greybox.isl`: v1 source and packed derivative.
- `godot/game/island/greybox_landmarks.gd`, `valley_props.gd` (+ `.uid`): packed metadata and visual stand-ins; `island.gd`: instantiate them for the greybox first loop.
- `tools/island/check-greybox.mjs`, `label-greybox-maps.py`: descriptor acceptance and map labels.
- `godot/game/tests/test_first_loop_valley.gd` (+ `.uid`), `test_first_loop.gd`, `first_loop_e2e.gd`, `run_m0_tests.gd`; `Makefile`: generated checks, FL1 bounds, e2e sight and reproducible valley-check target.
- `docs/evidence/first-loop/fl6a-metrics.json`, three FL6a map JPGs, `fl6a-validation.txt`, this report; `docs/STATUS.md`: handoff.

**Untouched:** all `core/` C/headers, generic terrain generator/packer, Star massif data and frozen copies, snapshot/event/stage versions and scenarios, reference art, owner settings.

## Not done / handoff

- **No commit:** the first `git add` failed because `/home/diego/Desarrollo/cpore/.git/worktrees/first-loop-6a/index.lock` is on a read-only filesystem. Changes remain uncommitted by the owner's explicit fallback. Claude/Sonnet must make the step commits with `Co-Authored-By: Codex <noreply@openai.com>`. Main `claude/v0.1-restore` is already an ancestor of HEAD; no main commits were waiting at the final check.
- **No rendered spawn JPG or visual approval:** Xvfb could not provide an X11 display and the Wayland fallback could not connect. The map JPGs are CPU-generated evidence, not screenshots. Re-run the e2e with `spawn-only evidence=<directory>` under working software Xvfb to capture `fl6a-spawn-seed1.jpg`. Owner must inspect the notch, stand-in, sinkhole and ledge, walk the edge/pass/path and mark FL6a Passed in the tracker before merge.
- **Full `make test` blocked:** the pre-existing gcc `-m32` senses executable is terminated by sandbox seccomp (`Bad system call`, exit 159); native/UBSan senses pass. The remaining aggregate was run with only that unavailable prerequisite excluded; its final result is above. This is not a green full `make test` claim.
- The sinkhole, rocks and giant remain visual-only by scope. FL6 supplies the pit/giant/launch gameplay; no C change was made here.

## Sonnet follow-up (2026-11-26)
Committed in five commits; main was already merged. Rendered under xvfb software GL: `fl6a-spawn-seed{1,7,42}.jpg`, `fl6a-pass-zoom-seed1.jpg` (notch, needle beyond, stand-in at the guard mark), `fl6a-overview-seed{1,7}.jpg`. Re-run gates all green: `make test` rc 0 (routes 294/294, 293/294 known seed 7 shard-2, 294/294), godot-test 2700/0, play 247/0, devtools 1876/0, first-loop e2e 20/0 on 1/7/42 with identical hashes, first-quest e2e 31/0 on 1/7/42, island-pack-check passed.
