extends Node2D
## Match simulation, rendering and in-match networking.
## Authority model: the host (or the offline player) owns health, damage, scores,
## pickups, waves and bots. Each human peer simulates its own movement.

signal quit_requested
signal match_ended(result: Dictionary)

const Data := preload("res://scripts/data.gd")
const Art := preload("res://scripts/art.gd")
const Wardrobe := preload("res://scripts/wardrobe.gd")
const Brute := preload("res://scripts/brute.gd")
const Scenery := preload("res://scripts/scenery.gd")
const Royale := preload("res://scripts/royale.gd")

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
	var look := {}
	var bot := false
	var skins := {} # weapon index (as text) -> equipped weapon skin id
	var boss := false
	var robot := false # the leader cat's flying suit (story boss)
	var brute := false # RED BRUTE, the hulk boss of Cherry Plaza
	var brute_scale := 1.0
	var hp_floor := 0.0 # story: this fighter cannot be killed, only brought down to this health
	var slam_vis := 0.0
	var hit_scale := 1.0
	var anchor := Vector2.ZERO # story thieves stay near their cover
	var ai_state := "hover"
	var ai_t := 1.5
	var ai_n := 0
	var ai_cd := 2.0
	var ai_hit := false
	var punch_vis := 0.0
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var aim := Vector2.RIGHT
	var hp := 100.0
	var dual := false # holding two of the gun named by dual_w
	var dual_w := -1
	var sg_stage := 0 # SG: 0 red, 1 yellow, 2 supreme orange
	var sg_idle := 0.0 # seconds since SG last used his power
	var knock := Vector2.ZERO # velocity of a shove from a power
	var max_hp := 100.0
	var fuel := 100.0
	var alive := true
	var grounded := false
	var jetting := false
	var slots: Array[int] = [1, 0]
	var slot := 0
	var mags: Array[int] = [12, 30, 6, 5, 2, 5, 140, 160, 8, 150, 8, 25, 30, 7, 30, 50, 32, 2]
	var grenades := 3
	var smokes := 0
	var holes := 0
	var extras: Array[int] = [0, 0, 0, 0] # sensor, web, spider, ice wall
	var web := 0.0
	var spider := 0.0
	var spider_by := 0
	var nade := 0 # selected grenade type
	var grass := 0.0
	var flame := 0.0
	var ring := 0.0
	var vanish := 0.0
	var shock := 0.0
	var freeze := 0.0 # frozen solid by GABA: cannot move, shoot, punch, throw or use a power
	var hero_lvl := 1 # GABA's level (1 to 4)
	var shocked_by := 0
	var dot := 0.0 # damage over time not yet shown as a number
	var dot_heal := 0.0 # healing from Rish's power not yet shown as a number
	var fire_cd := 0.0
	var reload := 0.0
	var power_cd := 0.0
	var boost := 0.0
	var shield := 0.0
	var protect := 0.0
	var absorb := 0.0 # Rish: half of the damage taken heals instead
	var respawn := 0.0
	var hurt := 0.0
	var since_hit := 99.0
	var kills := 0
	var deaths := 0
	var life := 0
	var punch_cd := 0.0
	var melee := 0 # 0 fists, otherwise an index into Data.MELEE
	var streak := 0 # kills since the last death
	var multi := 0 # kills inside the current multi-kill window
	var multi_t := 0.0
	var punch := 0.0 # swing animation
	var punch_dir := Vector2.RIGHT
	var in_bush := false
	var reveal := 0.0 # attacking gives a hiding place away
	var roam := Vector2.ZERO
	# bot brain
	var think := 0.0
	var target := 0
	var seen := 0.0
	var wander := Vector2.ZERO
	var next_point := Vector2.ZERO
	var refuel := false
	var net_pos := Vector2.ZERO
	var gun_cd := 0.0 # host-side fire-rate check for remote players
	# battle royale
	var tier := -1 # bot brain: index into Data.ROYALE_TIERS
	var aboard := false # still on the plane
	var portal_cd := 0.0
	var chute := false # gliding down
	var place := 0
	var goal := Vector2.ZERO
	var jump_x := 0.0
	var swim := false
	var on_drone := -1 # id of the mystery drone this soldier stands on
	var cat_look := {}
	var blocked := 0.0
	# bot stuck handling
	var stuck_pos := Vector2.ZERO
	var emote_t := 0.0 # seconds left showing an emote above the head
	var emote_len := 2.6
	var emote := ""
	var role := 0 # capture the flag: 0 defends the base, 1 and 2 attack
	var stuck_t := 0.0
	var stuck_n := 0
	var unstick := 0.0
	var unstick_dir := 1.0
	var no_target_t := 0.0 # ignore targets for a moment after getting stuck, to roam free

	func weapon() -> int:
		return slots[slot]

	## Enemies cannot see or target a hidden soldier.
	func hidden() -> bool:
		return grass > 0.0 or vanish > 0.0 or (in_bush and reveal <= 0.0)

	func nade_count(type: int) -> int:
		if type >= Data.SENSOR:
			return extras[type - Data.SENSOR]
		return [grenades, smokes, holes][type]

	func clear_status() -> void:
		grass = 0.0
		flame = 0.0
		ring = 0.0
		vanish = 0.0
		shock = 0.0
		boost = 0.0
		shield = 0.0
		absorb = 0.0
		dot = 0.0
		reveal = 0.0
		punch = 0.0
		web = 0.0
		spider = 0.0
		in_bush = false

var running := false
var paused := false
var over := false
var mode := 0
var map_index := 0
var world := Vector2(2600, 1400)
var solids: Array = []
var bushes: Array = []
var chute_style := 0 # parachute chosen in the vault
var space := false # space station: the jetpack never runs dry
var falls := false # no floor: leaving the bottom wraps to the top
var scope := 1
var walls: Array[Dictionary] = [] # ice walls: {id, rect, hp, life}
var royale := false
var story := {} # story level data (waves, boss) when playing story mode
var story_boss_id := 0
var story_spawned := 0 # evil soldiers sent in so far (chapter 2)
var story_phase := 0 # hulk fight phase
var story_spawn_t := 0.0
var brute_on := false # this map calls the RED BRUTE in the last minute
var brute_id := 0
var brute_spawned := false
var brute_clock := 0.0
var story_t := 0.0
var story_started := false
var story_half := false
var story_robot_down := false
var squad := 1 # battle royale team size: 1 solo, 2 duo, 4 squad
var terrain := PackedFloat32Array() # battle royale ground height every Royale.STEP pixels
var houses: Array = [] # rooms where soldiers cannot be seen from outside
var _buckets := {} # column -> solids near it (battle royale only)
const BUCKET := 400.0
var br_clock := 0.0
var plane_x := 0.0
var zone_l := 0.0 # safe zone, left and right edge
var zone_r := 12000.0
var _bush_xs := PackedFloat32Array() # x of every bush (battle royale), for quick lookups
var drones: Array = [] # mystery drones on the New York map: {id, pos, vel, life, step}
var _drone_timer := 25.0
var _drone_id := 0
var zone_from := Vector2.ZERO
var zone_to := Vector2.ZERO
var zone_phase := -1
var zone_timer := 0.0
var zone_shrinking := false
var reds: Array[Dictionary] = [] # danger zones: {x0, x1, age, warn, seed, next}
var missiles: Array[Dictionary] = []
var drops: Array[Dictionary] = [] # air drops falling: {x, y, land, uid}
var pools: Array[Dictionary] = [] # Ava's fire: {pos, life, bases, delay, owner, from}
var red_times: Array = []
var drop_times: Array = []
var alive_count := 0
var _royale_tick := 0.0
var _zone_hurt := 0.0
var overlay: Node2D
var spectate := 0
var _net_zone := Vector2(0, 12000)
var beams: Array[Dictionary] = [] # laser beams being shown
var bush_burn: Array[float] = [] # seconds until each hiding bush grows back
var _zone_count := 0
var _wall_count := 0
var _stream_tick := 0
var quality := 2 # 0 low, 1 medium, 2 high
var difficulty := 1
var time_left := 240.0
var kill_limit := 25
var soldiers := {}
var my_id := 1
var online := false
var bullets: Array[Dictionary] = []
var grenades: Array[Dictionary] = []
var zones: Array[Dictionary] = [] # smoke clouds and black holes
var orbs: Array[Dictionary] = [] # G-ON shock balls
var sg_balls: Array[Dictionary] = [] # SG red, yellow and orange energy balls
var pickups: Array[Dictionary] = []
var fx: Array[Dictionary] = []
var freeze_waves: Array[Dictionary] = [] # GABA's expanding rings
var feed: Array[Dictionary] = []
var ping_ms := -1 # round trip to the host, -1 when playing offline
var _ping_clock := 0.0
var banner := ""
var banner_time := 0.0
var team_score := [0, 0]
# capture the flag: one entry per team (the flag OF that team): home, pos, at_home, carrier, away
var flags: Array = []
var chat_log: Array = [] # LAN chat messages (see chat.gd)
var chat_enabled := false # LAN match: show the CHAT button
var chat_open := false # the chat box is open: the keyboard belongs to it
var ice_button := false # a separate ICE WALL button on the HUD (SETTINGS > ICE WALL BUTTON)
var kill_sound := true # the chime when you eliminate someone (SETTINGS > KILL SOUND)
var laser := false # laser sight attachment (bought in the store) for the local player
var emote_id := "" # the emote the local player has equipped ("" = none)
const INK_COLOR := Color("#1a1d24")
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
# Survival enemies pick from a few outfits so their art stays cached.
const ENEMY_LOOKS := [
	{"hat": 0, "outfit": 10, "pants": 4}, {"hat": 1, "mask": 1, "outfit": 0}, {"hat": 4, "glasses": 1, "outfit": 10, "beard": 3},
	{"hat": 3, "hair": 7, "mask": 7, "outfit": 6, "pants": 2}, {"hat": 8, "mask": 4, "outfit": 7, "shoes": 1}, {"hat": 7, "mask": 3, "outfit": 14, "pants": 2},
]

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
	overlay = Node2D.new() # water, zone and sky objects in front of the soldiers
	camera = Camera2D.new()
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = additive
	for n in [scenery, decals, actors, overlay, glow, camera]:
		add_child(n)
	for n in [decals, actors, overlay, glow]:
		n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	decals.draw.connect(_draw_decals)
	actors.draw.connect(_draw_actors)
	glow.draw.connect(_draw_glow)
	overlay.draw.connect(_draw_overlay)
	visible = false

func is_authority() -> bool:
	return not online or multiplayer.is_server()

func me() -> Soldier:
	return soldiers.get(my_id)

# ---------------------------------------------------------------- setup

## cfg: {mode, map, difficulty, online, my_id, roster:[{id,name,team,hero,look,bot}]}
func start(cfg: Dictionary) -> void:
	mode = cfg.mode
	map_index = cfg.map
	story = cfg.get("story", {})
	story_boss_id = 0
	brute_on = bool(Data.MAPS[map_index].get("brute", false)) and cfg.mode != Data.ROYALE and cfg.get("story", {}).is_empty()
	brute_id = 0
	brute_spawned = false
	brute_clock = 0.0
	story_t = 0.0
	story_spawned = 0
	story_phase = 0
	story_spawn_t = 0.0
	story_started = false
	story_half = false
	story_robot_down = false
	difficulty = cfg.difficulty
	online = cfg.online
	my_id = cfg.my_id
	soldiers.clear()
	bullets.clear()
	grenades.clear()
	zones.clear()
	orbs.clear()
	sg_balls.clear()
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
	var map: Dictionary = Data.MAPS[map_index]
	world = map.size
	solids = map.solids.duplicate()
	bushes = map.grass.duplicate()
	royale = map.get("royale", false)
	squad = cfg.get("squad", 1) if royale else 1
	terrain = PackedFloat32Array()
	houses = []
	_buckets.clear()
	reds.clear()
	missiles.clear()
	drops.clear()
	spectate = 0
	if royale:
		var isle := Royale.level(map_index)
		solids = isle.solids.duplicate()
		bushes = isle.bushes.duplicate()
		terrain = isle.heights
		houses = isle.houses
		_build_buckets()
	drones.clear()
	_drone_timer = 25.0
	_bush_xs.clear()
	if royale:
		for b in bushes:
			_bush_xs.append(b.x)
	bush_burn.clear()
	for b in bushes:
		bush_burn.append(0.0)
	walls.clear()
	pools.clear()
	beams.clear()
	_zone_count = 0
	_wall_count = 0
	falls = map.get("fall", false)
	space = map.get("space", false)
	scope = 1
	for p in map.pickups:
		var special: bool = p.kind is String and p.kind == "special"
		pickups.append({"pos": p.pos, "kind": "smoke" if special else p.kind, "timer": 6.0 if special else 0.0, "special": special})
	if not map.get("royale", false) and map.pickups.size() >= 3:
		var spots: Array = map.pickups.filter(func(p: Dictionary) -> bool: return p.kind is int)
		for n in range(mini(3, spots.size())):
			pickups.append({"pos": spots[(n * 2 + 1) % spots.size()].pos + Vector2(34, 0), "kind": ["bat", "sword", "katana"][n], "timer": 0.0, "special": false})
	var index := 0
	for entry in cfg.roster:
		var s := _add_soldier(entry)
		s.pos = Data.MAPS[map_index].spawns[index % Data.MAPS[map_index].spawns.size()]
		s.net_pos = s.pos
		s.protect = 1.5
		index += 1
	if royale:
		_royale_setup()
	_setup_flags()
	if mode == Data.CTF:
		var slot := [0, 0]
		for s: Soldier in soldiers.values():
			var mine_spawns := _team_spawns(s.team)
			s.pos = mine_spawns[slot[s.team] % mine_spawns.size()]
			s.net_pos = s.pos
			slot[s.team] += 1
			s.role = slot[s.team] % 3
	if cfg.roster.size() > 0:
		_next_bot_id = mini(-1, int(cfg.roster.map(func(e): return e.id).min()) - 1)
	if not royale:
		_build_nav()
	running = true
	visible = true
	camera.enabled = true
	camera.make_current()
	camera.position = me().pos
	camera.zoom = Vector2.ONE * scope_zoom(1)
	_fit_camera()
	camera.reset_smoothing()
	scenery.quality = quality
	scenery.build(map_index, camera)
	decals.queue_redraw()
	if royale:
		_say("BATTLE ROYALE  •  JUMP FROM THE PLANE", 4.0)
	else:
		_say("SURVIVE" if mode == Data.SURVIVAL else (Data.MODE_NAMES[mode] + "  •  FIRST TO %d CAPTURES" % Data.CTF_CAPTURES if mode == Data.CTF else Data.MODE_NAMES[mode] + "  •  FIRST TO %d" % kill_limit), 2.5)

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
	s.look = Wardrobe.clean(entry.get("look"))
	s.bot = entry.get("bot", false)
	s.skins = entry.get("skins", {})
	s.hero_lvl = clampi(int(s.skins.get("lvl", 1)), 1, Data.GABA_LEVELS.size())
	s.tier = entry.get("tier", -1)
	if royale:
		s.max_hp = Data.ROYALE_HP
		s.hp = Data.ROYALE_HP
	if s.bot:
		s.power_cd = randf_range(6.0, 20.0)
	soldiers[s.id] = s
	return s

func remove_peer(id: int) -> void:
	if soldiers.has(id) and is_authority():
		_send_all("net_remove", [id])
		net_remove(id)
		if royale:
			_check_royale_end()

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
	if royale:
		br_clock += delta
		plane_x = br_clock * plane_speed()
		_update_drones(delta)
		if not is_authority():
			zone_l = lerpf(zone_l, _net_zone.x, minf(1.0, delta * 6.0))
			zone_r = lerpf(zone_r, _net_zone.y, minf(1.0, delta * 6.0))
	shake = maxf(0.0, shake - delta * 30.0)
	banner_time = maxf(0.0, banner_time - delta)
	_update_ping(delta)
	for i in range(feed.size() - 1, -1, -1):
		feed[i].time -= delta
		if feed[i].time <= 0.0:
			feed.remove_at(i)
	for s: Soldier in soldiers.values():
		_tick_timers(s, delta)
		if s.aboard:
			s.pos = _plane_pos()
			s.net_pos = s.pos
			s.vel = Vector2(plane_speed(), 0)
			if s.bot and is_authority() and plane_x >= s.jump_x and not _human_mate_aboard(s):
				_host_jump(s)
			elif is_authority() and plane_x >= world.x - 120.0:
				_host_jump(s)
			if s.id == my_id and not s.bot and s.alive and not over:
				_control_player(s, delta)
			continue
		s.in_bush = s.alive and _bush_at(s.pos)
		if s.id == my_id and not s.bot: # (a dedicated server plays one bot as its own id)
			if s.alive and not over:
				_control_player(s, delta)
		elif s.bot and is_authority():
			if s.alive and not over:
				if s.freeze > 0.0:
					_move(s, 0.0, false, delta)
				elif not _bot_unstick(s, delta):
					_control_bot(s, delta)
		elif s.pos.distance_to(s.net_pos) > 600.0:
			s.pos = s.net_pos # wrapped around or teleported
		else:
			s.pos = s.pos.lerp(s.net_pos, minf(1.0, delta * 18.0))
	if _burn_active:
		_burn_active = false
		for i in range(bush_burn.size()):
			if bush_burn[i] > 0.0:
				bush_burn[i] = maxf(0.0, bush_burn[i] - delta)
				_burn_active = true
	for i in range(beams.size() - 1, -1, -1):
		beams[i].life -= delta
		if beams[i].life <= 0.0:
			beams.remove_at(i)
	if royale or not pools.is_empty(): # Ava's fire pools burn in every mode
		_update_royale_objects(delta)
	_update_bullets(delta)
	_update_grenades(delta)
	_update_zones(delta)
	_update_orbs(delta)
	_update_sg(delta)
	if is_authority() and not over:
		_update_effects(delta)
	_update_fx(delta)
	if is_authority() and not over:
		_update_rules(delta)
	if online:
		_sync(delta)
	_update_camera(delta)
	actors.queue_redraw()
	glow.queue_redraw()
	if royale:
		overlay.queue_redraw()

func _tick_timers(s: Soldier, delta: float) -> void:
	s.fire_cd = maxf(0.0, s.fire_cd - delta)
	s.gun_cd = maxf(0.0, s.gun_cd - delta)
	s.power_cd = maxf(0.0, s.power_cd - delta)
	s.boost = maxf(0.0, s.boost - delta)
	s.shield = maxf(0.0, s.shield - delta)
	s.protect = maxf(0.0, s.protect - delta)
	s.absorb = maxf(0.0, s.absorb - delta)
	s.hurt = maxf(0.0, s.hurt - delta)
	s.since_hit += delta
	s.emote_t = maxf(0.0, s.emote_t - delta)
	s.punch_cd = maxf(0.0, s.punch_cd - delta)
	s.multi_t = maxf(0.0, s.multi_t - delta)
	s.punch = maxf(0.0, s.punch - delta)
	s.reveal = maxf(0.0, s.reveal - delta)
	s.web = maxf(0.0, s.web - delta)
	s.spider = maxf(0.0, s.spider - delta)
	s.grass = maxf(0.0, s.grass - delta)
	s.flame = maxf(0.0, s.flame - delta)
	s.ring = maxf(0.0, s.ring - delta)
	s.vanish = maxf(0.0, s.vanish - delta)
	s.shock = maxf(0.0, s.shock - delta)
	s.freeze = maxf(0.0, s.freeze - delta)
	if s.hero == Data.SG:
		s.sg_idle += delta
		if s.sg_idle >= Data.SG_IDLE:
			s.sg_stage = 2
	if s.knock.length_squared() > 25.0:
		_push(s, s.knock * delta)
		s.knock *= pow(0.03, delta)
	else:
		s.knock = Vector2.ZERO
	if s.reload > 0.0:
		s.reload = maxf(0.0, s.reload - delta)
		if s.reload == 0.0:
			s.mags[s.weapon()] = mag_max(s, s.weapon())
			if online and not multiplayer.is_server() and s.id == my_id:
				net_reload.rpc_id(1, s.weapon())
	# Slow regeneration after five quiet seconds (not for enemies in survival).
	if is_authority() and s.alive and s.since_hit > 5.0 and not (mode == Data.SURVIVAL and s.bot):
		s.hp = minf(s.max_hp, s.hp + 7.0 * delta)

func _control_player(s: Soldier, delta: float) -> void:
	var inp: Dictionary = hud.read_input(get_global_mouse_position() - (s.pos + Vector2(0, -6)))
	if s.aboard:
		if inp.jet:
			player_jump()
		return
	if inp.aim != Vector2.ZERO:
		s.aim = inp.aim.normalized()
	elif absf(inp.move) > 0.15:
		s.aim = Vector2(signf(inp.move), 0)
	_move(s, inp.move, inp.jet, delta)
	if inp.fire:
		try_fire(s)

func _move(s: Soldier, move: float, jet: bool, delta: float) -> void:
	var speed := MOVE_SPEED * (1.45 if s.boost > 0.0 else 1.0) * (0.75 if s.bot and not s.brute else 1.0) * float(skin_of(s, s.weapon()).get("move", 1.0))
	var pull := _pull_at(s.pos)
	if pull != Vector2.ZERO:
		speed *= 0.3 # hard to move properly near a black hole
	if s.grass > 0.0:
		speed *= 0.7
	var stuck := s.web > 0.0 or s.spider > 0.0 or s.freeze > 0.0
	if stuck:
		speed = 0.0
		jet = false
	s.swim = royale and s.pos.y + HALF.y > Data.ROYALE_WATER + 8.0
	if s.chute:
		speed = Data.ROYALE_CHUTE_SPEED
		jet = false
	elif s.swim:
		speed *= 0.5
	s.vel.x = move_toward(s.vel.x, move * speed, 3200.0 * delta)
	s.vel.y += GRAVITY * delta * (0.18 if s.swim else 1.0)
	if s.swim:
		s.vel.y = clampf(s.vel.y, -170.0 if jet else -40.0, 110.0)
		if jet:
			s.vel.y = move_toward(s.vel.y, -170.0, 1400.0 * delta)
		jet = false
	s.jetting = jet and s.fuel > 0.0 and s.shock <= 0.0
	if s.jetting:
		s.vel.y = maxf(s.vel.y - JET_ACCEL * delta, -JET_MAX)
		if not space:
			s.fuel = maxf(0.0, s.fuel - 30.0 * delta)
		if randf() < 0.5 and not s.hidden():
			_fx("smoke", s.pos + Vector2(-signf(s.aim.x) * 13, 30), Vector2(randf_range(-30, 30), randf_range(70, 140)), 0.45, Color(0.85, 0.85, 0.9, 0.5), 7.0)
	else:
		# on a bottomless map the jetpack refills faster in mid-air
		s.fuel = minf(100.0, s.fuel + (38.0 if s.grounded else (28.0 if falls else 16.0)) * delta)
	s.vel.y = minf(s.vel.y, 700.0 if falls else 900.0)
	if s.chute:
		s.vel.y = minf(s.vel.y, Data.ROYALE_CHUTE_FALL)
	if pull != Vector2.ZERO:
		s.vel.y *= 0.9
	_collide(s, delta)
	if pull != Vector2.ZERO:
		_push(s, pull * delta)

## Axis-separated box collision against the map's solid blocks.
func _collide(s: Soldier, delta: float) -> void:
	var old_x := s.pos.x
	if s.on_drone >= 0: # ride along with the drone underfoot
		for d in drones:
			if d.id == s.on_drone:
				s.pos += d.step
	s.on_drone = -1
	var prev_feet := s.pos.y + HALF.y
	s.pos.x = clampf(s.pos.x + s.vel.x * delta, HALF.x, world.x - HALF.x)
	for r: Rect2 in _near(s.pos.x):
		if _box(s.pos).intersects(r):
			s.pos.x = r.position.x - HALF.x if s.vel.x > 0.0 else r.end.x + HALF.x
			s.vel.x = 0.0
	if royale: # walk up gentle slopes, stop at cliffs
		var rise := s.pos.y + HALF.y - _surface(s.pos.x)
		if rise > 0.0:
			if rise <= 16.0:
				s.pos.y -= rise
			else:
				s.pos.x = old_x
				s.vel.x = 0.0
				var rise2 := s.pos.y + HALF.y - _surface(s.pos.x)
				if rise2 > 0.0:
					s.pos.y -= rise2
	var was_grounded := s.grounded
	s.grounded = false
	s.pos.y += s.vel.y * delta
	for r: Rect2 in _near(s.pos.x):
		if _box(s.pos).intersects(r):
			if s.vel.y > 0.0:
				s.pos.y = r.position.y - HALF.y
				s.grounded = true
			else:
				s.pos.y = r.end.y + HALF.y
			s.vel.y = 0.0
	if royale:
		var ground := _surface(s.pos.x)
		var feet := s.pos.y + HALF.y
		if feet >= ground and s.vel.y >= 0.0:
			s.pos.y = ground - HALF.y
			s.vel.y = 0.0
			s.grounded = true
		elif feet > ground:
			s.pos.y = ground - HALF.y
		elif was_grounded and s.vel.y >= 0.0 and ground - feet <= 14.0 and not s.jetting:
			s.pos.y = ground - HALF.y # follow the slope downhill
			s.vel.y = 0.0
			s.grounded = true
	if not drones.is_empty() and s.vel.y >= 0.0 and not s.grounded:
		for d in drones:
			var deck_y: float = d.pos.y
			var feet2 := s.pos.y + HALF.y
			if absf(s.pos.x - d.pos.x) < DRONE_HALF + HALF.x * 0.5 and feet2 >= deck_y and prev_feet <= deck_y + 10.0:
				s.pos.y = deck_y - HALF.y
				s.vel.y = 0.0
				s.grounded = true
				s.on_drone = d.id
				break
	if royale and s.grounded:
		s.chute = false
	if s.pos.y < HALF.y + 12.0:
		s.pos.y = HALF.y + 12.0
		s.vel.y = maxf(0.0, s.vel.y)
	elif falls and s.pos.y > world.y - HALF.y:
		s.pos.y = HALF.y + 13.0

const DRONE_HALF := 70.0

## Mystery drones drift across the New York skyline. Players can land on them and ride along.
func _update_drones(delta: float) -> void:
	if not Data.MAPS[map_index].get("city", false):
		return
	for i in range(drones.size() - 1, -1, -1):
		var d: Dictionary = drones[i]
		d.life -= delta
		var before: Vector2 = d.pos
		d.pos = Vector2(before.x + d.vel.x * delta, d.base_y + sin(clock * 0.8 + d.id) * 28.0)
		d.step = d.pos - before
		if d.life <= 0.0 or d.pos.x < 2000.0 or d.pos.x > world.x - 500.0:
			drones.remove_at(i)
	if online and not is_authority():
		return
	_drone_timer -= delta
	if _drone_timer <= 0.0 and drones.size() < 2:
		_drone_timer = randf_range(30.0, 55.0)
		var from_left := randf() < 0.5
		_drone_id += 1
		var x := randf_range(4500.0, world.x - 2500.0)
		var base_y := randf_range(760.0, 1250.0)
		drones.append({"id": _drone_id, "pos": Vector2(x, base_y), "base_y": base_y, "vel": Vector2(110.0 if from_left else -110.0, 0), "life": 70.0, "step": Vector2.ZERO})

