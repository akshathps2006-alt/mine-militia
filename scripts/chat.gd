extends RefCounted
## LAN chat: text cleaning, the message log and the little input bar used in the room and in matches.

const MAX_LEN := 120
const KEEP := 40
const SHOW_SECONDS := 9.0

## Makes a message safe to show: one line, no control characters, at most MAX_LEN letters.
static func clean(text: Variant) -> String:
	if typeof(text) != TYPE_STRING:
		return ""
	var out := ""
	for ch in String(text):
		var code := ch.unicode_at(0)
		if code >= 32 and code != 127:
			out += ch
	return out.strip_edges().substr(0, MAX_LEN)

static func add(log: Array, name: String, team: int, text: String) -> void:
	log.append({"name": name.substr(0, 24), "team": clampi(team, 0, 1), "text": text, "at": Time.get_ticks_msec()})
	while log.size() > KEEP:
		log.remove_at(0)

## The newest messages that are still fresh enough to float over the match.
static func recent(log: Array, count := 4) -> Array:
	var now := Time.get_ticks_msec()
	var out: Array = []
	for i in range(log.size() - 1, -1, -1):
		if float(now - int(log[i].at)) / 1000.0 > SHOW_SECONDS or out.size() >= count:
			break
		out.push_front(log[i])
	return out

static func line(entry: Dictionary) -> String:
	return "[%s] %s: %s" % [["BLUE", "RED"][int(entry.team)], entry.name, entry.text]

## The input bar: a text box, SEND and CLOSE. send(text) is called with the typed message.
class Bar extends PanelContainer:
	var edit: LineEdit
	signal closed
	signal sent(text: String)

	func _init() -> void:
		var box := HBoxContainer.new()
		add_child(box)
		edit = LineEdit.new()
		edit.placeholder_text = "Type a message..."
		edit.max_length = 120
		edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		edit.custom_minimum_size = Vector2(0, 46)
		edit.text_submitted.connect(func(t: String): _send(t))
		box.add_child(edit)
		var ok := Button.new()
		ok.text = "SEND"
		ok.custom_minimum_size = Vector2(110, 46)
		ok.focus_mode = Control.FOCUS_NONE
		ok.pressed.connect(func(): _send(edit.text))
		box.add_child(ok)
		var x := Button.new()
		x.text = "X"
		x.custom_minimum_size = Vector2(56, 46)
		x.focus_mode = Control.FOCUS_NONE
		x.pressed.connect(func(): closed.emit())
		box.add_child(x)

	func _send(t: String) -> void:
		if t.strip_edges() != "":
			sent.emit(t)
		edit.text = ""

	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			closed.emit()
