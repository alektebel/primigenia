# Audio plan: sounds, creature voices, ambience, music (G59, A80, A138, A139)

Status: **plan, 2026-11-25. Nothing here is approved to build.** Brief of the first step: `docs/briefs/voice-lab.md`. Owner questions: §13.

How to read the numbers and claims:
- **[code]** read in the source at ab774602. **[M]** measured for this plan with ffmpeg. **[C]** computed here from stated inputs.
- **[V]** page opened 2026-11-25, read through a summarising fetcher (re-read the exact wording before relying on it). **[V-sec]** search extract or press only. **[NO]** could not be opened.
- **[S]** starting value, checked by the named test (T1..T14, §11). A table labelled [S] covers its unmarked numbers.
- **[U]** from memory, not verified. **REAL / STRETCH / LEGENDARY**: plausibility tags (A91).
- The licence parts are a reading of terms, not legal advice.

## 1. Summary
1. Today there are 15 CC0 samples. Two creature cries and the spit exist but no game code plays them, and **hits are about 34 dB quieter at the peak than steps**: that is a fix of hours, done first.
2. Voices come from the body: a source (lungs and folds) through a filter (throat, mouth, crest), the same parts the player builds with.
3. Voices are **rendered once per body into short buffers** by native code on a worker thread. Nothing is synthesised in the audio callback.
4. Audio is presentation only. C never hears it; no event id, no snapshot change, no hash change.
5. The browser voice lab comes first, with no files. The owner picks voices by ear before any Godot work.
6. Ambience is a set of sound emitters chosen from biome, hour and weather. When a hunter is near, it goes quiet.
7. Music is one theme in layers. Creatures sing the theme's first notes, so a bond is part of the music.
8. AI music: **no vendor is clean on every point**. Safest AI default: Stable Audio 3 (stated licensed training data, outputs owned, free under $1M revenue). Commercial quality check: ElevenLabs, which fits only while we are an "Indie Game" by its terms. Suno not recommended now. Fallback: a human composer, with the owner's own theme as seed.
9. Any AI music that ships must be disclosed on Steam. Synthesised voices from our own code are not generative AI in that sense (our reading; the survey decides).
10. Nothing is bought, signed up for, installed or uploaded by this plan.

## 2. What exists today
| Topic | Today | Where |
|---|---|---|
| Player | Autoload `Audio`, 16 pooled `AudioStreamPlayer3D`; when full it **always cuts slot 0**, whatever is playing there | `audio_manager.gd` `_voice` [code] |
| Buses | Master, Music, SFX, Ambience. No limiter, no reverb, no low-pass. Nothing plays on Music | `default_bus_layout.tres` [code] |
| Settings | Four volumes and mute, in `settings.cfg` | `audio_settings.gd` [code] |
| Pause | Mutes Master: no menu sound or music is possible while paused | `set_paused` [code] |
| Steps | 3 grass samples on every surface; own body, and others within 40 m | `on_footfall` [code] |
| Cries | `hurt` and `death` only from combat events. `cry("idle")`, `cry("aggro")` and `spit()` have **no game caller** | grep [code] |
| Ambience | One meadow loop, one wind loop by height, one rustle; same at noon, at night and in the desert | `update_ambience` [code] |
| UI | Click only on warn/OK toasts, not on buttons | `game_ui.gd:345` [code] |
| Levels [M] | Steps about -25 LUFS, peak -1.1 dBFS. `hit`, `hurt`, `block`, `click`, `rustle` peak near -35 dBFS. `spit` -38, `dodge` -38. Meadow -31.6 LUFS | `ebur128` |
| Files | 2.1 MB, all CC0, ledger `CREDITS.md` (Kenney steps came from mirrors, not his page) | [code] |
| Agents | Godot runs of agents use the Dummy driver (A138) | AGENTS.md |

## 3. Basics
### 3.1 Events without sound
All of these are signals that already exist. Audio only listens.

