# MINE MILITIA v4.1

Original 2D cartoon jetpack arena shooter, built with Godot 4.3. All art and sound are generated in code.

## Play
- **Quick Play**: Deathmatch or Team Deathmatch against 5 bots (Easy / Normal / Hard).
- **Survival**: endless waves, 3 lives, a heavy enemy every 5th wave.
- **LAN Multiplayer**: up to 8 players on the same Wi-Fi or hotspot. One hosts, the others type the IP shown on the host's screen.

Matches end at 25 kills or after 4 minutes.

| | Touch | Keyboard / mouse |
|---|---|---|
| Move / fly | Left stick, push up for jetpack | A / D, W or Space |
| Aim / fire | Right stick, push far to fire | Mouse, left click |
| Grenade, swap, reload, power, pick up | On-screen buttons | G or right click, E, R, Q, F |

Three maps (Hangar, Outpost, Ruins), five weapons (pistol, assault, shotgun, sniper, rocket), four heroes.

## Code
| File | What it does |
|---|---|
| `scripts/data.gd` | Weapons, heroes, difficulty, maps. Tune the game here. |
| `scripts/game.gd` | Match simulation, bots, networking, world drawing |
| `scripts/hud.gd` | HUD and touch / keyboard input |
| `scripts/main.gd` | Menus, lobby, saved profile, results |
| `scripts/art.gd`, `scripts/scenery.gd`, `scripts/sfx.gd` | Vector sprites, backgrounds and terrain, sound |

## Test
```
godot --headless --editor --path . --quit
godot --headless --path . --script tests/smoke.gd
godot --headless --path . --script tests/net.gd -- host &
godot --headless --path . --script tests/net.gd -- join
```

## Android APK
GitHub → **Actions** → **Build MINE MILITIA Android APK** → open the run → **Artifacts**.
Each build is signed with a new debug key, so uninstall the old app before installing a new one.

## Limitations
LAN only (no matchmaking, relay or accounts). No anti-cheat: each player's movement is trusted. No players joining mid-match.
