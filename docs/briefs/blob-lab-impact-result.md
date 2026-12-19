# Blob lab impact pass: result (LAB-4)

Branch `lab/blobs`, worktree `/home/diego/Desarrollo/cpore-wt/blob-lab`. GDScript in `godot/lab/blobs/` only (plus the test list in `godot/devtools/tests/run_devtools_tests.gd`). Brief: `docs/briefs/blob-lab-impact.md`.

## Keys
- **`.` (period)**: the one master toggle (impact on / off), any style or experience, shown in the status block ("impact ON (.)"), the key lines and the help page. The pointer experience (F12) starts with it ON; every other experience starts OFF.
- No other new key. `[ ]` and `- =` now also list the `impact.*` numbers; F5 saves them.
- Marks and fight cards record `impact: 0|1`; with it on the card also has `best_combo`, `openings`, `opening_hits`.

## Tunables (`data/tunables/impact.json`, all starting values)
hit-stop 60 / 110 / 140 ms (light / heavy or lunge / kill); knockback 1.2 / 2.5 / 4.0 m over 0.18 s (ease-out); knocked into a friend: stagger 0.35 s; wind-up interrupt: stagger 0.5 s, by heavy (damage >= 18, charged, free-heavy) or lunge/leap only;
squash 1.0; flash 80 ms; burst 8; numbers on; shake 1.0 (0 = off), trauma 0.2 / 0.45 / 0.35 (light / heavy / you hit), decay 1.5 per s, 0.35 m and 2.5 deg at trauma 1 (squared); zoom punch 3 deg; kill slow motion 0.25 s at scale 0.35; volume 0.6;
auto-bite hop 0.8 m; foe reposition 0.6 to 1.2 s; wedge flash 100 ms; opening 0.8 s, free hit x2; lunge cooldown 1.6 s (`pointer.lunge_cd` 2.5 s stays for impact off); health bar drain 0.4 s; vignette under 25 %;
**`impact.foe_dmg_k` 2.0** (foes' damage x, set by the bot table, see below).

## Bot tables (20 seeds 1000..1019, `docs/evidence/lab/blobs/impact/bot_table_impact_{on,off}.txt/json`)
Impact OFF (identical to the pointer result table, plus the new bot):
| bot | win % | secs | dmg taken | dmg given | >120 s | median survive |
|---|---|---|---|---|---|---|
| pointer_mash | 100 | 14.0 | 124 | 211 | 0 | 13.1 |
| pointer_careful | 100 | 20.0 | 78 | 208 | 0 | 19.1 |
| idle | 0 | 45.7 | 228 | 0 | 0 | 46.5 |
| pointer_opening | 100 | 14.2 | 83 | 203 | 0 | 14.1 |
Flag: mash wins 100 %.

Impact ON (foe_dmg_k 2.0):
| bot | win % | secs | dmg taken | dmg given | >120 s | median survive |
|---|---|---|---|---|---|---|
| pointer_mash | 85 | 16.5 | 157 | 199 | 0 | 15.6 |
| pointer_careful | 100 | 18.2 | 66 | 210 | 0 | 18.0 |
| idle | 0 | 53.3 | 240 | 0 | 0 | 53.5 |
| pointer_opening | 100 | 17.1 | 82 | 208 | 0 | 16.8 |
Flags: none. Careful wins more and takes 58 % less damage than mash; idle dies in 53 s (median); no fight over 120 s; mash no longer wins 100 %.
What changes with impact on: fights last 2 to 3 s longer (the foes step back, knockback makes you chase), foes bite less often but twice as hard, and the hit-stop shifts the ticks (sim time stands still, so `seconds` is unchanged by it).
How the foe damage was chosen (20 seeds, same bots): foe x1.0 (no change): mash 100 %, idle survives 130 s (it just ran, the foes stepping back could not catch it); x1.5: mash 95 %, idle 65 s; **x2.0: mash 85 %, idle 53 s**; x2.5: mash 70 %, careful 95 %, idle 44 s.
This is the "raise foe bite damage" option of the brief; no second biter was added. The reposition is skipped when you are more than 4 m away (a runner is chased, not given time).
Opening bot (lunges sideways out of each wedge, never steps aside by hand, then bites the opened foe): over 20 fights 12 openings earned, 5 used (the foe often steps back before the bot is on it). Careful earns none (it lunges through the attacker).

## Tests
`run_devtools_tests` (godot --headless --fixed-fps 60, run directly, not through make): **5628 checks, 0 failures** (before: 5420). New file `tests/test_blob_lab_impact.gd`: 208 checks (tunables and starting values, hit-stop freezes both bodies and the clock for exactly the set ticks,
knockback distances and ease-out, interrupt only by heavy or lunge and only in the wind-up, bump stagger, opening grant / use once / expiry / no dodge when hit, hop and cooldown, foes never still for more than 1.05 s and no new attack before the reposition ends,
hit counter, foe damage x2, damage numbers, trauma, shake 0, slow motion, springs, wedge, sounds, bar chunk and drain, vignette, the `.` toggle, marks and card fields, bots, and **impact off replays the six fixture fight cards of the pointer brief exactly**).
`run_m0_tests` (godot-test): **4269 checks, 0 failures** (unchanged). `make` targets were not used (they rebuild the C extension); the same godot commands were run directly.
The fixture `tests/fixture/impact_off_cards.json` was made with the code before the impact pass (`tests/impact_fixture.gd`).

## Sounds
Reused from `godot/audio/sounds/`: hit.ogg (bite, lunge hit, pitched down for heavy), hurt.ogg (you are hit), death.ogg (kill), dodge.ogg (DODGE), spit.ogg (spit), click.ogg (foe wind-up tick, pitched up). Generated in code (AudioStreamWAV): lunge whoosh (noise sweep), heavy thump (falling sine), opening ping.

## Evidence
`docs/evidence/lab/blobs/impact/` 8 JPG frames (software GL, `tests/impact_evidence.gd`): 1 wedge growing and the body pulling back, 2 wedge bright (last 100 ms), 3 DODGE / OPENING pop and the pulsing ring, 4 contact (white flash, burst, number, streak, "interrupted"), 5 hit-stop with the squash, 6 knockback, 7 number rising, 8 low health (pulsing bar, vignette, x3).

## Not verified (the owner's hands and ears)
- Feel with a real mouse and real speakers: hit-stop length, knockback size, shake strength, sound mix and volume are starting values; nothing was heard (Dummy audio driver).
- The kill slow motion (`Engine.time_scale` 0.35 for 0.25 s real time) was checked as a value and that it returns to 1; not watched in a live window. It is restored on lab exit and when impact is turned off.
- Camera shake and zoom punch are checked as numbers only (no still shows motion).
- The squash and stretch, burst and trails were only seen in stills.
- The hop and the foes' reposition were measured in sim (gap closes about 0.8 m, no foe still over about 1 s) and not played by hand; the skirmisher was not changed (it already strafes and retreats), only the bruiser and brawler step back or circle.
- Turning impact on or off in the middle of a fight was not stress-tested (a knockback in progress finishes; nothing else is kept).
- The 85 % mash win rate and the 2.0 foe damage come from bots that never play like the owner; the owner's fights decide.
- With impact on the health bar at the bottom centre sits over the lower part of the scene; its place is a guess.
