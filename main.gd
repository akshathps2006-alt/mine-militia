extends Node2D

# Reusable procedural soldier portrait for the profile and multiplayer roster.
class SoldierPreview extends Control:
    var accent: Color = Color("#4bb7e8")
    var scale_factor: float = 1.0

    func _draw() -> void:
        var c := size * 0.5
        var k := scale_factor
        # soft portrait backing
        draw_circle(c, 28.0 * k, Color(0.10, 0.15, 0.23, 0.95))
        draw_arc(c, 29.0 * k, 0.0, TAU, 48, accent, 2.5 * k, true)
        # rifle silhouette behind the body
        draw_rect(Rect2(c + Vector2(4, 7) * k, Vector2(33, 5) * k), Color("#202832"))
        draw_rect(Rect2(c + Vector2(25, 4) * k, Vector2(17, 3) * k), accent.darkened(0.25))
        # torso and shoulder plates
        draw_colored_polygon(PackedVector2Array([c + Vector2(-13, 3)*k, c + Vector2(13, 3)*k, c + Vector2(17, 24)*k, c + Vector2(-17, 24)*k]), Color("#394653"))
        draw_circle(c + Vector2(-12, 8)*k, 6*k, accent)
        draw_circle(c + Vector2(12, 8)*k, 6*k, accent)
        # face, helmet and visor
        draw_circle(c + Vector2(0, -8)*k, 13*k, Color("#d6a47e"))
        draw_arc(c + Vector2(0, -10)*k, 14*k, PI, TAU, 32, Color("#202832"), 5*k, true)
        draw_rect(Rect2(c + Vector2(-11, -10)*k, Vector2(22, 7)*k), Color("#17232d"))
        draw_line(c + Vector2(-8, -7)*k, c + Vector2(8, -7)*k, accent.lightened(0.35), 2*k)
        draw_line(c + Vector2(-8, 23)*k, c + Vector2(-11, 29)*k, Color("#202832"), 5*k)
        draw_line(c + Vector2(8, 23)*k, c + Vector2(11, 29)*k, Color("#202832"), 5*k)



# Decorative home-screen backdrop: original foliage silhouettes and a subdued
# center insignia, drawn procedurally so no external art is required.
class MenuBackdrop extends Control:
    func _draw() -> void:
        var w := size.x
        var h := size.y
        draw_rect(Rect2(Vector2.ZERO, size), Color("#050609"))
        draw_rect(Rect2(0, h * 0.12, w, h * 0.88), Color("#100d18"))
        # Subtle center emblem and title watermark.
        var center := Vector2(w * 0.50, h * 0.43)
        var emblem := Color(0.12, 0.13, 0.17, 0.34)
        draw_colored_polygon(PackedVector2Array([center + Vector2(0,-125), center + Vector2(150,-18), center + Vector2(95,70), center + Vector2(0,28), center + Vector2(-95,70), center + Vector2(-150,-18)]), emblem)
        draw_arc(center, 138.0, 0.0, TAU, 64, Color(0.20,0.21,0.25,0.18), 5.0, true)
        # Jagged leaf/branch silhouettes framing the screen edges.
        for side in [-1.0, 1.0]:
            for i in range(7):
                var y := 70.0 + float(i) * 83.0
                var x := 18.0 if side < 0.0 else w - 18.0
                var direction: float = side
                var points := PackedVector2Array([Vector2(x,y), Vector2(x + direction*82,y-28), Vector2(x + direction*58,y+8), Vector2(x + direction*118,y+22), Vector2(x + direction*49,y+42), Vector2(x + direction*92,y+75), Vector2(x,y+58)])
                draw_colored_polygon(points, Color(0.025,0.055,0.035,0.82))
                draw_polyline(points, Color(0.12,0.17,0.12,0.28), 2.0, true)
        draw_rect(Rect2(0, h*0.82, w, h*0.18), Color(0.0,0.015,0.008,0.72))

const WORLD_WIDTH := 2200.0
var FLOOR_Y := 620.0
const GRAVITY := 1250.0
const MOVE_SPEED := 360.0
const JET_SPEED := 570.0

const HEROES := [
    {"name":"VIPER", "ability":"OVERDRIVE", "color":Color(0.22,0.78,0.92), "desc":"Speed burst"},
    {"name":"TITAN", "ability":"ENERGY SHIELD", "color":Color(0.92,0.62,0.22), "desc":"Damage protection"},
    {"name":"PHANTOM", "ability":"PHASE DASH", "color":Color(0.72,0.48,0.96), "desc":"Quick evasive dash"},
    {"name":"MEDIC", "ability":"REPAIR PULSE", "color":Color(0.28,0.86,0.48), "desc":"Restore health"}
]
const WEAPONS := [
    {"name":"PISTOL", "damage":22.0, "fire_delay":0.28, "speed":1050.0, "mag":12, "reload":1.0, "spread":0.018},
    {"name":"ASSAULT", "damage":17.0, "fire_delay":0.105, "speed":1180.0, "mag":30, "reload":1.35, "spread":0.045},
    {"name":"SHOTGUN", "damage":13.0, "fire_delay":0.72, "speed":900.0, "mag":6, "reload":1.55, "spread":0.22},
    {"name":"SNIPER", "damage":62.0, "fire_delay":0.95, "speed":1550.0, "mag":5, "reload":1.8, "spread":0.006}
]

var player := {"pos":Vector2(260,500), "vel":Vector2.ZERO, "hp":100.0, "facing":1,
    "shield":0.0, "jet_fuel":100.0}
var bullets: Array[Dictionary] = []
var combat_fx: Array[Dictionary] = []
var grenades: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var bots: Array[Dictionary] = []
var grenades_available := 3
var grenade_button: Button
var player_on_ground := false
var animation_clock := 0.0
var weapon_recoil := 0.0
var player_hurt_timer := 0.0
var jet_fx_timer := 0.0
var platforms := [Rect2(480,490,240,24), Rect2(900,410,280,24),
    Rect2(1450,500,260,24), Rect2(1840,390,220,24)]
var camera_x := 0.0
var move_left := false
var move_right := false
var jump_held := false
var jet_held := false
var fire_held := false
var selected_hero := 0
var selected_weapon := 1
var hero_cooldowns := [0.0,0.0,0.0,0.0]
var weapon_ammo := [12,30,6,5]
var player_fire_cd := 0.0
var reload_remaining := 0.0
var sensitivity := 1.0
var status_text := "MINE MILITIA  •  BUILD 3.1"
var match_active := false
var match_mode := 0 # 0 = Deathmatch, 1 = Team Deathmatch (prototype rules)
var map_index := 0
var match_time := 180.0
var player_kills := 0
var player_deaths := 0
var match_over := false
var survival_mode := false
var survival_wave := 1
var survival_wave_kills := 0
var respawn_timer := 0.0
var bot_respawn_timers: Array[float] = []
var menu_layer: CanvasLayer
var hud_layer: CanvasLayer
var mode_button: Button
var map_button: Button
var start_button: Button
var menu_hero_button: Button
var online_lobby_panel: PanelContainer
var home_menu_root: Control
var match_status_label: Label
var pause_button: Button
var paused := false
const NET_PORT := 8910
const NET_MAX_CLIENTS := 8
var network_status := "OFFLINE"
var remote_players: Dictionary = {}
var network_send_timer := 0.0
var network_projectiles: Array[Dictionary] = []
var network_fire_cooldowns: Dictionary = {}
var network_respawn_timers: Dictionary = {}
var network_grenades: Array[Dictionary] = []
var network_teams: Dictionary = {}
var network_match_sync_timer := 0.0
var network_pickup_cooldowns: Dictionary = {}
var network_weapon_ammo: Dictionary = {}
var network_team_scores := [0, 0]
var lobby_players: Dictionary = {}
var local_player_name := "Soldier"
var local_ready := false
var local_team := 0
var player_name_input: LineEdit
var lobby_roster_box: HBoxContainer
var profile_name_label: Label
var profile_welcome_label: Label
var profile_avatar_label: Label
var profile_avatar_style := 0
const PROFILE_AVATARS := ["◉", "◆", "✦", "⬟"]
var ready_button: Button
var team_button: Button
var lobby_start_hint: Label
var address_input: LineEdit
var network_status_label: Label
var host_button: Button
var join_button: Button
var disconnect_button: Button
const MAPS := [
    {"name":"HANGAR","floor":620.0,"platforms":[Rect2(480,490,240,24),Rect2(900,410,280,24),Rect2(1450,500,260,24),Rect2(1840,390,220,24)]},
    {"name":"OUTPOST","floor":620.0,"platforms":[Rect2(300,460,260,24),Rect2(760,530,260,24),Rect2(1190,430,300,24),Rect2(1700,500,300,24)]},
    {"name":"RUINS","floor":620.0,"platforms":[Rect2(420,520,300,24),Rect2(850,390,240,24),Rect2(1320,500,260,24),Rect2(1770,420,260,24)]}
]
var move_touch_id := -1
var aim_touch_id := -1
var move_origin := Vector2.ZERO
var move_vector := Vector2.ZERO
var aim_origin := Vector2.ZERO
var aim_vector := Vector2.RIGHT
var move_stick_active := false
var aim_stick_active := false

var hero_power_button: Button
var hero_button: Button
var weapon_button: Button
var reload_button: Button
var sensitivity_slider: HSlider
var sensitivity_label: Label

func _ready() -> void:
    multiplayer.peer_connected.connect(_on_peer_connected)
    multiplayer.peer_disconnected.connect(_on_peer_disconnected)
    multiplayer.connected_to_server.connect(_on_connected_to_server)
    multiplayer.connection_failed.connect(_on_connection_failed)
    multiplayer.server_disconnected.connect(_on_server_disconnected)
    _build_touch_ui()
    _build_main_menu()
    queue_redraw()

func _process(delta: float) -> void:
    if not match_active or paused:
        queue_redraw()
        return
    if match_over:
        queue_redraw()
        return
    if not survival_mode and (multiplayer.multiplayer_peer == null or multiplayer.is_server()):
        match_time = maxf(0.0, match_time - delta)
        if match_time <= 0.0 and not match_over:
            match_over = true
            status_text = "MATCH COMPLETE"
            if multiplayer.multiplayer_peer != null:
                rpc("net_match_finished", player_kills, player_deaths, match_time)
    if respawn_timer > 0.0:
        respawn_timer = maxf(0.0, respawn_timer - delta)
        if respawn_timer == 0.0:
            _respawn_player()
    for i in range(bot_respawn_timers.size()):
        if bot_respawn_timers[i] > 0.0:
            bot_respawn_timers[i] = maxf(0.0, bot_respawn_timers[i] - delta)
            if bot_respawn_timers[i] == 0.0:
                _respawn_bot(i)
    _update_player(delta)
    _update_network_sync(delta)
    _update_server_projectiles(delta)
    _update_server_grenades(delta)
    if multiplayer.multiplayer_peer != null and multiplayer.is_server():
        network_match_sync_timer -= delta
        if network_match_sync_timer <= 0.0:
            network_match_sync_timer = 0.5
            rpc("net_sync_match_clock", match_time, match_over)
    if multiplayer.is_server():
        for peer_variant in network_respawn_timers.keys():
            var peer_id := int(peer_variant)
            network_respawn_timers[peer_id] = maxf(0.0, float(network_respawn_timers[peer_id]) - delta)
            if network_respawn_timers[peer_id] <= 0.0 and remote_players.has(peer_id):
                var respawn_state: Dictionary = remote_players[peer_id]
                respawn_state.pos = Vector2(260, FLOOR_Y-46)
                respawn_state.hp = 100.0
                remote_players[peer_id] = respawn_state
                network_respawn_timers.erase(peer_id)
                rpc("net_force_respawn", peer_id, respawn_state.pos.x, respawn_state.pos.y)
    _update_bots(delta)
    _update_bullets(delta)
    _update_grenades(delta)
    _update_pickups()
    player_hurt_timer = maxf(0.0, player_hurt_timer - delta)
    animation_clock += delta
    for fx_i in range(combat_fx.size() - 1, -1, -1):
        combat_fx[fx_i].life = float(combat_fx[fx_i].life) - delta
        combat_fx[fx_i].pos += combat_fx[fx_i].vel * delta
        combat_fx[fx_i].vel *= 0.90
        if float(combat_fx[fx_i].life) <= 0.0:
            combat_fx.remove_at(fx_i)
    _refresh_hud_controls()
    camera_x = clamp(player.pos.x - 430.0, 0.0, WORLD_WIDTH - 1280.0)
    if is_instance_valid(match_status_label):
        if survival_mode:
            match_status_label.text = "SURVIVAL   WAVE %d   KILLS %d   DEATHS %d   ENEMIES %d" % [survival_wave, player_kills, player_deaths, bots.size()]
        else:
            match_status_label.text = "K %d   D %d   TIME %02d:%02d   PEERS %d" % [player_kills, player_deaths, int(match_time)/60, int(match_time)%60, multiplayer.get_peers().size()]
    queue_redraw()

func _update_player(delta: float) -> void:
    if player.hp <= 0.0:
        return
    for i in range(hero_cooldowns.size()):
        hero_cooldowns[i] = maxf(0.0, hero_cooldowns[i] - delta)
    player_fire_cd = maxf(0.0, player_fire_cd - delta)
    weapon_recoil = maxf(0.0, weapon_recoil - delta)
    player.shield = maxf(0.0, player.shield - delta)
    if reload_remaining > 0.0:
        reload_remaining = maxf(0.0, reload_remaining - delta)
        if reload_remaining == 0.0:
            weapon_ammo[selected_weapon] = int(WEAPONS[selected_weapon].mag)

    var direction := 0.0
    if move_left or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
        direction -= 1.0
    if move_right or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
        direction += 1.0
    if move_stick_active:
        direction = move_vector.x
    if absf(direction) > 0.08:
        player.facing = int(sign(direction))
    var speed := MOVE_SPEED
    if selected_hero == 0 and player.shield > 0.0:
        speed *= 1.65
    player.vel.x = direction * speed
    player.vel.y += GRAVITY * delta

    if (jump_held or Input.is_key_pressed(KEY_SPACE)) and player_on_ground:
        player.vel.y = -560.0
        player_on_ground = false
    if jet_held or Input.is_key_pressed(KEY_SHIFT):
        if player.jet_fuel > 0.0:
            player.vel.y = minf(player.vel.y, -JET_SPEED)
            player.jet_fuel = maxf(0.0, player.jet_fuel - 34.0 * delta)
    else:
        player.jet_fuel = minf(100.0, player.jet_fuel + 17.0 * delta)

    var was_grounded := player_on_ground
    var previous_pos: Vector2 = player.pos
    player.pos += player.vel * delta
    player.pos.x = clamp(player.pos.x, 35.0, WORLD_WIDTH - 35.0)
    player_on_ground = false
    if player.vel.y >= 0.0:
        if previous_pos.y <= FLOOR_Y-46.0 and player.pos.y >= FLOOR_Y-46.0:
            player.pos.y = FLOOR_Y-46.0
            player.vel.y = 0.0
            player_on_ground = true
        for platform in platforms:
            var overlap_x: bool = player.pos.x+18.0 > platform.position.x and player.pos.x-18.0 < platform.end.x
            var crossed_top: bool = previous_pos.y <= platform.position.y-46.0 and player.pos.y >= platform.position.y-46.0
            if overlap_x and crossed_top:
                player.pos.y = platform.position.y-46.0
                player.vel.y = 0.0
                player_on_ground = true

    # Landing dust is cosmetic; it does not affect collision or movement.
    if not was_grounded and player_on_ground and previous_pos.y < player.pos.y - 2.0:
        for dust_i in range(9):
            var dust_angle := randf_range(PI * 1.08, PI * 1.92)
            var dust_speed := randf_range(28.0, 105.0)
            combat_fx.append({"kind":"landing_dust", "pos":player.pos + Vector2(randf_range(-10.0,10.0), 19.0),
                "vel":Vector2.RIGHT.rotated(dust_angle) * dust_speed + Vector2(0,-randf_range(5.0,28.0)),
                "life":randf_range(0.22,0.38), "max_life":0.38})

    # Short exhaust particles reinforce jetpack thrust while keeping the existing fuel rules.
    jet_fx_timer = maxf(0.0, jet_fx_timer - delta)
    if (jet_held or Input.is_key_pressed(KEY_SHIFT)) and player.jet_fuel > 0.0 and jet_fx_timer <= 0.0:
        jet_fx_timer = 0.035
        var exhaust_x: float = player.pos.x - float(player.facing) * 18.0
        combat_fx.append({"kind":"jet_exhaust", "pos":Vector2(exhaust_x, player.pos.y - 2.0),
            "vel":Vector2(randf_range(-22.0,22.0), randf_range(55.0,115.0)),
            "life":randf_range(0.16,0.25), "max_life":0.25})

    if fire_held or Input.is_key_pressed(KEY_F) or (aim_stick_active and aim_vector.length() > 0.28):
        _fire_player()

