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
	var state := {"req": null, "t0": 0.0, "failed": false}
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
			state.failed = true
			fn.bb.call(false)
			return
		status.text = "Download complete. Installing..."
		_install(app, info, status, btn_row, veil)
	timer.timeout.connect(func():
		var d = state.req
		if d == null:
			return
		for i in range(3):
			d.poll()
		if d.error != "":
			timer.stop()
			d.cancel()
			status.text = "Download failed: %s Tap UPDATE NOW to retry, or use the browser." % d.error
			DirAccess.remove_absolute(apk_path())
			state.failed = true
			fn.bb.call(false)
			return
		if d.done:
			finish.call()
			return
		var total: int = int(info.size) if int(info.size) > 0 else d.total
		if total > 0:
			bar.value = 100.0 * float(d.bytes) / float(total)
		var secs := maxf(0.1, Time.get_ticks_msec() / 1000.0 - float(state.t0))
		status.text = "Downloading update...  %.1f / %.1f MB   %.1f MB/s   %d%%" % [d.bytes / 1048576.0, total / 1048576.0, d.bytes / 1048576.0 / secs, int(bar.value)]
		if d.bytes == 0:
			status.text = "Connecting to the download server... %ds (%s)" % [int(secs), d.stage]
			if secs > 12.0 and not state.failed:
				state.failed = true
				fn.bb.call(true) # adds the browser button while it keeps trying
	)
	var start_download := func():
		bar.visible = true
		bar.value = 0.0
		status.text = "Starting download..."
		fn.bb.call(true)
		var d: RefCounted = JDl.new() if JDl.available() else Dl.new()
		state.req = d
		state.t0 = Time.get_ticks_msec() / 1000.0
		d.start(str(info.url), apk_path(), int(info.size))
		timer.wait_time = 0.05
		timer.start()
	fn.bb = func(downloading: bool):
		for c in btn_row.get_children():
			c.queue_free()
		if downloading:
			if state.failed:
				app._button(btn_row, "DOWNLOAD IN BROWSER", func(): OS.shell_open(str(info.url)), 56, Color("#4cae6a"))
			app._button(btn_row, "CANCEL", func():
				var r = state.req
				if r != null:
					r.cancel()
				state.req = null
				timer.stop()
				DirAccess.remove_absolute(apk_path())
				bar.visible = false
				status.text = ""
				fn.bb.call(false)
			, 48, Color("#3a5172"))
		else:
			app._button(btn_row, "UPDATE NOW", start_download, 64, GOLD)
			if state.failed:
				app._button(btn_row, "DOWNLOAD IN BROWSER", func(): OS.shell_open(str(info.url)), 56, Color("#4cae6a"))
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


