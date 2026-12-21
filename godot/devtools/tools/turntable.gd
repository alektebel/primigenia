extends SceneTree
## Turntable frames for owner review (parts, mouth candidates, species). Software GL only.
##   godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://devtools/tools/turntable.gd -- <job.json>
## Normally run by tools/media/turntable_parts.py (it writes the job, encodes the video, builds the sheet and the page).
##
## job.json
##   out          directory; panel i is written to <out>/p<i>/0000.jpg ...
##   frames       frames per full turn
##   size         [w, h] of every panel
##   panels       list of panel specs, rendered together, one capture per frame:
##     {"kind":"part",    "part":"ojo", "variant":-1|0|1|2, "level":0|3, "new_mouth":false, "jaw":0.0, "skull":false, "look":""}
##         variant -1/0/1/2 = the starter body with the part (old part: level 0). The part stays centred, the body
##         swings round the vertical axis through the part. Same camera, same two soft lights on every panel.
##     {"kind":"species", "id":"rondo", "view":"body"|"head", "framing":"path.json"}
##         the game's own preview stage (sun, sky, ground), standing pose. The framing file is written the first time
##         (AFTER side) and read by the BEFORE side so both use exactly the same camera.
##   frame_file   optional: the first run writes the part camera there, later runs reuse it (open jaw after closed jaw)
const DB := preload("res://studio/parts_db.gd")
const SCALE := {"starters/e_first": 1.0, "rondo": .8, "zanco": .75, "espinodo": .65, "garfio": 1.0, "acechalunas": .8, "babosa": .85, "brujula": .6, "corona": .55, "merodeador": 1.0, "hatchling": 1.0}
const HEAD_DIST := {"starters/e_first": .6, "zanco": 1.9, "garfio": 2.2, "acechalunas": 2.6}   ## head-pass camera distance where the head ring radius says too little (eye stalks)
const PART_VALLEY_A := ["pua", "tail_spike", "placa", "cresta"]
const BG := Color("3a444d")
const ELEVATION := 14.0   ## degrees, parts

var job: Dictionary
var stages: Array = []   ## per panel: {viewport, turn, pivot, update:Callable}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	job = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var out: String = job.out
	var frames: int = int(job.frames)
	var size := Vector2i(int(job.size[0]), int(job.size[1]))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var i := 0
	for spec in job.panels:
		DirAccess.make_dir_recursive_absolute("%s/p%d" % [out, i])
		var stage: Dictionary = await _make_stage(spec, size)
		stages.append(stage)
		i += 1
	var parts_list := stages.filter(func(st): return st.has("part"))
	if not parts_list.is_empty():
		_fit_parts(parts_list)
	for st in stages:
		st.update.call(0.0)
	for k in 3:   # warm-up: the first frames drawn still use the state before the camera was fitted
		await RenderingServer.frame_post_draw
	for f in frames:
		var a := TAU * float(f) / frames
		for stage in stages:
			stage.update.call(a)
		await RenderingServer.frame_post_draw
		for k in stages.size():
			var img: Image = stages[k].viewport.get_texture().get_image()
			img.save_jpg("%s/p%d/%04d.jpg" % [out, k, f], .93)
	quit()

# ---------------------------------------------------------------- parts

func _part_genome(part: String, variant: int, look := "", body := 0) -> Dictionary:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/starters/e_first.json"))
	for node in g.nodes:   # body 0 starter, 1 thick, 2 thin and long (as the earlier part sheets)
		node.r *= [1.0, 1.8, .68][body]
		node.z *= [1.0, 1.0, 1.45][body]
	if part in ["ojo", "cuerno", "tail_hammer"] or part in PART_VALLEY_A:
		g.parts.append(DB.new().defaults(part))
	elif part in ["romo", "jaw_nipper"]:
		g.parts[0] = DB.new().defaults(part)
	elif part == "leg_sprinter":
		g.parts[2] = DB.new().defaults(part)
	if look != "":
		g.parts[0].look = look   # named mouth look of the skull branch (starter wolf cat croc horse boar rodent bear)
	if part == "ojo":
		g.parts.back().pupil = ["round", "slit", "bar"][maxi(variant, 0)]
	elif variant >= 0:
		while (hash(g.name) & 0x7fffffff) % 3 != variant:
			g.name += "x"
	return g

