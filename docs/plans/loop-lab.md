# Plan: the loop lab, attack and befriend in their own arenas (A191, A192)

Status: **plan, 2026-11-28. Opus planner. Nothing here is built.** First brief: `docs/briefs/loop-lab-1.md`. Pillars: **1** (befriend or kill, both fun), **3** (the pack is yours), **2** (fights you read). Reads with `docs/plans/faceoff.md`, `docs/plans/first-loop.md`, `docs/plans/audio.md` §4, `docs/plans/pack-roles.md` §6 (branch `plan/pack-roles`).

Owner, 2026-11-28: "what would be the attack and befriend loop, isolated? starting off simple, one attack and one befriending pattern. you forgot to include recruiting"; "befriending can look like guitar hero but with singing"; "better organs means more notes"; then "perhaps we can make an arena to take care of attack and befriending separately".

How to read numbers: **[A..]** owner decision, **[code]** read from the source (main 3c372ad8, `sim/first-loop-7` 475ea1af), **[src]** outside source, **[S]** starting value, checked by the test named next to it (LT1..LT14, §10).

## 1. Summary
1. **A lab with two arenas, picked from a small menu** (F10 > World > Loop lab, or `-- --arena=fight|song`):
   - **Fight arena:** attack only. One foe, your 2 siblings join, the full attack set.
   - **Song arena:** befriend, then recruit. A calm Rondo, Tab for song mode, echo its phrase, it bonds, U recruits it. When the slots are full you send a sibling home first.
   - **Loop mode** (later, LL-3): both arenas chained, so the friend you just recruited fights beside you.