func _bush_at(p: Vector2) -> bool:
	var first := 0
	if royale:
		for room: Rect2 in houses:
			if room.has_point(p):
				return true
		if p.x < 0.0:
			return false
		first = _bush_xs.bsearch(p.x - 30.0) # island bushes are sorted by x
	for i in range(first, bushes.size()):
		var b: Vector2 = bushes[i]
		if royale and b.x >= p.x + 30.0:
			break
		if bush_burn[i] <= 0.0 and absf(p.x - b.x) < 30.0 and absf(p.y + HALF.y - b.y) < 22.0:
			return true
	return false

var _burn_active := false

func _burn_bush(i: int) -> void:
	_burn_active = true
	if bush_burn[i] < Data.GRASS_REGROW - 0.5:
		for k in range(6):
			_fx("fire", bushes[i] + Vector2(randf_range(-22, 22), randf_range(-34, -4)), Vector2(randf_range(-30, 30), randf_range(-120, -50)), randf_range(0.4, 0.8), Color("#ff9a2e"), randf_range(14, 26))
	bush_burn[i] = Data.GRASS_REGROW

## Burns every bush within `reach` of the point.
func _burn_near(at: Vector2, reach: float) -> void:
	for i in range(bushes.size()):
		if bush_burn[i] < Data.GRASS_REGROW - 0.5 and (bushes[i] + Vector2(0, -20)).distance_to(at) < reach:
			_burn_bush(i)

## Velocity added by nearby black holes.
func _pull_at(p: Vector2) -> Vector2:
	var total := Vector2.ZERO
	for z in zones:
		if z.kind != Data.HOLE:
			continue
		var to: Vector2 = z.pos - p
		var dist := to.length()
		if dist < Data.HOLE_RADIUS and dist > 6.0:
			total += to / dist * minf(260.0 + 460.0 * (1.0 - dist / Data.HOLE_RADIUS), dist * 9.0)
	return total

func _push(s: Soldier, offset: Vector2) -> void:
	for axis in [Vector2(offset.x, 0), Vector2(0, offset.y)]:
		var next: Vector2 = s.pos + axis
		if next.x < HALF.x or next.x > world.x - HALF.x or next.y < HALF.y + 12.0 or next.y > world.y - HALF.y:
			continue
		var box := _box(next)
		if not _near(next.x).any(func(r: Rect2): return box.intersects(r)) and not (royale and next.y + HALF.y > _surface(next.x)):
			s.pos = next

func _box(p: Vector2) -> Rect2:
	return Rect2(p - HALF, HALF * 2.0)

func solid_at(p: Vector2) -> bool:
	if royale and p.y >= Royale.ground(terrain, p.x):
		return true
	for r: Rect2 in _near(p.x):
		if r.has_point(p):
			return true
	return false

const _NONE: Array = []

## Solids that could touch something at this x. A big island has hundreds, so they are bucketed.
func _near(x: float) -> Array:
	if _buckets.is_empty():
		return solids
	return _buckets.get(clampi(int(x / BUCKET), 0, int(world.x / BUCKET)), _NONE)

func _build_buckets() -> void:
	_buckets.clear()
	for r: Rect2 in solids:
		for col in range(maxi(0, int((r.position.x - 40.0) / BUCKET)), int((r.end.x + 40.0) / BUCKET) + 1):
			if not _buckets.has(col):
				_buckets[col] = []
			_buckets[col].append(r)

## Highest ground within the width of a soldier standing at x.
func _surface(x: float) -> float:
	return minf(Royale.ground(terrain, x), minf(Royale.ground(terrain, x - 9.0), Royale.ground(terrain, x + 9.0)))

func line_clear(a: Vector2, b: Vector2) -> bool:
	var steps := int(a.distance_to(b) / 20.0) + 1
	for i in range(1, steps):
		if solid_at(a.lerp(b, float(i) / steps)):
			return false
	return true

## Difficulty settings of a bot: battle royale bots carry their own tier.
func _diff(s: Soldier) -> Dictionary:
	if s != null and s.tier >= 0:
		return Data.ROYALE_TIERS[s.tier]
	return Data.DIFFICULTY[difficulty]

func enemies(a: Soldier, b: Soldier) -> bool:
	if a.id == b.id:
		return false
	if mode == Data.ROYALE:
		return squad <= 1 or a.team != b.team
	return mode == Data.DEATHMATCH or a.team != b.team

# ---------------------------------------------------------------- actions

## The weapon skin a soldier has equipped for weapon w ({} when none). Skin power counts in every mode, online too.
## Added to a weapon id to draw its equipped skin: the skin base plus the colour variant in hundreds.
func _skin_code(s: Soldier) -> int:
	var sk := skin_of(s, s.weapon())
	if sk.is_empty():
		return 0
	return Art.SKIN_BASE + int(sk.get("v", 0)) * 100

func skin_of(s: Soldier, w: int) -> Dictionary:
	if s.bot or not s.skins.has(str(w)):
		return {}
	for k: Dictionary in Data.SKINS:
		if k.id == s.skins[str(w)] and k.weapon == w:
			return k
	return {}

## Show the equipped emote above the player (cosmetic, everyone sees it).
func play_emote(s: Soldier) -> void:
	if emote_id == "" or s.emote_t > 1.0:
		return
	_show_emote(s.id, emote_id)
	if online:
		if multiplayer.is_server():
			net_emote.rpc(s.id, emote_id)
		else:
			net_emote_req.rpc_id(1, emote_id)

func emote_label() -> String:
	for e: Dictionary in Data.EMOTES:
		if e.id == emote_id:
			return e.name
	return "EMOTE"

func _show_emote(sid: int, id: String) -> void:
	var s: Soldier = soldiers.get(sid)
	if s != null and s.alive:
		s.emote = id
		s.emote_len = 4.5 if id == "dance" else 2.6
		s.emote_t = s.emote_len

@rpc("any_peer", "call_remote", "reliable")
func net_emote_req(id: String) -> void:
	var s := _sender()
	if s == null or not Data.EMOTES.any(func(e: Dictionary): return e.id == id):
		return
	_show_emote(s.id, id)
	for peer in multiplayer.get_peers():
		if peer != s.id:
			net_emote.rpc_id(peer, s.id, id)

@rpc("authority", "call_remote", "reliable")
func net_emote(sid: int, id: String) -> void:
	_show_emote(sid, id)

func try_fire(s: Soldier) -> void:
	if not s.alive or over or s.fire_cd > 0.0 or s.reload > 0.0 or s.flame > 0.0 or s.freeze > 0.0:
		return
	var w := s.weapon()
	if s.mags[w] <= 0:
		start_reload(s)
		return
	var data: Dictionary = Data.WEAPONS[w]
	s.mags[w] -= 1
	s.protect = 0.0
	s.fire_cd = data.delay * (0.65 if s.boost > 0.0 else 1.0) * (1.15 if is_dual(s, w) else 1.0) / float(skin_of(s, w).get("rate", 1.0))
	if s.bot:
		s.fire_cd *= _diff(s).fire_scale
	var origin := s.pos + Vector2(0, -6)
	var seed_value := randi()
	_spawn_shot(s.id, origin, s.aim, w, seed_value)
	if s.id == my_id:
		shake = maxf(shake, 6.0 if w in [Data.SHOTGUN, Data.SNIPER, Data.ROCKET, Data.AWM, Data.SPAS, Data.DEAGLE, Data.M1887] else (0.0 if Data.WEAPONS[w].has("stream") else float(Data.WEAPONS[w].get("kick", 2.0))))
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
	if soldiers.has(owner_id):
		soldiers[owner_id].grass = 0.0 # attacking ends the disguise
		soldiers[owner_id].reveal = Data.REVEAL_TIME
	if data.has("stream"):
		_spawn_stream(owner_id, origin, dir, w)
		return
	var twin: bool = soldiers.has(owner_id) and is_dual(soldiers[owner_id], w)
	for i in range(data.pellets):
		var d := dir.rotated(rng.randf_range(-data.spread, data.spread))
		bullets.append({"pos": origin + d * 14.0, "from": origin + d * 14.0, "vel": d * data.speed, "owner": owner_id, "weapon": w, "life": 0.45 if w in [Data.SHOTGUN, Data.SPAS, Data.M1887] else 1.6})
		if twin: # the second pistol fires beside the first
			var d2 := dir.rotated(rng.randf_range(-data.spread, data.spread))
			bullets.append({"pos": origin + d2 * 14.0 + dir.orthogonal() * 9.0, "vel": d2 * data.speed, "owner": owner_id, "weapon": w, "life": 1.6})
	_fx("flash", muzzle, dir, 0.08, data.color, (26.0 if w == Data.AK47 else 19.0) if w in [Data.PISTOL, Data.ASSAULT, Data.UZI, Data.MP5, Data.AK47, Data.P90, Data.MP40] else 30.0)
	_fx("smoke", muzzle, dir * 60.0, 0.3, Color(0.9, 0.9, 0.9, 0.35), 6.0)
	if w != Data.ROCKET and w != Data.ARC:
		_fx("casing", origin + dir * 8.0, Vector2(-signf(dir.x) * randf_range(60, 130), randf_range(-220, -140)), 0.8, Color("#e8b84a"), 3.0)
	_sound("shot%d" % w, origin)

## Flamethrower and laser: instant damage along a line, no bullets.
func _spawn_stream(owner_id: int, origin: Vector2, dir: Vector2, w: int) -> void:
	var data: Dictionary = Data.WEAPONS[w]
	var shooter: Soldier = soldiers.get(owner_id)
	var scale := 1.0
	if shooter != null and shooter.bot:
		scale = _diff(shooter).damage_scale
	_stream_tick += 1
	if _stream_tick % 4 == 0:
		_sound("flame" if data.stream == 1 else "laser", origin)
	if data.stream == 1:
		var start := origin + dir * 26.0
		for k in range(2):
			var side := dir.orthogonal() * randf_range(-45, 45)
			_fx("fire", start, dir * randf_range(550, 800) + side, randf_range(0.28, 0.45), Color("#ff9a2e"), randf_range(14, 26))
		for i in range(bushes.size()):
			var closest := Geometry2D.get_closest_point_to_segment(bushes[i] + Vector2(0, -20), start, start + dir * Data.FLAME_RANGE)
			if closest.distance_to(bushes[i] + Vector2(0, -20)) < 46.0 and line_clear(start, closest):
				_burn_bush(i)
		if not is_authority() or over:
			return
		for other: Soldier in soldiers.values():
			if not other.alive or (shooter != null and not enemies(shooter, other)) or other.id == owner_id:
				continue
			var to := other.pos - origin
			var dist := to.length()
			if dist < Data.FLAME_RANGE and (dist < 40.0 or to.normalized().dot(dir) > 0.92) and line_clear(origin, other.pos):
				_drain(other, lerpf(data.damage * 1.1, 0.8, clampf(dist / Data.FLAME_RANGE, 0.0, 1.0)) * scale, owner_id, "FLAMER")
		return
	# laser: walk the ray to the first thing it touches
	var end := origin + dir * Data.LASER_RANGE
	var hit_id := 0
	var step := dir * 12.0
	var at := origin + dir * 20.0
	var travelled := 20.0
	while travelled < Data.LASER_RANGE:
		if solid_at(at):
			end = at
			break
		var found := false
		for other: Soldier in soldiers.values():
			if other.alive and other.id != owner_id and (shooter == null or enemies(shooter, other)) and Rect2(other.pos - Vector2(15, 34) * other.hit_scale - Vector2(0, 5), Vector2(30, 68) * other.hit_scale).has_point(at):
				hit_id = other.id
				found = true
				break
		if found:
			end = at
			break
		travelled += 12.0
		at += step
	beams.append({"from": origin + dir * 30.0, "to": end, "life": 0.07})
	_burn_along(origin, end)
	_spark(end, data.color, 2)
	if is_authority() and not over:
		if hit_id != 0:
			_drain(soldiers[hit_id], data.damage * scale, owner_id, "LASER")
		else:
			for wall in walls:
				if wall.rect.grow(2.0).has_point(end):
					_hit_wall(wall.id, data.damage)
					break

func _burn_along(a: Vector2, b: Vector2) -> void:
	for i in range(bushes.size()):
		if bush_burn[i] < Data.GRASS_REGROW - 0.5:
			var spot: Vector2 = bushes[i] + Vector2(0, -20)
			if Geometry2D.get_closest_point_to_segment(spot, a, b).distance_to(spot) < 34.0:
				_burn_bush(i)

## Every kind of gun has its own reload sound.
func reload_key(w: int) -> String:
	if w in [Data.PISTOL, Data.DEAGLE, Data.UZI]:
		return "reload_pistol"
	if w in [Data.SHOTGUN, Data.SPAS, Data.M1887]:
		return "reload_pump"
	if w in [Data.SNIPER, Data.AWM]:
		return "reload_bolt"
	if w in [Data.ROCKET, Data.MINIGUN, Data.FLAMER, Data.LASER, Data.ARC]:
		return "reload_heavy"
	if w == Data.AK47:
		return "reload_ak"
	if w == Data.MP40:
		return "reload_mp40"
	return "reload_rifle"

func start_reload(s: Soldier) -> void:
	var w := s.weapon()
	if s.reload > 0.0 or s.mags[w] >= mag_max(s, w):
		return
	s.reload = Data.WEAPONS[w].reload * float(skin_of(s, w).get("reload", 1.0))
	if s.id == my_id:
		_sound(reload_key(w), s.pos)

func swap_weapon(s: Soldier) -> void:
	s.slot = 1 - s.slot
	s.reload = 0.0
	s.fire_cd = maxf(s.fire_cd, 0.2)
	if s.mags[s.weapon()] <= 0:
		start_reload(s)

func throw_grenade(s: Soldier) -> void:
	if not s.alive or over or s.flame > 0.0 or s.freeze > 0.0 or s.nade_count(s.nade) <= 0:
		return
	var type := s.nade
	_use_nade(s, type)
	var origin := s.pos + Vector2(0, -14)
	var vel := s.aim * 620.0 + Vector2(0, -170)
	if type == Data.SPIDER:
		vel = s.aim * 700.0 # runs straight along the aim
	if type == Data.ICE: # not thrown: the wall rises in front of you
		if is_authority():
			_build_wall(s)
		else:
			net_throw.rpc_id(1, origin, vel, type)
		return
	_spawn_grenade(s.id, origin, vel, type)
	if online:
		if multiplayer.is_server():
			net_grenade.rpc(s.id, origin, vel, type)
		else:
			net_throw.rpc_id(1, origin, vel, type)

## The separate ICE WALL button: raises a wall without changing the grenade you have selected.
func place_ice_wall(s: Soldier) -> void:
	if s.extras[3] <= 0 or not s.alive or over:
		return
	var keep := s.nade
	s.nade = Data.ICE
	throw_grenade(s)
	s.nade = keep if keep != Data.ICE and s.nade_count(keep) > 0 else Data.FRAG

func _use_nade(s: Soldier, type: int) -> void:
	match type:
		Data.FRAG: s.grenades -= 1
		Data.SMOKE: s.smokes -= 1
		Data.HOLE: s.holes -= 1
		_: s.extras[type - Data.SENSOR] -= 1
	if s.nade_count(s.nade) <= 0:
		s.nade = Data.FRAG

## Selects the next grenade type the soldier actually carries.
func cycle_nade(s: Soldier) -> void:
	for step in range(1, Data.NADE_NAMES.size() + 1):
		var type := (s.nade + step) % Data.NADE_NAMES.size()
		if type == Data.FRAG or s.nade_count(type) > 0:
			s.nade = type
			return

func select_nade(s: Soldier, type: int) -> void:
	if type == Data.FRAG or s.nade_count(type) > 0:
		s.nade = type

func _spawn_grenade(owner_id: int, origin: Vector2, vel: Vector2, type: int) -> void:
	if soldiers.has(owner_id):
		soldiers[owner_id].grass = 0.0
		soldiers[owner_id].reveal = Data.REVEAL_TIME
	var fuse: float = {Data.FRAG: 1.7, Data.WEB: 1.1, Data.SENSOR: 4.0, Data.SPIDER: 4.0}.get(type, 1.3)
	grenades.append({"pos": origin, "vel": vel, "owner": owner_id, "fuse": fuse, "type": type, "stuck": false})

## Nearest enemy close enough to hit by hand, or null.
func punch_target(s: Soldier, reach := Data.PUNCH_RANGE) -> Soldier:
	var best: Soldier = null
	var best_dist := reach
	for other: Soldier in soldiers.values():
		if other.alive and enemies(s, other) and not other.hidden():
			var dist := s.pos.distance_to(other.pos)
			if dist <= best_dist and line_clear(s.pos, other.pos):
				best = other
				best_dist = dist
	return best

func try_punch(s: Soldier) -> void:
	if s == null or not s.alive or over or s.punch_cd > 0.0 or s.flame > 0.0:
		return
	var target := punch_target(s, Data.MELEE[s.melee].reach)
	var dir: Vector2 = (target.pos - s.pos).normalized() if target != null and target.pos != s.pos else s.aim
	_swing(s, dir)
	if is_authority():
		_resolve_punch(s, dir, Data.MELEE[s.melee].reach)
		if online:
			net_punched.rpc(s.id, dir)
	else:
		net_punch.rpc_id(1, dir)

func _swing(s: Soldier, dir: Vector2) -> void:
	s.punch_cd = Data.MELEE[s.melee].delay
	s.punch = Data.PUNCH_TIME
	s.punch_dir = dir
	s.grass = 0.0
	s.reveal = Data.REVEAL_TIME
	s.protect = 0.0
	_sound("swing", s.pos)
	if s.melee > 0:
		_fx("ring", s.pos + dir * 40.0, Vector2.ZERO, 0.18, Color(1, 1, 1, 0.6), 34.0)

## Host only: the fist lands on the closest enemy in front of the puncher.
func _resolve_punch(s: Soldier, dir: Vector2, reach: float) -> void:
	var best: Soldier = null
	var best_dist := reach
	for other: Soldier in soldiers.values():
		if not other.alive or not enemies(s, other):
			continue
		var to: Vector2 = other.pos - s.pos
		if to.length() <= best_dist and to.normalized().dot(dir) > 0.2 and line_clear(s.pos, other.pos):
			best = other
			best_dist = to.length()
	if best == null:
		return
	var damage: float = Data.MELEE[s.melee].damage
	if s.bot:
		damage *= _diff(s).damage_scale
	var at: Vector2 = best.pos + Vector2(0, -8)
	_spark(at, Color("#fff3b0"), 10)
	_sound("punch", at)
	if online:
		net_smack.rpc(at)
	damage_soldier(best, damage, s.id, "PUNCH" if s.melee == 0 else str(Data.MELEE[s.melee].name))

@rpc("any_peer", "call_remote", "reliable")
func net_punch(dir: Vector2) -> void:
	var s := _sender()
	if s == null or not s.alive or over or s.punch_cd > 0.2 or s.flame > 0.5 or s.freeze > 0.5 or not dir.is_finite():
		return
	dir = dir.normalized()
	_swing(s, dir)
	_resolve_punch(s, dir, float(Data.MELEE[s.melee].reach) + 40.0) # allow for network delay
	for peer in multiplayer.get_peers():
		if peer != s.id:
			net_punched.rpc_id(peer, s.id, dir)

@rpc("authority", "call_remote", "reliable")
func net_punched(id: int, dir: Vector2) -> void:
	if running and soldiers.has(id):
		_swing(soldiers[id], dir)

@rpc("authority", "call_remote", "reliable")
func net_smack(at: Vector2) -> void:
	if running:
		_spark(at, Color("#fff3b0"), 10)
		_sound("punch", at)

# ---------------------------------------------------------------- scope

## Tapping the scope steps 1x, 2x ... up to the limit of the weapon in hand.
func cycle_scope() -> void:
	var s := me()
	if s == null or not s.alive:
		return
	scope = scope % int(Data.SCOPE_MAX[s.weapon()]) + 1
	_sound("reload", s.pos)

## Measured from Mini Militia screenshots: a soldier is about 16% of the screen height at 1x and the
## view zooms out in even steps, so the soldier is 0.9, 0.8 ... 0.4 of that size at 2x ... 7x.
const ZOOM_1X := 1.4
func scope_zoom(level: int) -> float:
	return ZOOM_1X * (1.0 - (clampi(level, 1, 7) - 1) * 0.1)

func use_power(s: Soldier) -> void:
	if not s.alive or over or s.power_cd > 0.0 or s.freeze > 0.0:
		return
	if s.hero == Data.PHANTOM: # dash: step along the aim and stop before walls
		for i in range(22):
			var next := s.pos + s.aim * 11.0
			var blocked := next.x < HALF.x or next.x > world.x - HALF.x or next.y < HALF.y or (not falls and next.y > world.y)
			for r: Rect2 in solids:
				blocked = blocked or _box(next).intersects(r)
			if blocked:
				break
			s.pos = next
	var origin := s.pos + Vector2(0, -6)
	_apply_power(s, origin, s.aim)
	if online:
		if multiplayer.is_server():
			net_powered.rpc(s.id, origin, s.aim)
		else:
			net_power.rpc_id(1, origin, s.aim)

func _apply_power(s: Soldier, origin: Vector2, dir: Vector2) -> void:
	s.power_cd = Data.HEROES[s.hero].cooldown if s.hero != Data.GABA else float(Data.GABA_LEVELS[s.hero_lvl - 1].cooldown)
	match s.hero:
		Data.VIPER: s.boost = 4.0
		Data.TITAN: s.shield = 4.0
		Data.PHANTOM: s.protect = 0.4
		Data.MEDIC:
			if is_authority():
				s.hp = minf(s.max_hp, s.hp + 50.0)
		Data.WU: s.grass = Data.GRASS_TIME
		Data.ORI: s.flame = Data.FLAME_TIME
		Data.LUKE: s.ring = Data.RING_TIME
		Data.INVI: s.vanish = Data.VANISH_TIME
		Data.GON: orbs.append({"pos": origin + dir * 24.0, "vel": dir * 850.0, "owner": s.id, "life": 1.1})
		Data.AVA: _throw_alcohol(s, origin, dir)
		Data.RISH: s.absorb = Data.RISH_TIME
		Data.GABA: _freeze_blast(s)
		Data.SG:
			var kind := s.sg_stage
			var speed: float = [Data.SG_RED_SPEED, Data.SG_YELLOW_SPEED, Data.SG_ORANGE_SPEED][kind]
			sg_balls.append({"pos": origin + dir * 30.0, "vel": dir * speed, "owner": s.id, "kind": kind, "dist": 0.0})
			s.sg_idle = 0.0
			s.sg_stage = 1 if kind == 0 else 0
	_fx("ring", s.pos, Vector2.ZERO, 0.35, Data.HEROES[s.hero].color, 60.0)
	if s.hero in [Data.WU, Data.INVI]:
		for i in range(10):
			_fx("smoke", s.pos, Vector2.from_angle(randf() * TAU) * randf_range(30, 120), 0.5, Color(0.9, 0.95, 0.9, 0.7), 16.0)
	_sound("power", s.pos)

## GABA: a wave of ice sweeps out and every enemy inside it is frozen solid.
func _freeze_blast(s: Soldier) -> void:
	var lv: Dictionary = Data.GABA_LEVELS[s.hero_lvl - 1]
	var radius: float = float(lv.meters) * Data.METER
	freeze_waves.append({"pos": s.pos + Vector2(0, -6), "max": radius, "t0": clock})
	for o: Soldier in soldiers.values():
		if o == s or not o.alive or o.aboard or not enemies(s, o) or o.pos.distance_to(s.pos) > radius:
			continue
		o.freeze = float(lv.time)
		o.vel.x = 0.0
		o.knock = Vector2.ZERO
		o.grass = 0.0
		for i in range(10):
			_fx("smoke", o.pos, Vector2.from_angle(randf() * TAU) * randf_range(40, 160), 0.6, Color(0.7, 0.92, 1.0, 0.8), 14.0)

	_sound("ice", s.pos)

## What the power button says for this soldier (SG changes between three powers).
func power_label(s: Soldier) -> String:
	if s.hero == Data.SG:
		return ["RED", "YELLOW", "SUPREME"][s.sg_stage]
	return Data.HEROES[s.hero].ability

## Shove a soldier. Each player's own device moves them, bots move on the host.
func _knock(s: Soldier, v: Vector2) -> void:
	if not online or s.id == my_id or (s.bot and is_authority()):
		s.knock = v

## SG's energy balls. Red and yellow stop on walls; the supreme orange ball goes through everything.
func _update_sg(delta: float) -> void:
	for i in range(sg_balls.size() - 1, -1, -1):
		var b: Dictionary = sg_balls[i]
		var shooter: Soldier = soldiers.get(b.owner)
		var limit: float = [Data.SG_RED_RANGE, Data.SG_YELLOW_RANGE, Data.SG_ORANGE_RANGE][b.kind]
		var step: Vector2 = b.vel * delta
		var done := false
		for part in range(4):
			b.pos += step * 0.25
			b.dist += step.length() * 0.25
			if b.pos.x < 0.0 or b.pos.x > world.x or b.pos.y < 0.0 or b.pos.y > world.y or b.dist >= limit:
				done = true
			elif b.kind != 2 and solid_at(b.pos):
				done = true
			for s: Soldier in soldiers.values():
				if not s.alive or s.aboard or s.id == b.owner or (shooter != null and not enemies(shooter, s)):
					continue
				var d: float = s.pos.distance_to(b.pos)
				if b.kind != 2 and d < 38.0:
					done = true
				elif b.kind == 2 and d < Data.SG_ORANGE_REPEL: # thrown out of its way
					var away: Vector2 = (s.pos - b.pos).normalized() if d > 1.0 else Vector2.UP
					_knock(s, away * 1500.0 + Vector2(0, -250))
			if done:
				break
		var colour: Color = [Color("#ff3b30"), Color("#ffd23f"), Color("#ff8a1f")][b.kind]
		_fx("spark", b.pos, Vector2.from_angle(randf() * TAU) * randf_range(60, 200), 0.3, colour, 3.0)
		if b.kind == 2 and randf() < 0.6:
			_fx("fire", b.pos + Vector2.from_angle(randf() * TAU) * 20.0, Vector2.from_angle(randf() * TAU) * 120.0, 0.35, Color("#ff9a2e"), 22.0)
		if done:
			_sg_burst(b)
			sg_balls.remove_at(i)

