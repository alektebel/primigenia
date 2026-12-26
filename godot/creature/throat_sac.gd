extends "res://creature/exemplars.gd"
## The singing organ (A210 `throat_sac`; the alpha's befriending upgrade): pleated skin under the throat that fills with air while its owner sings (the action channel `sacs`).
## Seen in frogs, frigatebirds and siamangs. Three looks; `look` of the part, else 0: 0 = a chain of three, one for each note (the owner leans to this or 2, 2026-12-25); 1 = one great balloon; 2 = a pair, one each side.
## Shape and colour are look only. +Z leaves the skin, +Y runs along the body. STARTING VALUES by eye: docs/evidence/singing-organ.
const Mats := preload("res://creature/creature_materials.gd")
const SWELL := [[.75, .75, .75], [1.35], [1.0, 1.0]]      # how much each grows at full voice, over its slack size
const SPOTS := [[[Vector3(0, 1.15, 0), .42], [Vector3(0, 0, 0), .52], [Vector3(0, -1.2, 0), .44]], [[Vector3.ZERO, .72]], [[Vector3(-.42, 0, -.08), .56], [Vector3(.42, 0, -.08), .56]]]

func build(p: Dictionary, radius: float) -> Node3D:
	var root := Node3D.new()
	var form := clampi(int(p.get("look", 0)), 0, 2)
	var r := radius * pow(float(p.size), .6)
	var tissue := ShaderMaterial.new()
	tissue.shader = Mats._shader("throat_sac")
	for q in [["throat", "cC"], ["mark", "cB"]]:      # it leaves the throat in the owner's own colours
		var c = mats.skin.get_shader_parameter(q[1])
		if c != null:
			tissue.set_shader_parameter(q[0], c)
	var sacs := []
	for i in SPOTS[form].size():
		var sac: Node3D = maker._group(root, "Sac%d" % i)      # its origin lies in the skin: it grows outwards
		sac.position = (SPOTS[form][i][0] as Vector3) * r
		if form == 2:
			sac.rotation.y = .5 * signf(sac.position.x)
		sac.set_meta("swell", SWELL[form][i])
		var own: ShaderMaterial = tissue.duplicate()      # each fills by itself
		sac.set_meta("tissue", own)
		sacs.append(sac)
		piece(sac, "Skin", _bag(SPOTS[form][i][1] * r, i), own)
	root.set_meta("sacs", sacs)
	return root

## A slack bag hanging from a narrow neck inside the throat: pleats deep at the neck, gone where the skin is stretched, a soft uneven bottom.
func _bag(big: float, i: int) -> CreatureGeo:
	var sides := 26 if low else 61
	var rings := 11 if low else 26
	var g := CreatureGeo.alloc_tube(rings, sides)
	var lean := .06 * sin(seed * 1.7 + i * 2.1)
	for k in rings:
		var u := float(k) / (rings - 1)
		var girth := pow(sin(PI * lerpf(.07, 1.0, u)), .8)
		for j in sides:
			var v := float(j) / (sides - 1)
			var a := TAU * v
			var deep := .13 * (1.0 - smoothstep(.25, .85, u))
			var rr := girth * (1.0 - deep * (.5 - .5 * cos(a * 12.0))) * (1.0 + .035 * sin(a * 2.0 + seed + i) * u)
			g.pos[k * sides + j] = Vector3(cos(a) * rr, sin(a) * rr * 1.08 + lean * u, lerpf(-.3, 1.5, .5 - .5 * cos(PI * u))) * big
			g.uv.append(Vector2(u, v))
	g.flip_winding()
	g.compute_vertex_normals()
	for k in rings:                      # one seam, no crease in its light
		var n := (g.nrm[k * sides] + g.nrm[k * sides + sides - 1]).normalized()
		g.nrm[k * sides] = n
		g.nrm[k * sides + sides - 1] = n
	return g
