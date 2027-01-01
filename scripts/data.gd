extends RefCounted
## Static game data: weapons, heroes, difficulty levels and maps.

enum { PISTOL, ASSAULT, SHOTGUN, SNIPER, ROCKET, AWM, FLAMER, LASER, ARC, MINIGUN, SPAS, UZI, MP5, DEAGLE, AK47, P90, MP40, M1887 }
enum { DEATHMATCH, TEAM, SURVIVAL, ROYALE, CTF }
enum { VIPER, TITAN, PHANTOM, MEDIC, WU, ORI, LUKE, INVI, GON, AVA, RISH, SG, GABA }
enum { FRAG, SMOKE, HOLE, SENSOR, WEB, SPIDER, ICE }

const NADE_NAMES := ["FRAG", "SMOKE", "BLACK HOLE", "SENSOR", "WEB BOMB", "SPIDER", "ICE WALL"]
const NADE_SHORT := ["NADE", "SMOKE", "HOLE", "SENSOR", "WEB", "SPIDER", "ICE"]
# Special crates roll one of these, by weight. Smoke is common; web is very rare.
const SPECIAL_WEIGHTS := {"smoke": 38, "sensor": 22, "hole": 14, "ice": 14, "spider": 8, "web": 4}
const SENSOR_RADIUS := 105.0
const SENSOR_DAMAGE := 85.0
const SENSOR_LIFE := 45.0
const WEB_TIME := 5.0
const WEB_RADIUS := 95.0
const SPIDER_TIME := 5.0
const SPIDER_DAMAGE := 5.0
const SPIDER_RADIUS := 40.0
const SPIDER_LIFE := 45.0
const WALL_HP := 30.0
const WALL_LIFE := 40.0
const GRASS_REGROW := 15.0
const FLAME_RANGE := 310.0 # +15%
const LASER_RANGE := 900.0
const GRASS_TIME := 6.0
const FLAME_TIME := 5.0
const FLAME_DRAIN := 3.0
const FLAME_RADIUS := 170.0
const RING_TIME := 6.0
const RING_HEAL := 5.0
const RING_RADIUS := 190.0
const VANISH_TIME := 2.5
const SHOCK_TIME := 5.0
const SHOCK_DAMAGE := 1.0
const SMOKE_TIME := 13.0
const SMOKE_DAMAGE := 15.0
const SMOKE_RADIUS := 130.0
const HOLE_TIME := 3.0
const HOLE_RADIUS := 330.0
const SPECIAL_RESPAWN := 20.0
const PUNCH_DAMAGE := 25.0
const PUNCH_RANGE := 64.0
const PUNCH_DELAY := 0.55
const PUNCH_TIME := 0.22
const REVEAL_TIME := 1.0 # how long attacking gives away your hiding place
# Highest scope step for each weapon (pistol, assault, shotgun, sniper, rocket).
const SCOPE_MAX := [3, 4, 4, 7, 6, 7, 4, 5, 3, 3, 3, 2, 3, 3, 4, 3, 3, 3]

# Vault: lobby music and parachutes the player can pick from.
const LOBBY_TRACKS := [
	{"key": "menu", "name": "CLASSIC LOBBY", "desc": "The original MINE MILITIA lobby theme"},
	{"key": "squad", "name": "SQUAD READY", "desc": "Upbeat squad-up theme"},
]
const CHUTES := [
	{"name": "CLASSIC CHUTE", "desc": "Canopy in your hero colour", "price": 0},
	{"name": "STANDARD CHUTE", "desc": "Normal red and white stripes", "price": 0},
	{"name": "WINTERLAND CHUTE", "desc": "Icy canopy with a snowfall aura", "price": 0},
	{"name": "NEON PULSE CHUTE", "desc": "Cyan and magenta stripes that glow", "price": 100},
	{"name": "FLAME CHUTE", "desc": "Red and orange canopy shedding embers", "price": 250},
	{"name": "GALAXY CHUTE", "desc": "Deep space canopy with twinkling stars", "price": 500},
	{"name": "GOLDEN KING CHUTE", "desc": "Shiny gold canopy with sparkles", "price": 900},
	{"name": "DRAGON JADE CHUTE", "desc": "Jade and gold, trailing green mist", "price": 1500},
]

# Weapon skins (rewards). rate: fire rate multiplier, damage: damage multiplier, reload: reload time multiplier.
const SKINS := [
	{"id": "winter_pistol", "weapon": 0, "name": "WINTERLAND PISTOL", "desc": "Frozen pistol from the Winter Land event", "rate": 1.2, "damage": 1.05, "reload": 0.95, "price": 0},
	{"id": "winter_ak", "weapon": 14, "name": "WINTERLAND AK-47", "desc": "Glowing frozen AK-47 with a snowfall aura", "rate": 1.2, "damage": 1.1, "reload": 1.0, "price": 1000},
	{"id": "flame_mp5", "weapon": 12, "name": "INFERNO MP5", "desc": "LEGENDARY. An MP5 wrapped in roaring yellow flame", "rate": 1.2, "damage": 1.1, "reload": 0.95, "price": 0},
	{"id": "gold_ak", "weapon": 14, "v": 1, "name": "GOLDEN AK-47", "desc": "A yellow AK-47 from the gun crate: +10% damage", "rate": 1.0, "damage": 1.1, "reload": 1.0, "price": 0},
	{"id": "jungle_p90", "weapon": 15, "v": 2, "name": "JUNGLE P90", "desc": "A green and black P90 from the gun crate: +10% fire rate", "rate": 1.1, "damage": 1.0, "reload": 1.0, "price": 0},
	{"id": "ice_awm", "weapon": 5, "name": "ICE AWM", "desc": "A frozen AWM with a snowfall aura: +25% fire rate, +5% damage, -5% move speed, -5% reload speed", "rate": 1.25, "damage": 1.05, "reload": 1.05, "move": 0.95, "price": 0},
	{"id": "neon_deagle", "weapon": 13, "v": 3, "name": "NEON DESERT EAGLE", "desc": "A fluorescent green Desert Eagle with a glow: +10% damage, +10% fire rate, -2% reload time", "rate": 1.1, "damage": 1.1, "reload": 0.98, "price": 0},
	{"id": "crimson_frost", "weapon": 1, "v": 4, "name": "CRIMSON FROST ASSAULT", "desc": "A red and blue Assault rifle with a winged star: +10% damage. Daily login reward, day 5.", "rate": 1.0, "damage": 1.1, "reload": 1.0, "price": 0},
	{"id": "wu_box", "weapon": -2, "name": "WU: CARDBOARD BOX", "desc": "Wu's power turns him into a cardboard box instead of a bush", "rate": 1.0, "damage": 1.0, "reload": 1.0, "price": 5000},
	{"id": "wu_iceball", "weapon": -2, "name": "WU: ICE BALL", "desc": "Wu's power turns him into a glowing ice ball instead of a bush", "rate": 1.0, "damage": 1.0, "reload": 1.0, "price": 500},
	{"id": "flame_wall", "weapon": -1, "name": "FLAMING ICE WALL", "desc": "Your ice wall burns with blue-white fire", "rate": 1.0, "damage": 1.0, "reload": 1.0, "price": 10000},
]

