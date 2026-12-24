extends "res://game/tests/social_any_test.gd"
# Stills of docs/briefs/social-any.md in the real valley (make godot-social-any-evidence): the same input path as the test, drawn with software GL.
#   xvfb-run godot --rendering-driver opengl3 --path godot --script res://game/tests/social_any_shots.gd -- island=star|greybox shots=<dir>

func _run() -> void:
	if not await boot():
		return finish()
	stage.timescale = 1.0
	if isl == "star":
		await _star()
	else:
		await _greybox()
	finish()

## Click it with B armed (or pick it on the ring) and wait until the test's own rule says how it ended; then the picture.
func _take(id: int, name: String, by := "click", budget := 900, wait := 0) -> void:
	var r := await attempt(id, budget, by)
	judge(name, r)
	await ticks(wait)
	await keep_shot(name)

func _star() -> void:
	var garfio := first_of(3)
	_park(garfio)
	var rondo := first_of(0)
	await clean()
	place_ahead(rondo, 11.0)
	await ticks(2)
	wake()
	await frames(20)
	await _take(rondo, "5-rondo-canta-desde-la-rueda", "ring", 260, 12)
	_park(rondo)
	await clean()
	place_ahead(garfio, 12.0)
	await ticks(2)
	stage.debug_now({"op": 6, "a": GOD | AI_OFF})
	stage.timescale = 6.0
	while int(stage.cur.tick) < 620 or not bool(ent(garfio).get("hostile", false)):      # he is calm for the first minute (CP_STAGE_GRACE_TICKS), and then he sings too
		await process_frame
	stage.timescale = 1.0
	await frames(20)
	await _take(garfio, "1-garfio-amenaza")
	_park(garfio)
	var zanco := first_of(1)
	await clean()
	place_ahead(zanco, 9.0)
	stage.debug_now({"op": 3, "id": zanco})
	await ticks(3)
	await frames(20)
	await _take(zanco, "4-zanco-ya-no-vive", "click", 60)

func _greybox() -> void:
	var lead := int(_nest("grazer").leader)
	await clean()
	place_ahead(lead, 14.0)
	await ticks(2)
	await frames(20)
	await _take(lead, "3-lider-de-la-manada")
	var z := first_of(1)
	await clean()
	if check(_spot(false, z) != Vector2.INF, "a spot nobody can walk to"):
		await ticks(2)
		stage.timescale = 4.0
		await _take(z, "2-no-puedes-llegar", "click", 1500)
