# Blob lab experiences: result (branch lab/blobs, after the fix round)

Run: `godot --path godot -- --blob-lab=x:duelist` (also x:brawler, x:hunter, x:pack_leader, x:jaws).
Keys: F6 duelist, F7 brawler, F8 hunter, F10 pack leader, F11 jaws (Shift+F: rules and numbers only), Shift+Tab next experience, Enter result card,
5 / 6 call friends, hold 1 to latch (jaws), X shakes a latched small foe, F5 saves the experience too.

Built: rules (telegraph, punish, sidestep, chain, run_up, stamina, flee, flank, call, latch), foe brains rhythm and bruiser, FightStats and the result card
(printed, Enter, appended to user://blob_lab/fights.jsonl), marks carry experience and card, `blob_marks.py fights`, bots (mash, careful, idle). No stubs;
every number is a starting value. A sweep is possible: `EXP_TUNE="latch.dps=18;latch.fling_dmg=40"` before the bot table or a bot run.

## Bot table (20 seeds; win %, mean seconds, median survival), bot_table.txt
| experience | mash | careful | idle (median survival) | flags |
|---|---|---|---|---|
| duelist | 0 | 100 | dies 23 s | none |
| brawler | 20 | 0 | dies 39 s | careful under 20, careful not clearly better than mash |
| hunter | 70 | 70 | dies 38 s | careful not clearly better than mash |
| pack_leader | 35 | 100 | dies 38 s | none |
| jaws | 30 | 50 | dies 44 s | none |
No fight is over 120 s any more (it was 11, 15 and 2 fights).

## What changed in this round
1. Brawler: new foe brain `bruiser` (sprints in from 0.5 m so a runner is caught, never keeps range, pauses `bruiser.pause_s` 0.6 s after each attack, and no two bruisers start an
   attack within `bruiser.stagger_s` 0.9 s). Preset: foes bruiser, telegraph 0.6 (was 0.5), foe_hp_k 1.6 (new), player_hp_k 2.25 (was 2.0). Idle went from 116 s to 39 s.
2. Hunter: the skirmisher now commits (`skirmisher.commit_s` 1.5, `skirmisher.poke_s` 2.0; default commit 0 keeps the old brain for every other use). The second foe is a bruiser; the hurt
   foe flees by the flee rule for `flee.s` 4 s (was 6), then regains `flee.regain_k` 0.25 of its health and comes back. Idle went from 124 s to 38 s.
3. Careful bot: attacks and steps out of the NEAREST wind-up first, evades 0.35 s (not 0.6) against two foes, dashes out when two shapes would hit it (melee). Helped hunter and pack leader.
4. Jaws: see below. The repeated "latched: let go of the b..." text under the kit slots is gone (the reason is "latched on" and is not drawn; the LATCHED line says it).
5. Pack leader: the 2 long fights were not a bug. The two brawler foes and the two friends kill each other, then one skirmisher kites an idle runner for ever. Fix: the skirmisher commits in this preset too (commit 3 s, poke 1 s).
6. HUD: blob labels no longer overlap (a later label moves to the nearest free spot, dropped for a fallen blob if none); the WON/LOST banner moved below the scene centre (it covered the panels); the run-up "x1.5" moved off the name.

## Jaws (single number, measured: careful / mash win %, 20 seeds, mash and careful bots)
| value | careful | mash |
|---|---|---|
| latch.dps 12 (old default) | 30 | 5 |
| latch.dps 14 | 45 | 95 |
| latch.dps 15 or 16 | 45 | 100 |
| latch.dps 18 | 50 | 100 |
| latch.dps 24 | 65 | 100 |
| latch.telegraph_s 0.8 | 30 | 75 |
| latch.telegraph_s 1.2 | 30 | 85 |
| latch.dps 18 + latch.fling_dmg 30 | 50 | 95 |
| latch.dps 18 + latch.fling_dmg 40 | 50 | 30 |
The one number that moves careful is `latch.dps` (about 18 gives 50 %); the throw telegraph does not help careful. But dps alone makes the never-release mash bot win 95-100 %, a degenerate flag.
So the default is dps 18 AND fling_dmg 40 (careful 50, mash 30). This is two numbers, not one; a one-number answer was not possible without a mash flag.

## Remaining flags: preset or bot?
- brawler careful 0 % (mash 20): I believe mostly the bot, partly the preset. Ablations: without my evade rule careful deals 245 and still dies; with a 0.7 s telegraph careful reaches 33 % but mash 100 %.
  With sprinting bruisers that track you and a dash with no invulnerability, stepping out costs more attack time than it saves. A person may do better with the dash timed into the gap between the two
  bites. Unproven; the owner's hands decide. Number to change if it plays flat: telegraph.windup_s.
- hunter careful 70 vs mash 70: bot. Neither bot dodges the hunter's fast foes; the run-up bonus helps both equally. The hunter's skill (chase the runner, hit it from behind) is not in either bot.
- Idle dying at 38-44 s is just under the 60 s limit; brawler 39 s is the closest to the 40 s target.

## Tests
devtools 5273 checks, 0 failures (new test_blob_lab_experiences.gd: bruiser stagger and keeps attacking; flee returns with health); make godot-test 4269 checks, 0 failures; eval_gate --quick GATE PASS, no RULER CHANGED.

## Stills (1280x720, software GL), docs/evidence/lab/blobs/experiences/
All six re-shot and re-read after the HUD change. duelist: foe OPEN with green ring, you dodge ACTIVE. brawler: two bruisers, one winding up, chain counter in the panel. hunter: foe1 FLEEING,
run-up x1.5 beside your bar, sprint bar 30 %. pack_leader: call line "ALL ON foe2", green wedges, five labels apart. jaws: LATCHED, thrash 47 %, no repeated label.
card: a real 29 s duelist fight, LAST FIGHT card (hits 17/4, 13 foe attacks, 9 avoided).
Known: in pack_leader the wedge lines of attacks cross the labels (shapes, not text); the pack_leader still is only shot when the bot reaches a spread-out moment (retried until true).
