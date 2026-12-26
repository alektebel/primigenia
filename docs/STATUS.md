# Status

Rewritten 2026-12-26, 00:40, as the handoff for the owner's next day; rows updated at 12:30 after the restart. Rewritten at the end of every session; keep it to one page.

**Focus (owner 2026-12-22): "lets center on the alpha now. lets finish it".** The alpha is the valley prologue, private, reached with a key (A241, A264). Agent cap: 6 Claude implementation agents; Opus may write code (`CLAUDE.md`).

## Where the alpha stands

**2026-12-26: the owner shut the machine down at about 01:03; it came back at 11:37; their word: "keep going on the work left".** Nothing committed was lost. The page server was restarted (new pid in the pid file); the tracker and the in-game answers had nothing new. The package 8 agent was resumed at 11:45 from its state note; its last test queue (`build/m7.sh`, the cinematics merge's own) had run two minutes and starts again. Two new agents were started at 12:25 (rows below).

Package 8 is being assembled on `integration/alpha-candidate-6`. Six of its seven pieces are merged and tested; the last, the cinematics, is merged (f6c7303c) and mostly untested. Then come the final test run, the release build and the packages. **Nobody has played anything since package 7 (2026-12-24).** The owner waits for package 8 (A277.2) and asked on 2026-12-26 whether the alpha can be published after testing: see "Road to publishing" below.

## If the session dies, resume from here

All agents are subagents of the session of 2026-12-24/25. `SendMessage` to the agent id resumes it from its transcript, also after a reboot. If that fails, start a fresh Opus agent per row with the worktree and the brief, and tell it to read `git log`, `git status` and the state section at the top of the result note first. Worktrees are under `/home/diego/Desarrollo/cpore-wt/`.

| Task | Worktree, branch | Brief | Agent id | State (the first two rows as of 2026-12-26 00:40 to 01:15; the last two were started at 12:25) |
|---|---|---|---|---|
| Package 8 | `alpha-candidate-5`, branch `integration/alpha-candidate-6` (made from candidate 5 final, 2c7f7d14) | `docs/briefs/package-8.md` (main; a copy on the branch) | `ae7d8fd321f810007` | **01:15: the sixth merge is fully tested (only the known reds: camera one jump of 0.813 m, `alone_guards`; play test 252 checks; full C run passes with f71d5b4c). Head 20668191, clean; the cinematics merge's own queue (`build/m7.sh`: golden, `fight_edge` 20 times, film tests, main suites, 21 save cases) was running.** Earlier, head f1341284 (00:45), tree clean: the merge of `ui/cinematics` is committed as f6c7303c, `WIP`, mostly untested; the agent's own state note is `docs/briefs/package-8-result.md` on the branch.** First signs on the cinematics (seed 1 only): the films play in real play and skip with Esc; the opening starts by itself and hands over with the thief 0.046 m from where the film left it; nothing autosaves and no pause screen opens during a film; licence check 0 of 18 unusable files in the tree. Sixth merge: saves 20 of 21 (`pack_full` red on the test's own rounding; test fixed, not rerun). Seen, old: the thief's mouth goes up to 0.235 m into a steep bank by the nest in 6 of 396 ticks. The owner asked at 00:40 whether everything can be stopped, so the agent may have been killed mid-run: its test queue (`build/st.sh` over `build/c6`, the second half of the sixth merge's suites) was still going, and nothing of the cinematics merge has been tested. In and tested: save-resume, alpha-shell, start-galaxy, combat pass (702b9333), creator limits (0cd20f95), second combat batch (904bc183) and its test-only fix (f71d5b4c). Interim golden `3136 1a1596cce38fdeb5`. The second half of the sixth merge's suites was still running. **Left:** finish that run; the cinematics merge (seven points in the brief and in Claude's message: licence check, the giant's approved head, credits, the opening as one continuous moment, films against autosave and pause, a walking Espinodo, trailer files come along); then, once: stage version to 12, the final golden with every scenario re-made in one commit, every suite including the deferred ones (`make proof`, ui, verb-target, social, heights), `tools/ship/build.sh` (Linux and Windows), package 8 with sha256 sums; last, if disk allows, one smoke test of the Windows package under `wine` with its prefix inside `build/` |
| Stress test of the fight (A270.6, AL-23) | `combat-pass`, `fix/combat-pass` | `docs/briefs/fight-stress.md` (main); result `fight-stress-result.md` on the branch | `aa2be9f19bd0019f7` | **Finished 2026-12-26 00:51 at cd8b2669, clean, agent idle.** `core/` and the game files are identical to 904bc183 (already in package 8); the later commits hold only the note, the five fights and `make_fights.gd`. Seven bot players against six fights, 60 runs each (the bots' reaction times are assumptions). Met: dodging saves health in every fight; a pack breaks the mound more than twice as fast as going alone. **Not met:** waiting for the open moment is slower than just clicking (thief 8.3 s against 6.3); with the pack 17 to 32 % of bites on the player come unwarned (aimed at a friend); alone at the mound about half the fight is waiting; the spines take only 4 to 9 % of the raider's health (aim 15 to 35 %); a player who does nothing still beats the thief in 20 of 60 runs; 89 % of warnings are inside the picture. Four changes tried and put back, waiting on the owner [D-64]. The owner's five fights: `cd ~/Desarrollo/cpore-wt/combat-pass && godot --path godot -- --scenario=creature/fight_1_thief` (also `fight_2_scout`, `fight_3_mound`, `fight_4_mound_alone`, `fight_5_spines`); snapshots of this branch at stage version 11: on a tree with version 12 they are made again with `make_fights.gd`. Not proved: that they open in under 10 s on the owner's card |

| Known faults in play, and the old red suites (AL-26, QA-1) | `play-faults`, `fix/play-faults` (from candidate 6 at 20668191; the worktree is the old `save-resume` one, renamed; `fix/save-resume` is intact at 95b6816e) | `docs/briefs/play-faults.md` | `a010e2a844b5c5a80` | Started 12:25 (Opus). Nine faults in order (the unseen hold by the giant; clicks on home with no way; the mound vanishing in one frame; the white egg; the egg's jump; the thief's mouth in a bank; the head under water; overlapping legs; measure foot slide and the trot), a report, then the five red suites. One commit per item; for the package after 8 |
| Licence and credits audit of what package 8 ships (AL-27) | none: read only, through git at 20668191 | `docs/briefs/licence-audit-package-8.md` | `a982951d02a1a6103` | **Finished 2026-12-26 12:35; report `docs/reviews/licence-audit-package-8-2026-12-26.md` (main).** 17 groups, 12 fine. Open: the six menu pictures have no recorded origin [D-65]; fonts (Open Font License), engine (MIT) and compiler libraries are outside the accepted list as written [D-66]; the compiler libraries have no notice; Godot's third-party notices are only a link; four small gaps in credit lines. **Bug found on the way and confirmed by Claude: `far_island.bin` is not in the export filter, so the closing image would lack the far island in the package; passed to the package 8 agent with a request for a ship check.** The credits task is the next row |
| Credits and notices for the package we publish (AL-27) | `credits`, `ship/notices` (from candidate 6 at 00e45e0b; the worktree is the old `play-notes` one, renamed; `fix/play-notes-1224` is intact at e03b73e2 and merged; `ship/credits` is an older merged branch) | `docs/briefs/credits-package.md` | `ad5646f85ff55d3ac` | **First pass finished 2026-12-26 13:20 at 41acac80; reviewed by Claude; small follow-ups running** (drop the mesh-port sentence, which credits code that does not ship; the Copernicus licence's own sentence; the three Kenney footsteps compared with the official pack; the engine run in `notices.sh` kept out of the home folder). Done: a `licenses/` folder for the package (the engine's own third-party notices written by the engine at build time, godot-cpp, GCC runtime, glibc start-up code, LLVM libraries, MinGW-w64, winpthreads as a precaution), `tools/ship/notices.sh` and `check_notices.py` called from `build.sh` (red on a bare copy of package 7's folder, green after the step; `build.sh` itself not run), the small gaps in `CREDITS.txt`. Sounds: 12 of 15 confirmed on the authors' pages; the three footsteps came through mirrors. Note `docs/briefs/credits-package-result.md` on the branch. **Not merged: it changes only `tools/ship/` and docs; goes into the package branch with the owner's yes.** Leaves the menu pictures, the fonts and the owner's name alone (D-65, D-66, D-52) |

Idle, finished: the fight agent above; the cinematics agent `a2669a62fda273bd3` (the owner talks to it directly about the trailer; Claude starts nothing there without their word), the creator-limits agent `a6cf5662c72755012`, the save-resume agent `a3e5c30cbeae392fc`.

**2026-12-26, Claude's call inside package 8 (the owner was told and may overrule):** the opening film ended with the player turning 135 degrees in one frame, because the world started it facing away from the thief. The world now starts the player facing the thief (Claude's reading of A263.2, "the thief still in sight"); one line in the core, its own commit, the chase bots measured before and after; if the first-timer catch rate rises by more than about 10 points the agent stops and the thief's head start goes to the owner.

**2026-12-26, packaging: the far island of the closing image (`far_island.bin`) was not in the export filter; fixed on candidate 6.** Both presets now include `*.bin` and `*.glb`; `tools/ship/check_pack.py` and `tools/ship/pack_probe.gd` run inside `build.sh` and stop the build if any file the game reads is missing from the pack. **A wrong claim was made and withdrawn the same hour:** the agent first reported that packages up to 7 had shipped the raiders without their jaw, because eight raw part meshes (`jaw_nipper` among them) do not load from package 7's pack. The game builds that jaw in code and never uses the raw mesh; the agent then built every alpha body from inside package 7's pack and from the tree and compared part by part: identical (the giant differs only by its later new mouth). Claude had passed the first claim to the owner and corrected it. Commit 11452275's message repeats the wrong claim; the note corrects it. **What was really missing in packages up to 7, shown and checked:** six parts that exist only as raw meshes (bone crown `horn_crown`, back shield `shell_plate`, scissor jaw `mandible_shear`, trumpet snout `snout_trumpet`, spring tongue `tongue_spring`, lantern lure `lure_lantern`) showed as nothing on the body; the start screen's creator offers all six. Inside a new game none can be reached in the first valley (only the lantern is in any species' loot, and that species is not in the valley), so it touched the start screen's creator only. Proof: 0 vertices per part from package 7's pack; still `docs/evidence/alpha-candidate-6/six-parts-package-7-and-fixed.jpg` on candidate 6 (Claude looked at it, and at package 7's pack: it holds only the imported copies, while `creature_parts.gd` reads the raw `.glb` with `GLTFDocument`). Fixed by the filter; a missing part mesh now writes an error to the log and `pack_probe.gd` is red on it. **Film hand-overs measured:** the player looks at the thief at the start with the film, with Esc and with no film (0.00, 1.26, 0.00 degrees); after the first-friend film, the evolution and the closing image every body is 0.000 m from its place when the eyelid opens and nothing moves in the next 10 pictures; behind the shut eyelid the player changes place by 1.87 m and 93 degrees after the first-friend film (left as it is for package 8; the owner's play judges). **Open in the film suite:** when the later-raid film plays late in a run, the thief's tusks close about 25 cm from the egg (1.4 cm when played alone at the start), seeds 1 and 7; the agent is on it. **Opening facing (ca563b22):** the player starts 0.0 degrees off the thief (145 before); first-timer bots catch the thief in 79 % of 180 runs (74 % before), standing still still loses the egg at about 28 s; the opening-chase test now judges its band on the three seeds together, with a wide guard per seed (Claude's ruling: 60 runs a seed cannot tell 85 from 88 %).

## Package 8: what is in it

Each piece's numbers are in its own result note on its branch (`docs/briefs/<task>-result.md`); only what a reader needs here.

| Piece | Merged at | What the owner will meet | Open |
|---|---|---|---|
| Candidate 5 (opening rules) | base, 2c7f7d14 | The game opens with the egg gone and the thief 14 m away; first friend joins at once; start at 10:00; herd before the mound | First-timer bots catch the thief in 58 to 82 % of runs: the owner's first play decides |
| `fix/save-resume` 95b6816e | f6624f2c | Autosave every 5 s, after tasks and on closing; Continue waits for the first key (A275.2) | Never run on Windows or from an exported package [AL-24] |
| `ui/alpha-shell` 02a08901 | fa5982a4 | Pause screen on Esc, controls picture, window name and icon, light tier for weak graphics | Icon, testers' address, name in credits [D-52] |
| `art/start-galaxy` 707ef222 | fb2b3510 | Nothing until `CPORE_GALAXY=a|b|c` is set | Pick [D-50] |
| `fix/combat-pass` 702b9333, then 904bc183 and f71d5b4c | e363d29c, b1e50b28, 6bd411c2 | First fight teaches the dodge; the mound is a pack fight (18 to 20 s with three friends); charges take 16 to 28 health; guards and leader turn back 40 m from the mound (A277); raiders drawn in order of size | Alone against the mound with its guards alive: 70 to 75 s, a known red left as it is (A274.3). Films: `http://127.0.0.1:8765/combat-pass/build/parts-review/peleas/index.html` [AL-14] |
| `fix/creator-shape-limits` 0cd20f95 | 81c6fcbc | Body handles stop by themselves; ten combined limits; `CPORE_SHAPE_LIMITS=off` turns them off for a hand test; the Patas tab is hidden at the nest | The limits throw out 63 good bodies of 239; 7 of 80 random bodies still miss a measure; nobody has dragged a handle by hand. Clip: `http://127.0.0.1:8765/creator-limits/build/parts-review/creador-forma/index.html` [AL-21]. Five removals not applied [D-51] |
| `ui/cinematics` 8a961126 | in progress | Opening film, first-friend film, the closing image, the giant's approved head (A271) | Old jaw picture and tables must be out of the merged tree; credits for the caribou and moose skulls and the horse jaw |

Not merged on purpose: `audio/sound-ear` (a page of 31 clips for the owner's ear, AL-15; the fix task waits for their picks), `art/singing-organ` (look only, 625f1672; rules after package 8).

Old reds that package 8 will still carry: ui (Befriend petals), camera (one jump of 0.8 m), verb-target (key 1 sings), social (three clues), heights (step timing), `combat_pass_test alone_guards`.

## Road to publishing (owner 2026-12-26: "can we publish the alpha already? (after testing ofc)")

Not yet. In order:
1. Package 8 exists (agents, this night or the morning).
2. **The owner plays it and passes it [ALPHA-PLAY].** Whatever they find is fixed first (package 9 if needed).
3. A night of automatic play on the passed candidate: about 300 bot runs, creator bot, save and load, long sessions.
4. The Windows package runs on a real Windows machine (it has never run; wine is only a smoke test). Who has one: the owner or a tester [D-63].
5. Credits complete: the audit of 2026-12-26 (`docs/reviews/licence-audit-package-8-2026-12-26.md`) lists what is missing: the origin of the six menu pictures [D-65], the owner's yes to the font and software licences [D-66], notices for the compiler libraries and Godot's third-party parts, four small gaps. A credits task after package 8 [AL-27].
6. The private itch page with a key (A264.2). `butler` and `tools/ship/upload.sh` are on the machine. **The login and the upload need the owner's explicit go at that moment.**
7. One outside player; then the alpha enters main as ONE squashed commit (A264.1) and the old branches are deleted.

Not required for it, the owner's call: the singing organ's rules and the downloaded scenery (both decided, A275, planned after package 8); the trailer; the sound fixes if the owner prefers to ship with today's sound.

## Waiting on the owner (tracker rows in brackets)

1. Play package 8 when it exists [ALPHA-PLAY]. Before it, at their machine: the fight films [AL-14] and the body-limits clip [AL-21] (addresses above).
2. Linux only first, or wait for the Windows package; and who tests on Windows [D-63].
2a. From the licence check: how the six menu pictures were made [D-65]; accept the font licence and the usual software licences [D-66, Claude recommends yes].
2b. Play the five short fights and mark each fun or boring [AL-23] (command in the table above); yes or no to four fight changes the stress test tried: open bite three times as hard, a blow hurts only its target, mound bitten twice as often at half damage, spines three times as strong [D-64]; Claude recommends yes, yes, no, yes. Accepted ones go into the package after 8.
3. Pause screen: icon, testers' address, full name in the credits [D-52]. Page: `http://127.0.0.1:8765/shell/build/parts-review/pausa-icono/index.html`.
4. Sound: pick A, B or C in three rows [AL-15]: `http://127.0.0.1:8765/sound-ear/build/parts-review/sonido/index.html`.
5. The capture on their graphics card, to pick clear, soft or rich [AL-9]: `cd ~/Desarrollo/cpore-wt/valley-look && __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only bash build/gpu_look_capture.sh`. Nobody has seen the daytime fix on a real card.
6. How testers send notes [D-46]; alpha length [D-42].
7. Trailer [AL-20]: which music by ear (eleven versions on `http://127.0.0.1:8765/cinematics/build/trailer-3/index.html`), is the lost mound strong enough, is the ending a yes.
8. May the game-ready copies of the six CC BY scenery files be committed with their credits [D-60].
9. Start-screen galaxy [D-50] `http://127.0.0.1:8765/start-galaxy/build/parts-review/pantalla-inicial/index.html`; five small creator removals [D-51] `http://127.0.0.1:8765/creator-int/build/parts-review/creador/index.html`.
10. Six stray files in `~/.local/share/primigenia` (four logs of 2026-12-25 00:22 to 00:24 in `logs/`, two empty folders in `test-user/`), left by an agent's slip: remove or leave. Three old packages beside package 7 (`primigenia-linux`, its zip, `sin-ojos`, about 650 MB): remove or leave. Nothing is deleted without their yes.
11. Older open decisions: licence strictness and two CC BY jaws [D-43]; Claude's choices in A259.7 [D-44]; cinematic for later friends [D-45]; three CC0 packs [D-47]; bones as scenery [D-48].
12. Off-project, asked on 2026-12-25 and not started: the exercise app (barrapp): a local hook that recognises exercise videos, referees for bench press and squat, weight detection. It belongs in that project's own session.

## Queue after package 8 (no new task while more than three finished branches wait to merge)

1. Fixes from the owner's play of package 8.
2. The singing organ's rules (A275.4 to A275.6, AL-22): `docs/briefs/voice-organ.md`. Needs a stage version bump of its own.
3. Scenery from the downloads (A275.1, AL-25): `docs/briefs/scenery-downloads.md`; committing the copies waits on [D-60].
4. Sound fix task, after the owner's picks [AL-15].
5. In-play faults (below): launched 2026-12-26, see the table.
6. The night of automatic play, the Windows check, credits, the itch page (see the road above).
7. Trailer filming tool (`docs/plans/trailer.md`), never ahead of the alpha queue. Build scripts are outside the repo in `~/Desarrollo/cpore-refs/trailer/`; music licences in `~/Desarrollo/cpore-refs/trailer/music/LICENCES.md`; no audio is committed.

## The package to play today

**Package 7**, Linux only: `cpore-wt/alpha-candidate-4/build/ship/package-7/primigenia-linux.zip` (sha256 `226f8681…c6e5`), `integration/alpha-candidate-4` at 1a940657. The owner played it on 2026-12-24: "now the game is actually funny", then got stuck at the mound (fixed since).

Goldens: candidate 4 `4015 013f320e700c9997`; candidate 5 `4152 d8ed229c5fdfc50f`; candidate 6 interim `3136 1a1596cce38fdeb5` (the final one is recorded once, after the cinematics). Stage version 11, snapshot 27; the bump to 12 happens once at the end of package 8. **Next free event id 44. Next decision id A278.** Decisions of this session: A262 to A277. Next tracker ids: test AL-28, decision D-67.

## Known faults to fix next (Claude's list)

In play: the starter's legs overlap by up to 2.6 cm when moving; the trot may feel frantic at speed; the mound collapses in one frame; no swim pose; foot sliding never measured; something invisible holds the player 14 to 24 m from the giant; clicking home from the foot of the crags finds no path; the egg hatched after evolving is plain white; a guard just inside the 40 m line can bite a player just outside it; raider parties on their way to the herd or the nest bite beyond 40 m (by design, the owner was told). Creator: a horn whose base is hidden sits 5 px off the pointer; on fitted legs the ring of controls centres on the hip; creator bot seed 30 broke before the limits and may still. Sound: see the sound page's list (fight sounds far under the ambience, the roar restarts every 2 s, five silent moments).

## Licence state

- Public main is clean. The local alpha branches carry the old jaw picture and tables in their history (`~/Desarrollo/cpore-refs/audit-2026-12-24/delete-git.md`): **never push them**; the alpha enters main as ONE squashed commit made from the candidate the owner has played and passed (A264).
- `ui/cinematics` still holds those files in its tree: package 8's merge must leave none of them in the merged tree, and that branch is never published as it is.
- Accepted licences: CC0, public domain, CC BY, each author credited; nothing ripped from commercial games or films, not even as reference (A249.3). Paid music libraries only by the owner's own hand, trailer only (A276).

## Disk, backups, pushes

- **23 GB free at 00:35 on 2026-12-26** (34 GB at 17:00). It swings with the owner's other project (`~/Desarrollo/alterna/`, 4.5 GB model files). Our build folders: candidate 6 4.5 GB, cinematics 1.6, creator-limits 1.5, combat-pass 1.1. The package 8 agent stops before the release build if less than 10 GB are free.
- On GitHub (A267; owner 2026-12-26 "Push the rest of changes"): main `claude/v0.1-restore` with the docs, and clean snapshots, one commit each over main, never the branches themselves. As of 2026-12-26 12:10: `alpha` = `integration/alpha-candidate-6` at 20668191 (holds the cinematics merge, untested; the helper's licence, key and path checks passed, and Claude looked at the pictures and data it adds); `alpha-wip/fight-stress` = `fix/combat-pass` at cd8b2669; `alpha-wip/sound-ear` = `audio/sound-ear` at 9b42bba6 (its 14 candidate sounds are synthesised by our own script); `alpha-wip/singing-organ` = `art/singing-organ` at 625f1672; unchanged: `alpha-wip/creator`, `alpha-wip/creator-shape`, `alpha-wip/save-resume`, `alpha-wip/start-galaxy`, `alpha-wip/pause-icon`. Refresh `alpha` again when package 8's final commit exists. Helper: `bash ~/Desarrollo/cpore-refs/audit-2026-12-24/publish_snapshot.sh <local branch> <remote branch> --push`, run from `/home/diego/Desarrollo/cpore`; it stops on a conflict in a doc that both main and the branch changed: make main's copy equal to the branch's first.
- Backup of every branch as of 2026-12-24: `/home/diego/Desarrollo/cpore-all-2026-12-24.bundle` (same disk; older than candidate 5 and 6).
- Owner pages: one server, port 8765, rooted at `cpore-wt/`, pid in `cpore-wt/_agent/pages-http.pid` (restart after a reboot: `python3 -m http.server 8765 --bind 127.0.0.1 --directory /home/diego/Desarrollo/cpore-wt`).

## Web page

https://diegoatencia.dev/primigenia/ (site repo `alektebel.github.io`; work tree `/home/diego/Desarrollo/alektebel.github.io-primigenia`). The egg clip there shows a Garfio as the thief; replacing it needs the owner's word. Fetch and rebase before any push: the owner pushes other work to the same branch.

## Learned (keep)
- An agent's alarming finding is passed to the owner only after the agent has shown the thing itself (a picture, a count), not a conclusion drawn from a file that failed to load: on 2026-12-26 "the raiders had no jaw in every package" went to the owner and was wrong an hour later.

- Agents run ONE Godot at a time, look at `free -g` first and wait under 4 GB; a timeout or a silent death is load before it is code. The machine froze on 2026-12-25 at 03:28 under load over 50 with five agents running.
- An agent that starts a long test list in the background must wait for it in the foreground: on 2026-12-25 a hung test (`click_peck_test`, counting frames while the island loaded) held package 8 for two hours unseen. When the owner asks for state, look at the worktree's newest log times, not only at the last report.
- A test that counts "who did it" must read the list before the tick, not after (two false alarms on the 40 m line).
- After a reboot every pid file is stale: never kill by it. Scratch files go in the worktree's `build/`, never `/tmp`. Every Godot run by an agent needs isolated user data; one agent's early runs wrote into `~/.local/share/primigenia`.
- The owner's renderer (Forward+) and the agents' (software) disagree on light and textures: anything about looks needs the owner's capture.
- `tools/feedback/notes.py` needs `--dir ~/.local/share/primigenia/feedback/notes` on this machine. Read only.
- Before deleting anything: the exact list, the owner's yes, a push or backup first.
- `pkill` in any form stays forbidden.

## After the alpha

Queue in `docs/briefs/review-followups.md`: creature review from 27 (Odrero), wings, Babosa, pond life, the spitting gland (A272), the rest of the design's attacks, hostile review items 6, 8, 9b, 10.