| Event | Signal today | Sound | Step |
|---|---|---|---|
| Bite, peck, pounce, charge landing | `hit_fx`, `impact` (action layer), CB 1 | contact by weight and by target: flesh, plate, shell | A1 |
| Move wind-up and release, roar, flame | `action_event`, `MOVE_USED` 31 | one effort voice, own-body foley | A1, A4 |
| Stun, guard broken, interrupted, no stamina | CB 3, 5, 6, 8 | short distinct cues; "no stamina" is a breath | A1 |
| Projectile launched | CB 10 | spit, dart, throw by move | A1 |
| Kill, respawn, fled | 2, 4, 8 | death call, nest breath, running call | A4 |
| Refused order | 5 | soft UI "no" | A1 |
| Social skill, gift, bond made or broken | 10-13 | song, chew, bond phrase, broken phrase | A4, A6 |
| DNA, observe, chain, part found, evolve accepted | 15-17, 21-24 | UI family, one per meaning | A1 |
| Eat | 20 + `eat_bite` | tear, crunch, gulp by food and mouth (today: a pitched step) | A2 |
| Shard, cave, dug, recipe, volley | 25, 26, 28-30 | stinger; room change; dig scrape | A2, A5 |
| Fall | 27 | thump by weight and surface | A2 |
| Wings | flap phase of the rig (visual) | one whoosh per downstroke; airflow by airspeed | A2 |
| Water | wading depth and speed | splash per step, wade loop, underwater bus (later) | A2 |
| Fire, lava, rivers, falls, surf | world positions | emitters, at most 6 by nearness | A5 |
| Hatch, start screen, journal, editor, death veil | existing Godot scripts | §8 | A7 |

Not audible on purpose: path found/failed, arrived, acks.

### 3.2 Surfaces
There is no substrate map [code: A66, senses plan]. Godot picks a surface at the foot, read-only, in this order: water depth, then cave flag, then `CP_BIOME_*` with slope, then cover.

| Set | From | Samples |
|---|---|---|
| grass/meadow, forest litter, scrub | MEADOW, JUNGLE, DRY_FOREST, SCRUB | 4 each |
| sand | BEACH, DESERT | 4 |
| rock | CLIFF, BADLANDS, ALPINE, steep slope | 4 |
| snow/ice | SNOW, TUNDRA when snowy | 4 |
| mud/shallow water | water edge, depth under 0.15 m | 4 |
| cave stone | cave interior | reuses rock, with room |

Each step = heel layer (surface) + weight layer (low thump only above about 100 kg) + foot layer (claw, hoof, pad, sucker). Level and pitch follow the mass, replacing the radius curve. No sample plays twice in a row. At gallop, 4 feet at most 12 steps per second; more than that merges [S, T3].

### 3.3 Distance, occlusion, voice limits [S]
| Item | Start | Check |
|---|---|---|
| Distance law | inverse, `unit_size` by loudness class: step 3, call 8, roar 20, worm 40 m; `max_distance` 30 / 120 / 300 / 800 m | T4 |
| Air | `attenuation_filter_cutoff_hz` 5 kHz is the engine default [V]; loud classes 2.5 kHz far | T4 |
| Occlusion | one ray per important voice, every 0.2 s, at most 8 rays per frame; blocked = -8 dB and 1.2 kHz low-pass, 150 ms ease | T5 |
| Behind a hill | the ray hits terrain; calls keep -4 dB of diffraction floor so a warning is never lost | T5 |
| Cave, canyon | reverb by `Area3D` audio bus; `area_mask` default is 0, so it must be set [V] | listen |
| Polyphony | 32 voices: 6 own body, 8 calls, 8 combat, 6 steps of others, 4 UI/stingers | T3 |
| Stealing | lowest (priority, then loudness at the listener); never an alarm, the sentinel cue or the player's own death | T3 |
| Listener | on the creature's head position blended 50/50 toward the camera, orientation of the camera. The camera can be far (A135) | listen |
| Speed of sound | a far roar arrives late: d/343 s above 100 m, capped 1 s. Optional, off by default | owner Q10 |

### 3.4 Mix and loudness
- **Targets:** integrated -24 LKFS ±2, measured over at least 30 minutes of play; true peak at most -1 dBTP. Attributed to Sony ASWG-R001, seen only through a secondary page [V-sec]. Method: ITU-R BS.1770 (a -5 edition is published [V-sec]). The limiter sits at -1 dBTP.
- Headroom classes relative to the calm ambience at 0 LU: ambience 0, steps +2, others' calls +4, combat +8, roar/death/worm +14 short term [S, T1].
- Ducking: own roar, worm and story moments duck Ambience -6 dB and Music -4 dB, 80 ms down, 900 ms up [S].
- Buses: Master ← Music, SFX, **Creatures**, Ambience, **UI**. A `World` bus under SFX/Creatures/Ambience carries room and underwater. Pause fades `World`, not Master, so menu sound works.
- Old settings keep their meaning: `sfx` also sets `creatures` and `ui` the first time.

