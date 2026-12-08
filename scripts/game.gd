extends Node2D
## Match simulation, rendering and in-match networking.
## Authority model: the host (or the offline player) owns health, damage, scores,
## pickups, waves and bots. Each human peer simulates its own movement.

signal quit_requested
signal match_ended(result: Dictionary)

const Data := preload("res://scripts/data.gd")
const Art := preload("res://scripts/art.gd")
const Scenery := preload("res://scripts/scenery.gd")

const HALF := Vector2(13, 28)
const GRAVITY := 1300.0
const MOVE_SPEED := 340.0
const JET_ACCEL := 2500.0
const JET_MAX := 430.0
const BLAST_RADIUS := 160.0

class Soldier:
	var id := 0
	var name := ""
	var team := 0
	var hero := 0
	var helmet := 0
	var bot := false
	var boss := false
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var aim := Vector2.RIGHT
	var hp := 100.0
	var max_hp := 100.0
	var fuel := 100.0
	var alive := true
	var grounded := false
	var jetting := false
	var slots: Array[int] = [1, 0]
	var slot := 0
	var mags: Array[int] = [12, 30, 6, 5, 2]
	var grenades := 3
	var fire_cd := 0.0
	var reload := 0.0
	var power_cd := 0.0
	var boost := 0.0
	var shield := 0.0
	var protect := 0.0
	var respawn := 0.0
	var hurt := 0.0
	var since_hit := 99.0
	var kills := 0
	var deaths := 0
	var life := 0
	# bot brain
	var think := 0.0
	var target := 0
	var seen := 0.0
	var wander := Vector2.ZERO
	var next_point := Vector2.ZERO
	var refuel := false
	var net_pos := Vector2.ZERO
	var gun_cd := 0.0 # host-side fire-rate check for remote players

	func weapon() -> int:
		return slots[slot]

var running := false
var paused := false
var over := false
var mode := 0
var map_index := 0
var difficulty := 1
var time_left := 240.0
var kill_limit := 25
var soldiers := {}
var my_id := 1
var online := false
var bullets: Array[Dictionary] = []
var grenades: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var fx: Array[Dictionary] = []
var feed: Array[Dictionary] = []
var banner := ""
var banner_time := 0.0
var team_score := [0, 0]
var wave := 0
var wave_to_spawn := 0
var wave_timer := 0.0
var enemies_left := 0
var lives := 3
var clock := 0.0
var shake := 0.0
var _send_timer := 0.0
var _next_bot_id := -1
var _nav := AStarGrid2D.new()
const CELL := 40.0

var sfx: Node
var hud: Control
var camera: Camera2D
var scenery: Node2D
var decals: Node2D
var actors: Node2D
var glow: Node2D
var scorches: Array[Dictionary] = []

func _ready() -> void:
	scenery = Scenery.new()
	decals = Node2D.new()
	actors = Node2D.new()
	glow = Node2D.new() # additive layer for light
	camera = Camera2D.new()
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = additive
	for n in [scenery, decals, actors, glow, camera]:
		add_child(n)
	for n in [decals, actors, glow]:
		n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	decals.draw.connect(_draw_decals)
	actors.draw.connect(_draw_actors)
	glow.draw.connect(_draw_glow)
	visible = false

func is_authority() -> bool:
	return not online or multiplayer.is_server()

func me() -> Soldier:
	return soldiers.get(my_id)

# ---------------------------------------------------------------- setup

## cfg: {mode, map, difficulty, online, my_id, roster:[{id,name,team,hero,helmet,bot}]}
func start(cfg: Dictionary) -> void:
	mode = cfg.mode
	map_index = cfg.map
	difficulty = cfg.difficulty
	online = cfg.online
	my_id = cfg.my_id
	soldiers.clear()
	bullets.clear()
	grenades.clear()
	fx.clear()
	feed.clear()
	pickups.clear()
	scorches.clear()
	team_score = [0, 0]
	time_left = 240.0
	wave = 0
	wave_to_spawn = 0
	wave_timer = 2.5
	enemies_left = 0
	lives = 3
	over = false
	paused = false
	_next_bot_id = -1
	for p in Data.MAPS[map_index].pickups:
		pickups.append({"pos": p.pos, "kind": p.kind, "timer": 0.0})
	var index := 0
	for entry in cfg.roster:
		var s := _add_soldier(entry)
		s.pos = Data.MAPS[map_index].spawns[index % Data.MAPS[map_index].spawns.size()]
		s.net_pos = s.pos
		s.protect = 1.5
		index += 1
	if cfg.roster.size() > 0:
		_next_bot_id = mini(-1, int(cfg.roster.map(func(e): return e.id).min()) - 1)
	_build_nav()
	running = true
	visible = true
	camera.enabled = true
	camera.make_current()
	camera.position = me().pos
	camera.zoom = Vector2.ONE * 0.9
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(Data.WORLD.x)
	camera.limit_bottom = int(Data.WORLD.y)
	camera.reset_smoothing()
	scenery.build(map_index, camera)
	decals.queue_redraw()
	_say("SURVIVE" if mode == Data.SURVIVAL else Data.MODE_NAMES[mode] + "  •  FIRST TO %d" % kill_limit, 2.5)

func stop() -> void:
	running = false
	visible = false
	camera.enabled = false
	soldiers.clear()

func _add_soldier(entry: Dictionary) -> Soldier:
	var s := Soldier.new()
	s.id = entry.id
	s.name = entry.name
	s.team = entry.get("team", 0)
	s.hero = entry.get("hero", 0)
	s.helmet = entry.get("helmet", 0)
	s.bot = entry.get("bot", false)
	soldiers[s.id] = s
	return s

func remove_peer(id: int) -> void:
	if soldiers.has(id) and is_authority():
		_send_all("net_remove", [id])
		net_remove(id)

@rpc("authority", "call_remote", "reliable")
func net_remove(id: int) -> void:
	if soldiers.has(id):
		_feed_line(soldiers[id].name + " left")
		soldiers.erase(id)

# ---------------------------------------------------------------- loop

func _process(delta: float) -> void:
	if not running:
		return
	delta = minf(delta, 0.05)
	# Pausing only freezes offline games.
	if paused and not online:
		return
	clock += delta
	shake = maxf(0.0, shake - delta * 30.0)
	banner_time = maxf(0.0, banner_time - delta)
	for i in range(feed.size() - 1, -1, -1):
		feed[i].time -= delta
		if feed[i].time <= 0.0:
			feed.remove_at(i)
	for s: Soldier in soldiers.values():
		_tick_timers(s, delta)
		if s.id == my_id:
			if s.alive and not over:
				_control_player(s, delta)
		elif s.bot and is_authority():
			if s.alive and not over:
				_control_bot(s, delta)
		else:
			s.pos = s.pos.lerp(s.net_pos, minf(1.0, delta * 18.0))
	_update_bullets(delta)
	_update_grenades(delta)
	_update_fx(delta)
	if is_authority() and not over:
		_update_rules(delta)
	if online:
		_sync(delta)
	_update_camera(delta)
	actors.queue_redraw()
	glow.queue_redraw()

