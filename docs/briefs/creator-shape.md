# creator-shape: where must the body-shape handles stop?

Branch `test/creator-shape` from f38cd2bc (`fix/creator-solid`), worktree `/home/diego/Desarrollo/cpore-wt/creator-shape`. New test files, docs and evidence only: no existing file is edited.

**Why.** A261 (owner 2026-12-24): the alpha player reshapes the body (spine length and curve, thickness along it, leg length). Free of DNA, looks only; each handle stops, without a word, where the creature could no longer walk, turn or bite properly; placed parts stay on their spot of the skin; siblings and later eggs take the shape on evolving. Nobody knew what the creator allows today or where the safe limits are. Pillar: the creature is the player's own.

**On-screen text added:** none.

## What is delivered
1. Facts with file and line: every shape control today, its limits, DNA cost, what the C core reads of the shape, how the family gets the body.
2. A seeded sweep that builds bodies through `studio/model.gd` (the functions the handles call), and measures each one.
3. The range of each control where everything passes, the first thing that breaks beyond it, the interactions, a limit table (every number a starting value with its test).
4. The sweep as a test: short default run, long mode. Contact sheet of the extreme allowed shapes and the first failing ones.

## Checks per body
| Check | Tool |
|---|---|
| stands: soles on the ground, belly clear, no part under the ground | posed rig at rest |
| legs through each other or the belly; mouth, tail, parts through the body: idle, walk, run, turn, arc, back, 12 % slope, bite, sing | `devtools/collide` checker (`make eval-collide`) |
| walk, trot, turns, climb at 85 % of the C climb grade: foot slide, float, overstretch, crossing, leg in body, stall | `devtools/zoo/motion_eval_core.gd` (movement scorecard) on the real C world |
| bite and eat: the mouth reaches a target at head height and on the ground | posed rig, C reach |
| parts: distance from the skin, drift along the body, mirror | rig anchors before and after |
| what the core reads: radius, grip, safe drop | `CporeWorld` profile |
| camera and editor view | rest box against the editor's frame |
| valley: steepest slope, pond, nest, egg theft, first quest | trap sweep and first-quest bot on a few extreme shapes |

A body fails when it has a fault the unchanged body does not have.

## Rules
Headless, one Godot at a time, user data inside `build/`. Golden before anything: 4015 `013f320e700c9997`.
