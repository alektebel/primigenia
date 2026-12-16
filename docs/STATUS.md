# Status

Updated 2026-12-16. Rewritten at the end of every session; keep it to one page. **Resume rule:** stop at 95 % of the weekly Claude quota (owner 2026-11-28) and resume from this file. Codex (separate subscription) carries work when Claude quota is low; it can't commit, so Claude commits its work.

**Deadline: alpha on Sunday 2026-12-20 (A240). Dated plan: first section of `docs/plans/alpha.md`. `game/pointer-3` (with `sim/first-loop-5`) merged to main 2026-12-16, owner OK. Running: ALPHA-1 `game/alpha-fight`, ALPHA-2 `game/alpha-release`. Finished and waiting: `lab/blobs` 3abb7cbe, `art/fossils` 58cbd3d7 (FOS-1), `tools/movement-label`. Keep agent use low. Sections below that still call first-loop-5 or pointer-3 unmerged are older.**

## Main (`claude/v0.1-restore`)
- DESIGN up to **A231**; register 231 decisions, 795 rules (`python3 tools/decisions/check.py holds|coverage|check`).
- Merged 2026-12-09: bite beat (foe wind-up 600 ms A222, foe bite x1.55 A223, mouth opens then shuts A225), fight eval courses, movement-eval baseline `baseline-f05a9d86`, `ship/first-build` (`make ship`), movement label seed data (59 owner judgements).
- Suites on main: godot-test 4269/0, devtools 4244/0, play test 251/0, gate PASS.
- Main has no goal for the player until `sim/first-loop-5` merges.

## The fight: where the owner is (A226, A228, A231)
The owner played the lab on 2026-12-09/10. The five experiences (A228) were not liked. What followed, in the owner's words: click a foe to attack plus a second attack by clicking somewhere; "use the mouse more"; "the fighting ui feels bad, not dynamic"; after the impact pass "it feels better"; after scenarios "kinda okay now"; after a Pack fight "making an escape should be easier... move with the left click and dash/charge with the right one?".
- **Leading style: `pointer` with impact** (`--blob-lab=x:<scenario>`; scenarios duel, pair, swarm, pack, nest, hunt, ambush, titan, titan_pack, titan_flee; picker on the key left of 1, F12 next). Not the final pick yet.
- Owner's numbers: before impact 1 win of 3, 17–19 hits taken; with impact 4 of 4; Pack lost in 35 s with friends landing 4 hits.
- **Running (Sonnet, `lab/blobs`, brief `docs/briefs/blob-lab-move-dash.md`):** left click moves / attacks the clicked foe, right click dashes (hold charges), two dash charges, short invulnerable start, chase give-up, no body trap; friends that fight with target lines. The session restart stopped it mid part 1; resumed 2026-12-11. **Next: open it for the owner (`x:pack`) when it reports.**
- Owner marks: none ever saved (G/B/Y); feedback comes in chat. Fights log: `~/.local/share/primigenia/blob_lab/fights.jsonl` (first 103 rows are no-input fights; fixed since).

