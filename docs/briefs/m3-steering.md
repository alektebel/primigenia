# Brief: M3 steering round trunks (plan by Opus; gates of the M3 row)
State (report of 2026-11-25): routes 286/293/290 of 294 on seeds 1/7/42 (B1: 294 each), e2e seed 7 never completes befriend. All else passed; make test not re-run end to end.
Seeds 1 and 42: bodies of radius 4 m pinned in contact with ONE isolated trunk (contact distance 4 + 0.41 m), follower oscillating between two points 1.4 m apart; replans give the same route.
Seed 7: route shard-2 -> nest fails also with trunks and cover off. e2e seed 7: player at (142, -77), GO active, speed about 0, 9 m from the target.
Plan, in order; stop and report if a step contradicts it:
1. Baseline first. Run routes and e2e on seeds 1/7/42 on claude/v0.1-restore. Anything that fails there is not M3's: report it, don't fix it here. For seed 7 bisect M3's commits; check the moved shards (nest/trunk clearance rule) as the cause of the seed-7 trip.
2. Planner/follower agreement. One function gives the clearance (body radius + trunk radius + margin) and BOTH the A* cell test, the string-pulling line-of-sight and the local slide use it. Cells are 7.8 m: a trunk inside a free cell
   is invisible to the cell test, so straightened segments must be swept as capsules against the trunk hash and bent round the trunk with a tangent waypoint (chosen side fixed until passed: no flip-flop).
3. Local avoidance. In contact and blocked: commit to one side per (trunk, order), deterministically (cross product of heading and trunk offset; tie = lower id), until the trunk is behind. No RNG draw.
4. If a gap is truly too narrow for the body, the plan goes another way or ends with the existing blocked reason; never an endless GO.
5. e2e seed 7: find why speed is 0; add it as a C test (position, body, target from the log).
Rules: fixed-point determinism, no event id, snapshot stays 16, CP_STAGE_VERSION stays 4, no test weakened, with no trunks the paths are bit-identical to today.
Gates: routes 294/294 and e2e 31/0 on 1/7/42 (minus what step 1 proves is on main), nav-test time no worse than +10%, make test end to end, godot-test, devtools, actions, soak, play-test.