## 4. Creature voices
### 4.1 Model
Source-filter: an air source excites a tract of resonances. Parameters derive from the genome, deterministic from body hash, never from frame state.

| Parameter | Rule (starting) | Basis |
|---|---|---|
| Pitch F0 | `220 Hz × (M/30 kg)^-0.40`, clamp 25-3000 Hz [S, T6] | Larger is lower. Charlton & Reby 2016, 72 mammal species: log10 F0 against body mass -0.50 ± 0.09 [V-sec; the paper NO, so mass units unchecked]. -0.40 sits between that and the 1/3 of plain geometric similarity [C]. REAL |
| Tract length L | `0.17 m × (M/70)^(1/3)` × neck factor 0.7-1.8 from neck nodes [S] | 0.17 m for a 70 kg person [U]. Formant spacing slope -0.34 ± 0.05 [V-sec], which matches length ~ M^(1/3) [C]. REAL |
| Formants | `F_n = (2n-1)·c/(4L)`, c = 350 m/s, n = 1..5. A 30 kg hatchling: L = 0.128 m, spacing 1367 Hz [C] | Formant spacing shows size better than pitch does: Fitch 1997, 23 rhesus macaques [V-sec]. REAL |
| Mouth shape | jaws: F1 rises with gape; blunt snout: rounder, lower F2; beak: short, bright, +20 % F2-F3; trunk/trumpet snout: longer tube and nasal zero; mandibles: clicks, no folds | direction REAL, amounts [S] |
| Crest | one extra resonator at c/(2·L_crest) (open tube) | Weishampel 1981 on lambeosaurines: low calls in adults, higher in young [V-sec]. Our crest is smaller, so the depth is STRETCH |
| Throat/spitter sac | closed-mouth boom: one low resonance, pure tone; only above about dove size | Riede et al. 2016: closed-mouth calls evolved at least 16 times in birds, mostly in large ones [V-sec]. REAL |
| Frill, feathers | short rustle layer on display | REAL |
| Insect wings, plates | stridulation: pulse train by scraping rate | REAL (crickets) [U] |
| No lungs or no mouth | stridulate, drum, hiss only | REAL |
| Temper | aggressive: lower, rougher, steeper attack. Timid: higher, purer, shorter. Territorial: long and repetitive | Morton 1977, lower and harsher = hostile, higher and tonal = friendly [V-sec]. REAL |
| Roughness | amplitude modulation 30-150 Hz, only in pain, alarm and hunt | Arnal 2015, human screams sit at 30-150 Hz modulation [V-sec]; using it for animals is our extension |
| Chaos | jitter and noise bursts, 0-25 % of the call; subharmonic at F0/2 | Terrade 2025: in 98 resynthesised calls chaos raised alarm for listeners, the other nonlinear effects did not [V-sec]. REAL |
| Age | hatchling: M alone gives the pitch, plus cracks; elder: more breath, slower vibrato | REAL in kind, amounts [S] |
| Individual | ±6 % pitch, ±4 % tract, vibrato rate, one ornament out of 8, from the individual's seed | named siblings (A137) sound like themselves |
| Very large (over about 5 t) | F0 near 25 Hz is below small speakers: add harmonics at 60-150 Hz so it is felt | STRETCH for audibility |
| Legendary organs | layer, not a voice (crystal ring, magma rumble) | LEGENDARY |

Limits: mass must be read from the body generator's existing volume estimate; if none is usable, `M = 1000·4/3·π·r_eq³`, written in the lab [S]. Two bodies with the same parts and size sound alike by design; the individual seed separates them.

### 4.2 Calls
| Call | Length | Shape | Trigger (presentation) |
|---|---|---|---|
| Greet | 0.3-0.6 s | tonal, rising | friend or sibling within 8 m, at most 1 per 20 s each |
| Alarm | 0.15-0.3 s × 3-5 | fast onset, roughness, chaos with urgency | state turns alert or hostile |
| Pain | 0.2-0.5 s | falling, rough, scaled by damage share | CB 1; at most 1 per 0.6 s, not on every hit |
| Song | 1 beat per pulse, 4-8 pulses | pure, vibrato, theme notes (§4.4) | befriend sing pulses |
| Hunt | 0.6-1.2 s | low, long, slight rise at the end | hostile chase start, charge |
| Sentinel | calm: 0.2 s soft every 6-10 s. Urgent: 0.12 s × 6, rising rate | the calm/urgent pair comes from meerkat sentinels (senses plan §3.1); meerkats answer more strongly to nonlinear alarms (Townsend & Manser 2010 [V-sec]) | A125 sentinel when it exists |
| Roar | 0.6 s wind-up, 0.1 s peak, 0.6 s tail | matches the C clock: 6/1/6 ticks [code] | roar move |
| Death, idle | 0.8-2 s / 0.4 s | falling, breath-out / small | events 2-3 / state |

