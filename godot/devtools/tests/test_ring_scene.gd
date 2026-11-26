extends RefCounted
# The fight ring scene (docs/briefs/fight-ring.md): load time, the same replay with overlays on and off, the keys, the HUD counters and the F10 entry.
# The logic against the C events is test_ring.gd.

const Scene := preload("res://devtools/ring/ring_scene.gd")
const Session := preload("res://devtools/ring/ring_session.gd")
const Defs := preload("res://devtools/tuning/option_defs.gd")
const Registry := preload("res://devtools/tuning/registry.gd")

## Runs the same scripted session in a scene and returns the C hash and the tracker summary.
func _scripted(t, overlays: bool) -> Dictionary:
	var sc := Scene.new()
	sc.auto_build = false
	sc.with_visuals = false
	var err := sc.build("runner")
	t.eq(err, "", "the runner preset builds")
	sc.set_overlays(overlays)
	var s: Session = sc.session
	for k in 400:
		if k == 2:
			s.press_slot(0)
		if k == 40:       # was 150: at the version 5 speeds the runner dies in about 80 ticks, so the second press comes sooner
			s.press_slot(0)
		s.stage.step_ticks(1)
	var out := {"hash": s.hash_text(), "summary": s.summary_line(), "csv": s.tracker.to_csv()}
	sc.free()
	return out

func run(t) -> void:
	# --- the arena loads in under 5 s, with the meshes and the bodies
	var t0 := Time.get_ticks_msec()
	var sc := Scene.new()
	sc.auto_build = false
	Engine.get_main_loop().root.add_child(sc)
	var err := sc.build("dummy")
	var ms := Time.get_ticks_msec() - t0
	t.eq(err, "", "the arena builds")
	t.check(ms < 5000, "the arena loads in %d ms (< 5000)" % ms)
	t.eq(sc.hosts.size(), 2, "the player and the dummy have bodies")
	t.check(sc.camera != null and sc.petals != null and sc.bars != null and sc.hud_text_node != null, "camera, attack bar, bars and counters exist")
	# --- keys: 1 presses the bite on the dummy and the counters on screen say so
	sc.set_overlays(true)
	t.check(sc.handle_key(KEY_1), "key 1 is used")
	for k in 150:
		sc.session.stage.step_ticks(1)
		sc._process(0.1)
	var txt: String = sc.hud_text()
	t.check(txt.contains("press 1") and txt.contains("land"), "the counters show the press and the landed bites: %s" % txt.substr(0, 400))
	t.check(txt.contains("target:") and txt.contains("FIGHT RING"), "the HUD shows the target and the preset")
	t.eq(sc.slot_items().size(), 4, "the attack bar has the four slots")
	t.eq(sc.slot_items()[0].move, 0, "slot 1 is the bite")
	t.eq(sc.cooldown_fractions(sc.slot_items()).size(), 4, "four cooldown fractions")
	t.check(sc._ov_mesh.get_surface_count() == 1, "the overlays draw lines (reach circles, path)")
	# speed, pause, step
	sc.handle_key(KEY_T)
	t.eq(sc.session.speed_index, 0, "T cycles 1x to 0.25x")
	sc.handle_key(KEY_T)
	sc.handle_key(KEY_T)
	t.eq(sc.session.speed_index, 2, "and back to 1x")
	sc.handle_key(KEY_P)
	t.check(sc.session.stage.paused, "P pauses")
	var tick0: int = int(sc.session.stage.cur.tick)
	sc.handle_key(KEY_N)
	t.eq(int(sc.session.stage.cur.tick), tick0 + 1, "N steps one tick while paused")
	sc.handle_key(KEY_P)
	# reset, presets, spawn
	sc.handle_key(KEY_R)
	t.eq(int(sc.session.stage.cur.tick), 0, "R resets the world")
	t.check(sc.session.tracker.presses_total >= 1, "R keeps the session counters (C clears them)")
	sc.handle_key(KEY_C)
	t.eq(sc.session.tracker.presses_total, 0, "C clears the counters")
	sc.handle_key(KEY_PAGEDOWN)
	t.check(sc.preset != "dummy", "PageDown loads the next preset (%s)" % sc.preset)
	for i in 4:
		sc.handle_key(KEY_PAGEDOWN)
	t.check(sc.preset != "friends", "the greyed 'friends join' preset is skipped")
	sc.handle_key(KEY_BRACKETRIGHT)
	sc.handle_key(KEY_ENTER)
	t.eq(sc.session.foes.size(), 1, "Enter spawns the chosen foe kind alone")
	t.eq(str(sc.session.foes[0].kind), "runner", "the kind after the dummy is the runner")
	# export
	var path: String = sc.session.export_csv()
	t.check(path != "" and FileAccess.file_exists(path), "the CSV is written under user:// (%s)" % path)
	sc.free()
	# --- overlays never reach the sim
	var on := _scripted(t, true)
	var off := _scripted(t, false)
	t.eq(on.hash, off.hash, "replay hash identical with overlays on and off")
	t.eq(on.csv, off.csv, "and so are the counters")
	t.check(on.summary.contains("presses 2"), "two presses logged: %s" % on.summary)
	# --- F10 entry
	var reg := Registry.new()
	Defs.register(reg, null, null)
	t.check(reg.is_choice("fight ring"), "F10 has the fight ring option")
	var vals: Array = reg.choices["fight ring"].values
	t.check(vals.has("off") and vals.has("runner") and vals.has("friends"), "off plus every preset: %s" % [vals])
	t.eq(reg.choices["fight ring"].group, "world", "it sits in the World group")
	t.check(reg.choices["fight ring"].disabled.has("friends"), "friends join is greyed until A108 is merged")
	t.check(reg.set_choice("fight ring", "friends") != "", "a greyed preset is refused")
	t.check(Game.has_method("goto_ring") and ResourceLoader.exists("res://devtools/ring/ring.tscn"), "the game can open the ring scene")
