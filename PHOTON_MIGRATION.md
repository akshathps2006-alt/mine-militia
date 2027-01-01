# Moving MINE MILITIA online play onto Photon (plan, branch `photon-experiment`)

## How the game is networked today
- Host-authoritative "listen server": one player is the server (Godot id 1); everyone else is a client.
- ~46 `@rpc` functions (39 in game.gd, 7 in main.gd): clients send their own state (`net_state`, 20x/s), the host simulates hits/damage/pickups/zone and broadcasts a snapshot (`net_snapshot`, 20x/s) plus events (`net_hurt`, `net_died`, `net_fire`, `net_taken`, walls, grenades, royale zone...).
- Transport is Godot ENet (`ENetMultiplayerPeer` in main.gd: create_server / create_client, plus the matchmaker + LAN lobby).

## The idea: swap the transport, keep the game logic
Photon Fusion in this SDK is shared-authority (replicated nodes, Fusion RPCs). Porting all 46 RPCs and the game state to Fusion replication would be a full rewrite and a bug farm. Instead:

1. Write `PhotonPeer` (GDScript, `MultiplayerPeerExtension`) that carries Godot's own RPC packets (byte arrays) through a Photon room.
2. Photon master client = Godot id 1 (the server). Other Photon player numbers map to Godot peer ids.
3. Set `multiplayer.multiplayer_peer = PhotonPeer` instead of ENet. Every existing `@rpc`, `multiplayer.is_server()`, `rpc_id(1, ...)`, `get_peers()` keeps working unchanged.
4. Lobby: Photon rooms replace the matchmaker/LAN join for online play (room list, join by code, join-or-create for quick match; bots fill the rest as today).

Why this is the safest path: game.gd / main.gd barely change; only the connect/host/join functions in main.gd and the new peer class.

## Risks to prove first (slice 1, on PCs/phones)
- Can Fusion RPC carry a `PackedByteArray` to ONE specific player (`rpc_to_player`) and to all (`rpc`) fast enough (20 snapshots/s)? Need reliable and unreliable options (snapshots are unreliable_ordered). Unknown until tested.
- Master-client migration: if the host leaves, Photon picks a new master; our game ends the match for everyone in that case (same as today when the host drops).
- Packet size / rate limits and the free plan (20 players in development, 100 after activation).
- Android: the SDK ships arm64 libs; needs a Godot 4.6 Android build in CI and the SDK available to CI (it is proprietary; kept out of the public repo).
- Battle Royale with 30 players: one host simulating 30 + relay bandwidth; test later.

## Slices
1. `photon/HelloRoom` (done, needs the user to run it): connect, join room, see players.
2. Byte-array echo test between two clients (latency + loss numbers).
3. `PhotonPeer` (MultiplayerPeerExtension) with a fake in-memory transport unit test first, then Fusion transport.
4. Two players moving in a tiny Godot scene using normal `@rpc` over PhotonPeer (proves `rpc_id(1)`, `multiplayer.is_server()`, snapshots).
5. Wire into the real game: ONLINE PLAY button uses Photon rooms; deathmatch first, then CTF/solo, Battle Royale last.
6. Android 4.6 build in CI (SDK handled privately), phone test.

Nothing in slices 1-4 touches `v4-rebuild` (the live game).
