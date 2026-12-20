# EV-3: the proof extended to save / continue and to the nest editor; the owner could not leave the editor

Pillar: your body (the editor) and trust in the build. Decision A241.4 (level-1 proof backs the alpha). Tracker test: EV-3 (`make proof` covers save / continue and the editor and passes; the owner leaves the editor every time in their next play). Branch `eval/proof-save-editor`, worktree `/home/diego/Desarrollo/cpore-wt/proof-save-editor`, from main.

**Why:** the owner (2026-12-20), asked whether to extend the prologue model: "si, amplia el modelo a guardar y continuar y el editor. tambien no me dejaba salir del editor por cierto". Read `docs/briefs/prologue-proof.md` and `docs/briefs/prologue-proof-result.md` first: same method (a small model in Python explored in full, every rule citing the code it abstracts, a tie-in that runs the real game and checks it does what the model says, a known bug that the proof must catch), same honesty about what a model proves.

## Part 0, first: the owner could not leave the editor
A real report, cause unknown. The owner played the package of 2026-12-19 (before the editor pass, ALPHA-4, now on main); `make godot-editor-exit-test` passes 37/0 on main, so either that test misses the owner's case or ALPHA-4 fixed it by accident. Find out which.
1. Read the owner's notes of that play in `~/.local/share/primigenia/feedback/notes/20261219-*/` (note.json, screenshot.jpg, crop.jpg, scenario.json; read only, never commit) for anything in the editor: what was on the body, the DNA shown, the messages.
2. Enumerate every way to leave the nest editor (button, key, Escape, the pause menu, finishing the first growth, cancelling) and every condition that refuses it (not enough DNA, an invalid body, a required part missing after A244's starter of mouth and legs only, a part being dragged, a modal open, the tutorial step waiting for something, the song screen, a quest task that demands the spines). For each: is there always a visible way out, and does the refusal say what to do?
3. Reproduce the owner's state as closely as the notes allow, on the commit of the package they played (`git log` around 2026-12-18/19; build nothing for the GPU, headless or software GL only) and on main. Say plainly whether you reproduced it. If you cannot, list the candidate causes in order of likelihood and what each would have looked like on screen.
4. Fix what you find. Rule to hold from now on: **the player can always leave the editor** (cancel returns the body as it was on entering, at no cost), and a refusal to confirm always names the reason and what to do. Add the owner's case to `editor-exit` tests.

## Part 1: the editor in the model
Model the nest editor as states and events: enter (from the nest, from the first growth of the quest, from the menu if any), add / remove / move a part, DNA balance, undo, confirm, cancel, the refusals of Part 0, and what the quest reads afterwards (`evolved`, `part_owned`). Prove, by full exploration:
- from every reachable editor state there is a path out (cancel) and, when the quest needs it, a path to a body that confirms;
- confirm never leaves DNA negative, never loses a part the player owned, never produces a body the sim refuses to walk or eat with (A244: a body without a mouth or legs; what happens to a body with no eyes);
- cancel restores exactly the entry state;
- the prologue's "no dead end" still holds with the editor's states added (for example: spending DNA on other parts before the spines, removing the mouth, entering the editor with the egg stolen or mid-raid if the game allows it).
Tie every rule to the real code with cases run on the real editor and core, as `tests/test_prologue_tie.c` and `godot/game/tests/prologue_quest_tie.gd` do.

## Part 2: save and continue in the model
Model: save points (when the game writes, autosave and manual if both exist), quit, continue, new game over an old save, a save from an older version (`Scenario.state_is_old`, fixed on main after it called every save old), a save made at each quest step, in the editor, mid-raid, with the egg on a scout, on the ground, in the mound, during the song screen, at the end card. Prove:
- **continue returns a state the model already reaches** (no state that only exists after a load), so "no dead end" carries across save / continue;
- quest progress, eggs, pack, DNA and owned parts after continue equal those at the save;
- a save at any reachable state can be continued, or is refused with a message and the game still starts (never a broken menu);
- nothing the quest's `_remember` keeps only in memory is lost by a save / continue (this is the likeliest real bug: check every remembered flag, such as `egg_back`).
Tie-in on the real game: for each class of state above, save, restart the process, continue, compare the state hash and the quest facts. Snapshots are exact-version POD with no migration (AGENTS.md): do not add a snapshot number or an event id; if a fix needs one, stop and write the options.

## Rules
AGENTS.md (headless or software GL, `--audio-driver Dummy`, `timeout`, `nice -n 10`, kill only your own pids, never pkill). Findings in the game are confirmed on the real code and listed; fix the ones that are small and inside one system, with a test; for the others write the options. Do not weaken a property to make the proof pass: a property that fails is a finding. `make proof` must stay under about 3 minutes; say the state counts. Other agents run suites on this machine (branch `game/alpha-no-dead-ends` changes the prologue rules: merge main again before your final run and note which rules of the model moved).

Suites: `make proof`, `make godot-test`, `make godot-nest-edit-test`, `make godot-editor-exit-test`, `make godot-studio-test`, `make godot-first-quest-e2e`, `make godot-alpha-release-test`.

## Report
`docs/briefs/proof-save-editor-result.md`: Part 0 first (reproduced or not, cause, fix), then what was modelled, state counts, properties proved, findings with their real-code confirmation, the tie-in table, what the model does not cover, and a Handoff section kept current. Commit as you go. Do not merge into main.
