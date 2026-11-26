# First loop plan (A155, A156, A158): two nests, one bite (Opus, 2026-11-26)

Plan only. Briefs: `docs/briefs/first-loop-1.md` … `first-loop-5.md` (tracker tests FL1–FL5). Every number here is a **starting value** unless a source is cited; the check named next to it confirms or moves it. Owner answers folded in: **A158** (grey-box island first, Star massif after; nest hp, the bite damages it while 2-3 defenders fight, survivors scatter, part drops; far landmarks as grey silhouettes; first nests 60-90 m from home). Read with `plan/explore:docs/plans/exploration.md` (X2/X3 grey box), `sim/pack-defend` (A108) and `docs/plans/senses.md`.

## 1. The loop in one minute of reading
You hatch as a small four-legged animal with a mouth and one attack: **bite**. From the nest you see two other nests in hollows 60–90 m away: a **grazer nest** (timid Rondo, a leader and three others) and a **raider nest** (Espinodo: two scouts, two guards, one big one). Within the first 1–2 minutes a scout **raids your nest** and runs off with an egg: the first fight. Befriending the grazers takes three beats (slow approach, their favourite food found nearby, mirror their call while the leader watches); a mistake scatters them and they come back. The first friend follows you and **fights** (A108). Raiders also raid the grazers; fighting raiders near the grazers counts as a beat. Breaking the raider nest (bite it while its guards fight you) makes the survivors flee for good, returns your egg and drops **spines**, the second attack; you evolve at your nest with them. Either order works. Pace: first fight 1–2 min, first friend ~5 min, nest broken and first evolution 10–12 min (A156).

## 2. What is reused, what is new
| Piece | Reused as it is | New |
|---|---|---|
| Starter body | Studio genome format (`godot/game/data/starters/*.json`), `Profile.from_studio`, `cp_combat_known_default` (moves come from parts), `cp_stage_legacy_apply` (adds a starting part to the shop) | `starters/e_first.json`: 2 mirrored `pata` pairs (4 legs) + `fauces` + `ojo` (eyes have no combat effect). Known moves = {bite}. `STARTER := "e_first"` |
| Placement | `stage_setup.gd` (`find_spot`, `in_sight`, `line_dry`, `shore_ok`, probe walk check), per-spawn `profile` and `bot` fields | grey-box island v0 (FL1, A158) and `find_nest_site()`: 60–90 m, in a hollow, marker in view, the two nests ≥ 100° apart and ≥ 80 m from each other; per-member profile scaling (scout, guard, big) |
| Grazers' befriend | Trust, mood, bonds, `check_bond`, skills sing/dance/charm/pose on the beat, gifts, scatter = timid flee + leash return (`CP_STAGE_FLEE_LEASH`) | The **3-beat rule** for nest herds (C, `stage_nest.c`): beat state per nest, favourite-food node, the leader's call (3 notes drawn from the 4 skills) and its answer window |
| Friend who fights | A108 pack (follow, multi-fighter, per-companion bot, leave/death) | Nest grazers are **brave companions**: exempt from the pack's timid-flee rule (one flag per nest) |
| Raiders | Wild fight start, `CB_CHARGE` (Espinodo has it), `CP_STAGE_DODGE` sidestep verb, combat bots (`apps/combat_bots.h`) | `BOT_TELEGRAPH`: sidestep 0.8 s, visible wind-up, then charge; raid scheduler (scout to your nest, pair to the grazers) |
| Nest you can break | Target ids beside 3000+ (part nodes) and 3100+ (shards); `cp_stage_part_find`; DNA award; eggs (`parts.eggs`) | `CpStageNest` block: hp, members, state; target id **3200+k**; bite damages it; break → flee for good, egg back, part drop (`CP_PART_NEST` source) |
| Bottom bar | Attack bar (A142/A143, merged 827ff1ac) | Befriend petals and gifts move to the bottom (A156); the leader's call shown as three note icons above the bar; nest hp bar |
| Quest | `quest.gd` conditions, `first_quest.gd` glue, `V_QUEST` DNA reward order | Chain "first" rewritten: raid → friend → nest → evolve. New condition types `nest_broken`, `egg_back`, `pack_size`, `evolved` |

