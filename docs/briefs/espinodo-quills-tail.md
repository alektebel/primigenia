# Espinodo: longer tail, quills that hurt, tail-club attack (RULE-2)

Decision A254.4–6 (owner 2026-12-22: "perhaps tail longer, so that the mazo makes more sense. one thing, puas should give pain at contact, and it should deal damage with the tail"). Tracker test SP-1. Pillar: a valley of different animals: each species is a different problem to solve. Critical code (`core/`, combat): Codex or Sonnet 5.5, Opus-planned. Batch with RULE-1 (`docs/briefs/rules-espinodo-starter.md`): one `CP_STAGE_VERSION` bump and one new first-quest baseline for both if RULE-1 has not merged yet.

## A. Look (visual only): longer tail
`godot/game/data/espinodo.json` (and `espinodo_jabali.json`): lengthen the tail to about 0.9–1.1 × body length (today it is a stub with a ball), tapering, the club at the tip clearly clear of the rump, a few short quills along the tail's base; the club about head-sized. The sim radius and mass class stay the same (state what the sim reads). Tail sway in walk, a raised threat pose. Proposal: show three lengths (0.7, 1.0, 1.3 × body) for the owner.

## B. Rule: quills hurt on contact (starting values, to check in play)
Plan first (Opus), reading how bites, rams and the pointer fight resolve hits in `core/src/` (stage combat, A164 in-fight rules) and what "armour" parts already do (`spike`/`pua` parts in `godot/creature/assets/parts.json` and their `c_type`).
- When a creature lands a bite or ram on Espinodo from ABOVE or BEHIND (the quilled arc: the back and flanks, not the head and not the belly), the attacker takes reflected damage: starting value 25 % of the damage it dealt, minimum 1, and a short flinch. Attacks to the head/front (within ±50° of its facing) reflect nothing: that is the way to fight it.
- Body contact without an attack (walking into it) does no damage (no griefing by bumping), but plays a recoil.
- It applies to any creature carrying quill parts, including the player's own (a reason to buy quills in the editor): the reflection scales with quill coverage of the arc hit (Espinodo's full back = 100 %).
- The player must be able to read it: a distinct hit sound and spark where the quills are, the damage number on the attacker, a one-line hint the first time.
## C. Rule: tail-club attack
- Espinodo gains a tail swing: when a threat is within reach BEHIND or BESIDE it (the rear 200° arc, reach about 1.2 × tail length), it swings: wind-up about 0.5 s (telegraphed: the tail lifts), hit, recovery about 0.8 s. Starting damage: 1.5 × its bite, with knockback. It cannot swing at what is in front (there it uses its pincers).
- So the fight has a shape: front = pincers and no quills; back and sides = quills and the club. The slow Espinodo (60 % speed, A251) turns slowly: flanking is possible but punished. Give its turn rate.
- The same attack is available to a player creature with a club tail part, on the existing attack inputs (say which).

## Proof
- Unit tests for arc, reflection and swing timing; the six FL3 duel rows and a new set: starter vs Espinodo from front / flank / rear (200 seeds each) with target win rates stated before measuring; no stalemate (every duel ends).
- `make -k test`, `make proof` (EV-1: no dead end), first-quest e2e ×2 (new baseline recorded once for RULE-1 + RULE-2), first-loop e2e on seeds 1, 7, 42, play and actions suites, `eval-collide` for Espinodo with the longer tail (tail must not pass through its own body or the ground in the swing).
- Evidence: clips in the game of a bite on the quills (attacker hurt), a frontal fight, and the tail swing hitting a flanker; a page for the owner in Spanish.

## Questions for the owner (answers assumed until told otherwise)
1. Do quills hurt only when you ATTACK them (assumed), or also when you just touch them?
2. May the player's creature use the same quills and club tail (assumed yes)?
