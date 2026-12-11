# Matchmaking + match servers for MINE MILITIA online play (untested image: adjust to your host).
FROM debian:12-slim
RUN apt-get update && apt-get install -y --no-install-recommends python3 wget unzip ca-certificates libfontconfig1 libx11-6 libxcursor1 libxinerama1 libxi6 libxrandr2 libgl1 && rm -rf /var/lib/apt/lists/*
RUN wget -q https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_linux.x86_64.zip \
 && unzip -q Godot_v4.3-stable_linux.x86_64.zip && mv Godot_v4.3-stable_linux.x86_64 /usr/local/bin/godot && rm *.zip
WORKDIR /game
COPY . /game
RUN godot --headless --path /game --import || true
ENV GODOT_BIN=/usr/local/bin/godot MM_PORT=8080 MM_PORTS=9000-9099
EXPOSE 8080/tcp
EXPOSE 9000-9099/udp
CMD ["python3", "server/matchmaker.py"]
