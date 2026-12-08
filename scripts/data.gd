extends RefCounted
## Static game data: weapons, heroes, difficulty levels and maps.

const WORLD := Vector2(2600.0, 1400.0)

enum { PISTOL, ASSAULT, SHOTGUN, SNIPER, ROCKET }
enum { DEATHMATCH, TEAM, SURVIVAL }
enum { VIPER, TITAN, PHANTOM, MEDIC, WU, ORI, LUKE, INVI, GON }
enum { FRAG, SMOKE, HOLE }

const NADE_NAMES := ["FRAG", "SMOKE", "BLACK HOLE"]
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
const SPECIAL_HOLE_CHANCE := 0.28 # otherwise the special crate holds a smoke grenade
const SPECIAL_RESPAWN := 20.0

const MODE_NAMES := ["DEATHMATCH", "TEAM DEATHMATCH", "SURVIVAL"]

const WEAPONS := [
	{"name": "PISTOL", "damage": 18.0, "delay": 0.26, "speed": 1200.0, "mag": 12, "reload": 0.9, "spread": 0.02, "pellets": 1, "len": 18.0, "color": Color("#fff0b0")},
	{"name": "ASSAULT", "damage": 12.0, "delay": 0.11, "speed": 1350.0, "mag": 30, "reload": 1.4, "spread": 0.05, "pellets": 1, "len": 30.0, "color": Color("#ffd18a")},
	{"name": "SHOTGUN", "damage": 11.0, "delay": 0.75, "speed": 1050.0, "mag": 6, "reload": 1.6, "spread": 0.18, "pellets": 7, "len": 27.0, "color": Color("#ffad55")},
	{"name": "SNIPER", "damage": 70.0, "delay": 1.05, "speed": 2300.0, "mag": 5, "reload": 1.9, "spread": 0.003, "pellets": 1, "len": 42.0, "color": Color("#d9edff")},
	{"name": "ROCKET", "damage": 80.0, "delay": 1.2, "speed": 720.0, "mag": 2, "reload": 2.4, "spread": 0.0, "pellets": 1, "len": 36.0, "color": Color("#ff8a5c")},
]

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
]

const DIFFICULTY := [
	{"name": "EASY", "aim_error": 0.20, "react": 0.65, "fire_scale": 2.2, "damage_scale": 0.55},
	{"name": "NORMAL", "aim_error": 0.12, "react": 0.40, "fire_scale": 1.6, "damage_scale": 0.75},
	{"name": "HARD", "aim_error": 0.05, "react": 0.22, "fire_scale": 1.15, "damage_scale": 1.0},
]

const BOT_NAMES := ["Rusty", "Boomer", "Hawk", "Pepper", "Tank", "Ziggy", "Maverick", "Biscuit", "Nova", "Grit"]

# "solids" are fully solid blocks (walls, floors and ceilings).
# Pickup "kind": a weapon index, "health", "grenade", or "special" (smoke or black hole).
const MAPS := [
	{
		"name": "HANGAR",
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
			{"pos": Vector2(1300, 1095), "kind": SHOTGUN}, {"pos": Vector2(1300, 605), "kind": ROCKET},
			{"pos": Vector2(900, 325), "kind": SNIPER}, {"pos": Vector2(1700, 325), "kind": ASSAULT},
			{"pos": Vector2(460, 1045), "kind": "health"}, {"pos": Vector2(2140, 1045), "kind": "health"},
			{"pos": Vector2(830, 815), "kind": "grenade"}, {"pos": Vector2(1770, 815), "kind": "grenade"},
			{"pos": Vector2(700, 1265), "kind": "special"}, {"pos": Vector2(1900, 1265), "kind": "special"},
		],
	},
	{
		"name": "OUTPOST",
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
			{"pos": Vector2(1300, 1325), "kind": ROCKET}, {"pos": Vector2(1300, 525), "kind": SNIPER},
			{"pos": Vector2(820, 745), "kind": SHOTGUN}, {"pos": Vector2(1780, 745), "kind": ASSAULT},
			{"pos": Vector2(1010, 1125), "kind": "health"}, {"pos": Vector2(1590, 1125), "kind": "health"},
			{"pos": Vector2(350, 565), "kind": "grenade"}, {"pos": Vector2(2250, 565), "kind": "grenade"},
			{"pos": Vector2(620, 1265), "kind": "special"}, {"pos": Vector2(1980, 1265), "kind": "special"},
		],
	},
	{
		"name": "RUINS",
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
			{"pos": Vector2(1300, 265), "kind": ROCKET}, {"pos": Vector2(770, 365), "kind": SNIPER},
			{"pos": Vector2(1300, 1265), "kind": SHOTGUN}, {"pos": Vector2(1830, 365), "kind": ASSAULT},
			{"pos": Vector2(950, 985), "kind": "health"}, {"pos": Vector2(1650, 985), "kind": "health"},
			{"pos": Vector2(580, 775), "kind": "grenade"}, {"pos": Vector2(2000, 775), "kind": "grenade"},
			{"pos": Vector2(650, 1265), "kind": "special"}, {"pos": Vector2(1950, 1265), "kind": "special"},
		],
	},
	{
		"name": "FROSTPEAK",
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
			{"pos": Vector2(1300, 485), "kind": ROCKET}, {"pos": Vector2(1040, 235), "kind": SNIPER},
			{"pos": Vector2(1300, 865), "kind": SHOTGUN}, {"pos": Vector2(1560, 235), "kind": ASSAULT},
			{"pos": Vector2(730, 1065), "kind": "health"}, {"pos": Vector2(1870, 1065), "kind": "health"},
			{"pos": Vector2(870, 665), "kind": "grenade"}, {"pos": Vector2(1730, 665), "kind": "grenade"},
			{"pos": Vector2(1100, 1265), "kind": "special"}, {"pos": Vector2(1500, 1265), "kind": "special"},
		],
	},
]
