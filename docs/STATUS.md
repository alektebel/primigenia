# Status

Updated 2026-12-19. Rewritten at the end of every session; keep it to one page. **Resume rule:** stop at 95 % of the weekly Claude quota (owner 2026-11-28) and resume from this file. Codex (separate subscription; `gpt-6.2-astra` works, 6.3 is refused on this account) carries work when Claude quota is low; it can't commit, so Claude commits its work. Keep agent use low (owner 2026-12-16).

**Deadline: the alpha will not ship on Sunday 2026-12-20 (A240). The owner played the Linux package on 2026-12-19 for about 20 minutes and never got past the first task ("Get your egg back"). New day to be set after the owner's second play, once the fixes below are in. Owner's words on the fixes: "do them".**

## HANDOFF (2026-12-19, PC turned off mid-task): restart these three agents
Brief for all three: `docs/briefs/alpha-playfix.md` (ALPHA-3, tracker AL-6). The owner's 25 notes with screenshots and saved game states: `~/.local/share/primigenia/feedback/notes/20261219-*` (never commit). Each agent was told to commit WIP and write a "Handoff" section in its result note before the shutdown; if the note is missing, the agent did not get that far: read `git log` and `git status` in its worktree.
| Part | Branch / worktree | Result note with its handoff | What it fixes |
|---|---|---|---|
| A | `game/alpha-fix-quest` / `cpore-wt/alpha-fix-quest` | `docs/briefs/alpha-playfix-A-result.md` | "!" mark on the egg scout and the dropped egg, clearer task text; U (recruit) stuck after the bond; no attacking friends by mistake; death reads as death; report on "Espinodo dominated" |
| B | `game/alpha-fix-editor` / `cpore-wt/alpha-fix-editor` | `docs/briefs/alpha-playfix-B-result.md` | nest editor "Edición rechazada (-24)"; eyes land on the body, not the head; the body-change task finishable |
| C | `look/alpha-fix-night` / `cpore-wt/alpha-fix-night` | `docs/briefs/alpha-playfix-C-result.md` | night ground is black; bushes float, plus a check that catches it |
**State at shutdown (all committed, trees clean):** A `e894c73d`: item 1 done and tested (cause verified: the scout died carrying the egg, so the egg stayed in the mound and the task could not end; now it drops the egg, a broken mound closes the task, "!" marks, new text); items 2-5 not done (recruit: probably the song screen drops the order, unverified); the brief's four suites not run. B `e7428e52`: -24 = first growth needs 100 lifetime DNA and the owner had 63, now said in words and Evolve not offered; eyes start on the head and snap to it; **owner's call: should the body-change task need 100 DNA?**; spine report and godot-test / e2e not done. After the handoff note was written: `test_studio` 909/0, but `nest_family_test` fails 6 of 36 (five about the sibling family count being 0, one "Evolve is enabled only when the DNA balance covers the cost", which is in the changed area); not compared with the base commit, do that first. C `597962ce`: bushes fixed and checked (mesh sat 0.18 units above its origin; worst float 1.23 m to -0.10 m); night not started; grass report, full godot-test and stills not done.
**To restart:** for each part, launch one Sonnet agent in its worktree with: "Read AGENTS.md, `docs/briefs/alpha-playfix.md` (your part only) and the Handoff section of your result note; commit any uncommitted work first; continue from the next step written there; do not merge." Then: review each, merge main in, run godot-test, first-quest e2e, play test, alpha-release test, `make ship`, and open the package for the owner's second play (they must reach the end card).
**After these (owner 2026-12-19, to confirm it was meant):** only three verbs F / B / O; hover on the food and stamina bars shows their state; the scout is seen taking the egg. Bigger notes need a design proposal first: reveal shot when leaving the start zone, wall-like mountains, the small creature's movement, something to do after the prologue, part art and default mouth and legs, progress timeline, cold at night.
**Also open with the owner:** who made the 6 menu card images (`godot/game/menu/art/`) and with what tool (AI-use note); their name is in `CREDITS.txt` through the LICENSE line (alias instead?); private or public; itch account; Windows tester; feedback address.

## Main (`claude/v0.1-restore`)
- DESIGN up to **A240**; register 240 decisions, 827 rules, 0 stale citations (`python3 tools/decisions/check.py holds|coverage|check`).
- Merged 2026-12-16: `game/pointer-3` (with `sim/first-loop-5`: the prologue goal, raid, quest bar; the pointer fight A232; the calm fight screen A238).
- Merged 2026-12-18: `game/alpha-fight` (ALPHA-1) and `game/alpha-release` (ALPHA-2), owner OK of 2026-12-16 for the plan.
  - Pointer fight is on by default (`Game.POINTER_DEFAULT` in `godot/game/game.gd`; one line to go back; `-- --duel` for one launch, kept in release builds).
  - Pointer player's damage factor `CB_PT_BITE_K` 0.85 (starting value; bots in `make pointer-test`).
  - Release rules: free editing off, dev keys and harness flags off in release (`godot/devtools/cli_args.gd`), old-save line, note hint and "open notes folder" in the pause menu, end card, version `0.1.0-alpha`.
