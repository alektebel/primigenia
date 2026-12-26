# The shape limits of the creature creator (A261, docs/briefs/creator-shape-result.md). A separate file: run it as
#   make -f tools/eval/creator-shape.mk creator-shape            the short test (corners of the limits pass, the first shapes beyond them fail)
#   make -f tools/eval/creator-shape.mk creator-shape-long       every sweep, resumable: SHAPE_OUT=<dir>
#   make -f tools/eval/creator-shape.mk creator-shape-bots       the first-quest bot (its seed changes nothing: it starts from a snapshot) and the prologue bot on seeds 7 and 42, extreme allowed shapes
# The GDExtension must be built first (make godot).
GODOT ?= godot
SHAPE_OUT ?= $(CURDIR)/build/shape
RUN = nice -n 10 timeout $(1) $(GODOT) --headless --audio-driver Dummy $(3) --path godot --script res://game/tests/$(2)
.PHONY: creator-shape creator-shape-long creator-shape-bots
creator-shape:
	$(call RUN,1500,creator_shape_sweep.gd)

creator-shape-long:
	@mkdir -p $(SHAPE_OUT)
	@for s in line pair box spike valley; do $(call RUN,7200,creator_shape_sweep.gd) -- set=$$s seed=1 n=30 out=$(SHAPE_OUT)/$$s.jsonl || exit 1; done

creator-shape-bots:
	@failed=0; for shape in $$(python3 -c "import json;print(*[json.dumps(s,separators=(',',':')) for s in json.load(open('godot/game/tests/creator_shape_limits.json'))['bots']])"); do \
	  $(call RUN,900,creator_shape_quest.gd,--fixed-fps 60) -- seed=1 "shape=$$shape" || failed=1; \
	  for seed in 7 42; do $(call RUN,1500,creator_shape_loop.gd,--fixed-fps 60) -- seed=$$seed order=friend_first "shape=$$shape" || failed=1; done; \
	done; test $$failed -eq 0