## 3. The two nests
**Grazer nest (Rondo, 4: leader + 3).** Timid: flees a running player within 10 m, ignores a walker. Beats, in order, progress kept per nest:
1. *Slow approach:* stay within 12 m of the leader for 5 s while walking or standing (no run, no bite). Starting value; checked by FL4 tests and the e2e.
2. *Favourite food:* a sap-reed clump (Rondo lore: "browses the sappy reeds", `stage_social.c` chain) spawns 15–30 m from the grazer nest, not inside it. Eat-verb on it picks one reed; gift it to the leader (+25 trust to the herd, calm).
3. *Mirror the call:* the leader calls three notes (one of sing/dance/charm/pose each, drawn from the nest's own RNG stream); the player answers the same three on the beat (keys 1–4, the bottom petals), each within 4 s, **while the leader watches** (player within 15 m and inside its 120° front). Success bonds one herd member (not the leader) and it joins the pack.
- *Failure* (wrong note, a run or a bite within 15 m, a raider fight that you flee from): the herd **scatters** 25–35 m for 20 s, then walks back; beat progress drops **one** step, never to zero.
- *More friends:* beat 3 again with a 4-note call, up to the 3 pack slots (A137). The leader never leaves.
- *Helping:* winning a fight against a raider within 30 m of the grazer nest completes the current beat once per raid.

**Raider nest (Espinodo, 5: 2 scouts hp 45 radius ×0.7, and 3 defenders (A158: 2-3): 2 guards hp 100, 1 big hp 160 radius ×1.4).** Starting values; the duel tests in FL3 tune them toward: starter alone beats a scout ≥ 90%, a guard ~50% (the old Garfio rule), the big one < 20% alone and ≥ 60% with one friend.
- *Raid on you:* at tick 700–1000 (after the 60 s grace, `CP_STAGE_GRACE_TICKS`) one scout walks to your nest, takes an egg (`parts.eggs`−1, held by the nest) and runs home. Any hit on it makes it drop the egg where it stands; picking it up returns it. If it gets home the egg waits there until the nest breaks. An egg is never destroyed.
- *Raids on the grazers:* every 4 min a scout pair walks to the grazer nest; grazers scatter; one grazer can lose up to 30% hp, none dies in the first loop. Raids stop when the raider nest breaks.
- *Telegraphed attacks:* raiders fight with `BOT_TELEGRAPH`: a sidestep (8 ticks) then a charge; dodging during the wind-up makes the charge miss. Visible cue = the sidestep plus a head-down pose (existing animation trigger).
- *The nest:* hp 300; a bite does its bite damage to it; while any guard or the big one lives within 25 m, biting the nest makes them fight you. At hp 0: event, survivors **scatter** (A158) and then flee for good (A156) (run out past 250 m and leave the roster as `gone`), the held egg returns, the **spine** part (`pua`, CB_QUILL_VOLLEY, ranged 6 m) is discovered, +25 DNA. A broken nest stays as remains.

**Placement (A154 gravity, A156).** Both nests 60–90 m from your nest; in a hollow = nest centre ≥ 1.5 m below the mean ground of its 25–35 m ring; **in view** = the nest marker top (2.5 m mound: reeds for grazers, a bone-and-spine pile for raiders) visible from your nest eye (1.5 m), checked with `in_sight`; dry straight approach; the two ≥ 100° apart around your nest and ≥ 80 m from each other (raids have a road). Fallback per seed: widen to 50–110 m, print it. The lone Garfio moves to ≥ 150 m (it stays entity 1 for older tests); the Rondo herd becomes the grazer nest and the Espinodo herd the raider nest; Zanco stays at 110 m. **Island: the grey box first, Star massif after (A158).** FL1 makes the grey box's first version, `data/islands/greybox.island.json` (radius ~600 m, existing feature kinds, packed to `godot/game/data/islands/greybox.isl` with `tools/island/pack.mjs`), laid out for this loop: the start nest in a hollow with a pond, the two nest hollows at 60-90 m, a knoll between them for half-see, food within 30 m, and one far rock needle at ~500 m drawn as a **grey silhouette** (A158; no gameplay). A setting `island=greybox|star` picks the blob (`terrain_cache.gd` today only knows the Star blob); the grey look is one switch (flat grey ground, coloured mounds). The exploration plan's X2 takes this file over and adds its R1-R5 shaping and the second ring; it must keep the two nest hollows at 60-90 m (A158 overrides its 120-160 / 180-250 m). The placement code is island-agnostic: FL5 runs the same loop and e2e on Star massif once the grey box passes.

## 4. Determinism and formats
- New C state lives in one block `CpStageNests` (`core/src/stage_nest.c`): `n`, per nest {kind, x, z, hp, member mask, leader, state, beat, beat timer, call notes and answer index, scatter timer, raid timer, eggs held, favourite node}, its own `CpRng` seeded from `seed ^ 0x4e455354` ("NEST"); no draw from existing streams. Hashed only once `used` (the pattern of social/parts/pack), so worlds without nests keep every hash and golden.
- **FL2 lands the whole struct** (fields for FL3/FL4 present and zero) so one snapshot bump covers the three C briefs. If FL3/FL4 need more fields they take the next snapshot and say so.
- Ids, after `sim/pack-defend` merges (it takes snapshot 17, events 32 and 33): **snapshot 18**, events **34 NEST** (move: hit, broken, fled), **35 RAID** (move: started, egg taken, egg dropped, egg returned, grazers hit), **36 BEAT** (move: beat done 1–3, failed, scatter, call shown, friend made). New part source `CP_PART_NEST` (=5). Target ids 3200+k for nests, 3300+k for the reed node. `BOT_TELEGRAPH` appended before `BOT_KIND_COUNT`. `CP_STAGE_VERSION` 4 → **5** only if a world without nests changes behaviour (it must not). Re-check STATUS.md "next free ids" at build time.
- Scenarios (`godot/scenarios/creature/*.cpstate`) are re-recorded once for snapshot 18; list each.

## 5. What the existing first quest becomes
`first.json` (hunt, friend, dig, wings, fire) is replaced by **"First loop"**: (1) *Get your egg back* (the raid fight; `egg_back` or the scout killed), (2) *Make a friend* (`pack_size ≥ 1` from the grazer nest), (3) *Break the raider nest* (`nest_broken`), (4) *Evolve with the spines* (`evolved` with `pua` owned). Steps 2 and 3 may complete in either order (the card shows both after step 1). Dig, wings and fire move unchanged to `second.json` ("Further"), offered after the first evolution. `first_quest_e2e.gd` keeps running the old chain with `settings.first_loop = false` until FL5, then runs "Further" from a snapshot saved at the end of the first-loop e2e. `make godot-loop-duel` (Garfio duel) stays.

## 6. The bot e2e (`first_loop_e2e.gd`, `make godot-first-loop-e2e`)
Real player verbs only (as `first_quest_e2e.gd`: click-walk, F/B keys, `ui._press`, editor buttons; no teleports, no debug ops; time scale only). Island `greybox` from FL1 (argument `island=`; `star` is added in FL5 with the same bands). Seeds **1, 7, 42**, each in two orders (`order=friend_first`, `order=nest_first`): 6 runs, each replayed to the same hash. It prints one line per run: `first_loop seed=7 order=friend_first sight=0 raid=812 fight=845 egg=1010 beat1=… beat2=… beat3=… friend=… nest=… evolve=… deaths=0 gap=…` (ticks, 10 Hz) and fails outside the bands:

| Step | Bot band (ticks) | Target (A156) |
|---|---|---|
| both nest markers on screen from the spawn camera | 0 | in view |
| first fight starts | 600–1200 | 1–2 min |
| first friend | 1800–3600 | ~5 min |
| raider nest broken | ≤ 6600 | — |
| first evolution | 5400–7200 | 10–12 min |
| longest gap with no progress event or nearby stimulus | ≤ 900 | (exploration plan, `max_gap_s` 90 s) |
| deaths before evolution | ≤ 1 | — |

A bot faster than the lower band also fails: the loop must not be trivial. FL1 creates the file and times what exists then (sight; first fight = walking into the raider nest's territory; a befriend with today's skill rules); each later brief turns on its rows (FL2 nest, FL3 raid and egg, FL4 beats, FL5 evolve and both orders).

## 7. Order and who builds
FL1 (no critical C) → FL2 (critical C) → FL3 (critical C) → FL4 (critical C) → FL5 (GDScript, UI, quest, port to Star massif). FL5's bottom-bar petals may start beside FL3. FL2 waits on `sim/pack-defend` merged. All by Sonnet 5.5 (or Codex sol), one worktree each under `/home/diego/Desarrollo/cpore-wt/first-loop-N`, from main. At most 3 at once; FL2–FL4 one after the other (they share `stage_world.c` hooks).

## 8. Owner questions (the plan proceeds on the bold defaults)
Answered by A158 and removed: distances (60-90 m stays) and island (grey box first).
1. **Second attack:** claws or spines (A156). **Default: spines** (raiders are Espinodo; ranged quill volley is a new tactic against lunges, claw swipe today has the bite's numbers). Claws would make Garfio the raiders.
2. **Stolen egg:** **it is held by the raiders (one life less) until you hit the scout or break their nest; never destroyed.**
3. **Raids on grazers:** **grazers scatter and can be hurt to 70% hp, none dies in the first loop.**
