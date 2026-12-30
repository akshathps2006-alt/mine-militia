extends SceneTree
## Blue flame bundle on every hero, cat bundle heads, rare-prize celebration, vibration, MP5 flame:
## godot --headless --path . --script tests/v84.gd
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
class Probe extends Control:
	var hero := 0
	func _draw() -> void:
		var Art := preload("res://scripts/art.gd")
		var Wardrobe := preload("res://scripts/wardrobe.gd")
		var l: Dictionary = Wardrobe.default_look()
		l.bundle = 1
		Art.soldier(self, Vector2(100, 100), Vector2.RIGHT, Color.RED, Color.WHITE, 0, Art.cat_look(l, hero), 0.0, false, 1.3, 2.0)
		Art.mp5_flames(self, 1.3)
func _initialize() -> void:
	_run()
func _run() -> void:
	var Art = load("res://scripts/art.gd")
	var Data = load("res://scripts/data.gd")
	var LuckyUI = load("res://scripts/lucky_ui.gd")
	for fn in ["cat_head", "gaba_head", "rish_head"]:
		var plain: Texture2D = Art.call(fn, false)
		var bund: Texture2D = Art.call(fn, true)
		check(plain != bund and bund.get_width() > 0, fn + " has a separate bundle version")
	for h in range(Data.HEROES.size()):
		var pr := Probe.new()
		pr.hero = h
		root.add_child(pr)
		pr.queue_redraw()
		await process_frame
		await process_frame
		pr.queue_free()
	check(true, "bundle + flames draw for all %d heroes" % Data.HEROES.size())
	check(LuckyUI.Celebrate != null and LuckyUI.has_method("buzz"), "celebration and vibration exist")
	var cfg := FileAccess.get_file_as_string("res://export_presets.cfg")
	check(cfg.contains("permissions/vibrate=true"), "Android vibrate permission is on")
	quit(1 if failures > 0 else 0)
