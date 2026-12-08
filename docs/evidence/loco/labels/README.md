# Movement labels, seed set (tracker M10.1)

What the owner has already said or picked about creature movement, one judgement per line in `seed.jsonl` (59 lines, 2026-11-15 to 2026-12-07). Only the owner's own words or picks: in-game notes, in-game answers, typed messages in the local Claude sessions, and lab picks recorded in DESIGN.md. No agent opinion, nothing of my own judgement. Check with `python3 tools/loco/labels_check.py`.

## Schema
`id, date, source{kind: note|answer|design|transcript|evidence, ref}, verdict good|off|mixed, where[], action, creature, quote (<=200, verbatim), build, replay, replay_confidence exact|close|none, still_true yes|no|unknown, note`.
- `where`: feet, legs, body, head, turn, start_stop, timing, contact, pose, other. Style picks use `other` (the owner picked a whole gait, not a part).
- `ref` for transcripts is `session <first 8 chars of the session file>:<line>`. For an answer, `answers.jsonl <question id>`; for a note, the note id.
- `design` lines are lab picks the owner made by clicking (no typed words exist); the quote is the variant name from the lab as recorded in DESIGN.md.
- `still_true` is `unknown` on every line: no later owner statement says a given complaint is fixed. Fixes by agents are named in `note`, they do not count.
- `replay` is `zoo-startB:<course>` (`--zoo-case=`) only where the body was starter B for certain (answers, 2026-11-22 lines) and the course matches by action; every replay is `close`, none is `exact` (the clips differ from what the owner saw, and notes carry no tick that maps to a course).
- Duplicates: the walking-slowly-to-attack note 4f8fe4 (11-23) and the sprint-charge message (11-25) are one line; the second source is in `note`.

## Counts (59)
- Verdict: off 34, good 24, mixed 1.
- Source: transcript 46, note 7, design 4, answer 2.
- Action: walk 28, run 8, bite 7, other 7, turn 2, slope 2, jump 2, hatch 1, dig 1, dodge 1.
- Where (a line can have several): other 32, timing 14, legs 6, turn 4, body 4, pose 3, start_stop 2, feet 1, head 1, contact 1.
- Replay: none 48, close 11.

## The ten complaints that come up most (off or mixed lines; my grouping, count of lines)
1. Too slow / not dynamic (6): "the creature moves too slow" (11-22), "movement feels painfully slow" (11-26), the starter "going so slow" (11-25), charge walking (11-23, 11-25), "make the game a bit more dynamic".
2. Gallop does not read (3, all 11-22/11-23): "I need to be the gallop much more notiecable", "fallop should feel more dynamic or fast", "gallop starts more dynamic or faster".
3. Legs and feet buggy (3): loop-04 answer, "the legs are not moving correctly", "the legs move too fast".
4. Walk unstable or weird (3): "movement of the creature is not so natural" (11-15), "movement is still weird" (11-26), "walks raelly unstable and weird" (11-25).
5. Clunky turns / change of direction (3): 11-16, 11-18, and flight turning (11-19).
6. General clunky movement (3): 11-15, 11-15, 11-19.
7. Legs on slopes and uphill (2): "mechanics on slopes is not good", "going uphill is weird look at its leg".
8. Robotic attack and combo animation (2): crocodile head and body together, "assembly line like".
9. Hatch and dig animation not good (2).
10. One each: starting and stopping clunky (answer), shoulders detached (note), limp ("porque cojea tanto"), jump goes in place, fights look like escaping, foes get pushed when attacking.
(Two more "off" lines are lab-variant bugs, `longer lower` on asymmetric bodies and the octopus land styles; they are not game movement.)

## What the owner called good, and when
- 2026-11-18: straight-line movement ("lineal movement is okey"), the only good word before the pickers.
- 2026-11-22: picks from the move-style pickers: starter B diagonal walk / sprawl, canter, rotary gallop, slinky stalk; A42 and longer-lower; bouncier for two-legged bodies; radial, snake, worm, slug, eel, octopus (documented cells and lazy umbrella), two-headed and chiral bodies; flight (flap-glide, wingover, flare, running landing). 16 lines.
- 2026-11-23: bite and pounce picks: lunge-bite, lunge+peck hybrid, cat pounce, low dash, hop-hop, context-attack sets A and B. 6 lines.
- 2026-12-07: "the last creature movement was already pretty good" (A218). Newest word on movement as a whole; it names no part.

## Eval checks against complaints (baseline summary of 74f4c3c6)
Eval checks: face_foe, fight_slide, windup_plant, foot_under, foot_float, foot_slide, knee_flip, overstretch, legs_cross, leg_in_body, body_in_terrain, accel_spike, stalled, far_from_core. L0 scorecard: limp_index, torso bob/roll, head pitch, foot slip, pivot_frac, min_turn_radius, stall_frac.
- Complaint with a likely check: "legs and feet" (foot_slide, foot_float, foot_under, knee_flip, leg_in_body); "legs uphill" (knee_flip, overstretch, foot_slide on slope_up/slope_down); "limp" (limp_index); "fights look like escaping" (face_foe, fight_slide, windup_plant, which exist only for fight courses); "turns clunky" (pivot_frac, min_turn_radius in the L0 scorecard, nothing in the eval gate).
- Complaints with no check: too slow and gallop not dynamic (no speed or flight-phase target in the eval), start and stop (courses exist, `stopgo`, but no check on onset time), shoulders detached, walk "unstable/weird/not natural" (accel_spike is the nearest guess, unproven), jump goes in place, attacker pushes the foe (contact), robotic combo and bite animation, hatch and dig animation.
- Checks with no complaint: knee_flip, legs_cross, foot_under, overstretch, body_in_terrain, far_from_core, windup_plant have no owner sentence behind them; 80 % of the player-met cases break something, so the labels are how to tell which counts matter.

## Proposed "where" keys for the labelling tool (six, owner's words)
`legs and feet`, `starting and stopping`, `turning`, `speed` (too slow, not dynamic), `body` (shoulders, torso, "unstable"), `timing and feel` (robotic, clunky). The seed's own keys stay as the stored values; these six are what the owner has actually said.

## Sources
Read: 28 in-game notes (list --all), answers.jsonl (5 answers, 2 about movement) and pending.json, DESIGN.md, STATUS.md, loco evidence files, the three session folders (7 files, 1 file of 184 MB streamed line by line). No tracker export exists in the repo. Not read: the tracker page itself (no network); `docs/evidence/beats/` does not exist; the web/gaitlab pages hold no saved picks.

## Uncertain
- Typed messages were taken as the owner's when the session record says `origin: human` and `typed` or `queued`; accepted suggestions and long pasted summaries were excluded.
- "the animations look too bad. iterate on them" (11-24) is left out: it follows befriend animation picks and may not be about movement.
- Lab picks recorded only in DESIGN (4 lines) carry no typed words. Whether a Copy-choices paste in a transcript is exactly the pick of the row was matched by date and variant names, not by id.
- Some old lines (web build before Godot) judge a build that no longer exists.
