# Atlas queue: the first content briefs after the alpha (Opus, 2026-11-28, revised species-first 2026-11-29)

Plan: `docs/plans/world-atlas.md` revision 2 (A201: species first, giants as old ones; A202: the info card; A203: Globo lifts the player).
**Nothing starts before the alpha ships** (A177, A178), except AT-3 part 1 if the owner says yes (atlas question 5). Nothing starts while more than 3 finished branches wait to merge (AGENTS.md).
Each paragraph below gets expanded into its own `docs/briefs/atlas-<n>.md` at launch, and Claude adds the tracker row then. Ids were renumbered for revision 2; no tracker row existed yet, and AT-2 (lore batch) is done.
Event ids and snapshot numbers are taken from `docs/STATUS.md` at launch time. None are reserved here. Numbers marked [S] are starting values, checked by the test in the same paragraph.

**Run order:** AT-0 → AT-1 → AT-3 → AT-4 → AT-5 → AT-6 → AT-7 → AT-8 → AT-9. AT-3 part 1 (the card) may run earlier, on the valley species only.

**AT-0 Atlas data and checker** (pillar 4; Sonnet; 1.5 days; no C).
- Write `lore/atlas/primigenia.json` from atlas §3-§6: sites with their apex species, rings, landmarks, soft gates and their keys, organs (source species, opens, helps against), **species** (presence class core / swing / rare, sites, family, tier alone and with pack, how its motif can be learned: befriend / observe / out-sing, which lore `observe` cue teaches the behaviour fact), **families** (phrase, effect), **old ones** (species, route, time), tiers and budgets.
- Add `tools/lore/atlas.py check`, run by `tools/lore/validate.py`. It fails if any of these holds:
  - a gate has fewer than 2 keys, or none of its keys is a non-organ;
  - a legendary organ, an old one or a rare species is a key;
  - an organ opens no place, or helps against no apex;
  - a species id has no lore file, or a food-web species has no family;
  - a family has fewer than 2 members, or none learnable without a fight;
  - the ending (atlas §7.2) needs an old one, a legendary or a rare.
- It sums the budgets against VISION and topography rev 3 (main path 6-10 h, A200; 100 % about 20 h).
- Tracker test AT-0: the checker passes on the atlas and fails on 6 seeded broken copies (one per rule).

**AT-1 Room in the core** (pillars 6, 2; Sonnet 5.5 or Codex, critical code; 2 days).
- Grow the species table from 12 rows (`CP_STAGE_SPECIES_COUNT`) to **96** [S]: the 62 food-web species, the rares, and room.
- Grow the part mask past 64 bits (senses plan §7 says it is full).
- Add a **variant index** (one byte) and an **old-one flag** to each wild record, and the **journal storage**: one fact byte per species, a variant-seen mask and the first-met record (atlas §8.4), all zero until AT-3 and AT-5 fill them.
- One snapshot bump for all of it (exact-version POD, no migration). Replays stay bit-identical. `make test` and the fight-ring and loop-lab suites stay green.
- Tracker test AT-1: a 96-species save round-trips; old replays still hash the same; the C tick p95 is unchanged within 5 % on `make core-bench`.

**AT-2 Lore council batch: done** (merged ac8d84d6, 2026-11-29). 15 atlas creatures, the desert, canyon, tundra, cliffs and sky habitats; `foodweb.py check` 0 errors. Still open with the owner: marking canon (the one-page canon picker offer in STATUS).

