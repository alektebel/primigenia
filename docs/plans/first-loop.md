# First loop plan: the prologue valley (A155, A156, A158, A159, A167) (Opus, 2026-11-26)

Plan only. Briefs: `docs/briefs/first-loop-1.md` … `first-loop-7.md` plus `first-loop-6a.md` (tracker tests FL1–FL7, FL6a). Every number here is a **starting value** unless a source is cited; the check named next to it confirms or moves it. Owner answers folded in: **A158** (grey box first, Star massif after; nest hp with 2-3 defenders; far landmarks as silhouettes; first nests 60-90 m), **A159** (spines; the stolen egg is held, never destroyed; raids drop grazers to 70% at worst), **A137** (own species near the nest, 3 shared slots, disband at will), **A164/A166** (face-off fights, walk 2 / run 6 / sprint 9 m/s), **A167** (Great Plateau prologue: closed valley, giant guards the only pass, ~20 min). Read with `plan/faceoff:docs/plans/faceoff.md`, `plan/explore:docs/plans/exploration.md` (X2 grey box), `docs/plans/senses.md`.

## 1. The prologue in one minute of reading
You hatch in a **closed valley** (ring of cliffs, ~200 m radius) as a small four-legged animal with a mouth and one attack: **bite**. Three **siblings** hatched with you: two follow you from the start (slots 1-2 of the 3 shared slots, A137), the third keeps the nest. From the nest you see two nests in hollows 75 m away (grazers and raiders) and, in the notch of the cliffs to the north, a **giant standing in the only pass** with the grey needle far beyond it. (1) Within 1-2 minutes a raider scout raids your nest for an egg: you and your siblings fight it. (2) Befriending the grazers takes three beats (slow approach, their favourite food, mirror the leader's call); the first friend fills slot 3. (3) A second grazer bonds but waits at its nest until you **disband** a sibling (it walks home and stays your sibling) and **recruit** the grazer. Breaking the raider nest with your pack returns the egg and drops **spines**; you evolve with them (10-12 min). (4) The giant is **too big to bite** while it stands; lure it into a **pit** (one you dig with the dig verb, or the natural sinkhole near the pass) with food or by provoking its charge; trapped, it cannot turn, so your team bites its sides. Or climb the goat path to the ledge over the pass and **push boulders** onto it. (5) With the giant dead the pass is open and exploration starts. Pace: ~20 min (first loop 10-12 + giant 5-8).

## 2. What is reused, what is new
| Piece | Reused as it is | New |
|---|---|---|
| Starter body | Studio genome, `Profile.from_studio`, `cp_combat_known_default`, `cp_stage_legacy_apply` | `e_first` (FL1, built): 4 legs, jaws, eyes, bite only |
| Placement | `stage_setup.gd` `find_nest_site` (FL1, built: both nests at 75 m on seeds 1/7/42, no fallback) | grey box **v1** (FL6a): ring of cliffs, the pass, the ledge and goat path, the sinkhole mark |
| Siblings | `family.gd` (visual siblings, 2-4) and its C hook: `CP_STAGE_RESERVE_FAMILY` 4 free wild slots; A108 pack (`stage_pack.c`, follow, fight, death) | siblings backed by C slots (FL7): 3 of the player's species, members of the HOME nest, bonded at reset |
| Slots, recruit, disband | Pack slots `CP_PACK_MAX` 3, events 32/33, `CP_PACK_LEFT_*` | input `CP_STAGE_RECRUIT` (call into a free slot / disband), leave code `CP_PACK_LEFT_DISBAND`, bonded-but-waiting state, right-side slot panel (A137) |
| Grazers' befriend | Trust, bonds, `check_bond`, skills on the beat, gifts, scatter + leash | 3-beat rule (FL4); run-only flee for nest grazers (FL1 report item 2 moves here) |
| Raiders | Wild fight start, `CB_CHARGE`, dodge; telegraph via face-off-3 `sidestep_first` (faceoff plan §5) | raid scheduler, egg node (FL3); balance re-tuned for you + 2 siblings |
| Nest you can break | Target ids 3000+/3100+, `cp_stage_part_find`, eggs | `CpStageNests` (FL2): HOME, GRAZER, RAIDER kinds; target 3200+k |
| Giant | Flank multipliers (`CB_FLANK_SIDE` 1.25, `CB_FLANK_BACK` 1.5, `combat.c`), face-off lock turn and committed lunge, dig verb and holes (`stage_dig.c`), `cp_launch_start/step/fly` (`launch.h`, merged A0), A108 pack joins, species slot 8 (reserved) | `stage_giant.c` (FL6): Coloso species row, towering rule, pits, trap, bait, height leash, boulders |
| Quest | `quest.gd`, `first_quest.gd`, DNA order | chain "First loop" (FL5) + giant and pass steps (FL6) |

## 3. Siblings and the three slots (A137, A167 steps 1 and 3; FL7)
- **How many:** 3 siblings (A137 says 2-4; `family.gd` 2-4; 3 fits `CP_STAGE_RESERVE_FAMILY` 4 with one spare). Same genome as the player, small colour variation, names drawn from the seed (GDScript list). They are wild entries appended after the island roster and before any evolve (the order the reserve requires), species = the player's, home = the home nest, `members` of the HOME nest in `CpStageNests` (FL2), trust set to `CP_SOC_BOND_TRUST` at reset (they know you).
- **How they join:** at hatch the two nearest are put in slots 1 and 2 (`cp_stage_pack_add`, event 32 with no enemy), so the first raid at 1-2 min is fought **with your siblings** (A108 join rules: they enter the fight 3.2-5.6 s after the first blow). The third stays within 11 m of the nest (keeper).
- **Recruit and disband:** one new input `CP_STAGE_RECRUIT` (target = wild index). On a bonded creature within 15 m and not in a slot: it takes the first free slot (32). On a slotted companion: it **leaves the slot** (33, `CP_PACK_LEFT_DISBAND` = 7), walks to its own nest and stays bonded; it can be recruited again there. Refused if the slots are full (`CP_STAGE_ERR_PACK_FULL`, new error) or out of range. Strangers bond as today, siblings are bonded from birth: the 3 slots are shared (A137).
- **Gone for good:** a sibling that dies stays dead (A137; the pack already removes it with 33/3). No respawn, no new sibling until the new-nest rule (A145) is designed.
- **Not changed here:** siblings keep their body when you evolve; A146 (companions take the new form) belongs to the new-nest work.

## 4. The two nests (FL2–FL4; numbers re-tuned for the pack you start with)
**Grazer nest (Rondo, leader + 3).** Timid: flees a **running** player within 10 m, ignores a walker (the C rule FL1 could not build moves to FL4). The three beats as before: (1) within 12 m of the leader for 5 s with no run or bite; (2) the sap reeds 15–30 m from the nest, pick one, gift it to the leader; (3) mirror the leader's 3-note call within 4 s per note while it watches (within 15 m, inside its 120° front). Success bonds one non-leader. **Slots:** if a slot is free it joins at once; if not it is bonded and waits at its nest until recruited (§3). The second friend needs a 4-note call. Failure scatters the herd 25–35 m for 20 s and drops one beat. Winning a raider fight within 30 m of the grazer nest completes the current beat once per raid.

**Raider nest (Espinodo: 2 scouts hp 45 radius ×0.7, 2 guards hp 100, 1 big hp 160 radius ×1.4).** Raid on your nest at tick 700–1000; any hit makes the scout drop the egg; raids on the grazers every 2400 ticks; nest hp 300, defenders fight while you bite it; at 0 the survivors scatter and flee for good, the egg returns, spines (`pua`) are found, +25 DNA. **Balance moves because you never start alone** (FL3, 200 seeds each, starting values): you + 2 siblings vs a scout ≥ 98%; vs a guard ≥ 85%; vs the nest's 3 defenders together 50–75% (the first loop's hard fight); the same + 1 grazer ≥ 70%; you alone vs a guard 40–60% (a player who lost both siblings can still win, slowly); a player who dodges every telegraph gains ≥ 10 points.

