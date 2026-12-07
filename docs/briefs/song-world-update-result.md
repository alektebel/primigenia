# Result: song-world brought up to date with main (2026-12-07)

Branch `game/song-world`. Main (`claude/v0.1-restore`, e0767ffa) merged in; not merged into main, not pushed.

## Done
1. Committed the two stray `.uid` files.
2. Merged main. **One conflict**: `core/src/stage_social.c`, `cp_stage_social_song_trust_skill`. Main replaced the 64-bit `tested/liked` shifts with `pref_mark(s,sp,skill,liked)` (species-id, snapshot 23, per-species bytes). Resolved to `pref_mark(s,sp,skill,delta>0)`: main's table layout, the branch's per-skill parameter (dance and show-off lanes).
3. Renumbering: none. The branch added no snapshot or event (it still uses event 39); snapshot stays main's 23. Next free: snapshot 24, event 40.
4. island_soak stage 1 now uses the song input: select the Rondo, Tab, a bot echoes the phrase on keys 1-3 from the C `song` block until the bond. The rhythm check counts EV_SONG Perfect/Good notes. The loop slows the clock (`Engine.time_scale = 0.2`) because one software-GL frame is ~170 ms of sim time and the Good window is +-150 ms (at 1.0 it missed). It records frames so stalls are attributed correctly, and prints progress.

## Suites
- `make test`: only the known `tests/test_routes.c:79` seed-7 assertion fails (`make: *** [Makefile:91: test] Error 1`; star seed 42 ended `Result: 294/294 reached`).
- `make decisions-check`: `OK: 220 decisions, 760 rules, 0 stale citation(s) in code, 591 warning(s)`
- `make godot-test`: `M0 tests: 4269 checks, 0 failures`
- `make godot-devtools-test`: `devtools tests: 4029 checks, 0 failures`
- `make godot-play-test`: `play test: 251 checks, 1 failures`. The failure is "during an enemy wind-up the action weight is >= 0.99 after the first 4 frames (54 frames seen, 46 bad)". It reproduces identically (headless, --fixed-fps 60) on a clean main checkout of the GDScript (with the branch's lib and with the stale main-checkout lib), so it is not from this branch; STATUS records 251/0 for main earlier. Not fixed here.
- island_soak (1 simulated minute, 640x360, software GL): `soak: 34 checks, 0 failures`.

## Unverified
- The play-test failure on main was checked with a scratch worktree of main using a copied `.godot` cache and two libs (the branch's and the Nov 30 main-checkout build), not a fresh main build.
- `make test` was run once; the star routes for seeds 1 and 42 were not inspected separately beyond the final lines.
- Soak stage 1 passes only with slowed time; real-time play on a slow machine will miss notes (expected).