- Suites on the merged tree (2026-12-18): godot-test 4564/0, first quest e2e 27/0, alpha-release test 30/0, play test 251/0 (pins the duel), devtools 4339/0, pointer-test pass, decisions check OK.
- `ship/credits` merged 2026-12-19: `CREDITS.txt` in both packages.
- Package: `make ship`, built 2026-12-19 in `cpore-wt/ship-credits/build/ship/` (played by the owner on the RTX); older one in `cpore-wt/alpha-release/build/ship/` (Linux zip 142 MB, Windows zip 151 MB). Linux package passes `--ship-check` headless. Not played with a window by anyone; Windows not started since the merge.

## What nobody has checked
- No play with a real mouse, GPU or sound of the merged game. Last owner number: about 22.7 fps in the fight on the RTX (note of 12 Dec, before the calm screen).
- A won scout fight lasts 4-6.5 s for the bots (target was 8-25 s); longer needs values the duel shares.
- Six-route bot: the raider-nest mound is never broken in seed 7 friend_first and seed 42 nest_first; seed 1 now fails pacing bands too. The agent believes it is the bot (never falls back to friends); not checked. Bands not edited.
- The end card has not been seen after finishing the real prologue; "open notes folder" not run; no real Windows PC.
- `godot-ui-test`: one failure, "Befriend keeps the petals around the target", also on the base before ALPHA-2.

## Finished, not merged
| Branch | State | Waits for |
|---|---|---|
| `lab/blobs` 3abb7cbe (`cpore-wt/blob-lab`) | copy / song / gift teaching panels, angry titan scenario (patient bot 95 %, others 0 %) | after the alpha; owner's verdicts on copy, gift, angry titan |
| `art/fossils` 58cbd3d7 (`cpore-wt/fossils`) | fossil models, stills in `docs/evidence/look/fossils/`; cut from old main, merge main in and rerun the e2e before review | owner verdict FOS-1; ships only if liked as is |
| `tools/movement-label` 89eb35ae | labelling mode `--label` | owner: keys or just closed? |
Parked: `look/fix-1128` (trees by the water float), `anim/body-first-b1`.

## Next (in order)
1. Finish ALPHA-3 (handoff above), rebuild the package.
2. Owner plays again to the end card. Go / no-go on the pointer fight; is it fun; frame rate. The first play gave no verdict on the fight.
3. Page: text draft in `docs/release/itch-page.md`; licence and AI-use notes from the asset audit (run 2026-12-19); screenshots from the owner's GPU.
4. Upload only after the owner's explicit go.
After the alpha: copy and gift bonding in the game (A233), owner's song design, sound organs (A234-A236), portals (A239), fossil detail, nest prompt as a "!" mark, pacing bands.

## Waiting on the owner
- The play above. Private or public alpha (advice: private link). itch.io account. A Windows tester. A feedback address or form (`Game.FEEDBACK_URL` is empty).
- Tracker: PF-1..3, FOS-1, AL-6, AL-7. Starting values not confirmed: A223 x1.55, A230 raiders x1.0, `CB_PT_BITE_K` 0.85.
- rcedit (not approved). Old open decisions: D-12 arms, D-04 head bob, D-03 Truebones, D-22.

## Disk (2026-12-18)
The disk was full. With the owner's OK, 248 merged and clean worktrees were removed (branches kept); 153 GB free after. Owner notes found in them were copied first to `/home/diego/Desarrollo/cpore-feedback-backup/` (7 folders, 91 files). 62 worktrees remain (30 unmerged, 30 with uncommitted changes, the two alpha ones).

## Known failures
- `tests/test_routes.c:79` (seed-7 shard), accepted.
- `godot-actions-test`: 555 checks, 2 failures ("Zancuda spit" bone speed, "Garfio charge" chain joint).
- Four creatures have no jaw (arponera, globo, tejedora, trampero).

## Next free ids
Decision **A241**. Events next free **44**. Stage verb 25 DASH taken. Snapshot on main 25, next free **26**. CP_STAGE_VERSION 9. Terrain version 5.

## Session gotchas
- Owner launch (from the branch's worktree, only when the owner asks): `DISPLAY=:0 __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only godot --path godot --rendering-method forward_plus --rendering-driver vulkan -- <args>`. Arena: `--arena=pointer:F:N`, `--arena=pointer:raid`. Lab: `--blob-lab=x:<scenario>` from `cpore-wt/blob-lab`. User dir `~/.local/share/primigenia/`.
- In-game notes are saved in the worktree the game ran from (`<worktree>/feedback/notes`), so `tools/feedback/notes.py list` from another folder finds nothing.
- Kill only recorded pids. Judge colour and feel on the RTX, not software GL. Agents: software GL, Dummy audio.
- Tracker artifact slug `4cd80776-895d-4b53-b4ab-284c1e45bf6c`, collection `tests`.
