# Status

Updated 2026-12-19. Rewritten at the end of every session; keep it to one page. **Resume rule:** stop at 95 % of the weekly Claude quota (owner 2026-11-28) and resume from this file. Codex (separate subscription; `gpt-6.2-astra` works, 6.3 is refused on this account) carries work when Claude quota is low; it can't commit, so Claude commits its work. Keep agent use low (owner 2026-12-16).

**No fixed day for the alpha (A241): private, the valley alone; it ships when the owner has finished the prologue in the package and says go. Owner 2026-12-19: do not open the package for a second play until the nest editor has had its pass (A243.4).**

## HANDOFF (2026-12-20): two tasks in flight; ALPHA-4 editor pass merged to main 2026-12-20 (ED-1 waits for the owner to look), restart them if the session dies
| Task | Branch / worktree | Brief | Result note (has a Handoff section) |
|---|---|---|---|
| PARTS-1 four exemplar parts (PART-1) | `art/parts-exemplars` / `cpore-wt/parts-exemplars` | `docs/briefs/parts-exemplars.md` | `docs/briefs/parts-exemplars-result.md`. Run by Codex `gpt-6.3-astra` (log and pid in the session scratchpad; it may not be able to commit: a Claude agent commits and audits). Restart: `codex exec -m gpt-6.3-astra -s workspace-write --add-dir /home/diego/Desarrollo/cpore/.git "<read AGENTS.md, the brief, the Handoff; continue>" < /dev/null` from the worktree |
| ALPHA-5 no dead ends (EV-1) | `game/alpha-no-dead-ends` / `cpore-wt/alpha-no-dead-ends` | `docs/briefs/alpha-no-dead-ends.md` | `docs/briefs/alpha-no-dead-ends-result.md`. Done: model with the herd harmed. Left: grazer rules in C, health return, steep cell, suites |
**Owner asked (2026-12-20): "enseñame las piezas luego en blender".** When PARTS-1 has parts worth showing, open them for the owner in Blender on their screen (a .blend with the four parts and their variants laid out, old part beside new); this is the owner asking to see something, so it runs on their display.
**PARTS-2 (2026-12-20), brief `docs/briefs/parts-valley.md`:** three Codex `gpt-6.3-astra` runs, worktrees `cpore-wt/parts-valley-a` (pua, tail_spike, placa, cresta), `parts-valley-b` (romo, jaw_nipper, tail_hammer, leg_sprinter), `parts-mouth-skull` (fauces from the baboon scan), all branched from `art/parts-exemplars`; pids and logs `codex-<worktree>.pid/.log` in the session scratchpad; each keeps `docs/briefs/parts-valley-<lot>-result.md`. Codex may not commit: a Claude agent renders in the game, audits and commits. The PARTS-1 audit agent is also putting the new eye, claw and horn on every species (lineup in `docs/evidence/parts-exemplars/species/`).
**Launched 2026-12-20 after the owner raised the cap ("sube a mas agentes en paralelo, para las remaining tasks"; CLAUDE.md now says 6):** ALPHA-6 `game/alpha-notes-rest` / `cpore-wt/alpha-notes-rest` (brief `docs/briefs/alpha-notes-rest.md`, every play note accounted for, small open ones fixed; AL-7); QA-1 `fix/red-tests` / `cpore-wt/red-tests` (brief `docs/briefs/red-tests.md`, the red tests on main and the six-route e2e; QA-1); an Opus planner writing the ISL-B and ISL-C briefs into the session scratchpad `isl/` (to be copied to `docs/briefs/` after review). Each Sonnet agent keeps a Handoff section in `docs/briefs/<task>-result.md`.
**To restart one:** a Sonnet agent in its worktree: "Read AGENTS.md, the brief and the Handoff section of the result note; read `git diff` and commit any uncommitted work as WIP first; continue; do not merge."
**Then:** review both, merge main in, run the suites and `make proof` / `make eval-*`, merge (the owner asked for these fixes: "do them", "finish up this work", "sigue"), `make ship`, and tell the owner the editor is ready to look at. Do not open anything on their screen unless they ask.
**Waiting on the owner:** what "why is it including eyes?" and "start with a default mouth and default legs" mean (editor notes 154703, 154540); the raider mound for a player who never dashes (7 of 20 seeds lose the lineage; A243.5); night brightness and the 60 DNA on the RTX; who made the 6 menu card images and with what tool; their name in `CREDITS.txt` (alias?); itch account; Windows tester; feedback address; CBMC install (A241.4).
**Island (A242, A245):** `docs/plans/island-design.md`; the valley is a meteor crater inside an extinct volcano's caldera (§8, four questions open in §8.8); step ISL-A done; ISL-B onward after the alpha, each with its own brief.
**After the alpha, from the owner's notes:** three verbs only (F, B, O); hover states on the food and stamina bars; the scout seen taking the egg; part art redone; progress timeline; cold at night; denser grass (try `grass` 400000).

