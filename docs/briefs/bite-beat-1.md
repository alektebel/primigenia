# Brief BITE-1: the wind-up, as one beat card with variants

Owner, 2026-12-07: attack and befriend "are being hard to get right"; movement "was already pretty good", the work is "to unlock the rest of the core loop in attacking or befriending". Method (A215.8): one beat at a time, one card per beat; rules with grey models first, look second; 2-3 variants the owner picks live; the picked beat is locked in the register; everything else frozen. Order (A215.9): windup first.
Plan: `docs/plans/body-first-motion.md` §5 (read it). Pillar: a face-off you can read (`docs/VISION.md`, name the pillar in the result note).
Tracker test: **BITE-1 The wind-up reads**. Pass: in `--arena=fight`, on the wind-up card, the owner sees the bite coming every time, in grey-box and in full look, can switch the variants live, and marks one.

## What to build (devtools + data; visual layer only if a variant needs a pose; **no change to combat numbers in `core/`**)
1. **Beat cards.** Extend the rule cards (`data/rule-cards/cards.json`, `godot/devtools/arena/rule_cards.gd`, on main) with two fields, `beat` (the id in `godot/devtools/arena/arena_checks.gd`) and `variants`. Add a deck `--arena=beats:bite` that stages the FIGHT arena with one card open; only the `windup` card is filled in this task, the other eight are listed as "locked until the one before is picked".
2. **The windup card states** (read every number from `core/src/combat.c`, `core/include/cpore/combat.h` and the register; cite file and line; do not trust this brief's numbers over the code): the decision rules it rests on (A164.5, A71.1 or what the register says now: `python3 tools/decisions/check.py impact A164`), wind-up length in ticks and ms, turn rate during the wind-up, what the foe and the player can do during it, and what stays frozen.
3. **Grey-box mode** (toggle on the card): both fighters drawn as plain capsules with a facing mark, no creature art, no particles; the wind-up shown only by a simple tell (the capsule tints and leans). The owner judges timing and distance alone.
4. **Live probes on the card:** `windup_ms` (measured from C events, expect the table's value), `tell_ms` (time from the first visible change of pose or tint to the active tick, expect ≥ 200), the gap between the fighters at wind-up start and at the active tick, and how often the owner's dodge beat the bite in this session (count / tries).
5. **Variants of the look** (full-look mode, switchable live on the card, default = today's): crouch / draw-back / both. Visual only; they must not move the hit, the reach or the timing. If today's animation system cannot express one, say so and offer the nearest.
6. **Practice loop:** on this card the foe repeats approach → wind-up → bite every few seconds so the owner sees the beat 20 times in a minute; a key slows time to 0.5× and 0.25×.
7. **Marks:** Y / X / N as on the rule cards, plus the chosen variant, saved and printed (`BEAT_CHECK windup <mark> <variant>`), importable with the existing `owner-marks` path.

## Numbers that prove it
- `windup_ms` on the card equals the C table (state both); `tell_ms` reported per variant, measured, not assumed.
- With every variant, the C event log of a scripted fight (same seed, same inputs) is identical to today's: the look does not change the fight.
- Devtools suite passes with new tests for: the deck opens, grey-box toggles, variants switch, probes read, marks round-trip. `make test` unchanged (no C change).
- JPG stills in `docs/evidence/beats/bite/`: the card in grey-box, and one strip per variant showing the wind-up frames.

## Rules
`AGENTS.md` applies in full. Worktree `/home/diego/Desarrollo/cpore-wt/bite-beat-1`, branch `combat/bite-beat-1`. Software GL only for pictures (`LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a ... --rendering-driver opengl3`), otherwise `--headless`; always `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first. Kill only by recorded pid; never `pkill`/`killall`. No installs, no pushes. UI motion follows the Emil rules in AGENTS.md. Keep the card readable: the last rule-card screen was plain debug text stacked over the scene; give this card its own panel with a clear title, the rule, the probes and the keys, not overlapping other help text. Commit WIP before stopping. Write `docs/briefs/bite-beat-1-result.md`. Do not merge.
