extends SceneTree
## Proportion table for EVERY part family (round 3).
##   godot --headless --path godot --script res://creature/tools/proportions_all.gd -- <csv out> [mouth|-] [off]
## One row per drawn part (all instances): the part's extents in its own frame (x across, y along the surface, z out of the skin;
## legs: the foot node in the world frame) over the local girth: D = 2 x the ring radius at the attach point (mount_radius), and
## over the body's widest diameter B = 2 x the largest node radius. For legs also w over the torso diameter at the hip, the foot's
## length and width over w. For repeated spikes: the spacing to the nearest neighbour of the same type over the part's base width.
const Ex := preload("res://creature/exemplars.gd")
const IDS := {"rondo": "rondo", "zanco": "zanco", "espinodo": "espinodo", "garfio": "garfio", "acechalunas": "acechalunas",
	"flyer": "flyer", "babosa": "babosa", "brujula": "brujula", "corona": "corona", "merodeador": "merodeador", "hatchling": "hatchling"}

## Size of the part in its own frame including the scale the fit put on its node (the nodes are not in the tree yet: no global transforms).
static func local_box(node: Node3D) -> AABB:
	var e: Vector3 = preload("res://creature/part_proportions.gd").extents(node) * node.scale.abs()
	return AABB(Vector3.ZERO, e)

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	Ex.NEW_MOUTH = a.size() > 1 and a[1] == "mouth"
	preload("res://creature/part_proportions.gd").ROUND3 = not (a.size() > 2 and a[2] == "off")
	var rows := ["creature,body_len,body_d,part,side,t,size,D,ex,ey,ez,ex_D,ey_D,ez_D,ez_B,spacing_over_base,leg_w,torso_d,w_over_torso,foot_len_over_w,foot_w_over_w"]
	var paths := {}
	for k in IDS:
		paths[k] = "res://game/data/%s.json" % IDS[k]
	for s in ["a_grazer", "b_runner", "c_sprawler", "d_knuckle", "e_first"]:
		paths["starter_" + s] = "res://game/data/starters/%s.json" % s
	for id in paths:
		if OS.get_environment("ONLY") != "" and not (id in OS.get_environment("ONLY").split(",")):
			continue
		print(id)
		var c := Creature.new()
		root.add_child(c)
		c.load_genome(JSON.parse_string(FileAccess.get_file_as_string(paths[id])))
		var maxr := 0.0
		for n in c.genome.nodes:
			maxr = maxf(maxr, float(n.r))
		var B := maxr * 2.0
		var blen: float = c.rest[0].distance_to(c.rest[Creature.NS - 1])
		for i in c.parts.size():
			var p = c.parts[i]
			var node: Node3D = p.node
			var bx := local_box(node)
			var D: float = float(p.mount_radius) * 2.0
			# nearest same-type neighbour on the same side (world distance between part origins)
			var near := INF
			for j in c.parts.size():
				if j != i and c.parts[j].type == p.type and c.parts[j].side == p.side:
					near = minf(near, c.anchor(float(p.t), float(c.parts[i].ang) * p.side).p.distance_to(c.anchor(float(c.parts[j].t), float(c.parts[j].ang) * c.parts[j].side).p))
			var base := maxf(bx.size.x, bx.size.y)
			rows.append("%s,%.2f,%.3f,%s,%d,%.2f,%.2f,%.3f,%.3f,%.3f,%.3f,%.2f,%.2f,%.2f,%.2f,%s,,,,," % [id, blen, B, p.type, p.side, p.t, p.size, D, bx.size.x, bx.size.y, bx.size.z, bx.size.x / D, bx.size.y / D, bx.size.z / D, bx.size.z / B,
				("%.2f" % (near / maxf(base, .001))) if near < INF else ""])
		for l in c.legs:
			var fb := local_box(l.foot)
			var w: float = float(l.width)
			var torso_d: float = c.mount_radius(float(l.part.t)) * 2.0
			rows.append("%s,%.2f,%.3f,%s,%d,%.2f,,%.3f,,,,,,,,,%.3f,%.3f,%.2f,%.2f,%.2f" % [id, blen, B, "LEG:" + str(l.type), l.side, l.part.t, torso_d, w, torso_d, w / torso_d,
				fb.size.z / w, fb.size.x / w])
		c.queue_free()
	var f := FileAccess.open(a[0], FileAccess.WRITE)
	f.store_string("\n".join(rows) + "\n")
	f.close()
	quit()