func _sg_burst(b: Dictionary) -> void:
	var shooter: Soldier = soldiers.get(b.owner)
	var mine := me()
	if b.kind == 0: # red: push everyone close away
		_fx("ring", b.pos, Vector2.ZERO, 0.4, Color("#ff3b30"), Data.SG_RED_RADIUS)
		_fx("flash", b.pos, Vector2.ZERO, 0.2, Color("#ff8a7a"), 120.0)
		_spark(b.pos, Color("#ff5a4a"), 16)
		_sound("boom", b.pos)
		for s: Soldier in soldiers.values():
			var d := s.pos.distance_to(b.pos)
			if not s.alive or s.aboard or s.id == b.owner or d > Data.SG_RED_RADIUS or (shooter != null and not enemies(shooter, s)):
				continue
			var away: Vector2 = (s.pos - b.pos).normalized() if d > 1.0 else Vector2.UP
			_knock(s, away * 2000.0 + Vector2(0, -350))
			if is_authority():
				damage_soldier(s, Data.SG_RED_DAMAGE, b.owner, "RED")
	elif b.kind == 1: # yellow: a pulling black hole
		_fx("ring", b.pos, Vector2.ZERO, 0.3, Color("#ffd23f"), 120.0)
		if is_authority():
			if online:
				net_zone.rpc(Data.HOLE, b.pos, b.owner)
			net_zone(Data.HOLE, b.pos, b.owner)
	else: # supreme orange: a huge blast
		_sound("boom", b.pos)
		for k in range(3):
			_fx("ring", b.pos, Vector2.ZERO, 0.35 + k * 0.18, Color("#ffa23a"), Data.SG_ORANGE_RADIUS * (0.45 + k * 0.28))
		_fx("flash", b.pos, Vector2.ZERO, 0.35, Color("#ffe0a0"), 420.0)
		for k in range(28):
			var out := Vector2.from_angle(randf() * TAU) * randf_range(80, 700)
			_fx("fire", b.pos + out * 0.1, out, randf_range(0.4, 0.9), Color("#ff9a2e"), randf_range(26, 60))
		_spark(b.pos, Color("#ffcf6b"), 30)
		if mine != null:
			shake = maxf(shake, 22.0 * clampf(1.2 - mine.pos.distance_to(b.pos) / 1400.0, 0.0, 1.0))
		for s: Soldier in soldiers.values():
			var d := s.pos.distance_to(b.pos)
			if not s.alive or s.aboard or s.id == b.owner or d > Data.SG_ORANGE_RADIUS or (shooter != null and not enemies(shooter, s)):
				continue
			var away: Vector2 = (s.pos - b.pos).normalized() if d > 1.0 else Vector2.UP
			_knock(s, away * (2400.0 - 1200.0 * d / Data.SG_ORANGE_RADIUS) + Vector2(0, -300))
			if is_authority():
				var scale := 1.0
				if shooter != null and shooter.bot:
					scale = _diff(shooter).damage_scale
				damage_soldier(s, lerpf(Data.SG_ORANGE_DAMAGE, Data.SG_ORANGE_DAMAGE * 0.35, d / Data.SG_ORANGE_RADIUS) * scale, b.owner, "SUPREME ORANGE")

## G-ON's shock ball. Only the authority decides whether it hit.
func _update_orbs(delta: float) -> void:
	for i in range(orbs.size() - 1, -1, -1):
		var o: Dictionary = orbs[i]
		o.life -= delta
		var dead: bool = o.life <= 0.0
		var shooter: Soldier = soldiers.get(o.owner)
		var step: Vector2 = o.vel * delta
		for part in range(4):
			if dead:
				break
			o.pos += step * 0.25
			if solid_at(o.pos):
				dead = true
				break
			for s: Soldier in soldiers.values():
				if s.alive and s.id != o.owner and (shooter == null or enemies(shooter, s)) and s.pos.distance_to(o.pos) < 40.0:
					dead = true
					if is_authority() and s.protect <= 0.0 and not over:
						if online:
							net_shocked.rpc(s.id, o.owner)
						net_shocked(s.id, o.owner)
					break
		if dead:
			_spark(o.pos, Color("#fff27a"), 12)
			orbs.remove_at(i)

@rpc("authority", "call_remote", "reliable")
func net_shocked(id: int, by: int) -> void:
	var s: Soldier = soldiers.get(id)
	if s == null or not s.alive:
		return
	s.shock = Data.SHOCK_TIME
	s.shocked_by = by
	s.jetting = false
	_sound("hit", s.pos)
	if id == my_id:
		_say("SHOCKED  •  JETPACK OFF", 1.6)

# ---------------------------------------------------------------- ongoing effects

## Damage or healing that happens continuously (authority only).
func _update_effects(delta: float) -> void:
	for s: Soldier in soldiers.values():
		if not s.alive:
			continue
		if s.shock > 0.0:
			_drain(s, Data.SHOCK_DAMAGE * minf(delta, s.shock), s.shocked_by, "SHOCK")
		if s.spider > 0.0:
			_drain(s, Data.SPIDER_DAMAGE * minf(delta, s.spider), s.spider_by, "SPIDER")
		if s.flame > 0.0:
			for other: Soldier in soldiers.values():
				if other.alive and enemies(s, other) and s.pos.distance_to(other.pos) < Data.FLAME_RADIUS and line_clear(s.pos, other.pos):
					var taken := _drain(other, Data.FLAME_DRAIN * delta, s.id, "BLUE FLAME")
					s.hp = minf(s.max_hp, s.hp + taken)
		if s.ring > 0.0:
			for other: Soldier in soldiers.values():
				if other.alive and not enemies(s, other) and s.pos.distance_to(other.pos) < Data.RING_RADIUS:
					other.hp = minf(other.max_hp, other.hp + Data.RING_HEAL * delta)
	for pool in pools:
		if pool.age < pool.delay:
			continue
		var owner_p: Soldier = soldiers.get(pool.owner)
		_burn_near(pool.pos, Data.AVA_FLAME_HALF + 30.0)
		for other: Soldier in soldiers.values():
			if not other.alive or other.aboard or (owner_p != null and not enemies(owner_p, other)):
				continue
			if absf(other.pos.x - pool.pos.x) < Data.AVA_FLAME_HALF and other.pos.y > pool.pos.y - Data.AVA_FLAME_HEIGHT - 30.0 and other.pos.y < pool.pos.y + 60.0:
				_drain(other, Data.AVA_FLAME_DAMAGE * delta, pool.owner, "ALCOHOL FIRE")
	for w in walls.duplicate():
		w.life -= delta
		if w.life <= 0.0:
			_hit_wall(w.id, 9999.0)
	for z in zones.duplicate():
		if z.kind != Data.SENSOR and z.kind != Data.SPIDER or z.age < 0.6:
			continue
		var owner_s: Soldier = soldiers.get(z.owner)
		var reach: float = Data.SENSOR_RADIUS if z.kind == Data.SENSOR else Data.SPIDER_RADIUS
		var victim: Soldier = null
		for s: Soldier in soldiers.values():
			if s.alive and (owner_s == null or enemies(owner_s, s)) and (s.pos + Vector2(0, 14)).distance_to(z.pos) < reach:
				victim = s
				break
		if victim != null:
			if online:
				net_trap.rpc(z.uid, victim.id)
			net_trap(z.uid, victim.id)
			if victim.spider > 0.0 and online:
				net_spidered.rpc(victim.id, z.owner)
	for z in zones:
		if z.kind != Data.SMOKE:
			continue
		var thrower: Soldier = soldiers.get(z.owner)
		for s: Soldier in soldiers.values():
			if s.alive and s.pos.distance_to(z.pos) < Data.SMOKE_RADIUS and (s.id == z.owner or thrower == null or enemies(thrower, s)):
				_drain(s, Data.SMOKE_DAMAGE * delta, z.owner, "SMOKE")

## Quiet damage over time. Returns how much health was removed.
func _drain(s: Soldier, amount: float, attacker: int, label: String) -> float:
	if not s.alive or s.protect > 0.0 or over:
		return 0.0
	if s.shield > 0.0:
		amount *= 0.2
	if s.absorb > 0.0:
		_absorb_heal(s, amount)
		return 0.0
	amount = minf(amount, s.hp)
	s.hp -= amount
	s.since_hit = 0.0
	s.dot += amount
	if s.dot >= 3.0:
		if online:
			net_hurt.rpc(s.id, s.dot)
		_hurt_feedback(s, s.dot)
		s.dot = 0.0
	if s.hp <= 0.001:
		if online:
			net_died.rpc(s.id, attacker, label)
		net_died(s.id, attacker, label)
		_check_limits()
	return amount

## Smoke clouds and black holes live on every peer; the host creates them.
@rpc("authority", "call_remote", "reliable")
func net_zone(type: int, at: Vector2, owner_id: int) -> void:
	if not running:
		return
	var life: float = {Data.SMOKE: Data.SMOKE_TIME, Data.HOLE: Data.HOLE_TIME, Data.SENSOR: Data.SENSOR_LIFE, Data.SPIDER: Data.SPIDER_LIFE}.get(type, 3.0)
	_zone_count += 1
	zones.append({"kind": type, "pos": at, "owner": owner_id, "life": life, "max": life, "uid": _zone_count, "age": 0.0})
	_sound("boom" if type == Data.HOLE else ("trap" if type >= Data.SENSOR else "reload"), at)

func _update_zones(delta: float) -> void:
	for i in range(zones.size() - 1, -1, -1):
		var z: Dictionary = zones[i]
		z.life -= delta
		z.age += delta
		if z.kind == Data.HOLE and randf() < 0.8:
			var offset := Vector2.from_angle(randf() * TAU) * randf_range(90, 220)
			_fx("spark", z.pos + offset, -offset * 3.4, 0.3, Color("#c58bff"), 3.0)
		if z.life <= 0.0:
			if z.kind == Data.HOLE:
				_fx("ring", z.pos, Vector2.ZERO, 0.35, Color("#c58bff"), 190.0)
			zones.remove_at(i)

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
			if solid_at(b.pos) or b.pos.x < 0 or b.pos.x > world.x or b.pos.y < 0 or b.pos.y > world.y:
				dead = true
				break
			for s: Soldier in soldiers.values():
				if not s.alive or s.aboard or s.id == b.owner or (shooter != null and not enemies(shooter, s)):
					continue
				var half := Vector2(15, 34) * (s.hit_scale if s.hit_scale > 1.0 else (1.4 if s.boss else 1.0))
				if Rect2(s.pos - half - Vector2(0, 5), half * 2.0).has_point(b.pos):
					dead = true
					_spark(b.pos, Color("#ff6b4a"), 5)
					if b.weapon != Data.ROCKET and is_authority():
						var damage: float = Data.WEAPONS[b.weapon].damage
						if shooter != null and shooter.bot:
							damage *= _diff(shooter).damage_scale
						elif shooter != null:
							damage *= float(skin_of(shooter, b.weapon).get("damage", 1.0))
						damage_soldier(s, damage, b.owner, Data.WEAPONS[b.weapon].name)
					break
		if dead:
			if b.weapon == Data.ROCKET:
				_explode(b.pos - b.vel.normalized() * 6.0, b.owner, Data.WEAPONS[Data.ROCKET].damage, "ROCKET")
			elif solid_at(b.pos):
				_spark(b.pos, Color("#e8d9a8"), 3)
				if is_authority():
					for w in walls:
						if w.rect.has_point(b.pos):
							_hit_wall(w.id, Data.WEAPONS[b.weapon].damage)
							break
			if b.weapon == Data.AWM and b.has("from"): # Mini Militia sniper: the shot stays visible as a thin white line
				beams.append({"from": b["from"], "to": b.pos, "life": 0.3, "max": 0.3, "tracer": true})
			bullets.remove_at(i)
		elif b.weapon == Data.ROCKET:
			_fx("smoke", b.pos - b.vel.normalized() * 14.0, Vector2(randf_range(-20, 20), randf_range(-20, 20)), 0.5, Color(0.8, 0.77, 0.72, 0.75), 9.0)

func _update_grenades(delta: float) -> void:
	for i in range(grenades.size() - 1, -1, -1):
		var g: Dictionary = grenades[i]
		g.fuse -= delta
		var sticky: bool = g.type == Data.SENSOR or g.type == Data.SPIDER
		if not g.stuck:
			g.vel.y += GRAVITY * (0.2 if g.type == Data.SPIDER else 0.75) * delta
			var next: Vector2 = g.pos + Vector2(g.vel.x * delta, 0)
			if solid_at(next) or next.x < 0 or next.x > world.x:
				if sticky:
					g.stuck = true
				g.vel.x *= -0.55
			else:
				g.pos = next
			next = g.pos + Vector2(0, g.vel.y * delta)
			if solid_at(next) or next.y < 0:
				if sticky:
					g.stuck = true
				g.vel.y *= -0.45
				g.vel.x *= 0.82
			else:
				g.pos = next
			if g.stuck:
				g.vel = Vector2.ZERO
				g.fuse = minf(g.fuse, 0.3)
			if falls and g.pos.y > world.y:
				g.pos.y = 1.0
		if g.fuse <= 0.0:
			match g.type:
				Data.FRAG:
					_explode(g.pos, g.owner, 95.0, "GRENADE")
				Data.WEB:
					_web_burst(g.pos, g.owner)
				Data.SENSOR, Data.SPIDER:
					if g.stuck and is_authority():
						if online:
							net_zone.rpc(g.type, g.pos, g.owner)
						net_zone(g.type, g.pos, g.owner)
				_:
					if is_authority():
						if online:
							net_zone.rpc(g.type, g.pos, g.owner)
						net_zone(g.type, g.pos, g.owner)
			grenades.remove_at(i)

## The web bomb bursts: every enemy close by is stuck for a few seconds.
func _web_burst(at: Vector2, owner_id: int) -> void:
	_fx("ring", at, Vector2.ZERO, 0.4, Color("#f4f6fa"), Data.WEB_RADIUS)
	for i in range(14):
		_fx("spark", at, Vector2.from_angle(randf() * TAU) * randf_range(120, 360), 0.45, Color("#f4f6fa"), 3.0)
	_sound("web", at)
	if not is_authority() or over:
		return
	var thrower: Soldier = soldiers.get(owner_id)
	for s: Soldier in soldiers.values():
		if s.alive and s.id != owner_id and (thrower == null or enemies(thrower, s)) and s.pos.distance_to(at) < Data.WEB_RADIUS and s.protect <= 0.0:
			if online:
				net_webbed.rpc(s.id)
			net_webbed(s.id)

@rpc("authority", "call_remote", "reliable")
func net_webbed(id: int) -> void:
	var s: Soldier = soldiers.get(id)
	if s != null and s.alive:
		s.web = Data.WEB_TIME
		s.grass = 0.0
		s.vel.x = 0.0
		if id == my_id:
			_say("STUCK IN A WEB", 1.6)

@rpc("authority", "call_remote", "reliable")
func net_spidered(id: int, by: int) -> void:
	var s: Soldier = soldiers.get(id)
	if s != null and s.alive:
		s.spider = Data.SPIDER_TIME
		s.spider_by = by
		s.grass = 0.0
		if id == my_id:
			_say("CAUGHT BY A SPIDER", 1.6)

## A sensor or spider trap went off. The host decides, everyone sees it.
@rpc("authority", "call_remote", "reliable")
func net_trap(uid: int, victim: int) -> void:
	for i in range(zones.size()):
		var z: Dictionary = zones[i]
		if z.uid != uid:
			continue
		zones.remove_at(i)
		if z.kind == Data.SENSOR:
			_explode(z.pos, z.owner, Data.SENSOR_DAMAGE, "SENSOR")
		else:
			_sound("trap", z.pos)
			_spark(z.pos, Color("#c58bff"), 10)
			var s: Soldier = soldiers.get(victim)
			if s != null and s.alive:
				s.spider = Data.SPIDER_TIME
				s.spider_by = z.owner
				if victim == my_id:
					_say("CAUGHT BY A SPIDER", 1.6)
		return

# ---------------------------------------------------------------- ice walls

func _build_wall(s: Soldier) -> void:
	var f := 1.0 if s.aim.x >= 0.0 else -1.0
	var x := s.pos.x + f * 74.0
	var bottom := s.pos.y + HALF.y
	var y := s.pos.y
	while y < s.pos.y + 300.0:
		if solid_at(Vector2(x, y)):
			bottom = y
			break
		y += 4.0
	var rect := Rect2(x - 13.0, bottom - 120.0, 26.0, 120.0)
	for r: Rect2 in solids:
		if rect.intersects(r):
			return
	_wall_count += 1
	var flame: bool = not s.bot and s.skins.get("-1", "") == "flame_wall"
	if online:
		net_wall.rpc(_wall_count, rect, flame)
	net_wall(_wall_count, rect, flame)

@rpc("authority", "call_remote", "reliable")
func net_wall(id: int, rect: Rect2, flame := false) -> void:
	walls.append({"id": id, "rect": rect, "hp": Data.WALL_HP, "life": Data.WALL_LIFE, "flame": flame})
	solids.append(rect)
	_fx("ring", rect.get_center(), Vector2.ZERO, 0.35, Color("#bdeaff"), 70.0)
	for i in range(8):
		_fx("spark", rect.get_center(), Vector2.from_angle(randf() * TAU) * randf_range(60, 200), 0.4, Color("#e4f7ff"), 3.0)
	_sound("ice", rect.get_center())

## Host only.
func _hit_wall(id: int, amount: float) -> void:
	for w in walls:
		if w.id == id:
			var hp: float = w.hp - amount
			if hp <= 0.0:
				if online:
					net_wall_gone.rpc(id)
				net_wall_gone(id)
			else:
				w.hp = hp
				if online:
					net_wall_hp.rpc(id, hp)
			return

@rpc("authority", "call_remote", "reliable")
func net_wall_hp(id: int, hp: float) -> void:
	for w in walls:
		if w.id == id:
			w.hp = hp

@rpc("authority", "call_remote", "reliable")
func net_wall_gone(id: int) -> void:
	for i in range(walls.size()):
		if walls[i].id == id:
			var rect: Rect2 = walls[i].rect
			solids.erase(rect)
			walls.remove_at(i)
			for k in range(10):
				_fx("debris", rect.get_center() + Vector2(randf_range(-10, 10), randf_range(-50, 50)), Vector2(randf_range(-160, 160), randf_range(-260, 0)), randf_range(0.5, 1.0), Color("#bdeaff"), randf_range(4, 9))
			_sound("ice", rect.get_center())
			return

func _explode(at: Vector2, owner_id: int, damage: float, label: String) -> void:
	_fx("ring", at, Vector2.ZERO, 0.3, Color("#ffe3a8"), BLAST_RADIUS)
	_fx("flash", at, Vector2.ZERO, 0.16, Color("#fff0b0"), 130.0)
	for i in range(30 if quality >= 3 else 16):
		var out := Vector2.from_angle(randf() * TAU) * randf_range(20, 240)
		_fx("fire", at + out * 0.12, out, randf_range(0.25, 0.55), Color("#ff9a2e"), randf_range(18, 38))
		_fx("smoke", at + out * 0.2, out * 0.5 + Vector2(0, -40), randf_range(0.7, 1.3), Color(0.22, 0.2, 0.22, 0.65), randf_range(18, 34))
	for i in range(12):
		_fx("debris", at, Vector2.from_angle(randf_range(-PI, 0)) * randf_range(180, 520), randf_range(0.6, 1.1), Color("#3b2f28"), randf_range(3, 7))
	_spark(at, Color("#ffd36b"), 18)
	_scorch(at)
	_burn_near(at, BLAST_RADIUS)
	_sound("boom", at)
	var mine := me()
	if mine != null:
		shake = maxf(shake, 16.0 * clampf(1.0 - mine.pos.distance_to(at) / 700.0, 0.0, 1.0))
	_blast_damage(at, owner_id, damage, label)

func _blast_damage(at: Vector2, owner_id: int, damage: float, label: String) -> void:
	if not is_authority() or over:
		return
	for w in walls.duplicate():
		if w.rect.get_center().distance_to(at) < BLAST_RADIUS + 40.0:
			_hit_wall(w.id, damage * 0.8)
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
			amount *= _diff(shooter).damage_scale
		damage_soldier(s, amount, owner_id, label)

# ---------------------------------------------------------------- rules (authority)

func damage_soldier(s: Soldier, amount: float, attacker: int, label: String) -> void:
	if not s.alive or s.protect > 0.0 or over or s.aboard:
		return
	if s.shield > 0.0:
		amount *= 0.2
	if s.absorb > 0.0:
		_absorb_heal(s, amount)
		return
	if s.hp_floor > 0.0:
		amount = minf(amount, maxf(0.0, s.hp - (s.hp_floor - 1.0)))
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

## Rish's green life: the hit heals him for a share of its damage instead of hurting.
func _absorb_heal(s: Soldier, amount: float) -> void:
	var heal: float = amount * Data.RISH_SHARE
	s.hp = minf(s.max_hp, s.hp + heal)
	s.since_hit = 0.0
	s.dot_heal += heal
	if s.dot_heal >= 3.0 or amount >= 6.0:
		_fx("number", s.pos + Vector2(randf_range(-14, 14), -50), Vector2(randf_range(-25, 25), -110), 0.8, Color("#6bff9a"), maxf(1.0, roundf(s.dot_heal)))
		for i in range(3):
			_fx("fire", s.pos + Vector2(randf_range(-14, 14), randf_range(-30, 0)), Vector2(randf_range(-30, 30), randf_range(-140, -60)), 0.5, Color("#5fe27a"), randf_range(8, 16))
		s.dot_heal = 0.0
	if s.id == my_id:
		_sound("pickup", s.pos)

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
	s.clear_status()
	s.deaths += 1
	s.respawn = 3.0 if brute_id == 0 or s.brute else 7.0
	if s.brute:
		s.respawn = 0.0
	if royale:
		s.respawn = 0.0
		s.chute = false
		alive_count = soldiers.values().filter(func(o: Soldier): return o.alive).size()
		s.place = _groups_alive() + 1
		if squad > 1 and soldiers.values().any(func(o: Soldier): return o.alive and o.team == s.team):
			s.place = _groups_alive()
		if s.id == my_id:
			_say("ELIMINATED  •  #%d  •  SPECTATING" % s.place, 4.0)
	if not s.brute:
		_drop_loot(s)
	var killer: Soldier = soldiers.get(attacker_id)
	s.streak = 0
	s.multi = 0
	if s.id == my_id and killer != null and killer != s and not royale:
		_say("KILLED BY %s  [%s]" % [killer.name.to_upper(), label], 3.0)
	if killer != null and killer != s:
		killer.kills += 1
		_kill_call(killer)
		if mode == Data.TEAM and killer.team < 2:
			team_score[killer.team] += 1
		_kill_feed(killer, s, label)
		if killer.id == my_id:
			_say("YOU GOT " + s.name.to_upper(), 1.2)
			if kill_sound:
				sfx.play("kill", 1.0)
	else:
		_feed_line(s.name + " blew up")
	_spark(s.pos, Color("#ffcf5c"), 14)
	var look := _look(s)
	var worn := Wardrobe.worn(s.look)
	var shoe := Art.boot(worn.shoes, worn.skin)
	var parts := [(Art.rish_head(int(s.look.get("bundle", 0))) if s.hero == Data.RISH else Art.cat_head(int(s.look.get("bundle", 0)))) if s.hero == Data.AVA or s.hero == Data.RISH else Art.head(look[0], look[1], Art.cat_look(worn, s.hero)), Art.torso(look[0], look[1], worn.outfit, worn.skin), Art.pack(), shoe, shoe, Art.gun_texture(s.weapon())]
	for i in range(parts.size()):
		_fx("part", s.pos + Vector2(0, -18 + i * 6), Vector2(randf_range(-190, 190), randf_range(-480, -200)), 1.4, Color.WHITE, randf_range(-11, 11))
		fx[-1].tex = parts[i]
	for i in range(8):
		_fx("smoke", s.pos, Vector2.from_angle(randf() * TAU) * randf_range(30, 110), 0.6, Color(1, 1, 1, 0.6), 16.0)
	_sound("die", s.pos)
	if mode == Data.SURVIVAL:
		if s.bot and s.team == 0 and not story.is_empty():
			s.respawn = 8.0 # a fallen teammate gets back up
		elif s.bot and s.brute:
			s.respawn = 0.0
		elif s.bot:
			enemies_left -= 1
			s.respawn = 0.0
			if randf() < 0.22:
				pickups.append({"pos": _drop_spot(s.pos), "kind": "health", "timer": 0.0, "once": true})
			elif randf() < 0.16:
				pickups.append({"pos": _drop_spot(s.pos), "kind": _roll_special(), "timer": 0.0, "once": true})
		else:
			lives -= 1

## Every mode: a fallen fighter's guns (and spare grenades) land on the ground so anyone can take them.
func _drop_loot(s: Soldier) -> void:
	var added := 0
	for w in s.slots:
		if w != Data.PISTOL:
			pickups.append(_loot_drop(s.pos + Vector2(w * 9 - 40, -6), w))
			added += 1
	if s.grenades > 0:
		pickups.append(_loot_drop(s.pos + Vector2(36, -6), "grenade"))
		added += 1

## A gun or grenade dropped by a dead soldier: it falls to the ground and stays 35 seconds.
func _loot_drop(at: Vector2, kind: Variant) -> Dictionary:
	return {"pos": at, "kind": kind, "timer": 0.0, "once": true, "life": 35.0, "vy": 0.0}

## Falling and expiry of dropped loot (hidden, not removed, so item numbers stay equal on every device).
func _update_drops(delta: float) -> void:
	for p in pickups:
		if not p.has("life") or p.timer > 0.0:
			continue
		p.life -= delta
		if p.life <= 0.0:
			p.timer = 1.0e9
			continue
		if p.get("rest", false):
			continue
		p.vy = minf(p.vy + 1400.0 * delta, 900.0)
		var np: Vector2 = p.pos + Vector2(0, p.vy * delta)
		if solid_at(np + Vector2(0, 24)) or np.y >= world.y - 30.0:
			p.rest = true
			p.vy = 0.0
		else:
			p.pos = np

## Where a dropped item comes to rest: on bottomless maps, the ledge below.
func _drop_spot(at: Vector2) -> Vector2:
	if royale:
		var y := clampf(at.y, 0.0, world.y - 10.0)
		while y < world.y and not solid_at(Vector2(at.x, y)):
			y += 8.0
		return Vector2(at.x, y - 30.0)
	if not falls:
		var gy := clampf(at.y, 0.0, world.y - 10.0)
		var n := 0
		while gy < world.y and not solid_at(Vector2(at.x, gy)) and n < 400:
			gy += 8.0
			n += 1
		return Vector2(at.x, gy - 30.0) if gy < world.y else at
	var best := Vector2(-1, INF)
	for r: Rect2 in solids:
		if at.x >= r.position.x and at.x <= r.end.x and r.position.y >= at.y and r.position.y < best.y:
			best = Vector2(at.x, r.position.y)
	return best - Vector2(0, 30) if best.x >= 0.0 else Data.MAPS[map_index].pickups[0].pos

