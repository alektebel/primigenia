# Brief pack-roles-2: capacity points, field of 5, nest guards, trust, Rally (tracker test PK2; plan `docs/plans/pack-roles.md` §1, §6, §7)

**Pillar:** 3 (the pack is yours), 1 (befriend or kill). **Critical C: yes** (pack layout, a new input). Builder: Sonnet 5.5 or Codex sol. Worktree `/home/diego/Desarrollo/cpore-wt/pack-roles-2`, branch `sim/pack-roles-2`, from main **after pack-roles-1 merged** (FL7's recruit/disband is the base).

## Tracker test PK2
- **How:** a save past the pass with brain level 2 and 10 shared wins (console `fast` scenario `pack5`). At the nest open the pack screen: 5 capacity points, 7 bonded candidates. Build a field of 5 (Rondo 1, Zanco 1, sibling 1, Babosa 2 does not fit: see the warning), swap until it fits, leave one at the nest. Fight a Garfio pair. Lure it into the pit with Rally. Lose a member on purpose and watch the others' trust.
- **Pass if:** the capacity bar and costs are right; the swap works only at the nest; the field never holds more than the cap; nest guards stay at the nest and defend it in a raid; Rally pulls every member to you within 0.5 s and none starts a fight for 4 s; a predator refuses a field with its prey and the screen says why; a member whose trust drops below 20 walks to its nest and stays a friend.

## Design (inert unless `roles_on`)
- **Layout once for 8:** `CP_PACK_MAX` 3 → 8 (array size). New `field_cap` (runtime, 3 by default; this brief allows up to 5). Everything past `field_cap` is refused with the existing `CP_STAGE_ERR_PACK_FULL`. Old worlds: `field_cap` 3, unused slots -1, so behaviour is the same; hashes change only through the layout (snapshot bump, "Golden change" commit for `world-*` if any differ).
- **Capacity points** (plan §7.1, starting values): start 3; brain level 2 / 3 +1 each; 10 / 30 / 60 fights won with a member alive +1 each; giants 3 / 6 +1 each (counter read from FL6's giant event; zero until more giants exist). Field cap from capacity: 3→3, 4→4, 5+→5 (6 and 8 are pack-roles-4).
- **Member cost** per species row (plan §7.1): 1 small social and own species; 2 large/armoured and Espinodo/Garfio; 3 reserved for apex rows. Reputation tilt: A↔S score (`cp_type_score`) ≤ −30 → predators/aggressive −1 (min 1); ≥ +30 → timid herd and cleaners −1 (min 1).
- **Nest guards:** members over the field (capacity left after the field) are `CP_PACK_HOME` with `guard=1`: they stay within 11 m of the nest and join a fight on the nest (FL2 HOME nest) by A108 rules. They count against capacity, not the field.
- **Swap at the nest:** `CP_STAGE_RECRUIT` (FL7) extended: within `CP_STAGE_NEST_RADIUS` the target may move field ↔ guard; elsewhere only recruit into a free field slot and disband as in FL7.
- **Trust per member** (0-100, start = bond trust): +5 per fight won with it on the field; −10 for each packmate that died on the field; −5 if you fled a fight while it was under 30 % hp. Below 20: it leaves (event 33 with new leave code `CP_PACK_LEFT_TRUST`), walks home, stays bonded, can be recruited again after 1 game day.
- **Temperament:** herd species +10 % stamina regeneration with 2+ herd members on the field; loners refuse a field of 6+ (not reachable yet: leave the rule in, test with `field_cap` forced); a predator refuses a field holding its prey (`CP_PACK_PREY[species]` bitmask from the lore food web; refusal code `CP_STAGE_ERR_REFUSES`, the reason in the observation).
- **Rally:** one input kind appended (`CP_STAGE_RALLY`, no target). All field members drop their fight within 1 tick of their next rule check, move to the follow band, and do not join or start a fight for 40 ticks [S]. In a fight: members leave with `CP_PACK_LEFT_RALLY` and may rejoin after the 40 ticks (clears their `left_mask` bit).
- **Observation world-2:** capacity {used, total, sources}, field_cap, per member cost, trust, guard flag, refusal reasons; `legal_verbs` lists `rally` and the swap only when accepted.
- **Godot:** pack screen at the nest (new, `godot/ui/pack_panel.gd`): field slots, guards, capacity bar, each candidate's role card and cost, warnings (does not fit, refuses: prey). Portraits on the right grouped by role, "+N at the nest". Rally key chosen from free keys in `legend.json` and listed there. Emil rules (ease-out ≤ 250 ms, press 0.97, nothing on keyboard actions, never from scale 0).

## Ids and formats
From `docs/STATUS.md` at start: one snapshot (layout 8, capacity, trust, guard), one input kind, leave codes appended (no new event if 33 covers leave and refusals go to the observation; take one event id only for "capacity up" if the HUD needs it). `CP_STAGE_VERSION` +1 (pack rules change when `roles_on`). Write the ids you took into STATUS.md.

## Tests first (C, `tests/test_pack_roles.c`)
1. `roles_on` = 0: behaviour identical to main (hashes may differ only by layout: show the first differing tick is 0 and the trace of positions is identical over 10 k ticks).
2. Capacity from each source alone and combined; reaching 5 → field cap 5; never a sixth member.
3. Leadership counter: wins only count with ≥ 1 member alive on the field; 10 wins → +1.
4. Swap only at the nest; nest guards defend a nest fight; guards never follow.
5. Trust: one death −10 for each other field member; under 20 → leaves with the new code, recruitable after 12 000 ticks.
6. Predator refuses its prey; reputation tilt changes cost at −30/+30 exactly.
7. Rally: all members out of the fight within 6 ticks; no join for 40 ticks; a giant-lure scenario (FL6 pit) where the pack without Rally engages early on ≥ 50 % of seeds and with Rally on ≤ 5 %.
8. Balance (200 seeds): field 5 of the intended mix vs a Garfio nest of 3 ≥ 70 %; player damage share ≥ 30 %.
9. Save/restore every 50th tick through swap, rally and a death: hashes equal.

## Gates
As pack-roles-1, plus `make pack-test`, first-loop e2e on seeds 1/7/42 (`roles_on` off: unchanged), godot ui tests for the pack panel. Evidence: `docs/evidence/pack-roles/pk2-*.jpg` (pack screen, portraits with 5, rally). Software GL, `--audio-driver Dummy`, `timeout`, `nice -n 10`, kill by recorded pid. Commit WIP before stopping.
