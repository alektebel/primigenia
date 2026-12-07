# Design audit: core loop, meta loop, flow, emergence, systemic design (2026-12-07)

Asked by the owner. "Main" is `claude/v0.1-restore`. "Branch" means built but not merged (waiting for the owner's try). "Plan" means designed on paper only.

## Summary
| Concept | Designed | Built (main) | Built (branch) | Validated by play | Verdict |
|---|---|---|---|---|---|
| Core loop | strong | partial | most of it | **no** | The pieces exist, but there is **no juice** and no owner fun test yet. Biggest risk. |
| Meta loop | strong | thin | prologue only | no | Thoroughly designed; the growth system is not in the game. |
| Flow | good | tools only | tools only | no | We can measure difficulty, but nothing is tuned to it yet. |
| Emergence | partial | very little | a little | no | Almost everything today is scripted or individual. |
| Systemic design | good on paper | almost none | none | no | Statuses, weaknesses, exposure, fire and wind are all plans. |

## 1. Core loop: meet → read → choose (fight / befriend / observe / avoid) → reward → use
**Designed:** growth-loop §1 (A205), equal pay for kill and befriend (A206), info card (A202), song duel (A192, A209, A210), combat roles (combat-roles.md).

**Built on main:**
- Fights: face-off rules, lock-on, sideways and back steps, wind-ups and dodges, speeds 2/6/9 m/s.
- Owner fixes: attacks land on returning creatures, bodies never overlap, fleeing foes catchable, spit is a visible 18 m projectile.
- The info card (read).
- Pack slots, recruiting and sending home, own-species recruiting.
- The loop lab arenas and the matrix, the attack gallery and the combat grid.
- The gallop.

**Built on branches:**
- `game/song-world`: the open-world song duel. On main the island still befriends with the old 1-4 beat UI.
- `sim/first-loop-3`: CR-1 multi-fighter and the raid.
- `sim/first-loop-5`: the quest bar.

**Missing:**
- **Juice: no hit-stop, screen shake or impact sound** (A211 queued). Hits can still read as pushes.
- **The reward step:** parts must be grown with DNA (A212), but GL-2 is not built; today evolve still treats every part change as an evolution.
- Most attack animations: 50 of 73 actions are missing (action-anims plan).
- Death ragdoll (A211 queued).

**Evidence:** matrix pre-pass: 22 of 26 fights land outside their intended tier (untuned). Combat grid: 96 weakness contradictions, because damage types are not in the core.

**Risk:** if the 30-second fight or befriend does not feel good, nothing else saves it, and **the owner has not played the current core loop end to end**.

**Next:**
1. The owner plays the prologue build and the song duel.
2. Merge them.
3. Juice pass plus death ragdoll (A211).
4. Social animations through the action lab.

## 2. Meta loop: growth S1-S6, parts, evolution, nests, pack, journal, ending
**Designed:**
- growth-loop: six stages, lifetime-DNA stage-up, free swaps (A205);
- build limits: Germline + Lineage (A212);
- atlas rev 2, species-first (A201, A204): Awakening, 10 song families, the crater ending (A208);
- content bible: variants, story beats; social organs (A210);
- herd-stage hand-over (A208).

**Built on main:**
- DNA, the old evolve and nest editor;
- the lineage ledger, plus species keys on `sim/species-id`;
- the info card, with facts learned on the GDScript side only;
- the pack (3 siblings, slots).

**Built on branches:** the prologue FL2-FL5 (FL2 to FL7 on main; FL3 and FL5 on branches).

**Missing:**
- GL-2, the growth system: stages, the budget, growing parts, lineage traits;
- FL6, the giant at the pass;
- the journal with facts in C (AT-3 part 2) and Awakening;
- species calls and motifs (AT-4);
- world phrases;
- nests as bases;
- the first biome past the pass;
- per-seed species variety and its checker;
- New Game+ (not decided).

**Evidence:** the GL-0 paper curve passes 77/77 and build-limits 9/9 on paper; FL5's six routes 423/0 (pacing to the first evolution only).

**Risk:** without GL-2 the loop past ~10 min has nothing to chase; the alpha prologue ends at the first evolution.

**Next:** FL6, then GL-2 (Germline + Lineage), then AT-3 part 2 (the journal), then AT-4 (calls and motifs).

## 3. Flow: challenge matched to skill
**Designed:**
- difficulty tiers (A194: easy, fair, hard-techy, must-flee; the encounter mix by stage, with the late game easy again);
- the skill-gap metric (skilled bot minus masher ≥ 40 points);
- the reward schedule ("nothing new for over 10 min" is a failure);
- song-duel timing windows, an assist setting, and simplification when a lane is missing (A210);
- face-off rules: at most 2 wind-ups at once (A203).

**Built:**
- the matrix pre-pass checks the tier of every scenario;
- one-question-at-a-time labels for the owner;
- the GL-0 checker for reward gaps;
- FL5's pacing bands asserted in the e2e;
- the combat grid.

**Missing:**
- **tuning**: 22 of 26 fights are off-tier;
- **no owner labels yet** (`labels.json` is empty);
- no adaptive difficulty (not planned, and not needed if the tiers hold);
- no measured skill gap for most fights;
- the duel's difficulty curve per family (traits A209) is only on paper.

**Risk:** fights are either trivial or walls until they are tuned. The tools are ready; the data (the owner's play) is missing.

**Next:** the owner labels 10-15 matrix scenarios, then a tuning pass toward the tiers, then the skill-gap check on the prologue fights.

## 4. Emergence: behaviour nobody scripted, from simple rules
**Exists today:**
- creatures roam, flee, engage and return home;
- the pack joins fights with a delay;
- bodies push apart;
- fleeing creatures tire;
- creator bodies get procedural movement, so any body moves plausibly, a small emergent source.

**On branches:** CR-1 lets several foes and allies interact, so group fights can play out differently each time.

**Designed, not built:**
- the living ecosystem near the player (A198: predators hunt prey, scavengers come to carcasses, the player steals kills, lures predators onto enemies);
- automatic pack roles (A185);
- wild species evolving later;
- Tejedora webs catching anyone;
- Globo lifting creatures.

**Missing:** creature-vs-creature hunts in the world. The only planned one in the alpha is a **staged** valley hunt.

**Risk:** without the ecosystem the island is a set of separate encounters, not a world that surprises the player. That is the weakest of the five today.

**Next:** after the core loop is fun, A198 level 1 in the valley: real predator-prey behaviour from the food web, not only the staged hunt.

## 5. Systemic design: rules that interact
**Designed on paper:**
- statuses and combos (CR-4, CR-5: oil + fire, acid strips armour, web pin + thrower, water puts out fire);
- damage types and weaknesses (A203: ×1.5 / ×2 / ×0.5; Aceitera burns);
- one exposure meter for heat, cold, thirst, UV and gale (A195);
- song phrases with world effects (*Drum* lures the worm, *Hail* calls Globo);
- the organ web (organs open places and counter other apexes);
- multi-lane duel traits.

**Built:**
- the food web and spawn weights (data);
- the combat grid that will verify weaknesses;
- day and night;
- wind visuals only (paused painted-2 has gust fronts).

**Missing:** everything interactive. There are no statuses in the core, no fire that spreads, no wind that carries fire, smell or sound, and no world reaction to song.

**Risk:** the atlas's promise (come back with the right organ; combine things) depends on this layer, and it is ~0 % built.

**Next, one small systemic slice first:**
- CR-4 damage types plus three statuses: burning, oiled, soaked;
- fire spreads to dry grass along the wind and is put out by water.

It is cheap to test in the arena and is the seed of both systemic play and emergence.

## Recommended order (from this audit)
1. **Validate the core loop:** the owner plays the prologue build and the song duel; merge.
2. **Make it feel good:** the juice pass, the death ragdoll and the social animations (A211).
3. **Tune flow:** owner labels in the matrix, then a tuning pass to the tiers.
4. **Give it a meta loop:** FL6, then GL-2 (Germline + Lineage), then the journal and calls.
5. **Seed systems and emergence:**
   - CR-4 statuses with fire, wind and water (a small slice);
   - A198 ecosystem level 1 in the valley.