func _tick_timers(s: Soldier, delta: float) -> void:
	s.fire_cd = maxf(0.0, s.fire_cd - delta)
	s.gun_cd = maxf(0.0, s.gun_cd - delta)
	s.power_cd = maxf(0.0, s.power_cd - delta)
	s.boost = maxf(0.0, s.boost - delta)
	s.shield = maxf(0.0, s.shield - delta)
	s.protect = maxf(0.0, s.protect - delta)
	s.hurt = maxf(0.0, s.hurt - delta)
	s.since_hit += delta
	if s.reload > 0.0:
		s.reload = maxf(0.0, s.reload - delta)
		if s.reload == 0.0:
			s.mags[s.weapon()] = Data.WEAPONS[s.weapon()].mag
			if online and not multiplayer.is_server() and s.id == my_id:
				net_reload.rpc_id(1, s.weapon())
	# Slow regeneration after five quiet seconds (not for enemies in survival).
	if is_authority() and s.alive and s.since_hit > 5.0 and not (mode == Data.SURVIVAL and s.bot):
		s.hp = minf(s.max_hp, s.hp + 7.0 * delta)

func _control_player(s: Soldier, delta: float) -> void:
	var inp: Dictionary = hud.read_input(get_global_mouse_position() - (s.pos + Vector2(0, -6)))
	if inp.aim != Vector2.ZERO:
		s.aim = inp.aim.normalized()
	elif absf(inp.move) > 0.15:
		s.aim = Vector2(signf(inp.move), 0)
	_move(s, inp.move, inp.jet, delta)
	if inp.fire:
		try_fire(s)

func _move(s: Soldier, move: float, jet: bool, delta: float) -> void:
	var speed := MOVE_SPEED * (1.45 if s.boost > 0.0 else 1.0) * (0.75 if s.bot else 1.0)
	s.vel.x = move_toward(s.vel.x, move * speed, 3200.0 * delta)
	s.vel.y += GRAVITY * delta
	s.jetting = jet and s.fuel > 0.0
	if s.jetting:
		s.vel.y = maxf(s.vel.y - JET_ACCEL * delta, -JET_MAX)
		s.fuel = maxf(0.0, s.fuel - 30.0 * delta)
		if randf() < 0.5:
			_fx("smoke", s.pos + Vector2(-signf(s.aim.x) * 13, 30), Vector2(randf_range(-30, 30), randf_range(70, 140)), 0.45, Color(0.85, 0.85, 0.9, 0.5), 7.0)
	else:
		s.fuel = minf(100.0, s.fuel + (38.0 if s.grounded else 16.0) * delta)
	s.vel.y = minf(s.vel.y, 900.0)
	_collide(s, delta)

## Axis-separated box collision against the map's solid blocks.
func _collide(s: Soldier, delta: float) -> void:
	var solids: Array = Data.MAPS[map_index].solids
	s.pos.x = clampf(s.pos.x + s.vel.x * delta, HALF.x, Data.WORLD.x - HALF.x)
	for r: Rect2 in solids:
		if _box(s.pos).intersects(r):
			s.pos.x = r.position.x - HALF.x if s.vel.x > 0.0 else r.end.x + HALF.x
			s.vel.x = 0.0
	s.grounded = false
	s.pos.y += s.vel.y * delta
	for r: Rect2 in solids:
		if _box(s.pos).intersects(r):
			if s.vel.y > 0.0:
				s.pos.y = r.position.y - HALF.y
				s.grounded = true
			else:
				s.pos.y = r.end.y + HALF.y
			s.vel.y = 0.0
	if s.pos.y < HALF.y + 12.0:
		s.pos.y = HALF.y + 12.0
		s.vel.y = maxf(0.0, s.vel.y)

func _box(p: Vector2) -> Rect2:
	return Rect2(p - HALF, HALF * 2.0)

func solid_at(p: Vector2) -> bool:
	for r: Rect2 in Data.MAPS[map_index].solids:
		if r.has_point(p):
			return true
	return false

func line_clear(a: Vector2, b: Vector2) -> bool:
	var steps := int(a.distance_to(b) / 20.0) + 1
	for i in range(1, steps):
		if solid_at(a.lerp(b, float(i) / steps)):
			return false
	return true

func enemies(a: Soldier, b: Soldier) -> bool:
	if a.id == b.id:
		return false
	return mode == Data.DEATHMATCH or a.team != b.team

# ---------------------------------------------------------------- actions

func try_fire(s: Soldier) -> void:
	if not s.alive or over or s.fire_cd > 0.0 or s.reload > 0.0:
		return
	var w := s.weapon()
	if s.mags[w] <= 0:
		start_reload(s)
		return
	var data: Dictionary = Data.WEAPONS[w]
	s.mags[w] -= 1
	s.protect = 0.0
	s.fire_cd = data.delay * (0.65 if s.boost > 0.0 else 1.0)
	if s.bot:
		s.fire_cd *= Data.DIFFICULTY[difficulty].fire_scale
	var origin := s.pos + Vector2(0, -6)
	var seed_value := randi()
	_spawn_shot(s.id, origin, s.aim, w, seed_value)
	if s.id == my_id:
		shake = maxf(shake, 6.0 if w in [Data.SHOTGUN, Data.SNIPER, Data.ROCKET] else 2.0)
	if online:
		if multiplayer.is_server():
			net_shot.rpc(s.id, origin, s.aim, w, seed_value)
		else:
			net_fire.rpc_id(1, origin, s.aim, w, seed_value)
	if s.mags[w] <= 0:
		start_reload(s)

func _spawn_shot(owner_id: int, origin: Vector2, dir: Vector2, w: int, seed_value: int) -> void:
	var data: Dictionary = Data.WEAPONS[w]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var muzzle: Vector2 = origin + dir * (data.len + 8.0)
	for i in range(data.pellets):
		var d := dir.rotated(rng.randf_range(-data.spread, data.spread))
		bullets.append({"pos": origin + d * 14.0, "vel": d * data.speed, "owner": owner_id, "weapon": w, "life": 0.45 if w == Data.SHOTGUN else 1.6})
	_fx("flash", muzzle, dir, 0.08, data.color, 30.0 if w >= Data.SHOTGUN else 19.0)
	_fx("smoke", muzzle, dir * 60.0, 0.3, Color(0.9, 0.9, 0.9, 0.35), 6.0)
	if w != Data.ROCKET:
		_fx("casing", origin + dir * 8.0, Vector2(-signf(dir.x) * randf_range(60, 130), randf_range(-220, -140)), 0.8, Color("#e8b84a"), 3.0)
	_sound("shot%d" % w, origin)

