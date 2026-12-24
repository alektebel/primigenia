extends SceneTree
# valley-look (docs/briefs/valley-look.md): stills of the REAL game (new game, first loop, greybox) with the play camera on the player, at pinned hours,
# and numbers per still: display luminance of the frame, of the player's creature and of the ground round it, and the share of the creature that the grass leaves visible.
#   LIBGL_ALWAYS_SOFTWARE=1 [CPORE_LIT=1] xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 --path godot \
#     --script res://game/tests/valley_look_shots.gd -- out=/abs/dir [quality=high] [only=nest,mound] [zoom=default,in,out] [hours=11,17,19,1] [mask=0]
# CPORE_LIT=1 runs the Forward+ shader code in Compatibility (no SSAO, SDFGI, volumetric fog or TAA). On a GPU the same script runs with --rendering-method forward_plus.
const TerrainCache := preload("res://game/island/terrain_cache.gd")
# name: [x, z, look at x, z]; herd and mound come from the island's own sites. The last three are places where the owner stood (2026-12-24).
const VIEWS := {
	"nest": [0, 6, 0, -100], "stream": [-46, -7, -150, -28], "ridge": [-38, -26, -75, -46],
	"play1": [23.73, -50.54, 6.0, -55.0], "play6": [20.48, 47.87, 20.0, 90.0], "play7": [9.42, -7.19, 20.0, -40.0],
}
const ZOOMS := {"default": 1.0, "in": 0.5, "out": 2.2}
var game
var island
var out := "/tmp/valley-look"
var only := PackedStringArray()
var zooms := PackedStringArray(["default"])
var hours := PackedFloat32Array([11.0, 17.0, 19.0, 1.0])
var mask := true
var rows := []

func _initialize() -> void:
	_go.call_deferred()

