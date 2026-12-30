extends SceneTree
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	var U = load("res://scripts/updater.gd")
	check(U.is_newer("v7.10", "7.9"), "7.10 newer than 7.9")
	check(not U.is_newer("v7.4", "7.4"), "same version not newer")
	check(not U.is_newer("7.3", "7.4"), "older not newer")
	check(U.is_newer("8.0", "7.99"), "8.0 newer")
	var j := '{"tag_name":"v7.5","body":"New stuff","assets":[{"name":"MINE_MILITIA-7.5-release.apk","size":1234,"browser_download_url":"https://github.com/akshathps2006-alt/mine-militia/releases/download/v7.5/MINE_MILITIA-7.5-release.apk"}]}'
	var r: Dictionary = U.parse(j, "7.4")
	check(r.get("version", "") == "7.5" and r.url.ends_with(".apk") and r.notes == "New stuff", "parse newer release")
	var dbg: Dictionary = U.parse(j.replace("-release.apk", "-debug.apk"), "7.4")
	check(dbg.is_empty(), "a debug APK is never offered")
	check(U.parse(j, "7.5").is_empty(), "no update when current")
	check(U.parse('{"tag_name":"v9.0","assets":[{"name":"x.apk","browser_download_url":"https://evil.example/x.apk"}]}', "7.4").is_empty(), "rejects non-GitHub link")
	check(U.parse("garbage", "7.4").is_empty(), "bad json ignored")
	# The version shown in game must always match the project version, or the update pop-up misfires.
	var main_src := FileAccess.get_file_as_string("res://scripts/main.gd")
	var rx := RegEx.create_from_string('const VERSION := "([0-9.]+)"')
	var m := rx.search(main_src)
	check(m != null and m.get_string(1) == str(ProjectSettings.get_setting("application/config/version")), "main.gd VERSION matches project version")
	var pre := FileAccess.get_file_as_string("res://export_presets.cfg")
	check(pre.contains('version/name="%s"' % ProjectSettings.get_setting("application/config/version")), "export preset version matches")
	var d = U.Dl.new()
	d.start("https://bad.invalid/x.apk", "user://t.apk", 10)
	var n := 0
	while d.poll() and n < 400:
		OS.delay_msec(10)
		n += 1
	check(d.error != "" and not d.done, "downloader reports an error instead of hanging")
	print("failures: ", failures)
	quit(failures)