Alarm may call attention on screen, but it carries no information C did not already decide to show.

### 4.3 Godot implementation
| Option | CPU | Verdict |
|---|---|---|
| A. `AudioStreamGenerator` in GDScript | The docs say use C# or GDExtension, or drop to 11-22 kHz [V] | no |
| B. Subclass `AudioStreamPlayback` with `_mix` in GDExtension (docs: only practical there [V]) | about 90 operations per sample and voice × 48 k = 4.3 M op/s; 16 voices = 70 M op/s, about 1-3 % of one core [C, count from 5 biquads + source + envelope; T7] | later, for continuous growls |
| **C. Bake per body in GDExtension on a worker thread to `AudioStreamWAV`** | zero at play time beyond normal mixing | **recommended** |
| D. Bake offline to files | no runtime cost, but no player-made bodies | no |

Budget for C [C, S]: 24 kHz mono 16-bit = 48 kB/s. 10 bodies × 8 calls × 3 variants × 0.9 s = 216 s = 10.4 MB RAM; LRU cap 24 MB. Render target under 20 ms per second of audio on a worker; first body ready under 300 ms after spawn, until then the old sample plays [T7]. Pitch variation ±3 % at play by `pitch_scale`.

The same C++ file compiles native and (later) to WASM so the lab and the game share one source; until then a JS reference and fixtures with a tolerance.

**Determinism.** Seeds derive from body hash and individual id; presentation RNG is separate; no read from or write to `CpRng`; no event id and no snapshot bump. A test runs the same replay with audio on and off and compares hashes (T8). Cross-platform sample equality is not required, as nothing depends on it.

### 4.4 Befriend songs and the theme
- The theme is 8 notes. Each species sings notes 1-4 in its own register, scale colour and ornament; tier 2 adds 5-6, tier 3 all 8 (A79 tiers: more demanding). A wrong song sings a note flat with roughness, matching the cracked glyphs (A80).
- One song pulse = one note glyph = one trill (A80). Beat is 1.2 s with ±0.2 s [code], i.e. 50 beats a minute; the music runs at 100 so every second beat coincides in period.
- **Beats are phased per creature** (`beat_phase` [code]), so a song cannot align with the music clock. During a duel the score drops to an unpulsed drone in the theme key, and the creature becomes the melody. We never shift a game cue to fit music.
- On the bond, the score answers with notes 5-8 at the next bar. An allied species keeps its line: up to 3 bonded voices join the calm layer as a distant chorus.
- Pitch is quantised to the theme's scale only in songs, never in alarm, pain or hunt.

## 5. Living ambience
### 5.1 Layers
Bed (wind, water, insects; 2 loops crossfaded), then scattered voices (grains placed in the world, up to 6), then near events. All read climate and time; nothing is simulated.

| Biome group | Day | Night | Weather |
|---|---|---|---|
| Meadow, dry forest | small callers, insects | crickets-like pulses, one distant call | rain on leaves, gusts |
| Jungle | dense layers, drips | denser insects, low hoots | heavy rain masks calls |
| Desert, badlands, scrub | dry wind, sand hiss, sparse | near silence, far single calls | sand gust |
| Alpine, tundra, snow | wind in rock, ice ticks | muffled | snow = high cut |
| Beach, reef, cliff | surf with swell period | surf, sea callers | storm surf |
| Cave | drip, room tone | same | none |
| Underwater (lab later) | low-pass, own movement, clicks | whale | surface roar |

Scattered voices use **our own voice renderer**, small bodies by biome, so nothing has to be licensed. Calls follow a day curve: dawn peak 05:30-07:30 game time, midday dip, dusk peak [S, T9]. Weather reads the existing presentation values (cloud, fog, wind); no rain field is assumed, and rain ships only when the game has rain.

### 5.2 Predator silence
Nestlings are reported to fall silent near predators, and alarm calls spread between species [V-sec]. Rule, read-only: the strongest hostile within 60 m, from existing state, gives threat 0..1. Scattered voices within 40 m of it stop in 0.4-1.5 s, nearest first, so the silence has a direction. They return one by one after 12-25 s. The bed drops 4 dB, never to zero. One alarm may precede the silence. It must not reveal a creature C marks hidden before its cue: hidden ones (`cp_stage_creature_hidden`) are excluded until revealed [S, T10]. Later, when concealment exists, the sense system decides what this layer may read.

