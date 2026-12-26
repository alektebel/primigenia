extends RefCounted
# Grass (valley-look): a reproducible blade table, no holes and no heaps in it, the toroidal wrap of the shader, and the readability rule: a blade beside a creature
# stays under 0.6 of the starter's belly. docs/briefs/valley-look.md has the numbers.

const Grass := preload("res://game/island/grass.gd")
const BELLY := 0.285             # m, lowest point of the starter's belly over the ground, measured on the hatched starter (docs/briefs/valley-look-result.md)
const ROLLING_MAX := 1.15        # grass.gdshader: rolling = 0.8 + 0.35 * tone

static func shader_const(src: String, name: String) -> float:
	var re := RegEx.new()
	re.compile("const float " + name + " = ([0-9.]+);")
	var m := re.search(src)
	return m.get_string(1).to_float() if m != null else NAN

func run(t) -> void:
	var counts := Grass.ring_counts(20000)
	var b: PackedFloat32Array = Grass.make_buffer(counts)
	var n := 0
	for c in counts:
		n += c
	t.eq(b.size(), n * 20, "20 floats per blade")
	t.eq(Grass.make_buffer(counts), b, "same seed, same table")
	t.eq(b[20 + 12], b[12], "blades of one tuft share its value")
	t.check(b[Grass.CLUMP * 20 + 12] != b[12], "the next tuft has its own")
	# evenness: the shipped table (medium tier), every tile cut into 4 m squares (or 1/12 of the tile): none empty, corners included, none under 60 % of the mean
	var full := Grass.ring_counts(252000)
	var buf := Grass.make_buffer(full)
	var at := 0
	for q in Grass.RINGS.size():
		var half: float = Grass.RINGS[q][0]
		var side := 6 if q == 0 else (14 if q == 1 else 24)
		var cells := PackedInt32Array()
		cells.resize(side * side)
		for i in full[q]:
			var k := (at + i) * 20
			var cx := posmod(int(floor((buf[k + 16] + half) / (2.0 * half) * side)), side)
			var cz := posmod(int(floor((buf[k + 17] + half) / (2.0 * half) * side)), side)
			cells[cz * side + cx] += 1
		at += full[q]
		var lo := 1 << 30
		for c in cells:
			lo = mini(lo, c)
		var mean := float(full[q]) / (side * side)
		t.check(lo >= 0.6 * mean, "ring %d (%d m): the thinnest square has %d blades, mean %.0f" % [q, int(half), lo, mean])
	# the shader wraps by the tile written in the table
	for r in Grass.RINGS:
		var R: float = r[0]
		var o := Vector2(R * 0.3, -R * 0.7)
		var c1 := Vector2(12.0, 7.0)
		var w1: Vector2 = Grass.wrap_base(o, c1, R)
		var w2: Vector2 = Grass.wrap_base(o, c1 + Vector2(2.0 * R, 0.0), R)
		t.check(absf(w2.x - w1.x - 2.0 * R) < 1e-3 and absf(w2.y - w1.y) < 1e-3, "R=%d: moving the centre by 2R moves the blade by one period" % int(R))
		t.check(absf(w1.x - c1.x) <= R + 1e-3 and absf(w1.y - c1.y) <= R + 1e-3, "R=%d: the wrapped blade lies within R of the centre" % int(R))
	# readability: same numbers in the shader, and the rule itself
	var src := FileAccess.get_file_as_string("res://game/shaders/grass.gdshader")
	for c in [["H_LO", Grass.H_LO], ["H_HI", Grass.H_HI], ["BY_CREATURE", Grass.BY_CREATURE]]:
		t.check(absf(shader_const(src, c[0]) - float(c[1])) < 1e-6, "%s is the same in the shader" % c[0])
	var tall: float = Grass.H_HI * ROLLING_MAX * Grass.BY_CREATURE
	t.check(tall <= 0.6 * BELLY, "the tallest blade beside a creature is %.3f m, at most 0.6 of the starter's belly (%.3f m)" % [tall, 0.6 * BELLY])
