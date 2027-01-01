extends SceneTree
## Hello room: godot --headless --path . --script tests/photon_hello.gd -- <name>
## Connects to Photon, joins (or creates) room "mm-hello", prints who is there, leaves after ~20 s.
const Cfg := preload("res://photon/config.gd")
var t := 0.0
var who := "player"
var fusion
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: who = args[0]
	if not Engine.has_singleton("Fusion"):
		print("[%s] NO Fusion singleton" % who); quit(2); return
	fusion = Engine.get_singleton("Fusion")
	fusion.set_app_id(Cfg.APP_ID)
	fusion.connected_to_photon.connect(func(): print("[%s] connected to Photon, joining room" % who); fusion.join_or_create_room("mm-hello", null))
	fusion.connection_failed.connect(func(e): print("[%s] CONNECTION FAILED: %s" % [who, str(e)]))
	fusion.disconnected_from_photon.connect(func(): print("[%s] disconnected" % who))
	fusion.room_joined.connect(func(): print("[%s] ROOM JOINED, players: %d, master: %s" % [who, fusion.get_room().get_player_count(), str(fusion.is_master_client())]))
	fusion.player_joined.connect(func(id, uid): print("[%s] player joined: %d" % [who, id]))
	fusion.connect_to_photon(who, Cfg.REGION, Cfg.APP_VERSION, null)
	print("[%s] connecting..." % who)
func _process(delta: float) -> bool:
	t += delta
	if t > 20.0:
		print("[%s] status %d, done" % [who, fusion.get_connection_status()])
		quit(0)
	return false
