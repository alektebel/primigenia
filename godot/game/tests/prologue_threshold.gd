extends SceneTree
## EV-1 eval-dna: reads the lifetime-DNA threshold of the first body change FROM THE CORE (it is a literal in core/src/stage_genome.c; nothing here copies it).
## A fresh first-loop world, the spines (pua) granted, `n` DNA paid through the real QUEST order (stage_dig.c cp_stage_quest_award), then the real nest edit: the core
## refuses with ERR_NO_DNA (-24) below the threshold and decides on other grounds at or above it. Bisection over n; prints `THRESHOLD <n>`.
const Lab := preload("res://game/tests/prologue_lab.gd")
const PUA := 15
const ERR_NO_DNA := -24

var last_total := 0

func probe(n: int) -> int:
	var lab := Lab.new(1)
	lab.world.debug({"op": 8, "a": PUA})                    # CP_STAGE_DBG_GRANT: the spines discovered and owned
	if n > 0 and lab.world.step({"verb": 21, "target": 30, "move": n}) == "":
		push_error("quest award refused")
	lab.cur = lab.world.state()
	var doc: Dictionary = lab.player_genome.duplicate(true)
	doc.parts.append({"type": "pua", "t": 0.55, "ang": 0.0, "size": 0.3, "len": 0.12})
	doc.schema = "cpore.creature/5"
	for p in doc.parts:
		p["level"] = 1
		p["tier"] = 0
	last_total = int(lab.cur.social.dna_total)       # what the core counts, not what was paid (a little comes by itself)
	return lab.world.nest_edit(JSON.stringify(doc))

func _init() -> void:
	var lo := 8                      # at least the cost of the spines
	var hi := 400
	if probe(hi) == ERR_NO_DNA or probe(lo) != ERR_NO_DNA:
		print("THRESHOLD unknown (400 DNA is refused, or 8 DNA is accepted)")
		quit(1)
		return
	while hi - lo > 1:                # lo refused, hi not refused for lack of DNA
		var mid := (lo + hi) / 2
		if probe(mid) == ERR_NO_DNA:
			lo = mid
		else:
			hi = mid
	probe(hi)
	print("THRESHOLD ", last_total)
	quit()