## The 5-day login gifts. Each: label plus coins / gold_v / diamond_v / bundle / skin.
const DAILY := [
	{"label": "5 COINS", "coins": 5},
	{"label": "GREEN HAT BUNDLE", "bundle": "green_hat"},
	{"label": "25 COINS + 5 DIAMOND VOUCHERS", "coins": 25, "diamond_v": 5},
	{"label": "50 COINS + 10 GOLD + 10 DIAMOND VOUCHERS", "coins": 50, "gold_v": 10, "diamond_v": 10},
	{"label": "CRIMSON FROST ASSAULT SKIN", "skin": "crimson_frost"},
]

# Coins
const COINS_GAME := 5 # every finished match
const COINS_BR_WIN := 15 # winning a battle royale
const CRATE_PRICE := 50
const GUN_CRATE_PRICE := 25
const LEGEND_CHANCE := 0.05
# Gun crates: each has one rare skin. Everything else is 5, 10 or 15 coins.
const GUN_CRATES := [
	{"id": "mp5", "name": "INFERNO MP5 CRATE", "skin": "flame_mp5", "chance": 0.05, "rare": "LEGENDARY", "weapon": 12},
	{"id": "ak", "name": "GOLDEN AK-47 CRATE", "skin": "gold_ak", "chance": 0.20, "rare": "RARE", "weapon": 14},
	{"id": "p90", "name": "JUNGLE P90 CRATE", "skin": "jungle_p90", "chance": 0.20, "rare": "RARE", "weapon": 15},
	{"id": "awm", "name": "ICE AWM CRATE", "skin": "ice_awm", "chance": 0.10, "rare": "RARE", "weapon": 5, "prizes": [5, 15, 20]},
]
const CRATE_PRIZES := [5, 10, 15] # coin prizes of a gun crate that does not list its own
const MULTI_OPEN := 10 # the 10x option

# ---------------------------------------------------------------- Lucky Royale
const LUCKY_RARE_CHANCE := 0.04 # the chance of the top prize on every spin
const LUCKY_PITY := 50 # ...and it is guaranteed by the 50th spin without one
const BUNDLES := {
	"arctic_blue": {"code": 1, "name": "ARCTIC BLUE BUNDLE", "desc": "Beanie, ninja mask, jacket, shorts and boots with a blue flame. Wear it over any character.", "accent": Color("#4be3ff")},
	"green_hat": {"code": 2, "name": "GREEN HAT BUNDLE", "desc": "A green hat with a gold band, a green jacket and green boots. Daily login reward, day 2.", "accent": Color("#5fe07a")},
}
## Each prize: kind coins/gold/skin/bundle. weight is out of the 96 left after the 4% top prize.
const LUCKY := {
	"gold": {"name": "GOLD ROYALE", "voucher": "GOLD ROYALE VOUCHER", "top": {"kind": "skin", "id": "neon_deagle"}, "dup_coins": 300, "prizes": [
		{"kind": "coins", "amount": 25, "weight": 45}, {"kind": "coins", "amount": 50, "weight": 30},
		{"kind": "coins", "amount": 100, "weight": 16}, {"kind": "coins", "amount": 250, "weight": 5}]},
	"diamond": {"name": "DIAMOND ROYALE", "voucher": "DIAMOND ROYALE VOUCHER", "top": {"kind": "bundle", "id": "arctic_blue"}, "dup_coins": 1000, "prizes": [
		{"kind": "coins", "amount": 100, "weight": 40}, {"kind": "coins", "amount": 200, "weight": 30},
		{"kind": "coins", "amount": 500, "weight": 15}, {"kind": "gold", "amount": 3, "weight": 11}]},
}
## Missions: each pays one gold voucher and can be done again (progress counts from the last claim).
const MISSIONS := [
	{"id": "play3", "name": "PLAY 3 MATCHES", "stat": "matches", "need": 3},
	{"id": "kill15", "name": "GET 15 KILLS", "stat": "kills", "need": 15},
	{"id": "br2", "name": "PLAY 2 BATTLE ROYALE MATCHES", "stat": "br_played", "need": 2},
	{"id": "brwin", "name": "WIN A BATTLE ROYALE", "stat": "br_wins", "need": 1},
]
# GABA, the freezing cat (a hero you buy in the store). One row per level.
const GABA_PRICE := 1000
const GABA_UPGRADES := [0, 350, 700, 1500] # coins to reach level 1 (free once bought), 2, 3, 4
const GABA_LEVELS := [
	{"meters": 25.0, "time": 4.0, "cooldown": 55.0},
	{"meters": 30.0, "time": 4.0, "cooldown": 47.0},
	{"meters": 35.0, "time": 4.25, "cooldown": 45.0},
	{"meters": 43.0, "time": 5.0, "cooldown": 40.0},
]
const METER := 50.0 # pixels in one metre (SG's 20 m is 1000 px)
const DANCE_PRICE := 500
const CRATE_LIMIT := 3 # per calendar month

# Ranks, lowest to highest. The groups are shown on the profile.
const RANKS := [
	{"name": "SOLDIER", "group": "LOW RANK", "color": Color("#9aa3ad")},
	{"name": "LIEUTENANT", "group": "MID RANK", "color": Color("#7fc47f")},
	{"name": "CAPTAIN", "group": "MID RANK", "color": Color("#6fd0c0")},
	{"name": "MAJOR", "group": "MID RANK", "color": Color("#5fb4e8")},
	{"name": "LT. COLONEL", "group": "SUPERIOR OFFICER", "color": Color("#8a9cf0")},
	{"name": "COLONEL", "group": "SUPERIOR OFFICER", "color": Color("#b07cf0")},
	{"name": "BRIGADIER", "group": "SUPERIOR OFFICER", "color": Color("#e079d8")},
	{"name": "MAJOR GENERAL", "group": "HIGH RANK", "color": Color("#ffb347")},
	{"name": "LT. GENERAL", "group": "HIGH RANK", "color": Color("#ff8a3c")},
	{"name": "GENERAL", "group": "HIGH RANK", "color": Color("#ffd23f")},
]
# XP needed to climb out of each rank. It grows by 60% every step, so the top is far away.
const RANK_STEP_BASE := 300.0
const RANK_STEP_GROWTH := 1.6

