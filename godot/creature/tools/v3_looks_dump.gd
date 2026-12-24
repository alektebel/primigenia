extends SceneTree
## Dumps craneo.gd's look tables (LOOKS) and who wears them (V3_BY_NAME) as JSON for tools/eval/eval_distinct.py. Usage: godot --headless --script res://creature/tools/v3_looks_dump.gd -- OUT.json
func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var f := FileAccess.open(out, FileAccess.WRITE)
	var looks: Dictionary = preload("res://creature/craneo.gd").LOOKS.duplicate()
	var by: Dictionary = preload("res://creature/craneo.gd").V3_BY_NAME.duplicate()
	for who in BeakProposals.WEARS:      # beaked heads count too: the same table, read from the beak's rows (alpha-art A3)
		var form: String = BeakProposals.WEARS[who]
		looks[form] = _beak_look(form)
		by[who] = form
	f.store_string(JSON.stringify({"looks": looks, "by_name": by}))
	quit()

## A beak form in the terms of craneo.gd's tables: L = join to tip in head radii, all of it muzzle; BW half width, HT top above the gape line, MD depth under it.
func _beak_look(form: String) -> Dictionary:
	var F: Dictionary = BeakProposals.FORMS[form]
	var rows: Array = F.rows
	var L := float(rows[-1][0])
	var bw := []
	var ht := []
	var md := []
	for i in range(rows.size() - 1, -1, -1):
		var r: Array = rows[i]
		var u := (L - float(r[0])) / L
		bw.append([u, float(r[1]) / L])
		ht.append([u, (float(r[2]) - float(r[3])) / L])
		md.append([u, (float(r[3]) - float(r[4])) / L])
	return {"zn": L, "L": L, "skull": "grey heron" if form == "garza" else form, "BW": bw, "HT": ht, "MD": md, "con": 0.0, "gape": .5, "form": {"up": {"inc": [], "can": [], "cheek": []}, "lo": {"inc": [], "can": [], "cheek": []}}}
