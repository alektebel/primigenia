# Blob lab stage 3: result (branch `lab/blobs-bonds`)

Tracker test: LAB-3 (nobody has marked it: the owner's hands decide). Decisions A226, A227, A220. Pillar: befriend or kill, both fun, before pretty. GDScript only, no C core.

## Run it

    cd /home/diego/Desarrollo/cpore-wt/blob-lab-bonds && make godot                    # once
    godot --path godot -- --blob-lab=melee:biter:ground:song                           # starts with a wild blob and the song style
    godot --path godot -- --blob-lab                                                    # then press N

| Key | What |
|---|---|
| `N` / `Shift+N` | bond style: off, song, mirror, gift, playfight (the first press puts a grey-green wild blob in the arena and restarts) |
| `J` | start / stop a bond with the nearest wild blob, or with a foe that yielded (gift starts by itself when you come within 12 m) |
| song | `1` low note, `2` high note on the line, `L` guide (full, auto, ghost, beat lines) |
| mirror | `1` hop, `2` bow, `3` spin, `Q` step left, `E` step right |
| gift | WASD slowly, `E` near the orange food picks it up, `E` again drops it |
| playfight | the normal attack keys `1`-`4` |
| `O` | foe brain: put `brawler` back to fight a normal foe that can yield |
| `[ ]` `- =` | the bond style's numbers first (e.g. `song.perfect_ms`), then `bond.*` (`bond.yield_on`, `bond.yield_hp`), then the fight ones; `F5` saves |
| `B` | with a bond style on: 1 too hard  2 too easy  3 cannot read what it wants  4 too slow  5 boring  6 controls |

The one line each style shows on screen (green, under the status block): song "SING BACK: it sings notes down two lanes; after a 2-beat count, press the same keys (1 low, 2 high) as each note reaches the line. L = guide." mirror "COPY: it does a move (hop, bow, spin, step); then do the same moves in order. 1 hop 2 bow 3 spin Q step left E step right." gift "GIFT: stand still and side-on to calm it, step closer slowly; E picks up food, E drops it near it; back off and it eats. 2-3 gifts bond." playfight "PLAY-FIGHT: hit it softly when it attacks, back off when it backs off, chase it when it runs. Hard or endless hits make it angry."

## Built

- **song** (reference, built first): the plan's design as blobs. Two lanes (do = 1, mi = 2), notes fall to a line over 1.2 s; the wild blob's call sounds as each note crosses; round = call, 2-beat count-in (1 2), your answer, 2-beat rest (beat 600 ms). Cell A = mi mi do do, cell B = do do(eighth) mi _ mi, then the whole song. Perfect within 70 ms, Good within 150 ms, narrowed by the crowding rule on close notes (the B eighths are 36 / 90 ms); a press is stamped at the frame it arrives (physics interpolation fraction), not at the 60 Hz tick; `song.latency_ms` corrects audio delay. Trust: Perfect +8, Good +5 (plan: 70 % and 40 % of Rondo's liking 12); the whole song starts at trust 60; a miss in it sends trust back to 40 and to the parts; only a whole song with no miss bonds (a trust bar never reaches 100 before the last note). Three misses since the last clean phrase and it walks off; ten rounds without a bond and it leaves (no trust lost); sprinting or attacking within 10 m scares it (2 s grace after J). Two generated tones (sine, 22 kHz) sound for the notes, a knock for the count-in. Guide: full / auto / ghost (outline fading in the last 40 % of the fall) / beat lines, `L`.
- **mirror**: five gestures (hop lifts 0.9 m, bow squashes to 0.5, spin turns once, step left / right 1.2 m and back), 0.5 s crouch as the tell, 0.6 s gesture. Sequence 1, 2, 3 moves (each finished one is a third of the trust); a wrong or late (3 s) copy costs 15 trust and shows the sequence again; 3 wrong copies and it gives up. Your copy plays on your own blob too. "Left" is your left as you face it. No lanes: one small panel with dots.
- **gift**: comfort distance 8 m at trust 0 shrinking to 2.5 m at 100 (a yellow ring on the ground); inside 1.5 x that, sprinting costs 20 trust, walking in faster than 2.5 m/s costs 12 / s, facing it head-on while approaching 6 / s (mood goes wary / scared); stopped and side-on near the ring gives 8 / s up to 40 (waiting alone stops there); one food prop (E picks up, E drops); drop it within 6 m of the blob and back off 4 m: it walks to it and eats, +35. Two gifts after waiting, three without. Gives up at trust 0 after 2 scares, or after 30 s with nothing gained.
- **playfight**: the fight controls, damage taken back (`playfight.damage_k` 0 = none, 0.05 to 0.3 = tiny; bleed and burn are cleared). It plays in rounds of ENGAGE 6 s (one light attack per 1.5 s), BACKS OFF 2.5 s, RUNS 3.5 s. A light hit within 0.7 s of its attack = trade +10; keeping 3.5 m while it backs off +4 / s and chasing it while it runs +5 / s (only if you traded in that round); a move with 16+ damage -15, 4 hits in 2.5 s -10 each beyond, hitting it while it backs off -8, ignoring it for 8 s -3 / s. Trust 0 after a hard hit turns it hostile (`playfight.hostile`), after being ignored it walks off.
- **Wild blob** (`foes/wild.gd`, grey-green): wanders near home, turns to look at you inside 9 m, mood calm / wary / scared (sprinting player within 6 m, a scare) shown as a ring colour under it and one word over it; trust bar over it during a bond. Hit it and it turns hostile (brawler brain, red, angry). Rejected blobs walk away (`bond.leave_s` 4 s) or turn hostile (`<style>.hostile` 0 / 1; default 0 except playfight on hard hits).
- **Yield**: with a bond style on and `bond.yield_on` 1, a foe under `bond.yield_hp` (30 %) stops fighting, backs off, white ring and the word "yield"; friends leave it alone; you can finish it, or `J` bonds it at a head start of 30 trust (`bond.yield_head`); after 12 s with no bond it fights again. A failed bond on it: it walks away as a wild blob (or fights again when the style's hostile switch is 1).
- **A bond makes a friend**: green, `friend` brain, at least half health, fights at your side (the friend dealt hits in the loop test). Bonding the last foe ends the fight as `bonded` (banner).
- **Marks**: every mark carries `bond` and `bond_outcome{bonded, seconds, misses, gave_up, turned_hostile, reason, trust, from_yield}`; `blob_marks.py stats` prints a bond x verdict table with bonded / gave up / hostile counts and the mean seconds to bond.
- Plug-ins: `bonds/<id>.gd` extends `core/bond_base.gd` (interface in `godot/lab/blobs/README.md`); a test writes a new bond file, sees it in the N cycle, bonds with it and removes it.

## Not built

- Song: only the Rondo two-cell song, no held notes (len), no species table, no tier-based ladder (the ladder is a switch), no audio-latency measurement (the offset exists and is 0). The sounds are plain sine tones, not the game's formant voice. A scared / given-up blob has no sulk timer.
- Mirror: no more than the five gestures; the tell is a crouch, not a distinct pose per gesture (all five tell the same).
- Gift: one food prop at a time (respawns in five fixed spots, 1 s after it is eaten); a dropped food that nobody takes stays. The wild blob does not come back to eat if you stay closer than 4 m.
- Playfight: the wild blob's rhythm is fixed (6 / 2.5 / 3.5 s), it has no style of its own per kit; guard and dodge of yours are not read.
- Friends made by bonding use your kit, not the wild blob's; `Shift+I` removal still missing (stage 1).
- A bond with several wild blobs at once: one attempt at a time.

## Numbers

Time for a perfect bot to go from J to friend (seed 5, defaults; the bot knows the rules, the floor, not what hands do): song 25.8 s, mirror 15.4 s, gift 43.3 s, playfight 22.3 s; song from a yield (head start 30) 18.6 s. Worse bots: song bot 100 ms late (all Good) bonds one phrase later; do-nothing bots give up (song 6.8 s, mirror 16.5 s, gift 30 s, playfight 15 s); wrong bots lose their trust and the blob gives up (song, mirror, gift) or turns hostile (playfight, hard hits). Song windows: +60 ms Perfect, +140 ms Good, +200 ms miss, a miss in the whole song blocks the bond: all asserted in the test.
Numbers without a source are marked starting values in `data/tunables/{bond,song,mirror,gift,playfight}.json`; the song ones cite A220, `stage_song.c`, `families.json` and the plan.

## Tests and evidence

- `test_blob_bonds.gd`: 188 checks, 0 failures (registry and the N cycle, wild brain, song windows and rules, the four bots per style, gestures, gift rules and food, playfight rules and damage, yields, hostile turns, the whole loop, marks and the stats tool, a plug-in file, the lab scene with N / J / 1 / E).
- Devtools suite (whole): 4817 checks, 0 failures (4629 before + 188). Godot game tests `run_m0_tests.gd`: 4269 checks, 0 failures. `python3 tools/loco/eval_gate.py --quick`: `GATE PASS: quick (442 cases compared)`, no RULER CHANGED (I touched nothing under `core/`, the rig or `eval_protected.txt`).
- Whole loop by bot (test): two foes, the player bot fights foe 1 until it yields, J, the song bond from the head start (18.6 s), the friend then fights foe 2 next to the player and the fight is won. No error.
- Stills (software GL, 1280x720 JPG, `docs/evidence/lab/blobs/bonds/`, made by `tests/bond_evidence.gd`): `still_song.jpg` (YOUR TURN panel: two lanes with a note falling in each, PERFECT +20 ms, trust 8 with the mark at 60; the wild blob with a green calm ring and a trust bar), `still_mirror_watch.jpg` (the wild blob in the air mid-hop above its ring), `still_mirror_copy.jpg` (you hop; the panel has dots, one done), `still_gift.jpg` (yellow comfort ring 5.5 m, orange food prop, posture CALM: STILL, SIDE-ON, bar with the 40 mark), `still_playfight.jpg` (both blobs biting, bar at 20), `still_yield.jpg` (a red foe with a white ring and the word yield).

## Shared files edited (keep the merge with `lab/blobs-modes` small)

`godot/lab/blobs/core/sim.gd` (preload and `bonding` field, `bonding.step` after `_collide`, `bonding.reset()` at the end of `reset_fight`, `enemies_of` skips passive blobs for friends, `set_brain` sets the wild flag, one call in `resolve_hit`), `core/blob.gd` (fields wild, passive, yielding, mood, lift, squash; grey-green color), `core/marks.gd` (`WHY_BOND`), `blob_lab.gd` (4th launch part, `N` `J`, claimed keys, `why_list`, `tune_keys`, bond view and audio nodes, sound events, `combo_ctx` bond fields), `view/hud.gd` (one call to `bond_hud.gd`, key line text, help line, `why_list`), `bonds/example.gd` (now a real minimal style), `tools/lab/blob_marks.py` (bond table), `godot/devtools/tests/run_devtools_tests.gd` (one line), `godot/lab/blobs/README.md` (bond section), `data/tunables/*.json` (five new files). New files: `core/bonding.gd`, `core/bond_base.gd`, `core/yield_brain.gd`, `foes/wild.gd`, `bonds/{song,mirror,gift,playfight}.gd`, `view/{bond_hud,bond_view,bond_audio}.gd`, `tests/{test_blob_bonds,bond_bots,bond_probe,bond_evidence}.gd`, `tests/fixture/marks_bonds.jsonl`.

## Unverified

- Nobody has played it with a keyboard and a GPU. The two-minute test (can a player understand one style from its one line) is the owner's.
- The tones were never heard (dummy audio driver). Whether the flash / sound lines up with the notes at the line on the owner's audio device is unmeasured; `song.latency_ms` is the knob.
- Sub-tick press stamping uses `Engine.get_physics_interpolation_fraction()`; in tests the stamps are given explicitly, so the real keyboard path is exercised once (a key event through the lab judged Perfect or Good) but its accuracy on a real display is not measured.
- The still of the song shows only the answer notes of the moment; the call lane in the wild blob's colour and the beat lines mode are not in a still. Keys on non-US layouts (`N J L Q E`) are physical keys; unchecked.
- Gift's rules and the playfight rhythm are starting values: the bots prove the loop can be won, not that it is fun or fair.
- The camera starts 14 m away from the wild blob: in the song still the blob is behind a rock label; nothing moves the camera for a bond.
- Pre-existing, not from this branch: the stage 1 test `test_blob_lab.gd` fails in a fresh worktree because `godot/lab/blobs/moves/` and `kits/` are empty folders that git does not keep ("cannot write moves/zz_test_move.json"); `mkdir` them and it passes. `test_feedback.gd` needs `build/world_cli` (`make build/world_cli`). The existing stage 1 stills also lack the bottom key panel: the script window has no layout pass, so `bond_evidence.gd` sets the HUD size by hand.
