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
	var size := 0
	for a in data.get("assets", []):
		# Only the signed RELEASE build is ever offered, never a debug build.
		var nm := str(a.get("name", "")).to_lower() if a is Dictionary else ""
		if nm.ends_with(".apk") and nm.contains("release") and not nm.contains("debug"):
			url = str(a.get("browser_download_url", ""))
			size = int(a.get("size", 0))
	if url == "" or not url.begins_with("https://github.com/"):
		return {}
	return {"version": tag.trim_prefix("v"), "url": url, "notes": str(data.get("body", "")).strip_edges().left(500), "size": size}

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

static func apk_path() -> String:
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	return OS.get_user_data_dir().path_join("update.apk")

## Installs the downloaded APK from inside the game (Android only, through a tiny Java helper).
## Returns "OK", "NEED_PERMISSION", or an error text.
static func install_apk(path: String) -> String:
	if OS.get_name() != "Android":
		return "UNSUPPORTED desktop"
	# 1) the MineInstaller plugin that is built into the Android APK
	if Engine.has_singleton("MineInstaller"):
		return str(Engine.get_singleton("MineInstaller").install(path))
	# 2) the same helper called through JavaClassWrapper
	var why := "no plugin"
	if Engine.has_singleton("AndroidRuntime"):
		var activity: Object = Engine.get_singleton("AndroidRuntime").getActivity()
		var cls: Object = JavaClassWrapper.wrap("com.godot.game.Installer")
		if cls != null and activity != null:
			return str(cls.install(activity, path))
		why += ", wrap=%s activity=%s" % [cls != null, activity != null]
	else:
		why += ", no AndroidRuntime"
	return "UNSUPPORTED " + why

static func popup(app: Node, info: Dictionary) -> void:
	var veil := ColorRect.new()
	veil.color = Color(0, 0, 0, 0.78)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	app.ui.add_child(veil)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 0)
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
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 28)
	bar.max_value = 100.0
	bar.visible = false
	col.add_child(bar)
	var status: Label = app._label(col, "", 15, Color("#74e3a3"), false)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var btn_row := VBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	col.add_child(btn_row)
	var state := {"req": null, "t0": 0.0}
	var timer := Timer.new()
	timer.wait_time = 0.25
	veil.add_child(timer)
	var fn := {}
	var finish := func():
		timer.stop()
		bar.value = 100.0
		var f := FileAccess.open(apk_path(), FileAccess.READ)
		var got: int = f.get_length() if f != null else 0
		if int(info.size) > 0 and got != int(info.size):
			status.text = "The download is incomplete. Check your internet and try again."
			DirAccess.remove_absolute(apk_path())
			fn.bb.call(false)
			return
		status.text = "Download complete. Installing..."
		_install(app, info, status, btn_row, veil)
	timer.timeout.connect(func():
		var r: HTTPRequest = state.req
		if r == null:
			return
		var done := r.get_downloaded_bytes()
		var total := int(info.size) if int(info.size) > 0 else r.get_body_size()
		if total > 0:
			bar.value = 100.0 * float(done) / float(total)
		var secs := maxf(0.1, Time.get_ticks_msec() / 1000.0 - float(state.t0))
		status.text = "Downloading update...  %.1f / %.1f MB   %.1f MB/s   %d%%" % [done / 1048576.0, total / 1048576.0, done / 1048576.0 / secs, int(bar.value)]
	)
	var start_download := func():
		bar.visible = true
		bar.value = 0.0
		status.text = "Starting download..."
		fn.bb.call(true)
		var r := HTTPRequest.new()
		r.download_file = apk_path()
		r.use_threads = true
		r.timeout = 0.0
		veil.add_child(r)
		state.req = r
		state.t0 = Time.get_ticks_msec() / 1000.0
		r.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray):
			if result != HTTPRequest.RESULT_SUCCESS or code != 200:
				timer.stop()
				status.text = "Download failed (check your internet). Tap UPDATE NOW to retry."
				DirAccess.remove_absolute(apk_path())
				fn.bb.call(false)
				return
			finish.call()
		)
		timer.start()
		if r.request(info.url, PackedStringArray(["User-Agent: MineMilitia"])) != OK:
			status.text = "Could not start the download."
			fn.bb.call(false)
	fn.bb = func(downloading: bool):
		for c in btn_row.get_children():
			c.queue_free()
		if downloading:
			app._button(btn_row, "CANCEL", func():
				var r: HTTPRequest = state.req
				if r != null:
					r.cancel_request()
					r.queue_free()
				state.req = null
				timer.stop()
				DirAccess.remove_absolute(apk_path())
				bar.visible = false
				status.text = ""
				fn.bb.call(false)
			, 48, Color("#3a5172"))
		else:
			app._button(btn_row, "UPDATE NOW", start_download, 64, GOLD)
			app._button(btn_row, "LATER", func(): veil.queue_free(), 48, Color("#3a5172"))
	fn.bb.call(false)

static func _install(app: Node, info: Dictionary, status: Label, holder: Node, veil: Node) -> void:
	var r := install_apk(apk_path())
	if r == "OK":
		status.text = "Tap INSTALL in the Android window. The game will restart with the new version."
	elif r == "NEED_PERMISSION":
		status.text = "Android needs your permission once: turn ON 'Allow from this source' for MINE MILITIA, press back to return to the game, then tap INSTALL."
	elif r.begins_with("UNSUPPORTED"):
		status.text = "The installer could not start (%s). Opening the download page instead..." % r
		OS.shell_open(info.url)
		return
	else:
		status.text = "Install problem: %s" % r
	# Lets the player retry the install step without downloading again.
	for c in holder.get_children():
		c.queue_free()
	app._button(holder, "INSTALL", func(): _install(app, info, status, holder, veil), 64, GOLD)
	app._button(holder, "LATER", func(): veil.queue_free(), 48, Color("#3a5172"))