## Main (`claude/v0.1-restore`, b9b0eb2a + docs)
- DESIGN up to **A243**; register 243 decisions, 848 rules, 0 stale citations.
- Merged 2026-12-16/18: pointer fight on by default (`Game.POINTER_DEFAULT`, `-- --duel`), release rules (ALPHA-2), `CREDITS.txt` in packages.
- Merged 2026-12-19 (`game/alpha-fix-all`): ALPHA-3 fixes from the owner's play (egg task can always end and has "!" marks; U recruits from the song screen, which closes 3.5 s after the bond; pack members cannot be attacked; a kill does not play the hurt reaction; editor refusal in words; eyes default to the head; first growth 60 lifetime DNA, `CP_STAGE_FIRST_GROWTH_DNA`; bushes on the ground with a check; night ground lit, `LIT_MOON_ENERGY` 0.35); EV-1 (`make proof`, `make eval-clumsy`, `make eval-notes`, `make eval-dna`); **Continue no longer calls every save old** (`Scenario.state_is_old` compared a hex string through `int()`).
- Suites on that tree: godot-test 4616/0, first quest e2e 27/0, play 251/0, alpha-release 32/0, nest-edit 20/0, devtools 4339/0, `make -k test` only `tests/test_routes.c:79`, proof pass, eval-dna pass (+70), eval-notes 4/4, eval-clumsy 152 of 160 (never-dash seeds 1, 2, 5, 7, 10, 12, 13; wrong-targets seed 1).
- Not run there: the six-route `first_loop_e2e` (pacing fails, old), `nest_family_test` (6 of 36 fail, also on the base), `test_stats_tile` (3 fail on the base).
- Package: last built 2026-12-19 before these fixes (`cpore-wt/ship-credits/build/ship/`); rebuild before any play.

## What nobody has checked
- The owner played the package once (2026-12-19, 20 min, stuck on the first task); nothing merged since has been seen on a real GPU: night light, bush placement, the marks, the editor texts, Continue with a real save. Last frame-rate number: about 22.7 fps in the fight on the RTX (note of 12 Dec).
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

## Disk (2026-12-18; 114 GB free on 2026-12-19)
The disk was full. With the owner's OK, 248 merged and clean worktrees were removed (branches kept); 153 GB free after. Owner notes found in them were copied first to `/home/diego/Desarrollo/cpore-feedback-backup/` (7 folders, 91 files). 62 worktrees remain (30 unmerged, 30 with uncommitted changes, the two alpha ones).

## Known failures
- `tests/test_routes.c:79` (seed-7 shard), accepted.
- `godot-actions-test`: 555 checks, 2 failures ("Zancuda spit" bone speed, "Garfio charge" chain joint).
- Four creatures have no jaw (arponera, globo, tejedora, trampero).

## Next free ids
Decision **A247**. Events next free **44**. Stage verb 25 DASH taken. Snapshot on main 25, next free **26**. CP_STAGE_VERSION 9. Terrain version 5.

## Session gotchas
- Owner launch (from the branch's worktree, only when the owner asks): `DISPLAY=:0 __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only godot --path godot --rendering-method forward_plus --rendering-driver vulkan -- <args>`. Arena: `--arena=pointer:F:N`, `--arena=pointer:raid`. Lab: `--blob-lab=x:<scenario>` from `cpore-wt/blob-lab`. User dir `~/.local/share/primigenia/`.
- In-game notes are saved in the worktree the game ran from (`<worktree>/feedback/notes`), so `tools/feedback/notes.py list` from another folder finds nothing.
- Kill only recorded pids. Judge colour and feel on the RTX, not software GL. Agents: software GL, Dummy audio.
- Tracker artifact slug `4cd80776-895d-4b53-b4ab-284c1e45bf6c`, collection `tests`.