func _part_node(animal: Creature, part: String) -> Node3D:
	if part in ["pata", "leg_sprinter"]:
		return animal.legs[2].foot
	for e in animal.parts:
		if e.type == part and e.side == 1:
			return e.node
	for e in animal.parts:
		if e.type == part:
			return e.node
	return null

## Where to look and how wide a window (metres across the frame) shows the part, as the earlier part sheets framed it.
func _part_frame(animal: Creature, part: String, g: Dictionary) -> Dictionary:
	var node := _part_node(animal, part)
	var c := node.global_position
	var span := .5
	match part:
		"ojo":
			c = animal.anchor(g.parts.back().t, g.parts.back().ang).p + Vector3.UP * animal.ground_offset
			span = .5
		"pata":
			c += Vector3(0, .0, .075)
			span = .42
		"fauces":
			var p: Dictionary = g.parts[0]
			c = animal.anchor(p.t, p.ang).p + Vector3.UP * animal.ground_offset + Vector3(0, 0, .05)
			span = .38
		"cuerno":
			var p: Dictionary = g.parts.back()
			c = animal.anchor(p.t, p.ang).p + Vector3.UP * animal.ground_offset + Vector3(0, .3, -.075)
			span = .95
		"tail_spike":
			c += Vector3(0, .04, -.16)
			span = .36
		"pua", "placa", "cresta":
			span = {"pua": .55, "placa": .6, "cresta": .6}[part]
			c.y += span * .22
		"romo", "jaw_nipper":
			c += node.global_basis.z * .065
			span = .42 if part == "jaw_nipper" else .6
		"tail_hammer":
			c.z -= .145
			span = .42
		"leg_sprinter":
			c = c + Vector3(0, .3, .06)
			span = .95
	return {"center": c, "span": span}

func _grow(node: Node3D, lo_hi: Array) -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var box: AABB = mi.global_transform * mi.mesh.get_aabb()
		for k in 8:
			lo_hi[0] = lo_hi[0].min(box.get_endpoint(k))
			lo_hi[1] = lo_hi[1].max(box.get_endpoint(k))

func _env() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = BG
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("fff5eb")
	e.ambient_light_energy = .65
	return e

func _make_stage(spec: Dictionary, size: Vector2i) -> Dictionary:
	if spec.kind == "species":
		return await _species_stage(spec, size)
	var vp := SubViewport.new()
	vp.size = size
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var turn := Node3D.new()
	vp.add_child(turn)
	var cam := Camera3D.new()
	cam.near = .002
	cam.environment = _env()
	vp.add_child(cam)
	cam.current = true
	for rot in [Vector3(-42, 34, 0), Vector3(-15, -140, 0)]:
		var light := DirectionalLight3D.new()
		vp.add_child(light)
		light.rotation_degrees = rot
		light.light_energy = 1.15 if rot.y > 0 else .7
	CreatureJoints.level = int(spec.level)
	# Dynamic on purpose: the BEFORE project (main) has no exemplars.gd, and this file must still parse there.
	if ResourceLoader.exists("res://creature/exemplars.gd"):
		load("res://creature/exemplars.gd").set("NEW_MOUTH", bool(spec.get("new_mouth", false)))
	Engine.set_meta("skull_mouth", bool(spec.get("skull", false)))   # read by the scratch project of the skull mouth only
	var part: String = spec.part
	var g := _part_genome(part, int(spec.variant), str(spec.get("look", "")), int(spec.get("body", 0)))
	var animal := Creature.new()
	turn.add_child(animal)
	animal.build(g)
	animal.pose_legs_rest()
	await process_frame
	if spec.has("jaw") and float(spec.jaw) != 0.0:
		var opened := false
		for e in animal.parts:
			if e.type == part and e.hooks.has("jaw"):
				e.hooks.jaw.rotation.x = float(spec.jaw)
				opened = true
		if not opened:
			push_warning("no jaw hook on " + part)
	var fr := _part_frame(animal, part, g)
	var c: Vector3 = fr.center
	var lo_hi: Array = [Vector3(INF, INF, INF), -Vector3(INF, INF, INF)]
	var node := _part_node(animal, part)
	var bound_nodes: Array = [node]
	if part == "leg_sprinter":
		bound_nodes.append(animal.legs[2].lower)   # the whole cannon bone, not only the toes
	for bn in bound_nodes:
		_grow(bn, lo_hi)
	var lo: Vector3 = lo_hi[0]
	var hi: Vector3 = lo_hi[1]
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 28.0
	# Orbit round the part's own centre: the part stays in the middle, the body swings round the vertical axis through it.
	var pc := (lo + hi) * .5
	var r3 := (hi - lo).length() * .5
	var hand := float(spec.get("hand", .10))   # metres of body kept around the part
	var span_req := 2.0 * (r3 + hand) * 1.12 * float(spec.get("zoom", 1.0))
	if spec.has("span"):   # fixed window in metres (mouth videos: head and neck)
		span_req = float(spec.span)
	var pivot := Vector3(pc.x, 0, pc.z)
	return {"viewport": vp, "cam": cam, "center": pc, "span": span_req, "lo": lo, "hi": hi, "r3": r3, "hand": hand,
		"slab": bool(spec.get("slab", true)), "pivot": pivot, "part": part, "level": int(spec.level), "update": func(a: float) -> void:
			var b := Basis(Vector3.UP, a)
			turn.transform = Transform3D(b, pivot - b * pivot)}

