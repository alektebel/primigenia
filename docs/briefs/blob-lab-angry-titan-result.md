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


## Second pass (owner: "too easy")

Design changes, all in `rules/titan_angry.gd`, `data/tunables/titan_angry.json` and the card:
- Floor: dodging and waiting cannot take anger under 50. Only fruit (-25 each, so at least two) goes lower.
- Provocation: a greeting click on it while it is angry puts anger back to full and it charges at once (coach line "It is still angry"). A fruit put down above 50 is trampled and adds 20 (`titan_angry.trample_up`).
- Creep: +2 per second (`titan_angry.creep_dps`) while you are inside its reach and it is not eating, below half; while wary it starts after `titan_angry.wary_grace_s` (5 s, starting value: without it the bot had no time to walk in and click, a wary titan went angry at once).
- A failed sequence resets to 60 (`fail_anger`). Copy stays 4, 5, 6 with a 2.0 s window; the guided first sequence is off in this scenario only.
- The loss card offers "Try again" only; the "stronger" button is a plain retry here.

Bot table, 20 seeds (100-119), cap 300 s, round 1 (no second tuning round needed):

| | alone | | | two friends | | |
|---|---|---|---|---|---|---|
| bot | bonded | dead | bond s | bonded | dead | bond s |
| patient | 95 % | 5 % | median ~130 (95-177) | 85 % | 15 % | median ~130 (114-258) |
| greedy | 0 % | 100 % | - | 0 % | 100 % | - |
| fighter | 0 % | 100 % | - | 0 % (35 % kill it) | 65 % | - |
| idle | 0 % | 0 % (it ran off at ~34 s: shoved to the wall, "You ran off") | - | 0 % | 0 % | - |

Targets: patient >= 70 % in 120-240 s met (a few bonds at 95-118 s are under 120); greedy <= 10 % met; fighter and idle never met. Patient deaths are strike hits while it carries fruit in reach.

Assertions changed in `test_blob_lab_titan_angry.gd`: fail reset 40 -> 60; greet refusal text now "still angry" (it provokes); trample boundary is `> half`, not `>=`; two direct `strike_end` calls that drove anger to 0 became `_set_angry(0)`. New `_second_pass` suite (floor, creep, provocation, trample +20, guided off, Try again only). Bot `_feed` uses `<=` half.

Curated check: `test_curated.gd` alone on baseline `eb2bf0d2` (scratch worktree, removed): 61 checks, 0 failures. On this branch the full devtools run is now 6546 checks, 0 failures; the 20 hash mismatches seen earlier did not recur, so I cannot say what caused them (unverified; the earlier runs were made while a rebuild or other runs may have been going).