func _check_limits() -> void:
	if royale:
		_check_royale_end()
		return
	var winner := ""
	if mode == Data.CTF:
		for t in range(2):
			if team_score[t] >= Data.CTF_CAPTURES:
				winner = ["BLUE", "RED"][t] + " TEAM WINS"
	elif mode == Data.TEAM:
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
			board[s.id] = [s.kills, s.deaths, s.place]
		net_finish.rpc(title, board, team_score)
	_show_results(title)

@rpc("authority", "call_remote", "reliable")
func net_finish(title: String, board: Dictionary, teams: Array) -> void:
	for id in board:
		if soldiers.has(id):
			soldiers[id].kills = board[id][0]
			soldiers[id].deaths = board[id][1]
			soldiers[id].place = board[id][2]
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
		if royale:
			var alive_n: int = _groups_alive()
			if s.bot and (not s.alive or alive_n > 1) and s.place > 3:
				continue
			if s.bot and s.alive and alive_n > 1:
				continue
			rows.append({"name": s.name, "kills": s.kills, "deaths": s.deaths, "me": s.id == my_id, "team": s.team, "place": alive_n if s.alive and alive_n > 1 else (1 if s.alive else maxi(1, s.place))})
			continue
		rows.append({"name": s.name, "kills": s.kills, "deaths": s.deaths, "me": s.id == my_id, "team": s.team, "place": 0})
	if royale:
		rows.sort_custom(func(a, b): return a.place < b.place or (a.place == b.place and a.kills > b.kills))
		rows = rows.slice(0, 8)
	else:
		rows.sort_custom(func(a, b): return a.kills > b.kills or (a.kills == b.kills and a.deaths < b.deaths))
	var mine := me()
	if royale and mine != null:
		var squad_won := squad > 1 and _groups_alive() == 1 and soldiers.values().any(func(o: Soldier): return o.alive and o.team == mine.team)
		title = ("SQUAD CHAMPIONS!" if squad > 2 else "DUO CHAMPIONS!") if squad_won and squad > 1 else "CHAMPION!" if mine.alive else "ELIMINATED  •  #%d OF %d" % [mine.place, Data.ROYALE_PLAYERS]
	match_ended.emit({"title": title, "rows": rows, "mode": mode, "wave": wave, "kills": mine.kills if mine else 0, "teams": team_score, "place": mine.place if mine else 0, "story": story, "story_win": title == "LEVEL COMPLETE"})

func _update_rules(delta: float) -> void:
	if royale:
		_update_royale(delta)
		_update_pickups(delta)
		return
	if mode == Data.SURVIVAL and not story.is_empty():
		_update_story(delta)
	elif mode == Data.SURVIVAL:
		_update_survival(delta)
	else:
		time_left = maxf(0.0, time_left - delta)
		if time_left == 0.0:
			_finish(_timeout_title())
			return
		if mode == Data.CTF:
			_update_ctf(delta)
			if over:
				return
	if brute_on and not over:
		_update_brute(delta)
	for s: Soldier in soldiers.values():
		if not s.alive and s.respawn > 0.0:
			s.respawn -= delta
			if s.respawn <= 0.0:
				_respawn(s)
	_update_pickups(delta)
	_update_portals(delta)

func _timeout_title() -> String:
	if mode == Data.TEAM or mode == Data.CTF:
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
	var points: Array = _team_spawns(s.team) if mode == Data.CTF else Data.MAPS[map_index].spawns
	for point: Vector2 in points:
		if not _spawn_ok(point):
			continue # never drop anyone outside the map or inside a wall
		var nearest := 99999.0
		for other: Soldier in soldiers.values():
			if other.alive and enemies(s, other):
				nearest = minf(nearest, point.distance_to(other.pos))
		var score := nearest + randf_range(0.0, 250.0)
		if score > best_score:
			best_score = score
			best = point
	if best_score < 0.0 and not points.is_empty():
		best = points[0]
	if online:
		net_spawn.rpc(s.id, best, s.life + 1)
	net_spawn(s.id, best, s.life + 1)

func _spawn_ok(point: Vector2) -> bool:
	var map: Dictionary = Data.MAPS[map_index]
	var sz: Vector2 = map.get("size", Vector2(99999, 99999))
	if point.x < 20.0 or point.y < 20.0 or point.x > sz.x - 20.0 or point.y > sz.y - 10.0:
		return false
	var body := Rect2(point - Vector2(13, 28), Vector2(26, 56))
	for r: Rect2 in map.get("solids", []):
		if r.intersects(body):
			return false
	return true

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
	s.clear_status()
	s.grenades = 3
	s.smokes = 0
	s.holes = 0
	s.extras = [0, 0, 0, 0]
	s.melee = 0
	s.nade = Data.FRAG
	if id == my_id:
		scope = 1
	s.slots = [Data.ASSAULT, Data.PISTOL]
	s.slot = 0
	s.dual = false
	s.dual_w = -1
	for w in range(Data.WEAPONS.size()):
		s.mags[w] = Data.WEAPONS[w].mag

## Story fights: "thieves" (a few masked cats that hide and shoot) and "robot" (the leader's flying suit, then the thieves join).
func _update_story(delta: float) -> void:
	var player := me()
	if lives <= 0 and not player.alive:
		_finish("MISSION FAILED")
		return
	var boss_robot: Soldier = null
	for id in soldiers.keys():
		var o: Soldier = soldiers[id]
		if o.bot and not o.alive and not (o.team == 0 and not o.robot and not o.brute):
			if o.robot:
				_explode(o.pos, o.id, 0.0, "ROBOT")
				_explode(o.pos + Vector2(-60, 40), o.id, 0.0, "ROBOT")
				_say("THE ROBOT IS DOWN!", 2.5)
				story_robot_down = true
			soldiers.erase(id)
		elif o.robot:
			boss_robot = o
	enemies_left = _story_evil() + maxi(0, int(story.get("count", 0)) - story_spawned if str(story.get("kind", "")) == "soldiers" else 0)
	story_t += delta
	match str(story.get("kind", "")):
		"soldiers":
			if not story_started:
				if story_t > 1.5:
					story_started = true
					for i in range(int(story.get("allies", 0))):
						_spawn_ally(i)
					_say(str(story.get("say", "")), 3.5)
			else:
				story_spawn_t += delta
				var total := int(story.get("count", 10))
				if story_spawned < total and _story_evil() < int(story.get("max_alive", 5)) and story_spawn_t > 1.2:
					story_spawn_t = 0.0
					_spawn_evil(story_spawned)
					story_spawned += 1
				elif story_spawned >= total and _story_evil() == 0:
					_finish("LEVEL COMPLETE")
		"hulk":
			_update_story_hulk()
		"thieves":
			if not story_started:
				if story_t > 1.5:
					story_started = true
					for i in range(int(story.get("count", 3))):
						_spawn_thief(i)
					_say(str(story.get("say", "")), 3.5)
			elif soldiers.size() <= 1:
				_finish("LEVEL COMPLETE")
		"robot":
			if not story_started:
				if story_t > 2.0:
					story_started = true
					_spawn_robot()
					_say(str(story.get("say", "")), 3.5)
			else:
				if not story_half and (story_robot_down or (boss_robot != null and boss_robot.hp < boss_robot.max_hp * 0.5)):
					story_half = true
					for i in range(int(story.get("count", 3))):
						_spawn_thief(i)
					_say("THE THREE THIEVES JOIN THE FIGHT!", 3.0)
				if story_half and soldiers.size() <= 1:
					_finish("LEVEL COMPLETE")

## How many enemy fighters are standing (everyone who is not on the player's team).
func _story_evil() -> int:
	var n := 0
	for o: Soldier in soldiers.values():
		if o.team != 0 and o.alive:
			n += 1
	return n

func _far_spawn() -> Vector2:
	var mine := me()
	var spawns: Array = Data.MAPS[map_index].spawns
	var far: Array = []
	for point: Vector2 in spawns:
		if mine == null or point.distance_to(mine.pos) > 700.0:
			far.append(point)
	if far.is_empty():
		far = spawns
	return far[randi() % far.size()]

## A fully dressed, masked enemy soldier who hunts the player.
func _spawn_evil(i: int) -> void:
	var s := _add_soldier({"id": _next_bot_id, "name": "SOLDIER", "team": 1, "hero": Data.RISH, "look": {"color": 9, "mask": 1}, "bot": true})
	_next_bot_id -= 1
	s.max_hp = float(story.get("hp", 60.0))
	s.hp = s.max_hp
	s.slots.assign([[Data.ASSAULT, Data.UZI, Data.SHOTGUN][i % 3], Data.PISTOL])
	s.power_cd = 99999.0
	var at := _far_spawn()
	s.pos = at
	s.net_pos = at
	s.protect = 0.8

## A masked friendly soldier fighting next to the player.
func _spawn_ally(i: int) -> void:
	var s := _add_soldier({"id": _next_bot_id, "name": "SOLDIER " + str(i + 1), "team": 0, "hero": Data.TITAN, "look": {"color": 4, "mask": 1}, "bot": true})
	_next_bot_id -= 1
	s.max_hp = 100.0
	s.hp = 100.0
	s.slots.assign([Data.ASSAULT, Data.PISTOL])
	s.power_cd = 99999.0
	var mine := me()
	var at: Vector2 = mine.pos + Vector2((i - 1) * 90.0, -20.0) if mine != null else _far_spawn()
	s.pos = at
	s.net_pos = at
	s.protect = 1.5

func _spawn_story_hulk() -> void:
	var id := _next_bot_id
	_next_bot_id -= 1
	var s := _add_soldier({"id": id, "name": str(story.get("name", "RED HULK")), "team": 2, "hero": Data.VIPER, "look": {}, "bot": true})
	story_boss_id = id
	brute_id = id
	s.brute = true
	s.boss = true
	s.hit_scale = 2.4
	s.max_hp = float(story.get("hp", 1000.0))
	s.hp = s.max_hp
	s.hp_floor = 50.0
	s.slots.assign([Data.PISTOL, Data.PISTOL])
	s.power_cd = 99999.0
	s.fuel = 100.0
	var at := _far_spawn()
	s.pos = at
	s.net_pos = at
	s.protect = 1.5
	s.aim = Vector2.RIGHT
	_explode(at, 0, 0.0, "")
	shake = maxf(shake, 16.0)
	banner = "THE HULK SMASHES OUT!"
	banner_time = 4.0
	_sound("wave", at)

func _update_story_hulk() -> void:
	if not story_started:
		if story_t > 1.5:
			story_started = true
			_spawn_story_hulk()
			_say(str(story.get("say", "")), 3.5)
		return
	var b: Soldier = soldiers.get(story_boss_id)
	if b == null:
		_finish("LEVEL COMPLETE")
		return
	if story_phase == 0 and b.hp < float(story.get("phase_hp", 650.0)):
		story_phase = 1
		b.vel.y = -900.0 # it leaps and smashes the ground
		b.ai_state = "slam"
		b.ai_t = 0.9
		for i in range(int(story.get("allies", 3))):
			_spawn_ally(i)
		banner = "YOUR TEAM JOINS THE FIGHT!"
		banner_time = 3.5
		_say("The hulk jumps and smashes the ground! Your team is here!", 3.5)
	elif story_phase == 1 and b.hp < 50.0:
		story_phase = 2
		b.brute_scale = 1.35
		b.hit_scale *= 1.35
		b.max_hp = 500.0
		b.hp = 500.0
		b.protect = 1.0
		_explode(b.pos, 0, 0.0, "")
		shake = maxf(shake, 20.0)
		banner = "THE HULK IS ENRAGED!"
		banner_time = 3.5
		_say("It is bigger and angrier, with 500 HP. Finish it!", 3.5)
	elif story_phase == 2 and b.hp < 50.0:
		_finish("LEVEL COMPLETE")

func _story_point(a: Variant) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))

func _spawn_thief(i: int) -> void:
	var anchors: Array = story.get("anchors", [[1300, 1160], [2500, 1160], [2200, 860]])
	var s := _add_soldier({"id": _next_bot_id, "name": "THIEF", "team": 1, "hero": Data.RISH, "look": {"color": 7, "mask": 3}, "bot": true})
	_next_bot_id -= 1
	s.max_hp = float(story.get("thief_hp", 70.0))
	s.hp = s.max_hp
	s.slots.assign([[Data.ASSAULT, Data.SHOTGUN, Data.UZI][i % 3], Data.PISTOL])
	s.power_cd = 99999.0
	var at := _story_point(anchors[i % anchors.size()])
	s.pos = at
	s.net_pos = at
	s.anchor = at
	s.protect = 0.6

func _spawn_robot() -> void:
	var s := _add_soldier({"id": _next_bot_id, "name": str(story.get("name", "LEADER CAT")), "team": 1, "hero": Data.AVA, "look": {}, "bot": true})
	story_boss_id = _next_bot_id
	_next_bot_id -= 1
	s.robot = true
	s.boss = true
	s.hit_scale = 3.0
	s.max_hp = float(story.get("hp", 500.0))
	s.hp = s.max_hp
	s.slots.assign([Data.LASER, Data.ROCKET])
	s.mags[Data.LASER] = 99999
	s.mags[Data.ROCKET] = 99999
	s.power_cd = 99999.0
	var at := _story_point(story.get("robot_at", [2700, 800]))
	s.pos = at
	s.net_pos = at
	s.protect = 1.0
	_explode(at, 0, 0.0, "")

## The robot flies, punches for 50, fires missiles and sweeps a laser.
func _control_robot(s: Soldier, delta: float) -> void:
	var t: Soldier = me()
	s.punch_vis = maxf(0.0, s.punch_vis - delta * 2.5)
	if t == null or not t.alive:
		return
	var angry := s.hp < s.max_hp * 0.5
	s.ai_t -= delta
	s.ai_cd -= delta
	var to := t.pos - s.pos
	var dist := to.length()
	var lead := t.pos + t.vel * (dist / 720.0) * 0.4
	s.aim = Vector2.from_angle(lerp_angle(s.aim.angle(), (lead - s.pos).angle(), minf(1.0, delta * 6.0)))
	var desired := Vector2(t.pos.x - signf(to.x) * 380.0, t.pos.y - 180.0)
	var speed := 240.0 * (1.3 if angry else 1.0)
	if s.ai_state == "punch":
		desired = t.pos
		speed = 560.0
	desired = Vector2(clampf(desired.x, 140.0, world.x - 140.0), clampf(desired.y, 220.0, world.y - 260.0))
	var step := (desired - s.pos).limit_length(speed * delta)
	s.pos += step
	s.net_pos = s.pos
	s.vel = step / maxf(delta, 0.001)
	s.grounded = false
	s.jetting = true
	match s.ai_state:
		"hover":
			if s.ai_cd <= 0.0 and dist < 1000.0:
				s.ai_state = "punch"
				s.ai_t = 1.0
				s.ai_hit = false
			elif s.ai_t <= 0.0:
				s.ai_state = "missiles" if s.ai_n % 2 == 0 else "laser"
				s.ai_n += 1
				s.ai_t = 2.4 if s.ai_state == "laser" else 1.9
		"missiles":
			s.slot = 1
			s.fire_cd = maxf(s.fire_cd, 0.0)
			if s.fire_cd <= 0.0:
				try_fire(s)
				s.fire_cd = 0.75 * (0.7 if angry else 1.0)
			if s.ai_t <= 0.0:
				s.ai_state = "hover"
				s.ai_t = 1.4
		"laser":
			s.slot = 0
			try_fire(s)
			if s.ai_t <= 0.0:
				s.ai_state = "hover"
				s.ai_t = 1.4
		"punch":
			s.punch_vis = 1.0
			if not s.ai_hit and dist < 150.0:
				s.ai_hit = true
				damage_soldier(t, 50.0, s.id, "PUNCH")
				t.knock = Vector2(signf(to.x) * 700.0, -320.0)
				_sound("punch", t.pos)
				shake = maxf(shake, 14.0)
			if s.ai_t <= 0.0 or s.ai_hit:
				s.ai_state = "hover"
				s.ai_t = 1.2
				s.ai_cd = 4.5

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
	var s := _add_soldier({"id": _next_bot_id, "name": "HEAVY" if boss else Data.BOT_NAMES.pick_random(), "team": 1, "hero": randi() % Data.HEROES.size(), "look": ENEMY_LOOKS.pick_random(), "bot": true})
	_next_bot_id -= 1
	s.boss = boss
	if not story.is_empty() and not boss:
		s.name = "IRON CHOIR"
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

var _grounded: Array = []

## True when the soldier holds two of weapon w.
func is_dual(s: Soldier, w: int) -> bool:
	return s.dual and s.dual_w == w

## Magazine size: two guns of one kind hold twice as much.
func mag_max(s: Soldier, w: int) -> int:
	return Data.WEAPONS[w].mag * (2 if is_dual(s, w) else 1)

var _pick_acc := 0.0
var _pick_tick := 0

func _update_pickups(delta: float) -> void:
	_update_drops(delta)
	if pickups.size() > 120: # a big map has hundreds of items: check them every third frame
		_pick_acc += delta
		_pick_tick += 1
		if _pick_tick % 3 != 0:
			return
		delta = _pick_acc
		_pick_acc = 0.0
	_grounded.clear()
	for s: Soldier in soldiers.values():
		if s.alive and not s.aboard and (royale or not s.bot):
			_grounded.append(s)
	for i in range(pickups.size() - 1, -1, -1):
		var p: Dictionary = pickups[i]
		if p.timer > 0.0:
			p.timer -= delta
			if p.timer <= 0.0:
				if p.get("special", false):
					p.kind = _roll_special()
				if online:
					net_pickup_ready.rpc(i, p.kind)
			continue
		for s: Soldier in _grounded:
			if absf(s.pos.x - p.pos.x) > 44.0 or s.pos.distance_to(p.pos) > 44.0:
				continue
			if _auto_takes(s, p.kind):
				_take(i, s)
				break

## Weapons are only picked up automatically when nothing good would be lost.
func _auto_takes(s: Soldier, kind: Variant) -> bool:
	if kind is String:
		match kind:
			"health": return s.hp < s.max_hp
			"smoke": return s.smokes < 2
			"hole": return s.holes < 2
			"sensor": return s.extras[0] < 3
			"web": return s.extras[1] < 1
			"spider": return s.extras[2] < 1
			"ice": return s.extras[3] < 2
			"bat", "sword", "katana": return s.melee == 0
		return s.grenades < 5
	if s.slots.has(kind):
		if kind in Data.DUALABLE: # a spare copy: bots pair up at once, players press DUAL
			return s.mags[kind] < mag_max(s, kind) if is_dual(s, kind) else s.bot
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
		match kind:
			"health": s.hp = minf(s.max_hp, s.hp + 45.0)
			"smoke": s.smokes = mini(2, s.smokes + 1)
			"hole": s.holes = mini(2, s.holes + 1)
			"sensor": s.extras[0] = mini(3, s.extras[0] + 1)
			"web": s.extras[1] = mini(1, s.extras[1] + 1)
			"spider": s.extras[2] = mini(1, s.extras[2] + 1)
			"bat", "sword", "katana":
				s.melee = Data.melee_index(kind)
				if s.id == my_id:
					_say("YOU GOT A %s  -  press PUNCH to swing" % Data.MELEE[s.melee].name, 2.0)
			"ice": s.extras[3] = mini(2, s.extras[3] + 1)
			_: s.grenades = mini(5, s.grenades + 2)
	else:
		if kind in Data.DUALABLE and s.slots.has(kind):
			s.dual = true # a second copy: one in each hand
			s.dual_w = kind
			s.slot = s.slots.find(kind)
		elif not s.slots.has(kind):
			var drop := s.slots.find(Data.PISTOL)
			s.slot = drop if drop >= 0 else s.slot
			s.slots[s.slot] = kind
			s.reload = 0.0
			if not s.slots.has(s.dual_w):
				s.dual = false
		s.mags[kind] = mag_max(s, kind)
	if id == my_id:
		_sound("pickup", s.pos)
		_say(_pickup_name(kind), 1.0)
	if pickups[index].get("once", false):
		pickups.remove_at(index)
	else:
		pickups[index].timer = Data.SPECIAL_RESPAWN if pickups[index].get("special", false) else 14.0

@rpc("authority", "call_remote", "reliable")
func net_pickup_ready(index: int, kind: Variant) -> void:
	if index >= 0 and index < pickups.size():
		pickups[index].kind = kind
		pickups[index].timer = 0.0

func _roll_special() -> String:
	var total := 0
	for weight in Data.SPECIAL_WEIGHTS.values():
		total += weight
	var roll := randi() % total
	for kind in Data.SPECIAL_WEIGHTS:
		roll -= Data.SPECIAL_WEIGHTS[kind]
		if roll < 0:
			return kind
	return "smoke"

func _pickup_name(kind: Variant) -> String:
	if kind is String:
		return {"health": "HEALTH", "grenade": "GRENADES", "smoke": "SMOKE GRENADE", "hole": "BLACK HOLE GRENADE", "sensor": "SENSOR BLAST", "web": "WEB BOMB", "spider": "SPIDER BOMB", "ice": "ICE WALL", "bat": "BASEBALL BAT", "sword": "SWORD", "katana": "KATANA"}[kind]
	return Data.WEAPONS[kind].name

## Index of a weapon crate the local player could swap to by pressing PICK UP, or -1.
func swappable_pickup() -> int:
	var s := me()
	if s == null or not s.alive:
		return -1
	for i in range(pickups.size()):
		var p: Dictionary = pickups[i]
		if p.timer <= 0.0 and not p.kind is String and (not s.slots.has(p.kind) or (p.kind in Data.DUALABLE and not is_dual(s, p.kind))) and s.pos.distance_to(p.pos) <= 50.0:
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
	_nav.region = Rect2i(0, 0, int(world.x / CELL), int(world.y / CELL))
	_nav.cell_size = Vector2(CELL, CELL)
	_nav.offset = Vector2(CELL, CELL) * 0.5
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav.update()
	for x in range(_nav.region.size.x):
		for y in range(_nav.region.size.y):
			var box := _box(Vector2(x, y) * CELL + _nav.offset)
			for r: Rect2 in solids:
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

func _bot_power(s: Soldier, target: Soldier, visible_now: bool) -> void:
	if s.power_cd > 0.0 or (mode == Data.SURVIVAL and wave < 4):
		return
	var near := s.pos.distance_to(target.pos)
	var use := false
	match s.hero:
		Data.VIPER, Data.TITAN: use = visible_now
		Data.MEDIC, Data.LUKE: use = s.hp < s.max_hp * 0.6
		Data.WU, Data.INVI: use = visible_now and s.hp < s.max_hp * 0.5
		Data.ORI: use = visible_now and near < Data.FLAME_RADIUS
		Data.GON: use = visible_now and near < 500.0
		Data.AVA: use = visible_now and near < 560.0 and near > 120.0
		Data.SG: use = visible_now and near < 650.0
		Data.RISH: use = s.since_hit < 0.4 and s.hp < s.max_hp * 0.85
	if use:
		use_power(s)

## True when a soldier-sized box can slide from a to b without touching a block (a thin line check lets bots catch corners).
func box_clear(a: Vector2, b: Vector2) -> bool:
	var steps := int(a.distance_to(b) / 16.0) + 1
	for i in range(1, steps + 1):
		var p := a.lerp(b, float(i) / steps)
		var box := _box(p)
		for r: Rect2 in _near(p.x):
			if box.intersects(r):
				return false
	return true

# ---------------------------------------------------------------- capture the flag

## Spawn points on a team's own side: the half of the points nearest its flag.
func _team_spawns(team: int) -> Array:
	var all: Array = Data.MAPS[map_index].spawns.duplicate()
	if flags.size() < 2:
		return all
	var home: Vector2 = flags[team].home
	var enemy_home: Vector2 = flags[1 - team].home
	# only spawn points that are on your own flag's side of the map
	var mine: Array = all.filter(func(p: Vector2) -> bool: return p.distance_to(home) < p.distance_to(enemy_home))
	if mine.is_empty():
		all.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(home) < b.distance_to(home))
		return all.slice(0, 1)
	return mine

func _setup_flags() -> void:
	flags = []
	if mode != Data.CTF:
		return
	var spawns: Array = Data.MAPS[map_index].spawns
	var left: Vector2 = spawns[0]
	var right: Vector2 = spawns[0]
	for p: Vector2 in spawns:
		if p.x < left.x:
			left = p
		if p.x > right.x:
			right = p
	for base: Vector2 in [left, right]:
		var home := _drop_spot(base)
		flags.append({"home": home, "pos": home, "at_home": true, "carrier": 0, "away": 0.0})

func _team_name(t: int) -> String:
	return ["BLUE", "RED"][t]

func _update_ctf(delta: float) -> void:
	if flags.size() < 2:
		return
	for t in range(2):
		var f: Dictionary = flags[t]
		if f.carrier != 0:
			var c: Soldier = soldiers.get(f.carrier)
			if c == null or not c.alive:
				_drop_flag(t, c.pos if c != null else f.pos)
			else:
				f.pos = c.pos
		elif not f.at_home:
			f.away += delta
			if f.away >= Data.CTF_RETURN:
				_return_flag(t, null)
	for s: Soldier in soldiers.values():
		if not s.alive or s.aboard:
			continue
		for t in range(2):
			var f: Dictionary = flags[t]
			if f.carrier != 0 or absf(s.pos.x - f.pos.x) > 44.0 or absf(s.pos.y - f.pos.y) > 70.0:
				continue
			if t == s.team:
				if not f.at_home:
					_return_flag(t, s)
			else:
				_take_flag(t, s)
		var foe: Dictionary = flags[1 - s.team]
		var own: Dictionary = flags[s.team]
		if foe.carrier == s.id and own.at_home and absf(s.pos.x - own.home.x) < 60.0 and absf(s.pos.y - own.home.y) < 80.0:
			_capture(s)
			if over:
				return

func _take_flag(t: int, s: Soldier) -> void:
	var f: Dictionary = flags[t]
	f.carrier = s.id
	f.at_home = false
	f.away = 0.0
	f.pos = s.pos
	_sound("pickup", s.pos)
	_feed_line("%s took the %s flag" % [s.name, _team_name(t)])
	if s.id == my_id:
		_say("YOU HAVE THE %s FLAG  •  RUN TO YOUR BASE" % _team_name(t), 2.5)
	elif me() != null and me().team != s.team:
		_say("YOUR FLAG WAS TAKEN", 2.0)

