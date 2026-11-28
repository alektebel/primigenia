# Brief pack-roles-1: role rules, so each friend does a predictable job (tracker test PK1; plan `docs/plans/pack-roles.md` §3, §4)

**Pillar:** 3 (the pack is yours), 2 (strategy). **Critical C: yes** (companion bots in stage fights). Builder: Sonnet 5.5 or Codex sol. Worktree `/home/diego/Desarrollo/cpore-wt/pack-roles-1`, branch `sim/pack-roles-1`, from main **after the alpha ships and faceoff-3 (wild bots on face-off rules) is merged**. The pack stays at 3 slots (`CP_PACK_MAX` 3): no capacity, no new slots here.

## Tracker test PK1
- **How:** F10 > tools > fight ring, "pack" preset: you + Babosa (tank) + Espinodo (ranged) + one sibling (biter) vs a Garfio, then vs two Garfio. Open the journal page of each friend (its rule card is fully revealed in the ring). Watch only the friends.
- **Pass if:** before each friend acts, you can say which card line it is following; the Babosa stands between you and the Garfio that hurt you most; the Espinodo stays 8-16 m away and shoots the Garfio the Babosa holds; the sibling goes for your lock target; every friend's attack shows the same wind-up as a wild one. The ring counter "rule match" reads ≥ 99 %.

## Design (all inert unless `roles_on`; the stage sets it only when the setup asks, so every old world keeps its hash)
- **Roles as data.** A table `CP_PACK_ROLE[species]` = {primary role, second role or none, second-role strength 70 % [S]}. Roles: BITER, TANK, RANGED, SENTINEL, TRAPPER, MEDIC, CARRIER (enum appended; MEDIC cleans bleed only, venom is later). Rows for the 8 sim species: siblings/own species BITER; Rondo RANGED (second SENTINEL); Zanco SENTINEL; Espinodo RANGED (second TANK); Garfio BITER (second TRAPPER); Acechalunas SENTINEL at night, BITER by day; Babosa TANK; Brujula TANK (second TRAPPER); Corona TRAPPER. Species without a row default to BITER.
- **Second role rule:** a member takes its second role when another field member already has its primary. Evaluated at fight join, then on each member leaving; never while the member is mid-attack.
- **Rule cards:** each role is an ordered list of 3-5 (condition, action) rules from plan §4. Encode them as a small table of condition and action enums (not as code branches per species), so the journal can print the same table. The first matching rule wins; re-checked every 5 ticks [S]; **no RNG in the choice**. The action gives the face-off layer (faceoff-3) a target, a band and a place (between you and the target; 8-16 m; behind you). The layer still decides stalk, wind-up, commit.
- **Conditions to support now:** foe winding up at X; foe with highest `pack.threat`; your lock target; foe within D m of me; foe held by the tank (the tank's current target within its strike band); foe tripped or anchored (status flags that exist: slow, stun; trip comes with the trapper's tail strike or a sticky lash for now); friend bleeding within 12 m; unseen foe within hearing (uses whatever the senses work has merged; else "foe beyond 15 m that is approaching").
- **Actions to support now:** guard the line (step between, guard on its wind-up); hold distance band and shoot; attack target with flank preference; trip (the role's control move at the first charge wind-up); clean (2 s channel, interruptible, ends bleed); call (event + a 3 s "warned" flag every friend's next check sees).
- **A108 rules stay:** join delay, 30 % hp retreat, timid flee, `exempt_*`.
- **Observation world-2:** per companion `role`, `rule` (index of the matching line), `rule_name`. Python binding and agentplay updated.
- **Godot:** portraits (FL7 panel) show the role colour and the current rule line; journal gets a rule card page per species (all lines visible for now; revealing by observation is pack-roles-3). Fight ring: "pack" preset, rule match counter, a line from each friend to its current target.

## Ids and formats
Take from `docs/STATUS.md` when you start: one C event (role call: sentinel call / trip / clean, `by` = companion, `kind` in a field), the next free snapshot only if a hashed field is added (the per-companion rule index and warned timer are state: they are; so yes, one snapshot bump), `CP_STAGE_VERSION` +1 only if `roles_on` worlds change rules of an existing setup (they do not: new flag). Write the ids you took into STATUS.md in the same commit.

## Tests first (C, `tests/test_pack_roles.c`, in `make test` as `make pack-roles-test`)
1. `roles_on` = 0: all goldens, `make pack-test`, tourney and 10 k tick fuzz byte-identical to main.
2. **Predictability:** over 200 seeds × the ring presets, the action each companion takes equals the first matching rule of its card on ≥ 99 % of decision ticks (the rest only during a commit that cannot be broken). Print per role.
3. Tank: on ≥ 80 % of the ticks where a foe has wind-up aimed at the player, the tank is within 1 m of the line between them by the end of the wind-up (engage moves; bites are too short and are excluded, print them).
4. Ranged: gap to its target in 8-16 m on ≥ 70 % of its fight ticks; 0 ticks with its back turned except a flee. Second-role Rondo (hum) vs a primary sentinel: numbers printed, strength ≈ 70 %.
5. Balance, 200 seeds: you + tank + ranged + biter vs 2 Garfio ≥ 60 %; you + 3 biters (siblings) vs 2 Garfio printed (expected lower; the point is that mixing helps); player damage share ≥ 30 %.
6. Save/restore every 50th tick through a 3-friend fight: hashes equal.

## Gates
`make test`, `pack-test`, `faceoff-test`, tourney, agentplay, `godot-test`, devtools (ring), `play-test`. Software GL (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`), `--audio-driver Dummy`, `timeout`, `nice -n 10`, kill by recorded pid only. Evidence: `docs/evidence/pack-roles/pk1-*.jpg` (6 frames per role, the rule line visible) and the tests' tables in this brief's result section. Commit WIP before stopping.
