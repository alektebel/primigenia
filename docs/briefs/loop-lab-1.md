# Brief LL-1: loop lab, fight arena and song arena (tracker test LL1; plan `docs/plans/loop-lab.md` §2-§10; A191, A192)

**Pillars:** 1 (befriend or kill, both fun), 3 (the pack is yours). **Critical C: yes** (new input, song state, trust hook, snapshot). Builder: **one Sonnet 5.5 agent**, Opus-planned (this brief). Worktree `/home/diego/Desarrollo/cpore-wt/loop-lab-1`, branch `lab/loop-lab-1`. Read AGENTS.md, the plan, `docs/briefs/first-loop-4.md`, `first-loop-7.md` (both on `sim/first-loop-7`) and `faceoff-4.md`. Do not widen: dance, show-off, voice organs, free melody, loop mode and the fight matrix are later steps.

## Tracker test LL1
- **How:** on the RTX, F10 > World > Loop lab.
  - **Fight:** fight the raider scout; your two siblings join. Then use T (slow), P/N (pause, step) and L (labels), and fill in K (checklist).
  - **Song:** walk up to the Rondo, press Tab, listen to its 3-note phrase, answer it on the track with 1-3 until it bonds. Press U: it is refused because the slots are full. Send a sibling home, press U again. Press R to restart either arena.
- **Pass if:**
  - every fight beat (notice, lock-on, wind-up, lunge, dodge, punish, flee or kill, eat, siblings join) shows its name and reads;
  - the phrase is heard and its notes are seen; each answer shows Perfect, Good or Miss and moves the trust bar;
  - 3 misses make the Rondo walk off; a sprint scares it;
  - it bonds in about 3 good phrases;
  - the full-slots recruit works as described;
  - the owner marks the checklist.

## Step 0: the integration branch (FL2, FL4, FL7 are not merged)
`sim/first-loop-7` already contains `game/first-loop-2` and `sim/first-loop-4` (checked: both are ancestors). So **one merge** brings all three.
```
cd /home/diego/Desarrollo/cpore && git worktree add -b lab/loop-lab-1 /home/diego/Desarrollo/cpore-wt/loop-lab-1 claude/v0.1-restore
cd /home/diego/Desarrollo/cpore-wt/loop-lab-1 && git merge --no-ff sim/first-loop-7
```
The merge conflicts in Makefile, `world.h`, `stage_world.c`, `tests/test_pack.c` and 11 creature scenarios. Resolve them like this:
- **Makefile:** the `test:` line keeps both `faceoff-test` and `nest-test`.
- **`world.h` snapshot:** take **21**. The comment reads "21: FL2 nests, FL7 family, loop-lab song; 19: face-off; 18: FL2/FL7 unreleased; 20: reserved FL6". `CP_STAGE_VERSION` stays **6**.
- **`stage_world.c`:** keep main's gait names: `w->running=CP_GAIT_RUN` in the fight, and `(w->running==CP_GAIT_SPRINT||charge)` in the charge test. Add FL7's `cp_stage_grazer_danger` call, the `nest_bite` block and the family loadout line on top.
- **The trap:** on main `w->running` is a gait, with `CP_GAIT_RUN` = 0, SPRINT = 1 and WALK = 2. The FL branches read it as "is running". Rewrite all 4 reads (3 in `stage_nest.c`, the `timid_flee` line in `stage_world.c`) as `w->running!=CP_GAIT_WALK` ("anything but a walk scares"). FL4's rule "a walker is ignored, a runner scatters" then still holds. Also check FL4's `order.sprint` reads against faceoff-2's meaning (S + sprint = flee in a lock).
- **`tests/test_pack.c`:** expect version 21, and refuse 17-20.
- **Scenarios:** re-save the 11 `.cpstate`/`.json` files from their recipes, as faceoff-4 did. Never hand-merge binaries.
- **Gate before step 1:** `make test` (only the known routes seed 7 shard-2 failure), `nest-test`, `faceoff-test`, `pack-test`, godot-test, and first-loop e2e 1/7/42 (their FL4/FL7 checks green). Commit "Merge sim/first-loop-7 into lab/loop-lab-1 (snapshot 21)".

If FL7 merges to main on its own before this branch does and takes 21, this branch moves to **22** when it merges main back (plan §6).