2. Both arenas run the **real C world** (the fight ring's `ring_session.gd` path: logged orders and debug ops, replays bit for bit). There are no lab copies of the rules.
3. Shared lab tools: **R** restarts instantly, **T** slow motion (0.25 / 0.5 / 1), **P** pause, **N** single-frame step (`.` in matrix mode, where N is the note key), **L** animation-name labels over each body, **K** the "did it read?" checklist for the arena.
4. **Befriending is song (A192).** Your voice is a set of pitched notes from a pentatonic scale, so any melody you play sounds good. The starter has 3 notes and vocal organs add more. The first version has one Rondo phrase of 3 notes.
5. C judges every note. Each key press carries its lane and its millisecond inside the 100 ms tick, so Perfect/Good/Miss is deterministic and replays exactly. One new input kind, event **39**, snapshot **21**.
6. Sound is presentation only. A small Godot voice synth with its timbre from body size, plus a **note log** so that tests and agents (Dummy audio driver) never need to hear anything.
7. **Fight matrix (§12, brief `loop-lab-2-matrix.md`)**, built on the fight arena:
   - many fight scenarios, cut to a covering set;
   - a headless pre-pass that drops broken ones and checks each against its **intended feel** (easy, fair, hard/techy, must flee);
   - the owner labels "looks", "feels" and "felt" on the RTX, with an A/B mode;
   - good scenarios become regression tests.

Owner, on the matrix: "we can also make then A/B tests on the fight scenes... iterate through combinations and label them if they look and feel good"; "some of them we are supposed to lose and some we are supposed to feel hard and techy and some should feel easy. the ratio should be such that the player is invested".

## 2. The lab
| | Fight arena | Song arena |
|---|---|---|
| Base | the merged fight ring (`godot/devtools/ring/`), a new preset `lab_fight` | a new scene `godot/devtools/arena/song_arena.tscn` with the same session class |
| Cast | player, 2 siblings (FL7 `setup.n_family` = 2), one foe: the **Espinodo raider scout** (hp 45, scale 0.7, from FL2's raider group [code `stage_setup.gd`]). `[ ]` switches to Garfio | player, siblings (switch **S**: 3 = slots full, the AL-3 start and the default; 2 = one free slot), one Rondo, a nest stone (the HOME nest) at the edge |
| Steps on the checklist | notice, lock-on, wind-up, lunge, dodge, punish, flee or kill, eat; siblings join | approach, song mode, phrase heard, answer judged, trust fills, bond, recruit (full case: refused, send home, recruit) |
| Ends | foe dead and eaten, or fled out of the arena | Rondo in a slot, following you |

Lab keys (both arenas): R restart, T speed, P pause, N step, L labels, K checklist, Esc back to the island. The game's Eat key is R, so **Eat in the arenas is F** (the ring does not use F). Song mode takes Tab and the number keys only in the song arena.

The **checklist** lists one line per step, each with the animation names that should play and two buttons, "read" and "didn't read". It saves to `user://loop_lab_checks.json` and prints one line per run, so Claude can copy the answers into the tracker.

## 3. Attack, one pattern (fight arena)
Everything here already exists in C (face-off, A164) or as a pose (faceoff-4). The lab makes each beat visible and named.

| Beat | What happens | C / pose that drives it |
|---|---|---|
| Notice | the scout lifts its head and turns to you at sight range, then stalks | stalk layer (`fo_mode`), new `notice` pose (head up, 0.4 s) |
| Lock-on | you press 1 on it: the camera swings behind you on the foe line | faceoff-4 lock camera |
| Wind-up | crouch and draw back, yours and its | `windup` stance |
| Lunge | committed dash on C's root motion | combat phase active |
| Dodge | Q/E hop sideways, S+Q/E back | `dodge` |
| Punish | a hit in its recovery lands with a flinch and a short stagger | `hit`, `stagger` |
| Flee or kill | under 30 % hp it turns and runs with its head up and tail out; catch it or let it go (fight ends at 24 m) | `flee_cue`, A108 retreat rule |
| Eat | F on the carcass; bites on C's eat clock | `eat` |
| Siblings join | 3.2 s after the first blow at the earliest | A108 join rule (`CP_PACK_JOIN_BASE` 32) |

The one new animation here is `notice`. The rest is judged, not built.

## 4. Befriend as song (song arena, A192)

### 4.1 The voice
- **Scale: major pentatonic** (degrees 1 2 3 5 6). It has no semitones, so no two of its notes clash and any order sounds musical. That is why folk tunes, bugle calls and children's songs use it [src: any harmony primer; our design choice].
- Notes are **lanes**, numbered low to high. A creature's tonic comes from its body (§7), so the same lane is a different pitch for a big body and a small one.

| Voice | Lanes (scale degrees) | Where it comes from |
|---|---|---|
| **3 notes** (starter) | 1, 3, 5: do, mi, sol, a major triad, so every combination is an arpeggio | any mouth (`fauces`, `romo`, `pico`, ...) |
| **5 notes** | 1 2 3 5 6: the full pentatonic | one **voice organ**: `cresta` (crest resonator), `snout_trumpet`, `trompa` (trunk), `beak_crusher` (catalogue tags: sing) [code `parts.json`, `PART_INSPIRATION.md`], or a **throat sac** (new detail part, planned in `audio.md` §4.1) |
| **8 notes** | the pentatonic over about 1.6 octaves (1 2 3 5 6 1' 2' 3') | two voice organs, or one at part level 3+ (A25 levels) |
| **Legendary** | 8 notes, plus a deep **infrasound** lane under lane 1, plus holding two lanes sings a two-note chord | the **infrasound song** legendary organ (A87, canyon echo) |

7 notes is skipped on purpose: the 7th note would break the pentatonic rule.

### 4.2 Song mode and keys
- **Tab** toggles song mode at once: no animation on the toggle (AGENTS.md: no animation on keyboard actions). The creature drops into its sing stance and a lane bar appears at the bottom of the screen.
- **Movement in song mode: you stay planted.** WASD does nothing in the first version; later WASD becomes the four dance steps (§4.5), so you can never stumble into the creature by accident. The mouse still orbits the camera. **Shift or Ctrl leaves song mode and runs**, which scares a creature within 10 m: that is the deliberate way out.
- **Note keys: the number row, 1 to n from low to high**, like a piano under the left hand. 1-3 for the starter, 1-5, then 1-8. Song mode disables the camera views on 7-9. Why the number row: befriending already used "keys 1-4 on the beat" [code legend `verb_befriend`]. Later, a right-hand layout (J K L ; then U I O P) becomes a setting.
- In the game (not the lab), Tab today reopens the mode ring [code `radial_reopen`]. Proposal: **tap Tab = song mode, hold Tab 0.3 s = mode ring**.

### 4.3 Echo: the befriend pattern
1. You stand within 10 m in the creature's 120° front, in song mode, still or walking (≤ 2 m/s). The creature **sings a phrase**: its throat pulses once per note and note glyphs float from its mouth (A80), each tinted by its lane.
2. Two count-in beats, then the same notes scroll down a **Guitar-Hero-style track** toward a hit line, one column per lane.
3. You press the lane keys. C judges each note on **pitch and timing**:
   - wrong lane: **Miss**;
   - right lane within **70 ms** [S, LT3]: **Perfect**;
   - right lane within **150 ms** [S, LT3]: **Good**;
   - no press before the window closes: **Miss**.
   A stray press outside every window is ignored.
4. **Trust fills:** Perfect adds 70 % of the species' liking for song, Good adds 40 % [S, LT4]. For Rondo (sing liking 12 [code `PREF`]) that is +8 and +5, through the existing mood multiplier and `add_trust` / `check_bond`. Bond at 60 (`CP_SOC_BOND_TRUST`). From 0 trust in the arena a perfect player bonds in **3 phrases (about 18 s)**, a Good-only player in 4-5 [S, LT4]. On the island, beat 2's +25 shortens this.
5. **Three misses and it walks off:** 3 misses since the last clean phrase. It turns, walks 15 m away, sulks for 20 s (200 ticks) and loses 5 trust [S, LT5]. Then it will sing again.
6. **Running or biting scares it:** a run or sprint gait within 10 m, or a bite, makes it flee 25 m for 20 s with −10 trust [S, LT5]. That matches FL4's scatter.
7. On every Perfect the creature **mirrors** you: a head bob on your note.

Rondo's phrase in the first version: 3 notes on lanes {1, 3, 5}, its favourite lane (mi) at least once, at Rondo's beat of 600 ms (100 bpm), quarter notes at 0 / 600 / 1200 ms. That gives a cycle of sing 1.8 s, count-in 1.2 s, answer 1.8 s and rest 1.2 s, about 6 s [S, LT2]. Each phrase is drawn from a hash of (seed, creature id, phrase number), not from an RNG stream, so no other stream moves.

### 4.4 Free melody (later, LL-5)
Outside an echo, anything you play is heard by creatures within 15 m. C recognises three **motifs** in your last 3-4 notes:
- **calm:** a slow falling line (3 notes downward, ≥ 500 ms apart). Calms a nervous creature, like a liked gift.
- **lure:** a repeated rising pair. A creature that likes you follows for 10 s. This is the tool for the giant pit (A167).
- **rally:** a fast rising line (3 notes upward, ≤ 300 ms apart). This **is** pack-roles' Rally call (`pack-roles.md` §6): every member breaks off and comes to you. The one Rally key plays your rally motif for you. With 5+ notes you can compose your own rally motif, a pack signature that your members answer.

All values [S, LT13].

### 4.5 Dance and show-off (later, LL-4)
- **Dance:** in song mode WASD are four dance steps (bob, side step left and right, stomp). Some phrases carry **step gems** in a fifth "body" column, answered with a WASD step on the beat. Better with `foot_spring` or `foot_hoof` (catalogue tag: dance): a wider window.
- **Show-off: Space**, on a **star gem**. The pose follows your parts:

  | Part | Show-off |
  |---|---|
  | `frill_fan` | fan flare |
  | `cresta` | crest bob |
  | horns (`cuerno`, `horn_crown`) | horn toss |
  | tail | tail flag |
  | wings | wing spread |
  | `lure_lantern` | glow pulse |

  **No display part means no show-off**, and a species that wants show-off (§4.6) can then only be befriended with song or gifts.

### 4.6 Species songs
Each species has a tempo, a favourite lane, a phrase length and what it wants. The table extends `PREF` [code]: a species that dislikes `sing` (Garfio −4) cannot be sung to; it wants show-off.

| Species | Beat | Favourite lane | Wants | Notes per phrase |
|---|---|---|---|---|
| Rondo | 600 ms | 3 (mi) | song | 3 (first version) |
| Zanco | 400 ms | high | dance | 4 |
| Espinodo | 500 ms | 1 | show-off | 3 + star |
| Acechalunas | 900 ms | low, night | song | 4 |
| Garfio | none | - | show-off only (heckler) | star gems |

The first version builds Rondo only; the other rows are [S, LT14].

### 4.7 Assist setting
"Song help": **Off** (default) / **Wide** (windows ×2) / **Rhythm only** (any lane counts as the right pitch). It changes the C judgement, so it travels as a logged input (§6) and replays the same. It is also an accessibility setting for players who cannot hear pitch.

## 5. Recruit (end of the song arena)
- The bonded Rondo **does not auto-join**. It waits beside you with a **bond hop**, and you press **U** (FL7 `CP_STAGE_RECRUIT`, within 15 m). That makes recruiting a felt step, as the owner asked.
- **Free slot:** it joins (event 32) with a **recruit trot** to your side, and its portrait fills the slot (FL7 `pack_slots.gd`).
- **Slots full** (the default, AL-3): U is refused with `CP_STAGE_ERR_PACK_FULL`, the slots panel pulses once and the hint reads "send one home first". You press the card's send-home button (or U on a sibling): the **send-home** animation plays (head low, it trots to the nest stone; event 33 with `CP_PACK_LEFT_DISBAND`, then it stays bonded). Then U on the Rondo works.
- **Payoff:** the friend fights beside you. In the lab this comes with **loop mode** (LL-3): after the recruit the fight arena loads with the new friend in your slots, and the checklist line reads "Rondo spits at the foe at your side".

## 6. C core changes (first version)
- **Input `CP_STAGE_NOTE`**, appended after `CP_STAGE_RECRUIT`. `CpStageInput` is unchanged, so the log format is unchanged:
  - `move` 0..8 = a lane, `dir` = the millisecond inside the tick (0..99);
  - `move` −1 = song mode, `dir` 1 on / 0 off;
  - `move` −2 = song help, `dir` 0/1/2.
  It is instant like `CP_STAGE_QUEST`: it never replaces the current order. Up to 2 notes per tick.
- **Timing:** Godot stamps a press with the fraction of the current sim tick that has passed (×100, in sim time, so slow motion scales it), and the press goes out with the next tick. C rebuilds the press time as `(tick − 1) · 100 + dir` ms and compares it with the target times. Everything is integers.
- **State `CpStageSong`** (new POD in the world):
  - `on`, `help`, `voice_n`;
  - singer, phase (idle / sing / count-in / answer / rest / sulk), phrase number;
  - `n`, `lane[8]`, `at_ms[8]`, the answer start;
  - judged, misses, perfects, sulk and scare timers.
  It is folded into the hash only once a note input was accepted, like the social block, so every old golden keeps its hash. `voice_n` = 3 for now; the organ rule (§4.1) comes in LL-4.
- **Pitch to trust:** `stage_song.c` judges each note, then calls a new `cp_stage_social_song_trust(w, i, judgement)` in `stage_social.c`. That function applies `PREF[sp].skill[CP_SOC_SING]` × 70 % or 40 %, the mood factor and the night bonus, then `add_trust` and `check_bond`, so bond DNA, the bond event and the journal all stay on today's path. No habituation on echo notes.
- **Event 39 `CP_STAGE_EV_SONG`:**

  | `move` | Meaning | Other fields |
  |---|---|---|
  | 0 | phrase start | `value` = lanes packed 4 bits each |
  | 1 | note judged | `value` = judgement × 16 + lane, `x` = error in ms |
  | 2 | walk-off | |
  | 3 | scare | |
  | 4 | song mode on/off | |
  | 5 | motif (later) | |

  The enum gets placeholders for 37 (face-off, unused) and 38 (giant) so SONG lands on 39.
- **Snapshot 21.** FL7 also needs a number above 19 when it reaches main (its unreleased 18 sits under main's 19), and FL6 keeps 20. **Rule:** the loop-lab branch carries 21 for FL2 + FL4 + FL7 + song together. If FL7 merges to main on its own first and takes 21, loop-lab moves to 22 when it merges main back. `CP_STAGE_VERSION` stays 6: old logs behave the same.
- **Observation:** a `song` block in the observation JSON (phase, lanes, at_ms, answer start, last judgements, trust) for Godot, the Python binding and agentplay. The bot can then play the echo from the observation alone.

## 7. Audio
- **Synth** (`godot/audio/song_voice.gd`): `render(voice, lane, ms) -> PackedFloat32Array` at 24 kHz. A glottal pulse through 2 formant resonators, from `audio.md` §4.1:
  - tonic F0 = `220 Hz × (M/30 kg)^-0.40`;
  - formants from the tract length `0.17 m × (M/70)^(1/3)`;
  - a small vibrato;
  - the individual seed gives ±6 % pitch.

  It plays through an `AudioStreamGenerator` on an `AudioStreamPlayer3D` at the mouth. The voice-lab synth (`lab/voice`, JS) replaces it later (LL-5); the interface stays the same.
- **Agents never hear it.** Every sung or played note is appended to the **note log** with tick, ms, who, lane, Hz and judgement (`user://song_log.csv`, plus an in-memory ring for tests). Tests check:
  - the log against the C events, one line per event;
  - `render()` offline: its zero-crossing pitch within 3 % of the lane's Hz, for 3 body sizes (LT10).

  `render` is a pure function, so it works under `--audio-driver Dummy`.
- The track and the synth read the same lane frequencies; mapping a lane to Hz is one function shared by both.

## 8. Animations to build and judge
Built on the action layer (`godot/actions/data/*.json`, G77: procedural, retargeted per body). Each shows its name with L.

| Name | Where | What reads |
|---|---|---|
| `sing_stance` | song | head up, neck long, jaw a little open, legs planted |
| `throat_pulse` | song | one throat swell and jaw open per note; a higher lane lifts the head higher (≥ 5 % of hip height between lanes 1 and 5, LT11) |
| `mirror` | song | the listener's head bob on a Perfect |
| `bond_hop` | song | a little hop and tail flick at the bond, then it trots to your side |
| `recruit_trot` | song | a short eager trot into its follow place |
| `send_home` | song | head low, it turns away and trots to the nest stone |
| `notice` | fight | head up, turn to face |
| `dance_step`, `show_off` | later (LL-4) | §4.5 |
| attack set | fight | `windup`, lunges (`bite`, `pounce`, `charge`), `dodge`, `hit`, `stagger`, `flee_cue`, `death`, `eat`: judged, not rebuilt |

## 9. Steps
| Step | Content | Gate |
|---|---|---|
| **LL-1** (brief `loop-lab-1.md`) | integration of main + FL7; lab menu; **fight arena** first (ring reuse); then **song arena**: Tab, 3-note Rondo echo, trust, walk-off, scare, bond, U recruit with the full-slots case; NOTE input, event 39, snapshot 21; note log, simple synth; the animations of §8 marked v1 | owner plays both arenas on the RTX and marks the checklist |
| **LL-2** (brief `loop-lab-2-matrix.md`) | fight matrix (§12): scenario format, stand-ins, covering set, bots, headless pre-pass with tier checks, owner labelling and A/B on the RTX, regression promotion | pre-pass report; owner labels ≥ 20 scenarios |
| LL-3 | loop mode (song then fight with the friend); on the island FL4's beat 3 becomes the echo (call notes = phrase lanes) | first-loop e2e plays the echo |
| LL-4 | voice organs (5 and 8 notes), species songs for Zanco, Espinodo, Acechalunas, dance steps, show-off by parts, the assist polish | LT12, LT14 |
| LL-5 | free melody motifs, Rally tied to pack-roles PK2, voice-lab synth port | LT13 |
| Later | the infrasound legendary voice (with A87) | |

## 10. Tests (numbers marked [S] above are checked here)
- **LT1** The lab runs on the real C world: the replay hash of an arena session is identical with labels, slow motion and the checklist on or off.
- **LT2** The phrase is deterministic per (seed, id, n) on 50 seeds; it uses only lanes < `voice_n`; the favourite lane appears in ≥ 1 note; the cycle is 5.5-6.5 s.
- **LT3** Judging: synthetic presses at errors of 0, 60, 70, 71, 150, 151 ms and on a wrong lane give P, P, P, G, G, M, M. The `dir` rebuild is exact at every ms 0..99.
- **LT4** Scripted perfect player: bond in 3 phrases from 0 trust; Good-only in 4-5; event 39 count = notes.
- **LT5** 3 misses: walk-off 15 m, −5 trust, no phrase for 200 ticks. A sprint at 8 m or a bite: scare, −10. A walker at 5 m: nothing.
- **LT6** Recruit: free slot → event 32; full → `ERR_PACK_FULL`; send home → event 33/7, home within 600 ticks; then U → joins.
- **LT7** No note input: every world golden, `combat-*` replay and the 10 k-tick fuzz bit-identical; FL4 nest tests unchanged.
- **LT8** Save/restore every 50th tick through a full echo, walk-off and recruit run: hashes equal; snapshots 19 and 20 are refused.
- **LT9** Note log: one line per event 39 note, same lane, same judgement.
- **LT10** `render()`: pitch within 3 % of the lane's Hz; F0 falls with mass (3 bodies).
- **LT11** `throat_pulse` head lift ≥ 5 % of hip height between lanes 1 and 5 on 4 bodies.
- **LT12** (LL-4) Notes count per part rule. **LT13** (LL-5) Motif detection on scripted inputs. **LT14** (LL-4) Species table bond times 15-40 s for a good player.

## 11. Risks
1. **Input lag makes Perfect feel unfair.** Mitigation: the windows come from the sim clock, not the frame; a calibration offset setting (ms) in LL-4; owner feel test on the RTX.
2. **A 10 Hz sim and 70 ms windows.** Solved by the sub-tick `dir` stamp; LT3 guards it.
3. **Song mode collides with the mode ring on Tab.** The tap/hold split is an owner question.
4. **The integration merge breaks FL4's "walker is ignored".** On main `w->running` is a gait (`CP_GAIT_RUN` = 0, SPRINT 1, WALK 2) [code], while FL4 reads it as "is running". The brief lists the 4 lines to fix.

## 12. Fight matrix (LL-2)
A library of fight scenarios on the fight arena, cut to a set that the owner can label in an evening and that agents can tune against.

### 12.1 Axes
| Axis | Values |
|---|---|
| Teams | 1v1, pack v 1, 1 v pack, pack v pack, pack v giant |
| Situation | face-off (both see each other at 14 m), chase-down (the foe flees from 6 m), escape (you start hurt with a stronger foe at 8 m), ambush (the foe starts unseen 5 m behind you) |
| Size ratio | small v big (×0.5), equal, big v small (×2), giant (×3-5, A88) |
| Role of the foe or the ally | melee biter, spitter, thrower, support, defender, Ojal (swarm ambusher) |
| Attack set of the player | bite + pounce (starter), + charge (horn), + spit, + quill/spine volley, + roar/stomp, + flame |

A pack is 2-3 on your side (siblings and friends, A108, at most 3 slots) or 2-4 wild foes. The combat cap is 8 fighters (`CB_MAX_CREATURES` [code]).

### 12.2 What exists and what is a stand-in
**Exists in core** [code `CP_STAGE_SPECIES`, `ring_foes.gd`, `combat.h`]:
- the starter (bite, pounce, charge with a horn, guard, dodge);
- **Rondo**: timid grazer, spits, flees under half hp;
- **Zanco**: herbivore;
- **Espinodo**: carnivore, quill/spine volley, and the **raiders** of FL2;
- **Garfio**: stalking predator, heckler;
- **Acechalunas**: nocturnal;
- **Babosa**, **Brujula**, **Corona**;
- the ring's scripted bodies **dummy, runner, kiter, charger**;
- moves bite, charge, guard, spit (jet and lob), tail strike, dodge, claw swipe, peck, pounce, quill volley, roar, stomp, curl-up, spine volley, flame;
- friends who join and fight (A108) and siblings (FL7).

**Not built: each gets a stand-in profile.** A stand-in uses existing C moves and profile numbers only. Its scenario id starts with `si_` and every list shows it with a **STAND-IN** mark, so nobody tunes the real species from it.

| Missing | Stand-in | The real thing comes with |
|---|---|---|
| Spitter archetype (A166, spit then run) | the `kiter` puppet + Rondo's spit | the spitter brief after the first loop |
| Giant (A88, A167) | Garfio profile at scale ×3, hp ×6, roar and stomp | FL6 |
| Thrower (A104) | Espinodo with only the far lob and the spine volley, keeps 12-16 m | the artillery plan |
| Support | Rondo profile that keeps 8-12 m and roars to stagger the foe nearest its ally (there is no heal in C) | pack-roles-1 |
| Defender | Espinodo with guard and curl-up, hp ×1.5, steps between its ally and you | pack-roles-1 |
| Ojal (A183, swarm from the canopy) | 4 small Garfio bodies (scale ×0.4, hp ×0.25), ambush start, first move a pounce | the Ojal brief |
| Multi-foe join (pack v pack) | the ring's multi-foe setup; if the C fight cannot take a second wild fighter, the scenario is marked `needs C` and skipped | FL3 / pack-roles-4 |

### 12.3 Intended feel (owner, 2026-11-28)
Every scenario carries an intended tier. All numbers are [S]. They are checked by the pre-pass (MT4) and compared with the owner's "felt" label (MT7).

| Tier | Win % for the **decent** bot | Also | Check |
|---|---|---|---|
| **Easy** | 85-95 % | short (≤ 25 s), with a power moment: the player lands a knockback, a kill on a punish, or a pack finish | MT4 |
| **Fair** | 55-75 % | | MT4 |
| **Hard / techy** | skilled bot ≥ 75 %, masher ≤ 35 % | **skill gap** = skilled win % − masher win % ≥ 40 points | MT4 |
| **Must flee** | decent bot wins ≤ 10 % | the **escape bot** (turns and runs at the first sight) gets away ≥ 70 %; the lesson is "this is too big, come back later" | MT4 |

**Bots** (C, next to `tests/test_faceoff.c`'s `script()` [code]):
- **masher:** policy 2, bite spam. It already exists.
- **decent:** spaces in the strike band, attacks when the foe is open, dodges a visible wind-up 60 % of the time after 250 ms.
- **skilled:** dodges 95 % after 150 ms, always punishes recovery, retreats under 30 % hp.
- **escape:** policy 1 (S + sprint) from tick 0. It already exists.

**Encounter mix by stage** [S, checked by owner playtests and the e2e bot's fight log]:

| Stage | Easy | Fair | Hard / techy | Must flee |
|---|---|---|---|---|
| Early (prologue, first biome) | 45 % | 35 % | 15 % | 5 % |
| Mid (biomes 2-5) | 30 % | 40 % | 22 % | 8 % |
| Late, building the army | 20 % | 35 % | 35 % | 10 % |
| End of the creature stage, almost ready to pass to the herd stage (A186) | 60 % | 25 % | 10 % | 5 % (the named exceptions: worm, legendary guardians) |

Why this shape: wins come often enough to feel strong, a hard fight comes every few encounters to need thought, and a rare must-flee fight teaches respect and points at the future. At the end of the creature stage, when the player is almost ready to pass to the herd stage, the army turns most fights easy again. That is the power fantasy the owner asked for in A186.

**Prologue encounters:**

| Encounter | Tier | Source |
|---|---|---|
| Raider scout with your 2 siblings | **Easy** | A167 step 1 |
| Garfio alone | **Hard / techy** | starter alone ~50 % [A188] |
| Garfio with one friend | **Fair** | ~75 % [A188] |
| Breaking the raider nest with the pack | **Fair** | 50-75 % [FL2 brief] |
| The giant at the pass, straight fight | **Must flee** | too big to bite [A167] |
| The giant in the pit, or with rocks from the ledge | **Hard / techy** | [A167] |

### 12.4 Cutting the combinations
- 5 × 4 × 4 × 6 × 6 = 2880 full combinations. A **pairwise covering set** covers every pair of axis values at least once in about **40-50 scenarios** [C: the greedy pairwise bound for 6 × 6 dominant axes is about 40].
- The set is generated by `tools/fightmatrix/cover.py`, deterministic from a fixed seed. It applies these rules:
  - a giant only with "pack v giant" or "1v1";
  - Ojal only as an ambush;
  - an escape only against a foe at least as strong as you.
- Each scenario gets its intended tier from a rule (size ratio and team count, then hand edits) that the owner can change.
- The owner's hand-picked scenarios (the prologue table, "big v small chase-down") are always added.

### 12.5 Headless pre-pass (C core, no Godot)
`apps/fight_matrix.c` runs each scenario × 4 bots × 40 seeds on the C world, through the same setup and debug ops as the ring presets. It **drops** a scenario when any of these happens:
- no contact in 20 s;
- the fight is over in under 3 s or still going after 90 s;
- **stuck**: a fighter moves less than 0.5 m in 5 s while the fight is on and it is not guarding.

It **records** for each scenario:
- duration;
- win % per bot and the skill gap;
- hits taken and given per side;
- mean and minimum distance;
- **tell visibility**: for each wind-up, its length in ticks and whether the target faced it;
- the escape share.

It writes `docs/evidence/fight-matrix/prepass.json` and flags every scenario whose numbers fall **outside its intended tier**. Run time target: under 5 min on the CPU [S, MT2].

### 12.6 Owner labelling on the RTX
- The fight arena's **matrix mode** (`-- --arena=fight --matrix`). Each scenario plays (you fight) or is watched (two bots fight; switch with **W** on the card).
  - **Tab** goes to the next scenario and **Shift+Tab** to the previous one (owner, 2026-11-28). In matrix mode this replaces the ring's Tab target pick; click a foe to target it instead.
  - **N** writes a note on the current moment, exactly like the in-game N note (`godot/devtools/notes/note_store.gd` and `note_meta.gd`, read with `tools/feedback/notes.py`). The note's meta adds the scenario id, intended tier, seed, tick and tuning. The bundle already holds `scenario.json` (the snapshot) and `screenshot.jpg` (the still), plus the owner's text. It lands in `feedback/notes` like every other note, and Claude turns it into a task at session start.
  - Because N is the note key here, the frame step moves to **.** (the game's own step key). P stays pause.
  - **No clash with the song arena:** there Tab stays song mode. The arenas are separate scenes with their own key maps, and matrix mode exists only in the fight arena.
- **The result card** after each run:
  - "looks" 1-3;
  - "feels" 1-3;
  - "felt" 1 easy / 2 fair / 3 hard / 4 hopeless;
  - Enter types a short note.
  The card shows the intended tier only after you rate, so it does not bias you.
- **A/B mode:** the same scenario and seed with tuning A, then tuning B (named overrides of profile numbers: hp, wind-up ticks, speeds, through the existing tuning A/B swap). The owner presses **A** or **B**, or **=** for no difference.
- **Labels go to `docs/evidence/fight-matrix/labels.json`.** It is committed, so agents read it from git (`feedback/` is git-ignored and stays for the in-game notes). One row per rating holds:
  - scenario id, seed, tuning, play or watch;
  - looks, feels, felt, the A/B pick, the note;
  - date and build sha.

  When the game does not run from a source checkout, it falls back to `user://` and says so.

### 12.7 After labelling
- **Felt ≠ intended**, or feels ≤ 1: a tuning task names the numbers to move (the pre-pass shows which ones), and its check is the pre-pass band.
- **A/B winners** become the shipped tuning through a DESIGN row.
- **Good scenarios** (looks ≥ 2, feels ≥ 2, felt = intended) are **promoted to regression**. They are copied into `tests/fight_scenarios/<id>.json`, and `make fight-matrix-test` fails when a promoted scenario leaves its band (win % ±10 points, duration ±20 %, skill gap ≥ 40 for hard/techy) [S, MT8].
- A scenario that looks bad (looks 1) opens an animation note in the checklist (§8), not a balance task.

### 12.8 Tests
- **MT1** `cover.py` covers every value pair, obeys the rules and gives the same output for the same seed.
- **MT2** The pre-pass is deterministic: two runs give identical JSON. It runs in under 5 min.
- **MT3** The drop filters fire on built bad cases: a dummy out of reach (no contact), a one-hit kill (under 3 s), two guarders (over 90 s), a foe pinned on a wall (stuck).
- **MT4** The tier check: the prologue scenarios land in their tiers. If one does not, that is reported to the owner, not tuned silently.
- **MT5** Stand-ins are marked: every `si_` id shows STAND-IN in the card and in the JSON.
- **MT6** Labelling: Tab/Shift+Tab order; N writes a note with the scenario meta; the card keys and A/B record exactly one row each. Ratings survive a restart.
- **MT7** The intended vs felt table is printed from `labels.json`.
- **MT8** A promoted scenario that is pushed out of its band fails `make fight-matrix-test`.

## 13. Open questions for the owner (default in bold)
1. Tab: **tap = song mode, hold = mode ring** in the game?
2. Song mode movement: **planted; WASD ignored now and dance steps later; Shift leaves and runs (scares)**?
3. Notes: **number row 1..n, low to high**; scale **triad (do mi sol) for 3, pentatonic for 5, 1.6-octave pentatonic for 8**?
4. Misses: **3 since the last clean phrase, then it walks off for 20 s**?
5. Windows: **Perfect 70 ms, Good 150 ms**; song help default **Off**?
6. Bond never auto-joins: **U always recruits**, even with a free slot?
7. Song arena siblings: **3 by default (slots full, the AL-3 start), S switches to 2**?
8. Voice organs: **cresta, snout_trumpet, trompa, beak_crusher and a new throat sac each give the 5-note voice**; two of them or level 3 give 8?
9. Garfio-like species: **show-off only, no song**?
10. Arena Eat key: **F** (R is restart)?
11. Encounter mix: **early 45/35/15/5, then shifting to hard, and at the end of the creature stage (almost ready for the herd stage) 60/25/10/5**?
12. Prologue tiers: **raider scout Easy, Garfio alone Hard/techy, Garfio with a friend Fair, the giant's straight fight Must flee**?
13. Labels committed in **`docs/evidence/fight-matrix/labels.json`**, so agents read them from git?