func _fire_player() -> void:
    if player_fire_cd > 0.0 or reload_remaining > 0.0:
        return
    if weapon_ammo[selected_weapon] <= 0:
        _start_reload()
        return
    var weapon: Dictionary = WEAPONS[selected_weapon]
    var direction := aim_vector.normalized() if aim_stick_active else Vector2(player.facing, 0)
    if direction.x < -0.08:
        player.facing = -1
    elif direction.x > 0.08:
        player.facing = 1
    var pellet_count := 5 if selected_weapon == 2 else 1
    for n in range(pellet_count):
        var spread_angle := randf_range(-float(weapon.spread), float(weapon.spread))
        var shot_dir := direction.rotated(spread_angle)
        bullets.append({"pos":player.pos + Vector2(0,-20) + shot_dir * 28.0,
            "vel":shot_dir * float(weapon.speed), "owner":"player",
            "damage":float(weapon.damage), "life":1.8})
    weapon_ammo[selected_weapon] -= 1
    player_fire_cd = float(weapon.fire_delay)
    var muzzle_pos: Vector2 = player.pos + Vector2(0, -20) + direction * 31.0
    weapon_recoil = 0.10
    combat_fx.append({"kind":"muzzle", "weapon":selected_weapon, "direction":direction, "pos":muzzle_pos, "vel":Vector2.ZERO, "life":0.11 if selected_weapon == 3 else 0.075, "max_life":0.11 if selected_weapon == 3 else 0.075})
    combat_fx.append({"kind":"spark", "pos":muzzle_pos, "vel":direction * (125.0 if selected_weapon == 3 else 85.0) + Vector2(0, -18), "life":0.14, "max_life":0.14})
    combat_fx.append({"kind":"casing", "pos":player.pos + Vector2(-8, -23), "vel":Vector2(-75, -95), "life":0.48, "max_life":0.48})
    # In a network match, ask the host to create the authoritative PvP shot.
    if multiplayer.multiplayer_peer != null:
        if multiplayer.is_server():
            _net_server_spawn_projectile(multiplayer.get_unique_id(), player.pos + Vector2(0,-20), direction, selected_weapon)
            var host_ammo: Array = network_weapon_ammo.get(multiplayer.get_unique_id(), weapon_ammo.duplicate())
            host_ammo[selected_weapon] = maxi(0, int(host_ammo[selected_weapon]) - 1)
            network_weapon_ammo[multiplayer.get_unique_id()] = host_ammo
        else:
            rpc_id(1, "net_request_fire", selected_weapon, direction.x, direction.y)

func _start_reload() -> void:
    if reload_remaining > 0.0 or weapon_ammo[selected_weapon] >= int(WEAPONS[selected_weapon].mag):
        return
    reload_remaining = float(WEAPONS[selected_weapon].reload)
    combat_fx.append({"kind":"reload_flash", "pos":player.pos + Vector2(0,-28), "vel":Vector2.ZERO, "life":0.24, "max_life":0.24})

func _switch_weapon() -> void:
    selected_weapon = (selected_weapon + 1) % WEAPONS.size()
    reload_remaining = 0.0
    _refresh_hud_controls()

func _update_bots(delta: float) -> void:
    for bot in bots:
        if bot.hp <= 0.0:
            continue
        var dx: float = player.pos.x - bot.pos.x
        bot.facing = int(sign(dx)) if absf(dx) > 8.0 else bot.facing
        bot.vel.x = sign(dx) * 105.0 if absf(dx) > 280.0 else 0.0
        bot.vel.y += GRAVITY * delta
        bot.pos += bot.vel * delta
        if bot.pos.y > FLOOR_Y - 44:
            bot.pos.y = FLOOR_Y - 44
            bot.vel.y = 0.0
        bot.cooldown -= delta
        if absf(dx) < 720.0 and bot.cooldown <= 0.0:
            var shot_dir: Vector2 = (player.pos - bot.pos).normalized()
            bullets.append({"pos":bot.pos + Vector2(bot.facing * 30,-6),
                "vel":shot_dir * 520.0,"owner":"bot","damage":9.0,"life":2.0})
            bot.cooldown = 1.15

func _update_bullets(delta: float) -> void:
    for i in range(bullets.size()-1,-1,-1):
        var b: Dictionary = bullets[i]
        b.pos += b.vel * delta
        b.life -= delta
        if b.life <= 0.0 or b.pos.x < 0.0 or b.pos.x > WORLD_WIDTH or b.pos.y < -100 or b.pos.y > 850:
            bullets.remove_at(i)
            continue
        if b.owner == "bot" and b.pos.distance_to(player.pos + Vector2(0,-5)) < 35.0:
            if player.shield <= 0.0 and player.hp > 0.0:
                _spawn_hit_fx(player.pos + Vector2(0, -24), Color("#e66b55"))
                player_hurt_timer = 0.24
                player.hp = maxf(0.0, player.hp - float(b.damage))
                if player.hp <= 0.0:
                    player_deaths += 1
                    respawn_timer = 3.0
                    status_text = "RESPAWNING..."
            bullets.remove_at(i)
            continue
        if b.owner == "player":
            var hit := false
            for bot in bots:
                if bot.hp > 0.0 and b.pos.distance_to(bot.pos + Vector2(0,-5)) < 38.0:
                    var old_hp: float = bot.hp
                    _spawn_hit_fx(bot.pos + Vector2(0, -24), Color("#e6b45d"))
                    bot.hp = maxf(0.0, bot.hp - float(b.damage))
                    if old_hp > 0.0 and bot.hp <= 0.0:
                        player_kills += 1
                        if survival_mode:
                            survival_wave_kills += 1
                            if survival_wave_kills >= 5:
                                survival_wave += 1
                                survival_wave_kills = 0
                                status_text = "SURVIVAL WAVE %d" % survival_wave
                        var bot_index: int = bots.find(bot)
                        if bot_index >= 0 and bot_index < bot_respawn_timers.size():
                            bot_respawn_timers[bot_index] = 4.0
                    hit = true
                    break
            if hit:
                bullets.remove_at(i)

func _host_game() -> void:
    _disconnect_network()
    var peer := ENetMultiplayerPeer.new()
    var error := peer.create_server(NET_PORT, NET_MAX_CLIENTS)
    if error != OK:
        _set_network_status("HOST FAILED: " + error_string(error))
        return
    multiplayer.multiplayer_peer = peer
    network_status = "HOSTING :%d" % NET_PORT
    local_ready = false
    local_team = 0
    lobby_players.clear()
    lobby_players[multiplayer.get_unique_id()] = {"name":local_player_name,"ready":local_ready,"team":local_team}
    _set_network_status(network_status)
    _refresh_lobby()

func _join_game() -> void:
    _disconnect_network()
    var address := "127.0.0.1"
    if is_instance_valid(address_input) and not address_input.text.strip_edges().is_empty():
        address = address_input.text.strip_edges()
    var peer := ENetMultiplayerPeer.new()
    var error := peer.create_client(address, NET_PORT)
    if error != OK:
        _set_network_status("JOIN FAILED: " + error_string(error))
        return
    multiplayer.multiplayer_peer = peer
    network_status = "CONNECTING TO " + address
    local_ready = false
    _set_network_status(network_status)
    _refresh_lobby()

func _disconnect_network() -> void:
    if multiplayer.multiplayer_peer != null:
        multiplayer.multiplayer_peer.close()
    multiplayer.multiplayer_peer = null
    remote_players.clear()
    lobby_players.clear()
    local_ready = false
    network_status = "OFFLINE"
    _refresh_lobby()
    _set_network_status(network_status)

func _set_network_status(message: String) -> void:
    network_status = message
    if is_instance_valid(network_status_label):
        network_status_label.text = "NETWORK: " + message

func _on_peer_connected(peer_id: int) -> void:
    if multiplayer.is_server():
        lobby_players[peer_id] = {"name":"Soldier %d" % peer_id,"ready":false,"team":peer_id % 2}
        _broadcast_lobby_state()
    _set_network_status("PLAYER CONNECTED  •  ID " + str(peer_id))
    _refresh_lobby()

func _on_peer_disconnected(peer_id: int) -> void:
    remote_players.erase(peer_id)
    lobby_players.erase(peer_id)
    if multiplayer.is_server():
        _broadcast_lobby_state()
    _set_network_status("PLAYER LEFT  •  ID " + str(peer_id))
    _refresh_lobby()

func _on_connected_to_server() -> void:
    _set_network_status("CONNECTED TO HOST")
    rpc_id(1, "net_lobby_update_local", local_player_name, local_ready, local_team)
    _send_network_state(true)

func _on_connection_failed() -> void:
    _set_network_status("CONNECTION FAILED")
    _disconnect_network()

func _on_server_disconnected() -> void:
    _set_network_status("HOST DISCONNECTED")
    _disconnect_network()

func _clean_player_name(raw_name: String) -> String:
    var cleaned := raw_name.strip_edges()
    if cleaned.is_empty():
        cleaned = "Soldier"
    return cleaned.substr(0, 16)

func _broadcast_lobby_state() -> void:
    if not multiplayer.is_server():
        return
    var snapshot: Dictionary = lobby_players.duplicate(true)
    rpc("net_receive_lobby_state", snapshot)
    _refresh_lobby()

@rpc("any_peer", "call_remote", "reliable")
func net_lobby_update_local(player_name: String, ready_state: bool, team_id: int) -> void:
    if not multiplayer.is_server():
        return
    var sender := multiplayer.get_remote_sender_id()
    if sender <= 1 or not multiplayer.get_peers().has(sender):
        return
    lobby_players[sender] = {
        "name":_clean_player_name(player_name),
        "ready":ready_state,
        "team":clampi(team_id, 0, 1)
    }
    _broadcast_lobby_state()

@rpc("authority", "call_remote", "reliable")
func net_receive_lobby_state(snapshot: Dictionary) -> void:
    if multiplayer.is_server():
        return
    lobby_players = snapshot.duplicate(true)
    _refresh_lobby()

func _submit_lobby_settings() -> void:
    if is_instance_valid(player_name_input):
        local_player_name = _clean_player_name(player_name_input.text)
        player_name_input.text = local_player_name
    if multiplayer.multiplayer_peer == null:
        _refresh_lobby()
        return
    if multiplayer.is_server():
        var my_id := multiplayer.get_unique_id()
        lobby_players[my_id] = {"name":local_player_name,"ready":local_ready,"team":local_team}
        _broadcast_lobby_state()
    else:
        rpc_id(1, "net_lobby_update_local", local_player_name, local_ready, local_team)

func _toggle_ready() -> void:
    local_ready = not local_ready
    if is_instance_valid(ready_button):
        ready_button.text = "NOT READY" if local_ready else "READY UP"
    _submit_lobby_settings()

func _toggle_team() -> void:
    local_team = 1 - local_team
    if is_instance_valid(team_button):
        team_button.text = "TEAM: " + ("BLUE" if local_team == 0 else "RED")
    _submit_lobby_settings()

func _refresh_lobby() -> void:
    if is_instance_valid(lobby_roster_box):
        for child in lobby_roster_box.get_children():
            child.queue_free()
        var blue_panel := PanelContainer.new()
        blue_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        blue_panel.add_theme_stylebox_override("panel", _menu_style(Color("#101d31"), Color("#287bbd")))
        lobby_roster_box.add_child(blue_panel)
        var blue_col := VBoxContainer.new()
        blue_col.add_theme_constant_override("separation", 5)
        blue_panel.add_child(blue_col)
        var blue_title := Label.new()
        blue_title.text = "BLUE TEAM  •  0/4"
        blue_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        blue_title.add_theme_color_override("font_color", Color("#75c5ff"))
        blue_col.add_child(blue_title)

        var red_panel := PanelContainer.new()
        red_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        red_panel.add_theme_stylebox_override("panel", _menu_style(Color("#291719"), Color("#b74747")))
        lobby_roster_box.add_child(red_panel)
        var red_col := VBoxContainer.new()
        red_col.add_theme_constant_override("separation", 5)
        red_panel.add_child(red_col)
        var red_title := Label.new()
        red_title.text = "RED TEAM  •  0/4"
        red_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        red_title.add_theme_color_override("font_color", Color("#ff8585"))
        red_col.add_child(red_title)

        var blue_count := 0
        var red_count := 0
        var ids: Array = lobby_players.keys()
        ids.sort()
        for peer_variant in ids:
            var peer_id := int(peer_variant)
            var entry: Dictionary = lobby_players[peer_id]
            var team_id := clampi(int(entry.get("team", 0)), 0, 1)
            var is_ready := bool(entry.get("ready", false))
            var target_col: VBoxContainer = blue_col if team_id == 0 else red_col
            if team_id == 0:
                blue_count += 1
            else:
                red_count += 1
            var card := PanelContainer.new()
            card.custom_minimum_size = Vector2(0, 43)
            card.add_theme_stylebox_override("panel", _menu_style(Color("#172337") if team_id == 0 else Color("#351e22"), Color("#315c82") if team_id == 0 else Color("#82434a")))
            target_col.add_child(card)
            var card_row := HBoxContainer.new()
            card.add_child(card_row)
            var portrait := SoldierPreview.new()
            portrait.custom_minimum_size = Vector2(34, 36)
            portrait.accent = Color("#287bbd") if team_id == 0 else Color("#b74747")
            portrait.scale_factor = 0.52
            card_row.add_child(portrait)
            var player_label := Label.new()
            player_label.text = str(entry.get("name", "Soldier")) + ("  ★" if peer_id == 1 else "")
            player_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            player_label.add_theme_font_size_override("font_size", 13)
            player_label.add_theme_color_override("font_color", Color("#f0f3fa"))
            card_row.add_child(player_label)
            var ready_label := Label.new()
            ready_label.text = "READY" if is_ready else "WAIT"
            ready_label.add_theme_font_size_override("font_size", 11)
            ready_label.add_theme_color_override("font_color", Color("#65df9a") if is_ready else Color("#d5a75e"))
            card_row.add_child(ready_label)

        blue_title.text = "BLUE TEAM  •  %d/4" % blue_count
        red_title.text = "RED TEAM  •  %d/4" % red_count
        for slot_index in range(4 - blue_count):
            var empty_slot := Label.new()
            empty_slot.text = "＋  WAITING FOR PLAYER"
            empty_slot.custom_minimum_size = Vector2(0, 43)
            empty_slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
            empty_slot.add_theme_color_override("font_color", Color("#68829d"))
            blue_col.add_child(empty_slot)
        for slot_index in range(4 - red_count):
            var empty_red_slot := Label.new()
            empty_red_slot.text = "＋  WAITING FOR PLAYER"
            empty_red_slot.custom_minimum_size = Vector2(0, 43)
            empty_red_slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
            empty_red_slot.add_theme_color_override("font_color", Color("#a17b7b"))
            red_col.add_child(empty_red_slot)
        if multiplayer.multiplayer_peer == null:
            var offline_hint := Label.new()
            offline_hint.text = "HOST OR JOIN A ROOM TO CONNECT"
            offline_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
            offline_hint.add_theme_color_override("font_color", Color("#b8c6d9"))
            blue_col.add_child(offline_hint)
    if is_instance_valid(ready_button):
        ready_button.text = "NOT READY" if local_ready else "READY UP"
    if is_instance_valid(team_button):
        team_button.text = "TEAM: " + ("BLUE" if local_team == 0 else "RED")
    if is_instance_valid(lobby_start_hint):
        if multiplayer.multiplayer_peer == null:
            lobby_start_hint.text = "Host or join to create a lobby"
        elif not multiplayer.is_server():
            lobby_start_hint.text = "Waiting for the host to start"
        else:
            var all_ready := true
            for entry_variant in lobby_players.values():
                if not bool(entry_variant.get("ready",false)):
                    all_ready = false
            lobby_start_hint.text = "ALL PLAYERS READY — MATCH CAN START" if all_ready else "WAITING FOR EVERY PLAYER TO READY UP"
    if is_instance_valid(start_button):
        start_button.disabled = multiplayer.multiplayer_peer != null and not multiplayer.is_server()