**AT-3 Field journal and info card** (pillars 4, 7, 1; Sonnet 5.5 for the C facts, Sonnet for the UI; 3 days; depends on AT-1; part 1 can go first).
- **Part 1, the info card (A202).** A card at the top left when the player looks at or targets a creature: species name ("Unknown species" until sketched), diet, friendship (trust ring, "Bonded", "In your pack"), temperament, an "Old one" badge, the weakness hint once learned, "✓ understood". Each unlearned fact reads "?". It sits under the Tasks card, or replaces it while a creature is targeted; it never covers the pack column. Card in and out: 150 ms ease-out fade, never from scale 0, no animation when the target changes by key (Emil rules).
- **Part 2, the facts in C.** The learning rules of atlas §8.1, each [S]: seen (in view within 25 m for 1.5 s), habitat (at its nest, or 2 spots ≥ 100 m apart), diet (an eat event within 30 m, or eating its carcass), temperament (it reacts within 20 m), behaviour (a lore `observe` cue within 30 m, or bonded), weakness (first weak hit, its readable cue, or a bonded packmate), call (heard). One C event per fact learned. Awakening levels read the understood count (atlas §7.1: 5 / 12 / 20 / 30).
- **Part 3, the journal screen.** Key **J** if free in the input map (check first). Index by family then habitat, heard-but-unseen entries as a silhouette with a direction arrow, the count to the next Awakening; entry page with the pencil sketch (pack-slot portrait path plus a sketch shader), fact lines, unlocked lore journal lines, the motif with a play button, forms, how you met; a song-book tab ("Diggers: 1 of 2 motifs"). No map pins, no quest markers (A154).
- Tracker test AT-3:
  - each fact rule, in a scripted C scenario, learns its fact exactly once and fires one event; replays are bit-identical;
  - the card shows within 1 frame of targeting and a learned fact appears on it within 100 ms of its event;
  - a bot playing the 20-min prologue understands at least 3 species [S], and a 60-min ring-1 bot run at least 8 [S] (feeds atlas §7.3);
  - the owner reads the card on 5 valley species and says it is clear; the owner picks the card layout if he wants a change.

**AT-4 Species calls and the first motifs** (pillars 4, 1; Sonnet; 3 days; depends on LL-1 (song), AT-3 part 2).
- Every species row gets a **call** (a C event with species and position, at its hours: dawn chorus, alarm, contact) and a **motif** (3-5 notes from a hash of seed and species id, at its `PREF` beat and favourite lane). Godot plays the call from that direction with a faint ground ripple: no marker and no camera cut. An unknown call opens a "?" journal entry with the direction.
- The three ways to learn a motif (atlas §6.1): at bond; close observation (within 15 m unnoticed for 3 calls, then one echo with at least 2 of 3 notes Good); out-sing (answer its challenge with at least 80 % of its phrase plus one note). Killing teaches none (atlas question 6).
- The first family phrase, **Low step** (grazers: Rondo + Zancuda, both in the valley), works as the lure motif (LL-5), including luring the old Coloso off the pass (atlas question 1).
- Tracker test AT-4:
  - the owner points within 30° of a calling species (a Rondo herd, the old Coloso) by sound alone in 4 of 5 dawns;
  - a bot learns Rondo's motif by observation in ≤ 3 calls in 9 of 10 seeds [S];
  - out-singing Garfio: a skilled bot wins ≥ 70 %, a button-masher ≤ 20 % [S];
  - a bot with Low step leads 3 grazers 50 m in 9 of 10 seeds [S], and lures the old Coloso off the pass in 8 of 10 [S];
  - sound stays presentation-only: the note log matches with the Dummy audio driver.

