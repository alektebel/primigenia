# Creator solid: hunt the weird behaviours in the in-game creature creator

Owner (2026-12-24, verbatim): "put some agents to work in order to make the creature creator experience as smooth as possible, fixating on the reference and making as sure as possible to not have weird behaviours".
This is the "no weird behaviours" half. Pillar: the body you make is the creature you play (`docs/VISION.md`). Advances owner test ED-1 (the nest editor) and ED-2 (never stuck, no free parts).
Base: `integration/alpha-candidate-4` 1a940657 (package 7). Branch `fix/creator-solid`.

## Covered before this task
| Suite | What it proves | What it leaves open |
|---|---|---|
| `godot-studio-test` | model, picking, spine chain, budget, ring, stats tile, one feature at a time | calls functions, no real input; no mixed sequences |
| `editor_monkey_test` (in `godot-editor-exit-test`) | 60,000 random calls, the player can always leave with Esc | calls the editor's handlers directly on a bare editor; checks only the exit |
| `editor_exit_owner_test`, `editor_states_tie`, `editor_screen_tie`, `proof` | exit graph, price and refusal states against the model | no mouse, no body |
| `godot-nest-edit-test`, `godot-nest-family-test` | refusal texts, first growth, E at the nest, palette = found parts | one happy path |
| `editor_eye_test`, review-feel's editor steps, `godot-first-steps-test` | an eye stays where dropped; the editor opens on the spines; the tutorial strip | one path each |
| `eval-collide`, `eval-symmetry` | finished bodies | bodies a player makes in the editor |

## Method
1. A seeded bot (`godot/game/tests/editor_fuzz.gd`) in the real valley, opened with E at the nest. It only sends window events (mouse, wheel, keys, resize); it reads the editor to know where things are, never to act.
   A seed is a list of steps made of plain numbers, so any subset can be replayed; on a break the list is shrunk and printed as one command.
2. Invariants after every step (below).
3. A tour by hand on a virtual screen: every button, tab, handle and earned part once, stills as JPG.
4. A clear bug: failing test, smallest fix at the cause, one commit each. Taste, feel or balance: listed for the owner, not changed.

## Invariants
| Id | Rule |
|---|---|
| log | no script error, engine error or warning |
| valid | the document passes the editor's validator, every number finite; the core accepts the same text |
| price | what the editor says it costs = what the core charges; balance never negative; cancel restores the world exactly |
| tx | with nothing in the hand no edit is left open, no part hidden, no ghost |
| undo | all the way back is the body the editor opened with; all the way forward is the same text |
| same | the body on screen = a fresh body built from the same text (parts, places, mesh boxes; picture in the rendered run) |
| pairs | a part off the middle has its mirror copy, at the mirrored place; `single` has one |
| seat | every part sits on the skin: neither floating nor sunk |
| camera | outside the body, the body in the picture |
| hud | Done and Cancel inside the window and under nothing, at 1280x720, 1920x1080, 2560x1080 |
| world | behind the editor nothing ticks, opens, arms or moves; there is one editor |
| exit | Esc (at most 4), Cancel and the back arrow all leave; the first click after closing works |
| after | an accepted body is the one on the player, survives save and load, stands, walks, turns, bites and sings |
| leak | 200 openings add no nodes, orphans or memory |

Time rule: the world is paused while the editor is open (`stage_ui.gd open_nest_editor`), so no raid, hunger or daylight moves.

## Not touched
Look, layout, texts, prices, what is unlocked, the reference comparison (another agent), the C core's rules, the first-quest golden. No new on-screen text.
Numbers in the tests (steps, thresholds) are starting values, checked by the runs in the result note.

# The whole task, as given (enough to continue from this file alone)
Progress and next steps: `docs/briefs/creator-solid-handoff.md`.

## Goal
Hunt weird behaviours systematically in the in-game creature creator (the editor the player opens in the valley, key E / the "Editar criatura" entry, where earned parts are added and the body is changed, then "Evolucionar"), prove each with a test, fix the clear bugs.
Another agent compares the creator with the reference at the same time (UX and feel): do not do its job. Design changes are not ours: list them. Read and obey `AGENTS.md` first.

## Setup
- Base: `integration/alpha-candidate-4` at 1a940657 (the alpha, package 7). Worktree `/home/diego/Desarrollo/cpore-wt/creator-solid`, branch `fix/creator-solid`.
- `cp -a` `godot/bin` and the needed parts of `build/` (libraries, the user-data isolation wrapper and guard scripts; not `build/ship`, `build/hostile-review-2`, `build/parts-review`) from `/home/diego/Desarrollo/cpore-wt/alpha-candidate-4`: read only, never write there.
- `godot/.godot/extension_list.cfg` with `res://cpore.gdextension`; import; probe `ClassDB.class_exists("CporeWorld")`; run suites with `make -o godot`.
- Verify the copy with the first-quest e2e: **tick 4015, hash `013f320e700c9997`**.
- Read: `docs/briefs/alpha-editor-pass.md` and `-result.md`, `editor-pass-2*.md`, `creator-flow.md`, `creator-ix.md`, `creator-score.md`, `proof-save-editor.md`, `alpha-candidate-4-result.md` (known reds, wrapper, traps); `docs/decisions/holds/` creator, look, growth; the editor's code and its tests (studio, nest-edit, nest-family, look-tuner, editor_eye_test, review-feel's editor tests).

