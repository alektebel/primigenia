# Brief B1: the body leads in starts and stops

Plan: `docs/plans/body-first-motion.md` (read §1.2, §2.1-2.3, §2.6, §2.7, §4.1 first). Decision: A215. Canon: `docs/canon/MOTION.md` (§5 is the review checklist). Skill: `.claude/skills/cpore-motion/SKILL.md`.
Pillar: the creature feels alive and has weight (see `docs/VISION.md`).
Tracker test: **M7.1 Starts and stops have weight**. Pass: the body leans into a start and rocks once on a stop; a foot lands in front on each stop; the giant sways longest.

## What the owner should see
On start the body leans into the push and the hind feet push off behind. On stop the body pitches forward, rocks back once, and one or two braking steps land ahead of the shoulders. Big bodies sway longer than small ones. Steady walking and running look the same as today.

## Build (visual only: `godot/locomotion/`, `godot/devtools/zoo/`; no change in `core/`)
1. A per-girdle trunk state (hips, shoulders; each station on many-legged bodies): height, fore-aft lag, pitch. Each follows the C root through a critically damped spring, ω_link = c·√(g_eff/h), h = girdle height. g_eff = 9.81 × game_k² (A215.4; game_k is read live as today, `LocoGait.game_k`).
2. The visible body never lags the C root by more than 0.25 body length (A215.3): clamp, and count how often the clamp binds.
3. Foot targets move to the girdle's capture point (x + v/ω₀, ω₀ = √(g_eff/h)) **only in transients**: when |acceleration| is above a threshold (starting value, state it and the test that checks it). In steady motion the target stays today's.
4. Variants, switchable live with F10 (dev options, as other devtools do): link stiffness c = 2 / 3 / 4 (soft, medium, firm), plus "off" = today's behaviour. Default stays **off** until the owner picks.
5. New zoo course `startstop`: run, stop, run, sprint, stop (in `zoo_course.gd`).
6. Scorecard (`godot/devtools/zoo/loco_score*.gd`): new metrics `brake_steps` (feet landing ahead of the shoulders within 0.6 s after a stop), `lag_frac` (max lag / body length), and foot slip in the transient window.
Body plans: follow plan §2.7. Where the model does not apply (legless, for example), leave today's behaviour and say so in the result note.

## Numbers that prove it (per variant, bodies hero, giant, mite, trotter, hexapod, on `startstop`)
- `brake_steps` ≥ 1 for quadrupeds; `lag_frac` ≤ 0.25; `foot_slip_cm` p95 < 3 in transients; knee flips 0.
- The giant's settle time after a stop is longer than the hero's, the hero's longer than the mite's (report the three times).
- Full scorecard before and after (`make godot-loco-score`, `tools/loco/compare.py gallop-after <label>`): with the variant **off**, no metric changes; with each variant on, no canon §5 failure gets worse on the existing courses. Report every regression honestly; do not hide or retune a metric to pass.
- `make godot-loco-test` and the Godot suites you touch pass.

## Evidence
`docs/evidence/loco/b1/`: the score summaries, and one JPG contact sheet per variant of the hero and the giant stopping (side view, 8 frames), made the way `docs/research/loco_review.gd` does. JPG, not PNG.

## Rules
`AGENTS.md` applies in full. Worktree `/home/diego/Desarrollo/cpore-wt/body-first-b1`, branch `anim/body-first-b1`; work only there. Software GL only (`LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a ... --rendering-driver opengl3`) or `--headless`; always `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first on new scripts. Kill only by recorded pid; never `pkill`/`killall`. No installs, no pushes. Build the extension in your worktree if needed (`make godot`). Every new number cites the plan or is marked a starting value with its test. Commit WIP before stopping. Write `docs/briefs/body-first-b1-result.md`: what changed, the numbers per variant, what you could not verify, how the owner tries it. Do not merge.