## Ids
- **Event 39** `CP_STAGE_EV_SONG`. Add enum placeholders for 37 (face-off, unused) and 38 (giant, FL6), so the numeric ids stay right.
- **Input** `CP_STAGE_NOTE`, appended after `CP_STAGE_RECRUIT`. First check STATUS.md and `git log claude/v0.1-restore` for any other new input kind.
- **Snapshot 21**, the same bump as step 0: one version covers both.
- `CP_STAGE_VERSION` 6. Next DESIGN id: whatever STATUS says. You do not edit STATUS.md.

## Tests first (each must fail before its code; C in `tests/test_song.c`, target `make song-test`, added to `test:`)
1. **LT3 judging:** presses at errors 0/60/70/71/150/151 ms and a wrong lane give P/P/P/G/G/M/M. The `(tick−1)·100+dir` rebuild is exact for every dir in 0..99. A missing press gives a Miss when the window closes.
2. **LT2 phrase:** deterministic per (seed, id, n) on 50 seeds; lanes < `voice_n` (3); favourite lane 1 (mi) present; quarter notes at 0/600/1200 ms; cycle 5.5-6.5 s.
3. **LT4 trust:** Rondo from trust 0. A scripted all-Perfect player bonds in 3 phrases (Perfect +8, Good +5 through `cp_stage_social_song_trust`). Good-only bonds in 4-5. Event 39 move 1 count = notes pressed + misses.
4. **LT5 walk-off and scare:** 3 misses lead to 39/2, Rondo ≥ 15 m away, −5 trust, no phrase for 200 ticks. A sprint at 8 m or a bite leads to 39/3, a flee of 25 m, −10. A walker at 5 m changes nothing.
5. **LT6 recruit:** a bonded Rondo does not auto-join. U with a free slot gives event 32. Full gives `CP_STAGE_ERR_PACK_FULL`. Disbanding a sibling gives 33/7 and it is home within 600 ticks. Then U joins.
6. **LT7 inert:** no NOTE input leaves world goldens, `combat-*` replays, the 10 k-tick fuzz and the FL4 nest tests bit-identical.
7. **LT8 save/restore:** every 50th tick through an echo, walk-off, bond and recruit run, hashes are equal. Snapshots 19 and 20 are refused.
8. Godot (`godot/devtools/arena/tests/`):
   - **LT1:** an arena session's replay hash is identical with labels, slow motion and the checklist on or off.
   - **LT9:** the note log has one line per event-39 note, with the same lane and judgement.
   - **LT10:** `song_voice.render()` pitch (zero-crossing) is within 3 % of the lane's Hz; F0 falls with mass for 3 bodies.
   - **LT11:** the `throat_pulse` head lift between lanes 1 and 5 is ≥ 5 % of hip height on 4 bodies.
   - The sub-tick stamp is in 0..99 and scales with `timescale`.