**AT-5 Species variants and the per-seed checker** (pillars 4, 7; Sonnet for data and Python, Sonnet 5.5 or Codex for the C roster; 3 days; depends on AT-0 and AT-1).
- `lore/atlas/variants.json`: variant records per atlas §9.2 (palette id, ≤ 2 part swaps from the species' allowed list, scale ×0.85-1.15, one temperament step, motif tempo ± 15 %, ≤ 1 weakness modifier with its cue, a form name). First batch: variants for the valley, desert, canyon and forest species [S: about 15], palettes from cpore-assets.
- **The roster in C:** from the world seed, by hash and never from an RNG stream, choose presence per (species, site) for swing species, 2-4 rares, 6-8 old ones (the old Coloso always), and per (species, site) the base form or a variant. The sim reads scale, temperament and the weakness change from the variant table. No new rig, move or animation per variant.
- **The per-seed checker:** `tools/lore/atlas.py check --seeds N` with rules R1-R10 of atlas §9.5 (gates keyed, no forbidden key, ending reachable, songs coverage, tier mix A194, food web, variants, rares, old ones, one roster). CI runs 1,000 seeds. It writes `docs/evidence/atlas/seed-sweep.md` (presence per species, variants per site, rares and old ones per seed, the 5 most and least varied seeds).
- Tracker test AT-5:
  - the checker passes 1,000 seeds and fails on 10 seeded broken rosters, one per rule;
  - the C roster dump equals the checker's for 100 seeds, byte for byte (golden);
  - the variant batch adds no file under the animation, move or rig folders (diff check: data rows and palettes only);
  - the owner plays the valley and desert on the 2 most different seeds of the sweep and says they "feel different".

**AT-6 Grey-box atlas** (pillar 4; Sonnet; 3 days; depends on AT-0, AT-5 and the topography's grey-box island).
- Lay the atlas rings and sites onto the grey-box island (topography rev 3 coordinates). Far landmarks are grey silhouettes (A158). Sites sit in hollows (A154). Each site gets one soft-gate volume tagged with its stressor, and spawn areas fed by the seed's roster.
- Tracker test AT-6, with bot route heat maps:
  - from 95 % of the bot's sampled positions, at least one unseen landmark is in view [S];
  - every site is lower than its surroundings within 150 m [S];
  - 3 seeds of bot routes cover at least 90 % of walkable cells;
  - every ring-1 site is reachable with the starter body, in every seed of a 20-seed sample.

**AT-7 Exposure meter** (pillars 4, 6; Sonnet 5.5, C core; 3 days; depends on AT-1).
- One C meter with five stressors (heat, cold, thirst, UV, gale), set by the AT-6 gate volumes and the hour. Organs, shade, water and rest stops resist it.
- Drain order: stamina regeneration, then energy, then health. Shown on the body (panting, frost, shimmer, a braced crouch), plus one icon when it reaches health.
- First use: desert day heat, and the **water sac** part from Odrero. The volcano's heat stays off until the owner lifts A173.
- Tracker test AT-7:
  - from full health, exposure never kills in under 90 s [S];
  - a bot crossing the desert at noon without the sac arrives under 40 % energy, and with it over 70 % [S];
  - the same crossing at dusk without the sac is over 60 % [S];
  - replays are bit-identical.

**AT-8 Vinagrón, the first species through the full pipeline** (pillar 2; Opus brief → owner picks in a gaitlab page → Sonnet builds; 3 days; depends on AT-1, AT-3, AT-4 and LL-2).
- The desert's acid kiter: it sprays, runs, stops, turns and sprays again (A165), the readable pattern in place of the per-tick flee. Its **acid spray** drop etches armour. It replaces the `si_` kiter + spit stand-in in the fight matrix.
- Species-first additions: its journal facts and `observe` cue (the spray-and-turn), its call and motif (stalkers family, learned by out-sing or observation from cover), its desert variant if any.
- Tracker test AT-8, from the pre-pass:
  - decent bot with 2 siblings wins 55-75 % (fair);
  - alone, skilled bot minus masher is at least 40 points (hard / techy);
  - the owner labels its scenarios with felt = intended in at least 3 of 4;
  - a bot that watches one full spray-and-turn learns its behaviour fact, and its first acid-resisted hit teaches nothing while its first weak hit teaches the weakness.

**AT-9 Cinematic lab and the pass reveal** (pillars 4, 5; Sonnet; 3 days; depends on the ring session's replay).
- A clip is a C replay, a camera track resource and overrides for hour, weather and letterbox.
- `-- --cinema=<clip>` plays, scrubs, keys the camera from the free camera, and saves the track.
- The first clip is **the pass reveal** (12 s), where the camera rises over the island after the old Coloso leaves the pass (beaten, trapped or lured). It is wired into the game as a skippable moment.
- Agents preview in software GL. The owner renders with Godot Movie Maker on the RTX.
- Tracker test AT-9:
  - 3 replays of the clip give the same C state hash per frame;
  - any key skips within 100 ms;
  - the owner's Movie Maker render runs at a fixed 60 fps;
  - the owner says the reveal "shows the island".

**Next in line** (briefs written once AT-0..AT-7 are merged):
- AT-10 Tragarenas and the dune sea: must-flee, tremor feet, the patient crossing, befriending a young worm, the diggers' *Drum* phrase; the great worm as an optional old one.
- AT-11 Hondero (needs the artillery plan's thrown objects); the stone family's *Echo*.
- AT-12 Ojal in the game, with brachiation and the dusk swarm; the canopy's *Rattle*.
- AT-13 Globo and *Hail*: lift and carry along the evening corridor (A203, A91 stretch).
