extends RefCounted
# Build self-check (SHIP-1): same seed + scripted inputs must give the same world hashes on every build.
#   primigenia --headless -- --ship-check      (main.gd calls run(); release exports ignore --script)
# Prints one SHIP_CHECK line: the hash of ticks 1, 100 and 300 and a SHA-256 over all 300 hashes. Returns the exit code.
# Same setup as game/tests/test_session.gd (terrain n=256 seed 1, stage seed 7, 300 ticks of scripted input).

const StageWorld := preload("res://game/stage/stage_world.gd")
const StageSetup := preload("res://game/stage/stage_setup.gd")
const Profile := preload("res://game/stage/profile.gd")
const TerrainData := preload("res://game/island/terrain_data.gd")

static func run() -> int:
	print("SHIP_CHECK_LOOK new_mouth=%s" % str(CreatureParts.Exemplars.NEW_MOUTH))   # look only: never part of the hashes
	var p: Dictionary = CporeTerrain.defaults()
	p.n = 256
	p.seed = 1
	var entry: Dictionary = CporeTerrain.new().generate(p)
	TerrainData.prepare(entry)
	var data = TerrainData.new()
	data.setup(entry, false)
	var manifest: Dictionary = Profile.load_json("res://game/data/parts.json")
	var genome: Dictionary = Profile.load_json("res://game/data/merodeador.json")
	var player: Dictionary = Profile.from_studio(genome, manifest).profile
	var garfio: Dictionary = StageSetup.garfio_profile(manifest)
	var probe = CporeWorld.new()
	if probe.set_field(entry) != 0:
		printerr("SHIP_CHECK FAIL set_field")
		return 1
	probe.reset({"terrain": 2})
	var setup: Dictionary = StageSetup.build(data, 7, player, garfio, true, probe)
	var sw = StageWorld.new()
	if sw.world.set_field(entry) != 0 or sw.reset(setup) != 0:
		printerr("SHIP_CHECK FAIL reset")
		return 1
	sw.input_provider = func() -> Dictionary:
		var k: int = sw.log_inputs.size()
		if k < 60:
			return {"verb": 3, "hx": 32767, "hz": 0, "sprint": k > 30}
		if k < 120:
			return {"verb": 3, "hx": -16000, "hz": 32767}
		if k < 210:
			return {"verb": 2, "x": 30.5, "z": -12.25, "sprint": 0}
		return {"verb": 1}
	for i in 300:
		sw.step_once()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(",".join(sw.hashes).to_utf8_buffer())
	print("SHIP_CHECK ticks=%d h1=%s h100=%s h300=%s sha256=%s" % [sw.hashes.size(), sw.hashes[0], sw.hashes[99], sw.hashes[299], ctx.finish().hex_encode()])
	return 0