### 5.3 The giants (hooks only; their labs come first)
- **Worm (A126, A128, A130):** felt before heard: 25-40 Hz with 60-120 Hz harmonics, sand hiss, all small callers stop. Distance read through rate of thumps. Being eaten: sound collapses to muffled, then nothing. REAL in kind, size LEGENDARY.
- **Balloons (A131, A132):** near-silent gas hiss and membrane creak overhead, tentacle whip; a shadow and a pitch drop before the grab. Overhead direction is weak in stereo, so a visual cue is mandatory.
- **Whale / living island (A131, A132):** very slow theme at quarter speed, 20-60 Hz with harmonics. Heard 800 m under water; the easter egg is that the island's hum is the song. Long-range low calls REAL, island STRETCH.

## 6. Music
### 6.1 One theme, layers
Theme: 8 notes, original, 100 bpm, 4/4 (bar 2.4 s [C]). Same key centre for all pieces so any two crossfade.

| State | Layers on | Enter | Leave |
|---|---|---|---|
| Menu | pad + theme | start | 2 bars |
| Calm explore | pad; theme fragment every 3-5 minutes; mostly silence | default | |
| Night / stargaze | glass layer | dusk | dawn, 8 bars |
| Wonder (vista, secret, shard) | full theme once | event, next bar | end |
| Unease | low drone, theme inverted | threat over 0.4 for 2 s | under 0.2 for 8 s |
| Combat | + percussion 1, 2 by intensity | hit exchanged | 6 s after the last hit, 2 bars |
| Befriend | drone only (§4.4) | order locked | answer phrase |
| Nest / hatch | warm variation | at the nest | 2 bars |
| Loss | two notes | death, lineage end | silence |
| Worm, boss | its own low layer, no theme | trigger | |

Rules [S]: music at most 40 % of calm play time (T11); state dwell at least 4 s; no change faster than one bar except death and swallow, which cut. Threat reads the same read-only value as §5.2.

Godot: `AudioStreamSynchronized` per state for layers (up to 32 streams, per-stream volume [V]); `AudioStreamInteractive` for state changes (next beat, next bar, end of clip; filler clips [V]). Pitfall: synced layers all decode even when silent; count stems in the CPU budget (T7).

### 6.2 How to make it: terms at 2026-11-25
| Tool | Ownership and commercial use | Games | Stems | Training and disputes | Verdict |
|---|---|---|---|---|---|
| **Stable Audio 3** (open weights Small and Medium, or hosted) | Community License: you own outputs "to the extent permitted by applicable law"; ends over $1M yearly revenue; outputs may not be used to build a foundation model; "Powered by Stability AI" duty when distributing the *Materials* [V, agreement dated 2024-07-05]. The model's own LICENSE file: [NO, 401] | Vendor page lists game audio as a use, no limit by media [V, vendor's own page, updated 2026-09-09] | none stated | Card: 806,284 AudioSparx + 472,618 Freesound (CC0, CC BY, Sampling+), filtered for copyrighted music [V]. CC BY and Sampling+ obligations towards outputs not examined | **First choice.** Local run needs an install and the owner's GPU |
| **ElevenLabs Music** | You keep rights in output; rights stay under the plan at creation [V, updated 2026-10-09] | Every plan up to Business excludes **Studio Games**; an Indie Game is under $500k revenue since release, plus a developer revenue limit whose amount was not captured; 60 days to change plan if exceeded [V]. Free plan has no downloads. Music libraries prohibited | not in the terms | Deals with Merlin and Kobalt, basic tier trained on production music [V-sec]; no lawsuit on the music model found | **Second.** Needs a success plan |
| **Suno** | Paid: Suno assigns its rights; commercial use only of **downloaded** output within the tier allowance; no promise that copyright exists; watermark may not be removed [V, effective 2026-09-03] | Help page names video games [V] | not verified | GEMA v. Suno, Munich, 2026-07-31, against Suno, first instance, appealable [V press]. UMG and Sony still suing, Koda, class actions [V press]. No November 2026 status found | **Not now** |
| **Udio** | Terms page did not load [NO] | unclear | downloads (audio, stems) off after the UMG deal, per 2025 press and a 2026 secondary page [V-sec] | settled with UMG and Warner | **Not usable** |
| **AIVA** | Only Pro (€33/month, billed yearly, +VAT) gives you the copyright; lower tiers name AIVA as owner [V] | "video games" appears only in a definition; Pro "full monetization" [V] | not mentioned; MIDI yes | not examined | **Good sketch tool:** MIDI can be rewritten by a person |
| **ACE-Step 1.5** | Code MIT [V]; weights licence unchecked | no limit seen | track separation and layers [V] | training data not stated on README or abstract [V]; asks users to verify originality | Experiments only, not shipping |
| Human composer | by contract: assignment or exclusive game licence, stems, right to adapt | yes | yes | none | **Safest** |
| Owner records theme, our synth renders | ours | yes | yes | none | Safest and free; best seed |
| CC0 music | public domain dedication; check uploader really owns it | yes | rarely | fake CC0 uploads | Stopgap only |

