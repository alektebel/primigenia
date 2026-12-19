# integrate-backlog result (branch integrate/backlog-3)

## Handoff
- Merged, in order (all `--no-ff`): `art/fossils` 58cbd3d7, `tools/movement-label` 89eb35ae, `lab/blobs` 3abb7cbe. Main base c1bf0934. None merged into `claude/v0.1-restore`; planner does the fast-forward.
- Conflicts: only `godot/game/stage/part_nodes.gd` (fossils). Kept main's behaviour (no Label3D, A238 `stage_ui` marks the find; `markers = {"mesh": mesh}`) plus the new fossil models; dropped the old spike cones the models replace.
- Auto-merged `godot/game/main.gd` (both `--label` and `--blob-lab` used raw `OS.get_cmdline_user_args()`): changed both to `CliArgs.user_args()`, so a release build drops them. `alpha_release_test.gd` now lists `--label` and `--label=fight` among the dropped dev flags. Not changed: `label_mode.gd:93` and `lab/blobs/blob_lab.gd:62` read the mode value from raw args, but they are reachable only through main.gd.
- Size added (changed/new files): fossils 3.8 MB (21 files), movement-label 0.6 MB (19), blobs 15.9 MB (395). No file over 5 MB, no video, no PNG, nothing under art/reference, no Spore capture, no feedback/.
- Suites on the merged tree: godot-test 4623/0 (main 4616); godot-play-test 251/0 (251); first-quest-e2e 27/0, final hash a57d2965db48b3a6 (unchanged); alpha-release-test 32/0 (32); devtools-test 6791/0 (main 4339 in alpha-fix-all-result, blob tests add the rest); studio-test 909 + editor pass 300, 0 failures (no main number recorded); make proof OK; decisions check OK (246 decisions, 0 stale); `tools/loco/test_labels.py` 0 failures; labels_check OK.
- `make -k test`: started in the background, still running when this was written (log in the scratchpad `ib/test.log`). Known red: `tests/test_routes.c:79`.
- Next step: read the end of that log for failures other than test_routes; then report to the planner.
- New launch flags: `--label[=...]`, `--blob-lab[=...]`. Both go through CliArgs and are dropped by release builds (alpha_release_test covers it).