func start_reload(s: Soldier) -> void:
	var w := s.weapon()
	if s.reload > 0.0 or s.mags[w] >= Data.WEAPONS[w].mag:
		return
	s.reload = Data.WEAPONS[w].reload
	if s.id == my_id:
		_sound("reload", s.pos)

func swap_weapon(s: Soldier) -> void:
	s.slot = 1 - s.slot
	s.reload = 0.0
	s.fire_cd = maxf(s.fire_cd, 0.2)
	if s.mags[s.weapon()] <= 0:
		start_reload(s)

func throw_grenade(s: Soldier) -> void:
	if not s.alive or over or s.grenades <= 0:
		return
	s.grenades -= 1
	var origin := s.pos + Vector2(0, -14)
	var vel := s.aim * 620.0 + Vector2(0, -170)
	_spawn_grenade(s.id, origin, vel)
	if online:
		if multiplayer.is_server():
			net_grenade.rpc(s.id, origin, vel)
		else:
			net_throw.rpc_id(1, origin, vel)

func _spawn_grenade(owner_id: int, origin: Vector2, vel: Vector2) -> void:
	grenades.append({"pos": origin, "vel": vel, "owner": owner_id, "fuse": 1.7})

func use_power(s: Soldier) -> void:
	if not s.alive or over or s.power_cd > 0.0:
		return
	s.power_cd = Data.HEROES[s.hero].cooldown
	if s.hero == 2: # dash: step along the aim and stop before walls
		for i in range(22):
			var next := s.pos + s.aim * 11.0
			var blocked := next.x < HALF.x or next.x > Data.WORLD.x - HALF.x or next.y < HALF.y
			for r: Rect2 in Data.MAPS[map_index].solids:
				blocked = blocked or _box(next).intersects(r)
			if blocked:
				break
			s.pos = next
	_apply_power(s)
	_sound("power", s.pos)
	if online and not multiplayer.is_server():
		net_power.rpc_id(1)

func _apply_power(s: Soldier) -> void:
	match s.hero:
		0: s.boost = 4.0
		1: s.shield = 4.0
		2: s.protect = 0.4
		3:
			if is_authority():
				s.hp = minf(s.max_hp, s.hp + 50.0)
	_fx("ring", s.pos, Vector2.ZERO, 0.35, Data.HEROES[s.hero].color, 60.0)

# ---------------------------------------------------------------- projectiles

func _update_bullets(delta: float) -> void:
	for i in range(bullets.size() - 1, -1, -1):
		var b: Dictionary = bullets[i]
		b.life -= delta
		var step: Vector2 = b.vel * delta
		var parts := int(step.length() / 12.0) + 1
		var dead: bool = b.life <= 0.0
		var shooter: Soldier = soldiers.get(b.owner)
		for p in range(parts):
			if dead:
				break
			b.pos += step / parts
			if solid_at(b.pos) or b.pos.x < 0 or b.pos.x > Data.WORLD.x or b.pos.y < 0 or b.pos.y > Data.WORLD.y:
				dead = true
				break
			for s: Soldier in soldiers.values():
				if not s.alive or s.id == b.owner or (shooter != null and not enemies(shooter, s)):
					continue
				var half := Vector2(15, 34) * (1.4 if s.boss else 1.0)
				if Rect2(s.pos - half - Vector2(0, 5), half * 2.0).has_point(b.pos):
					dead = true
					_spark(b.pos, Color("#ff6b4a"), 5)
					if b.weapon != Data.ROCKET and is_authority():
						var damage: float = Data.WEAPONS[b.weapon].damage
						if shooter != null and shooter.bot:
							damage *= Data.DIFFICULTY[difficulty].damage_scale
						damage_soldier(s, damage, b.owner, Data.WEAPONS[b.weapon].name)
					break
		if dead:
			if b.weapon == Data.ROCKET:
				_explode(b.pos - b.vel.normalized() * 6.0, b.owner, Data.WEAPONS[Data.ROCKET].damage, "ROCKET")
			elif solid_at(b.pos):
				_spark(b.pos, Color("#e8d9a8"), 3)
			bullets.remove_at(i)
		elif b.weapon == Data.ROCKET:
			_fx("smoke", b.pos - b.vel.normalized() * 14.0, Vector2(randf_range(-20, 20), randf_range(-20, 20)), 0.5, Color(0.8, 0.77, 0.72, 0.75), 9.0)

func _update_grenades(delta: float) -> void:
	for i in range(grenades.size() - 1, -1, -1):
		var g: Dictionary = grenades[i]
		g.fuse -= delta
		g.vel.y += GRAVITY * 0.75 * delta
		var next: Vector2 = g.pos + Vector2(g.vel.x * delta, 0)
		if solid_at(next) or next.x < 0 or next.x > Data.WORLD.x:
			g.vel.x *= -0.55
		else:
			g.pos = next
		next = g.pos + Vector2(0, g.vel.y * delta)
		if solid_at(next) or next.y < 0:
			g.vel.y *= -0.45
			g.vel.x *= 0.82
		else:
			g.pos = next
		if g.fuse <= 0.0:
			_explode(g.pos, g.owner, 95.0, "GRENADE")
			grenades.remove_at(i)

func _explode(at: Vector2, owner_id: int, damage: float, label: String) -> void:
	_fx("ring", at, Vector2.ZERO, 0.3, Color("#ffe3a8"), BLAST_RADIUS)
	_fx("flash", at, Vector2.ZERO, 0.16, Color("#fff0b0"), 130.0)
	for i in range(16):
		var out := Vector2.from_angle(randf() * TAU) * randf_range(20, 240)
		_fx("fire", at + out * 0.12, out, randf_range(0.25, 0.55), Color("#ff9a2e"), randf_range(18, 38))
		_fx("smoke", at + out * 0.2, out * 0.5 + Vector2(0, -40), randf_range(0.7, 1.3), Color(0.22, 0.2, 0.22, 0.65), randf_range(18, 34))
	for i in range(12):
		_fx("debris", at, Vector2.from_angle(randf_range(-PI, 0)) * randf_range(180, 520), randf_range(0.6, 1.1), Color("#3b2f28"), randf_range(3, 7))
	_spark(at, Color("#ffd36b"), 18)
	_scorch(at)
	_sound("boom", at)
	var mine := me()
	if mine != null:
		shake = maxf(shake, 16.0 * clampf(1.0 - mine.pos.distance_to(at) / 700.0, 0.0, 1.0))
	if not is_authority() or over:
		return
	var shooter: Soldier = soldiers.get(owner_id)
	for s: Soldier in soldiers.values():
		var dist := s.pos.distance_to(at)
		if not s.alive or dist >= BLAST_RADIUS or not line_clear(at, s.pos):
			continue
		var amount := damage * (1.0 - dist / (BLAST_RADIUS * 1.25))
		if s.id == owner_id:
			amount *= 0.5
		elif shooter != null and not enemies(shooter, s):
			continue
		elif shooter != null and shooter.bot:
			amount *= Data.DIFFICULTY[difficulty].damage_scale
		damage_soldier(s, amount, owner_id, label)