Read all terms again on the day any track is accepted; save the page text and date in the ledger. No account exists today.

**Copyright.** US Copyright Office (2025): prompts alone are not authorship; human selection, arrangement and modification can be protected [V]. Rules in the EU and Spain were not researched. So: a human-written theme, human arrangement of layers, and edits recorded, which is also what makes the music ours.

**Steam.** The Content Survey covers "any kind of content that ships with your game and is consumed by players" made with AI; live-generated adds a description of guardrails; efficiency tools are "not the focus" [V]. Music is a kind of content players consume (our reading). How it appears on the store page was not stated on that page; press says it is shown to buyers [V-sec]. **Pre-generated only**: no live AI audio, ever. Draft sentence: "Some music layers were generated with AI tools and then edited and arranged by the developers. All creature voices are synthesised by the game's own code." One 2026 count says nearly half of new Steam games in October 2026 disclosed AI [V-sec, not checked].

### 6.3 Original, not imitation
- Prompts describe instruments, tempo, mood, mode and texture. Never an artist, game, film, composer, song or "in the style of" (ElevenLabs bans names [V]; we ban them everywhere).
- The theme is made here first. Generated layers have to contain or accompany it. No reference audio that we do not own is uploaded; no upload at all without the owner's yes.
- Palette limits: our own (bone flutes, skin drums, glass, throat tones from the voice renderer). 
- Before accepting: one human listens against an "reminds me of" list; a melody search on the 8 notes; any named match rejects the track. No automatic check proves originality.

### 6.4 Provenance record
One JSON per track in `godot/audio/music/provenance/<id>.json`: id, files and sha256, tool, model and version, plan, date, terms URL and saved-text hash, full prompt, seed, source inputs (with their rights), human edits (who does what role, not names), licence, download proof, disclosure yes/no, originality check result, accepted by (owner, tracker id). No personal data.

## 7. Files, formats, sizes
```
godot/audio/sounds/<family>/...ogg     godot/audio/ambience/*.ogg
godot/audio/music/<piece>/<stem>.ogg   godot/audio/music/provenance/*.json
godot/audio/data/{events,surfaces,mix,captions}.json
godot/audio/CREDITS.md (one row per file; replaces sounds/CREDITS.md)
godot/extension/voice_synth.{h,cpp}    web/gaitlab/voice_core.js
```
Formats [S]: one-shots mono 48 kHz Ogg Vorbis q4 (or WAV under 0.3 s); ambience stereo q3; music stereo q4 about 96-128 kb/s; masters stay out of git.

Budget [C]: one-shots 8 MB; ambience 10 loops × 90 s × 12 kB/s = 10.8 MB; music 6 pieces × 2 min × 4 stems × 0.72 MB/min (96 kb/s) = 34.6 MB; total **cap 60 MB shipped**, 24 MB voice RAM (T12). Music streams; one-shots load.

Ledger test: every audio file under `godot/audio` has exactly one row with source, author or tool, licence, edits, sha256; the suite fails otherwise (T13). Accept CC0, our own, CC BY with credit (G59). Reject NC, ND, SA, "royalty free" without text, and Freesound items whose uploader is in doubt.

