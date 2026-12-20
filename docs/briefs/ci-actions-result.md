# CI-1 result: GitHub Actions CI + release build

Branch `ci/actions` (from main c4cdf7e1). Not pushed, not merged.

## Workflows
**`.github/workflows/ci.yml`** (every push and pull_request, all branches; concurrency cancels superseded runs; `contents: read`).
One job `c-tests`, matrix `cc: [gcc, clang]`, ubuntu-24.04, apt `gcc-multilib clang nodejs ccache`, runs
`make -j$(nproc) ci-fast CC=$cc REQUIRE_M32=1`. `ci-fast` = the `test` target without the slow `routes_test` seeds, plus the new
`core-deps-check`. It therefore includes launch-test (gcc and clang at -O0/-O2 must print one hash), senses-test (ubsan,
gcc/clang at -O0, -O2, -m32), check-core, the golden replays and all C suites. `REQUIRE_M32=1` makes a missing gcc-multilib a
failure in CI instead of a skip. ccache via actions/cache. Not in CI: `routes_test` (`make routes-slow`), proof, eval-*, wasm, godot-*.

**`.github/workflows/release.yml`** (tags `v*` and workflow_dispatch; `contents: write`). Downloads Godot 4.7.2-stable and the
export templates from godot-builds, verifying SHA512 against `SHA512-SUMS.txt` (cached in `~/godot-dl`), fetches godot-cpp at
`2a4c066e1e8c121046e9d35fe91cc8e726861c48` (shallow fetch of that commit), scons in a venv, mingw-w64 + rsync from apt, then runs
`tools/ship/build.sh` (GODOT, GODOT_CPP, SCONS, JOBS=4, VERSION=tag name). Uploads `primigenia-linux.zip` and
`primigenia-windows.zip` as the artifact `primigenia-alpha-<run>`; on a tag also attaches them to a GitHub Release
(`softprops/action-gh-release@v2`, generated notes). build.sh needed no change (all paths already overridable by env).
Only secret used: the default `GITHUB_TOKEN`. Not testable locally: the Actions glue itself (cache, artifact upload, release).

## Makefile changes
- `ci-fast` (new): the old `test` list minus `routes_test`, plus `core-deps-check`. `routes-slow` holds the three routes seeds.
  `test` = `ci-fast` + `routes-slow`, so `make test` is unchanged in what it covers.
- `core-deps-check` (new, DESIGN Q50): `ld -r --whole-archive build/libcpore.a`, then `nm -u` must only list libc/libm symbols
  (allow list in the Makefile; `libcpore.a` includes `apps/combat_bots.o`, which `stage_world.c` calls). Also fails if a core
  source includes a `<header>` outside the C library. Negative test done: a fake object referencing `SDL_Init` fails the check.
  Stronger than the old `check-core` (which only looked at `ldd` of the .so, and a shared library may have undefined symbols).
- `senses-test`: the `-m32` run is skipped with a message when gcc cannot link `-m32`, unless `REQUIRE_M32=1`.

## launch-test root cause (not a core bug)
`tests/test_launch.c`, not `core/src/launch.c`, depended on C's unspecified evaluation order: the fuzz drew random inputs with several
`rr()` calls inside one initialiser list (`CpLaunchIn a = { rr(..), rr(..), ... }`, twice) and inside one argument list
(`cp_launch_fly(rr(), rr(), rr(), rr(), ...)`). gcc evaluates initialisers left to right and arguments right to left; clang 18 at -O0
evaluates arguments left to right, so the two compilers fed different random cases into the hash (clang -O2 happened to match gcc).
`core/src/launch.c` is integer-only; gcc -O0 with `-fsanitize=undefined,address` runs clean (clang's sanitizer runtime is not
installed here, but the code has no float, no signed overflow, no shifts of negatives that matter). Fix: draw each value in its own
statement, in the order gcc used. **The canonical hash 839990135bd3ecbe is unchanged** and now gcc/clang x -O0/-O2 all print it.
Regression note: never put two `rr()`/RNG calls in one expression in tests or core.

## Second finding: clang builds diverged from gcc in core (fixed)
The first clean `make ci-fast CC=clang` failed three `cpore_test` checks (aquatic/land selection, "two eyes see more") and `gcc` passed.
Cause, same class as above but in `core/`: 13 places draw several RNG values inside one argument list (`v3(rng(), rng(), rng())`,
`v4(x + rng(), 0, z + rng())`, `spawn_food(..., clampf(x + rng()), clampf(y + rng()))`) in `aqua.c` (6), `land.c` (6), `world.c` (1).
gcc evaluates arguments last to first, clang first to last, so the two builds simulated different worlds. This also means any
emcc/clang (wasm) build of those worlds would not have matched native. Fix: draw into locals, last argument first (the gcc order),
so **every golden hash and every gcc result is unchanged** (diff of the full `cpore_test` output before/after on gcc: identical) and
clang now prints the same output at -O0 and -O2. Found with a statement scanner (statements with 2+ RNG calls); remaining hits are
sequenced (declarator lists, `if (draw) draw`, ternaries). Rule for new code: one RNG draw per statement.

## Local results
- `make launch-test`: all four builds 839990135bd3ecbe, ubsan pass.
- `make senses-test REQUIRE_M32=1`: hash f6b8b068cb33e343 on gcc and clang at -O0, -O2, -m32 (apt-get installed gcc-multilib here).
- `make -k test` (full, no `-o`, before the core fix, gcc): everything green except `routes_test --island star 7`, which aborts at
  `tests/test_routes.c:79` (shard place pinned in the seed-7 fixture differs from the world). That is the failure STATUS.md already lists as
  fixed on `fix/red-tests`, not on main; it is not toolchain related and is outside `ci-fast`. Seeds 1 and 42: 294/294 reached.
- Clean clone, `make -j2 ci-fast REQUIRE_M32=1` after the fixes: **gcc green (6m20s), clang green (5m52s)** on 2 cores.
- Note: `make test` used to rely on five extra prerequisites declared far down the Makefile (lineage-test, creature-types-test,
  moves_recipes_test, speeds-test, radial-species-test); they now belong to `ci-fast` (a latent missing-prerequisite bug showed up in the clean build).
- `make godot-test`: ran to the end, 0 make errors, "M0 tests: 4623 checks, 0 failures"; the trailing Godot "resources still in use at exit" lines are existing noise.
- `tools/ship/build.sh` (JOBS=2, mingw-w64 from apt, templates verified by SHA512): both zips built in one go,
  `primigenia-linux.zip` 141 MB, `primigenia-windows.zip` 151 MB (exe, pck, dll, CREDITS, VERSION).
- Both workflow files parse with PyYAML.

## Handoff
- `make routes-slow` (not in CI) still fails seed 7 until `fix/red-tests` merges.
- Coordinator: push the branch, watch the first Actions run of `ci.yml` (watch: apt package names, `nodejs` for the .cjs/.mjs
  fixtures, wall time of ci-fast under ~10 min is my estimate, not measured on a runner). Release: run `workflow_dispatch` once
  before tagging; the actions/cache and `GITHUB_PATH` steps are the untested part.
- I installed on this machine: gcc-multilib, mingw-w64, rsync (apt), and Godot export templates in `~/.local/share/godot/export_templates/4.7.2.stable/`.
