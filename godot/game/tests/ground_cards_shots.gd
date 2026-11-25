extends SceneTree
# Ground-card captures (docs/briefs/ground-cards.md, A125): the game camera on the Star massif, one site per biome, in three lights.
#   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 --path <project> \
#     --script res://game/tests/ground_cards_shots.gd -- out=<dir> mode=sites|shoot [lights=noon,dusk,overcast] [biomes=forest,...] \
#     [palettes=<json>] [version=today] [sites=<json>] [masks=1]
# Run it in the SCRATCH project that tools/look/ground_cards.py prepares: there the palette constants are global shader uniforms
# (the shipped shaders keep them as constants) and the terrain shader has debug modes 20 / 21 (class masks). This script only sets those
# globals; it changes nothing else.
# mode=sites: finds one site per biome by rule on the biome map (interior of the biome, flat under foot, steep ground within sight) and writes sites.json.
# mode=shoot: per biome and light, writes <version>_<biome>_<light>_{chase,ground,dist,distbg}.jpg and (masks=1) <biome>_mask_{a,b}.png:
#   chase = the game camera behind the player creature, zoom 0.30; ground = the same with grass, trees and creature hidden (terrain only);
#   dist = creature_dist framing (zoom 0.45, look-score's) and distbg = the same with the creature hidden (the mask of dist_contrast).

const TerrainCache := preload("res://game/island/terrain_cache.gd")
const Clouds := preload("res://game/island/clouds.gd")
const LIGHTS := {
	"noon": {"light": 1.0, "hour": 12.5, "cloud": {"tod": 0.5, "cover": 0.55, "fog": 0.0}},
	"dusk": {"light": 0.55, "hour": 18.67, "cloud": {"tod": 1.0, "cover": 0.55, "fog": 0.0}},
	"overcast": {"light": 1.0, "hour": 12.5, "cloud": {"tod": 0.5, "cover": 1.0, "fog": 0.0}},
}
# CP_BIOME_* ids (core/include/cpore/climate.h): 0 sea 1 reef 2 beach 3 meadow 4 jungle 5 dry forest 6 scrub 7 desert 8 badlands 9 alpine 10 tundra 11 snow 12 cliff
const GROUPS := {
	"forest": [4], "meadow": [3], "desert": [7], "badlands": [8], "tundra": [9, 10], "snow": [11], "beach": [2],
}
const CHASE_ZOOM := 0.30
const DIST_ZOOM := 0.45

var kv := {}
var game
var island: Node3D
var out_dir := ""
var hidden_props: Array = []

func _initialize() -> void:
	_run.call_deferred()

func settle(n: int) -> void:
	for i in n:
		await process_frame