func _update_network_sync(delta: float) -> void:
    if multiplayer.multiplayer_peer == null or multiplayer.get_peers().is_empty():
        return
    network_send_timer -= delta
    if network_send_timer > 0.0:
        return
    network_send_timer = 0.05 # 20 state updates per second
    _send_network_state(false)

func _send_network_state(include_self: bool) -> void:
    if multiplayer.multiplayer_peer == null:
        return
    var my_id := multiplayer.get_unique_id()
    if multiplayer.is_server():
        remote_players[my_id] = {
            "pos":player.pos, "facing":player.facing,
            "hero":selected_hero, "hp":player.hp, "kills":player_kills
        }
        rpc("net_apply_remote_state", my_id, player.pos.x, player.pos.y,
            player.facing, selected_hero, player.hp)
    else:
        rpc_id(1, "net_receive_state", my_id, player.pos.x, player.pos.y,
            player.facing, selected_hero, player.hp)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func net_receive_state(peer_id: int, x: float, y: float, facing: int, hero: int, hp: float) -> void:
    if not multiplayer.is_server():
        return
    var sender_id := multiplayer.get_remote_sender_id()
    if sender_id != peer_id:
        return
    var state := {
        "pos":Vector2(clampf(x, 0.0, WORLD_WIDTH), clampf(y, 0.0, 900.0)),
        "facing":clampi(facing, -1, 1),
        "hero":clampi(hero, 0, HEROES.size()-1),
        "hp":float(remote_players.get(peer_id, {}).get("hp", 100.0)),
        "kills":int(remote_players.get(peer_id, {}).get("kills", 0))
    }
    remote_players[peer_id] = state
    rpc("net_apply_remote_state", peer_id, state.pos.x, state.pos.y,
        state.facing, state.hero, state.hp)

@rpc("authority", "call_remote", "unreliable_ordered")
func net_apply_remote_state(peer_id: int, x: float, y: float, facing: int, hero: int, hp: float) -> void:
    if peer_id == multiplayer.get_unique_id():
        return
    remote_players[peer_id] = {
        "pos":Vector2(clampf(x, 0.0, WORLD_WIDTH), clampf(y, 0.0, 900.0)),
        "facing":clampi(facing, -1, 1),
        "hero":clampi(hero, 0, HEROES.size()-1),
        "hp":clampf(hp, 0.0, 100.0)
    }

func _update_server_projectiles(delta: float) -> void:
    if not multiplayer.is_server() or multiplayer.multiplayer_peer == null:
        return
    for peer_variant in network_fire_cooldowns.keys():
        network_fire_cooldowns[peer_variant] = maxf(0.0, float(network_fire_cooldowns[peer_variant]) - delta)
    for i in range(network_projectiles.size() - 1, -1, -1):
        var shot: Dictionary = network_projectiles[i]
        shot.pos += shot.vel * delta
        shot.life -= delta
        var hit_peer := 0
        if shot.owner_peer != multiplayer.get_unique_id():
            if shot.pos.distance_to(player.pos + Vector2(0,-5)) < 35.0 and player.hp > 0.0:
                hit_peer = multiplayer.get_unique_id()
        if hit_peer == 0:
            for peer_variant in remote_players.keys():
                var peer_id := int(peer_variant)
                if peer_id == int(shot.owner_peer):
                    continue
                var target: Dictionary = remote_players[peer_id]
                if float(target.get("hp", 100.0)) > 0.0 and shot.pos.distance_to(target.pos + Vector2(0,-5)) < 35.0:
                    hit_peer = peer_id
                    break
        if hit_peer != 0:
            _net_server_damage_player(hit_peer, float(shot.damage), int(shot.owner_peer))
            network_projectiles.remove_at(i)
            continue
        if shot.life <= 0.0 or shot.pos.x < 0.0 or shot.pos.x > WORLD_WIDTH or shot.pos.y < -100.0 or shot.pos.y > 850.0:
            network_projectiles.remove_at(i)

func _net_server_spawn_projectile(owner_peer: int, origin: Vector2, direction: Vector2, weapon_index: int) -> void:
    if not multiplayer.is_server():
        return
    var safe_weapon := clampi(weapon_index, 0, WEAPONS.size()-1)
    var now_cd: float = float(network_fire_cooldowns.get(owner_peer, 0.0))
    if now_cd > 0.0:
        return
    var weapon: Dictionary = WEAPONS[safe_weapon]
    var shot_dir := direction.normalized()
    if shot_dir.length() < 0.5:
        shot_dir = Vector2.RIGHT
    var pellet_count := 5 if safe_weapon == 2 else 1
    for n in range(pellet_count):
        var spread_angle := randf_range(-float(weapon.spread), float(weapon.spread))
        var shot := {
            "pos":origin + shot_dir * 28.0,
            "vel":shot_dir.rotated(spread_angle) * float(weapon.speed),
            "damage":float(weapon.damage),
            "life":1.8,
            "owner_peer":owner_peer
        }
        network_projectiles.append(shot)
        rpc("net_projectile_spawned", shot.pos.x, shot.pos.y, shot.vel.x, shot.vel.y,
            shot.damage, shot.life, owner_peer)
    network_fire_cooldowns[owner_peer] = float(weapon.fire_delay)

@rpc("any_peer", "call_remote", "reliable")
func net_request_fire(weapon_index: int, dir_x: float, dir_y: float) -> void:
    if not multiplayer.is_server():
        return
    var sender := multiplayer.get_remote_sender_id()
    if sender <= 1 or not remote_players.has(sender):
        return
    var state: Dictionary = remote_players[sender]
    var safe_weapon := clampi(weapon_index, 0, WEAPONS.size()-1)
    var ammo: Array = network_weapon_ammo.get(sender, [12,30,6,5])
    if int(ammo[safe_weapon]) <= 0:
        return
    var direction := Vector2(clampf(dir_x, -1.0, 1.0), clampf(dir_y, -1.0, 1.0)).normalized()
    if direction.length() < 0.5:
        return
    var previous_count := network_projectiles.size()
    _net_server_spawn_projectile(sender, state.pos + Vector2(0,-20), direction, safe_weapon)
    if network_projectiles.size() > previous_count:
        ammo[safe_weapon] = int(ammo[safe_weapon]) - 1
        network_weapon_ammo[sender] = ammo
        rpc_id(sender, "net_set_weapon_ammo", safe_weapon, int(ammo[safe_weapon]))

@rpc("authority", "call_remote", "unreliable_ordered")
func net_projectile_spawned(x: float, y: float, vx: float, vy: float, damage: float, life: float, owner_peer: int) -> void:
    # Cosmetic replica only; damage is always decided by the host.
    bullets.append({
        "pos":Vector2(x,y), "vel":Vector2(vx,vy), "damage":damage,
        "life":life, "owner":"net_visual", "owner_peer":owner_peer
    })

@rpc("any_peer", "call_remote", "reliable")
func net_request_grenade(dir_x: float, dir_y: float) -> void:
    if not multiplayer.is_server():
        return
    var sender := multiplayer.get_remote_sender_id()
    if sender <= 1 or not remote_players.has(sender):
        return
    var direction := Vector2(clampf(dir_x,-1.0,1.0), clampf(dir_y,-1.0,1.0)).normalized()
    if direction.length() < 0.4:
        direction = Vector2.RIGHT
    if int(network_pickup_cooldowns.get("grenade_%d" % sender, 0)) > 0:
        return
    _net_server_spawn_grenade(sender, remote_players[sender].pos + Vector2(0,-34), direction)
    network_pickup_cooldowns["grenade_%d" % sender] = 0.8

func _net_server_spawn_grenade(owner_peer: int, origin: Vector2, direction: Vector2) -> void:
    if not multiplayer.is_server():
        return
    var grenade := {
        "pos":origin,
        "vel":direction.normalized()*440.0+Vector2(0,-180),
        "fuse":1.35,
        "owner_peer":owner_peer
    }
    network_grenades.append(grenade)
    rpc("net_grenade_visual", origin.x, origin.y, grenade.vel.x, grenade.vel.y, owner_peer)

func _update_server_grenades(delta: float) -> void:
    if not multiplayer.is_server() or multiplayer.multiplayer_peer == null:
        return
    for key in network_pickup_cooldowns.keys():
        network_pickup_cooldowns[key] = maxf(0.0, float(network_pickup_cooldowns[key]) - delta)
    for i in range(network_grenades.size()-1,-1,-1):
        var grenade: Dictionary = network_grenades[i]
        grenade.vel.y += GRAVITY*0.72*delta
        grenade.pos += grenade.vel*delta
        # Tiny fading trail makes the grenade trajectory readable without changing physics.
        if randf() < 0.72:
            combat_fx.append({"kind":"grenade_trail", "pos":grenade.pos, "vel":Vector2(randf_range(-12.0,12.0), randf_range(8.0,24.0)), "life":0.18, "max_life":0.18})
        if grenade.pos.y > FLOOR_Y-12.0:
            grenade.pos.y = FLOOR_Y-12.0
            grenade.vel.y *= -0.42
            grenade.vel.x *= 0.72
        grenade.fuse -= delta
        if grenade.fuse <= 0.0:
            var owner_peer := int(grenade.owner_peer)
            if owner_peer != multiplayer.get_unique_id() and player.hp > 0.0:
                var dist: float = player.pos.distance_to(grenade.pos)
                if dist < 175.0:
                    _net_server_damage_player(multiplayer.get_unique_id(), 85.0*(1.0-dist/210.0), owner_peer)
            for peer_variant in remote_players.keys():
                var target_peer := int(peer_variant)
                if target_peer == owner_peer:
                    continue
                var state: Dictionary = remote_players[target_peer]
                var dist: float = state.pos.distance_to(grenade.pos)
                if dist < 175.0 and float(state.get("hp",100.0)) > 0.0:
                    _net_server_damage_player(target_peer, 85.0*(1.0-dist/210.0), owner_peer)
            rpc("net_grenade_exploded", grenade.pos.x, grenade.pos.y)
            network_grenades.remove_at(i)

@rpc("authority", "call_remote", "unreliable_ordered")
func net_grenade_visual(x: float, y: float, vx: float, vy: float, owner_peer: int) -> void:
    # Client-side decorative projectile. Host handles the actual blast and damage.
    grenades.append({"pos":Vector2(x,y),"vel":Vector2(vx,vy),"fuse":1.35,"network_visual":true,"owner_peer":owner_peer})

@rpc("authority", "call_remote", "reliable")
func net_grenade_exploded(x: float, y: float) -> void:
    _spawn_explosion_fx(Vector2(x, y))
    for i in range(grenades.size()-1,-1,-1):
        if bool(grenades[i].get("network_visual",false)) and grenades[i].pos.distance_to(Vector2(x,y)) < 90.0:
            grenades.remove_at(i)
            break

@rpc("authority", "call_remote", "reliable")
func net_apply_team_assignments(assignments: Dictionary) -> void:
    if multiplayer.is_server():
        return
    network_teams.clear()
    for key in assignments.keys():
        network_teams[int(key)] = clampi(int(assignments[key]), 0, 1)

@rpc("authority", "call_remote", "unreliable_ordered")
func net_sync_match_clock(seconds_left: float, finished: bool) -> void:
    if multiplayer.is_server():
        return
    match_time = clampf(seconds_left, 0.0, 180.0)
    if finished:
        match_over = true
        match_active = false
        status_text = "MATCH COMPLETE"

@rpc("authority", "call_remote", "reliable")
func net_match_finished(host_kills: int, host_deaths: int, remaining: float) -> void:
    if multiplayer.is_server():
        return
    match_time = clampf(remaining, 0.0, 180.0)
    match_over = true
    status_text = "MATCH COMPLETE"

func _net_server_damage_player(target_peer: int, damage: float, attacker_peer: int) -> void:
    if not multiplayer.is_server():
        return
    if match_mode == 1 and target_peer != attacker_peer:
        var target_team := int(network_teams.get(target_peer, -1))
        var attacker_team := int(network_teams.get(attacker_peer, -2))
        if target_team >= 0 and target_team == attacker_team:
            return
    var new_hp := 0.0
    if target_peer == multiplayer.get_unique_id():
        player_hurt_timer = 0.24
        _spawn_hit_fx(player.pos + Vector2(0, -24), Color("#e66b55"))
        player.hp = maxf(0.0, player.hp - damage)
        new_hp = player.hp
        if player.hp <= 0.0:
            player_deaths += 1
            if attacker_peer != target_peer:
                _net_server_award_kill(attacker_peer)
            player.hp = 0.0
            respawn_timer = 3.0
    elif remote_players.has(target_peer):
        var state: Dictionary = remote_players[target_peer]
        new_hp = maxf(0.0, float(state.get("hp",100.0)) - damage)
        state.hp = new_hp
        remote_players[target_peer] = state
        if new_hp <= 0.0:
            network_respawn_timers[target_peer] = 3.0
            if attacker_peer != target_peer:
                _net_server_award_kill(attacker_peer)
    rpc("net_apply_player_health", target_peer, new_hp)

func _net_server_award_kill(attacker_peer: int) -> void:
    if attacker_peer == multiplayer.get_unique_id():
        player_kills += 1
    elif remote_players.has(attacker_peer):
        var state: Dictionary = remote_players[attacker_peer]
        state.kills = int(state.get("kills",0)) + 1
        remote_players[attacker_peer] = state
        rpc("net_apply_player_score", attacker_peer, int(state.kills))
    if match_mode == 1:
        var team_index := clampi(int(network_teams.get(attacker_peer, 0)), 0, 1)
        network_team_scores[team_index] += 1
        rpc("net_apply_team_scores", network_team_scores[0], network_team_scores[1])

@rpc("authority", "call_remote", "reliable")
func net_apply_player_health(target_peer: int, hp: float) -> void:
    if target_peer == multiplayer.get_unique_id():
        player.hp = clampf(hp, 0.0, 100.0)
    elif remote_players.has(target_peer):
        var state: Dictionary = remote_players[target_peer]
        state.hp = clampf(hp, 0.0, 100.0)
        remote_players[target_peer] = state

@rpc("authority", "call_remote", "reliable")
func net_force_respawn(target_peer: int, x: float, y: float) -> void:
    if target_peer == multiplayer.get_unique_id():
        player.pos = Vector2(clampf(x, 0.0, WORLD_WIDTH), clampf(y, 0.0, 900.0))
        player.vel = Vector2.ZERO
        player.hp = 100.0
        player.jet_fuel = 100.0
        respawn_timer = 0.0
    elif remote_players.has(target_peer):
        var state: Dictionary = remote_players[target_peer]
        state.pos = Vector2(clampf(x, 0.0, WORLD_WIDTH), clampf(y, 0.0, 900.0))
        state.hp = 100.0
        remote_players[target_peer] = state

