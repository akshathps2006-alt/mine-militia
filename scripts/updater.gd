extends RefCounted
## In-game update check, like Free Fire: when the game opens it asks GitHub for the newest
## release. If it is newer, a NEW VERSION pop-up offers an UPDATE button that downloads the APK.

const API := "https://api.github.com/repos/akshathps2006-alt/mine-militia/releases/latest"
const GOLD := Color("#ffd23f")

## "7.10" > "7.9": compares dot separated numbers, ignores a leading v.
static func is_newer(remote: String, local: String) -> bool:
	var a := remote.trim_prefix("v").split(".")
	var b := local.trim_prefix("v").split(".")
	for i in range(maxi(a.size(), b.size())):
		var x := int(a[i]) if i < a.size() else 0
		var y := int(b[i]) if i < b.size() else 0
		if x != y:
			return x > y
	return false

## Reads the GitHub "latest release" JSON. Returns {} when there is nothing newer.
static func parse(text: String, local: String) -> Dictionary:
	var data: Variant = JSON.parse_string(text)
	if not (data is Dictionary):
		return {}
	var tag := str(data.get("tag_name", ""))
	if tag == "" or not is_newer(tag, local):
		return {}
	var url := ""
	for a in data.get("assets", []):
		if a is Dictionary and str(a.get("name", "")).ends_with(".apk"):
			url = str(a.get("browser_download_url", ""))
	if url == "" or not url.begins_with("https://github.com/"):
		return {}
	return {"version": tag.trim_prefix("v"), "url": url, "notes": str(data.get("body", "")).strip_edges().left(500), "size": int(data.get("assets", [{}])[0].get("size", 0))}

static func check(app: Node, local: String) -> void:
	var req := HTTPRequest.new()
	req.timeout = 8.0
	app.add_child(req)
	req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray):
		req.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			return
		var info := parse(body.get_string_from_utf8(), local)
		if not info.is_empty() and not app.game.running:
			popup(app, info)
	)
	if req.request(API, PackedStringArray(["User-Agent: MineMilitia", "Accept: application/vnd.github+json"])) != OK:
		req.queue_free()

static func popup(app: Node, info: Dictionary) -> void:
	var veil := ColorRect.new()
	veil.color = Color(0, 0, 0, 0.72)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	app.ui.add_child(veil)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	panel.add_theme_stylebox_override("panel", app._style(Color("#0f1a2c"), GOLD))
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	app._label(col, "NEW VERSION AVAILABLE", 30, GOLD, false).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	app._label(col, "MINE MILITIA %s is ready (you have %s)" % [info.version, app.VERSION], 18, Color("#bfe6fb"), false).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if info.notes != "":
		var n: Label = app._label(col, info.notes, 14, Color("#dbe4f2"), false)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var status: Label = app._label(col, "", 15, Color("#74e3a3"), false)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	app._button(col, "UPDATE NOW", func():
		status.text = "Downloading the update... when it finishes, tap the download and choose INSTALL."
		OS.shell_open(info.url)
	, 64, GOLD)
	app._button(col, "LATER", func(): veil.queue_free(), 48, Color("#3a5172"))