func hide_ui(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasLayer:
			c.visible = false
		else:
			hide_ui(c)

func set_light(t: String) -> void:
	var d: Dictionary = LIGHTS[t]
	Clouds.apply(d.cloud)
	var dn: Node = island.day_night
	dn.force_light = d.light
	dn.force_hour = d.hour
	dn.k = d.light
	dn.update_now()

func grab(path: String, png := false) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if png:
		img.save_png(path)
	else:
		img.save_jpg(path, 0.92)

# ---- sites ----
func slope_ny(d, i: int, j: int) -> float:
	var n: int = d.n
	var h: PackedFloat32Array = d.height
	var cs: float = d.cell
	var dx: float = (h[j * n + mini(i + 1, n - 1)] - h[j * n + maxi(i - 1, 0)]) / (2.0 * cs)
	var dz: float = (h[mini(j + 1, n - 1) * n + i] - h[maxi(j - 1, 0) * n + i]) / (2.0 * cs)
	return 1.0 / sqrt(1.0 + dx * dx + dz * dz)

func best_cell(d, ids: Array, flat: float, steep: PackedByteArray, dirs: Array) -> Array:
	var n: int = d.n
	var best := -1e9
	var bi := 0
	var bj := 0
	for j in range(8, n - 8, 3):
		for i in range(8, n - 8, 3):
			var b: int = d.biome[j * n + i]
			if not b in ids:
				continue
			var h: float = d.height[j * n + i]
			if h < (0.3 if 2 in ids else 2.0) or d.is_pond(j * n + i) or d.is_river(j * n + i):
				continue
			if slope_ny(d, i, j) < flat:
				continue
			# interior radius: cells until another biome, 8 rays, capped at 20 cells (104 m)
			var rin := 20
			for dv in dirs:
				var r := 0
				while r < rin:
					var ii: int = i + dv.x * (r + 1)
					var jj: int = j + dv.y * (r + 1)
					if ii < 0 or jj < 0 or ii >= n or jj >= n or not (d.biome[jj * n + ii] in ids):
						break
					r += 1
				rin = mini(rin, r)
			if rin < (2 if flat >= 0.8 else 1):
				continue
			# steep ground (rock) within 60 m (11 cells)
			var cs := 0
			var cc := 0
			for dj in range(-11, 12, 2):
				for di in range(-11, 12, 2):
					var ii2 := i + di
					var jj2 := j + dj
					if ii2 < 0 or jj2 < 0 or ii2 >= n or jj2 >= n:
						continue
					cc += 1
					cs += steep[jj2 * n + ii2]
			var sf := float(cs) / maxf(cc, 1.0)
			var score := minf(float(rin), 12.0) / 12.0 + 2.0 * minf(1.0, sf / 0.15) - 1.5 * maxf(0.0, sf - 0.45)
			if score > best:
				best = score
				bi = i
				bj = j
	return [best, bi, bj]

# A view with rock AND the soil / cover next to it: the cell whose 6-cell (31 m) neighbourhood is 30..70 % rock (material 1 or 2), in the biome;
# the player stands 22 m back on walkable ground and looks at it (the game camera then sees both).
func rock_site(d, ids: Array) -> Dictionary:
	var n: int = d.n
	var mat: PackedByteArray = d.material
	var best := -1.0
	var bx := 0.0
	var bz := 0.0
	var byaw := 0.0
	for j in range(14, n - 14, 4):
		for i in range(14, n - 14, 4):
			if not (d.biome[j * n + i] in ids) or d.height[j * n + i] < (0.3 if 2 in ids else 2.0):
				continue
			var r := 0
			var c := 0
			var inb := 0
			for dj in range(-6, 7, 2):
				for di in range(-6, 7, 2):
					var m: int = mat[(j + dj) * n + i + di]
					c += 1
					if m == 1 or m == 2:
						r += 1
					if d.biome[(j + dj) * n + i + di] in ids:
						inb += 1
			var f := float(r) / float(c)
			if f < 0.3 or f > 0.7 or inb < c * 0.8:
				continue
			var x: float = d.cell_center(i)
			var z: float = d.cell_center(j)
			for k in 16:
				var a := TAU * float(k) / 16.0
				var sx := x - sin(a) * 22.0
				var sz := z - cos(a) * 22.0
				var si: int = int((sx + d.half) / d.cell)
				var sj: int = int((sz + d.half) / d.cell)
				if si < 2 or sj < 2 or si >= n - 2 or sj >= n - 2:
					continue
				if slope_ny(d, si, sj) < 0.9 or d.height[sj * n + si] < 0.3 or not (d.biome[sj * n + si] in ids):
					continue
				var sc := minf(f, 1.0 - f)
				if sc > best:
					best = sc
					bx = sx
					bz = sz
					byaw = a
	if best < 0.0:
		return {}
	return {"x": bx, "z": bz, "y": d.ground(bx, bz), "yaw": byaw, "score": best, "rock_view": true}

func find_sites() -> Dictionary:
	var d = game.data
	var n: int = d.n
	var steep := PackedByteArray()    # 1 where the face is steeper than 40 degrees (normal.y < 0.766)
	steep.resize(n * n)
	for j in range(1, n - 1):
		for i in range(1, n - 1):
			steep[j * n + i] = 1 if slope_ny(d, i, j) < 0.766 else 0
	var sites := {}
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
	var only: PackedStringArray = kv.get("groups", ",".join(GROUPS.keys())).split(",", false)
	for key in GROUPS:
		if not key in only:
			continue
		var ids: Array = GROUPS[key]
		var res := [-1e9, 0, 0]
		for flat in [0.93, 0.88, 0.80, 0.65, 0.5]:
			res = best_cell(d, ids, flat, steep, dirs)
			if res[0] > -1e8:
				break
		var best: float = res[0]
		var bi: int = res[1]
		var bj: int = res[2]
		if best > -1e8:
			var x: float = d.cell_center(bi)
			var z: float = d.cell_center(bj)
			# facing: the direction whose 10..50 m ahead holds the most steep ground while 4 m ahead is still walkable
			var by := 0.0
			var bs := -1.0
			for k in 16:
				var a := TAU * float(k) / 16.0
				var fx := sin(a)
				var fz := cos(a)
				var s := 0
				var c := 0
				for dd in range(10, 51, 5):
					var ii3: int = int((x + fx * float(dd) + d.half) / d.cell)
					var jj3: int = int((z + fz * float(dd) + d.half) / d.cell)
					if ii3 < 1 or jj3 < 1 or ii3 >= n - 1 or jj3 >= n - 1:
						continue
					c += 1
					s += steep[jj3 * n + ii3]
				var sh := float(s) / maxf(c, 1.0)
				var sc := minf(sh, 0.5) - 0.3 * absf(sh - 0.35)
				if sc > bs:
					bs = sc
					by = a
			sites[key] = {"x": x, "z": z, "y": d.ground(x, z), "yaw": by, "interior_cells": bi, "score": best, "biome": int(d.biome[bj * n + bi])}
			print("site ", key, " ", sites[key])
			var rs := rock_site(d, ids)
			if not rs.is_empty():
				sites[key + "_rock"] = rs
				print("site ", key, "_rock ", rs)
	return sites

# ---- capture helpers ----
func set_palette(p: Dictionary) -> void:
	for k in p:
		var v: Array = p[k]
		RenderingServer.global_shader_parameter_set(k, Vector3(v[0], v[1], v[2]))

func park(site: Dictionary, zoom: float) -> void:
	island.chase_enabled = true
	var rc: int = island.stage.debug_now({"op": 1, "id": 0, "x": site.x, "z": site.z})
	if rc != 0:
		push_warning("teleport rc %d at %s" % [rc, site])
	await settle(3)
	island.chase.cut()
	island.chase.yaw = float(site.yaw)
	island.chase.set_zoom(zoom, true)
	await settle(6)
	island.chase.yaw = float(site.yaw)
	await settle(8)
	island.terrain_chunks.update_lods(island.camera.global_position, true)
	await settle(14)

func set_world_visible(on: bool) -> void:
	# grass, trees, props, wildlife and the player creature: the terrain alone when off
	if not on:
		hidden_props.clear()
		for c in island.get_children():
			if c == island.terrain_chunks or c is Camera3D or c is Light3D or c is WorldEnvironment or c is CanvasLayer:
				continue
			if "visible" in c and c.visible:
				hidden_props.append(c)
				c.visible = false
	else:
		for c in hidden_props:
			c.visible = true
		hidden_props.clear()

func mask_pass(name: String, site: Dictionary) -> void:
	# class masks: debug mode 20 (a: rock 1,0,0 / scree 1,1,0 / soil 0,1,0 / meadow 0,0,1 / sand 0,1,1 / snow 1,0,1), black sky
	await park(site, CHASE_ZOOM)
	set_world_visible(false)
	var env: Environment = island.world_env.environment
	var old_bg := env.background_mode
	var old_col := env.background_color
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	var old_fog := env.fog_enabled
	env.fog_enabled = false
	island.terrain_chunks.set_rock_debug(20)
	await settle(6)
	await grab(out_dir.path_join("%s_mask.png" % name), true)
	island.terrain_chunks.set_rock_debug(0)
	env.background_mode = old_bg
	env.background_color = old_col
	env.fog_enabled = old_fog
	set_world_visible(true)

func shoot_biome(version: String, key: String, site: Dictionary, lights: PackedStringArray, palette: Dictionary) -> void:
	set_palette(palette)
	await park(site, CHASE_ZOOM)
	for l in lights:
		var pre := "%s_%s_%s" % [version, key, l]
		set_light(l)
		await settle(4)
		await grab(out_dir.path_join(pre + "_chase.jpg"))
		set_world_visible(false)
		await settle(4)
		await grab(out_dir.path_join(pre + "_ground.jpg"))
		set_world_visible(true)
		await settle(2)
	await park(site, DIST_ZOOM)
	for l in lights:
		var pre := "%s_%s_%s" % [version, key, l]
		set_light(l)
		island._hidden.erase(0)
		await settle(4)
		await grab(out_dir.path_join(pre + "_dist.jpg"))
		island._hidden[0] = true    # island._apply_zoom_budget owns the hosts' visibility; this is its own hide list
		await settle(4)
		await grab(out_dir.path_join(pre + "_distbg.jpg"))
		set_world_visible(false)
		await settle(4)
		await grab(out_dir.path_join(pre + "_gdistbg.jpg"))
		island._hidden.erase(0)
		await settle(4)
		await grab(out_dir.path_join(pre + "_gdist.jpg"))
		set_world_visible(true)
		await settle(2)
	island._hidden.erase(0)
	var cam: Camera3D = island.camera
	var sp := cam.unproject_position(island.hosts[0].global_position + Vector3.UP * 0.4)
	var meta := {"camera": [cam.global_position.x, cam.global_position.y, cam.global_position.z], "creature_px": [sp.x, sp.y]}
	var f := FileAccess.open(out_dir.path_join("%s_%s.json" % [version, key]), FileAccess.WRITE)
	f.store_string(JSON.stringify(meta))
	f.close()
	print("wrote ", version, " ", key)

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		var p: PackedStringArray = a.split("=", true, 1)
		kv[p[0]] = p[1] if p.size() > 1 else ""
	out_dir = kv.get("out", "/tmp/ground-cards")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	game = root.get_node("Game")
	Clouds.frozen_time = 40.0
	game.settings.grass = 120000
	game.settings.quality = kv.get("tier", "medium")
	game.settings.wild = false
	var params := TerrainCache.game_params(1)
	var entry := TerrainCache.load_entry(params)
	if entry.is_empty():
		entry = TerrainCache.build(params, CporeTerrain.new())
	if entry.is_empty() or entry.get("error", 0) != 0:
		push_error("terrain build failed")
		quit(3)
		return
	game.set_island(entry)
	island = load("res://game/island/island.tscn").instantiate()
	island.tree_entered.connect(func(): current_scene = island, CONNECT_ONE_SHOT)
	root.add_child(island)
	await settle(40)
	hide_ui(root)
	var sites_path: String = kv.get("sites", out_dir.path_join("sites.json"))
	if kv.get("mode", "shoot") == "sites":
		var sites := find_sites()
		if FileAccess.file_exists(sites_path):
			var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(sites_path))
			old.merge(sites, true)
			sites = old
		var f := FileAccess.open(sites_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(sites, "  ", true))
		f.close()
		quit(0)
		return
	var sites: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(sites_path))
	var pal_all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(kv.palettes)) if kv.has("palettes") else {}
	var version: String = kv.get("version", "today")
	var want_b: PackedStringArray = kv.get("biomes", ",".join(sites.keys())).split(",", false)
	var want_l: PackedStringArray = kv.get("lights", "noon,dusk,overcast").split(",", false)
	for key in want_b:
		if not sites.has(key):
			continue
		var pal: Dictionary = pal_all.get(key, {})
		if kv.get("masks", "0") == "1":
			set_light("noon")
			await mask_pass("%s" % key, sites[key])
			# mask b (sand / snow share the channels of a; a second encoding is not needed: class ids are one-hot in debug 20)
		await shoot_biome(version, key, sites[key], want_l, pal)
	quit(0)