@rpc("authority", "call_remote", "reliable")
func net_apply_player_score(target_peer: int, kills: int) -> void:
    if target_peer == multiplayer.get_unique_id():
        player_kills = maxi(0, kills)
    elif remote_players.has(target_peer):
        var state: Dictionary = remote_players[target_peer]
        state.kills = maxi(0, kills)
        remote_players[target_peer] = state

func _build_main_menu() -> void:
    menu_layer = CanvasLayer.new()
    menu_layer.layer = 10
    add_child(menu_layer)
    home_menu_root = Control.new()
    home_menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    menu_layer.add_child(home_menu_root)

    var backdrop := MenuBackdrop.new()
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
    home_menu_root.add_child(backdrop)

    var shade := ColorRect.new()
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.color = Color(0.008, 0.009, 0.016, 0.60)
    home_menu_root.add_child(shade)

    var top_line := ColorRect.new()
    top_line.position = Vector2(0, 0)
    top_line.size = Vector2(1280, 5)
    top_line.color = Color("#42a9d8")
    home_menu_root.add_child(top_line)

    var brand := Label.new()
    brand.text = "MINE MILITIA"
    brand.position = Vector2(34, 22)
    brand.add_theme_font_size_override("font_size", 29)
    brand.add_theme_color_override("font_color", Color("#f3f5fa"))
    home_menu_root.add_child(brand)
    var pass_tag := Label.new()
    pass_tag.text = "FIELD PASS\nBETA ACCESS"
    pass_tag.position = Vector2(36, 92)
    pass_tag.add_theme_font_size_override("font_size", 11)
    pass_tag.add_theme_color_override("font_color", Color("#a9c8f4"))
    home_menu_root.add_child(pass_tag)
    var edition := Label.new()
    edition.text = "TACTICAL ARENA  •  BUILD 3.1"
    edition.position = Vector2(37, 57)
    edition.add_theme_font_size_override("font_size", 11)
    edition.add_theme_color_override("font_color", Color("#8fa1b8"))
    home_menu_root.add_child(edition)

    # Left navigation rail mirrors the reference's compact profile shortcuts.
    var left_rail := VBoxContainer.new()
    left_rail.position = Vector2(28, 142)
    left_rail.size = Vector2(160, 470)
    left_rail.add_theme_constant_override("separation", 13)
    home_menu_root.add_child(left_rail)
    for item in ["♜\nARMORY", "◈\nAVATARS", "♟\nFRIENDS", "✚\nOFFICERS"]:
        var nav := Button.new()
        nav.text = item
        nav.custom_minimum_size = Vector2(150, 78)
        nav.add_theme_font_size_override("font_size", 17)
        nav.add_theme_color_override("font_color", Color("#dce4ef"))
        nav.add_theme_stylebox_override("normal", _menu_style(Color("#151b2a"), Color("#35445b")))
        nav.add_theme_stylebox_override("hover", _menu_style(Color("#25354b"), Color("#55b9e9")))
        nav.pressed.connect(func(): _set_network_status(item + "  •  COMING SOON"))
        left_rail.add_child(nav)

    # Player profile and soldier preview area.
    var profile_card := PanelContainer.new()
    profile_card.position = Vector2(220, 118)
    profile_card.size = Vector2(600, 510)
    profile_card.add_theme_stylebox_override("panel", _menu_style(Color(0.045, 0.055, 0.085, 0.82), Color("#303b52")))
    home_menu_root.add_child(profile_card)
    var profile_col := VBoxContainer.new()
    profile_col.add_theme_constant_override("separation", 9)
    profile_card.add_child(profile_col)

    profile_name_label = Label.new()
    profile_name_label.text = local_player_name + "   [ROOKIE]"
    profile_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    profile_name_label.add_theme_font_size_override("font_size", 25)
    profile_name_label.add_theme_color_override("font_color", Color("#f4f6fc"))
    profile_col.add_child(profile_name_label)
    var rank := Label.new()
    rank.text = "[01] RECRUIT     •     RANK PROGRESS:  0 / 5,000"
    rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    rank.add_theme_font_size_override("font_size", 14)
    rank.add_theme_color_override("font_color", Color("#a9b9d0"))
    profile_col.add_child(rank)
    var tokens := Label.new()
    tokens.text = "◆  TOKENS: 0"
    tokens.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    tokens.add_theme_font_size_override("font_size", 20)
    tokens.add_theme_color_override("font_color", Color("#f0d34e"))
    profile_col.add_child(tokens)
    profile_avatar_label = Label.new()
    profile_avatar_label.text = PROFILE_AVATARS[profile_avatar_style]
    profile_avatar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    profile_avatar_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    profile_avatar_label.custom_minimum_size = Vector2(0, 145)
    profile_avatar_label.add_theme_font_size_override("font_size", 108)
    profile_avatar_label.add_theme_color_override("font_color", HEROES[selected_hero].color)
    profile_col.add_child(profile_avatar_label)
    var soldier_preview := SoldierPreview.new()
    soldier_preview.custom_minimum_size = Vector2(0, 155)
    soldier_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    soldier_preview.accent = HEROES[selected_hero].color
    profile_col.add_child(soldier_preview)
    menu_hero_button = Button.new()
    menu_hero_button.text = "SOLDIER CLASS: " + HEROES[selected_hero].name + "  •  CHANGE"
    menu_hero_button.custom_minimum_size = Vector2(0, 43)
    menu_hero_button.pressed.connect(func():
        selected_hero = (selected_hero + 1) % HEROES.size()
        menu_hero_button.text = "SOLDIER CLASS: " + HEROES[selected_hero].name + "  •  CHANGE"
        profile_avatar_label.add_theme_color_override("font_color", HEROES[selected_hero].color)
        soldier_preview.accent = HEROES[selected_hero].color
        soldier_preview.queue_redraw()
    )
    profile_col.add_child(menu_hero_button)
    var avatar_button := Button.new()
    avatar_button.text = "CHANGE AVATAR STYLE"
    avatar_button.custom_minimum_size = Vector2(0, 34)
    avatar_button.pressed.connect(func():
        profile_avatar_style = (profile_avatar_style + 1) % PROFILE_AVATARS.size()
        profile_avatar_label.text = PROFILE_AVATARS[profile_avatar_style]
    )
    profile_col.add_child(avatar_button)
    profile_welcome_label = Label.new()
    profile_welcome_label.text = "WELCOME BACK, " + local_player_name.to_upper()
    profile_welcome_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    profile_welcome_label.add_theme_font_size_override("font_size", 15)
    profile_welcome_label.add_theme_color_override("font_color", Color("#e4eaf4"))
    profile_col.add_child(profile_welcome_label)
    var profile_edit_row := HBoxContainer.new()
    profile_col.add_child(profile_edit_row)
    var profile_name_input := LineEdit.new()
    profile_name_input.text = local_player_name
    profile_name_input.placeholder_text = "Edit display name"
    profile_name_input.max_length = 16
    profile_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    profile_edit_row.add_child(profile_name_input)
    var profile_apply := Button.new()
    profile_apply.text = "SAVE PROFILE"
    profile_apply.pressed.connect(func():
        var clean_name := profile_name_input.text.strip_edges()
        if clean_name.is_empty():
            clean_name = "Soldier"
        local_player_name = clean_name.left(16)
        profile_name_input.text = local_player_name
        profile_name_label.text = local_player_name + "   [ROOKIE]"
        profile_welcome_label.text = "WELCOME BACK, " + local_player_name.to_upper()
        if is_instance_valid(player_name_input):
            player_name_input.text = local_player_name
        _submit_lobby_settings()
    )
    profile_edit_row.add_child(profile_apply)

    # Main actions on the right, like the supplied home-screen reference.
    var action_col := VBoxContainer.new()
    action_col.position = Vector2(860, 235)
    action_col.size = Vector2(385, 390)
    action_col.add_theme_constant_override("separation", 17)
    home_menu_root.add_child(action_col)
    var quick_btn := _make_menu_action("✦   QUICK PLAY", "#e8edf7")
    quick_btn.pressed.connect(func():
        if multiplayer.multiplayer_peer != null:
            _disconnect_network()
        _start_match_local(map_index, match_mode)
    )
    action_col.add_child(quick_btn)
    var online_btn := _make_menu_action("◎   PLAY ONLINE", "#e8edf7")
    online_btn.pressed.connect(_show_online_lobby)
    action_col.add_child(online_btn)
    var local_btn := _make_menu_action("◉   PLAY LOCAL", "#e8edf7")
    local_btn.pressed.connect(func(): _start_match_local(map_index, match_mode))
    action_col.add_child(local_btn)
    var survival_btn := _make_menu_action("♜   SURVIVAL  •  OFFLINE", "#f2c982")
    survival_btn.pressed.connect(_start_survival_local)
    action_col.add_child(survival_btn)
    var settings_btn := _make_menu_action("⚙   SETTINGS", "#aebbd0")
    settings_btn.pressed.connect(func(): _set_network_status("SETTINGS  •  USE THE IN-GAME SETTINGS CONTROLS"))
    action_col.add_child(settings_btn)

    var footer := Label.new()
    footer.text = "MINE MILITIA  •  FIGHT. SURVIVE. DOMINATE."
    footer.position = Vector2(0, 668)
    footer.size = Vector2(1280, 28)
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    footer.add_theme_font_size_override("font_size", 13)
    footer.add_theme_color_override("font_color", Color("#8492a7"))
    home_menu_root.add_child(footer)

    # Online room panel is a real lobby view, opened from PLAY ONLINE.
    online_lobby_panel = PanelContainer.new()
    online_lobby_panel.position = Vector2(235, 55)
    online_lobby_panel.size = Vector2(810, 625)
    online_lobby_panel.visible = false
    online_lobby_panel.add_theme_stylebox_override("panel", _menu_style(Color("#0b1020", 0.98), Color("#4b6b91")))
    home_menu_root.add_child(online_lobby_panel)
    var lobby_col := VBoxContainer.new()
    lobby_col.add_theme_constant_override("separation", 10)
    online_lobby_panel.add_child(lobby_col)
    var lobby_heading := Label.new()
    lobby_heading.text = "BATTLE ROOM"
    lobby_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lobby_heading.add_theme_font_size_override("font_size", 28)
    lobby_heading.add_theme_color_override("font_color", Color("#f3f6fc"))
    lobby_col.add_child(lobby_heading)
    var lobby_subtitle := Label.new()
    lobby_subtitle.text = "TEAM BATTLE  •  8 PLAYER SLOTS  •  HOST CONTROLS MATCH START"
    lobby_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lobby_subtitle.add_theme_font_size_override("font_size", 12)
    lobby_subtitle.add_theme_color_override("font_color", Color("#8da4c0"))
    lobby_col.add_child(lobby_subtitle)
    player_name_input = LineEdit.new()
    player_name_input.text = local_player_name
    player_name_input.placeholder_text = "Player name (max 16 characters)"
    player_name_input.custom_minimum_size = Vector2(0, 42)
    player_name_input.text_submitted.connect(func(_value): _submit_lobby_settings())
    lobby_col.add_child(player_name_input)
    var room_settings := HBoxContainer.new()
    lobby_col.add_child(room_settings)
    mode_button = Button.new()
    mode_button.text = "MODE: DEATHMATCH"
    mode_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    mode_button.pressed.connect(func():
        match_mode = (match_mode + 1) % 2
        mode_button.text = "MODE: " + ("DEATHMATCH" if match_mode == 0 else "TEAM DEATHMATCH")
    )
    room_settings.add_child(mode_button)
    map_button = Button.new()
    map_button.text = "MAP: " + MAPS[map_index].name
    map_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    map_button.pressed.connect(func():
        map_index = (map_index + 1) % MAPS.size()
        map_button.text = "MAP: " + MAPS[map_index].name
    )
    room_settings.add_child(map_button)
    var team_ready := HBoxContainer.new()
    lobby_col.add_child(team_ready)
    ready_button = Button.new()
    ready_button.text = "READY UP"
    ready_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    ready_button.custom_minimum_size = Vector2(0, 42)
    ready_button.pressed.connect(_toggle_ready)
    team_ready.add_child(ready_button)
    team_button = Button.new()
    team_button.text = "TEAM: BLUE"
    team_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    team_button.custom_minimum_size = Vector2(0, 42)
    team_button.pressed.connect(_toggle_team)
    team_ready.add_child(team_button)
    var roster_title := Label.new()
    roster_title.text = "SQUAD DEPLOYMENT  •  SELECT YOUR TEAM AND READY UP"
    roster_title.add_theme_color_override("font_color", Color("#b9c9df"))
    lobby_col.add_child(roster_title)
    lobby_roster_box = HBoxContainer.new()
    lobby_roster_box.custom_minimum_size = Vector2(0, 245)
    lobby_roster_box.add_theme_constant_override("separation", 10)
    lobby_roster_box.add_theme_constant_override("separation", 6)
    lobby_col.add_child(lobby_roster_box)
    address_input = LineEdit.new()
    address_input.placeholder_text = "Host IP address"
    address_input.text = "127.0.0.1"
    address_input.custom_minimum_size = Vector2(0, 40)
    lobby_col.add_child(address_input)
    var net_row := HBoxContainer.new()
    lobby_col.add_child(net_row)
    host_button = Button.new()
    host_button.text = "HOST ROOM"
    host_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    host_button.custom_minimum_size = Vector2(0, 45)
    host_button.pressed.connect(_host_game)
    net_row.add_child(host_button)
    join_button = Button.new()
    join_button.text = "JOIN ROOM"
    join_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    join_button.custom_minimum_size = Vector2(0, 45)
    join_button.pressed.connect(_join_game)
    net_row.add_child(join_button)
    disconnect_button = Button.new()
    disconnect_button.text = "DISCONNECT"
    disconnect_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    disconnect_button.pressed.connect(_disconnect_network)
    net_row.add_child(disconnect_button)
    network_status_label = Label.new()
    network_status_label.text = "ROOM STATUS: OFFLINE  •  PORT %d" % NET_PORT
    network_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    network_status_label.add_theme_color_override("font_color", Color("#9db6d4"))
    lobby_col.add_child(network_status_label)
    lobby_start_hint = Label.new()
    lobby_start_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lobby_start_hint.add_theme_color_override("font_color", Color("#e6c96b"))
    lobby_col.add_child(lobby_start_hint)
    var bottom_row := HBoxContainer.new()
    lobby_col.add_child(bottom_row)
    start_button = Button.new()
    start_button.text = "START MATCH"
    start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    start_button.custom_minimum_size = Vector2(0, 48)
    start_button.pressed.connect(_start_match)
    bottom_row.add_child(start_button)
    var back_btn := Button.new()
    back_btn.text = "BACK"
    back_btn.custom_minimum_size = Vector2(120, 48)
    back_btn.pressed.connect(func(): online_lobby_panel.hide())
    bottom_row.add_child(back_btn)
    _refresh_lobby()

