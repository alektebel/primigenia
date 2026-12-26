# Creator: the body-shape handles stop where the creature stops working

Decisions: A261 (the alpha player reshapes the body; six rules), A263.6 (siblings reshape only on evolving; already done on this base). Tracker test: **AL-21** (reshape at the nest), and it also serves AL-11 (the creator feels smooth). Pillar 6: "Your body, your rules. Movement looks physically right for any body you build."

Worktree `/home/diego/Desarrollo/cpore-wt/creator-limits`, branch `fix/creator-shape-limits`, from `integration/creator` at 7beaa8bb. Work only here. Do not merge into any other branch and do not push.

## Read first
1. `docs/briefs/creator-shape-result.md` on branch `test/creator-shape` (1c826c74): the survey. It holds the limits table (section 4), what to stop and what to correct (5), the family (6), the seven seams in `godot/studio/model.gd` (7) and what it did not measure (9). **Merge `test/creator-shape` into this branch first** (it adds files only; the merge was checked to be clean): you need its test library (`creator_shape_lib.gd`, `creator_shape_sweep.gd allowed()`, `creator_shape_limits.json`, `tools/eval/creator-shape.mk`).
2. `docs/briefs/creator-int-result.md` here: what the creator is today, and the list "Not checked".
3. `AGENTS.md` (machine rules, on-screen text rule).

## Step 0: finish the checks the last agent could not run
On the tip before you change anything, one at a time: `make proof`, first-steps, the studio tests, the creator score, goals, and creator-bot seeds 28 to 30. Write the counts in the result note. A red that was red before this work is listed, not fixed.

## What to build

### 1. Shape is looks only (A261.3)
Today the spine's length sets the C radius, and the radius sets speed, turning, jump, reach and the hit circle; the legs' genes set the safe fall.
- In `core/src/stage_genome.c` (`cp_stage_edit`, `cp_stage_apply`, and the evolve path if it recomputes them): the radius and the safe fall **stay those of the first body of the line** whatever the shape becomes. Grip must not change either.
- This applies to the alpha's world. Find the smallest existing sign of it in the setup (the prologue's family, the valley field) rather than adding a field. **Do not change the snapshot layout, the stage version, or add an event id.** If you cannot do it without one, stop and report; do not bump anything.
- `godot/game/island/island.gd` near line 131: the nest's scale reads the C profile's radius, not the genome's.

