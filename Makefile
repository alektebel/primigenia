# cpore — top-level build.
# core/ is the simulation: libc + libm only, no graphics (DESIGN.md Q31, Q50).
CC      ?= cc
CFLAGS  ?= -O2 -std=c99 -Wall -Wextra -Wno-unused-parameter -fno-fast-math
override CFLAGS += -Icore/include -D_POSIX_C_SOURCE=200809L
# Determinism (DESIGN.md Q24, G25/P2): no fused multiply-add contraction anywhere.
override CFLAGS += -fno-fast-math -ffp-contract=off
LDLIBS   = -lm
BUILD   := build

CORE_SRC := $(wildcard core/src/*.c)
CORE_OBJ := $(CORE_SRC:%.c=$(BUILD)/%.o)
HDRS     := $(wildcard core/include/cpore/*.h)

.PHONY: all core lib test bench tourney smoke studio blender blender-mcp-setup blender-mcp-smoke blender-sample-parts clean check-core serve play check
all: $(BUILD)/world_cli core $(BUILD)/cpore_test $(BUILD)/cpore_bench $(BUILD)/combat_test $(BUILD)/combat_tourney

core: $(BUILD)/libcpore.a $(BUILD)/libcpore.so
lib: $(BUILD)/libcpore.so

$(BUILD)/%.o: %.c $(HDRS)
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -fPIC -c $< -o $@
$(BUILD)/core/src/terrain.o: core/src/terrain_layouts.inc
$(BUILD)/core/src/climate.o: core/src/climate_biomes.inc
$(BUILD)/core/src/island_desc.o: core/src/islands/star_massif.inc

$(BUILD)/libcpore.a: $(CORE_OBJ)
	$(AR) rcs $@ $^
$(BUILD)/libcpore.so: $(CORE_OBJ)
	$(CC) -shared -o $@ $^ $(LDLIBS)

$(BUILD)/cpore_test: tests/test_core.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
$(BUILD)/launch_test: tests/test_launch.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
# A0 artillery launch maths: native run, then gcc and clang (when installed) at -O0 and -O2 must print the same hash line; gcc also under UBSan (signed overflow).
.PHONY: launch-test
launch-test: $(BUILD)/launch_test
	nice -n 10 ./$(BUILD)/launch_test
	@mkdir -p $(BUILD)/launch; ref=; \
	for cc in gcc clang; do command -v $$cc >/dev/null 2>&1 || { echo "launch hash: $$cc not installed, skipped"; continue; }; \
	  for o in -O0 -O2; do \
	    $$cc $$o -std=c99 -Wall -Wextra -fno-fast-math -ffp-contract=off -Icore/include -D_POSIX_C_SOURCE=200809L tests/test_launch.c core/src/launch.c -o $(BUILD)/launch/t_$$cc$$o -lm || exit 1; \
	    h=`nice -n 10 ./$(BUILD)/launch/t_$$cc$$o | grep 'launch hash'`; \
	    echo "$$cc $$o: $$h"; \
	    if [ -z "$$ref" ]; then ref="$$h"; elif [ "$$h" != "$$ref" ]; then echo "launch hash differs between builds"; exit 1; fi; \
	  done; done; \
	gcc -O1 -std=c99 -fsanitize=undefined,signed-integer-overflow -fno-sanitize-recover=all -Icore/include tests/test_launch.c core/src/launch.c -o $(BUILD)/launch/t_ubsan -lm && nice -n 10 ./$(BUILD)/launch/t_ubsan | tail -1
$(BUILD)/steer_test: tests/test_steer.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
$(BUILD)/cpore_bench: apps/bench.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)

# Combat (P2): bots and the duel runner live in apps/ and are shared by the tests and the tourney.
$(BUILD)/apps/combat_bots.o: apps/combat_bots.c apps/combat_bots.h $(HDRS)
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -fPIC -Iapps -c $< -o $@
$(BUILD)/combat_test: tests/test_combat.c core/src/combat.c apps/combat_bots.h $(BUILD)/apps/combat_bots.o $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) -DCP_COMBAT_TEST -Iapps $< core/src/combat.c $(BUILD)/apps/combat_bots.o $(BUILD)/libcpore.a -o $@ $(LDLIBS)
$(BUILD)/combat_tourney: apps/combat_tourney.c apps/combat_bots.h $(BUILD)/apps/combat_bots.o $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) -Iapps $< $(BUILD)/apps/combat_bots.o $(BUILD)/libcpore.a -o $@ $(LDLIBS)

$(BUILD)/combat_tourney_test: tests/test_combat_tourney.c apps/combat_tourney.c apps/combat_bots.h $(BUILD)/apps/combat_bots.o $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) -Iapps $< $(BUILD)/apps/combat_bots.o $(BUILD)/libcpore.a -o $@ $(LDLIBS)

$(BUILD)/combat_golden: tests/combat_golden.c apps/combat_bots.h $(BUILD)/apps/combat_bots.o $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) -Iapps $< $(BUILD)/apps/combat_bots.o $(BUILD)/libcpore.a -o $@ $(LDLIBS)

# Correctness regressions. Balance acceptance is a separate measured gate:
# run make tourney as well before claiming P2 acceptance.
test: island-test climate-test launch-test $(BUILD)/run_fall_test $(BUILD)/parts_nest_test $(BUILD)/plan_test $(BUILD)/social_test $(BUILD)/world_cli $(BUILD)/world_test $(BUILD)/terrain_test $(BUILD)/cpore_test $(BUILD)/combat_test $(BUILD)/combat_tourney_test $(BUILD)/combat_golden check-core $(BUILD)/nav_test $(BUILD)/steer_test $(BUILD)/routes_test species-id-test secrets-test first-quest-test senses-test pack-test multifight-test pointer-test heal-test steep-test faceoff-test nest-test song-test attack-test bodies-test flee-test spit-test fight-matrix-test combat-grid-test
	./$(BUILD)/run_fall_test
	nice -n 10 ./$(BUILD)/terrain_test
	./$(BUILD)/world_test
	./$(BUILD)/social_test
	@failed=0; for seed in 1 7 42; do nice -n 10 ./$(BUILD)/nav_test --island star $$seed || failed=1; done; test $$failed -eq 0
	./$(BUILD)/steer_test
	@for g in world-1 world-42 world-987654321 world-debug-42 world-field-1; do ./$(BUILD)/world_cli --replay tests/golden/$$g.log | diff -q - tests/golden/$$g.hashes >/dev/null || { echo "world_cli replay of $$g differs from its .hashes"; exit 1; }; done; echo "world_cli replays match the golden hashes"
	sh tests/check_log_v4.sh $(BUILD)/world_cli tests/golden/world-42.log $(BUILD)
	@sed "s/ 0fcec8786a021241/ 0fcec8786a021240/" tests/golden/world-field-1.log > $(BUILD)/world-field-bad.log; ! ./$(BUILD)/world_cli --replay $(BUILD)/world-field-bad.log 2>$(BUILD)/world-field-bad.err >/dev/null && grep -q "terrain hash mismatch" $(BUILD)/world-field-bad.err && echo "a field log with an edited hash is refused"
	python3 tests/test_terrain_metrics.py
	./$(BUILD)/cpore_test
	./$(BUILD)/combat_test
	./$(BUILD)/moves_recipes_test
	./$(BUILD)/parts_nest_test
	./$(BUILD)/plan_test
	./$(BUILD)/combat_tourney_test
	python3 tests/test_combat_golden.py ./$(BUILD)/combat_golden
	python3 tools/routes/fixtures.py --check
	@failed=0; for seed in 1 7 42; do nice -n 10 ./$(BUILD)/routes_test --island star $$seed || failed=1; done; test $$failed -eq 0
tourney: $(BUILD)/combat_tourney
	./$(BUILD)/combat_tourney
core-bench: $(BUILD)/cpore_bench
	./$(BUILD)/cpore_bench
smoke: lib $(BUILD)/world_cli
	python3 bindings/python/smoke_test.py
	python3 bindings/python/world_smoke.py
	python3 bindings/python/lineage_smoke.py
	python3 bindings/python/social_smoke.py
	python3 bindings/python/parts_nest_smoke.py
	python3 bindings/python/moves_recipes_smoke.py

# The core may only depend on libc/libm: fail if any core object pulls in more.
check-core: $(BUILD)/libcpore.so
	@! ldd $(BUILD)/libcpore.so | grep -v -E 'linux-vdso|libc\.so|libm\.so|ld-linux' | grep -q '=>' \
	  || (echo "core links something beyond libc/libm"; exit 1)
	@! grep -l -E '#include *[<"](SDL|GL|epoxy|X11)' core/src/*.c core/include/cpore/*.h \
	  || (echo "core includes a graphics header"; exit 1)
	@echo "core: libc + libm only"

# Transitional: the SDL creature studio until it moves to web/ (DESIGN.md Q49).
studio:
	$(MAKE) -C studio-sdl

blender-mcp-setup:
	npm ci --prefix tools/blender-mcp

blender:
	CPORE_PROJECT_ROOT=$(CURDIR) blender --python tools/blender-mcp/addon.py

blender-mcp-smoke:
	npm --prefix tools/blender-mcp run smoke

blender-sample-parts:
	blender --background --python tools/blender-mcp/sample_parts.py

clean:
	rm -rf $(BUILD)
	$(MAKE) -C studio-sdl clean 2>/dev/null || true

# P3a: Emscripten stays optional; native `make test` never invokes it.
# Run each recipe in bash so an installed SDK can supply emcc when absent on PATH.
WASM_SRC := core/src/combat.c core/src/rng.c apps/combat_bots.c
WASM_FLAGS := -O2 -std=c99 -Wall -Wextra -fno-fast-math -ffp-contract=off -Icore/include -Iapps
EMCC_RUN = bash -c 'if ! command -v emcc >/dev/null 2>&1; then \
  if test -f "$$HOME/emsdk/emsdk_env.sh"; then source "$$HOME/emsdk/emsdk_env.sh" >/dev/null 2>&1; fi; \
  fi; command -v emcc >/dev/null 2>&1 || { echo "Emscripten not found: put emcc on PATH or install ~/emsdk/emsdk_env.sh" >&2; exit 1; }; exec emcc "$$@"' --
WASM_EXPORTS := '[_cb_layout,_cb_setup,_cb_reset,_cb_order,_cb_step,_cb_tick,_cb_count,_cb_states,_cb_event_count,_cb_events,_cb_hash,_cb_preview,_cb_bot_init,_cb_bot_decide]'

.PHONY: wasm wasm-parity
wasm: $(BUILD)/wasm/cpore_combat.mjs $(BUILD)/wasm/cpore_combat.wasm
$(BUILD)/wasm/cpore_combat.mjs $(BUILD)/wasm/cpore_combat.wasm &: $(WASM_SRC) apps/wasm_api.c apps/combat_bots.h $(HDRS) Makefile
	@mkdir -p $(dir $@)
	$(EMCC_RUN) $(WASM_FLAGS) $(WASM_SRC) apps/wasm_api.c --no-entry -sMODULARIZE=1 -sEXPORT_ES6=1 -sENVIRONMENT=web,node -sEXPORTED_FUNCTIONS=$(WASM_EXPORTS) -sEXPORTED_RUNTIME_METHODS=HEAP8,HEAPU8,HEAPU32 -o $(BUILD)/wasm/cpore_combat.mjs
$(BUILD)/wasm/%.cjs $(BUILD)/wasm/%.wasm &: tests/%.c $(WASM_SRC) apps/combat_bots.h $(HDRS) Makefile
	@mkdir -p $(dir $@)
	$(EMCC_RUN) $(WASM_FLAGS) $< $(WASM_SRC) -sENVIRONMENT=node -sNODERAWFS=1 -o $(BUILD)/wasm/$*.cjs
$(BUILD)/combat_parity: tests/combat_parity.c apps/combat_bots.h $(BUILD)/apps/combat_bots.o $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) -Iapps $< $(BUILD)/apps/combat_bots.o $(BUILD)/libcpore.a -o $@ $(LDLIBS)
wasm-parity: $(BUILD)/wasm/combat_golden.cjs $(BUILD)/wasm/combat_golden.wasm $(BUILD)/wasm/combat_parity.cjs $(BUILD)/wasm/combat_parity.wasm $(BUILD)/combat_parity
	nice -n 10 python3 tests/test_wasm_parity.py

.PHONY: wasm-test
wasm-test: wasm wasm-parity
	nice -n 10 node tests/test_wasm_combat.mjs

# P3b: serve the repo root on port 8765 before the browser acceptance targets.
# CPORE_STAGE_URL may select a private server; CPORE_STAGE_EVIDENCE redirects artifacts.
# Playwright must already be available (e.g. through NODE_PATH); no install step.
.PHONY: stage stage-test studio-test
stage:
	python3 tools/stage/build_stage.py
stage-test: wasm $(BUILD)/combat_parity stage
	python3 tests/test_stage_build.py
	nice -n 10 node tests/test_stage_sim.mjs
	nice -n 10 node tests/test_stage_camera.mjs
	nice -n 10 node tests/test_stage_boot.mjs
	nice -n 10 node tests/stage_winnability.mjs
	nice -n 10 node tests/stage_play.cjs
	nice -n 10 node tests/stage_polish.cjs
	nice -n 10 node tests/stage_camera.cjs
.PHONY: stage-firefox-test
stage-firefox-test: wasm stage
	nice -n 10 python3 tests/stage_firefox.py
studio-test:
	nice -n 10 python3 tests/check_studio_glbs.py
	nice -n 10 node tests/test_growth.cjs
	nice -n 10 node tests/test_studio_genome.cjs
	@mkdir -p $(BUILD)/studio-tests
	CPORE_ARTIFACT_DIR=$(BUILD)/studio-tests nice -n 10 node tests/studio_interaction.cjs
	CPORE_ARTIFACT_DIR=$(BUILD)/studio-tests nice -n 10 node tests/studio_touch.cjs
	G48_TEST_OUTPUT=$(BUILD)/studio-tests/g48-tests.json nice -n 10 node tests/studio_procedural_parts.cjs

# S0 senses maths (docs/plans/senses.md): pure integer, tests/test_senses.c against tools/senses/ref.py vectors.
# senses-test runs the suite with ubsan (1e6 fuzz), then requires the same "hash senses=" on gcc -O0, -O2 and -m32
# (and clang when installed). Regenerate the vectors with: python3 tools/senses/ref.py vectors
SENSES_FLAGS := -std=c99 -Wall -Wextra -fno-fast-math -ffp-contract=off -Icore/include -Itests -D_POSIX_C_SOURCE=200809L -D_DEFAULT_SOURCE
.PHONY: senses-test
senses-test: tests/test_senses.c core/src/senses.c core/include/cpore/senses.h tests/fixtures/senses_vectors.inc
	@mkdir -p $(BUILD)/senses
	gcc -O1 $(SENSES_FLAGS) -fsanitize=undefined -fno-sanitize-recover=undefined tests/test_senses.c core/src/senses.c -o $(BUILD)/senses/t_ubsan -lm
	nice -n 10 ./$(BUILD)/senses/t_ubsan
	@ref=; for cc in gcc clang; do command -v $$cc >/dev/null 2>&1 || { echo "senses hash: $$cc not installed, skipped"; continue; }; \
	  for o in -O0 -O2 -m32; do \
	    $$cc $$o $(SENSES_FLAGS) tests/test_senses.c core/src/senses.c -o $(BUILD)/senses/t_$$cc$$o -lm || { echo "senses: $$cc $$o did not build"; exit 1; }; \
	    h=`nice -n 10 ./$(BUILD)/senses/t_$$cc$$o | grep 'hash senses='`; \
	    echo "senses hash $$cc $$o: $$h"; \
	    if [ -z "$$ref" ]; then ref="$$h"; elif [ "$$h" != "$$ref" ]; then echo "senses hash differs between builds"; exit 1; fi; \
	  done; done

# M1: moisture climate kernel (plan section 4). Fixtures come from tools/climate/lt_ref.py (plain Python).
# climate-test runs the C tests, then rebuilds them at -O0 and -O2 (gcc, plus clang when installed) and requires
# the same hash lines (check (d)). climate-bench enforces the 15 ms gate for the 256^2 linear theory.
$(BUILD)/climate_test: tests/test_climate.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
.PHONY: climate-test climate-bench
climate-test: $(BUILD)/climate_test
	nice -n 10 ./$(BUILD)/climate_test
	@mkdir -p $(BUILD)/climate; ref=; \
	for cc in gcc clang; do command -v $$cc >/dev/null 2>&1 || { echo "climate hash: $$cc not installed, skipped"; continue; }; \
	  for o in -O0 -O2; do \
	    $$cc $$o -std=c99 -fno-fast-math -ffp-contract=off -Icore/include -D_POSIX_C_SOURCE=200809L tests/test_climate.c core/src/climate.c -o $(BUILD)/climate/t_$$cc$$o -lm || exit 1; \
	    h=`nice -n 10 ./$(BUILD)/climate/t_$$cc$$o | grep 'hash lt='`; \
	    echo "climate hash $$cc $$o: $$h"; \
	    if [ -z "$$ref" ]; then ref="$$h"; elif [ "$$h" != "$$ref" ]; then echo "climate hash differs between builds"; exit 1; fi; \
	  done; done
climate-bench: $(BUILD)/climate_test
	./$(BUILD)/climate_test --bench
# W11: native smoke remains small; 1024 guarantees and parity are opt-in.
TERRAIN_SRC := core/src/terrain.c core/src/island_desc.c core/src/climate.c core/src/rng.c
$(BUILD)/terrain_cli: apps/terrain_cli.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
$(BUILD)/terrain_test: tests/test_terrain.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
.PHONY: terrain-test
# Never regenerate committed goldens during tests.
terrain-test: $(BUILD)/terrain_test $(BUILD)/terrain_cli island-test-heavy
	nice -n 10 ./$(BUILD)/terrain_test --heavy

# F0 (docs/plans/island-realism.md): the desc from layout 1 must generate the same terrain hash as --layout 1.
# The blob is built by the real tool chain (from_layout.mjs, pack.mjs) so the test covers the whole path. n = 1536 under --heavy.
ISLAND_F0 := $(BUILD)/island/star_f0.isl
$(ISLAND_F0): tools/island/from_layout.mjs tools/island/pack.mjs core/src/terrain_layouts.inc
	@mkdir -p $(dir $@)
	node tools/island/from_layout.mjs > $(BUILD)/island/star_f0.island.json
	node tools/island/pack.mjs $(BUILD)/island/star_f0.island.json $@
$(BUILD)/island_test: tests/test_island.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
.PHONY: island-test island-test-heavy
# M2: the climate maps in the pipeline (tests/test_terrain_climate.c): add-on, goldens in tests/golden/island-climate.hashes
# (regenerate on purpose with `./build/terrain_climate_test build/island/star_f0.isl --heavy --write-golden`), wind convention, calibration.
$(BUILD)/terrain_climate_test: tests/test_terrain_climate.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
island-test: $(BUILD)/island_test $(BUILD)/terrain_climate_test $(BUILD)/island_star_test $(ISLAND_F0) island-pack-check
	nice -n 10 ./$(BUILD)/island_star_test
	nice -n 10 ./$(BUILD)/island_test $(ISLAND_F0)
	nice -n 10 ./$(BUILD)/terrain_climate_test $(ISLAND_F0)
island-test-heavy: $(BUILD)/island_test $(BUILD)/terrain_climate_test $(BUILD)/island_star_test $(ISLAND_F0) island-pack-check
	nice -n 10 ./$(BUILD)/island_star_test --heavy
	nice -n 10 ./$(BUILD)/island_test $(ISLAND_F0) --heavy
	nice -n 10 ./$(BUILD)/terrain_climate_test $(ISLAND_F0) --heavy

# F4 (A101): the Star massif frozen. data/islands/star_massif.island.json is the source; `make island-pack` writes its derived copies
# (the .isl for Godot, the .inc compiled into libcpore, the editor's copy) and `island-pack-check` fails on a stale one. The test compares
# the compiled-in blob with the .isl and the goldens tests/golden/island-star-<seed>.hash (regenerate on purpose:
# `./build/island_star_test --heavy --write-golden`).
.PHONY: island-pack island-pack-check
island-pack:
	node tools/island/freeze.mjs
	node tools/island/pack.mjs data/islands/greybox.island.json godot/game/data/islands/greybox.isl
island-pack-check:
	node tools/island/freeze.mjs --check
	node tools/island/check-greybox.mjs
$(BUILD)/island_star_test: tests/test_island_star.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)

# F1 gate: the desc made from layout 1 (splines off) maps within 2% of the layout-1 stats the picker shipped (n 1536, about 8 s).
.PHONY: island-stats
island-stats: $(BUILD)/terrain_cli $(ISLAND_F0)
	@mkdir -p $(BUILD)/island/maps-desc
	nice -n 10 python3 tools/island/maps.py --cli $(BUILD)/terrain_cli --desc $(ISLAND_F0) --out $(BUILD)/island/maps-desc --n 1536 --seed 1 > $(BUILD)/island/maps-desc/log.txt
	python3 tools/island/compare_stats.py $(BUILD)/island/maps-desc/stats-desc.json web/gaitlab/island/stats.json

TERRAIN_EXPORTS := '[_ct_config,_ct_deltas,_ct_features,_ct_rivers,_ct_river,_ct_material,_ct_cave_count,_ct_caves,_ct_volcano,_ct_generate,_ct_map,_ct_hash,_ct_version,_ct_size,_ct_desc_buf,_ct_desc_buf_size,_ct_desc_set,_ct_desc_hash,_ct_desc_n,_ct_generate_desc,_ct_shape_desc,_ct_climate_run,_ct_climate,_ct_climate_n,_ct_climate_hash]'
wasm: $(BUILD)/wasm/cpore_terrain.mjs $(BUILD)/wasm/cpore_terrain.wasm
$(BUILD)/wasm/cpore_terrain.mjs $(BUILD)/wasm/cpore_terrain.wasm &: $(TERRAIN_SRC) core/src/terrain_layouts.inc core/src/islands/star_massif.inc apps/terrain_wasm_api.c $(HDRS) Makefile
	@mkdir -p $(dir $@)
	$(EMCC_RUN) $(WASM_FLAGS) $(TERRAIN_SRC) apps/terrain_wasm_api.c --no-entry -sMODULARIZE=1 -sEXPORT_ES6=1 -sENVIRONMENT=web,worker,node -sINITIAL_MEMORY=104857600 -sEXPORTED_FUNCTIONS=$(TERRAIN_EXPORTS) -sEXPORTED_RUNTIME_METHODS=HEAPF32,HEAPU32,HEAPU8 -o $(BUILD)/wasm/cpore_terrain.mjs
.PHONY: terrain-parity
terrain-parity: $(BUILD)/terrain_cli $(BUILD)/wasm/cpore_terrain.mjs $(BUILD)/wasm/cpore_terrain.wasm $(ISLAND_F0)
	nice -n 10 node tests/test_wasm_terrain.mjs
	nice -n 10 node tests/test_wasm_island.mjs
terrain-test: terrain-parity
wasm-test: terrain-parity

# F2: the browser island editor (docs/plans/island-realism.md 3.4). web/gaitlab/island/ holds what the page loads: the WASM built above, the shared
# packer (a copy of tools/island/pack.mjs) and the committed island. The check proves the page's engine hashes like the native CLI, that the
# validation panel equals maps.py within 1%, then drives the page in headless Chromium on SwiftShader (phone and desktop, zero console errors).
EDITOR_WEB := web/gaitlab/island
.PHONY: island-editor-assets island-editor-check
island-editor-assets: $(BUILD)/wasm/cpore_terrain.mjs $(BUILD)/wasm/cpore_terrain.wasm tools/island/pack.mjs
	@mkdir -p $(EDITOR_WEB)/wasm
	cp $(BUILD)/wasm/cpore_terrain.mjs $(BUILD)/wasm/cpore_terrain.wasm $(EDITOR_WEB)/wasm/
	cp tools/island/pack.mjs $(EDITOR_WEB)/pack.js
island-editor-check: island-editor-assets $(BUILD)/terrain_cli $(ISLAND_F0)
	nice -n 10 node tools/island/editor_check.cjs --write-expected
	nice -n 10 node tools/island/editor_page_check.cjs

.PHONY: terrain-metrics
terrain-metrics: $(BUILD)/terrain_cli
	nice -n 10 python3 tools/terrain/metrics.py --cli $(BUILD)/terrain_cli --n 1024 --seeds 1,7,42,99,1234,31337 --workdir $(BUILD)/terrain --json $(BUILD)/terrain/metrics.json --check
terrain-test: terrain-metrics island-stats

# G56: world simulation (the cell-stage world.c retains its historical name).
$(BUILD)/libcpore.a $(BUILD)/libcpore.so: $(BUILD)/apps/combat_bots.o
$(BUILD)/world_test: tests/test_world.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
WORLD_SRC := $(CORE_SRC) apps/combat_bots.c
WORLD_EXPORTS := '[_cw_version,_cw_config,_cw_profile,_cw_spawn,_cw_obstacle,_cw_reset,_cw_height,_cw_ground,_cw_step,_cw_hash,_cw_meta,_cw_entities,_cw_orders,_cw_observe,_cb_layout,_cb_tick,_cb_count,_cb_states,_cb_event_count,_cb_events,_cb_hash,_cb_preview]'
wasm: $(BUILD)/wasm/cpore_world.mjs $(BUILD)/wasm/cpore_world.wasm
$(BUILD)/wasm/cpore_world.mjs $(BUILD)/wasm/cpore_world.wasm &: $(WORLD_SRC) apps/world_wasm_api.c apps/wasm_api.c apps/combat_bots.h $(HDRS) Makefile
	@mkdir -p $(dir $@)
	$(EMCC_RUN) $(WASM_FLAGS) -sINITIAL_MEMORY=134217728 -sSTACK_SIZE=8388608 -sALLOW_MEMORY_GROWTH=1 $(WORLD_SRC) apps/world_wasm_api.c --no-entry -sMODULARIZE=1 -sEXPORT_ES6=1 -sENVIRONMENT=web,node -sEXPORTED_FUNCTIONS=$(WORLD_EXPORTS) -sEXPORTED_RUNTIME_METHODS=HEAP8,HEAPU8,HEAPU32,UTF8ToString -o $(BUILD)/wasm/cpore_world.mjs
$(BUILD)/world_cli: apps/world_cli.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
world-test: $(BUILD)/world_test $(BUILD)/world_cli wasm
	nice -n 10 ./$(BUILD)/world_test
	nice -n 10 node tests/test_wasm_world.mjs
wasm-test: world-test
stage-test: $(BUILD)/world_cli

.PHONY: world-test world-coverage
world-coverage: $(BUILD)/libcpore.a
	@mkdir -p $(BUILD)/world-coverage
	python3 -c 'from pathlib import Path; [p.unlink() for p in Path("$(BUILD)/world-coverage").glob("*.gcda")]'
	nice -n 10 $(CC) $(CFLAGS) -O0 --coverage -c $(CURDIR)/core/src/stage_world.c -o $(BUILD)/world-coverage/stage_world.o
	nice -n 10 $(CC) $(CFLAGS) -O0 --coverage tests/test_world.c $(BUILD)/world-coverage/stage_world.o $(BUILD)/libcpore.a -o $(BUILD)/world-coverage/unit $(LDLIBS)
	nice -n 10 $(CC) $(CFLAGS) -O0 --coverage apps/world_cli.c $(BUILD)/world-coverage/stage_world.o $(BUILD)/libcpore.a -o $(BUILD)/world-coverage/cli $(LDLIBS)
	nice -n 10 ./$(BUILD)/world-coverage/unit
	@for seed in 1 42 987654321; do nice -n 10 ./$(BUILD)/world-coverage/cli --replay tests/golden/world-$$seed.log >/dev/null || exit 1; done
	cd $(BUILD)/world-coverage && gcov -b -c stage_world.gcno

# ── convenience targets ──────────────────────────────────────────────
SERVE_PORT ?= 8765

.PHONY: serve
serve:
	python3 -m http.server 8090 --bind 127.0.0.1

.PHONY: play
play:
	@echo "Open these URLs in your browser:"
	@echo "  http://127.0.0.1:8090/web/studio/"
	@echo "  http://127.0.0.1:8090/web/stage/"
	@echo "  http://127.0.0.1:8090/web/terrain-lab/"

# Helper that runs a recipe, guaranteeing the background server dies.
#  $1 = port to check
define start_server
	@_pid=0; \
	if _p=$$(python3 -c 'import socket; s=socket.socket(); s.settimeout(0.5); r=s.connect_ex(("127.0.0.1",$1)); s.close(); print(r)' 2>/dev/null) && [ "$$_p" = "0" ]; then \
	  echo "Port $1 already in use — skipping server (tests that need it will fail)"; \
	else \
	  python3 -m http.server $1 --bind 127.0.0.1 >/dev/null 2>&1 & _pid=$$!; \
	  echo "Started http server on port $1 (PID $$_pid)"; \
	fi; \
	echo "$$_pid"
endef

# Full verification pipeline: C tests → WASM → terrain → studio → stage (browser).
# Runs with nice -n 10; stops the server afterwards even on failure.
.PHONY: check
check:
	@echo "=== make check ==="
	@echo ""
	@echo "--- preflight: playwright? ---"
	@if [ ! -d "$$(echo $(NODE_PATH) 2>/dev/null)/playwright" ] && \
	   ! python3 -c 'import playwright' 2>/dev/null && \
	   ! node -e 'require("playwright")' 2>/dev/null; then \
	  echo "ERROR: playwright not found in NODE_PATH."; \
	  echo "  export NODE_PATH=/path/to/node_modules"; \
	  echo "  (or install playwright first)"; \
	  exit 1; \
	fi
	@echo ""
	@echo "--- 1/5 make test (C unit tests) ---"
	@nice -n 10 make test
	@echo ""
	@echo "--- 2/5 make wasm-test (WASM parity + browser test) ---"
	@nice -n 10 make wasm-test
	@echo ""
	@echo "--- 3/5 make terrain-test (terrain + WASM) ---"
	@nice -n 10 make terrain-test
	@echo ""
	@echo "--- 4-5/5 make studio-test + make stage-test (browser; one shared server on $(SERVE_PORT)) ---"
	@mkdir -p $(BUILD)/studio-tests
	@set -e; _pid=""; \
	if python3 -c 'import socket,sys; s=socket.socket(); sys.exit(0 if s.connect_ex(("127.0.0.1",$(SERVE_PORT)))==0 else 1)'; then \
	  echo "Port $(SERVE_PORT) already serving; reusing it"; \
	else \
	  setsid python3 -m http.server $(SERVE_PORT) --bind 127.0.0.1 >$(BUILD)/check-server.log 2>&1 & _pid=$$!; \
	  for i in $$(seq 50); do python3 -c 'import socket,sys; s=socket.socket(); sys.exit(0 if s.connect_ex(("127.0.0.1",$(SERVE_PORT)))==0 else 1)' && break; sleep 0.2; done; \
	  echo "Started http server on port $(SERVE_PORT) (PID $$_pid)"; \
	fi; \
	trap '[ -n "$$_pid" ] && kill $$_pid 2>/dev/null || true' EXIT; \
	nice -n 10 $(MAKE) studio-test; \
	nice -n 10 $(MAKE) stage-test
	@echo "=== make check done ==="

# ---- Godot desktop frontend (G76). Dependencies live outside the repository. ----
GODOT ?= godot
GODOT_CPP ?= /home/diego/Desarrollo/cpore-wt/_agent/godot-cpp
SCONS ?= /home/diego/Desarrollo/cpore-wt/_agent/godot-venv/bin/scons
GODOT_JOBS ?= 4
GODOT_TARGET ?= template_debug
.PHONY: godot godot-test godot-render-test godot-evidence
godot: $(BUILD)/libcpore.a
	GODOT_CPP=$(GODOT_CPP) nice -n 10 $(SCONS) -C godot/extension -j$(GODOT_JOBS) \
	  target=$(GODOT_TARGET) build_profile=$(CURDIR)/godot/extension/build_profile.json
	@mkdir -p godot/.godot
	@test -s godot/.godot/extension_list.cfg || echo 'res://cpore.gdextension' > godot/.godot/extension_list.cfg
	nice -n 10 timeout 600 $(GODOT) --headless --audio-driver Dummy --path godot --import
.PHONY: godot-cave-mesh-test godot-flora-climate-test
# Island-realism M4: flora and grass follow the climate maps of the frozen Star massif (counts per biome, no tree in desert cells, the spring tree).
godot-flora-climate-test: godot
	nice -n 10 timeout 60 $(GODOT) --headless --path godot --check-only --script res://game/tests/flora_climate_test.gd
	nice -n 10 timeout 900 $(GODOT) --headless --path godot --script res://game/tests/flora_climate_test.gd
godot-cave-mesh-test: godot
	nice -n 10 timeout 120 $(GODOT) --headless --path godot --script res://game/tests/test_cave_mesh.gd

godot-test: godot $(BUILD)/terrain_cli $(BUILD)/world_cli $(ISLAND_F0)
	nice -n 10 timeout 900 $(GODOT) --headless --audio-driver Dummy --path godot --script res://game/tests/run_m0_tests.gd
godot-render-test: godot
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" \
	  $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution 1280x720 --path godot \
	  --script res://game/tests/render_tests.gd
# Sky H1: CPU atmosphere LUTs (extension) against tools/atmo/ref.py. Software GL, for the ImageTexture round trip.
.PHONY: godot-atmo-test
godot-atmo-test: godot
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 300 xvfb-run -a -s "-screen 0 640x360x24" \
	  $(GODOT) --rendering-driver opengl3 --resolution 640x360 --path godot --script res://game/tests/atmo_test.gd
.PHONY: godot-sky-test
godot-sky-test: godot
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 300 xvfb-run -a -s "-screen 0 640x360x24" \
	  $(GODOT) --rendering-driver opengl3 --resolution 640x360 --path godot --script res://game/tests/sky_h2_test.gd -- $(CURDIR)/docs/evidence/sky/h2/gates.json
godot-evidence: godot
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1800 xvfb-run -a -s "-screen 0 1280x720x24" \
	  $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution 1280x720 --path godot \
	  --script res://game/tests/m0_evidence.gd -- $(CURDIR)/docs/evidence/godot/m0
# Godot UI + audio headless tests (M3).
godot-ui-test:
	nice -n 10 timeout 600 $(GODOT) --headless --path godot --script res://tests/ui_test.gd
.PHONY: godot-ui-test
# The stage picker (main menu), headless; the second run checks that --play skips the menu.
.PHONY: godot-menu-test godot-menu-evidence godot-bridge-test
godot-menu-test:
	nice -n 10 timeout 300 $(GODOT) --headless --path godot --script res://game/tests/test_menu.gd
	nice -n 10 timeout 300 $(GODOT) --headless --path godot --script res://game/tests/test_menu.gd -- --play
# The cell -> creature bridge, headless end to end (docs/godot/CELL-BRIDGE.md).
godot-bridge-test: godot
	nice -n 10 timeout 900 $(GODOT) --headless --fixed-fps 60 --path godot --script res://game/tests/test_bridge.gd
godot-menu-evidence:
	@mkdir -p docs/evidence/godot/stage-menu
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 600 xvfb-run -a -s "-screen 0 1920x1080x24" $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution 1280x720 --path godot \
	  --script res://game/tests/menu_evidence.gd -- $(CURDIR)/docs/evidence/godot/stage-menu
# The cell stage (godot/cell): play it, and its headless sim tests.
.PHONY: godot-cell godot-cell-test godot-cell-evidence godot-cell2-evidence
godot-cell:
	$(GODOT) --path godot -- --cell
godot-cell-test:
	nice -n 10 timeout 600 $(GODOT) --headless --path godot --script res://cell/tests/cell_test.gd
	nice -n 10 timeout 900 $(GODOT) --headless --path godot --script res://cell/tests/threats_test.gd
	nice -n 10 timeout 600 $(GODOT) --headless --path godot --script res://cell/tests/colony_test.gd
	nice -n 10 timeout 600 $(GODOT) --headless --path godot --script res://cell/tests/cell_ui_test.gd
godot-cell-evidence:
	@mkdir -p docs/evidence/godot/cell
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 600 xvfb-run -a $(GODOT) --rendering-driver opengl3 --path godot --script res://cell/tests/cell_evidence.gd -- $(CURDIR)/docs/evidence/godot/cell
# DT0 dev tools (PLAN-devtools): headless unit tests, evidence screenshots, agent socket test.
.PHONY: godot-devtools-test godot-devtools-evidence godot-agent-test
godot-devtools-test: godot
	nice -n 10 timeout 600 $(GODOT) --headless --fixed-fps 60 --path godot --script res://devtools/tests/run_devtools_tests.gd
godot-devtools-evidence: godot
	@mkdir -p docs/evidence/godot/devtools
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 600 xvfb-run -a $(GODOT) --rendering-driver opengl3 --max-fps 15 \
	  --resolution 1280x720 --path godot --script res://devtools/tests/evidence.gd -- $(CURDIR)/docs/evidence/godot/devtools
godot-heights-test: godot
	@mkdir -p docs/evidence/godot/heights
	nice -n 10 timeout 600 $(GODOT) --headless --path godot --script res://game/tests/test_heights.gd -- $(CURDIR)/docs/evidence/godot/heights
.PHONY: godot-heights-test
godot-agent-test: godot
	nice -n 10 timeout 300 python3 godot/devtools/agent/test_agent.py --godot $(GODOT)
# G76 M2: Godot studio headless tests, then the web validator cross-check on what Godot wrote.
.PHONY: godot-studio-test
godot-studio-test: godot
	@mkdir -p $(BUILD)/studio-godot
	nice -n 10 timeout 600 $(GODOT) --headless --audio-driver Dummy --path godot --script res://studio/tests/test_studio.gd
	nice -n 10 timeout 600 $(GODOT) --headless --audio-driver Dummy --path godot --script res://studio/tests/test_editor_pass.gd
	nice -n 10 timeout 300 $(GODOT) --headless --audio-driver Dummy --path godot --script res://studio/tests/test_weld.gd
	nice -n 10 timeout 900 $(GODOT) --headless --audio-driver Dummy --path godot --script res://studio/tests/test_spine_chain.gd
	nice -n 10 timeout 600 $(GODOT) --headless --audio-driver Dummy --path godot --script res://studio/tests/test_vertebrae.gd
	nice -n 10 timeout 600 $(GODOT) --headless --audio-driver Dummy --path godot --script res://studio/tests/test_spine_v.gd
	nice -n 10 timeout 600 $(GODOT) --headless --audio-driver Dummy --path godot --script res://studio/tests/test_picking_order.gd
	nice -n 10 timeout 600 $(GODOT) --headless --audio-driver Dummy --path godot --script res://studio/tests/test_budget.gd
	nice -n 10 timeout 900 $(GODOT) --headless --audio-driver Dummy --path godot --script res://studio/tests/test_live_drag.gd
	nice -n 10 timeout 300 $(GODOT) --headless --audio-driver Dummy --path godot --script res://studio/tests/test_thumbs.gd
	nice -n 10 timeout 600 $(GODOT) --headless --audio-driver Dummy --path godot --script res://game/tests/bar_names_test.gd
	node godot/studio/tests/node_check.js
# Creator direct manipulation (wheel scale, joints, spine arrows, actuator ring), real view, real input path.
.PHONY: godot-studio-ix-test godot-studio-ix-evidence
godot-studio-ix-test:
	nice -n 10 timeout 600 $(GODOT) --headless --path godot --script res://studio/tests/test_interaction.gd
	nice -n 10 timeout 600 $(GODOT) --headless --path godot --script res://studio/tests/test_stats_tile.gd
godot-studio-ix-evidence:
	@mkdir -p docs/evidence/godot/creator-ix
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --max-fps 30 --resolution 1280x720 --path godot \
	  --script res://studio/tests/ix_evidence.gd -- $(CURDIR)/docs/evidence/godot/creator-ix
godot-owner-evidence:
	@mkdir -p docs/evidence/godot/owner-tweaks
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --max-fps 30 --resolution 1280x720 --path godot \
	  --script res://studio/tests/owner_evidence.gd -- $(CURDIR)/docs/evidence/godot/owner-tweaks
.PHONY: godot-owner-evidence
# Godot creature module (M1a, godot/creature). Headless tests; the import step
# refreshes Godot's class_name cache. Evidence renders use software GL only.
.PHONY: godot-creature-test godot-creature-evidence
.PHONY: godot-creature-fit
# Part-fit check (docs/briefs/creature-fit.md): floating parts, teeth in the mouth, eyes in sockets, limb-root blend; 4 pilots + 10 seeded genomes.
godot-creature-fit:
	nice -n 10 timeout 600 $(GODOT) --headless --path godot --script res://creature/tests/test_fit.gd
godot-creature-test:
	nice -n 10 timeout 600 $(GODOT) --headless --path godot --import >/dev/null 2>&1 || true
	nice -n 10 timeout 600 $(GODOT) --headless --path godot --script res://creature/tests/test_creature.gd
	nice -n 10 timeout 600 $(GODOT) --headless --path godot --script res://creature/tests/test_realism.gd
	nice -n 10 timeout 300 $(GODOT) --headless --audio-driver Dummy --path godot --script res://creature/tests/test_species_mouth.gd
	nice -n 10 timeout 600 $(GODOT) --headless --path godot --script res://creature/tests/test_radial.gd
	nice -n 10 timeout 600 $(GODOT) --headless --path godot --script res://creature/tests/test_fit.gd
	nice -n 10 timeout 600 $(GODOT) --headless --path godot --script res://creature/tests/test_joint_fold.gd
# Radial body plans (docs/godot/CREATURE-RADIAL.md): per-species views, gait strips, lineup, island habitats, bilateral guard.
.PHONY: godot-radial-evidence
godot-radial-evidence:
	@mkdir -p docs/evidence/godot/radial
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 xvfb-run -a $(GODOT) --rendering-driver opengl3 --path godot --script res://creature/tools/radial_evidence.gd -- $(CURDIR)/docs/evidence/godot/radial
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 xvfb-run -a $(GODOT) --rendering-driver opengl3 --max-fps 15 --path godot --script res://game/tests/radial_island_evidence.gd -- $(CURDIR)/docs/evidence/godot/radial
	nice -n 10 $(GODOT) --headless --path godot --script res://creature/tools/mesh_hashes.gd 2>&1 | grep -v "^WARN\|   at:" | tee docs/evidence/godot/radial/bilateral_unchanged.txt
godot-creature-evidence:
	nice -n 10 timeout 600 $(GODOT) --headless --path godot --import >/dev/null 2>&1 || true
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 xvfb-run -a $(GODOT) --rendering-driver opengl3 --max-fps 15 --path godot --script res://creature/tools/render_evidence.gd
# Opt-in high-quality renderer tier (Forward+ / Vulkan: SSAO, SSIL, soft shadows, TAA; docs/godot/CREATURE-REALISM.md).
# Needs a Vulkan GPU, so run it on the desktop; the default tier stays GL Compatibility. Studio = the game's creator screen.
.PHONY: godot-play-hq godot-creature-realism-shots
godot-play-hq: godot
	$(GODOT) --rendering-method forward_plus --rendering-driver vulkan --path godot
# Before/after JPGs of the four pilot creatures (software GL; CPORE_REALISM=0 gives the old look). Usage: make godot-creature-realism-shots TAG=after
godot-creature-realism-shots:
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a $(GODOT) --rendering-driver opengl3 --max-fps 15 --path godot \
	  --script res://creature/tools/realism_shots.gd -- $(CURDIR)/docs/evidence/godot/creature-realism $(or $(TAG),after)
.PHONY: godot-loco-test
godot-loco-test:
	cd godot && timeout 300 nice -n 10 timeout 600 $(GODOT) --headless --path . --script locomotion/test/run_tests.gd

# L0 locomotion scorecard (docs/briefs/loco-score.md): 7 zoo bodies x 5 scenarios, visual rig sampled every frame, headless (no GPU).
# Writes docs/evidence/loco/score/<LABEL>/ (LABEL defaults to the short git hash). Compare: python3 tools/loco/compare.py <labelA> <labelB>
.PHONY: godot-loco-score
LOCO_LABEL ?= $(shell git rev-parse --short HEAD)
godot-loco-score: godot
	@rm -rf docs/evidence/loco/score/$(LOCO_LABEL)
	@mkdir -p docs/evidence/loco/score/$(LOCO_LABEL)
	nice -n 10 timeout 600 $(GODOT) --headless --fixed-fps 30 --path godot --script res://devtools/zoo/loco_score.gd -- $(CURDIR)/docs/evidence/loco/score/$(LOCO_LABEL)
	python3 tools/loco/summary.py docs/evidence/loco/score/$(LOCO_LABEL) > /dev/null
	python3 tools/loco/footfall_svg.py docs/evidence/loco/score/$(LOCO_LABEL)

# Movement-eval (owner name; docs/briefs/motion-eval.md, tracker M9.1): random bodies x terrain courses, broken checks + plausibility scores.
# make movement-eval (alias godot-motion-eval): fixed (7 zoo + 15 canon) + bank (60 seeded) bodies x 15 courses, headless, no pictures, MEVAL_SHARDS Godot processes.
# make movement-eval-full (alias godot-motion-eval-full): adds MEVAL_FRESH (first seed:count, default today's date) and the contact sheets of the 10 worst cases (software GL, xvfb).
# Output docs/evidence/loco/movement-eval/<label>/ (summary.md, cases.json, sheets/). Compare: python3 tools/loco/eval_compare.py <a> <b>.
# Owner blind sample: python3 tools/loco/eval_sample.py --label <label> --before <older build root>. Not part of `make test`.
.PHONY: godot-motion-eval godot-motion-eval-full movement-eval movement-eval-full movement-eval-quick movement-eval-gate
MEVAL_LABEL ?= $(shell git rev-parse --short HEAD)
MEVAL_SHARDS ?= 6
MEVAL_FRESH ?= $(shell date +%Y%m%d):20
movement-eval: godot-motion-eval
movement-eval-full: godot-motion-eval-full
godot-motion-eval: godot
	python3 tools/loco/motion_eval.py run --label $(MEVAL_LABEL) --sets fixed,bank --shards $(MEVAL_SHARDS)
movement-eval-quick: godot
	python3 tools/loco/motion_eval.py run --label quick-$(MEVAL_LABEL) --quick --shards $(MEVAL_SHARDS)
movement-eval-gate: godot
	python3 tools/loco/eval_gate.py --shards $(MEVAL_SHARDS) $(GATE_ARGS)
movement-eval-gate-test: godot
	python3 tools/loco/test_eval_gate.py
godot-motion-eval-full: godot
	python3 tools/loco/motion_eval.py run --label $(MEVAL_LABEL)-full --sets fixed,bank --fresh $(MEVAL_FRESH) --shards $(MEVAL_SHARDS) --sheets

# The whole game, headless: main -> menu -> Play -> encounter, rig contract, studio -> save -> Play (godot/game/tests/play_test.gd).
# Verb-first targeting through the real island (docs/briefs/verb-target.md); EVIDENCE=dir also writes the screenshots (software GL).
.PHONY: godot-verb-target-test godot-verb-target-evidence
godot-verb-target-test: godot
	nice -n 10 timeout 900 $(GODOT) --headless --fixed-fps 60 --path godot --script res://game/tests/verb_target_test.gd
godot-verb-target-evidence: godot
	@mkdir -p docs/evidence/godot/verb-target
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" \
	  $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution 1280x720 --path godot \
	  --script res://game/tests/verb_target_test.gd -- $(CURDIR)/docs/evidence/godot/verb-target
.PHONY: godot-nest-edit-test
godot-nest-edit-test: godot
	nice -n 10 timeout 300 $(GODOT) --headless --audio-driver Dummy --path godot --script res://game/tests/nest_edit_test.gd
	nice -n 10 timeout 300 $(GODOT) --headless --audio-driver Dummy --path godot --script res://game/tests/editor_eye_test.gd
.PHONY: godot-creator-solid-test
godot-creator-solid-test: godot
	nice -n 10 timeout 1200 $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/creator_solid_test.gd
	nice -n 10 timeout 7200 $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/editor_fuzz.gd -- seeds=1-20 steps=300 noshrink
# How far the body handles go in the alpha (A261): 2,000 random gestures, the stops, parts that stay on their spot, the legs' length, old bodies.
.PHONY: godot-creator-limits-test
godot-creator-limits-test: godot
	nice -n 10 timeout 1800 $(GODOT) --headless --audio-driver Dummy --path godot --script res://game/tests/creator_limits_test.gd
# The hand, the camera, the way in and out, with a real pointer in the real valley (A260).
.PHONY: godot-creator-hand-test
godot-creator-hand-test: godot
	nice -n 10 timeout 1200 $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/test_hand.gd
	nice -n 10 timeout 600 $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/test_camera_keep.gd
	nice -n 10 timeout 900 $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/test_editor_fade.gd
.PHONY: godot-nest-family-test godot-nest-family-evidence
godot-nest-family-test: godot
	nice -n 10 timeout 900 $(GODOT) --headless --fixed-fps 60 --path godot --script res://game/tests/nest_family_test.gd
godot-nest-family-evidence: godot
	@mkdir -p docs/evidence/godot/verb-target
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" \
	  $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution 1280x720 --path godot \
	  --script res://game/tests/nest_family_test.gd -- $(CURDIR)/docs/evidence/godot/verb-target
# A73: the way out of the nest editor (Done / Cancel / Enter / Esc, the confirm panel) and the hatch sequence timeline, headless.
.PHONY: godot-editor-exit-test godot-editor-exit-evidence
godot-editor-exit-test: godot
	nice -n 10 timeout 300 $(GODOT) --headless --audio-driver Dummy --path godot --script res://game/tests/editor_exit_test.gd
	nice -n 10 timeout 900 $(GODOT) --headless --audio-driver Dummy --path godot --script res://game/tests/editor_exit_owner_test.gd
	nice -n 10 timeout 5400 $(GODOT) --headless --audio-driver Dummy --path godot --script res://game/tests/editor_monkey_test.gd
	nice -n 10 timeout 300 $(GODOT) --headless --audio-driver Dummy --path godot --script res://game/tests/skip_test.gd
godot-editor-exit-evidence: godot
	@mkdir -p docs/evidence/godot/editor-exit
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 600 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --resolution 1280x720 --path godot \
	  --script res://studio/tests/editor_exit_sizes_evidence.gd -- $(CURDIR)/docs/evidence/godot/editor-exit
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1200 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --fixed-fps 15 --resolution 1280x720 --path godot \
	  --script res://game/tests/editor_exit_evidence.gd -- $(CURDIR)/docs/evidence/godot/editor-exit
.PHONY: godot-play-test godot-wire-evidence
QUALITY ?=
godot-play-test: godot
	nice -n 10 timeout 900 $(GODOT) --headless --fixed-fps 60 --path godot --script res://game/tests/play_test.gd $(if $(QUALITY),-- $(QUALITY),)
.PHONY: godot-run-attack-test
godot-run-attack-test: godot
	nice -n 10 timeout 300 $(GODOT) --headless --fixed-fps 60 --path godot --script res://game/tests/run_attack_test.gd
godot-wire-evidence: godot
	@mkdir -p docs/evidence/godot/wire
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1200 xvfb-run -a $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution 1280x720 --path godot \
	  --script res://game/tests/wire_evidence.gd -- $(CURDIR)/docs/evidence/godot/wire

# Camera occlusion and snaps (creature-loop T4): a bot walks forest, rock and slope routes on the real island; gates < 2% of frames
# occluded (body centre or head hidden from the camera), 0 snaps. CAM_ARGS e.g. "seed=2 z=0.15", or "legacy" for the before numbers.
.PHONY: godot-camera-test
CAM_ARGS ?=
godot-camera-test: godot
	nice -n 10 timeout 1500 $(GODOT) --headless --fixed-fps 60 --path godot --script res://game/tests/camera_test.gd -- $(CAM_ARGS)

# CAMERA-ZOOM s4 evidence: the z = 0..1 strip and frame times on the real island (software GL).
.PHONY: godot-camera-evidence
godot-camera-evidence: godot
	@mkdir -p docs/evidence/godot/camera
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" \
	  $(GODOT) --rendering-driver opengl3 --resolution 1280x720 --path godot \
	  --script res://game/tests/camera_evidence.gd -- $(CURDIR)/docs/evidence/godot/camera

# Rock and terrain material (docs/godot/PLAN-rock.md). Evidence frames use software GL; the benchmark does NOT: the owner
# runs it on the real GPU (make godot-rock-bench TIER=auto). Read it as mean/p95 frame ms per view (docs/godot/ROCK.md).
.PHONY: godot-rock-evidence godot-rock-bench godot-rock-stretch-test
ROCK_OUT ?= $(CURDIR)/docs/evidence/godot/rock/after
TIER ?= auto
ROCK_VIEWS ?= chase,mid,far,cliff_lit,cliff_shade
ROCK_GRASS ?= 60000
ROCK_MASKS ?= masks
godot-rock-evidence: godot
	@mkdir -p $(ROCK_OUT)
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1200 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution 1280x720 --path godot \
	  --script res://game/tests/rock_evidence.gd -- $(ROCK_OUT) $(ROCK_VIEWS) $(ROCK_GRASS) $(ROCK_MASKS)
godot-rock-bench: godot
	@mkdir -p $(CURDIR)/docs/evidence/godot/rock
	nice -n 5 timeout 1800 $(GODOT) --path godot --resolution 1920x1080 --script res://game/tests/bench_terrain.gd -- $(CURDIR)/docs/evidence/godot/rock $(TIER)
# Same benchmark under llvmpipe, only for a relative new/old ratio (a few frames; never a GPU number).
.PHONY: godot-rock-bench-sw
godot-rock-bench-sw: godot
	@mkdir -p $(ROCK_OUT)
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1800 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --resolution 1280x720 --path godot \
	  --script res://game/tests/bench_terrain.gd -- $(ROCK_OUT) $(TIER) 40 10 60000
# Terrain v5 (visual erosion, docs/TERRAIN.md): generator timings and memory (CPU), look frames (8 views + 4 close-ups, software GL) and the GPU
# benchmark the owner runs on the RTX (make godot-terrain-bench TIER=high; windowed, vsync off; writes docs/evidence/godot/terrain-v5/bench-*.json).
.PHONY: godot-visual-bench godot-terrain-look godot-terrain-bench
# v5's frames stay in terrain-v5/after (the "before" of the photographic materials, docs/godot/ROCK.md).
LOOK_OUT ?= $(CURDIR)/docs/evidence/godot/terrain-photo/after
BENCH_OUT ?= $(CURDIR)/docs/evidence/godot/terrain-photo
LOOK_VIEWS ?= cliff_lit,cliff_shade,ridge,scree,valley,coast,far,river,mid,close_gully,close_scree,close_cliff,close_bank,close_cave
godot-visual-bench: godot
	@mkdir -p docs/evidence/godot/terrain-v5
	nice -n 10 timeout 900 $(GODOT) --headless --path godot --script res://game/tests/bench_visual.gd -- 1 $(CURDIR)/docs/evidence/godot/terrain-v5/bench-visual-gen.json
godot-terrain-look: godot
	@mkdir -p $(LOOK_OUT)
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1700 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution 1280x720 --path godot \
	  --script res://game/tests/look_evidence.gd -- $(LOOK_OUT) $(LOOK_VIEWS)
godot-terrain-bench: godot
	@mkdir -p $(BENCH_OUT)
	nice -n 5 timeout 1800 $(GODOT) --path godot --resolution 1920x1080 --script res://game/tests/bench_terrain.gd -- $(BENCH_OUT) $(TIER)
# The same benchmark under llvmpipe (a few frames, a relative ratio against another checkout's run, never a GPU number).
.PHONY: godot-terrain-bench-sw
godot-terrain-bench-sw: godot
	@mkdir -p $(BENCH_OUT)
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1800 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --resolution 1280x720 --path godot \
	  --script res://game/tests/bench_terrain.gd -- $(BENCH_OUT) $(TIER) 40 10 60000
# The stretch, sign and strata tests, once per quality tier (low, medium, high).
godot-rock-stretch-test: godot
	for t in low medium high; do \
	  LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 600 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --max-fps 15 --path godot \
	    --script res://game/tests/rock_stretch_test.gd -- $$t || exit 1; \
	done

# PLAN-feel: how the creature feels to steer (C motion rule + the real Godot pipeline), writes docs/evidence/godot/feel/measurements.json.
# Wings and flight test mode (dev builds): `make godot-fly` plays the light winged test creature on a cliff plateau.
.PHONY: godot-fly godot-flight-test godot-flight-evidence
godot-fly:
	$(GODOT) --path godot -- --scenario creature/flight_cliff
godot-flight-test: godot
	nice -n 10 timeout 600 $(GODOT) --headless --fixed-fps 30 --path godot --script res://game/tests/flight_evidence.gd
godot-flight-evidence: godot
	@mkdir -p docs/evidence/godot/wings-flight
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1800 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 --path godot \
	  --script res://game/tests/flight_evidence.gd -- $(CURDIR)/docs/evidence/godot/wings-flight

.PHONY: godot-feel-test godot-feel-evidence
godot-feel-test: godot
	nice -n 10 timeout 600 $(GODOT) --headless --fixed-fps 60 --path godot --script res://game/tests/feel_test.gd -- $(CURDIR)/docs/evidence/godot/feel
godot-feel-evidence: godot
	@mkdir -p docs/evidence/godot/feel
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" \
	  $(GODOT) --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 --path godot \
	  --script res://game/tests/feel_evidence.gd -- $(CURDIR)/docs/evidence/godot/feel

# Procedural action animation (G77, godot/actions): headless tests with a scripted feed (no GDExtension needed).
.PHONY: godot-actions-test godot-actions-evidence
godot-actions-test:
	nice -n 10 timeout 600 $(GODOT) --headless --path godot --import >/dev/null 2>&1 || true
	cd godot && nice -n 10 timeout 900 $(GODOT) --headless --path . --script actions/test/run_tests.gd
godot-actions-evidence:
	@mkdir -p docs/evidence/godot/actions
	cd godot && LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1200 xvfb-run -a $(GODOT) --rendering-driver opengl3 --resolution 1280x720 --path . \
	  --script actions/test/capture.gd -- out=$(CURDIR)/docs/evidence/godot/actions $(ARGS)

# C1-nav: GO pathfinding on the generated island (20 seeded far targets, planner timing, determinism).
$(BUILD)/nav_test: tests/test_nav.c tests/island_gen.h $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) -O2 $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
.PHONY: nav-test
nav-test: $(BUILD)/nav_test
	@failed=0; for seed in 1 7 42; do nice -n 10 ./$(BUILD)/nav_test --island star $$seed || failed=1; done; test $$failed -eq 0

# A21 evidence: the hotbar and the loadout panel (software GL).
.PHONY: godot-loadout-evidence
godot-loadout-evidence: godot
	@mkdir -p docs/evidence/godot/loadout
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 600 xvfb-run -a $(GODOT) --rendering-driver opengl3 --max-fps 15 \
	  --resolution 1280x720 --path godot --script res://game/tests/loadout_evidence.gd -- $(CURDIR)/docs/evidence/godot/loadout

# ---- lore (docs/LORE-FORMAT.md, tools/lore/README.md) ----
.PHONY: lore-check lore-refcheck
lore-check:
	python3 -m unittest discover tools/lore/tests
	python3 tools/lore/validate.py
	python3 tools/lore/render.py
	git diff --exit-code -- docs/creatures docs/lore
	@if git status --porcelain docs/creatures docs/lore | grep -q '^??'; then echo "untracked rendered docs: git add them"; exit 1; fi
lore-refcheck:
	python3 tools/lore/refcheck.py

$(BUILD)/lineage_test: tests/test_lineage_ledger.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
test: lineage-test
.PHONY: lineage-test
lineage-test: $(BUILD)/lineage_test $(BUILD)/lineage_evolution_test $(BUILD)/lineage_social_test
	./$(BUILD)/lineage_social_test
	./$(BUILD)/lineage_test
	./$(BUILD)/lineage_evolution_test
$(BUILD)/lineage_evolution_test: tests/test_lineage_evolution.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)

$(BUILD)/lineage_social_test: tests/test_lineage_social.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)

$(BUILD)/creature_types_test: tests/test_creature_types.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
test: creature-types-test
.PHONY: creature-types-test
creature-types-test: $(BUILD)/creature_types_test
	./$(BUILD)/creature_types_test

.PHONY: godot-lineage-test godot-lineage-evidence
godot-lineage-test: godot
	nice -n 10 timeout 60 $(GODOT) --headless --path godot --check-only --script res://game/tests/lineage_test.gd
	nice -n 10 timeout 120 $(GODOT) --headless --path godot --script res://game/tests/lineage_test.gd
	nice -n 10 timeout 60 $(GODOT) --headless --path godot --check-only --script res://game/tests/lineage_island_test.gd
	nice -n 10 timeout 180 $(GODOT) --headless --path godot --script res://game/tests/lineage_island_test.gd
godot-lineage-evidence: godot
	nice -n 10 timeout 60 $(GODOT) --headless --path godot --check-only --script res://game/tests/lineage_test.gd
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 120 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution 1280x720 --path godot --script res://game/tests/lineage_test.gd -- --evidence
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 300 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution 1280x720 --path godot --script res://game/tests/lineage_island_test.gd -- --evidence
# A208 species-id: 12-species social tables, slug key, cousin export keys. Plain, then UBSan and ASan on the core sources.
.PHONY: species-id-test
species-id-test: $(BUILD)/species_id_test
	./$(BUILD)/species_id_test
	gcc -O1 -g -std=c99 -fsanitize=undefined,address -fno-sanitize-recover=all -Icore/include -D_POSIX_C_SOURCE=200809L -ffp-contract=off tests/test_species_id.c apps/combat_bots.c $(wildcard core/src/*.c) -o $(BUILD)/species_id_san -lm && nice -n 10 ./$(BUILD)/species_id_san
$(BUILD)/species_id_test: tests/test_species_id.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)

# C2 social layer (core/src/stage_social.c)
$(BUILD)/social_test: tests/test_social.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)

# The diegetic UI (docs/godot/UI-DIEGETIC.md, PLAN-ui-diegetic.md). Render test of the ground marks (software GL), then one capture per mockup state (JPG).
.PHONY: godot-ground-marks-render-test
godot-ground-marks-render-test: godot
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" \
	  $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution 1280x720 --path godot --script res://game/tests/render_ground_marks.gd
# The open-world song duel (docs/briefs/song-world.md): stills and a clip of a duel on the island (about 15 min in software GL), and the animation strips of the duel on three creator bodies
# (side and front views) -> docs/evidence/song-world/ (software GL, silent)
.PHONY: godot-song-world-evidence
godot-song-world-evidence: godot
	@mkdir -p docs/evidence/song-world
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1800 xvfb-run -a -s "-screen 0 1280x720x24" \
	  $(GODOT) --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 15 --path godot \
	  --script res://game/tests/song_world_evidence.gd -- $(CURDIR)/docs/evidence/song-world duel,video 1
	ffmpeg -v error -y -framerate 15 -i docs/evidence/song-world/frames/f%05d.jpg -c:v libx264 -crf 29 -pix_fmt yuv420p docs/evidence/song-world/duel.mp4
	rm -rf docs/evidence/song-world/frames
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" \
	  $(GODOT) --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://actions/test/song_capture.gd -- out=$(CURDIR)/docs/evidence/song-world creatures=Merodeador,Zancuda,Babosa
.PHONY: godot-ui-diegetic-evidence
godot-ui-diegetic-evidence: godot
	@mkdir -p docs/evidence/godot/ui-diegetic
	for run in "move_marker,idle,selected,befriend,combat,carcass,low_health,menu,loadout,keys,minimap midday" \
	  "befriend dawn" "combat evening" "sheet midday"; do \
	  LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1800 xvfb-run -a -s "-screen 0 1280x720x24" \
	    $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution 1280x720 --path godot \
	    --script res://tests/ui_diegetic_evidence.gd -- $(CURDIR)/docs/evidence/godot/ui-diegetic $$run || exit 1; \
	done

# C2 social loop through the real island and UI (software GL). Evidence strip: make godot-social-evidence
.PHONY: godot-social-test godot-social-evidence
godot-social-test: godot
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" \
	  $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution 1280x720 --path godot --script res://game/tests/social_flow.gd
# "Social any creature at any time, or a message says why not" (docs/briefs/social-any.md): every species and state, on both valleys, headless,
# in a user folder of its own.
.PHONY: godot-social-any-test
godot-social-any-test: godot
	@for i in star greybox; do \
	  XDG_DATA_HOME=$(abspath $(BUILD))/social-any-user XDG_CONFIG_HOME=$(abspath $(BUILD))/social-any-user nice -n 10 timeout 1200 \
	    $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/social_any_test.gd -- island=$$i || exit 1; \
	done
.PHONY: godot-social-any-evidence
godot-social-any-evidence: godot
	@for i in star greybox; do \
	  XDG_DATA_HOME=$(abspath $(BUILD))/social-any-user XDG_CONFIG_HOME=$(abspath $(BUILD))/social-any-user LIBGL_ALWAYS_SOFTWARE=1 \
	    nice -n 10 timeout 1200 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 \
	    --path godot --script res://game/tests/social_any_shots.gd -- island=$$i shots=$(CURDIR)/docs/evidence/social-any || exit 1; \
	done
# Ten simulated minutes on the real island through the real input path (software GL under xvfb); a strip of JPG frames
# goes to docs/evidence/godot/soak/. Wall time is 15-25 minutes on a loaded machine. Script errors fail the target.
.PHONY: godot-soak
godot-soak: godot
	@mkdir -p docs/evidence/godot/soak
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 3000 xvfb-run -a -s "-screen 0 1280x720x24" \
	  $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution 1280x720 --path godot \
	  --script res://game/tests/island_soak.gd -- $(CURDIR)/docs/evidence/godot/soak $(or $(MINUTES),10) 2>&1 | tee /tmp/godot-soak.log; \
	  ! grep -q "SCRIPT ERROR" /tmp/godot-soak.log && grep -q "^soak: .* 0 failures" /tmp/godot-soak.log
godot-social-evidence: godot
	@mkdir -p docs/evidence/godot/social
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" \
	  $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution 1280x720 --path godot --script res://game/tests/social_flow.gd -- $(CURDIR)/docs/evidence/godot/social

.PHONY: godot-zoo-evidence
godot-zoo-evidence: godot
	@mkdir -p docs/evidence/godot/steering
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 600 xvfb-run -a -s "-screen 0 1280x720x24" \
	  $(GODOT) --rendering-driver opengl3 --resolution 1280x720 --path godot \
	  --script res://devtools/tests/zoo_evidence.gd -- $(CURDIR)/docs/evidence/godot/steering

$(BUILD)/plan_test: tests/test_plan.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)

$(BUILD)/parts_nest_test: tests/test_parts_nest.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)

# Owner review videos: every part (old/A/B/C), the mouth candidates and before/after species, rotating, drawn by the game
# in software GL. Output build/parts-review/turntables/index.html (git-ignored). See tools/media/turntable_parts.py.
.PHONY: parts-turntables
parts-turntables:
	python3 tools/media/turntable_parts.py all

.PHONY: godot-parts-nest-test
godot-parts-nest-test:
	$(GODOT) --headless --path godot --check-only --script res://game/tests/parts_nest_test.gd
	$(GODOT) --headless --path godot --script res://game/tests/parts_nest_test.gd
# C1 curated round trips, actual steering and deterministic trajectory replay.
$(BUILD)/routes_test: tests/test_routes.c tests/island_gen.h $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
.PHONY: routes-test
routes-test: $(BUILD)/routes_test
	python3 tools/routes/fixtures.py --check
	@failed=0; for seed in 1 7 42; do nice -n 10 ./$(BUILD)/routes_test --island star $$seed || failed=1; done; test $$failed -eq 0
.PHONY: godot-route-events-test
godot-route-events-test: godot
	nice -n 10 timeout 120 $(GODOT) --headless --path godot --script res://game/tests/test_route_events.gd

$(BUILD)/moves_recipes_test: tests/test_moves_recipes.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) -DCP_COMBAT_TEST $< core/src/combat.c $(BUILD)/libcpore.a -o $@ $(LDLIBS)
test: $(BUILD)/moves_recipes_test

.PHONY: godot-moves-recipes-test
godot-moves-recipes-test:
	$(GODOT) --headless --path godot --check-only --script res://game/tests/moves_recipes_test.gd
	$(GODOT) --headless --path godot --script res://game/tests/moves_recipes_test.gd

# C2 secrets: meteor shards, hidden cave chamber, day/night, Acechalunas and Babosa (tests/test_secrets.c)
$(BUILD)/secrets_test: tests/test_secrets.c tests/island_gen.h $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
.PHONY: secrets-test
secrets-test: $(BUILD)/secrets_test
	nice -n 10 ./$(BUILD)/secrets_test flat
	@failed=0; for seed in 1 7 42; do nice -n 10 ./$(BUILD)/secrets_test --island star $$seed || failed=1; done; test $$failed -eq 0

# The field journal (G38, godot/ui/journal_*.gd): every section and spread, ES and EN, plus overflow cases (software GL, JPG).
# Small laptop: make godot-journal-evidence RES=1024x600 SUFFIX=_1024x600
.PHONY: godot-journal-evidence
godot-journal-evidence: godot
	@mkdir -p docs/evidence/godot/journal
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 $(or $(RES),1280x720)x24" $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution $(or $(RES),1280x720) --path godot \
	  --script res://game/tests/journal_evidence.gd -- $(CURDIR)/docs/evidence/godot/journal $(SUFFIX)

# Nest overlay layout, Esc and the end-of-lineage overlay at small-laptop sizes (software GL, JPG).
.PHONY: godot-journal-nest-evidence
godot-journal-nest-evidence: godot
	@mkdir -p docs/evidence/godot/journal/nest
	for cfg in "1280 720 es" "1024 600 es" "1024 600 en"; do set -- $$cfg; \
	  LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 600 xvfb-run -a -s "-screen 0 $$1x$$2x24" $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution $$1x$$2 --path godot \
	    --script res://game/tests/journal_nest_evidence.gd -- $(CURDIR)/docs/evidence/godot/journal/nest $$3 _$$1x$$2_$$3 || exit 1; done

# World-look evidence (docs/godot/WORLD-LOOK-WL1.md): shared cameras for every world-look slice, software GL.
# make godot-world-look OUT=dir [QUALITY=low|medium|high] [SHOTS=prefixes]
.PHONY: godot-world-look
WL_OUT ?= $(CURDIR)/docs/evidence/godot/world-look/after
WL_QUALITY ?= medium
WL_SHOTS ?= valley_chase,valley_east,vista_wide,riverbank,forest_floor,madre_spring,tier_valley,rk_,sh_
godot-world-look: godot
	@mkdir -p $(WL_OUT)
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1800 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --max-fps 15 --resolution 1280x720 --path godot \
	  --script res://game/tests/world_look_evidence.gd -- $(WL_OUT) $(WL_QUALITY) base $(WL_SHOTS)

# Visual scorecard (docs/briefs/look-score.md): fixed cameras x dawn/midday/dusk/night x low+medium tier, plus creature close-ups, software GL.
# The two tiers and the creature stage run in parallel (the island build dominates); --fixed-fps keeps shader TIME deterministic.
# Writes docs/evidence/look/score/<LABEL>/ (LABEL defaults to the short git hash). Compare: python3 tools/look/compare.py <labelA> <labelB>
.PHONY: godot-look-score
LOOK_LABEL ?= $(shell git rev-parse --short HEAD)
LOOK_DIR = $(CURDIR)/docs/evidence/look/score/$(LOOK_LABEL)
godot-look-score: godot
	@rm -rf $(LOOK_DIR)
	@mkdir -p $(LOOK_DIR)
	@set -e; pids=""; \
	for q in low medium; do \
	  LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1500 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 --path godot \
	    --script res://game/tests/look_score_world.gd -- $(LOOK_DIR) $$q > $(LOOK_DIR)/.log_$$q.txt 2>&1 & pids="$$pids $$!"; sleep 5; done; \
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 --path godot \
	  --script res://creature/tools/look_score_creatures.gd -- $(LOOK_DIR) > $(LOOK_DIR)/.log_creatures.txt 2>&1 & pids="$$pids $$!"; \
	fail=0; for p in $$pids; do wait $$p || fail=1; done; \
	test $$fail = 0 || { echo "look-score capture failed (logs in $(LOOK_DIR)/.log_*.txt)"; exit 1; }
	python3 tools/look/score.py $(LOOK_DIR)
	@rm -f $(LOOK_DIR)/.log_*.txt

# Creator editor scorecard (docs/briefs/creator-score.md): scripted replay in the real editor under software GL, mask + UI-only passes,
# studio/ui/first-quest gates, then tools/creator/score.py against the owner's reference video numbers (reference.json).
# CREATOR_GATES=quick skips the first-quest e2e. Writes docs/evidence/godot/creator-score/<LABEL>/. Compare: python3 tools/creator/compare.py <baseline> <label>
.PHONY: godot-creator-score
CREATOR_LABEL ?= $(shell git rev-parse --short HEAD)
CREATOR_GATES ?= all
CREATOR_DIR = $(CURDIR)/docs/evidence/godot/creator-score/$(CREATOR_LABEL)
godot-creator-score: godot
	@rm -rf $(CREATOR_DIR)
	@mkdir -p $(CREATOR_DIR)
	nice -n 10 timeout 120 $(GODOT) --headless --path godot --check-only --script res://studio/tests/creator_replay.gd
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 600 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 --path godot \
	  --script res://studio/tests/creator_replay.gd -- $(CREATOR_DIR) > $(CREATOR_DIR)/.log_replay.txt 2>&1 || { tail -20 $(CREATOR_DIR)/.log_replay.txt; exit 1; }
	GODOT=$(GODOT) tools/creator/gates.sh $(CREATOR_DIR) $(if $(filter quick,$(CREATOR_GATES)),quick,)
	python3 tools/creator/score.py $(CREATOR_DIR)
	@rm -f $(CREATOR_DIR)/.log_replay.txt

# Creature-loop scorecard (docs/plans/creature-loop.md T1): the first-quest bot plays the whole chain on 3 seeds, headless, and every
# beat is recorded by devtools/loop (Game.loop_event -> JSONL). tools/loop/score.py turns the files into time-to-beat, deaths, fights per
# kill, befriend tries, dead time, DNA, novelty, species and the plan's pass/fail. LOOP_STRICT=1 makes failing targets fail the make.
# Writes docs/evidence/loop/score/<LABEL>/ (LABEL defaults to the short git hash). Compare: python3 tools/loop/compare.py <baseline> <label>
# A real play session scores the same way: python3 tools/loop/score.py --session ~/.local/share/godot/app_userdata/<project>/loop/<stamp>.jsonl
.PHONY: godot-loop-score godot-loop-test godot-loop-duel
LOOP_LABEL ?= $(shell git rev-parse --short HEAD)
LOOP_SEEDS ?= 1 7 42
LOOP_DIR = $(CURDIR)/docs/evidence/loop/score/$(LOOP_LABEL)
godot-loop-score: godot
	@rm -rf $(LOOP_DIR)
	@mkdir -p $(LOOP_DIR)
	@set -e; pids=""; for s in $(LOOP_SEEDS); do \
	  CPORE_TEST=1 CPORE_LOOP_FILE=$(LOOP_DIR)/seed$$s.jsonl nice -n 10 timeout 900 $(GODOT) --headless --fixed-fps 60 --path godot \
	    --script res://game/tests/first_quest_e2e.gd -- seed=$$s > $(LOOP_DIR)/.log_seed$$s.txt 2>&1 & pids="$$pids $$!"; sleep 3; done; \
	fail=0; for p in $$pids; do wait $$p || fail=1; done; \
	for s in $(LOOP_SEEDS); do grep -q "^e2e final" $(LOOP_DIR)/.log_seed$$s.txt || { echo "seed $$s: the bot did not finish (log: $(LOOP_DIR)/.log_seed$$s.txt)"; fail=1; }; done; \
	python3 tools/loop/score.py $(LOOP_DIR); \
	if [ $$fail != 0 ]; then echo "loop-score: a bot run failed its own e2e checks (the scorecard above still counts what it recorded; logs: $(LOOP_DIR)/.log_seed*.txt)"; test "$$LOOP_STRICT" != 1 || exit 1; fi
	@rm -f $(LOOP_DIR)/.log_seed*.txt
# One deliberate Garfio duel per seed, at full hp, one Godot at a time (a won duel kills the only Garfio, so one sample per seed).
DUEL_SEEDS ?= 1 2 3 4 5 6 7 8
DUEL_DIR = $(CURDIR)/docs/evidence/loop/score/duel-$(LOOP_LABEL)
godot-loop-duel: godot
	@rm -rf $(DUEL_DIR); mkdir -p $(DUEL_DIR)
	@for s in $(DUEL_SEEDS); do CPORE_TEST=1 nice -n 10 timeout 600 $(GODOT) --headless --fixed-fps 60 --path godot --script res://game/tests/first_quest_e2e.gd -- seed=$$s duel 2>&1 | grep "^duel seed=" | tee -a $(DUEL_DIR)/duels.txt; done
	@python3 -c "import re,sys; r=[l.split()[2].split('=')[1] for l in open('$(DUEL_DIR)/duels.txt')]; w=r.count('win'); print('Garfio duels: %d won of %d (%.0f%%), target 35-80%%' % (w,len(r),100.0*w/max(1,len(r))))" | tee $(DUEL_DIR)/summary.txt
godot-loop-test: godot
	nice -n 10 timeout 300 $(GODOT) --headless --path godot --script res://devtools/tests/run_devtools_tests.gd
	python3 tools/loop/test_score.py

godot-cell2-evidence:
	@mkdir -p docs/evidence/godot/cell2
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a $(GODOT) --rendering-driver opengl3 --path godot --script res://cell/tests/cell2_evidence.gd -- $(CURDIR)/docs/evidence/godot/cell2

$(BUILD)/run_fall_test: tests/test_run_fall.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
$(BUILD)/speeds_test: tests/test_speeds.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
.PHONY: speeds-test
speeds-test: $(BUILD)/speeds_test
	./$(BUILD)/speeds_test
test: speeds-test

.PHONY: godot-eat-evidence
godot-eat-evidence:
	@mkdir -p docs/evidence/godot/eat-loading
	cd godot && LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1200 xvfb-run -a $(GODOT) --rendering-driver opengl3 --resolution 1280x720 --path . \
	  --script actions/test/eat_capture.gd -- out=$(CURDIR)/docs/evidence/godot/eat-loading $(ARGS)

# The island entry loading screen, headless (docs/godot/EAT-LOADING.md).
.PHONY: godot-entry-test
godot-entry-test: godot
	nice -n 10 timeout 900 $(GODOT) --headless --path godot --script res://game/tests/test_entry_loading.gd
.PHONY: godot-entry-evidence
godot-entry-evidence: godot
	@mkdir -p docs/evidence/godot/eat-loading
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1800 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --resolution 1280x720 --path godot \
	  --script res://game/tests/entry_evidence.gd -- out=$(CURDIR)/docs/evidence/godot/eat-loading
# First quest: digging, fossil beds, the fire gland and the flamethrower (tests/test_first_quest.c)
$(BUILD)/first_quest_test: tests/test_first_quest.c tests/island_gen.h $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
.PHONY: pack-test
pack-test: $(BUILD)/pack_test
	nice -n 10 ./$(BUILD)/pack_test
$(BUILD)/pack_test: tests/test_pack.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
.PHONY: multifight-test
multifight-test: $(BUILD)/multifight_test
	nice -n 10 ./$(BUILD)/multifight_test
$(BUILD)/multifight_test: tests/test_multifight.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
.PHONY: nest-test
nest-test: $(BUILD)/nest_test
	nice -n 10 ./$(BUILD)/nest_test
$(BUILD)/nest_test: tests/test_nest.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
.PHONY: bodies-test
bodies-test: $(BUILD)/bodies_test
	nice -n 10 ./$(BUILD)/bodies_test
$(BUILD)/bodies_test: tests/test_bodies.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
.PHONY: flee-test
flee-test: $(BUILD)/flee_test
	nice -n 10 ./$(BUILD)/flee_test
$(BUILD)/flee_test: tests/test_flee.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
.PHONY: spit-test
spit-test: $(BUILD)/spit_test
	nice -n 10 ./$(BUILD)/spit_test
$(BUILD)/spit_test: tests/test_spit.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
.PHONY: attack-test
attack-test: $(BUILD)/attack_test
	nice -n 10 ./$(BUILD)/attack_test
$(BUILD)/attack_test: tests/test_attack.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
.PHONY: song-test
song-test: $(BUILD)/song_test
	nice -n 10 ./$(BUILD)/song_test
$(BUILD)/song_test: tests/test_song.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
.PHONY: first-quest-test
first-quest-test: $(BUILD)/first_quest_test
	nice -n 10 ./$(BUILD)/first_quest_test flat
	@failed=0; for seed in 1 7 42; do nice -n 10 ./$(BUILD)/first_quest_test --island star $$seed || failed=1; done; test $$failed -eq 0

# First quest: the whole chain played by a bot through the real verbs (kill, befriend, dig, wings, fire gland, flamethrower)
.PHONY: godot-first-quest-e2e godot-first-quest-evidence
# Runs the chain twice from the same seed and compares the final tick and world hash: the bot and the world are deterministic.
# The replay starts from scenarios/creature/after_first_loop: whoever re-saves that scenario re-records this line in the same commit.
# INTERIM (second combat merge, A277; before it 3431 b26a2921e0b2df2c): it is recorded again at the end of package 8.
FIRST_QUEST_GOLDEN := tick=3136 hash=1a1596cce38fdeb5
godot-first-quest-e2e: godot
	nice -n 10 timeout 1500 $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/first_quest_e2e.gd -- $(E2E_ARGS) | tee $(BUILD)/e2e_run1.txt
	nice -n 10 timeout 1500 $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/first_quest_e2e.gd -- $(E2E_ARGS) > $(BUILD)/e2e_run2.txt
	@grep "^e2e final" $(BUILD)/e2e_run1.txt > $(BUILD)/e2e_final1.txt; grep "^e2e final" $(BUILD)/e2e_run2.txt > $(BUILD)/e2e_final2.txt; \
	  test -s $(BUILD)/e2e_final1.txt && diff $(BUILD)/e2e_final1.txt $(BUILD)/e2e_final2.txt && echo "replay: the second run ends at the same tick and world hash"
	@test -n "$(E2E_ARGS)" || grep -q "^e2e final $(FIRST_QUEST_GOLDEN) " $(BUILD)/e2e_final1.txt || { echo "FAIL first-quest golden: expected $(FIRST_QUEST_GOLDEN), got:"; cat $(BUILD)/e2e_final1.txt; exit 1; }
godot-first-quest-evidence: godot
	@mkdir -p docs/evidence/godot/first-quest
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 2400 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --fixed-fps 60 --resolution 1280x720 --path godot \
	  --script res://game/tests/first_quest_e2e.gd -- evidence=$(CURDIR)/docs/evidence/godot/first-quest $(E2E_ARGS)
	python3 tools/contact_sheet.py docs/evidence/godot/first-quest docs/evidence/godot/first-quest/contact_sheet.png 3 640
$(BUILD)/radial_species_test: tests/test_radial_species.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
.PHONY: radial-species-test
radial-species-test: $(BUILD)/radial_species_test
	./$(BUILD)/radial_species_test
test: radial-species-test

# T15 visual CPU frame buckets. Software/headless only; startup/warmup excluded.
# FRAME_MODE=baseline replays the old full-rate/yaw+unused-integral paths for comparison.
.PHONY: godot-frame-bench godot-frame-test
FRAME_MODE ?= optimized
FRAME_FRAMES ?= 600
FRAME_USER_DIR ?= /tmp/cpore-frame-bench
FRAME_GODOT_ENV = XDG_CONFIG_HOME=$(FRAME_USER_DIR)/config XDG_DATA_HOME=$(FRAME_USER_DIR)/data LIBGL_ALWAYS_SOFTWARE=1
godot-frame-bench: godot
	$(FRAME_GODOT_ENV) nice -n 10 timeout 60 $(GODOT) --headless --rendering-driver opengl3 --path godot --check-only --script res://game/tests/frame_bench.gd
	@set -e; for scenario in nest_start crowd nest_all; do \
	  $(FRAME_GODOT_ENV) nice -n 10 timeout 180 $(GODOT) --headless --rendering-driver opengl3 --fixed-fps 60 --path godot \
	  --script res://game/tests/frame_bench.gd -- scenario=$$scenario frames=$(FRAME_FRAMES) $(FRAME_MODE); done
godot-frame-test:
	$(FRAME_GODOT_ENV) nice -n 10 timeout 60 $(GODOT) --headless --rendering-driver opengl3 --path godot --check-only --script res://game/tests/test_frame_lod.gd
	$(FRAME_GODOT_ENV) nice -n 10 timeout 60 $(GODOT) --headless --rendering-driver opengl3 --path godot --script res://game/tests/test_frame_lod.gd

# Island review camera path (docs/plans/island-realism.md section 2, step P0): OG0..OG9 at dawn/midday/dusk/night, software GL, one Godot at a time.
#   make godot-island-path [LABEL=<name>] [PATH_TIER=low|medium|low,medium] [LAYOUT=star|1|0] [ISLAND=<terrain params json>] [SHOTS=OG2,OG5] [TODS=dawn,night] [PATH_OUT=<dir>]
# LAYOUT=star (default since B1) is the game's island, the frozen Star massif desc; LAYOUT=1 is the layout-1 lab island (terrain_cli layout-json, no climate);
# LAYOUT=0 the old layout-0 ring island; ISLAND (a terrain params json) overrides all three.
# Writes $(PATH_OUT) (default docs/evidence/island/path/<LABEL>; LABEL defaults to <date>-<hash>): <tier>_<tod>_OGn.jpg, times_<tier>.json,
# path_<tier>.json and sheet_<tier>.jpg. Run it twice with the same LABEL and the frames are pixel-identical.
.PHONY: godot-island-path
PATH_LABEL ?= $(shell date +%F)-$(shell git rev-parse --short HEAD)
PATH_OUT ?= $(CURDIR)/docs/evidence/island/path/$(or $(LABEL),$(PATH_LABEL))
PATH_TIER ?= medium
LAYOUT ?= star
SHOTS ?= all
TODS ?= all
godot-island-path: godot $(BUILD)/terrain_cli
	@rm -rf $(PATH_OUT)
	@mkdir -p $(PATH_OUT)
	@isl="$(ISLAND)"; \
	if [ -z "$$isl" ] && [ "$(LAYOUT)" = "0" ]; then isl=ring; fi; \
	if [ -z "$$isl" ] && [ "$(LAYOUT)" != "star" ]; then isl=$(PATH_OUT)/.island.json; $(BUILD)/terrain_cli layout-json --layout $(LAYOUT) > $$isl || exit 1; fi; \
	for q in $(subst $(comma), ,$(PATH_TIER)); do \
	  LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1700 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 --path godot \
	    --script res://game/tests/island_path_shots.gd -- $(PATH_OUT) $$q "$${isl:-star}" $(SHOTS) $(TODS) || exit 1; \
	  python3 tools/island/path_sheet.py $(PATH_OUT) $$q; \
	done
	@rm -f $(PATH_OUT)/.island.json
comma := ,

# FL1 (A156/A158): sight at spawn, current befriend rules, first territorial fight,
# then replay every player input from the initial snapshot to the identical hash.
.PHONY: godot-first-loop-e2e
godot-first-loop-e2e: godot
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 60 $(GODOT) --headless --rendering-driver opengl3 --audio-driver Dummy --path godot --check-only --script res://game/tests/first_loop_e2e.gd
	@failed=0; for seed in 1 7 42; do for order in friend_first nest_first; do \
	  LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1500 $(GODOT) --headless --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/first_loop_e2e.gd -- seed=$$seed order=$$order $(E2E_ARGS) || failed=1; \
	done; done; test $$failed -eq 0

# A263.2: the opening is a chase: three kinds of player on three valleys, how often each catches the thief and after how long.
.PHONY: godot-opening-chase-test
godot-opening-chase-test: godot
	nice -n 10 timeout 600 $(GODOT) --headless --audio-driver Dummy --path godot --script res://game/tests/opening_chase_test.gd -- runs=60

# A263.1: the thief as it is drawn: head against egg, the egg in both tusks, clicks on the body, bites, its size when hit (a virtual screen, software GL).
.PHONY: godot-thief-look-test
godot-thief-look-test: godot
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/thief_look_test.gd -- seed=1 stills=$(abspath $(BUILD))/thief

.PHONY: godot-first-control-test
godot-first-control-test: godot
	@failed=0; for seed in 1 7 42; do \
	  LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/first_control_test.gd -- seed=$$seed stills=$(abspath $(BUILD))/first-control || failed=1; \
	done; exit $$failed

# goals-obvious: a bot that only does what the task card says plays the prologue to the end card; card, marks, done beats and reminder are checked on the way.
# review-feel: the first fight's framing and picking (F1)
.PHONY: godot-fight-frame-test
godot-fight-frame-test: godot
	@failed=0; for seed in 1 7 42; do \
	  nice -n 10 timeout 600 $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/fight_frame_test.gd -- seed=$$seed || failed=1; \
	done; test $$failed -eq 0

# hostile review 2: the reviewer's steps at the reed and the mound, with the mouse
.PHONY: godot-review2-test
godot-review2-test: godot
	@failed=0; for seed in 1 7 42; do \
	  nice -n 10 timeout 600 $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/review2_test.gd -- seed=$$seed || failed=1; \
	done; test $$failed -eq 0

# soak 4: saved while the herd leader calls, loaded: the keys answer at once
.PHONY: godot-song-load-test
godot-song-load-test: godot
	nice -n 10 timeout 600 $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/song_load_test.gd -- seed=2 order=friend_first

# soak 4: explore the valley on foot from the nest; no place holds the player, nobody gets past the giant (about 2.5 min a seed)
.PHONY: godot-trap-sweep
godot-trap-sweep: godot
	@failed=0; for seed in 1 7 42; do \
	  nice -n 10 timeout 900 $(GODOT) --headless --audio-driver Dummy --path godot --script res://game/tests/trap_sweep.gd -- seed=$$seed || failed=1; \
	done; test $$failed -eq 0

# review-feel F2-F7 on one whole prologue
.PHONY: godot-review-feel-test
godot-review-feel-test: godot
	nice -n 10 timeout 1500 $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/review_feel_test.gd -- seed=1

.PHONY: godot-goals-test
godot-goals-test: godot
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 60 $(GODOT) --headless --audio-driver Dummy --path godot --check-only --script res://game/tests/goals_test.gd
	@failed=0; for run in "seed=1 order=friend_first" "seed=1 order=nest_first" "seed=7 order=friend_first" "seed=7 order=nest_first" "seed=42 order=friend_first" "seed=42 order=nest_first" "seed=1 order=friend_first meet" "seed=1 order=nest_first meet" "seed=7 order=friend_first meet" "seed=7 order=nest_first meet" "seed=42 order=friend_first meet" "seed=42 order=nest_first meet" "seed=1 order=friend_first lose" "seed=7 order=friend_first lose"; do \
	  nice -n 10 timeout 1500 $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/goals_test.gd -- $$run || failed=1; \
	done; test $$failed -eq 0

# The guided first steps (docs/briefs/first-steps.md): a bot that does only what the strip asks, a player who does nothing, skip, replay, save/load.
# The steps' game runs at 1x while a line is up, so the follow run takes one to two minutes.
.PHONY: godot-first-steps-test
godot-first-steps-test: godot
	@failed=0; for run in "seed=1 mode=idle" "seed=1 mode=skip" "seed=1 mode=save" "seed=1 mode=follow" "seed=7 mode=follow" "seed=42 mode=follow" "seed=1 mode=click" "seed=7 mode=click" "seed=42 mode=click"; do \
	  XDG_DATA_HOME=$(abspath $(BUILD))/first-steps-user XDG_CONFIG_HOME=$(abspath $(BUILD))/first-steps-user nice -n 10 timeout 1500 \
	    $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/first_steps_test.gd -- $$run || failed=1; \
	done; test $$failed -eq 0

# The prologue's cinematics (docs/briefs/cinematics.md): the goals bot plays with them off and its inputs are kept; the same inputs with them on (played, skipped) and
# with the setting off must give the same world, tick for tick.
.PHONY: godot-cine-test
godot-cine-test: godot
	@mkdir -p $(BUILD)/cine; failed=0; for s in 1 7 42; do for m in record play skip off; do \
	  XDG_DATA_HOME=$(abspath $(BUILD))/cine-user XDG_CONFIG_HOME=$(abspath $(BUILD))/cine-user nice -n 10 timeout 1500 \
	    $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/cine_test.gd -- seed=$$s mode=$$m log=$(abspath $(BUILD))/cine/log$$s.bin || failed=1; \
	done; done; \
	XDG_DATA_HOME=$(abspath $(BUILD))/cine-user XDG_CONFIG_HOME=$(abspath $(BUILD))/cine-user nice -n 10 timeout 1500 \
	  $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/cine_test.gd -- seed=42 mode=play hook=70 log=$(abspath $(BUILD))/cine/log42.bin || failed=1; \
	XDG_DATA_HOME=$(abspath $(BUILD))/cine-user XDG_CONFIG_HOME=$(abspath $(BUILD))/cine-user nice -n 10 timeout 1500 \
	  $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/cine_test.gd -- seed=1 mode=play overlook=75 log=$(abspath $(BUILD))/cine/log1.bin || failed=1; \
	for m in play esc none; do XDG_DATA_HOME=$(abspath $(BUILD))/cine-user XDG_CONFIG_HOME=$(abspath $(BUILD))/cine-user nice -n 10 timeout 3000 \
	  $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/cine_play_test.gd -- seed=1 mode=$$m || failed=1; done; \
	test $$failed -eq 0

# FL6a: sim-grid closure (open and sealed slot), marks, sight and starter routes.
.PHONY: godot-first-loop-valley-check
godot-first-loop-valley-check: godot
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 60 $(GODOT) --headless --rendering-driver opengl3 --audio-driver Dummy --path godot --check-only --script res://game/tests/test_first_loop_valley.gd
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 180 $(GODOT) --headless --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://game/tests/run_m0_tests.gd -- only=test_first_loop
	/usr/bin/python3 tools/island/label-greybox-maps.py

# valley-look: the player's creature and the ground round it are readable at 11, 17, 19 and 01 h on both light paths (docs/briefs/valley-look.md), measured on stills.
.PHONY: godot-valley-look-check
godot-valley-look-check: godot
	@failed=0; for lit in 0 1; do \
	  CPORE_LIT=$$lit XDG_DATA_HOME=$(abspath $(BUILD))/valley-look-user LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1700 xvfb-run -a -s "-screen 0 960x540x24" \
	    $(GODOT) --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 --path godot --script res://game/tests/valley_look_shots.gd -- \
	    out=$(abspath $(BUILD))/valley-look-$$lit check=1 only=nest,stream,herd,mound,ridge hours=11,17,19,1 || failed=1; \
	done; test $$failed -eq 0

# faceoff-2 (tracker test FO1): the face-off rules of the C fight, with the old-rules table next to the new one
.PHONY: faceoff-test
$(BUILD)/faceoff_test: tests/test_faceoff.c apps/combat_bots.h $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) -Iapps $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
faceoff-test: $(BUILD)/faceoff_test
	nice -n 10 ./$(BUILD)/faceoff_test
# RULE-1: every bot closes the distance its attack needs, from every start distance (tests/test_bot_reach.c)
.PHONY: bot-reach-test
$(BUILD)/bot_reach_test: tests/test_bot_reach.c apps/combat_bots.h $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) -Iapps $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
bot-reach-test: $(BUILD)/bot_reach_test
	nice -n 10 ./$(BUILD)/bot_reach_test
test: bot-reach-test

# A257: the giant of the pass: harmless, solid, and nobody gets past it
.PHONY: giant-test
$(BUILD)/giant_test: tests/test_giant.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
giant-test: $(BUILD)/giant_test
	nice -n 10 ./$(BUILD)/giant_test
test: giant-test

# review-rules: the prologue rules changed after the hostile playability review, and the review's own reproductions with a bound on each
.PHONY: combat-pass-test
$(BUILD)/combat_pass_test: tests/test_combat_pass.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
combat-pass-test: $(BUILD)/combat_pass_test
	nice -n 10 ./$(BUILD)/combat_pass_test
test: combat-pass-test
.PHONY: review-rules-test
$(BUILD)/review_rules_test: tests/test_review_rules.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
review-rules-test: $(BUILD)/review_rules_test
	nice -n 10 ./$(BUILD)/review_rules_test
test: review-rules-test

# creator-limits (A261.3): a reshaped body is looks only in the prologue's family
.PHONY: shape-looks-test
$(BUILD)/shape_looks_test: tests/test_shape_looks.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
shape-looks-test: $(BUILD)/shape_looks_test
	nice -n 10 ./$(BUILD)/shape_looks_test
test: shape-looks-test

# AL-5: owner RTX run (default 10 seconds per spot + 2 seconds settling).
# Agent smoke: LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a make bench BENCH_SECONDS=0.5 BENCH_WARMUP=0.2 BENCH_GODOT_ARGS='--rendering-driver opengl3 --resolution 640x360'
.PHONY: bench core-bench alpha-tools-test
BENCH_SECONDS ?= 10
BENCH_WARMUP ?= 2
BENCH_TIMEOUT ?= 900
BENCH_TIER ?=
# BENCH_TIER=high adds Forward+ on Vulkan; BENCH_TIER=light forces Compatibility; empty keeps the project default.
BENCH_TIER_ARGS := $(if $(filter high,$(BENCH_TIER)),--rendering-method forward_plus --rendering-driver vulkan,$(if $(filter light,$(BENCH_TIER)),--rendering-method gl_compatibility,))
BENCH_GODOT_ARGS ?= --resolution 2560x1440
BENCH_LOOK ?= dressed
BENCH_ABLATE ?= 0
ALPHA_BENCH_OUT ?= $(CURDIR)/docs/evidence/alpha
bench: godot
	nice -n 10 timeout 60 $(GODOT) --headless --audio-driver Dummy --path godot --check-only --script res://devtools/tools/alpha_bench.gd
	nice -n 10 timeout $(BENCH_TIMEOUT) $(GODOT) --audio-driver Dummy --path godot $(BENCH_TIER_ARGS) $(BENCH_GODOT_ARGS) --script res://devtools/tools/alpha_bench.gd -- seconds=$(BENCH_SECONDS) warmup=$(BENCH_WARMUP) out=$(ALPHA_BENCH_OUT) look=$(BENCH_LOOK) ablate=$(BENCH_ABLATE)

alpha-tools-test:
	nice -n 10 timeout 60 $(GODOT) --headless --audio-driver Dummy --path godot --check-only --script res://devtools/tests/test_alpha_tools.gd
	nice -n 10 timeout 600 $(GODOT) --headless --audio-driver Dummy --path godot --script res://devtools/tests/test_alpha_tools.gd -- --fast
	nice -n 10 timeout 600 $(GODOT) --headless --audio-driver Dummy --path godot --script res://devtools/tests/test_alpha_tools.gd -- --fast --scenario creature/alpha_pass

# Loop lab LL-2 (tracker test LL2, docs/briefs/loop-lab-2-matrix.md): the fight matrix. cover.py builds data/fight-matrix/scenarios.json (pairwise);
# the pre-pass runs every scenario on the C stage world (4 bots x 40 seeds; the social scenarios on the song arena), drops the broken ones and writes
# docs/evidence/fight-matrix/prepass.json and prepass.md. `make fight-matrix-test` runs the cover test, the drop filters on built bad cases (MT3) and
# the determinism of the pre-pass.
.PHONY: fight-matrix fight-matrix-cover fight-matrix-test
$(BUILD)/fight_matrix: apps/fight_matrix.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
fight-matrix-cover:
	python3 tools/fightmatrix/cover.py
fight-matrix: $(BUILD)/fight_matrix fight-matrix-cover
	nice -n 10 ./$(BUILD)/fight_matrix
	python3 tools/fightmatrix/before_after.py >/dev/null
# Combat roles CR-0 (docs/briefs/cr0-gallery.md): the attack gallery (Godot, -- --arena=gallery) and the combat grid. `make combat-grid` runs every grid attack against
# every creature of the weakness table (column per process, all cores but two, nice 10) and writes docs/evidence/combat-grid/grid.json, grid.jpg and grid.md.
.PHONY: combat-grid combat-grid-test
combat-grid: $(BUILD)/fight_matrix
	python3 tools/combatgrid/grid.py
combat-grid-test: $(BUILD)/fight_matrix
	python3 tools/combatgrid/test_grid.py
fight-matrix-test: $(BUILD)/fight_matrix
	python3 tools/fightmatrix/test_cover.py
	nice -n 10 ./$(BUILD)/fight_matrix --selftest
	@# MT2: the pre-pass is deterministic (two runs, identical JSON and report) and fast
	FM_NO_TIME=1 nice -n 10 ./$(BUILD)/fight_matrix --seeds 12 --json $(BUILD)/fm_a.json --md $(BUILD)/fm_a.md >/dev/null 2>&1
	FM_NO_TIME=1 nice -n 10 ./$(BUILD)/fight_matrix --seeds 12 --json $(BUILD)/fm_b.json --md $(BUILD)/fm_b.md >/dev/null 2>&1
	cmp $(BUILD)/fm_a.json $(BUILD)/fm_b.json && cmp $(BUILD)/fm_a.md $(BUILD)/fm_b.md && echo "PASS fight matrix: two pre-pass runs give identical JSON and report"

# Decision register checker (docs/briefs/decision-register.md, DR-1). Not part of `make test` until the first stale citations are triaged.
.PHONY: decisions-check decisions-check-test
decisions-check:
	python3 tools/decisions/check.py check
decisions-check-test:
	python3 tools/decisions/tests/test_check.py
	python3 tools/decisions/tests/test_rule_cards.py

# SHIP-1: the Windows and Linux builds (tools/ship/build.sh), zips in build/ship/.
.PHONY: ship
ship:
	tools/ship/build.sh
.PHONY: pointer-test
pointer-test: $(BUILD)/pointer_test
	nice -n 10 ./$(BUILD)/pointer_test
$(BUILD)/pointer_test: tests/test_pointer.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)

# ALPHA-5 (A243.2): health returns out of a fight, eating heals.
.PHONY: heal-test
heal-test: $(BUILD)/heal_test
	nice -n 10 ./$(BUILD)/heal_test
$(BUILD)/heal_test: tests/test_heal.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)

# ALPHA-5 (A243.3): a body on ground steeper than it climbs can walk off it.
.PHONY: steep-test
steep-test: $(BUILD)/steep_test
	nice -n 10 ./$(BUILD)/steep_test
$(BUILD)/steep_test: tests/test_steep.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)

.PHONY: godot-alpha-release-test
godot-alpha-release-test: godot
	nice -n 10 timeout 300 $(GODOT) --headless --audio-driver Dummy --path godot --script res://game/tests/alpha_release_test.gd

# EV-1 (docs/briefs/prologue-proof.md): the prologue task model explored in full, tied to the real core. `make proof` fails on any violation.
$(BUILD)/prologue_tie: tests/test_prologue_tie.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
$(BUILD)/editor_tie: tests/test_editor_tie.c $(HDRS) $(BUILD)/libcpore.a
	$(CC) $(CFLAGS) $< $(BUILD)/libcpore.a -o $@ $(LDLIBS)
# Save, kill, resume (docs/briefs/save-resume.md). One game at a time; SAVE_RESUME_JOBS=2 for two. The trip takes hours on a loaded machine.
.PHONY: godot-save-slot-test godot-save-resume-test godot-save-resume-trip
godot-save-slot-test: godot
	mkdir -p $(BUILD)/xdg $(BUILD)/xdgc
	XDG_DATA_HOME=$(CURDIR)/$(BUILD)/xdg XDG_CONFIG_HOME=$(CURDIR)/$(BUILD)/xdgc nice -n 10 timeout 300 $(GODOT) --headless --audio-driver Dummy --path godot --script res://game/tests/save_slot_test.gd
	python3 tools/save_resume/run.py hammer
godot-save-resume-test: godot
	python3 tools/save_resume/run.py cases
godot-save-resume-trip: godot
	python3 tools/save_resume/run.py trip
.PHONY: godot-save-fixes-test
godot-save-fixes-test: godot
	mkdir -p $(BUILD)/xdg $(BUILD)/xdgc
	XDG_DATA_HOME=$(CURDIR)/$(BUILD)/xdg XDG_CONFIG_HOME=$(CURDIR)/$(BUILD)/xdgc nice -n 10 timeout 600 $(GODOT) --headless --audio-driver Dummy --path godot --script res://game/tests/save_fixes_test.gd

.PHONY: godot-stale-creature-test
godot-stale-creature-test: godot
	mkdir -p $(BUILD)/xdg $(BUILD)/xdgc
	XDG_DATA_HOME=$(CURDIR)/$(BUILD)/xdg XDG_CONFIG_HOME=$(CURDIR)/$(BUILD)/xdgc nice -n 10 timeout 120 $(GODOT) --headless --audio-driver Dummy --path godot --script res://game/tests/stale_creature_test.gd

.PHONY: proof
proof: $(BUILD)/prologue_tie $(BUILD)/editor_tie
	nice -n 10 python3 tools/proof/proof_run.py $(BUILD)/prologue_tie $(BUILD)/editor_tie

# EV-1 part 2: the three evals of the prologue (tools/eval/, godot/game/tests/prologue_*.gd). Software GL, silent, niced.
.PHONY: eval-clumsy
eval-clumsy:
	mkdir -p $(BUILD)
	nice -n 10 python3 tools/eval/eval_clumsy.py --seeds $(or $(SEEDS),20) --budget $(or $(BUDGET),16000) --out $(BUILD)/eval_clumsy.txt

.PHONY: eval-notes
eval-notes:
	nice -n 10 python3 tools/eval/eval_notes.py "$(NOTES)"

# Look validator (teeth first; ears and eyes add tools/eval/looks/<family>.json). Software GL, silent, niced. TAG names the result file in build/eval-looks/.
.PHONY: eval-teeth
eval-teeth:
	nice -n 10 python3 tools/eval/eval_looks.py --family teeth --tag $(or $(TAG),now) $(EVAL_ARGS)
	nice -n 10 python3 tools/eval/eval_jaw.py --tag $(or $(TAG),now) --allow-fail $(JAW_ARGS)   # jaw rules are reported here; `make eval-jaw` exits 1 on a failing rule

.PHONY: eval-jaw
eval-jaw:
	nice -n 10 python3 tools/eval/eval_jaw.py --tag $(or $(TAG),now) $(JAW_ARGS)

.PHONY: eval-dna
eval-dna:
	nice -n 10 python3 tools/eval/eval_dna.py --raw $(BUILD)/eval_clumsy.txt.raw --seeds $(or $(SEEDS),10)

# COLL-1 (A250.2): self-collision checker, creatures x motions on the real posed meshes (tools/eval/eval_collide.py, godot/devtools/collide/).
# Headless, no pictures. Exit 1 when a creature has more faults than tools/eval/collide-baseline.json; `--update-baseline` rewrites it on purpose.
#   make eval-collide            all named creatures + 200 editor random + 60 bank bodies (COLLIDE_WORKERS, default 8)
#   make eval-collide-quick      6 bodies, 10 motions
.PHONY: eval-collide eval-collide-quick eval-collide-controls
eval-collide:
	python3 tools/eval/eval_collide.py $(COLLIDE_ARGS)
eval-collide-quick:
	python3 tools/eval/eval_collide.py --quick $(COLLIDE_ARGS)
eval-collide-controls:
	python3 tools/eval/eval_collide.py --set controls --motions reduced --label controls --no-gate $(COLLIDE_ARGS)

# Look tuner (Taller de aspecto): the owner's tool to adjust creature looks; edits go to godot/data/looks/overrides.json (guide: docs/guides/taller-de-aspecto.md).
# `make look-tuner` is for agents (software GL, a virtual screen). The owner runs tools/look-tuner.sh (discrete GPU).
.PHONY: look-tuner godot-look-tuner-test
look-tuner:
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 3600 xvfb-run -a -s "-screen 0 1600x900x24" \
	  $(GODOT) --rendering-driver opengl3 --audio-driver Dummy --resolution 1600x900 --path godot res://devtools/look_tuner/look_tuner.tscn
# Headless: overrides file round trip, no file = identical meshes, slider ranges, every slider at min and max on three creatures, undo/redo, picking, English.
# Water look variants (docs/briefs/water-look.md): every variant compiles and draws in both light paths, the default is today's water.
.PHONY: water-test
water-test:
	nice -n 10 timeout 60 $(GODOT) --headless --path godot --check-only --script res://devtools/water_ab/water_ab.gd
	LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" $(GODOT) --rendering-driver opengl3 --audio-driver Dummy \
	  --path godot --script res://devtools/water_ab/tests/water_variants_test.gd -- $(CURDIR)/build/water/test-shots 2>&1 | head -c 20000000 > $(BUILD)/water_test.log; \
	  st=$${PIPESTATUS[0]}; grep -E "^(ok|FAIL)|water variants" $(BUILD)/water_test.log; \
	  if grep -qE "SHADER ERROR|Shader compilation failed|SCRIPT ERROR" $(BUILD)/water_test.log; then grep -E -A3 "SHADER ERROR|Shader compilation failed|SCRIPT ERROR" $(BUILD)/water_test.log | head -40; exit 1; fi; exit $$st
godot-look-tuner-test: godot
	nice -n 10 timeout 60 $(GODOT) --headless --path godot --check-only --script res://devtools/look_tuner/look_tuner.gd
	nice -n 10 timeout 1800 $(GODOT) --headless --audio-driver Dummy --path godot --script res://devtools/look_tuner/tests/look_tuner_test.gd

# The owner's play notes of 2026-12-24 (docs/briefs/play-notes-1224-result.md): the mound, the mouth, a friend at home, the whole first quest played as they did.
.PHONY: godot-play-notes-test godot-props-ground-test
godot-play-notes-test: godot
	@failed=0; for run in "seed=1 play=mound" "seed=1 play=mouth" "seed=1 play=suri" "seed=1 play=owner" "seed=7 play=owner" "seed=42 play=owner"; do \
	  XDG_DATA_HOME=$(abspath $(BUILD))/play-notes-user XDG_CONFIG_HOME=$(abspath $(BUILD))/play-notes-user nice -n 10 timeout 2400 \
	    $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/play_notes_test.gd -- $$run || failed=1; \
	done; test $$failed -eq 0

# Nothing floats and nothing is buried: every plant, rock and prop of the island, where it is drawn.
godot-props-ground-test: godot
	@failed=0; for s in 1 7 42; do \
	  XDG_DATA_HOME=$(abspath $(BUILD))/props-ground-user XDG_CONFIG_HOME=$(abspath $(BUILD))/props-ground-user nice -n 10 timeout 900 \
	    $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/props_ground_test.gd -- seed=$$s || failed=1; \
	done; test $$failed -eq 0

# A266 alpha shell (docs/briefs/alpha-shell.md): the pause screen and the picture of the controls; which tier a machine gets, the frame guard and the bench's numbers.
.PHONY: godot-pause-test godot-quality-test
godot-pause-test: godot
	nice -n 10 timeout 900 $(GODOT) --headless --audio-driver Dummy --fixed-fps 60 --path godot --script res://game/tests/pause_test.gd
godot-quality-test: godot
	nice -n 10 timeout 120 $(GODOT) --headless --audio-driver Dummy --path godot --script res://game/tests/quality_test.gd
