#!/usr/bin/env bash
# One-command setup for a MINE MILITIA online server (Ubuntu, x86_64 or ARM).
# Usage on the server:  curl -fsSL https://raw.githubusercontent.com/akshathps2006-alt/mine-militia/v4-rebuild/server/setup_server.sh | bash
# Re-run it any time to update the server to the latest code.
set -euo pipefail

REPO="https://github.com/akshathps2006-alt/mine-militia.git"
BRANCH="v4-rebuild"
DIR="$HOME/mine-militia"
GODOT_VER="4.3-stable"

echo "== 1/5 packages"
sudo apt-get update -y
sudo apt-get install -y git python3 unzip curl ca-certificates libfontconfig1 libx11-6 libxcursor1 libxinerama1 libxi6 libxrandr2 libgl1 libasound2t64 2>/dev/null \
  || sudo apt-get install -y git python3 unzip curl ca-certificates libfontconfig1 libx11-6 libxcursor1 libxinerama1 libxi6 libxrandr2 libgl1 libasound2

echo "== 2/5 game code"
if [ -d "$DIR/.git" ]; then git -C "$DIR" fetch origin "$BRANCH" && git -C "$DIR" checkout "$BRANCH" && git -C "$DIR" reset --hard "origin/$BRANCH"
else git clone -b "$BRANCH" "$REPO" "$DIR"; fi

echo "== 3/5 Godot $GODOT_VER"
case "$(uname -m)" in
  x86_64) F="Godot_v${GODOT_VER}_linux.x86_64" ;;
  aarch64|arm64) F="Godot_v${GODOT_VER}_linux.arm64" ;;
  *) echo "unsupported CPU $(uname -m)"; exit 1 ;;
esac
GODOT="$HOME/godot/$F"
if [ ! -x "$GODOT" ]; then
  mkdir -p "$HOME/godot"
  curl -fL -o "$HOME/godot/g.zip" "https://github.com/godotengine/godot/releases/download/${GODOT_VER}/${F}.zip"
  unzip -o "$HOME/godot/g.zip" -d "$HOME/godot" && rm "$HOME/godot/g.zip"
  chmod +x "$GODOT"
fi
(cd "$DIR" && "$GODOT" --headless --path . --import >/dev/null 2>&1 || true)

echo "== 4/5 firewall (this machine)"
sudo iptables -I INPUT -p tcp --dport 8080 -j ACCEPT || true
sudo iptables -I INPUT -p udp --dport 9000:9099 -j ACCEPT || true
command -v netfilter-persistent >/dev/null || sudo DEBIAN_FRONTEND=noninteractive apt-get install -y iptables-persistent >/dev/null 2>&1 || true
sudo netfilter-persistent save >/dev/null 2>&1 || true

echo "== 5/5 start server (auto-restarts, survives reboot)"
sudo tee /etc/systemd/system/mine-militia.service >/dev/null <<UNIT
[Unit]
Description=MINE MILITIA matchmaker
After=network-online.target
[Service]
User=$USER
WorkingDirectory=$DIR
Environment=GODOT_BIN=$GODOT
ExecStart=/usr/bin/python3 $DIR/server/matchmaker.py
Restart=always
RestartSec=3
[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
sudo systemctl enable mine-militia >/dev/null
sudo systemctl restart mine-militia
sleep 2
IP=$(curl -fsS https://api.ipify.org || echo "YOUR_IP")
echo
curl -fsS "http://127.0.0.1:8080/health" && echo
echo "Server is running. In the game: ONLINE PLAY -> SERVER ADDRESS = $IP:8080"
echo "Also open TCP 8080 and UDP 9000-9099 in the Oracle console (see server/ORACLE_GUIDE.md)."
