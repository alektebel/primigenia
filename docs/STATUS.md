# Status

Updated 2026-11-27. Session: WL-B1 implementation in `lab/biome-look-1`; prior project handoffs retained below. Rewritten at session end. **Resume rule:** the owner's weekly Claude quota instruction below remains in effect.

## WL-B1 handoff — implemented, rendered checks blocked, NOT owner-passed

`lab/biome-look-1`, this worktree, brief `docs/briefs/biome-look-1.md`. New `bl_play.tscn` in the forest lab: real Star mesa/canyon crops,
budgeted bicubic/droplet/thermal refinement, portable strata/varnish/undercut material, talus/washes, streamed arid/tundra props, warm RTX/light
tiers, six presets and F3. Real 4 km coarse context surrounds each detailed crop. Reuses offline CC0 atlas/forest assets; later 2K IDs recorded.
The brief used design coordinates: apply frozen desc scale 1.56 to crop centres; export 1048 m source with interpolation halo for final 1024 m maps.

Evidence and resume commands: `docs/evidence/biome-look/mesa-1/README.md`. Shape checks pass on 2,101,250 samples: maximum canyon/mesa steep
delta 4.088509/9.863831 m; walkable <=0.4 m, water <=0.06 m. C ASan/UBSan clean and O1/O2 map output identical; script checks + all seven
headless camera/scatter/context checks pass. Four CPU shape diagnostic JPGs opened and inspected. No game/core/add-on source edits, no ids or snapshots changed.

**Remaining:** sandbox denies Xvfb sockets (`Cannot establish any listening sockets`), so no Godot stills, visual correction, same-position P0
comparison, GL tiling/dolly/frame ratio, draw-call/texture-MB readings or RTX judgement. `tools/forest_real/capture_biome.sh` prepares baseline,
seven stills, light tier, unrefined views and 90 dolly frames on a host with Xvfb. Procedural Split Spire proxy needs owner judgement; it is a
named desc mark with no authoritative mesh. Work is uncommitted as explicitly requested (Codex fallback). Claude/Sonnet must commit WIP,
merge current main (20 main-only commits at handoff), and rerun before review; no tracker Passed or merge approval inferred.
Owner: `godot --path godot/labs/forest_real --rendering-method forward_plus --resolution 1920x1080 res://bl_play.tscn`.


## FL1 handoff — implementation present, NOT owner-passed

`game/first-loop-1`, brief `docs/briefs/first-loop-1.md`, tracker **FL1**. Steps 0–7 implemented tests first: greybox + loader/look, four-legged bite-only starter, jaws ownership, loop/save compatibility, geometric nest search, bounded roster, visual markers/icons, real-verb e2e with input replay. Detailed numbers/files/limits: `docs/evidence/first-loop/README.md`; maps + `fl1-metrics.json` alongside it. Both sites 75m on seeds 1/7/42, no fallback; friend/fight ticks 954/1885, 706/1344, 888/1797. Star finds no qualifying pair (report only; FL5).

Checks: full M0 2621/0, final focused FL1 147/0, play 247/0, devtools 1798/0, old first-quest e2e 31/0 on each seed, island-pack-check passed. First-loop make e2e 18/0 per seed with matching replay hashes. Native routes finished 294/294, 293/294, 294/294 on seeds 1/7/42; the documented seed-7 shard-2 return failure reproduces. Standard `make test` is blocked by sandbox rejection of its 32-bit senses executable; native senses/climate pass.

**Remaining:** (1) Xvfb cannot bind its display sockets here: spawn JPGs/actual visual verification and owner playtest remain; only CPU top maps exist. (2) C timid flight ignores walk/run, so “grazers flee only if running” is unmet under the explicit no-C scope; needs critical-C follow-up. (3) Step 0 commit `f82a0066` succeeded with Codex trailer; subsequent Git index writes report read-only. Steps 1–7 and placement refinements are uncommitted by the authorized fallback. Claude/Sonnet must commit WIP, merge current main (advanced beyond the branch base, including pack-defend), resolve conflicts and rerun gates before review. No push/stash/install; no C edit, id allocation, snapshot bump or re-recorded scenarios. Branch still uses snapshot 16, main 17; next ids below reflect main. No tracker Passed or merge approval inferred.

## Focus now (owner, 2026-11-25): the Star massif playtest feedback
**Start here:** `docs/feedback/2026-11-25-star-massif-playtest.md` (24 notes, grouped). Order: P1 rendering bugs (torn mountain sheets at night, ground vanishing when looking up) → P2 controls (selecting must not stop movement, run to attack, pack defends) → P3 debug switches (infinite stamina, ×2/×5 speed) → P4 creature look/anim → P5 grilling (befriend own species with 3 slots, camera freedom, trap burrowers).
Island realism continues in parallel (`docs/plans/island-realism.md`): M3 in flight, then H2/H3, T1 (after the forest pick), G, R.

