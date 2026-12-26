# Sound for the owner's ear

Decision: A266.2 (sound by the owner's ear before the alpha: the bite, the herd's song, the giant's call). Tracker test: **AL-15**. Pillar 4: "You hear them before you see them" (and pillar 1, where the song is the way to befriend).

Worktree `/home/diego/Desarrollo/cpore-wt/sound-ear`, branch `audio/sound-ear`, from `integration/alpha-candidate-5` at d3a59f64. Work only here. Do not merge into any other branch and do not push.

## Why
Nobody has listened to the alpha. Every agent run is silent by rule, and the owner played package 7 without judging its sound. `godot/audio/sounds/CREDITS.md` says it itself: basic sampled effects whose "suitability, loudness and loop seams still need the owner's listening review". The owner cannot review a list of files: they need to hear each moment as the player hears it, and choose.

## What to deliver
**One page the owner opens and listens to**, at `build/parts-review/sonido/index.html` (not committed), with everything it needs beside it (no outside requests). It is served over local http by Claude; do not open anything on the owner's screen.

### 1. The alpha by ear: one short clip per moment
A clip is 3 to 8 s of the real game with its real sound, picture included, so the sound is judged in its place. Record with the game's own mixer through `--write-movie` (it writes the sound with the picture; see `.claude/skills/cpore-media`). Moments, in the order of play:

nest at the start (ambience) | the egg is taken | you hatch | steps on grass, walking and running | the thief warns before it strikes | your bite lands | your bite misses | you are hurt | you dodge | a foe dies | the mound takes bites and breaks | a Rondo calls | you sing back, right and wrong | a friend joins | the creator: pick up a part, place it, a part you cannot pay | you evolve | the giant's call from far | the giant's step near you | you die and come back | the end card

For each moment the page shows: the clip, its name, and one mark when the moment is **silent today**. Nothing else.

### 2. Three candidates for the three sounds the owner named
For **the bite**, **the herd's song** (the Rondo's call and the notes you answer with) and **the giant's call**: today's sound and two alternatives, as three clips of the same moment labelled only A, B, C (keep which is which in the result note, not on the page). Each alternative must be clearly different in character, not a small variation.

Make the alternatives only from what we already own: the fifteen CC0 files in `godot/audio/sounds/`, the game's own voice code (`godot/audio/song_voice.gd`, `call_notes.gd`) and synthesis with FFmpeg or plain code. **Download nothing** (downloads are the owner's decision). The candidates live as files on this branch, unused by the game until the owner chooses.

The giant's call matters most: after evolving it is what draws the player to the pass (A263.4), so it must carry across the valley and sound like something very large and not hostile.

### 3. Loudness, measured
A table in the result note: every sound the alpha can play, with its length, integrated loudness and true peak (FFmpeg `ebur128`), where it is triggered, and whether it loops cleanly. Mark anything that clips, any sound more than 10 LU from the bed it plays over, and any loop with an audible seam. Do not fix them in this task; list them.

## Not in this task
No change to what the game plays, no new music, no change to game rules, no new on-screen text. The picks are applied in a later task, after the owner has listened.

## Numbers that prove it
| What | Number |
|---|---|
| Moments on the page | all 20 above, each with a clip of 3 to 8 s, or marked silent today |
| Candidates | 3 x 3, same moment and same picture within a row |
| Page | loads with the network off; every clip plays; total under 60 MB |
| Loudness table | one row per sound file and per synthesised voice the alpha uses |
| Existing tests | the audio tests that exist still pass; no game file changed outside `godot/audio/sounds/` additions |

Also write, in the result note, which of these sounds could carry a 50 s trailer with no outside music (`docs/plans/trailer.md` on main: a heartbeat, a drum made of footfalls, the three notes of the song, the giant's rumble). Two or three lines, no work.

## Machine rules (hard)
- **Silence.** Every Godot run uses `--audio-driver Dummy`. Never play a sound on the machine: no `ffplay`, `aplay`, `paplay`, `mpv` or a browser with sound. You judge sound by measuring it and by looking at spectrograms (`ffmpeg ... showspectrumpic`), and you say plainly that you could not hear it.
- The machine is overloaded (load over 100, swap full). Run **one Godot at a time**. A timeout or a silent death is load before it is a bug: rerun once before you debug. Report costs as counts, not timings.
- Software GL only: `LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`. Every Godot run: `timeout`, `nice -n 10`, `--check-only` first for a new script. Clips at 1280 x 720 or smaller are enough.
- Isolated user data for every Godot run: `XDG_DATA_HOME`, `XDG_CONFIG_HOME` and `XDG_CACHE_HOME` inside this worktree's `build/`. Never write to `~/.local/share/primigenia`.
- Kill only what you started, by the pid you recorded. Never `pkill` (in any form, `pkill -P` included), `killall`, or `kill $(pgrep ...)`.
- No installs, no downloads, no pushes. Never commit build outputs (clips, the page), `feedback/`, `.codex/`, `.kimi-code/`, or anything under `art/reference/`.
- To get a built tree fast, copy `godot/bin` and `godot/.godot` from `/home/diego/Desarrollo/cpore-wt/alpha-candidate-5` (read only there; an agent is working in it).
- Commit as you go; `WIP:` commits are fine. Never leave a dirty tree.

## When you finish
Write `docs/briefs/sound-ear-result.md`: the page's path, which moments are silent today, the A/B/C key, the loudness table, the faults you found, what you could not check (you cannot hear), and the trailer lines. Then report in plain words for a reader who does not program: the outcome first, no file dumps.
