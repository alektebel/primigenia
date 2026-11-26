# Brief FL5: the quest, the bottom bar, the timed loop, then Star massif (tracker test FL5; plan `docs/plans/first-loop.md` §7–8)

**A167 changes:** the chain gains *A second grazer* (step 4 below); the e2e gets the `recruit` row and runs on grey box v1 (FL6a); the Star massif port covers the first loop only, without the giant (plan Q3). The giant's quest steps and e2e rows are FL6's.

**Critical C: no** (GDScript UI, quest data, tests). Builder: Sonnet 5.5. Worktree `/home/diego/Desarrollo/cpore-wt/first-loop-5`, branch `game/first-loop-5`, from main. Part A may start beside FL3; Part B after FL4 merged.

## Tracker test FL5 (owner)
- **How:** new game on the grey box, play until your first evolution without help, and rate: fun 1–5, did you know where to go, did you see something you wanted to reach (A156). Then the same on Star massif.
- **Pass if:** first fight (with your siblings) within 1–2 min, first friend near 5 min, a second grazer after sending a sibling home, raider nest broken and first evolution with the spines by 10–12 min; befriend skills and gifts are at the bottom like the attacks; you could do friend and nest in either order.

## Part A: bottom bar (A143, A156)
1. Befriend mode shows the four skills and the gifts as icons in the bottom bar (`godot/ui/verb_bar.gd`, attack-bar layout), not as petals on an arc above the target (`godot/ui/petals.gd`, `target_marker.gd`). Same keys 1–4; gifts on 5–8 or a second row (pick one, show a capture). Keep the cooldown refill from bottom to top (A142).
2. The leader's call: three or four note icons above the bar, lit one by one as the call plays (event 36/4), then each answered note ticks green or red. Ease-out, ≤ 250 ms, press scale 0.97, no animation on keyboard actions, never from scale 0 (AGENTS.md UI motion).
3. Nest hp bar over the raider mound when targeted; a raid cue (short text and minimap ping) on 35/0; egg count change shown on 35/1 and 35/3.
*Tests first* (`test_first_loop.gd`, actions suite): befriend mode puts N buttons in the bottom bar and none on the arc; call icons follow events; no layout change in Attack mode.

## Part B: the quest and the e2e
4. `godot/game/data/quests/first.json` → chain "First loop": `egg_back` (or the raiding scout killed), `friend` (a grazer in the pack), `recruit` (two grazers in the pack: the card hints "send a sibling home" when the slots are full), `nest` (`nest_broken`), `evolve` (`evolved` with `pua` owned). Friend+recruit and nest complete in either order (the card shows both after step 1); DNA rewards as today's chain. New `quest.gd` condition types with unit tests. Old chain moves unchanged to `second.json` ("Further": dig, wings, fire), offered after `evolve` until FL6 lands; FL6 moves the offer to after `pass_crossed`.
5. `first_loop_e2e.gd` complete (plan §8): seeds 1/7/42 × `order=friend_first|nest_first`; per-run line with `recruit`; the bands up to first evolution enforced (FL6 adds the giant rows); replay hash equal; saves `godot/scenarios/creature/after_first_loop.cpstate` from seed 1.
6. `first_quest_e2e.gd` runs "Further" from that snapshot; `make godot-first-quest-e2e` stays green; `make godot-loop-duel` unchanged.
7. **Star massif after the grey box (A158):** once the grey-box runs pass, the same e2e runs with `island=star` and the same bands up to first evolution (no valley, no giant there: plan Q3); the nest sites come from FL1's placement on Star massif (fix there what FL1's report flagged). The default island for new games switches to `star` only after the owner marks the grey-box run Passed. If exploration X2 has changed the grey box meanwhile, re-run on it first.

## Gates
`make test`, `godot-test`, `devtools`, `actions`, `play-test`, both e2e on 1/7/42, soak 5 min. Software GL (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`), `--audio-driver Dummy`, `timeout`, `nice -n 10`. Evidence: `docs/evidence/first-loop/fl5-bar.jpg`, the 6-run timing table in the commit message. Commit WIP before stopping.