## 5. The valley, the pass and the giant (A165, A166, A167; FL6a island, FL6 giant)
**The valley (FL6a, island data only).** `greybox.island.json` v1 adds, with existing feature kinds: a `RING` centred on the home nest, radius 210 m, half width 30 m, 40 m high, inner face ≥ 55° on the generated grid (steeper than the starter's 51.6° grip ceiling, `CP_GRIP_BASE_DEG`), so the valley is closed; a `CHANNEL` through the ring to the **north** (toward the needle, between the two nests, behind the knoll): floor at the valley floor, 8 m wide at the slot, 12 m at its mouths, ~60 m long; a **ledge** (`PLATEAU`, flat radius 6 m, top 15 m above the pass floor) on the ring beside the slot's valley mouth, its lip over the giant's guard point; a **goat path** (`RANGE` polyline with falling point heights) from the valley floor to the ledge, ~50 m long, grade ≤ 0.35. Marks (the desc's `marks` block): `Pass guard`, `Pass out` (far end of the slot), `Ledge lip`, `Sinkhole` (20–30 m inside the valley from `Pass guard`, 6–10 m off the nest→pass line so luring is a choice). The terrain grid is 3.1 m (1600 m / 512), too coarse for a pit, so the **sinkhole is a sim object** placed from its mark (FL6), drawn by GDScript as a dark hollow with a rim. Checks: a walk-grid flood fill from the nest reaches beyond the ring **only** through the slot; nests still 60–90 m with FL1's rules and no fallback; Garfio's site stays inside the ring foot (≤ 175 m); the guard point (5 m tip) and the needle are visible from the nest eye through the notch.

