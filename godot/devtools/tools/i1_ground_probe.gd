extends SceneTree
## I1-2 checks of ground_pbr.gdshaderinc on a flat plane (cheap on software GL, unlike the full terrain): tiling at the creature's eye and popping while dollying across the
## 30 m dual-scale and 40 m detiling bands. Layer weights are the recipes of data/biome_looks.json modulated by noise like terrain_lit.gdshader does.
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --path godot --rendering-driver opengl3 --resolution 1280x720 \
##     --script res://devtools/tools/i1_ground_probe.gd -- mode=tiling|pop out=/abs/dir
## tiling: writes <out>/probe-{meadow,forest,bank}.jpg (eye 0.8 m); score them with tools/look/score.py's tiling_score (tools/look/ground_probe_score.py).
## pop: 30 frames, 1 m per frame, writes <out>/pop-frames.txt (mean luminance per frame) and prints "POP max_frame_delta ...".
const LookMap := preload("res://game/island/look_map.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var mode := "tiling"
	var out := "/tmp/i1-probe"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mode="):
			mode = a.trim_prefix("mode=")
		elif a.begins_with("out="):
			out = a.trim_prefix("out=")
	DirAccess.make_dir_recursive_absolute(out)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://game/shaders/ground_pbr.gdshaderinc"
uniform vec4 r0; uniform vec4 r1;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 dxz = dFdx(wp.xz); vec2 dyz = dFdy(wp.xz);
	float rec[8] = float[8](r0.x, r0.y, r0.z, r0.w, r1.x, r1.y, r1.z, r1.w);
	float lw[8];
	for (int i = 0; i < 8; i++) { lw[i] = rec[i] * (0.6 + 0.8 * gp_vnoise(wp.xz * 0.11 + float(i) * 7.3)); }
	vec3 alb; vec2 tilt; float rough; float h;
	gp_shade(wp.xz, dxz, dyz, distance(wp, CAMERA_POSITION_WORLD), 1.0, lw, alb, tilt, rough, h);
	ALBEDO = alb;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("gp_ah", load("res://game/textures/ground/ground_ah.webp"))
	m.set_shader_parameter("gp_nr", load("res://game/textures/ground/ground_nr.webp"))
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = m
	root.add_child(mi)
	var cam := Camera3D.new()
	cam.fov = 48.0
	cam.far = 1000.0
	root.add_child(cam)
	cam.current = true
	if mode == "pop":
		var f := LookMap.layer_vectors("meadow")
		m.set_shader_parameter("r0", f[0])
		m.set_shader_parameter("r1", f[1])
		var lines: PackedStringArray = []
		var prev := -1.0
		var worst := 0.0
		var worst_strip := 0.0
		var prev_strip := -1.0
		for i in 30:
			cam.position = Vector3(0, 12.0, -10.0 + float(i))
			cam.look_at(Vector3(0, 0, 25.0 + float(i)))
			await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_L8)
			var w := im.get_width()
			var h := im.get_height()
			var sum := 0.0
			var strip := 0.0
			var cnt := 0
			var scnt := 0
			for y in range(0, h, 4):
				for x in range(0, w, 4):
					var v := im.get_pixel(x, y).r
					sum += v
					cnt += 1
					if y < int(h * 0.5):   # the upper half of the frame holds the far ground (about 30 m and beyond)
						strip += v
						scnt += 1
			sum /= float(cnt)
			strip /= float(scnt)
			if prev >= 0.0:
				worst = maxf(worst, absf(sum - prev))
				worst_strip = maxf(worst_strip, absf(strip - prev_strip))
			prev = sum
			prev_strip = strip
			lines.append("%d %.5f %.5f" % [i, sum, strip])
		FileAccess.open(out.path_join("pop-frames.txt"), FileAccess.WRITE).store_string("\n".join(lines))
		print("POP max_frame_delta=%.4f max_far_half_delta=%.4f (luminance 0..1, gate < 0.06)" % [worst, worst_strip])
	else:
		for pair in [["meadow", LookMap.layer_vectors("meadow")], ["forest", LookMap.layer_vectors("forest")], ["bank", LookMap.layer_vectors("bank")]]:
			m.set_shader_parameter("r0", pair[1][0])
			m.set_shader_parameter("r1", pair[1][1])
			cam.position = Vector3(0, 0.8, 0)
			cam.look_at(Vector3(0, 0.1, -12))
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.save_jpg(out.path_join("probe-%s.jpg" % pair[0]), 0.92)
			print("PROBE ", pair[0])
	quit()