func _drop_flag(t: int, at: Vector2) -> void:
	var f: Dictionary = flags[t]
	f.carrier = 0
	f.away = 0.0
	f.pos = _drop_spot(at)
	_feed_line("%s flag dropped" % _team_name(t))

func _return_flag(t: int, by: Soldier) -> void:
	var f: Dictionary = flags[t]
	f.carrier = 0
	f.at_home = true
	f.pos = f.home
	f.away = 0.0
	_feed_line("%s flag returned%s" % [_team_name(t), " by " + by.name if by != null else ""])
	if by != null and by.id == my_id:
		_say("FLAG RETURNED", 1.5)

func _capture(s: Soldier) -> void:
	var t := 1 - s.team
	team_score[s.team] += 1
	s.kills += 1
	var f: Dictionary = flags[t]
	f.carrier = 0
	f.at_home = true
	f.pos = f.home
	f.away = 0.0
	_sound("pickup", s.pos)
	_feed_line("%s CAPTURED THE FLAG for %s" % [s.name, _team_name(s.team)])
	_say("%s TEAM CAPTURED THE FLAG!  %d - %d" % [_team_name(s.team), team_score[0], team_score[1]], 2.5)
	_check_limits()

## Where a bot should go in capture the flag.
func _ctf_goal(s: Soldier) -> Vector2:
	var own: Dictionary = flags[s.team]
	var foe: Dictionary = flags[1 - s.team]
	if foe.carrier == s.id: # carrying: take it home (first fetch our own flag if it is lying around)
		return own.home if own.at_home else own.pos
	if own.carrier != 0: # they have our flag: hunt the carrier
		var c: Soldier = soldiers.get(own.carrier)
		if c != null:
			return c.pos
	if not own.at_home and own.carrier == 0: # our flag is lying around: bring it back
		return own.pos
	if s.role == 0: # defender
		return own.home + Vector2(randf_range(-320.0, 320.0), -30.0)
	if foe.carrier != 0: # a mate has their flag: escort
		var mate: Soldier = soldiers.get(foe.carrier)
		if mate != null:
			return mate.pos + Vector2(randf_range(-120.0, 120.0), 0.0)
	return foe.pos

func _control_bot_ctf(s: Soldier, delta: float) -> void:
	var diff: Dictionary = _diff(s)
	s.think -= delta
	if s.think <= 0.0:
		s.think = randf_range(0.25, 0.45)
		s.target = _pick_target(s)
		s.wander = _ctf_goal(s)
		if s.hp < 40.0:
			for p in pickups:
				if p.timer <= 0.0 and p.kind is String and p.kind == "health":
					s.wander = p.pos
					break
	var target: Soldier = soldiers.get(s.target)
	var carrying: bool = flags[1 - s.team].carrier == s.id
	var visible_now := false
	if target != null and target.alive and not target.hidden():
		visible_now = s.pos.distance_to(target.pos) < 800.0 and line_clear(s.pos, target.pos)
	s.seen = s.seen + delta if visible_now else 0.0
	var goal: Vector2 = s.wander if s.wander != Vector2.ZERO else flags[s.team].home
	# an enemy close by is fought first (the flag carrier just keeps running)
	if visible_now and not carrying and s.pos.distance_to(target.pos) < (480.0 if s.role == 0 else 300.0) and s.hp > 40.0:
		var keep := 140.0 if s.weapon() in [Data.SHOTGUN, Data.SPAS, Data.M1887] else 300.0
		var side := signf(s.pos.x - target.pos.x)
		goal = target.pos + Vector2((side if side != 0.0 else 1.0) * keep, -40.0)
	_bot_travel(s, goal, delta)
	if visible_now:
		if s.punch_cd <= 0.0 and s.pos.distance_to(target.pos) < Data.PUNCH_RANGE - 10.0 and s.seen > diff.react:
			try_punch(s)
		_bot_power(s, target, true)
		var lead: Vector2 = target.pos + target.vel * (s.pos.distance_to(target.pos) / Data.WEAPONS[s.weapon()].speed) * 0.5
		var desired: Vector2 = (lead - s.pos).normalized()
		s.aim = Vector2.from_angle(lerp_angle(s.aim.angle(), desired.angle(), minf(1.0, delta * 9.0)))
		if s.seen > diff.react:
			var clean := s.aim
			s.aim = clean.rotated(randf_range(-diff.aim_error, diff.aim_error))
			try_fire(s)
			s.aim = clean

## Walk and fly along the path to a goal.
func _bot_travel(s: Soldier, goal: Vector2, delta: float) -> void:
	goal = _portal_goal(s.pos, goal)
	if s.next_point == Vector2.ZERO or s.think >= 0.2 or s.pos.distance_to(s.next_point) < 24.0:
		s.next_point = _waypoint(s.pos, goal)
	var to_next: Vector2 = s.next_point - s.pos
	var move := signf(to_next.x) if absf(to_next.x) > 10.0 else 0.0
	if s.fuel < 5.0:
		s.refuel = true
	elif s.fuel > 80.0:
		s.refuel = false
	if s.refuel and s.grounded:
		move = 0.0
	var jet := not s.refuel and (to_next.y < -12.0 or (not s.grounded and to_next.y < 8.0 and s.vel.y > 120.0))
	if falls and not s.grounded and s.vel.y > 520.0 and s.fuel > 25.0 and to_next.y < 120.0:
		jet = true
	if s.since_hit < 0.5 and s.fuel > 35.0 and randf() < delta * 5.0:
		jet = true
	_move(s, move, jet, delta)

## Two linked teleport portals (Neon Arena): step into one and you come out of the other.
var portal_clock := 0.0

func _portals() -> Array:
	return Data.MAPS[map_index].get("portals", [])

func _update_portals(delta: float) -> void:
	portal_clock += delta
	var ps := _portals()
	if ps.size() != 2:
		return
	for s: Soldier in soldiers.values():
		s.portal_cd = maxf(0.0, s.portal_cd - delta)
		if not s.alive or s.aboard or s.chute or s.portal_cd > 0.0:
			continue
		for i in range(2):
			var here: Vector2 = ps[i].pos
			if absf(s.pos.x - here.x) < 34.0 and absf(s.pos.y - (here.y - 40.0)) < 60.0:
				var there: Vector2 = ps[1 - i].pos
				_portal_burst(here, ps[i].color)
				s.pos = there + Vector2(signf(Data.MAPS[map_index].size.x * 0.5 - there.x) * 70.0, -34)
				s.net_pos = s.pos
				s.vel = Vector2.ZERO
				s.next_point = Vector2.ZERO
				s.portal_cd = 1.2
				_portal_burst(there, ps[1 - i].color)
				break

func _portal_burst(at: Vector2, color: Color) -> void:
	for k in range(14):
		_fx("spark", at + Vector2(0, -40), Vector2.from_angle(randf() * TAU) * randf_range(60, 280), randf_range(0.3, 0.6), color, 4.0)

## A bot heads for a portal when going through it is clearly shorter than walking.
func _portal_goal(from: Vector2, goal: Vector2) -> Vector2:
	var ps := _portals()
	if ps.size() != 2:
		return goal
	var direct := from.distance_to(goal)
	var best := goal
	var best_cost := direct
	for i in range(2):
		var cost: float = from.distance_to(ps[i].pos) + (ps[1 - i].pos as Vector2).distance_to(goal)
		if cost < best_cost * 0.7 and from.distance_to(ps[i].pos) > 30.0:
			best_cost = cost
			best = (ps[i].pos as Vector2) + Vector2(0, -30)
	return best

func _draw_portals(c: CanvasItem, view: Rect2) -> void:
	var ps := _portals()
	for p in ps:
		var at: Vector2 = p.pos + Vector2(0, -40)
		if not view.grow(120).has_point(at):
			continue
		var col: Color = p.color
		for k in range(5):
			var r := 60.0 - k * 9.0
			c.draw_set_transform(at, 0.0, Vector2(0.55, 1.0))
			c.draw_arc(Vector2.ZERO, r, portal_clock * (1.5 + k * 0.4), portal_clock * (1.5 + k * 0.4) + TAU * 0.78, 28, Color(col, 0.85 - k * 0.12), 4.0)
		c.draw_set_transform(at, 0.0, Vector2(0.55, 1.0))
		c.draw_circle(Vector2.ZERO, 34.0, Color(col, 0.28 + 0.1 * sin(portal_clock * 5.0)))
		c.draw_circle(Vector2.ZERO, 16.0, Color(1, 1, 1, 0.55))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## The next point to head for on the way from a to b.
func _waypoint(a: Vector2, b: Vector2) -> Vector2:
	var path := _nav.get_point_path(_free_cell(a), _free_cell(b))
	if path.size() < 2:
		return b
	# skip ahead only while the whole body fits through, so corners are never clipped
	var best := 1
	for i in range(2, mini(path.size(), 5)):
		if box_clear(a, path[i]):
			best = i
		else:
			break
	return path[best]

## Every bot: when it wants to travel but makes no progress, it climbs out (jetpack up, sideways), tries
## the other direction next time, and after repeated failures roams somewhere else for a few seconds.
## Returns true while the escape manoeuvre is running (the normal brain is skipped).
func _bot_unstick(s: Soldier, delta: float) -> bool:
	if s.aboard or s.chute or s.swim or s.robot or s.brute or s.anchor != Vector2.ZERO or s.web > 0.0 or s.spider > 0.0 or s.shock > 0.0:
		s.stuck_t = 0.0
		return false
	s.no_target_t = maxf(0.0, s.no_target_t - delta)
	if s.unstick > 0.0:
		s.unstick -= delta
		_move(s, s.unstick_dir, s.fuel > 6.0 and s.unstick > 0.2, delta)
		if s.unstick <= 0.0:
			s.next_point = Vector2.ZERO
			s.roam = Vector2.ZERO
			s.goal = Vector2.ZERO
			s.think = 0.0
			s.stuck_pos = s.pos
			s.stuck_t = 0.0
		return true
	s.stuck_t += delta
	if s.stuck_t < 0.6:
		return false
	s.stuck_t = 0.0
	var moved := s.pos.distance_to(s.stuck_pos)
	s.stuck_pos = s.pos
	var dest: Vector2 = s.next_point if s.next_point != Vector2.ZERO else (s.goal if s.goal != Vector2.ZERO else (s.wander if royale else Vector2.ZERO))
	var wants := dest != Vector2.ZERO and s.pos.distance_to(dest) > 60.0
	if moved < 14.0 and wants and s.hp > 0.0 and not (s.refuel and s.grounded and s.fuel < 80.0):
		s.stuck_n += 1
		var toward := signf(dest.x - s.pos.x)
		s.unstick_dir = toward if s.stuck_n % 2 == 1 else -toward
		if s.unstick_dir == 0.0:
			s.unstick_dir = 1.0 if randf() < 0.5 else -1.0
		s.unstick = 0.8
		if s.stuck_n >= 3:
			s.no_target_t = 3.0
			s.target = 0
			s.stuck_n = 0
			var spawns: Array = Data.MAPS[map_index].spawns
			s.roam = spawns.pick_random()
		return true
	if moved > 40.0:
		s.stuck_n = 0
	return false

func _control_bot(s: Soldier, delta: float) -> void:
	if s.brute:
		_control_brute(s, delta)
		return
	if s.robot:
		_control_robot(s, delta)
		return
	if royale:
		_control_bot_royale(s, delta)
		return
	if mode == Data.CTF and flags.size() == 2:
		_control_bot_ctf(s, delta)
		return
	var diff: Dictionary = _diff(s)
	s.think -= delta
	if s.think <= 0.0:
		s.think = randf_range(0.25, 0.45)
		s.target = _pick_target(s)
		var t: Soldier = soldiers.get(s.target)
		if t != null:
			var keep := 140.0 if s.weapon() in [Data.SHOTGUN, Data.SPAS, Data.M1887] else 330.0
			var side := signf(s.pos.x - t.pos.x)
			s.wander = t.pos + Vector2((side if side != 0.0 else 1.0) * keep + randf_range(-90, 90), randf_range(-110, 20))
		if s.anchor != Vector2.ZERO:
			s.wander = s.anchor + Vector2(randf_range(-70.0, 70.0), 0.0)
		if mode != Data.SURVIVAL and s.hp < 45.0:
			for p in pickups:
				if p.timer <= 0.0 and p.kind is String and p.kind == "health":
					s.wander = p.pos
					if s.pos.distance_to(p.pos) < 44.0:
						_take(pickups.find(p), s)
					break
	var target: Soldier = soldiers.get(s.target)
	if target == null or not target.alive or target.hidden():
		if s.anchor != Vector2.ZERO:
			_move(s, 0.0, false, delta)
			return
		_bot_roam(s, delta)
		return
	var visible_now := s.pos.distance_to(target.pos) < 800.0 and line_clear(s.pos, target.pos)
	s.seen = s.seen + delta if visible_now else 0.0
	# Out of sight: follow a path to the target. In sight: hold a fighting distance.
	var goal: Vector2 = s.wander
	var healing := mode != Data.SURVIVAL and s.hp < 45.0
	if not visible_now and not healing and s.anchor == Vector2.ZERO:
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
	if falls and not s.grounded and s.vel.y > 520.0 and s.fuel > 25.0 and to_next.y < 120.0:
		jet = true
	if visible_now and s.since_hit < 0.5 and s.fuel > 35.0 and randf() < delta * 5.0: # hop out of the line of fire
		jet = true
		move = signf(randf() - 0.5) if move == 0.0 else move
	_move(s, move, jet, delta)
	if s.punch_cd <= 0.0 and s.pos.distance_to(target.pos) < Data.PUNCH_RANGE - 10.0 and s.seen > diff.react:
		try_punch(s)
	_bot_power(s, target, visible_now)
	var lead: Vector2 = target.pos + target.vel * (s.pos.distance_to(target.pos) / Data.WEAPONS[s.weapon()].speed) * 0.5
	var desired: Vector2 = (lead - s.pos).normalized()
	s.aim = Vector2.from_angle(lerp_angle(s.aim.angle(), desired.angle(), minf(1.0, delta * 9.0)))
	if s.seen > diff.react:
		var clean := s.aim
		s.aim = clean.rotated(randf_range(-diff.aim_error, diff.aim_error))
		try_fire(s)
		s.aim = clean

## With nobody in sight, stroll between spawn points.
func _bot_roam(s: Soldier, delta: float) -> void:
	var spawns: Array = Data.MAPS[map_index].spawns
	if s.roam == Vector2.ZERO or s.pos.distance_to(s.roam) < 90.0 or randf() < delta * 0.1:
		s.roam = spawns.pick_random()
		s.next_point = Vector2.ZERO
	if s.next_point == Vector2.ZERO or s.pos.distance_to(s.next_point) < 24.0 or randf() < delta * 3.0:
		s.next_point = _waypoint(s.pos, s.roam)
	var to_next: Vector2 = s.next_point - s.pos
	_move(s, signf(to_next.x) * 0.6 if absf(to_next.x) > 10.0 else 0.0, to_next.y < -12.0 and s.fuel > 25.0, delta)

func _pick_target(s: Soldier) -> int:
	if s.no_target_t > 0.0:
		return 0
	var best := 0
	var best_score := INF
	for other: Soldier in soldiers.values():
		if not other.alive or other.aboard or other.hidden() or not enemies(s, other):
			continue
		if royale and absf(other.pos.x - s.pos.x) > 1100.0:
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
			list.append([s.id, s.pos, s.vel, s.aim, s.hp, s.slots[s.slot], s.jetting, s.shield, s.absorb])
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
		s.absorb = row[8]

@rpc("any_peer", "call_remote", "unreliable_ordered")
func net_state(pos: Vector2, vel: Vector2, aim: Vector2, weapon: int, jetting: bool, life: int) -> void:
	var s := _sender()
	if s == null or life != s.life or not pos.is_finite() or not aim.is_finite():
		return
	s.net_pos = pos.clamp(Vector2.ZERO, world)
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
	if s == null or not s.alive or over or s.flame > 0.5 or s.freeze > 0.5 or w < 0 or w >= Data.WEAPONS.size():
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
		s.mags[w] = mag_max(s, w)

@rpc("any_peer", "call_remote", "reliable")
func net_throw(origin: Vector2, vel: Vector2, type: int) -> void:
	var s := _sender()
	if s == null or not s.alive or type < 0 or type > Data.ICE or s.nade_count(type) <= 0 or not vel.is_finite() or origin.distance_to(s.pos) > 220.0:
		return
	_use_nade(s, type)
	if type == Data.ICE:
		_build_wall(s)
		return
	vel = vel.limit_length(820.0)
	_spawn_grenade(s.id, origin, vel, type)
	for peer in multiplayer.get_peers():
		if peer != s.id:
			net_grenade.rpc_id(peer, s.id, origin, vel, type)

@rpc("authority", "call_remote", "reliable")
func net_grenade(owner_id: int, origin: Vector2, vel: Vector2, type: int) -> void:
	if running:
		_spawn_grenade(owner_id, origin, vel, type)

@rpc("any_peer", "call_remote", "reliable")
func net_power(origin: Vector2, aim: Vector2) -> void:
	var s := _sender()
	if s == null or not s.alive or over or s.power_cd > 0.5 or s.freeze > 0.5 or not aim.is_finite() or origin.distance_to(s.pos) > 320.0:
		return
	_apply_power(s, origin, aim.normalized())
	for peer in multiplayer.get_peers():
		if peer != s.id:
			net_powered.rpc_id(peer, s.id, origin, aim.normalized())

@rpc("authority", "call_remote", "reliable")
func net_powered(id: int, origin: Vector2, aim: Vector2) -> void:
	if running and soldiers.has(id):
		_apply_power(soldiers[id], origin, aim)

@rpc("any_peer", "call_remote", "reliable")
func net_want_pickup(index: int) -> void:
	var s := _sender()
	if s != null and s.alive and index >= 0 and index < pickups.size() and pickups[index].timer <= 0.0 and s.pos.distance_to(pickups[index].pos) < 90.0:
		_take(index, s)

# ---------------------------------------------------------------- effects & camera

func _say(text: String, seconds: float) -> void:
	banner = text
	banner_time = seconds

## Multi-kill and killstreak banners ("DOUBLE KILL", "KILLING SPREE" ...).
const MULTI_NAMES := ["", "", "DOUBLE KILL", "TRIPLE KILL", "QUADRA KILL", "PENTA KILL"]
const STREAK_NAMES := {3: "KILLING SPREE", 5: "RAMPAGE", 7: "UNSTOPPABLE", 10: "LEGENDARY"}

func _kill_call(killer: Soldier) -> void:
	killer.streak += 1
	killer.multi = killer.multi + 1 if killer.multi_t > 0.0 else 1
	killer.multi_t = 4.0
	var text := ""
	if killer.multi >= 2:
		text = MULTI_NAMES[mini(killer.multi, MULTI_NAMES.size() - 1)]
	if STREAK_NAMES.has(killer.streak):
		text = (text + "  •  " if text != "" else "") + STREAK_NAMES[killer.streak]
	if text == "":
		return
	if killer.id == my_id:
		_say(text, 2.2)
		_sound("power", killer.pos)
	else:
		_feed_line("%s: %s" % [killer.name, text])

## Free Fire style kill log: killer, the weapon that did it, then the victim.
func _kill_feed(killer: Soldier, victim: Soldier, label: String) -> void:
	var w := -1
	for k in Data.WEAPON_KEYS:
		if k == label.to_upper():
			w = int(Data.WEAPON_KEYS[k])
	feed.append({"text": "%s [%s] %s" % [killer.name, label, victim.name], "time": 5.0, "k": killer.name, "v": victim.name, "w": w, "tag": label, "mk": killer.id == my_id, "mv": victim.id == my_id})
	if feed.size() > 4:
		feed.remove_at(0)

## Round trip time to the host, shown in the corner like Free Fire.
func _update_ping(delta: float) -> void:
	if not online or multiplayer.is_server():
		ping_ms = -1
		return
	_ping_clock -= delta
	if _ping_clock <= 0.0:
		_ping_clock = 1.5
		net_ping.rpc_id(1, Time.get_ticks_msec())

@rpc("any_peer", "call_remote", "unreliable")
func net_ping(stamp: int) -> void:
	if multiplayer.is_server():
		net_pong.rpc_id(multiplayer.get_remote_sender_id(), stamp)

@rpc("authority", "call_remote", "unreliable")
func net_pong(stamp: int) -> void:
	var rtt := Time.get_ticks_msec() - stamp
	ping_ms = rtt if ping_ms < 0 else int(lerpf(float(ping_ms), float(rtt), 0.4))

func _feed_line(text: String) -> void:
	feed.append({"text": text, "time": 4.0})
	if feed.size() > 4:
		feed.remove_at(0)

func _sound(key: String, at: Vector2) -> void:
	var mine := me()
	var volume := 1.0 if mine == null else clampf(1.0 - mine.pos.distance_to(at) / 1100.0, 0.0, 1.0)
	sfx.play(key, volume)

func _fx(kind: String, pos: Vector2, vel: Vector2, life: float, color: Color, size: float) -> void:
	if fx.size() < [220, 450, 700, 1400][quality]: # keep phones smooth during big fights
		fx.append({"kind": kind, "pos": pos, "vel": vel, "life": life, "max": life, "color": color, "size": size, "rot": randf() * TAU})

func _spark(at: Vector2, color: Color, count: int) -> void:
	for i in range(count):
		_fx("spark", at, Vector2.from_angle(randf() * TAU) * randf_range(80, 330), randf_range(0.18, 0.36), color, 3.0)

## Leaves a burn mark on any ground close to a blast.
func _scorch(at: Vector2) -> void:
	for r: Rect2 in solids:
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
	var s := _camera_target()
	if s == null:
		return
	if s.alive:
		scope = mini(scope, Data.SCOPE_MAX[s.weapon()]) # a pistol cannot see 7x
	var level := scope if s.alive else 1
	var zoom_goal := scope_zoom(level)
	if royale and s.aboard:
		zoom_goal = 0.45
	elif royale and s.chute:
		zoom_goal = 0.55
	camera.zoom = camera.zoom.lerp(Vector2.ONE * zoom_goal, minf(1.0, delta * 6.0))
	_fit_camera()
	# Like Mini Militia: the soldier stays in the middle (a touch above), no look-ahead.
	var goal := s.pos + Vector2(0, -20)
	if royale and s.aboard:
		goal += Vector2(0, 720) # look down at the island from the plane
	elif royale and s.chute:
		goal += Vector2(0, clampf((1700.0 - s.pos.y) * 0.3, 0.0, 260.0))
	if camera.position.distance_to(goal) > 900.0 and not (royale and (s.aboard or s.chute)):
		camera.position = goal # follow instantly through a wrap or respawn
	else:
		camera.position = camera.position.lerp(goal, minf(1.0, delta * 11.0))
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake

## Like Mini Militia the camera never stops at the map edge: it stays with the player and shows
## what lies beyond the map end (drawn as a dark void by _draw_void).
func _fit_camera() -> void:
	camera.limit_left = -1000000
	camera.limit_right = 1000000
	camera.limit_top = -1000000
	camera.limit_bottom = 1000000

## The area outside the map shows the map carrying on (see Scenery._mirror_blocks), slightly veiled,
## with a glowing line at the map end. Nobody can go there.
func _draw_void(c: CanvasItem, view: Rect2) -> void:
	var veil := Color(0.02, 0.04, 0.1, 0.38)
	var edge := Color(1.0, 0.45, 0.2)
	var pad := 80.0
	var rects: Array = []
	if view.position.x < 0.0:
		rects.append([Rect2(view.position.x - pad, view.position.y - pad, -view.position.x + pad, view.size.y + pad * 2.0), Vector2(0, view.position.y), Vector2(0, view.end.y)])
	if view.end.x > world.x:
		rects.append([Rect2(world.x, view.position.y - pad, view.end.x - world.x + pad, view.size.y + pad * 2.0), Vector2(world.x, view.position.y), Vector2(world.x, view.end.y)])
	if not falls and not royale:
		if view.position.y < 0.0:
			rects.append([Rect2(view.position.x - pad, view.position.y - pad, view.size.x + pad * 2.0, -view.position.y + pad), Vector2(view.position.x, 0), Vector2(view.end.x, 0)])
		if view.end.y > world.y:
			rects.append([Rect2(view.position.x - pad, world.y, view.size.x + pad * 2.0, view.end.y - world.y + pad), Vector2(view.position.x, world.y), Vector2(view.end.x, world.y)])
	for r: Array in rects:
		c.draw_rect(r[0], veil)
		c.draw_line(r[1], r[2], Color(edge, 0.2 + 0.08 * sin(clock * 3.0)), 10.0)
		c.draw_line(r[1], r[2], Color(edge, 0.9), 2.0)

# ---------------------------------------------------------------- drawing

func _draw_robot(c: CanvasItem, s: Soldier) -> void:
	var flash := s.hurt > 0.0
	Art.robot(c, s.pos, 2.0, clock, s.aim.x >= 0.0, s.punch_vis, true, false)
	if flash:
		c.draw_circle(s.pos, 70.0, Color(1, 0.4, 0.3, 0.25))
	var top := s.pos + Vector2(-90, -150)
	c.draw_rect(Rect2(top, Vector2(180, 14)), Art.INK)
	c.draw_rect(Rect2(top + Vector2(3, 3), Vector2(174.0 * clampf(s.hp / s.max_hp, 0.0, 1.0), 8)), Color("#ff5a47"))
	c.draw_string(ThemeDB.fallback_font, top + Vector2(0, -6), s.name, HORIZONTAL_ALIGNMENT_CENTER, 180, 14, Color("#ffd23f"))

## [body colour, accent colour] for a soldier in the current mode.
func _look(s: Soldier) -> Array:
	var tint: Color = Data.HEROES[s.hero].color
	if s.look.get("color", 0) > 0:
		tint = Wardrobe.COLORS[s.look.color]
	if royale and squad > 1:
		var mine := me()
		var friend: bool = mine != null and s.team == mine.team
		var c := Color("#3f8ff0") if friend else Color("#e8493f")
		return [c, c.lightened(0.35)]
	if mode == Data.TEAM or mode == Data.CTF:
		var team := Color("#3f8ff0") if s.team == 0 else Color("#e8493f")
		return [team, team.lightened(0.35)]
	if not story.is_empty() and s.bot:
		return [Color("#7a4fd0"), Color("#e8e4d8")]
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

## Mini Militia style laser: a red line with white dashes that ends in a red dot where it hits.
func laser_end(s: Soldier, reach := 900.0) -> Vector2:
	var from: Vector2 = s.pos + Vector2(0, -6) + s.aim * 30.0
	var at := from
	var step := 8.0
	var n := int(reach / step)
	for i in range(n):
		var p := from + s.aim * step * float(i)
		if solid_at(p):
			return p
		for o: Soldier in soldiers.values():
			if o != s and o.alive and not o.aboard and o.pos.distance_to(p) < 20.0:
				return p
		at = p
	return at

