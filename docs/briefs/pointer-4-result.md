# pointer-4 result (branch combat/pointer-4, from combat/pointer-2 634b4138)

All of it only under `setup.pointer`; pointer off is bit-identical (every suite and golden unchanged). No struct, snapshot (25) or stage version (9) change. Items 1-7 and the charging addition were all done; nothing cut.

## Functions changed
- `combat.c/.h`: new `cp_combat_step_pt(w, open_mask)` (`cp_combat_step` = it with 0), `cp_combat_pt_stagger`; static `pt_open_k`, `pt_heavy_bite`, `pt_interrupt`, `pt_kb_clip`; changed `resolve_hits` (open x2, heavy interrupt, pointer knockback instead of the A72 one in pairs with the player, cap lifted), `dash_pass` (open x2, dash knockback 24, interrupt), `separate` (soft push 0.1/0.9, 24 passes in pointer mode, bump stagger), step 3 (knockback step stops at the first body, so a 15 or 24 m/s knock does not tunnel through bodies).
- `stage_world.c`: new `pt_foes`, `pt_heading`, `pt_foe_order` (chase count, give-up hold, reposition), `pt_open_mask`, `pt_post` (wedge, opening, clocks, give-up decision, reposition draw); `fight()` calls them around the combat step; the frame follows the fight at 2 m instead of 5 m in pointer mode; `pointer_order` and `dash_order` handle the charging bit; JSON events "opened", "gave_up".
- Constants (starting values, tests/test_pointer.c): `CB_PT_OPEN_K 2`, `CB_PT_HEAVY_FROM 3`, `CB_PT_INT_STAGGER 5`, `CB_PT_KB_LIGHT 7.2 / HEAVY 15 / DASH 24`, `CB_PT_SOFT_PLAYER 0.1`, `CB_PT_BUMP_SPEED 3 / TICKS 3`; world.h `CP_PT_OPEN_TICKS 12`, `CP_PT_OPEN_STAGGER 5`, `CP_PT_GIVEUP_AT 40`, `CP_PT_GIVEUP_TICKS 20`, `CP_PT_REPO_LO 6`, `CP_PT_REPO_N 7`, `CP_PT_REPO_FAR 4`, `CP_PT_CHARGING 16`.

## Rules as built
1. Opening: when a foe's melee (non-ranged) move starts a wind-up on the player, `wedge[foe]` = player in that move's reach and arc (preview). A hit it lands clears it. If its strike ends and it landed nothing (player left, or dash-invulnerable) with wedge set: `open_t` = 12, foe staggered 5, event 42. Next player hit (bite or dash) on it does x2, counts as heavy, clears `open_t`; otherwise it counts down 12 ticks.
2. Heavy = bite level >= 3, any dash hit, an opening hit. On a foe in an offensive wind-up it cancels the move and staggers 5 (`CB_EV_INTERRUPTED`). Light bites do not.
3. Knockback on every hit between the player and anyone (both directions), along the hit: 7.2 light, 15 heavy, 24 dash; slides 1.2 / 2.5 / 4.0 m. The existing terrain put-back keeps bodies on walkable ground.
4. Chase: per foe, +1 each tick it is idle, out of its reach (preview), heading toward the player (approach, attack order, or heading dot > 0.3); reset by any hit it lands or takes. At 40: `giveup_t` = 20, event 43. Decided after the step, so the clock reads 20 right after the event tick. While it runs an idle foe holds (gap > 6.7 m) or circles; it does not attack. Note: the face-off movement drops backward headings and holds the gap a strafe starts at, so a foe circles at the gap it has; it cannot back off to 6 m.
5. Soft push: player 0.1 / foe 0.9 of an overlap; friends 0.5 each.
6. Reposition: after an attack ends by itself `repo_t` = 6 + `cp_rng_int(bot.rng, 7)` (6..12, the bot's stream); while it runs and the player is within 4 m (surface gap) the foe circles instead of attacking; beyond 4 m it closes in as before.
7. Bump: a knocked body (>= 3 m/s) that reaches another body staggers it 3 ticks (never the player).

## Bridge keys (per fighter; zero/false with pointer off)
New: `giveup_ticks`, `reposition_ticks`, `chase_ticks` (0..40), `in_wedge` (bool), `charging` (player only). `open_ticks` is real now (0..12). Existing keys unchanged.

## Events (also in `social_events`: {type, by, target, move, value, x, z, tick}; JSON observe text "opened" / "gave_up")
- 42 `CP_STAGE_EV_OPENED`: by = the foe's world id, target 0, move -1, value 12, x z = where the foe stands (world m).
- 43 `CP_STAGE_EV_GAVE_UP`: by = the foe's world id, target 0, move -1, value 20, x z = where the foe stands.
- Hits: `CP_STAGE_EV_HIT` with move -1 = dash; an interrupt shows as combat `CB_EV_INTERRUPTED` (a = player, b = foe).

## For pointer-3 (charging)
Bite order `dir`: bits 0..2 level, bit 3 (8) repeat, **bit 4 (16) = charging**. Press: send `8|16` (target kept, repeat kept, no bite starts; the player still closes in, and stands once in reach). Release: send `8|level`: clears the flag and bites at once if in reach (`bite_cd` is reset), then auto-bites every 8 ticks. A move order (GO, GO_NEST, HEADING), a dash, a flee, the target dying or the fight ending clear it; a wait keeps it. Stored in bit 4 of `CpStagePointer.heavy` (level in bits 0..2): no layout change. Bridge: `charging` (0/1). Pointer off ignores bit 4.

## Test changes to existing assertions (reasons)
- `escape`: the foe now gives up after 40 ticks and the runner's gap passes the lock range, so the fight ends as FLED before the 50th tick; the loop stops there (`outcome == FLED` asserted) and checks the same speed and gap assertions up to it.
- `auto_bite`: hits now knock the foe out of reach, so the "exactly 8 ticks, >= 11 bites" check became: >= 8 bites, no gap under 8, every longer gap explained by ticks the target spent out of reach (+3).
- `lock_switch`: a bite already winding up at the switch may still land on the old foe; none later than one bite's span.
- `reserved`: events 42/43 may fire with the flag on (still never with it off).
- Combat `separate` runs 24 passes in pointer mode (the `dash_hits` "nothing overlaps one tick later" assertion needs it).
- Runner test: the default 100 hp player dies to a raider trio in about 3 s (before the 6 s fight ends), so the trio runs with a 400 hp player (hp 250: 16/20, 400: 20/20); Garfio and Espinodo use the default player (18/20, 19/20).

## Counts
- `make -k test`: exit 2, only the known `tests/test_routes.c:79` (seeds 1 and 42 294/294); test_pointer all passed; faceoff 223595 checks; pack, multifight, nest, song, goldens unchanged.
- godot-test 4313/0; godot-devtools-test 4339/0; godot-play-test 251/0; godot-first-quest-e2e 27/0.
- Six routes (godot-first-loop-e2e, seeds 1/7/42 x both orders): 69+66+70+66+70+69 = 410 checks, 3 failures (the same pacing failures), all deaths=0.
- `eval_gate.py --quick`: GATE PASS, 442 cases, baseline-f05a9d86, nothing accepted.

## Unverified
- Never exercised from GDScript (T3/T5); no real-GPU run; godot-actions-test and the soak not run.
- The 6-foe ring test is combat level with idle foes; no stage-level ring with live foes. Pack companions as bodies in knockback/bump untested.
- Wedge uses the foe's melee move reach/arc at wind-up start; bites that change target mid-wind-up are not handled.
- `after_first_loop.json` is re-saved by the e2e; I reverted it.
