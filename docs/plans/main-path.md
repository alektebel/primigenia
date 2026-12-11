# Main path: the intended route, its branches, its end-to-end test and how the player sees progress (Opus, 2026-12-11)

Status: **plan, not approved to build.** Opus planner, no code. Branch `plan/main-path`.
Owner, 2026-12-11: "Build the intended path with bifurcations as in BotW (a bit free, you can go to x before y etc). Write the e2e condition and progress in the game."
Pillars: **4** (exploration pulls you, species by species), with **1** (befriend or kill) and **2** (creatures that need a strategy).
Builds on, does not redesign: `docs/plans/world-atlas.md` rev 2 (sites, rings, gates, §7 Awakening and the ending), `docs/plans/topography.md` rev 3 (coordinates, §3 times), `docs/plans/growth-loop.md` (stages, pulls), `docs/plans/first-loop.md` §7-§8 on `sim/first-loop-5` (prologue quest and bot), A154 (no pins), A167/A204 (the pass), A201 (species first), A227 (alpha = valley only), A233 (song waits for the owner's design).
Data draft: `godot/game/data/quests/island.json` (same schema as `first.json`, plus fields `quest.gd` ignores today: `kind`, `ring`, `required`, `gate`, `progress`, `bot`, `runs`, `bar`, `end`; not loaded by the game). Its `pass_open` and `pass_crossed` use the same predicates FL6 adds to `first.json` as steps 6-7: conds are pure functions of C state, so the fact still has one home.

How to read numbers: **[T]** topography rev 3, **[A]** atlas rev 2, **[G]** growth-loop, **[FL]** first-loop §8, **[S]** a starting value, checked by the test named beside it. Ticks are at 10 Hz (600 ticks = 1 min).

## 1. The path in one paragraph
The prologue is a small DAG you can already play in two orders (friend first or nest first) [FL]. The pass is the one hard door: three keys (pit, rocks, *Low step*), none of them a fight you must win (A204). Past it, **nothing is required except the ending's two counts**: 30 species understood (Awakening 5) and any 5 of 10 family phrases [A §7.2]. Sites are not steps; they are where species and families live. A player reaches 30 and 5 by visiting about four sites in any order; which four, and in which order, is the player's choice. That is BotW's shape: one plateau, one door, then any order, with the end open from the moment you leave.

## 2. The graph
### 2.1 Nodes and edges
```
                 PROLOGUE (ring 0, quest bar; first.json on sim/first-loop-5)
   egg_back ──► friend ──► recruit ──┐
      │                              ├──► evolve (E1)          (evolve is NOT needed for the pass: first-loop §7)
      ├──────► nest ─────────────────┘
      └──────► pass_open  [gate: old Coloso; keys pit | rocks | Low step]
                   │
                   ▼
              pass_crossed ───────────────────────────────────────────────────┐
                   │ (every node below requires only pass_crossed)              │
   ring 1:  desert ── shore ── forest_edge ── sw_woodland                       │
   ring 2:  dune ── canyon ── ojal ── cliffs ── reef ── caves                    │
   ring 3:  mesa ── peak ── volcano (waits A173) ── islet                       │
   any:     sky (Globo, evening corridor)                                      │
                   │ each site: <site>_reached (readout) and <site>_apex (understood)
                   ▼                                                           │
   understood count ──► aw2 (5) ──► aw3 (12) ──► aw4 (20) ──► aw5 (30) ──┐     │
   motifs ──► phrase_<family> (any 2 motifs, 10 families) ──► phrases5 ──┼──► crater (the gathering)
                                                                         └─────┘
```
- **Hard edges ("requires")** are only: the prologue chain, `pass_open → pass_crossed`, `aw2 → aw3 → aw4 → aw5`, and `{pass_crossed, aw5, phrases5} → crater`.
- **Soft edges** are the gates: each site's entry carries a gate with ≥ 2 keys, one not an organ [A §3]. A soft gate drains you; it never blocks (one exposure meter, never kills from full health in under 90 s [S, AT-7]).
- Awakening and phrases are **counts that fill wherever you go**: they are not tied to sites in the graph. The per-seed checker (atlas §9.5, R3 and R4) guarantees enough species and families exist in rings 0-2 in every seed.

### 2.2 Sites with their gate and keys (from atlas §3; ring = how hard, not a lock)
| Node | Ring | Apex (understood) | Gate | Keys (kind) |
|---|---|---|---|---|
| `pass_open` | 0 | the old Coloso is never required to be understood | 16 m slot blocked (A167) | pit (skill), rocks (skill), *Low step* (phrase) |
| `desert` | 1 | Vinagrón | heat and thirst by day | water sac (organ), travel at dusk or dawn (timing), arch shade (route) |
| `shore` | 1 | (shore species; the reef apex below) | none on the beach | walk |
| `forest_edge`, `sw_woodland` | 1 | none (approaches to the forest) | none | walk |
| `dune` | 2 | Tragarenas (must-flee: understood by observation) | worm hunts by vibration | tremor feet (organ), glide (organ), stop-go crossing (skill) |
| `canyon` | 2 | Hondero | open floor under thrown stones | cover (skill), night (timing), glide to the rim (organ) |
| `ojal` | 2 | Ojal | dark, slow floor under canopy drops | grip arms (organ), sentinel ally (ally), daytime (timing) |
| `cliffs` | 2 | Atalaya | gales push light bodies off | body weight (body), anchor hooves (organ), glide (organ) |
| `reef` | 2 | Sombra de la Marea | breath, murk [F20] | fins, sonar (organs), causeway at spring low tide (timing) |
| `caves` | any | Merodeador | dark | photophore (organ), Ecolumbre allies (ally), daylight shafts (route) |
| `mesa` | 3 | Cierzo | cold; bites health at night | wool-fat (organ), hot-spring stops (route), midday travel (timing) |
| `peak` | 3 | Cegacima | UV above about 1,500 m, gales | dark hide (organ), travel under cloud (timing), overhang shelters (route) |
| `volcano` | 3 | Tizón | heat, vent gas | heat pads, kaolin gut (organs), cool night flank (timing). **Off until A173 is lifted** |
| `islet` | 3 | none (the Coloso herd) | the sea | causeway at spring low tide (timing), fins (organ), *Hail* ride (phrase) |
| `sky` | any | Globo | none (it carries you, A203) | — |
| `crater` | 0 | — | the ending gate | Awakening 5 and 5 phrases |

### 2.3 Four valid orders, with times
Times use topography's model exactly [T §3.1]: route = straight × 1.3 × 1.5, jog 6 m/s, stops 2 min per km of route; on-site budget per site 40 + apex 22 = 62 min, one legendary 30, prologue 20, ending 15. Straight distances are mine, from §2.4 coordinates [T]: pass lip (350, 0), desert edge (1300, 300), dune (3440, 975), canyon (2000, −1900), giant tree (−3115, −790), headland (−3395, −2510), south shore (−200, 3700), frost mesa (1070, −2930), crater (180, 480). Order A is topography's own order; my coordinates give 160 min of travel against its 158, so the method matches.

| Order | Sites in order (legendary) | Phrases it reaches (≥ 5) | Straight km | Travel min (moving + stops) | On-site min | **Total** |
|---|---|---|---|---|---|---|
| **A desert-first** (topography's) | desert, canyon (lasing crystal ★), Ojal basin, south shore | Low step, Hush, Drum, Echo, Rattle, Tide, (Hail) | 17.1 | 93 + 67 = 160 | 313 | **473 min ≈ 7.9 h** |
| **B forest-first** (west loop) | Ojal basin (symbiotic swarm ★), cliffs, canyon, desert | Low step, Hush, Rattle, Alarm, Wind call, Echo, Drum | 14.2 | 77 + 55 = 132 | 313 | **445 min ≈ 7.4 h** |
| **C shore-first, ring 3 early** | south shore and reef, dune sea, canyon, frost mesa (cryo gland ★) | Low step, Hush, Tide, Drum, Echo, (Hail) | 16.4 | 89 + 64 = 153 | 313 + 15 [S] ring-3-early rests | **481 min ≈ 8.0 h** |
| D floor (skilled, no legendary) | desert, dune sea, canyon | Low step, Hush, Drum, Echo, Hail (exactly 5) | 9.5 | 51 + 37 = 88 | 221 | 309 min ≈ 5.2 h |

- A, B and C sit inside the **6-10 h** band (A200) and differ materially: east first, west first, south first with a ring-3 site entered at body stage S3 instead of the usual S5-S6 [G §2.2].
- D is the floor: it shows nothing forces a fourth site, and it matches topography's fast player (5.3 h [T §3.2]). It only works if the seed puts 30 understandable species in valley + desert + dune + canyon; R3 does not promise that, so D is a bot probe, not a promise.
- Sensitivity on A [T §3.2]: fast player 5.3 h, slow 10.7 h. 100 % (8 biomes, 11 big encounters, 10 legendaries): about **20.2 h** [T §3.2].
- **Dependency on the song (A233):** every phrase count above assumes motifs are learned as atlas §6.1 says. A233 holds the song until the owner's design. If the design changes how a motif is learned, only the C source of `motif_known` and `phrase_known` changes, not this graph.

## 3. Freedom rules (BotW)
**Never required:**
- any particular site, apex, organ, legendary (atlas §5.1), old one (A201, R9), rare species (R8), or body stage (growth-loop §7 Q11);
- any particular phrase (any 5 of 10), including *Low step*: the pass has two other keys;
- killing anything (understanding comes from watching; motifs from befriending, observing or out-singing);
- befriending anything (kills give diet and weakness facts; out-singing gives motifs) (A204);
- the prologue's evolve before the pass (first-loop §7: the giant may come before the evolution).

**Skippable by skill or timing:**
- ring 2 and 3 early: every gate has a non-organ key (timing, route, skill or an ally). The meter drains, never kills from full health in under 90 s [S, AT-7]. Order C does this on purpose;
- the dune sea without tremor feet (stop-go crossing, A128), the canyon floor without glide (cover, night), the islet without fins (spring low tide every 4 in-game days [S, A §6.3]);
- a must-flee apex (Tragarenas, early Globo) understood from cover by observation;
- the pass without a fight (*Low step* lure, A204).

**How the player is pulled, with no pins (A154):**
- **Landmarks seen**, one per stage [G §3.1]: crater rim and the grey needle (S1); volcano plume and the moving dune from the pass lip (S2); the canyon slit (S3); Oklo glow at night (S4); the giant tree above the canopy (S5); the islet and its herd (S6).
- **Calls heard.** An unknown call opens a journal entry that reads only "heard to the north at dawn": eight compass words from the player to the caller at hearing time, and the hour bucket (dawn, day, dusk, night). In the journal, never on the HUD. The first dawn past the pass is the whole island calling at once [A §10].
- **Living reminders:** Globos crossing every evening; old ones walking their routes and, if not understood, sometimes past your nest (A88 (4)); the singer bones trail [G §3.2]; shards along the ejecta ray; your cousin nests.
- **The quiet minimap ping exists only in the prologue** (`quest.marker()` on `sim/first-loop-5`). Every island step has `"marker": ""`; the island test fails if any is not empty.

## 4. Every node: condition, readout, bot row
### 4.1 Cond types that exist (all on `sim/first-loop-5`, `godot/game/stage/quest.gd` `holds()`)
| Type | Params | Reads |
|---|---|---|
| `egg_back` | — | GDScript flag set from social event 35 move 3, or the scout dead |
| `pack_species` | species, count | `state.pack[]` × `state.entities[].species`, not dead, not family |
| `nest_broken` | kind | `state.nests[].state == "broken"` |
| `evolved` | dna | `state.ancestry.count > 1` and `state.social.dna_total ≥ dna` |
| `part_owned` | id | `state.parts.discovered[].owned` |
| `kill` | count | Σ `state.social.species[].kills` |
| `bond_other` | — | a species other than the first killed has `bonded ≥ 1` |
| `dug` | count | `state.dig.dug` |
| `part_found` | id | `state.parts.discovered[].id` |
| `move_known` | move | `state.loadout.known` bit |
| `move_used` | move, count | `state.dig.flames` (flamethrower only) |
| `all` | of | every sub-condition |

Named in first-loop §7 but **not built**: `giant_down`, `pass_crossed` (FL6, cut from the alpha).

### 4.2 New cond types
| Type | Params | Reads | Where it lives | When |
|---|---|---|---|---|
| `any` | of | at least one sub-condition | GDScript | **alpha-safe (MP-2)** |
| `count_of` | n, of | at least n sub-conditions | GDScript | **MP-2** |
| `species_seen` | species or count | `CpStageSocial.species_seen` bitmask (`world.h:290`) | GDScript on existing C state | **MP-2** |
| `species_resolved` | species, how (any, ally, hunted) | `social.resolution[i]` (`world.h:285`) | GDScript on existing C state | **MP-2** |
| `clues` | species, n | `social.obs_items[i]` 0-3 (`world.h:283`) | GDScript on existing C state | **MP-2** |
| `bonded_count` | count | species with `bonded ≥ 1` | GDScript on existing C state | **MP-2** |
| `stage` | n | `state.ancestry.count ≥ n` | GDScript on existing C state | **MP-2** |
| `chain_done` | chain | the named chain's saved `step ≥ size` | GDScript | **MP-2** |
| `giant_down`, `giant_trapped`, `giant_lured` | — | the old Coloso's record: dead / in the pit / walked off the slot behind *Low step* | C, FL6 (the giant's state and a pass flag) | after the alpha (FL6) |
| `reached` | site | new C `sites_reached` bitmask (u32), set when the player enters a site's hollow volume (AT-6), plus an event | C, MP-4 | after the alpha |
| `understood` | species or count | the AT-1 fact byte: habitat, diet, temperament, behaviour and weakness all set | C, AT-1 + AT-3 | after the alpha |
| `awakening` | level | `cp_stage_awakening(w)` from the understood count, thresholds 0/5/12/20/30 [S, A §7.1] | C, MP-4 | after the alpha |
| `motif_known` | species | AT-4 motif bit per species | C, AT-4 | after the alpha |
| `phrase_known` | family | ≥ 2 motif bits among the family's members (family table from `lore/atlas/primigenia.json`, AT-0) | C, AT-4 | after the alpha |
| `phrases` | count | number of families with `phrase_known` | C, AT-4 | after the alpha |
| `crater_sung` | — | new C `ending.done`: the player sang a phrase inside the crater volume with Awakening 5 and 5 phrases | C, W7 | after the alpha |

Rule: anything the ending or Awakening reads lives in C (atlas §8.4: gameplay, replays, saves). GDScript-only conds read C state and keep no facts of their own, except the existing `egg_back` flag.

### 4.3 Node table
Bands are for the bot, not a player. The bot has no detour and no stops, so its travel is straight × 1.3 / 6 m/s. Prologue bands are first-loop §8's and are already enforced (3 of them fail under the 600 ms wind-up, STATUS).

| Node | Completion predicate | Progress readout | Bot does | Bot band (ticks) |
|---|---|---|---|---|
| `egg_back` | `egg_back` | quest bar 1/5 | waits at home, bites the scout, eats the dropped egg | raid 700-1000, fight 600-1200 [FL] |
| `friend` | `pack_species {0, 1}` | quest bar | befriends a grazer (both orders) | 1800-3600 [FL] |
| `recruit` | `pack_species {0, 2}` | quest bar, disband hint | disbands a sibling, recruits | 3000-4800 [FL] |
| `nest` | `nest_broken {raider}` | quest bar | bites the mound with the pack | ≤ 6600 [FL] |
| `evolve` | `all {evolved 100, part_owned pua}` | quest bar | evolves at home | 5400-7200 [FL] |
| `pass_open` | `any {giant_down, giant_trapped, giant_lured}` | quest bar step 6 | rotates pit / rocks / Low step per seed [FL §8] | 9000-11400 [FL] |
| `pass_crossed` | `reached {pass_lip}` | quest bar step 7; then the bar retires; pass reveal clip (AT-9) | walks through the slot | 9300-12000 [FL] |
| `<site>_reached` | `reached {site}` | a line on the Path page (§5) | walks the order's next leg | 0.75-1.5 × (straight m × 1.3 / 6) × 10, + 600 [S]; per leg in §6.2 |
| `<site>_apex` | `understood {apex}` | info card facts fill, then the ink border | watches, fights or bonds until 5 facts | 1800-13200 after reached [S] (3-22 min; apex budget 22 [A §3]) |
| `aw2`…`aw5` | `awakening {2…5}` | journal header "Awakening 3 · 14 / 20" | — | ordinal [S]: aw2 before the 2nd apex, aw3 before the 3rd, aw4 before the 4th, aw5 before the crater (from atlas §7.3) |
| `phrase_<family>` | `phrase_known {family}` | song book "Diggers: 1 of 2 motifs" | learns motifs by bond, observation or out-sing | in the site that holds the family [S] |
| `phrases5` | `phrases {5}` | journal header "Phrases 3 / 5" | — | ≥ 3 after the 2nd site, ≥ 5 before the crater [S] |
| `stage3`…`stage6` | `stage {n}` | Path page; nest screen | evolves when the threshold passes | growth-loop §2.2 times ± 25 % [S, GL-B] |
| `crater` | `crater_sung` with `requires {pass_crossed, aw5, phrases5}` | the gathering; before that, at the rim: "The rim is silent." with both counts in the journal | walks in, sings one phrase | 600-3000 after entering the crater ready [S] |

## 5. In-game progress without pins
| Layer | What the player sees | Exists? | Added by |
|---|---|---|---|
| **Quest bar** (prologue only) | chain name, marks done/current/to come, parallel steps side by side, hint, sub-ticks; K folds it | yes: `godot/ui/quest_card.gd`, `godot/game/stage/quest.gd`, `first_quest.gd` on `sim/first-loop-5` (main has the older one) | FL6 adds steps 6-7. **MP-2:** the bar retires when `pass_crossed` fires; undone prologue steps move to the Path page as "left behind", with no nagging |
| **Info card** (A202) | name, diet, temperament, friendship, weakness hint, ✓ understood | yes, valley species: `godot/ui/info_card.gd` (main) | AT-3 part 1 reads the fact byte |
| **Journal header** | "Awakening 3 · 14 / 20 understood · Phrases 3 / 5" | no (journal exists: `godot/ui/journal_view.gd`, `journal_model.gd`: species, parts, secrets, recipes) | MP-6 after AT-3 |
| **Song book tab** | per family: motifs held, "Diggers: 1 of 2 motifs", phrase playable | no | AT-4 (atlas §8.2) |
| **Path page ("the path so far")** | a field-journal page: dated lines in the order **you** did things ("day 1, the valley: got the egg back", "day 3, desert edge: Vinagrón understood"); places only when reached; species only when heard or seen; heard-but-unseen as "?, heard to the north at dawn". **No list of what is left, no distances, no arrows** | no | **MP-3 (alpha, prologue lines; it is also the end card's content)**, MP-6 (island lines) |
| **Minimap ping** | prologue only | yes | island steps: `marker` stays "" (tested) |

UI rules (AGENTS.md): the header and Path page appear with the journal; J opens instantly (keyboard: no animation); a new line inks in over ≤ 250 ms ease-out; buttons press at 0.97; nothing grows from scale 0. The Path page never covers the pack column on the right (pillar 3).

## 6. The e2e
### 6.1 Two layers
1. **Godot e2e, real verbs** (today's `first_loop_e2e.gd`: click-walk, keys, `ui._press`, no teleports or debug ops, replay hash). It runs the prologue (seeds 1, 7, 42 × friend_first / nest_first [FL]) and, after the alpha, **segments**: one site at a time, started from a saved scenario snapshot (`godot/scenarios/creature/after_first_loop.cpstate` exists on `sim/first-loop-5`; one more per node, e.g. `after_desert.cpstate`). About 12,000 ticks per segment, inside today's wall limit (1400 s).
2. **C whole-path route test** (extends `tests/test_routes.c`, which already walks curated routes through the public API with no debug move). It walks a whole order from `pass_crossed` to `crater` headless in seconds, with scripted fact learning, and checks the graph's conds. This is the only affordable way to run the full matrix: a whole run is about 75,000-150,000 ticks [S].

### 6.2 Matrix
Orders A, B, C, D × seeds 1, 7, 42 = 12 runs. Per-leg bot bands (ticks, from §4.3's rule):
- **A:** desert 1619-3838; canyon 3752-8103; Ojal 8505-17611; shore 8699-17998; crater 5269-11138.
- **B:** Ojal 5775-12150; cliffs 2832-6264; canyon 8823-18245; desert 3752-8103; crater 1843-4287.
- **C:** shore 6079-12757; dune 7389-15378; canyon 5225-11050; mesa 2255-5110; crater 5727-12054.
- **D:** desert 1619-3838; dune 3646-7893; canyon 5225-11050; crater 4869-10337.
Every merge that touches a site runs its segment on the 3 seeds; the 12 whole-path runs go nightly.

### 6.3 Pass/fail
A run **passes** when all of these hold:
1. `crater` completes; every node with `"required": true` completes; nothing completes from a debug op (`log_debug` empty).
2. Every node lands inside its band (lower bounds too: a gate that costs nothing is a bug).
3. Ordinal bands hold: Awakening and phrase counts by the n-th site (§4.3).
4. Deaths ≤ 1 before the pass [FL], ≤ 2 per site [S]; longest gap with no progress event or nearby stimulus ≤ 900 ticks (the exploration plan's 90 s [FL]).
5. Replays give the same final hash.
6. **Order independence:** A, B, C on the same seed reach `crater` with the same required set; D reaches it without four sites.
7. **Negatives:** at the crater with Awakening 4, or with 4 phrases, `crater_sung` stays false; no island step has a marker; a ring-3 site entered at S2 body from full health survives ≥ 90 s [S, AT-7].
8. **Human estimate:** Σ on-site budgets + bot travel × 1.5 + 2 min per route km lands in 6-10 h for A, B and C (the [T §3.1] model applied to measured travel). Owner playtests replace it once they exist.

### 6.4 What can be tested when
| When | Testable |
|---|---|
| **Today (valley, after `sim/first-loop-5` merges)** | prologue DAG in two orders (exists); the new GDScript conds on synthetic states (MP-2); `island.json` schema, DAG, required set and the four orders against the site table (MP-1); order independence of the prologue from e2e logs (MP-1); the Path page from a prologue save (MP-3) |
| FL6 (pass giant) | `pass_open` three ways, `pass_crossed` |
| AT-0, AT-1, MP-4 | `reached`, `awakening`, `understood` on scripted C scenarios |
| AT-6 grey-box atlas | the C whole-path route test with grey stand-ins at every site: travel bands, order independence, the human estimate |
| each site brief (AT-8, AT-10…13, W2-W5) | that site's `_reached` and `_apex` rows; flip its conds from `planned` to built |
| AT-4 | phrases; order D's floor |
| W7 the ending | `crater`, the negatives, the full matrix |

## 7. Build tasks
Each names the tracker test it advances; MP-* rows are new (Claude adds them to the tracker when a task launches).
### 7.1 (a) Alpha-safe: small, valley only, after `sim/first-loop-5` merges; no C, no `combat.c`, `stage_world.c`, `stage_ui.gd` or `first_loop_e2e.gd` (pointer-fight T1-T7 own those)
| Task | What | Who, days | Tracker |
|---|---|---|---|
| **MP-1 Quest checker** | `tools/quests/check.py`: every `godot/game/data/quests/*.json` has a valid schema, acyclic `requires`, known cond types or `"status": "planned"`, an `end` node reachable, required set; for `island.json` it also checks that orders A-D are valid topological orders and prints their times from a site table (this plan's §2.3). `tools/quests/path_report.py` reads `first_loop` e2e log lines and checks both orders reach the same set. Python only; can land before the merge | Sonnet, 0.5 | MP-1: checker passes on the 3 files and fails on 5 broken copies (cycle, unknown cond, missing require, unreachable end, marker on an island step) |
| **MP-2 Conds and chain rules** | in `quest.gd`: `any`, `count_of`, `species_seen`, `species_resolved`, `clues`, `bonded_count`, `stage`, `chain_done`; `"optional"` steps and `"status": "planned"` conds never block `finished()`; an `end` field; replace the hardcoded `+5` reward offset in `first_quest.gd:133` with a chain `award_base` field (the C `quest_paid` mask is 32 bits indexed by step, shared by every chain). Unit tests in `test_first_quest.gd`; `first.json` and `second.json` behave bit-identically | Sonnet, 1 | MP-2: new unit rows green; first quest 27/0 and godot-test unchanged |
| **MP-3 Path page** | a journal tab "Path" built from `quest.done_at`, `first_met` and `species_seen`: dated lines in the player's own order; undone steps never listed. The alpha end card reuses its model (STATUS must-fix item) | Sonnet, 1 | MP-3: owner reads the end card after a prologue and says it tells his own story |
Total 2.5 agent-days. WIP rule: launch only if ≤ 3 finished branches wait to merge.

### 7.2 (b) After the alpha, in order
| # | Task | Depends on | Who, days | Tracker |
|---|---|---|---|---|
| 1 | FL6 giant at the pass, plus `giant_*` conds, `pass_crossed`; `island.json` evaluated from hatch beside `first` (its `runs` field: the prologue may end after the pass), bar off; the quest bar retires at the pass | FL6 brief | Sonnet 5.5 / Codex; +0.5 on FL6 | AL-1 |
| 2 | **MP-4 Path state in C:** `sites_reached` u32, `cp_stage_awakening()`, `ending.done`, events; **in AT-1's snapshot bump** (no extra bump; ids from STATUS at launch) | AT-1 | Sonnet 5.5 / Codex, 1 | MP-4: bits set once per site; replays identical |
| 3 | **MP-5 Fact conds in GDScript:** `reached`, `understood`, `awakening`, `motif_known`, `phrase_known`, `phrases`, `crater_sung` | AT-3 part 2, AT-4 | Sonnet, 1 | MP-5 |
| 4 | **MP-6 Journal header and the island Path page** (heard "?" lines with compass and hour) | AT-3 part 3 | Sonnet, 1.5 | MP-6: owner finds 2 species by the "heard" line alone |
| 5 | **MP-7 Whole-path test:** C route test over orders A-D × seeds 1/7/42 with grey stand-ins; Godot segment harness from snapshots; the human estimate | AT-6 | Sonnet 5.5, 3 | MP-7: §6.3 rules 1-6 and 8 green on stand-ins |
| 6 | Per site: its segment row and flipping its conds to built | each site brief | inside each, about 0.5 × 10 sites = 5 | that site's AT row |
| 7 | **MP-9 Ending and negatives** (§6.3 rule 7) | W7 | inside W7, 1 | MP-9: full matrix green; owner plays one order end to end |
About **13 agent-days** on top of the atlas's 129.

## 8. Owner questions (the plan proceeds on the bold defaults)
1. **Past the pass, is there any task list on screen?** **No: the quest bar retires at the pass; the journal header and the Path page carry progress (A154).**
2. **Is any site required?** **No: the only hard gate after the pass is the ending's 30 understood + 5 phrases; sites are where those live.**
3. **Can the player slip past the old Coloso with no key (a skill skip, as BotW lets you skip shrines)?** **No for v1: the three keys of A204 stay; revisit after playtests.**
4. **Ring 3 early:** **allowed in any order, never walled; the meter never kills from full health in under 90 s.**
5. **Leaving the valley before the prologue's evolve:** **allowed (first-loop §7); the undone step moves to the Path page, not the bar.**
6. **The Path page as the alpha end card's content:** **yes (MP-3).**
7. **"Heard to the north at dawn":** **eight compass words and four hour buckets, in the journal only, never on the HUD.**
8. **Island steps pay DNA?** **No: DNA comes from the world; the chain is a readout. MP-2 still fixes the shared 32-bit reward mask with an `award_base` field.**
9. **Order D (three sites, 5.2 h) is legal:** **yes, for skilled players; the per-seed checker does not have to make it possible.**
