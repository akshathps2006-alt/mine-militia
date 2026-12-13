extends SceneTree
const Data := preload("res://scripts/data.gd")
const Packs := preload("res://scripts/packs.gd")
func _init() -> void:
	var fails := 0
	var man := '{"packs":[{"id":"a","name":"x","url":"https://e.com/a.pck","sha256":"%s","size":5},{"id":"bad","url":"http://e.com","sha256":"1"}]}' % "a".repeat(64)
	var list := Packs.parse_manifest(man.to_utf8_buffer())
	if list.size() != 1: fails += 1; print("FAIL manifest ", list.size())
	var n := Data.MAPS.size()
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://packs_src/neon_arena/pack.json"))
	var m := Packs.map_from_json(j.maps[0], "neon")
	if m.is_empty() or m.pickups[2].kind != Data.MINIGUN: fails += 1; print("FAIL convert")
	Packs.add_map(m); Packs.add_map(m)
	if Data.MAPS.size() != n + 1: fails += 1; print("FAIL add/dedupe")
	DirAccess.make_dir_recursive_absolute(Packs.DIR)
	var src := "/tmp/neon_arena.pck"
	DirAccess.copy_absolute(src, Packs.file_for("neon_arena") + ".part")
	var pack := {"id": "neon_arena", "version": "1", "sha256": "0".repeat(64)}
	if Packs.finish_download(pack): fails += 1; print("FAIL bad sha accepted")
	pack.sha256 = FileAccess.get_sha256(src)
	if not Packs.finish_download(pack): fails += 1; print("FAIL good sha")
	if Packs.installed_version("neon_arena") != "1": fails += 1; print("FAIL registry")
	Packs.remove("neon_arena")
	if Packs.installed_version("neon_arena") != "": fails += 1; print("FAIL remove")
	print("PACKS TEST failures: ", fails)
	quit()
