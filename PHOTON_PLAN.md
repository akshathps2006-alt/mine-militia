# Photon Fusion experiment (branch `photon-experiment`)

This branch is a SANDBOX. The game on `v4-rebuild` (v8.9) is not touched and keeps shipping from there.

Facts checked (Godot asset store + Photon pages, Jan 2027):
- Photon Fusion 3 for Godot: free plan 100 CCU, GDScript bindings exist (C# optional), Godot 4.6 to 4.8.x required.
- The SDK is a ~33 MB download from the Godot asset store page; Photon dashboard account needed for the app id.
- Not yet known: whether signup accepts a RuPay card (or needs any card), how host/shared-authority maps onto our peer-simulated game.

Steps:
1. Upgrade project to Godot 4.6 on this branch; run all test suites.  DONE (desktop): project loads on 4.6-stable with no script errors and all 22 headless suites pass. NOT yet done: Android export on 4.6 (CI still uses 4.3 and does not run on this branch, so it cannot touch releases); needs workflow, templates, Gradle/SDK check. 4.6 writes *.uid files (committed here).
2. Add the Photon SDK addon (needs the zip from the user) and a tiny hello-room scene.
3. Map our networking (rpc calls in game.gd, lobby/matchmaker) onto Fusion shared authority.
4. Prove 2 phones in one room; only then decide about a full port.

## Update (SDK received)
- SDK zip (Fusion Godot 3.0.0 build 731) unpacked into `addons/fusion/` locally. It is PROPRIETARY (Photon license), so `addons/fusion/` is in .gitignore and must never be pushed to this public repo. CI would need the SDK from a private place (e.g. an encrypted secret/artifact) - to solve later.
- Loads on Godot 4.6 (Linux): GDExtension registers native classes usable from GDScript: Fusion, FusionRoom, FusionRoomOptions, FusionRoomListing, FusionPlayer, FusionSpawner, FusionReplicator, FusionSharedReplicator, FusionServerReplicator, FusionRpcInfo, ... Android arm64/x86_64 libs are included.
- Next: need the user's Photon App ID, then a hello-room scene (connect, create/join room, 2 clients).

## Update (hello-room test written)
- `photon/config.gd` holds the App ID (not a secret) and `tests/photon_hello.gd` connects, joins room "mm-hello" and prints players.
- Run from this sandbox: the SDK loads and tries to connect, but the connection is refused (error 1023) because this cloud session's network only allows a short list of hosts. So the real connection test must run on the user's PC (Godot 4.6 editor or headless): `godot --headless --path . --script tests/photon_hello.gd -- A` in two terminals (A and B); both should print ROOM JOINED and "player joined".
- Photon API seen via ClassDB: Fusion singleton (connect_to_photon, join_or_create_room, player_joined, ...), FusionRoom, FusionSpawner, FusionReplicator (shared authority default).

## Update (hello-room scene)
- `photon/HelloRoom.tscn` (+ `photon/hello_room.gd`): name/room fields, CONNECT / LEAVE / PING buttons, status with RTT, player list, log. Instantiates cleanly headless on 4.6 (connect itself is blocked in the cloud sandbox). Run in the Godot 4.6 editor: open the scene, F6; run twice to see two players.
