extends Node
## Sound effects (synthesised at start-up) and the two music loops
## rendered by tools/make_music.py.

const RATE := 22050
const TRACKS := {"menu": preload("res://assets/music/menu.ogg"), "squad": preload("res://assets/music/squad.ogg"), "battle": preload("res://assets/music/battle.ogg")}

## The lobby track the player picked in the vault ("menu" or "squad").
var lobby_choice := "menu":
	set(value):
		lobby_choice = value if value in ["menu", "squad"] else "menu"
		_update_music()

var enabled := true
var story_stream: AudioStream # the story pack's own music, set once it is downloaded
var music_enabled := true:
	set(value):
		music_enabled = value
		_update_music()
var track := ""
var _music: AudioStreamPlayer
var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0

func _ready() -> void:
	_music = AudioStreamPlayer.new()
	_music.volume_db = -9.0
	add_child(_music)
	for i in range(12):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	# name: [seconds, start Hz, end Hz, noise mix, volume]
	var specs := {
		"shot0": [0.09, 520.0, 160.0, 0.45, 0.45], "shot1": [0.07, 340.0, 110.0, 0.6, 0.4],
		"shot2": [0.20, 190.0, 50.0, 0.85, 0.6], "shot3": [0.28, 900.0, 70.0, 0.5, 0.6],
		"shot4": [0.30, 130.0, 300.0, 0.7, 0.5], "boom": [0.55, 110.0, 30.0, 0.8, 0.8],
		"hit": [0.06, 240.0, 120.0, 0.3, 0.5], "pickup": [0.14, 520.0, 1040.0, 0.0, 0.35],
		"reload": [0.10, 160.0, 240.0, 0.5, 0.3], "power": [0.30, 260.0, 780.0, 0.1, 0.4],
		"die": [0.35, 300.0, 60.0, 0.35, 0.5], "wave": [0.45, 440.0, 660.0, 0.0, 0.4],
		"shot5": [0.34, 1100.0, 55.0, 0.55, 0.65], "flame": [0.09, 210.0, 130.0, 0.95, 0.22], "laser": [0.09, 1500.0, 700.0, 0.08, 0.2],
		"shot8": [0.22, 1800.0, 260.0, 0.35, 0.45], "shot9": [0.05, 300.0, 120.0, 0.7, 0.3], "shot10": [0.19, 210.0, 55.0, 0.85, 0.55], "shot11": [0.05, 420.0, 150.0, 0.6, 0.3], "shot12": [0.06, 360.0, 120.0, 0.6, 0.35], "shot13": [0.24, 260.0, 60.0, 0.6, 0.65],
		"web": [0.26, 900.0, 280.0, 0.6, 0.4], "trap": [0.14, 640.0, 1200.0, 0.0, 0.4], "ice": [0.16, 1300.0, 500.0, 0.5, 0.4],
		"swing": [0.11, 90.0, 260.0, 0.9, 0.3], "punch": [0.13, 150.0, 45.0, 0.45, 0.8],
	}
	for key in specs:
		_streams[key] = _make(specs[key])
	# the three real-gun sounds: crack + body thump + room echo, each with its own character
	# [length, crack Hz (noise brightness), body start Hz, body end Hz, body length, ring Hz, ring amount, echo delay, echo level, volume]
	# reload sounds: each gun family has its own sequence of clicks
	# events: [time, tone Hz, decay speed, noise amount, volume]
	_streams["reload_pistol"] = _make_clicks(0.55, [[0.0, 900.0, 90.0, 0.6, 0.8], [0.22, 1400.0, 110.0, 0.4, 0.9], [0.4, 600.0, 120.0, 0.7, 0.7]])
	# kill sound: a bright two note "ding-ding", like the Free Fire elimination chime
	_streams["kill"] = _make_clicks(0.5, [[0.0, 1320.0, 3.0, 0.0, 1.0], [0.0, 2640.0, 4.0, 0.0, 0.35], [0.11, 1760.0, 3.0, 0.0, 1.0], [0.11, 3520.0, 4.0, 0.0, 0.35]])
	_streams["reload_rifle"] = _make_clicks(0.9, [[0.0, 520.0, 60.0, 0.7, 0.8], [0.4, 760.0, 70.0, 0.5, 0.9], [0.7, 380.0, 50.0, 0.8, 1.0]])
	_streams["reload_ak"] = _make_clicks(1.0, [[0.0, 300.0, 45.0, 0.8, 0.9], [0.35, 700.0, 60.0, 0.4, 0.9], [0.62, 420.0, 40.0, 0.9, 1.0], [0.85, 260.0, 40.0, 0.7, 0.8]])
	_streams["reload_mp40"] = _make_clicks(0.85, [[0.0, 1100.0, 80.0, 0.5, 0.8], [0.3, 500.0, 50.0, 0.7, 0.9], [0.6, 1500.0, 100.0, 0.3, 1.0]])
	_streams["reload_pump"] = _make_clicks(1.0, [[0.0, 240.0, 35.0, 0.9, 0.7], [0.3, 240.0, 35.0, 0.9, 0.7], [0.6, 180.0, 30.0, 0.9, 1.0], [0.8, 420.0, 45.0, 0.8, 1.0]])
	_streams["reload_bolt"] = _make_clicks(1.1, [[0.0, 700.0, 70.0, 0.5, 0.7], [0.35, 300.0, 40.0, 0.8, 1.0], [0.65, 900.0, 80.0, 0.4, 0.8], [0.9, 260.0, 40.0, 0.8, 1.0]])
	_streams["reload_heavy"] = _make_clicks(1.2, [[0.0, 150.0, 20.0, 0.9, 0.8], [0.3, 200.0, 25.0, 0.9, 0.8], [0.6, 150.0, 20.0, 0.9, 0.8], [0.95, 330.0, 30.0, 0.7, 1.0]])
	_streams["shot14"] = _make_gun([0.42, 0.9, 150.0, 48.0, 0.10, 0.0, 0.0, 0.11, 0.38, 0.85]) # AK-47: deep, heavy bark with a tail
	_streams["shot15"] = _make_gun([0.20, 1.0, 420.0, 170.0, 0.035, 0.0, 0.0, 0.05, 0.22, 0.5]) # P90: light, sharp, very quick "pap"
	_streams["shot17"] = _make_gun([0.34, 0.8, 200.0, 55.0, 0.14, 0.0, 0.0, 0.1, 0.4, 0.9]) # M1887: a deep double-barrel boom
	_streams["shot16"] = _make_gun([0.30, 0.7, 230.0, 85.0, 0.07, 2300.0, 0.35, 0.08, 0.3, 0.65]) # MP40: mid clatter with a metallic ring