# Melee weapons found on the map. Index 0 is bare fists.
const MELEE := [
	{"id": "fist", "name": "FISTS", "damage": 25.0, "reach": 64.0, "delay": 0.55},
	{"id": "bat", "name": "BASEBALL BAT", "damage": 38.0, "reach": 82.0, "delay": 0.58},
	{"id": "sword", "name": "SWORD", "damage": 46.0, "reach": 96.0, "delay": 0.5},
	{"id": "katana", "name": "KATANA", "damage": 55.0, "reach": 108.0, "delay": 0.42},
]
# Emotes. Nobody owns one at the start: each is a reward (see the EVENTS screen).
const EMOTES := [
	{"id": "wave", "name": "WAVE", "text": "HAI!", "desc": "Wave hello above your head", "event": "wave"},
	{"id": "dance", "name": "DANCE", "text": "", "desc": "Break into a dance above your head", "price": 500},
]
const WAVE_KILLS := 25 # Wave emote event: kills in SURVIVAL to play
static func melee_index(kind: String) -> int:
	for i in range(MELEE.size()):
		if MELEE[i].id == kind:
			return i
	return 0

## XP needed to leave rank i for the next one.
static func rank_step(i: int) -> int:
	return int(round(RANK_STEP_BASE * pow(RANK_STEP_GROWTH, i) / 10.0)) * 10

## Rank index for a total of rxp XP.
static func rank_of(rxp: int) -> int:
	var left := rxp
	for i in range(RANKS.size() - 1):
		var step := rank_step(i)
		if left < step:
			return i
		left -= step
	return RANKS.size() - 1

## [xp into this rank, xp needed for the next]; needed is 0 at the top rank.
static func rank_progress(rxp: int) -> Array:
	var left := rxp
	for i in range(RANKS.size() - 1):
		var step := rank_step(i)
		if left < step:
			return [left, step]
		left -= step
	return [left, 0]

const WINTER_MATCHES := 5 # Winter Land event: battle royale matches on New York to play

const MODE_NAMES := ["DEATHMATCH", "TEAM DEATHMATCH", "SURVIVAL", "BATTLE ROYALE", "CAPTURE THE FLAG"]
const CTF_CAPTURES := 3 # captures needed to win
const CTF_RETURN := 18.0 # seconds before a dropped flag flies home by itself

# Rish: for a few seconds half of every hit he takes heals him instead of hurting.
const RISH_TIME := 3.0
const RISH_SHARE := 0.5
# SG: red repels, yellow pulls, and after 60 s without the power a supreme orange blast is ready
const SG_IDLE := 60.0
const SG_RED_SPEED := 1000.0
const SG_RED_RANGE := 1400.0
const SG_RED_RADIUS := 300.0
const SG_RED_DAMAGE := 14.0
const SG_YELLOW_SPEED := 700.0
const SG_YELLOW_RANGE := 520.0 # about 10 m
const SG_ORANGE_SPEED := 520.0
const SG_ORANGE_RANGE := 1500.0
const SG_ORANGE_REPEL := 190.0 # everyone this close to the orange ball is thrown away from it
const SG_ORANGE_RADIUS := 1000.0 # about 20 m
const SG_ORANGE_DAMAGE := 90.0

# Ava throws a bottle of alcohol that bursts into a pool of fire.
const AVA_FLAME_TIME := 7.0
const AVA_FLAME_DAMAGE := 9.0 # HP per second while standing in it
const AVA_FLAME_HALF := 150.0 # half the width of the fire
const AVA_FLAME_HEIGHT := 95.0

# ---- battle royale ----
const ROYALE_MAP := 7 # Bermuda Triangle (online and LAN battle royale use this one)
const NYC_MAP := 8 # New York, offline battle royale only
## Default matchmaking server (host:port). Empty means the player types one in.
const ONLINE_SERVER := ""
const ROYALE_HP := 200.0 # every fighter in battle royale
const ROYALE_PLAYERS := 30
const ROYALE_PLANE_SPEED := 430.0
const ROYALE_PLANE_Y := 260.0
const ROYALE_CHUTE_FALL := 250.0
const ROYALE_CHUTE_SPEED := 300.0
const ROYALE_WATER := 1990.0
# Safe zone phases: seconds to wait, seconds to shrink, fraction of the island that stays safe, damage per second.
const ROYALE_PHASES := [
	{"wait": 70.0, "shrink": 35.0, "keep": 0.70, "dps": 2.0},
	{"wait": 55.0, "shrink": 30.0, "keep": 0.50, "dps": 4.0},
	{"wait": 45.0, "shrink": 28.0, "keep": 0.34, "dps": 7.0},
	{"wait": 35.0, "shrink": 25.0, "keep": 0.20, "dps": 11.0},
	{"wait": 25.0, "shrink": 22.0, "keep": 0.09, "dps": 16.0},
	{"wait": 15.0, "shrink": 30.0, "keep": 0.02, "dps": 24.0},
]
const ROYALE_RED_TIME := 15.0
const ROYALE_RED_HALF := 420.0
# Bot brains for battle royale: EASY, HARD and SUPREME, mixed at random.
const ROYALE_TIERS := [
	{"name": "EASY", "aim_error": 0.20, "react": 0.65, "fire_scale": 2.2, "damage_scale": 0.55, "color": Color("#d8e4f0")},
	{"name": "HARD", "aim_error": 0.05, "react": 0.22, "fire_scale": 1.15, "damage_scale": 1.0, "color": Color("#ffb04a")},
	{"name": "SUPREME", "aim_error": 0.015, "react": 0.10, "fire_scale": 0.85, "damage_scale": 1.2, "color": Color("#ff5a4a")},
]
const EXTRA_BOT_NAMES := ["Blaze", "Cobra", "Dusty", "Echo", "Falcon", "Ghost", "Havoc", "Iris", "Jinx", "Kilo", "Lynx", "Mako", "Nitro", "Onyx", "Pixel", "Quill", "Raven", "Saber", "Talon", "Umbra", "Vex", "Wolf", "Xeno", "Yeti", "Zephyr", "Bolt", "Crash", "Drift", "Ember", "Frost"]

