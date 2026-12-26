# Trailer: the story beat, and an animatic with sound and music

Tracker test: AL-20 (the trailer). Decisions: A274 (this task), A273 (third storyboard), A268 (plan). Pillars 3 (the pack is yours: the trailer's whole point is "you need friends") and 4 (exploration pulls: the giant and the island), `docs/VISION.md`.

Branch `ui/cinematics`, worktree `/home/diego/Desarrollo/cpore-wt/cinematics`. This is storyboard work: no play code, no film renders, nothing published, nothing put into the game.

## The owner's words (2026-12-25, to Claude)

"yeah now the storyboard is much cooler. we should add music and sound as well? it should feel epic, like, you are going for this creature but they are too strong. you need FRINEDs and then you go about to friend that creature and together defeat them. altogether it feels really cool"

Claude's reading, not the owner's words: "this creature" is the raiders who took the egg, "that creature" the Rondo. Say so on the page only if it helps the owner correct it.

## 1. The story must be felt: lost alone, won together

Today's third storyboard goes thief, chase, bite (you win, shot 8), song, pack, mound. Nothing in it is too strong for you, so the friends are a nice extra and not a need.

Change it so the cut says, without a word on screen:

1. They take the egg and you go after them (as now, shots 3 to 7).
2. **You reach the raiders' mound alone and it is too much:** the guards stand up, you are thrown back or driven off. One new beat of about 2.5 to 3 s. This is true to the alpha: a player who goes to the mound without the herd meets three guards (bot runs lose there even with friends).
3. You need friends: the song with the Rondo (as now).
4. **The same mound, from the same camera, now with the pack, and it bursts.** The two mound shots must rhyme so the eye reads "same place, different ending".
5. Evolving, the giant and the ending stay as they are.

Whether shot 8 (the bite on the thief) stays, shrinks or becomes the moment you are thrown back is yours to judge; give the owner the version you believe in and say in one line what you changed. Keep 50 s: take the seconds from the long holds (shots 9, 13, 22, 25 are the candidates), not from the giant's entrance.

New stills needed: the mound alone (lost) and the mound with the pack from the matching camera. Shoot them in the valley as it is in the storyboard now. While you are there, fix the rough spots you listed if they are cheap: the floating roots in shot 2, the noses in shot 10, the raider thrown back in shot 18. Shots 3 to 6 keep the old trees until the opening film is redone; do not re-render films for this.

## 2. An animatic: the storyboard as a 50 s video with sound

The storyboard page shows pictures one after another. The next step is a video the owner can play: each still held for its planned time, with a slow move on it (a push in, a drift, a shake on the footsteps), cut on the beat, with the sound and the music under it. `ffmpeg` only (zoompan or crop and scale on the stills); 1280 × 720 at 30 fps is enough.

### Sound
From the game's own sounds first: the thud, the bite, the calls, the song notes, the grass, the roar (`godot/audio/sounds/`, and the unused candidates in `godot/audio/sounds/candidates/`; the sound page of `audio/sound-ear` lists what exists and what is silent today: `/home/diego/Desarrollo/cpore-wt/sound-ear/docs/briefs/`). Where the game has no sound yet (the giant's footstep, its call from far, a heartbeat), make one with the same tools the game's sounds were made with and say on the page that it is new. The owner has not yet picked the bite, the herd's song and the giant's call on the sound page (AL-15): use the current ones.

### Music: candidates for the owner's ear
The owner picks by ear. Give two or three, each as its own version of the animatic:

- **M1, ours, grown from the game's notes.** The befriending notes (do, mi, sol, do') are the theme. One thin voice at the song; a second voice answers; drums enter when the pack runs; the theme goes low and wide for the four roars; everything drops to a rumble at the pass; three notes alone before the black; the theme comes back enormous over the island. Made in code with what is installed (no installs): big drums, low sustained voices, a choir-like pad, a long room. It must not sound like a phone ringtone: favour low register, slow attacks, few notes.
- **M2, ours, a darker variant** of the same theme (slower, drums only until the island), if M1 turns out busy.
- **M3 and M4, from outside, only if the owner says yes to downloading (tracker D-59; the coordinator will tell you).** CC0 or CC BY only, licence read from the source page and written down with author and link, files kept in `~/Desarrollo/cpore-refs/trailer/music/`, never committed. Until the yes: you may search and list three or four candidates with their licences, without downloading.

### What no agent can do
No agent can hear. Report what you measured, never how it sounds:
- integrated loudness and true peak of each version (`ffmpeg` `ebur128`), all versions within 1 LU of each other, peaks under −1 dBTP;
- music at least 6 dB under the sounds it must not cover (the footstep, the roar, the song notes);
- each hit within one frame of its cut;
- real silence where the board says silence (shots 22 and 24).
The first second is quiet, so the page cannot startle the owner.

## 3. The page