## Framing. The new variants share one camera (so their sizes compare). The old part, often much bigger, gets the
## same camera when it fits and a wider one when it does not (it must stay in frame through the whole turn);
## the wider one is reported in <out>/p<i>/info.json so the video can say "escala x0.5".
func _own_fit(st: Dictionary) -> Dictionary:
	var rh := 0.0
	for k in 8:
		var q := Vector3(st.hi.x if k & 1 else st.lo.x, 0, st.hi.z if k & 2 else st.lo.z)
		rh = maxf(rh, Vector2(q.x - st.pivot.x, q.z - st.pivot.z).length())
	var span_v: float = (st.hi.y - st.lo.y) * 1.2 / 1.125
	var span := maxf(st.span, maxf(2.3 * rh, span_v))
	var yc: float = st.center.y
	if span_v > st.span * .6:
		yc = (st.lo.y + st.hi.y) * .5
	return {"span": span, "yc": yc}

func _fit_parts(list: Array) -> void:
	var fits: Array = []
	var ff: String = job.get("frame_file", "")
	if ff != "" and FileAccess.file_exists(ff):   # a later pass of the same video reuses the camera of the first one
		fits = JSON.parse_string(FileAccess.get_file_as_string(ff))
	else:
		var span_n := 0.0
		var ylo := INF
		var yhi := -INF
		var rh := 0.0
		var table_span := 0.0
		for st in list:
			if st.level == 0:
				continue
			table_span = maxf(table_span, st.span)
			ylo = minf(ylo, st.lo.y)
			yhi = maxf(yhi, st.hi.y)
			for k in 8:
				var q := Vector3(st.hi.x if k & 1 else st.lo.x, 0, st.hi.z if k & 2 else st.lo.z)
				rh = maxf(rh, Vector2(q.x - st.pivot.x, q.z - st.pivot.z).length())
		var span_v: float = (yhi - ylo) * 1.2 / 1.125
		span_n = maxf(table_span, maxf(2.3 * rh, span_v))
		var first_new: Dictionary = list[0]
		for st in list:
			if st.level != 0:
				first_new = st
				break
		var yc_n: float = first_new.center.y
		if span_v > table_span * .6:
			yc_n = (ylo + yhi) * .5
		for st in list:
			if st.level == 0:
				var own := _own_fit(st)
				fits.append({"span": maxf(own.span, span_n), "yc": own.yc if own.span > span_n else yc_n, "ref": span_n})
			else:
				fits.append({"span": span_n, "yc": yc_n, "ref": span_n})
		if ff != "":
			var f := FileAccess.open(ff, FileAccess.WRITE)
			f.store_string(JSON.stringify(fits))
			f.close()
	var el := deg_to_rad(ELEVATION)
	for i in list.size():
		var st: Dictionary = list[i]
		var fit: Dictionary = fits[i]
		print("fit ", st.part, " panel ", i, " span ", fit.span, " (shared ", fit.ref, ")")
		var c: Vector3 = st.center
		c.y = fit.yc
		var dist: float = float(fit.span) * 1.12 / (2.0 * tan(deg_to_rad(28.0) * .5))
		st.cam.position = c + Vector3(0, sin(el), cos(el)) * dist
		st.cam.look_at(c)
		if st.slab:   # keep only a slab of space round the part: nothing in front of it, the far side fades to the background
			var rho: float = st.r3 + st.hand
			st.cam.near = maxf(.002, dist - rho)
			st.cam.far = dist + rho + .05
			var env: Environment = st.cam.environment
			env.fog_enabled = true
			env.fog_mode = Environment.FOG_MODE_DEPTH
			env.fog_light_color = BG
			env.fog_density = 1.0
			env.fog_depth_begin = dist + rho * .1
			env.fog_depth_end = dist + rho
			env.fog_depth_curve = 1.0
			env.fog_sky_affect = 0.0
		var info := FileAccess.open("%s/p%d/info.json" % [job.out, i], FileAccess.WRITE)
		info.store_string(JSON.stringify({"scale": float(fit.ref) / float(fit.span)}))
		info.close()