# ---------------------------------------------------------------- rules (authority)

func damage_soldier(s: Soldier, amount: float, attacker: int, label: String) -> void:
	if not s.alive or s.protect > 0.0 or over:
		return
	if s.shield > 0.0:
		amount *= 0.2
	s.hp -= amount
	s.since_hit = 0.0
	_hurt_feedback(s, amount)
	if online:
		net_hurt.rpc(s.id, amount)
	if s.hp <= 0.0:
		if online:
			net_died.rpc(s.id, attacker, label)
		net_died(s.id, attacker, label)
		_check_limits()

func _hurt_feedback(s: Soldier, amount: float) -> void:
	s.hurt = 0.2
	_fx("number", s.pos + Vector2(randf_range(-14, 14), -50), Vector2(randf_range(-25, 25), -110), 0.7, Color("#ff7a5c") if s.id == my_id else Color("#ffe66b"), maxf(1.0, roundf(amount)))
	if s.id == my_id:
		shake = maxf(shake, 5.0)
		_sound("hit", s.pos)

@rpc("authority", "call_remote", "unreliable")
func net_hurt(id: int, amount: float) -> void:
	if soldiers.has(id):
		_hurt_feedback(soldiers[id], amount)

@rpc("authority", "call_remote", "reliable")
func net_died(victim_id: int, attacker_id: int, label: String) -> void:
	var s: Soldier = soldiers.get(victim_id)
	if s == null or not s.alive:
		return
	s.alive = false
	s.hp = 0.0
	s.deaths += 1
	s.respawn = 3.0
	var killer: Soldier = soldiers.get(attacker_id)
	if killer != null and killer != s:
		killer.kills += 1
		if mode == Data.TEAM:
			team_score[killer.team] += 1
		_feed_line("%s  [%s]  %s" % [killer.name, label, s.name])
		if killer.id == my_id:
			_say("YOU GOT " + s.name.to_upper(), 1.2)
	else:
		_feed_line(s.name + " blew up")
	_spark(s.pos, Color("#ffcf5c"), 14)
	var look := _look(s)
	var parts := [Art.head(look[0], look[1], s.helmet), Art.torso(look[0], look[1]), Art.pack(), Art.boot(), Art.boot(), Art.gun_texture(s.weapon())]
	for i in range(parts.size()):
		_fx("part", s.pos + Vector2(0, -18 + i * 6), Vector2(randf_range(-190, 190), randf_range(-480, -200)), 1.4, Color.WHITE, randf_range(-11, 11))
		fx[-1].tex = parts[i]
	for i in range(8):
		_fx("smoke", s.pos, Vector2.from_angle(randf() * TAU) * randf_range(30, 110), 0.6, Color(1, 1, 1, 0.6), 16.0)
	_sound("die", s.pos)
	if mode == Data.SURVIVAL:
		if s.bot:
			enemies_left -= 1
			s.respawn = 0.0
			if randf() < 0.22:
				pickups.append({"pos": s.pos, "kind": "health", "timer": 0.0, "once": true})
		else:
			lives -= 1

func _check_limits() -> void:
	var winner := ""
	if mode == Data.TEAM:
		for t in range(2):
			if team_score[t] >= kill_limit:
				winner = ["BLUE", "RED"][t] + " TEAM WINS"
	elif mode == Data.DEATHMATCH:
		for s: Soldier in soldiers.values():
			if s.kills >= kill_limit:
				winner = s.name.to_upper() + " WINS"
	if winner != "":
		_finish(winner)

func _finish(title: String) -> void:
	if online:
		var board := {}
		for s: Soldier in soldiers.values():
			board[s.id] = [s.kills, s.deaths]
		net_finish.rpc(title, board, team_score)
	_show_results(title)

@rpc("authority", "call_remote", "reliable")
func net_finish(title: String, board: Dictionary, teams: Array) -> void:
	for id in board:
		if soldiers.has(id):
			soldiers[id].kills = board[id][0]
			soldiers[id].deaths = board[id][1]
	team_score = teams
	_show_results(title)

func _show_results(title: String) -> void:
	if over:
		return
	over = true
	var rows: Array = []
	for s: Soldier in soldiers.values():
		if mode == Data.SURVIVAL and s.bot:
			continue
		rows.append({"name": s.name, "kills": s.kills, "deaths": s.deaths, "me": s.id == my_id, "team": s.team})
	rows.sort_custom(func(a, b): return a.kills > b.kills or (a.kills == b.kills and a.deaths < b.deaths))
	var mine := me()
	match_ended.emit({"title": title, "rows": rows, "mode": mode, "wave": wave, "kills": mine.kills if mine else 0, "teams": team_score})

func _update_rules(delta: float) -> void:
	if mode == Data.SURVIVAL:
		_update_survival(delta)
	else:
		time_left = maxf(0.0, time_left - delta)
		if time_left == 0.0:
			_finish(_timeout_title())
			return
	for s: Soldier in soldiers.values():
		if not s.alive and s.respawn > 0.0:
			s.respawn -= delta
			if s.respawn <= 0.0:
				_respawn(s)
	_update_pickups(delta)

func _timeout_title() -> String:
	if mode == Data.TEAM:
		if team_score[0] == team_score[1]:
			return "DRAW"
		return ("BLUE" if team_score[0] > team_score[1] else "RED") + " TEAM WINS"
	var best: Soldier = null
	var tied := false
	for s: Soldier in soldiers.values():
		if best == null or s.kills > best.kills:
			best = s
			tied = false
		elif s.kills == best.kills:
			tied = true
	return "DRAW" if tied or best == null else best.name.to_upper() + " WINS"

func _respawn(s: Soldier) -> void:
	var best := Vector2.ZERO
	var best_score := -1.0
	for point: Vector2 in Data.MAPS[map_index].spawns:
		var nearest := 99999.0
		for other: Soldier in soldiers.values():
			if other.alive and enemies(s, other):
				nearest = minf(nearest, point.distance_to(other.pos))
		var score := nearest + randf_range(0.0, 250.0)
		if score > best_score:
			best_score = score
			best = point
	if online:
		net_spawn.rpc(s.id, best, s.life + 1)
	net_spawn(s.id, best, s.life + 1)

