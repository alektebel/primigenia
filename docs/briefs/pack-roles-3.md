# Brief pack-roles-3: first synergies and rule cards learned by watching (tracker test PK3; plan `docs/plans/pack-roles.md` §5, §6)

**Pillar:** 3 (the pack is yours), 2 (strategy), 7 (real biology). **Critical C: yes** (stage pack). Builder: Sonnet 5.5 or Codex sol. Worktree `/home/diego/Desarrollo/cpore-wt/pack-roles-3`, branch `sim/pack-roles-3`, from main **after pack-roles-2 merged**.

## Tracker test PK3
- **How:** fight ring "synergy" presets, then the island. (a) Babosa + Espinodo vs a Garfio; (b) Brujula (trapper second role) + sibling vs a charging Garfio; (c) a cleaner (Zancuilla with clean, or the nearest species row available) + Babosa vs a biter that bleeds you. Then a new save: recruit a species you never watched and open its journal card.
- **Pass if:** each pair does its joint action where you can see it (the Espinodo shoots past the Babosa's flank at the held Garfio; the Garfio is tripped and the sibling goes to its back; the cleaner climbs on the Babosa and its bleed ends); the two portraits are linked by a lit line while it is active; the first time a pair fires the journal gets its page with the line of real biology; an unwatched species shows an incomplete card that fills one line per fight you watch.

## Design (inert unless `roles_on`)
- **Synergy table as data** (`CP_PACK_SYNERGY[]`): members (two roles or a role and a species set), range 15 m [S], joint action, one number. First three (plan §5): **shield and spear** (tank + ranged: +25 % ranged damage on the tank's held foe; ranged not targeted while the tank stands and holds); **trip line** (trapper + biter: tripped foe takes ×1.5 back-flank from every biter for 20 ticks); **cleaner and host** (medic + tank: the tank's bleed ends at once when cleaned; the medic calls threats at half sentinel range). One number each; the same synergy never stacks; different synergies do.
- **Joint actions** are role rules with a higher priority that exist only while the synergy is active (they go in front of the card's list, and the card shows them with the synergy's icon). The behaviour must read as two individuals (A124): the second member reacts to the first one's event, not on the same tick.
- **Discovery:** event "synergy fired" (first time per synergy per lineage): the journal page with the line of real biology (plan §5 column). Stored in the ledger so it carries across generations.
- **Rule cards learned by watching (A21):** per species a `rules_known` count (0 to card length). +1 per fight in which a member or a wild one of that species acted within 25 m of you while you were not in observe mode; +2 in observe mode (brain level 3: +1 more). The card shows known lines and "?" for the rest. Rules always run in full: only the display is gated.
- **Observation world-2:** `synergies` (active, with members), per species `rules_known`. Python binding, agentplay.
- **Godot:** lines between linked portraits (ease-out 200 ms on, no animation on keyboard actions); journal page per synergy; card "?" lines; the joint actions use existing action JSON where they can (climb-on for the cleaner is a new small action: start from `godot/actions` channels, root drift 0).

## Ids and formats
From `docs/STATUS.md` at start: one C event (synergy fired), a snapshot bump for `rules_known`, the synergy timers and the ledger entry kind; `CP_STAGE_VERSION` unchanged unless an old setup's rules change (they should not). Write the ids into STATUS.md.

## Tests first (C)
1. `roles_on` = 0: identical to main.
2. Each synergy fires only with both members on the field within 15 m, and stops within 5 ticks of one leaving.
3. Numbers: shield and spear +25 % on the held foe only; trip line ×1.5 for 20 ticks after a trip; cleaner ends bleed on the tank on the clean's last tick.
4. No stacking of one synergy (two tanks + two ranged = one shield and spear).
5. Balance, 200 seeds per pair: the pair vs its target (Garfio for a and b, a bleeding biter for c) beats the same two members with synergies off by ≥ 10 points, and by ≤ 25 points (it helps, it does not decide alone).
6. Discovery event once per synergy per lineage; survives an evolve and a save/load.
7. `rules_known` grows +1 / +2 / +3 as specified; never above the card length.

## Gates
As pack-roles-2, plus actions tests for the new joint action. Evidence: `docs/evidence/pack-roles/pk3-*.jpg` (each pair's joint action in 6 frames, linked portraits, journal pages). Software GL, `--audio-driver Dummy`, `timeout`, `nice -n 10`, kill by recorded pid. Commit WIP before stopping.
