# Four rule changes to the opening (owner, 2026-12-24: A263)

Branch `integration/alpha-candidate-5`. Pillars 1 (befriend or kill) and 4 (exploration pulls you). Tracker test advanced: the first-loop play test (the opening reads, and the first task is a chase).
Facts and hooks: round 5 of `docs/briefs/cinematics.md` on `ui/cinematics`. No cinematic code here, no new text on screen. Every number marked S is a starting value with the test that checks it.

## 1. A263.2: it has the egg and runs; you chase
- C, `cp_stage_raid_open`: the world opens with the scout in the state RETURN, one egg held, two in the nest, `CP_RAID_OPEN_M` from the nest on its trail, its back to the nest. It walks from the first tick. The land search
  for a spot in sight of the nest stays.
- `CP_RAID_OPEN_M` 18 -> **14 S** (still o8 of the storyboard). Its speed is its own run (2.9 m/s; the player runs 5.4, sprints 8.0): unchanged.
- Today a bite order within 20 m starts the fight at once, and the scout turns to fight: one click at the hatch would end the chase. **New: a scout that carries the egg is only engaged from `CP_RAID_GRAB_M` 3 m S.** The order
  still runs after it by itself. This holds for every sortie that carries an egg.
- If it gets away: today's path (egg in the mound). The clock of the later raids does not move.
- No event is sent for the theft: the card already says "Get your egg back".
- First steps: walking is taught first, the bite from 12 m S (was 14, where the scout now stands).
- **Fair chase, S:** three bots on the real valley, reaction, aim and pace drawn per run. First-timer catches 50 to 85 % of the time, used to games at least 85 %, practised at least 95 %. Test: `opening_chase_test.gd`; rule tests in
  `tests/test_review_rules.c` r1.
- `tools/proof/prologue_model.py` and its C tie open in the same state.
- Layout: no new field. Stage version 11 and snapshot 27 stay; no new event id.

## 2. A263.1: the thief is drawn bigger
- Drawing only, first try: the scout at 0.726 (the size of the raiders' leader; storyboard) instead of 0.455. Its hit circle stays 0.42 m, which is also how the core knows a scout.
- Measure: head against egg on stills from the play camera; clicks on a grid over the drawn body that pick nothing; where a bite lands against where the body is drawn. If clicks on the body miss, first make the pick
  follow the drawn body; only if bites land wrong does the circle in the core grow.
- The carried egg sits between the tusks, at the size of the eggs in the nest.

## 3. A263.3: the first friend joins at once
- C: when the first befriending of the lineage ends (no wild creature has ever bonded), the grazer takes a pack slot in the same tick. If the pack is full, the sibling farthest from the player goes home (the same event as
  "send home", so its card shows it). Never again after that: later friends wait for room and U. The leader still does not come itself.
- The herd rests 5 s before the second grazer calls (`CP_HERD_REST_T`, existing value).
- `first.json`: "send a sibling home" leaves the first friend's text; the second friend's keeps it. Shorter, never longer.
- Hook: signal `first_friend(friend, leader, sent_home)` on `first_quest.gd`, in the tick the last phrase lands, and `island.cine.play("first_friend")` if there is one.

## 4. A263.5: 10:00
- `CLOCK_START` 4000 -> 5000. 500 ticks an hour, unchanged. Look for tests, scenarios and captures that assumed 08:00; say when dusk and night come.

## Golden
Measured after each change; recorded once at the end, scenario first, golden second, one commit.

## Not here
Mound in 8 bites, friends coming back after death, starter proportions, trot speed: proposed, not approved.
