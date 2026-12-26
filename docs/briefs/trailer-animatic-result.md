# Trailer animatic: result, round 2 (2026-12-25)

Page: http://127.0.0.1:8765/cinematics/build/trailer-3/index.html (local, not published). Eleven versions in three groups: Ours (2), Free (3), Yours (6).
Made by `tracks.py` (where to cut), `keys.py` (tuning), `sound.py`, `film.py`, `check.py`, `round2.sh`, `make_board3.py` in `~/Desarrollo/cpore-refs/trailer/`. Nobody has heard any of it.

## What was done to each outside track
Same shape for all: quiet part under the opening, its own run-up under the song, its arrival at 19.2 s as the pack runs in, dulled and lowered under the creator, its peak on the roars from 25.5 s, cut dead at 29.2 s, its big hit on the island at 43.5 s, and the end under the name. The pass keeps our rumble, then the planned silence.
Cuts are on the track's own hits, cross-fades 45 ms. Tempo change at most 4 % (plus = slower, longer). All pieces of a track are brought to set levels.
**Pitch, not asked for:** the game's do is 341 Hz, 40 cents under F, and all the tracks are tuned normally, so the song's notes would sit a quarter tone away from the music. Each track is moved by at most 62 cents (3.6 %), without changing its tempo, so that do, mi, sol fit its key. The key is a measured guess.

Seconds inside the track:

| Track | Opening | Song and pack | Roars | Island | Name | Pitch | Most likely to sound wrong (time in the film) |
|---|---|---|---|---|---|---|---|
| Primal Carnage | 6.5 to 18.5 | 14.4 to 24.8, arrival at 18.4 (-2.0 %) | 70.0 to 73.5 (+3.1 %) | 26.6 to 30.3 (+4.2 %) | last chord, 147.4 | -14 cents | 25.5 s, going into the roars: that piece starts on a weak hit, off the track's own beat |
| Sentinel | 1.0 to 13.0 | 7.7 to 17.9, arrival at 11.6 (+0.0 %) | 173.3 to 176.8 (+1.5 %) | 177.6 to 181.5 (-1.0 %) | the island piece fades | +61 cents | 19.2 s, as the pack runs in: the track has little build there (3 dB), so the arrival is made by turning the run-up down. Its third roar also has a louder hit of the music 66 ms after it |
| War Theme | 146.2 to 158.2 | 158.1 to 168.2, arrival at 162.0 (+1.0 %) | 21.3 to 24.9 (+0.5 %) | 1.2 to 5.1 (+0.5 %) | the island piece fades | -39 cents | 43.5 s, the island: it is the start of the track, off the measured beat. Also a music hit 62 ms after the third roar |
| Lux Revelo | 1.2 to 13.2 | 112.0 to 122.2, arrival at 115.9 (-0.5 %) | 127.3 to 130.9 (+0.0 %) | 123.0 to 127.0 (+0.0 %) | last chord, 172.6 | -42 cents | 43.5 to 47.4 s: soft attacks and a weak beat, so the island may swell instead of hit |
| Bones of the First Sky | 2.2 to 14.2 | 11.1 to 21.6, arrival at 15.1 (-2.4 %) | 78.3 to 82.0 (-0.5 %) | 71.9 to 75.8 (+0.0 %) | last chord, 215.4 | -44 cents | 21.9 s, the burst: only one of the five cuts after the arrival meets a hit of the track |
| Path of Light | 2.8 to 14.8 | 88.0 to 97.9, arrival at 91.8 (+3.1 %) | 115.0 to 118.7 (-2.9 %) | 144.2 to 148.1 (+0.0 %) | the island piece fades | +60 cents | 25.5 s, into the roars: the piece before is slowed 3 % and this one is sped up 3 %, so the pulse jumps by 6 % |
| Rise Emotion | 57.8 to 69.8 | 14.4 to 24.5, arrival at 18.2 (+1.5 %) | 31.5 to 35.0 (+2.6 %) | 41.1 to 44.9 (+2.6 %) | last chord, 68.6 | +62 cents | 15.3 to 19.2 s: the track is as loud before the arrival as after it (0.6 dB), so the build is only our volume. Also 12.6 s: the opening is taken from the end of the track and holds its last chord, heard again under the name |
| Remnant Surge | 9.5 to 21.5 | 23.8 to 34.2, arrival at 27.8 (-1.5 %) | 79.9 to 83.5 (-1.0 %) | 64.9 to 68.8 (-0.5 %) | last chord, 202.9 | -37 cents | 1.8 to 13.8 s: it has no quiet part; the opening is the loud track turned down and dulled |
| Intense Orchestral | 0.2 to 12.2 | 43.7 to 54.1, arrival at 47.7 (-1.5 %) | 30.0 to 33.7 (-2.9 %) | 59.7 to 63.4 (+4.2 %) | last chord, 66.0 | -46 cents | 1.8 to 13.8 s, the same: no quiet part, turned down and dulled. Stretch is at the limit on the island |

