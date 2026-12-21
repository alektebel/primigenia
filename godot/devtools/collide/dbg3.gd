extends SceneTree
const H := preload("res://actions/test/harness.gd")
const Check := preload("res://devtools/collide/collide_check.gd")
const Probe := preload("res://devtools/collide/collide_probe.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var bg := Probe.body_genome(a[0])
	var h = H.new()
	h.genome_override = bg.genome
	h.build(root, a[0], H.load_raw())
	var c: Creature = h.c
	c.pose_legs_rest()
	print("tail bones ", c.tail_bones, " neck ", c.neck_bones, " head ", c.head_bone, " root ", c.root_bone, " nb ", c.skeleton.get_bone_count())
	if bg.has("post"): bg.post.call(c, h)
	var chk := Check.new()
	chk.build(c)
	chk.update()
	for i in [0, 6, 12, 24, 36, 48, 60, 71]:
		print(i, " ", chk.ring_c[i], " r ", chk.ring_r[i], " arc ", chk.ring_arc[i])
	var out := []
	chk._body_fold(out)
	print(out)
	quit()