func settle(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n:
		await process_frame
	RenderingServer.render_loop_enabled = true

## The engine-lit path inside Compatibility (CPORE_LIT=1) adds a sun with shadows as a second pass AFTER the tone map: 87,144,33 where the right sum is 56,94,17.
## Forward+ sums the light first. So the stand-in for the owner's renderer draws the sun without shadows; `shadows=1` brings them back (shapes only, too bright).
var shadows := false

func grab() -> Image:
	if RenderTier.lit() and not RenderTier.is_hq() and not shadows:
		island.find_child("Sun", true, false).shadow_enabled = false
	RenderingServer.render_loop_enabled = true
	if RenderTier.is_hq():          # TAA, SDFGI and the haze settle over some frames
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
		for i in 45:
			await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return root.get_viewport().get_texture().get_image()

static func lum(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b

func _go() -> void:
	game = root.get_node("Game")
	game.persist_settings = false
	game.settings.quality = "high"
	var seed_n := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.trim_prefix("out=")
		elif a.begins_with("only="): only = a.trim_prefix("only=").split(",")
		elif a.begins_with("zoom="): zooms = a.trim_prefix("zoom=").split(",")
		elif a.begins_with("hours="):
			hours.clear()
			for h in a.trim_prefix("hours=").split(","):
				hours.append(h.to_float())
		elif a.begins_with("quality="): game.settings.quality = a.trim_prefix("quality=")
		elif a.begins_with("seed="): seed_n = int(a.trim_prefix("seed="))
		elif a == "mask=0": mask = false
		elif a.begins_with("looks="): looks = a.trim_prefix("looks=").split(",")
		elif a == "check=1": check = true
		elif a == "shadows=1": shadows = true
	DirAccess.make_dir_recursive_absolute(out)
	if not RenderTier.is_hq():
		root.size = DisplayServer.window_get_size()
	game.settings.first_loop = true
	game.settings.island = "greybox"
	game.settings.seed = seed_n
	game.set_island(TerrainCache.get_or_build(TerrainCache.game_params(seed_n, "greybox")).entry)
	game.goto_island()
	RenderingServer.render_loop_enabled = false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 600000:
		await process_frame
		if game.stage != null and current_scene != null and current_scene.get("stage_ui") != null:
			break
	island = current_scene
	if island == null or island.get("hosts") == null:
		print("no island")
		quit(1)
		return
	for i in 600:
		await process_frame
		if island.hosts.has(0) and not island.hosts[0].has_meta(&"hatch_hold"):
			break
	await settle(60)
	game.stage.paused = true
	game.stage.debug_now({"op": 6, "a": 3})
	for n in root.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	if RenderingServer.get_video_adapter_name().contains("llvmpipe"):      # a CPU draws these: filtering only, no colour changes
		root.msaa_3d = Viewport.MSAA_DISABLED
		root.anisotropic_filtering_level = Viewport.ANISOTROPY_DISABLED
	var views := VIEWS.duplicate()
	for pair in [["herd", "grazer"], ["mound", "raider"]]:
		var site: Vector2 = island.first_loop_sites[pair[1]].pos
		var at := site - site.normalized() * (9.0 if pair[0] == "mound" else 14.0)
		views[pair[0]] = [at.x, at.y, site.x, site.y]
	print("INFO method=%s lit=%s tier=%d adapter=%s start_hour=%.2f" % [RenderTier.method(), RenderTier.lit(), island.terrain_chunks.tier, RenderingServer.get_video_adapter_name(), island.day_night.current_hour()])
	await _views(views)
	quit(judge() if check else 0)

## The readability rules of docs/briefs/valley-look.md on every still of the default zoom: STARTING VALUES. Returns the number of failures.
const MIN_GROUND := 0.10
const MIN_CREATURE := 0.18
const MIN_OVER_GROUND := 1.25
const MIN_VISIBLE := 0.75
var check := false

## Looks to compare (RenderTier.LOOKS); one sheet per view: a row per hour, a column per look, in the order of the command line.
var looks := PackedStringArray()
var tag := ""
var _cells: Array[Image] = []

func sheet(name: String, zn: String) -> void:
	var w := 640
	var h := int(640.0 * _cells[0].get_height() / _cells[0].get_width())
	var all := Image.create_empty((w + 6) * looks.size(), (h + 6) * hours.size(), false, Image.FORMAT_RGB8)
	for i in _cells.size():
		var c := _cells[i]
		c.convert(Image.FORMAT_RGB8)
		c.resize(w, h, Image.INTERPOLATE_LANCZOS)
		all.blit_rect(c, Rect2i(0, 0, w, h), Vector2i((i % looks.size()) * (w + 6), (i / looks.size()) * (h + 6)))
	all.save_jpg("%s/sheet-%s-%s.jpg" % [out, name, zn], 0.88)
	_cells.clear()

func judge() -> int:
	var bad := 0
	for r in rows:
		var why := PackedStringArray()
		if r.get("ground", 0.0) < MIN_GROUND: why.append("ground too dark")
		if r.get("creature", 0.0) < MIN_CREATURE: why.append("creature too dark")
		if r.get("creature", 0.0) < MIN_OVER_GROUND * r.get("ground", 0.0): why.append("creature does not stand out")
		if r.get("visible", 0.0) < MIN_VISIBLE: why.append("creature hidden by grass")
		print("%s %s %s %02d h %s gpu %.1f ms: ground %.3f creature %.3f visible %.2f %s" % ["ok  " if why.is_empty() else "FAIL", r.view, r.zoom, int(r.hour), r.look, r.gpu_ms, r.get("ground", 0.0), r.get("creature", 0.0), r.get("visible", 0.0), ", ".join(why)])
		bad += 0 if why.is_empty() else 1
	print("valley look check: %d stills, %d failures" % [rows.size(), bad])
	return mini(bad, 1)

func _views(views: Dictionary) -> void:
	for name in views:
		if not only.is_empty() and not name in only:
			continue
		for zn in zooms:
			for hour in hours:
				if looks.is_empty():
					await shoot(views, name, zn, hour)
				for l in looks:
					RenderTier.apply_look(island.world_env.environment, l)
					tag = "-" + l
					await shoot(views, name, zn, hour)
			if not looks.is_empty():
				sheet(name, zn)
	var f := FileAccess.open(out + "/numbers.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(rows, "  "))
	f.close()

var _at := ""
var _base_mul := -1.0
var _rc := 0

func shoot(views: Dictionary, name: String, zn: String, hour: float) -> Dictionary:
	var v: Array = views[name]
	var d := Vector2(float(v[2]) - float(v[0]), float(v[3]) - float(v[1])).normalized()
	if _base_mul < 0.0:
		_base_mul = island.chase.dist_mul
	if _at != name:
		_rc = game.stage.debug_now({"op": 1, "id": 0, "x": float(v[0]), "z": float(v[1])})
		game.stage.step_ticks(2)
	island.chase.dist_mul = _base_mul * float(ZOOMS[zn])
	island.day_night.force_hour = hour
	island.day_night.force_light = daylight(hour)
	island.day_night.k = island.day_night.force_light
	for i in (3 if _at != name else 1):
		island.chase.yaw = atan2(-d.x, -d.y)
		island.chase.view_yaw = island.chase.yaw
		await settle(20)
	_at = name
	var img: Image = await grab()
	img.save_jpg("%s/%s-%s-%02d%s.jpg" % [out, name, zn, int(hour), tag], 0.9)
	if tag != "":
		_cells.append(img)
	var row := {"view": name, "zoom": zn, "hour": hour, "look": tag.trim_prefix("-"), "gpu_ms": snappedf(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()), 0.01), "rc": _rc, "frame": mean_lum(img),
		"draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"prims": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}
	if mask:
		row.merge(await creature_numbers(img))
	rows.append(row)
	print("LOOK ", JSON.stringify(row))
	return row

## The C clock's daylight (cp_stage_daylight, core/src/stage_secrets.c) 0..1.
static func daylight(hour: float) -> float:
	var t := hour * 500.0
	if t < 2500.0 or t >= 10000.0: return 0.0
	if t < 3500.0: return (t - 2500.0) / 1000.0
	if t < 9000.0: return 1.0
	return (10000.0 - t) / 1000.0

static func mean_lum(img: Image) -> float:
	var s := 0.0
	var n := 0
	for y in range(0, img.get_height(), 6):
		for x in range(0, img.get_width(), 6):
			s += lum(img.get_pixel(x, y))
			n += 1
	return snappedf(s / n, 0.001)

## The player's creature drawn flat magenta: its exact pixels, with the grass in front of it and without.
func creature_numbers(img: Image) -> Dictionary:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled;\nvoid fragment() { ALBEDO = vec3(1.0, 0.0, 1.0); }"
	var kept := []
	for m: GeometryInstance3D in island.hosts[0].find_children("*", "GeometryInstance3D", true, false):
		kept.append([m, m.material_override])
		m.material_override = mat
	var with_grass := await grab()
	var was: bool = island.grass.visible
	island.grass.visible = false
	var bare := await grab()
	island.grass.visible = was
	for k in kept:
		k[0].material_override = k[1]
	var w := img.get_width()
	var h := img.get_height()
	var seen := 0
	var whole := 0
	var body := 0.0
	var lo := Vector2i(w, h)
	var hi := Vector2i.ZERO
	for y in h:
		for x in w:
			if _magenta(bare.get_pixel(x, y)):
				whole += 1
				lo = lo.min(Vector2i(x, y))
				hi = hi.max(Vector2i(x, y))
			if _magenta(with_grass.get_pixel(x, y)):
				seen += 1
				body += lum(img.get_pixel(x, y))
	if whole == 0 or seen == 0:
		return {"creature_px": whole, "visible": 0.0}
	var pad := (hi - lo) / 2 + Vector2i(6, 6)
	var ground := 0.0
	var gn := 0
	for y in range(maxi(lo.y - pad.y / 2, 0), mini(hi.y + pad.y, h)):
		for x in range(maxi(lo.x - pad.x, 0), mini(hi.x + pad.x, w)):
			if not _magenta(bare.get_pixel(x, y)):
				ground += lum(img.get_pixel(x, y))
				gn += 1
	return {"creature_px": whole, "visible": snappedf(minf(float(seen) / whole, 1.0), 0.001), "creature": snappedf(body / seen, 0.001), "ground": snappedf(ground / maxi(gn, 1), 0.001)}

static func _magenta(c: Color) -> bool:
	return c.r > 0.35 and c.b > 0.35 and c.g < 0.6 * minf(c.r, c.b)
