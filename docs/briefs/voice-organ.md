# The singing organ: the alpha's befriending upgrade

**Not to launch before package 8:** it is built on the merged candidate, because the organ is placed in the merged creator and it changes the stage version.

**The owner answered on 2026-12-25 (A275):** two voice notes without the organ and three with it, learned from the first Rondo friend, the Zanco as the hard species (D-54: "Yes to both"); evolving works with either upgrade (D-55, same answer); the look is A, the chain of three sacs, one swelling per note (D-56: "A, the chain of three"). The shape below is no longer a proposal.

Decision: A270.1, A270.2 (owner 2026-12-25: "perhpas you need to get a singing organ in order to unlock another note. there should be an easy to befriend species and hard"; "a single upgrade for attacking … and another single upgrade for befriending"). Tracker test: **AL-22**. Pillars: 1 (the body you build is the game you play) and 3 ("the pack is yours").

## Why
The alpha has one upgrade today, the spines, and it only helps a fighter. A player who would rather make friends gets nothing from evolving. This gives them one organ that opens a song they could not sing before, and it makes the valley's second species the hard one to befriend, as the Rondo is the easy one.

## What the game does today (surveyed 2026-12-25 on candidate 5; check the lines again on the merged tree)
- **Two song systems.** The herd's call, for the Rondo: four keys, no timing (`core/src/stage_nest.c:458`, `godot/ui/petals.gd`). It is the one the tasks use and the owner has played. **This task does not touch it.** The timed song, for every other species: notes fall on a track (`core/src/stage_song.c`, `godot/ui/song_duel.gd`, `godot/ui/song_highway.gd`).
- **Every player has three voice notes in the timed song**, as a constant: `#define CP_SONG_VOICE_N 3` (`core/include/cpore/world.h:514`); `song_duel.gd:105` hard-codes `[0, 1, 2]`. Lane 3 is the dance step, lane 4 the show-off.
- **A creature's phrase is written inside the player's notes**, so a note the player lacks cannot come up, and nothing in the game says "you cannot sing this".
- **The Zanco** (species id 1, four of them at the "Zanco meadow", about 110 m from the nest; `godot/game/stage/stage_setup.gd:447-492`) answers the timed song: 4 notes at 400 ms, three voice and one dance. Hit windows 70 and 150 ms; three misses and it walks off.
- **No part changes the voice.** `parts.json` has no sound organ; `lore/social/organs.json` drafts one named `throat_sac` ("Saco gular"), marked not built.
- **Evolving.** Task `evolve` in `godot/game/data/quests/first.json` asks for `evolved` plus `part_owned: pua`. The creator shows only discovered parts; `pua` costs 8 and is discovered by breaking the mound (`stage_nest.c:163`). The first growth needs 60 DNA earned in all (`world.h:16`).
- **Saving.** The snapshot is the raw world; `song.voice_n` is already in it. The parts of the current body are stored, so the player's notes can be derived from the body with no new field.