@rpc("authority", "call_remote", "reliable")
func net_spawn(id: int, at: Vector2, life: int) -> void:
	var s: Soldier = soldiers.get(id)
	if s == null:
		return
	s.life = life
	s.next_point = Vector2.ZERO
	s.pos = at
	s.net_pos = at
	s.vel = Vector2.ZERO
	s.alive = true
	s.hp = s.max_hp
	s.fuel = 100.0
	s.protect = 1.5
	s.reload = 0.0
	s.grenades = 3
	s.slots = [Data.ASSAULT, Data.PISTOL]
	s.slot = 0
	for w in range(Data.WEAPONS.size()):
		s.mags[w] = Data.WEAPONS[w].mag

func _update_survival(delta: float) -> void:
	var player := me()
	if lives <= 0 and not player.alive:
		_finish("OVERRUN ON WAVE %d" % maxi(1, wave))
		return
	# Remove dead enemies once they are counted.
	for id in soldiers.keys():
		if soldiers[id].bot and not soldiers[id].alive:
			soldiers.erase(id)
	if enemies_left <= 0 and wave_to_spawn <= 0:
		wave_timer -= delta
		if wave_timer <= 0.0:
			wave += 1
			wave_to_spawn = 2 + wave
			if wave % 5 == 0:
				wave_to_spawn += 1
			enemies_left = wave_to_spawn
			wave_timer = 4.0
			player.grenades = mini(5, player.grenades + 1)
			_say("WAVE %d%s" % [wave, "  •  HEAVY INCOMING" if wave % 5 == 0 else ""], 2.0)
			_sound("wave", player.pos)
		return
	var alive := soldiers.size() - 1
	wave_timer -= delta
	if wave_to_spawn > 0 and alive < mini(2 + wave / 2, 7) and wave_timer <= 3.2:
		wave_timer = 4.0
		_spawn_enemy(wave % 5 == 0 and wave_to_spawn == 1)
		wave_to_spawn -= 1

func _spawn_enemy(boss: bool) -> void:
	var s := _add_soldier({"id": _next_bot_id, "name": "HEAVY" if boss else Data.BOT_NAMES.pick_random(), "team": 1, "hero": randi() % 4, "helmet": randi() % 3, "bot": true})
	_next_bot_id -= 1
	s.boss = boss
	s.max_hp = 260.0 + wave * 15.0 if boss else 40.0 + wave * 6.0
	s.hp = s.max_hp
	if boss:
		s.slots = [Data.ROCKET, Data.ASSAULT]
	elif wave >= 3:
		s.slots = [[Data.ASSAULT, Data.PISTOL, Data.SHOTGUN].pick_random(), Data.PISTOL]
	else:
		s.slots = [Data.PISTOL, Data.PISTOL]
	var points: Array = Data.MAPS[map_index].spawns.duplicate()
	var player := me()
	points.sort_custom(func(a, b): return a.distance_to(player.pos) > b.distance_to(player.pos))
	s.pos = points[randi() % 4]
	s.net_pos = s.pos
	s.protect = 0.6

func _update_pickups(delta: float) -> void:
	for i in range(pickups.size() - 1, -1, -1):
		var p: Dictionary = pickups[i]
		if p.timer > 0.0:
			p.timer -= delta
			if p.timer <= 0.0 and online:
				net_pickup_ready.rpc(i)
			continue
		for s: Soldier in soldiers.values():
			if not s.alive or s.bot or s.pos.distance_to(p.pos) > 44.0:
				continue
			if _auto_takes(s, p.kind):
				_take(i, s)
				break

## Weapons are only picked up automatically when nothing good would be lost.
func _auto_takes(s: Soldier, kind: Variant) -> bool:
	if kind is String:
		return s.hp < s.max_hp if kind == "health" else s.grenades < 5
	if s.slots.has(kind):
		return s.mags[kind] < Data.WEAPONS[kind].mag
	return s.slots.has(Data.PISTOL)

func _take(index: int, s: Soldier) -> void:
	if online:
		net_taken.rpc(index, s.id)
	net_taken(index, s.id)

@rpc("authority", "call_remote", "reliable")
func net_taken(index: int, id: int) -> void:
	var s: Soldier = soldiers.get(id)
	if s == null or index < 0 or index >= pickups.size():
		return
	var kind: Variant = pickups[index].kind
	if kind is String:
		if kind == "health":
			s.hp = minf(s.max_hp, s.hp + 45.0)
		else:
			s.grenades = mini(5, s.grenades + 2)
	else:
		if not s.slots.has(kind):
			var drop := s.slots.find(Data.PISTOL)
			s.slot = drop if drop >= 0 else s.slot
			s.slots[s.slot] = kind
			s.reload = 0.0
		s.mags[kind] = Data.WEAPONS[kind].mag
	if id == my_id:
		_sound("pickup", s.pos)
		_say(_pickup_name(kind), 1.0)
	if pickups[index].get("once", false):
		pickups.remove_at(index)
	else:
		pickups[index].timer = 14.0

@rpc("authority", "call_remote", "reliable")
func net_pickup_ready(index: int) -> void:
	if index >= 0 and index < pickups.size():
		pickups[index].timer = 0.0

func _pickup_name(kind: Variant) -> String:
	if kind is String:
		return "HEALTH" if kind == "health" else "GRENADES"
	return Data.WEAPONS[kind].name

## Index of a weapon crate the local player could swap to by pressing PICK UP, or -1.
func swappable_pickup() -> int:
	var s := me()
	if s == null or not s.alive:
		return -1
	for i in range(pickups.size()):
		var p: Dictionary = pickups[i]
		if p.timer <= 0.0 and not p.kind is String and not s.slots.has(p.kind) and s.pos.distance_to(p.pos) <= 50.0:
			return i
	return -1

func request_swap_pickup() -> void:
	var i := swappable_pickup()
	if i < 0:
		return
	if is_authority():
		_take(i, me())
	else:
		net_want_pickup.rpc_id(1, i)

# ---------------------------------------------------------------- bots

## Bots can fly, so navigation is a grid of every cell a soldier fits into.
func _build_nav() -> void:
	_nav = AStarGrid2D.new()
	_nav.region = Rect2i(0, 0, int(Data.WORLD.x / CELL), int(Data.WORLD.y / CELL))
	_nav.cell_size = Vector2(CELL, CELL)
	_nav.offset = Vector2(CELL, CELL) * 0.5
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav.update()
	for x in range(_nav.region.size.x):
		for y in range(_nav.region.size.y):
			var box := _box(Vector2(x, y) * CELL + _nav.offset)
			for r: Rect2 in Data.MAPS[map_index].solids:
				if box.intersects(r):
					_nav.set_point_solid(Vector2i(x, y))
					break

func _free_cell(p: Vector2) -> Vector2i:
	var cell := Vector2i((p / CELL).floor()).clamp(Vector2i.ZERO, _nav.region.size - Vector2i.ONE)
	for offset in [Vector2i.ZERO, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i(0, -2)]:
		var c: Vector2i = cell + offset
		if _nav.is_in_boundsv(c) and not _nav.is_point_solid(c):
			return c
	return cell

