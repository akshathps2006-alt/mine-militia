extends RefCounted
## The mailbox: rewards, notifications and announcements, like Free Fire.
## Built-in mails ship with the game. Announcements can also be added without a new
## update by editing mail.json in the GitHub repo (fetched when the inbox opens).

const Data := preload("res://scripts/data.gd")
const GOLD := Color("#ffd23f")
const URL := "https://raw.githubusercontent.com/akshathps2006-alt/mine-militia/v4-rebuild/mail.json"
const MAX_REWARD := 500 # a remote mail can never give more than this

const BUILTIN := [
	{"id": "welcome", "kind": "REWARD", "title": "Welcome gift", "body": "Thanks for playing MINE MILITIA! Here are some coins to start your collection.", "coins": 100},
	{"id": "v73", "kind": "ANNOUNCEMENT", "title": "Update 7.3: GABA the freezing cat", "body": "New in the store: GABA (1000 coins) freezes everyone around her. Also new: Golden AK-47 and Jungle P90 gun crates, a cardboard box skin for Wu, a dance emote and this mailbox!", "coins": 0},
	{"id": "tip_store", "kind": "NOTIFICATION", "title": "Coins from every match", "body": "You earn 5 coins for every finished match and 15 for winning a Battle Royale. Spend them in the STORE.", "coins": 0},
	{"id": "gift_v73", "kind": "REWARD", "title": "Update gift", "body": "A little gift for updating to 7.3. Try a gun crate!", "coins": 50},
]

static func parse_remote(text: String) -> Array:
	var data: Variant = JSON.parse_string(text)
	var out: Array = []
	if data is Dictionary:
		data = data.get("mails", [])
	if data is Array:
		for m in data:
			if m is Dictionary and str(m.get("id", "")) != "" and str(m.get("title", "")) != "":
				out.append({"id": "r_" + str(m.id).left(40), "kind": str(m.get("kind", "ANNOUNCEMENT")).to_upper().left(14), "title": str(m.title).left(80), "body": str(m.get("body", "")).left(600), "coins": clampi(int(m.get("coins", 0)), 0, MAX_REWARD)})
	return out

static func all(app: Node) -> Array:
	var out: Array = BUILTIN.duplicate()
	var cached: Variant = app.profile.get("mail_cache", [])
	if cached is Array:
		for m in cached:
			if m is Dictionary and m.has("id") and not out.any(func(o): return o.id == m.id):
				out.append(m)
	return out

static func is_read(app: Node, id: String) -> bool:
	return app.profile.get("mail_read", []).has(id)

static func is_claimed(app: Node, id: String) -> bool:
	return app.profile.get("mail_claimed", []).has(id)

## Mails that are new, or have a reward waiting. This is the badge number.
static func unread(app: Node) -> int:
	var n := 0
	for m: Dictionary in all(app):
		if not is_read(app, m.id) or (int(m.coins) > 0 and not is_claimed(app, m.id)):
			n += 1
	return n

static func mark_read(app: Node, id: String) -> void:
	if not app.profile.mail_read.has(id):
		app.profile.mail_read.append(id)
		app._save_profile()

## Returns "" on success or the reason it failed.
static func claim(app: Node, id: String) -> String:
	for m: Dictionary in all(app):
		if m.id == id:
			if int(m.coins) <= 0:
				return "Nothing to claim."
			if is_claimed(app, id):
				return "Already claimed."
			app.profile.mail_claimed.append(id)
			if not app.profile.mail_read.has(id):
				app.profile.mail_read.append(id)
			app.profile.coins += int(m.coins)
			app._save_profile()
			return ""
	return "Mail not found."

## Downloads the announcement list. Silent if the player is offline.
static func fetch(app: Node, done: Callable) -> void:
	var req := HTTPRequest.new()
	req.timeout = 6.0
	app.add_child(req)
	req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray):
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			var list := parse_remote(body.get_string_from_utf8())
			app.profile.mail_cache = list
			app._save_profile()
			done.call()
		req.queue_free()
	)
	if req.request(URL) != OK:
		req.queue_free()

static func screen(app: Node, back: Callable, selected := 0, message := "", fetched := false) -> void:
	var root: VBoxContainer = app._new_screen("mail")
	app.back_action = back
	var top := app._row(root) as HBoxContainer
	app._label(top, "MAILBOX", 32, GOLD, false)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	app._button(top, "BACK", back, 46).size_flags_horizontal = Control.SIZE_SHRINK_END
	var list := all(app)
	selected = clampi(selected, 0, maxi(0, list.size() - 1))
	if not list.is_empty():
		mark_read(app, list[selected].id)
	var body := app._row(root) as HBoxContainer
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(360, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	scroll.add_child(col)
	for n in range(list.size()):
		var m: Dictionary = list[n]
		var pending: bool = int(m.coins) > 0 and not is_claimed(app, m.id)
		var tag := "  [GIFT]" if pending else ""
		var b: Button = app._button(col, "%s  %s%s" % ["•" if n != selected and not is_read(app, m.id) else " ", m.title, tag], screen.bind(app, back, n, "", fetched), 58, GOLD if n == selected else (Color("#4a6a8c") if is_read(app, m.id) else Color("#3fa7d6")))
		b.add_theme_font_size_override("font_size", 16)
		b.clip_text = true
	app._scroll_friendly(col)
	var side := PanelContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_stylebox_override("panel", app._style(Color("#0f1a2c"), Color("#2c456b")))
	body.add_child(side)
	var detail := VBoxContainer.new()
	detail.add_theme_constant_override("separation", 10)
	side.add_child(detail)
	if list.is_empty():
		app._label(detail, "No mail.", 18)
		return
	var sel: Dictionary = list[selected]
	app._label(detail, str(sel.kind), 14, Color("#8fb8e8"), false)
	app._label(detail, sel.title, 24, Color("#bfe6fb"), false).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var text: Label = app._label(detail, sel.body, 17, Color("#dbe4f2"), false)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if message != "":
		app._label(detail, message, 16, Color("#74e3a3"), false)
	if int(sel.coins) > 0:
		if is_claimed(app, sel.id):
			var d: Button = app._button(detail, "CLAIMED", func(): pass, 58, Color("#4cae6a"))
			d.disabled = true
		else:
			app._button(detail, "CLAIM  +%d coins" % int(sel.coins), func():
				var r := claim(app, sel.id)
				screen(app, back, selected, ("+%d COINS added!" % int(sel.coins)) if r == "" else r, fetched)
			, 62, GOLD)
	if not fetched:
		fetch(app, func():
			if app.screen_name == "mail":
				screen(app, back, selected, message, true)
		)