## 8. Story moments
| Moment | Sound |
|---|---|
| Start screen, galaxy opening, six epochs | one drone; each epoch adds one layer of the theme: cell = pulse, creature = voice, band = drum, realm = choir-like voices, industry = iron rhythm, space = all, sparse |
| Hatch (A73, A116) | inside: muffled outside world and heartbeat; pecks from the real clip times; cap off = the first clear sound; first breath; **first call is the player's own rendered voice**; first step |
| First own voice in the editor | preview button; part change re-renders the call (under 300 ms) |
| First bond, species alliance | answer phrase, chorus voice joins |
| Night sky (A139 look to confirm) | music recedes to one note at a time; a meteor is silent; stargaze lowers ambience 6 dB |
| Summit / vista | wind opens, theme once per place per game |
| Death, egg spent, lineage end | world muffles; two falling notes; ancestor's call answers from the nest |
| Ancestor cousin met (A13) | it calls with the voice of the body you had |
| Swallowed by the worm | cut to dull pressure, then silence 2 s |
| Evolve | old voice slides into the new one in 1.5 s |

## 9. Accessibility
- Volumes: Master, Music, Creatures, Effects, Ambience, UI, each with mute. Xbox guideline 105 asks for separate control per type of audio, a mono option and the ability to pause audio [V, page dated 2026-11-13].
- **Mono** toggle; stereo width slider. With mono, direction moves to captions.
- **Sound captions**: text + direction arrow + distance band, e.g. "Alarm call, left, near". Priority: alarm, hunt, worm, overhead, sentinel, then songs. At most 3 lines, 2.5 s, size 3 steps, ES/EN, dark plate. Caption carries nothing a hearing player would not know (T10 covers hidden hunters).
- **Reduced startle**: caps fast rises (attack at least 120 ms, peak at most +6 LU over the running level), removes surprise stingers; roars keep their visual cue.
- **Night mode**: range compression. **Roughness** slider 0-100 % for rough and chaotic parts (sensory comfort).
- Nothing in gameplay depends on hearing alone: befriend beat keeps its visual ring.
- Volumes persist; keyboard reachable; no autoplay before first input.

## 10. Build steps, small to large
WIP limit applies; each step needs a tracker test before launch (no tracker ids exist yet).
| Step | Work | Depends | Gate |
|---|---|---|---|
| **V0** | Voice lab in the browser | none | brief; owner picks |
| **A0** | Levels, dead callers, limiter, voice stealing, bus split, pause fix, replay hash test | none; after the owner stops playing | T1 T2 T3 T8 |
| **A1** | Event table for combat, UI; ledger test | A0 | T2 T13 |
| **A2** | Surfaces, weight, wings, water, eating | A1; biome lookup (M4) | T3 T14 |
| **A3** | Distance, occlusion, rooms, captions v1, mono | A1 | T4 T5 |
| **V1** | `voice_synth.cpp`, fixtures against the lab, worker bake, cache | V0 pick | T6 T7 T8 |
| **A4** | Calls wired, individual voices, editor preview | V1 | T6 T10 |
| **A5** | Ambience, predator silence | V1, A3 | T9 T10 |
| **A6** | Theme chosen, befriend songs | A4, befriend port S7/S8 | owner; beat error under 1 tick |
| **M0** | Three 30 s sketches: owner seed + one AI route + synth route | Q4-Q6 answered; account or install by the owner | blind pick |
| **M1** | Music state machine on synth placeholders | A0 | T11 T7 |
| **M2** | Final stems, provenance, disclosure text | M0, M1 | T12 T13 |
| **A7** | Story moments | A4, M1, their art branches | owner |
| **A8** | Giants | their labs | own briefs |
MVP needs V0, A0-A2, V1, A4, a small A5 and one music piece. Deliberately not in the MVP: occlusion beyond one ray, chorus, giants.

## 11. Tests
| Id | Number |
|---|---|
| T1 | 30 min offline record: -24 ±2 LKFS, true peak ≤ -1 dBTP |
| T2 | every event in `events.json` has a sound or an explicit silence; 100 % of shipped files referenced |
| T3 | scripted 12-creature fight: never over 32 voices, 0 protected voices stolen, no sample repeated back to back |
| T4 | level at 5/20/60/120 m within 2 dB of the law |
| T5 | ray cost ≤ 0.2 ms per frame; blocked voice -8 ±1 dB; no flip faster than 150 ms |
| T6 | 10 bodies: F0 and formant spacing fall with mass (rank correlation ≤ -0.9); blind order by size ≥ 8 of 10; call identified by meaning ≥ 70 % (chance 1 in 6) |
| T7 | audio thread ≤ 5 % of a core at 32 voices + music; frame cost ≤ 0.5 ms; bake ≤ 300 ms per body |
| T8 | one replay, audio on/off/Dummy: identical hash |
| T9 | day curve peaks at the scheduled hours ±15 min |
| T10 | silence starts ≤ 1.5 s after threat, never for a hidden creature, returns in 12-25 s |
| T11 | 60 min bot run: music ≤ 40 % of calm time; no state flip under 4 s; layer drift ≤ 5 ms |
| T12 | shipped ≤ 60 MB; voice RAM ≤ 24 MB |
| T13 | ledger complete; provenance present for each AI file |
| T14 | surface under foot matches the map at 200 probe points ≥ 95 % |
Analysis is by WAV and ffmpeg/Python; agents never use the owner's sound device.

