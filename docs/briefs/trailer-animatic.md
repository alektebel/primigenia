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
