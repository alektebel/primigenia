extends RefCounted
# A174 / A136 / A185 in every new game: the normal Star-massif island (no first-loop mode) has the 3 same-species siblings in the
# pack, the slots panel, and U (verb 22) sends one home and recalls it. Old saves (build without pack) keep their roster.

const StageWorld := preload("res://game/stage/stage_world.gd")
const StageSetup := preload("res://game/stage/stage_setup.gd")
const Profile := preload("res://game/stage/profile.gd")
const TerrainData := preload("res://game/island/terrain_data.gd")

func run(t) -> void:
	var p: Dictionary = CporeTerrain.defaults()
	p.n = 256
	p.seed = 7
	var entry: Dictionary = CporeTerrain.new().generate(p)
	TerrainData.prepare(entry)
	var data = TerrainData.new()
	data.setup(entry, false)
	var manifest: Dictionary = Profile.load_json("res://game/data/parts.json")
	var genome: Dictionary = Profile.load_json("res://game/data/merodeador.json")
	var player: Dictionary = Profile.from_studio(genome, manifest).profile
	var garfio: Dictionary = StageSetup.garfio_profile(manifest)
	var probe = CporeWorld.new()
	t.eq(probe.set_field(entry), 0, "the island field attaches")
	probe.reset({"terrain": 2})
	var old: Dictionary = StageSetup.build(data, 7, player, garfio, true, probe, true)
	t.check(not old.has("family"), "no pack marker: the old roster keeps no family")
	var setup: Dictionary = StageSetup.build(data, 7, player, garfio, true, probe, true, true, {}, false, true)
	t.eq(setup.family.size(), 3, "a normal new game authors 3 siblings")
	t.eq(setup.wild.size(), old.wild.size(), "the wild roster is unchanged")
	var sw = StageWorld.new()
	t.eq(sw.world.set_field(entry), 0, "field attached")
	t.eq(sw.reset(setup), 0, "the island setup with the pack is accepted by C")
	sw.step_once()
	var st: Dictionary = sw.cur
	t.eq(st.pack.size(), 3, "three occupied pack slots in the normal game")
	var id := int(st.pack[0].id)
	t.check(bool(st.entities[id].family) and bool(st.entities[id].bonded), "slot 1 is a bonded sibling of the player's species")
	var panel := preload("res://ui/pack_slots.gd").new()
	t.root.add_child(panel)
	if panel.rows.is_empty():
		panel._ready()
	panel.refresh(st, genome, 7)
	t.eq(panel.rows.size(), 3, "the right panel shows 3 slots")
	panel.free()
	var send := [{"verb": 22, "target": id}]
	sw.input_provider = func() -> Dictionary: return send.pop_front() if not send.is_empty() else {"verb": 1}
	sw.step_once()
	t.eq(sw.cur.pack.size(), 2, "U sends the sibling home")
	send.append({"verb": 22, "target": id})
	sw.step_once()
	t.eq(sw.cur.pack.size(), 3, "U recalls it at the nest")
	# play-1128 note 2b9ab0: a 3 m Merodeador from the creator is not a starting body; the starters are
	t.check(Game.oversize_start(Profile.load_json("res://game/data/merodeador.json")), "a 300 cm creator creature is oversize for a new game")
	for f in ["starters/e_first", "starters/b_runner", "rondo", "espinodo"]:
		t.check(not Game.oversize_start(Profile.load_json("res://game/data/%s.json" % f)), "%s is a sensible starting size" % f)
