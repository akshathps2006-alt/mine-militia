extends SceneTree
## Battle Royale house gaps, M1887 accuracy: godot --headless --path . --script tests/v90.gd
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	var Data = load("res://scripts/data.gd")
	var Royale = load("res://scripts/royale.gd")
	var Lucky = load("res://scripts/lucky_ui.gd")
	check(Data.WEAPONS[Data.M1887].spread <= 0.06 and Data.WEAPONS[Data.M1887].spread < Data.WEAPONS[Data.SPAS].spread, "M1887 is tighter than the other shotguns")
	for name in ["island", "city"]:
		var m: Dictionary = Royale.city() if name == "city" else Royale._build()
		var rects: Array = []
		for st in m.structures:
			if st.kind in ["house", "office"]:
				rects.append(st.rect)
		rects.sort_custom(func(a, b): return a.position.x < b.position.x)
		var worst := 1.0e9
		var wide := 0
		for i in range(rects.size() - 1):
			var gap: float = rects[i + 1].position.x - rects[i].end.x
			worst = minf(worst, gap)
			if gap >= 100.0: wide += 1
		print(name, " houses: ", rects.size(), " smallest gap: ", worst, " wide gaps: ", wide)
		if name == "island":
			check(rects.size() > 5 and worst >= 85.0, "island: every gap between houses is wide enough to walk out")
		else:
			check(rects.size() > 30 and wide >= 8, "city: plenty of gaps wide enough to walk out")
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