## The next point to head for on the way from a to b.
func _waypoint(a: Vector2, b: Vector2) -> Vector2:
	var path := _nav.get_point_path(_free_cell(a), _free_cell(b))
	if path.size() < 2:
		return b
	return path[mini(2, path.size() - 1)] if path.size() > 2 and line_clear(a, path[2]) else path[1]

func _control_bot(s: Soldier, delta: float) -> void:
	var diff: Dictionary = Data.DIFFICULTY[difficulty]
	s.think -= delta
	if s.think <= 0.0:
		s.think = randf_range(0.25, 0.45)
		s.target = _pick_target(s)
		var t: Soldier = soldiers.get(s.target)
		if t != null:
			var keep := 140.0 if s.weapon() == Data.SHOTGUN else 330.0
			var side := signf(s.pos.x - t.pos.x)
			s.wander = t.pos + Vector2((side if side != 0.0 else 1.0) * keep + randf_range(-90, 90), randf_range(-110, 20))
		if mode != Data.SURVIVAL and s.hp < 45.0:
			for p in pickups:
				if p.timer <= 0.0 and p.kind is String and p.kind == "health":
					s.wander = p.pos
					if s.pos.distance_to(p.pos) < 44.0:
						_take(pickups.find(p), s)
					break
	var target: Soldier = soldiers.get(s.target)
	if target == null or not target.alive:
		_move(s, 0.0, false, delta)
		return
	var visible_now := s.pos.distance_to(target.pos) < 800.0 and line_clear(s.pos, target.pos)
	s.seen = s.seen + delta if visible_now else 0.0
	# Out of sight: follow a path to the target. In sight: hold a fighting distance.
	var goal: Vector2 = s.wander
	var healing := mode != Data.SURVIVAL and s.hp < 45.0
	if not visible_now and not healing:
		goal = target.pos
	if s.think >= 0.2 or s.next_point == Vector2.ZERO or s.pos.distance_to(s.next_point) < 24.0:
		s.next_point = _waypoint(s.pos, goal)
	var to_next: Vector2 = s.next_point - s.pos
	var move := signf(to_next.x) if absf(to_next.x) > 10.0 else 0.0
	# After running dry, wait on the ground for fuel before climbing again.
	if s.fuel < 5.0:
		s.refuel = true
	elif s.fuel > 80.0:
		s.refuel = false
	if s.refuel and s.grounded:
		move = 0.0
	var jet := not s.refuel and (to_next.y < -12.0 or (not s.grounded and to_next.y < 8.0 and s.vel.y > 120.0))
	_move(s, move, jet, delta)
	var lead: Vector2 = target.pos + target.vel * (s.pos.distance_to(target.pos) / Data.WEAPONS[s.weapon()].speed) * 0.5
	var desired: Vector2 = (lead - s.pos).normalized()
	s.aim = Vector2.from_angle(lerp_angle(s.aim.angle(), desired.angle(), minf(1.0, delta * 9.0)))
	if s.seen > diff.react:
		var clean := s.aim
		s.aim = clean.rotated(randf_range(-diff.aim_error, diff.aim_error))
		try_fire(s)
		s.aim = clean

func _pick_target(s: Soldier) -> int:
	var best := 0
	var best_score := INF
	for other: Soldier in soldiers.values():
		if not other.alive or not enemies(s, other):
			continue
		var score := s.pos.distance_to(other.pos) + (0.0 if line_clear(s.pos, other.pos) else 600.0)
		if score < best_score:
			best_score = score
			best = other.id
	return best

# ---------------------------------------------------------------- networking

func _send_all(method: String, args: Array) -> void:
	if online and multiplayer.is_server():
		callv("rpc", [method] + args)

func _sync(delta: float) -> void:
	_send_timer -= delta
	if _send_timer > 0.0 or multiplayer.multiplayer_peer == null:
		return
	_send_timer = 0.05
	if multiplayer.is_server():
		var list: Array = []
		for s: Soldier in soldiers.values():
			list.append([s.id, s.pos, s.vel, s.aim, s.hp, s.slots[s.slot], s.jetting, s.shield])
		net_snapshot.rpc(list, time_left, team_score)
	elif me() != null and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		var s := me()
		net_state.rpc_id(1, s.pos, s.vel, s.aim, s.weapon(), s.jetting, s.life)

@rpc("authority", "call_remote", "unreliable_ordered")
func net_snapshot(list: Array, seconds: float, teams: Array) -> void:
	time_left = seconds
	team_score = teams
	for row in list:
		var s: Soldier = soldiers.get(row[0])
		if s == null:
			continue
		s.hp = row[4]
		if s.id == my_id:
			continue
		s.net_pos = row[1]
		s.vel = row[2]
		s.aim = row[3]
		s.slots[s.slot] = row[5]
		s.jetting = row[6]
		s.shield = row[7]

@rpc("any_peer", "call_remote", "unreliable_ordered")
func net_state(pos: Vector2, vel: Vector2, aim: Vector2, weapon: int, jetting: bool, life: int) -> void:
	var s := _sender()
	if s == null or life != s.life or not pos.is_finite() or not aim.is_finite():
		return
	s.net_pos = pos.clamp(Vector2.ZERO, Data.WORLD)
	s.vel = vel
	s.aim = aim.normalized()
	if s.slots.has(weapon):
		s.slot = s.slots.find(weapon)
	s.jetting = jetting

## The soldier belonging to the peer that sent the current RPC (host only).
func _sender() -> Soldier:
	if not running or not multiplayer.is_server():
		return null
	return soldiers.get(multiplayer.get_remote_sender_id())

@rpc("any_peer", "call_remote", "reliable")
func net_fire(origin: Vector2, dir: Vector2, w: int, seed_value: int) -> void:
	var s := _sender()
	if s == null or not s.alive or over or w < 0 or w >= Data.WEAPONS.size():
		return
	if not s.slots.has(w) or s.mags[w] <= 0 or s.gun_cd > 0.0 or not dir.is_finite() or origin.distance_to(s.pos) > 220.0:
		return
	s.mags[w] -= 1
	s.protect = 0.0
	s.gun_cd = Data.WEAPONS[w].delay * 0.45
	_spawn_shot(s.id, origin, dir.normalized(), w, seed_value)
	for peer in multiplayer.get_peers():
		if peer != s.id:
			net_shot.rpc_id(peer, s.id, origin, dir.normalized(), w, seed_value)

@rpc("authority", "call_remote", "reliable")
func net_shot(owner_id: int, origin: Vector2, dir: Vector2, w: int, seed_value: int) -> void:
	if running:
		_spawn_shot(owner_id, origin, dir, w, seed_value)