# ---------------------------------------------------------------- species

func _species_stage(spec: Dictionary, size: Vector2i) -> Dictionary:
	var id: String = spec.id
	var stage := CreaturePreview.new(self, size)
	var g = JSON.parse_string(FileAccess.get_file_as_string("res://game/data/%s.json" % id))
	if ResourceLoader.exists("res://creature/exemplars.gd"):   # main has no such file
		load("res://creature/exemplars.gd").set("NEW_MOUTH", bool(spec.get("new_mouth", false)))   # per panel: the creature is built right here
	var c := Creature.new()
	stage.world_root.add_child(c)
	c.load_genome(g)
	if ResourceLoader.exists("res://creature/exemplars.gd"):
		load("res://creature/exemplars.gd").set("NEW_MOUTH", false)
	c.scale = Vector3.ONE * float(SCALE[id])
	for i in 4:
		await process_frame
	var path: String = spec.framing
	var fr: Dictionary
	if FileAccess.file_exists(path):
		fr = JSON.parse_string(FileAccess.get_file_as_string(path))
	else:
		fr = _species_framing(c, id)
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(fr))
		f.close()
	var v: Dictionary = fr[spec.view]
	var target := Vector3(v.target[0], v.target[1], v.target[2])
	stage.orbit(target, 0.0, float(v.pitch), float(v.dist), float(v.fov))
	var pivot := Vector3(fr.pivot[0], 0, fr.pivot[1]) if spec.view == "body" else Vector3(target.x, 0, target.z)
	var base := c.transform   # keeps the species scale and position
	return {"viewport": stage.viewport, "update": func(a: float) -> void:
		var b := Basis(Vector3.UP, a)
		c.transform = Transform3D(b, pivot - b * pivot) * base}

## Both views are decided once, from the standing creature, and shared by BEFORE and AFTER.
func _species_framing(c: Creature, id: String) -> Dictionary:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	var pts: Array = []
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var box: AABB = mi.global_transform * mi.mesh.get_aabb()
		for k in 8:
			pts.append(box.get_endpoint(k))
	for p in pts:
		lo = lo.min(p)
		hi = hi.max(p)
	var px := (lo.x + hi.x) * .5
	var pz := (lo.z + hi.z) * .5
	var r := 0.0
	for p in pts:
		r = maxf(r, Vector2(p.x - px, p.z - pz).length())
	var hv := (hi.y - lo.y) * .5
	var fov := 30.0
	var t := tan(deg_to_rad(fov) * .5)
	var aspect := 16.0 / 9.0
	var d := maxf(r / (t * aspect) * 1.12, r * .9 + hv * 1.3 / t)
	var mid := Vector3(px, (lo.y + hi.y) * .5, pz)
	var head: Vector3 = c.global_transform * (c.rest[Creature.NS - 1] + Vector3(0, c.ground_offset, 0))
	var len: float = c.rest[0].distance_to(c.rest[Creature.NS - 1]) * float(SCALE[id])
	var hd := maxf(len * .2, .75) * float(SCALE[id]) + .3
	var hr := .15
	if c.rad.size() > Creature.NS - 1 - Creature.NC:
		hr = c.rad[Creature.NS - 1 - Creature.NC] * float(SCALE[id])   # head ring radius
	hd = maxf(hr * 10.5, .9 * float(SCALE[id]))
	hd = float(HEAD_DIST.get(id, hd))
	var head_view := {"target": [head.x, head.y + .12 * float(SCALE[id]), head.z], "pitch": .3, "dist": hd, "fov": 34.0}
	if c.plan_kind == "radial":   # no head: look down on the centre disc (spines, mouth side)
		head_view = {"target": [px, lo.y + hv * .9, pz], "pitch": .6, "dist": r * 1.5, "fov": 34.0}
	return {"pivot": [px, pz], "body": {"target": [mid.x, mid.y, mid.z], "pitch": .3, "dist": d, "fov": fov},
		"head": head_view}
