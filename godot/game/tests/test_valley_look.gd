extends RefCounted
# I1-1 step 6: the valley look switch (setting valley/look, --grey, console `look`).

const Registry := preload("res://devtools/console/registry.gd")
const Commands := preload("res://devtools/console/commands_creature.gd")

func run(t) -> void:
	var game = Engine.get_main_loop().root.get_node_or_null("Game")
	if not t.check(game != null, "Game autoload"):
		return
	var saved_look = game.settings.get("valley/look", "dressed")
	var saved_arg: bool = game.grey_arg
	game.persist_settings = false
	game.grey_arg = false
	t.check(not game.settings.has("greybox/look"), "the old greybox/look key is gone from the defaults")
	t.check(game.set_valley_look("grey") and game.look_grey(), "look grey")
	t.check(game.set_valley_look("dressed") and not game.look_grey(), "look dressed")
	t.check(not game.set_valley_look("sepia"), "an unknown look is refused")
	t.eq(game.settings["valley/look"], "dressed", "a refused look changes nothing")
	game.grey_arg = true
	t.check(game.look_grey(), "--grey forces grey for the run")
	t.eq(game.settings["valley/look"], "dressed", "--grey does not touch the saved setting")
	game.grey_arg = false
	var r = Registry.new()
	Commands.register_all(r)
	t.check(r.execute("look grey").ok and game.look_grey(), "console: look grey")
	t.check(r.execute("look dressed").ok and not game.look_grey(), "console: look dressed")
	t.check(not r.execute("look").ok and not r.execute("look pink").ok, "console: bad usage fails with a sentence")
	game.settings["valley/look"] = saved_look
	game.grey_arg = saved_arg