### 2. Every handle stops inside the box (A261.1, A261.4)
- The reference is **the first body of the line**, not the shape at the last visit and not the last evolution, so ten visits or two evolutions cannot walk past a limit. Keep that body where a save keeps it (the save's `.json` already gained one field for A263.6; a second field there is fine). A save without it uses the current body as the reference.
- Write the one missing function: from the vertebrae, against the reference, read the control values the survey uses (head out, tail out, head up, tail up, trunk count, back up, thickness whole and per vertebra, leg length). The bot uses the same function.
- At the seven seams (`bend_end`, `pull`, `add_vertebra`, `remove_vertebra`, `set_node_radius`, `scale_part`, `set_leg_joint`; and `add_part` / `remove_part` for legs) apply the table of section 4 and its two sum rules. A handle that reaches its limit **stops**: no text, no sound, no colour; the drag simply goes no further, and sliding along the limit still works where that makes sense (clamp, do not reject the whole gesture).
- Fixed in the alpha: head size, number of legs, leg thickness, knee and foot placement. A leg cannot be added or removed at the alpha's nest; choose the way that shows no new text and say which you chose, with a picture.
- **Never clamp on load.** A save made with an extreme shape loads as it is; only a moving handle is limited.

### 3. Leg length (A261.1): a control that does not exist yet
The rig makes a leg as long as its hip is high. Add `set_leg_length(dy)`, 0 to +0.20 m, all legs together, knee and foot following as in `creator_shape_lib.gd _lift`. The wheel over a leg already says it changes length: make it do exactly that and nothing else (today it changes knee, foot spread and thickness, which become fixed). No new label.

### 4. Corrections the player never sees (A261.5)
- **Parts keep their spot** when vertebrae come or go or an end moves (`_glue`): recompute each part's place on the spine so it stays on the same spot of the skin. Pairs stay mirror images.
- **Legs follow the back**: when the hips rise, the knee scales with the hip's height.

## Numbers that prove it
Every limit is a starting value; these tests are what check them.

| What | Number | How |
|---|---|---|
| Nothing leaves the box | 0 of 2,000 random gestures (across the seams and the leg control, including ten visits in a row and one evolution) end outside `allowed()` | new test |
| The box is good | short test `creator-shape` (19 bodies): 0 failures, on this tree with its bigger spikes. One fresh random sweep of 40 bodies inside the final box: list every miss with its margin; a miss more than 3 % over a threshold means the limit is tightened and the sweep repeated | `tools/eval/creator-shape.mk` |
| Looks only | the C profile (radius, safe fall, grip, speeds) is identical before and after edit, apply and evolve for 20 random allowed shapes | new C test and one GDScript test |
| Parts stay | a mid-back spike, a fore leg and a hind leg move less than 0.5 cm on the skin under every allowed change; pairs differ by less than 0.1 cm | new test |
| Old saves | a save made on 7beaa8bb loads; a save with an extreme shape loads unchanged | new test |
| Golden | first quest still 4015 `23e7fafb30158c3a` on this branch | existing |
| Bot | creator bot 30 seeds x 300 steps: 0 broken, with reshaping moves in its repertoire | existing bot, extended |
| Text | no new string on screen | the i18n table is unchanged |

## Evidence
`docs/evidence/creator-limits/` (JPG): each handle at its stop, the leg control at 0 and at +0.20, a spike that stays on its spot while the tail grows. One page for the owner at `build/parts-review/creador-forma/index.html` (not committed): one clip of at most 20 s that drags each handle to its stop, and six stills. No explanatory text on the page beyond the control's name under each still.

## Traps
- `first_loop_e2e.gd` on seed 1 `friend_first` re-saves `scenarios/creature/after_first_loop`, the golden's start. Never run it with a reshaped body, and never commit a changed scenario.
- The survey's spikes were the older, smaller ones; this tree draws weapons twice as big. That is why the short test must run here.
- The limits belong to the starter's line. Other species' bodies are out of scope.

## Machine rules (hard)
- The machine is overloaded (load over 100, swap full). Run **one Godot at a time**. A timeout or a silent death is load before it is a bug: rerun once before you debug. Report costs as counts, not timings.
- Software GL only: `LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`, or `--headless`. Every Godot run: `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first for a new script.
- Isolated user data for every Godot run: `XDG_DATA_HOME`, `XDG_CONFIG_HOME` and `XDG_CACHE_HOME` inside this worktree's `build/`. Never write to `~/.local/share/primigenia`.
- Kill only what you started, by the pid you recorded. Never `pkill` (in any form, `pkill -P` included), `killall`, or `kill $(pgrep ...)`.
- No installs, no pushes. Never commit build outputs, `feedback/`, `.codex/`, `.kimi-code/`, or anything under `art/reference/`.
- To get a built tree fast, copy `godot/bin` and `godot/.godot` from `/home/diego/Desarrollo/cpore-wt/creator-int` (read only there), then rebuild the core after your C change.
- Commit as you go, one change per commit with its decision id; `WIP:` commits are fine. Never leave a dirty tree.

## When you finish
Write `docs/briefs/creator-shape-limits-result.md`: what works, each number from the table above as measured, what was not checked, any choice you made that the owner should know (with a picture), and what the merge into `integration/alpha-candidate-5` will need. Then report in plain words, for a reader who does not program: the outcome first, numbers with their unit, no file dumps.
