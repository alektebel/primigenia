# Brief: slope posture, phase 2 (A116: goat for up and down; separate posture across)
1. First undo the scorecard workaround: loco_score_core.gd must not switch the knee guard off. The scorecard measures what the game does. Fix the two climb regressions (hero, giant knee_flip_frac) in the guard itself, or drop the guard where goat makes it unnecessary; 0 regressed honestly, or report it.
2. Goat, all bodies (starter, hero, hexapod, mite, 8 legs), standing and walking/running up and down 10-50 degrees: hip-ankle 0.6-0.9 (stance), none straight, belly >= 3 cm, feet flat, snout >= 5 cm off the ground, gaze ahead. Downhill must differ visibly: hind legs bent under, forelegs braced ahead, body low.
3. Across: uphill legs bent, downhill legs longer, body near level across the slope, feet flat; natural, nothing splayed. 2 versions for the owner.
4. The real face of 7b0a41 (46 degrees, Star massif): knee not in the hill (10 cm today), no leg over 0.93; and it must be visible at the game camera (18.5 m) if that is possible: if not, say so.
5. Moving: the step cycle in goat on slopes (shorter strides, higher cadence, visual only; C speed unchanged), no pops entering/leaving slopes, smoothing in time.
6. Make goat the default behind the option; flat ground bit-identical; wild creatures too (cost per creature measured).
Evidence: profile sheets per body and slope, clip /home/diego/Desarrollo/cpore-wt/_agent/goat.mp4 (software GL), probe tables on zoo and Star massif at spots where the creature really moves. Suites: loco scorecard, devtools, actions, godot-test, play-test.