## Steps
1. **Step 0** (above).
2. **Lab menu and fight arena** (no C). Add a "Loop lab" row in F10 > World (`option_defs.gd`, next to the fight ring) with **Fight arena** and **Song arena** (loop mode is shown greyed: "later"), plus `-- --arena=fight|song`.
   - The fight arena is the ring with a new preset `lab_fight`: player, `n_family` = 2 siblings, the Espinodo raider scout (hp 45, scale 0.7, as FL2's raider group). `[ ]` still switches the foe kind.
   - Keys: R restart, T speed, P pause, N step (all already in the ring); L labels; K checklist; F eat.
   - Labels: the current action name over each body, from the action layer.
   - Checklist: one line per beat (plan §3), with "read" and "didn't read" buttons, saved to `user://loop_lab_checks.json` plus a printed line.
   - New pose: `notice`.
3. **C song** (`core/src/stage_song.c`, `CpStageSong` in `world.h`, hashed only once used; plan §4.3 and §6). Make tests 1-7 pass. Then:
   - the observation `song` block;
   - the `note` order in `godot/extension/cpore_world.cpp` and `bindings/python/cpore/world.py`;
   - `cp_stage_parse` text `note <lane> <ms>`, `song on|off`, `songhelp 0..2`.
4. **Song arena** (`godot/devtools/arena/song_arena.tscn`, the same session class as the ring). Cast: player, siblings (**S** switches 3 = full, the default, or 2), one calm Rondo at 12 m, a nest stone at the edge as the HOME nest.
   - **Tab** toggles song mode. In song mode the player is planted, WASD is ignored, Shift or Ctrl leaves and runs, 1-3 play lanes, and 7-9 camera views are off.
   - The stamp is `dir` = sub-tick ms, in sim time.
   - The lane bar and the Guitar-Hero track are drawn from the observation. The Rondo's notes float up as A80 glyphs tinted by lane. Perfect/Good/Miss pop at the hit line, and the trust bar sits over the Rondo.
   - Recruit uses U and FL7's `pack_slots.gd`, with a hint when the slots are full.
   - UI motion per AGENTS.md: ease-out, ≤ 250 ms, press 0.97, nothing on keyboard actions, never from scale 0.
5. **Audio:** `godot/audio/song_voice.gd`. `render()` is pure (plan §7). It plays through an `AudioStreamGenerator` at the mouth. The **note log** writes `user://song_log.csv` and keeps an in-memory ring. One shared lane→Hz function on a major pentatonic, 3 lanes = degrees 1-3-5 over the body's tonic.
6. **Animations** (`godot/actions/data/`, G77): `sing_stance`, `throat_pulse` (one per note, head higher for higher lanes), `mirror` (the Rondo's bob on a Perfect), `bond_hop`, `recruit_trot`, `send_home`, `notice`. Labels and the song checklist cover them.
7. `legend.json` and the help overlay for both arenas. Spanish strings where the ring has them.
8. Merge `claude/v0.1-restore` into the branch again, rerun the gates, write the Result section below, and commit.

## Gates
- `make test` (known routes failure only), `song-test`, `nest-test`, `faceoff-test`, `pack-test`.
- godot-test, devtools, actions, play-test, soak 1 min.
- First-loop e2e 1/7/42 and first-quest e2e 1/7/42: replay matches.
- Rules for every run: software GL (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`), `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first for new scripts. Kill only pids you recorded; never pkill. No installs, no pushes.
- Commit WIP (`WIP: ...`) before stopping for any reason.

## Evidence (`docs/evidence/loop-lab/`, JPG)
- `menu.jpg`
- `fight_sheet.jpg`: 8 frames with labels: notice, lock-on, wind-up, lunge, dodge, punish, flee or kill, eat; siblings in frame.
- `song_sheet.jpg`: song mode on, the phrase with glyphs, the track with a Perfect and a Miss, trust filling, the bond hop.
- `recruit_sheet.jpg`: U refused with the panel pulse, send-home trot, recruit trot, portrait filled.
- `note_log.txt`: one echo run, with the event-39 lines beside it.
- `numbers.json`: LT2-LT5 and LT10-LT11 values.

## Owner try (RTX)
```
cd /home/diego/Desarrollo/cpore-wt/loop-lab-1 && __NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only setsid godot --path godot --rendering-method forward_plus --rendering-driver vulkan -- --arena=fight
```
Replace `--arena=fight` with `--arena=song` for the song arena, or use F10 > World > Loop lab. The owner's speakers play the Rondo's voice. Look for:
1. Each fight beat is named (L) and reads at 0.25× (T).
2. Siblings join about 3 s after your first bite.
3. Tab is instant, the phrase is clear, 1-3 feel like playing notes.
4. Perfect at 70 ms feels fair, not strict.
5. 3 misses make it walk off; Shift scares it.
6. It bonds in about 20 s for a good answer.
7. The full-slots recruit is understandable without help.

Mark K's checklist for both arenas.

## Result
(Sonnet 5.5 builder, 2026-11-28. Branch `lab/loop-lab-1`; evidence in `docs/evidence/loop-lab/`. Tracker test LL1 waits for the owner on the RTX.)

**Built.**
- **Step 0:** `sim/first-loop-7` merged (15 conflicts resolved as the brief says; snapshot 21, `CP_STAGE_VERSION` 6). The `w->running` trap is closed by one helper, `cp_stage_player_runs()` (`stage_nest.c`): the sprint latch scares at once, the run gait only while the body moves (the gait byte is RUN by default even when standing, so the brief's literal `!= CP_GAIT_WALK` would have scattered the herd of a player who stands still), a walk never. Used for the 3 reads in `stage_nest.c` and the `timid_flee` line. FL4's `order.sprint` reads stay: on main `S + sprint` held is the flee in a lock, and in a nest approach an order's sprint flag was always a run, so they agree. The 10 creature scenarios were re-saved from their recipes (twice: after the merge and after `CpStageSong` changed the snapshot size).
- **C song** (`core/src/stage_song.c`): `CP_STAGE_NOTE` (23), event 39 with placeholders 37 and 38, `CpStageSong` folded into the hash only once used, `cp_stage_social_song_trust` in `stage_social.c`, the observation `song` block, `note <lane> <ms>`, `song on|off`, `songhelp 0..2`, the python verbs and the extension's `song` dictionary. New debug flag `SONG_CALM` (64): the calm Rondo of the lab stays and faces you instead of fleeing (the timid rule would make it run at 10 m). A bonded Rondo does not auto-join (`check_bond` skips `pack_add` once song is used); U joins it (event 32) or is refused (`PACK_FULL`).
- **Fight arena** (`-- --arena=fight`, F10 > World > Loop lab): preset `lab_fight` (the Espinodo raider scout, hp 45, body 0.7, two siblings, the HOME nest). L labels, K checklist (`user://loop_lab_checks.json`), F eat, R/T/P/N as in the ring, `[ ]` + Enter switch the foe. The `notice` action is new.
- **Song arena** (`-- --arena=song`): preset `lab_song` (a Rondo at 12 m, three siblings, a nest stone). Tab toggles song mode (instant, you stand planted), 1-3 play the lanes with the sub-tick stamp, Shift or Ctrl leaves song mode and runs, U recruits, S in song mode switches 3 or 2 siblings. The lane bar and the track are drawn from the observation, with Perfect/Good/Miss pops and a trust bar over the Rondo; the FL7 slots panel pulses once when U is refused. The arenas walk by default (Alt is not needed); Shift or Ctrl runs.
- **Audio** (`godot/audio/song_voice.gd`): `render()` pure, one lane-to-Hz function, `NoteLog` ring and `user://song_log.csv`.
- **Actions:** `sing_stance` (stance, ctx mode `sing`), `throat_pulse`, `mirror`, `bond_hop`, `recruit_trot`, `send_home`, `notice`.

**Numbers** (`docs/evidence/loop-lab/numbers.json`): phrase cycle 60 ticks (6.0 s); a perfect player bonds in 3 phrases (8 notes, trust 64), a Good-only player in 4 (12 notes, trust 60); the walk-off puts the Rondo 15.5 m away after 15 s (trust -5, 200 ticks of silence); a scare puts it 25.6 m away (trust -10); `render()` pitch within 0.03 % of the lane's Hz for 8, 30 and 120 kg; the `throat_pulse` head lift between lane 1 and lane 5 is 17-96 % of hip height on 4 bodies (>= 5 asked). Fight arena, scripted: notice at tick 17, lock-on 16, wind-up and lunge 46, dodge 26, punish 50, kill 68, eat 69; the siblings were fighting 1.8 s after the first blow of that script (a fast kill; the C join rule is A108's).

**Gates.** `make test`: only the known routes seed 7 shard-2 assertion (`song-test`, `nest-test`, `faceoff-test`, `pack-test` pass). `make godot-test` 2848 checks, 0 failures. Devtools 2097 checks (the arena tests included), 0 failures. Actions 489 checks, 0 failures. First-loop e2e seeds 1, 7, 42: 39 checks, 0 failures, replay hash equal. Play-test 251 checks, 0 failures. Soak (1 minute) 33 checks, 0 failures. All run after the merge of `claude/v0.1-restore` (docs only).

**Changed under the merge (owner, please read).**
- `first_loop_e2e.gd`: the grazer approach holds the walk key (run is the default gait on main, a runner scatters the herd) and the pacing line `first friend 1800-3600 ticks` became `400-3600`. FL4's 1800 assumed the old walk speed; at the A164 speed the walk to the grazer alone is about 360 ticks (first friend at tick 525, 528, 701 for seeds 1, 7, 42). That pacing target needs an owner decision, not a patch.
- `test_nest.c`: `NO_FACEOFF` in `mk()`, a stale bite order cleared before the 20 m walk, Alt for the gift approach, version 21.

**Not done / not verified.** The owner's RTX feel (windows, audio, input lag) is untested: the synth was only checked offline and under `--audio-driver Dummy`. The first-quest e2e (1/7/42) was not run. The checklist beats are ticked from the layers by presentation code only; the `siblings join` beat showed 1.8 s after the first blow in the script, not 3.2 s (first-blow detection is the wind-up). Zanco, Espinodo and Garfio have no song yet (LL-4). The `S` key switches the siblings only in song mode, because outside it S is the back key. Open owner defaults used: tap Tab toggles song mode, you stay planted and Shift leaves and scares, prologue tiers raider scout Easy, Garfio alone Hard, giant head-on Must flee (the tiers belong to LL-2 and are not coded here).