@rpc("any_peer", "call_remote", "reliable")
func net_reload(w: int) -> void:
	var s := _sender()
	if s != null and s.slots.has(w):
		s.mags[w] = Data.WEAPONS[w].mag

@rpc("any_peer", "call_remote", "reliable")
func net_throw(origin: Vector2, vel: Vector2) -> void:
	var s := _sender()
	if s == null or not s.alive or s.grenades <= 0 or not vel.is_finite() or origin.distance_to(s.pos) > 220.0:
		return
	s.grenades -= 1
	vel = vel.limit_length(820.0)
	_spawn_grenade(s.id, origin, vel)
	for peer in multiplayer.get_peers():
		if peer != s.id:
			net_grenade.rpc_id(peer, s.id, origin, vel)

@rpc("authority", "call_remote", "reliable")
func net_grenade(owner_id: int, origin: Vector2, vel: Vector2) -> void:
	if running:
		_spawn_grenade(owner_id, origin, vel)

@rpc("any_peer", "call_remote", "reliable")
func net_power() -> void:
	var s := _sender()
	if s != null and s.alive and s.power_cd <= 0.5:
		s.power_cd = Data.HEROES[s.hero].cooldown
		_apply_power(s)

@rpc("any_peer", "call_remote", "reliable")
func net_want_pickup(index: int) -> void:
	var s := _sender()
	if s != null and s.alive and index >= 0 and index < pickups.size() and pickups[index].timer <= 0.0 and s.pos.distance_to(pickups[index].pos) < 90.0:
		_take(index, s)

# ---------------------------------------------------------------- effects & camera

func _say(text: String, seconds: float) -> void:
	banner = text
	banner_time = seconds

func _feed_line(text: String) -> void:
	feed.append({"text": text, "time": 4.0})
	if feed.size() > 4:
		feed.remove_at(0)

func _sound(key: String, at: Vector2) -> void:
	var mine := me()
	var volume := 1.0 if mine == null else clampf(1.0 - mine.pos.distance_to(at) / 1100.0, 0.0, 1.0)
	sfx.play(key, volume)

func _fx(kind: String, pos: Vector2, vel: Vector2, life: float, color: Color, size: float) -> void:
	if fx.size() < 700: # keep phones smooth during big fights
		fx.append({"kind": kind, "pos": pos, "vel": vel, "life": life, "max": life, "color": color, "size": size, "rot": randf() * TAU})

func _spark(at: Vector2, color: Color, count: int) -> void:
	for i in range(count):
		_fx("spark", at, Vector2.from_angle(randf() * TAU) * randf_range(80, 330), randf_range(0.18, 0.36), color, 3.0)

## Leaves a burn mark on any ground close to a blast.
func _scorch(at: Vector2) -> void:
	for r: Rect2 in Data.MAPS[map_index].solids:
		var near := at.clamp(r.position, r.end)
		if near.distance_to(at) < 50.0:
			scorches.append({"rect": r, "pos": near})
	while scorches.size() > 24:
		scorches.pop_front()
	decals.queue_redraw()

func _update_fx(delta: float) -> void:
	for i in range(fx.size() - 1, -1, -1):
		var e: Dictionary = fx[i]
		e.life -= delta
		if e.life <= 0.0:
			fx.remove_at(i)
			continue
		match e.kind:
			"debris", "casing", "part":
				e.vel.y += GRAVITY * 0.8 * delta
				e.rot += delta * (e.size if e.kind == "part" else 12.0)
				if solid_at(e.pos + e.vel * delta):
					e.vel *= -0.35
				else:
					e.pos += e.vel * delta
			"flash":
				pass
			_:
				e.pos += e.vel * delta
				e.vel *= 0.92

func _update_camera(delta: float) -> void:
	var s := me()
	if s == null:
		return
	var sniping := s.alive and s.weapon() == Data.SNIPER
	var zoom := 0.68 if sniping else 0.9
	camera.zoom = camera.zoom.lerp(Vector2.ONE * zoom, minf(1.0, delta * 5.0))
	var look := s.aim * (230.0 if sniping else 90.0) if s.alive else Vector2.ZERO
	camera.position = camera.position.lerp(s.pos + look, minf(1.0, delta * 7.0))
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake

# ---------------------------------------------------------------- drawing

## [body colour, accent colour] for a soldier in the current mode.
func _look(s: Soldier) -> Array:
	var tint: Color = Data.HEROES[s.hero].color
	if mode == Data.TEAM:
		var team := Color("#3f8ff0") if s.team == 0 else Color("#e8493f")
		return [team, team.lightened(0.35)]
	if mode == Data.SURVIVAL and s.bot:
		return [Color("#6f7d4a"), Color("#c2453c")]
	return [tint, Color("#f2c94c") if s.id == my_id else Color("#e8e4d8")]

func _draw_decals() -> void:
	for d in scorches:
		var area: Rect2 = Rect2(d.pos - Vector2(55, 30), Vector2(110, 60)).intersection(d.rect)
		if area.has_area():
			decals.draw_texture_rect(Art.puff(), area, false, Color(0.05, 0.03, 0.02, 0.7))

func _sprite(c: CanvasItem, tex: Texture2D, at: Vector2, rot := 0.0, k := 1.0) -> void:
	var size := tex.get_size() / Art.SS
	c.draw_set_transform(at, rot, Vector2(k, k))
	c.draw_texture_rect(tex, Rect2(-size * 0.5, size), false)
	c.draw_set_transform(Vector2.ZERO)

