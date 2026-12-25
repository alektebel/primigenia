# Status

Rewritten 2026-12-24, 20:45, in the middle of a session with six agents running; rows updated at 21:40 (creator finished, trailer started). Rewritten at the end of every session; keep it to one page.

**Focus (owner 2026-12-22): "lets center on the alpha now. lets finish it".** The alpha is the valley prologue, private, reached with a key (A241, A264). Agent cap: 6 Claude implementation agents; Opus may write code (`CLAUDE.md`). Owner 2026-12-24: use Opus for the retouches.

## If the session dies, resume from here

**Stopped 2026-12-25 on the usage limit.** Running when it stopped, each committing as it goes: opening-rules tests (`alpha-candidate-5`), save and resume, creator body-shape limits, combat pass (`combat-pass`, `fix/combat-pass`). Finished and waiting for the owner: sound page (`audio/sound-ear`, AL-15), pause screen and icon (D-52), galaxy (D-50), creator (D-51), trailer storyboards 1 and 2 (D-49). Cinematics: stopped by the owner.

Each agent commits as it goes. Start a fresh Opus agent per row, give it the worktree and the brief (each brief holds the whole task), and tell it to read `git log` and `git status` there first. Worktrees are under `/home/diego/Desarrollo/cpore-wt/`.

| Task | Worktree, branch | Brief (on that branch) | State at 20:45 |
|---|---|---|---|
| Next test version: opening rules | `alpha-candidate-5`, `integration/alpha-candidate-5` = candidate 4 (1a940657) + `fix/play-notes-1224` + `art/valley-look` | `docs/briefs/opening-rules.md`; result goes to `alpha-candidate-5-result.md` | **Built and committed at 80f710ae; interim report 23:00.** Chase opening (first-timer bot catches the thief in 82 / 58 / 77 % of runs, thief speed with the egg 0.9), thief drawn at 0.726, first friend joins at once, start at 10:00, herd before the mound. Interim golden `4152 d8ed229c5fdfc50f`. Still running by itself, one Godot at a time: 100 bot runs, two watched runs, most suites. Its note answers Claude's four review points and has the sections for the merges and for the combat pass |
| Creator combined | `creator-int`, `integration/creator` = `fix/creator-solid` + `ui/creator-live-drag` + `ui/creator-hand-camera` + `ui/creator-fade-reward` | `docs/briefs/creator-int.md`; result `docs/briefs/creator-int-result.md` | **Finished at 7beaa8bb, not merged.** All four branches in; Fauces tile, dev tools, tail spike, red balls, memory leak, A263.6 done; golden there 4015 `23e7fafb30158c3a`. Not rerun after the last changes: `make proof`, first-steps, studio tests, creator score, goals; bot seeds 28 to 30; full `eval-collide`. At the merge with `fix/play-notes-1224`: its `mouth_guard.gd` leaks 0.217 MB per opening (cure: `weakref(model)` in its lambda). Five small removals wait on the owner (page `creator-int/build/parts-review/creador/index.html`) |
| Cinematics | `cinematics`, `ui/cinematics` | `docs/briefs/cinematics.md` rounds 5 (storyboards, approved) and 6 | **The owner talks to this agent directly since 2026-12-25 (stopped it, resumed it, asked it for the trailer, the upgrades and the organ's art); Claude does not start work on it without their word.** Committed at 2baa66c7, films pass their tests (87 + 72 checks), final clips unfinished. Before the stop: rendering one shot at a time, 35 to 50 s a frame under load (opening: shot 1 of 9 done at 21:30; first friend, egg clip, hints queued; about 15 h at this pace). Closing image drafted: A (the camera rises over the pass to the island, 7.4 s) is the agent's pick, B and C exist; the owner has seen none. Hook `cine.play("beyond")` untested. No tests run this round. Its page `index-2.html` is not ready to show |
| Save and resume | `save-resume`, `fix/save-resume` (from candidate 5 at 4b379ce4) | `docs/briefs/save-resume.md` | Started |
| Start screen galaxy | `start-galaxy`, `art/start-galaxy` (same base) | `docs/briefs/start-galaxy.md`; result `start-galaxy-result.md` | **Finished at 707ef222, not merged.** Three variants behind `CPORE_GALAXY=a|b|c` (default: today's screen); the agent and Claude prefer c, the owner chooses [D-50]. Its own tests pass (19 + 47 + 20); full suites not run; frame time not measurable under load; on the light tier the galaxy redraws every frame |
| Pause screen, name and icon, laptop speed | `shell`, `ui/alpha-shell` (same base) | `docs/briefs/alpha-shell.md`; result `alpha-shell-result.md` | **Finished at 02a08901, not merged.** Pause screen on Esc (five words), controls picture from the real input map, window name and icon (egg; owner chooses [D-52]), light tier for integrated graphics with an automatic step-down under 28 fps. Golden unmoved. Nothing measured on a real laptop or on Windows (7-point checklist in the result). Expect small conflicts with `fix/save-resume` in `game.gd`, `strings.gd`, `stage_ui.gd`; quit must call `Game.save_before_quit()`. Feedback address is a placeholder |
| Sound for the owner's ear (A266.2) | `sound-ear`, `audio/sound-ear` (from candidate 5 at d3a59f64) | `docs/briefs/sound-ear.md` | Started 22:40 (Opus), tracker AL-15: one page with a clip per moment of the alpha and three candidates for the bite, the herd's song and the giant's call; changes nothing in the game |
| Creator body-shape limits (A261) | `creator-limits`, `fix/creator-shape-limits` (from `integration/creator` 7beaa8bb) | `docs/briefs/creator-shape-limits.md` | Started 22:10 (Opus), tracker AL-21: first reruns the creator suites the last agent could not; then shape as looks only in the core, handles that stop inside the survey's box, a leg-length control, parts that keep their spot. No snapshot or stage-version change allowed |

**Queued, no agent yet** (launch as slots free, in this order):
1. **(Launched 2026-12-25 in `combat-pass`, branch `fix/combat-pass`.)** Combat pass: brief on main, `docs/briefs/combat-pass.md` (tracker AL-14). Launch it the moment a slot frees:** `git worktree add -b fix/combat-pass ../cpore-wt/combat-pass integration/alpha-candidate-5`, copy the brief into it, commit, start an Opus agent on it. Seven changes with their proof numbers: the first fight teaches the dodge, the mound as a pack fight, the spines felt, the fight camera, friends back after death, raider sizes in order. It may take snapshot 28 and event 44 if it must; it does not bump the stage version.
1b. **Stress test of the fight (A270.6, tracker AL-23): brief on main, `docs/briefs/fight-stress.md`.** Same worktree and branch as the combat pass, after its seven changes; the combat agent was told on 2026-12-25 to take it next. Seven bot policies on five fights, the three worst faults ranked, small fixes, five fights for the owner to mark fun or boring.
1c. **The singing organ (A270.2, tracker AL-22): brief on main, `docs/briefs/voice-organ.md`, not to launch before the owner answers D-54, D-55, D-56 and before package 8.** The game has no "two notes": the herd's call has four keys, the timed song three voice notes for everyone (survey in the brief). Art, first version: branch `art/singing-organ`, worktree `singing-organ` (from `integration/creator`), three looks of a throat sac, made by the cinematics agent at the owner's direct request; three creature tests red there until the look is picked.
2. (Launched 22:10: creator body-shape limits, see the table.)
3. (Launched 22:40: sound page for the owner's ear, see the table.)
3b. Trailer filming tool (A268, `docs/plans/trailer.md`), after the owner answers D-49 and never ahead of the three above.
4. **(Brief on main: `docs/briefs/package-8.md`; give it to the candidate 5 agent when its test queue ends.)** Merge into candidate 5, in this order: `integration/creator`, shape limits, `fix/save-resume`, `ui/alpha-shell`, `art/start-galaxy`, `ui/cinematics` (first remove the old jaw picture and tables there and keep candidate 5's jaws in `craneo.gd`; see `delete-git.md` below). Record the first-quest golden ONCE on the merged tree, with every scenario re-made in the same commit.
5. In-play animation faults (below), scenery from what we own (rocks, log, stump; bones if the owner says yes: tracker D-48), then package 8, a night of automatic play (about 300 bot runs, creator bot, save/load, long sessions), the owner's run, Windows build.

## The package to play

**Package 7**, Linux: `cpore-wt/alpha-candidate-4/build/ship/package-7/primigenia-linux.zip` (sha256 `226f8681…c6e5`), branch `integration/alpha-candidate-4` at 1a940657. The owner played it on 2026-12-24: "now the game is actually funny", then got stuck at the mound (bites landed but nothing showed it; fixed on candidate 5). Left beside it and not removed: `primigenia-linux`, its zip and `sin-ojos` (old packages, about 650 MB; the owner has not answered).

First-quest golden on candidate 4: tick 4015 `013f320e700c9997`. Stage version 11, snapshot 27 (unchanged on candidate 5 so far). **Next free event id 44. Next decision id A273.** Decisions of this session: A262 to A272. Next tracker ids: test AL-24, decision D-57.

## Waiting on the owner (tracker rows in brackets)

1. Run the capture on their graphics card and pick clear, soft or rich [AL-9]: `cd ~/Desarrollo/cpore-wt/valley-look && __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only bash build/gpu_look_capture.sh`. Until then nobody has seen the daytime fix on a real card.
2. Play package 8 when it exists [ALPHA-PLAY]; hear the sound [AL-15].
3. The singing organ: how it works [D-54], either upgrade enough to evolve [D-55], look A or C [D-56]; brief `docs/briefs/voice-organ.md`. Decided 2026-12-25: spikes now, spitting gland after the alpha (A272). The trailer's cut is decided (A269, second storyboard https://claude.ai/artifact/2jx6MA68ee1HAGYuqTT8J6); its filming tool waits for package 8.
3b. The pause screen's three points: icon, testers' address, full name in the credits [D-52]. The sound page: pick A, B or C in three rows [AL-15], `http://127.0.0.1:8765/sound-ear/build/parts-review/sonido/index.html`.
4. Pick the start-screen galaxy [D-50] and say yes or no to five small removals in the creator [D-51]; both pages are served at the owner's machine: `http://127.0.0.1:8765/start-galaxy/build/parts-review/pantalla-inicial/index.html` and `http://127.0.0.1:8765/creator-int/build/parts-review/creador/index.html`.
4b. Open decisions: alpha length [D-42]; licence strictness and two CC BY jaws to download [D-43]; Claude's choices in A259.7 [D-44]; cinematic for later friends [D-45]; how testers send notes [D-46]; three CC0 packs [D-47]; bones as scenery [D-48].
5. Remove the three old packages named above. The upload to itch needs their explicit go at that moment.

## Known faults to fix next (Claude's list)

In play: the starter's legs still overlap by up to 2.6 cm when moving; the trot may still feel frantic at speed; the egg jumps 3 m from the bowl to the thief's mouth (the chase opening may have removed this: check); the mound collapses in one frame; no swim pose; foot sliding never measured; something invisible holds the player 14 to 24 m from the giant; clicking home from the foot of the crags finds no path; the egg hatched after evolving is plain white. Creator: a horn whose base is hidden sits 5 px off the pointer; on fitted legs the ring of controls centres on the hip. Old reds on candidate 4: camera 1, verb-target 4, ui 1, social 1, heights 2; seen on the valley-look branch as well: flora-climate 1 (it fails on the base too) and a river statistic in `terrain-test` (not checked on the base).

## Licence state

- Deleted 2026-12-24 on the owner's word: the 30 models we may not use and every derived file outside git. Inventory, keep list with credit lines, questions and terrain candidates: `~/Desarrollo/cpore-refs/audit-2026-12-24/`.
- Public main is clean. 26 local branches carry the old jaw picture and tables in their history (`delete-git.md` there): **never push them**; the alpha enters main as ONE squashed commit made from the candidate the owner has played and passed, then those branches are deleted (A264).
- Missing credits: the giant's head in `ui/cinematics` rests on caribou and moose skulls and a horse jaw (CC BY 4.0); the lines must be in before anything is published.
- **The giant's approved head (owner, 23 December; `cinematics/docs/evidence/cinematics/giant-head.jpg`) exists only on `ui/cinematics`.** The game still shows the old face (owner noticed 2026-12-25). At the merge keep candidate 5's `craneo.gd` AND add that branch's `"coloso"` entry and `mouth_dark`, then compare the giant in play with that picture.

## Disk, backups, pushes

- Pushed 2026-12-24 on the owner's word: main (`claude/v0.1-restore`) and 38 clean old branches.
- **On GitHub for the trailer and for iterating (A267, owner 2026-12-24 "push everything to the repo"):** clean snapshots, one commit each over main, never the branches themselves: `alpha` = `integration/alpha-candidate-5` (at 51a7688d), `alpha-wip/creator` = `integration/creator`, `alpha-wip/save-resume`, `alpha-wip/start-galaxy`, `alpha-wip/pause-icon` = `ui/alpha-shell`, `alpha-wip/creator-shape`. Not published: `ui/cinematics` (old jaw picture and tables still in its tree). Refresh after each merge or agent report with the checked helper `~/Desarrollo/cpore-refs/audit-2026-12-24/publish_snapshot.sh <local branch> <remote branch> --push` (it builds the tree with `git merge-tree`, runs the licence, key and path checks, commits with `git commit-tree` on top of the remote branch, and refuses to force). If somebody commits on `alpha` on GitHub, fetch and bring it into the local candidate before the next snapshot.
- Backup of every branch, pushed or not: `/home/diego/Desarrollo/cpore-all-2026-12-24.bundle` (same disk).
- 51 old worktrees removed (branches kept); 129 GB free then. At 22:00 only 74 GB were free: a 16 GB swap file appeared and the agents' worktrees hold about 35 GB in all; the rest was not traced (the machine was too loaded to scan). Check before a night of renders.

## Web page

https://diegoatencia.dev/primigenia/ (site repo `alektebel.github.io`, main at 4c390db; work tree `/home/diego/Desarrollo/alektebel.github.io-primigenia`). The egg clip there shows a Garfio as the thief; the Espinodo version is being rendered and needs the owner's word to publish. Fetch and rebase before any push: the owner pushes other work to the same branch.

## Learned this session

- The owner's machine was overloaded on 2026-12-24 (load over 100, swap full, a dozen other sessions): agents run ONE Godot at a time, treat a timeout or a silent death as load before code, and give costs as counts, not timings.
- The owner's renderer (Forward+) and the agents' (software Compatibility) disagreed on light and textures; a daytime that looks right in agent pictures proved nothing. Anything about looks needs the owner's capture.
- `tools/feedback/notes.py` looks in the wrong place on this machine: use `--dir ~/.local/share/primigenia/feedback/notes`. Read only; never mark a note done without a fix.
- Pages for the owner are served over http (`python3 -m http.server <port> --bind 127.0.0.1`, pid recorded); `file://` fails in their browser. One server now serves every worktree: port 8765, rooted at `cpore-wt/`, pid in `cpore-wt/_agent/pages-http.pid` (restart it after a reboot; port 8899 belongs to another of the owner's sessions).
- Before deleting anything: show the exact list, wait for the yes, push or back up first (owner 2026-12-24).
- Every Godot run by an agent needs isolated user data; `pkill` in any form stays forbidden; Codex has no quota until 2026-12-26.

## After the alpha

Queue in `docs/briefs/review-followups.md`: creature review from 27 (Odrero), wings, Babosa, pond life, the rest of the design's attacks, hostile review items 6, 8, 9b, 10.
