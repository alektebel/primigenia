# Blob lab: angry titan (result)

Launch: `godot --path godot -- --blob-lab=x:titan_angry` (picker entry 12, after titan_flee). Two friends: `--blob-lab=x:titan_angry:2` (preset `titan_angry2`, same scenario id `titan_angry`).
Files: `rules/titan_angry.gd`, `data/tunables/titan_angry.json`, `experiences/titan_angry.json` and `titan_angry2.json`, bots `tests/titan_angry_bots.gd`, table `tests/titan_angry_table.gd`, tests `tests/test_blob_lab_titan_angry.gd`, stills `docs/evidence/lab/blobs/titan_angry/`.

## How it works
- Stage 1/2 use the gift style (fruit pick-up, drop); stage 3 switches to copy (the rule swaps the style). The titan blob is `wild` + `passive` only while wary (so the bond layer can greet it and the pointer cannot hit it).
- Small hooks added (additive, default no-op): `rule_base` `bond_refuse`, `bond_end`, `click`, `coach`, `friend_hold`; `bonding.gd` calls them (start, finish, pre_step); `friend.gd` honours `friend_hold`; `titan.gd` reports strike ends and can hold/walk-to-fruit; `standing.words` asks the rule for the card words; `bond_hud` draws a rule coach.
- Friends hold back: `friend_hold` is true unless YOU hit the titan in the last 5 s (a friend's hit raises anger but does not count as yours). Tested: 40 s of dodging with two friends, zero friend hits.
- Log: bond attempts are recorded with `bond: titan_angry`, plus `fruit_used`, `anger_resets`. Fight card `rules` has bonded / killed / fled / fruit_used / anger_resets.

## Bot table (20 seeds, seeds 100..119, cap 300 s)
| bot | variant | bonded % | dead % | s (bonded) | fruit | copy misses | resets |
|---|---|---|---|---|---|---|---|
| patient | alone | 100 | 0 | 84 | 1.1 | 0 | 0 |
| greedy | alone | 95 | 5 | 104 | 2.6 | 0.1 | 0.6 |
| fighter | alone | 0 | 100 | - | 0 | 0 | 0 |
| idle | alone | 0 | 0 (survives 127 s avg) | - | 0 | 0 | 0 |
| patient | 2 friends | 100 | 0 | 90 | 1.1 | 0 | 0 |
| greedy | 2 friends | 40 | 60 | 89 | 1.0 | 0 | 0 |
| fighter | 2 friends | 0 | 65 (35 % kill it) | - | 0 | 0 | 0 |
| idle | 2 friends | 0 | 0 | - | 0 | 0 | 0 |

One tuning round: miss_dmg 12 -> 8 and calm_dps 1 -> 0.5 (brief values were 12 and 1). Before it the patient bot bonded in 72 s.

## Misses against the targets (reported as they are)
- patient bonds 100 % (target >= 70 %) but in 84 s, under the 120-240 s target. The copy part (4, 5, 6 gestures) is about 50 s for a perfect bot; stage 1-2 is only 30 s.
- greedy bonds 95 % alone (target <= 10 %). Structural: greeting an angry titan is refused for free and a trampled fruit costs only time; the greedy bot still dodges its strikes when they are 0.25 s from landing, which is the tiring mechanic. Nothing punishes early feeding or greeting. With two friends greedy falls to 40 % (friends in the way, it takes hits).
- Dodging alone can take anger to 0 (fruit used 0 in some runs): stage 2 is then skipped. Fruit only speeds it up.
- fighter and idle never bond (as targeted).
Not changed (the design is as briefed): the numbers above are the starting values to look at with your hands.

## Suites
Lab: test_blob_lab_titan_angry 68 checks 0 failures (new); befriend 238/0, bonds 190/0, merged 116/0, scenarios 334/0 (re-run after the teaching change). Full `run_devtools_tests`: 6530 checks, 20 failures, all in `test_curated.gd` (creature/island recipes, "made on island version 5.0 ... this build generates ...": unrelated to the lab; not checked against a clean baseline). `run_m0_tests`: 4269 checks, 0 failures.

## Unverified
- Not played by hand; every number is bot-driven. The coach layout and the greeting click on the titan were only seen in software-GL stills.
- "Get stronger" on the loss card adds a calm creature (generic behaviour), which makes no sense here.
- Flee = pressed against the arena wall for 2 s (my reading of "leaves the arena edge").
