# Brief: throwing arm to try out (A147), a dev-only prototype ahead of artillery A1 (docs/plans/artillery.md)
Godot only, behind Dev.enabled; no core change, no snapshot/event/part id, no damage to wild creatures, nothing saved. It must be easy to delete when A1 lands.
1. F10 > creature: "throw test" on/off. Works with any body that has arms; on one without, says so. F10 starter choice D has arms (check); add an armed flying test genome as data only if simple.
2. Hold right... NO: the right button is the camera. Use a free key (check the input list; suggest G): hold = charge ring, aim by mouse on the ground, release = throw. Pick up 0.9 s, aim 0.5 s, recover 0.8 s. Arm animation from the existing arm IK: wind up, whip, follow through; stone held in the hand.
3. Launch and flight: port the formulas of core/src/launch.c on branch sim/launch-a0 (read only) to GDScript or bind them if trivial; ranges 20-45 m. Stone collides with terrain, trunks and props proxies, rests, up to 64 stay. Dust puff on impact.
Tests: range table against the C vectors within 2 %, no stone under ground, cap 64, off by default, replay hash unchanged on/off; play-test, devtools, actions. Evidence: clip frames.

## Addition (A152)
While charging, draw the predicted arc (dotted parabola from the hand, sampled from the same integer flight steps, stopping at the first terrain/trunk hit) and a landing marker; it updates with charge and aim. Test: the arc's end point equals the real landing within 0.5 m on flat and sloped ground.
