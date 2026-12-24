extends RefCounted
## The one place that decides the graphics tier (A266.6, docs/briefs/alpha-shell.md): 1 light, 2 medium, 3 high.
## "auto": what is not KNOWN to be strong gets the light tier. An unknown name, an empty one, an integrated or an old GPU: light. A player who has a better
## machine than the name says loses some shadows; one who has a worse machine than the name says could not play at all.
## Read at launch and when the island is built. FrameGuard (frame_guard.gd) lowers things while playing; nothing raises them.

const TestIsolation := preload("res://devtools/test_isolation.gd")
const SOFTWARE := ["llvmpipe", "softpipe", "swiftshader", "software", "microsoft basic", "gdi generic", "virgl", "svga3d", "virtualbox"]
## Forward+ and the high tier. STARTING VALUES: a list by hand of desktop and laptop parts at or above a GTX 1060 (6 GB class); nobody has measured any but an RTX.
const STRONG := ["\\brtx\\b", "\\bgtx (10[678]0|16[56]0)", "\\brx (5[67]|6[6-9]|7[6-9]|9\\d)\\d\\d", "\\bradeon vii\\b", "\\barc(\\(tm\\))? (a[57]|b)\\d\\d", "\\bapple m\\d"]
## Discrete, but older or small: medium, on Compatibility.
const MIDDLE := ["\\bgtx (9[678]0|10[35]0)", "\\brx (4[678]|5[5-9])0\\b", "\\brx (5[3-5]|6[45]|7[45])\\d\\d", "\\brx vega (56|64)", "\\bquadro (p[2-6]|t|rtx)", "\\barc(\\(tm\\))? a3\\d\\d"]
const STRIKES := 2                     # launches in which the guard had to act before the next one starts lower (one bad day of a busy machine is not enough)

static var _re := {}

static func _any(list: Array, name: String) -> bool:
	for p in list:
		if not _re.has(p):
			_re[p] = RegEx.create_from_string(p)
		if _re[p].search(name) != null:
			return true
	return false

static func is_software(adapter: String) -> bool:
	var n := adapter.to_lower()
	return SOFTWARE.any(func(w): return n.contains(w))

## Tier of an adapter by its name alone.
static func auto_tier(adapter: String) -> int:
	if is_software(adapter):
		# Tools and tests draw with a software GL and compare with older pictures made at medium; a player with no graphics driver gets the light tier.
		return 2 if TestIsolation.active() else 1
	var n := adapter.to_lower()
	if _any(STRONG, n):
		return 3
	if _any(MIDDLE, n):
		return 2
	return 1

## Tier for the `quality` setting ("low", "medium", "high", anything else = auto).
static func resolve(quality: String, adapter: String) -> int:
	match quality:
		"low":
			return 1
		"medium":
			return 2
		"high":
			return 3
	if adapter == "" and DisplayServer.get_name() == "headless":
		return 3                           # nothing is drawn: tests see the full geometry
	return maxi(1, auto_tier(adapter) - learnt_drop(adapter))

static func _game() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Game") if tree != null else null

## The tier now, for whoever does not get it handed down (parts, the start screen).
static func tier() -> int:
	var g := _game()
	return resolve(str(g.settings.get("quality", "auto")) if g != null else "auto", RenderingServer.get_video_adapter_name())

# --- what the guard learnt on this machine (settings "quality_learnt": {gpu, strikes, level}) ------------------------------------

static func learnt(adapter: String) -> Dictionary:
	var g := _game()
	var d: Variant = g.settings.get("quality_learnt", {}) if g != null else {}
	return d if d is Dictionary and str(d.get("gpu", "")) == adapter else {}

## Tiers to go down at launch: one, when the guard had to act in STRIKES launches with this GPU.
static func learnt_drop(adapter: String) -> int:
	return 1 if int(learnt(adapter).get("strikes", 0)) >= STRIKES else 0

## Picture scale to start with: only the light tier, which has no tier under it, keeps the scale it needed.
static func start_level(adapter: String, tier_now: int) -> int:
	var d := learnt(adapter)
	return int(d.get("level", 0)) if tier_now == 1 and int(d.get("tier", 0)) == 1 and int(d.get("strikes", 0)) >= STRIKES else 0

## The guard acted: once per launch it counts as a strike; the deepest level is kept.
static func remember(adapter: String, tier_now: int, level: int, first: bool) -> void:
	var g := _game()
	if g == null:
		return
	var d := learnt(adapter).duplicate()
	if int(d.get("tier", tier_now)) != tier_now:
		d = {"strikes": STRIKES} if tier_now == 1 else {}      # already one tier down and still slow: this one is the light tier's own level
	d["gpu"] = adapter
	d["tier"] = tier_now
	d["strikes"] = int(d.get("strikes", 0)) + (1 if first else 0)
	d["level"] = maxi(level, int(d.get("level", 0)))
	g.settings["quality_learnt"] = d
	g.save_settings()
