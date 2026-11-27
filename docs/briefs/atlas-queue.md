# Atlas queue: the first content briefs after the alpha (Opus, 2026-11-28)

Plan: `docs/plans/world-atlas.md`. **Nothing starts before the alpha ships** (A177, A178), and nothing starts while more than 3 finished branches wait to merge (AGENTS.md).
The briefs run in pipeline order (atlas §10). Each paragraph below gets expanded into its own `docs/briefs/atlas-<n>.md` at launch, and Claude adds tracker rows AT-0..AT-7.
Event ids and snapshot numbers are taken from `docs/STATUS.md` at launch time. None are reserved here. Numbers marked [S] are starting values, checked by the test in the same paragraph.

**AT-0 Atlas data and checker** (pillar 4; Sonnet; 1 day; no C).
- Write `lore/atlas/primigenia.json`: sites, rings, landmarks, soft gates and their keys, organs (source, opens, helps against), phrases, giant routes and the calendar, tiers and budgets, all from atlas §3-§6.
- Add `tools/lore/atlas.py check`, run by `tools/lore/validate.py`. It fails if any of these holds:
  - a gate has fewer than 2 keys, or none of its keys is a non-organ;
  - a legendary organ is a key;
  - an organ opens no place, or helps against no apex;
  - a creature id has no lore file.
- It also sums the budgets against VISION (main path 5.5-6.5 h, everything 16-20 h).
- Tracker test AT-0: the checker passes on the atlas and fails on 4 seeded broken copies.

**AT-1 Room in the core** (pillars 6, 2; Sonnet 5.5 or Codex, critical code; 2 days).
- Grow the species table from 12 rows (`CP_STAGE_SPECIES_COUNT`, 4 free) to 32. The atlas adds about 18 species.
- Grow the part mask past 64 bits (senses plan §7 says it is full).
- One snapshot bump (exact-version POD, no migration). Replays stay bit-identical. `make test` and the fight-ring and loop-lab suites stay green.
- Tracker test AT-1: a 32-species save round-trips; old replays still hash the same; the C tick p95 is unchanged within 5 % on `make core-bench`.

**AT-2 Lore council batch** (pillars 7, 1; qwen council allowed for drafts, Opus merges, Codex or Claude audits; 2 days).
- Run `got.py species` on the new roster (atlas §4.1, §4.4): Vinagrón, Odrero, Trampero, Saltarroca, Hondero, Aguijón, Atalaya, Aceitera, Lanudo, Cierzo, Tizón, Arponera, Tragarenas, Globo. Add the flora that desert, canyon, tundra and cliffs need, and the new food-web habitats.
- Chains only: pressure → trait → a skill or weakness the player can use. No game numbers (A102).
- Tracker test AT-2: `foodweb.py check` reports 0 errors, every new habitat has a producer, a grazer, a predator and a decomposer, and the owner marks at least 6 creatures canon.

**AT-3 Grey-box atlas** (pillar 4; Sonnet; 3 days; depends on AT-0 and the exploration plan's grey-box island, A158).
- Lay the atlas rings and sites onto the grey-box island. Far landmarks are grey silhouettes (A158). Sites sit in hollows (A154). Each site gets one soft-gate volume tagged with its stressor.
- Tracker test AT-3, with bot route heat maps:
  - from 95 % of the bot's sampled positions, at least one unseen landmark is in view [S];
  - every site is lower than its surroundings within 150 m [S];
  - 3 seeds of bot routes cover at least 90 % of walkable cells;
  - every ring-1 site is reachable with the starter body.

**AT-4 Exposure meter** (pillars 4, 6; Sonnet 5.5, C core; 3 days; depends on AT-1).
- One C meter with five stressors (heat, cold, thirst, UV, gale), set by the AT-3 gate volumes and the hour. Organs, shade, water and rest stops resist it.
- Drain order: stamina regeneration, then energy, then health.
- Shown on the body (panting, frost, shimmer, a braced crouch), plus one icon when it reaches health.
- First use: desert day heat, and the **water sac** part from Odrero. The volcano's heat stays off until the owner lifts A173.
- Tracker test AT-4:
  - from full health, exposure never kills in under 90 s [S];
  - a bot crossing the desert at noon without the sac arrives under 40 % energy, and with it over 70 % [S];
  - the same crossing at dusk without the sac is over 60 % [S];
  - replays are bit-identical.

**AT-5 Vinagrón, the first creature through the full pipeline** (pillar 2; Opus brief → owner picks in a gaitlab page → Sonnet builds; 3 days; depends on AT-1 and LL-2).
- The desert's acid kiter: it sprays, runs, stops, turns and sprays again (A165), the readable pattern in place of the per-tick flee. Its **acid spray** drop etches armour. It replaces the `si_` kiter + spit stand-in in the fight matrix.
- Tracker test AT-5, from the pre-pass:
  - decent bot with 2 siblings wins 55-75 % (fair);
  - alone, skilled bot minus masher is at least 40 points (hard / techy);
  - the owner labels its scenarios with felt = intended in at least 3 of 4.

**AT-6 Dawn chorus and the first phrases** (pillars 4, 1; Sonnet; 3 days; depends on LL-1 (song) and FL6 (the giant)).
- At dawn each placed giant emits a C call event with its position. Godot plays a low call from that direction and draws a faint ground ripple: no marker and no camera cut.
- Phrase learning plugs into the song system. The Coloso's **Low step** is learned at the pass (beaten, or by answering its call) and works as the lure motif (LL-5).
- Tracker test AT-6:
  - the owner points within 30° of a giant by sound alone in 4 of 5 dawns;
  - a bot that learned Low step leads 3 grazers 50 m in 9 of 10 seeds [S];
  - sound stays presentation-only: the note log matches with the Dummy audio driver.

**AT-7 Cinematic lab and the pass reveal** (pillars 4, 5; Sonnet; 3 days; depends on the ring session's replay).
- A clip is a C replay, a camera track resource and overrides for hour, weather and letterbox.
- `-- --cinema=<clip>` plays, scrubs, keys the camera from the free camera, and saves the track.
- The first clip is **the pass reveal** (12 s), where the camera rises over the island after the giant falls. It is wired into the game as a skippable moment.
- Agents preview in software GL. The owner renders with Godot Movie Maker on the RTX.
- Tracker test AT-7:
  - 3 replays of the clip give the same C state hash per frame;
  - any key skips within 100 ms;
  - the owner's Movie Maker render runs at a fixed 60 fps;
  - the owner says the reveal "shows the island".

**Next in line** (briefs written once AT-0..AT-4 are merged):
- AT-8 Tragarenas and the dune sea: must-flee, tremor feet, the patient crossing, befriending a young worm, the *Drum* phrase.
- AT-9 Hondero (needs the artillery plan's thrown objects).
- AT-10 Ojal in the game, with brachiation and the dusk swarm.
