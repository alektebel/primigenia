extends SceneTree
## Bite jaw survey (docs/briefs/bite-jaw.md): for each body the player meets (the 2 starters and the 15 canon builds), does it have a jaw hook, and what does a 300 ms (player) and a
## 600 ms (foe) bite do to the lips: the widest lip gap, as a share of the head length, the gap at the hit frame, and the widest gap after the hit.
##   timeout 900 nice -n 10 godot --headless --audio-driver Dummy --path godot --script res://actions/test/jaw_survey.gd -- <out.json> [action dir, default res://actions/data]
## Lip gap: the lower jaw's tip now against its tip with the jaw shut (rotation.x 0.06), in metres, world scale. Head length: the layer's head chain.
const H := preload("res://actions/test/harness.gd")
const Cards := preload("res://devtools/arena/beat_cards.gd")
const Bodies := preload("res://devtools/zoo/motion_bodies.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := "/tmp/jaw_survey.json"
	var dir := "res://actions/data"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	if args.size() > 1: dir = args[1]
	await process_frame
	var raw: Dictionary = H.load_all_from(dir)
	var res := {}
	for id in Bodies.STARTER_IDS.map(func(s): return "zoo:" + s) + Bodies.canon_names().map(func(c): return "canon:" + str(c)):
		var h = H.new()
		h.genome_override = Bodies.genome_of(id)
		h.build(root, id, raw)
		var jp: Dictionary = Cards.jaw_part(h.c)
		var e := {"jaw": not jp.is_empty(), "mouth": str(jp.type) if not jp.is_empty() else "", "pinch": false, "caps": h.map.caps if "caps" in h.map else []}
		for pe in h.c.parts:
			if (pe.hooks as Dictionary).has("pinch"):
				e.pinch = true
		var mouths := []
		for pe in h.c.parts:
			if str(pe.category) == "mouths":
				mouths.append(str(pe.type))
		e["mouth_parts"] = mouths
		e["head_len"] = float(h.map._chain_len([h.map.head_chain[0]] + h.map.head_chain)) if h.map.head_chain.size() > 0 else -1.0
		e["height"] = float(h.map.height)
		for ticks in [3, 6]:
			e["w%d" % ticks] = h.jaw_bite(ticks)
		res[id] = e
		h.free_all()
		await process_frame
	var fh := FileAccess.open(out, FileAccess.WRITE)
	fh.store_string(JSON.stringify(res, "\t") + "\n")
	fh.close()
	print("SURVEY done ", res.size())
	quit()
