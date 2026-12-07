# Brief: movement eval (random creatures × terrains)

Owner, 2026-12-07: "perhaps for the movement we can make something like an eval ... randomize the creature and then test it across various terrains (swimming, trotting, running, ragdoll, slopes, difficult terrain, jump, etc)".
Decision: A215 (body-first movement). Pillar: the creature feels alive and any body the player builds moves well (`docs/VISION.md`).
Tracker test: **M9.1 Movement eval**. Pass: one command gives a body × course table, the worst cases come with pictures, and two runs of the same code give the same numbers.

This extends the existing L0 scorecard (`godot/devtools/zoo/loco_score*.gd`, `make godot-loco-score`, `tools/loco/compare.py`, 7 bodies × 5 courses); it does not replace it. Read `.claude/skills/cpore-motion/SKILL.md`, `docs/canon/MOTION.md` §5, `docs/briefs/loco-score.md` and the scorecard code first.

## Step 0: take stock (write it in the result note before building)
What the zoo can stage today and what it cannot: water and swimming, jumps and falls, rough ground, cross slopes, a shove, death. Where a creature genome can be generated at random (creator rules, `zoo_genomes.gd`, the 15 canon builds). Anything that cannot be staged without game or core changes is **listed as not covered**, not faked.

## Build (devtools and tools only; no change under `core/` or to game behaviour)
1. **Bodies.** A seeded generator of valid creatures (leg count 0-8, leg length, body length, mass, neck, tail, arms, wings if supported, some lopsided), obeying the creator's own rules. Three sets: `fixed` = the 7 zoo bodies + the 15 canon builds; `bank` = 60 random bodies from a fixed seed list (the same every run, so runs compare); `fresh` = N bodies from a new seed (catches tuning to the bank). The seed and genome of every body are saved so any case can be replayed alone.
2. **Courses.** Existing five plus, as far as step 0 allows: steady walk, trot and run on flat; start-stop; slope up, down and across; rough ground; steps; shallow water into swimming; jump and fall; shove; death (ragdoll, once A213 exists: leave the hook, mark it not covered).
3. **Checks, in three groups.**
   - *Broken (target 0, counted per case):* a foot under the ground or floating in stance; foot slide in stance over 3 cm; knee flip or over-stretched leg; legs crossing or passing through the body; body through the terrain; a frame-to-frame jump (acceleration spike) in body or foot; stalled or stuck; visible body more than 0.25 body length from the core (A215.3); NaN.
   - *Plausible (scored 0-1 against a stated law or reference, each with its source or marked a starting value):* gait matches the Froude number; duty factor and cadence scale with leg length; flight phase in a gallop; the centre of mass stays over the supporting feet in a walk; bob, roll and pitch sizes; lean in a turn against v·ω/g; start and stop times grow with size; on a slope the body tilts and does not crouch more; swimming keeps the body at the waterline with a rhythm that follows speed; a jump has a crouch, an arc and an absorbed landing.
   - *Taste:* not scored. The eval only picks the clips for the owner (see 5).
4. **Output.** `docs/evidence/loco/movement-eval/<label>/`: `summary.md` (one table body × course with broken count and plausibility score; totals per check; the 10 worst cases), `cases.json` (everything, for `compare`), and for the 10 worst cases a JPG contact sheet each (software GL). `tools/loco/eval_compare.py <a> <b>`: what got better, worse, newly broken.
5. **Owner sample.** A command that renders N cases (half worst, half random) as side-by-side before/after sheets for a blind vote.
6. **Make targets.** `make godot-motion-eval` (fixed + bank, headless, no pictures: report the wall time; aim under 10 min, say so if not) and `make godot-motion-eval-full` (adds fresh and the pictures). Not part of `make test`.

## Numbers that prove it
- Two runs on the same commit give identical `cases.json` (report the diff: must be empty, or explain exactly which values are not deterministic and round or exclude them openly).
- A run on today's main is committed as the baseline (`label=baseline-<hash>`), with honest totals: how many cases broken, by which check.
- Each "broken" check is shown to fire: one planted fault per check in a test (for example a foot offset under the ground) is caught. Tests in the devtools suite.
- Wall time of both targets, and the count of cases not covered and why.

## Rules
`AGENTS.md` applies in full. Worktree `/home/diego/Desarrollo/cpore-wt/motion-eval`, branch `tools/motion-eval`. Software GL only for pictures (`LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a ... --rendering-driver opengl3`), otherwise `--headless`; always `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first. Kill only by recorded pid; never `pkill`/`killall`. No installs, no pushes. Do not loosen a threshold to make the baseline look good: a bad baseline is the point. Commit WIP before stopping. Write `docs/briefs/motion-eval-result.md`. Do not merge.
