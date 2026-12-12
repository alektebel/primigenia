# pointer-calm: a calm fight screen, and E that works (branch game/pointer-3)

Pillar: core loop playable (A227). Decision **A238** (text in `/home/diego/Desarrollo/cpore/docs/DESIGN.md`, last row). Tracker test **PF-2**.
Source: the owner played `-- --arena=pointer:raid` on build 628d87f0 and left two notes. Read both, with their screenshots, before anything else:
- `feedback/notes/20261212-135729-0d0b3c/` (in this worktree, never commit `feedback/`): "combat is too chaotic, dont set animations of the range of the attack. health bars are ok". The screenshot shows, on top of five creatures: an orange ring under each foe, a wedge, a large orange arc, green friend shapes, the old face-off action bar (1 / Space / 3 / 4 with Q and E turn buttons), a second floating "Espinodo" label with its own bar, and 22.7 fps (p95 95 ms) on an RTX 5060.
- `feedback/notes/20261212-135614-b90a05/`: "e doesnt work. better than text, could be cool an exclamation mark". The screenshot shows the prompt "E: examine the spined fossil" at tick 252, mode island, quest step egg_back.

GDScript only. **No C changes, no snapshot or event changes.** The opening rule stays as it is in the core.

## What to build
1. **No ground marks for attack range in the pointer fight** (`godot/game/island/pointer_fx.gd`, `godot/game/player/pointer_feel.gd` and whatever else draws them): remove foe wedges, foe rings, the open ring, the player's charge ring or arc, and any other ground shape that shows a range. Delete the code rather than hiding it behind a setting.
2. **How a strike reads without them:** from the foe's body. At wind-up start the foe gets one short flash (starting value: 0.12 s, warm tint). An opened foe gets a held tint for as long as it is open (starting value: pale, 35 % mix) and keeps its existing sound. No new shapes on the ground or floating icons.
3. **Health bars stay**, exactly one per fighter. Find why the screenshot has more than one bar and label per foe (the floating "Espinodo" at the right with its own small bar, and stacked bars above) and remove the duplicates. Keep hit numbers and the small marker over the targeted foe.
4. **The face-off action bar must not show in the pointer fight** (the 1 / Space / 3 / 4 row, the Q and E turn buttons, the big arc). Find out why it shows now; say in the result note whether it was showing since pointer-3 or came back with the friends merge.
5. **Friend lines:** show a friend's line only for 0.6 s when it takes or changes a target, then fade (≤250 ms, ease-out). "z z" and "!" marks for friends stay.
6. **E does not work:** reproduce the fossil prompt from note b90a05 (its `scenario.json` and `scenario.cpstate` are in the note folder) in a scripted run, find the cause and fix it. Check every other E action in pointer mode (shards, parts, nest edit, egg pick-up) and list what you found. Pointer mode must not swallow keys it does not use.
7. **Prompt as a mark:** an interactable in reach shows an exclamation mark above it in the world instead of the centred text line. Hovering the mark with the cursor shows the action name (the text the old line had, without the "E: " prefix). E interacts; in pointer mode a left click on the marked object also interacts and must not also issue a move order. Applies with pointer mode on and off. UI motion rules: fade in ≤250 ms ease-out, never from scale 0, no animation on the key press itself.
8. **Frame cost:** the fight ran at 22.7 fps on the owner's GPU. You cannot measure GPU time here; measure the CPU ms per frame of the fight UI and effects (headless, raid with two friends) before and after, and remove per-frame mesh rebuilds you find. Report both numbers.

## Tests
- Extend `godot/game/tests/pointer_fight_test.gd`: no range mesh exists or is visible during a fight; one bar per fighter; face-off bar hidden in pointer mode; friend line visible ≤0.6 s after a retarget and hidden after; E interacts at the fossil in pointer mode; the mark shows in reach and hides out of reach; a click on a marked object interacts and gives no move order.
- If an existing assertion must change, list each one with the reason in the result note.

## Checks before you stop
`--check-only` on changed scripts; `make godot-test`, `godot-devtools-test`, `godot-play-test`, `godot-first-quest-e2e`; `python3 tools/decisions/check.py check` after merging main (`claude/v0.1-restore`) into the branch. `make -k test` only if you touched anything outside `godot/` (you should not).
Stills (JPG, `docs/evidence/fight/pointer/`): the raid mid-fight with two friends (compare with the note's screenshot), a foe in wind-up, an opened foe, the mark over the fossil with and without hover.
Write `docs/briefs/pointer-calm-result.md`: what changed, causes found for items 3, 4 and 6, counts, frame numbers, what is unverified. Commit everything; clean tree.

## Machine rules (hard)
Work only in `/home/diego/Desarrollo/cpore-wt/pointer-3`. Software GL only (`LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a … --rendering-driver opengl3`) or `--headless`; always `--audio-driver Dummy`, `timeout`, `nice -n 10`. Kill only processes you started, by recorded pid; never `pkill`, `killall`, `kill $(pgrep …)`. No installs, no pushes, no merges into main. Never commit `feedback/`.