func _draw_puff(c: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	c.draw_texture_rect(Art.puff(), Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, color)

func _draw_actors() -> void:
	if not running:
		return
	var c := actors
	var font := ThemeDB.fallback_font
	for e in fx: # smoke goes behind the soldiers
		if e.kind == "smoke":
			var t: float = e.life / e.max
			_draw_puff(c, e.pos, e.size * (1.9 - t), Color(e.color, e.color.a * t))
	for p in pickups:
		if p.timer > 0.0:
			continue
		var at: Vector2 = p.pos + Vector2(0, sin(clock * 3.0 + p.pos.x) * 4.0)
		_draw_puff(c, at, 34.0, Color(1.0, 0.95, 0.6, 0.35))
		if p.kind is String:
			_sprite(c, Art.medkit() if p.kind == "health" else Art.grenade_texture(), at, 0.0, 1.0 if p.kind == "health" else 1.25)
		else:
			_sprite(c, Art.gun_texture(p.kind), at, -0.14, 1.05)
			c.draw_string_outline(font, at + Vector2(-40, -22), Data.WEAPONS[p.kind].name, HORIZONTAL_ALIGNMENT_CENTER, 80, 12, 4, Art.INK)
			c.draw_string(font, at + Vector2(-40, -22), Data.WEAPONS[p.kind].name, HORIZONTAL_ALIGNMENT_CENTER, 80, 12, Color("#fff3b0"))
	var mine := me()
	for s: Soldier in soldiers.values():
		if not s.alive:
			continue
		var look := _look(s)
		var size := 1.35 if s.boss else 1.0
		var walk := clock * 15.0 * signf(s.vel.x * s.aim.x + 0.001) if s.grounded and absf(s.vel.x) > 30.0 else 0.0
		var recoil := clampf(s.fire_cd - Data.WEAPONS[s.weapon()].delay + 0.09, 0.0, 0.09)
		var flash := Color(1.6, 0.6, 0.55) if s.hurt > 0.0 else Color.WHITE
		if s.grounded:
			_draw_puff(c, s.pos + Vector2(0, 29), 20.0 * size, Color(0, 0, 0, 0.3))
		Art.soldier(c, s.pos, s.aim, look[0], look[1], s.weapon(), s.helmet, walk, s.jetting, clock, size, clampf(s.vel.x / 2200.0, -0.18, 0.18), not s.grounded, recoil, flash)
		var top := s.pos + Vector2(0, -56 * size)
		var ally := s == mine or (mine != null and not enemies(mine, s))
		c.draw_rect(Rect2(top + Vector2(-25, -1), Vector2(50, 8)), Art.INK)
		var health := Color("#79e04a") if ally else Color("#ff5a47")
		var width := 46.0 * clampf(s.hp / s.max_hp, 0.0, 1.0)
		c.draw_rect(Rect2(top + Vector2(-23, 1), Vector2(width, 4)), health)
		c.draw_rect(Rect2(top + Vector2(-23, 1), Vector2(width, 1.5)), health.lightened(0.45))
		if s != mine:
			c.draw_string_outline(font, top + Vector2(-60, -6), s.name, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, 4, Art.INK)
			c.draw_string(font, top + Vector2(-60, -6), s.name, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, Color("#fdf8e4"))
		else:
			var tip := top + Vector2(0, -8 + sin(clock * 5.0) * 2.0)
			c.draw_colored_polygon(PackedVector2Array([tip + Vector2(-7, -8), tip + Vector2(7, -8), tip]), Color("#ffe14d"))
	for b in bullets:
		if b.weapon == Data.ROCKET:
			var dir: Vector2 = b.vel.normalized()
			c.draw_line(b.pos - dir * 20.0, b.pos, Art.INK, 11.0)
			c.draw_line(b.pos - dir * 18.0, b.pos, Color("#7d9650"), 7.0)
			c.draw_circle(b.pos, 5.5, Color("#e8613a"))
	for g in grenades:
		_sprite(c, Art.grenade_texture(), g.pos, g.pos.x * 0.05)
		if fmod(g.fuse * 8.0, 2.0) < 1.0:
			c.draw_circle(g.pos + Vector2(0, -9), 3.0, Color("#ff4a2e"))
	for e in fx:
		var t: float = e.life / e.max
		match e.kind:
			"debris":
				c.draw_set_transform(e.pos, e.rot, Vector2.ONE)
				c.draw_rect(Rect2(Vector2(-e.size, -e.size) * 0.5, Vector2(e.size, e.size)), Color(e.color, minf(1.0, t * 2.0)))
				c.draw_set_transform(Vector2.ZERO)
			"casing":
				c.draw_set_transform(e.pos, e.rot, Vector2.ONE)
				c.draw_rect(Rect2(-3.5, -1.8, 7, 3.6), Color(e.color, minf(1.0, t * 2.0)))
				c.draw_set_transform(Vector2.ZERO)
			"part":
				var tex: Texture2D = e.tex
				var size := tex.get_size() / Art.SS
				c.draw_set_transform(e.pos, e.rot, Vector2.ONE)
				c.draw_texture_rect(tex, Rect2(-size * 0.5, size), false, Color(1, 1, 1, minf(1.0, t * 2.5)))
				c.draw_set_transform(Vector2.ZERO)
			"number":
				var text := str(int(e.size))
				c.draw_string_outline(font, e.pos - Vector2(30, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 60, 19, 6, Color(Art.INK, t))
				c.draw_string(font, e.pos - Vector2(30, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 60, 19, Color(e.color, minf(1.0, t * 2.0)))
	for s: Soldier in soldiers.values():
		if s.alive and (s.protect > 0.0 or s.shield > 0.0):
			var centre := s.pos + Vector2(0, -8)
			c.draw_circle(centre, 45.0, Color(0.45, 0.85, 1.0, 0.14))
			c.draw_arc(centre, 45.0, 0.0, TAU, 40, Color(0.6, 0.93, 1.0, 0.85), 3.0, true)
			c.draw_arc(centre, 38.0, clock * 3.0, clock * 3.0 + 1.4, 12, Color(1, 1, 1, 0.6), 3.0, true)

func _draw_glow() -> void:
	if not running:
		return
	var c := glow
	for s: Soldier in soldiers.values():
		if s.alive and s.jetting:
			_draw_puff(c, s.pos + Vector2(-signf(s.aim.x) * 13, 22), 30.0, Color(1.0, 0.5, 0.15, 0.55))
	for b in bullets:
		var dir: Vector2 = b.vel.normalized()
		var color: Color = Data.WEAPONS[b.weapon].color
		if b.weapon == Data.ROCKET:
			_draw_puff(c, b.pos - dir * 22.0, 22.0, Color(1.0, 0.55, 0.2, 0.85))
			continue
		var length := 60.0 if b.weapon == Data.SNIPER else 28.0
		c.draw_polyline_colors(PackedVector2Array([b.pos - dir * length, b.pos]), PackedColorArray([Color(color, 0.0), color]), 4.5)
		_draw_puff(c, b.pos, 9.0, Color(color, 0.8))
	for e in fx:
		var t: float = clampf(e.life / e.max, 0.0, 1.0)
		match e.kind:
			"flash":
				_draw_puff(c, e.pos, e.size * (0.7 + 0.5 * t), Color(e.color, t))
				if e.vel != Vector2.ZERO: # muzzle star
					var side: Vector2 = e.vel.orthogonal() * e.size * 0.22 * t
					c.draw_colored_polygon(PackedVector2Array([e.pos + side, e.pos + e.vel * e.size * 1.15 * t, e.pos - side, e.pos - e.vel * 4.0]), Color(e.color, 0.95))
			"fire":
				_draw_puff(c, e.pos, e.size * (1.3 - 0.5 * t), Color(1.0, 0.25 + 0.6 * t, 0.08, t))
			"spark":
				c.draw_line(e.pos - e.vel * 0.035, e.pos, Color(e.color, t), 3.0)
			"ring":
				c.draw_arc(e.pos, e.size * (1.0 - t * 0.75), 0.0, TAU, 48, Color(e.color, t), 2.0 + 8.0 * t, true)
