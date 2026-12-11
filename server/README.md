# Online play server

See ORACLE_GUIDE.md for a free, step-by-step setup using setup_server.sh.

Online play needs one always-on machine with a public IP (a cheap VPS, Oracle free tier, etc).
It runs `matchmaker.py`, which starts a headless copy of the game for every match.

1. Install Godot 4.3 on the server and import the project once: `godot --headless --path . --import`
2. `GODOT_BIN=/path/to/godot python3 server/matchmaker.py`
3. Open **TCP 8080** (matchmaking) and **UDP 9000-9099** (matches) in the server's firewall.
4. In the game: ONLINE PLAY, type `YOUR_SERVER_IP:8080` into SERVER ADDRESS (or set `ONLINE_SERVER` in `scripts/data.gd` so players never type it).

Rules: the search window is 30 s (`MM_WINDOW`); everybody who pressed the same mode inside it
joins one match; the rest of the seats are bots (30 fighters in Battle Royale, 8 in Team Death Match and Solo).
Server and players must run the same game version.
Local test: `GODOT_BIN=godot tests/run_online.sh`
Docker: `docker build -f server/Dockerfile -t mm-server . && docker run -p 8080:8080 -p 9000-9099:9000-9099/udp mm-server`
