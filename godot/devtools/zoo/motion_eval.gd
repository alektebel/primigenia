extends SceneTree
## Movement eval runner (docs/briefs/motion-eval.md). One process runs a shard of the case list and appends one JSON line per case.
##   godot --headless --fixed-fps 30 --path godot --script res://devtools/zoo/motion_eval.gd -- out=<dir> set=fixed,bank [fresh=<seed>:<n>] [courses=a,b] [shard=k/n] [case=<body>@<course>]
## Bodies: set=fixed (7 zoo + 15 canon), bank (60 seeded), fresh=<first seed>:<count>, or bodies=id,id (explicit ids: zoo:mite, canon:odrero, bank:20261207, fresh:5).
## Writes <out>/cases_<k>.jsonl (one case per line, keys sorted) and, for shard 0, <out>/bodies.json (genome, meta and description of every body).

# loaded at run time: zoo.gd names the Game autoload, which a --script run registers only after this file is compiled
const Bodies := preload("res://devtools/zoo/motion_bodies.gd")

func _initialize() -> void:
	_run.call_deferred()

static func parse(args: PackedStringArray) -> Dictionary:
	var o := {"out": "/tmp/motion-eval", "set": "fixed,bank", "fresh": "", "courses": "", "shard": "0/1", "case": "", "bodies": ""}
	for a in args:
		var kv := str(a).split("=", true, 1)
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	return o

static func body_ids(o: Dictionary) -> Array:
	var ids := []
	if str(o.bodies) != "":
		return Array(str(o.bodies).split(",", false))
	var sets := str(o.set).split(",", false)
	if "fixed" in sets:
		ids.append_array(Bodies.fixed_ids())
	if "bank" in sets:
		ids.append_array(Bodies.bank_ids())
	if str(o.fresh) != "":
		var f := str(o.fresh).split(":")
		ids.append_array(Bodies.fresh_ids(int(f[0]), int(f[1]) if f.size() > 1 else 10))
	return ids

func _run() -> void:
	var Core = load("res://devtools/zoo/motion_eval_core.gd")
	var o := parse(OS.get_cmdline_user_args())
	var out_dir := str(o.out)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var ids := body_ids(o)
	var courses: Array = Array(str(o.courses).split(",", false)) if str(o.courses) != "" else Core.COURSE_ORDER
	var cases := []
	for b in ids:
		for c in courses:
			cases.append([b, c])
	if str(o.case) != "":
		var bc := str(o.case).split("@")
		cases = [[bc[0], bc[1]]]
	var sh := str(o.shard).split("/")
	var k := int(sh[0])
	var cnt := int(sh[1])
	if k == 0:
		var bodies := {}
		for b in ids:
			var full := {}
			if str(b).begins_with("bank:") or str(b).begins_with("fresh:"):
				full = Bodies.make_full(int(str(b).get_slice(":", 1)))
			else:
				full = {"genome": Bodies.genome_of(b), "meta": {}}
			bodies[b] = {"genome": full.genome, "meta": full.meta, "desc": Bodies.describe(full.genome, full.meta), "invalid": Bodies.invalid_reasons(full.genome) if (str(b).begins_with("bank:") or str(b).begins_with("fresh:")) else []}
		var bf := FileAccess.open(out_dir.path_join("bodies.json"), FileAccess.WRITE)
		bf.store_string(JSON.stringify(bodies, "", true))
		bf.close()
	var f := FileAccess.open(out_dir.path_join("cases_%d.jsonl" % k), FileAccess.WRITE)
	var t_all := Time.get_ticks_msec()
	var done := 0
	for idx in cases.size():
		if idx % cnt != k:
			continue
		var t0 := Time.get_ticks_msec()
		var res: Dictionary = Core.run_case(root, str(cases[idx][0]), str(cases[idx][1]))
		for key in ["_rec", "_legs", "_l0", "_genome", "_cfg", "_sc"]:
			res.erase(key)
		f.store_line(JSON.stringify(res, "", true))
		f.flush()
		done += 1
		print("motion_eval %s @ %s: %d frames, %d broken, plaus %s, %.1f s" % [cases[idx][0], cases[idx][1], int(res.get("frames", 0)), int(res.get("n_broken", -1)), str(res.get("plausibility")), float(Time.get_ticks_msec() - t0) / 1000.0])
	f.close()
	print("motion_eval shard %d/%d: %d cases in %.1f s" % [k, cnt, done, float(Time.get_ticks_msec() - t_all) / 1000.0])
	quit(0)
