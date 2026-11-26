# Brief: creator feel batch (A160, with A140 and A141)
Tracker test: owner opens the creator, builds a creature from the bare spine, and says it feels alive (compare with the side-by-sides in ~/Desarrollo/cpore-refs/spore-captures/compare-2026-11-26/, never commit them). Gap list and our captures: docs/evidence/creator-compare/REPORT.md.
Items, one commit each, a test or measured number for each (tests first where testable):
1. Creature reacts to the held part: while dragging, neck and spine lean toward it (limit 25 deg), head tracks it; on drop a small squash (<= 4 %, 150 ms, ease-out). Test: head yaw follows a dragged part within 0.2 s.
2. Living idle on the pedestal: pelvis sway with foot swaps every 2-4 s (feet stay planted between), breath 2-3 % in height. Measure: root/pelvis motion amplitude, feet slide 0 cm when planted.
3. Camera eases to the edited part (spine end, leg, head) <= 250 ms ease-out, back to the full view on release; pedestal radius about 1.3x the creature footprint.
4. Attach moment: larger puff (visible for >= 0.6 s), a ring flash at the joint, a pop sound (use existing UI sounds; audio stays silent in agent runs via --audio-driver Dummy).
5. Rotate/scale gizmo: larger translucent ring, thicker line, a scale grip.
6. Start from the bare spine: new creatures show only the spine; rail hidden until the first hover.
7. Finish payoff: after Done the creature turns and walks a short loop on the pedestal (existing gait), then the editor exits.
8. A140: picking the body drags the whole creature with the legs staying planted on the floor (IK), not only the spine.
9. A141: mouse wheel over a joint scales only that joint (not the whole spine); the wheel elsewhere zooms as today.
UI motion: Emil rules (ease-out, <= 250 ms, press scale 0.97, no animation on keyboard actions, never from scale 0).
Gates: creator tests (tools/creator/gates.sh), godot-test, studio, devtools, play-test. Evidence JPGs (ours only) in docs/evidence/creator-feel/ with a before/after per item.
Rules: software GL + --audio-driver Dummy, timeout, nice -n 10, no GPU flags, no installs, no pushes, kill only own pids, never commit Spore frames.
