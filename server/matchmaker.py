#!/usr/bin/env python3
"""MINE MILITIA matchmaking server.

Players press ONLINE PLAY in the game. The game talks to this program over HTTP:
  POST /queue   {"mode": "br"|"team"|"solo", "name": "..."}  -> {"ticket", "window", "left"}
  GET  /status?ticket=...  -> {"state": "searching", "players": n, "left": seconds}
                              {"state": "ready", "port": p}   (then connect over UDP to host:p)
  POST /cancel  {"ticket": "..."}
  GET  /health

When the search window (30 s) of a mode runs out, it starts a headless Godot match server
for everyone who queued. The match server fills the remaining slots with bots
(30 fighters in battle royale, 8 in the other modes).

Environment:
  MM_PORT       HTTP port (default 8080, TCP)
  GODOT_BIN     path to the Godot 4.3 executable (default "godot")
  PROJECT_DIR   path of the game project (default: the folder above this file)
  MM_WINDOW     search window in seconds (default 30)
  MM_PORTS      first-last UDP ports for matches (default 9000-9099)
"""
import json
import os
import subprocess
import sys
import threading
import time
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

HTTP_PORT = int(os.environ.get("MM_PORT", "8080"))
GODOT = os.environ.get("GODOT_BIN", "godot")
PROJECT = os.environ.get("PROJECT_DIR", os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))
WINDOW = float(os.environ.get("MM_WINDOW", "30"))
LO, HI = (int(x) for x in os.environ.get("MM_PORTS", "9000-9099").split("-"))
CAP = {"br": 29, "team": 7, "solo": 7}  # humans per match (a bot always holds the server's own seat)

lock = threading.Lock()
queues = {}    # mode -> {"deadline", "tickets": [ticket ids]}
tickets = {}   # id -> {"mode", "name", "state", "port", "created"}
matches = {}   # port -> {"proc", "started"}


def free_port():
    for p in range(LO, HI + 1):
        m = matches.get(p)
        if m is None or m["proc"].poll() is not None:
            matches.pop(p, None)
            return p
    return None


def launch(mode, ids):
    port = free_port()
    if port is None:
        return None
    cmd = [GODOT, "--headless", "--path", PROJECT, "--", "--server", f"--port={port}", f"--mode={mode}", f"--humans={len(ids)}"]
    print("starting match", cmd, flush=True)
    proc = subprocess.Popen(cmd, stdout=sys.stdout, stderr=sys.stderr)
    matches[port] = {"proc": proc, "started": time.time()}
    return port


def close_queue(mode, q):
    ids = [t for t in q["tickets"] if t in tickets and tickets[t]["state"] == "searching"]
    queues.pop(mode, None)
    if not ids:
        return
    port = launch(mode, ids)
    for t in ids:
        tickets[t]["state"] = "ready" if port else "full"
        tickets[t]["port"] = port
        tickets[t]["players"] = len(ids)


def housekeeping():
    while True:
        time.sleep(0.2)
        now = time.time()
        with lock:
            for mode, q in list(queues.items()):
                live = [t for t in q["tickets"] if t in tickets and tickets[t]["state"] == "searching"]
                if len(live) >= CAP[mode] or now >= q["deadline"]:
                    close_queue(mode, q)
            for tid, t in list(tickets.items()):
                if now - t["created"] > 600:
                    tickets.pop(tid, None)
            for port, m in list(matches.items()):
                if m["proc"].poll() is None and now - m["started"] > 3600:
                    m["proc"].kill()


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def reply(self, obj, code=200):
        body = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Access-Control-Allow-Origin", "*")
        self.end_headers()
        self.wfile.write(body)

    def body(self):
        n = int(self.headers.get("Content-Length") or 0)
        try:
            return json.loads(self.rfile.read(n) or b"{}")
        except ValueError:
            return {}

    def do_GET(self):
        u = urlparse(self.path)
        if u.path == "/health":
            with lock:
                self.reply({"ok": True, "queues": {m: len(q["tickets"]) for m, q in queues.items()}, "matches": len([1 for m in matches.values() if m["proc"].poll() is None])})
            return
        if u.path == "/status":
            tid = parse_qs(u.query).get("ticket", [""])[0]
            with lock:
                t = tickets.get(tid)
                if t is None:
                    return self.reply({"state": "gone"})
                if t["state"] == "searching":
                    q = queues.get(t["mode"])
                    live = len([x for x in q["tickets"] if x in tickets and tickets[x]["state"] == "searching"]) if q else 1
                    return self.reply({"state": "searching", "players": live, "left": max(0.0, (q["deadline"] if q else time.time()) - time.time())})
                if t["state"] == "ready":
                    return self.reply({"state": "ready", "port": t["port"], "players": t.get("players", 1)})
                return self.reply({"state": "gone"})
        self.reply({"error": "not found"}, 404)

    def do_POST(self):
        u = urlparse(self.path)
        data = self.body()
        if u.path == "/queue":
            mode = data.get("mode")
            if mode not in CAP:
                return self.reply({"error": "bad mode"}, 400)
            with lock:
                q = queues.get(mode)
                if q is None:
                    q = queues[mode] = {"deadline": time.time() + WINDOW, "tickets": []}
                tid = uuid.uuid4().hex[:12]
                tickets[tid] = {"mode": mode, "name": str(data.get("name", ""))[:20], "state": "searching", "port": 0, "created": time.time()}
                q["tickets"].append(tid)
                return self.reply({"ticket": tid, "window": WINDOW, "left": max(0.0, q["deadline"] - time.time()), "players": len(q["tickets"])})
        if u.path == "/cancel":
            with lock:
                t = tickets.get(str(data.get("ticket", "")))
                if t is not None and t["state"] == "searching":
                    t["state"] = "cancelled"
            return self.reply({"ok": True})
        self.reply({"error": "not found"}, 404)


if __name__ == "__main__":
    threading.Thread(target=housekeeping, daemon=True).start()
    print(f"matchmaker on :{HTTP_PORT}  window {WINDOW}s  godot={GODOT}  project={PROJECT}  udp {LO}-{HI}", flush=True)
    ThreadingHTTPServer(("0.0.0.0", HTTP_PORT), Handler).serve_forever()