func _make(s: Array) -> AudioStreamWAV:
	var count := int(float(s[0]) * RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	var noise := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		phase += lerpf(float(s[1]), float(s[2]), t) / RATE
		noise = lerpf(noise, randf_range(-1.0, 1.0), 0.55)
		var tone := 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
		var v := lerpf(tone * 0.6, noise, float(s[3])) * pow(1.0 - t, 2.0) * float(s[4])
		bytes.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	return wav

## A row of mechanical clicks and clacks: [time, tone Hz, decay speed, noise amount, volume] each.
func _make_clicks(length: float, events: Array) -> AudioStreamWAV:
	var count := int(length * RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var t := float(i) / RATE
		var v := 0.0
		for e: Array in events:
			var dt: float = t - float(e[0])
			if dt >= 0.0 and dt < 0.2:
				var env: float = exp(-dt * float(e[2]) * 1.5)
				v += (sin(dt * float(e[1]) * TAU) * (1.0 - float(e[3])) + randf_range(-1.0, 1.0) * float(e[3])) * env * float(e[4])
		bytes.encode_s16(i * 2, int(clampf(v * 0.5, -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	return wav

func _make_gun(s: Array) -> AudioStreamWAV:
	var count := int(float(s[0]) * RATE)
	var dry := PackedFloat32Array()
	dry.resize(count)
	var noise := 0.0
	var bp := 0.0
	var ring_phase := 0.0
	for i in range(count):
		var t := float(i) / RATE
		noise = lerpf(noise, randf_range(-1.0, 1.0), float(s[1]) * 0.8 + 0.15)
		var crack: float = noise * exp(-t * 260.0) * 1.2
		var body_t: float = clampf(t / float(s[4]), 0.0, 1.0)
		bp += lerpf(float(s[2]), float(s[3]), body_t) / RATE
		var body: float = sin(bp * TAU) * exp(-t * (6.0 / float(s[4]))) * 0.9
		ring_phase += float(s[5]) / RATE
		var ring: float = sin(ring_phase * TAU) * exp(-t * 55.0) * float(s[6])
		var hiss: float = randf_range(-1.0, 1.0) * exp(-t * 22.0) * 0.18
		dry[i] = crack + body + ring + hiss
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var delay := int(float(s[7]) * RATE)
	for i in range(count):
		var v: float = dry[i]
		if i >= delay:
			v += dry[i - delay] * float(s[8])
		if i >= delay * 2:
			v += dry[i - delay * 2] * float(s[8]) * 0.5
		v = tanh(v * 1.6) * float(s[9]) # soft clip = that crunchy gunshot punch
		bytes.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	return wav

func play_music(name: String) -> void:
	if name != track:
		track = name
		_update_music()

func _update_music() -> void:
	if _music == null:
		return
	if track == "story" and story_stream != null and music_enabled:
		if _music.stream != story_stream or not _music.playing:
			_music.stream = story_stream
			_music.play()
		return
	if not music_enabled or not TRACKS.has(track):
		_music.stop()
		return
	var stream: AudioStreamOggVorbis = TRACKS[lobby_choice if track == "menu" else track]
	stream.loop = true
	if _music.stream != stream or not _music.playing:
		_music.stream = stream
		_music.play()

func play(key: String, volume := 1.0) -> void:
	if not enabled or volume <= 0.03 or not _streams.has(key):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[key]
	p.volume_db = linear_to_db(clampf(volume, 0.0, 1.0))
	p.pitch_scale = randf_range(0.94, 1.06)
	p.play()
