extends SceneTree
## SP-1 round 2: locomotion numbers for genome files through the zoo's L0 scorecard (unscaled rig; relative comparison).
##   godot --headless --audio-driver Dummy --path godot --script res://creature/tools/sp1_measure.gd -- <out.json> <scen> <name=file.json>...
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var Core = load("res://devtools/zoo/loco_score_core.gd")
	var Genomes = load("res://devtools/zoo/zoo_genomes.gd")
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var scen: String = a[1]
	var res := {}
	for i in range(2, a.size()):
		var kv := String(a[i]).split("=")
		var fs := kv[1].split("@")     # file[@zoo profile speed]: a visual-only speed for the zoo body
		Genomes.INFO[kv[0]] = {"label": kv[0], "speed": float(fs[1]) if fs.size() > 1 else 4.0, "file": fs[0]}
		var r: Dictionary = Core.run_case(self.root, kv[0], scen)
		var m: Dictionary = r.metrics
		var rec: Dictionary = Core.last_rec
		# crossing: feet on the wrong side of the body midline, and left/right feet of one pair closer than 0.25 of the hip width
		var cross := 0
		var tot := 0
		var minsep := 1e9
		for f in rec.foot.size():
			var b: Basis = rec.root_basis[f]
			var o: Vector3 = rec.root[f]
			var feet: PackedVector3Array = rec.foot[f]
			for j in feet.size():
				var lp: Vector3 = b.inverse() * (feet[j] - o)
				tot += 1
				var side := 1.0 if j % 2 == 0 else -1.0
				if absf(lp.x) < 0.02:
					cross += 1
				minsep = minf(minsep, absf(lp.x))
		res[kv[0]] = {"scen": scen, "speed": m.get("speed_mean_mps"), "stride_m": m.get("stride_len_m"), "cadence_hz": m.get("cadence_hz"),
			"slip_cm": m.get("foot_slip_cm"), "bob_cm": m.get("torso_bob_cm"), "bob_frac": m.get("torso_bob_frac"), "duty": m.get("duty_factor"),
			"spacing": m.get("foot_spacing_ratio"), "symmetry": m.get("gait_symmetry"), "limp": m.get("limp_index"), "knee_flip": m.get("knee_flip_frac"),
			"pen_cm": m.get("foot_penetration_cm"), "ext": m.get("leg_extension"), "cross_frac": snappedf(float(cross) / maxf(1.0, tot), 0.001), "min_foot_x_m": snappedf(minsep, 0.001),
			"hip_h": snappedf(_hiph(rec), 0.001), "hip_x": snappedf(absf(float((rec.root_basis[0].inverse() * (rec.hip[0][0] - rec.root[0])).x)), 0.001), "hip_z_front_rear": snappedf(float((rec.root_basis[0].inverse() * (rec.hip[0][0] - rec.hip[0][rec.hip[0].size()-1])).z), 0.001), "gait": m.get("gait_frac"), "airborne": m.get("airborne_frac"), "roll": m.get("torso_roll_deg"), "legs": rec.foot[0].size()}
		print("RES ", kv[0], " ", JSON.stringify(res[kv[0]]))
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(res, "  "))
	f.close()
	quit()

func _hiph(rec: Dictionary) -> float:
	var acc := 0.0
	var n := 0
	for f in rec.foot.size():
		for j in rec.foot[f].size():
			if rec.contact[f][j] == 1:
				acc += rec.hip[f][j].y - rec.foot[f][j].y
				n += 1
	return acc / maxf(1.0, n)