func _menu_style(fill: Color, border_color: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = border_color
    style.set_border_width_all(2)
    style.set_corner_radius_all(9)
    style.content_margin_left = 14
    style.content_margin_right = 14
    style.content_margin_top = 10
    style.content_margin_bottom = 10
    return style

func _make_menu_action(caption: String, font_color: String) -> Button:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(370, 70)
    button.alignment = HORIZONTAL_ALIGNMENT_LEFT
    button.add_theme_font_size_override("font_size", 25)
    button.add_theme_color_override("font_color", Color(font_color))
    button.add_theme_stylebox_override("normal", _menu_style(Color(0.035,0.045,0.065,0.30), Color(0.12,0.15,0.20,0.28)))
    button.add_theme_stylebox_override("hover", _menu_style(Color("#1b3048",0.72), Color("#54b9e8")))
    button.add_theme_stylebox_override("pressed", _menu_style(Color("#24445c"), Color("#7bd4f5")))
    return button

func _show_online_lobby() -> void:
    if is_instance_valid(online_lobby_panel):
        online_lobby_panel.show()
    _refresh_lobby()

func _start_match() -> void:
    _submit_lobby_settings()
    if multiplayer.multiplayer_peer != null:
        if not multiplayer.is_server():
            _set_network_status("ONLY HOST CAN START")
            return
        for lobby_entry in lobby_players.values():
            if not bool(lobby_entry.get("ready",false)):
                _set_network_status("WAITING FOR ALL PLAYERS TO READY UP")
                return
        _start_match_local(map_index, match_mode)
        network_teams.clear()
        network_teams[multiplayer.get_unique_id()] = local_team
        for peer_id in multiplayer.get_peers():
            network_teams[peer_id] = int(lobby_players.get(peer_id, {}).get("team", peer_id % 2))
        rpc("net_apply_team_assignments", network_teams)
        rpc("net_match_started", map_index, match_mode)
        return
    _start_match_local(map_index, match_mode)

@rpc("any_peer", "call_remote", "reliable")
func net_request_start_match(_requested_map: int, _requested_mode: int) -> void:
    # Match start is host-only and controlled by the lobby UI.
    return

@rpc("authority", "call_remote", "reliable")
func net_match_started(new_map: int, new_mode: int) -> void:
    if multiplayer.is_server():
        return
    _start_match_local(clampi(new_map, 0, MAPS.size()-1), clampi(new_mode, 0, 1))
    _set_network_status("MATCH IN PROGRESS")

func _start_survival_local() -> void:
    # Survival is strictly offline: detach from any ENet session before starting.
    if multiplayer.multiplayer_peer != null:
        _disconnect_network()
    _start_match_local(map_index, 0)
    survival_mode = true
    survival_wave = 1
    survival_wave_kills = 0
    match_time = 0.0
    status_text = "OFFLINE SURVIVAL  •  WAVE 1"
    # Survival enemies return after a short delay; difficulty rises by wave.
    bot_respawn_timers = [1.5, 2.5, 3.5]
    for bot in bots:
        bot.hp = 100.0

func _start_match_local(new_map: int, new_mode: int) -> void:
    survival_mode = false
    survival_wave = 1
    survival_wave_kills = 0
    map_index = clampi(new_map, 0, MAPS.size()-1)
    match_mode = clampi(new_mode, 0, 1)
    player.pos = Vector2(260, MAPS[map_index].floor - 46)
    player.vel = Vector2.ZERO
    player.hp = 100.0
    player.jet_fuel = 100.0
    player.shield = 0.0
    selected_weapon = 1
    weapon_ammo = [12,30,6,5]
    bullets.clear()
    bots.clear()
    bot_respawn_timers.clear()
    platforms = MAPS[map_index].platforms.duplicate()
    FLOOR_Y = MAPS[map_index].floor
    _spawn_bot(900, FLOOR_Y - 44)
    _spawn_bot(1500, FLOOR_Y - 44)
    _spawn_bot(1950, FLOOR_Y - 44)
    bot_respawn_timers = [0.0,0.0,0.0]
    grenades.clear()
    network_grenades.clear()
    network_projectiles.clear()
    network_fire_cooldowns.clear()
    network_respawn_timers.clear()
    network_weapon_ammo.clear()
    network_team_scores = [0, 0]
    if multiplayer.multiplayer_peer != null and multiplayer.is_server():
        network_weapon_ammo[multiplayer.get_unique_id()] = [12,30,6,5]
        for peer_id in multiplayer.get_peers():
            network_weapon_ammo[peer_id] = [12,30,6,5]
    grenades_available = 3
    pickups = [
        {"pos":Vector2(680, FLOOR_Y-155),"weapon":0,"active":true},
        {"pos":Vector2(1250, FLOOR_Y-155),"weapon":2,"active":true},
        {"pos":Vector2(1770, FLOOR_Y-155),"weapon":3,"active":true}
    ]
    player_kills = 0
    player_deaths = 0
    match_time = 180.0
    respawn_timer = 0.0
    match_over = false
    paused = false
    match_active = true
    status_text = MAPS[map_index].name + "  •  " + ("DEATHMATCH" if match_mode == 0 else "TEAM DEATHMATCH")
    menu_layer.hide()
    hud_layer.show()
    _refresh_hud_controls()

func _respawn_player() -> void:
    player.pos = Vector2(260, FLOOR_Y - 46)
    player.vel = Vector2.ZERO
    player.hp = 100.0
    player.jet_fuel = 100.0
    player.shield = 1.5
    bullets = bullets.filter(func(b): return b.owner != "bot")

func _respawn_bot(index: int) -> void:
    if index < 0 or index >= bots.size():
        return
    var spawn_x: float = [900.0,1500.0,1950.0][index % 3]
    var enemy_hp := 100.0 + float(maxi(0, survival_wave - 1)) * 12.0
    bots[index] = {"pos":Vector2(spawn_x,FLOOR_Y-44),"vel":Vector2.ZERO,"hp":enemy_hp,"facing":-1,"cooldown":maxf(0.48, 1.0 - float(maxi(0, survival_wave - 1)) * 0.035)}

func _return_to_menu() -> void:
    match_active = false
    paused = false
    menu_layer.show()
    hud_layer.hide()
    queue_redraw()

func _toggle_pause() -> void:
    if not match_active or match_over:
        return
    paused = not paused
    if is_instance_valid(pause_button):
        pause_button.text = "RESUME" if paused else "PAUSE"

func _throw_grenade() -> void:
    if grenades_available <= 0 or not match_active or player.hp <= 0.0:
        return
    var direction := aim_vector.normalized() if aim_stick_active else Vector2(player.facing,-0.35)
    grenades.append({"pos":player.pos+Vector2(0,-34),"vel":direction*440.0+Vector2(0,-180),"fuse":1.35})
    if multiplayer.multiplayer_peer != null:
        if multiplayer.is_server():
            _net_server_spawn_grenade(multiplayer.get_unique_id(), player.pos + Vector2(0,-34), direction)
        else:
            rpc_id(1, "net_request_grenade", direction.x, direction.y)
    grenades_available -= 1
    _refresh_hud_controls()

func _spawn_hit_fx(at: Vector2, tint: Color) -> void:
    combat_fx.append({"kind":"hit_flash", "pos":at, "vel":Vector2.ZERO, "life":0.16, "max_life":0.16, "tint":tint})
    for i in range(3):
        var angle := randf_range(0.0, TAU)
        var speed := randf_range(55.0, 115.0)
        combat_fx.append({"kind":"impact", "pos":at, "vel":Vector2.RIGHT.rotated(angle) * speed, "life":0.22, "max_life":0.22, "tint":tint})

func _spawn_explosion_fx(at: Vector2) -> void:
    combat_fx.append({"kind":"blast_ring", "pos":at, "vel":Vector2.ZERO, "life":0.42, "max_life":0.42})
    combat_fx.append({"kind":"blast_core", "pos":at, "vel":Vector2.ZERO, "life":0.20, "max_life":0.20})
    for i in range(14):
        var angle := TAU * float(i) / 14.0 + randf_range(-0.12, 0.12)
        var speed := randf_range(75.0, 245.0)
        combat_fx.append({"kind":"blast_spark", "pos":at, "vel":Vector2.RIGHT.rotated(angle) * speed, "life":randf_range(0.22, 0.48), "max_life":0.48})

func _update_grenades(delta: float) -> void:
    for i in range(grenades.size()-1,-1,-1):
        var grenade: Dictionary = grenades[i]
        grenade.vel.y += GRAVITY*0.72*delta
        grenade.pos += grenade.vel*delta
        # Tiny fading trail makes the grenade trajectory readable without changing physics.
        if randf() < 0.72:
            combat_fx.append({"kind":"grenade_trail", "pos":grenade.pos, "vel":Vector2(randf_range(-12.0,12.0), randf_range(8.0,24.0)), "life":0.18, "max_life":0.18})
        if grenade.pos.y > FLOOR_Y-12.0:
            grenade.pos.y = FLOOR_Y-12.0
            grenade.vel.y *= -0.42
            grenade.vel.x *= 0.72
        grenade.fuse -= delta
        if grenade.fuse <= 0.0:
            _spawn_explosion_fx(grenade.pos)
            for bot in bots:
                var distance: float = bot.pos.distance_to(grenade.pos)
                if bot.hp > 0.0 and distance < 175.0:
                    var old_hp: float = bot.hp
                    bot.hp = maxf(0.0,bot.hp-85.0*(1.0-distance/210.0))
                    if old_hp > 0.0 and bot.hp <= 0.0:
                        player_kills += 1
                        if survival_mode:
                            survival_wave_kills += 1
                            if survival_wave_kills >= 5:
                                survival_wave += 1
                                survival_wave_kills = 0
                                status_text = "SURVIVAL WAVE %d" % survival_wave
                        var bot_index: int = bots.find(bot)
                        if bot_index >= 0 and bot_index < bot_respawn_timers.size():
                            bot_respawn_timers[bot_index] = 4.0
            grenades.remove_at(i)

func _update_pickups() -> void:
    if multiplayer.multiplayer_peer != null:
        if multiplayer.is_server():
            for i in range(pickups.size()):
                if not pickups[i].active:
                    continue
                var picked_by := 0
                var weapon_index := int(pickups[i].weapon)
                if player.hp > 0.0 and player.pos.distance_to(pickups[i].pos) < 58.0:
                    picked_by = multiplayer.get_unique_id()
                else:
                    for peer_variant in remote_players.keys():
                        var peer_id := int(peer_variant)
                        var state: Dictionary = remote_players[peer_id]
                        if float(state.get("hp",100.0)) > 0.0 and state.pos.distance_to(pickups[i].pos) < 58.0:
                            picked_by = peer_id
                            break
                if picked_by != 0:
                    pickups[i].active = false
                    var ammo: Array = network_weapon_ammo.get(picked_by, [12,30,6,5])
                    ammo[weapon_index] = int(WEAPONS[weapon_index].mag)
                    network_weapon_ammo[picked_by] = ammo
                    rpc("net_pickup_claimed", i, picked_by, weapon_index)
                    if picked_by == multiplayer.get_unique_id():
                        _apply_local_weapon_pickup(weapon_index)
        return
    for pickup in pickups:
        if pickup.active and player.pos.distance_to(pickup.pos) < 58.0:
            _apply_local_weapon_pickup(int(pickup.weapon))
            pickup.active = false

func _apply_local_weapon_pickup(weapon_index: int) -> void:
    selected_weapon = clampi(weapon_index, 0, WEAPONS.size()-1)
    weapon_ammo[selected_weapon] = int(WEAPONS[selected_weapon].mag)
    reload_remaining = 0.0
    status_text = WEAPONS[selected_weapon].name + " PICKED UP"
    _refresh_hud_controls()

@rpc("authority", "call_remote", "reliable")
func net_pickup_claimed(pickup_index: int, target_peer: int, weapon_index: int) -> void:
    if pickup_index >= 0 and pickup_index < pickups.size():
        pickups[pickup_index].active = false
    if target_peer == multiplayer.get_unique_id():
        _apply_local_weapon_pickup(weapon_index)

@rpc("authority", "call_remote", "reliable")
func net_set_weapon_ammo(weapon_index: int, amount: int) -> void:
    if weapon_index >= 0 and weapon_index < weapon_ammo.size():
        weapon_ammo[weapon_index] = clampi(amount, 0, int(WEAPONS[weapon_index].mag))
        _refresh_hud_controls()

@rpc("authority", "call_remote", "reliable")
func net_apply_team_scores(team_zero: int, team_one: int) -> void:
    network_team_scores = [maxi(0,team_zero), maxi(0,team_one)]

func _spawn_bot(x: float, y: float) -> void:
    bots.append({"pos":Vector2(x,y),"vel":Vector2.ZERO,"hp":100.0,"facing":-1,"cooldown":1.0})

func _activate_ability() -> void:
    if hero_cooldowns[selected_hero] > 0.0:
        return
    match selected_hero:
        0:
            player.shield = 2.5 # Viper overdrive uses the temporary boost state.
        1:
            player.shield = 4.0
        2:
            player.pos.x = clamp(player.pos.x + player.facing * 210.0, 35.0, WORLD_WIDTH-35.0)
            player.shield = 0.7
        3:
            player.hp = minf(100.0, player.hp + 35.0)
    var cooldowns := [12.0,16.0,14.0,20.0]
    hero_cooldowns[selected_hero] = cooldowns[selected_hero]
    _refresh_hud_controls()

func _select_hero(index: int) -> void:
    selected_hero = clampi(index,0,HEROES.size()-1)
    status_text = HEROES[selected_hero].name + "  •  " + HEROES[selected_hero].ability
    _refresh_hud_controls()

func _refresh_hud_controls() -> void:
    if is_instance_valid(hero_power_button):
        var remaining: float = hero_cooldowns[selected_hero]
        hero_power_button.text = "POWER\\n%.1fs" % remaining if remaining > 0.0 else "POWER\\nREADY"
        hero_power_button.disabled = remaining > 0.0
    if is_instance_valid(hero_button):
        hero_button.text = "HERO: " + HEROES[selected_hero].name
    if is_instance_valid(weapon_button):
        var w: Dictionary = WEAPONS[selected_weapon]
        weapon_button.text = "%s  %d/%d" % [w.name, weapon_ammo[selected_weapon], int(w.mag)]
    if is_instance_valid(reload_button):
        reload_button.text = "RELOAD %.1f" % reload_remaining if reload_remaining > 0.0 else "RELOAD"
        reload_button.disabled = reload_remaining > 0.0 or weapon_ammo[selected_weapon] == int(WEAPONS[selected_weapon].mag)
    if is_instance_valid(sensitivity_label):
        sensitivity_label.text = "AIM %.1fx" % sensitivity
    if is_instance_valid(grenade_button):
        grenade_button.text = "GRENADE x%d" % grenades_available
        grenade_button.disabled = grenades_available <= 0

func _build_touch_ui() -> void:
    hud_layer = CanvasLayer.new()
    add_child(hud_layer)
    var layer := hud_layer
    var jump := _make_button("JUMP",Vector2(930,610),Vector2(82,76),layer)
    jump.button_down.connect(func(): jump_held = true)
    jump.button_up.connect(func(): jump_held = false)
    var jet := _make_button("JET",Vector2(1018,610),Vector2(76,76),layer)
    jet.button_down.connect(func(): jet_held = true)
    jet.button_up.connect(func(): jet_held = false)
    var fire := _make_button("FIRE",Vector2(1100,610),Vector2(120,76),layer)
    fire.button_down.connect(func(): fire_held = true)
    fire.button_up.connect(func(): fire_held = false)
    hero_power_button = _make_button("POWER\\nREADY",Vector2(1090,510),Vector2(125,82),layer)
    hero_power_button.pressed.connect(_activate_ability)
    hero_button = _make_button("HERO: VIPER",Vector2(24,520),Vector2(150,60),layer)
    hero_button.pressed.connect(func(): _select_hero((selected_hero+1)%HEROES.size()))
    weapon_button = _make_button("ASSAULT 30/30",Vector2(810,520),Vector2(170,60),layer)
    weapon_button.pressed.connect(_switch_weapon)
    reload_button = _make_button("RELOAD",Vector2(985,520),Vector2(95,60),layer)
    reload_button.pressed.connect(_start_reload)
    grenade_button = _make_button("GRENADE x3",Vector2(1085,425),Vector2(130,66),layer)
    grenade_button.pressed.connect(_throw_grenade)
    var sens_title := Label.new()
    sens_title.text = "AIM SENSITIVITY"
    sens_title.position = Vector2(24,475)
    sens_title.add_theme_font_size_override("font_size",14)
    layer.add_child(sens_title)
    sensitivity_slider = HSlider.new()
    sensitivity_slider.position = Vector2(24,495)
    sensitivity_slider.size = Vector2(150,20)
    sensitivity_slider.min_value = 0.5
    sensitivity_slider.max_value = 2.0
    sensitivity_slider.step = 0.1
    sensitivity_slider.value = sensitivity
    sensitivity_slider.value_changed.connect(func(v): sensitivity = v)
    layer.add_child(sensitivity_slider)
    sensitivity_label = Label.new()
    sensitivity_label.position = Vector2(180,495)
    sensitivity_label.add_theme_font_size_override("font_size",14)
    layer.add_child(sensitivity_label)
    pause_button = _make_button("PAUSE",Vector2(1100,18),Vector2(110,48),layer)
    pause_button.pressed.connect(_toggle_pause)
    var menu_btn := _make_button("MENU",Vector2(990,18),Vector2(100,48),layer)
    menu_btn.pressed.connect(_return_to_menu)
    disconnect_button = _make_button("LEAVE NET",Vector2(870,18),Vector2(110,48),layer)
    disconnect_button.pressed.connect(_disconnect_network)
    match_status_label = Label.new()
    match_status_label.position = Vector2(470,20)
    match_status_label.add_theme_font_size_override("font_size",20)
    layer.add_child(match_status_label)
    hud_layer.hide()
    _refresh_hud_controls()

func _make_button(label: String, pos: Vector2, size: Vector2, parent: Node) -> Button:
    var b := Button.new()
    b.text = label
    b.position = pos
    b.size = size
    b.add_theme_font_size_override("font_size",17)
    b.modulate = Color(0.9,0.95,1,0.92)
    parent.add_child(b)
    return b

func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            if event.position.x < 450.0 and event.position.y > 560.0 and move_touch_id == -1:
                move_touch_id = event.index
                move_origin = event.position
                move_vector = Vector2.ZERO
                move_stick_active = true
            elif event.position.x > 520.0 and event.position.x < 900.0 and event.position.y > 560.0 and aim_touch_id == -1:
                aim_touch_id = event.index
                aim_origin = event.position
                aim_vector = Vector2.RIGHT
                aim_stick_active = true
        else:
            if event.index == move_touch_id:
                move_touch_id = -1
                move_stick_active = false
                move_vector = Vector2.ZERO
            if event.index == aim_touch_id:
                aim_touch_id = -1
                aim_stick_active = false
    elif event is InputEventScreenDrag:
        if event.index == move_touch_id:
            move_vector = ((event.position - move_origin) / 70.0).limit_length(1.0)
        elif event.index == aim_touch_id:
            var delta_vec: Vector2 = (event.position - aim_origin) / 70.0
            aim_vector = (delta_vec * sensitivity).limit_length(1.0)
    elif event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_ESCAPE:
            if match_active:
                _toggle_pause()
            return
        if not match_active:
            return
        if event.keycode == KEY_Q:
            _activate_ability()
        elif event.keycode >= KEY_1 and event.keycode <= KEY_4:
            _select_hero(event.keycode-KEY_1)
        elif event.keycode == KEY_R:
            _start_reload()
        elif event.keycode == KEY_E:
            _switch_weapon()
        elif event.keycode == KEY_G:
            _throw_grenade()

func _draw() -> void:
    # Illustrated battlefield: layered sky, distant ridges, foliage and textured terrain.
    draw_set_transform(Vector2(-camera_x, 0))
    draw_rect(Rect2(camera_x, 0, 1280, 720), Color("#9db8bd"))
    draw_rect(Rect2(camera_x, 0, 1280, 250), Color("#b9d0cc"))
    # Soft sun glow and layered cloud banks give the maps a stronger sense of scale.
    var sun_pos := Vector2(camera_x + 1035.0, 118.0)
    draw_circle(sun_pos, 62.0, Color("#e9dfb5", 0.12))
    draw_circle(sun_pos, 39.0, Color("#f0e6c5", 0.24))
    draw_circle(sun_pos, 24.0, Color("#f5edcf", 0.72))
    for i in range(7):
        var cloud_x := camera_x + float(i) * 365.0 + float((i * 47) % 95)
        var cloud_y := 105.0 + float((i * 29) % 85)
        var cloud_color := Color("#e2e7dc", 0.32)
        draw_circle(Vector2(cloud_x, cloud_y), 23.0, cloud_color)
        draw_circle(Vector2(cloud_x + 22.0, cloud_y - 8.0), 30.0, cloud_color)
        draw_circle(Vector2(cloud_x + 51.0, cloud_y + 1.0), 21.0, cloud_color)
        draw_line(Vector2(cloud_x - 14.0, cloud_y + 15.0), Vector2(cloud_x + 60.0, cloud_y + 15.0), Color("#e2e7dc", 0.24), 5.0)
    for i in range(9):
        var sx := camera_x + i * 190.0
        var ridge := PackedVector2Array([
            Vector2(sx - 35, 430), Vector2(sx + 48, 300 + (i % 3) * 32),
            Vector2(sx + 112, 365), Vector2(sx + 165, 280 + (i % 2) * 38),
            Vector2(sx + 225, 430), Vector2(sx + 225, 620), Vector2(sx - 35, 620)
        ])
        draw_colored_polygon(ridge, Color("#819b91"))
        draw_line(Vector2(sx + 48, 300 + (i % 3) * 32), Vector2(sx + 112, 365), Color("#d0d0b2"), 3)
    # Distant silhouettes and broken rock formations.
    for i in range(12):
        var tx := camera_x + i * 205.0 + 35
        var ty := 450.0 + float(i % 3) * 34.0
        draw_colored_polygon(PackedVector2Array([
            Vector2(tx - 42, ty + 30), Vector2(tx - 30, ty - 18),
            Vector2(tx - 8, ty - 54), Vector2(tx + 15, ty - 24),
            Vector2(tx + 42, ty + 30)
        ]), Color("#536c5d"))
        draw_line(Vector2(tx - 8, ty - 54), Vector2(tx + 15, ty - 24), Color("#b2b89a"), 3)
    # Map-specific landmark silhouettes make each arena immediately recognizable.
    # These are decorative only and deliberately sit behind the playable platforms.
    if map_index == 0: # HANGAR — steel roof trusses and suspended industrial lights.
        for i in range(5):
            var hx := camera_x + 95.0 + float(i) * 285.0
            draw_line(Vector2(hx - 90.0, 285.0), Vector2(hx + 90.0, 285.0), Color("#465b60", 0.82), 13.0)
            draw_line(Vector2(hx - 90.0, 285.0), Vector2(hx, 350.0), Color("#53696a", 0.82), 7.0)
            draw_line(Vector2(hx + 90.0, 285.0), Vector2(hx, 350.0), Color("#53696a", 0.82), 7.0)
            draw_line(Vector2(hx, 285.0), Vector2(hx, 365.0), Color("#394d52", 0.8), 5.0)
            draw_circle(Vector2(hx, 370.0), 7.0, Color("#e6d49a", 0.55))
    elif map_index == 1: # OUTPOST — watch towers, antenna mast and sandbag silhouettes.
        for i in range(4):
            var ox := camera_x + 175.0 + float(i) * 545.0
            draw_rect(Rect2(ox - 25.0, 335.0, 50.0, 105.0), Color("#59634b", 0.9))
            draw_rect(Rect2(ox - 43.0, 325.0, 86.0, 18.0), Color("#404c40", 0.95))
            draw_line(Vector2(ox - 18.0, 335.0), Vector2(ox - 18.0, 440.0), Color("#899071", 0.55), 3.0)
            draw_line(Vector2(ox + 18.0, 335.0), Vector2(ox + 18.0, 440.0), Color("#303e36", 0.8), 3.0)
            draw_line(Vector2(ox, 325.0), Vector2(ox, 245.0), Color("#46564d"), 4.0)
            draw_line(Vector2(ox - 24.0, 270.0), Vector2(ox + 24.0, 270.0), Color("#46564d"), 3.0)
            draw_circle(Vector2(ox, 242.0), 4.0, Color("#d6b56e", 0.7))
    else: # RUINS — fractured pillars and the remains of an ancient stone arch.
        for i in range(5):
            var rx := camera_x + 135.0 + float(i) * 430.0
            var pillar_h := 82.0 + float((i * 31) % 65)
            draw_rect(Rect2(rx - 17.0, 438.0 - pillar_h, 34.0, pillar_h), Color("#77745f", 0.9))
            draw_rect(Rect2(rx - 24.0, 438.0 - pillar_h, 48.0, 10.0), Color("#aaa184", 0.92))
            draw_line(Vector2(rx - 8.0, 438.0 - pillar_h + 15.0), Vector2(rx - 2.0, 428.0), Color("#c1b494", 0.45), 3.0)
            if i < 4:
                draw_line(Vector2(rx + 17.0, 438.0 - pillar_h + 4.0), Vector2(rx + 70.0, 355.0), Color("#77745f", 0.85), 12.0)
        draw_colored_polygon(PackedVector2Array([Vector2(camera_x + 780, 356), Vector2(camera_x + 815, 337), Vector2(camera_x + 865, 352), Vector2(camera_x + 850, 365)]), Color("#8b866d", 0.9))
    # Main ground slab and layered earth.
    draw_rect(Rect2(0, FLOOR_Y, WORLD_WIDTH, 100), Color("#78694f"))
    draw_rect(Rect2(0, FLOOR_Y + 8, WORLD_WIDTH, 92), Color("#62543f"))
    draw_rect(Rect2(0, FLOOR_Y, WORLD_WIDTH, 9), Color("#617c4c"))
    draw_line(Vector2(0, FLOOR_Y + 10), Vector2(WORLD_WIDTH, FLOOR_Y + 10), Color("#b1a078"), 3)
    for i in range(90):
        var gx := float(i) * 26.0
        var gy := FLOOR_Y + 18.0 + float(i % 4) * 16.0
        draw_line(Vector2(gx, gy), Vector2(gx - 5, gy - 7), Color("#8f815f"), 2)
        draw_line(Vector2(gx + 4, gy + 3), Vector2(gx + 10, gy - 3), Color("#423d31"), 2)
    # Ground grass tufts.
    for i in range(150):
        var gx2 := float(i) * 15.0
        draw_line(Vector2(gx2, FLOOR_Y + 2), Vector2(gx2 - 4, FLOOR_Y - 7 - float(i % 3) * 2), Color("#425e3d"), 2)
        draw_line(Vector2(gx2 + 2, FLOOR_Y + 2), Vector2(gx2 + 7, FLOOR_Y - 5), Color("#779052"), 2)
    # Scattered stones and scrub break up the long flat ground without affecting collision.
    for i in range(54):
        var rock_x := 18.0 + float(i) * 41.0 + float((i * 17) % 13)
        var rock_y := FLOOR_Y - 2.0 - float((i * 11) % 5)
        var rock_w := 5.0 + float((i * 7) % 8)
        var rock_h := 2.5 + float((i * 5) % 4)
        draw_colored_polygon(PackedVector2Array([
            Vector2(rock_x - rock_w, rock_y), Vector2(rock_x - rock_w * 0.35, rock_y - rock_h),
            Vector2(rock_x + rock_w * 0.7, rock_y - rock_h * 0.75), Vector2(rock_x + rock_w, rock_y)
        ]), Color("#a29472", 0.9))
        draw_line(Vector2(rock_x - rock_w * 0.35, rock_y - rock_h), Vector2(rock_x + rock_w * 0.7, rock_y - rock_h * 0.75), Color("#c0b18a", 0.7), 1.0)
    for i in range(42):
        var scrub_x := 26.0 + float(i) * 53.0
        var scrub_h := 7.0 + float((i * 13) % 10)
        draw_line(Vector2(scrub_x, FLOOR_Y + 1.0), Vector2(scrub_x - 4.0, FLOOR_Y - scrub_h), Color("#536b40", 0.9), 2.0)
        draw_line(Vector2(scrub_x, FLOOR_Y + 1.0), Vector2(scrub_x + 5.0, FLOOR_Y - scrub_h * 0.72), Color("#80945a", 0.9), 2.0)
    # Map-specific battlefield props add visual cover language without changing collision.
    # Props are drawn as scenery only; player movement and projectile rules are untouched.
    if map_index == 0: # HANGAR — cargo crates and industrial drums.
        for i in range(6):
            var cx := 145.0 + float(i) * 365.0
            var crate_y := FLOOR_Y - (34.0 if i % 2 == 0 else 26.0)
            var crate_h := FLOOR_Y - crate_y
            draw_rect(Rect2(cx, crate_y, 48.0, crate_h), Color("#765d43"))
            draw_rect(Rect2(cx + 4.0, crate_y + 4.0, 40.0, crate_h - 8.0), Color("#967650"), false, 3.0)
            draw_line(Vector2(cx + 5.0, crate_y + 5.0), Vector2(cx + 43.0, FLOOR_Y - 5.0), Color("#4e4639"), 3.0)
            draw_line(Vector2(cx + 43.0, crate_y + 5.0), Vector2(cx + 5.0, FLOOR_Y - 5.0), Color("#4e4639"), 3.0)
            var drum_x := cx + 58.0
            draw_rect(Rect2(drum_x, FLOOR_Y - 30.0, 23.0, 30.0), Color("#52686a"))
            draw_line(Vector2(drum_x + 2.0, FLOOR_Y - 22.0), Vector2(drum_x + 21.0, FLOOR_Y - 22.0), Color("#a3aaa0"), 2.0)
            draw_line(Vector2(drum_x + 2.0, FLOOR_Y - 7.0), Vector2(drum_x + 21.0, FLOOR_Y - 7.0), Color("#34494c"), 2.0)
    elif map_index == 1: # OUTPOST — low sandbag emplacements and supply boxes.
        for i in range(7):
            var bx := 95.0 + float(i) * 315.0
            for row in range(2):
                for bag in range(3):
                    var bag_x := bx + float(bag) * 27.0 + (13.0 if row == 1 else 0.0)
                    var bag_y := FLOOR_Y - 13.0 - float(row) * 13.0
                    draw_rect(Rect2(bag_x, bag_y, 26.0, 13.0), Color("#8c8863"))
                    draw_line(Vector2(bag_x + 4.0, bag_y + 4.0), Vector2(bag_x + 21.0, bag_y + 4.0), Color("#b2a77a", 0.75), 2.0)
            draw_rect(Rect2(bx + 96.0, FLOOR_Y - 25.0, 34.0, 25.0), Color("#776345"))
            draw_rect(Rect2(bx + 100.0, FLOOR_Y - 21.0, 26.0, 17.0), Color("#9a8055"), false, 2.0)
    else: # RUINS — broken masonry blocks and fallen stone fragments.
        for i in range(9):
            var stone_x := 70.0 + float(i) * 255.0
            var stone_w := 34.0 + float((i * 13) % 24)
            var stone_h := 10.0 + float((i * 7) % 12)
            draw_colored_polygon(PackedVector2Array([
                Vector2(stone_x, FLOOR_Y), Vector2(stone_x + 5.0, FLOOR_Y - stone_h),
                Vector2(stone_x + stone_w - 4.0, FLOOR_Y - stone_h - 3.0),
                Vector2(stone_x + stone_w, FLOOR_Y - 2.0)
            ]), Color("#817b66"))
            draw_line(Vector2(stone_x + 7.0, FLOOR_Y - stone_h + 1.0), Vector2(stone_x + stone_w - 8.0, FLOOR_Y - stone_h - 1.0), Color("#b5a98b", 0.7), 2.0)

    # v2.4 environmental lighting: soft atmospheric bands and map-specific light shafts.
    # All lighting is decorative and drawn behind gameplay actors.
    draw_rect(Rect2(camera_x, 205.0, 1280.0, 115.0), Color("#d9dfc8", 0.055))
    draw_rect(Rect2(camera_x, 320.0, 1280.0, 92.0), Color("#34483e", 0.075))
    if map_index == 0: # Hangar — cool overhead light pools.
        for i in range(5):
            var lx := camera_x + 95.0 + float(i) * 285.0
            draw_colored_polygon(PackedVector2Array([
                Vector2(lx - 5.0, 372.0), Vector2(lx - 72.0, FLOOR_Y - 2.0),
                Vector2(lx + 72.0, FLOOR_Y - 2.0), Vector2(lx + 5.0, 372.0)
            ]), Color("#e8dfb6", 0.045))
            draw_circle(Vector2(lx, FLOOR_Y - 3.0), 48.0, Color("#e4d7a8", 0.035))
    elif map_index == 1: # Outpost — warm late-afternoon light near the horizon.
        draw_circle(Vector2(camera_x + 1035.0, 430.0), 155.0, Color("#e8b978", 0.055))
        for i in range(4):
            var lx := camera_x + 175.0 + float(i) * 545.0
            draw_line(Vector2(lx - 55.0, 455.0), Vector2(lx + 65.0, FLOOR_Y - 2.0), Color("#e2c38a", 0.11), 2.0)
    else: # Ruins — muted shafts of light through the broken archways.
        for i in range(4):
            var lx := camera_x + 210.0 + float(i) * 430.0
            draw_colored_polygon(PackedVector2Array([
                Vector2(lx - 12.0, 300.0), Vector2(lx - 62.0, FLOOR_Y - 2.0),
                Vector2(lx + 45.0, FLOOR_Y - 2.0), Vector2(lx + 12.0, 300.0)
            ]), Color("#d8c99c", 0.04))
    # Soft contact shadows under platforms add depth without changing collision.
    for pform in platforms:
        draw_rect(Rect2(pform.position.x + 3.0, pform.position.y + pform.size.y - 1.0, pform.size.x, 7.0), Color("#18231e", 0.22))
    # Platforms have grassy tops, layered soil and chipped stone faces.
    for pform in platforms:
        draw_rect(Rect2(pform.position.x, pform.position.y, pform.size.x, pform.size.y), Color("#655941"))
        draw_rect(Rect2(pform.position.x, pform.position.y, pform.size.x, 7), Color("#536f43"))
        draw_line(Vector2(pform.position.x, pform.position.y + 8),
            Vector2(pform.position.x + pform.size.x, pform.position.y + 8), Color("#b3a17a"), 2)
        for j in range(int(pform.size.x / 35.0)):
            var rx: float = pform.position.x + 12 + j * 35
            draw_colored_polygon(PackedVector2Array([
                Vector2(rx, pform.position.y + 13), Vector2(rx + 9, pform.position.y + 10),
                Vector2(rx + 17, pform.position.y + 19), Vector2(rx + 10, pform.position.y + 23)
            ]), Color("#a99b7a"))
            draw_line(Vector2(rx, pform.position.y + 13), Vector2(rx + 9, pform.position.y + 10), Color("#d0c19a"), 2)
    # Distant canopy silhouettes and hand-inked trunks add depth to the battlefield.
    for i in range(10):
        var tree_x := camera_x + 115.0 + i * 238.0
        var tree_y := 405.0 + float(i % 3) * 20.0
        draw_line(Vector2(tree_x, tree_y + 48), Vector2(tree_x + 5, tree_y - 28), Color("#4b5541"), 12)
        draw_line(Vector2(tree_x + 3, tree_y + 20), Vector2(tree_x - 28, tree_y - 8), Color("#4b5541"), 5)
        draw_line(Vector2(tree_x + 4, tree_y + 5), Vector2(tree_x + 32, tree_y - 22), Color("#4b5541"), 5)
        for leaf_i in range(7):
            var leaf_x := tree_x + float((leaf_i % 3) - 1) * 23.0
            var leaf_y := tree_y - 30.0 - float(leaf_i / 3) * 15.0
            draw_circle(Vector2(leaf_x, leaf_y), 19.0 + float(leaf_i % 2) * 4.0, Color("#536d4b"))
            draw_arc(Vector2(leaf_x - 2, leaf_y - 2), 15, 3.4, 5.3, 12, Color("#81945d", 0.75), 2)
    # Decorative foreground boulders.
    for i in range(24):
        var bx := camera_x + i * 105.0 + 28
        var by := 605.0 - float(i % 3) * 8.0
        draw_colored_polygon(PackedVector2Array([
            Vector2(bx - 12, by), Vector2(bx - 9, by - 10),
            Vector2(bx + 1, by - 16), Vector2(bx + 13, by - 8),
            Vector2(bx + 15, by), Vector2(bx - 12, by)
        ]), Color("#8d8772"))
        draw_line(Vector2(bx - 9, by - 10), Vector2(bx + 1, by - 16), Color("#c4b99b"), 2)
        draw_line(Vector2(bx + 1, by - 16), Vector2(bx + 8, by - 9), Color("#5c5a4d"), 2)
        draw_circle(Vector2(bx - 1, by - 4), 2, Color("#d0c4a5", 0.7))
    # Brief muzzle bloom, spark and tumbling brass casing effects.
    for fx in combat_fx:
        var fx_pos: Vector2 = fx.pos
        var life_ratio: float = clampf(float(fx.life) / maxf(0.001, float(fx.max_life)), 0.0, 1.0)
        var kind: String = str(fx.kind)
        if kind == "muzzle":
            var muzzle_weapon := int(fx.get("weapon", 1))
            var muzzle_dir: Vector2 = fx.get("direction", Vector2.RIGHT)
            var muzzle_color := Color("#ffd18a")
            if muzzle_weapon == 0:
                muzzle_color = Color("#fff0b0")
            elif muzzle_weapon == 2:
                muzzle_color = Color("#ffad55")
            elif muzzle_weapon == 3:
                muzzle_color = Color("#d9edff")
            var muzzle_length := 13.0
            var muzzle_width := 5.0
            if muzzle_weapon == 2:
                muzzle_length = 22.0
                muzzle_width = 10.0
            elif muzzle_weapon == 3:
                muzzle_length = 27.0
                muzzle_width = 4.0
            elif muzzle_weapon == 0:
                muzzle_length = 9.0
                muzzle_width = 4.0
            var muzzle_tip := fx_pos + muzzle_dir * muzzle_length * life_ratio
            draw_line(fx_pos, muzzle_tip, Color(muzzle_color.r, muzzle_color.g, muzzle_color.b, 0.9 * life_ratio), muzzle_width * life_ratio + 1.0)
            draw_circle(fx_pos, (8.0 if muzzle_weapon == 2 else 5.0) * life_ratio, Color("#fff2c5", 0.82 * life_ratio))
            if muzzle_weapon == 3:
                draw_line(fx_pos - muzzle_dir.rotated(PI/2) * 9.0 * life_ratio, fx_pos + muzzle_dir.rotated(PI/2) * 9.0 * life_ratio, Color("#e5f4ff", life_ratio), 2.0)
        elif kind == "spark":
            draw_line(fx_pos, fx_pos - Vector2(7, 2), Color("#ffd47b", life_ratio), 2.0)
        elif kind == "hit_flash":
            var tint: Color = fx.get("tint", Color("#e6b45d"))
            draw_circle(fx_pos, 15.0 * life_ratio, Color(tint.r, tint.g, tint.b, 0.32 * life_ratio))
            draw_arc(fx_pos, 13.0 * life_ratio, 0.0, TAU, 18, Color(1.0, 0.92, 0.72, life_ratio), 2.0)
        elif kind == "impact":
            var tint: Color = fx.get("tint", Color("#e6b45d"))
            draw_line(fx_pos, fx_pos - Vector2(5, 2), Color(tint.r, tint.g, tint.b, life_ratio), 2.0)
        elif kind == "blast_ring":
            var blast_radius := 18.0 + (1.0 - life_ratio) * 112.0
            draw_arc(fx_pos, blast_radius, 0.0, TAU, 40, Color("#ffd18a", 0.82 * life_ratio), 4.0 * life_ratio + 1.0)
            draw_arc(fx_pos, blast_radius * 0.72, 0.0, TAU, 36, Color("#e87943", 0.48 * life_ratio), 2.0)
        elif kind == "blast_core":
            draw_circle(fx_pos, 24.0 * life_ratio, Color("#fff0b0", 0.78 * life_ratio))
            draw_circle(fx_pos, 13.0 * life_ratio, Color("#f28a42", 0.9 * life_ratio))
        elif kind == "blast_spark":
            draw_line(fx_pos, fx_pos - Vector2(8, 3), Color("#ffca75", life_ratio), 3.0 * life_ratio + 1.0)
        elif kind == "grenade_trail":
            draw_circle(fx_pos, 2.8 * life_ratio, Color("#b8aa83", 0.34 * life_ratio))
        elif kind == "landing_dust":
            draw_circle(fx_pos, 3.5 + (1.0 - life_ratio) * 4.0, Color("#c2b69a", 0.42 * life_ratio))
        elif kind == "jet_exhaust":
            draw_circle(fx_pos, 3.0 * life_ratio + 1.0, Color("#ffb45e", 0.72 * life_ratio))
            draw_circle(fx_pos + Vector2(0, 2), 1.5 * life_ratio, Color("#fff0a5", 0.85 * life_ratio))
        elif kind == "reload_flash":
            draw_arc(fx_pos, 10.0 + (1.0 - life_ratio) * 15.0, 0.0, TAU, 24, Color("#d7d8b2", 0.65 * life_ratio), 2.0)
            draw_circle(fx_pos + Vector2(0, 8), 2.5 * life_ratio, Color("#f4d58c", 0.75 * life_ratio))
        elif kind == "casing":
            draw_set_transform(fx_pos, animation_clock * 22.0)
            draw_rect(Rect2(-2, -4, 4, 8), Color("#c69a4c", life_ratio))
            draw_rect(Rect2(-1, -3, 2, 5), Color("#f0d18a", life_ratio))
            draw_set_transform(Vector2(-camera_x, 0))
    for bot in bots:
        if bot.hp > 0.0:
            _draw_character(bot.pos, bot.facing, Color("#7c875b"), false, Color("#b6a66d"))
            draw_rect(Rect2(bot.pos.x-26,bot.pos.y-72,52,7),Color("#242a25"))
            draw_rect(Rect2(bot.pos.x-25,bot.pos.y-71,50*bot.hp/100.0,5),Color("#8fc46b"))
    _draw_character(player.pos, player.facing, HEROES[selected_hero].color, true, Color("#4d9fff") if local_team == 0 else Color("#f05b55"))
    if player_hurt_timer > 0.0:
        var hurt_alpha: float = player_hurt_timer / 0.24
        draw_arc(player.pos + Vector2(0, -28), 27.0 + (1.0 - hurt_alpha) * 7.0, -2.65, -0.48, 18, Color(1.0, 0.34, 0.24, 0.72 * hurt_alpha), 3.0)
    for peer_id in remote_players.keys():
        var remote: Dictionary = remote_players[peer_id]
        var hero_index: int = int(remote.hero)
        _draw_character(remote.pos, int(remote.facing), HEROES[hero_index].color, false, Color("#4d9fff") if int(network_teams.get(peer_id, 0)) == 0 else Color("#f05b55"))
        var lobby_entry: Dictionary = lobby_players.get(peer_id, {})
        var display_name := str(lobby_entry.get("name", "P%d" % int(peer_id)))
        draw_string(ThemeDB.fallback_font, remote.pos+Vector2(-38,-82), display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#f7f1d8"))
    for b in bullets:
        draw_line(b.pos-Vector2(9,0), b.pos+Vector2(7,0), Color("#ffdf80"), 3)
        draw_circle(b.pos, 3, Color("#fff3c2"))
    for grenade in grenades:
        var fuse_ratio: float = clampf(float(grenade.fuse) / 1.35, 0.0, 1.0)
        var fuse_pulse: float = 0.5 + 0.5 * sin(animation_clock * (8.0 + (1.0 - fuse_ratio) * 20.0))
        draw_circle(grenade.pos + Vector2(0, 2), 12, Color(0.05, 0.07, 0.05, 0.24))
        draw_circle(grenade.pos, 10, Color("#39483a"))
        draw_arc(grenade.pos, 10, 0, TAU, 24, Color("#17221d"), 2)
        draw_line(grenade.pos+Vector2(-5,-5), grenade.pos+Vector2(5,5), Color("#718064"), 2)
        draw_circle(grenade.pos+Vector2(3,-5), 2.0 + fuse_pulse * 1.8, Color(1.0, 0.34 + fuse_pulse * 0.42, 0.12, 0.55 + fuse_pulse * 0.45))
        if fuse_ratio < 0.42:
            draw_arc(grenade.pos, 15.0 + fuse_pulse * 2.0, 0, TAU, 20, Color(1.0, 0.48, 0.18, 0.25 + fuse_pulse * 0.5), 1.5)
    for pickup in pickups:
        if pickup.active:
            var box_color := Color("#d0ad4e") if pickup.weapon == 2 else Color("#6d9ca0")
            draw_rect(Rect2(pickup.pos.x-19,pickup.pos.y-14,38,28),Color("#252820"))
            draw_rect(Rect2(pickup.pos.x-15,pickup.pos.y-10,30,20),box_color)
            draw_line(Vector2(pickup.pos.x-14,pickup.pos.y-8),Vector2(pickup.pos.x+12,pickup.pos.y-8),Color("#f0d99b"),2)
            draw_string(ThemeDB.fallback_font,pickup.pos+Vector2(-4,5),str(pickup.weapon+1),HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#20251f"))
    # HUD panel: dark military glass with crisp status bars.
    draw_rect(Rect2(camera_x+16,16,258,78),Color("#18232b",0.9))
    draw_rect(Rect2(camera_x+16,16,258,4),Color("#8ca4a2"))
    draw_string(ThemeDB.fallback_font,Vector2(camera_x+30,44),"MINE MILITIA",HORIZONTAL_ALIGNMENT_LEFT,-1,21,Color("#f1ead7"))
    draw_string(ThemeDB.fallback_font,Vector2(camera_x+30,70),status_text,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#b8c7c2"))
    if match_mode == 1 and match_active:
        draw_string(ThemeDB.fallback_font,Vector2(camera_x+32,116),"BLUE %d   /   RED %d" % [network_team_scores[0],network_team_scores[1]],HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#d6e6d7"))
    draw_rect(Rect2(camera_x+300,20,182,16),Color("#20272a"))
    draw_rect(Rect2(camera_x+302,22,178*player.hp/100.0,12),Color("#80b95d"))
    draw_rect(Rect2(camera_x+300,44,152,11),Color("#20272a"))
    draw_rect(Rect2(camera_x+302,46,148*player.jet_fuel/100.0,7),Color("#70b8cf"))
    draw_string(ThemeDB.fallback_font,Vector2(camera_x+300,76),"HP %d     JET %d" % [int(player.hp),int(player.jet_fuel)],HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#f2ead7"))
    # Virtual sticks are drawn beneath the native touch buttons.
    if move_stick_active:
        draw_circle(Vector2(camera_x+move_origin.x,move_origin.y),43,Color(0.78,0.88,0.88,0.18))
        draw_arc(Vector2(camera_x+move_origin.x,move_origin.y),43,0,TAU,48,Color(0.9,0.95,0.9,0.55),3)
        draw_circle(Vector2(camera_x+move_origin.x+move_vector.x*34,move_origin.y+move_vector.y*34),18,Color(0.82,0.91,0.9,0.55))
    else:
        draw_circle(Vector2(camera_x+135,650),43,Color(0.78,0.88,0.88,0.14))
        draw_arc(Vector2(camera_x+135,650),43,0,TAU,48,Color(0.9,0.95,0.9,0.42),3)
        draw_circle(Vector2(camera_x+135,650),17,Color(0.82,0.91,0.9,0.3))
    if aim_stick_active:
        draw_circle(Vector2(camera_x+aim_origin.x,aim_origin.y),43,Color(0.9,0.78,0.57,0.16))
        draw_arc(Vector2(camera_x+aim_origin.x,aim_origin.y),43,0,TAU,48,Color(1,0.91,0.76,0.5),3)
        draw_circle(Vector2(camera_x+aim_origin.x+aim_vector.x*34,aim_origin.y+aim_vector.y*34),18,Color(1,0.87,0.68,0.55))
    else:
        draw_circle(Vector2(camera_x+750,650),43,Color(0.9,0.78,0.57,0.13))
        draw_arc(Vector2(camera_x+750,650),43,0,TAU,48,Color(1,0.91,0.76,0.4),3)
        draw_circle(Vector2(camera_x+750,650),17,Color(1,0.87,0.68,0.28))
    if player.hp <= 0.0 and respawn_timer > 0.0:
        draw_string(ThemeDB.fallback_font,Vector2(camera_x+490,300),"RESPAWNING IN %.1f" % respawn_timer,HORIZONTAL_ALIGNMENT_LEFT,-1,28,Color("#ffb36d"))
    if match_over:
        draw_rect(Rect2(camera_x+330,250,620,190),Color("#10191e",0.94))
        draw_rect(Rect2(camera_x+330,250,620,5),Color("#a7b9a2"))
        draw_string(ThemeDB.fallback_font,Vector2(camera_x+500,300),"MATCH OVER",HORIZONTAL_ALIGNMENT_LEFT,-1,38,Color("#f5eedc"))
        draw_string(ThemeDB.fallback_font,Vector2(camera_x+480,350),"KILLS %d     DEATHS %d" % [player_kills,player_deaths],HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color("#c9d9d1"))
        if match_mode == 1:
            draw_string(ThemeDB.fallback_font,Vector2(camera_x+480,380),"BLUE %d   -   RED %d" % [network_team_scores[0],network_team_scores[1]],HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color("#b5d9c4"))
        draw_string(ThemeDB.fallback_font,Vector2(camera_x+480,410),"PRESS MENU TO RETURN",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("#e8c77d"))
    if paused:
        draw_rect(Rect2(camera_x+400,270,480,140),Color("#10191e",0.92))
        draw_string(ThemeDB.fallback_font,Vector2(camera_x+570,350),"PAUSED",HORIZONTAL_ALIGNMENT_LEFT,-1,40,Color("#f5eedc"))
    draw_set_transform(Vector2.ZERO)


func _draw_character(pos: Vector2, facing: int, tint: Color, is_player: bool, team_accent: Color = Color("#b6a66d")) -> void:
    var p := pos
    if is_player and player_hurt_timer > 0.0:
        p.x += sin(animation_clock * 72.0) * 2.2 * (player_hurt_timer / 0.24)
        tint = tint.lerp(Color("#d85d4f"), 0.48 * (player_hurt_timer / 0.24))
    var ink := Color("#202522")
    var cloth := tint.lerp(Color("#59644b"), 0.38)
    var shade := cloth.darkened(0.32)
    var skin := Color("#c99a70")
    var moving := is_player and absf(player.vel.x) > 20.0
    var stride_phase := animation_clock * 13.0 + (p.x * 0.013 if not is_player else 0.0)
    var stride := sin(stride_phase) * 6.0 if moving or not is_player else 0.0
    var bob := absf(sin(stride_phase * 2.0)) * 2.0 if moving else sin(animation_clock * 2.2 + p.x * 0.01) * 1.0
    var recoil := weapon_recoil * 22.0 if is_player else 0.0
    var reload_phase := 0.0
    if is_player and reload_remaining > 0.0:
        var reload_duration := float(WEAPONS[selected_weapon].reload)
        reload_phase = clampf(1.0 - reload_remaining / maxf(0.01, reload_duration), 0.0, 1.0)
    p.y += bob
    var jet_active: bool = is_player and jet_held and player.jet_fuel > 0.0
    # Ground shadow anchors the character to the terrain and improves depth.
    var shadow_points := PackedVector2Array()
    for shadow_i in range(20):
        var shadow_angle := TAU * float(shadow_i) / 20.0
        shadow_points.append(p + Vector2(cos(shadow_angle) * 19.0, 27.0 + sin(shadow_angle) * 4.0))
    draw_colored_polygon(shadow_points, Color(0.08, 0.10, 0.09, 0.28))
    # Backpack and metal jetpack.
    draw_rect(Rect2(p.x - facing * 18 - 7, p.y - 42, 14, 31), ink)
    draw_rect(Rect2(p.x - facing * 18 - 5, p.y - 40, 10, 26), Color("#68736a"))
    draw_line(Vector2(p.x - facing * 18 - 3,p.y - 35),Vector2(p.x - facing * 18 - 3,p.y - 20),Color("#aeb4a1"),2)
    if jet_active:
        var flame_x := p.x - facing * 18
        draw_colored_polygon(PackedVector2Array([
            Vector2(flame_x-5,p.y-10),Vector2(flame_x+5,p.y-10),
            Vector2(flame_x,p.y+13+absf(sin(animation_clock*24.0))*7.0)
        ]),Color("#f49b42"))
        draw_colored_polygon(PackedVector2Array([
            Vector2(flame_x-2,p.y-8),Vector2(flame_x+2,p.y-8),
            Vector2(flame_x,p.y+7+absf(sin(animation_clock*24.0+0.8))*5.0)
        ]),Color("#fff0a0"))
    # Legs, boots and knee pads.
    draw_line(Vector2(p.x-8,p.y+3),Vector2(p.x-12+stride,p.y+23),ink,10)
    draw_line(Vector2(p.x+7,p.y+3),Vector2(p.x+11-stride,p.y+23),ink,10)
    draw_line(Vector2(p.x-8,p.y+4),Vector2(p.x-12+stride,p.y+20),cloth,6)
    draw_line(Vector2(p.x+7,p.y+4),Vector2(p.x+11-stride,p.y+20),shade,6)
    draw_rect(Rect2(p.x-20+stride,p.y+18,14,8),ink)
    draw_rect(Rect2(p.x+5-stride,p.y+18,15,8),ink)
    draw_line(Vector2(p.x-17+stride,p.y+20),Vector2(p.x-8+stride,p.y+20),Color("#8e927d"),2)
    draw_line(Vector2(p.x+8-stride,p.y+20),Vector2(p.x+17-stride,p.y+20),Color("#8e927d"),2)
    # Torso silhouette, vest and equipment pouches.
    draw_colored_polygon(PackedVector2Array([
        Vector2(p.x-13,p.y-39),Vector2(p.x+11,p.y-39),
        Vector2(p.x+17,p.y-8),Vector2(p.x+11,p.y+5),
        Vector2(p.x-12,p.y+5),Vector2(p.x-18,p.y-8)
    ]),ink)
    draw_colored_polygon(PackedVector2Array([
        Vector2(p.x-10,p.y-36),Vector2(p.x+9,p.y-36),
        Vector2(p.x+13,p.y-10),Vector2(p.x+8,p.y+1),
        Vector2(p.x-9,p.y+1),Vector2(p.x-14,p.y-10)
    ]),cloth)
    draw_line(Vector2(p.x-9,p.y-30),Vector2(p.x+9,p.y-30),Color("#d0c39b",0.65),2)
    draw_rect(Rect2(p.x-12,p.y-16,9,11),shade)
    draw_rect(Rect2(p.x+3,p.y-16,9,11),shade)
    draw_rect(Rect2(p.x-10,p.y-14,5,7),Color("#a9a17a"))
    draw_rect(Rect2(p.x+5,p.y-14,5,7),Color("#a9a17a"))
    # Arms bent toward the weapon.
    draw_line(Vector2(p.x-13,p.y-30),Vector2(p.x-20,p.y-14),ink,9)
    draw_line(Vector2(p.x+12,p.y-30),Vector2(p.x+19,p.y-20),ink,9)
    draw_line(Vector2(p.x-13,p.y-29),Vector2(p.x-19,p.y-15),cloth,5)
    draw_line(Vector2(p.x+12,p.y-29),Vector2(p.x+18,p.y-20),cloth,5)
    draw_circle(Vector2(p.x-19,p.y-14),4,skin)
    draw_circle(Vector2(p.x+19,p.y-19),4,skin)
    # Neck and expressive face.
    draw_rect(Rect2(p.x-5,p.y-47,10,10),skin)
    draw_circle(p+Vector2(0,-53),14,ink)
    draw_circle(p+Vector2(0,-53),11,skin)
    draw_rect(Rect2(p.x-10,p.y-55,20,5),Color("#302e27"))
    draw_circle(p+Vector2(facing*5,-55),1.8,ink)
    draw_line(Vector2(p.x+facing*2,p.y-48),Vector2(p.x+facing*8,p.y-47),Color("#704b3d"),1.5)
    # Helmet with brim, rim highlight and ear protection.
    draw_colored_polygon(PackedVector2Array([
        Vector2(p.x-15,p.y-57),Vector2(p.x-12,p.y-68),
        Vector2(p.x-5,p.y-73),Vector2(p.x+7,p.y-72),
        Vector2(p.x+14,p.y-65),Vector2(p.x+16,p.y-57),
        Vector2(p.x+10,p.y-60),Vector2(p.x-10,p.y-60)
    ]),ink)
    draw_colored_polygon(PackedVector2Array([
        Vector2(p.x-12,p.y-59),Vector2(p.x-9,p.y-66),
        Vector2(p.x-4,p.y-70),Vector2(p.x+6,p.y-69),
        Vector2(p.x+11,p.y-63),Vector2(p.x+12,p.y-59)
    ]),cloth.darkened(0.12))
    draw_line(Vector2(p.x-8,p.y-66),Vector2(p.x+5,p.y-68),Color("#c4c39b",0.7),2)
    draw_line(Vector2(p.x-15,p.y-57),Vector2(p.x+16,p.y-57),Color("#1b211e"),3)
    draw_rect(Rect2(p.x - 4, p.y - 70, 8, 3), team_accent)
    draw_circle(p+Vector2(-13,-55),3,shade)
    # Rifle silhouette and highlights.
    var gun_start := p.x + (7.0 if facing > 0 else -39.0)
    var visual_weapon := selected_weapon if is_player else 1
    var barrel_length := 36.0
    var barrel_weight := 8.0
    if visual_weapon == 0:
        barrel_length = 27.0
        barrel_weight = 7.0
    elif visual_weapon == 2:
        barrel_length = 31.0
        barrel_weight = 11.0
    elif visual_weapon == 3:
        barrel_length = 49.0
        barrel_weight = 6.0
    var reload_lift := sin(reload_phase * PI) * 5.0
    draw_line(Vector2(gun_start-recoil*facing*0.25,p.y-25+reload_lift),Vector2(gun_start+facing*barrel_length-recoil*facing,p.y-25+reload_lift),ink,barrel_weight)
    draw_line(Vector2(gun_start+2-recoil*facing*0.25,p.y-26+reload_lift),Vector2(gun_start+facing*(barrel_length-5)-recoil*facing,p.y-26+reload_lift),Color("#87908a"),3)
    draw_line(Vector2(gun_start+facing*(barrel_length-11),p.y-27),Vector2(gun_start+facing*(barrel_length+7),p.y-27),ink,3)
    draw_line(Vector2(gun_start+facing*10,p.y-22),Vector2(gun_start+facing*13,p.y-14),ink,5)
    draw_line(Vector2(gun_start+facing*3,p.y-28),Vector2(gun_start+facing*3,p.y-31),Color("#c4c6ad"),2)
    # Fine equipment pass: shoulder plates, webbing, straps, knee pads and boot soles.
    draw_line(Vector2(p.x - 11, p.y - 34), Vector2(p.x + 9, p.y - 7), Color("#262d28"), 3)
    draw_line(Vector2(p.x - 8, p.y - 35), Vector2(p.x + 12, p.y - 9), Color("#c2b58a", 0.8), 1.5)
    draw_rect(Rect2(p.x - 16, p.y - 33, 8, 8), Color("#39443a"))
    draw_rect(Rect2(p.x + 8, p.y - 33, 8, 8), Color("#39443a"))
    draw_line(Vector2(p.x - 15, p.y - 30), Vector2(p.x - 8, p.y - 30), Color("#b7a77b"), 2)
    draw_line(Vector2(p.x + 8, p.y - 30), Vector2(p.x + 15, p.y - 30), Color("#b7a77b"), 2)
    # Team identity: high-contrast shoulder tabs and a compact chest insignia.
    draw_rect(Rect2(p.x - 17, p.y - 34, 7, 5), team_accent)
    draw_rect(Rect2(p.x + 10, p.y - 34, 7, 5), team_accent)
    draw_rect(Rect2(p.x - 3, p.y - 27, 7, 5), team_accent.darkened(0.12))
    draw_line(Vector2(p.x - 2, p.y - 26), Vector2(p.x + 3, p.y - 26), Color("#f0ead5", 0.9), 1)
    # Reinforced shoulder caps and segmented chest armor improve the silhouette.
    draw_colored_polygon(PackedVector2Array([
        Vector2(p.x - 18, p.y - 34), Vector2(p.x - 12, p.y - 39),
        Vector2(p.x - 7, p.y - 35), Vector2(p.x - 9, p.y - 28),
        Vector2(p.x - 16, p.y - 27)
    ]), Color("#414b40"))
    draw_colored_polygon(PackedVector2Array([
        Vector2(p.x + 18, p.y - 34), Vector2(p.x + 12, p.y - 39),
        Vector2(p.x + 7, p.y - 35), Vector2(p.x + 9, p.y - 28),
        Vector2(p.x + 16, p.y - 27)
    ]), Color("#414b40"))
    draw_line(Vector2(p.x - 7, p.y - 8), Vector2(p.x + 7, p.y - 8), Color("#b7b39a", 0.72), 1.5)
    draw_rect(Rect2(p.x - 13 + stride, p.y + 5, 9, 8), Color("#343b32"))
    draw_rect(Rect2(p.x + 4 - stride, p.y + 5, 9, 8), Color("#343b32"))
    draw_line(Vector2(p.x - 17 + stride, p.y + 25), Vector2(p.x - 5 + stride, p.y + 25), Color("#a49b7e"), 2)
    draw_line(Vector2(p.x + 7 - stride, p.y + 25), Vector2(p.x + 19 - stride, p.y + 25), Color("#a49b7e"), 2)
    # Helmet-mounted goggles and headset give the soldier a readable silhouette.
    draw_arc(p + Vector2(0, -55), 9, 3.25, 6.1, 18, Color("#c7c8b1"), 1.5)
    draw_rect(Rect2(p.x - 10, p.y - 57, 8, 4), Color("#596c68"))
    draw_rect(Rect2(p.x + 2, p.y - 57, 8, 4), Color("#596c68"))
    draw_line(Vector2(p.x - 2, p.y - 55), Vector2(p.x + 2, p.y - 55), ink, 2)
    draw_circle(p + Vector2(-14, -50), 3, Color("#879184"))
    # Rifle receiver, stock, magazine and sight details.
    draw_rect(Rect2(gun_start + facing * 7 - recoil * facing, p.y - 30 + reload_lift, 18, 9), Color("#303a35"))
    # During reload the magazine drops, then slides back into the receiver.
    if is_player and reload_remaining > 0.0:
        var mag_drop := sin(reload_phase * PI) * 10.0
        draw_rect(Rect2(gun_start + facing * 11, p.y - 20 + mag_drop, 6, 11), Color("#202a25"))
        draw_line(Vector2(gun_start + facing * 12, p.y - 18 + mag_drop), Vector2(gun_start + facing * 16, p.y - 18 + mag_drop), Color("#9da58f"), 1.5)
    draw_rect(Rect2(gun_start + facing * 10, p.y - 29, 10, 3), Color("#9ba394"))
    draw_line(Vector2(gun_start + facing * 16, p.y - 21), Vector2(gun_start + facing * 13, p.y - 12), ink, 5)
    draw_line(Vector2(gun_start + facing * 35, p.y - 25), Vector2(gun_start + facing * 43, p.y - 25), Color("#b5b9a8"), 2)
    draw_rect(Rect2(gun_start + facing * 2, p.y - 34, 5, 3), ink)
    if is_player and player.shield > 0.0:
        draw_arc(p+Vector2(0,-25),52,0,TAU,48,Color(0.3,0.85,1,0.72),3)