## 12. Risks
1. Synthetic voices sound toy-like. Mitigation: lab first with a stop rule: if fewer than 3 of 6 bodies are "keep", add breath and noise layers once, then fall back to CC0 recordings morphed by body.
2. Legal drift of AI terms; dated ledger, human theme, replaceable stems.
3. Community rejects AI music; disclosure and a human alternative costed in M2.
4. Repetition fatigue; cooldowns, variants, silence as default.
5. Sound leaks hidden information; T10.
6. Agent noise on the owner's machine; Dummy driver, offline rendering.
7. Beat and music clash; drone rule (§4.4).
8. Low calls inaudible on laptop speakers; added harmonics.
9. Biome and water data change with M3/M4; surface lookup is one function.

## 13. Owner questions (default in bold)
1. Voice character: **natural animal first, slight alien colour**, or openly alien?
2. Voices baked per body at spawn/evolve (**yes**), not live-synthesised?
3. Must voice follow the body strictly (**yes, with one "colour" slider in the editor**), or may the player choose it freely?
4. AI music route: **Stable Audio 3 sketches after your OK on install and GPU**, ElevenLabs plan, or human composer? Nothing happens before you answer.
5. Who makes the 8-note theme: **you hum or pick one of the lab's candidates**, a composer, or generated?
6. Fallback budget for a composer: **decide after hearing M0**; reserve nothing now.
7. AI disclosure on Steam in plain words as in §6.2 (**yes**)?
8. Music amount: **sparse, at most 40 % of calm time**, or constant?
9. Predator silence as a real clue (**yes**, never for hidden hunters)?
10. Delayed sound for far roars (**off by default, test in A3**)?
11. Own species' voice: a hatchling's **higher pitch and cracks drop as it grows** (yes)?
12. Befriend songs carry the theme, score drops to a drone during duels (**yes**)?
13. Listener between creature and camera (**50/50**)?
14. Captions: **off by default, offered at first start**?
15. Run A0 (levels and dead calls) **before** the Godot voice work, right after you finish playing (**yes**)?
16. CC BY sounds allowed with credit (**yes**, CC0 preferred, as G59)?

## 14. Sources
Opened 2026-11-25 [V]: elevenlabs.io/music-terms · suno.com/terms · help.suno.com/en/articles/9601665 · stability.ai/license · stability.ai/community-license-agreement · stability.ai/explainers/stable-audio-vs-competitors-licensing-export-rights-and-self-hosting-compared · huggingface.co/stabilityai/stable-audio-3-medium · aiva.ai and aiva.ai/legal/1 · github.com/ace-step/ACE-Step-1.5 and LICENSE · arxiv.org/abs/2602.00744 (abstract) · partner.steamgames.com/doc/gettingstarted/contentsurvey · copyright.gov/newsnet/2025/1060.html · musicbusinessworldwide.com/suno-infringed-copyright-in-gema-case-german-court-rules · learn.microsoft.com Xbox guideline 105 · docs.godotengine.org: AudioStreamGenerator, AudioStreamPlayback, AudioStreamPlayer3D, AudioStreamInteractive, AudioStreamSynchronized.
Search extracts only: Charlton & Reby 2016 (10.1038/ncomms12739) · Fitch 1997 · Morton 1977 (repository.si.edu) · Arnal 2015 (PMC4562283) · Terrade 2025 · Townsend & Manser 2010 (PMC3030881) · Riede 2016 (10.1111/evo.12988) · Weishampel 1981 · americanornithology.org nestlings · allaboutbirds.org alarm network · voxbooster.com (ASWG numbers) · Steam adoption press · Udio press · ElevenLabs/Kobalt press.
**Not opened:** nature.com (login redirect), PMC3030881 (browser check), Stable Audio 3 LICENSE.md (401), Udio terms (empty), PC Gamer article (no body), ASWG-R001 itself, the Riede PDF (redirect not followed), gameaccessibilityguidelines.com (blocked). Marler 1955 and Koutseff 2018 were not found and are not used.
