extends SceneTree
## SP-1: print the locomotion morphology (mass, hip height, plan, graviportal) of genome files. Args: name=file.json ...
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var Zoo = load("res://devtools/zoo/zoo.gd")
	var Genomes = load("res://devtools/zoo/zoo_genomes.gd")
	for a in OS.get_cmdline_user_args():
		var kv := String(a).split("=")
		Genomes.INFO[kv[0]] = {"label": kv[0], "speed": 4.0, "file": kv[1]}
		var z = Zoo.new()
		z.morph_ids = [kv[0]]
		root.add_child(z)
		await process_frame
		var m = z.runners[0].host.driver.controller.morph
		print("MORPH ", kv[0], " plan=", m.plan, " mass=", snappedf(m.mass, 0.1), " hip_h=", snappedf(m.hip_height, 0.001), " robust=", snappedf(m.robustness, 0.01), " gravi=", m.graviportal, " track=", snappedf(m.track_width, 0.001), " blen=", snappedf(m.body_length, 0.001), " froude_mode=", load("res://locomotion/loco_gait.gd").froude_mode)
		root.remove_child(z)
		z.free()
	quit()