## The change
1. **The voice comes from the body.** In the timed song the player has **two** voice notes (do, mi) without a voice organ and **three** (do, mi, sol) with one. This is the ladder the owner set in A220 (the hatchling starts with two notes; a third goes on top).
2. **A creature sings its own song.** Its phrase is written with the species' notes, not the player's. The Zanco's phrase keeps its three voice notes.
3. **Without the organ the third lane is closed.** The Zanco still sings its whole phrase and the player hears the high note. On the player's track the third lane is drawn shut with the organ's picture on it; a note that falls there cannot be played and counts against the player as any missed note does, so the Zanco walks off as it does today after three misses. No sentence explains it: the picture on the shut lane is the same one the creator shows on the organ's tile.
4. **The organ.** A throat sac under the jaw (names "Throat sac" / "Saco gular"). Its art already exists as a first version on branch `art/singing-organ` (worktree `singing-organ`, from `integration/creator` at 7beaa8bb; made on 2026-12-25 by the agent the owner was talking to): three looks, a chain of three, one balloon, a pair; picture `docs/evidence/singing-organ/looks.jpg` there. The owner said "maybe a or c" (A272): not the balloon; A or C is open (tracker D-56). In A each of the three sacs can swell for its own note, so the throat shows which note is sung. Use that branch's part and its id; this task adds the rules. The sac swells on every note the player sings, in the herd's call too, so it is seen working, and it rests small and pale. It changes nothing in a fight. That branch has three creature tests red because they count parts: they are updated there once the look is picked.
5. **How it is found.** When the first Rondo friend joins (task `friend`), the sac is discovered, the way the spines are discovered by breaking the mound. The creator then shows it. Cost: 8 DNA, the same as the spines.
6. **Evolving takes either upgrade** (if the owner says yes to D-55): the task `evolve` is done with the spines (`pua`) or the sac on the body. The fight that makes the spines felt (combat pass, change 4) stays as it is, for a body with spines only.
7. **After evolving with the sac, a Zanco is heard.** One Zanco at its meadow calls so that the player can hear and place it, and its meadow is marked the way the game marks a place to go. Nothing forces the player there, and the end does not wait for it.

## Numbers (all starting values; AL-22 and the owner's play check them)
| What | Number | Checked by |
|---|---|---|
| Voice notes without and with the sac | 2 and 3 | core test |
| Cost of the sac | 8 DNA (the spines' cost) | `eval-dna`: the clumsiest bot can pay for one upgrade at its first evolve in at least 95 % of runs, and for both before the giant in at least 80 % |
| Zanco bonded by the normal bot without the sac | 0 of 60 runs | new test |
| Zanco bonded by the normal bot with the sac | 50 to 80 % of tries (hard, not a wall) | new test |
| Zanco bonded by the first-timer bot with the sac, within three tries | at least 50 % | new test |
| Rondo's call: notes, length, misses allowed | unchanged; `review-rules-test` still asserts `notes==3+4+4+5` | existing tests |

## On-screen text (A256)
No new sentence. One string changes: `hint_song` says "1 2 3 echo its notes" in both languages; with two notes it must not promise a third. Prefer to draw the keys on the lanes and drop the numbers from the sentence; say in the result what you did. The part's name on its creator tile follows the other parts.

## What must not change
- The herd's call and everything about the Rondo.
- Fights: no combat number moves; every species' combat profile is identical before and after.
- No new species, no new lane, no new attack.
- A rule changes, so the stage version rises by one; say the new number. No new snapshot field unless you show it cannot be derived from the body. Take the next free event id from `docs/STATUS.md` only if you need one.

## Tests to run before you report
`song-test`, `nest-test`, `review-rules-test`, `pack-test`, `proof`; `godot-first-loop-e2e`, `godot-goals-test`, `godot-first-steps-test`, `godot-song-load-test`, `godot-social-any-test`, `godot-social-test`, `godot-devtools-test`; the creator suites; `eval-dna`. The bots that play the timed song (`island_soak.gd`, `recruit_song_test.gd`) press keys 1 to 3 today: give them the body they need or two notes.

## Evidence
One clip for the owner, served over local http: the player sings to a Zanco without the sac (shut lane, it walks off), finds the sac with the first friend, evolves, the sac swells on the notes, the Zanco bonds. JPG stills beside it. Agents' pictures use software drawing: say so on the page.

## Machine rules (hard)
One Godot at a time, behind a lock. Software GL only or `--headless`; every Godot run with `--audio-driver Dummy`, `timeout`, `nice -n 10`, isolated user data inside the worktree's `build/`. Kill only by the pid you recorded; never `pkill`, `killall` or `kill $(pgrep …)`. No installs, no pushes. Commit as you go; never leave a dirty tree. Give costs as counts, not timings.

## When you finish
`docs/briefs/voice-organ-result.md` with every number above as measured, the stage version, what a Zanco friend does once it joins (say what the game does today; add nothing), and what was not checked. Then a final report in plain words for a reader who does not program, the outcome first.