func _draw_laser(c: CanvasItem, s: Soldier) -> void:
	var from: Vector2 = s.pos + Vector2(0, -6) + s.aim * 30.0
	var to := laser_end(s)
	var len := from.distance_to(to)
	var dir := s.aim
	c.draw_line(from, to, Color(1.0, 0.1, 0.1, 0.28), 6.0)
	c.draw_line(from, to, Color(1.0, 0.15, 0.12, 0.9), 2.0)
	var d := fposmod(-clock * 90.0, 26.0)
	while d < len:
		c.draw_line(from + dir * d, from + dir * minf(len, d + 9.0), Color(1, 1, 1, 0.95), 2.4)
		d += 26.0
	_draw_puff(c, to, 16.0 + sin(clock * 12.0) * 2.0, Color(1.0, 0.1, 0.05, 0.55))
	c.draw_circle(to, 4.0, Color(1.0, 0.12, 0.1))
	c.draw_circle(to, 1.6, Color(1, 1, 1, 0.9))

## An emote above the head: a speech bubble and a waving hand.
func _draw_emote(c: CanvasItem, s: Soldier) -> void:
	var e: Dictionary = {"text": "HAI!"}
	for d: Dictionary in Data.EMOTES:
		if d.id == s.emote:
			e = d
	var a := clampf(s.emote_t / 0.35, 0.0, 1.0)
	var pop := clampf((s.emote_len - s.emote_t) / 0.18, 0.0, 1.0)
	var at := s.pos + Vector2(0, -74.0 - (1.0 - pop) * 14.0)
	var font := ThemeDB.fallback_font
	c.draw_rect(Rect2(at + Vector2(-34, -30), Vector2(68, 30)), Color(1, 1, 1, 0.96 * a))
	c.draw_rect(Rect2(at + Vector2(-34, -30), Vector2(68, 30)), Color(INK_COLOR, a), false, 2.0)
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(-7, 0), at + Vector2(7, 0), at + Vector2(0, 10)]), Color(1, 1, 1, 0.96 * a))
	if s.emote == "dance":
		Art.dancer(c, at + Vector2(0, -15), clock, a, 0.95)
		return
	c.draw_string(font, at + Vector2(-34, -8), str(e.text), HORIZONTAL_ALIGNMENT_CENTER, 68, 20, Color(0.1, 0.1, 0.15, a))
	var wrist := at + Vector2(50, -2)
	var ang := sin(clock * 11.0) * 0.5
	var skin := Color(0.95, 0.76, 0.55, a)
	for i in range(4):
		var d := Vector2.UP.rotated(ang + (i - 1.5) * 0.28) * 16.0
		c.draw_line(wrist, wrist + d, Color(INK_COLOR, a), 6.0)
		c.draw_line(wrist, wrist + d, skin, 3.8)
	c.draw_line(wrist, wrist + Vector2.UP.rotated(ang - 1.0) * 10.0, Color(INK_COLOR, a), 6.0)
	c.draw_line(wrist, wrist + Vector2.UP.rotated(ang - 1.0) * 10.0, skin, 3.8)
	c.draw_circle(wrist, 8.0, Color(INK_COLOR, a))
	c.draw_circle(wrist, 6.5, skin)

## Capture the flag: bases with a light beam, flag poles and waving cloth (small and on the back when carried).
func _draw_flags(c: CanvasItem, view: Rect2) -> void:
	if flags.size() < 2:
		return
	for t in range(2):
		var f: Dictionary = flags[t]
		var team := Color("#3f8ff0") if t == 0 else Color("#e8493f")
		var home: Vector2 = f.home
		if view.grow(120.0).has_point(home): # the base: a glowing ring on the ground
			c.draw_arc(home + Vector2(0, 30), 46.0, 0.0, TAU, 40, Color(team, 0.8), 3.0)
			c.draw_circle(home + Vector2(0, 30), 40.0, Color(team, 0.18))
		var carried: bool = f.carrier != 0
		var p: Vector2 = f.pos
		if not carried and view.grow(300.0).has_point(p):
			c.draw_rect(Rect2(p.x - 6, p.y - 330, 12, 330), Color(team, 0.18))
			c.draw_rect(Rect2(p.x - 2, p.y - 330, 4, 330), Color(team.lightened(0.4), 0.35))
		var h := 40.0 if carried else 84.0
		var base := p + Vector2(0, 30) if not carried else p + Vector2(-12, 14)
		var top := base + Vector2(0, -h)
		c.draw_line(base, top, INK_COLOR, 4.0)
		c.draw_line(base, top, Color("#d8d8d8"), 2.0)
		var w := 0.55 if carried else 1.0
		var wave := sin(clock * 6.0 + t) * 4.0
		var cloth := PackedVector2Array([top, top + Vector2(46.0 * w, 5.0 + wave), top + Vector2(40.0 * w, 20.0 * w + wave * 0.5), top + Vector2(0, 28.0 * w)])
		c.draw_colored_polygon(cloth, team)
		c.draw_polyline(PackedVector2Array([top, cloth[1], cloth[2], cloth[3], top]), INK_COLOR, 2.0)

func _draw_actors() -> void:
	if not running:
		return
	var c := actors
	var font := ThemeDB.fallback_font
	for e in fx: # smoke goes behind the soldiers
		if e.kind == "smoke":
			var t: float = e.life / e.max
			_draw_puff(c, e.pos, e.size * (1.9 - t), Color(e.color, e.color.a * t))
	var view := _view_rect()
	_draw_void(c, view)
	_draw_freeze_waves(c)
	var mine := me()
	var near_pos: Vector2 = mine.pos if mine != null else camera.position
	_draw_flags(c, view)
	_draw_portals(c, view)
	for s: Soldier in soldiers.values():
		if s.emote_t > 0.0 and s.alive and not s.aboard and view.has_point(s.pos):
			_draw_emote(c, s)
	for p in pickups:
		if p.timer > 0.0 or not view.has_point(p.pos):
			continue
		if p.has("life") and p.life < 6.0 and int(p.life * 5.0) % 2 == 0:
			continue
		var at: Vector2 = p.pos + Vector2(0, sin(clock * 3.0 + p.pos.x) * 4.0)
		_draw_puff(c, at, 34.0, Color(1.0, 0.95, 0.6, 0.35))
		if p.kind is String:
			if p.kind == "health":
				_sprite(c, Art.medkit(), at)
			elif p.kind in ["bat", "sword", "katana"]:
				_sprite(c, Art.melee_texture(Data.melee_index(p.kind)), at, -0.5, 1.25)
				c.draw_string_outline(font, at + Vector2(-40, -26), _pickup_name(p.kind), HORIZONTAL_ALIGNMENT_CENTER, 80, 12, 4, Art.INK)
				c.draw_string(font, at + Vector2(-40, -26), _pickup_name(p.kind), HORIZONTAL_ALIGNMENT_CENTER, 80, 12, Color("#fff3b0"))
			else:
				var type: int = {"grenade": Data.FRAG, "smoke": Data.SMOKE, "hole": Data.HOLE, "sensor": Data.SENSOR, "web": Data.WEB, "spider": Data.SPIDER, "ice": Data.ICE}[p.kind]
				_sprite(c, Art.nade_texture(type), at, 0.0, 1.25)
				if type != Data.FRAG:
					var ring: Color = [Color.WHITE, Color("#ff5648"), Color("#c58bff"), Color("#ffd34a"), Color("#f4f6fa"), Color("#b78cff"), Color("#7fd6ff")][type]
					c.draw_arc(at, 22.0, clock * 3.0, clock * 3.0 + 4.5, 24, ring, 3.0, true)
		else:
			_sprite(c, Art.gun_texture(p.kind), at, -0.14, 1.05)
			if not royale or p.pos.distance_squared_to(near_pos) < 360000.0: # names only when close
				c.draw_string_outline(font, at + Vector2(-40, -22), Data.WEAPONS[p.kind].name, HORIZONTAL_ALIGNMENT_CENTER, 80, 12, 4, Art.INK)
				c.draw_string(font, at + Vector2(-40, -22), Data.WEAPONS[p.kind].name, HORIZONTAL_ALIGNMENT_CENTER, 80, 12, Color("#fff3b0"))
	for w in walls:
		var rect: Rect2 = w.rect
		c.draw_texture_rect(Art.ice_wall(rect.size.x, rect.size.y, 1.0 - w.hp / Data.WALL_HP), rect, false, Color(0.9, 0.95, 1.0) if w.get("flame", false) else Color.WHITE)
		if w.get("flame", false):
			_draw_wall_fire(c, rect)
	for i in range(bushes.size()):
		if not view.has_point(bushes[i]):
			continue
		if bush_burn[i] <= 0.0:
			_draw_bush(c, bushes[i], _bush_shake(bushes[i]))
		else:
			_draw_burnt(c, bushes[i], bush_burn[i])
	if quality >= 3: # ULTRA: soft shadows on the ground under every soldier
		for s: Soldier in soldiers.values():
			if not s.alive or s.aboard or not view.has_point(s.pos) or s.vanish > 0.0:
				continue
			var gy := s.pos.y + HALF.y
			for k in range(24):
				if solid_at(Vector2(s.pos.x, gy + k * 10.0)):
					gy += k * 10.0
					break
			var drop := clampf(1.0 - (gy - s.pos.y - HALF.y) / 240.0, 0.0, 1.0)
			if drop > 0.05:
				c.draw_set_transform(Vector2(s.pos.x, gy), 0.0, Vector2(1.0, 0.22))
				c.draw_circle(Vector2.ZERO, 22.0 * (0.6 + 0.4 * drop), Color(0, 0, 0, 0.32 * drop))
				c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for s: Soldier in soldiers.values():
		if not s.alive or s.aboard or not view.has_point(s.pos):
			continue
		var friendly := s == mine or (mine != null and not enemies(mine, s))
		if s.vanish > 0.0:
			if not friendly:
				continue
		if s.grass > 0.0 or (s.in_bush and s.reveal <= 0.0 and s.vanish <= 0.0):
			if s.grass > 0.0: # WU's disguise is the very same bush (or a cardboard box with the skin)
				var wsk := skin_of(s, -2)
				if not wsk.is_empty() and wsk.id == "wu_iceball":
					_draw_iceball(c, s.pos + Vector2(0, HALF.y), _shake_of(s))
				elif not wsk.is_empty():
					_draw_box(c, s.pos + Vector2(0, HALF.y), _shake_of(s))
				else:
					_draw_bush(c, s.pos + Vector2(0, HALF.y), _shake_of(s))
			if friendly:
				c.draw_string(font, s.pos + Vector2(-60, -50), s.name, HORIZONTAL_ALIGNMENT_CENTER, 120, 12, Color(1, 1, 1, 0.7))
			continue
		if s.brute:
			_draw_brute(c, s)
			continue
		if s.robot:
			_draw_robot(c, s)
			continue
		if s.flame > 0.0:
			_draw_flame(c, s)
		var look := _look(s)
		var size := 1.35 if s.boss else 1.0
		var walk := clock * 15.0 * signf(s.vel.x * s.aim.x + 0.001) if s.grounded and absf(s.vel.x) > 30.0 else 0.0
		var dancing := s.emote == "dance" and s.emote_t > 0.0 and s.grounded and absf(s.vel.x) < 30.0
		if dancing:
			walk = clock * 20.0
		var dpos := s.pos + (Vector2(sin(clock * 9.0) * 3.0, -absf(sin(clock * 9.0)) * 9.0) if dancing else Vector2.ZERO)
		var recoil := clampf(s.fire_cd - Data.WEAPONS[s.weapon()].delay + 0.09, 0.0, 0.09)
		var flash := Color(1.6, 0.6, 0.55) if s.hurt > 0.0 else Color.WHITE
		if s.vanish > 0.0:
			flash = Color(0.7, 0.85, 1.0, 0.3)
		if s.grounded:
			_draw_puff(c, s.pos + Vector2(0, 29), 20.0 * size, Color(0, 0, 0, 0.3))
		if s.chute:
			_draw_chute(c, s)
		if s.hero in [Data.AVA, Data.RISH, Data.SG, Data.GABA] and s.cat_look.is_empty():
			s.cat_look = Art.cat_look(s.look, s.hero)
		if s.flame <= 0.0: # while on fire ORI is only the burning circle
			Art.soldier(c, dpos, s.aim, look[0], look[1], s.weapon() + _skin_code(s), s.cat_look if s.hero in [Data.AVA, Data.RISH, Data.SG, Data.GABA] else s.look, walk, s.jetting, clock, size, clampf(s.vel.x / 2200.0, -0.18, 0.18), not s.grounded, recoil, flash, s.punch / Data.PUNCH_TIME, s.punch_dir, is_dual(s, s.weapon()))
		if s.id == my_id and laser and s.alive and s.flame <= 0.0 and not s.aboard and not s.chute:
			_draw_laser(c, s)
		if s.melee > 0 and s.flame <= 0.0:
			_draw_melee(c, s, size)
		if s.shock > 0.0:
			_draw_arcs(c, s.pos + Vector2(0, -8), 34.0 * size, Color("#fff36b"))
		if s.freeze > 0.0:
			_draw_ice_block(c, s)
		if s.web > 0.0:
			_draw_web(c, s)
		if s.spider > 0.0:
			_sprite(c, Art.nade_texture(Data.SPIDER), s.pos + Vector2(sin(clock * 20.0) * 2.0, -6), 0.0, 1.5)
		var top := s.pos + Vector2(0, -56 * size)
		var ally := s == mine or (mine != null and not enemies(mine, s))
		c.draw_rect(Rect2(top + Vector2(-25, -1), Vector2(50, 8)), Art.INK)
		var health := Color("#79e04a") if ally else Color("#ff5a47")
		var width := 46.0 * clampf(s.hp / s.max_hp, 0.0, 1.0)
		c.draw_rect(Rect2(top + Vector2(-23, 1), Vector2(width, 4)), health)
		c.draw_rect(Rect2(top + Vector2(-23, 1), Vector2(width, 1.5)), health.lightened(0.45))
		if s != mine:
			var tag := Color("#fdf8e4")
			if royale and s.tier >= 0:
				tag = Data.ROYALE_TIERS[s.tier].color
			c.draw_string_outline(font, top + Vector2(-60, -6), s.name, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, 4, Art.INK)
			c.draw_string(font, top + Vector2(-60, -6), s.name, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, tag)
		else:
			var tip := top + Vector2(0, -8 + sin(clock * 5.0) * 2.0)
			c.draw_colored_polygon(PackedVector2Array([tip + Vector2(-7, -8), tip + Vector2(7, -8), tip]), Color("#ffe14d"))
			c.draw_string_outline(font, tip + Vector2(-60, -12), s.name, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, 4, Art.INK)
			c.draw_string(font, tip + Vector2(-60, -12), s.name, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, Color("#ffe14d"))
	if mine != null and mine.alive and not over:
		_draw_aim_line(c, mine)
	for b in bullets:
		if b.weapon == Data.ROCKET:
			var dir: Vector2 = b.vel.normalized()
			c.draw_line(b.pos - dir * 20.0, b.pos, Art.INK, 11.0)
			c.draw_line(b.pos - dir * 18.0, b.pos, Color("#7d9650"), 7.0)
			c.draw_circle(b.pos, 5.5, Color("#e8613a"))
	for g in grenades:
		_sprite(c, Art.nade_texture(g.type), g.pos, g.pos.x * 0.05)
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
	for b in sg_balls:
		var big: float = [13.0, 15.0, 24.0][b.kind]
		var col: Color = [Color("#ff3b30"), Color("#ffd23f"), Color("#ff8a1f")][b.kind]
		c.draw_circle(b.pos, big + 4.0, Color(col, 0.35))
		c.draw_circle(b.pos, big, col)
		c.draw_circle(b.pos, big * 0.5, Color(1, 1, 0.9))
		if b.kind == 2:
			_draw_arcs(c, b.pos, 40.0, Color("#fff0a0"))
			_draw_arcs(c, b.pos, 30.0, Color("#ff5a1f"))
	for o in orbs:
		c.draw_circle(o.pos, 11.0, Color("#2b3a6b"))
		c.draw_circle(o.pos, 7.0, Color("#fff9b0"))
		_draw_arcs(c, o.pos, 22.0, Color("#fff36b"))
	_draw_pools(c, view)
	for z in zones:
		if z.kind == Data.SMOKE:
			_draw_smoke(c, z)
		elif z.kind == Data.HOLE:
			_draw_hole(c, z)
		else:
			_draw_trap(c, z)
	for s: Soldier in soldiers.values():
		if s.alive and not s.hidden() and (s.protect > 0.0 or s.shield > 0.0):
			var centre := s.pos + Vector2(0, -8)
			c.draw_circle(centre, 45.0, Color(0.45, 0.85, 1.0, 0.14))
			c.draw_arc(centre, 45.0, 0.0, TAU, 40, Color(0.6, 0.93, 1.0, 0.85), 3.0, true)
			c.draw_arc(centre, 38.0, clock * 3.0, clock * 3.0 + 1.4, 12, Color(1, 1, 1, 0.6), 3.0, true)
		if s.alive and not s.hidden() and s.hero == Data.SG:
			var inf := s.pos + Vector2(0, -8)
			if s.sg_stage == 2: # the supreme orange is ready
				c.draw_arc(inf, 52.0, clock * 2.0, clock * 2.0 + 4.2, 24, Color(1.0, 0.6, 0.15, 0.9), 3.0, true)
		if s.alive and not s.hidden() and s.absorb > 0.0: # Rish: a ring of green flame
			var mid := s.pos + Vector2(0, -8)
			c.draw_circle(mid, 46.0, Color(0.3, 0.95, 0.5, 0.13))
			c.draw_arc(mid, 46.0, 0.0, TAU, 40, Color(0.4, 1.0, 0.55, 0.85), 3.0, true)
			for k in range(8):
				var a := clock * 2.2 + k * TAU / 8.0
				var base := mid + Vector2(cos(a), sin(a)) * 46.0
				var h := 12.0 + 6.0 * sin(clock * 14.0 + k * 2.0)
				c.draw_colored_polygon(PackedVector2Array([base + Vector2(-5, 0), base + Vector2(5, 0), base + Vector2(0, -h)]), Color(0.35, 0.95, 0.5, 0.85))
				c.draw_colored_polygon(PackedVector2Array([base + Vector2(-2.5, 0), base + Vector2(2.5, 0), base + Vector2(0, -h * 0.55)]), Color(0.9, 1.0, 0.8, 0.9))

## The dotted sight line out of the gun, as in Mini Militia.
func _draw_aim_line(c: CanvasItem, s: Soldier) -> void:
	var from: Vector2 = s.pos + Vector2(0, -6) + s.aim * (Data.WEAPONS[s.weapon()].len + 14.0)
	var reach := 230.0 + 60.0 * (scope - 1)
	var dist := 0.0
	var phase := fposmod(clock * 40.0, 18.0)
	var d := phase
	while d < reach:
		var at: Vector2 = from + s.aim * d
		if solid_at(at):
			break
		c.draw_circle(at, 2.6, Color(1, 1, 1, 0.8 * (1.0 - d / reach)))
		d += 18.0

## Charred remains of a bush; it grows back when the timer runs out.
func _draw_burnt(c: CanvasItem, base: Vector2, left: float) -> void:
	var grow := clampf(1.0 - left / 1.5, 0.0, 1.0) if left < 1.5 else 0.0
	c.draw_texture_rect(Art.puff(), Rect2(base + Vector2(-34, -10), Vector2(68, 20)), false, Color(0.05, 0.04, 0.03, 0.55))
	for k in range(5):
		var x := -22.0 + k * 11.0
		c.draw_line(base + Vector2(x, 0), base + Vector2(x + sin(k * 3.1) * 4.0, -8.0 - 6.0 * absf(sin(k * 2.0))), Color("#2a2420"), 3.0)
	if left > Data.GRASS_REGROW - 3.0:
		for k in range(4):
			var f := base + Vector2(-20.0 + k * 14.0, -14.0 - absf(sin(clock * 9.0 + k * 2.0)) * 14.0)
			c.draw_circle(f, 9.0, Color("#ff7a1f"))
			c.draw_circle(f + Vector2(0, 2), 5.0, Color("#ffe27a"))
	elif grow > 0.0:
		_draw_bush(c, base, 0.0)

func _shake_of(s: Soldier) -> float:
	return sin(clock * 14.0) * 3.0 if absf(s.vel.x) > 30.0 else 0.0

## Hiding grass rustles exactly like WU's when someone walks inside it.
func _bush_shake(base: Vector2) -> float:
	for s: Soldier in soldiers.values():
		if s.alive and s.in_bush and s.grass <= 0.0 and absf(s.pos.x - base.x) < 30.0 and absf(s.pos.y + HALF.y - base.y) < 22.0:
			return _shake_of(s)
	return 0.0

func _draw_bush(c: CanvasItem, base: Vector2, shake_x: float) -> void:
	var sway := sin(clock * 2.0) * 1.5 + shake_x
	for blob in [Vector3(-17, -14, 17), Vector3(17, -14, 17), Vector3(0, -30, 21), Vector3(-8, -12, 18), Vector3(10, -10, 16)]:
		c.draw_circle(base + Vector2(blob.x + sway, blob.y), blob.z + 2.0, Color("#1f4426"))
		c.draw_circle(base + Vector2(blob.x + sway, blob.y), blob.z, Color("#4d9a3c"))
		c.draw_circle(base + Vector2(blob.x + sway - 5, blob.y - 6), blob.z * 0.4, Color("#78c254"))
	for i in range(11):
		var x := -30.0 + i * 6.0
		var h := 24.0 + 16.0 * absf(sin(i * 2.3))
		c.draw_colored_polygon(PackedVector2Array([base + Vector2(x - 4, 0), base + Vector2(x + sway * 2.0, -h), base + Vector2(x + 4, 0)]), Color("#3f8a33") if i % 2 == 0 else Color("#69b445"))

func _draw_flame(c: CanvasItem, s: Soldier) -> void:
	var centre := s.pos + Vector2(0, -8)
	c.draw_circle(centre, Data.FLAME_RADIUS, Color(0.2, 0.45, 1.0, 0.09))
	c.draw_arc(centre, Data.FLAME_RADIUS, 0.0, TAU, 64, Color(0.4, 0.65, 1.0, 0.55), 2.5, true)
	for i in range(14):
		var a := TAU * i / 14.0 + clock * 3.0
		var out := Vector2.from_angle(a)
		var length := 52.0 + 16.0 * absf(sin(clock * 9.0 + i * 2.0))
		c.draw_colored_polygon(PackedVector2Array([centre + out.rotated(-0.24) * 30.0, centre + out.rotated(0.3) * length, centre + out.rotated(0.24) * 30.0]), Color("#2f6bff"))
	c.draw_circle(centre, 33.0, Color("#2f6bff"))
	c.draw_circle(centre, 24.0, Color("#6fc3ff"))
	c.draw_circle(centre, 13.0 + sin(clock * 11.0) * 2.0, Color("#eaffff"))
	var mine := me()
	for other: Soldier in soldiers.values(): # streams of stolen health
		if other.alive and enemies(s, other) and s.pos.distance_to(other.pos) < Data.FLAME_RADIUS and (not other.hidden() or other == mine):
			for k in range(6):
				var t := fposmod(clock * 1.8 + k / 6.0, 1.0)
				c.draw_circle(other.pos.lerp(s.pos, t) + Vector2(0, -8 + sin(t * TAU) * 9.0), 3.5, Color("#9fe0ff"))

func _draw_arcs(c: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	for i in range(5):
		var a := randf() * TAU
		var pts := PackedVector2Array()
		for k in range(4):
			pts.append(at + Vector2.from_angle(a + k * 0.28) * radius * randf_range(0.55, 1.15))
		c.draw_polyline(pts, color, 2.5, true)

## Sensor blasts and spider bombs waiting for someone to step close.
func _draw_trap(c: CanvasItem, z: Dictionary) -> void:
	var sensor: bool = z.kind == Data.SENSOR
	var armed: bool = z.age > 0.6
	var reach: float = Data.SENSOR_RADIUS if sensor else Data.SPIDER_RADIUS
	var mine := me()
	var owner_s: Soldier = soldiers.get(z.owner)
	var ours: bool = mine == null or owner_s == null or not enemies(owner_s, mine)
	c.draw_arc(z.pos, reach, 0.0, TAU, 36, Color("#ffd34a" if sensor else "#b78cff", (0.35 if ours else 0.12) * (0.6 + 0.4 * sin(clock * 4.0))), 2.0, true)
	_sprite(c, Art.nade_texture(z.kind), z.pos + Vector2(0, -6 if sensor else -4), 0.0, 1.2)
	if sensor and armed and fmod(clock * 2.0, 1.0) < 0.5:
		c.draw_circle(z.pos + Vector2(0, -12), 3.2, Color("#ff3d3d"))

## Frozen solid: a glassy ice block with frost, a cold shine and falling ice dust.
func _draw_ice_block(c: CanvasItem, s: Soldier) -> void:
	var melt := clampf(s.freeze / 0.6, 0.0, 1.0)
	var r := Rect2(s.pos + Vector2(-23, -42), Vector2(46, 76))
	var pts := PackedVector2Array([r.position + Vector2(5, 0), r.position + Vector2(r.size.x - 5, 0), r.position + Vector2(r.size.x, 8), r.position + Vector2(r.size.x, r.size.y - 6), r.position + Vector2(r.size.x - 6, r.size.y), r.position + Vector2(6, r.size.y), r.position + Vector2(0, r.size.y - 8), r.position + Vector2(0, 8)])
	_draw_puff(c, s.pos, 54.0, Color(0.5, 0.85, 1.0, 0.25 * melt))
	c.draw_colored_polygon(pts, Color(0.55, 0.85, 1.0, 0.42 * melt))
	c.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.88, 0.97, 1.0, 0.95 * melt), 3.0)
	c.draw_line(r.position + Vector2(8, 10), r.position + Vector2(8, 46), Color(1, 1, 1, 0.65 * melt), 3.0)
	c.draw_line(r.position + Vector2(14, 8), r.position + Vector2(22, 8), Color(1, 1, 1, 0.55 * melt), 2.0)
	c.draw_line(r.position + Vector2(30, 20), r.position + Vector2(38, 52), Color(1, 1, 1, 0.3 * melt), 2.0)
	for i in range(4): # frost spikes on top
		var bx := r.position.x + 7.0 + i * 11.0
		c.draw_colored_polygon(PackedVector2Array([Vector2(bx - 4, r.position.y + 1), Vector2(bx, r.position.y - 9 - (i % 2) * 6), Vector2(bx + 4, r.position.y + 1)]), Color(0.85, 0.96, 1.0, 0.9 * melt))
	for i in range(6): # ice dust
		var life := fposmod(clock * 0.8 + i * 0.17, 1.0)
		c.draw_circle(Vector2(r.position.x + 4.0 + i * 7.5, r.position.y + 6 + life * 70.0), 1.5, Color(0.9, 0.98, 1.0, (1.0 - life) * melt))
	if s.id == my_id:
		var font := ThemeDB.fallback_font
		c.draw_string(font, s.pos + Vector2(-50, -74), "FROZEN  %.1f" % s.freeze, HORIZONTAL_ALIGNMENT_CENTER, 100, 18, Color(0.8, 0.95, 1.0))

