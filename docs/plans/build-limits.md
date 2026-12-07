# Build limits: five economies for what a creature can be (Fable 5.2, 2026-12-07)

Status: **plan, 2026-12-07. Nothing here is approved to build.** Fable 5.2 designer, no game code. It adds one data file and one paper tool beside the GL-0 curve.
Pillars: **6** (your body, your rules), **1** (befriend or kill, both fun), **7** (real biology).
Tracker test it advances: **GL-0** (growth-loop §5.1), and the two danger signs of growth-loop §5.4, "the budget never pinches" and "the budget pinches too hard". Proposed new tests are in §5.4.

Files:
- `docs/plans/build-limits.json`: the variants, the paper part table, the two paths' libraries and wish orders. Every number in it is [S].
- `tools/growth/limits.py` and `test_limits.py`: the paper bot. Run `python3 tools/growth/limits.py`.
- `docs/evidence/growth/build-limits.md`: the full result, every rule and every body per stage.

How to read numbers: **[A..]** owner decision in `docs/DESIGN.md`; **[code]** read from this branch; **[S]** a starting value, checked by a test in §5.4; **[paper]** a result of the tool above.

## 0. Summary
1. **The finding "DNA never limits a build" was half right.** It is true of the GL-0 curve, which spends 135 DNA and never buys a level. It is not true of the code: a level costs price × 2^level [code `stage_parts.c:165`], so one 16-DNA organ costs 480 DNA to take to level 5. With the code's own prices and A205's budget, the paper bot ends with 54 to 126 DNA unspent and a mean organ level of 3.4 to 3.7 out of 5 [paper, V0b]. The DNA sink already exists. It is not in the plan, the nest screen does not explain it, and social organs have no levels yet.
2. **The five approaches differ in what the scarce thing is:** DNA itself (Germline), food (Appetite), room on the body (Body plan), generations (Lineage), and weight (Weight).
3. **On paper, two pass all nine rules** (Germline and Lineage), **two fail one** (Appetite and Body plan, both on fight-or-befriend parity), **and one fails three** (Weight: a singer's organs weigh nothing, so nothing limits a befriender).
4. **Reuse splits them the same way.** Germline and Lineage are data and rules on top of built C code. Appetite and Weight each need a new simulation system in the C core. Body plan replaces the budget and changes the creator's free placement.
5. **Recommendation: Germline with one rule from Lineage.** DNA grows a part into the lineage for good and deepens it; the budget still caps one outing; at each evolution one organ you used becomes a **fixed trait** that defines the lineage. On paper: 9 of 9 rules, 49 DNA unspent on each path, stage times unchanged [paper, VR].
6. **Three questions for the owner** are in §6: whether any choice should be permanent, whether a found part is free or must be grown with DNA, and whether a fighter may fix its voice.

## 1. The problem, with numbers
| Fact | Value | Source |
|---|---|---|
| Lifetime DNA on each path | 1,349 | GL-0, A206 |
| DNA the curve spends | 135 (10 %) | GL-0 ledger |
| Price of the 20 parts a path finds after the prologue | 322 to 335 DNA (25 % of income) | [code] catalogue prices, on this test's part table |
| Price of one 16-DNA organ from level 1 to 5 | 32 + 64 + 128 + 256 = 480 | [code] price × 2^level |
| Budget by stage | 4, 6, 8, 10, 12, 14 points | A205 |
| Share of the library a body wears | 42 % at S3, 29 % at S6 | [paper, V0] |
| Swap cost | none, at any nest | A205 |

What this means:
- **Under the plan as written, DNA is a score.** It opens the next stage and buys nothing you notice.
- **Under the code as written, DNA is a level shop** with a steep last step. Nobody designed that as the limit. It works by accident, and only for stats: the combat profile adds stat × level and caps each stat at 5 [code `stage_genome.c` `STAT`].
- **Nothing lasts.** Parts swap for free, so a creature has no identity beyond its current outing. Social-organs §9 Q4 asked whether that is enough.
- **The budget pinch is sound.** It was checked in social-organs §5.4 and holds here: every approach that keeps it passes the pinch rule.

So the question is not "add a limit". It is: **which scarce thing should the player feel, and what should DNA buy?**

## 2. How the approaches are judged
### 2.1 The paper test
`limits.py` takes income, thresholds and stage times from the GL-0 curve (77 of 77 checks pass; no approach changes a DNA source). It then plays one fixed bot per path through each variant. At every stage entry, every stage midpoint and the end, the bot:
1. builds its body from a fixed wish order under the variant's limit;
2. pays for the parts if the variant charges for them;
3. buys the variant's own capacity (a gut, a seat, muscle) when a wished part did not fit;
4. buys levels for its own organs, cheapest first, up to the stage's level cap.

The fighter also builds a **voice outing**: the same body with a voice organ first (A210).

Nine rules, the same for every variant [S]:

| Rule | Passes when |
|---|---|
| Stage times | each stage-up within ±15 % of 11 / 65 / 150 / 240 / 345 min |
| Stage parity | the two paths within 10 % of each other |
| DNA not dead | 15 % or less of lifetime DNA unspent at the end |
| DNA is a choice | mean level of the path's own organs at the end between 2.5 and 4.5 of 5 |
| Spend parity | the two paths spend within 15 % of each other |
| No unwearable find | no part of the bot's body waits on DNA at a stage entry |
| 5-note voice (A210) | the fighter's voice outing has a voice organ at S3 to S6 and keeps 50 % or more of its weapon points |
| Pinch | the body wears 25 to 70 % of the library's points at S3 to S6 |
| Path parity | fighter weapon points and befriender social points within 25 % at S3 to S6 |

Limits: one wish order per path; authored regions, masses and upkeeps; no fights or duels simulated. The test shows whether a limit binds and whether it binds both paths alike. It does not show fun.

### 2.2 Reuse (owner, 2026-12-07: "we should want to reuse work if possible")
Each approach is scored on seven existing systems: **as is**, **data or rules added on top**, or **rebuilt**.

| System | State today |
|---|---|
| DNA economy and Evolve in C | built: `dna_total`, `dna_balance`, buy, level, `cp_stage_edit` |
| Nest editor and creator, catalogue, recipes | built: 50 parts with prices, free placement on the spine, recipes from clues |
| Complexity budget | planned (GL-2), not built; social-organs §5 is written in its points |
| Lineage ledger | built: `lineage.c`, cousins, eggs; carries traits to later stages (A3) |
| Pack and roles | pack of 3 built; roles and capacity planned (pack-roles) |
| Combat profiles | built: hp, stamina, speed, five stats capped at 5, moves from parts |
| Social organs data | merged: `lore/social/organs.json`, 42 organs with points, prices and lanes |

Reuse counts double in §4: once as its own column and once inside cost.

## 3. The five approaches

### 3.1 Germline: DNA grows parts for good; the budget caps the outing
**The fantasy.** A part you find is a sketch in the journal. Spending DNA grows it into your lineage, and spending more makes it deeper. You cannot grow everything, so two players who met the same species end with different lineages. Before each outing you still choose what to wear.

**The rules.**
1. A found part is **discovered**; you wear it only after you **grow** it with DNA. The code already separates `discovered` from `owned` [code].
2. Growing costs by size [S]: 15 DNA for a 1-point part, 30 for 2 points, 50 for 3. The starters and the three prologue parts are free, so the first wear at 5:30 never waits on DNA.
3. **Deepening** a part costs price × the next level [S]: 2×, 3×, 4×, 5×. A 30-DNA organ costs 420 to take to level 5, and its last step costs 150. The code's ladder is 2×, 4×, 8×, 16×.
4. The level cap equals the body stage, up to 5 (growth-loop §2.4).
5. The budget (4 to 14 points) and free swaps at nests stay as A205.
6. Social organs deepen the same way: level 3 on a primary organ gives +1 lane power (social-organs §1.2, already accepted).

**What DNA does.** It is the only way to own a part and the only way to deepen one. Growing all 20 parts a path finds costs 605 to 635 DNA, about 46 % of income; taking the organs of one S6 body to level 5 costs 1.8 to 2.0 times the income. You choose between a wide lineage and a deep one. Paper: buying depth first ends at mean level 3.5 with 13 parts grown; buying breadth first ends at 2.8 with all 27.

**Fight and befriend; the voice.** Both paths earn the same DNA (A206) and pay the same prices, so spending differs by 1 % [paper]. A fighter's voice outing costs it one grown voice organ (30 DNA) and keeps 60 to 82 % of its weapon points. A210 holds as written.

**Creator and biology.** Free design is untouched: placement, shape and paint stay free. Biology: tissue is paid for once in development and kept by selection; "deeper" is the size and quality of an organ, which real lineages trade against having more kinds of organ.

**Risks.**
- Grind: DNA now has value, so repeat kills for DNA pay. Growth-loop §5.4's fix applies (half DNA after 5 kills of a species).
- Dominant build: put every level into one weapon. The stat cap of 5 and the stage level cap limit it.
- New player: one new idea, "grow it before you wear it". The first three parts are free, so it appears at about minute 25.
- Regret: a grown part is never lost, so a bad purchase costs DNA, not the creature.

**Reuse.** As is: nest editor, creator, catalogue, recipes, budget, ledger, pack, combat profiles, social data. Data or rules: the price table and one line of the level formula in `stage_parts.c`. Rebuilt: nothing.

**Cost.** About **1.5 agent-days on top of GL-2 and GL-3**, which are already next in STATUS: the price table and ladder inside GL-2, the "discovered, grown, level" states inside GL-3's nest screen.

**Paper test [V1].** 9 of 9 rules. Unspent 44 (fighter) and 59 (befriender). Stage-ups 10 / 64 / 150 / 240 / 337 min on both paths. For reference, the code's own prices and ladder [V0b] also pass 9 of 9, with 54 and 126 unspent; there breadth is nearly free (mean level 3.5 against 3.7), so only depth is a choice, and the last level's price leaves the befriender unable to use 126 DNA.

### 3.2 Appetite: every organ eats
**The fantasy.** A rich body is a hungry body. You can wear anything you own, and the more you wear, the sooner you must eat. A lean scout ranges far; a creature with horns, a venom gland and a full voice stays near food.

**The rules.**
1. No points budget. Each worn organ adds **upkeep** to the resting burn [S]: about 4 % for dead tissue (plates, horn), 12 to 20 % for glands, voice and sense organs, 22 to 30 % for arms and wings (diet-energy §3.2 has the first rows).
2. The stomach holds 100 points plus 15 per stage [S]. A starter body burns 5 points a minute (one game day per 20 min, diet-energy §3.4).
3. **The leash:** the bot wears a body only if 70 % of a full stomach lasts 13.5 minutes or more [S]. The player may overdress and eat more often.
4. A fighter's kills feed it (85 % of its burn [S]). A befriender grazes at 25 points a minute [S], and each packmate brings food (8 % of its burn per packmate [S]).
5. DNA buys a **gut**: each of 5 levels cuts burn by 6 % [S], for 40 × 2^level DNA. Parts and levels cost as in the code.
6. Legendary organs keep A87's +50 to 100 %.

**What DNA does.** It buys the gut, which is carrying capacity: three gut levels let the S6 fighter wear 24 points instead of about 17. It also buys parts and levels.

**Fight and befriend; the voice.** This is its weak point. Weapons are mostly dead tissue and voices are live tissue, so the fighter wears more: 21 weapon points against 16 social points at S6, a 31 % gap [paper]. Kills also feed the fighter while it plays, and the befriender must stop to graze: stage-ups slip to 65 / 155 / 250 / 353 min for the befriender against 64 / 151 / 242 / 341 for the fighter. The voice rule is easy here, because a 12 % voice organ fits beside the weapons without a swap.

**Creator and biology.** The creator stays free, and the meter punishes excess instead of forbidding it. It has the best real basis of the five: Kleiber's law and the expensive-tissue trade-off are textbook, and the journal could teach them.

**Risks.**
- Grind of a new kind: eating becomes a chore every outing.
- Dominant build: armour and horns are nearly free to carry, so the heavy fighter wins unless Weight is added too.
- New player: a hunger meter in the first hour, which diet-energy §3.5 itself delays to after minute 20.
- Balance: the 31 % gap depends on authored upkeeps; closing it means pricing songs per use (2 % energy per phrase, growth-loop §2.4) and keeping the organs cheap, which weakens the limit.

**Reuse.** As is: lineage ledger. Data or rules: DNA economy (the gut sink), nest editor (an upkeep bar where the points bar would be), pack (members bring and need food), combat profiles (starving modifiers), social data (an upkeep per organ). Rebuilt: the budget, and social-organs §5's build tables with it. **New system:** the food meter and metabolism in the C core (diet-energy, unbuilt), with a snapshot bump.

**Cost.** About **12 agent-days**: metabolism in C 5, pack feeding 2, nest screen and HUD 2, data for 92 parts and organs 1, rebalance and bots 2. Critical C.

**Paper test [V2].** 8 of 9 rules; fails path parity. Unspent 15 and 45. Stage-ups: fighter 10 / 64 / 151 / 242 / 341, befriender 10 / 65 / 155 / 250 / 353 (worst gap 3.6 %).

### 3.3 Body plan: seats on the body, not points
**The fantasy.** A body has places: a mouth, a crown, a throat, a back, limbs, a tail. Each place holds one organ. A horn or a crest goes on the crown, not both. You read a creature's nature from what sits where, and you read your own choices the same way.

**The rules.**
1. Nine regions: mouth, senses, crown, throat, back, hide, legs, arms, tail. They map onto the catalogue's nine categories [code `parts.json`] with small changes.
2. **Seats open by stage** [S]: S1 mouth 1, senses 1, legs 2; S2 back 1; S3 crown 1; S4 throat 1 and a second sense; S5 arms 1 and tail 1; S6 hide 1 and a second back seat.
3. A seat holds one functional organ of its region, whatever its size. Cosmetic copies are free.
4. **The hard choices are the shared seats:** bite or singing mouth; horn or crest on the crown; spit gland or voice sac in the throat; grasping arms or wings (a real forelimb is one or the other, A29).
5. DNA buys **an extra seat** in any region: 60, 120, 240, 480, 960 DNA [S], five at most. Parts and levels cost as in the code.

**What DNA does.** It grows the anatomy: a second crown seat is a creature with horns and a crest. The first two seats are cheap; the third costs a stage's income.

**Fight and befriend; the voice.** The fighter's voice costs it the crown horn at S3 and the spit gland from S4; it keeps 78 to 100 % of its weapon points [paper]. But parity now depends on how many regions each path's organs occupy. In the first table, social organs spread over more regions than weapons, and the befriender wears 20 social points against the fighter's 15 at S6, a 33 % gap [paper]. A new table can fix that, and every new organ can break it again.

**Creator and biology.** Biology fits well: body plans are real, and homologous sites carry one structure. The cost falls on pillar 6. "Your body, your rules" becomes "your body, the plan's seats": three heads, a row of ten spines or horns on the tail become cosmetic or forbidden. This is the one approach that takes freedom from the creator.

**Risks.**
- Clarity is its strength: the simplest of the five to explain and to draw.
- Dominant build: one best organ per seat, so bodies converge unless organs in a seat really differ.
- Dead finds: a second crown organ is useless until you pay 60 DNA or more.
- Balance moves into a region table that has to be kept even by hand.

**Reuse.** As is: lineage ledger, pack, combat profiles. Data or rules: DNA economy (the seat purchase), social data (a region per organ). Rebuilt: the budget (replaced, with social-organs §5's tables), and the creator's free placement, which needs region rules in `stage_genome.c` and a seat display in the editor.

**Cost.** About **7 agent-days**: genome rules in C 2, creator and nest screen 3, data and checker 1, social-organs tables redone 1.

**Paper test [V3].** 8 of 9 rules; fails path parity. Unspent 90 and 33. Stage-ups unchanged, 10 / 64 / 150 / 240 / 337 on both paths.

### 3.4 Lineage: each generation fixes a trait
**The fantasy.** You are a lineage, not one animal. At every evolution you lay a clutch, and the organ you leaned on most becomes part of what your kind is. By the last stage a stranger could tell your history from your body: the spines from the valley, the horn from the desert, the spit from the canyon.

**The rules.**
1. Budget, free swaps, prices and levels stay as A205 and the code.
2. **At each Evolve the clutch offers fixed traits**: three eggs, each proposing one organ you wore this stage, ranked by use. The code already counts hits, wins and kills per part [code `stage_parts.c`]; the social lanes add phrases answered. One offer always comes from the other path.
3. You choose the egg you become. The others hatch as your siblings (three follow, A211).
4. A **fixed trait** is always worn, costs 1 point less, deepens at half price and reaches the level cap one stage early [S]. It is written to the lineage ledger (A3).
5. DNA buys selection: a new clutch for 15 × stage, a second fixed trait for 60 × stage [S].
6. The first evolution, at minute 10, fixes nothing: the hatchling has worn only its starters. The other four give four fixed traits on the main path.

**What DNA does.** It buys parts and levels as in the code, and it buys control over inheritance. On paper the bot never affords the second trait, because levels take the DNA first: fixing more traits and deepening are in real competition.

**Fight and befriend; the voice.** The offers follow use, so each path fixes its own organs and the gap is 11 % at worst [paper]. The fighter has two ways to sing. By swap, as A210 says, keeping 67 to 87 % of its weapons. Or by fixing its voice at S3: then it never swaps again and every outing has 5 notes, but it carries one weapon point less than the befriender carries social points, a 50 % gap at S3 [paper, V4v fails path parity].

**Creator and biology.** Shape, placement and paint stay free; only the presence of four organs is locked. Biology: this is genetic assimilation (the Baldwin effect): a trait that every generation uses becomes cheap and built in. The clutch is the "offspring vary, you select" of real selection, kept to one decision per stage.

**Risks.**
- Regret: a fixed trait is the only permanent choice in the game. It needs a way back at a price, or it will be resented.
- The body grows: with four traits the S6 body wears 18 points, not 14 [paper]. Either accept it as the reward or lower the last budget step.
- Dominant build: fix the four best weapons. The offers come from use, not from a menu, which limits it.
- New player: nothing changes until the second evolution, at about minute 64.

**Reuse.** As is: pack (siblings hatch, built), combat profiles, social data. Data or rules: DNA economy (two fees and the Evolve hook), nest screen (the clutch pick on Evolve), budget (the discount), lineage ledger (it stores the fixed traits, which is what it was made for). Rebuilt: nothing. One snapshot bump.

**Cost.** About **5 agent-days**: fixed-trait state and rules in C 2, the clutch screen 2, tests and bot 1. Critical C, small.

**Paper test [V4].** 9 of 9 rules. Unspent 58 and 5. Stage-ups unchanged on both paths.

### 3.5 Weight: the body is the budget
**The fantasy.** No numbers to spend. You bolt on a crown of horns and the creature turns like a cart; you strip to a throat sac and long legs and it flies over the dunes. The limit is what you feel in the controls.

**The rules.**
1. No points budget. Each part has a **mass**, as a share of body mass [S]: a voice organ 0.3 to 2 %, a horn 4 %, a horn crown 7 %, a plate 6 %, heavy hide 12 %, arms 6 to 7 %.
2. The body carries 6 % for free [S]. Each point over that costs 2 % of acceleration and turning, 2.5 % of stamina and 1.2 % of travel pace [S]; top speed is untouched (G78).
3. The bot stops adding parts at 6 points over. The player may go further; past 25 over, no gallop [S].
4. DNA buys **muscle**: each step carries 3 % more, for 25, 40, 55... DNA, two steps per stage at most [S]. Parts and levels cost as in the code.
5. Gliding needs a load near the free load; swimming does not care.

**What DNA does.** It buys strength, and strength is capacity. On paper the fighter spends on 8 muscle steps and has little left for levels (mean level 2.4).

**Fight and befriend; the voice.** It fails here. A weapon is heavy and a voice is light: the S6 befriender wears 36 of the 47 points it owns (77 %) and reaches 29 social points against the fighter's 17 [paper]. Nothing limits a befriender, and the whole limit lands on the fighter. The voice rule is trivial for the same reason: a crest weighs 1 %.

**Creator and biology.** It is the purest form of pillar 6: the creator has no cap at all, and the body answers. The basis is real (allometry, Froude, wing loading), and diet-energy §2 already has formulas. But social organs have real costs that are not weight (energy, exposure to predators), so weight alone misses half the game.

**Risks.**
- Unreadable: the player feels "slower" but cannot see which part did it without a new readout.
- Dominant build: the light singer with every organ. To fix it, social organs need a second cost, which is Appetite.
- Every combat number moves: speed, stamina and turning come from mass, so the fight matrix and A194's tiers are re-measured.
- Motion: A32's gait work is tuned on bodies whose speed does not depend on load.

**Reuse.** As is: lineage ledger, pack. Data or rules: DNA economy (the muscle sink), creator (a mass readout), social data (a mass per organ). Rebuilt: the budget, and the combat profiles' speed and stamina with the fight matrix baseline. **New system:** a deterministic mass model in the C core (today's estimate lives in visual-only GDScript, `loco_morphology.gd`).

**Cost.** About **14 agent-days**: mass model in C 4, profile derivation and fight matrix 4, creator readout 2, data 1, motion and flight checks 3. Critical C, wide.

**Paper test [V5].** 6 of 9 rules; fails "DNA is a choice" (mean level 2.4 and 2.1), pinch (befriender 74 to 79 %) and path parity (71 % gap). Unspent 47 and 18. Stage-ups 10 / 64 / 151 / 242 / 340 on both paths.

### 3.6 Left out as an approach: organ sets with diminishing returns
It is a rule layer, not an economy, and it already exists in two places: each combat stat caps at 5 however many parts feed it [code], and lane power is a count of worn organs with a secondary organ capped at 1 (social-organs §1.2). Pack synergies are planned the same way (pack-roles §5). It fits on top of any of the five and needs no decision here.

## 4. Comparison
Scores 1 (poor) to 5 (good); cost in agent-days, lower is better. "Reuse" counts the seven systems of §2.2: as is / data or rules / rebuilt.

| | Fun | Clarity | Depth | Biology | Reuse | Cost | Paper result |
|---|---|---|---|---|---|---|---|
| **Germline** | 3: steady, familiar | 5: one idea | 3: wide or deep | 3 | **5**: 6 / 1 / 0 | **1.5** on GL-2 | **9 of 9**; unspent 44 / 59 |
| **Appetite** | 3: tense, can be a chore | 3: a meter and a leash | 4 | **5** | 2: 1 / 5 / 1, and a new C system | 12 | 8 of 9; fighter favoured 31 %; befriender 3.6 % slower |
| **Body plan** | 4: sharp choices | **5**: you see it | 3: converges | 4 | 2: 3 / 2 / 2 | 7 | 8 of 9; befriender favoured 33 %; unspent 90 / 33 |
| **Lineage** | **5**: identity, a story | 4: nothing new until minute 64 | 4 | 4 | 4: 3 / 4 / 0 | 5 | **9 of 9**; unspent 58 / 5 |
| **Weight** | 4: felt in the hands | 2: hard to read | 4 | 4 | 1: 2 / 3 / 2, and a new C system | 14 | 6 of 9; no limit on befrienders |
| *As merged (A205)* | | | | | | 0 | 7 of 9; unspent 1,214 / 1,214 |
| *As coded, with levels* | | | | | | 0 | 9 of 9; unspent 54 / 126 |
| ***Recommended hybrid*** | 4 | 4 | 4 | 4 | 4: 3 / 4 / 0 | 6.5 on GL-2 | **9 of 9**; unspent 49 / 49 |

Stage-ups are 10 / 64 / 150 / 240 / 337 min on both paths everywhere except Appetite and Weight (§3.2, §3.5).

## 5. Recommendation: Germline, with Lineage's fixed trait
### 5.1 What it is
1. **Grow, deepen, wear.** A found part is discovered; DNA grows it (15 / 25 / 40 by size [S]) and deepens it (price × next level [S]); the budget caps the outing; swaps stay free (A205).
2. **One fixed trait per evolution**, chosen from a clutch of three offers drawn from what you used, one always from the other path. A fixed trait is always worn, costs 1 point less, deepens at half price and is written to the ledger.
3. **DNA never goes dead:** growing all a path finds costs 38 to 39 % of income and deepening one S6 body costs more than the rest, so the bot ends with 49 of 1,349 unspent.
4. **Nothing else changes.** Stage-up by lifetime DNA (A205), DNA rewards (A206), the voice outing (A210), legendary upkeep (A87) and the stat cap all stay.

### 5.2 Why this one
- **It answers both halves of the problem.** Germline makes DNA a choice every few minutes; the fixed trait makes one choice per stage last. Neither does both alone: Germline has no identity, and Lineage alone keeps the code's steep last level and its nearly free breadth.
- **It is the most reuse for the result.** No system is rebuilt. It uses the `discovered` and `owned` split, the level shop, the per-part use counters and the lineage ledger, all built. The owner's reuse rule decides between this and Body plan, which scores as well on fun and clarity but replaces the budget and narrows the creator.
- **It keeps both paths equal by construction.** Same income, same prices, offers that follow use: the worst gap on paper is 11 %. Appetite, Body plan and Weight each tilt one way, because they price the kind of tissue, and weapons and voices are different tissue.
- **It keeps the other three open.** Appetite's leash, Body plan's shared seats and Weight's load can each be added later as one rule on top (the one-mouth rule is already there; A87 already has upkeep). The reverse is not true.

What it gives up: the felt physics of Weight and the hunger tension of Appetite. Both remain in the plans (diet-energy, G78) for a later decision.

### 5.3 Known soft spots [paper]
- **The body grows to 18 worn points at S6**, 4 over A205's 14, because fixed traits cost less. Proposed: accept it; it is the visible reward. Alternative: the last two budget steps are +1.
- **A fee of 15 × stage for a new clutch made one found part wait a nest visit**; at 10 × stage none waits. The margin is thin and goes to the bot test.
- **A fighter who fixes its voice** carries one weapon point less for life (§3.4). That is question 3.
- **Levels must mean something on both paths.** Combat levels do today. Social levels need SO-B (lane power at level 3), or the befriender's DNA buys nothing.

### 5.4 Steps and tests (no brief is written here)
Nothing launches from this plan. Ids come from `docs/STATUS.md` at launch (today: events 40, snapshots 24).

| Step | What | Depends on | Critical C? |
|---|---|---|---|
| BL-A | growth prices and the linear ladder as data in GL-2's DNA table | GL-2 | yes, inside GL-2 |
| BL-B | nest screen states: discovered, grown, level, with the price on each | GL-3 | no |
| BL-C | fixed traits: state, rules, the ledger entry, one snapshot | GL-2, BL-A | yes |
| BL-D | the clutch pick on Evolve (Emil rules: ease-out, 250 ms or less) | BL-C | no |
| BL-E | bot runs for the tests below | GL-B | no |

| Test | Measures | Pass [S] |
|---|---|---|
| **BL-T1 DNA spent** | both bots at the end of the main path | 15 % or less unspent; mean own-organ level 2.5 to 4.5 |
| **BL-T2 wide or deep** | a depth-first and a breadth-first bot | their mean levels differ by 0.5 or more; neither wins over 60 % of mirrored fights |
| **BL-T3 no waiting** | every found part of the bot's body | grown at the first nest visit after it is found |
| **BL-T4 parity** | fighter and befriender | spend within 15 %; A205 and A206 parity unchanged |
| **BL-T5 fixed traits** | 20 seeds | every clutch has one offer from each path; the S6 body wears 18 points or fewer |
| **BL-T6 the fighter's voice** | a fighter bot, by swap and by fixed voice | 5 phrases either way (SO-T8) |
| **BL-T7 owner** | the owner plays to S3 and evolves twice | names what the creature is "known for"; says whether a find ever felt unaffordable |

## 6. Questions for the owner (recommended default in bold)
1. **Should anything about the body be permanent?** Today every part swaps for free at a nest, so a creature is whatever it wore on its last outing. **Yes: one fixed trait per evolution, chosen from three offers, undone only for a high DNA price.** Or nothing permanent (Germline alone), or fixed traits that can be changed freely at the next evolution.
2. **Is a found part yours at once, or must DNA grow it?** A205 reads as "found is owned"; the code charges the catalogue price. **Grow it with DNA (15 / 25 / 40 by size), with the first three parts free.** Or found is owned and DNA only deepens (the code's ladder already passes on paper, but then finding more never costs anything).
3. **May a fighter fix its voice?** A210 says a fighter wears a 5-note voice on some outings. With fixed traits it could make the voice permanent: no more swaps, one weapon point less for life. **Yes, allow it: it is the fighter's own trade, and every clutch offers one trait from the other path.** Or keep the voice a swap only (fixed traits come from your own path), or give every lineage a free 5-note voice at Awakening 2 and drop the question.

## 7. Limits of this plan
- The paper bot follows one wish order per path. It measures whether DNA and the limit bind, not whether the choices are fun.
- The part table maps real catalogue ids onto the curve's symbolic parts. Regions, masses and upkeeps were authored for this test and decide the failures of Appetite, Body plan and Weight; a different table could move those gaps, which is itself the risk named for those three.
- The reference row "as coded" assumes the planned budget and a level cap equal to the stage; neither is in the game yet (GL-2).
- No fight or duel was simulated. Level value on the social side is assumed from social-organs §1.2.
- Costs are rough agent-days from the sizes of similar finished tasks (GL-0 1 day, CR-1 and FL3 several days each).