## Main: `claude/v0.1-restore` (ac5801e6 + docs)
Merged 2026-11-24/25:
- **Island:** P0 path sheet, F0, F1 (terrain v5), F2 phone editor, F4 freeze (A101: Star massif as it is), **B1: the game island is Star massif** (nest on the dry lakeshore, star nav/routes/first-quest/secrets; layout-0 variants retired; scenarios re-recorded).
- **Climate:** M0–M2 (Smith–Barstad, WASM, region gates), M4 (flora and grass follow biome/veg).
- **Sky:** H0 spike, H1 Hillaire LUTs on CPU.
- **Labs:** forest lab (L1, 4 structures), signature redo (mantis one-hit armour break, death roll v3), plus earlier labs.
- **Lore:** autoloop-2 cleanup; council fixes on lore-exo.

`godot/bin` rebuilt after B1 (rc 0); `make godot-play-test` on main 247/0. B1 gates: make test rc 0, godot-test 2285/0, devtools 1387/0, actions 473/0, soak 32/0, routes 294/294, e2e 31/0 on seeds 1/7/42.

## HANDOFF 2026-11-25: stopped 19:40 at the 5-hour limit, resumed after 19:50 (the four mid-work branches below have agents again)
Owner said 32 % of the weekly quota around 17:00 (later he lifted the 3-agent limit: "span more agents as needed"). Main = local `claude/v0.1-restore`, not pushed; last full test run on 868ef0da (all suites green, make test not re-run). Decisions: DESIGN A103-A119.
**Finished, waiting for the owner's merge OK:** `ui/start-planet` efe0eb54 (start screen + planet round 6; texture memory 52 MB over the 40 MB budget; needs `godot --import`), `ui/stats-tile` 9243b537, `sky/h2` f745b904 (real sky as an F10 option, painted default), `plan/diet-energy` a06b8d9e (18 questions), `lab/artillery` 7e4e20d6 (study, do not merge), `ui/planet-5` a5161822 (already inside ui/start-planet).
**Stopped mid-work (WIP committed, untested; restart fresh agents from the brief on the branch):** `climate/m3-sim` (docs/briefs/m3-steering.md; its "steering result" commit is the last finished step, the report was never received), `anim/slope-leg` (slope-posture-2.md + items 7-9: more bodies, steep clips, slipping; the scorecard knee-guard workaround must be gone), `anim/hatch` (hatch-anim-3.md), `art/body-parts` (body-parts-3.md; round 2 fe2dfc32 is accepted for knees).
**Open questions to the owner (recommended yes):** merge start screen; merge stats tile; thin Industry/Space roads and lower that grey-test light limit; energy design 18 defaults; night sky 12 defaults + look lab; real sky as an option; artillery picks (2B over-head or tongs, octopus rolling or salvo) and the build plan. After playing: leaf fade (70bc78), dig A/B/C (af08ef).
**Then:** A108 friends as real fighters (design A in docs/briefs/pack-defend.md, branch sim/pack-defend, after M3); council restart with Codex (quota resets 23:13, owner said yes; not scheduled); underwater lab after the sky; labs list below. Owner pages: start screen LgKYGqVh9NdCtTpkab2PWz, planet rounds 4egMNjo4YmD1qw8vr6C9Tk, artillery 1KuRdmjsCouVM6LWB2t4nz, slope poses A54rkTYB3fiC5Jr96Kw4nv, sky A48os7PtqLQvCpqyqsLgSh (claude.ai/artifact/<id>).

## Waiting on the owner
- Nest-valley lake: keep (recommended) or drain.
- Council restart with Codex.
- A100 torn in two: 6 questions (jaws only; 2+ grippers and HP < ⅓; instant death; documentary gore; pack can do it; warning cue).
- Out-of-combat HP regen. Night sky's 12 questions. Lab stars on the phone page (https://claude.ai/artifact/XNaa8QYk3TqHHSwZdwk5XE): forest structure A–D, death roll v3, engulf, ice, oil, duel.
- The game ran on the AMD iGPU (`failed to load driver: nvidia-drm`); `sudo systemctl enable --now nvidia-powerd`, then fps on the RTX.

## Known issues
- See P1 of the playtest file (B1 suspected; causes are untested guesses, 4 of 24 screenshots opened).
- Loop score on Star massif fails: species by 30 min (4–5 < 8), fights per kill seed 42 (3), Garfio win rate (unmeasured). For R.
- B1 risks: far GO into the cave refused (7.8 m nav cells); 2-legged bodies can't use the three passes; uncached gen ~10.5 s (W13 limit); lake water-quad shows a pale rectangle; first cave ~370 m from the nest.
- `make terrain-test` → `terrain-metrics` seed 31337 (Rb 6.0036 > 5.5), stale pin; recommend widening.

## After M3 (owner 2026-11-25)
Measure creature meshes crossing ground, rocks and trunks on Star massif: worst depth by body part (max, not p95), random bodies, slopes, turns, attacks; list the wanted overlaps (bites, grabs, digging, wading). Measurement only; the fix (a last correction after animation) is decided from it.

