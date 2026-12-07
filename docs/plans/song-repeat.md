# Plan: singing as "repeat the song", starting with two notes (Opus, 2026-12-07)

Owner, A219: "design the singing as a synthesia song to play (creature plays a song, you repeat it with skill)", starting with **2 notes**, after the bite loop is done.
**Pillar 1** (befriend or kill, both fun): this is the befriend half of the core loop. It also touches pillar 7 (real biology: young birds learn their song in steps) and pillar 4 (you learn each species' song).
Planning only; no code. The work starts after the bite loop (A219.1).

**Marks used below:** [code] = I read it in code on main (`claude/v0.1-restore` at 4173b8bf). [code: song-world] = I read it on branch `game/song-world` (e2710ab8). [doc] = from a plan or the register, not checked in code. [src] = external source I fetched today. [mem] = from memory, not re-checked. [S] = starting value, with the test that checks it. [inf] = my inference.

---

## 0. The design in short
1. **Call, then answer.** The creature sings a short phrase: its notes fall down two lanes and sound as they reach the line. Two count-in beats. Then the same phrase falls again and you play it back with two keys. Then a short rest where the judgement and the trust bar show.
2. **Two notes: do and mi** (a major third, like a cuckoo's call). Keys `1` and `2`; on a pad, left and right bumper.
3. **A song is a few short cells** (one bar each). The creature teaches its song cell by cell; once it trusts you (trust 60) it sings **the whole song**. Repeat the whole song with no Miss and it bonds.
4. **Skill is timing.** With only two pitches, the song's interest is its rhythm: eighths, rests, and later held notes. Perfect within 70 ms, Good within 150 ms (as built), narrowed when notes are close.
5. **The guide fades.** First phrases: the notes fall again in your turn (pure timing). Later phrases: only ghost outlines (memory plus timing). Build all three looks as a switch and let the owner pick the ladder live.
6. **Failure as built:** three misses and it walks off; running or biting scares it. New: a missed whole song sends it back to teaching; ten phrases without a bond and it gets bored and leaves, no trust lost.
7. **Everything that decides the outcome lives in C** (song, judging, trust, guide level). Godot only draws and plays sound. One small C change lets the front end correct audio delay before it stamps a press.
8. **First grey-box slice:** the song arena, one Rondo, one two-cell song, two lanes, falling notes in both turns, a guide switch, no art.

---

## 1. Take stock: what exists

### 1.1 On main (merged)
| Piece | What it does today | Mark |
|---|---|---|
| `core/src/stage_song.c` (218 lines) | Loop-lab echo for **Rondo only**. Phrase = 3 quarter notes on lanes do/mi/sol, favourite lane mi at least once, drawn by hash of (seed, creature, phrase number): **a new random phrase every time**. Cycle: sing 1.8 s, count-in 1.2 s, answer 1.8 s, rest 1.2 s. Judging: wrong lane = Miss, ≤70 ms Perfect, ≤150 ms Good, unpressed = Miss, stray press ignored, a press is matched to the first open window. 3 misses since the last clean phrase = walk off 15 m, −5 trust, 200-tick sulk. Run, sprint or bite within 10 m = scare 25 m, −10 trust. Assist: Wide (windows ×2), Rhythm only (any lane right). | [code] |
| Press time | The NOTE input carries the lane and the millisecond inside the 100 ms tick (`dir` 0..99); C rebuilds `press = tick*100 + dir`. Godot stamps it from the sim accumulator at the frame the key event is handled. **No audio or input latency correction anywhere.** | [code] (`arena_scene.gd` `stamp_ms`, grep for latency: none) |
| Trust | `cp_stage_social_song_trust`: Perfect = 70 % of the species' liking for sing, Good = 40 %, times the mood factor (and ×1.5 at night for nocturnal species). Rondo's liking is 12: +8 / +5. Bond at trust 60 (`CP_SOC_BOND_TRUST`, "Q-3"). A song bond does not auto-join; the player presses U to recruit. | [code] |
| Tests | `tests/test_song.c` LT2-LT8: phrase purity, cycle timing, judging, **all-Perfect bonds in 3 phrases (8 notes, trust 64), Good-only in 4-5**, walk-off, scare, ids. | [code] |
| Event and snapshot | Event 39 `CP_STAGE_EV_SONG` (moves 0 phrase start with lanes packed 4 bits each into a float, 1 note judged with x = **absolute** error ms, 2 walk-off, 3 scare, 4 song mode). Song block in snapshot 21. | [code] |
| Arena | `--arena=song`. `arena_hud.gd` draws a 3-lane track. **Notes only fall in your answer turn**; while the creature sings, its lane at the bar lights up. 9 SONG beats in `arena_checks.gd`: approach, song_mode, phrase_heard, answer_judged, trust_fills, bond, recruit_refused, send_home, recruit. | [code] |
| Voice | `godot/audio/song_voice.gd`: procedural glottal pulse through two formants, pentatonic ratios, tonic from body mass (220 Hz × (M/30 kg)^−0.4), higher lane lifts the head higher (`pulse_amp`). Plays through `AudioStreamGenerator`. | [code] |
| Song data draft | `lore/songs/families.json` (draft, not built): motifs as scale degrees (Rondo motif M S M S D, favourite M, beat 600 ms); a **crowding rule**: Perfect = min(70, 12 % of the gap to the nearest note), Good = min(150, 30 % of the gap). No rhythm per note except family cadences. | [code] (file read) |

### 1.2 On `game/song-world` (finished, not merged)
2,496 lines added over 45 files [code: song-world, diff stat]. In C: a species voice table (Rondo 600 ms 3 notes; Zanco 400 ms 4 with a dance gem; Espinodo 500 ms with a show-off gem; Garfio all star gems; Acechalunas 900 ms 4), the **motif is a hash of (seed, species), the same every phrase**, an engage rule (nearest calm singer within 16 m stops, faces you, walks in to an 8 m ring, released past 22 m), lanes 3 and 4 for dance and show-off. No new event or snapshot. In Godot: `ui/song_duel.gd` and `ui/song_highway.gd` (a **perspective road** with gems, pads, bursts, combo, header), animations listen, dance_step, show_off, throat_pulse with tail flick. Known open fix: island_soak stage 1 still befriends with keys 1-4 [doc, STATUS].
Its notes also fall only toward the **answer** times; the creature's phrase lights the pads [code: song-world, `song_highway.gd` draws `at_ms`, which are answer times].

### 1.3 Plans and rules in force
- `docs/plans/loop-lab.md` §4: the echo design above, keys on the number row, Tab toggles song mode, free melodies later (calm, lure, rally), dance and show-off later [doc].
- `social-organs.md` / A209, A210: voice ladder 3 / 5 / 8 notes from organs, techniques (drone = hold, chord, glide, grace, trill), move lanes per species, hollow gems for lanes you lack, silent bond [doc].
- `audio.md`: procedural voice, bake per body in GDExtension later; during a duel the music drops to a drone and the creature is the melody [doc].
- `befriend-port.md`: the older mood-card duel (A78-A81); most of it is replaced by the song duel already [doc].
- Register, area social and audio (from `holds/`): A192.1-3, A80.2-3, A82.8, A156.4, A209.2, A209.5, A210.3-4, A213.6, A214.5, A219.2-3.

### 1.4 How far today's duel is from "the creature plays a song, you repeat it"
**Close in the engine, far in the feel.** The cycle (call, count-in, answer, rest), the judging, the trust link, the walk-off and scare, the voice synth and the arena are already the right skeleton. What is missing or contradicts:

| Gap | Today | Needed |
|---|---|---|
| The creature's turn as falling notes | lanes light up; notes appear only falling to your answer | the call itself falls and sounds at the line |
| A song, not a random phrase | main: new random 3 notes each phrase; song-world: one fixed motif | an authored song in cells, taught cell by cell, then whole |
| Rhythm | quarter notes only | eighths, rests, later holds: with 2 notes, rhythm is the skill |
| Two notes | voice is 3 (A192.3), keys 1-3 | voice 2, keys 1-2 |
| Bond | any trust reaching 60, even mid-phrase | trust 60, then a clean whole song |
| Latency | none | an offset applied before the press is stamped |
| Event | lanes packed 4 bits in a float (fits about 6 notes) | longer phrases: event signals, the observation carries the notes |
| Look | Guitar-Hero road (song-world) | our own lane look (§2.6) |
| Extra lanes | song-world lanes 3-4 (dance, show-off) | hidden in two-note mode (A219.2: singing only) |

**Reusable as is:** judging code and windows, help modes, trust function, walk-off and scare, the cycle phases, event 39, the voice synth, the throat pulse and mirror animations, song-world's engage ring (for the open-world stage) and its fixed per-species motif idea, song-world's hit bursts and combo (restyled).

---

## 2. The design

### 2.1 Turn structure
**One round:** Call (the creature's phrase) → Count-in (2 beats, a soft knock on each) → Answer (your turn) → Rest (2 beats: judgements settle, the trust bar fills, the creature reacts). Then the next round. Same four phases as built [code], so the cycle code stays.

- **Call:** the notes fall in the creature's colour. Each note sounds and the creature's throat pulses at the moment the note touches the line. You see and hear the mapping: this lane is this sound.
- **Answer:** the same notes fall again in your colour, by the guide level below. You press as each reaches the line.

**The guide in your turn: a ladder, chosen live.** Three levels:
| Level | What falls in your turn | Skill |
|---|---|---|
| **Full** | the notes, solid | timing only |
| **Ghost** | thin outlines, fading out in the last 40 % of the fall [S] | timing, with a memory hint |
| **Hidden** | only the beat lines | memory and timing |

**Recommendation:** the ladder. A cell the creature sings for the first time in this meeting is Full; a cell it has sung before drops to Ghost; the **whole song** (the bond phrase) is Ghost for tier-1 species and Hidden for tier 2 and up (A82.2 tiers). Learned songs (after a bond) start at Ghost on the next meeting. Why: it starts as pure timing (easy to learn the controls), and ends as "you know its song", which is what repeating a song means. It also gives tier a meaning without new rules.
Rejected: **always Full** (pure Synthesia-style read-along; easy, but nothing is remembered, so the song does not matter) and **always Hidden** (Simon-style memory test; too hard on the first meeting and punishes players with weak pitch memory).
For the first slice, all three levels are a switch in the arena; the owner picks the ladder after playing them (SONG2-3).

### 2.2 What a song is in data
**Pitch is stored as scale degree, never as lane.** The voice decides which lanes exist. Degrees are the pentatonic of `song_voice.gd` [code]: 0 do, 1 re, 2 mi, 3 sol, 4 la, 5 do', 6 re', 7 mi'.

**The two notes: do and mi** (degrees 0 and 2). Recommendation, because: a major third is the interval of many real two-note calls [mem: cuckoo]; both are in today's 3-note set, so when the voice grows to 3 the new note (sol) is added **on top** and keys 1 and 2 never move. Rejected: do and sol (wider and easy to hear, but when mi is added between them sol moves from key 2 to key 3).

**A song** (one per species; authored, then varied per seed later):
```
song = {
  species, beat_ms,                    # the species' beat (Rondo 600 ms [code])
  cells: [ [note, ...], ... ],         # each cell = one bar of 4 beats [S]
}
note = { at: position in the bar in 1/12-beat steps (0..47),
         deg: scale degree 0..7,
         len: 0 = tap, else hold length in 1/12-beat steps,
         kind: 0 = voice (later: dance, show-off, charm, listen columns, A209.2) }
```
- 1/12 of a beat lets eighths (6), sixteenths (3) and triplets (4) all exist later without a format change. The two-note songs use only quarters and eighths.
- **Rests are gaps.** A cell has 2-5 notes.
- **Phrase schedule:** cell A, cell B, A, B … until trust ≥ 60, then the whole song (A+B) as the bond phrase. Tier-1 songs have **2 cells** (this matches A82.8 "tier-1 call chains have length 2"); tier 2 has 3, tier 3 has 4 [S, later].
- **How species differ:** beat (tempo), the rhythm of their cells (a grazer's steady quarters vs a stalker's syncopation, A209.4 later), which degree they favour, cell count. With two notes, rhythm carries the identity.
- **Authoring:** the first songs are hand-written (one per species, a few lines of data each). Later, per seed, a cell's pitches are redrawn by hash of (seed, species) inside rules that keep its rhythm (the way `families.json` already plans heads); **the rhythm is the species' fingerprint and never changes with the seed** [inf].
- **Rondo's first song (example, starting value):** beat 600 ms.
  Cell A: mi, mi, do, do on beats 1, 2, 3, 4 (in the holds variant, the last two become one do held over beats 3-4).
  Cell B: do on 1, do on the "and" of 1, mi on 2, rest, mi on 4.
  Four notes each. All-Perfect: A +32, B +32 = 64 ≥ 60 → whole song on phrase 3 → bond in 3 phrases, as LT4 asserts today [code numbers]. Good-only: +20 per cell → 60 after phrase 3 → whole song on phrase 4 → bond in 4 (LT4 today: 4-5) [S, new LT].
  Timing: a cell round = 2.4 + 1.2 + 2.4 + 1.2 = 7.2 s; the whole-song round = 4.8 + 1.2 + 4.8 + 1.2 = 12 s; an all-Perfect bond takes about 26 s (today about 18 s) [S].

**Determinism and where it lives (C owns the rule):**
- Songs are const tables in C (`stage_song.c`), generated from a JSON (`lore/songs/`) by a small tool, or hand-copied for the slice [inf].
- `CpStageSong` grows: the phrase's notes (`at_ms`, `deg`, `len`, judge; `CP_SONG_MAXN` 8 → 24 for a 4-cell whole song [S]), cell index, whether this is the bond phrase, guide level, phrases-without-bond counter. That changes the snapshot layout: **snapshot 24** (next free on main per STATUS, 2026-12-07 [doc]; re-check before building, another branch may take it).
- **No new event id.** Event 39 gets new moves: 5 bond phrase starts, 6 bond phrase failed, 7 bored and left. Move 0 (phrase start) stops packing lanes into a float (a float holds about 6 four-bit lanes [inf: 24-bit mantissa]); Godot reads the notes from the observation's `song` block, as it already reads `at_ms` [code]. Move 1 (judged) carries the **signed** error (today absolute [code]) so latency can be measured.
- The guide level is computed in C (a pure function of the state) and exported, so replays, bots and tests see the same thing; Godot only draws it.

### 2.3 Skill and judging
**Windows: keep Perfect ≤70 ms and Good ≤150 ms, with the crowding rule from `families.json`** (Perfect = min(70, 12 % of the gap to the nearest other note), Good = min(150, 30 % of that gap)) so two eighths 300 ms apart get 36 / 90 ms and windows never overlap.
Source: rhythm games use much tighter windows for top grades: osu!mania's best grade is ±16 ms and its "300" is 64 − 3×OD ms (49 ms at OD 5), its last non-miss grade 151 − 3×OD (136 ms at OD 5) [src: osu! wiki, osu!mania judgement, fetched today]; StepMania's default judge is about ±22 / 45 / 90 / 135 / 180 ms [mem]. Ours are wider on purpose: this is a social moment inside an action game, the sim stamps presses at frame precision, and latency is uncalibrated at first. 70 / 150 are [S], checked by LT3 today [code]; the slice measures the owner's error spread (SONG2-2) and offers a tighter variant (45 / 100).

**What counts:**
- Wrong key in a window: **Miss** (as built). Mashing both keys therefore fails [code: a wrong lane in a window judges Miss at once].
- No press by the window's end: Miss. A press outside every window: ignored (as built).
- **Holds** (later, SONG2-4 variant): the head is judged as a note; releasing within the Good window of the end keeps the head's grade; releasing early caps it at Good; this is a simpler form of osu!mania's tail rule [src]. Off in the first slice.

**Latency.**
1. Audio: Godot's docs give the delay from "now" to the speaker as `AudioServer.get_time_to_next_mix() + AudioServer.get_output_latency()` and recommend correcting for it in rhythm games; they say nothing about input and do not measure display delay [src: Godot docs, "Sync the gameplay with audio and music", fetched today].
2. Input: the press is stamped at the frame the event is handled, so up to one frame late (about 17 ms at 60 fps) [code for the stamping; inf that Godot 4 gives no per-event timestamp].
3. **Plan:** one setting, `song_offset_ms`. Godot subtracts it from the press time **before** stamping the NOTE input, so the corrected press is what the replay records and determinism holds. The default is the measured audio delay (rounded ms). The arena gets an optional **tap test**: 8 knocks at 600 ms, you tap along, the median signed error becomes the offset [S]. Small C change: `dir` may be −300..99 (a corrected press can fall in an earlier tick).
4. The creature's notes are scheduled by sim time; their sound is started early by the same audio delay so it lands on the line [inf].

**Keys:** number row **1 = do, 2 = mi** (as built: low to high, grows to 1-8 without relearning). Setting: home row F / J. **Pad:** LB = do, RB = mi (left and right match the lanes; both hands even). Later voices add LT/RT, then face buttons [inf]. Tab toggles song mode, no animation on the toggle (AGENTS.md).

### 2.4 What success does
- **Trust per note, as built:** Perfect +70 %, Good +40 % of the species' liking, times mood [code]. No change.
- **The bond gate (new):** bond happens at the end of a **whole-song phrase with no Miss**, and the whole song is only offered once trust ≥ 60. Trust 60 is still `CP_SOC_BOND_TRUST`; only *when* a song bond latches changes. Why: the climax is repeating the whole song; today a bond can land on note 2 of a random phrase.
- **A Miss in the whole song:** no bond, no trust lost; it goes back to cells (A, then whole song again).
- **Three misses since the last clean phrase:** walk-off as built (15 m, −5 trust, 20 s) [code].
- **Run, sprint or bite:** scare as built [code].
- **Bored (new):** 10 phrases in one meeting without a bond and it leaves calmly, no trust lost, will sing again after the sulk time [S, SONG2-5].
- **Recruit:** unchanged: bond, then U, shared slots, send home [code, A137].
- Assist modes stay (Wide, Rhythm only); with two notes Rhythm only means pure timing.

### 2.5 The loop beat by beat (cards, in build order)
Same method as the bite (body-first-motion §5, A215.8): one card per beat, rules in grey-box first, look second, 2-3 variants, owner marks Y, the beat is locked in the register with a check. Probes are the numbers the arena shows live.

| # | Beat | Card states | Live probe | Variants | Maps to SONG beat |
|---|---|---|---|---|---|
| 1 | **call** | its phrase falls in 2 lanes; each note sounds and the throat pulses as it touches the line; fall time 2.4 s [code `WINDOW_MS`] | `call_note_ms` (sound start vs line crossing, target ≤ 20 ms [S]) | fall 1.6 / 2.4 / 3.2 s | phrase_heard |
| 2 | **count-in** | 2 beats, a knock on each, a beat line flashes | `countin_beats` = 2 | 1 / 2 beats; knock or throat breath | phrase_heard |
| 3 | **answer** | your notes fall by guide level; presses stamped with the offset | `err_mean_ms` (signed) and `err_spread_ms` of your presses | guide Full / Ghost / Hidden | answer_judged |
| 4 | **judgement** | Perfect / Good / Miss per note, windows 70 / 150 with crowding; its reaction: head bob on Perfect (mirror), small flinch on Miss | count of each grade per phrase | windows 70/150 or 45/100 | answer_judged |
| 5 | **song shape** | cells of 4 beats, quarters and eighths; holds off | phrases to bond for a Perfect bot (3) and a Good bot (4) | eighths only / with rests / with holds | (new) |
| 6 | **trust fills** | +8 / +5 per note for Rondo; bar over it | trust per phrase | bar over it / ring on the ground / only its body (ears, posture) | trust_fills |
| 7 | **whole song** | at trust ≥ 60 it sings A+B; guide Ghost for tier 1 | `bond_phrase_clean` (0/1) | gate on / gate off (bond at 60 as today) | (new) |
| 8 | **bond** | clean whole song = bond: hop and tail flick, the song's last note held by both | time to bond (s) | chorus (both sing the song once more) / hop only | bond |
| 9 | **open and exits** | it hears you, stops, turns and opens its throat (song-world's engage ring); walk-off, scare, bored | `engage_m`, `walkoff_after_misses` = 3 | engage 10 / 16 m | approach, song_mode |
| — | recruit | unchanged | — | — | recruit, recruit_refused, send_home |

Order rationale: 1-4 are the thing itself (hear a song, play it back); 5 makes it a song; 6-8 make it a bond; 9 is entry and exit, and the open world already has most of it on song-world.

### 2.6 Look and sound of the lanes (direction only)
**Our own look, not a highway.** Two **upright reeds** (thin stems) stand at the lower centre of the screen, between your creature and the singer, slightly left so both bodies stay visible. Notes are round **seed drops** sliding down the stems. The hit line is a **still water line** across the stems' feet: a drop that meets the line on time makes a ring; a missed drop sinks dull. The creature's drops are tinted with its species colour; yours with your own. No perspective road, no frets, no pads shaped like buttons. Song-world's perspective road would be redrawn in this style (its logic stays) [inf].
Later variant (not the slice): the reeds stand in the world, between the two creatures.

**The bodies show the notes.** Low note (do): throat swells, head level. High note (mi): head lifts and the mouth opens (the existing `pulse_amp` rule: higher lane, higher head [code]). Your creature makes the same pose on each press, and A80's note glyphs rise from the mouth; a Miss gives a cracked, dull glyph (A80.3) and a small flinch. On a Perfect the singer bobs its head at you (loop-lab §4.3.7 mirror).

**The sound.** Procedural voice, no samples (A209.5), from `song_voice.gd` [code]: do and mi over the singer's tonic. **During a duel you sing in the creature's key** (its tonic, your timbre), so your echo sounds like the same tune; outside a duel your voice keeps your own tonic [inf; needs a tonic argument separate from the mass in `render()`]. Count-in: a soft wooden knock. Miss: the note sung flat and rough (audio.md §4.4). Music drops to a drone during the duel (audio.md §4.4).

Juice (A213.6): ring bursts on Perfect, a short combo count, lane glow, a swell on the bond. UI motion follows the Emil rules (ease-out, ≤250 ms, no animation on key presses).

### 2.7 Growth path
From two notes to the full voice, without redesign, because the two-note version already has:
- **degrees, not lanes** (a new note just adds a lane);
- **the 1/12-beat grid** (syncopation, triplets, trills fit);
- **`len` per note** (holds = the drone technique of social-organs);
- **`kind` per note** (dance, show-off, charm and listen columns from A209.2 are extra kinds; hollow gems for kinds you lack, A210.3);
- **cells** (longer songs for higher tiers; old ones sing many cells);
- **the guide level in C** (harder species hide more).

Steps:
1. **2 notes** (do, mi): the slice. Rondo and grazers.
2. **3 notes** (+ sol on top, key 3): today's 3-note set. Hollow gems (A210.3) for notes you lack, so a 3-note song can be met with a 2-note voice, at a slower bond.
3. **5 notes** (A210, one voice organ; also the fixed 5-note voice of A214.5): full pentatonic, keys 1-5.
4. **8 notes and techniques** (A209/A210): chord = two notes within 60 ms [doc], glide, grace note, trill, drone = `len`.
5. **Other lanes** (dance, show-off, …) as note kinds, and the 11 lane combos (A210.2).
6. **Musical traits** (A209.4) change the cells' rhythm: swing, call-and-response inside a phrase, polyrhythm.
7. **Duets and the pack:** allies hum the song's root under you; two singers trade cells. The gathering at the crater (vision arc 5) is one long song every befriended species joins.
8. **Free melody** (A192.2 calm, lure, rally) uses the same note records with no guide.

### 2.8 Grey-box first
**The slice:** `--arena=song`, one Rondo (a capsule is fine), one authored two-cell song (§2.2), two lanes (do, mi), keys 1 and 2, notes fall in both turns, guide switch Full / Ghost / Hidden on a key, the trust bar, the whole-song phrase and the bond, plain circles for notes, plain lines for the lanes. No art, no open world.
**How the owner tests it:** open the song arena, Tab, play the Rondo to a bond on each guide level; the K checklist marks the beats; Tab through the beat cards.
**Numbers that prove it:**
- Perfect bot bonds in 3 phrases, Good bot in 4 (C test).
- Round 7.2 s, whole-song round 12 s (C test).
- Call notes sound within 20 ms of the line (arena probe, software audio).
- The owner's signed mean error and spread per guide level (arena log; the tap test sets the offset).
- Owner's verdict per guide level: reads / doesn't read.

---

## 3. Stages and tests
Proposed tracker rows SONG2-1 … SONG2-8. Each stage is small and judged by the owner in the arena. C changes go to **Sonnet** (critical code: `core/`); Godot-only stages can go to **Codex**. Size: S ≈ 1 agent-day, M ≈ 2-3.

| Row | Stage | Visible change | Variants | Numbers | Builder | Size |
|---|---|---|---|---|---|---|
| SONG2-1 | **Call as falling notes, two notes** | the Rondo's phrase falls and sounds in 2 lanes (do, mi), then falls again for you; keys 1-2 | fall 1.6 / 2.4 / 3.2 s | sound vs line ≤ 20 ms; voice 2; LT2 rewritten for 2 lanes | Sonnet (C voice 2 + Godot track) | M |
| SONG2-2 | **Latency and judging** | signed error shown per press; tap test; offset setting | windows 70/150 vs 45/100 | owner's error mean and spread; corrected mean within ±15 ms [S] | Sonnet (C `dir` range, signed error) | S |
| SONG2-3 | **Guide ladder** | Full / Ghost / Hidden switch, then the picked ladder | the three levels; ghost fade point | owner's hit rate per level | Codex (Godot) + Sonnet (guide level in C) | S |
| SONG2-4 | **Song shape** | authored Rondo song in two cells with eighths and a rest; phrase schedule A, B, …, whole | eighths only / rests / holds | Perfect bot 3 phrases, Good bot 4; snapshot 24 | Sonnet (C song table, schedule, snapshot) | M |
| SONG2-5 | **Bond gate and exits** | whole song at trust 60, bond only on a clean one; bored after 10 | gate on / off; bored after 8 / 10 / 12 | bond time ≈ 26 s for a Perfect bot; events 39/5-7 | Sonnet | S |
| SONG2-6 | **Bodies and sound** | throat pose per note, mirror bob, cracked glyph, you sing in its key, knock count-in | pose strength off / subtle / clear | owner reads which note the creature sang without the lanes (8 of 10 [S]) | Codex (Godot) | M |
| SONG2-7 | **Our lane look** | reeds, seed drops, water line, ring bursts (A213.6) | screen reeds / in-world reeds | 60 fps on the RTX; Emil rules | Codex (Godot) | M |
| SONG2-8 | **Into the open world** | the same duel near a Rondo on the island, with song-world's engage ring | engage 10 / 16 m | island_soak and first-loop e2e green | Sonnet | M |

**Start condition:** after the bite loop is done (A219.1), and only one stage open at a time (the beat method).

**What can be prepared now without code:**
1. Owner decides the questions below.
2. Decide `game/song-world`'s fate: merge it (after the island_soak fix) so SONG2 builds on it, since both change `stage_song.c` [inf: building on main would conflict with its 113-line change].
3. Write the Rondo song and one Zanco song as data in `lore/songs/` (draft, 2 cells each, with rhythm), and the 8 beat cards' text (rule, probe, variants) for the rule-cards deck.
4. Add rows SONG2-1 … SONG2-8 to the tracker.
5. Write the SONG2-1 brief.

---

## 4. Rules this would change
| Rule | Today | Change | Kind |
|---|---|---|---|
| **A192.3** | starter has 3 notes | starter has **2** (do, mi); the ladder becomes 2 / 3 / 5 / 8 | replace (if Q1 = yes) |
| **A192.2** | echo on a "Guitar-Hero-style track" | the creature's call is also shown as falling notes; our own lane look (§2.6) | narrow |
| Loop-lab §4.3, LT2, LT4 (not register rules) | random 3-note phrase each time; bond when trust hits 60 | authored song in cells; bond on a clean whole song once trust ≥ 60 (`CP_SOC_BOND_TRUST` unchanged) | replace |
| Event 39 move 0 / 1 | lanes packed in a float; absolute error | notes read from the observation; signed error; new moves 5-7 | extend |
| A210.3 | hollow gems for lanes you lack | unchanged; used for notes you lack once songs have 3+ notes | keep |
| A82.8 | tier-1 chains have length 2 | read as "tier-1 songs have 2 cells" | interpret |
| A156.4 | grazers: mirror their call while the leader watches (1-4 UI) | later, the leader's call becomes this game (SONG2-8 or after) | later |
| A209.2, A209.4, A213.6, A80.2-3, A209.5 | — | kept; A209.2 and A209.4 enter through the growth path | keep |

`check.py impact` on A192.3, A192.2, A82.8, A210.3, A156.4: no code cites a rule number; whole-decision citations of A192 are in `world.h`, `stage_song.c`, loop-lab-1 and plans [code, tool run today]. There is no register rule for "bond at trust 60"; it lives in code as `CP_SOC_BOND_TRUST` ("Q-3") [code].

---

## 5. Questions only the owner can answer
1. **Does the hatchling itself start with 2 notes** (voice ladder 2 / 3 / 5 / 8, replacing A192.3), or is "2 notes" only the first build step? **Recommendation: the hatchling has 2.** Young songbirds learn in steps (rough "subsong" first, the full song later) [mem], so it is real biology, and the 3rd note can come with the first stage-up at no organ cost.
2. **The guide in your turn:** a ladder (Full on new cells, Ghost on repeats and the whole song, Hidden for tier 2+) or always Full? **Recommendation: the ladder**, after you try all three in SONG2-3.
3. **Bond gate:** must the bond come from repeating the whole song with no Miss (new), or is reaching trust 60 enough (today)? **Recommendation: the gate**; it makes the bond the moment you play its whole song.
4. **Base branch:** merge `game/song-world` first (after its island_soak fix) and build SONG2 on it? **Recommendation: yes**; it already has the engage ring and the per-species song table, and both branches change the same C file.
5. **The two notes:** do and mi (keys never move when the voice grows), or do and sol (wider, easier to hear apart)? **Recommendation: do and mi.**