## Measured on the finished films
- All eleven: -15.9 LUFS; true peak between -2.1 and -1.9 dBTP; first second, dead cut, "the pack stands" and the black below -145 dBFS.
- The music is at least 7 dB under every footstep, roar, song note and breath (set by code before the limiter, 10 dB for the roars; approximate loudness curve).
- Furthest of 23 hits from its cut: 9 ms in eight versions, 20 ms in Primal Carnage, 66 ms in Sentinel and 62 ms in War Theme (one frame is 33 ms). Those two are the third roar only: a hit of the music is measured there; in the sounds-only track every hit is within 12 ms.
- The arrival is held at least 11 dB above the run-up in the music itself (starting value).
- "Yours": Pixabay Content License, page not confirmed. The one-second ElevenLabs file is left out.

---

# Round 1 (the outside tracks and their measurements here are replaced by round 2)

Page: http://127.0.0.1:8765/cinematics/build/trailer-3/index.html (local, not published). Sheet: `docs/evidence/cinematics/trailer-animatic.jpg`.
Made by `edl.py` (the cut), `sound.py`, `film.py`, `check.py`, `make_board3.py` in `~/Desarrollo/cpore-refs/trailer/`; new stills by `godot/game/tests/trailer_boards.gd` (boards `alone1`, `alone2`, `win1`, `win2`).
Nobody has heard it. Everything below is measured, not listened to.

## What changed in the story
The bite on the thief (08) is now only the leap: we cut before it lands, into the raiders' mound, where three stand up and throw you back. After the song, the same mound from the same camera, with the pack: it bursts. In our own music the tune starts at the lost mound and is cut off after two notes; at the won mound it is whole.

## The cut: one beat is 0.6 s, every cut falls on a half beat
| Shot | Before | Now | | Shot | Before | Now |
|---|---|---|---|---|---|---|
| black, footstep | 2.0 | 1.8 | | creator | 2.5 | 2.1 |
| nest | 2.5 | 2.4 | | four roars | 0.6 each | 0.6 each |
| thief takes the egg | 1.5 | 1.5 | | thrown by the spines | 1.6 | 1.5 |
| it runs | 1.25 | 1.2 | | giant far off | 2.5 | 2.4 |
| egg breaks | 1.25 | 1.2 | | footstep beside you | 2.0 | 2.1 |
| you stand up | 1.5 | 1.5 | | its face | 3.0 | 3.0 |
| chase | 2.0 | 1.8 | | the pack stands | 3.5 | 3.0 |
| the leap | 1.5 | 0.9 | | you sing to it | 2.5 | 2.7 |
| **mound, alone** | none | **1.5 + 1.5** | | black | 1.0 | 0.9 |
| song | 3.0 | 2.4 | | island | 4.0 | 3.9 |
| nose to nose | 2.0 | 1.5 | | name | 2.5 | 2.6 |
| the pack runs | 2.0 | 1.8 | | **total** | **50** | **50** |
| mound, together | 2.0 | 0.9 + 1.5 | | | | |

## Sounds
- The game's own files: aggro (raiders, the four roars, the giant's far call at half speed), hit, block, hurt, death, dodge, idle, grass-rustle, step-0/1/2, click, meadow, wind, and the four song notes as the game makes them today (AL-15 is not picked).
- New, made with code (sines and filtered noise, fixed seed, like the AL-15 candidates): the giant's footstep, its breath, the heartbeat, the drums (also under hits and roars), and the two "Ours".
- Downloaded music (A275), outside the repo with `LICENCES.md`: "Primal Carnage" and "Sentinel" by Scott Buckley, CC BY 4.0 (scottbuckley.com.au/library); "War Theme" ver 2 by Spring Spring, CC0 (opengameart.org/content/war-theme). Each is cut into four pieces: a low bed, the pack, the roars, the island. The song and the lost mound's end have none of it.

## Measured on the finished films
| | Ours | Ours, darker | Primal Carnage | Sentinel | War Theme |
|---|---|---|---|---|---|
| Loudness, LUFS | -15.9 | -15.9 | -15.9 | -15.9 | -15.9 |
| True peak, dBTP | -1.9 | -2.1 | -2.1 | -2.0 | -2.1 |
| Furthest hit from its cut, of 23 | 9 ms | 9 ms | 9 ms | 63 ms (*) | 9 ms |
| Least distance of the music under footsteps, roars, notes, breath | 7 dB | 7 dB | 7 dB | 7 dB | 7 dB |

- One frame is 33 ms. (*) Only the third roar: in the mix the detector finds a rise in Sentinel itself; the roar sits within 4 ms of its cut in the sounds-only track. The other 22 are within 9 ms.
- Silence: the first second, the cut before the giant, the whole of "the pack stands" and the black after it are below -150 dBFS.
- -16 LUFS is a starting value; the owner's ear decides. The music distance is set by code before the limiter, with an approximate loudness curve.

## Rough
- "Ours, darker" and the drums of "Ours" live mostly below 150 Hz: on a laptop or phone they will be thin. Listen with headphones.
- The outside tracks: see the table of round 2.
- Shots 03 to 06 keep the old trees; 16 is an older creator, in Spanish. The two noses in 12 are closer but do not touch. The nest tree's roots still show a little on the slope.
- At the mound the raiders are low bodies in shade: "too strong" is carried by three against one and by the throw, less by their size. In the film they should be lit and nearer.
- The spikes that fly out of the bursting mound are plain white, not striped.

## Questions for the owner
1. Which music, by ear?
2. Does the lost mound feel strong enough, or should it last longer (time would come from the song or the island)?
3. The new ending (you sing, black, the island answers): yes?
