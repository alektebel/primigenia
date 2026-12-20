# ALPHA-6: what is left of the owner's play notes

Pillar: the first twenty minutes must be clear. Decision A241 (private alpha of the valley). Tracker test: AL-7 (the owner replays and no note of 2026-12-19 comes back). Branch `game/alpha-notes-rest`, worktree `/home/diego/Desarrollo/cpore-wt/alpha-notes-rest`, from main.

The owner played the package on 2026-12-19 and left 25 notes in `~/.local/share/primigenia/feedback/notes/20261219-*/` (note.json, screenshot.jpg, crop.jpg; read them, never copy or commit them). ALPHA-3 (`docs/briefs/alpha-playfix.md` and its result notes), ALPHA-4 (`docs/briefs/alpha-editor-pass.md`) and ALPHA-5 (`docs/briefs/alpha-no-dead-ends.md`, still running in `cpore-wt/alpha-no-dead-ends`: do not touch that worktree or redo its items) dealt with most of them.

1. **Account for every note.** Table in the result note: note stamp, what the owner said (their words), which task fixed it and where (file, test), verified on today's main by you (yes, how / no). Look at each screenshot, do not go by the text alone.
2. **Fix the small ones still open.** Known candidates: the food and stamina bars have no hover state or explanation; the scout taking the egg is not seen by the player; grass is too sparse (try the `grass` count at 400000 against today's value and measure frame time under software GL before and after; keep it only if the cost is stated and small). Add any other small open note you find in step 1. Each fix with a test and a before/after JPG in `docs/evidence/alpha/notes/`.
3. **Do not build the design-sized ones; write one paragraph each with options:** three verbs only (F, B, O), a progress timeline, cold at night, the wall-like mountains (already answered by the caldera plan, `docs/plans/island-design.md` §8). They go to the owner.
4. UI motion follows AGENTS.md (ease-out, at most 250 ms, no animation on keyboard actions). No gameplay number changes without a source or a "starting value" mark. Next free ids are in `docs/STATUS.md`; do not take an event id or a snapshot number without need (ALPHA-5 has taken some: check its branch).
5. Suites: `make godot-test`, `make godot-play-test`, `make godot-first-quest-e2e`, `make godot-alpha-release-test`, `make godot-devtools-test`; `make proof`. Other agents run suites on this machine: rerun a time-limit failure alone before calling it a failure.

Report `docs/briefs/alpha-notes-rest-result.md` with a Handoff section kept current. Commit as you go. Do not merge into main.
