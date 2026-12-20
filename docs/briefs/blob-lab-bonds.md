# Brief: blob lab stage 3, bonding styles and fights that turn into bonds

Branch `lab/blobs-bonds`, worktree `/home/diego/Desarrollo/cpore-wt/blob-lab-bonds`, cut from `lab/blobs` (stage 1). Tracker test **LAB-3**. Decisions A226, A227, A220.
Read `docs/briefs/blob-lab.md`, `docs/briefs/blob-lab-result.md`, `godot/lab/blobs/README.md` and `docs/plans/song-repeat.md` first. The lab is a registry of plug-in files and you add files. Another agent is adding movement modes on `lab/blobs-modes` at the same time, in `modes/`, `moves/`, `foes/`: do not edit shared files beyond "Shared edits".

## Why (owner, 2026-12-09)
"we can try various fighting and social bonding styles with red-blue blobs", "all possible combinations of attacks and befriends, in order to just have the animations made in afterwards". The alpha ships one bonding style the owner picks here by 2026-12-14 (A227.3). It must be playable with a keyboard in two minutes with no explanation beyond one line on screen.

## Shape
A bond is tried on a wild blob (grey-green, a `wild` brain you add: wanders, notices you, has a mood: calm / wary / scared / angry, shown as a small ring colour and one word). `N` cycles the bonding style; `J` starts or stops the bonding attempt with the nearest wild blob (styles may also start by themselves when their condition is met). Trust is a bar over the wild blob, 0 to 100; at 100 it turns green and follows you as a friend (the stage 1 `friend` brain). Each style defines how trust goes up and down, and when the wild blob gives up (walks away, or turns hostile: a tunable per style).

## Styles (one file each in `godot/lab/blobs/bonds/`)
1. `song`: repeat the song, as designed in `docs/plans/song-repeat.md` (A220): the wild blob sings a phrase of two notes (do, mi; keys `1` `2` while bonding), shown as notes falling down two lanes to a line, sounding as they cross (the lab is silent under test; in play use two simple generated tones; if generating audio costs more than an hour, flash the blob and say so). Round = call, 2-beat count-in, answer, 2-beat rest. Perfect within 70 ms, Good within 150 ms (A220 values), miss otherwise. Parts A and B, then the whole song; bond only on a whole song with no miss. Guide ladder (full, fading, beat lines) on a key. This is the reference style: build it first and best.
2. `mirror`: the wild blob does a move (hop, bow = squash, spin, step left / right; each a clear blob gesture with a 0.5 s tell), then you copy it inside a window. Sequences grow from 1 to 3 moves. No lanes, no beat: you watch the blob, not a HUD.
3. `gift`: approach and gift. The wild blob's comfort distance shrinks as trust grows; walking in fast, facing it head-on, or sprinting scares it (mood goes wary, trust drops); stopping, turning side-on and waiting calms it. Pick up a food item in the arena (`E`), drop it near, back off; it eats, trust jumps. Two or three gifts bond.
4. `playfight`: the fight controls with no damage: trust rises when you match its energy (trade light hits at its rhythm, back off when it backs off, chase when it runs), falls when you hit too hard or too often, or ignore it. One tunable picks whether real damage is off or tiny.
5. Leave the registry open for more; add `bonds/README` lines if the interface needs extending.

## Fights that turn into bonds, and the reverse
- `yield`: a foe under a health threshold (tunable, default 30 %) may stop fighting and show a yield gesture (squash, backs off, ring colour changes). During the yield the player can start a bond (any style) at a trust head start, or finish the fight. One switch turns yields on and off.
- A failed bond can turn the wild blob hostile (per style tunable): the fight starts under the current fight style.
- A friend made by bonding fights at your side (stage 1 `friend` brain).
So the owner can play the whole core loop in blobs: meet, choose to fight or bond, win or fail, and end with a kill or a friend.

## Marks
The mark line gains `bond`, `bond_outcome{bonded, seconds, misses, gave_up, turned_hostile}`. After `B` (off) while a bond style is on screen the six reasons are: `1 too hard  2 too easy  3 cannot read what it wants  4 too slow  5 boring  6 controls`. `blob_marks.py stats` gains a table bond style x verdict and the mean time to bond.

## Shared edits allowed
The HUD line for bond style and trust; the key handling for `N`, `J`, `E`; the registry if `bonds/` needs a hook; `blob_marks.py`; one food prop in the arena. Keep each small and list every shared file you touched in the report so the two branches merge cleanly.

## Tests (devtools suite) and proof
- Each style: a perfect bot bonds; a bot that does nothing does not; a bot that does the wrong thing loses trust and the blob gives up. `song`: hits at +60 ms are Perfect, +140 ms Good, +200 ms miss; a miss in the whole song blocks the bond.
- `yield`: a foe at 25 % yields when the switch is on, never when off; a bond started in a yield begins at the head start.
- The whole loop by bot: meet, fight to yield, bond by `song`, the friend then helps kill a second foe. No error.
- Time to bond for the perfect bot per style (it shows the floor; the owner's hands decide).
- One still per style mid-bond (software GL, JPG, `docs/evidence/lab/blobs/bonds/`). Look at them and say what you see.
- Devtools and Godot test counts; `eval_gate.py --quick` no RULER CHANGED.
- `docs/briefs/blob-lab-bonds-result.md`: keys, what is built, what is not, what is unverified.

## Order if you run short
song, gift, yield and the whole loop first; then mirror; then playfight. Commit after each style works.

## Machine rules
Software GL only (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`) or `--headless`; `--audio-driver Dummy`; `timeout`; `nice -n 10`; `--check-only` first. Others are using this machine: kill only processes you started, by recorded pid; never `pkill`, `killall`, `kill $(pgrep ...)`. No installs, no pushes. Do not touch `core/`, the game's combat or song code, the rig, or files in `tools/loco/eval_protected.txt`. UI motion: ease-out, at most 250 ms, none on key presses. Evidence as JPG. Commit before stopping; clean tree. Work only in your worktree.