## A plain HTTPClient downloader polled from the main thread. It follows redirects (GitHub sends the APK
## from a CDN), writes straight to a file, and reports a readable error instead of hanging at 0%.
class Dl extends RefCounted:
	var url := ""
	var path := ""
	var bytes := 0
	var total := 0
	var done := false
	var error := ""
	var _client := HTTPClient.new()
	var _file: FileAccess
	var _requested := false
	var _reading := false
	var _redirects := 0
	var _last_move := 0
	var _started := 0
	var stage := "starting"

	func start(u: String, p: String, expected: int) -> void:
		path = p
		total = expected
		_file = FileAccess.open(p, FileAccess.WRITE)
		if _file == null:
			error = "Cannot write the update file (storage full?)."
			return
		_started = Time.get_ticks_msec()
		_last_move = _started
		_open(u)

	func _open(u: String) -> void:
		url = u
		_client.close()
		_requested = false
		_reading = false
		var tls := u.begins_with("https://")
		var rest := u.substr(8 if tls else 7)
		var slash := rest.find("/")
		var host := rest.substr(0, slash) if slash >= 0 else rest
		_path_part = rest.substr(slash) if slash >= 0 else "/"
		var err := _client.connect_to_host(("https://" if tls else "http://") + host, 443 if tls else 80)
		if err != OK:
			error = "Could not connect (error %d)." % err

	var _path_part := "/"

	## Call often. Returns true while still working.
	func poll() -> bool:
		if done or error != "":
			return false
		_client.poll()
		var st := _client.get_status()
		stage = _name(st)
		match st:
			HTTPClient.STATUS_CONNECTED:
				if _reading:
					_finish()
					return false
				if _requested and not _reading and _client.has_response():
					# a reply with no body (an empty redirect) never reaches the BODY state
					var code0 := _client.get_response_code()
					if code0 >= 300 and code0 < 400:
						var loc0 := ""
						var h0 := _client.get_response_headers_as_dictionary()
						for k0 in h0:
							if str(k0).to_lower() == "location":
								loc0 = str(h0[k0])
						_redirects += 1
						if loc0 == "" or _redirects > 6:
							error = "Download link redirected too many times."
							return false
						_open(loc0)
						return true
					error = "The download server answered %d." % code0
					return false
				if not _requested:
					_requested = true
					var err := _client.request(HTTPClient.METHOD_GET, _path_part, PackedStringArray(["User-Agent: MineMilitia", "Accept: */*", "Accept-Encoding: identity"]))
					if err != OK:
						error = "Request failed (error %d)." % err
			HTTPClient.STATUS_BODY:
				if not _reading:
					_reading = true
					var code := _client.get_response_code()
					if code >= 300 and code < 400:
						var loc := ""
						var h := _client.get_response_headers_as_dictionary()
						for k in h:
							if str(k).to_lower() == "location":
								loc = str(h[k])
						_redirects += 1
						if loc == "" or _redirects > 6:
							error = "Download link redirected too many times."
							return false
						# drain, then follow
						_open(loc)
						return true
					if code != 200:
						error = "The download server answered %d." % code
						return false
					var cl := _client.get_response_body_length()
					if cl > 0:
						total = cl
				for i in range(40):
					if _client.get_status() != HTTPClient.STATUS_BODY:
						break
					var chunk := _client.read_response_body_chunk()
					if chunk.size() == 0:
						break
					_file.store_buffer(chunk)
					bytes += chunk.size()
					_last_move = Time.get_ticks_msec()
			HTTPClient.STATUS_CANT_RESOLVE, HTTPClient.STATUS_CANT_CONNECT, HTTPClient.STATUS_CONNECTION_ERROR, HTTPClient.STATUS_TLS_HANDSHAKE_ERROR:
				error = "Could not reach the download server (%s)." % _name(st)
			HTTPClient.STATUS_DISCONNECTED:
				if _reading and (total <= 0 or bytes >= total):
					_finish()
					return false
				if _reading:
					error = "The connection dropped at %d%%." % int(100.0 * bytes / maxf(1.0, total))
		if error == "" and Time.get_ticks_msec() - _last_move > 25000:
			error = "No data for 25 seconds (%s)." % _name(st)
		return error == ""

	func _finish() -> void:
		if _file != null:
			_file.close()
			_file = null
		done = true

	func cancel() -> void:
		_client.close()
		if _file != null:
			_file.close()
			_file = null

	func _name(st: int) -> String:
		return ["disconnected", "resolving", "cannot resolve", "connecting", "cannot connect", "connected", "requesting", "downloading", "connection error", "TLS error"][clampi(st, 0, 9)]


## The Android download: Java's own network stack in a background thread (the MineInstaller plugin).
class JDl extends RefCounted:
	var bytes := 0
	var total := 0
	var done := false
	var error := ""
	var stage := "starting"
	var _last_bytes := -1
	var _last_move := 0

	static func available() -> bool:
		return OS.get_name() == "Android" and Engine.has_singleton("MineInstaller") and Engine.get_singleton("MineInstaller").has_method("downloadStart")

	func start(u: String, p: String, expected: int) -> void:
		total = expected
		_last_move = Time.get_ticks_msec()
		Engine.get_singleton("MineInstaller").downloadStart(u, p)

	func poll() -> bool:
		if done or error != "":
			return false
		var parts := str(Engine.get_singleton("MineInstaller").downloadInfo()).split("|", true, 3)
		if parts.size() < 4:
			return true
		bytes = int(parts[1])
		if int(parts[2]) > 0:
			total = int(parts[2])
		stage = "downloading" if bytes > 0 else "connecting"
		match parts[0]:
			"done":
				done = true
				return false
			"error":
				error = parts[3] if parts[3] != "" else "Download error."
				return false
		if bytes != _last_bytes:
			_last_bytes = bytes
			_last_move = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - _last_move > 40000:
			error = "No data for 40 seconds."
			return false
		return true

	func cancel() -> void:
		if Engine.has_singleton("MineInstaller"):
			Engine.get_singleton("MineInstaller").downloadCancel()
