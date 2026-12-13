extends SceneTree
## godot --headless --script tools/make_pack.gd -- <id> <source_dir> <out.pck>
## Builds a downloadable pack (no export templates needed) and prints its manifest numbers.
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var id := a[0]
	var packer := PCKPacker.new()
	packer.pck_start(a[2])
	var dir := DirAccess.open(a[1])
	for f in dir.get_files():
		packer.add_file("res://packs/%s/%s" % [id, f], a[1].path_join(f))
	packer.flush()
	print("SHA256 ", FileAccess.get_sha256(a[2]), " SIZE ", FileAccess.open(a[2], FileAccess.READ).get_length())
	quit()