const WEAPONS := [
	{"name": "PISTOL", "damage": 18.0, "delay": 0.26, "speed": 1200.0, "mag": 12, "reload": 0.9, "spread": 0.02, "pellets": 1, "len": 18.0, "color": Color("#fff0b0")},
	{"name": "ASSAULT", "damage": 12.0, "delay": 0.11, "speed": 1350.0, "mag": 30, "reload": 1.4, "spread": 0.05, "pellets": 1, "len": 30.0, "color": Color("#ffd18a")},
	{"name": "SHOTGUN", "damage": 11.0, "delay": 0.75, "speed": 1050.0, "mag": 6, "reload": 1.6, "spread": 0.18, "pellets": 7, "len": 27.0, "color": Color("#ffad55")},
	{"name": "SNIPER", "damage": 70.0, "delay": 1.05, "speed": 2300.0, "mag": 5, "reload": 1.9, "spread": 0.003, "pellets": 1, "len": 42.0, "color": Color("#d9edff")},
	{"name": "ROCKET", "damage": 80.0, "delay": 1.2, "speed": 720.0, "mag": 2, "reload": 2.4, "spread": 0.0, "pellets": 1, "len": 36.0, "color": Color("#ff8a5c")},
	{"name": "AWM", "damage": 75.0, "delay": 1.0, "speed": 5200.0, "mag": 5, "reload": 1.5, "spread": 0.0, "pellets": 1, "len": 46.0, "color": Color("#bff3ff")},
	# "stream" weapons hit instantly along a line: 1 flame (hurts most up close), 2 laser (steady beam)
	{"name": "FLAMER", "damage": 3.0, "delay": 0.05, "speed": 0.0, "mag": 140, "reload": 2.2, "spread": 0.0, "pellets": 1, "len": 30.0, "color": Color("#ff9a2e"), "stream": 1},
	{"name": "LASER", "damage": 2.2, "delay": 0.05, "speed": 0.0, "mag": 160, "reload": 2.0, "spread": 0.0, "pellets": 1, "len": 34.0, "color": Color("#ff3d6a"), "stream": 2},
	# ARC GUN: every shot throws 3 electric balls of 15 damage
	{"name": "ARC GUN", "damage": 15.0, "delay": 0.55, "speed": 1000.0, "mag": 8, "reload": 1.8, "spread": 0.1, "pellets": 3, "len": 30.0, "color": Color("#7fe8ff"), "electric": true},
	# MINIGUN: the rare heavy machine gun, a wall of bullets
	{"name": "MINIGUN", "damage": 8.0, "delay": 0.045, "speed": 1400.0, "mag": 150, "reload": 3.4, "spread": 0.07, "pellets": 1, "len": 38.0, "color": Color("#ffc46b"), "rare": true},
	{"name": "SPAS-12", "damage": 10.0, "delay": 0.45, "speed": 1100.0, "mag": 8, "reload": 2.0, "spread": 0.15, "pellets": 8, "len": 30.0, "color": Color("#ffb066")},
	{"name": "UZI", "damage": 8.0, "delay": 0.065, "speed": 1250.0, "mag": 25, "reload": 1.1, "spread": 0.09, "pellets": 1, "len": 18.0, "color": Color("#ffe39a")},
	{"name": "MP5", "damage": 10.0, "delay": 0.085, "speed": 1300.0, "mag": 30, "reload": 1.3, "spread": 0.05, "pellets": 1, "len": 24.0, "color": Color("#ffd9a0")},
	{"name": "DESERT EAGLE", "damage": 38.0, "delay": 0.5, "speed": 1500.0, "mag": 7, "reload": 1.6, "spread": 0.01, "pellets": 1, "len": 22.0, "color": Color("#fff0b0")},
	# AK-47: heavy hitting assault rifle with a big kick
	{"name": "AK-47", "damage": 14.0, "delay": 0.105, "speed": 1350.0, "mag": 30, "reload": 1.9, "spread": 0.065, "pellets": 1, "len": 32.0, "color": Color("#ffb347"), "kick": 3.5},
	# P90: tiny bullets, huge magazine, very fast
	{"name": "P90", "damage": 6.5, "delay": 0.052, "speed": 1300.0, "mag": 50, "reload": 1.8, "spread": 0.07, "pellets": 1, "len": 22.0, "color": Color("#bfe9ff"), "kick": 1.2},
	# MP40: old-school steady submachine gun
	{"name": "MP40", "damage": 9.0, "delay": 0.088, "speed": 1250.0, "mag": 32, "reload": 1.5, "spread": 0.06, "pellets": 1, "len": 26.0, "color": Color("#ffd27a"), "kick": 2.0},
	# M1887: the lever shotgun from Free Fire. Two heavy shots (a big close range blast), then a long reload.
	{"name": "M1887", "damage": 12.0, "delay": 0.32, "speed": 1100.0, "mag": 2, "reload": 2.6, "spread": 0.055, "pellets": 9, "len": 32.0, "color": Color("#ffb066"), "kick": 5.0},
]

## Guns you can hold two of (a second copy goes in the other hand).
const DUALABLE := [PISTOL, UZI, MP5, DEAGLE]
## Small guns held close to the body, and guns with a small muzzle flash.
const SMALL_GUNS := [PISTOL, UZI, DEAGLE]