## Labs queued after P4 (owner 2026-11-25, one at a time)
1. Start page planet (`docs/briefs/start-page.md`; browser demo first). 2. **H2 real sky** (Rayleigh + Mie + ozone from the H1 LUTs into `sky.gdshader`), after M3, before the clouds (owner 2026-11-25). 2b. **Layered forest lab** (A121, after M3). 3. **Underwater lab** (owner 2026-11-25): one seabed at three depths (reef, kelp, trench), against Noniv/abyssal-garden (MIT); audit the `art-underwater` branch (71 uncommitted files) first; own plants and animals; then the real seabed, then swimming. 4. Cloud lab V0 from ZyFou/ProceduralTerrains (MIT): three looks, one after the Liam Tart shot. 5. Fire lab: flamethrower as today / CC0 flipbook / Blender bake. 6. Dune lab: 400 x 400 m, three sand amounts, own code from Kroy-Sauermann-Herrmann. Sources: `docs/RESOURCES.md`.

## Design queue (one study at a time, A60)
**start page: planet in six epochs, galaxy opening (`docs/briefs/start-page.md`, owner 2026-11-25; plan awaits confirmation)** · rolling (A90) → v1 giant (A88) → lasing crystal (A87) → three-worlds feel lab (A93) → torn-in-two study (A100) → trap burrowers (note 396323) → living artillery (A104, lab in flight) → commanded swarm (A105, grilling first) → end-of-stage recap with a 16-type creature personality (owner idea 2026-11-25, playtest file P5). DESIGN entries: up to A152.

## Background jobs (die on shutdown)
- Agent logs: `/home/diego/Desarrollo/cpore-wt/_agent/`. Owner's game log: `/tmp/claude-1000/owner-game.log`.

## Session gotchas
- Phone page: its local build dir (scratchpad `labpicks`) is GONE. Rebuild from the published artifact (Artifact read + files listing); lab copies carry an injected script writing localStorage `pick_<lab>`; forest `.bin/.glb` are served as base64 `.txt` via `window.__b64fetch`.
- `agents.sh restart lore` restarts autoloop2, not lore-exo; don't use `--retry-failed` (it re-runs primigenia).
- M3's WIP commit 6ac83bee was made after its agent was stopped: untested, no gate results exist. Agent brief: plan §4.3/§4.5 M3, gates as B1.
- In-game notes live only in git-ignored `feedback/notes/` (text is copied into the playtest file).
- ~26 older worktrees have uncommitted files; not audited. Don't remove any without looking.

## A108 friends as fighters (`sim/pack-defend`, 2026-11-25, finished, waiting for the owner's merge OK)
Pack of up to 3 bonded companions that follow and fight (docs/briefs/friends-fight.md, steps 1-7, one commit each). Snapshot 17, events 32 and 33, `core/src/stage_pack.c`, fight code in `stage_world.c`, `cp_combat_add/remove` in `combat.c`. Tests: `make pack-test` (in `make test`). Numbers and gates are in the agent's final report; the 9 creature scenarios were re-saved only because the layout fingerprint changed (none has a bonded creature). 2026-11-26: main merged in; join reaction delay (32 + hash 0..23 fight ticks, no rng, no snapshot field) tunes one equal friend 100 % -> 77.5 % (alone 47.5 %, idle player + friend 21 %, 200 seeds); all gates green incl. 5-min soak and e2e 1/7/42; debug flag JOIN_NOW=16 for tests. Merged 2026-11-26 (13b0281f).

## Next free ids
- C events: next free **34** (32 FRIEND_JOINED, 33 FRIEND_LEFT on main since 13b0281f). Snapshot: **17** on main, next **18** (reserved for first-loop FL2, event 34 nest, 35 raid, 36 beat). Terrain version: 5. `CP_STAGE_VERSION`: 4.

## Session end 2026-11-25 ~00:00 (usage limit)
- Main: M3, body parts, hatch merged. DESIGN up to A151.
- Resumed 2026-11-26 (A153): throw-test (+aim arc), fly-click, pack-defend soak+tune (75%). Queued next as slots free: fight-ring, artillery round 7, ground-cards, slope-leg report, water fix (plan/water defaults approved).
- Merged 2026-11-26 (827ff1ac): free camera, attack bar, launch maths, senses S0 via integ/play-1125. make test rc only from known routes seed 7 (293/294); e2e 1/7/42 pass and replay.
- Done, needs owner OK: sim/pack-defend (A108; soak unfinished), plan/water (11 defaults), world/river-test, plan/senses merged to docs.
- Queued: water fix, pond, charge sprint, 1.8 m/s walk, recruits, creator body move + joint wheel, jump direction (A151), new nest per evolution (A145/A146), voice lab picks (AU-VOICE).
- Owner game: running from throw-test worktree (pid in cpore-wt/_agent/owner-game.pid).
