# Brief: plan for body-first movement and beat-by-beat mechanics (planning only)

Owner, 2026-12-07: the attack and befriend mechanics "are being hard to get right", and movement should be "something more realistic than just setting up the feet procedurally". The owner approved: movement first, body-first; then the bite, beat by beat; and a GPU trial to measure real animals from video.

Pillar: read `docs/VISION.md` and name the pillar this serves in the plan.
Tracker test it advances: the motion stages M0-M6 (`docs/research/procedural-locomotion.md`); propose new tracker rows where none fits.

## Deliverable
One plan, `docs/plans/body-first-motion.md`, plus a result note `docs/briefs/body-first-motion-plan-result.md`. No project code. Commit both to this branch (`plan/body-first-motion`, worktree `/home/diego/Desarrollo/cpore-wt/body-first-motion`).

## Part 1: take stock (short, with facts)
Read `docs/canon/MOTION.md`, `.claude/skills/cpore-motion/SKILL.md`, `docs/research/procedural-locomotion.md`, `docs/decisions/holds/motion.md`, `docs/briefs/{loco,loco-score,l1-posture,run-gait,speed-gait,gait-lab,gaitopt-codex}.md`, and the branches `tools/loco-score`, `anim/gait-lab`, `anim/speed-gait`, `anim/physics-body`, `loco-run-gait`, `tools/gaitopt` (`git log`, `git diff --stat` against main; do not check them out).
State, per item: what is merged on main, what sits unmerged, what failed and why. State how the body is driven today in the Godot rig (which script decides hip and shoulder height, roll, pitch; whether feet are planned first and the body follows) and how the C core produces root motion (acceleration, braking, turn rate, pivots: files and constants).

## Part 2: the body-first design
The idea to plan: the body is driven first by a simple physical model and the feet land where that body needs support.
- Body model: spring-mass or inverted-pendulum per girdle (hips, shoulders) for bob, roll, pitch under acceleration, lean into turns; scaling with leg length and mass (Froude number for gait change, duty factor against speed). Cite sources for every formula and number, or mark it as a starting value with the test that checks it.
- Feet as a consequence: foot placement from the body's support need (capture point or similar), not from a fixed cycle alone.
- Root motion in the C core: acceleration, braking and turn radius by size and speed, to remove pivoting and sliding. This is gameplay: say what changes for determinism, snapshots (next free 24), combat ranges and AI, and which decisions in `docs/decisions/register.json` it touches (`python3 tools/decisions/check.py impact <id>`).
- Physics only for loose parts and for the death ragdoll (A213).
- Must work on every body plan (starter, biped, hexapod, legless, long neck, centipede, the 15 canon builds). Say plainly where the model does not apply.
- Compare against at least two alternatives (keep the current planner and tune it; motion matching on retargeted data) and say why they lose or win.

## Part 3: real-animal data trial
Owner said yes to using the GPU for a trial. Plan it: which clips (what is in `~/Desarrollo/cpore-refs/videos/`, what is missing), which tools (SAM 2, SuperAnimal / DeepLabCut, or lighter), what must be installed (installs need a separate owner OK: list them exactly, with size), GPU time, and what comes out (footfall timing, duty factor, bob and roll amplitudes per gait) into `docs/research/loco-reference.json`. Check `docs/RESOURCES.md` for verdicts already given. Never commit clips.

## Part 4: stages
Small stages, each one owner-judgeable in the zoo or arena: one stage, one visible change, 2-3 variants for the owner to pick between, the scorecard metrics that must move, the tracker test, who builds it (Sonnet or Codex), rough size. First stage must be buildable without the animal data.

## Part 5: the beat method for the bite
One page: how the same method (one beat, one card; rule in grey-box first, look second; variants; lock in the register; freeze the rest) applies to the bite chain, using the 9 FIGHT beats in `godot/devtools/arena/arena_checks.gd` and the rule cards on branch `devtools/rule-cards` (`data/rule-cards/cards.json`). List the beats in build order and what each card must state. Befriending follows the same way later; do not plan it now.

## Rules
`AGENTS.md` applies. Plan only; no Godot runs are needed. If you run anything, software GL, `--audio-driver Dummy`, `timeout`, `nice -n 10`; kill only by recorded pid. Plain, short language; the owner reads the plan. End with the questions only the owner can answer (at most 5).