const HEROES := [
	{"name": "VIPER", "ability": "OVERDRIVE", "desc": "4s speed + fire-rate boost", "color": Color("#38c7ea"), "cooldown": 14.0},
	{"name": "TITAN", "ability": "SHIELD", "desc": "4s of heavy damage reduction", "color": Color("#eb9e38"), "cooldown": 16.0},
	{"name": "PHANTOM", "ability": "DASH", "desc": "Blink toward your aim", "color": Color("#b87af5"), "cooldown": 8.0},
	{"name": "MEDIC", "ability": "REPAIR", "desc": "Restore 50 health", "color": Color("#47db7a"), "cooldown": 18.0},
	{"name": "WU", "ability": "GRASS", "desc": "Turn into grass for 6s (attacking ends it)", "color": Color("#9cc43a"), "cooldown": 40.0},
	{"name": "ORI", "ability": "BLUE FLAME", "desc": "Flame ring for 5s: steals 3 HP/s from enemies", "color": Color("#2f6bff"), "cooldown": 50.0},
	{"name": "LUKE", "ability": "HEAL RING", "desc": "Ring heals 5 HP/s for 6s", "color": Color("#ff6fae"), "cooldown": 45.0},
	{"name": "INVI", "ability": "VANISH", "desc": "Invisible for 2.5s", "color": Color("#b9c6dc"), "cooldown": 50.0},
	{"name": "G-ON", "ability": "SHOCK", "desc": "Hit: no jetpack and -1 HP/s for 5s", "color": Color("#f5d21f"), "cooldown": 40.0},
	{"name": "AVA", "ability": "ALCOHOLIC BLAST", "desc": "Throw alcohol: 7s of flame on the ground", "color": Color("#f08a24"), "cooldown": 45.0},
	{"name": "RISH", "ability": "GREEN LIFE", "desc": "3s: half the damage you take heals you instead", "color": Color("#5fd88a"), "cooldown": 30.0},
	{"name": "SG", "ability": "LIMITLESS", "desc": "Red repels, yellow pulls. Unused for 60s: SUPREME ORANGE", "color": Color("#58a8ff"), "cooldown": 27.0},
	{"name": "GABA", "ability": "FREEZE", "desc": "Freezes every enemy within 25 m for 4s (upgrade in the store)", "color": Color("#9fd8ff"), "cooldown": 55.0, "store": true},
]

const DIFFICULTY := [
	{"name": "EASY", "aim_error": 0.20, "react": 0.65, "fire_scale": 2.2, "damage_scale": 0.55},
	{"name": "NORMAL", "aim_error": 0.12, "react": 0.40, "fire_scale": 1.6, "damage_scale": 0.75},
	{"name": "HARD", "aim_error": 0.05, "react": 0.22, "fire_scale": 1.15, "damage_scale": 1.0},
]

# Weapon names as written in downloadable map packs.
const WEAPON_KEYS := {"PISTOL": PISTOL, "ASSAULT": ASSAULT, "SHOTGUN": SHOTGUN, "SNIPER": SNIPER, "ROCKET": ROCKET, "AWM": AWM, "FLAMER": FLAMER, "LASER": LASER, "ARC": ARC, "MINIGUN": MINIGUN, "SPAS": SPAS, "UZI": UZI, "MP5": MP5, "DEAGLE": DEAGLE, "AK47": AK47, "P90": P90, "MP40": MP40, "M1887": M1887}

const BOT_NAMES := ["Rusty", "Boomer", "Hawk", "Pepper", "Tank", "Ziggy", "Maverick", "Biscuit", "Nova", "Grit"]

