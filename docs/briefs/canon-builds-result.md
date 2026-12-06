# Canon creator builds — result

2026-12-06 · branch `art/canon-creatures` · owner test: 3D creator renders for canon cards (STATUS Next 6 / A207). Implementation ready for visual review; **not owner-Passed**. Files intentionally uncommitted as requested.

## Delivered

- Fifteen `cpore.creature/5` genomes in `godot/data/creatures/canon/`: vinagron, odrero, trampero, saltarroca, hondero, aguijon, atalaya, aceitera, lanudo, cierzo, tizon, arponera, tragarenas, globo, tejedora.
- `docs/creatures/canon-builds.md`: one table of parts, per-creature approximation lists, starting centimetre scales and hex palettes. `godot/data/creatures/canon_builds.json` is the machine-readable record used by validation and rendering.
- `godot/game/tests/test_canon_builds.gd`, registered in `run_m0_tests.gd` and therefore `make godot-test`. Checks all files through studio import/validation and actual runtime `Creature.load_genome`; checks body vertices, volume, mesh bounds, limbs, parts, canon lore provenance, palette records, and radius tolerance.
- `godot/devtools/tools/canon_render.gd`: offline, automatically framed 1280×960 habitat-coloured scenes, full geometry including legs/growth, saves `docs/evidence/canon-builds/<id>.jpg`. Headless execution is rejected with a helpful message. Renderer **only syntax-checked, never rendered** in this task.
- `docs/evidence/canon-builds/validation.json`: headless measurements for all 15, with no synthetic screenshots. STATUS updated with this handoff.

## Interpretation limits

The lore files have **no numerical sizes or hex palettes**. Their qualitative sizes, body descriptions, symmetry, limbs, habitats and chain observations guided these builds. Centimetre targets and exact colours are explicitly **starting values awaiting owner canon-card review**, not new canon decisions. Maximum measured radius deviation is **13.40%**, below the requested 20% threshold.

Radius is half the largest horizontal span of the built **body mesh**, excluding appendages. This tests actual body generation, without the 40–400 cm clamp in the combat profile. The 24 m worm, tall Atalaya and hanging Globo are presentation builds; no core mechanics, combat balancing, events, snapshot versions or actor selection have changed. The game can load these native genomes through its existing `--genome=res://data/creatures/canon/<id>.json` option, or the creator can import them.

Missing anatomy is documented individually. Key limits: gas bag remains opaque; Globo uses bilateral mirrored tendrils because twofold radial symmetry is unsupported; tendrils have the format's 2.4 m limit; zanca pairs stand in for spider legs; cone shell, pit jaws and worm mouth are composite approximations; glands do not add lore abilities or VFX. Existing `fire_gland` is mounted near Tizón's tail; tail-cap `trompa` supplies the rear-facing nozzle because body-mounted gland parts cannot yaw 180° in this format. No external assets or new parts were added.

## Validation

Godot 4.7.2 stable; every run headless, Dummy audio, nice + timeout. Existing godot-cpp copied to `/tmp/canon-builds-godot-cpp`; no installs or pushes.

- Both new GDScripts: headless `--check-only` **passed** after project import generated the class cache.
- Focused canon run: **1,192 checks, 0 failures**, all 15 runtime builds completed without build/script errors.
- First full `make godot-test`: 4,226 checks, 12 failures; the default `user://` directory was outside sandbox write access. Re-run uses writable isolated `XDG_DATA_HOME` and `XDG_CONFIG_HOME` under `/tmp`.
- Isolated full `make godot-test`: **4,265 checks, 0 failures, exit 0**. Final data-only nozzle adjustment subsequently rechecked by the 1,192-check focused run. Full log: `docs/evidence/canon-builds/headless-tests.txt`.
- The full runner emits diagnostics from existing code: sandbox-blocked editor sockets, unsupported `%.2g` formatting in `test_interp.gd:52`, detached actor transforms, deliberately corrupt cache fixtures and shutdown leaks. These did not fail assertions. No canon build errors occurred; the focused run contains only the shared shutdown warnings.
- Focused-run shutdown warnings reproduce exactly in an empty runner (1 CanvasItem RID, 14 ObjectDB instances, 8 resources); verbose output points to existing devtools autoloads, not creature builds.
- `git diff --check`: passed.

Reproduce the full headless suite:

```sh
XDG_DATA_HOME=/tmp/canon-builds-userdata XDG_CONFIG_HOME=/tmp/canon-builds-config LIBGL_ALWAYS_SOFTWARE=1 make godot-test GODOT_CPP=/tmp/canon-builds-godot-cpp
```

Owner/Claude render command (not executed here):

```sh
LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 300 xvfb-run -a godot --audio-driver Dummy --rendering-method gl_compatibility --rendering-driver opengl3 --path godot --script res://devtools/tools/canon_render.gd
```

Review all 15 silhouettes, relative sizes, palette choices and approximated organs, then confirm the canon-card tracker test. JPG capture and owner confirmation remain pending. Main `claude/v0.1-restore` is already an ancestor of this branch at the task base; no merge was necessary. No commit was attempted.
