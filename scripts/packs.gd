extends RefCounted
## Cloud downloads: extra maps (and other big files) that players fetch from inside the game.
## A pack is one .pck file listed in a manifest on GitHub Releases. Packs only add DATA (res://packs/<id>/pack.json
## plus any big files); no code from a pack is ever run.

const Data := preload("res://scripts/data.gd")
const MANIFEST_URL := "https://raw.githubusercontent.com/akshathps2006-alt/mine-militia/v4-rebuild/cloud/manifest.json"
const DIR := "user://packs"
const REGISTRY := "user://packs/installed.json"

static var mounted: Dictionary = {}

static func file_for(id: String) -> String:
	return "%s/%s.pck" % [DIR, id]

static func size_text(bytes: int) -> String:
	if bytes >= 1048576:
		return "%.1f MB" % (bytes / 1048576.0)
	return "%d KB" % maxi(1, int(ceil(bytes / 1024.0)))

## Keeps only well-formed entries of a manifest.json body.
static func parse_manifest(body: PackedByteArray) -> Array:
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	var out: Array = []
	if not (data is Dictionary) or not (data.get("packs") is Array):
		return out
	for e in data.packs:
		if not (e is Dictionary):
			continue
		var id := str(e.get("id", ""))
		var url := str(e.get("url", ""))
		if id == "" or not id.is_valid_filename() or not url.begins_with("https://") or str(e.get("sha256", "")).length() != 64:
			continue
		out.append({"id": id, "name": str(e.get("name", id)).to_upper(), "desc": str(e.get("desc", "")), "size": int(e.get("size", 0)), "url": url, "sha256": str(e.get("sha256")).to_lower(), "version": str(e.get("version", "1"))})
	return out

static func _registry() -> Dictionary:
	if not FileAccess.file_exists(REGISTRY):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGISTRY))
	return d if d is Dictionary else {}

static func _save_registry(reg: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(REGISTRY, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(reg))

static func installed_version(id: String) -> String:
	var reg := _registry()
	if reg.has(id) and FileAccess.file_exists(file_for(id)):
		return str(reg[id])
	return ""

## Called after the .part file finished downloading: checks the SHA-256, moves it into place and loads it.
static func finish_download(pack: Dictionary) -> bool:
	var part := file_for(pack.id) + ".part"
	if not FileAccess.file_exists(part) or FileAccess.get_sha256(part) != pack.sha256:
		return false
	if DirAccess.rename_absolute(part, file_for(pack.id)) != OK:
		return false
	var reg := _registry()
	reg[pack.id] = pack.version
	_save_registry(reg)
	return mount(pack.id)

static func remove(id: String) -> void:
	DirAccess.remove_absolute(file_for(id))
	var reg := _registry()
	reg.erase(id)
	_save_registry(reg)

## Mounts one pack (never replacing files the game already has) and adds its content.
static func mount(id: String) -> bool:
	if mounted.has(id):
		return true
	if not ProjectSettings.load_resource_pack(file_for(id), false):
		return false
	mounted[id] = true
	var path := "res://packs/%s/pack.json" % id
	if not FileAccess.file_exists(path):
		return true
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary:
		for m in data.get("maps", []):
			var map := map_from_json(m, id)
			if not map.is_empty():
				add_map(map)
	return true

static func load_installed() -> void:
	for id in _registry().keys():
		if FileAccess.file_exists(file_for(id)):
			mount(id)

static func add_map(map: Dictionary) -> void:
	for m in Data.MAPS:
		if m.name == map.name:
			return
	Data.MAPS.append(map)

static func _v2(a: Variant) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))

static func _col(s: Variant, fallback: Color) -> Color:
	return Color(str(s)) if s != null else fallback

## Turns a map written in pack.json into the same dictionary the built-in maps use. Returns {} when it is unusable.
static func map_from_json(j: Variant, pack_id := "") -> Dictionary:
	if not (j is Dictionary) or not j.has("size") or not j.has("solids") or not j.has("spawns"):
		return {}
	var size := _v2(j.size)
	if size.x < 800 or size.y < 600 or size.x > 8000 or size.y > 4000 or j.spawns.size() < 2:
		return {}
	var solids: Array = []
	for r in j.solids:
		solids.append(Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])))
	var spawns: Array = []
	for p in j.spawns:
		spawns.append(_v2(p))
	var grass: Array = []
	for p in j.get("grass", []):
		grass.append(_v2(p))
	var pickups: Array = []
	for pk in j.get("pickups", []):
		var kind: Variant = pk.get("kind", "health")
		if kind is String and Data.WEAPON_KEYS.has(kind):
			kind = Data.WEAPON_KEYS[kind]
		pickups.append({"pos": _v2(pk.pos), "kind": kind})
	var sky: Array = j.get("sky", ["#1b1030", "#6a3f9c"])
	var portals: Array = []
	for pt in j.get("portals", []):
		if pt is Dictionary and pt.has("pos"):
			portals.append({"pos": _v2(pt.pos), "color": _col(pt.get("color"), Color("#3fb6ff"))})
	if portals.size() != 2:
		portals = []
	return {
		"solo": bool(j.get("solo", false)), "portals": portals,
		"name": str(j.get("name", "PACK MAP")).to_upper(), "size": size, "grass": grass,
		"sky": [Color(str(sky[0])), Color(str(sky[1]))],
		"ridge": _col(j.get("ridge"), Color("#3a2a5c")), "rock": _col(j.get("rock"), Color("#4a3b6a")), "top": _col(j.get("top"), Color("#b79cff")),
		"solids": solids, "spawns": spawns, "pickups": pickups,
		"theme": clampi(int(j.get("theme", 4)), 0, 8), "pack": pack_id, "hidden": bool(j.get("hidden", false)), "bank": bool(j.get("bank", false)), "frost": bool(j.get("frost", false)), "cherry": bool(j.get("cherry", false)), "lab": bool(j.get("lab", false)), "brute": bool(j.get("brute", false)),
	}