## GABA's freeze wave: icy rings racing out, ice shards along the ground and a cold flash.
func _draw_freeze_waves(c: CanvasItem) -> void:
	for i in range(freeze_waves.size() - 1, -1, -1):
		var wv: Dictionary = freeze_waves[i]
		var age: float = clock - float(wv.t0)
		if age > 1.4:
			freeze_waves.remove_at(i)
			continue
		var p := clampf(age / 0.6, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - p, 3.0)
		var r: float = float(wv.max) * e
		var fade := 1.0 - clampf((age - 0.4) / 1.0, 0.0, 1.0)
		var at: Vector2 = wv.pos
		c.draw_circle(at, r, Color(0.6, 0.88, 1.0, 0.10 * fade))
		for k in range(3):
			var rr := r * (1.0 - k * 0.06)
			c.draw_arc(at, rr, 0.0, TAU, 96, Color(0.75 + k * 0.08, 0.93, 1.0, (0.9 - k * 0.25) * fade), 6.0 - k * 2.0)
		for j in range(28): # shards riding the ring
			var a := TAU * j / 28.0 + age * 0.4
			var base := at + Vector2.from_angle(a) * r
			var tip := base + Vector2.from_angle(a) * (18.0 + 14.0 * float(j % 3))
			c.draw_line(base, tip, Color(0.9, 0.98, 1.0, 0.85 * fade), 3.0)
		_draw_puff(c, at, 120.0 * (1.0 - p) + 40.0, Color(0.8, 0.95, 1.0, 0.6 * (1.0 - p)))

## WU's box skin: a cardboard box (feet at `foot`), which jiggles when someone brushes past it.
func _draw_iceball(c: CanvasItem, foot: Vector2, shake: float) -> void:
	var o := foot + Vector2(shake * 4.0, -22)
	_draw_puff(c, foot, 22.0, Color(0, 0, 0, 0.3))
	c.draw_circle(o, 28.0, Color(0.6, 0.85, 1.0, 0.2))
	c.draw_circle(o, 23.0, Color(INK_COLOR))
	c.draw_circle(o, 21.0, Color("#8fd0f2"))
	c.draw_circle(o + Vector2(-4, -5), 12.0, Color("#d8f2ff"))
	c.draw_circle(o + Vector2(-8, -10), 4.5, Color(1, 1, 1, 0.95))

func _draw_box(c: CanvasItem, foot: Vector2, shake: float) -> void:
	var o := foot + Vector2(shake * 4.0, 0)
	var body := Rect2(o + Vector2(-21, -42), Vector2(42, 42))
	_draw_puff(c, foot, 22.0, Color(0, 0, 0, 0.3))
	c.draw_rect(body, Color(INK_COLOR))
	c.draw_rect(body.grow(-2.5), Color("#c9954f"))
	c.draw_rect(Rect2(body.position + Vector2(2.5, 2.5), Vector2(body.size.x - 5, 9)), Color("#dcaa63"))
	c.draw_rect(Rect2(o + Vector2(-5, -42), Vector2(10, 42)), Color("#e8dcb8"))
	c.draw_line(body.position + Vector2(2.5, 11.5), body.position + Vector2(body.size.x - 2.5, 11.5), Color("#8a5f2a"), 2.0)
	c.draw_string(ThemeDB.fallback_font, o + Vector2(-20, -14), "UP", HORIZONTAL_ALIGNMENT_CENTER, 14, 11, Color("#5a3a14"))
	c.draw_line(o + Vector2(10, -24), o + Vector2(10, -14), Color("#5a3a14"), 2.0)
	c.draw_colored_polygon(PackedVector2Array([o + Vector2(7, -22), o + Vector2(10, -28), o + Vector2(13, -22)]), Color("#5a3a14"))

func _draw_web(c: CanvasItem, s: Soldier) -> void:
	var centre := s.pos + Vector2(0, -2)
	var fade := clampf(s.web / 0.6, 0.0, 1.0)
	var white := Color(0.96, 0.97, 1.0, 0.9 * fade)
	for i in range(8):
		var out := Vector2.from_angle(TAU * i / 8.0 + 0.2)
		c.draw_line(centre, centre + out * 44.0, white, 2.0, true)
	for ring in [16.0, 30.0, 44.0]:
		var pts := PackedVector2Array()
		for i in range(9):
			var a := TAU * i / 8.0 + 0.2
			pts.append(centre + Vector2.from_angle(a) * (ring - sin(a * 2.0) * 3.0))
		c.draw_polyline(pts, white, 1.6, true)

func _draw_smoke(c: CanvasItem, z: Dictionary) -> void:
	var grow: float = clampf((z.max - z.life) * 2.2, 0.15, 1.0)
	var fade: float = clampf(z.life / 1.5, 0.0, 1.0)
	for i in range(26):
		var a := i * 2.4 + clock * (0.25 if i % 2 == 0 else -0.2)
		var dist := Data.SMOKE_RADIUS * 0.78 * sqrt((i + 0.5) / 26.0) * grow
		var at: Vector2 = z.pos + Vector2.from_angle(a) * dist
		var color := Color("#d6261f") if i % 3 != 0 else Color("#8f1210")
		_draw_puff(c, at, (48.0 + 10.0 * sin(clock * 2.0 + i)) * grow, Color(color, 0.58 * fade))
	c.draw_arc(z.pos, Data.SMOKE_RADIUS * grow, 0.0, TAU, 48, Color(1.0, 0.3, 0.25, 0.35 * fade), 2.0, true)

func _draw_hole(c: CanvasItem, z: Dictionary) -> void:
	var k: float = clampf(minf((z.max - z.life) * 5.0, z.life * 4.0), 0.0, 1.0)
	var maker: Soldier = soldiers.get(z.owner)
	if maker != null and maker.hero == Data.SG: # SG's yellow ball pulls like a golden black hole
		_draw_puff(c, z.pos, 105.0 * k, Color(0.9, 0.6, 0.05, 0.75))
		for i in range(4):
			var a := clock * 7.0 + i * TAU / 4.0
			for n in range(3):
				c.draw_arc(z.pos, (30.0 + n * 17.0) * k, a - n * 0.7, a - n * 0.7 + 1.1, 14, Color("#ffe27a", 0.95 - n * 0.25), 6.0 - n * 1.4, true)
		c.draw_circle(z.pos, 26.0 * k, Color("#3a2200"))
		c.draw_arc(z.pos, 27.0 * k, 0.0, TAU, 40, Color("#fff0b0"), 2.5, true)
		return
	_draw_puff(c, z.pos, 105.0 * k, Color(0.25, 0.05, 0.45, 0.75))
	for i in range(4):
		var a := clock * 7.0 + i * TAU / 4.0
		for n in range(3):
			c.draw_arc(z.pos, (30.0 + n * 17.0) * k, a - n * 0.7, a - n * 0.7 + 1.1, 14, Color("#b678ff", 0.95 - n * 0.25), 6.0 - n * 1.4, true)
	c.draw_circle(z.pos, 26.0 * k, Color("#05020a"))
	c.draw_arc(z.pos, 27.0 * k, 0.0, TAU, 40, Color("#e8c8ff"), 2.5, true)

func _draw_glow() -> void:
	if not running:
		return
	var c := glow
	for s: Soldier in soldiers.values():
		if not s.alive or s.hidden():
			continue
		if s.flame > 0.0:
			_draw_puff(c, s.pos + Vector2(0, -8), 95.0 + sin(clock * 8.0) * 8.0, Color(0.15, 0.45, 1.0, 0.8))
		if s.ring > 0.0:
			var centre := s.pos + Vector2(0, -8)
			_draw_puff(c, centre, Data.RING_RADIUS, Color(1.0, 0.35, 0.65, 0.16))
			c.draw_arc(centre, Data.RING_RADIUS, 0.0, TAU, 64, Color(1.0, 0.55, 0.8, 0.8), 5.0, true)
			var wave_t := fposmod(clock * 1.4, 1.0)
			c.draw_arc(centre, Data.RING_RADIUS * wave_t, 0.0, TAU, 48, Color(1.0, 0.7, 0.9, 1.0 - wave_t), 3.0, true)
			for i in range(7):
				var t := fposmod(clock * 0.7 + i / 7.0, 1.0)
				var plus := centre + Vector2(sin(i * 2.6) * Data.RING_RADIUS * 0.6, 40.0 - t * 90.0)
				c.draw_line(plus - Vector2(6, 0), plus + Vector2(6, 0), Color(0.6, 1.0, 0.6, 1.0 - t), 3.0)
				c.draw_line(plus - Vector2(0, 6), plus + Vector2(0, 6), Color(0.6, 1.0, 0.6, 1.0 - t), 3.0)
		if s.jetting and quality > 0:
			_draw_puff(c, s.pos + Vector2(-signf(s.aim.x) * 13, 22), 30.0, Color(1.0, 0.5, 0.15, 0.55))
	for beam in beams:
		if beam.get("tracer", false):
			var ta: float = clampf(beam.life / beam.max, 0.0, 1.0)
			c.draw_line(beam.from, beam.to, Color(1, 1, 1, ta * 0.9), 2.0, true)
			continue
		c.draw_line(beam.from, beam.to, Color(1.0, 0.15, 0.35, 0.55), 11.0, true)
		c.draw_line(beam.from, beam.to, Color(1.0, 0.45, 0.6, 0.95), 5.5, true)
		c.draw_line(beam.from, beam.to, Color(1, 1, 1, 1), 2.2, true)
		_draw_puff(c, beam.to, 20.0, Color(1.0, 0.3, 0.45, 0.8))
	for b in sg_balls:
		var gc: Color = [Color(1.0, 0.2, 0.15, 0.7), Color(1.0, 0.85, 0.2, 0.7), Color(1.0, 0.5, 0.1, 0.85)][b.kind]
		_draw_puff(c, b.pos, [60.0, 64.0, 130.0][b.kind], gc)
	for o in orbs:
		_draw_puff(c, o.pos, 38.0, Color(1.0, 0.9, 0.2, 0.8))
	for b in bullets:
		var dir: Vector2 = b.vel.normalized()
		var color: Color = Data.WEAPONS[b.weapon].color
		if b.weapon == Data.ROCKET:
			_draw_puff(c, b.pos - dir * 22.0, 22.0, Color(1.0, 0.55, 0.2, 0.85))
			continue
		if b.weapon == Data.ARC: # a crackling ball of electricity
			_draw_puff(c, b.pos, 26.0, Color(0.5, 0.9, 1.0, 0.55))
			_draw_puff(c, b.pos, 11.0, Color(1, 1, 1, 0.95))
			for k in range(4):
				var a := randf() * TAU
				var mid: Vector2 = b.pos + Vector2.from_angle(a) * randf_range(8, 14) + dir.orthogonal() * randf_range(-5, 5)
				c.draw_polyline(PackedVector2Array([b.pos, mid, b.pos + Vector2.from_angle(a + randf_range(-0.7, 0.7)) * randf_range(16, 26)]), Color(0.7, 0.95, 1.0, 0.9), 2.0)
			continue
		if b.weapon == Data.AWM:
			c.draw_line(b.pos - dir * minf(b.pos.distance_to(b.get("from", b.pos)), 520.0), b.pos, Color(1, 1, 1, 0.95), 2.4, true)
			continue
		var length := 60.0 if b.weapon == Data.SNIPER else (40.0 if b.weapon == Data.DEAGLE else 28.0)
		c.draw_polyline_colors(PackedVector2Array([b.pos - dir * length, b.pos]), PackedColorArray([Color(color, 0.0), color]), 4.5)
		_draw_puff(c, b.pos, 9.0, Color(color, 0.8))
		if quality >= 3:
			_draw_puff(c, b.pos, 24.0, Color(color, 0.22))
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


# ---------------------------------------------------------------- battle royale

const LOOT_TABLE := [[Data.PISTOL, 8], [Data.ASSAULT, 18], [Data.SHOTGUN, 13], [Data.SNIPER, 6], [Data.ROCKET, 4], [Data.AWM, 3], [Data.FLAMER, 4], [Data.LASER, 3], [Data.ARC, 3], [Data.MINIGUN, 2], [Data.SPAS, 6], [Data.UZI, 8], [Data.MP5, 8], [Data.DEAGLE, 6], [Data.AK47, 6], [Data.P90, 5], [Data.MP40, 6], [Data.M1887, 4], ["bat", 3], ["sword", 3], ["katana", 2], ["health", 22], ["grenade", 12], ["smoke", 5], ["sensor", 4], ["hole", 1], ["ice", 3], ["spider", 2], ["web", 1]]

## The plane crosses any map in the same 28 seconds, so a bigger map means a faster plane.
func plane_speed() -> float:
	return Data.ROYALE_PLANE_SPEED * maxf(1.0, world.x / 12000.0)

func _plane_pos() -> Vector2:
	return Vector2(plane_x, Data.ROYALE_PLANE_Y)

func _loot_kind(rng: RandomNumberGenerator) -> Variant:
	var total := 0
	for row in LOOT_TABLE:
		total += row[1]
	var roll := rng.randi() % total
	for row in LOOT_TABLE:
		roll -= row[1]
		if roll < 0:
			return row[0]
	return "health"

func _royale_setup() -> void:
	br_clock = 0.0
	plane_x = 0.0
	zone_l = 0.0
	zone_r = world.x
	zone_from = Vector2(zone_l, zone_r)
	zone_to = zone_from
	_net_zone = zone_from
	zone_phase = -1
	zone_timer = 30.0
	zone_shrinking = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for spot in Royale.level(map_index).loot:
		pickups.append({"pos": Vector2(spot[0], spot[1]), "kind": _loot_kind(rng), "timer": 0.0, "once": true})
	for s: Soldier in soldiers.values():
		s.aboard = true
		s.protect = 0.0
		s.slots = [Data.PISTOL, Data.PISTOL]
		s.slot = 0
		s.grenades = 1
		s.pos = _plane_pos()
		s.net_pos = s.pos
		s.jump_x = randf_range(1500.0, world.x - 900.0)
	alive_count = soldiers.size()
	red_times.clear()
	var windows := [[85.0, 150.0], [190.0, 260.0], [290.0, 360.0]]
	windows.shuffle()
	for i in range(2 + (1 if randf() < 0.5 else 0)):
		red_times.append(randf_range(windows[i][0], windows[i][1]))
	drop_times = [randf_range(75.0, 110.0), randf_range(170.0, 230.0)]
	_zone_hurt = 0.0

func player_jump() -> void:
	var s := me()
	if not royale or s == null or not s.aboard or not s.alive:
		return
	_do_jump(s)
	if online:
		if multiplayer.is_server():
			net_jumped.rpc(s.id, s.pos)
		else:
			net_jump_req.rpc_id(1)

func _do_jump(s: Soldier) -> void:
	s.aboard = false
	s.chute = true
	s.vel = Vector2(plane_speed() * 0.4, 60.0)
	s.fuel = 100.0
	s.goal = Vector2.ZERO
	_sound("pickup", s.pos)
	# the player is the jump master: the bots of the team jump with them
	if not s.bot and squad > 1 and royale and is_authority():
		for o: Soldier in soldiers.values():
			if o != s and o.bot and o.alive and o.aboard and o.team == s.team:
				_host_jump(o)
				o.vel.x += randf_range(-70.0, 70.0)

## True while a living human teammate is still on the plane: their bots wait for them to jump.
func _human_mate_aboard(s: Soldier) -> bool:
	if squad <= 1 or not royale:
		return false
	for o: Soldier in soldiers.values():
		if o != s and not o.bot and o.alive and o.aboard and o.team == s.team:
			return true
	return false

## The living human teammate of a bot (null when there is none).
func _human_mate(s: Soldier) -> Soldier:
	if squad <= 1:
		return null
	for o: Soldier in soldiers.values():
		if o != s and not o.bot and o.alive and o.team == s.team:
			return o
	return null

func _host_jump(s: Soldier) -> void:
	if not s.aboard:
		return
	_do_jump(s)
	if online:
		net_jumped.rpc(s.id, s.pos)

@rpc("any_peer", "call_remote", "reliable")
func net_jump_req() -> void:
	var s := _sender()
	if s != null and royale and s.aboard:
		_host_jump(s)

@rpc("authority", "call_remote", "reliable")
func net_jumped(id: int, at: Vector2) -> void:
	var s: Soldier = soldiers.get(id)
	if s == null or not s.aboard:
		return
	_do_jump(s)
	s.pos = at
	s.net_pos = at

func _in_zone(x: float, margin := 0.0) -> bool:
	return x >= zone_l + margin and x <= zone_r - margin

func _zone_dps() -> float:
	return Data.ROYALE_PHASES[clampi(zone_phase, 0, Data.ROYALE_PHASES.size() - 1)].dps

## Host: zone phases, damage, danger zones, air drops.
func _update_royale(delta: float) -> void:
	_zone_step(delta)
	for t in red_times.duplicate():
		if br_clock >= t:
			red_times.erase(t)
			_start_red()
	for t in drop_times.duplicate():
		if br_clock >= t:
			drop_times.erase(t)
			_start_drop()
	_zone_hurt += delta
	if _zone_hurt >= 0.5:
		var dps := _zone_dps() if zone_phase >= 0 else 0.0
		for s: Soldier in soldiers.values():
			if s.alive and not s.aboard and dps > 0.0 and not _in_zone(s.pos.x):
				_drain(s, dps * _zone_hurt, 0, "THE ZONE")
		_zone_hurt = 0.0
	_royale_tick -= delta
	if _royale_tick <= 0.0:
		_royale_tick = 0.2
		alive_count = soldiers.values().filter(func(o: Soldier): return o.alive).size()
		if online and multiplayer.is_server():
			net_royale.rpc(br_clock, zone_l, zone_r, zone_phase, zone_timer, zone_shrinking, zone_to, alive_count)

func _zone_step(delta: float) -> void:
	var phases: Array = Data.ROYALE_PHASES
	if zone_phase >= phases.size():
		return
	zone_timer -= delta
	if zone_phase == -1:
		if zone_timer <= 0.0:
			_begin_phase(0)
		return
	if not zone_shrinking:
		if zone_timer <= 0.0:
			zone_shrinking = true
			zone_timer = phases[zone_phase].shrink
			zone_from = Vector2(zone_l, zone_r)
			_say("THE ZONE IS SHRINKING", 3.0)
			if online:
				net_say.rpc("THE ZONE IS SHRINKING", 3.0)
		return
	var t := 1.0 - clampf(zone_timer / phases[zone_phase].shrink, 0.0, 1.0)
	zone_l = lerpf(zone_from.x, zone_to.x, t)
	zone_r = lerpf(zone_from.y, zone_to.y, t)
	if zone_timer <= 0.0:
		zone_l = zone_to.x
		zone_r = zone_to.y
		zone_shrinking = false
		if zone_phase + 1 < phases.size():
			_begin_phase(zone_phase + 1)
		else:
			zone_phase = phases.size()

func _begin_phase(p: int) -> void:
	zone_phase = p
	zone_shrinking = false
	zone_timer = Data.ROYALE_PHASES[p].wait
	zone_from = Vector2(zone_l, zone_r)
	var width := maxf(170.0, (world.x - 1400.0) * Data.ROYALE_PHASES[p].keep)
	width = minf(width, zone_r - zone_l - 60.0)
	var left := randf_range(zone_l, zone_r - width)
	if p == 0:
		left = clampf(left, 600.0, zone_r - width)
	zone_to = Vector2(left, left + width)
	var text := "SAFE ZONE %d  •  NEXT SHRINK IN %ds" % [p + 1, int(zone_timer)]
	_say(text, 4.0)
	if online:
		net_say.rpc(text, 4.0)

@rpc("authority", "call_remote", "reliable")
func net_say(text: String, seconds: float) -> void:
	_say(text, seconds)

@rpc("authority", "call_remote", "unreliable_ordered")
func net_royale(clock_value: float, zl: float, zr: float, phase: int, timer: float, shrinking: bool, target: Vector2, alive: int) -> void:
	br_clock = clock_value
	_net_zone = Vector2(zl, zr)
	zone_phase = phase
	zone_timer = timer
	zone_shrinking = shrinking
	zone_to = target
	alive_count = alive

func _start_red() -> void:
	var lo := maxf(zone_l, 1700.0) + Data.ROYALE_RED_HALF
	var hi := minf(zone_r, world.x - 300.0) - Data.ROYALE_RED_HALF
	if hi <= lo:
		lo = 1700.0
		hi = world.x - 600.0
	var cx := randf_range(lo, hi)
	var seed_value := randi()
	if online:
		net_red.rpc(cx - Data.ROYALE_RED_HALF, cx + Data.ROYALE_RED_HALF, seed_value)
	net_red(cx - Data.ROYALE_RED_HALF, cx + Data.ROYALE_RED_HALF, seed_value)

