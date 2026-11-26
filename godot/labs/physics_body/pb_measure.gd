extends SceneTree
## Headless measures of the physics-body lab (A163), per body x scene x mode, plus CPU cost per creature-frame.
## timeout 900 nice -n 10 godot --headless --audio-driver Dummy --path godot --script res://labs/physics_body/pb_measure.gd -- <outdir> [body,body] [scene,scene]
## Writes <outdir>/measures.md, measures.csv, cost.md.

const Body := preload("res://labs/physics_body/pb_body.gd")
const Target := preload("res://labs/physics_body/pb_target.gd")
const BODIES_JSON := "res://labs/physics_body/bodies.json"
const WIN := 15          # 0.25 s moving average for the jitter high-pass

static func load_defs() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(BODIES_JSON)).bodies

static func measure(def: Dictionary, scene: String, mode: String) -> Dictionary:
	var terr = Target.terrain_for(scene, float(def.unit))
	var tgt = Target.new(scene, def, terr)
	var b = Body.new(def, mode, terr, tgt)
	var slide_max := 0.0
	var reach_max := 0.0
	var pen_max := 0.0
	var lag_sum := 0.0
	var lag_max := 0.0
	var nl: int = b.limbs.size()
	var acc := PackedFloat32Array()
	acc.resize(nl)
	var was: Array = []
	var lastf: Array = []
	for L in b.limbs:
		was.append(true)
		lastf.append(L.foot)
	var watch := [0, b.nn / 2, b.nn - 1]
	var series: Array = []
	for w in watch:
		series.append(PackedVector3Array())
	var steps_swinging := 0
	for i in tgt.n:
		b.step()
		for j in nl:
			var L = b.limbs[j]
			if L.planted and was[j]:
				acc[j] += Vector2(L.foot.x - lastf[j].x, L.foot.z - lastf[j].z).length()
				slide_max = maxf(slide_max, acc[j])
			elif not L.planted:
				acc[j] = 0.0
			was[j] = L.planted
			lastf[j] = L.foot
		for L in b.limbs:
			reach_max = maxf(reach_max, L.foot.distance_to(L.hip) / L.ltot)
		if i > 30:
			pen_max = maxf(pen_max, b.penetration_cm())
			var lg: float = b.lag_cm()
			lag_sum += lg
			lag_max = maxf(lag_max, lg)
		for q in watch.size():
			series[q].append(b.pos[watch[q]])
	var jit := 0.0
	for q in watch.size():
		var s: PackedVector3Array = series[q]
		var e := 0.0
		var cnt := 0
		for i in range(WIN, s.size() - WIN):
			var m := Vector3.ZERO
			for k in range(-WIN, WIN + 1):
				m += s[i + k]
			m /= float(2 * WIN + 1)
			e += (s[i] - m).length_squared()
			cnt += 1
		jit += sqrt(e / maxf(cnt, 1)) * 1000.0
	jit /= watch.size()
	var len_cm: float = float(def.length) * 100.0
	return {"slide_cm": slide_max * 100.0, "pen_cm": pen_max, "lag_mean_cm": lag_sum / maxf(tgt.n - 31, 1), "lag_max_cm": lag_max,
		"lag_frac": lag_max / len_cm, "jitter_mm": jit, "reach_pct": reach_max * 100.0}

static func cost(def: Dictionary, scene: String, mode: String, count: int, frames: int) -> float:
	var terr = Target.terrain_for(scene, float(def.unit))
	var tgt = Target.new(scene, def, terr)
	var bs: Array = []
	for c in count:
		bs.append(Body.new(def, mode, terr, tgt))
	for f in 20:
		for b in bs:
			b.step()
	var t0 := Time.get_ticks_usec()
	for f in frames:
		for b in bs:
			b.step()
	var us := float(Time.get_ticks_usec() - t0)
	return us / 1000.0 / float(frames * count)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/pb"
	var defs := load_defs()
	var ids: Array = Array(args[1].split(",")) if args.size() > 1 and args[1] != "all" else defs.keys()
	var scenes: Array = Array(args[2].split(",")) if args.size() > 2 else Array(Target.SCENES)
	DirAccess.make_dir_recursive_absolute(out)
	var md := "# Physics body measures (A163)\n\nUnits: slide = max horizontal drag of a planted foot in one stance (cm); pen = max body node sinking into the ground (cm); lag = body root behind the sim target, horizontal (cm, mean / max), lag/L = max lag over body length (limit 0.25); max leg stretch = foot to hip distance over leg length; jitter = RMS of 0.25 s high-pass of head, mid, tail nodes (mm).\n\n"
	var csv := "body,scene,mode,slide_cm,pen_cm,lag_mean_cm,lag_max_cm,lag_over_L,jitter_mm,leg_stretch_pct\n"
	for id in ids:
		var def: Dictionary = defs[id]
		md += "## %s (L = %.1f m)\n\n| scene | mode | slide cm | pen cm | lag mean cm | lag max cm | lag/L | jitter mm | max leg stretch %% |\n|---|---|---|---|---|---|---|---|---|\n" % [def.label, def.length]
		for sc in scenes:
			for mode in ["today", "physics"]:
				var m := measure(def, sc, mode)
				md += "| %s | %s | %.1f | %.1f | %.1f | %.1f | %.2f | %.1f | %.0f |\n" % [sc, mode, m.slide_cm, m.pen_cm, m.lag_mean_cm, m.lag_max_cm, m.lag_frac, m.jitter_mm, m.reach_pct]
				csv += "%s,%s,%s,%.2f,%.2f,%.2f,%.2f,%.3f,%.2f,%.1f\n" % [id, sc, mode, m.slide_cm, m.pen_cm, m.lag_mean_cm, m.lag_max_cm, m.lag_frac, m.jitter_mm, m.reach_pct]
		md += "\n"
		print("measured ", id)
	FileAccess.open(out + "/measures.md", FileAccess.WRITE).store_string(md)
	FileAccess.open(out + "/measures.csv", FileAccess.WRITE).store_string(csv)
	var cm := "# Cost per creature per frame (A163)\n\nGDScript on one CPU thread (debug extension, headless), ms per creature per 60 Hz step incl. limb IK; mean of 300 frames per creature. Flat = walk scene, rocks = analytic rock field (heightfield query is costlier than the game's grid sample).\n\n| body | terrain | mode | 1 | 10 | 30 |\n|---|---|---|---|---|---|\n"
	for id in ids:
		for sc in ["walk", "rocks"]:
			for mode in ["today", "physics"]:
				var cs: Array = []
				for cnt in [1, 10, 30]:
					cs.append(cost(defs[id], sc, mode, cnt, 250 if cnt == 1 else 60))
				cm += "| %s | %s | %s | %.3f | %.3f | %.3f |\n" % [id, "flat" if sc == "walk" else "rocks", mode, cs[0], cs[1], cs[2]]
	FileAccess.open(out + "/cost.md", FileAccess.WRITE).store_string(cm)
	print(md)
	print(cm)
	quit(0)