## Finished, not merged (limit: 3)
| Branch | State | Waits for |
|---|---|---|
| `lab/blobs` | lab stages 1–3, experiences, pointer, impact, scenarios, titans (devtools 5980/0, godot-test 4269/0 at e71579ea) | owner's OK to merge; work continues on it |
| `sim/first-loop-5` f185d75f | main merged in twice; quest bar, raid, ping at the mound, song-over-raid test, raiders bite x1.0 (A230). godot-test 4313/0, devtools 4339/0, play 251/0, first quest 27/0, gate PASS. **Six routes 410 checks, 3 failures (pacing under the 600 ms wind-up), 0 deaths**; known `tests/test_routes.c:79` | owner: re-band pacing now or after the fight pick (my advice: after); owner plays the prologue; merge OK |
| `tools/movement-label` 89eb35ae | labelling mode `--label`; owner opened it, no label saved | owner: keys or just closed? |
Older, parked: `sim/first-loop-3` (contained in first-loop-5's line), `look/fix-1128` (owner note 5b1ec7: trees by the water float), `anim/body-first-b1`.

## Next (in order)
1. **Fight picked 2026-12-11 (A232): pointer fight, left click moves or attacks, right click dashes** (owner: "now it looks good"; titans and other scenarios not yet played with this layout).
2. **Build it in the game: `docs/plans/pointer-fight.md`** (opt-in pointer mode, cut from `sim/first-loop-5`). **T1–T6 built 2026-12-11**: `combat/pointer-1` (free movement, kept target, auto-bite, heavy bite; snapshot 25, stage 9), `combat/pointer-2` (dash), `combat/pointer-4` (opening, interrupt, knockback, give-up, soft push, reposition, charging bit), `combat/pointer-6` (friends), all merged into **`game/pointer-3`** (worktree `cpore-wt/pointer-3`: mouse layout, feel, friend lines; pointer-6b done at 628d87f0: friends in the arena, godot-test 4547/0, devtools 4339/0, play 251/0, `make -k test` only the known `test_routes.c:79`, six routes 410 checks / 3 known pacing / 0 deaths, gate quick PASS; result `docs/briefs/pointer-6b-result.md`). No agent running. Opening rule checked: an opening needs a dodged strike, so biting without dashing gives 0–1 openings, dashing out gives 9–10 per 400 ticks. A raid win with foes still alive is the existing rout rule (`CP_FOE_LEFT_ROUT`, last foes flee), not a bug. Tracker rows PF-1/PF-2/PF-3 added 2026-12-12 (status ready). Owner launch: `-- --arena=pointer:F:N` (foes:friends), `--arena=pointer:raid`, or `-- --pointer` for the normal game. **Owner has not played the slice yet** (tracker PF-1/2/3). Then T7: pointer mode on in the prologue, C test bots, new bands, owner go / no-go (17 Dec). Numbers to know: alone vs a raider trio the starter wins 20 % (45 % if it dashes); with two friends 85 % / 95 %.
3. **Bonding (A233): copy first, gift made clear, song waits for the owner's own design (Claude Design), play-fight dropped.** Lab build on `lab/blobs` eb2bf0d2: `--blob-lab=x:loop` (befriend then fight), copy with mouse gestures, gift in three steps, strength pips, loss reason. Owner had it open and has not played it. Not started: copy in the real game. After the alpha (A234–A236): sound organ families (string, wind, percussion), one note per level, pack performances.
4. Alpha must-fix list: `edit_anywhere` off (`game.gd:24`), clear old-save message (`main_menu.gd:516-520`; the package prints "snapshot format is newer or older"), dev keys off in release, feedback link, end card, first-run time, real Windows test.

## Waiting on the owner
- Fight pick; bond pick; merge OKs above; pacing bands.
- Exact alpha day (23 Dec assumed); may owner quotes stay in git (already merged with the label data); rcedit (not approved); itch account and upload go; packaged build sound/controls/save slot.
- A223 x1.55 and A230 raiders x1.0 are starting values the owner has not confirmed. Face-off table still off (Espinodo 96.5 %, mirror 98 %, Garfio 0 %).
- Old open decisions: D-12 arms, D-04 head bob, D-03 Truebones, D-22 extra motion references. Game does not match A211 yet (4-move kit outside first-loop, `primigenia` island, oil gland, Globo's ride).

## Known failures
- `tests/test_routes.c:79` (seed-7 shard), accepted.
- `godot-actions-test`: 555 checks, 2 failures ("Zancuda spit" bone speed, "Garfio charge" chain joint).
- Four creatures have no jaw (arponera, globo, tejedora, trampero); mid wind-up pose rears the head up (not polished, A229).

## Next free ids
Events: 40 FOE_JOINED and 41 FOE_LEFT are CR-1's (on first-loop-5); pointer-1 takes 42 OPENED and 43 GAVE_UP; next free **44**. Stage verb 25 DASH taken. Snapshots: main 23; first-loop-5 **24**; pointer-1 **25**; next free **26**. CP_STAGE_VERSION 6 on main, 8 on first-loop-5, 9 on pointer-1. Terrain version 5.

## Session gotchas
- Owner launch (from the branch's worktree): `DISPLAY=:0 __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only godot --path godot --rendering-method forward_plus --rendering-driver vulkan -- <args>`. User dir is `~/.local/share/primigenia/`.
- In the lab worktree run Godot test scripts directly; the `make` targets rebuild the C extension.
- Kill only recorded pids. Judge colour and feel on the RTX, not software GL. Agents: software GL, Dummy audio.
- Tracker artifact slug `4cd80776-895d-4b53-b4ab-284c1e45bf6c`, collection `tests` (LAB-1..4, M10.1, M10.2 added 2026-12-09).