# "solids" are fully solid blocks (walls, floors and ceilings).
# "grass" lists hiding bushes by the point where they touch the ground.
# "fall" maps have no floor: dropping out of the bottom brings you back at the top.
# Pickup "kind": a weapon index, "health", "grenade", or "special" (smoke or black hole).
static var MAPS: Array = [
	{
		"name": "HANGAR",
		"size": Vector2(2600, 1400),
		"grass": [Vector2(190, 1300), Vector2(940, 1300), Vector2(1660, 1300), Vector2(2410, 1300), Vector2(1300, 640), Vector2(560, 560)],
		"sky": [Color("#25324a"), Color("#8aa6b8")], "ridge": Color("#4a6072"),
		"rock": Color("#56606b"), "top": Color("#aab6bd"),
		"solids": [
			Rect2(0, 1300, 2600, 100),
			Rect2(260, 1080, 420, 40), Rect2(1920, 1080, 420, 40),
			Rect2(1040, 1130, 520, 170),
			Rect2(0, 860, 360, 40), Rect2(2240, 860, 360, 40),
			Rect2(620, 850, 420, 40), Rect2(1560, 850, 420, 40),
			Rect2(1150, 640, 300, 40),
			Rect2(300, 560, 380, 40), Rect2(1920, 560, 380, 40),
			Rect2(760, 360, 300, 40), Rect2(1540, 360, 300, 40),
			Rect2(1275, 360, 50, 200),
		],
		"spawns": [Vector2(120, 1260), Vector2(2480, 1260), Vector2(150, 820), Vector2(2450, 820), Vector2(450, 520), Vector2(2150, 520), Vector2(900, 320), Vector2(1700, 320)],
		"pickups": [
			{"pos": Vector2(530, 1045), "kind": PISTOL},
			{"pos": Vector2(2210, 1045), "kind": PISTOL},
			{"pos": Vector2(1300, 1095), "kind": SHOTGUN}, {"pos": Vector2(1300, 605), "kind": ROCKET},
			{"pos": Vector2(900, 325), "kind": SNIPER}, {"pos": Vector2(1700, 325), "kind": ASSAULT},
			{"pos": Vector2(460, 1045), "kind": "health"}, {"pos": Vector2(2140, 1045), "kind": "health"},
			{"pos": Vector2(830, 815), "kind": "grenade"}, {"pos": Vector2(1770, 815), "kind": "grenade"},
			{"pos": Vector2(700, 1265), "kind": "special"}, {"pos": Vector2(1900, 1265), "kind": "special"},
			{"pos": Vector2(630, 1265), "kind": AWM}, {"pos": Vector2(770, 1265), "kind": FLAMER}, {"pos": Vector2(1970, 1265), "kind": LASER},
		],
	},
	{
		"name": "OUTPOST",
		"size": Vector2(2600, 1400),
		"grass": [Vector2(200, 1300), Vector2(980, 1360), Vector2(1620, 1360), Vector2(2400, 1300), Vector2(1300, 960), Vector2(780, 780), Vector2(1820, 780)],
		"sky": [Color("#5c86a8"), Color("#e8c99a")], "ridge": Color("#7d8f6a"),
		"rock": Color("#6e5a41"), "top": Color("#6f9a45"),
		"solids": [
			Rect2(0, 1300, 700, 100), Rect2(700, 1360, 1200, 40), Rect2(1900, 1300, 700, 100),
			Rect2(360, 1120, 200, 180), Rect2(2040, 1120, 200, 180),
			Rect2(860, 1160, 300, 40), Rect2(1440, 1160, 300, 40),
			Rect2(1180, 960, 240, 40),
			Rect2(0, 920, 420, 50), Rect2(2180, 920, 420, 50),
			Rect2(640, 780, 360, 50), Rect2(1600, 780, 360, 50),
			Rect2(1100, 560, 400, 60),
			Rect2(180, 600, 340, 50), Rect2(2080, 600, 340, 50),
			Rect2(660, 390, 240, 40), Rect2(1700, 390, 240, 40),
		],
		"spawns": [Vector2(120, 1260), Vector2(2480, 1260), Vector2(140, 880), Vector2(2460, 880), Vector2(300, 560), Vector2(2300, 560), Vector2(780, 350), Vector2(1820, 350)],
		"pickups": [
			{"pos": Vector2(1080, 1125), "kind": PISTOL},
			{"pos": Vector2(1660, 1125), "kind": PISTOL},
			{"pos": Vector2(1300, 1325), "kind": ROCKET}, {"pos": Vector2(1300, 525), "kind": SNIPER},
			{"pos": Vector2(820, 745), "kind": SHOTGUN}, {"pos": Vector2(1780, 745), "kind": ASSAULT},
			{"pos": Vector2(1010, 1125), "kind": "health"}, {"pos": Vector2(1590, 1125), "kind": "health"},
			{"pos": Vector2(350, 565), "kind": "grenade"}, {"pos": Vector2(2250, 565), "kind": "grenade"},
			{"pos": Vector2(620, 1265), "kind": "special"}, {"pos": Vector2(1980, 1265), "kind": "special"},
			{"pos": Vector2(660, 1265), "kind": AWM}, {"pos": Vector2(585, 1265), "kind": FLAMER}, {"pos": Vector2(1920, 1265), "kind": LASER},
		],
	},
	{
		"name": "RUINS",
		"size": Vector2(2600, 1400),
		"grass": [Vector2(150, 1300), Vector2(980, 1300), Vector2(1620, 1300), Vector2(2450, 1300), Vector2(1110, 1020), Vector2(1490, 1020), Vector2(220, 520), Vector2(2380, 520)],
		"sky": [Color("#3b2f4f"), Color("#d98a6c")], "ridge": Color("#6a5266"),
		"rock": Color("#7a7260"), "top": Color("#b3a685"),
		"solids": [
			Rect2(0, 1300, 2600, 100),
			Rect2(480, 1100, 60, 200), Rect2(2060, 1100, 60, 200),
			Rect2(180, 1060, 360, 40), Rect2(2060, 1060, 360, 40),
			Rect2(780, 1020, 1040, 50),
			Rect2(1260, 820, 80, 200),
			Rect2(380, 810, 420, 45), Rect2(1800, 810, 420, 45),
			Rect2(900, 640, 320, 45), Rect2(1380, 640, 320, 45),
			Rect2(0, 520, 440, 45), Rect2(2160, 520, 440, 45),
			Rect2(640, 400, 260, 45), Rect2(1700, 400, 260, 45),
			Rect2(1170, 300, 260, 45),
		],
		"spawns": [Vector2(110, 1260), Vector2(2490, 1260), Vector2(300, 1020), Vector2(2300, 1020), Vector2(150, 480), Vector2(2450, 480), Vector2(1000, 600), Vector2(1600, 600)],
		"pickups": [
			{"pos": Vector2(1020, 985), "kind": PISTOL},
			{"pos": Vector2(1720, 985), "kind": PISTOL},
			{"pos": Vector2(1300, 265), "kind": ROCKET}, {"pos": Vector2(770, 365), "kind": SNIPER},
			{"pos": Vector2(1300, 1265), "kind": SHOTGUN}, {"pos": Vector2(1830, 365), "kind": ASSAULT},
			{"pos": Vector2(950, 985), "kind": "health"}, {"pos": Vector2(1650, 985), "kind": "health"},
			{"pos": Vector2(580, 775), "kind": "grenade"}, {"pos": Vector2(2000, 775), "kind": "grenade"},
			{"pos": Vector2(650, 1265), "kind": "special"}, {"pos": Vector2(1950, 1265), "kind": "special"},
			{"pos": Vector2(580, 1265), "kind": AWM}, {"pos": Vector2(720, 1265), "kind": FLAMER}, {"pos": Vector2(2020, 1265), "kind": LASER},
		],
	},
	{
		"name": "FROSTPEAK",
		"size": Vector2(2600, 1400),
		"grass": [Vector2(420, 1300), Vector2(900, 1300), Vector2(1700, 1300), Vector2(2180, 1300), Vector2(1180, 900), Vector2(1420, 900), Vector2(150, 620), Vector2(2450, 620)],
		"sky": [Color("#0f1f45"), Color("#86bfd8")], "ridge": Color("#6d8bb0"),
		"rock": Color("#5f86ad"), "top": Color("#f4faff"),
		"solids": [
			Rect2(0, 1300, 2600, 100),
			Rect2(0, 1150, 240, 150), Rect2(2360, 1150, 240, 150),
			Rect2(1230, 945, 140, 355), Rect2(1050, 900, 500, 45),
			Rect2(520, 1100, 420, 40), Rect2(1660, 1100, 420, 40),
			Rect2(240, 880, 380, 45), Rect2(1980, 880, 380, 45),
			Rect2(720, 700, 300, 40), Rect2(1580, 700, 300, 40),
			Rect2(0, 620, 300, 45), Rect2(2300, 620, 300, 45),
			Rect2(1100, 520, 400, 40),
			Rect2(440, 440, 360, 40), Rect2(1800, 440, 360, 40),
			Rect2(930, 270, 220, 35), Rect2(1450, 270, 220, 35),
		],
		"spawns": [Vector2(120, 1110), Vector2(2480, 1110), Vector2(120, 580), Vector2(2480, 580), Vector2(400, 840), Vector2(2200, 840), Vector2(620, 400), Vector2(1980, 400)],
		"pickups": [
			{"pos": Vector2(800, 1065), "kind": PISTOL},
			{"pos": Vector2(1940, 1065), "kind": PISTOL},
			{"pos": Vector2(1300, 485), "kind": ROCKET}, {"pos": Vector2(1040, 235), "kind": SNIPER},
			{"pos": Vector2(1300, 865), "kind": SHOTGUN}, {"pos": Vector2(1560, 235), "kind": ASSAULT},
			{"pos": Vector2(730, 1065), "kind": "health"}, {"pos": Vector2(1870, 1065), "kind": "health"},
			{"pos": Vector2(870, 665), "kind": "grenade"}, {"pos": Vector2(1730, 665), "kind": "grenade"},
			{"pos": Vector2(1100, 1265), "kind": "special"}, {"pos": Vector2(1500, 1265), "kind": "special"},
			{"pos": Vector2(1030, 1265), "kind": AWM}, {"pos": Vector2(1170, 1265), "kind": FLAMER}, {"pos": Vector2(1570, 1265), "kind": LASER},
		],
	},
	{
		"name": "SKYFALL KEEP",
		"size": Vector2(4000, 2800),
		"fall": true,
		"grass": [Vector2(200, 420), Vector2(3800, 420), Vector2(1860, 440), Vector2(2140, 440), Vector2(970, 960), Vector2(3030, 960), Vector2(1840, 1480), Vector2(2160, 1480), Vector2(1000, 2080), Vector2(3000, 2080), Vector2(1820, 2580), Vector2(2180, 2580), Vector2(520, 1820), Vector2(3480, 1820)],
		"sky": [Color("#120c26"), Color("#8a3b4e")], "ridge": Color("#2c2048"),
		"rock": Color("#4a4866"), "top": Color("#d9a441"),
		"solids": [
			Rect2(120, 420, 320, 44), Rect2(3560, 420, 320, 44), Rect2(880, 380, 260, 44), Rect2(2860, 380, 260, 44),
			Rect2(1810, 440, 380, 44), Rect2(520, 700, 300, 44), Rect2(3180, 700, 300, 44), Rect2(1340, 660, 280, 44),
			Rect2(2380, 660, 280, 44), Rect2(0, 980, 260, 44), Rect2(3740, 980, 260, 44), Rect2(920, 960, 340, 44),
			Rect2(2740, 960, 340, 44), Rect2(1840, 920, 320, 44), Rect2(440, 1260, 360, 44), Rect2(3200, 1260, 360, 44),
			Rect2(1430, 1220, 300, 44), Rect2(2270, 1220, 300, 44), Rect2(80, 1560, 300, 44), Rect2(3620, 1560, 300, 44),
			Rect2(960, 1520, 260, 44), Rect2(2780, 1520, 260, 44), Rect2(1780, 1480, 440, 44), Rect2(520, 1820, 320, 44),
			Rect2(3160, 1820, 320, 44), Rect2(1380, 1780, 280, 44), Rect2(2340, 1780, 280, 44), Rect2(0, 2100, 280, 44),
			Rect2(3720, 2100, 280, 44), Rect2(900, 2080, 380, 44), Rect2(2720, 2080, 380, 44), Rect2(1850, 2040, 300, 44),
			Rect2(420, 2380, 340, 44), Rect2(3240, 2380, 340, 44), Rect2(1400, 2320, 320, 44), Rect2(2280, 2320, 320, 44),
			Rect2(80, 2640, 300, 44), Rect2(3620, 2640, 300, 44), Rect2(1000, 2620, 260, 44), Rect2(2740, 2620, 260, 44),
			Rect2(1760, 2580, 480, 44), Rect2(1975, 1090, 50, 230), Rect2(1975, 1680, 50, 200), Rect2(660, 1380, 44, 180),
			Rect2(3296, 1380, 44, 180), Rect2(660, 2140, 44, 180), Rect2(3296, 2140, 44, 180),
		],
		"spawns": [Vector2(280, 250), Vector2(3720, 250), Vector2(1010, 210), Vector2(2990, 210), Vector2(660, 530), Vector2(3340, 530), Vector2(130, 810), Vector2(3870, 810), Vector2(230, 1390), Vector2(3770, 1390), Vector2(1480, 490), Vector2(2520, 490)],
		"pickups": [
			{"pos": Vector2(690, 1225), "kind": PISTOL},
			{"pos": Vector2(3450, 1225), "kind": PISTOL},
			{"pos": Vector2(2000, 885), "kind": ROCKET}, {"pos": Vector2(2000, 405), "kind": SNIPER},
			{"pos": Vector2(1090, 925), "kind": SHOTGUN}, {"pos": Vector2(2910, 925), "kind": ASSAULT},
			{"pos": Vector2(620, 1225), "kind": "health"}, {"pos": Vector2(3380, 1225), "kind": "health"},
			{"pos": Vector2(2000, 2005), "kind": "health"}, {"pos": Vector2(1520, 1745), "kind": "grenade"},
			{"pos": Vector2(2480, 1745), "kind": "grenade"}, {"pos": Vector2(2000, 1445), "kind": "special"},
			{"pos": Vector2(570, 2345), "kind": "special"}, {"pos": Vector2(3430, 2345), "kind": "special"},
			{"pos": Vector2(1090, 2585), "kind": SNIPER}, {"pos": Vector2(2910, 2585), "kind": SHOTGUN},
			{"pos": Vector2(1930, 1445), "kind": AWM}, {"pos": Vector2(2070, 1445), "kind": FLAMER}, {"pos": Vector2(640, 2345), "kind": LASER},
		],
	},
	{
		"name": "SPACE STATION",
		"size": Vector2(2838, 4258),
		"fall": true,
		"space": true,
		"grass": [],
		"sky": [Color("#06123a"), Color("#1c3f8a")], "ridge": Color("#142a66"),
		"rock": Color("#8a93a8"), "top": Color("#7fd23c"),
		"solids": [Rect2(1176, 435, 488, 58), Rect2(80, 733, 568, 58), Rect2(2192, 733, 560, 58), Rect2(1032, 835, 776, 58), Rect2(595, 906, 192, 42), Rect2(2056, 906, 192, 42), Rect2(0, 1171, 224, 51), Rect2(2616, 1171, 222, 51), Rect2(99, 1376, 640, 43), Rect2(2099, 1376, 640, 43), Rect2(16, 1875, 376, 54), Rect2(2456, 1875, 376, 54), Rect2(0, 2230, 568, 64), Rect2(2272, 2230, 566, 64), Rect2(493, 1928, 256, 45), Rect2(1549, 1790, 200, 38), Rect2(1235, 1987, 328, 38), Rect2(819, 2126, 288, 42), Rect2(1744, 2126, 280, 42), Rect2(2115, 2014, 200, 38), Rect2(888, 2475, 1072, 61), Rect2(360, 2574, 344, 45), Rect2(2144, 2595, 352, 45), Rect2(0, 2845, 600, 74), Rect2(2288, 2845, 550, 74), Rect2(184, 3398, 2480, 80), Rect2(392, 3834, 240, 35), Rect2(2184, 3843, 296, 35)],
		"spawns": [Vector2(1424, 336), Vector2(368, 634), Vector2(2464, 634), Vector2(1424, 736), Vector2(208, 1776), Vector2(2640, 1776), Vector2(288, 2131), Vector2(2560, 2131), Vector2(1424, 2376), Vector2(528, 2027), Vector2(1888, 2027), Vector2(480, 3299), Vector2(2400, 3299), Vector2(1424, 3299), Vector2(288, 2746), Vector2(2560, 2746)],
		"pickups": [{"pos": Vector2(358, 2195), "kind": PISTOL}, {"pos": Vector2(2630, 2195), "kind": PISTOL}, {"pos": Vector2(1424, 400), "kind": ROCKET}, {"pos": Vector2(368, 698), "kind": SHOTGUN}, {"pos": Vector2(2464, 698), "kind": SNIPER}, {"pos": Vector2(1424, 800), "kind": ASSAULT}, {"pos": Vector2(288, 2195), "kind": "health"}, {"pos": Vector2(2560, 2195), "kind": "health"}, {"pos": Vector2(1424, 2440), "kind": "health"}, {"pos": Vector2(1120, 2440), "kind": AWM}, {"pos": Vector2(1760, 2440), "kind": LASER}, {"pos": Vector2(1424, 3363), "kind": FLAMER}, {"pos": Vector2(640, 3363), "kind": "grenade"}, {"pos": Vector2(2208, 3363), "kind": "grenade"}, {"pos": Vector2(528, 2091), "kind": "special"}, {"pos": Vector2(1888, 2091), "kind": "special"}, {"pos": Vector2(1744, 1755), "kind": "grenade"}, {"pos": Vector2(208, 1840), "kind": SHOTGUN}, {"pos": Vector2(2640, 1840), "kind": ASSAULT}, {"pos": Vector2(480, 3798), "kind": "health"}, {"pos": Vector2(2320, 3808), "kind": "special"}, {"pos": Vector2(288, 2810), "kind": SNIPER}, {"pos": Vector2(2560, 2810), "kind": ROCKET}],
	},
	{
		"name": "EMERALD FALLS",
		"size": Vector2(4000, 1600),
		"grass": [Vector2(150, 800), Vector2(1380, 860), Vector2(1900, 860), Vector2(2750, 840), Vector2(3300, 840), Vector2(890, 1020), Vector2(800, 1450), Vector2(1700, 1450), Vector2(2100, 1450), Vector2(3100, 1450)],
		"sky": [Color("#3f86d9"), Color("#bfe0f5")], "ridge": Color("#7ea3c9"),
		"rock": Color("#7a5a3c"), "top": Color("#59b536"),
		"solids": [
			Rect2(0, 800, 300, 800), Rect2(300, 1500, 400, 100), Rect2(700, 1450, 300, 150), Rect2(1000, 1500, 280, 100),
			Rect2(1280, 1450, 1140, 150), Rect2(2420, 1500, 220, 100), Rect2(2640, 1450, 1360, 150),
			Rect2(430, 900, 330, 44), Rect2(470, 1230, 400, 50), Rect2(700, 1020, 380, 200),
			Rect2(1080, 1020, 220, 28), Rect2(1300, 860, 660, 300), Rect2(1960, 1000, 260, 160),
			Rect2(1180, 1290, 420, 48), Rect2(1750, 1300, 460, 48),
			Rect2(2300, 800, 280, 40), Rect2(2600, 840, 820, 300),
			Rect2(2880, 1230, 340, 48), Rect2(2700, 1340, 360, 44), Rect2(3300, 1250, 240, 44),
			Rect2(3440, 980, 240, 44), Rect2(3680, 760, 320, 360), Rect2(3790, 1290, 210, 36),
			Rect2(780, 680, 280, 40), Rect2(1780, 640, 300, 40), Rect2(3050, 620, 300, 40),
		],
		"spawns": [Vector2(150, 760), Vector2(600, 860), Vector2(670, 1190), Vector2(900, 980), Vector2(1500, 820), Vector2(1850, 820), Vector2(2090, 960), Vector2(1390, 1250), Vector2(1980, 1260), Vector2(2440, 760), Vector2(2800, 800), Vector2(3250, 800), Vector2(3050, 1190), Vector2(3420, 1210), Vector2(3560, 940), Vector2(3840, 720), Vector2(850, 1410), Vector2(2000, 1410), Vector2(3250, 1410), Vector2(900, 640), Vector2(1930, 600), Vector2(3200, 580)],
		"pickups": [
			{"pos": Vector2(1400, 825), "kind": PISTOL}, {"pos": Vector2(2900, 805), "kind": PISTOL},
			{"pos": Vector2(3200, 585), "kind": ROCKET}, {"pos": Vector2(3830, 725), "kind": SNIPER},
			{"pos": Vector2(900, 985), "kind": SHOTGUN}, {"pos": Vector2(1900, 825), "kind": ASSAULT},
			{"pos": Vector2(150, 765), "kind": "health"}, {"pos": Vector2(2080, 965), "kind": "health"},
			{"pos": Vector2(3050, 1195), "kind": "health"}, {"pos": Vector2(1400, 1255), "kind": "health"},
			{"pos": Vector2(600, 865), "kind": "grenade"}, {"pos": Vector2(2440, 765), "kind": "grenade"},
			{"pos": Vector2(2000, 1415), "kind": "special"}, {"pos": Vector2(850, 1415), "kind": "special"},
			{"pos": Vector2(1930, 605), "kind": AWM}, {"pos": Vector2(3430, 1215), "kind": FLAMER}, {"pos": Vector2(3900, 1255), "kind": LASER},
		],
	},
	{
		"name": "BERMUDA TRIANGLE",
		"size": Vector2(12000, 2600),
		"royale": true,
		"grass": [], "solids": [], "spawns": [Vector2(2400, 1700)], "pickups": [],
		"sky": [Color("#2f86d6"), Color("#bfe6f5")], "ridge": Color("#5e8f9a"),
		"rock": Color("#7a6a52"), "top": Color("#6fbf3f"),
	},
	{
		"name": "NEW YORK",
		"size": Vector2(24000, 2600),
		"royale": true, "city": true,
		"grass": [], "solids": [], "spawns": [Vector2(2400, 1700)], "pickups": [],
		"sky": [Color("#3a78c4"), Color("#d4e6f2")], "ridge": Color("#7a8aa0"),
		"rock": Color("#6a6e78"), "top": Color("#8f9399"),
	},
]