**Why the giant cannot be bitten (rules, FL6).** Coloso, species row 8 (one of the four reserved rows), radius 3.2 m (3.8× the starter's 0.85 m), hp 1200, guard zone 40 m around `Pass guard`.
1. **Towering:** when the defender's radius is ≥ 3× the attacker's and it stands, the attacker's moves reach only its legs: damage × 0.1, no bleed, no stagger. Bite reach is 1.8 m from a mouth about 0.5 m up (starter hip 0.476 m); the giant's belly is ~2 m up. The rule is by size, not species, so the giant archetype (A166) and later giants use it. Spines and spit obey it too; boulders do not (their damage is mass, §5 rocks).
2. **It faces you:** face-off lock turn 4 rad/s × √(0.6/r) = 1.73 rad/s at r 3.2 (faceoff plan §2). A companion circling at 0.5 × run (3 m/s) at 5 m moves 0.6 rad/s around it, so in the open no one reaches its side.
3. **Swat:** front 120°, reach 4.5 m, wind-up 10 ticks (a readable engage move, ≥ 6 ticks, faceoff plan §2), 30 damage and a 4 m knockback. Its charge: roar wind-up 10 ticks, a committed straight lunge of 6 body radii (19 m), no turning, recovery 30 ticks.
4. **Height leash:** it never stands on ground more than 4 m above the pass floor (too heavy to climb), so the ledge and goat path are out of its reach. Inside the slot it chases at its own run speed (faster than your sprint); slipping past it is meant to fail.
5. **Trapped:** its centre entering a pit whose radius is ≥ 0.8 × its own (2.56 m) traps it for 150 ticks, then 30 ticks climbing out. Trapped: rule 1 is lifted (its back is at bite height), its facing is frozen (turn rate 0, exactly), the swat still covers its front 120°. Side bites land at ×1.25, back bites at ×1.5. Pits stay; it can be trapped again (no soft lock). A108 companions hold at the circle band (≥ 6 m) while it stands and go for its sides when it is trapped.

**Two ways into the pit.** *Provoke:* any hit, or coming within 10 m inside its front, starts its charge at where you stood at the end of the roar; stand behind a pit and it runs in. *Bait:* carried food (the FL4 reed flag; FL6 adds a fruit bush, 5 fruits, 30–40 m from the pass inside the valley) given to a pit (`GIFT` on the pit target) lies in it; a guarding giant within 40 m walks straight to it and falls in. The giant ignores bait and pits outside its guard zone.

**Two kinds of pit.** *Natural:* the sinkhole, radius 3.5 m, at its mark. *Dug:* four holes from the existing dig verb (20 ticks each on soft soil, `cp_stage_dig_ticks`) whose centres lie within 2.0 m of their centroid merge into a pit of radius 3.0 m (the 1.2 m "already dug" spacing still holds). At most 4 pits.

**Rocks from the ridge.** 8 loose boulders of 20 kg (the `CpLaunchIn` rock clamp) on the ledge lip; one more sheds every 200 ticks while fewer than 8 remain. The starter has no arms: an `ATTACK` order on a boulder pushes it off at 1.5 m/s, and it falls with `cp_launch_start` + `cp_launch_step` (8 sub-steps per tick, drag `cp_launch_drag_k`). From 15 m it lands after ~1.7 s at ~17 m/s; a landing within the giant's radius + the rock's radius hits for **KE / 15 J** (≈ 200; ×1.5 if trapped). Rocks pass friends (A121). With you on the ledge the fight ends (it cannot reach you) and the giant waits below the lip, pacing 3 m sideways every 3–5 s with a 2 s roar in between (its own RNG), so drops need timing. The landing point shows as a ring on the ground while you target a boulder (the A152 aim arc idea, same call: `cp_launch_fly`).

**After.** At hp 0: event, a giant carcass (food), +50 DNA (`CP_DNA_DOMINATE` × 2); the pass is open. Reaching `Pass out` fires "pass crossed" once and the "Further" quest (dig, wings, fire) is offered; exploration (plan/explore X2) takes over beyond the pass. The giant can be beaten before evolving (tested), only slower.

**Balance targets (FL6, 200 seeds, starting values):** you + 2 siblings + 1 grazer, pit route: down in 2 traps median, ≤ 3 traps on 90% of seeds; you alone, pit route: down within 10 traps on ≥ 50%; rocks only: down within 14 pushes on 90%; mean siblings lost in the giant fight ≤ 0.5; sprinting past the giant during a charge recovery is caught or swatted back on ≥ 95%.

## 6. Determinism and formats
- `CpStageNests` (FL2) lands the whole struct, now with kind **HOME** (members = siblings); its own `CpRng` (`seed ^ 0x4e455354`); hashed only once `used`.
- `CpStageGiant` (FL6, `core/src/stage_giant.c`): `used`, giant index, state (GUARD, ALERT, CHARGE, RECOVER, BAITED, TRAPPED, CLIMB, WAIT_BELOW, DOWN), timers, charge line, guard point, pits[4] {x, z, r, kind}, boulders[8] {state, CpLaunchBody}, shed timer, bait pit, fruit left, `crossed`, own `CpRng` (`seed ^ 0x4749414e`, "GIAN"). Combat creatures gain `low` and `turn_lock` (zero for everyone else). Hashed only once `used`.
- **Ids** (re-check STATUS.md "next free ids" at build time; the second of two branches to merge takes the next number above main):

| Brief | Snapshot | Events | Other |
|---|---|---|---|
| FL2 | **18** | **34 NEST**, 35 RAID and 36 BEAT reserved | `CP_PART_NEST` = 5, targets 3200+k |
| face-off 2/3 | **19** | 37 only if the ring needs one | `CP_STAGE_VERSION` 5, 6 |
| FL7 | none expected (HOME members live in FL2's struct) | reuses 32/33 | input `CP_STAGE_RECRUIT` appended after `CP_STAGE_QUEST`; `CP_PACK_LEFT_DISBAND` = 7; `CP_STAGE_ERR_PACK_FULL` |
| FL3 / FL4 | none | 35 / 36 | targets 3300 egg, 3301 reeds |
| FL6 | **next above main, expected 20** | **38 GIANT** (move: provoked, charge, baited, trapped, climbed out, swat hit, rock pushed, rock hit, rock missed, pit formed, down, pass crossed) | species row 8 (`CP_STAGE_SPECIES_DEFINED` 8 → 9), targets 3302 fruit bush, 3400+k pits, 3500+k boulders; no new input kind |

- `CP_STAGE_VERSION`: none of the FL briefs changes it (a world without nests, siblings or giant is bit-identical, tested in each); face-off moves it.
- Scenarios (`godot/scenarios/creature/*.cpstate`) are re-saved once per snapshot bump; list each.

## 7. The quest
`first.json` becomes **"First loop"**: (1) *Get your egg back* (`egg_back` or the scout killed), (2) *Make a friend* (a grazer in the pack), (3) *A second grazer* (two grazers in the pack: teaches disband), (4) *Break the raider nest* (`nest_broken`), (5) *Evolve with the spines* (`evolved`, `pua` owned), then FL6 adds (6) *The giant at the pass* (`giant_down`), (7) *Through the pass* (`pass_crossed`). Steps 2-3 and 4 complete in either order after 1; 6 may come before 5. "Further" (dig, wings, fire) is offered after 7.

## 8. The bot e2e (`first_loop_e2e.gd`, `make godot-first-loop-e2e`)
Real player verbs only (click-walk, keys, `ui._press`; no teleports, no debug ops; time scale only). Island `greybox` v1. Seeds **1, 7, 42**, each in two orders; the giant strategy rotates so each is played twice: seed 1 `friend_first`+`dug`, `nest_first`+`rocks`; seed 7 `friend_first`+`sinkhole`, `nest_first`+`dug`; seed 42 `friend_first`+`rocks`, `nest_first`+`sinkhole`. 6 runs, each replayed to the same hash. One line per run: `first_loop seed=7 order=friend_first giant=sinkhole sight=0 raid=… fight=… egg=… friend=… recruit=… nest=… evolve=… trap1=… rock1=… giant=… pass=… deaths=0 sibs_lost=0 gap=…` (ticks at 10 Hz). Fails outside the bands, lower bands too (the prologue must not be trivial):

| Step | Bot band (ticks) | Target |
|---|---|---|
| both nest markers and the giant in the notch on screen from the spawn camera | 0 | in view (A154) |
| first fight starts (you + 2 siblings) | 600–1200 | 1–2 min (A156) |
| first friend | 1800–3600 | ~5 min (A156) |
| second grazer recruited (after a disband) | 3000–4800 | 5–8 min |
| raider nest broken | ≤ 6600 | — |
| first evolution | 5400–7200 | 10–12 min (A156) |
| first trap or first rock hit | 6600–9000 | — |
| giant down | 9000–11400 | 15–19 min (A167) |
| pass crossed | 9300–12000 | ~20 min (A167) |
| giant phase (evolution → giant down) | 3000–4800 | 5–8 min (A167) |
| longest gap with no progress event or nearby stimulus | ≤ 900 | `max_gap_s` 90 s (exploration plan) |
| deaths before evolution / before the pass | ≤ 1 / ≤ 2 | — |

Each brief turns on its rows: FL1 sight (built); FL7 sibling fight; FL2 nest; FL3 raid, egg, first fight band; FL4 friend and recruit; FL5 evolve, both orders; FL6a giant-in-notch sight (marker only); FL6 trap, rock, giant, pass and the giant phase.

## 9. Order, builders, what changed
**Order:** FL1 (built, being committed) → **FL6a** (island v1, no critical C; may run beside FL2) → FL2 → **FL7** → FL3 → FL4 → FL5 → **FL6**. FL5 Part A (bottom bar) may start beside FL3. FL6 prefers face-off-2 merged (lock turn, committed lunge); if not, it builds the giant's charge as a stage behaviour with the same numbers and face-off adopts it. Critical C (FL2, FL7, FL3, FL4, FL6) by Sonnet 5.5 or Codex sol; FL6a and FL5 by Sonnet 5.5 or Codex. One worktree each under `/home/diego/Desarrollo/cpore-wt/first-loop-N`, from main; at most 3 at once; FL2 → FL7 → FL3 → FL4 one after the other (shared `stage_world.c` hooks).

**What A167 changed in the briefs:** FL1 none (its follow-ups go to FL6a: valley shaping; and FL4: run-only grazer flee). FL2: HOME kind in the struct, defender fight with siblings. FL3: balance table for you + 2 siblings; telegraph via face-off-3 when merged. FL4: slots full → bonded and waiting; run-only flee; second friend via recruit. FL5: quest steps 3, 6, 7; e2e rows and giant rotation; Star massif port covers the first loop only (Q3). New: FL7 (siblings, recruit, disband), FL6a (valley), FL6 (giant).

## 10. Owner questions (the plan proceeds on the bold defaults)
A159 answered the three earlier ones (spines; egg held; grazers to 70%).
1. **Siblings at hatch: two follow you in slots 1-2 from the start, the third keeps the nest; a second grazer needs a disband.** Or: none follow until you call them (the first raid could then be fought alone).
2. **The giant dies (A166 "kill a giant"): carcass, +50 DNA, no new part.** Or: it also drops a part (heavy hide, the counter to the armoured archetype).
3. **The valley and the giant ship on the grey box, then on the hand-made home continent (A163); Star massif runs the first loop without the giant.** A closed ring and a pass would move Star massif's ranges, which A101/A158 forbid. Or: cut a valley into Star massif anyway.