@rpc("authority", "call_remote", "reliable")
func net_red(x0: float, x1: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	reds.append({"x0": x0, "x1": x1, "age": 0.0, "next": 0.0, "rng": rng})
	_say("DANGER ZONE INCOMING  •  GET OUT OF THE RED", 4.0)
	_sound("power", Vector2(x0, 0))

func _start_drop() -> void:
	var lo := maxf(zone_l, 1700.0) + 200.0
	var hi := minf(zone_r, world.x - 300.0) - 200.0
	if hi <= lo:
		lo = 1700.0
		hi = world.x - 600.0
	var x := randf_range(lo, hi)
	if online:
		net_drop.rpc(x)
	net_drop(x)

@rpc("authority", "call_remote", "reliable")
func net_drop(x: float) -> void:
	_zone_count += 1
	drops.append({"x": x, "y": 0.0, "land": _drop_spot(Vector2(x, 0.0)).y + 30.0, "uid": _zone_count})
	_say("RARE DROP INCOMING  •  FOLLOW THE BEAM", 4.0)

@rpc("authority", "call_remote", "reliable")
func net_drop_landed(x: float, y: float, uid: int) -> void:
	for i in range(drops.size() - 1, -1, -1):
		if drops[i].uid == uid:
			drops.remove_at(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9000 + uid
	var guns := [Data.AWM, Data.LASER, Data.FLAMER, Data.ROCKET, Data.SNIPER, Data.MINIGUN, Data.ARC]
	guns.shuffle()
	var kinds: Array = [guns[0], guns[1], "health", ["ice", "web", "spider", "hole"][rng.randi() % 4]]
	if guns.size() > 2 and rng.randf() < 0.5:
		kinds.append(guns[2])
	for i in range(kinds.size()):
		pickups.append({"pos": Vector2(x + (i - kinds.size() * 0.5) * 46.0, y - 30.0), "kind": kinds[i], "timer": 0.0, "once": true})
	_fx("ring", Vector2(x, y), Vector2.ZERO, 0.6, Color("#ffd34a"), 120.0)
	_sound("pickup", Vector2(x, y))

## Solo: fighters still alive. Duo/squad: teams still alive.
func _groups_alive() -> int:
	var alive: Array = soldiers.values().filter(func(o: Soldier): return o.alive)
	if squad <= 1:
		return alive.size()
	var teams := {}
	for o: Soldier in alive:
		teams[o.team] = true
	return teams.size()

func _check_royale_end() -> void:
	if over or not is_authority():
		return
	var alive: Array = soldiers.values().filter(func(o: Soldier): return o.alive)
	var humans := alive.filter(func(o: Soldier): return not o.bot).size()
	if _groups_alive() <= 1 or humans == 0:
		if _groups_alive() == 1:
			for o: Soldier in alive:
				o.place = 1
		_finish("CHAMPION")

## Every peer: missiles, air drops and fire pools are simulated locally from shared events.
func _update_royale_objects(delta: float) -> void:
	for i in range(reds.size() - 1, -1, -1):
		var r: Dictionary = reds[i]
		r.age += delta
		if r.age > 4.0 and r.age < 4.0 + Data.ROYALE_RED_TIME:
			r.next -= delta
			while r.next <= 0.0:
				r.next += 0.14 + r.rng.randf() * 0.06
				var x: float = r.rng.randf_range(r.x0, r.x1)
				var land := _drop_spot(Vector2(x, 0.0)).y + 30.0
				missiles.append({"x": x, "t": 0.0, "fall": 1.3 + r.rng.randf() * 0.3, "land": land})
		if r.age > 4.5 + Data.ROYALE_RED_TIME:
			reds.remove_at(i)
	for i in range(missiles.size() - 1, -1, -1):
		var m: Dictionary = missiles[i]
		m.t += delta
		if m.t >= m.fall:
			var at := Vector2(m.x, m.land - 6.0)
			missiles.remove_at(i)
			_fx("flash", at, Vector2.ZERO, 0.16, Color("#fff0b0"), 120.0)
			_fx("ring", at, Vector2.ZERO, 0.3, Color("#ff9a5c"), BLAST_RADIUS)
			for k in range(5):
				var out := Vector2.from_angle(randf() * TAU) * randf_range(20, 200)
				_fx("fire", at + out * 0.1, out, randf_range(0.25, 0.5), Color("#ff9a2e"), randf_range(16, 32))
			_scorch(at)
			_burn_near(at, BLAST_RADIUS)
			var mine := me()
			if mine != null and absf(mine.pos.x - at.x) < 600.0:
				_sound("boom", at)
				shake = maxf(shake, 7.0 * clampf(1.0 - mine.pos.distance_to(at) / 700.0, 0.0, 1.0))
			_blast_damage(at, 0, 70.0, "MISSILE")
	for i in range(drops.size() - 1, -1, -1):
		var d: Dictionary = drops[i]
		d.y = minf(d.land, d.y + 190.0 * delta)
		if d.y >= d.land and is_authority():
			if online:
				net_drop_landed.rpc(d.x, d.land, d.uid)
			net_drop_landed(d.x, d.land, d.uid)
	for i in range(pools.size() - 1, -1, -1):
		var pool: Dictionary = pools[i]
		pool.age += delta
		if pool.age >= pool.delay and pool.age - pool.delay < Data.AVA_FLAME_TIME:
			if pool.age - pool.delay < delta * 1.5:
				_fx("flash", pool.pos, Vector2.ZERO, 0.2, Color("#ffd27a"), 120.0)
				_sound("flame", pool.pos)
			var bases: PackedVector2Array = pool.bases
			for k in range(2):
				var b := bases[randi() % bases.size()]
				_fx("fire", b + Vector2(randf_range(-8, 8), -randf_range(4, 40)), Vector2(randf_range(-20, 20), randf_range(-190, -90)), randf_range(0.35, 0.7), Color("#ff9a2e"), randf_range(16, 30))
		elif pool.age - pool.delay >= Data.AVA_FLAME_TIME:
			pools.remove_at(i)

func _throw_alcohol(s: Soldier, origin: Vector2, dir: Vector2) -> void:
	var vel0 := dir * 640.0 + Vector2(0, -90)
	var pos := origin + dir * 18.0
	var vel := vel0
	var t := 0.0
	for i in range(100):
		vel.y += 1000.0 / 60.0
		var next := pos + vel / 60.0
		t += 1.0 / 60.0
		if solid_at(next) or next.y > world.y or next.x < 0.0 or next.x > world.x:
			break
		pos = next
	var bases := PackedVector2Array()
	for k in range(-5, 6):
		var x := pos.x + k * Data.AVA_FLAME_HALF / 5.0
		var y := pos.y - 40.0
		var found := false
		while y < pos.y + 120.0:
			if solid_at(Vector2(x, y)):
				found = true
				break
			y += 5.0
		bases.append(Vector2(x, y if found else pos.y))
	pools.append({"pos": pos, "age": 0.0, "delay": t, "bases": bases, "owner": s.id, "from": origin + dir * 18.0, "vel": vel0})

# ---- bots

func _royale_target_goal(s: Soldier) -> Vector2:
	# 1) the safe zone, 2) health when hurt, 3) loot, 4) hunt
	if not _in_zone(s.pos.x, 80.0) or (zone_shrinking and not _in_zone(s.pos.x, 500.0)):
		return Vector2((zone_to.x + zone_to.y) * 0.5 if zone_phase >= 0 else (zone_l + zone_r) * 0.5, s.pos.y)
	var best := INF
	var goal := Vector2.ZERO
	var want_health := s.hp < 55.0
	for p in pickups:
		if p.timer > 0.0 or absf(p.pos.x - s.pos.x) > 1600.0:
			continue
		var useful := true
		if p.kind is int:
			useful = not s.slots.has(p.kind) and (s.slots.has(Data.PISTOL) or p.kind in [Data.AWM, Data.LASER, Data.FLAMER, Data.ROCKET, Data.MINIGUN, Data.ARC])
		elif p.kind == "health":
			useful = s.hp < 90.0
		if not useful:
			continue
		var d: float = absf(p.pos.x - s.pos.x) + absf(p.pos.y - s.pos.y) * 0.5 - (500.0 if want_health and p.kind is String and p.kind == "health" else 0.0)
		if d < best:
			best = d
			goal = p.pos
	if goal != Vector2.ZERO:
		return goal
	if s.goal == Vector2.ZERO or absf(s.goal.x - s.pos.x) < 80.0 or randf() < 0.01:
		var spot_x := randf_range(maxf(zone_l, 1500.0), zone_r)
		s.goal = Vector2(spot_x, s.pos.y)
	return s.goal

## Walk (or glide) toward a point, hopping obstacles with the jetpack.
func _steer(s: Soldier, goal: Vector2, delta: float, scale := 1.0) -> void:
	var dx := goal.x - s.pos.x
	var move := signf(dx) if absf(dx) > 24.0 else 0.0
	var ahead := s.pos + Vector2(move * 30.0, 0)
	var blocked := move != 0.0 and (solid_at(ahead) or solid_at(ahead + Vector2(0, 22)) or solid_at(ahead + Vector2(0, -22)))
	if s.fuel < 6.0:
		s.refuel = true
	elif s.fuel > 70.0:
		s.refuel = false
	var climb := goal.y < s.pos.y - 70.0 and absf(dx) < 300.0
	var jet := (blocked or climb) and not s.refuel
	if s.swim:
		jet = true
	_move(s, move * scale, jet, delta)

func _control_bot_royale(s: Soldier, delta: float) -> void:
	if s.aboard:
		return
	var diff: Dictionary = _diff(s)
	if s.chute:
		var spot := _royale_target_goal(s)
		var master := _human_mate(s)
		if master != null and (master.chute or master.aboard) :
			s.goal = master.pos + Vector2(float((s.id % 5) - 2) * 70.0, 0.0)
			_steer(s, s.goal, delta)
			return
		if s.goal == Vector2.ZERO:
			var nearest := INF
			for p in pickups:
				var d: float = absf(p.pos.x - s.pos.x)
				if d < nearest and p.pos.x > 1700.0:
					nearest = d
					s.goal = p.pos
		_steer(s, s.goal if s.goal != Vector2.ZERO else spot, delta)
		return
	s.think -= delta
	if s.think <= 0.0:
		s.think = randf_range(0.3, 0.5)
		s.target = _pick_target(s)
		s.wander = _royale_target_goal(s)
		var t: Soldier = soldiers.get(s.target)
		if t != null:
			var keep := 140.0 if s.weapon() in [Data.SHOTGUN, Data.SPAS, Data.M1887] else (520.0 if s.weapon() in [Data.SNIPER, Data.AWM] else 330.0)
			var side := signf(s.pos.x - t.pos.x)
			s.wander = Vector2(t.pos.x + (side if side != 0.0 else 1.0) * keep + randf_range(-90, 90), t.pos.y - 40.0)
	if s.pos.y + 40.0 > Data.ROYALE_WATER + 40.0 and not s.grounded:
		s.wander = Vector2(2600.0, 1700.0)
	var target: Soldier = soldiers.get(s.target)
	if target == null or not target.alive or target.hidden() or target.aboard:
		_steer(s, s.wander, delta, 0.85)
		return
	var visible_now := s.pos.distance_to(target.pos) < 900.0 and line_clear(s.pos, target.pos)
	s.seen = s.seen + delta if visible_now else 0.0
	var goal: Vector2 = s.wander if visible_now else target.pos
	if not _in_zone(s.pos.x, 60.0):
		goal = s.wander
	_steer(s, goal, delta)
	if s.punch_cd <= 0.0 and s.pos.distance_to(target.pos) < Data.PUNCH_RANGE - 10.0 and s.seen > diff.react:
		try_punch(s)
	_bot_power(s, target, visible_now)
	var lead: Vector2 = target.pos + target.vel * (s.pos.distance_to(target.pos) / maxf(1.0, Data.WEAPONS[s.weapon()].speed + 1.0)) * 0.5
	var desired: Vector2 = (lead - s.pos).normalized()
	s.aim = Vector2.from_angle(lerp_angle(s.aim.angle(), desired.angle(), minf(1.0, delta * 9.0)))
	if s.seen > diff.react:
		var clean := s.aim
		s.aim = clean.rotated(randf_range(-diff.aim_error, diff.aim_error))
		try_fire(s)
		s.aim = clean
	if s.grenades > 0 and visible_now and s.seen > 1.0 and randf() < delta * 0.25 and s.pos.distance_to(target.pos) > 160.0:
		s.nade = Data.FRAG
		throw_grenade(s)

# ---- spectating

func _camera_target() -> Soldier:
	var s := me()
	if not royale or s == null or s.alive:
		return s
	var cur: Soldier = soldiers.get(spectate)
	if cur == null or not cur.alive:
		var pick: Soldier = null
		for o: Soldier in soldiers.values():
			if o.alive and (pick == null or (not o.bot and pick.bot)):
				pick = o
		spectate = pick.id if pick != null else 0
		cur = pick
	return cur if cur != null else s


# ---- drawing: island extras

func _view_rect() -> Rect2:
	var half := get_viewport_rect().size / camera.zoom * 0.5 + Vector2(160, 160)
	var centre := camera.get_screen_center_position()
	return Rect2(centre - half, half * 2.0)

## Blue-white fire licking up the sides and top of a flaming ice wall.
func _draw_wall_fire(c: CanvasItem, rect: Rect2) -> void:
	c.draw_texture_rect(Art.puff(), Rect2(rect.position + Vector2(-26, -28), rect.size + Vector2(52, 50)), false, Color(0.35, 0.65, 1.0, 0.22 + 0.1 * sin(clock * 4.0)))
	var n := int(rect.size.y / 10.0)
	for i in range(n + 6):
		var side := i % 3 # 0 left edge, 1 right edge, 2 top
		var seed_t := clock * (2.2 + (i % 4) * 0.5) + i * 1.7
		var flick := 0.5 + 0.5 * sin(seed_t)
		var base: Vector2
		if side == 0:
			base = rect.position + Vector2(2, rect.size.y - fposmod(float(i) * 23.0 + clock * 30.0, rect.size.y))
		elif side == 1:
			base = rect.position + Vector2(rect.size.x - 2, rect.size.y - fposmod(float(i) * 31.0 + clock * 26.0, rect.size.y))
		else:
			base = rect.position + Vector2(rect.size.x * (float(i % 7) / 6.0), 2)
		var h := 12.0 + flick * 16.0
		var flame := PackedVector2Array([base + Vector2(-5, 0), base + Vector2(sin(seed_t * 1.3) * 3.0, -h), base + Vector2(5, 0)])
		c.draw_colored_polygon(flame, Color(0.35, 0.7, 1.0, 0.75))
		c.draw_colored_polygon(PackedVector2Array([base + Vector2(-2.5, 0), base + Vector2(sin(seed_t * 1.3) * 2.0, -h * 0.6), base + Vector2(2.5, 0)]), Color(0.9, 0.97, 1.0, 0.9))

## The melee weapon rests on the back and sweeps in an arc when swung.
func _draw_melee(c: CanvasItem, s: Soldier, size: float) -> void:
	var tex := Art.melee_texture(s.melee)
	var f := 1.0 if s.aim.x >= 0.0 else -1.0
	if s.punch > 0.0:
		var progress := 1.0 - s.punch / Data.PUNCH_TIME
		var base_angle := s.punch_dir.angle()
		var sweep := lerpf(-1.1, 1.1, progress) * f
		var origin := s.pos + Vector2(0, -8)
		c.draw_set_transform(origin, base_angle + sweep, Vector2(size, size))
		c.draw_texture_rect(tex, Rect2(4, -7, 68, 14), false)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var r := 74.0 + 12.0 * s.melee
		var a0 := base_angle - 1.1 * f
		var a1 := base_angle + sweep
		c.draw_arc(origin, r, minf(a0, a1), maxf(a0, a1), 14, Color(1, 1, 1, 0.55 * (1.0 - progress)), 5.0)
	else:
		c.draw_set_transform(s.pos + Vector2(-f * 8.0, -14.0), -PI / 2.0 - 0.4 * f, Vector2(size * 0.8, size * 0.8))
		c.draw_texture_rect(tex, Rect2(0, -7, 68, 14), false)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_chute(c: CanvasItem, s: Soldier) -> void:
	Art.chute(c, s.pos + Vector2(0, -92), s.pos + Vector2(0, -20), Data.HEROES[s.hero].color, chute_style)

func _draw_pools(c: CanvasItem, view: Rect2) -> void:
	for pool in pools:
		if pool.age < pool.delay:
			var t: float = pool.age
			var at: Vector2 = pool.from + pool.vel * t + Vector2(0, 500.0 * t * t)
			c.draw_set_transform(at, t * 14.0, Vector2.ONE)
			c.draw_rect(Rect2(-5, -9, 10, 18), Art.INK)
			c.draw_rect(Rect2(-3.5, -7, 7, 14), Color("#e8c25a"))
			c.draw_rect(Rect2(-2, -13, 4, 6), Color("#7a4d22"))
			c.draw_set_transform(Vector2.ZERO)
			continue
		if not view.has_point(pool.pos):
			continue
		var left: float = Data.AVA_FLAME_TIME - (pool.age - pool.delay)
		var fade := clampf(left / 1.2, 0.0, 1.0)
		var bases: PackedVector2Array = pool.bases
		for i in range(bases.size()):
			var b := bases[i]
			var h := Data.AVA_FLAME_HEIGHT * (0.55 + 0.45 * absf(sin(clock * 9.0 + i * 1.7))) * fade * (1.0 - absf(i - 5) * 0.06)
			var w := 17.0
			c.draw_colored_polygon(PackedVector2Array([b + Vector2(-w, 4), b + Vector2(-w * 0.4, -h * 0.55), b + Vector2(sin(clock * 11.0 + i) * 6.0, -h), b + Vector2(w * 0.5, -h * 0.5), b + Vector2(w, 4)]), Color(1.0, 0.45, 0.1, 0.9 * fade))
			c.draw_colored_polygon(PackedVector2Array([b + Vector2(-w * 0.55, 3), b + Vector2(0, -h * 0.62), b + Vector2(w * 0.55, 3)]), Color(1.0, 0.86, 0.3, 0.95 * fade))
			_draw_puff(c, b + Vector2(0, -h * 0.4), 36.0, Color(1.0, 0.55, 0.15, 0.3 * fade))

func _draw_drone(c: CanvasItem, d: Dictionary) -> void:
	var p: Vector2 = d.pos
	var fade := clampf(d.life / 3.0, 0.0, 1.0)
	var ink := Color("#14161c", fade)
	c.draw_texture_rect(Art.puff(), Rect2(p + Vector2(-110, -70), Vector2(220, 140)), false, Color(0.4, 0.8, 1.0, 0.22 * fade))
	c.draw_rect(Rect2(p.x - DRONE_HALF, p.y, DRONE_HALF * 2.0, 14.0), ink)
	c.draw_rect(Rect2(p.x - DRONE_HALF + 3.0, p.y + 3.0, DRONE_HALF * 2.0 - 6.0, 8.0), Color("#5a6a80", fade))
	c.draw_rect(Rect2(p.x - 26.0, p.y - 18.0, 52.0, 20.0), ink)
	c.draw_rect(Rect2(p.x - 23.0, p.y - 15.0, 46.0, 14.0), Color("#2f86d6", fade))
	c.draw_circle(p + Vector2(0, -8), 4.0, Color("#ff5f4d", fade * (0.6 + 0.4 * sin(clock * 8.0))))
	for side in [-1.0, 1.0]:
		var rx: float = p.x + side * (DRONE_HALF - 6.0)
		c.draw_line(Vector2(rx, p.y), Vector2(rx, p.y - 12.0), ink, 5.0)
		var blur := absf(sin(clock * 40.0 + side)) * 30.0 + 22.0
		c.draw_line(Vector2(rx - blur, p.y - 14.0), Vector2(rx + blur, p.y - 14.0), Color(0.85, 0.92, 1.0, 0.75 * fade), 4.0)
	var font := ThemeDB.fallback_font
	c.draw_string_outline(font, p + Vector2(-8, -26), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, ink)
	c.draw_string(font, p + Vector2(-8, -26), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#ffe27a", fade))

## In front of the soldiers: water, the safe zone, danger zones, missiles, air drops and the plane.
func _draw_overlay() -> void:
	if not running or not royale:
		return
	var view := _view_rect()
	var c := overlay
	# water
	var top := Data.ROYALE_WATER
	if view.end.y > top:
		var y0 := maxf(view.position.y, top)
		c.draw_rect(Rect2(view.position.x, y0, view.size.x, view.end.y - y0), Color(0.1, 0.42, 0.72, 0.5))
		var wave := PackedVector2Array()
		var x := floorf(view.position.x / 40.0) * 40.0
		while x < view.end.x + 40.0:
			wave.append(Vector2(x, top + sin(clock * 2.0 + x * 0.02) * 4.0))
			x += 40.0
		c.draw_polyline(wave, Color(0.8, 0.95, 1.0, 0.85), 4.0, true)
	for d in drones:
		_draw_drone(c, d)
	# safe zone: everything outside is tinted
	var pulse := 0.26 + 0.05 * sin(clock * 3.0)
	if zone_l > view.position.x:
		c.draw_rect(Rect2(view.position.x, view.position.y, zone_l - view.position.x, view.size.y), Color(0.12, 0.3, 1.0, pulse))
	if zone_r < view.end.x:
		c.draw_rect(Rect2(zone_r, view.position.y, view.end.x - zone_r, view.size.y), Color(0.12, 0.3, 1.0, pulse))
	for edge in [zone_l, zone_r]:
		if edge > view.position.x and edge < view.end.x:
			c.draw_line(Vector2(edge, view.position.y), Vector2(edge, view.end.y), Color(0.55, 0.8, 1.0, 0.9), 5.0)
	if zone_phase >= 0 and not zone_shrinking:
		for edge in [zone_to.x, zone_to.y]:
			if edge > view.position.x and edge < view.end.x:
				var y := floorf(view.position.y / 60.0) * 60.0
				while y < view.end.y:
					c.draw_line(Vector2(edge, y), Vector2(edge, y + 30.0), Color(1, 1, 1, 0.55), 3.0)
					y += 60.0
	# danger zones
	for r in reds:
		var warn: bool = r.age < 4.0
		var a := (0.1 + 0.08 * sin(clock * 10.0)) if warn else 0.17
		c.draw_rect(Rect2(r.x0, view.position.y, r.x1 - r.x0, view.size.y), Color(1.0, 0.1, 0.08, a))
		for edge in [r.x0, r.x1]:
			c.draw_line(Vector2(edge, view.position.y), Vector2(edge, view.end.y), Color(1.0, 0.3, 0.2, 0.85), 5.0)
	for m in missiles:
		var k: float = 1.0 - m.t / m.fall
		var at := Vector2(m.x, m.land - k * 1500.0)
		c.draw_line(at + Vector2(0, -90), at, Color(1.0, 0.55, 0.2, 0.55), 6.0)
		c.draw_line(at + Vector2(0, -46), at, Color(1.0, 0.95, 0.7, 0.9), 3.0)
		c.draw_colored_polygon(PackedVector2Array([at + Vector2(-6, -8), at + Vector2(6, -8), at + Vector2(0, 14)]), Color("#d9d9de"))
		c.draw_circle(Vector2(m.x, m.land), 14.0 * (1.0 - k) + 4.0, Color(1, 0.2, 0.1, 0.45))
	# air drops: crate under a parachute with a tall beam
	for d in drops:
		var at := Vector2(d.x, d.y)
		c.draw_line(at, at + Vector2(0, -2400), Color(1.0, 0.85, 0.25, 0.28), 14.0)
		c.draw_line(at, at + Vector2(0, -2400), Color(1.0, 0.95, 0.6, 0.5), 4.0)
		var canopy := PackedVector2Array()
		for i in range(13):
			var a := PI + i * PI / 12.0
			canopy.append(at + Vector2(cos(a) * 60.0, sin(a) * 42.0 - 70.0))
		c.draw_colored_polygon(canopy, Color("#ff6a3d"))
		c.draw_polyline(canopy, Art.INK, 3.0, true)
		c.draw_line(canopy[0], at + Vector2(-16, -14), Art.INK, 2.0)
		c.draw_line(canopy[12], at + Vector2(16, -14), Art.INK, 2.0)
		c.draw_rect(Rect2(at + Vector2(-18, -16), Vector2(36, 28)), Art.INK)
		c.draw_rect(Rect2(at + Vector2(-15, -13), Vector2(30, 22)), Color("#e0b13a"))
		c.draw_line(at + Vector2(0, -13), at + Vector2(0, 9), Art.INK, 2.0)
	# the plane
	if plane_x < world.x + 400.0 and view.has_point(_plane_pos()):
		var p := _plane_pos()
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(-110, -10), p + Vector2(80, -22), p + Vector2(130, 0), p + Vector2(70, 22), p + Vector2(-110, 14)]), Color("#e8ecf2"))
		c.draw_polyline(PackedVector2Array([p + Vector2(-110, -10), p + Vector2(80, -22), p + Vector2(130, 0), p + Vector2(70, 22), p + Vector2(-110, 14), p + Vector2(-110, -10)]), Art.INK, 4.0, true)
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(-20, 0), p + Vector2(-60, 56), p + Vector2(10, 56), p + Vector2(40, 0)]), Color("#c7ced8"))
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(-100, -8), p + Vector2(-125, -52), p + Vector2(-85, -8)]), Color("#d6332b"))
		c.draw_circle(p + Vector2(88, -6), 9.0, Color("#8ed6ff"))


# ---------------------------------------------------------------- RED BRUTE (Cherry Plaza boss)

const BRUTE_SECONDS := 60.0 # it arrives when this much time is left (or after 3 minutes in Survival)
const BRUTE_SURVIVAL_AT := 180.0

func _update_brute(delta: float) -> void:
	if brute_spawned or not is_authority():
		return
	var due := false
	if mode == Data.SURVIVAL:
		brute_clock += delta
		due = brute_clock >= BRUTE_SURVIVAL_AT
	else:
		due = time_left <= BRUTE_SECONDS
	if due:
		var best := Vector2.ZERO
		var best_d := -1.0
		var mine := me()
		for point: Vector2 in Data.MAPS[map_index].spawns:
			var d := point.distance_to(mine.pos) if mine != null else 0.0
			if d > best_d:
				best_d = d
				best = point
		var id := _next_bot_id
		_next_bot_id -= 1
		if online:
			net_brute.rpc(id, best)
		net_brute(id, best)

@rpc("authority", "call_remote", "reliable")
func net_brute(id: int, at: Vector2) -> void:
	if brute_spawned:
		return
	brute_spawned = true
	brute_id = id
	var s := _add_soldier({"id": id, "name": "RED BRUTE", "team": 2, "hero": Data.VIPER, "look": {}, "bot": true})
	s.brute = true
	s.boss = true
	s.hit_scale = 2.4
	s.max_hp = 1000.0
	s.hp = 1000.0
	s.slots.assign([Data.PISTOL, Data.PISTOL])
	s.power_cd = 99999.0
	s.fuel = 100.0
	s.pos = at
	s.net_pos = at
	s.protect = 1.5
	s.aim = Vector2.RIGHT
	_explode(at, 0, 0.0, "")
	shake = maxf(shake, 16.0)
	banner = "RED BRUTE HAS ARRIVED!"
	banner_time = 4.0
	_say("RED BRUTE  -  1000 HP  -  KILL IT!", 4.0)
	_sound("wave", at)

## The hulk walks at the nearest fighter (players and bots alike), punches, smashes the ground and charges.
func _control_brute(s: Soldier, delta: float) -> void:
	s.punch_vis = maxf(0.0, s.punch_vis - delta * 2.5)
	s.slam_vis = maxf(0.0, s.slam_vis - delta * 1.6)
	s.fire_cd -= delta
	s.ai_cd -= delta
	s.ai_t -= delta
	s.power_cd -= delta
	s.fuel = 100.0
	var rage := s.hp < s.max_hp * 0.4
	var t: Soldier = null
	var best := INF
	for o: Soldier in soldiers.values():
		if o == s or not o.alive or o.aboard or o.vanish > 0.0:
			continue
		var d := o.pos.distance_to(s.pos)
		if d < best:
			best = d
			t = o
	if t == null:
		_move(s, 0.0, false, delta)
		return
	var to := t.pos - s.pos
	var dist := to.length()
	var dir := signf(to.x) if absf(to.x) > 4.0 else signf(s.aim.x)
	s.aim = Vector2(dir, 0.0)
	var jump := t.pos.y < s.pos.y - 70.0 or (s.grounded and absf(s.vel.x) < 20.0 and absf(to.x) > 60.0)
	match s.ai_state:
		"slam":
			_move(s, 0.0, false, delta)
			s.slam_vis = 1.0
			if s.ai_t <= 0.0:
				_brute_slam(s, rage)
				s.ai_state = "chase"
				s.ai_cd = 6.5 if not rage else 4.5
		"charge":
			s.boost = 0.2
			_move(s, dir, jump, delta)
			s.punch_vis = 0.6
			if dist < 110.0 or s.ai_t <= 0.0:
				s.ai_state = "chase"
				s.power_cd = 9.0
		_:
			s.ai_state = "chase"
			s.boost = 0.2 if rage else 0.0
			_move(s, dir if dist > 70.0 else 0.0, jump, delta)
			if dist < 120.0 and s.fire_cd <= 0.0:
				s.fire_cd = 0.65 if rage else 0.9
				_brute_punch(s, dir, rage)
			elif dist < 260.0 and s.ai_cd <= 0.0:
				s.ai_state = "slam"
				s.ai_t = 0.6
			elif dist > 380.0 and dist < 950.0 and s.power_cd <= 0.0:
				s.ai_state = "charge"
				s.ai_t = 1.0

func _brute_punch(s: Soldier, dir: float, rage: bool) -> void:
	s.punch_vis = 1.0
	_sound("punch", s.pos)
	for o: Soldier in soldiers.values():
		if o == s or not o.alive:
			continue
		var d := o.pos - s.pos
		if absf(d.x) < 135.0 and absf(d.y) < 100.0 and (signf(d.x) == dir or absf(d.x) < 30.0):
			damage_soldier(o, 45.0 * (1.25 if rage else 1.0), s.id, "SMASH")
			o.knock = Vector2(dir * 650.0, -300.0)
	shake = maxf(shake, 9.0)

func _brute_slam(s: Soldier, rage: bool) -> void:
	var at := s.pos + Vector2(0, HALF.y)
	_explode(at, 0, 0.0, "")
	_sound("punch", at)
	shake = maxf(shake, 18.0)
	for o: Soldier in soldiers.values():
		if o == s or not o.alive:
			continue
		var d := o.pos - s.pos
		if absf(d.x) < 300.0 and absf(d.y) < 150.0:
			damage_soldier(o, 35.0 * (1.3 if rage else 1.0), s.id, "GROUND SLAM")
			o.knock = Vector2(signf(d.x if d.x != 0.0 else 1.0) * 520.0, -560.0)

func _draw_brute(c: CanvasItem, s: Soldier) -> void:
	var o := s.pos
	var dir := 1.0 if s.aim.x >= 0.0 else -1.0
	var moving := absf(s.vel.x) > 30.0
	var rage := s.hp < s.max_hp * 0.4 or s.brute_scale > 1.0
	Brute.draw(c, o, dir, clock * 9.0 if moving else 0.0, s.punch_vis, s.slam_vis, rage, s.hurt > 0.0, s.brute_scale, clock, false, s.ai_state == "charge")
	var top := o.y - 74.0
	if s.hp < s.max_hp:
		var w := 90.0
		var bar := Rect2(o.x - w * 0.5, top - 52.0 - (s.brute_scale - 1.0) * 60.0, w, 8.0)
		c.draw_rect(bar.grow(2.0), Color(INK_COLOR))
		c.draw_rect(bar, Color("#3a0e0e"))
		c.draw_rect(Rect2(bar.position, Vector2(w * clampf(s.hp / s.max_hp, 0.0, 1.0), 8.0)), Color("#ff4a3c"))
