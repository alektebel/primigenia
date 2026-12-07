# Brief: bring `game/song-world` up to date for merge

Owner approved merging this branch first and building the two-note repeat-the-song game on it (A220.9, 2026-12-07). It is 68 commits behind main. Tracker test: the song duel row for this branch (STATUS.md table); proof: the suites below pass after the merge of main.

1. Commit the two untracked `.uid` files (`godot/actions/test/song_capture.gd.uid`, `godot/devtools/tests/test_song_world.gd.uid`).
2. Merge main (`claude/v0.1-restore`) into the branch. Resolve conflicts keeping both sides' intent; list every conflicted file and how you resolved it. Main now has: species-id (snapshot 23, per-species tables), rule cards and the 4-stop G cycle in the arena, movement and decision tooling, new plans. Check `docs/STATUS.md` for the next free snapshot (24) and event id (40): if this branch took a snapshot or event number that main has since used, renumber and say so.
3. Fix the known gap: `island_soak` stage 1 still befriends with keys 1-4; make it use the new song input, or state exactly why it cannot and what remains.
4. Run: `make test` (only the known `tests/test_routes.c:79` seed-7 assertion may fail), `make godot-test`, the devtools suite, the play test, `make decisions-check`. Report each suite's exact last line. Do not weaken tests.
5. No new features. The road-style track and the dance / show-off lanes stay as they are; later tasks replace them (docs/plans/song-repeat.md).
6. Write `docs/briefs/song-world-update-result.md`: conflicts, renumbering, suite lines, what is unverified. Commit. Do not merge into main.

`AGENTS.md` applies in full: software GL only for pictures, `--headless` otherwise, `--audio-driver Dummy`, `timeout`, `nice -n 10`; kill only by recorded pid, never `pkill`/`killall`; no installs, no pushes.