`build/trailer-3/index.html`, served at `http://127.0.0.1:8765/cinematics/build/trailer-3/index.html`. Add to it, above the shot list: the animatic, with one button per music version (plain names: "Ours", "Ours, darker", …), and nothing else new. On-screen text rule (A256): no explanations on the page beyond one line saying the trees and the crag are not in the game yet and one saying the pictures are stills, not the film.

## Rules
- One Godot at a time, software GL, `--audio-driver Dummy`, `timeout`, `nice -n 10`, isolated user data; look at `free -g` before each launch and wait under 4 GB.
- Scratch in the worktree's `build/`, never `/tmp`. Commit as you go. Do not commit downloaded files or audio taken from outside.
- Not ahead of the alpha: if the machine is loaded by the test queue, wait.

## Result
`docs/briefs/trailer-animatic-result.md`: what changed in the shot list (old and new timings), which sounds are the game's and which are new, the measured numbers above for each version, what is rough, and the questions for the owner (at most three).

## The owner's words
2026-12-25, to the coordinator, as they are:
> "yeah now the storyboard is much cooler. we should add music and sound as well? it should feel epic, like, you are going for this creature but they are too strong. you need FRINEDs and then you go about to friend that creature and together defeat them. altogether it feels really cool"

Answers in a question dialog, 2026-12-25, relayed by the coordinator (A275):
- Music downloads: "Yes, download a few". Two or three tracks, CC0 or CC BY only, into `~/Desarrollo/cpore-refs/trailer/music/`, never committed. The two versions made from the game's notes are still made; the owner compares all by ear.
- The downloaded trees, crag and rocks go into the game: yes. A separate task after package 8 (`docs/briefs/scenery-downloads.md` on main), not this one. The page keeps its line saying they are not in the game yet.
- Singing organ look: A. Rules: yes to both (two notes without the organ, three with it; either upgrade is enough to evolve).

## Round 2 (2026-12-25): the owner's own downloads, and music cut to the film

The owner chose "go with the free ones and our own" (A276), then downloaded six tracks and one short sound themselves and asked Claude to "check the ones Ive downloaded". Copies (the originals in the owner's downloads folder are not to be touched): `~/Desarrollo/cpore-refs/trailer/music/owner-2026-12-25/`. Never committed, never in the game.

By their names (`author-title-number.mp3`) they are Pixabay downloads; no agent has confirmed each page. Pixabay's licence allows free use, commercial too, without credit, and forbids passing the file on as it is. Write that in `LICENCES.md` as "Pixabay Content License, downloaded by the owner, page not confirmed", one row a file. They are for the trailer only.

Measured by Claude (nobody has heard them; tempo guesses are weak except where marked):

| File | Length | Loudness | Range | Shape of the level over time | Tempo guess |
|---|---|---|---|---|---|
| dpatterson_composer … lux-revelo | 2:58 | −14.2 LUFS | 11.9 LU | quiet start, builds for 20 s, dips at 65 to 90 s, climax at 110 to 130 s; little under 150 Hz | 146 (weak) |
| psychronic-bones-of-the-first-sky | 3:41 | −12.0 | 9.3 | quiet start, two swells in 35 s, long loud stretch to 135 s, then a drop | 169 (weak) |
| iamwanderingkhan-path-of-light | 3:09 | −13.3 | 9.3 | quiet 15 s, builds to a plateau from 50 s; strong low end | 110 (fair) |
| retrosunrise-rise-emotion | 1:14 | −14.7 | 10.2 | loud from the start, peak at 45 to 55 s, a real ending | 176 (weak) |
| psychronic-remnant-surge | 3:27 | −12.1 | 4.1 | loud and level from the first second | 143 (weak) |
| u_lz2hatwzm5-intense-orchestral … | 1:09 | −13.7 | 4.1 | loud and level; a tension bed | 120 (good) |
| ElevenLabs_A_deep_voice_booming … | 0:01 | | | one second, 17 kB: looks cut short; not used until the owner sends it again |

### What to do
1. **Cut every outside track to the film, not from its first second.** This applies to the owner's six and to the three you already have (your note says they were not re-timed). For each: find its beat and its sections by measurement; put a quiet part under the opening; make its first loud arrival land on the cut where the pack runs in; its peak on the roars; a hard stop into the silence at the pass; its biggest hit on the island shot; let it ring out under the name. Joins on a beat, cross-faded 30 to 60 ms (STARTING VALUES), no stretch of more than 4 % (STARTING VALUE). Where a track has no quiet part (remnant-surge, the intense orchestral one), duck it by level and say so.
2. The game's sounds stay on top as now (footstep, roar, notes, breath at least 6 dB over the music); the planned silences stay silent.
3. The page: group the buttons, "Ours" (2), "Free" (3), "Yours" (6), in the order of the table above. Same measured checks as round 1 for every version.
4. Report for each track what you did to it (which seconds went where, any stretch) and the one thing most likely to sound wrong, so the owner knows where to listen.