## What to do
1. This brief first (goal, method, invariants, what is not touched), committed.
2. A seeded monkey/fuzz bot that drives the editor through the SAME input paths a player uses (mouse press/drag/release, wheel, keys, buttons), not by calling internals. Long random sequences of:
   - open/close the editor; each palette tab and part; add a part at random points on the body, on other parts, off the body, on the symmetry plane, on the belly, under the feet;
   - drag parts along and across the body, across the midline, onto limbs, onto the head and tail tips; every scale/rotate/other handle to both extremes; delete;
   - undo/redo in bursts and beyond the ends of the history; spine/body shape edits to extremes; limb edits; rename; cancel vs accept;
   - evolve with too little DNA, exactly enough, plenty;
   - rapid double clicks, drags released outside the window, keys mid-drag, resizing the window mid-drag, opening the pause menu mid-drag, saving and loading mid-edit;
   - the editor opened during a fight, during the tutorial step, as an egg is stolen, while dead or respawning, with the cinematic hooks present.
   Each seed reproducible from one command.
3. After EVERY step check invariants; log the first break with the shortest reproducing action list (shrink the sequence):
   - no script errors, warnings or engine errors; no NaN/inf, no zero or negative scale, nothing outside sane bounds;
   - every part attached to the body it claims; none floating, buried, duplicated or orphaned by undo; left/right symmetry where the rules promise it;
   - the model on screen equals the data: rebuild the creature from its saved genome in a fresh instance and compare part list, transforms, mesh bounds, picture hash at fixed views;
   - DNA spent/refunded always equals the parts' prices (no free parts, no lost DNA, never negative, cancel restores exactly);
   - undo then redo returns the identical genome; accept, save, load gives the same creature;
   - after "Evolucionar" the creature stands, walks, turns, bites and sings without errors, feet on the ground, no limb through the body beyond what `make eval-collide` allows for that body, mouth and eyes still valid;
   - camera never inside the body, never loses the creature; handles and buttons never off-screen or under panels at 1280x720, 1920x1080 and an ultrawide;
   - the UI never dead-ends (always a way to accept or cancel; Escape and the close button behave the same);
   - no input leaks to the world behind (the creature does not walk, bite or open the social ring because of clicks in the editor) and none is swallowed after closing (the first click works);
   - time and raids while editing behave as the rules say (state the rule and whether the game obeys it);
   - opening the editor 200 times leaks no nodes or memory (count nodes, orphan nodes, static memory).
4. Besides the fuzz, go through the editor BY HAND on a virtual screen as a player would (scripted real input, stills as JPG): every button, tab and handle once; every earned part of the alpha placed once at a sensible and once at a silly place. Write down everything that looks or behaves oddly even if no invariant catches it (jitter, popping, lag after a click, a part snapping somewhere unexpected, a handle hard to grab, flicker, overflowing text, something unreadable), each with a still or short clip.
5. Fix policy: a clear bug (wrong, crashing, corrupting, leaking, dead-ending) gets a failing test first, then the smallest fix at the cause, its own commit. Design, feel or balance: do NOT change; list ranked for the owner with evidence and a suggested change. Keep the bot as a make target with a short default run (for example 20 seeds x 300 steps) for the suites; before reporting run a long one (as many seeds x steps as fit in about 2 hours of machine time).
6. Re-run the suites the changes touch plus studio, nest-edit, nest-family, review-feel, goals, first-steps, first-quest e2e (the golden must not move unless you say why), `make proof`.

## Hard rules
- The GPU is the owner's: software GL only (`LIBGL_ALWAYS_SOFTWARE=1`, `xvfb-run -a`, `--rendering-driver opengl3`) or `--headless`. Every Godot run: `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only` first for new scripts. One Godot process at a time: other agents share the machine.
- EVERY Godot invocation (also `--import` and `--check-only`) has its user data inside this worktree's `build/`. Never write into `~/.local/share/primigenia`, `~/.cache`, `~/.config`.
- Kill only processes you started, by the pid you recorded. Never `pkill` (in ANY form, `pkill -P` included), `killall`, `kill $(pgrep ...)`.
- No installs, pushes or downloads; nothing on the real display. Never commit build outputs, logs, Spore captures or anything from `~/Desarrollo/cpore-refs/`. Evidence as JPG in `docs/evidence/creator-solid/`. Check `df -h /home`: stop and report under 12 GB free.
- Add no on-screen text. Every number added cites a source or is marked a starting value with the test that checks it.
- Work only in this worktree. Commit as you go; commit WIP before stopping; never bare `git stash`. The owner may be away: never stop to ask; decide and note it.

## Report
- `docs/briefs/creator-solid-result.md` (committed) and an owner page `build/parts-review/creador-solido/index.html` (pictures first, Spanish, almost no prose).
- The reply, short and plain, verdict first: how solid is the creator now? Then: what the fuzz covered (actions, seeds x steps, invariants); bugs found and fixed (one line each, with the test's name); bugs found and NOT fixed and why; the oddities list for the owner ranked by how much they hurt; suites; what could not be checked.
